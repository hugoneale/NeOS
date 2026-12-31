#!/usr/bin/env python3
"""The search in Start inside the combined NeOS image on its own kernel: a line that is something to do is done, the Clock as a program of
its own runs the timer, and the system goes on. The words themselves are tests/test_smart.py's job.
Saves the frames to build/os-smart-*.png. Run: tools/build-os.sh && python3 tests/test_os_smart.py   (about 4 minutes)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
DISK = 'build/os-smart-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('/tmp/%s.ppm' % name)
    im = Image.open('/tmp/%s.ppm' % name).convert('RGB'); im.save('build/os-smart-%s.png' % name)
    return np.asarray(im, dtype=np.int16)
q = Q(DISK, kernel='build/neos-os.bin')
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(50)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.typ(ACC); q.press('ret'); time.sleep(8)
    light = shot(q, 'desktop')
    q.key('ctrl', 'spc'); time.sleep(5); q.typ('i want a timer for 5 minutes'); time.sleep(5); shot(q, 'asked')
    q.press('ret'); time.sleep(5); shot(q, 'done')
    q.press('ret'); time.sleep(4)
    q.key('ctrl', 'spc'); time.sleep(5); q.typ('clock'); time.sleep(4); q.press('ret'); time.sleep(12); shot(q, 'clock')
    q.key('ctrl', 'spc'); time.sleep(5); q.typ('turn on dark mode'); time.sleep(4); q.press('ret'); time.sleep(3); q.press('ret'); time.sleep(6)
    dark = shot(q, 'dark')
    check(dark.mean() < light.mean() - 40, '"turn on dark mode" makes the desktop dark (%.0f, was %.0f)' % (dark.mean(), light.mean()))
    check(q.alive(), 'the system is still running')
finally:
    q.close()
print('os smart: all passed' if not fails else 'os smart: %d failed' % len(fails))
sys.exit(1 if fails else 0)
