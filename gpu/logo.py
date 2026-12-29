"""The glass of the Lava background: an infinity knot and a ribbon of clear glass with lava inside.

  trace   follows the light through the exact shapes, once for every place in a pixel. The glass and the camera stand still, so what
          it finds is kept: the light the glass itself sends (front, through) and where each look goes through the room of the lava
  flow    the lava of shell/fluid.p, drawn out smoothly to a finer grid, between its last two steps
  lamp    every frame: the lava as it is now, lit along the kept ways, under and over the kept light
  sway    every frame: that picture, floating

The shapes are formulas, so the picture is as sharp as the screen, whatever its size. tools/bake_knot.py traces the smaller picture the
processor uses with this very shader."""
import math
from shader_ir import Shader

IOR = 1.50                                      # glass
CORE = .68                                      # the room of the lava, as a share of the tube
TILT = math.radians(24)
ARC = ((0.015099, 3.14006), (0.0113, -0.00307))            # place along the knot against its angle: size and phase of the 2nd and 4th wave
FLOW = (2048.0, 256.0)
SODA = (1.1, 6.5, 7.2)                          # how fast soda takes red, green and blue from light, for a length of 1
SODA_GLOW = (1.20, .50, .44)                    # the light a deep layer of it sends itself
CLEAR = (-.020, -.080, -.070)                   # what the clear inside of the tube takes
CELLS = (512.0, 32.0)
SWAY = ((0.0, 1400.0), (0.0, 1250.0), (0.0, 700.0))            # the glass stands still: only the soda moves (as lv_sway of shell/lava.p)
SWAY_EDGE = 240.0

def curve(s, ob, t):
    """middle line of the tube at t: place, first and second derivative"""
    c, d, e = (s.var((0.0, 0.0, 0.0)) for _ in range(3))
    with s.If(ob < .5):
        a = s.sin(s.vec(t, t + math.pi / 2, t * 2.0, t * 2.0 + math.pi / 2))
        ca, sa = math.cos(TILT), math.sin(TILT)
        turn = lambda x, y, z: s.vec(x * ca - y * sa, x * sa + y * ca, z)
        s.set(c, turn(a.y * .80, a.z * .45, a.x * .20) + (.02, 30.0, 0.0))
        s.set(d, turn(a.x * -.80, a.w * .90, a.y * .20))
        s.set(e, turn(a.y * -.80, a.z * -1.80, a.x * -.20))
    with s.Else():
        # one strip from the left of the screen to the right: it leans back on itself, rises and falls, and swings in the depth
        a = s.sin(s.vec(t * 3.0, t * 3.0 + math.pi / 2, t * 2.1 + .6, t * 2.1 + .6 + math.pi / 2))
        b = s.sin(s.vec(t * 4.3 + 1.0, t * 4.3 + 1.0 + math.pi / 2, t * 2.6, t * 2.6 + math.pi / 2))
        s.set(c, s.vec(t + a.x * .26, a.z * .34 + b.x * .09, b.w * .20))
        s.set(d, s.vec(a.y * .78 + 1.0, a.w * .714 + b.y * .387, b.z * -.52))
        s.set(e, s.vec(a.x * -2.34, a.z * -1.4994 + b.x * -1.6641, b.w * -1.352))
    return c, d, e

