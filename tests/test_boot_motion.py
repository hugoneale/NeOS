#!/usr/bin/env python3
"""NeBoot screen changes cross-fade (oP). Boots the real kernel in QEMU on a fresh drive, types a new password, and watches the
screen from before Enter is pressed: between the old frame and the new one there must be frames in between, each closer to the
new frame than the one before. On real hardware the fade is 340 ms. Where a whole round of NeBoot takes long (an emulator
without the host's processor), NeBoot stretches it to six rounds (xfade_pace, shell/motion.p).
The blinking caret of the new screen is 0.02 away from it and does not count as a frame in between.
Run: tests/test_boot_motion.py"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/motion-disk.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PIC = 'build/boot-motion.ppm'
def grab(q):
    """one picture of the screen, every eighth point of it. Read as it is written (a PPM is a short header and the points), because
    on a fast machine the whole fade lasts a few tenths of a second and every picture counts"""
    q.shot(PIC); b = open(PIC, 'rb').read()
    kind, w, h, top = b.split(None, 4)[:4]; at = len(b) - int(w) * int(h) * 3
    return np.frombuffer(b, np.uint8, offset=at).reshape(int(h), int(w), 3)[::8, ::8].astype(np.int16)
q = Q(DISK)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ('NeOS-Quantum-2026')
    # the old screen, then Enter, then pictures as fast as the emulator hands them over. Waiting for the machine to say that it
    # took the key, or that the next screen is there, costs a tenth of a second: on a fast machine the fade is half over by then
    frames = [grab(q)]
    q.key('ret'); t0 = time.time()
    while time.time() - t0 < 8:
        frames.append(grab(q))
        if time.time() - t0 > 1.5: time.sleep(0.1)
    q.wait_for('C', 1, 30)
    final = frames[-1]
    d = [float(np.abs(f - final).mean()) for f in frames]
    start = next((i for i, x in enumerate(d) if x < d[0] - 1e-6), 0)     # first change after the old frame
    mid = [x for x in d[start - 1:] if 0.05 < x < d[0] * 0.95] if start else []
    ok = len(mid) >= 1 and all(a >= b - 0.05 for a, b in zip(d[start - 1:], d[start:]))   # 0.05: the blinking caret and cursor jitter once the fade is over
    seen = [round(x, 2) for x in d[max(start - 1, 0):]][:24]
    print(('PASS' if ok else 'FAIL') + f' boot screen change cross-fades ({len(mid)} intermediate frame(s) among {len(frames)} pictures; distance to the new frame {d[0]:.2f} -> {seen})')
    sys.exit(0 if ok else 1)
finally:
    q.close()
    if os.path.exists(PIC): os.remove(PIC)
