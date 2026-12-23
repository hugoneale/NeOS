"""The shaders of the NeOS desktop. Each one is the GPU form of a drawing function that also exists for the processor; the
comment names it. The processor version is the reference: tests/test_gpu.py compares pictures of the two.

One quad is one instance of 16 whole numbers (gpu/draw.p writes them):
  0..3   the area to cover: x y w h
  4..7   kind and three numbers of its own (a b c)
  8..11  a second rectangle (the shape, or where to read)
  12..15 corner radius, colour 0xRRGGBB, two more numbers (p q)
Colours leave the pixel shader multiplied by their opacity, so one blend mode (1, 1 - alpha) serves everything."""
from shader_ir import Shader

ATLAS = 2048.0
FLAT = [(2, 'linear'), (4, 'flat'), (4, 'flat'), (4, 'flat'), (4, 'flat')]     # position in pixels, the three number groups, colour
CONSTS = 24                                                                     # pixel shader constants (gpu/draw.p fills them)

def vs():
    s = Shader('vs', [(2, 'int'), (4, 'int'), (4, 'int'), (4, 'int'), (4, 'int')], FLAT, consts=1)
    corner, q = s.itof(s.inp(0)), s.itof(s.inp(1))
    pos = q.xy + corner * q.zw
    c = s.const(0)                                                              # scale and offset from pixels to the clip square
    s.out(0, s.vec(pos * c.xy + c.zw, 0.0, 1.0))
    s.out(1, pos)
    for i in (2, 3, 4): s.out(i, s.itof(s.inp(i)))
    col = s.inp(4).y
    rgb = s.vec(s.itof((col >> 16) & 255), s.itof((col >> 8) & 255), s.itof(col & 255), 255.0)
    s.out(5, rgb * (1 / 255.0))
    return s

def fs(samplers):
    s = Shader('ps', FLAT, 1, consts=CONSTS, samplers=samplers)
    s.p, s.a, s.r, s.m, s.col = (s.inp(i) for i in range(5))
    s.px = s.floor(s.p)                                                         # whole pixel coordinates, as the processor counts
    return s

def sdf(s, p, rect, rad):
    """fx.p sdf: distance to a rounded rectangle, in pixels, negative inside"""
    half = rect.zw * 0.5
    q = s.abs(p - rect.xy - half) - (half - rad)
    qp = s.max(q, 0.0)
    return s.sqrt(s.dot2(qp, qp)) + s.min(s.max(q.x, q.y), 0.0) - rad

def cover(s, d): return s.clamp(0.5 - d, 0.0, 1.0)
def rgb(c): return ((c >> 16) / 255.0, (c >> 8 & 255) / 255.0, (c & 255) / 255.0)

# kinds of the quad shader; the same numbers are GK_* in gpu/draw.p
FILL, SHADOW, GLYPH, IMAGE, STROKE, RING, SNAP, STONE, PICTURE = range(1, 10)

def quad():
    """samplers: 0 glyphs, 1 images, 2 snapshot, 3 painted wallpaper (its alpha holds the grain of the gold edge), 4 picture viewer"""
    s = fs(5)
    k, res = s.a.x, s.var((0.0, 0.0, 0.0, 0.0))
    op = s.a.y * (1 / 256.0)
    def put(rgb, a): s.set(res, s.vec(rgb * a, a))
    with s.If(k < GLYPH - .5):                                                  # fx_fill, fx_shadow and glass_shadow
        with s.If(k < FILL + .5):
            put(s.col.xyz, cover(s, sdf(s, s.p, s.r, s.m.x)) * op)
        with s.Else():                                                          # a: darkness, p: dy, q: spread, b: 1 leaves out what the panel hides
            dy, spread = s.m.z, s.m.w
            d = sdf(s, s.vec(s.p.x, s.p.y - dy), s.r, s.m.x)
            t = s.clamp((spread - d) / spread, 0.0, 1.0)
            i = s.vec(s.px.y, s.px.x) - s.r.yx
            inside = (i.x >= s.m.x) & (i.x < s.r.w - s.m.x) & (i.y >= 1.0) & (i.y < s.r.z - 1.0) & (s.a.z > 0.5)
            put(s.col.xyz, s.sel(inside, 0.0, t * t * op))
    with s.Else():
        with s.If(k < IMAGE + .5):
            uv = (s.r.xy + s.p - s.r.zw) * (1 / ATLAS)
            with s.If(k < GLYPH + .5): put(s.col.xyz, s.tex(0, uv).x * op)      # glyph
            with s.Else(): s.set(res, s.tex(1, uv) * op)                        # img: already multiplied by its alpha
        with s.Else():
            with s.If(k < RING + .5):
                with s.If(k < STROKE + .5):                                     # ic_seg: ends in 1/16 px, a: opacity, p: width in 1/16 px
                    a, b = s.r.xy * (1 / 16.0), s.r.zw * (1 / 16.0)
                    ab, ap = b - a, s.p - a
                    t = s.clamp(s.dot2(ap, ab) / (s.dot2(ab, ab) + 0.004), 0.0, 1.0)
                    e = ap - ab * t
                    put(s.col.xyz, s.clamp(s.m.z * (1 / 32.0) + 0.5 - s.sqrt(s.dot2(e, e)), 0.0, 1.0) * op)
                with s.Else():                                                  # ux_ring
                    d = sdf(s, s.p, s.r, s.m.x)
                    put(s.col.xyz, s.sel((d < 1.0) & (d > -2.5), op, 0.0))
            with s.Else():
                with s.If(k < SNAP + .5):                                       # blend_rect: the kept picture over the new one
                    put(s.tex(2, s.p * s.const(1).xy).xyz, op)
                with s.Else():
                    with s.If(k < STONE + .5): stone(s, res)
                    with s.Else():                                              # picture viewer: r = image origin, zoom %, a b = image size
                        uv = s.floor((s.px - s.r.xy) * 100.0 / s.r.z)
                        s.set(res, s.vec(s.tex(4, (uv + 0.5) / s.const(1).zw).xyz, 1.0))
    s.out(0, res)
    return s