def tube(s, ob, p, t):
    """the tube around the middle line at the point p, t: a first guess (a var, made better here).
    Distance, place in the cut (-1..1 at the glass), outward direction"""
    with s.Loop(3):
        c, d, e = curve(s, ob, t)
        o = p - c
        dd = s.dot(d, d)
        s.set(t, t + s.clamp(s.dot(o, d) / s.max(dd - s.dot(o, e), dd * .3), -.3, .3))
    c, d, e = curve(s, ob, t)
    o = p - c
    speed = s.sqrt(s.dot(d, d))
    D = d / speed
    up = s.norm(s.vec(0.0, 0.0, 1.0) - D * D.z)
    side = s.cross(D, up)
    knot = ob < .5
    tw = s.sel(knot, t * 2.0 + .6, t * 2.7 + .5)
    sc = s.sin(s.vec(tw, tw + math.pi / 2))
    A = side * sc.y + up * sc.x
    B = s.cross(D, A)
    w = s.sin(s.vec(s.sel(knot, t - .5, t * 5.0) + s.sel(knot, math.pi / 2, 0.0), s.sel(knot, t - .5, t * 5.0 + math.pi / 2)))
    r = s.vec(s.sel(knot, w.x * .02 + .175, w.x * .02 + .25), s.sel(knot, .140, .105))
    r1 = s.sel(knot, w.y * -.02, w.y * .10)                                     # how the width changes along the tube
    q = s.vec(s.dot(o, A), s.dot(o, B))
    a, b = q / r, q / (r * r)
    k0, k1 = s.sqrt(s.dot2(a, a)), s.sqrt(s.dot2(b, b))
    dist = s.sel(k1 < 1e-5, -r.y, k0 * (k0 - 1.0) / s.max(k1, 1e-5))
    # the twist, the turning of `up` and side with the curve, and the changing width lean the surface along the tube
    spin = s.sel(knot, 2.0, 2.7) - (d.x * e.y - d.y * e.x) / (d.x * d.x + d.y * d.y) * D.z
    lean = ((q.x * b.y - q.y * b.x) * spin - a.x * a.x * r1 / r.x) / (speed * s.max(1.0 - s.dot(o, e) / (speed * speed), .2))
    n = s.norm(A * b.x + B * b.y + D * lean)
    return dist, a, n

def strip(s, r, c, a, w, l):
    """a long lamp seen in direction r: its middle c, its long axis a, half width and half length (as sines)"""
    unit = lambda v: [x / math.sqrt(sum(y * y for y in v)) for x in v]
    c, a = unit(c), unit(a)
    b = unit([c[1] * a[2] - c[2] * a[1], c[2] * a[0] - c[0] * a[2], c[0] * a[1] - c[1] * a[0]])
    x, y, z = s.abs(s.dot(r, s.val(b))), s.abs(s.dot(r, s.val(a))), s.dot(r, s.val(c))
    return (1.0 - s.smooth(w * .6, w, x)) * (1.0 - s.smooth(l * .8, l, y)) * s.sel(z > 0.0, 1.0, 0.0)

def studio(s, r):
    """the light around the glass"""
    c = s.mix((1.02, .60, .56), (1.75, 1.62, 1.60), s.smooth(-.75, .55, r.y))
    for col, k, *at in (((1., .98, .97), 3.2, (-.35, .78, .55), (1, .25, 0), .26, .90), ((1., .97, .96), 2.2, (.85, .25, .45), (0, 1, .2), .16, .85),
                        ((1., .80, .77), 1.5, (-.85, -.30, .4), (.3, 1, 0), .13, .80), ((1., .70, .66), 1.2, (.1, -.95, .3), (1, 0, 0), .20, .90),
                        ((1., .86, .84), 1.6, (.25, .55, -.8), (1, -.3, 0), .12, .80), ((1., .74, .70), 1.1, (-.5, -.45, -.75), (.4, 1, 0), .12, .80)):
        c = c + s.val(tuple(x * k for x in col)) * strip(s, r, *at)
    # darker cards at both sides and below: clear glass in a pale room shows by its edges
    side = s.smooth(.45, .95, s.abs(r.x)) * (1.0 - s.smooth(.35, .95, s.abs(r.y)))
    return c * (s.val((1.0, 1.0, 1.0)) - s.val((.42, .62, .62)) * side)

def wall(s, p):
    """the backdrop: a soft light behind the knot"""
    e = (p - (.05, .02)) * (.62, .95)
    return s.mix((1.57, 1.355, 1.339), (1.826, 1.752, 1.734), s.exp2(s.dot2(e, e) * -2.308))

def bent(s, r, n, eta):
    """refract: the new direction, and how much is left under the root (below 0: the light stays inside)"""
    c = -s.dot(r, n)
    k = 1.0 - (1.0 - c * c) * (eta * eta)
    return r * eta + n * (c * eta - s.sqrt(s.max(k, 0.0))), k

def edge(s, c):
    """how much a glass surface throws back, c: cosine of the look on the side of the air"""
    x = 1.0 - s.clamp(c, 0.0, 1.0)
    return x * x * x * x * x * .97 + .03

