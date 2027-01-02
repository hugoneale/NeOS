"""The apps added since NeOS 0.9: games, documents, everyday apps, and the ones that used to borrow another app's picture."""
import math
from lib import *
from icons import P, W, spark_pts
from hero import moon
DK = '#4A4454'
T = 0.0                                               # how far the picture's own movement has gone, 0 (still) to 1: animall.py sets it
def M(c, **k): return mat(c, **k)
def B(c): return mat(c, rough=.65, coat=0)              # a large flat top: without the gloss, which burns out to white there
def G(c): return mat(c, rough=.26, coat=.7)             # glossy, for the one thing an icon is about
def flat(l):
    out = []
    for o in l: out += o if isinstance(o, list) else [o]
    return out
cos = lambda a: math.cos(math.radians(a)); sin = lambda a: math.sin(math.radians(a))

# ---------- the four suits, as outlines about 1 high
def heart_pts(s=1.0):
    """two round lobes and a rounded tip; a true cusp would throw a spike when it is bevelled"""
    c, r, up = .24, .28, .24
    right = arc(c, up, r, 149, -45, 24)
    tip = [(.05, up - .634), (0, up - .652), (-.05, up - .634)]
    left = [(-u, v) for u, v in reversed(right)]
    return [(s * u, s * v) for u, v in right + tip + left[:-1]]
def heart(s, m, y=0, x=0, z=0, d=.07, b=.03): return [shape([heart_pts(s)], d, b, m, x=x, y=y, z=z)]
def spade(s, m, y=0, x=0, z=0, d=.07, b=.03):
    return [shape([[(u, -v) for u, v in heart_pts(s * .95)]], d, b, m, x=x, y=y, z=z + .08 * s),
            shape([[(-.05 * s, -.1 * s), (.05 * s, -.1 * s), (.2 * s, -.52 * s), (-.2 * s, -.52 * s)]], d, b * .6, m, x=x, y=y, z=z)]
def club(s, m, y=0, x=0, z=0, d=.07, b=.03):
    return [shape([circle(.21 * s)], d, b, m, x=x + u * s, y=y, z=z + v * s) for u, v in ((0, .24), (-.23, -.08), (.23, -.08))] + \
           [shape([[(-.05 * s, .1 * s), (.05 * s, .1 * s), (.19 * s, -.5 * s), (-.19 * s, -.5 * s)]], d, b * .6, m, x=x, y=y, z=z)]
def diamond(s, m, y=0, x=0, z=0, d=.07, b=.03): return [shape([[(0, .55 * s), (.38 * s, 0), (0, -.55 * s), (-.38 * s, 0)]], d, b, m, x=x, y=y, z=z)]
def card(w=1.05, h=1.5, m=None): return rbox(0, 0, 0, w, .1, h, .1, m or M(W))

# ---------- games
def solitaire():
    l, m, d = P['rose']
    for a, y, c in ((24 + 14 * T, .24, P['violet'][1]), (4 + 8 * T, .1, P['blue'][1])):
        group([card(m=M(c)), rbox(0, -.05, 0, .8, .04, 1.25, .06, M(W, rough=.5))], rot=(0, a, 0), loc=(.12 + a * .012, y, 0))
    group([card()] + spade(1.0, G(d), y=-.09), rot=(0, -16, 0), loc=(-.22, -.08, -.04))
def spider():
    n0 = set(bpy.context.scene.objects)
    k, e = G(P['violet'][2]), M(P['violet'][1])
    for s in (-1, 1):
        for (z0, z1, x1, z2, x2) in ((.12, .62, .62, .3, .98), (.02, .28, .74, -.16, 1.06), (-.12, -.06, .72, -.6, .98), (-.24, -.36, .56, -.92, .7)):
            tube([(s * .25, z0 - .1), (s * x1, z1 - .1), (s * x2, z2 - .1)], .065, k)
    tube([(0, .5), (0, 1.12)], .035, M(P['slate'][2]), caps=False)
    ball(0, 0, -.12, .56, k, scale=(1, .85, 1))
    for x in (-.2, .2): ball(x, -.46, .02, .15, M(W, rough=.15), scale=(1, .55, 1.1)); ball(x + .02, -.545, .0, .075, M(DK, rough=.1), scale=(1, .5, 1))
    for h in heart(.26, M(P['rose'][1]), y=-.5, z=-.34, d=.05, b=.02): pass
    group([o for o in bpy.context.scene.objects if o not in n0 and o.parent is None], loc=(0, 0, .16 - .3 * T) if T else None)
    if T: tube([(0, .6), (0, 1.3)], .035, M(P['slate'][2]), caps=False)
