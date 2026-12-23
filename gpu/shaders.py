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
FILL, SHADOW, GLYPH, IMAGE, STROKE, RING, SNAP, STONE, PICTURE, BUBBLE, HALO, GRAD, SPARK, THUMB = range(1, 15)

def quad():
    """samplers: 0 glyphs, 1 images, 2 snapshot, 3 painted wallpaper (its alpha holds the grain of the gold edge), 4 picture viewer, 5 small pictures"""
    s = fs(6)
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
                    with s.Else():
                        with s.If(k < PICTURE + .5):                            # picture viewer: r = image origin, zoom %, a b = image size
                            uv = s.floor((s.px - s.r.xy) * 100.0 / s.r.z)
                            s.set(res, s.vec(s.tex(4, (uv + 0.5) / s.const(1).zw).xyz, 1.0))
                        with s.Else():
                            with s.If(k < BUBBLE + .5): bubble(s, res)
                            with s.Else(): panel_kinds(s, k, res, put, op)
    s.out(0, res)
    return s

def panel_kinds(s, k, res, put, op):
    """shell/draw2.p: halo, grad and spark"""
    with s.If(k < HALO + .5):                                                   # a z: reach
        d = sdf(s, s.p, s.r, s.m.x)
        q = s.max(1.0 - d / s.a.z, 0.0)
        put(s.col.xyz, s.sel(d > 0.0, q * q * op, 0.0))
    with s.Else():
        with s.If(k < GRAD + .5):                                               # a z, a w, m z: red, green, blue at the right end
            c2 = s.vec(s.a.zw, s.m.z) * (1 / 255.0)
            put(s.mix(s.col.xyz, c2, (s.px.x - s.r.x) / s.r.z), cover(s, sdf(s, s.p, s.r, s.m.x)) * op)
        with s.If(k > SPARK + .5):                                              # a z: where the small picture starts in its texture
            put(s.tex(5, (s.px - s.r.xy + s.vec(0.5, s.a.z + 0.5)) * (1 / 116.0, 1 / 416.0)).xyz, cover(s, sdf(s, s.p, s.r, s.m.x)))
        with s.If((k > GRAD + .5) & (k < SPARK + .5)):                          # one piece of the line. a y, a z: its two heights in 1/16 px, a w: which piece, m x: how many
            f = s.clamp((s.px.x - s.r.x) * s.m.x / (s.r.z - 1.0) - s.a.w, 0.0, 1.0)
            f = f * f * (3.0 - f * 2.0)
            d = s.p.y - s.r.y - s.mix(s.a.y, s.a.z, f) * (1 / 16.0)
            fill = s.sel(d > 0.0, (s.r.w - (s.px.y - s.r.y)) / s.r.w * (90 / 256.0), 0.0)
            put(s.col.xyz, s.max(fill, s.clamp(1.375 - s.abs(d), 0.0, 1.0)))

def bubble(s, res):
    """lv_bubbles: r = centre in quarters of a pixel, radius. A bright rim, a white glint above, red light gathered below"""
    n = (s.p - s.r.xy * 0.25) / s.r.z
    d = s.dot2(n, n)
    ring = d * d * d * 0.55
    g = n + (0.35, 0.42)
    glint = s.max(1.0 - s.dot2(g, g) * 14.0, 0.0) * 0.9
    g = n - (0.30, 0.45)
    low = s.max(1.0 - s.dot2(g, g) * 4.0, 0.0) * 0.39
    c = s.vec(s.val(rgb(0xff9e99)) * ring, ring)
    c = c * (1.0 - low) + s.vec(s.val(rgb(0xe6402c)) * low, low)
    c = c * (1.0 - glint) + s.vec(glint, glint, glint, glint)
    s.set(res, c * s.clamp((1.0 - s.sqrt(d)) * s.r.z + 0.5, 0.0, 1.0))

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

