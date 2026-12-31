#!/usr/bin/env python3
"""Makes assets/knot.bin: what NeOS has to know about the glass of the Lava background before it starts.
   tools/bake_knot.py [OUT_DIR]     -> OUT_DIR/knot.bin (default assets/), and pictures to look at when OUT_DIR is given
Needs numpy, moderngl, Pillow and P-Type; a software OpenGL is enough (about half a minute). The result is in the repository, so only
someone who changes the shape or the light has to run this.
With a 3D card NeOS traces the glass itself, as fine as the screen. Without one it uses the picture made here, by the
same shader (gpu/logo.py trace), so that both show the same glass. Parts of the file, each from a multiple of 8 bytes on; the first
nine numbers say where they start:
  0 first guesses for the knot's angle, 64 x 36 x 12 cells side by side, one byte each (256 is a turn)
  1 the pull along and across the tube and what the lamp and the air do there: 512 places of the knot, then of the ribbon; 4 x i16, 4096 is 1
  2 front: the light the glass throws back, 1920 x 1080: blue green red, and how much of the pixel is glass (0..7)
  3 through: the light behind it, as the clear liquid colours it: blue green red
  4 the way through the lava's room of the first tube, 960 x 540: place along (16 bits), across, deep (0..255 for -1..1)
  5 the rest of it: change along (127 is none, 1/508 a step), across and deep at the far end, length (7 bits, 1/300 a step), top bit: ribbon
  6 7 the same for the second tube. All four reach two pixels past the glass
  8 which way is up in the cut of each tube, as soda lies in it: 512 places of the knot, then of the ribbon; 2 x i16 (across, deep), 4096 is 1
Parts 2 to 7 are packed. Four u32 say where in the part the rows, the numbers and the glass start, and 0. Rows: u16 empty pixels, u16 pixels that
follow ... until the row is full. Numbers, half a byte at a time, for the values of each pixel in turn: how far the value is from the middle
of the pixels to the left and above (above alone or left alone where the other is empty, 0 without both), as 0 -1 1 -2 2 ...; 0..10 as they are,
11 all values of this pixel are 0, 12..14 and another half: 11 + 16 (first - 12) + second, 15: four halves follow, highest first. Glass, part 2 only: u32 pixels << 8 | value"""
import math, os, struct, sys
import tempfile
import numpy as np, moderngl
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'gpu'))
import logo, fluid
from shader_ir import V, packed

SS = 4                                          # rays a pixel, each way
GX, GY, GZ = 64, 36, 12
CELLS = 512

def glsl(s):
    """a pixel shader of gpu/shader_ir.py as OpenGL text. Answers of comparisons are 1.0 and 0.0 here"""
    code, nt = packed(s)
    L = ['#version 430', 'layout(std140, binding=0) uniform C { vec4 c[%d]; };' % s.consts, 'uniform vec4 v3;']
    L += ['uniform sampler2D s%d;' % i for i in range(s.samplers)] + ['layout(location=%d) out vec4 o%d;' % (i, i) for i in range(s.outputs)]
    L += ['void main(){ vec4 r[%d]; vec4 v0 = vec4(gl_FragCoord.xy, 0, 0);' % max(nt, 1)]
    def src(x, n):
        if x.file == 'k': t = 'vec4(%s)' % ', '.join('%.9g' % (x.reg[c] if c < len(x.reg) else 0) + ('' if any(ch in '%.9g' % (x.reg[c] if c < len(x.reg) else 0) for ch in '.en') else '.') for c in range(4))
        else: t = {'t': 'r[%d]', 'v': 'v%d', 'c': 'c[%d]'}[x.file] % x.reg
        return ('-' if x.neg else '') + '(' + t + ').' + ''.join('xyzw'[x.swz[k if x.n > 1 else 0]] for k in range(n))
    two = dict(add='%s + %s', mul='%s * %s', div='%s / %s', min='min(%s, %s)', max='max(%s, %s)')
    two['and'], two['or'] = '(%s) * (%s)', 'max(%s, %s)'
    one = dict(mov='%s', floor='floor(%s)', frac='fract(%s)', sqrt='sqrt(%s)', sin='sin(%s)', exp2='exp2(%s)')
    for name, d, a in code:
        if name in ('else', 'endif', 'loop', 'endloop', 'brk'): L.append({'else': '} else {', 'endif': '}', 'loop': 'for(;;){', 'endloop': '}', 'brk': 'break;'}[name]); continue
        if name == 'if': L.append('if (%s != 0.) {' % src(a[0], 1)); continue
        if name == 'out': L.append('o%d = %s;' % (d, src(a[0], 4))); continue
        n = len(d.swz); to = 'r[%d].%s = ' % (d.reg, ''.join('xyzw'[c] for c in d.swz)); ty = 'float' if n == 1 else 'vec%d' % n
        if name == 'tex': e = 'textureLod(s%d, %s, 0.)' % (a[1], src(a[0], 2))
        elif name == 'dp2': e = 'dot(%s, %s)' % (src(a[0], 2), src(a[1], 2))
        elif name in ('lt', 'ge'): e = '%s(%s(%s, %s))' % (ty, dict(lt='lessThan', ge='greaterThanEqual')[name], src(a[0], n), src(a[1], n)) if n > 1 else 'float(%s %s %s)' % (src(a[0], 1), dict(lt='<', ge='>=')[name], src(a[1], 1))
        elif name == 'sel': e = ('mix(%s, %s, notEqual(%s, vec%d(0)))' % (src(a[2], n), src(a[1], n), src(a[0], n), n)) if n > 1 else '(%s != 0. ? %s : %s)' % (src(a[0], 1), src(a[1], 1), src(a[2], 1))
        elif name in two: e = two[name] % (src(a[0], n), src(a[1], n))
        else: e = one[name] % src(a[0], n)
        L.append(to + e + ';')
    return '\n'.join(L + ['}'])