def freecell():
    f = [(spade, P['violet'][2], -.47, .47), (heart, P['rose'][2], .47, .47), (diamond, P['rose'][2], -.47, -.47), (club, P['violet'][2], .47, -.47)]
    for fn, c, x, z in f:
        rbox(x, 0, z, .84, .2, .84, .16, M(W)); fn(.56, G(c), x=x, y=-.13, z=z)
def hearts():
    group([card(1.1, 1.55, M(W))], rot=(0, 14, 0), loc=(.3, .24, .06))
    group([card(1.1, 1.55, M(P['blue'][1]))], rot=(0, -12, 0), loc=(-.24, .36, .06))
    heart(1.55 * (1 + .14 * T), G(P['rose'][2]), y=-.16, z=-.1, d=.24, b=.14)
def chess():
    l, m, d = P['rose']; k = G(m)
    cyl(0, 0, -.82, .68, .2, G(d), rot=(0, 0, 0), bevel=.07); cyl(0, 0, -.62, .54, .22, k, rot=(0, 0, 0), bevel=.05, r2=.42)
    pts = [(-.4, -.55), (.42, -.55), (.4, -.1), (.46, .3), (.34, .66), (.08, .88), (.0, 1.04), (-.12, .84), (-.3, .66), (-.62, .24), (-.66, .06), (-.52, -.06), (-.34, .04), (-.12, .12), (-.2, -.12), (-.38, -.32)]
    shape([pts], .26, .1, k, smooth=1, scale=1.0)
    tube([(.12, .86), (.36, .62), (.46, .28), (.42, -.08)], .11, M(d)); ball(-.2, -.22, .5, .075, M(DK, rough=.1))
def mines():
    k = G('#6F67B5'); s = M(P['violet'][1], metal=.2)
    for a in range(0, 360, 45): cyl(.72 * cos(a), 0, .72 * sin(a) - .08, .1, .34, s, rot=(0, 90 - a, 0), bevel=.03)
    for (x, z) in ((-.28, .2), (.28, .2), (0, -.3)): cyl(x, -.58, z - .08, .09, .2, s, bevel=.03)
    ball(0, 0, -.08, .68, k)
    tube([(.42, .5), (.6, .86)], .05, M(P['slate'][2])); ball(.62, 0, .92, .13, M(P['amber'][1], emit=1.0)); shape([spark_pts(.26 + .2 * T)], .04, .02, M('#FFF0B8', emit=.9), x=.62, y=-.14, z=.92)
def mahjong():
    for (x, y, z, a, c) in ((.36, .42, .16, 8, None), (-.24, -.1, -.08, -6, 1)):
        o = [rbox(0, .2, 0, 1.1, .3, 1.45, .13, G(P['green'][2])), rbox(0, -.06, 0, 1.1, .34, 1.45, .13, M(W, rough=.25, coat=.6))]
        if c:
            for i in range(5): o.append(ball(.25 * cos(90 + i * 72), -.24, .24 + .25 * sin(90 + i * 72), .17, M(P['rose'][1]), scale=(1, .4, 1)))
            o.append(ball(0, -.28, .24, .12, M(P['amber'][1]), scale=(1, .5, 1)))
            o += flat([tube([(0, -.04), (0, -.52)], .05, M(P['green'][2]), y=-.24)]); o.append(ball(.15, -.24, -.3, .12, M(P['green'][2]), scale=(1.2, .4, .6)))
        group(o, rot=(0, a, 0), loc=(x, y, z))
def gamepad():
    l, m, d = P['rose']; k = G(m)
    pts = [(-.6, .5), (.6, .5), (.88, .26), (1.02, -.36), (.88, -.66), (.62, -.6), (.36, -.24), (-.36, -.24), (-.62, -.6), (-.88, -.66), (-1.02, -.36), (-.88, .26)]
    shape([pts], .3, .13, k, smooth=2)
    rbox(-.5, -.27, .16, .42, .1, .14, .05, M(W)); rbox(-.5, -.27, .16, .14, .1, .42, .05, M(W))
    for (x, z, c) in ((.5, .32, P['yellow'][1]), (.66, .16, P['green'][1]), (.34, .16, P['blue'][1]), (.5, 0, P['violet'][1])): ball(x, -.27, z, .092, G(c), scale=(1, .7, 1))
    ball(0, -.26, .22, .085, M(W, emit=.4), scale=(1, .5, 1))
