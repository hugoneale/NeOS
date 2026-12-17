#!/usr/bin/env python3
"""NeBoot screen changes cross-fade (oP). Boots the real kernel in QEMU on a fresh drive, sets a password, and watches the screen
while NeSecure moves on to the next screen: between the old frame and the new one there must be intermediate frames, each
closer to the new frame than the one before.  Under QEMU's software emulation a frame takes a while, so NeBoot stretches the
fade until it shows several frames; on real hardware it is 340 ms.  Run: tests/test_boot_motion.py"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/motion-disk.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
q = Q(DISK)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ('NeOS-Quantum-2026'); q.press('ret')
    q.wait_for('C', 1, 90)
    frames, t0 = [], time.time()
    while time.time() - t0 < 6:
        p = '/tmp/boot_motion.ppm'; q.shot(p)
        frames.append(np.asarray(Image.open(p).convert('RGB'), dtype=np.int16)[::8, ::8])
    final = frames[-1]
    d = [float(np.abs(f - final).mean()) for f in frames]
    start = next(i for i, x in enumerate(d) if x < d[0] - 1e-6)           # first change after the old frame
    mid = [x for x in d[start - 1:] if 0.02 < x < d[0] * 0.95]
    ok = len(mid) >= 1 and all(a >= b - 0.05 for a, b in zip(d[start - 1:], d[start:]))   # 0.05: the blinking caret and cursor jitter once the fade is over
    print([round(x,2) for x in d[start-1:]]); print(('PASS' if ok else 'FAIL') + f' boot screen change cross-fades ({len(mid)} intermediate frame(s); distance to the new frame {d[0]:.2f} -> {[round(x, 2) for x in d[start - 1:start + 5]]})')
    sys.exit(0 if ok else 1)
finally:
    q.close()