def stone(s, res):
    """theme_stone: polished marble with a gold edge"""
    size = (1 / 1920.0, 1 / 1080.0)
    q = s.px + (733.0, 517.0)
    q = s.vec(s.frac(q.x * (1 / 1024.0)) * 1024.0 + 300.5, s.frac(q.y * (1 / 1080.0)) * 1080.0 + 0.5)
    t = s.tex(3, q * size).xyz
    t = s.sel(t.x - t.z > 40.5 / 255, rgb(0xf1ede6), t)
    c = s.var(s.mix(t, rgb(0xfbf9f5), 196 / 256.0))
    d = sdf(s, s.p, s.r, s.m.x)
    with s.If(d > -4.0): s.set(c, s.mix(c, (1.0, 1.0, 1.0), 190 / 256.0))
    with s.If(d > -2.5):
        g = s.tex(3, (s.px + 0.5) * size).w * 255.0
        s.set(c, s.mix(rgb(0x9a6f17), rgb(0xf6dc8a), s.clamp((g - 70.0) * (2 / 256.0), 0.0, 1.0)))
    a = cover(s, d)
    s.set(res, s.vec(c * a, a))

def glass():
    """glass.p glass and gl_rim: a slab of thick glass. Samplers: 0 the sharp frame, 1 the small blurred one.
    a: bezel depth, tint opacity, pointer x and y in p q; r: the panel"""
    s = fs(2)
    B, tint_a = s.a.y, s.a.z * (1 / 256.0)
    o = s.r.xy - 24.0
    body = s.tex(1, ((s.px - o) * 0.25 + 0.5) * s.const(1).xy).xyz
    c = s.var(s.mix(body, s.col.xyz, tint_a))
    d = sdf(s, s.p, s.r, s.m.x)
    cov = cover(s, d)
    depth = s.floor(s.max(-d, 0.0))
    with s.If(depth < B):
        base = s.mix(body, s.col.xyz, tint_a)
        l, r = s.px - s.r.xy, s.px - s.r.xy - s.r.zw                            # from the near edges, from the far edges
        rad = s.m.x
        n = s.sel(l < rad, l - rad, s.sel(r >= -rad, r + rad, 0.0))
        e = s.sel(l < B, -1.0, s.sel(r >= -B, 1.0, 0.0))
        n = s.var(s.sel((s.abs(n.x) + s.abs(n.y)) < 0.5, e, n))
        n = n / (s.sqrt(s.dot2(n, n)) + 0.004)
        t = depth / B
        rise = s.sqrt(s.max(t * 2.0 - t * t, 0.0))
        off = s.min((1.0 - t) * B / (rise + 24 / 256.0), B)
        off = off * off / B
        scr = s.const(1).zw
        lo, hi = scr * 0.5, 1.0 - scr * 0.5
        at = lambda k: s.clamp((s.p - n * (off * k)) * scr, lo, hi)
        lens = s.vec(s.tex(0, at(14 / 16.0)).x, s.tex(0, at(1.0)).y, s.tex(0, at(18 / 16.0)).z)
        lens = s.mix(lens, s.col.xyz, tint_a * (1 / 3.0))
        s.set(c, s.mix(base, lens, s.clamp((1.0 - t) * 1.5, 0.0, 1.0)))
        with s.If(depth < 2.0):
            facing = (0.0 - n.x - n.y) * 0.707
            k = 40.0 + s.abs(facing) * s.sel(facing < 0.0, 60.0, 100.0)
            m = s.px - s.m.zw
            k = k + s.max(40000.0 - s.dot2(m, m), 0.0) * (150 / 40000.0)
            s.set(c, s.mix(c, (1.0, 1.0, 1.0), s.min(k, 230.0) * (1 / 256.0)))
    s.out(0, s.vec(c * cov, cov))
    return s