def lantern():
    f = M(P['slate'][2], metal=.5, rough=.3); a = P['amber']
    ball(0, 0, -.12, .46, M('#FFE7A8', emit=1.1 + .8 * T), scale=(1, 1, 1.18)); ball(0, -.2, -.12, .22, M('#FFF8DC', emit=2.0), scale=(1, 1, 1.5))
    for x in (-.52, -.18, .18, .52): tube([(x, -.68), (x, .44)], .045, G(a[2]), y=-.34 if abs(x) < .3 else 0)
    cyl(0, 0, -.8, .68, .2, G(a[2]), rot=(0, 0, 0), bevel=.06); cyl(0, 0, .54, .7, .3, G(a[2]), rot=(0, 0, 0), bevel=.05, r2=.28)
    ball(0, 0, .72, .13, G(a[1])); tube(arc(0, .72, .3, 0, 180, 24), .05, f)

# ---------- documents
def sheet(x=0, z=0, w=1.3, h=1.75, y=0): return rbox(x, y, z, w, .14, h, .1, M(W))
def line(x, z, w, c, y=-.1, h=.09): return rbox(x + w / 2, y, z, w, .06, h, .03, M(c))
def writer():
    l, m, d = P['blue']
    rbox(-.08, .06, -.06, 1.42, .14, 1.78, .14, M(m)); sheet(-.02, .02, 1.3, 1.62, -.04)
    for z, w in ((.5, .8), (.24, .98), (-.02, .6), (-.28, .4)): line(-.5, z, w, d, y=-.14)
    # a feather with its quill
    f = [shape([[(0, -.62), (.2, -.36), (.3, .1), (.2, .6), (.02, .92), (-.17, .55), (-.24, .1), (-.16, -.36)]], .07, .035, G(P['violet'][1]), smooth=2)]
    f += tube([(0, -.98), (0, .66)], .035, M(W), y=-.07); f.append(ball(0, 0, -1.0, .045, M(DK)))
    group(f, rot=(0, 34 - 12 * T, 0), loc=(.42 - .16 * T, -.34, -.08 + .06 * T), scale=.9)
def sheets():
    l, m, d = P['green']
    rbox(0, 0, 0, 1.8, .18, 1.7, .16, M(W)); rbox(0, -.05, .64, 1.8, .16, .42, .12, M(d)); rbox(-.68, -.04, -.2, .44, .16, 1.28, .1, M(m))
    for r in range(3):
        for c in range(2):
            on = (r, c) in ((0, 1), (2, 0))
            rbox(-.12 + c * .62, -.12, .2 - r * .4, .5, .06, .28, .06, M(m if on else P['slate'][0]))
def slides():
    l, m, d = P['amber']
    for s in (-1, 1): tube([(s * .16, -.3), (s * .5, -1.0)], .06, M(P['slate'][2]), y=.16)
    rbox(0, 0, .2, 1.9, .16, 1.3, .12, M(m)); rbox(0, -.07, .18, 1.68, .08, 1.06, .07, M(W)); rbox(0, -.02, .88, 2.0, .24, .16, .07, M(d))
    for i, (h, c) in enumerate(((.34 + .3 * T, P['rose'][1]), (.58 + .1 * T, P['violet'][1]), (.8 - .1 * T, d))): rbox(-.42 + i * .42, -.16, -.24 + h / 2, .27, .16, h, .06, G(c))
def pdf():
    l, m, d = P['rose']
    shape([[(-.66, -.9), (.66, -.9), (.66, .46), (.22, .9), (-.66, .9)]], .16, .05, M(d), smooth=1)
    shape([[(-.52, -.78), (.52, -.78), (.52, .36), (.12, .76), (-.52, .76)]], .04, .02, M(W), y=-.13, smooth=1)
    line(-.36, .42, .4, m, y=-.18); line(-.36, .18, .72, m, y=-.18); line(-.36, -.06, .72, m, y=-.18)
    # a ribbon seal: signed
    for s in (-1, 1): group([rbox(0, 0, -.24, .17, .05, .42, .02, M(d))], rot=(0, s * 16, 0), loc=(.34 , -.22, -.5))
    cyl(.34, -.26, -.44, .28, .1, G(m), bevel=.04); shape([spark_pts(.15)], .04, .02, M(W), x=.34, y=-.34, z=-.44)
