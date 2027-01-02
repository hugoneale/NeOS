#!/usr/bin/env python3
"""The sound driver outside the kernel in the booted OS: loaded, used, ended and started again without a restart.

Starts the NeOS image with a sound card and records what the card plays on the host. The card's driver, the mixer and the chime
are a module here (svc/sound.p, kernel/mod.p): the system loads it because the machine has a card, as a process in ring 3. The
desktop hands it the log in sound and plays that through it when it first shows (shell/sound.p, svc/cues.p). From the Terminal
`sound` plays the NeOS chime, `services crash sound` ends the driver by a real fault (the watcher starts it again and it plays),
`modules out sound` takes it out while everything else runs, and `modules in sound` loads it again, with no restart of anything.
The recording must hold the sounds of arriving and the three chimes that were asked for. A second start without a card must not start the driver at all.
Run: tests/test_os_sound.py [--built] [hda|ac97]   (about 5 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time, wave
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
args = [a for a in sys.argv[1:] if not a.startswith('--')]
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
NAME = args[0] if args else 'hda'
CARD = {'hda': ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0'], 'ac97': ['-device', 'AC97,audiodev=snd0']}[NAME]
KIND = {'hda': '1', 'ac97': '2'}[NAME]
DISK, SER, WAV = 'build/snd-test.img', 'build/snd-serial.log', 'build/snd-test.wav'
CHIME = 'assets/audio/neos-boot-chime.wav'
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(q, s, wait=3):
    q.typ(s); q.press('ret', settle=wait)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def serial(): return open(SER, errors='replace').read() if os.path.exists(SER) else ''
def start(snd):
    for f in (SER, WAV):
        if os.path.exists(f): os.remove(f)
    subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
    return Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-serial', 'file:' + SER, '-nic', 'none'] + snd)
def regions(x, rate, thr=150, gap=0.15):
    idx = np.nonzero(np.abs(x) > thr)[0]
    out = []
    for i in idx:
        if out and i - out[-1][1] < gap * rate: out[-1][1] = i
        else: out.append([i, i])
    return [(a / rate, b / rate) for a, b in out]
def chime_corr(m, rate, start):
    ref = wave.open(CHIME)
    r = np.frombuffer(ref.readframes(ref.getnframes()), '<i2').astype(float)
    r = np.interp(np.arange(0, len(r) / ref.getframerate(), 1 / rate), np.arange(len(r)) / ref.getframerate(), r)
    s = int(start * rate); pad = int(.15 * rate)
    seg = m[max(0, s - pad):s + 4 * rate + pad]
    N = 1 << 20
    cc = np.fft.irfft(np.fft.rfft(seg, N) * np.conj(np.fft.rfft(r, N)), N)
    lag = int(np.argmax(cc[:len(seg)]))
    al = seg[lag:lag + len(r)]
    n = min(len(al), len(r))
    return np.corrcoef(al[:n], r[:n])[0, 1] if n > rate else 0.0
PLAY = '\nsnd' + KIND + '\n'
LOGIN = '\nsnd' + KIND + '.02\n'                                   # sound 2 of the bank, the log in piece (shell/pstbump.p)

q = start(['-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100,out.channels=2,out.format=s16' % WAV] + CARD)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    t0 = time.time()
    while time.time() - t0 < 30 and 'service started: sound' not in serial(): time.sleep(0.2)
    check(serial().count('service started: sound') == 1, 'with a sound card, its driver is loaded as a process outside the kernel, once')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    check(until(q, LOGIN, 1, t=20), 'the desktop plays the log in sound through it when it first shows')
    time.sleep(6)
    q.terminal()
    a = shot(q, 'snd-1')
    cmd(q, 'modules', 3)
    b = shot(q, 'snd-2')
    check(abs(a - b).sum() > 20000, 'the Terminal says how the modules stand')
    cmd(q, 'sound', 1)
    check(until(q, PLAY, 1, t=20), '`sound` plays the NeOS chime')
    time.sleep(6)
    # a real fault in the driver: back by itself, and it plays
    k0 = q.count('K')
    cmd(q, 'services crash sound', 1)
    check(until(q, 'K', k0 + 1, t=30), 'the driver is ended by a fault of its own')
    t0 = time.time()
    while time.time() - t0 < 30 and serial().count('service started: sound') < 2: time.sleep(0.2)
    s = serial()
    check(s.count('service started: sound') == 2 and 'service ended: sound' in s, 'the watcher starts it again (%.1f s)' % (time.time() - t0))
    time.sleep(4)
    cmd(q, 'sound', 1)
    check(until(q, PLAY, 2, t=20), 'and it plays again, with no restart of anything else')
    time.sleep(6)
    # out and in
    cmd(q, 'modules out sound', 1)
    check(until(q, 'M0', t=30), 'taken out while the system runs')
    time.sleep(6)
    s = serial()
    check(s.count('service started: sound') == 2, 'the watcher does not start it again')
    cmd(q, 'sound', 3)
    check(q.count(PLAY) == 2, 'no sound while it is out: `sound` says there is no card to play on')
    check('NEOS-PANIC' not in s and q.alive(), 'nothing else stopped: no kernel panic, the machine runs')
    c = shot(q, 'snd-3')
    cmd(q, 'modules', 3)
    d = shot(q, 'snd-4')
    check(abs(c - d).sum() > 20000, 'the Terminal answers and shows it out')
    cmd(q, 'modules in sound', 1)
    check(until(q, 'M0', 2, t=30), 'loaded again from the Terminal')
    t0 = time.time()
    while time.time() - t0 < 30 and serial().count('service started: sound') < 3: time.sleep(0.2)
    check(serial().count('service started: sound') == 3, 'the kernel started its process a third time')
    time.sleep(5)
    cmd(q, 'sound', 1)
    check(until(q, PLAY, 3, t=20), 'and the chime plays through the driver that was just loaded')
    time.sleep(7)
    e = shot(q, 'snd-5')
    cmd(q, 'uptime', 2)
    f = shot(q, 'snd-6')
    check(abs(e - f).sum() > 5000 and q.alive() and 'NEOS-PANIC' not in serial(), 'the desktop goes on')
finally:
    open('build/snd-boot.log', 'w').write(q.dbg()); q.close()
if os.path.exists(WAV):
    w = wave.open(WAV); rate = w.getframerate()
    m = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float).reshape(-1, w.getnchannels()).mean(axis=1)
    reg = [r for r in regions(m, rate) if r[1] - r[0] > 0.1]
    print('   heard:', [(round(a, 2), round(b, 2)) for a, b in reg])
    # the chime is 4 s long and its tail is quiet; the pieces of arriving are other lengths and other notes, so each stretch is
    # told by what it matches
    cs = [chime_corr(m, rate, a) for a, _ in reg]
    whole = [c for c in cs if c > 0.9]
    check(len(whole) == 3, 'the recording holds the three chimes that were asked for (%s)' % ', '.join('%.3f' % c for c in cs))
    # a slow machine draws the first desktop while the start-up sound plays, and the sound can stop for a moment: still one sound
    rest = [r for r, c in zip(reg, cs) if c <= 0.9]
    n = sum(1 for i, r in enumerate(rest) if i == 0 or r[0] - rest[i - 1][1] > 0.5)
    check(n in (1, 2), 'and before them the sounds of arriving: log in, or start-up and log in (%d)' % n)
else:
    check(False, 'the card played into a recording')

q = start([])
try:
    q.wait_for('B', 1, 90); time.sleep(15)
    s = serial()
    check('service started: sound' not in s, 'without a sound card the driver is not loaded')
    check('NEOS-PANIC' not in s and q.alive(), 'and the machine runs')
finally:
    q.close()
print('\n%d failed' % len(fails) if fails else '\nthe sound driver is loaded, used, ended and started again without a restart')
sys.exit(1 if fails else 0)
