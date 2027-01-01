#!/usr/bin/env python3
"""NeOS motion test (oP, Motion P-Type). Builds the Linux shell simulator, drives it with scripted input and looks at the frames:
  - a window that opens, closes, minimises, restores, snaps or maximises goes through intermediate frames (nothing jumps),
    each one closer to the settled frame than the one before (a spring may overshoot, so the check is on the first half),
  - a change of stage (setup -> login -> desktop) fades from the old frame to the new one,
  - the settled frames are exactly what the shell drew before motion existed (nothing is left half-faded).
The simulator's clock is 33 ms per tick, so the run is the same every time.   Run: tests/test_motion.py"""
import os, subprocess, sys
import numpy as np
from PIL import Image
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
HEAD = open('tests/script_wm.txt').read().splitlines()[:13]      # setup, login, desktop
HEAD.insert(7, 'K 49 0')      # the guide's look page: key 1 stops the live wallpaper, which would otherwise change every frame
HEAD.append('P 42 1')         # no tiles: the clock's hand would change every frame
OPEN_APP2 = ['M 1039 1042', 'D 1039 1042', 'U 1039 1042']           # pinned app 2
fails, ok = [], 0
def check(name, cond):
    global ok
    print(('PASS ' if cond else 'FAIL ') + name)
    if cond: ok += 1
    else: fails.append(name)

def run(script):
    sc = '\n'.join(script) + '\n'
    r = subprocess.run(['./build/neos-sim'], input=open('build/assets.bin', 'rb').read() + sc.encode(), capture_output=True)
    d, sz, i, out = r.stdout, 17 + 1920 * 1080 * 3, 0, []
    while i + sz <= len(d):
        out.append(np.asarray(Image.frombytes('RGB', (1920, 1080), d[i + 17:i + sz]), dtype=np.int16)[::4, ::4]); i += sz
    return out
def dist(a, b): return float(np.abs(a - b).mean())
def steps(gaps): return sum((['T'] * (g - 1) + ['S'] for g in gaps), [])

# ---- window open: S (before), click, frames after 1 2 3 5 8 14 ticks, settled
gaps = [1, 1, 1, 2, 3, 6, 40]
fr = run(HEAD + ['T'] * 15 + ['S'] + OPEN_APP2 + steps(gaps))
before, f = fr[0], fr[1:]
final = f[-1]
d = [dist(x, final) for x in f]
check('open: first frame is not the final one (it is mid-motion)', d[0] > 0.05)
check('open: distance to the settled frame shrinks over the first half', all(a >= b - 1e-6 for a, b in zip(d[:4], d[1:5])))
check('open: settles exactly (last two frames identical)', dist(f[-1], f[-2]) == 0)
check('open: the window actually appeared', dist(final, before) > 0.5)

# ---- close: the window fades, then is gone
fr = run(HEAD + ['T'] * 40 + ['S'] + OPEN_APP2 + ['T'] * 40 + ['S', 'K 204 2'] + steps([1, 1, 2, 3, 40]))
base, opened, f = fr[0], fr[1], fr[2:]
d = [dist(x, f[-1]) for x in f]
check('close: frames in between (not an instant removal)', 0.05 < dist(f[0], f[-1]) and d[0] > d[1] > d[2])
check('close: the window is really gone at the end', dist(f[-1], opened) > 0.5)

# ---- minimise and restore through the taskbar
# (pictures are made while it opens, as on a real desktop: what fades in counts from the first picture it is in)
fr = run(HEAD + ['T'] * 40 + ['S'] + OPEN_APP2 + ['T', 'R'] * 20 + ['S', 'K 203 1'] + steps([1, 1, 2, 3, 40]) + OPEN_APP2 + steps([1, 1, 2, 3, 40]))
shown = fr[1]
mn = fr[2:7]; rs = fr[7:]
check('minimise: sinks away through intermediate frames', dist(mn[0], mn[-1]) > 0.05 and dist(mn[0], mn[1]) > 0)
# measured where the window stands (what the window changed against the desktop before it): the soda beside it moves on meanwhile
win = np.abs(shown - fr[0]).max(-1) > 8
check('restore: comes back to exactly the frame it left', win.mean() > 0.02 and float(np.abs(rs[-1] - shown)[win].mean()) < 0.2)
check('restore: through intermediate frames', dist(rs[0], rs[-1]) > 0.05)

# ---- snap to a half and back: geometry moves on a spring
fr = run(HEAD + ['T'] * 40 + ['S'] + OPEN_APP2 + ['T'] * 40 + ['S', 'K 200 1'] + steps([1, 1, 1, 2, 3, 5, 30, 40]))
f = fr[2:]
d = [dist(x, f[-1]) for x in f]
check('snap: several frames between the old and the new geometry', sum(1 for x in d if x > 0.2) >= 3)
check('snap: settles exactly', dist(f[-1], f[-2]) == 0)

# ---- stage change: setup -> login -> desktop fades
fr = run(['S'] + HEAD + steps([1, 1, 2, 4, 8, 40, 40]))      # the desktop's bars and windows go on arriving after the fade (shell/flow.p)
old, f = fr[0], fr[1:]
d = [dist(x, f[-1]) for x in f]
check('stage: first frame after the change is still (mostly) the old one', dist(f[0], old) < dist(f[0], f[-1]))
check('stage: fades towards the new frame', d[0] > d[1] > d[2] > d[3])
check('stage: ends on the new frame', d[-2] == 0)

# ---- liquid: marble gold and lava clean move like water under the pointer, and hold still when the liquid is off
PICK = {'lava clean': 0, 'marble gold': 2}      # the wallpaper, set as the Personalise panel sets it (S_THEME)
for name, x in PICK.items():
    live = [l for l in HEAD if l != 'K 49 0']
    pick = [f'P 17 {x}'] + ['T', 'R'] * 16
    stroke = sum((['R', f'M {900 + k * 40} {600 + k % 5 * 30}', 'T'] for k in range(16)), []) + ['R', 'M 1800 1000', 'T']      # and the pointer leaves the water looked at
    a, b = run(live + pick + ['S'] + stroke + ['S'])
    water = (slice(130, 230), slice(200, 440))
    check(f'liquid: {name} ripples where the pointer passes', dist(a[water], b[water]) > 0.3)
    a, b = run(HEAD + pick + ['S'] + stroke + ['S'])
    check(f'liquid: {name} holds still with the liquid off', dist(a[water], b[water]) < 0.05)

print(f'motion: {ok} checks passed' if not fails else f'FAILED: {fails}')
sys.exit(1 if fails else 0)
