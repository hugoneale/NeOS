#!/usr/bin/env python3
"""The mouse pointer never leaves the screen while the picture under it is redrawn (boot/cursor.p, cur_gap).
Boots NeBoot alone in QEMU, puts the pointer on the field for the new password and types: every key and every turn of the caret
redraws the field. The test photographs the screen as fast as it can and looks at the middle of the pointer in each photograph.
Until 0.17 the field was written over the pointer first and the pointer painted back after, and on a real screen it flickered.
Run: tests/test_pointer.py [--built]   (half a minute; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, threading, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, PIC, SECONDS = 'build/pointer-disk.img', 'build/pointer.ppm', 15
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
q = Q(DISK)
def look():
    q.shot(PIC); return np.asarray(Image.open(PIC).convert('RGB'), dtype=np.int16)
def move(dx, dy): q.cmd('human-monitor-command', **{'command-line': 'mouse_move %d %d' % (dx, dy)})
try:
    q.wait_for('B', 1, 90); time.sleep(3)
    for _ in range(3): q.key('a'); time.sleep(0.2)
    # where the picture changes while typing is the field; the pointer then goes there step by step
    a = look(); q.key('b'); time.sleep(0.5); b = look()
    ys, xs = np.where(np.abs(a - b).max(2) > 24); fx, fy = int(np.median(xs)), int(np.median(ys))
    move(1, 0); time.sleep(0.5)
    def pointer():
        """the pointer's place: what moves when it is pushed"""
        a = look(); move(40, 0); time.sleep(0.3); b = look(); ys, xs = np.where(np.abs(a - b).max(2) > 60)
        far = [(x, y) for x, y in zip(xs, ys) if abs(y - fy) > 60 or abs(x - fx) > 400] or list(zip(xs, ys))
        return max(x for x, _ in far) - 20, min(y for _, y in far)
    px, py = pointer()
    print('field at %d, %d; pointer at %d, %d' % (fx, fy, px, py))
    for _ in range(60):
        dx, dy = fx + 150 - px, fy - 10 - py
        if abs(dx) < 2 and abs(dy) < 2: break
        sx, sy = max(-60, min(60, dx)), max(-60, min(60, dy)); move(sx, sy); px += sx; py += sy; time.sleep(0.03)
    time.sleep(0.5)
    with_it = look(); Image.fromarray(with_it.astype('uint8')).save('build/pointer.png')
    move(0, 200); time.sleep(0.5); without = look(); move(0, -200); time.sleep(0.5)
    d = np.abs(with_it - without).max(2); d[:, :fx + 60] = 0; d[fy + 90:] = 0
    ys, xs = np.where(d > 90)
    assert len(ys) > 40, 'the pointer is not on the field'
    ink = with_it[ys, xs]; end = [False]
    def typing():
        while not end[0]: q.key('c'); time.sleep(0.05); q.key('backspace'); time.sleep(0.05)
    th = threading.Thread(target=typing); th.start()
    n = gone = 0; t0 = time.time()
    while time.time() - t0 < SECONDS:
        p = look()[ys, xs]; n += 1
        if (np.abs(p - ink).max(1) > 40).mean() > 0.2: gone += 1
    end[0] = True; th.join()
    ok = n > 100 and gone == 0
    print('%d photographs while the field was redrawn, the pointer was missing or torn in %d' % (n, gone))
    print(('PASS' if ok else 'FAIL') + ' the pointer stays on the screen')
    sys.exit(0 if ok else 1)
finally:
    q.close()
    for f in (PIC, DISK):
        if os.path.exists(f): os.remove(f)
