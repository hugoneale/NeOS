#!/usr/bin/env python3
"""Screen sizes: every size in Settings > System draws a frame of that size, and the bars stay where the pointer finds them
(the pinned apps bottom left, System controls from the gear bottom right). Run: python3 tests/test_layout.py  (build the simulator first)"""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
import shot
from shotlib import Sc

SIZES = [(1600, 900, 639), (1360, 768, 787), (1280, 720, 935)]   # width, height, x of the button in Settings
fails = 0
def check(name, cond):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name)
    fails += not cond

for k, (w, h, bx) in enumerate(SIZES):
    s = Sc().app('sett').t(10).click(bx, 440).t(30)
    s.check(13, 18, k + 1)
    s.key(204, 2, 20).click(max(10, min(96, (w - 1240) // 7)) + 31, h - 32).t(20).check(6, 2, 1)     # close Settings, open Files from the bottom bar
    s.c += ['T', 'R', 'S']
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    out = p.stdout
    fits = len(out) == 17 + w * h * 3 and out[:17] == b'P6\n%04d %04d\n255\n' % (w, h)
    check(f'{w} x {h}: the desktop draws at this size and the pinned Files icon opens Files', p.returncode == 0 and fits)

print('layout: all passed' if not fails else f'layout: {fails} failed')
sys.exit(1 if fails else 0)