def turn(x, y, z): return np.stack([x * math.cos(logo.TILT) - y * math.sin(logo.TILT), x * math.sin(logo.TILT) + y * math.cos(logo.TILT), z], 1)
def knot(t): return turn(.80 * np.cos(t), .45 * np.sin(2 * t), .20 * np.sin(t)) + (.02, 30, 0)
def ribbon(t): return np.stack([t + .26 * np.sin(3 * t), .34 * np.sin(2.1 * t + .6) + .09 * np.sin(4.3 * t + 1), .20 * np.cos(2.6 * t)], 1)

def guesses():
    """for every cell of the space the angle of the nearest point of the knot"""
    t = np.arange(256) / 256 * 2 * np.pi; c = knot(t)
    z, y, x = np.meshgrid(*(np.linspace(-b, b, n) for b, n in ((.5, GZ), (1.05, GY), (1.85, GX))), indexing='ij')
    p = np.stack([x, y, z], -1).reshape(-1, 1, 3)
    n = np.concatenate([((q - c[None]) ** 2).sum(-1).argmin(1) for q in np.array_split(p, 32)]).reshape(GZ, GY, GX)
    return np.concatenate(list(n), 1).astype(np.uint8)                          # the layers side by side

def ups():
    """which way is up in the cut of the tube, in its own two directions (the first is across, the second deep), as soda lies in it"""
    out = []
    for ob in (0, 1):
        n = 8192
        t = np.arange(n) / n * 2 * np.pi if ob == 0 else np.linspace(-2.1, 2.1, n, endpoint=False)
        c = (knot, ribbon)[ob](t); d = np.gradient(c, axis=0) if ob else np.roll(c, -1, 0) - np.roll(c, 1, 0)
        l = np.linalg.norm(d, axis=1); s = np.cumsum(l) / l.sum(); D = d / l[:, None]
        up = np.array([0, 0, 1.]) - D * D[:, 2:]; up /= np.linalg.norm(up, axis=1)[:, None]
        tw = (2 * t + .6 if ob == 0 else t * 2.7 + .5)[:, None]
        A = np.cross(D, up) * np.cos(tw) + up * np.sin(tw); B = np.cross(D, A)
        w = np.sin(t - .5 + np.pi / 2) if ob == 0 else np.sin(t * 5.0)
        r = (w * .02 + .175, np.full(n, .140)) if ob == 0 else (w * .02 + .25, np.full(n, .105))
        v = np.stack([A[:, 1] * r[0], B[:, 1] * r[1]], 1); v /= np.maximum(np.linalg.norm(v, axis=1), 1e-6)[:, None]
        at = lambda a: np.interp((np.arange(CELLS) + .5) / CELLS, s, a)
        e = np.stack([at(v[:, 0]), at(v[:, 1])], 1); out.append(e / np.maximum(np.linalg.norm(e, axis=1), 1e-6)[:, None])
    return np.concatenate(out)