def down():
    """gl_take: the backdrop at quarter size. r: panel origin less the margin; const 1 zw: 1 / screen size"""
    s = fs(1)
    size = s.const(1).zw
    p = s.r.xy + s.px * 4.0 + 1.0
    lim = s.r.zw - 2.0
    p = s.min(s.max(p, 0.0), lim) + 0.5
    s.out(0, s.vec((s.tex(0, p * size).xyz + s.tex(0, (p + 1.0) * size).xyz) * 0.5, 1.0))
    return s

def blur(axis, rich=False):
    """blur_h and blur_v with radius 3 (a box of 7), inside the r.zw pixels in use"""
    s = fs(1)
    total = s.var((0.0, 0.0, 0.0))
    lim = s.r.zw - 1.0
    for i in range(-3, 4):
        q = s.min(s.max(s.px + ((i, 0.0) if axis == 0 else (0.0, i)), 0.0), lim) + 0.5
        s.set(total, total + s.tex(0, q * s.const(1).xy).xyz)
    c = total * (1 / 7.0) - 0.5 / 255                                           # the processor rounds down
    if rich:                                                                    # what is behind liquid glass gets a little richer
        l = c.x * 0.25 + c.y * 0.5 + c.z * 0.25
        c = l + (c - l) * 1.25
    s.out(0, s.vec(c, 1.0))
    return s

LQ = (241.0, 271.0)
def wave():
    """lq_wave and lq_drop: one step of the water. x: height now, y: the step before. Constants 8..15: drops (x, y, strength)"""
    s = fs(1)
    size = (1 / LQ[0], 1 / LQ[1])
    def h(dx, dy, at=None):
        q = s.px + (float(dx), float(dy))
        t = s.tex(0, (q + 0.5) * size)
        v = s.var(t.x)
        for k in range(4):
            c = s.const(8 + k)
            e = q - c.xy
            w = 24.0 - s.dot2(e * e, (4.0, 2.0))
            ok = (s.abs(e.x) < 2.5) & (s.abs(e.y) < 3.5) & (w > 0.0)
            s.set(v, v - s.sel(ok, c.z * w * (1 / 72.0), 0.0))
        return v, t.y
    now, old = h(0, 0)
    # (sum of the four neighbours) / 2 - the step before; the processor version adds a bias to keep numbers positive
    v = (h(-1, 0)[0] + h(1, 0)[0] + h(0, -1)[0] + h(0, 1)[0]) * 0.5 - old
    v = v * s.const(2).x                                                        # what damping leaves
    v = s.sel(s.abs(v) < 4.0, 0.0, v)
    edge = (s.px.x < 0.5) | (s.px.x > LQ[0] - 1.5) | (s.px.y < 0.5) | (s.px.y > LQ[1] - 1.5)
    s.out(0, s.vec(s.sel(edge, 0.0, v), s.sel(edge, 0.0, now), 0.0, 1.0))
    return s

def fsin(s, x): return s.sin(s.frac(x * (1 / 1024.0)) * 6.2831853) * 4096.0     # fx_sin

def bend():
    """lq_bend: how far the water bends the look-up at every node. Constant 2 yzw: the three clocks (0..1023)"""
    s = fs(1)
    size = (1 / LQ[0], 1 / LQ[1])
    t = s.const(2)
    t1, t2, t3 = t.y, t.z, t.w
    x, py = s.px.x, s.px.y * 4.0
    amp = 4.0 + py * (1 / 40.0)
    phase = s.sel(py > 620.0, py * 6.0 + 1860.0, py * 9.0) - t1
    wx = fsin(s, x * 9.0 + py * 0.5 + t2) * (1 / 40.0)
    dv = fsin(s, phase + wx) * amp * (1 / 4096.0) + fsin(s, py * 4.0 + x * 7.0 - wx + t2) * amp * (1 / 6000.0)
    du = fsin(s, py * 5.0 + x * 5.0 + t1) * amp * (1 / 2600.0)
    e = s.vec(x * 8.0 - 1210.0, (py - 660.0) * 2.0)                             # rings spreading from the droplet
    r = s.sqrt(s.dot2(e, e))
    g = s.max(620.0 - r, 0.0)
    dv = dv + fsin(s, r * 14.0 - t3) * g * g * (1 / 60000000.0)
    lim = (LQ[0] - 1, LQ[1] - 1)
    h = lambda dx, dy: s.tex(0, (s.min(s.max(s.px + (float(dx), float(dy)), 0.0), lim) + 0.5) * size).x
    s.out(0, s.vec(du + (h(1, 0) - h(-1, 0)) * 0.5, dv + (h(0, 1) - h(0, -1)) * 0.25, 0.0, 1.0))
    return s

