#!/usr/bin/env python3
"""The scene (shell/scene.p, docs/DEPTH.md) in the simulator: the lamp is worked out anew only as often as it can be seen and the
machine allows, a window in the hand floats higher, and the governor gives levels away and takes them back.
Run: python3 tests/test_scene.py"""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
import shot
from shotlib import Sc
from PIL import Image, ImageChops

LEVEL, MADE, BACK, SEEN = 1, 12, 13, 14
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
ASSETS = open('build/assets.bin', 'rb').read()

def read(cmds, what, cell, top=4000):
    """the value of 'E what cell' after cmds: every candidate but the right one fails, and the last one always does"""
    pre = shot.login() + cmds
    cand = list(range(top)) + [999999999]
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(pre + ['E %d %d %d' % (what, cell, v) for v in cand]) + '\n').encode(), capture_output=True)
    bad = {int(l[1:]) for l in p.stderr.decode().split() if l[:1] == 'F' and l[1:].isdigit()}
    first = max(bad) - len(cand) + 1
    ok = [v for i, v in enumerate(cand) if first + i not in bad]
    assert len(ok) == 1, 'no single value for E %d %d: %s' % (what, cell, ok[:5])
    return ok[0]

fails = 0
def case(name, ok, note=''):
    global fails
    print('%s scene, %s%s' % ('PASS' if ok else 'FAIL', name, ' (%s)' % note if note else ''))
    fails += not ok

def made(cmds, frames):
    """pictures of the lamp made, and laid back, in the given frames after cmds"""
    a, b = read(cmds, 24, MADE), read(cmds, 24, BACK)
    return read(cmds + frames, 24, MADE) - a, read(cmds + frames, 24, BACK) - b

R = lambda n: ['R'] * n
rest = R(20)
m, b = made(rest, R(40))
case('at rest every frame has a new picture of the lamp', read(rest, 24, SEEN) == 1 and m == 40 and b == 0, '%d made, %d laid back in 40' % (m, b))

full = Sc().app('files').t(10).key(27).key(202, 4, 2).c + R(60)
m, b = made(full, R(40))
case('behind a window that fills the screen the lamp is out of sight', read(full, 24, SEEN) == 0)
case('... and gets a few pictures a second', 3 <= m <= 6 and m + b == 40, '%d made, %d laid back in 40' % (m, b))
back = full + Sc().key(203, 4, 2).c + R(60)
m, b = made(back, R(20))
case('... and all of them again when the window is small again', read(back, 24, SEEN) == 1 and m == 20, '%d made in 20' % m)

hold = Sc().app('files').t(10).key(27).c + R(30) + ['M 700 126', 'T', 'D 700 126', 'T']      # the Files title bar, beside its tab and the + for another
moves = []
for i in range(1, 25): moves += ['M %d %d' % (700 + i * 10, 126 + i * 5), 'R']
m, b = made(hold, moves)
case('while a window is dragged the lamp waits for it', 6 <= m <= 10, '%d made, %d laid back in 24' % (m, b))
win = read(hold, 8, 0)
z0, z1 = read(hold, 25, win), read(hold + moves, 25, win)
case('a window in the hand floats higher', z0 <= 48 and z1 >= 76, 'height %d, then %d sixteenths' % (z0, z1))
z2 = read(hold + moves + ['U 940 246'] + R(40), 25, win)
case('... and comes down when it is let go', z2 == 48, 'height %d' % z2)

case('the level starts at the top', read(rest, 24, LEVEL) == 3)
case('slow frames take a level away', read(rest + ['Z 50 30'], 24, LEVEL) == 2)
case('... one at a time, down to the last', read(rest + ['Z 50 200'], 24, LEVEL) == 0)
case('a few slow frames change nothing', read(rest + ['Z 50 10', 'Z 30 50'], 24, LEVEL) == 3)
case('a long quick stretch gives a level back', read(rest + ['Z 50 200', 'Z 10 260'], 24, LEVEL) == 1)
case('a level that is lost again at once is not tried again so soon', read(rest + ['Z 50 200', 'Z 10 260', 'Z 50 40', 'Z 10 260'], 24, LEVEL) == 0)
case('... but is tried again', read(rest + ['Z 50 200', 'Z 10 260', 'Z 50 40', 'Z 10 500'], 24, LEVEL) == 1)
low = rest + ['Z 0 1'] + R(4)
m, b = made(low, R(48))
case('at the lowest level the lamp is nearly still', read(low, 24, LEVEL) == 0 and 3 <= m <= 5, '%d made in 48' % m)
case('the level can be given back to the machine', read(low + ['Z 0 0', 'Z 10 300'], 24, LEVEL) == 1)

# a picture that is laid back is the picture that was made
def frames(cmds, n):
    data = ASSETS + ('\n'.join(shot.login() + cmds + ['S'] * n) + '\n').encode()
    out = subprocess.run(['build/neos-sim'], input=data, capture_output=True).stdout
    size = len(out) // n
    return [Image.frombytes('RGB', (1920, 1080), out[i * size + size - 1920 * 1080 * 3:(i + 1) * size]) for i in range(n)]
f = frames(low + R(13), 14)
def changed(a, b):
    box = (500, 300, 1400, 900)
    h = ImageChops.difference(a.crop(box), b.crop(box)).convert('L').point(lambda v: 255 if v > 8 else 0).histogram()
    return h[255] * 100.0 / (900 * 600)
same = min(changed(f[i], f[i + 1]) for i in range(13))
moved = max(changed(f[i], f[i + 1]) for i in range(13))
case('between two pictures the lamp stands still, and then it moves on', same < 0.02 and moved > .05, 'least %.2f%% and most %.2f%% of the lamp changed between frames' % (same, moved))

print('scene: all passed' if not fails else 'scene: %d failed' % fails)
sys.exit(1 if fails else 0)