def pull():
    """gravity in the tube's own directions, and where the lamp heats (+) and the air cools (-)"""
    out = []
    for ob in (0, 1):
        n = 8192
        t = np.arange(n) / n * 2 * np.pi if ob == 0 else np.linspace(-2.1, 2.1, n, endpoint=False)
        c = (knot, ribbon)[ob](t); d = np.gradient(c, axis=0) if ob else np.roll(c, -1, 0) - np.roll(c, 1, 0)
        l = np.linalg.norm(d, axis=1); s = np.cumsum(l) / l.sum(); D = d / l[:, None]
        up = np.array([0, 0, 1.]) - D * D[:, 2:]; up /= np.linalg.norm(up, axis=1)[:, None]
        tw = (2 * t + .6 if ob == 0 else t * 2.7 + .5)[:, None]
        A = np.cross(D, up) * np.cos(tw) + up * np.sin(tw)
        at = lambda a: np.interp((np.arange(CELLS) + .5) / CELLS, s, a)
        y = at(c[:, 1]); y = (y - y.min()) / (y.max() - y.min())
        sm = lambda a, b: (lambda q: q * q * (3 - 2 * q))(np.clip((y - a) / (b - a), 0, 1))
        out.append(np.stack([at(-D[:, 1]), at(-A[:, 1]), np.roll(sm(.34, .10) - sm(.66, .90), 20), y], 1))      # the lamp stands a little to one side: the lava goes round
    return np.round(np.concatenate(out) * 4096).astype('<i2')