def trace():
    """p q (m z w): where the screen starts in the 1920 x 1080 painting. Constant 2: place in the pixel, weight of this round.
    Sampler 0: first guesses for the knot's angle, 64 x 36 x 12 cells side by side (tools/bake_knot.py).
    Out: 0 front, 1 through, 2 3 way of the first tube (place along, across, deep, length; how far they change; which tube), 4 5 the second"""
    s = Shader('ps', [(2, 'linear'), (4, 'flat'), (4, 'flat'), (4, 'flat'), (4, 'flat')], 6, consts=24, samplers=1)
    c2 = s.const(2)
    v = (s.floor(s.inp(0)) + s.inp(3).zw + c2.xy) * (1 / 960.0, -1 / 540.0) + (-1.0, 1.0)
    v = v * (16 / 9.0, 1.0)
    r = s.var(s.norm(s.vec(v * .10, -1.0)))
    p = s.var(s.vec(v * .93, 1.0) + r * .3)
    zero3, zero4 = (0.0, 0.0, 0.0), (0.0, 0.0, 0.0, 0.0)
    front, thru, T = s.var(zero3), s.var(zero3), s.var((1.0, 1.0, 1.0))
    way = [s.var(zero4) for _ in range(4)]
    near = s.var((0.0, 0.0))                                                    # how far the knot and the ribbon are at least
    inside, k, turns = s.var(0.0), s.var(0.0), s.var(0.0)                       # in the glass now; tubes passed; bounces in this one
    ob, t = s.var(0.0), s.var(0.0)
    room, pa, st, long = s.var(0.0), s.var(2.0), s.var(0.0), s.var(0.0)         # in the lava's room; the step before: how far out, its length
    here, pq, e, best = s.var(zero3), s.var(zero3), s.var(zero3), s.var(0.0)
    seen, light = s.var(zero3), s.var(zero3)                                    # a look into the studio that this round asks for, and its weight
    ahead, jump = s.var(0.0), s.var(0.0)                                        # the last step through the air
    with s.Loop(700) as i:
        with s.If(inside < .5):
            s.set(ob, s.sel(near.x < near.y, 0.0, 1.0))
            with s.If(ob < .5):
                g = s.clamp((p * (1 / 1.85, 1 / 1.05, 2.0) * .5 + .5) * (63.0, 35.0, 11.0) + .5, 0.0, (63.0, 35.0, 11.0))
                g = s.floor(g)
                s.set(t, s.tex(0, s.vec((g.x + g.z * 64.0 + .5) * (1 / 768.0), (g.y + .5) * (1 / 36.0))).x * (255 * 2 * math.pi / 256))
            with s.Else(): s.set(t, p.x)
        d, q, n = tube(s, ob, p, t)
        s.set(light, zero3)
        with s.If(inside < .5):
            with s.If(ob < .5): s.set(near, s.vec(d, near.y))
            with s.Else(): s.set(near, s.vec(near.x, d))
            with s.If((d < -.001) & (jump > .002)):                             # a step too far, into the glass: half of it back
                s.set(jump, jump * .5); s.set(p, p - r * jump)
            with s.Else():
                with s.If(d < .0006):
                    f = edge(s, -s.dot(r, n))
                    s.set(seen, r - n * (s.dot(r, n) * 2.0)); s.set(light, T * f); s.set(ahead, s.sel(k < .5, 1.0, 0.0))
                    s.set(T, T * (1.0 - f))
                    x, _ = bent(s, r, n, 1 / IOR)
                    s.set(r, s.norm(x)); s.set(p, p + r * .003)
                    s.set(inside, 1.0); s.set(room, 0.0); s.set(pa, 2.0); s.set(turns, 0.0); s.set(best, 0.0)
                with s.Else():
                    go = s.max(s.min(near.x, near.y) * .65, .0008)
                    s.set(p, p + r * go); s.set(near, near - go); s.set(jump, go)
                    with s.If(p.z < -.62): s.brk()
        with s.Else():
            a = s.sqrt(s.dot2(q, q)) * (1 / CORE)
            u = s.sel(ob < .5, t * (.5 / math.pi) + s.sin(t * 2.0 + ARC[0][1]) * ARC[0][0] + s.sin(t * 4.0 + ARC[1][1]) * ARC[1][0], (t + 2.1) * (1 / 4.2))
            s.set(here, s.vec(u, q * (1 / CORE)))
            with s.If((room < .5) & (a < 1.0)):
                f = s.sel(pa < 1.5, s.clamp((pa - 1.0) / s.max(pa - a, 1e-4), 0.0, 1.0), 1.0)
                s.set(e, s.mix(here, pq, 1.0 - f)); s.set(room, 1.0); s.set(long, st * (1.0 - f) - st)
            with s.If(room > .5):
                s.set(long, long + st)
                with s.If(a >= 1.0):
                    f = s.clamp((1.0 - pa) / s.max(a - pa, 1e-4), 0.0, 1.0)
                    x = s.mix(pq, here, f) - e
                    l = long - st * (1.0 - f)
                    s.set(room, 0.0)
                    with s.If((l > best) & (k < 1.5)):                          # the longest way of this tube counts
                        s.set(best, l)
                        x = s.vec(x.x - s.floor(x.x + .5), x.yz, ob)
                        with s.If(k < .5): s.set(way[0], s.vec(e, l)); s.set(way[1], x)
                        with s.Else(): s.set(way[2], s.vec(e, l)); s.set(way[3], x)
            s.set(pa, a); s.set(pq, here)
            with s.If(d > -.0003):
                s.set(p, p - r * (d / s.max(s.dot(r, n), .12)))
                m = -n
                x, left = bent(s, r, m, IOR)
                back = r - m * (s.dot(r, m) * 2.0)
                f = edge(s, s.sqrt(s.max(left, 0.0)))
                with s.If((left < 0.0) & (turns < 7.5)):
                    s.set(r, s.norm(back)); s.set(p, p + r * .003); s.set(turns, turns + 1.0); s.set(room, 0.0); s.set(pa, 2.0)
                with s.Else():
                    s.set(seen, back); s.set(light, T * f * .6); s.set(ahead, 0.0)
                    s.set(T, T * s.sel(left < 0.0, .4, 1.0 - f))
                    s.set(r, s.norm(s.sel(left < 0.0, r, x)))
                    s.set(inside, 0.0); s.set(near, s.sel(ob < .5, s.val((9.0, 0.0)), s.val((0.0, 9.0)))); s.set(k, k + 1.0)
            with s.Else():
                s.set(st, s.clamp(d * -.6, .002, .02))
                s.set(p, p + r * st); s.set(T, T * s.exp2(st * s.val((-.020, -.060, -.055))))
        with s.If(light.x + light.y > 1e-5):
            c = studio(s, seen) * light
            with s.If(ahead > .5): s.set(front, front + c)
            with s.Else(): s.set(thru, thru + c)
        with s.If(k > 2.5): s.brk()
    # what leaves the glass sees the backdrop close by, and the lamps when it leaves sideways
    with s.If(k > .5):
        b = wall(s, p.xy + r.xy * s.min(.5 / s.max(-r.z, .2), 1.2))
        s.set(thru, thru + T * s.mix(studio(s, r), b, s.smooth(.05, .6, -r.z)))
    with s.Else(): s.set(thru, wall(s, v * .93))
    w = c2.z
    fine = lambda c: s.min(s.max(c, 0.0), 40.0)
    s.out(0, s.vec(fine(front) * w, w)); s.out(1, s.vec(fine(thru) * w, w))
    for j in range(4): s.out(2 + j, way[j])
    return s