def fonts():
    # the one picture with a letter in it: what a typeface is can't be shown without one
    A = [(-.16, .86), (.16, .86), (.74, -.74), (.4, -.74), (.27, -.36), (-.27, -.36), (-.4, -.74), (-.74, -.74)]
    shape([A, [(0, .42), (.17, -.1), (-.17, -.1)]], .36, .07, G(P['blue'][2]), x=-.22, z=.08)
    tube(arc(0, 0, .27, 0, 360, 40), .105, G(P['rose'][1]), y=0, cyclic=True); o = bpy.context.scene.objects[-1]
    o.location = (.62, -.34, -.42); tube([(.91, -.14), (.91, -.7)], .105, G(P['rose'][1]), y=-.34)
def dictionary():
    l, m, d = P['teal']
    o = [rbox(0, -.2, 0, 1.3, .12, 1.7, .06, M(d)), rbox(.04, 0, 0, 1.2, .34, 1.58, .03, M(W, rough=.6)), rbox(0, .2, 0, 1.3, .12, 1.7, .06, M(d)), rbox(-.62, 0, 0, .14, .5, 1.7, .06, M(d)),
         rbox(.1, -.27, .3, .7, .04, .42, .06, M(W)), rbox(.1, -.3, .38, .46, .03, .07, .02, M(m)), rbox(.02, -.3, .22, .3, .03, .07, .02, M(m)),
         rbox(.36, -.1, -.86, .16, .05, .5, .02, M(P['rose'][1]))]
    group(o, rot=(0, 0, 0), loc=(-.06, 0, .06))
    torus(.42, -.42, -.34, .29, .07, M(P['slate'][2], rough=.3), rot=(90, 0, 0)); cyl(.42, -.4, -.34, .27, .04, M(P['blue'][0], rough=.08, coat=1), bevel=.01); tube([(.64, -.58), (.88, -.84)], .085, M(P['rose'][1]), y=-.42)

# ---------- everyday
def stickies():
    for a, x, y, z, c, f in ((12, .24, .22, .14, P['rose'][1], P['rose'][2]), (-7, -.14, -.08, -.1, P['yellow'][1], P['yellow'][2])):
        o = [shape([[(-.7, -.7), (.32, -.7), (.7, -.32), (.7, .7), (-.7, .7)]], .08, .03, M(c), smooth=.04), shape([[(.32, -.7), (.7, -.32), (.32, -.32)]], .04, .02, M(f), y=-.08, smooth=.03)]
        if a < 0: o += [line(-.45, .16, .86, f, y=-.08), line(-.45, -.1, .86, f, y=-.08), line(-.45, -.36, .5, f, y=-.08)]
        group(o, rot=(0, a, 0), loc=(x, y, z))
    cyl(-.1, -.3, .5, .07, .3, M(P['slate'][1], metal=.5)); ball(-.1, -.44, .5, .19, G(P['violet'][2]))
def contacts():
    l, m, d = P['blue']
    rbox(.06, 0, 0, 1.45, .36, 1.8, .18, M(m)); rbox(-.6, -.02, 0, .2, .4, 1.8, .1, M(d))
    for i, c in enumerate((P['rose'][1], P['amber'][1], P['green'][1])): rbox(.84, 0, .48 - i * .48, .16, .2, .34, .06, M(c))
    for z in (.5, 0, -.5): torus(-.68, -.06, z, .13, .04, M(P['slate'][0], metal=.5), rot=(0, 0, 0))
    ball(.12, -.24, .28, .25, M(W), scale=(1, .6, 1)); shape([arc(0, -.56, .44, 0, 180, 32)], .14, .06, M(W), x=.12, y=-.22, z=.12)
def reminders():
    l, m, d = P['rose']
    rbox(0, 0, 0, 1.75, .2, 1.8, .24, M(W))
    for i, on in enumerate((1, 1, T > .4)):
        z = .52 - i * .52
        torus(-.5, -.12, z, .17, .045, M(d), rot=(90, 0, 0)) if not on else cyl(-.5, -.13, z, .2, .1, G(d), bevel=.04)
        if on: tube([(-.6, z), (-.52, z - .08), (-.4, z + .08)], .036, M(W), y=-.2)
        line(-.16, z, .74 if i != 1 else .52, m if on else P['slate'][1], y=-.12, h=.13)
