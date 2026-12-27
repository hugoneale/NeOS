#!/usr/bin/env python3
"""The Soda Fluid background in the simulator (shell/soda.p, docs/GPU.md): a pale room, coral soda in the glass, and it moves.
Run: python3 tests/test_soda.py"""
import io, os, subprocess, sys
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tools')
import shot
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
fails = 0
def case(name, ok, note=''):
    global fails
    print('%s soda, %s%s' % ('PASS' if ok else 'FAIL', name, ' (%s)' % note if note else '')); fails += not ok
def frames(cmds):
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + cmds) + '\n').encode()
    out = subprocess.run(['build/neos-sim'], input=data, capture_output=True, check=True).stdout; got, i, sz = [], 0, 1920 * 1080 * 3
    while i < len(out):
        p = out[i:i + 20].split(b'\n', 3); h = len(p[0]) + len(p[1]) + len(p[2]) + 3
        got.append(np.frombuffer(out, np.uint8, sz, i + h).reshape(1080, 1920, 3).astype(int)); i += h + sz
    return got
a, b = frames(['M 300 900'] + ['R'] * 40 + ['S'] + ['R'] * 90 + ['S'])
room = a[300:500, 1700:1900].reshape(-1, 3).mean(0)
case('the room is pale and a little rose', room.min() > 200 and room[0] > room[2] + 5, 'red %d green %d blue %d' % tuple(room))
mid = a[280:1000, 400:1900]; soda = (mid[..., 0] - mid[..., 1] > 70) & (mid[..., 0] > 200)
case('coral soda lies in the glass', .04 < soda.mean() < .45, '%.1f%% of the middle of the screen' % (soda.mean() * 100))
moved = (np.abs(a - b).max(-1) > 24)[280:1000, 400:1900].mean()
case('it moves: three seconds on, part of the picture is another', moved > .01, '%.1f%% of the pixels' % (moved * 100))
edge = a[:, :2].reshape(-1, 3).mean(0), a[:, -2:].reshape(-1, 3).mean(0)
case('no dark seam at the sides of the screen', min(edge[0].min(), edge[1].min()) > 150)
print('soda: all passed' if not fails else 'soda: %d failed' % fails); sys.exit(fails > 0)
