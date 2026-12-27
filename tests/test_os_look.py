#!/usr/bin/env python3
"""A look asked for in words, inside the combined NeOS image on its own kernel. Boots it in QEMU, opens a terminal, asks VEGA to
"make it calmer and blue" and checks that the desktop turned from red to blue; then "undo" and it is red again.
Saves the frames to build/os-look-*.png. Run: tests/test_os_look.py   (about 5 minutes)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/os-look-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('/tmp/%s.ppm' % name)
    im = Image.open('/tmp/%s.ppm' % name).convert('RGB')
    im.save('build/os-look-%s.png' % name)
    return np.asarray(im, dtype=np.int16)
def red_blue(a):
    """mean red minus mean blue of the background at the left edge, where no window stands"""
    part = a[400:900, 0:60]
    return float(part[..., 0].mean() - part[..., 2].mean())

q = Q(DISK, kernel='build/neos-os.bin')
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(50)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.typ(ACC); q.press('ret'); time.sleep(6)
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('term'); time.sleep(4); q.press('ret', settle=1); time.sleep(8)
    before = shot(q, 'before')
    check(red_blue(before) > 20, 'the default desktop is red (%.0f)' % red_blue(before))
    q.typ('chat vega make it calmer and blue'); q.press('ret'); time.sleep(12)
    blue = shot(q, 'blue')
    check(red_blue(blue) < -10, 'after "make it calmer and blue" the background is blue (%.0f)' % red_blue(blue))
    q.typ('look undo'); q.press('ret'); time.sleep(12)
    back = shot(q, 'undone')
    check(red_blue(back) > 20, 'after "look undo" it is red again (%.0f)' % red_blue(back))
    check(q.alive(), 'the system is still running')
finally:
    q.close()
print('os look: all passed' if not fails else 'os look: %d failed' % len(fails))
sys.exit(1 if fails else 0)
