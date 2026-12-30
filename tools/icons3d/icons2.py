import math
from lib import *
import icons as I
from icons import P, W, gear_pts, spark_pts
DK = '#4A4454'
def M(c, **k): return mat(c, **k)
def flat(l):
    out = []
    for o in l: out += o if isinstance(o, list) else [o]
    return out

# ---------- shared pieces
def page(fold=None, y=0):
    o = [shape([[(-.62, -.9), (.62, -.9), (.62, .48), (.2, .9), (-.62, .9)]], .14, .04, M(W), y=y, smooth=1)]
    o.append(shape([[(.2, .9), (.62, .48), (.2, .48)]], .05, .02, M(fold or P['slate'][1]), y=y - .1, smooth=1))
    return o
def lines(col, y=-.13, rows=((.2, .7), (-.06, .9), (-.32, .9), (-.58, .55)), x0=-.45):
    return [rbox(x0 + w / 2, y, z, w, .05, .08, .03, M(col)) for z, w in rows]
def folder(pal):
    l, m, d = P[pal]
    rbox(0, .16, .0, 1.75, .14, 1.25, .1, M(d)); rbox(-.5, .16, .66, .75, .14, .3, .1, M(d))
    rbox(.02, .04, .12, 1.5, .04, 1.1, .03, M(W), rot=(-3, 0, 0))
    rbox(0, -.12, -.12, 1.8, .16, 1.08, .1, M(m), rot=(-9, 0, 0))
def screen(col, z=.22, w=1.85, h=1.25, dark=None):
    l, m, d = P[col]
    rbox(0, 0, z, w, .16, h, .1, M(P['slate'][1]))
    rbox(0, -.07, z, w - .16, .06, h - .16, .06, M(dark or m, rough=.25))
    rbox(0, .02, z - h / 2 - .14, .26, .1, .3, .04, M(P['slate'][2]))
    rbox(0, -.05, -.84, .9, .42, .1, .04, M(P['slate'][1]))
def mountain(z0=-.5, y=-.14, s=1.0, pal='rose'):
    l, m, d = P[pal]
    shape([[(-.75, 0), (-.2, .62), (.2, .15), (.05, 0)]], .05, .02, M(d), y=y, z=z0, smooth=1, scale=s)
    shape([[(-.2, 0), (.3, .42), (.75, 0)]], .05, .02, M(m), y=y - .03, z=z0, smooth=1, scale=s)
    ball(.4 * s, y, z0 + .68 * s, .16 * s, M(P['amber'][1]))
def note(x=0, z=0, s=1.0, y=-.1, pal='violet'):
    l, m, d = P[pal]; k = M(m, rough=.3, coat=.5)
    for (hx, hz) in ((-.42, -.55), (.42, -.33)):
        ball(x + hx * s, y, z + hz * s, .27 * s, k, scale=(1.15, .7, .85))
        tube([(x + (hx + .24) * s, z + hz * s), (x + (hx + .24) * s, z + (hz + 1.15) * s)], .075 * s, k, y=y)
    tube([(x - .18 * s, z + .6 * s), (x + .66 * s, z + .82 * s)], .12 * s, M(d, rough=.3, coat=.5), y=y)
def play(x=0, z=0, s=1.0, y=-.2, col=W):
    shape([[(-.28, -.4), (.45, 0), (-.28, .4)]], .08, .04, M(col), x=x, y=y, z=z, smooth=2, scale=s)
def tick(x=0, z=0, s=1.0, y=-.2, col=W, r=.09):
    tube([(x - .32 * s, z), (x - .08 * s, z - .24 * s), (x + .34 * s, z + .26 * s)], r * s, M(col), y=y)

