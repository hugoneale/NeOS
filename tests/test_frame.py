#!/usr/bin/env python3
"""Frame time of the desktop at 1920 x 1080 in the simulator, with a budget: a press has to be answered well inside 100 ms
on a desktop-class machine. The budget here leaves room for a slow CI runner; the measured times are printed to the log.
Run: python3 tests/test_frame.py  (build the simulator first)"""
import os, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
import shot
from shotlib import Sc

FRAMES, BUDGET_MS = 100, 300

def run(cmds, n):
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + cmds + ['R'] * n) + '\n').encode()
    t = time.time()
    subprocess.run(['build/neos-sim'], input=data, capture_output=True, check=True)
    return time.time() - t

fails = 0
for name, cmds in (('empty desktop', []), ('Files open', Sc().app('files').t(10).c)):
    ms = (run(cmds, FRAMES + 1) - run(cmds, 1)) * 1000 / FRAMES
    ok = ms < BUDGET_MS
    print('%s frame, %s: %.0f ms (budget %d)' % ('PASS' if ok else 'FAIL', name, ms, BUDGET_MS))
    fails += not ok
print('frame: all passed' if not fails else 'frame: %d failed' % fails)
sys.exit(1 if fails else 0)
