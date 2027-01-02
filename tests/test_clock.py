#!/usr/bin/env python3
"""Time on the screen is real time, whatever the processor's clock rate and whichever clocks the PC has (boot/clock.p).
Boots NeBoot alone in QEMU on a fresh drive, three times at once. On the screen that asks for a new password the caret turns on or
off every 256 ms, counted by the same clock every animation runs by. The test photographs the screen as fast as it can for some
seconds and counts how often the picture changed.
  chip      a PC with the old timer chip
  nochip    that chip switched off, as on newer laptops. Until 0.17 a millisecond was then taken as 2^20 cycles, so on a 2.8 GHz
            machine everything on the screen ran 2.7 times too fast
  wrong     the measurement at the start is three times too fast on purpose: NeOS notices by the battery clock and corrects itself
Run: tests/test_clock.py [--built] [chip|nochip|wrong ...]   (about a minute; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
SECONDS = 8
NOCHIP = ('-machine', 'pc,pit=off')
CASES = {'chip': ('build/neboot.bin', (), 3), 'nochip': ('build/neboot.bin', NOCHIP, 3), 'wrong': ('build/neboot-wrong.bin', NOCHIP, 30)}

def build_wrong():
    src = open('boot/clock.p').read()
    bad = src.replace('  st64 c 1 r\n  st64 c 4 from\n', '  r = udiv r 3\n  st64 c 1 r\n  st64 c 4 from\n')
    assert bad != src, 'the place where boot/clock.p keeps its measurement has changed'
    open('build/clock_wrong.p', 'w').write(bad)
    subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, CLOCK='build/clock_wrong.p', OUT='build/neboot-wrong.bin'))

def count(q, pic):
    """milliseconds from one turn of the caret to the next, or None when there were too few photographs to say"""
    shots, t0 = [], time.time()
    while time.time() - t0 < SECONDS:
        q.shot(pic); shots.append((time.time() - t0, np.asarray(Image.open(pic).convert('RGB'), dtype=np.int16)[::2, ::2]))
    took = shots[-1][0] - shots[0][0]
    # a photograph taken while the screen is being drawn shows a part of the change, and the next one the rest: changes less than
    # 60 ms after the last turn belong to it
    when = [t for (_, a), (t, b) in zip(shots, shots[1:]) if np.abs(a - b).max() > 24]
    turns = 0; last = -1
    for t in when:
        if t - last > 0.06: turns += 1; last = t
    every = took * 1000 / turns if turns else 0
    said = '%d photographs in %.1f s, the caret turned %d times: every %d ms (256 by the clock)' % (len(shots), took, turns, every)
    return (every if len(shots) >= SECONDS * 6 else None), said

def run(name):
    kernel, extra, settle = CASES[name]
    disk, pic, out = 'build/clock-%s.img' % name, 'build/clock-%s.ppm' % name, []
    subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
    q = Q(disk, kernel=kernel, sock='/tmp/clock-%s-%d.sock' % (name, os.getpid()), log='/tmp/clock-%s-%d.log' % (name, os.getpid()), extra=extra)
    ok = False
    try:
        q.wait_for('B', 1, 90); time.sleep(settle)
        for go in range(3):
            every, said = count(q, pic); out.append(said)
            if every is None: out.append('too few photographs to judge'); continue
            # a photograph takes a while, so a turn can be missed but never invented: between 256 ms and half as often again is
            # the real clock
            ok = 236 <= every <= 400
            break
    finally:
        q.close()
        for f in (pic, disk):
            if os.path.exists(f): os.remove(f)
    print('\n'.join('%s: %s' % (name, l) for l in out) + '\n%s %s: the caret blinks in real time' % ('PASS' if ok else 'FAIL', name), flush=True)
    return ok

if '--built' not in sys.argv: subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL)
names = [a for a in sys.argv[1:] if a in CASES] or list(CASES)
if 'wrong' in names: build_wrong()
with ThreadPoolExecutor(3) as ex: done = list(ex.map(run, names))
sys.exit(0 if all(done) else 1)