# ---------- apps
def editor():
    page(P['yellow'][1]); lines(P['yellow'][2])
    o = [cyl(0, 0, 0, .12, 1.0, M(P['amber'][1]), rot=(0, 0, 0), bevel=.02), cyl(0, 0, -.63, .12, .26, M('#F6E3C8'), rot=(0, 0, 0), bevel=0, r2=.03),
         cyl(0, 0, .58, .125, .18, M(P['rose'][1]), rot=(0, 0, 0), bevel=.04), ball(0, 0, -.76, .035, M(DK))]
    for p in o: p.location.z *= 1
    o[1].rotation_euler = (math.pi, 0, 0)
    group(o, rot=(0, -38, 0), loc=(.52, -.32, -.3))
def taskmgr():
    l, m, d = P['green']
    rbox(0, 0, 0, 1.45, .16, 1.85, .14, M(m)); rbox(0, -.08, -.06, 1.2, .06, 1.5, .06, M(W)); rbox(0, -.1, .86, .6, .2, .22, .08, M(d))
    for i in range(3):
        z = .4 - i * .46
        cyl(-.38, -.14, z, .13, .06, M(d if i < 2 else P['slate'][1]), bevel=.02)
        rbox(.18, -.13, z, .62 if i != 1 else .45, .05, .09, .03, M(P['slate'][1]))
def monitor():
    screen('green', dark='#2F5346')
    tube([(-.7, .2), (-.38, .2), (-.22, .55), (-.02, -.15), (.14, .38), (.26, .2), (.7, .2)], .05, M('#C9FFE0', emit=.7), y=-.13)
def chip():
    l, m, d = P['green']
    for i in (-.4, 0, .4):
        for s in (-1, 1):
            rbox(i, 0, s * .82, .14, .1, .34, .04, M(P['slate'][2], metal=.6, rough=.3)); rbox(s * .82, 0, i, .34, .1, .14, .04, M(P['slate'][2], metal=.6, rough=.3))
    rbox(0, 0, 0, 1.4, .26, 1.4, .14, M(m)); rbox(0, -.12, 0, .8, .08, .8, .08, M(d))
    shape([spark_pts(.26)], .05, .02, M(W, emit=.3), y=-.17)
def mixer():
    l, m, d = P['violet']
    rbox(0, 0, 0, 1.75, .3, 1.75, .2, M(m))
    for i, kz in enumerate((.3, -.25, .1)):
        x = -.5 + i * .5
        rbox(x, -.15, 0, .1, .06, 1.25, .04, M('#6E64B8', rough=.3))
        rbox(x, -.2, kz, .34, .14, .22, .07, M(W))
def images():
    l, m, d = P['rose']
    rbox(0, 0, 0, 1.85, .2, 1.5, .14, M(W)); rbox(0, -.08, 0, 1.6, .08, 1.25, .06, M('#FFE9E6'))
    mountain(z0=-.6, y=-.13, s=1.05)
def calendar():
    l, m, d = P['rose']
    rbox(0, 0, -.08, 1.7, .22, 1.6, .16, M(W)); rbox(0, -.01, .62, 1.72, .26, .46, .14, M(m))
    for x in (-.45, .45): cyl(x, -.08, .84, .07, .3, M(P['slate'][2]), rot=(0, 0, 0), bevel=.03)
    for r in range(2):
        for c in range(3):
            rbox(-.48 + c * .48, -.12, .1 - r * .46, .32, .06, .3, .06, M(d if (r, c) == (0, 1) else P['slate'][0]))
def personalise():
    for a, c, y in ((-28, P['teal'][1], .1), (0, P['violet'][1], 0), (28, P['rose'][1], -.1)):
        o = [rbox(0, y, .75, .62, .08, 1.5, .1, M(c)), rbox(0, y - .05, 1.2, .4, .04, .36, .06, M(W))]
        group(o, rot=(0, a, 0), loc=(0, 0, -.8))
    cyl(0, -.2, -.72, .09, .1, M(P['slate'][2], metal=.5))