def water():
    """lq_blit and lq_droplet: the colour field seen through the water. Samplers: 0 bend, 1 colour field.
    p q: where the screen starts in the 1920 x 1080 painting. Constant 3: drift, bob"""
    s = fs(2)
    q = s.px + s.m.zw
    n = s.tex(0, (q * (1 / 8.0, 1 / 4.0) + 0.5) * (1 / LQ[0], 1 / LQ[1]))
    k = s.const(3)
    u = (n.x * 4.0 + k.x) * (1 / 64.0) + s.floor(q.x * 0.5) * 0.5
    v = s.clamp(n.y + q.y + 100.0, 0.0, 1278.0)
    env = (1 / 512.0, 1 / 1280.0)
    c = s.var(s.tex(1, (s.vec(u, v) + 0.5) * env).xyz)
    for cy, alpha in ((620.0 + k.y, 1.0), (716.0 - k.y, 70 / 256.0)):
        n = (q - s.vec(1210.0, cy)) * (256 / 46.0)
        d2 = s.dot2(n, n)
        with s.If(d2 < 66000.0):
            nz = s.sqrt(s.abs(65536.0 - d2))
            uv = s.vec(302.0 + 512.0 - n.x * 150.0 / (nz + 90.0), s.clamp(720.0 - n.y * 380.0 / (nz + 120.0), 0.0, 1279.0))
            b = s.tex(1, (uv + 0.5) * env).xyz
            b = s.mix(b, rgb(0x050008), s.clamp(nz - 40.0, 0.0, 190.0) * (1 / 256.0))
            b = s.mix(b, rgb(0xffe4f4), s.max(86.0 - nz, 0.0) * (2 / 256.0))
            h = n + (100.0, 120.0)
            b = s.mix(b, (1.0, 1.0, 1.0), s.clamp((2600.0 - s.dot2(h, h)) * (1 / 1536.0), 0.0, 1.0))
            h = n - (90.0, 130.0)
            b = s.mix(b, rgb(0xffd8a0), s.max(1400.0 - s.dot2(h, h), 0.0) * (1 / 2048.0))
            s.set(c, s.mix(c, b, s.clamp((66000.0 - d2) * (1 / 2048.0), 0.0, 1.0) * alpha))
    s.out(0, s.vec(c, 1.0))
    return s

def ripple():
    """lq_ripple: still stone or satin seen through the moving water. Samplers: 0 water, 1 the painting. a: 1 while it moves"""
    s = fs(2)
    q = s.px + s.m.zw
    size = (1 / 1920.0, 1 / 1080.0)
    with s.If(s.a.y > 0.5):
        g = s.max(q * (1 / 8.0, 1 / 4.0), (0.0, 1.0))
        h = lambda dx, dy: s.tex(0, (g + (dx + .5, dy + .5)) * (1 / LQ[0], 1 / LQ[1])).x
        o = s.vec(h(1.0, 0.0) - h(-1.0, 0.0), h(0.0, 1.0) - h(0.0, -1.0)) * 0.5
        o = s.min(s.max(o, -48.0), 48.0)
        o = o - s.min(s.max(o, -1.0), 1.0)                                      # calm water is a plain copy
        c = s.tex(1, (q + o * 0.5 + 0.5) * size).xyz
        lit = (o.x + o.y) * (4.5 / 256.0)
        c = s.mix(c, (1.0, 1.0, 1.0), s.clamp(lit, 0.0, 110 / 256.0))
        c = s.mix(c, rgb(0x1a0d08), s.clamp(-lit, 0.0, 80 / 256.0))
        s.out(0, s.vec(c, 1.0))
    with s.Else():
        s.out(0, s.vec(s.tex(1, (q + 0.5) * size).xyz, 1.0))
    return s

def show():
    """the finished frame on its way to the screen: cross-fade (xfade_apply), brightness and night light (apps_post).
    Samplers: 0 the frame, 1 the frame before. Constant 4: red, green, blue, share of the new frame"""
    s = fs(2)
    uv = s.p * s.const(1).zw
    k = s.const(4)
    c = s.mix(s.tex(1, uv).xyz, s.tex(0, uv).xyz, k.w) * k.xyz
    s.out(0, s.vec(c, 1.0))
    return s

SHADERS = [('vs', vs()), ('quad', quad()), ('glass', glass()), ('down', down()), ('blurh', blur(0)), ('blurv', blur(1)), ('blurr', blur(1, True)),
           ('wave', wave()), ('bend', bend()), ('water', water()), ('ripple', ripple()), ('show', show())]