def flow():
    """samplers: 0 the lava one step ago, 1 now: 512 x 64 cells, the knot above the ribbon; red: how full the tube is, blue and green: which way is up in its cut, across and deep.
    Constant 2 x: how much of the new step. A cubic through 4 x 4 cells, so that no cell shows"""
    s = Shader('ps', [(2, 'linear'), (4, 'flat'), (4, 'flat'), (4, 'flat'), (4, 'flat')], 1, consts=24, samplers=2)
    p = s.floor(s.inp(0)) + .5
    q = p * (CELLS[0] / FLOW[0], CELLS[1] * 2 / FLOW[1]) - .5
    f = s.frac(q); b = s.floor(q)
    row = s.sel(p.y < FLOW[1] / 2, 0.0, CELLS[1])
    g = 1.0 - f
    w = [g * g * g * (1 / 6.0), (f * f * f * 3.0 - f * f * 6.0 + 4.0) * (1 / 6.0), (g * g * g * 3.0 - g * g * 6.0 + 4.0) * (1 / 6.0), f * f * f * (1 / 6.0)]
    total = s.var((0.0, 0.0, 0.0, 0.0))
    for j in range(4):
        for i in range(4):
            x = (b.x + float(i - 1) + .5) * (1 / CELLS[0])
            y = (s.clamp(b.y + float(j - 1) - row, 0.0, CELLS[1] - 1) + row + .5) * (.5 / CELLS[1])
            uv = s.vec(s.frac(x), y)
            c = s.mix(s.tex(0, uv), s.tex(1, uv), s.const(2).x)
            s.set(total, total + c * (w[i].x * w[j].y))
    s.out(0, s.vec(total.x, total.z, total.y, 1.0))
    return s