def rocket():
    o = [ball(0, 0, 0, 1, M(W, rough=.3, coat=.6), scale=(.44, .44, .92)),
         cyl(0, 0, .82, .3, .5, M(P['rose'][1]), rot=(0, 0, 0), bevel=.03, r2=.04),
         ball(0, -.4, .2, .15, M(P['blue'][1], rough=.2, coat=.8)), torus(0, -.36, .2, .17, .045, M(P['slate'][2]), rot=(90, 0, 0)),
         shape([[(-.3, -.2), (-.72, -.75), (-.3, -.62)]], .12, .04, M(P['rose'][2]), z=-.1, smooth=1),
         shape([[(.3, -.2), (.72, -.75), (.3, -.62)]], .12, .04, M(P['rose'][2]), z=-.1, smooth=1),
         ball(0, 0, -1.0, .22, M(P['amber'][1], emit=.4), scale=(1, 1, 1.7)), ball(0, -.05, -1.02, .12, M('#FFF0B8', emit=.8), scale=(1, 1, 1.6))]
    group(o, rot=(0, 38, 0), loc=(-.08, 0, .08), scale=.92)
def quick():
    rbox(0, 0, 0, 1.8, .22, 1.6, .2, M(P['slate'][0]))
    for z, on in ((.36, 1), (-.36, 0)):
        rbox(0, -.12, z, 1.2, .12, .5, .25, M(P['green'][1] if on else P['slate'][2]))
        ball(.34 if on else -.34, -.2, z, .19, M(W))
def disk():
    l, m, d = P['slate']
    shape([circle(.9), circle(.14)], .16, .05, M(l, rough=.2, coat=.7))
    shape([[(0, 0)] + arc(0, 0, .9, 20, 120, 24)], .06, .03, M(P['teal'][1]), y=-.12)
    shape([circle(.3), circle(.14)], .08, .03, M(d), y=-.14)
    for a in (150, 190, 230): ball(.6 * math.cos(math.radians(a)), -.12, .6 * math.sin(math.radians(a)), .05, M(m))
def store():
    l, m, d = P['rose']
    rbox(0, 0, -.25, 1.45, .55, 1.3, .14, M(m))
    tube(arc(0, .38, .36, 0, 180), .06, M(d), y=-.12); tube(arc(0, .38, .36, 0, 180), .06, M(d), y=.12)
    shape([spark_pts(.34)], .06, .03, M(W), y=-.3, z=-.28)
def media():
    l, m, d = P['rose']
    rbox(0, 0, 0, 1.85, .3, 1.4, .24, M(m)); play(s=1.15)
def music():
    note(s=1.1, z=-.05)
def weather():
    ball(-.32, .2, .34, .52, M(P['amber'][1], emit=.25, rough=.3))
    c = M(W, rough=.35)
    for (x, z, r) in ((-.4, -.42, .3), (0, -.22, .44), (.45, -.34, .36), (.72, -.48, .24)): ball(x, -.3, z, r, c)
    rbox(.15, -.3, -.56, 1.15, .4, .3, .14, c)
def mail():
    l, m, d = P['blue']
    rbox(0, 0, 0, 1.85, .22, 1.3, .12, M(l))
    shape([[(-.88, .6), (.88, .6), (0, -.12)]], .06, .03, M(m), y=-.13, smooth=1)
    cyl(0, -.2, .12, .16, .06, M(P['rose'][1]), bevel=.02)
def engram():
    l, m, d = P['violet']; k = dict(rough=.18, coat=.9)
    a = cyl(0, 0, .42, .72, .84, M(m, **k), rot=(0, 0, 0), bevel=.03, verts=6, r2=.3)
    b = cyl(0, 0, -.42, .72, .84, M(d, **k), rot=(180, 0, 0), bevel=.03, verts=6, r2=.02)
    group([a, b], rot=(0, 0, 18)); ball(.78, -.1, .72, .07, M(l)); shape([spark_pts(.2)], .05, .02, M(W), x=-.72, y=-.2, z=.62)
def devices():
    screen('blue', z=.3, w=1.6, h=1.1)
    rbox(.55, -.4, -.35, .62, .1, 1.15, .1, M(P['slate'][2])); rbox(.55, -.44, -.35, .5, .06, 1.0, .06, M(P['rose'][0], rough=.25))

