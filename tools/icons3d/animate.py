"""Moving versions of the icons: h is how far the pointer-over reaction has gone (0 still .. 1 held), a the phase of the active loop (0..1), on says the loop runs."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import *
from icons import P, W, gear_pts, spark_pts
def M(c, **k): return mat(c, **k)
S = lambda a: math.sin(2 * math.pi * a)

def files(h, a, on):
    l, m, d = P['amber']
    if on: h = .7
    bob = .05 * S(a) if on else 0
    rbox(0, .16, .0, 1.75, .14, 1.25, .1, M(d)); rbox(-.5, .16, .66, .75, .14, .3, .1, M(d))
    rbox(.02, .04, .12 + .2 * h + bob, 1.5, .04, 1.1, .03, M(W), rot=(-3, 0, 0))
    if on: rbox(-.1, -.02, .0 + .12 * h - bob, 1.4, .04, 1.1, .03, M('#FFF1DF'), rot=(-5, 0, 0))
    o = rbox(0, 0, .54, 1.8, .16, 1.08, .1, M(m)); group([o], rot=(-9 - 24 * h, 0, 0), loc=(0, -.12, -.66))
def settings(h, a, on):
    l, m, d = P['slate']
    ang = 45 * (a if on else h)
    shape([gear_pts(), circle(.34)], .34, .05, M(m, rough=.3), rot=(90, ang, 0))
    shape([circle(.56), circle(.34)], .1, .04, M(d), y=-.2)
    if on or h > 0: ball(.42 * math.cos(math.radians(-ang * 8 + 90)), -.27, .42 * math.sin(math.radians(-ang * 8 + 90)), .05, M(W))
def vega(h, a, on):
    l, m, d = P['violet']
    s1 = 1 + .09 * h + (.05 * S(a) if on else 0)
    s2 = 1 + .35 * h + (.25 * S(a + .25) if on else 0)
    r2 = 90 * a if on else 45 * h
    shape([spark_pts(.95)], .26, .09, M(m, rough=.28, coat=.6), x=-.16, z=-.14, scale=s1)
    shape([spark_pts(.42)], .16, .05, M(l, rough=.28, coat=.6), x=.7, y=-.1, z=.7, scale=s2, rot=(90, r2, 0))
    t = 2 * math.pi * a if on else 0
    ball(.72 + (.12 * math.cos(t) - .12 if on else 0), -.05, -.7 + (.12 * math.sin(t) if on else .1 * h), .09 * (1 + .4 * h), M(d))
def rocket(h, a, on):
    if on: h = 1
    fl = 1 + .7 * h + (.25 * S(2 * a) if on else 0)
    o = [ball(0, 0, 0, 1, M(W, rough=.3, coat=.6), scale=(.44, .44, .92)),
         cyl(0, 0, .82, .3, .5, M(P['rose'][1]), rot=(0, 0, 0), bevel=.03, r2=.04),
         ball(0, -.4, .2, .15, M(P['blue'][1], rough=.2, coat=.8)), torus(0, -.36, .2, .17, .045, M(P['slate'][2]), rot=(90, 0, 0)),
         shape([[(-.3, -.2), (-.72, -.75), (-.3, -.62)]], .12, .04, M(P['rose'][2]), z=-.1, smooth=1),
         shape([[(.3, -.2), (.72, -.75), (.3, -.62)]], .12, .04, M(P['rose'][2]), z=-.1, smooth=1),
         ball(0, 0, -.9 - .12 * fl, .22, M(P['amber'][1], emit=.4 + .6 * h), scale=(1, 1, 1.7 * fl)),
         ball(0, -.05, -.92 - .1 * fl, .12, M('#FFF0B8', emit=.8 + h), scale=(1, 1, 1.6 * fl))]
    k = .16 * h + (.03 * S(a) if on else 0)
    group(o, rot=(0, 38, 0), loc=(-.08 + k * .62, 0, .08 + k * .78), scale=.86)
    if on:
        for i in range(3):
            p = (a + i / 3) % 1
            ball(-.62 - .3 * p + .1 * i, 0, -.72 - .3 * p, .09 * (1 - p) + .02, M(W))
def bin(h, a, on):
    l, m, d = P['rose']
    if on: h = .55 + .25 * S(a)
    cyl(0, 0, -.2, .52, 1.3, M(m), rot=(0, 0, 0), bevel=.08, r2=.68)
    for x in (-.3, 0, .3): rbox(x * .95, -.6 + abs(x) * .22, -.18, .09, .08, .8, .04, M(l), rot=(7, 0, x * -12))
    o = [cyl(.8, 0, .0, .8, .16, M(d), rot=(0, 0, 0), bevel=.06), rbox(.8, 0, .14, .4, .2, .14, .06, M(d))]
    group(o, rot=(0, -26 * h, 0), loc=(-.8, 0, .54 + .1 * h))
def terminal(h, a, on):
    l, m, d = P['green']
    rbox(0, 0, 0, 1.85, .34, 1.5, .2, M(m))
    rbox(0, -.16, -.1, 1.6, .08, 1.02, .1, M('#2F5346', rough=.25))
    for i, c in enumerate((P['rose'][1], P['amber'][1], l)): ball(-.68 + i * .17, -.19, .58, .055, M(c))
    g = M('#EFFFF6', emit=.6 + .8 * h)
    shape([[(-.2, .26), (-.06, .26), (.2, 0), (-.06, -.26), (-.2, -.26), (.06, 0)]], .06, .03, g, x=-.42 + .08 * h, y=-.23, z=-.08, smooth=1)
    n = int(a * 4) if on else 0                       # the line types itself, then the cursor blinks
    if on:
        for i in range(min(n, 3)): rbox(-.02 + i * .2, -.23, -.08, .14, .06, .16, .03, M('#BFEFD6', emit=.4))
    if (not on) or a < .75 or a > .88:
        rbox((.12 if not on else -.02 + min(n, 3) * .2 + .12), -.23, -.3 if not on else -.2, .4 if not on else .16, .08, .1, .04, g)

ICONS = dict(files=files, settings=settings, vega=vega, getting_started=rocket, recycle_bin=bin, terminal=terminal)
NH, NA = 8, 12
if __name__ == '__main__':
    out, res, smp = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    want = sys.argv[4].split(',') if len(sys.argv) > 4 else list(ICONS)
    for n in want:
        os.makedirs(f'{out}/{n}', exist_ok=True)
        for i in range(NH):
            t = i / (NH - 1); h = t * t * (3 - 2 * t)
            lib.setup(res, smp); ICONS[n](h, 0, False); lib.render(f'{out}/{n}/h{i}.png')
        for i in range(NA):
            lib.setup(res, smp); ICONS[n](0, i / NA, True); lib.render(f'{out}/{n}/a{i:02d}.png')
