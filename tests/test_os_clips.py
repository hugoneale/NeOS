#!/usr/bin/env python3
"""The clipboard history in the booted NeOS: a pinned text is there again after a restart, and one that was not pinned is gone
(shell/clipkeep.p); the emoji keyboard types into a program. Run: tests/test_os_clips.py [--built]   (QEMU)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/clips-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
USB = ['-device', 'qemu-xhci', '-device', 'usb-tablet']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def terminal(q):
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
def copied(q, s):
    q.typ(s); q.key('ctrl', 'a'); time.sleep(1); q.key('ctrl', 'x'); time.sleep(2)

q = Q(DISK, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('B', 1, 300); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, 300)
    terminal(q); copied(q, 'keep this'); copied(q, 'not this')
    q.key('meta_l', 'v'); time.sleep(2); q.press('down', settle=1); q.key('ctrl', 'p'); time.sleep(1)
    try: q.wait_for('csC', 1, 60); ok = True
    except TimeoutError: ok = False
    q.shot('build/clips-1.ppm')
    check(ok, 'start 1: one of two texts is pinned and written to the drive')
    time.sleep(3)
finally:
    q.close()

q = Q(DISK, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('A', 1, 300); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12)
    check('clB' in q.dbg(), 'start 2: the pinned text is there, and only that one')
    q.sign_in(ACC, 300)
    terminal(q); q.key('meta_l', 'v'); time.sleep(2); q.shot('build/clips-2.ppm')
    q.press('delete', settle=1)
    try: q.wait_for('csA', 1, 60); ok = True
    except TimeoutError: ok = False
    check(ok, 'deleted there, it is gone from the drive too')
    # Notes is a program of its own here: what is chosen reaches it, and it draws it
    q.press('esc', settle=1); q.press('meta_l', settle=2); q.typ('notes'); time.sleep(2); q.press('ret', settle=8)
    q.typ('a'); q.key('meta_l', 'dot'); time.sleep(3); q.press('ret', settle=2); q.press('ret', settle=2)
    q.typ('pound'); time.sleep(2); q.press('ret', settle=2); q.press('esc', settle=3)
    q.shot('build/clips-3.ppm')
    im = np.asarray(Image.open('build/clips-3.ppm').convert('RGB')).astype(int)
    yellow = (im[:, :, 0] > 240) & (im[:, :, 1] > 170) & (im[:, :, 1] < 225) & (im[:, :, 2] < 90)
    check(yellow.sum() > 200, 'two emoji stand in Notes (%d yellow pixels)' % yellow.sum())
finally:
    q.close()
print('%d failed' % len(fails))
sys.exit(bool(fails))