# ---------- places
def home():
    shape([[(-.75, -.88), (.75, -.88), (.75, .12), (0, .82), (-.75, .12)]], .5, .05, M(P['yellow'][0]))
    shape([[(-1.02, .02), (0, 1.02), (1.02, .02), (.86, -.16), (0, .68), (-.86, -.16)]], .62, .05, M(P['rose'][2]), smooth=1)
    rbox(0, -.3, -.56, .38, .08, .64, .08, M(P['rose'][1])); ball(.1, -.36, -.56, .04, M(W))
def documents():
    folder('amber'); rbox(0, -.26, -.14, .62, .05, .72, .06, M(W), rot=(-9, 0, 0))
    lines(P['amber'][2], y=-.3, rows=((.02, .4), (-.14, .4), (-.3, .26)), x0=-.2)
def pictures():
    folder('rose'); rbox(0, -.26, -.14, .95, .05, .7, .08, M(W), rot=(-9, 0, 0)); mountain(z0=-.38, y=-.31, s=.55)
def downloads():
    folder('blue')
    shape([[(-.12, .3), (.12, .3), (.12, 0), (.32, 0), (0, -.34), (-.32, 0), (-.12, 0)]], .07, .03, M(W), y=-.28, z=-.1, smooth=1)
def desktop():
    screen('rose'); ball(-.3, -.12, .1, .2, M(W, rough=.2), scale=(1, .2, 1)); ball(.3, -.12, .42, .12, M(W, rough=.2), scale=(1, .2, 1))
def system():
    folder('slate'); shape([gear_pts(8, .36, .26), circle(.12)], .07, .02, M(W), y=-.28, z=-.12)

# ---------- files
def f_doc(): page(P['amber'][1]); lines(P['amber'][2])
def f_text(): page(P['slate'][1]); lines(P['slate'][2], rows=((.2, .7), (-.06, .9), (-.32, .9), (-.58, .9)))
def f_image(): page(P['rose'][1]); rbox(0, -.1, -.22, .95, .05, .85, .08, M('#FFE9E6')); mountain(z0=-.56, y=-.15, s=.58)
def f_audio(): page(P['violet'][1]); note(x=-.05, z=-.2, s=.62, y=-.14)
def f_video(): page(P['rose'][1]); rbox(0, -.1, -.22, .95, .08, .8, .14, M(P['rose'][1])); play(z=-.22, s=.6, y=-.17)
def f_code():
    page(P['green'][1]); k = M(P['green'][2])
    tube([(-.18, -.02), (-.42, -.24), (-.18, -.46)], .06, k, y=-.13); tube([(.18, -.02), (.42, -.24), (.18, -.46)], .06, k, y=-.13)
def f_archive():
    page(P['amber'][1])
    for i in range(6): rbox(-.1 + (.07 if i % 2 else -.07), -.11, .7 - i * .2, .16, .06, .12, .03, M(P['slate'][2]))
    rbox(-.1, -.12, -.58, .3, .1, .3, .08, M(P['amber'][2]))
def f_app():
    page(P['violet'][1]); rbox(0, -.1, -.22, .8, .1, .8, .2, M(P['violet'][1])); shape([spark_pts(.26)], .05, .02, M(W), y=-.18, z=-.22)

# ---------- devices
def drive():
    l, m, d = P['slate']
    rbox(0, 0, 0, 1.85, 1.0, .62, .12, M(m)); rbox(0, -.5, -.1, 1.6, .04, .06, .02, M(d))
    ball(.66, -.5, .12, .06, M(P['green'][1], emit=1.2)); ball(.48, -.5, .12, .06, M(P['amber'][1]))
    rbox(0, 0, .31, 1.2, .5, .04, .02, M(l))