def lava():
    """the lava inside the glass of the background, at half size. Sampler 0: assets/knot.bin, the near picture above the far one
    (blue green: place along the tube, red: across, alpha: length of the way through the lava).
    Constant 2: three clocks in turns; constants 8..15: the blobs (cosine and sine of the place along the tube, place across, size)"""
    s = fs(1)
    t = s.const(2)
    res = s.var((0.0, 0.0, 0.0, 0.0))
    for layer in (1, 0):                                                        # the far glass first
        m = s.tex(0, (s.px + (0.5, 0.5 + 540.0 * layer)) * (1 / 960.0, 1 / 1080.0))
        with s.If(m.w > 0.002):
            v = m.x * 2.0 - 1.0
            u = m.y * (255 * 256 * 6.2831853 / 65536) + m.z * (255 * 6.2831853 / 65536)
            # the flow folds: bend the place before asking the blobs
            u = u + s.sin(v * 3.1 + t.x) * 0.16 + s.sin(u * 5.0 - t.y) * 0.05
            v = v + s.sin(u * 3.0 + t.y) * 0.22 + s.sin(u * 7.0 - t.x) * 0.08
            c = s.vec(s.sin(u + 1.5707963), s.sin(u))
            f = s.var(0.0)
            for k in range(8):
                b = s.const(8 + k)
                w = s.max(1.0 - ((1.0 - s.dot2(c, b.xy)) * 9.0 + (v - b.z) * (v - b.z) * 0.7) * b.w, 0.0)
                s.set(f, f + w * w)
            thread = s.sin(u * 4.0 + v * 9.0 + t.z) * 0.5 + 0.5                 # fine threads drawn along the tube
            thread = thread * thread
            body = s.clamp((f - 0.16) * 3.2, 0.0, 1.0)
            body = body * body * (3.0 - body * 2.0)
            hot = s.clamp((f - 0.42) * 1.5, 0.0, 1.0)
            c = s.mix(rgb(0x8c0f16), rgb(0xe8361f), s.clamp(body * 0.75 + thread * 0.25, 0.0, 1.0))
            c = s.mix(c, rgb(0xff8a4a), hot * hot * 0.85)
            a = s.clamp(m.w * 1.5, 0.0, 1.0) * (0.10 + body * 0.78 + thread * (0.10 + body * 0.06))
            a = s.min(a, 0.94)
            s.set(res, res * (1.0 - a) + s.vec(c * a, a))
    s.out(0, res)
    return s

def lamp():
    """the whole background: the backdrop, the lava, the glass over it. Samplers: 0 the lava, 1 the glass.
    p q: where the screen starts in the 1920 x 1080 painting. Constant 3: how much the picture is washed out (light mode)"""
    s = fs(2)
    q = s.px + s.m.zw + 0.5
    uv = q * (1 / 1920.0, 1 / 1080.0)
    e = (q - (998.0, 529.0)) * (1.15 / 960, 1.35 / 960)
    g = 1.0 / (1.0 + s.dot2(e, e) * 2.2)                                        # a soft light behind the knot
    g = g * g
    c = s.mix(rgb(0x1f0a14), rgb(0x7c1f27), g)
    k = s.tex(1, uv)
    l = s.tex(0, uv)
    c = c * (1.0 - k.w)
    c = c * (1.0 - l.w) + l.xyz * 0.9
    c = c + k.xyz * (1.0 - l.w * 0.35)
    c = s.mix(c, rgb(0xf8e8e6), s.const(3).x)
    # a grain finer than one step of colour, so that the dark slopes show no bands
    r = s.frac(s.sin(s.frac(s.dot2(q, (0.0671, 0.00583))) * 52.98) * 437.58)
    s.out(0, s.vec(c + (r - 0.5) * (1 / 255.0), 1.0))
    return s

SHADERS = [('vs', vs()), ('quad', quad()), ('glass', glass()), ('down', down()), ('blurh', blur(0)), ('blurv', blur(1)), ('blurr', blur(1, True)),
           ('wave', wave()), ('ripple', ripple()), ('show', show()), ('lava', lava()), ('lamp', lamp())]
