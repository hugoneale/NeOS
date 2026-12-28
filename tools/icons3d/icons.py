import math
from lib import *
W = '#FFFDFB'
P = dict(amber=('#FFD9AE', '#F2B07A', '#E79E5B'), yellow=('#FFF3D2', '#F7D48B', '#E0A94A'), blue=('#CFE6FB', '#A9D2FA', '#6FA9E3'),
         green=('#C8EFD8', '#9EE0BD', '#5DBB91'), teal=('#C9EEE7', '#9FDCD1', '#5AA79A'), violet=('#E2DAFF', '#C9BBFF', '#9A92F0'),
         rose=('#FFD6D8', '#FFB3B8', '#E58A93'), slate=('#E6EBF1', '#C3CEDA', '#93A1B2'))

def files():
    l, m, d = P['amber']
    rbox(0, .16, .0, 1.75, .14, 1.25, .1, mat(d)); rbox(-.5, .16, .66, .75, .14, .3, .1, mat(d))
    rbox(.02, .04, .12, 1.5, .04, 1.1, .03, mat(W), rot=(-3, 0, 0))
    rbox(0, -.12, -.12, 1.8, .16, 1.08, .1, mat(m), rot=(-9, 0, 0))

def gear_pts(n=8, ro=.98, ri=.72):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n; s = 2 * math.pi / n
        for da, r in ((-.27, ri), (-.19, ro), (.19, ro), (.27, ri)):
            pts.append((r * math.cos(a + da * s), r * math.sin(a + da * s)))
        for k in (.4, .5, .6):
            pts.append((ri * math.cos(a + k * s), ri * math.sin(a + k * s)))
    return chaikin(pts, 1)

def settings():
    l, m, d = P['slate']
    shape([gear_pts(), circle(.34)], .34, .05, mat(m, rough=.3))
    shape([circle(.56), circle(.34)], .1, .04, mat(d), y=-.2)

def terminal():
    l, m, d = P['green']
    rbox(0, 0, 0, 1.85, .34, 1.5, .2, mat(m))
    rbox(0, -.16, -.1, 1.6, .08, 1.02, .1, mat('#2F5346', rough=.25))
    for i, c in enumerate((P['rose'][1], P['amber'][1], l)): ball(-.68 + i * .17, -.19, .58, .055, mat(c))
    g = mat('#EFFFF6', emit=.6)
    shape([[(-.2, .26), (-.06, .26), (.2, 0), (-.06, -.26), (-.2, -.26), (.06, 0)]], .06, .03, g, x=-.42, y=-.23, z=-.08, smooth=1)
    rbox(.12, -.23, -.3, .4, .08, .1, .04, g)

def spark_pts(r=1.0, pinch=.3, n=96):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        c, n_ = math.cos(t), math.sin(t)
        pts.append((r * (abs(c) ** 4.0) * (1 if c > 0 else -1) + .07 * r * c, r * (abs(n_) ** 4.0) * (1 if n_ > 0 else -1) + .07 * r * n_))
    return pts

def vega():
    l, m, d = P['violet']
    shape([spark_pts(.95)], .26, .09, mat(m, rough=.28, coat=.6), x=-.16, z=-.14)
    shape([spark_pts(.42)], .16, .05, mat(l, rough=.28, coat=.6), x=.7, y=-.1, z=.7)
    ball(.72, -.05, -.7, .09, mat(d))

def browser():
    l, m, d = P['blue']
    ball(0, 0, 0, .86, mat(m, rough=.3, coat=.6))
    k = mat(d, rough=.35)
    torus(0, 0, 0, .87, .035, k)
    for z in (-.48, .48): torus(0, 0, z, math.sqrt(.87 ** 2 - z * z), .032, k)
    for a in (0, 60, 120): torus(0, 0, 0, .87, .032, k, rot=(90, 0, a))

def calculator():
    l, m, d = P['teal']
    rbox(0, 0, 0, 1.4, .34, 1.85, .2, mat(m))
    rbox(0, -.16, .55, 1.08, .08, .42, .08, mat('#2F5A55', rough=.25))
    rbox(.2, -.2, .55, .46, .04, .1, .03, mat('#E8FFFA', emit=.5))
    for r in range(3):
        for c in range(3):
            col = W if c < 2 else d
            if r == 2 and c == 2: col = P['amber'][2]
            rbox(-.36 + c * .36, -.19, .08 - r * .34, .27, .12, .25, .07, mat(col))

def notes():
    l, m, d = P['yellow']
    o = [rbox(0, 0, 0, 1.4, .18, 1.8, .1, mat(l)), rbox(0, -.01, .72, 1.42, .22, .38, .1, mat(P['amber'][2]))]
    for i, w in enumerate((1.0, 1.0, 1.0, .6)):
        o.append(rbox(-.5 + w / 2, -.1, .28 - i * .26, w, .05, .08, .03, mat(d)))
    for x in (-.35, .35): o.append(cyl(x, -.1, .8, .07, .14, mat(W)))
    group(o, rot=(0, 0, 4))

def bin():
    l, m, d = P['rose']
    cyl(0, 0, -.2, .52, 1.3, mat(m), rot=(0, 0, 0), bevel=.08, r2=.68)
    cyl(0, 0, .54, .8, .16, mat(d), rot=(0, 0, 0), bevel=.06)
    rbox(0, 0, .68, .4, .2, .14, .06, mat(d))
    for x in (-.3, 0, .3): rbox(x * .95, -.6 + abs(x) * .22, -.18, .09, .08, .8, .04, mat(l), rot=(7, 0, x * -12))

def hive():
    l, m, d = P['rose']
    for (x, z, dep, c) in ((0, .5, .34, m), (-.445, -.27, .26, '#FFC6CA'), (.445, -.27, .42, d)):
        cyl(x, 0, z, .49, dep, mat(c, rough=.3, coat=.6), bevel=.07, verts=6).rotation_euler[1] = math.radians(30)
    ball(0, -.3, -.02, .1, mat(W, emit=.3))

ICONS = dict(files=files, settings=settings, terminal=terminal, vega=vega, browser=browser, calculator=calculator, notes=notes, bin=bin, hive=hive)