def laptop():
    rbox(0, .25, .22, 1.7, .1, 1.15, .08, M(P['slate'][1]), rot=(8, 0, 0)); rbox(0, .2, .22, 1.54, .06, 1.0, .05, M(P['rose'][1], rough=.25), rot=(8, 0, 0))
    rbox(0, -.2, -.42, 1.95, 1.0, .1, .05, M(P['slate'][0])); rbox(0, -.42, -.36, .5, .3, .02, .01, M(P['slate'][1]))
def phone():
    rbox(0, 0, 0, .95, .14, 1.85, .16, M(P['slate'][2])); rbox(0, -.06, 0, .82, .06, 1.7, .11, M(P['rose'][0], rough=.2))
    rbox(0, -.09, .72, .22, .03, .06, .03, M(DK)); shape([spark_pts(.22)], .04, .02, M(P['rose'][2]), y=-.11)
def usb():
    o = [rbox(0, 0, -.3, .7, .26, 1.15, .14, M(P['teal'][1])), rbox(0, 0, .48, .5, .16, .5, .04, M(P['slate'][1], metal=.7, rough=.25)),
         rbox(-.11, -.08, .52, .1, .03, .12, .01, M(DK)), rbox(.11, -.08, .52, .1, .03, .12, .01, M(DK)), ball(0, -.14, -.55, .07, M(W))]
    group(o, rot=(0, -32, 0), loc=(0, 0, .05))
def printer():
    l, m, d = P['slate']
    rbox(0, .1, .55, 1.0, .1, .7, .04, M(W), rot=(-10, 0, 0))
    rbox(0, 0, -.1, 1.8, .9, .75, .14, M(m)); rbox(0, -.46, -.2, 1.3, .04, .08, .02, M(d))
    rbox(0, -.6, -.42, 1.1, .5, .05, .02, M(W)); ball(.68, -.46, .1, .055, M(P['green'][1], emit=1.0))
def headphones():
    l, m, d = P['violet']
    tube(arc(0, -.05, .72, 0, 180), .09, M(d), caps=False)
    for s in (-1, 1): rbox(s * .74, 0, -.32, .34, .5, .78, .16, M(m)); rbox(s * .58, 0, -.32, .14, .42, .62, .07, M(l))

# ---------- agents
def quack():
    y = M(P['yellow'][1], rough=.3, coat=.5)
    ball(-.08, 0, -.38, .64, y, scale=(1.1, .85, .78)); ball(.28, 0, .36, .43, y)
    ball(.72, -.06, .3, .2, M(P['amber'][2]), scale=(1.1, .8, .5)); ball(.42, -.36, .48, .065, M(DK, rough=.1))
    ball(-.2, -.46, -.34, .3, M(P['yellow'][2]), scale=(1.2, .4, .7)); ball(-.78, 0, -.1, .2, y, scale=(1, .8, 1.1))
def gremlin():
    l, m, d = P['green']; g = M(l, rough=.15, coat=.9)
    cyl(0, 0, -.3, .78, 1.1, g, rot=(0, 0, 0), bevel=.1, r2=.2); cyl(0, 0, .45, .2, .5, g, rot=(0, 0, 0), bevel=.02)
    torus(0, 0, .7, .22, .06, M(d)); cyl(0, -.02, -.55, .8, .58, M(d, rough=.2, coat=.8), rot=(0, 0, 0), bevel=.1, r2=.52)
    for (x, z, r) in ((-.12, -.05, .08), (.14, .2, .06), (0, .95, .07), (.2, 1.12, .045)): ball(x, -.3 if z < .5 else 0, z - .08, r, M(W))
def wrench():
    k = M(P['slate'][1], metal=.6, rough=.28)
    o = flat([tube([(0, -.55), (0, .45)], .15, k, caps=False),
              shape([arc(0, 0, .48, 115, 425, 40) + [(.19, .44), (.19, -.06), (-.19, -.06), (-.19, .44)]], .24, .05, k, z=.72),
              shape([circle(.3), circle(.13)], .24, .05, k, z=-.74)])
    group(o, rot=(0, 40, 0))
