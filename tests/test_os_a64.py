#!/usr/bin/env python3
"""The whole NeOS image built for AArch64 (ARCH=a64 tools/build-os.sh), in QEMU's virt machine: docs/ARM64.md.
Boot 1: seal a fresh NVMe drive, first-time guide, sign in, Terminal, save a file, the Calculator as a program outside
the kernel, a fault in it and its report, the network through the service, the sound card.
Boot 2 (same drive): the account and the file are back.   Boot 3: the image with the drive packed behind it (RAM disk).
Run: tests/test_os_a64.py [--built]   (about 8 minutes; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv:
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, ARCH='a64'))
IMG, DISK, SER, WAV = 'build/neos-os-a64.img', 'build/os-a64-test.img', 'build/os-a64-serial.log', 'build/os-a64-sound.wav'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
EX = ['-serial', 'file:' + SER, '-device', 'e1000,netdev=n0', '-netdev', 'user,id=n0',
      '-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0', '-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100' % WAV]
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
def terminal(q):
    q.key('meta_l', 't'); time.sleep(4); q.press('esc', settle=1)
def red_bands(img):
    """number of separate text lines drawn in the terminal's red (prompt and error lines)"""
    r = img[100:700, 20:1500]
    m = (r[:, :, 0] > 190) & (r[:, :, 1] < 150) & (r[:, :, 2] < 170) & (r[:, :, 0] - r[:, :, 1] > 60)
    rows = m.sum(axis=1) >= 4
    return int(((rows[1:]) & (~rows[:-1])).sum() + rows[0])

q = Q(DISK, kernel=IMG, arch='a64', mem='1G', extra=EX)
try:
    check(until(q, 'B', t=120), 'boot 1: NeBoot asks for a new drive password (display and USB keyboard work)')
    time.sleep(1); a = shot(q, 'a64-nesecure')
    check(a.shape == (1080, 1920, 3) and a.std() > 20, 'the picture is 1920 x 1080 and drawn')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=400), 'the NVMe drive is sealed and opened through the disk service, the programs are on it')
    time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, timeout=300)
    time.sleep(4); d = shot(q, 'a64-desktop')
    check(d.std() > 20, 'the desktop is on screen')
    terminal(q)
    saved = q.count('S0')
    cmd(q, 'echo persisted > /home/neo/hi.txt', 1)
    check(until(q, 'S0', saved + 1, 90), 'a file saved from the Terminal reaches the drive')
    cmd(q, 'uname', 2); shot(q, 'a64-terminal')
    cmd(q, 'open calculator', 6)
    check('u1' in q.dbg(), 'the Calculator runs as a program outside the kernel (EL0)')
    a = shot(q, 'a64-calc-1')
    q.typ('12.5'); q.press('x'); q.press('4'); q.press('ret', settle=3)
    b = shot(q, 'a64-calc-2')
    check(abs(a - b).sum() > 20000, 'keys reach it and its drawing comes back')
    terminal(q)
    cmd(q, 'crash 3', 4)
    check(until(q, 'x1', t=30), 'it died of a real fault, a report was written')
    c = shot(q, 'a64-crash')
    cmd(q, 'cat Reports/calc-1.txt', 3)
    e = shot(q, 'a64-report')
    check(q.alive() and abs(c - e).sum() > 20000, 'the desktop goes on: the Terminal still works')
    log = q.dbg()
    check('~3' in log or '~2' in log, 'the network service brings the e1000 adapter up (states seen: %s)' % ' '.join(sorted(set(re.findall(r'~\d', log)))))
    check('snd1' in log, 'the desktop starts the sound card')
    m = re.search(r'sys (\d+) (\d+) (\d+) (\d+) (\d+) (\d+)', log)
    load, ram, ramused, disk, free, cpus = map(int, m.groups()) if m else (0,) * 6
    check(ram == 1024 and 0 < ramused < ram and cpus == 1 and 0 < free < disk, 'memory, drive space and CPU count are measured (%d of %d MiB)' % (ramused, ram))
finally:
    open('build/os-a64-boot1.log', 'w').write(q.dbg())
    q.close()
ser = open(SER, errors='replace').read()
check('kernel, AArch64' in ser and 'usb keyboard attached' in ser, 'the kernel logs to the serial line')
for s in ('net', 'disk', 'files'):
    check('service started: ' + s in ser, 'service %s runs outside the kernel' % s)
check('PANIC' not in ser and 'fault' not in ser.replace('user process fault: pid', '', 1), 'no panic and no fault besides the one asked for')
try:
    raw = open(WAV, 'rb').read()[44:]
    heard = np.frombuffer(raw[:len(raw) // 2 * 2], '<i2')
    loud = int((np.abs(heard.astype(np.int32)) > 300).sum()) / 88200
except OSError: loud = 0
check(loud > 0.5, 'the chime can be heard (%.1f s of sound)' % loud)

q = Q(DISK, kernel=IMG, arch='a64', mem='1G', extra=EX[:2])
try:
    check(until(q, 'A', t=120), 'boot 2: the drive is known and asks for its password')
    time.sleep(1); q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=400), 'it opens')
    time.sleep(12)
    q.sign_in(ACC, timeout=300)
    terminal(q)
    cmd(q, 'cat /home/neo/hi.txt', 1); time.sleep(15)
    after = shot(q, 'a64-cat')
    check(red_bands(after) == 2, 'the account and the saved file came back (cat prints no error)')
finally:
    open('build/os-a64-boot2.log', 'w').write(q.dbg())
    q.close()

# the image that carries its drive (what a board would start from an SD card or over the network)
subprocess.run([sys.executable, 'tools/mkdisk.py', 'build/os-a64-ram.disk'], check=True, stdout=subprocess.DEVNULL)
subprocess.run([sys.executable, 'tools/mkimage_a64.py', IMG, 'build/os-a64-ram.disk', 'build/neos-a64-ram.img'], check=True, stdout=subprocess.DEVNULL)
q = Q(None, kernel='build/neos-a64-ram.img', arch='a64', mem='1G')
try:
    check(until(q, 'B', t=120), 'boot 3: the image with the drive packed behind it starts with no drive attached')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=400), 'the RAM disk is sealed and opened')
finally:
    q.close()

print('\n%d failed' % len(fails) if fails else '\nall AArch64 OS tests passed')
sys.exit(1 if fails else 0)
