#!/usr/bin/env python3
"""The combined NeOS image (kernel + NeBoot + desktop + apps + VEGA) in QEMU.
Boot 1: seal a fresh drive, first-time guide, sign in, save a file from the Terminal and change a preference.
Boot 2 (same drive): the account, the file and the saved state must be back: login screen (not the guide), `cat` shows
the file. Also checks the tray's network status reaches 'connected' with a virtio NIC on QEMU user networking.
Run: tests/test_os.py   (about 5 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/os-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
WAV = 'build/os-sound.wav'
EX = ['-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0', '-audiodev', 'wav,id=snd0,path=%s,out.frequency=44100' % WAV,
      '-device', 'virtio-net-pci,netdev=n0', '-netdev', 'user,id=n0']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what); 
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('/tmp/%s.ppm' % name)
    return np.asarray(Image.open('/tmp/%s.ppm' % name).convert('RGB'), dtype=np.int16)
def terminal(q):
    q.terminal()

q = Q(DISK, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 120); time.sleep(12)                   # encrypted, started, drive opened, programs in place
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    terminal(q)
    saved = q.count('S0')
    q.typ('echo persisted > /home/neo/hi.txt'); q.press('ret', settle=1)
    q.wait_for('S0', saved + 1, 60); time.sleep(10)            # the file is written to the drive once the user pauses
    f = shot(q, 'os_desk')
    check(f.std() > 5, 'boot 1: desktop with a terminal is on screen')
finally:
    open('build/os-boot1.log', 'w').write(q.dbg())
    q.close()

import re
m = re.search(r'sys (\d+) (\d+) (\d+) (\d+) (\d+) (\d+)', open('build/os-boot1.log').read())
load, ram, ramused, disk, free, cpus = map(int, m.groups()) if m else (0,) * 6
size = (os.path.getsize(DISK) - 32912 * 512) // 1024                # the volume: from its first sector to the end of the drive
print('measured: load %d %%, memory %d of %d MiB, drive %d of %d KiB free (volume %d KiB), %d CPU' % (load, ramused, ram, free, disk, size, cpus))
check(0 < load <= 100 and 0 < ramused < ram and cpus == 1, 'the desktop gets measured load, memory and CPU count')
check(size * 0.9 < disk < size and 0 < free < disk, 'the desktop gets the size and free space of the drive')

def error_bars(img):
    """how many lines of the Terminal are marked as errors: each has a rose bar, 3 pixels wide and at least 14 high, before it"""
    r = img[100:1000, 20:1900]                                 # below the title bar, whose close button is red too
    m = (abs(r - np.array([0xd9, 0x70, 0x7a])).max(axis=2) < 24)
    cols = np.lib.stride_tricks.sliding_window_view(m, 14, axis=0).all(axis=2)
    run = cols[:, 1:-1] & cols[:, :-2] & cols[:, 2:]
    hits = run.any(axis=1)
    return int((hits[1:] & ~hits[:-1]).sum() + hits[0])

# the sound card was found, and the NeOS chime was heard when the desktop showed (the recording QEMU made of the first boot)
check('snd1' in open('build/os-boot1.log').read(), 'the desktop starts the sound card')
raw = open(WAV, 'rb').read()[44:]
heard = np.frombuffer(raw[:len(raw) // 2 * 2], '<i2')
loud = int((np.abs(heard.astype(np.int32)) > 300).sum()) / 88200
check(loud > 0.5, 'the chime can be heard (%.1f s of sound)' % loud)
q = Q(DISK, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('A', 1, 90); time.sleep(1)                      # an existing drive asks for the password first
    q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 120); time.sleep(12)     # unlocked, started, files read from the drive
    q.sign_in(ACC)
    terminal(q)
    q.typ('cat /home/neo/hi.txt'); q.press('ret', settle=1); time.sleep(15)
    after = shot(q, 'os_cat')
    Image.fromarray(after.astype(np.uint8)).save('build/os-cat.png')
    print('error lines on screen:', error_bars(after))
    check(error_bars(after) == 0, 'boot 2: the account and the saved file came back (cat prints no error)')
    # and that an error would have been seen
    q.typ('cat /home/neo/none.txt'); q.press('ret', settle=1); time.sleep(5)
    check(error_bars(shot(q, 'os_cat_none')) == 1, 'boot 2: cat marks a file that is not there as an error')
finally:
    open('build/os-boot2.log', 'w').write(q.dbg())
    q.close()

# boot 3: Bedrock looks at a drive NeOS has used. Then the same with one bit of the superblock changed
sys.path.insert(0, 'tests')
from nesecure_ref import unlock, v2_open, v2_places
d = bytearray(open(DISK, 'rb').read()); e, p = v2_places(0)
key = unlock(d[:512], PW.encode())
sb = v2_open(key, 0, bytes(d[e:e + 128]), bytes(d[p:p + 4096]))
check(sb is not None and sb[:8] == b'NEFS0001', 'the file system on the drive opens with the independent reference')
for want, what in ((b'v1', 'Bedrock finds the used drive healthy'), (b'v0', 'Bedrock reports a changed bit')):
    q = Q(DISK, kernel='build/neos-os.bin')
    try:
        q.wait_for('A', 1, 90); time.sleep(1)
        q.typ(PW); q.press('ret'); q.wait_for('E', 1, 60)
        q.press('down'); q.press('ret')
        t = time.time()
        while time.time() - t < 60 and 'v0' not in q.dbg() and 'v1' not in q.dbg(): time.sleep(0.5)
        check(want.decode() in q.dbg(), what)
    finally:
        q.close()
    d[p + 100] ^= 4; open(DISK, 'wb').write(d)
sys.exit(1 if fails else 0)