def towncrier():
    l, m, d = P['amber']
    o = flat([cyl(.1, 0, 0, .78, 1.2, M(m), rot=(0, -90, 0), bevel=.04, r2=.2), torus(.7, 0, 0, .78, .07, M(d), rot=(0, 90, 0)),
              cyl(-.6, 0, 0, .22, .3, M(d), rot=(0, 90, 0), bevel=.05), rbox(-.3, 0, -.5, .2, .2, .6, .08, M(P['slate'][2]), rot=(0, 15, 0))])
    group(o, rot=(0, -18, 0), loc=(-.22, 0, -.05), scale=.82)
    for r in (.25, .48): tube(arc(.55, .22, r, -28, 62, 16), .05, M(P['rose'][2]), y=-.5)
def sparkplug():
    shape([[(.2, .98), (-.55, -.08), (-.06, -.08), (-.22, -.98), (.55, .14), (.06, .14)]], .26, .08, M(P['yellow'][1], rough=.25, coat=.7), smooth=1)
    ball(.7, -.1, .7, .08, M(P['rose'][1])); ball(-.72, -.1, -.6, .06, M(P['violet'][1])); shape([spark_pts(.2)], .05, .02, M(W), x=-.62, y=-.1, z=.6)
def agent():
    l, m, d = P['violet']
    rbox(0, 0, -.1, 1.6, .7, 1.25, .34, M(m)); rbox(0, -.32, -.1, 1.2, .1, .72, .2, M('#4B4480', rough=.2))
    for x in (-.3, .3): ball(x, -.38, -.05, .12, M('#E9FFF6', emit=1.0), scale=(1, .5, 1.25))
    cyl(0, 0, .65, .04, .3, M(d), rot=(0, 0, 0), bevel=0); ball(0, 0, .86, .11, M(P['rose'][1], emit=.3))
    for s in (-1, 1): rbox(s * .86, 0, -.1, .14, .3, .44, .06, M(d))

# ---------- system symbols
def wifi():
    k = M(P['blue'][2], rough=.3, coat=.5)
    for r in (.42, .82, 1.22): tube(arc(0, -.7, r, 42, 138, 28), .1, k)
    ball(0, 0, -.68, .15, k)
def battery():
    rbox(-.06, 0, 0, 1.7, .5, .95, .2, M(W, rough=.2, coat=.8)); rbox(.86, 0, 0, .14, .26, .4, .05, M(P['slate'][2]))
    rbox(-.22, -.22, 0, 1.1, .12, .62, .1, M(P['green'][1]))
def bell():
    l, m, d = P['yellow']; k = M(m, rough=.28, coat=.6)
    ball(0, 0, .28, .5, k); cyl(0, 0, -.1, .74, .8, k, rot=(0, 0, 0), bevel=.06, r2=.5); cyl(0, 0, -.52, .86, .14, M(d), rot=(0, 0, 0), bevel=.06)
    ball(0, 0, -.7, .17, M(P['amber'][2])); ball(0, 0, .82, .1, M(d))
def power():
    k = M(P['rose'][2], rough=.3, coat=.5)
    tube(arc(0, -.08, .72, 125, 415, 48), .12, k); tube([(0, .1), (0, .86)], .12, k)
def volume():
    l, m, d = P['violet']
    shape([[(-.85, -.26), (-.5, -.26), (-.05, -.68), (-.05, .68), (-.5, .26), (-.85, .26)]], .3, .07, M(m), smooth=1)
    for r in (.32, .66): tube(arc(.12, 0, r, -48, 48, 20), .085, M(d))
def lock():
    tube(arc(0, .22, .42, 0, 180, 24) , .11, M(P['slate'][1], metal=.6, rough=.25), caps=False)
    for x in (-.42, .42): cyl(x, 0, .1, .11, .3, M(P['slate'][1], metal=.6, rough=.25), rot=(0, 0, 0), bevel=0)
    rbox(0, 0, -.38, 1.35, .46, 1.05, .2, M(P['amber'][1])); ball(0, -.24, -.3, .13, M(DK)); rbox(0, -.24, -.5, .1, .06, .3, .03, M(DK))