FIELDS = {2: (8, 8, 8), 3: (8, 8, 8), 4: (16, 8, 8), 5: (8, 8, 8, 8), 6: (16, 8, 8), 7: (8, 8, 8, 8)}       # bits of each value, lowest first
def pack(on, img, bits, cover=None):
    """on: which pixels are there"""
    rows, h, w = bytearray(), *on.shape
    for row in on:
        e = np.flatnonzero(np.diff(np.concatenate([[0], row.astype(int), [0]]))).reshape(-1, 2); x = 0
        for a, b in e: rows += struct.pack('<2H', a - x, b - a); x = b
        if x < w: rows += struct.pack('<2H', w - x, 0)
    there = on & (img != 0); left, up = np.zeros_like(on), np.zeros_like(on); left[:, 1:], up[1:] = there[:, :-1], there[:-1]; z, at = [], 0
    for n in bits:
        v = (img >> at & (1 << n) - 1).astype(np.int64); at += n
        l, u = np.zeros_like(v), np.zeros_like(v); l[:, 1:], u[1:] = v[:, :-1], v[:-1]
        d = v - np.where(left & up, l + u >> 1, np.where(left, l, np.where(up, u, 0))); m = 1 << n
        d = (d + m // 2) % m - m // 2; z.append(np.where(d < 0, -2 * d - 1, 2 * d)[on])
    z = np.stack(z, 1).ravel(); half = np.full((len(z), 5), -1, np.int8)
    a, b, c = z < 11, (z >= 11) & (z < 59), z >= 59
    half[a, 0] = z[a]; half[b, 0] = 12 + (z[b] - 11) // 16; half[b, 1] = (z[b] - 11) % 16; half[c, 0] = 15
    for k in range(4): half[c, 1 + k] = z[c] >> 12 - 4 * k & 15
    still = np.repeat(z.reshape(-1, len(bits)).max(1) == 0, len(bits)); half[still] = -1; half[::len(bits)][still[::len(bits)], 0] = 11
    q = half[half >= 0].astype(np.uint8); q = np.pad(q, (0, len(q) & 1)); num = (q[::2] | q[1::2] << 4).tobytes()
    rows += b'\0' * (-len(rows) % 4); num += b'\0' * (-len(num) % 4); cov = b''
    if cover is not None:
        c = cover[on].astype(np.uint32); e = np.flatnonzero(np.diff(c)) + 1; e = np.concatenate([[0], e, [len(c)]]); cov = (np.diff(e).astype('<u4') << 8 | c[e[:-1]]).astype('<u4').tobytes()
    return struct.pack('<4I', 16, 16 + len(rows), 16 + len(rows) + len(num), 0) + rows + num + cov

class Stage:
    """runs the shaders of gpu/logo.py as NeOS does"""
    def __init__(b, w, h):
        b.w, b.h, b.gl = w, h, moderngl.create_standalone_context(backend='egl')
        b.ub = b.gl.buffer(reserve=24 * 16)
        vs = '#version 430\nvoid main(){ gl_Position = vec4(vec2(gl_VertexID & 1, gl_VertexID >> 1) * 4. - 1., 0, 1); }'
        b.pr = {n: b.gl.program(vertex_shader=vs, fragment_shader=glsl(getattr(logo, n)())) for n in ('trace', 'flow', 'lamp')}
        b.va = {n: b.gl.vertex_array(p, []) for n, p in b.pr.items()}
    def tex(b, a, dtype='f4', lin=False):
        a = np.ascontiguousarray(a); t = b.gl.texture((a.shape[1], a.shape[0]), a.shape[2], a.tobytes(), dtype=dtype, alignment=1)
        t.repeat_x = t.repeat_y = False; t.filter = (moderngl.LINEAR if lin else moderngl.NEAREST,) * 2; return t
    def run(b, name, outs, texs, consts, pq=(0, 0)):
        c = np.zeros((24, 4), 'f4')
        for k, v in consts.items(): c[k, :len(v)] = v
        b.ub.write(c.tobytes()); b.ub.bind_to_uniform_block(0); p = b.pr[name]
        if 'v3' in p: p['v3'] = (0, 0, *pq)
        for i, t in enumerate(texs):
            if 's%d' % i in p: t.use(i); p['s%d' % i] = i
        fb = b.gl.framebuffer(outs); fb.use(); b.va[name].render(vertices=3); b.gl.finish(); fb.release()
    def read(b, t): return np.frombuffer(t.read(), np.float32).reshape(t.height, t.width, -1)
    def trace(b, ss):
        """front, through (averaged; the fourth value of front: how much of the pixel is glass), four pictures of the ways, and these for every second pixel"""
        g = b.tex(guesses()[..., None], 'f1'); outs = [b.gl.texture((b.w, b.h), 4, dtype='f4') for _ in range(6)]; acc = 0
        for j in range(ss * ss):
            b.run('trace', outs, [g], {2: ((j % ss + .5) / ss, (j // ss + .5) / ss, 1)})
            f, u, e = (b.read(t).copy() for t in outs[:3]); f[..., 3] = (e[..., 3] > 0) | (f[..., :3].sum(-1) > 0); acc = acc + np.stack([f, u]) / ss ** 2
        ways = []
        for x in (.5, 1.):
            b.run('trace', outs, [g], {2: (x, x, 1)}); ways.append([b.read(t).copy() for t in outs[2:]])
        return [acc[0], acc[1]] + ways[0], [a[::2, ::2] for a in ways[1]]
def traced(night=False):
    """the still glass as Blender's path tracer shows it (tools/soda3d/glass.py), in the light of the room NeOS draws: with air in
    it, full of clear soda, and the light that comes to the eye without passing through soda. None if they are not there"""
    d = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'soda3d', 'glass_night' if night else 'glass')
    if not os.path.exists(os.path.join(d, 'E.png')): return None
    B, E, Fc, Fk = (np.asarray(Image.open(os.path.join(d, n + '.png')).convert('RGB'), np.float32) for n in ('B', 'E', 'Fc', 'Fk'))
    y, x = np.mgrid[0:1080, 0:1920].astype(np.int64)
    ey = ((y * 2 - 1079) * 3809 // 1080 + 82) * 973 // 1024; ex = ((x * 2 - 1919) * 3809 // 1080 - 205) * 635 // 1024
    v = np.exp2(-(((ex * ex + ey * ey) // 4096 * 9454) >> 12) / 4096.)                                    # as lv_still of shell/lava.p
    room = np.stack([62016 + 2611 * v, 53530 + 8486 * v, 52877 + 8486 * v], -1) / 256
    if night: room = np.stack([3584 + 5632 * v, 2560 + 3840 * v, 3072 + 4608 * v], -1) / 256
    k = room / np.maximum(B, 1)
    return [np.clip(a * k, 0, 255) / 255 for a in (E, Fc, Fk)]
def roll(c): return c / (1 + np.maximum(c.max(-1, keepdims=True) - .7, 0) * .75)
def main():
    look = sys.argv[1] if len(sys.argv) > 1 else None
    full = Stage(1920, 1080); t, half = full.trace(SS)
    q = lambda a: np.clip(np.floor(roll(a[..., :3]) * 255 + .5), 0, 255).astype(np.uint32)
    word = lambda a: a[..., 2] | a[..., 1] << 8 | a[..., 0] << 16
    tint = np.exp2((t[2][..., 3:] + t[4][..., 3:]) * logo.CLEAR)      # as lamp does
    glass = t[0][..., 3] > 0
    # bright light rolls off for the sum of both, as lamp does it: NeOS adds the two, and in a pale room each alone would stay too bright
    both = t[0][..., :3] + t[1][..., :3] * tint; k = 1 / (1 + np.maximum(both.max(-1, keepdims=True) - .7, 0) * .75)
    q2 = lambda a: np.clip(np.floor(a * 255 + .5), 0, 255).astype(np.uint32)
    front, thru, dry = t[0][..., :3] * k, t[1][..., :3] * tint * k, None
    tr = traced()
    if tr is not None:
        # the pictures come from the path tracer; the ways below still say where each look passes through the soda's room
        dry, front = tr[0], tr[2]; thru = np.maximum(tr[1] - tr[2], 0)
    # NeOS knows a pixel of the glass by light that comes through it: where none does (black, or lost in white), the least there is
    some = lambda a: np.where(word(q2(a)) == 0, 1, word(q2(a))).astype(np.uint32)
    parts = [guesses().tobytes(), pull().tobytes(), pack(glass, word(q2(front)), FIELDS[2], np.round(t[0][..., 3] * 7)), pack(glass, some(thru), FIELDS[3])]
    byte = lambda a: np.clip(np.round(a * 127.5 + 127.5), 0, 255).astype(np.uint32)
    outside = ~(half[0][..., 3] > .003)
    for k in (0, 2):
        e, x = half[k].copy(), half[k + 1].copy(); l = e[..., 3]; on = l > .003
        for _ in range(2):                      # a little past the edge of the glass: NeOS smooths between these pixels
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                f = lambda a: np.roll(a, (dy, dx), (0, 1)); put = f(on) & ~on & outside
                e[put], x[put] = f(e)[put], f(x)[put]; on = on | put
        n = np.clip(np.round(e[..., 3] * 300), 1, 127).astype(np.uint32)
        parts += [pack(on, (np.round(e[..., 0] * 65536).astype(np.int64) & 65535).astype(np.uint32) | byte(e[..., 1]) << 16 | byte(e[..., 2]) << 24, FIELDS[4 + k]),
                  pack(on, np.clip(np.round(x[..., 0] * 508 + 127), 0, 255).astype(np.uint32) | byte(e[..., 1] + x[..., 1]) << 8 | byte(e[..., 2] + x[..., 2]) << 16 | n << 24 | (x[..., 3] > .5).astype(np.uint32) << 31, FIELDS[5 + k])]
        print('pixels with lava', on.sum())
    up = ups(); parts.append(np.round(up * 4096).astype('<i2').tobytes())
    # part 9: the glass with air in it, shown where no soda lies behind the glass
    parts.append(pack(glass, word(q2(dry if dry is not None else front + thru)), FIELDS[2]))
    # parts 10 11 12: the same three pictures in the room at night (a dark wall, cool lamps, and one lamp behind the strip that
    # the eye sees only through the glass): front, through, and with air in it
    tn = traced(True)
    if tn is not None:
        parts += [pack(glass, word(q2(tn[2])), FIELDS[2], np.round(t[0][..., 3] * 7)), pack(glass, some(np.maximum(tn[1] - tn[2], 0)), FIELDS[3]), pack(glass, word(q2(tn[0])), FIELDS[2])]
    else:
        parts += [parts[2], parts[3], parts[9]]
    parts = [p + b'\0' * (-len(p) % 8) for p in parts]
    data = struct.pack('<16I', *np.cumsum([64] + [len(p) for p in parts])[:13], 0, 0, 0) + b''.join(parts)
    dst = look or os.path.join(ROOT, 'assets')
    open(os.path.join(dst, 'knot.bin'), 'wb').write(data); print('knot.bin', len(data), [len(p) for p in parts])
    if look:
        im = lambda a, n: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(look, n))
        im(roll(t[0][..., :3]), 'front.png'); im(roll(t[1][..., :3]), 'through.png')
        u = (np.arange(512) + .5) / 512; h = np.stack([.55 + .22 * np.sin(u * 6 * np.pi + 1) + .05 * np.sin(u * 46 * np.pi), .5 + .2 * np.sin(u * 10 * np.pi)])       # a surface to look at
        lv = np.round(np.clip(h, 0, 1) * 255).astype(int); g8 = np.round(up.reshape(2, 512, 2) * 127 + 128).astype(int)
        cells = np.repeat(np.stack([lv, g8[..., 1], g8[..., 0], lv * 0 + 255], -1), 32, 0).reshape(2, 32, 512, 4).reshape(64, 512, 4).astype(np.uint8)
        a = full.tex(cells, 'f1'); fl = full.gl.texture((2048, 256), 4, dtype='f4'); fl.filter = moderngl.LINEAR, moderngl.LINEAR; fl.repeat_x = fl.repeat_y = False
        full.run('flow', [fl], [a, a], {2: (1,)})
        o = full.gl.texture((1920, 1080), 4, dtype='f4'); full.run('lamp', [o], [full.tex(x) for x in t] + [fl], {1: (0, 0, 1 / 1920, 1 / 1080)}); im(full.read(o)[..., :3], 'lamp.png')
if __name__ == '__main__': main()
