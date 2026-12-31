#!/usr/bin/env python3
"""The sounds of NeOS, heard through QEMU's sound card: the glass music (start-up, log in, log out, shutdown, reboot) and
the small sounds, from the bank in the asset pack (tools/mkmusic.py, shell/sound.p).
Boots the NeOS image on a fresh drive with `sndtest`, which plays every sound in turn once the desktop shows, records the
card to a WAV file on the host and compares each stretch of sound with what the bank holds: its length, its notes and,
for the five pieces, left and right.
Run: tests/test_sounds.py   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time, wave
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
os.chdir(ROOT)
sys.path.insert(0, 'tools')
import mkmusic
subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/snd-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
WAV = 'build/snd-test.wav'
EX = ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0', '-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100' % WAV,
      '-append', 'sndtest']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)

cues = mkmusic.bank_cues(open(mkmusic.BANK, 'rb').read())
check(len(cues) == 15 and [c[2] for c in cues] == [2] * 5 + [1] * 10, 'the bank holds five stereo pieces and ten small sounds')
total = sum(c[1] for c in cues) / mkmusic.BANK_RATE

q = Q(DISK, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    end = time.time() + total * 3 + 180
    while 'snd1.15' not in q.dbg() and time.time() < end: time.sleep(1)
    time.sleep(5)
finally:
    log = q.dbg()
    open('build/snd-test.log', 'w').write(log)
    q.close()

played = [int(x) for x in re.findall(r'snd1\.(\d\d)', log)]
# before the test's fifteen come the sounds of arriving: start-up and log in from their films (shell/flow.p), or log in alone
first = played[:-15]
check(played[-15:] == list(range(1, 16)) and first in ([2], [1, 2]), 'the sounds of arriving, then the test plays all fifteen (%s)' % played)

raw = open(WAV, 'rb').read()[44:]
rec = np.frombuffer(raw[:len(raw) // 4 * 4], '<i2').reshape(-1, 2).astype(float)
loud = np.abs(rec).max(axis=1) > 40
# stretches of sound, apart by at least 0.25 s of quiet
idx = np.flatnonzero(loud)
reg = []
if len(idx):
    cut = np.flatnonzero(np.diff(idx) > 11025)
    starts = np.r_[idx[0], idx[cut + 1]]; ends = np.r_[idx[cut], idx[-1]]
    reg = [(a, b) for a, b in zip(starts, ends) if b - a > 2205]
check(len(reg) == len(played), 'as many stretches of sound in the recording as sounds played (%d of %d)' % (len(reg), len(played)))
if len(reg) != len(played):                                             # what was heard: seconds long, and when it began
    print('     heard: ' + ' '.join('%.2f@%.1f' % ((b - a) / 44100, a / 44100) for a, b in reg))

def at_lag(got, ref):
    """where ref starts in got (samples), by the mono sums"""
    g = got.sum(axis=1); r = ref.sum(axis=1)
    n = 1 << (len(g) + len(r)).bit_length()
    F = np.fft.irfft(np.fft.rfft(g, n) * np.conj(np.fft.rfft(r, n)), n)
    return int(np.argmax(F[:len(g)]))
def corr(a, b):
    n = min(len(a), len(b)); a = a[:n] - a[:n].mean(); b = b[:n] - b[:n].mean()
    return float((a * b).sum() / (np.sqrt((a * a).sum() * (b * b).sum()) + 1e-9))

order = [n - 1 for n in played]
for (a, b), k in zip(reg, order):
    name, fr, ch, at, parts = cues[k]
    ref = np.array([mkmusic.decode(p, fr) for p in parts], dtype=float).T
    ref = np.repeat(ref, 2, axis=0)                                     # 22.05 kHz to the card's 44.1 kHz
    if ch == 1: ref = np.repeat(ref, 2, axis=1)
    a0 = max(0, a - 44100)                                              # a piece may begin too quietly to count as sound
    got = rec[a0:a + len(ref) + 4410]
    lag = at_lag(got, ref)
    got = got[lag:lag + len(ref)]
    c = corr(got.sum(axis=1), ref.sum(axis=1))
    secs = (b - a) / 44100
    ok = c > 0.9 and secs < fr / mkmusic.BANK_RATE + 0.2
    what = '%s: %.2f s heard, matches the bank (%.3f)' % (name, secs, c)
    if ch == 2:
        s = corr(got[:, 0] - got[:, 1], ref[:, 0] - ref[:, 1])
        ok = ok and s > 0.8
        what += ', left and right kept (%.3f)' % s
    check(ok, what)

print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
