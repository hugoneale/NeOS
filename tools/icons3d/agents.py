"""The five agent characters in the style of the icon pack. mood: sleep, idle, working; p: phase of the loop 0..1."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, lib
from lib import *
from icons import P, W, spark_pts
INK = '#3A2A33'
def M(c, **k): return mat(c, **k)
def pale(h, k):
    h = h.lstrip('#'); c = [int(h[i:i + 2], 16) for i in (0, 2, 4)]
    return '#%02X%02X%02X' % tuple(int(v + (250 - v) * k) for v in c)
S = lambda a: math.sin(2 * math.pi * a)

def face(fy, z, shut, mouth=True, dx=.3, s=1.0, ck=.2, cy=.02):
    k = M(INK, rough=.15, coat=.8)
    for sx in (-1, 1):
        x = sx * dx
        if shut:
            tube(arc(x, z + .04 * s, .1 * s, 200, 340, 10), .03 * s, k, y=fy)
        else:
            ball(x, fy, z, .105 * s, k, scale=(1, .55, 1.2))
            ball(x - .035 * s, fy - .06 * s, z + .05 * s, .036 * s, M(W, emit=.6))
        ball(sx * (dx + ck * s), fy + cy, z - .17 * s, .1 * s, M('#FF9FB0', rough=.5, coat=0), scale=(1.25, .3, .75))
    if mouth:
        tube(arc(0, z - .1 * s, .085 * s, 205, 335, 10), .027 * s, k, y=fy)

def quack(c, shut):
    y = M(c, rough=.3, coat=.5)
    ball(0, 0, -.05, .8, y, scale=(1, .85, .95))
    for a, b in (((-.03, .66), (-.16, .98)), ((.05, .66), (.2, .92))): tube([a, ((a[0] + b[0]) / 2 - .06, (a[1] + b[1]) / 2 + .04), b], .05, M(pale(P['yellow'][2], 0)), y=0)
    face(-.66, .08, shut, mouth=False, dx=.27, ck=.15, cy=.1)
    ball(0, -.68, -.22, .2, M(P['amber'][2], rough=.3, coat=.5), scale=(1.25, .7, .55))
def gremlin(c, shut):
    g = M(c, rough=.3, coat=.5)
    ball(0, 0, -.1, .72, g, scale=(1, .88, .95))
    for sx in (-1, 1):
        shape([[(sx * .45, .05), (sx * 1.12, .72), (sx * .2, .42)]], .2, .07, g, y=.05, smooth=.05)
        shape([[(sx * .52, .2), (sx * .92, .58), (sx * .36, .4)]], .06, .02, M('#FFC6CF'), y=-.1, smooth=.04)
    face(-.62, .02, shut, dx=.25, ck=.14, cy=.1)
    for x in (-.08, .08): cyl(x, -.64, -.2, .04, .09, M(W), rot=(180, 0, 0), bevel=0, r2=.012, verts=12)
def wrench(c, shut):
    pts = [(-.7, -.78), (.7, -.78), (.7, .78), (.26, .78), (.26, .36), (-.26, .36), (-.26, .78), (-.7, .78)]
    shape([pts], .5, .13, M(c, rough=.3, coat=.5), smooth=.16)
    face(-.4, -.08, shut, dx=.3)
    for x in (-.5, .5): ball(x, -.38, -.6, .045, M(W))
def herald(c, shut):
    k = M(c, rough=.3, coat=.5)
    rbox(0, 0, .12, 1.7, .6, 1.25, .26, k)
    shape([[(-.5, -.4), (-.05, -.4), (-.42, -.95)]], .36, .1, k, smooth=.06)
    face(-.32, .2, shut, dx=.34)
def kestrel(c, shut):
    o = cyl(0, 0, 0, .86, .5, M(c, rough=.3, coat=.5), bevel=.1, verts=8); o.rotation_euler[1] = math.radians(22.5)
    shape([[(.1, .5), (-.28, -.04), (-.03, -.04), (-.11, -.5), (.28, .07), (.03, .07)]], .06, .03, M('#FFF6D0', emit=.5), y=-.31, z=.42, smooth=.03, scale=.42)
    face(-.3, -.06, shut, dx=.3)

WHO = dict(quack=(quack, P['yellow'][1]), gremlin=(gremlin, P['green'][1]), wrench=(wrench, '#A9C6DC'), herald=(herald, P['rose'][1]), kestrel=(kestrel, P['amber'][1]))

def build(key, mood, p):
    fn, col = WHO[key]
    shut = mood == 'sleep' or (mood == 'idle' and p >= .74)
    fn(pale(col, .3) if mood == 'sleep' else col, shut)
    objs = [o for o in bpy.context.scene.objects if o.type in ('MESH', 'CURVE') and o.parent is None]
    if mood == 'sleep': g = group(objs, loc=(0, 0, -.1 + .015 * S(p)), rot=(0, 5, 0), scale=.84)
    elif mood == 'idle': g = group(objs, loc=(0, 0, -.06 + .05 * S(p)), scale=.86)
    else: g = group(objs, loc=(0, 0, -.06 + .1 * abs(S(p / 2))), rot=(0, 7 * S(p), 0), scale=.86)
    g.scale = (.86 if mood != 'sleep' else .84, .86, (.86 if mood != 'sleep' else .84) * (1 + (.03 * S(p) if mood == 'sleep' else 0)))
    if mood == 'sleep':
        for i in range(3):
            q = (p + i / 3) % 1
            ball(.62 + .2 * q, -.3, .5 + .5 * q, .035 + .05 * q, M(W, rough=.2))
    if mood == 'working':
        a = 2 * math.pi * p
        shape([spark_pts(.2)], .06, .03, M('#FFF3C4', emit=.6), x=.95 * math.cos(a) * .9, y=-.5 * math.sin(a) - .1, z=.78 + .12 * math.sin(a), rot=(90, 90 * p, 0))
        ball(-.95, -.3, -.6 + .3 * p, .05, M(pale(WHO[key][1], .2)))

if __name__ == '__main__':
    out, res, smp = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    moods = sys.argv[4].split(',') if len(sys.argv) > 4 else ['sleep', 'idle', 'working']
    frames = int(sys.argv[5]) if len(sys.argv) > 5 else 4
    os.makedirs(out, exist_ok=True)
    for key in WHO:
        for mood in moods:
            for f in range(frames):
                lib.setup(res, smp); build(key, mood, f / frames); lib.render(f'{out}/{key}-{mood}-{f}.png')
