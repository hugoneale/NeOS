#!/usr/bin/env python3
"""Screen sizes: every size in Settings > System draws a frame of that size, and the bars stay where the pointer finds them
(the pinned apps bottom left, System controls from the gear bottom right). Run: python3 tests/test_layout.py  (build the simulator first)"""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
import shot
from shotlib import Sc

SIZES = [(1600, 900, 969), (1360, 768, 1086), (1280, 720, 1203)]   # width, height, x of the button in Settings, System, Display
fails = 0
def check(name, cond):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name)
    fails += not cond

for k, (w, h, bx) in enumerate(SIZES):
    s = Sc().app('sett').t(10); s.c += ['O 16'] + ['T', 'R'] * 3
    for _ in range(8): s.key(203, 0, 1)                # down to Screen size
    s.c += ['R']; s.click(bx, 244).t(30)
    s.check(13, 18, k + 1)
    s.key(204, 2, 20).click(max(10, min(96, (w - 1240) // 7)) + 31, h - 32).t(20).check(6, 2, 1)     # close Settings, open Files from the bottom bar
    s.c += ['T', 'R', 'S']
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    out = p.stdout
    fits = len(out) == 17 + w * h * 3 and out[:17] == b'P6\n%04d %04d\n255\n' % (w, h)
    check(f'{w} x {h}: the desktop draws at this size and the pinned Files icon opens Files', p.returncode == 0 and fits)

# a smaller screen shows the middle of the 1920 x 1080 wallpaper, not a torn or shifted one (P 18: the screen size, P 17: the wallpaper)
def wall(size, theme):
    w, h = ((1920, 1080, 0), *SIZES)[size][:2]
    c = [f'P 17 {theme}'] + shot.login() + ['M 1257 355', 'T', 'D 1257 355', 'T', 'U 1257 355'] + ['T'] * 30 + [f'P 18 {size}'] + ['T', 'R'] * 20 + ['S']      # Getting Started, in the middle, is closed first
    out = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(c) + '\n').encode(), capture_output=True).stdout
    px, x, y = out[-w * h * 3:], 1100 - (1920 - w) // 2, 500 - (1080 - h) // 2
    return b''.join(px[(r * w + x) * 3:(r * w + x + 100) * 3] for r in range(y, y + 100))
for theme, what in enumerate(('clean', 'lava', 'marble')):
    full = wall(0, theme)
    for k, (w, h, _) in enumerate(SIZES):
        got = wall(k + 1, theme)
        off = sum(abs(a - b) for a, b in zip(full, got)) / len(full)
        check(f'{w} x {h}: the {what} wallpaper is the middle of the large one (off by {off:.2f})', off < 2)

print('layout: all passed' if not fails else f'layout: {fails} failed')
sys.exit(1 if fails else 0)
