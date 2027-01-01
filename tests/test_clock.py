#!/usr/bin/env python3
"""Time on the screen is real time, whatever the processor's clock rate (boot/hw.p tsc_ms).
Boots NeBoot alone in QEMU on a fresh drive. On the screen that asks for a new password the caret turns on or off every 256 ms,
counted by the same clock every animation runs by. The test photographs the screen as fast as it can for some seconds and counts
how often the picture changed. Before 0.14 a millisecond was taken as 2^20 cycles of the processor's counter, so on a 2.8 GHz
machine the caret turned 2.7 times too often, and every spring, fade and film ran that much too fast.
Run: tests/test_clock.py [--built]   (about a minute; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/clock-disk.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
SECONDS, PIC = 8, 'build/clock.ppm'
q = Q(DISK)
try:
    q.wait_for('B', 1, 90); time.sleep(3)
    ok = False
    for go in range(3):
        shots, t0 = [], time.time()
        while time.time() - t0 < SECONDS:
            q.shot(PIC); shots.append((time.time() - t0, np.asarray(Image.open(PIC).convert('RGB'), dtype=np.int16)[::2, ::2]))
        took = shots[-1][0] - shots[0][0]
        # a photograph taken while the screen is being drawn shows a part of the change, and the next one the rest: changes less than
        # 100 ms after the last turn belong to it
        when = [t for (_, a), (t, b) in zip(shots, shots[1:]) if np.abs(a - b).max() > 24]
        turns = 0; last = -1
        for t in when:
            if t - last > 0.1: turns += 1; last = t
        every = took * 1000 / turns if turns else 0
        print('%d photographs in %.1f s, the caret turned %d times: every %d ms (256 by the clock)' % (len(shots), took, turns, every))
        # a photograph takes a while, so a turn can be missed but never invented: between 256 ms and half as often again is the
        # real clock. Fewer than six photographs a second miss too many turns to say anything, and the measurement is made again
        if len(shots) < SECONDS * 6: print('too few photographs to judge'); continue
        ok = 236 <= every <= 400
        break
    print(('PASS' if ok else 'FAIL') + ' the caret blinks in real time')
    sys.exit(0 if ok else 1)
finally:
    q.close()
    if os.path.exists(PIC): os.remove(PIC)