def lamp():
    """samplers: 0..5 what trace found, 6 the lava now (flow). p q: where the screen starts in the 1920 x 1080 painting"""
    s = Shader('ps', [(2, 'linear'), (4, 'flat'), (4, 'flat'), (4, 'flat'), (4, 'flat')], 1, consts=24, samplers=7)
    px = s.floor(s.inp(0))
    uv = (px + .5) * s.const(1).zw
    at = lambda i: s.tex(i, uv)
    # the ways are kept for the middle of the pixel only. Where they break off, at the edge of a tube or of something seen in the
    # glass, the lava is mixed with that of the four pixels around, and no stairs show
    jump = s.var(0.0)
    def breaks(i, k):
        e = at(i)
        for d in ((1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)):
            x = s.abs(s.tex(i, uv + s.const(1).zw * d).yzw - e.yzw) * k
            s.set(jump, s.max(jump, s.max(s.max(x.x, x.y), x.z)))
    breaks(2, (5.0, 5.0, 9.0))
    with s.If(at(2).w > .002): breaks(3, (4.0, 4.0, 1.0)); breaks(4, (5.0, 5.0, 9.0))
    total, left = s.var((0.0, 0.0, 0.0)), s.var((0.0, 0.0, 0.0))
    def lava(ob, x, y):
        y = s.clamp(y * .5 + .5, .5 / 128, 1 - .5 / 128)
        return s.tex(6, s.vec(s.frac(x), y * .5 + ob * .5))
    def deep(l, v, w):
        """above 0 in the soda: under its surface. l: how full the tube is there (0..1), and which way is up in its cut"""
        return (l.x * 2.0 - 1.0) - (v * (l.y * 2.0 - 1.0) + w * (l.z * 2.0 - 1.0)) * (255 / 254.0)
    with s.Loop(5) as turn:
        with s.If((turn > .5) & (jump < 1.0)): s.brk()
        d = s.vec(s.sel(s.abs(turn - 1.5) < .9, turn * 2.0 - 3.0, 0.0), s.sel(turn > 2.5, turn * 2.0 - 7.0, 0.0))
        here = uv + s.const(1).zw * d
        c, T = s.var((0.0, 0.0, 0.0)), s.var((1.0, 1.0, 1.0))
        for i in (0, 1):
            e = s.tex(2 + 2 * i, here)
            with s.If(e.w > .002):
                x = s.tex(3 + 2 * i, here)
                ob = s.sel(x.w > .5, 1.0, 0.0)
                N = 12
                got, first, before = s.var(0.0), s.var(-1.0), s.var(0.0)
                with s.Loop(N) as j:
                    k = (j + .5) * (1.0 / N)
                    p = e.xyz + x.xyz * k
                    l = lava(ob, p.x, 0.0)
                    v = s.clamp(deep(l, p.y, p.z) * 9.0 + .5, 0.0, 1.0)
                    s.set(first, s.sel((v > .5) & (first < 0.0), s.sel(j < .5, 0.0, k - (v - .5) / s.max(v - before, .01) * (1.0 / N)), first))
                    s.set(before, v); s.set(got, got + v)
                with s.If(got > .01):
                    # soda is clear: it takes green and blue from the light behind it over its length, and sends a little of its own
                    solid = 1.0 - s.exp2(got * e.w * s.val((-SODA[0] * 1.4427 / N, -SODA[1] * 1.4427 / N, -SODA[2] * 1.4427 / N)))
                    shine = s.var(0.0)
                    with s.If(first > 0.0):                                         # the look meets the surface itself: the sky of the room lies on it
                        p = e.xyz + x.xyz * first
                        dx = .004
                        gx = lava(ob, p.x + dx, 0.0).x - lava(ob, p.x - dx, 0.0).x
                        s.set(shine, s.clamp(.10 + s.abs(gx) * 6.0, 0.0, .45))
                    s.set(c, c + T * (solid * s.val(SODA_GLOW) + s.val((1.0, .95, .94)) * (shine * (1.0 - solid.y * .5))))
                    s.set(T, T * (1.0 - solid) * (1.0 - shine * .5))
                s.set(T, T * s.exp2(e.w * s.val(CLEAR)))                            # the glass itself and the air in it
        k = s.sel(jump < 1.0, 1.0, s.sel(turn < .5, 1 / 3.0, 1 / 6.0))
        s.set(total, total + c * k); s.set(left, left + T * k)
    c = at(0).xyz + total + left * at(1).xyz
    top = s.max(s.max(c.x, c.y), c.z)
    c = c / (1.0 + s.max(top - .7, 0.0) * .75)                                  # bright lamps roll off
    s.out(0, s.vec(c, 1.0))
    return s