def recorder():
    l, m, d = P['rose']; g = M(P['slate'][2], metal=.4, rough=.3)
    rbox(0, 0, .34, .72, .72, 1.2, .34, G(m))
    for i in range(3): rbox(0, -.34, .62 - i * .2, .4, .08, .07, .03, M(d))
    tube(arc(0, .16, .6, 180, 360, 32), .07, g); tube([(0, -.44), (0, -.82)], .07, g); rbox(0, 0, -.88, .84, .5, .14, .06, g)
    ball(.56, -.34, .72, .15 * (1 + .45 * T), M('#F0707C', emit=.8))
def backup():
    l, m, d = P['teal']
    rbox(0, 0, .04, 1.75, .8, 1.6, .2, B(m)); rbox(0, -.38, .04, 1.42, .12, 1.28, .12, M(l))
    for s in (-.55, .55): rbox(s, 0, -.86, .3, .5, .16, .05, M(P['slate'][2]))
    cyl(0, -.48, .04, .44, .12, G(d), bevel=.04); torus(0, -.54, .04, .31, .05, M(W), rot=(90, 0, 0))
    for a in (90 - 60 * T, 210 - 60 * T, 330 - 60 * T): tube([(0, .04), (.31 * cos(a), .04 + .31 * sin(a))], .045, M(W), y=-.56)
    ball(0, -.58, .04, .1, M(P['rose'][1])); rbox(-.8, -.36, .4, .1, .14, .26, .04, M(P['slate'][2])); rbox(-.8, -.36, -.32, .1, .14, .26, .04, M(P['slate'][2]))
def paint():
    pts = [(.92 * cos(a) * 1.02, .78 * sin(a)) for a in range(-60, 246, 6)] + [(-.2, -.6), (.0, -.34), (.26, -.38)]
    shape([pts, circle(.13, cx=.42, cz=-.12)], .16, .06, M('#F6E3C8', rough=.3, coat=.6), smooth=1, z=.02)
    for (x, z, c) in ((-.58, .02, P['rose'][2]), (-.38, .42, P['amber'][1]), (.06, .54, P['green'][2]), (.52, .34, P['blue'][2]), (-.42, -.36, P['violet'][2])): ball(x, -.14, z, .16, G(c), scale=(1, .5, .9))
    b = [cyl(0, 0, .3, .075, 1.0, M(P['rose'][1]), rot=(0, 0, 0), bevel=.03), cyl(0, 0, -.28, .09, .2, M(P['slate'][1], metal=.7, rough=.25), rot=(0, 0, 0), bevel=.02), ball(0, 0, -.5, .11, G(P['violet'][2]), scale=(1, .8, 1.7))]
    group(b, rot=(0, 36, 0), loc=(.4, -.42, -.18))
def photos():
    for a, x, y, z, c in ((16 + 12 * T, .3 + .08 * T, .26, .1, P['violet'][1]), (-9 - 5 * T, -.16, -.06, -.06, P['blue'][1])):
        o = [rbox(0, 0, 0, 1.3, .1, 1.5, .07, M(W)), rbox(0, -.05, .13, 1.08, .05, 1.02, .04, M(c, rough=.25))]
        if a < 0:
            o += [shape([[(-.5, 0), (-.14, .5), (.14, .16), (.28, .32), (.5, 0)]], .05, .015, M(P['teal'][2]), y=-.1, z=-.36, smooth=1), ball(.24, -.09, .42, .13, M(P['yellow'][1], emit=.3), scale=(1, .5, 1))]
        group(o, rot=(0, a, 0), loc=(x, y, z))
def video():
    l, m, d = P['violet']
    rbox(0, 0, -.28, 1.8, .3, 1.15, .14, M(m)); shape([[(-.2, -.28), (.32, 0), (-.2, .28)]], .08, .04, M(W), y=-.22, z=-.3, smooth=1)
    def bar(z, rot):
        o = [rbox(0, 0, 0, 1.8, .3, .28, .06, M('#6E64B8'))]
        for i in range(4): o.append(shape([[(-.12, -.115), (.06, -.115), (.16, .115), (-.02, .115)]], .04, .01, M(W), x=-.66 + i * .44, y=-.16))
        return o
    group(bar(0, 0), loc=(0, 0, .42)); g = group(bar(0, 0), rot=(0, -15 + 14 * T, 0), loc=(.02, 0, .9 - .16 * T)); ball(-.8, -.16, .56, .07, M(P['slate'][1], metal=.5))