def search():
    k = M(P['slate'][2], rough=.3)
    torus(-.18, 0, .2, .58, .1, k, rot=(90, 0, 0)); cyl(-.18, .02, .2, .56, .05, M(P['blue'][0], rough=.08, coat=1), bevel=.01)
    tube([(.3, -.28), (.8, -.78)], .14, M(P['rose'][1])); tube(arc(-.18, .2, .36, 110, 160, 8), .04, M(W), y=-.06)
def cloud():
    c = M(P['blue'][0], rough=.3, coat=.5)
    for (x, z, r) in ((-.55, -.12, .36), (-.12, .2, .52), (.42, .02, .42), (.75, -.2, .28)): ball(x, 0, z, r, c)
    rbox(.08, 0, -.3, 1.5, .5, .36, .17, c)
def shield():
    l, m, d = P['green']
    pts = [(0, .95), (.75, .68), (.75, .0), (.5, -.55), (0, -.95), (-.5, -.55), (-.75, .0), (-.75, .68)]
    shape([pts], .26, .08, M(m, rough=.28, coat=.6), smooth=2); tick(y=-.24, s=1.15, z=.02)
def key():
    k = M(P['amber'][1], metal=.5, rough=.25)
    o = flat([shape([circle(.42), circle(.17)], .2, .05, k, z=.55), rbox(0, 0, -.3, .2, .2, 1.1, .06, k), rbox(.2, 0, -.5, .3, .18, .16, .04, k), rbox(.16, 0, -.76, .22, .18, .14, .04, k)])
    group(o, rot=(0, 40, 0))
def clock():
    cyl(0, 0, 0, .92, .24, M(P['slate'][1]), bevel=.08); cyl(0, -.1, 0, .76, .1, M(W), bevel=.02)
    tube([(0, 0), (0, .5)], .055, M(DK), y=-.18); tube([(0, 0), (.36, -.18)], .055, M(P['rose'][2]), y=-.18); ball(0, -.2, 0, .08, M(DK))
    for a in range(0, 360, 90): ball(.62 * math.cos(math.radians(a)), -.15, .62 * math.sin(math.radians(a)), .04, M(P['slate'][2]))
def user():
    l, m, d = P['violet']; k = M(m, rough=.3, coat=.5)
    ball(0, 0, .42, .42, k); shape([arc(0, -.85, .78, 0, 180, 32)], .4, .14, k, smooth=0)
def star():
    pts = [((.95 if i % 2 == 0 else .45) * math.cos(math.radians(90 + i * 36)), (.95 if i % 2 == 0 else .45) * math.sin(math.radians(90 + i * 36))) for i in range(10)]
    shape([pts], .22, .1, M(P['yellow'][1], rough=.25, coat=.7), smooth=1, z=-.05)
def warning():
    shape([[(0, .92), (.95, -.72), (-.95, -.72)]], .26, .08, M(P['amber'][1], rough=.28, coat=.6), smooth=2)
    rbox(0, -.2, .08, .15, .1, .55, .07, M(DK)); ball(0, -.2, -.4, .09, M(DK))
def check():
    cyl(0, 0, 0, .9, .26, M(P['green'][1], rough=.28, coat=.6), bevel=.1); tick(s=1.25, r=.085)
def info():
    cyl(0, 0, 0, .9, .26, M(P['blue'][1], rough=.28, coat=.6), bevel=.1)
    rbox(0, -.18, -.14, .16, .1, .6, .07, M(W)); ball(0, -.18, .42, .1, M(W))
def moon():
    pts = arc(0, 0, .85, 50, 310, 48) + arc(.38, 0, .665, 281.7, 78.3, 40)
    shape([pts], .24, .09, M(P['yellow'][0], rough=.3, coat=.5), x=-.1)
    shape([spark_pts(.22)], .06, .03, M(P['violet'][1]), x=.6, y=0, z=.5); ball(.72, 0, -.1, .06, M(P['violet'][1]))