def sway():
    """the glass hangs in a liquid too: the finished lamp, moved a little and never the same way (the field is in lava.p, lv_sway).
    Sampler 0: the lamp. Constant 1: 1 / size of the screen. Constant 2: three angles and the turn. Sharper than a straight mix of pixels: a cubic
    through 4 x 4 of them"""
    s = Shader('ps', [(2, 'linear'), (4, 'flat'), (4, 'flat'), (4, 'flat'), (4, 'flat')], 1, consts=24, samplers=1)
    px = s.floor(s.inp(0))
    size, k = s.const(1).zw, s.const(2)
    q = px + s.inp(3).zw
    e = s.min(px, 1.0 / size - 1.0 - px) * (1 / SWAY_EDGE)                       # still at the edges of the screen
    e = s.clamp(e, 0.0, 1.0); e = e * e * (3.0 - e * 2.0)
    x, y = q.x - 960.0, q.y - 540.0
    tau = 2 * math.pi
    w = s.sin(s.vec(y * (tau / SWAY[0][1]) + k.x, x * (tau / SWAY[1][1]) + k.y, x * (tau / SWAY[2][1]) + k.z))
    d = s.vec(w.x * SWAY[0][0] - k.w * y, w.y * SWAY[1][0] + w.z * SWAY[2][0] + k.w * x) * (e.x * e.y)
    p = px + d
    b = s.floor(p); f = p - b
    f2 = f * f; f3 = f2 * f
    ws = [f2 - (f3 + f) * .5, f3 * 1.5 - f2 * 2.5 + 1.0, f2 * 2.0 - f3 * 1.5 + f * .5, (f3 - f2) * .5]
    total = s.var((0.0, 0.0, 0.0))
    lo, hi = s.var((9.0, 9.0, 9.0)), s.var((0.0, 0.0, 0.0))
    for j in range(4):
        for i in range(4):
            c = s.tex(0, (b + (i - .5, j - .5)) * size).xyz
            s.set(total, total + c * (ws[i].x * ws[j].y))
            if i in (1, 2) and j in (1, 2): s.set(lo, s.min(lo, c)); s.set(hi, s.max(hi, c))
    c = s.min(s.max(total, lo), hi)                                             # no brighter and no darker than the pixels around: no rims
    q = q + .5                                                                  # a grain finer than one step of colour: no bands
    r = s.frac(s.sin(s.frac(s.dot2(q, (0.0671, 0.00583))) * 52.98) * 437.58)
    s.out(0, s.vec(c + (r - .5) * (1 / 255.0), 1.0))
    return s
