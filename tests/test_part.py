#!/usr/bin/env python3
"""Redrawing only what changed (shell/part.p, docs/DEPTH.md) in the simulator: every picture is the one that a desktop painted whole shows,
to the pixel, whatever happens on it; and a picture in which little changed is painted in few tiles.
Run: python3 tests/test_part.py"""
import os, random, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
import shot
from shotlib import Sc
if '--nobuild' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
ASSETS = open('build/assets.bin', 'rb').read()
N = 1920 * 1080 * 3 + 17
fails = 0
def case(ok, name):
    global fails
    print(('PASS' if ok else 'FAIL') + ' part, ' + name, flush=True); fails += not ok

def sim(cmds):
    p = subprocess.Popen(['build/neos-sim'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open('build/part.err', 'w'))
    import threading
    def feed():
        try: p.stdin.write(ASSETS + ('\n'.join(cmds) + '\n').encode()); p.stdin.close()
        except BrokenPipeError: pass
    threading.Thread(target=feed, daemon=True).start()
    return p
def same(name, cmds, every=1):
    """the pictures after the sign-in, painted both ways, side by side. In cmds an R is a picture; every n-th is compared"""
    out, k = [], 0
    for c in cmds:
        if c == 'R': k += 1
        out.append('S' if c == 'R' and k % every == 0 else c)
    a, b = sim(shot.login() + out), sim(['~ 0'] + shot.login() + out)
    bad, n = [], 0
    while True:
        x, y = a.stdout.read(N), b.stdout.read(N)
        if not x and not y: break
        if x != y: bad.append((n, sum(1 for i in range(17, N, 3) if x[i:i + 3] != y[i:i + 3]) if len(x) == len(y) and not bad else -1))
        n += 1
    ra, rb = a.wait(), b.wait()
    case(not bad and n and ra == 0 and rb == 0, '%s: %d pictures the same%s' % (name, n, '' if not bad else ', NOT: (picture, pixels) %s, ended %d %d' % (bad[:6], ra, rb)))
def tiles(cmds):
    p = sim(shot.login() + cmds); p.stdout.read(); p.wait()
    return [int(l[2:]) for l in open('build/part.err') if l.startswith('A ')]

TR = ['T', 'R']
def moving(x, y, dx, dy, n): return sum([['M %d %d' % (x + i * dx, y + i * dy), 'T', 'R'] for i in range(n)], [])
same('the empty desktop', TR * 12)
same('a window opens and is dragged', Sc().key(255, 0, 14).typ('files', 1).key(13, 0, 0).c + TR * 14 + Sc().key(27).c + ['R', 'M 700 126', 'T', 'D 700 126', 'T'] + moving(700, 126, 14, 6, 14) + ['U 882 204'] + TR * 8)
same('the pointer crosses windows, bars and controls', Sc().app('settings').t(10).app('task').c + moving(40, 20, 62, 35, 30) + moving(1900, 1050, -60, -2, 30))
same('Start opens and closes', Sc().app('task').key(255, 0, 0).c + TR * 14 + Sc().key(27, 0, 0).c + TR * 10)
same('menus', Sc().app('files').c + ['M 900 500', 'T', 'X 900 500'] + TR * 10 + moving(910, 510, 5, 12, 10) + ['K 27 0'] + TR * 8)
# dark, high contrast and the other lights come from Settings by word: whatever Start finds first for these is pressed
for w in ('dark mode', 'night light', 'high contrast', 'marble', 'lava clean'):
    same('"%s"' % w, Sc().app('files').key(255, 0, 14).typ(w, 1).key(13, 0, 0).c + TR * 16 + Sc().click(1100, 420, 0).c + TR * 8, 2)

# a hand that does anything at all, the same way each time
for seed in (1, 2, 3):
    r = random.Random(seed); c = Sc().app(r.choice(['files', 'calculator', 'settings', 'notes'])).c
    for _ in range(45):
        x, y, k = r.randrange(1920), r.choice([r.randrange(1080), r.randrange(50), 1040 + r.randrange(40)]), r.random()
        if k < .45: c += ['M %d %d' % (x, y), 'T', 'D %d %d' % (x, y), 'T', 'R', 'U %d %d' % (x, y)]
        elif k < .6: c += ['K %d 0' % r.choice([255, 27, 13, 9, 200, 201, 97, 101])]
        elif k < .7: c += ['M %d %d' % (x, y), 'X %d %d' % (x, y)]
        else: c += ['M %d %d' % (x, y)]
        c += TR * r.randrange(1, 5)
    same('anything at all, %d' % seed, c, 2)

t = tiles(Sc().app('files').t(30).c + ['R', 'R', 'R', 'R', '~ 3'])
case(t and t[0] < 900, 'a picture in which only the lamp moved paints %s of 2040 tiles' % t)
v = tiles(sum([['R', '~ 2'] for _ in range(6)], []))
case(v == [0] * 6, 'painted once more from its list a picture stays as it is')
sys.exit('%d failed' % fails if fails else 0)