def appgrid():
    cols = [P['rose'][1], P['amber'][1], P['yellow'][1], P['green'][1], P['teal'][1], P['blue'][1], P['violet'][1], P['slate'][1], P['rose'][2]]
    for i in range(9):
        r, c = divmod(i, 3)
        rbox(-.58 + c * .58, 0, .58 - r * .58, .46, .3, .46, .13, M(cols[i], rough=.3, coat=.5))

def access():
    k = M(W, rough=.3)
    cyl(0, 0, 0, .92, .26, M(P['blue'][1], rough=.28, coat=.6), bevel=.1)
    ball(0, -.2, .5, .13, k); tube([(-.48, .22), (.48, .22)], .075, k, y=-.2); tube([(0, .22), (0, -.12)], .085, k, y=-.2)
    tube([(0, -.12), (-.26, -.58)], .075, k, y=-.2); tube([(0, -.12), (.26, -.58)], .075, k, y=-.2)

def restart():
    k = M(P['green'][2], rough=.3, coat=.5)
    tube(arc(0, -.05, .7, 110, 400, 48), .12, k, caps=False); ball(.7 * math.cos(math.radians(110)), 0, -.05 + .7 * math.sin(math.radians(110)), .12, k)
    shape([[(-.2, -.27), (.42, 0), (-.2, .27)]], .24, .06, k, x=.47, z=.5, rot=(90, 40, 0), smooth=.05)

def studio():
    # P-Type Studio: a violet window of code with a run button
    l, m, d = P['violet']
    rbox(0, 0, 0, 1.85, .34, 1.5, .2, M(m))
    rbox(0, -.16, -.1, 1.6, .08, 1.02, .1, M('#3A3566', rough=.25))
    for i, c in enumerate((P['rose'][1], P['amber'][1], P['green'][1])): ball(-.68 + i * .17, -.19, .58, .055, M(c))
    for i, (x, w, c) in enumerate(((0, .5, P['rose'][1]), (.14, .62, '#F3F0FF'), (.14, .4, P['teal'][1]), (0, .3, P['amber'][1]))):
        rbox(-.62 + x + w / 2, -.23, .22 - i * .2, w, .06, .085, .035, M(c, emit=.35))
    cyl(.5, -.24, -.3, .3, .1, M(P['green'][2]), bevel=.03)
    shape([[(-.1, .15), (.16, 0), (-.1, -.15)]], .05, .02, M('#F4FFF9', emit=.5), x=.5, y=-.31, z=-.3, smooth=1)

CATS = {
 'apps': dict(files=I.files, editor=editor, notes=I.notes, browser=I.browser, devices=devices, terminal=I.terminal, task_manager=taskmgr, system_monitor=monitor,
              kernel=chip, calculator=I.calculator, vega=I.vega, audio_mixer=mixer, images=images, calendar=calendar, hive_core=I.hive, personalise=personalise,
              getting_started=rocket, settings=I.settings, quick_settings=quick, disk_utility=disk, engram=engram, store=store, media=media, music=music, weather=weather, mail=mail, studio=studio),
 'places': dict(home=home, documents=documents, pictures=pictures, desktop=desktop, downloads=downloads, system=system, recycle_bin=I.bin),
 'files': dict(document=f_doc, text=f_text, image=f_image, audio=f_audio, video=f_video, code=f_code, archive=f_archive, app=f_app),
 'devices': dict(drive=drive, laptop=laptop, phone=phone, usb=usb, printer=printer, headphones=headphones),
 'agents': dict(vega=I.vega, quack=quack, gremlin=gremlin, wrench=wrench, town_crier=towncrier, sparkplug=sparkplug, agent=agent),
 'system': dict(wifi=wifi, battery=battery, bell=bell, power=power, volume=volume, lock=lock, search=search, cloud=cloud, shield=shield, key=key, clock=clock,
                user=user, accessibility=access, restart=restart, app_grid=appgrid, star=star, warning=warning, check=check, info=info, dark_mode=moon),
}
