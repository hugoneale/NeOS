#!/usr/bin/env python3
"""A game in the simulator: Lantern (pkg/lantern) inside the real desktop, driven by keys (docs/GAMES.md).
  it opens with a picture, starts, and the arrow keys push the light each their own way
  F fills the screen with the game's picture alone; a click there presses nothing of the desktop; Esc gives the window back
  the Windows key and Alt+Tab end full screen, and so does closing the window
  afterwards the desktop is painted as it was
Controllers, sound and the kernel's part are in tests/test_games_image.py.   Run: python3 tests/test_lantern.py [--built]"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
LEFT, RIGHT, UP, DOWN = 200, 201, 202, 203
def script(name, s, n):
    """run a script of its own simulator; its pictures"""
    p = 'build/games-sim-%s-' % name
    for i in range(n):
        if os.path.exists('%s%d.png' % (p, i)): os.remove('%s%d.png' % (p, i))
    rc = s.run(p)
    ok = all(os.path.exists('%s%d.png' % (p, i)) for i in range(n))
    return rc == 0 and ok, [np.asarray(Image.open('%s%d.png' % (p, i)).convert('RGB'), dtype=np.int16) for i in range(n)] if ok else None
def light(a):
    m = np.abs(a - np.array([255, 246, 220])).max(2) < 6; m[960:] = False; m[:64] = False
    y, x = np.nonzero(m)
    return (float(np.median(x)), float(np.median(y))) if len(x) > 20 else None
def full(a):
    c = [a[4, 4], a[4, -5], a[-5, 4], a[-5, -5], a[1050, 960], a[24, 300]]
    return sum(bool(p[2] >= p[0] and p.max() < 90) for p in c) >= 4
# for its first second the light flickers: nothing can hurt it yet
def start(): return Sc().app('lantern').t(4).key(32).t(36)
def push(k): return start().shot().key(k).key(k).t(4).shot()
jobs = {
    'left': (push(LEFT), 2), 'right': (push(RIGHT), 2), 'up': (push(UP), 2), 'down': (push(DOWN), 2),
    # f, a click where the dock's first icon was, Esc
    'esc': (start().key(ord('f')).t(2).shot().click(128, 1040).t(4).shot().key(27).t(4).shot(), 3),
    'super': (start().key(ord('f')).t(2).shot().key(255).t(12).shot(), 2),
    'alttab': (start().key(ord('f')).t(2).shot().key(9, 2).key(254).t(12).shot(), 2),
}
with ThreadPoolExecutor(4) as ex:
    r = dict(zip(jobs, ex.map(lambda k: script(k, *jobs[k]), jobs)))
check(all(ok for ok, _ in r.values()), 'every script ran to its end (%s)' % ', '.join(k for k, v in r.items() if not v[0]))
if not all(p is not None for _, p in r.values()): sys.exit(1)
for k, ax, d in (('left', 0, -1), ('right', 0, 1), ('up', 1, -1), ('down', 1, 1)):
    a, b = (light(p) for p in r[k][1])
    check(a and b and (b[ax] - a[ax]) * d > 5 and abs(b[1 - ax] - a[1 - ax]) < 3, 'the %s arrow pushes the light that way and no other (%s, %s)' % (k, a, b))
a, b, c = r['esc'][1]
check(full(a) and int((a[40:88, 700:1220].min(2) > 225).sum()) > 200, 'F fills the screen and the way out is written on it')
check(full(b), 'a click there reaches nothing of the desktop')
check(not full(c) and light(c) is not None, 'Esc gives the window back')
check(full(r['super'][1][0]) and not full(r['super'][1][1]), 'the Windows key ends full screen')
check(full(r['alttab'][1][0]) and not full(r['alttab'][1][1]), 'Alt+Tab ends full screen')
print('games: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
sys.exit(1 if fails else 0)