def usbdrive():
    l, m, d = P['teal']
    o = [rbox(0, 0, -.3, .86, .34, 1.2, .2, G(m)), rbox(0, 0, .52, .58, .2, .56, .04, M(P['slate'][1], metal=.7, rough=.25)), rbox(-.13, -.1, .58, .12, .03, .14, .01, M(DK)), rbox(.13, -.1, .58, .12, .03, .14, .01, M(DK)),
         ball(0, -.17, .04, .06, M(P['green'][2], emit=1.2))]
    o += flat([tube([(0, -.68), (0, -.16)], .035, M(W), y=-.18), tube([(0, -.48), (.17, -.34)], .035, M(W), y=-.18), tube([(0, -.4), (-.17, -.26)], .035, M(W), y=-.18), ball(0, -.18, -.68, .075, M(W))])
    group(o, rot=(0, 34, 0), loc=(-.04, 0, 0))
def zipbox():
    l, m, d = P['amber']
    rbox(0, 0, -.06, 1.7, .95, 1.5, .16, M(m)); rbox(0, 0, .5, 1.78, 1.02, .42, .12, B(d))
    for i in range(7): rbox(-.075 if i % 2 else .075, -.53, .62 - i * .17, .17, .1, .1, .03, M(P['slate'][1], metal=.6, rough=.3))
    dz = .95 * T; rbox(0, -.56, -.62 + dz, .1, .1, .22, .04, M(P['slate'][2], metal=.6, rough=.3)); rbox(0, -.6, -.78 + dz, .26, .1, .3, .08, G(P['rose'][1]))
def progcheck():
    l, m, d = P['blue']
    rbox(-.08, .06, .1, 1.75, .2, 1.45, .16, M(m)); rbox(-.08, -.04, .0, 1.56, .08, 1.06, .08, M(W))
    for i, c in enumerate((P['rose'][1], P['amber'][1], P['green'][1])): ball(-.74 + i * .17, -.06, .68, .055, M(c))
    line(-.66, .26, .7, P['slate'][1]); line(-.66, .02, .5, P['slate'][1]); line(-.66, -.22, .4, P['slate'][1])
    pts = [(0, .6), (.48, .43), (.48, .0), (.32, -.35), (0, -.6), (-.32, -.35), (-.48, .0), (-.48, .43)]
    shape([pts], .16, .06, G(P['green'][2]), x=.42, y=-.3, z=-.32, smooth=2); tube([(.22, -.32), (.37, -.47), (.64, -.16)], .065, M(W), y=-.46)
def sealedbox():
    l, m, d = P['violet']
    rbox(0, 0, -.16, 1.7, 1.1, 1.3, .16, M(m)); rbox(0, 0, .56, 1.84, 1.22, .34, .12, B(d))
    rbox(-.56, -.56, -.2, .16, .06, 1.2, .03, M(l)); rbox(.56, -.56, -.2, .16, .06, 1.2, .03, M(l))
    g = M(P['slate'][1], metal=.6, rough=.25)
    tube(arc(0, .02, .2, 0, 180, 20), .06, g, y=-.68, caps=False); rbox(0, -.68, -.16, .62, .2, .48, .1, G(P['amber'][1])); ball(0, -.78, -.12, .065, M(DK)); rbox(0, -.78, -.22, .05, .04, .14, .02, M(DK))

# name: (glyph number in shell/icons.p, drawing)
NEW = dict(usb_drive=(80, usbdrive), solitaire=(100, solitaire), spider=(101, spider), freecell=(102, freecell), hearts=(103, hearts), chess=(104, chess),
           minesweeper=(105, mines), mahjong=(106, mahjong), games=(107, gamepad), lantern=(108, lantern), program_check=(109, progcheck),
           dictionary=(110, dictionary), writer=(111, writer), sheets=(112, sheets), slides=(113, slides), pdf_reader=(114, pdf), fonts=(115, fonts),
           sticky_notes=(116, stickies), video=(117, video), photos=(118, photos), contacts=(119, contacts), reminders=(120, reminders),
           recorder=(121, recorder), backup=(122, backup), paint=(123, paint), zip=(124, zipbox), sealed_box=(125, sealedbox), moon=(126, moon))
CATS = {'more': {k: v[1] for k, v in NEW.items()}}
