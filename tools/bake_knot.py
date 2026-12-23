#!/usr/bin/env python3
"""Makes assets/knot.bin: what NeOS has to know about the glass of the Lava background before it starts.
   tools/bake_knot.py [OUT_DIR]     -> OUT_DIR/knot.bin (default assets/), and pictures to look at when OUT_DIR is given
Needs numpy, moderngl, Pillow and P-Type; a software OpenGL is enough (about half a minute). The result is in the repository, so only
someone who changes the shape or the light has to run this.
With a 3D card NeOS traces the glass itself, as fine as the screen. Without one it uses the smaller picture made here, by the
same shader (gpu/logo.py trace), so that both show the same glass. Parts of the file, each from a multiple of 8 bytes on; the first
nine numbers say where they start:
  0 first guesses for the knot's angle, 64 x 36 x 12 cells side by side, one byte each (256 is a turn)
  1 the pull along and across the tube and what the lamp and the air do there: 512 places of the knot, then of the ribbon; 4 x i16, 4096 is 1
  2 front: the light the glass throws back, 960 x 540, runs of blue green red 0
  3 through: the light behind it, as the clear liquid colours it
  4 the way through the lava's room of the first tube, 480 x 270, runs of 32 bits: place along (16 bits), across, deep (0..255 for -1..1)
  5 the rest of it: change along (127 is none, 1/508 a step), across and deep at the far end, length (7 bits, 1/300 a step), top bit: ribbon
  6 7 the same for the second tube. All four reach two pixels past the glass
  8 the first moment of the lava, from shell/fluid.p itself after three minutes: lava and warmth of the knot, then of the ribbon; 512 x 32 x i16, 16384 is 1
A row of pixels is packed as runs: u16 empty pixels, u16 pixels that follow, the pixels ... until the row is full."""
import math, os, struct, sys
import tempfile
import numpy as np, moderngl
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'gpu'))
import logo, fluid
from shader_ir import V, packed

W, H, SS = 960, 540, 4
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
def knot(t): return turn(.80 * np.cos(t), .45 * np.sin(2 * t), .20 * np.sin(t)) + (.02, -.01, 0)
def ribbon(t): return np.stack([t, -.05 + .15 * np.sin(t * 2.5 + 2.7) - .03 * t, -.30 + .04 * np.cos(t * 3)], 1)

def guesses():
    """for every cell of the space the angle of the nearest point of the knot"""
    t = np.arange(256) / 256 * 2 * np.pi; c = knot(t)
    z, y, x = np.meshgrid(*(np.linspace(-b, b, n) for b, n in ((.5, GZ), (1.05, GY), (1.85, GX))), indexing='ij')
    p = np.stack([x, y, z], -1).reshape(-1, 1, 3)
    n = np.concatenate([((q - c[None]) ** 2).sum(-1).argmin(1) for q in np.array_split(p, 32)]).reshape(GZ, GY, GX)
    return np.concatenate(list(n), 1).astype(np.uint8)                          # the layers side by side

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

def rle(img):
    out = bytearray()
    for row in img:
        on = np.flatnonzero(np.diff(np.concatenate([[0], (row != 0).astype(int), [0]]))).reshape(-1, 2); x = 0; runs = []
        for a, b in on:                         # gaps of a pixel or two are not worth a new run
            if runs and a - runs[-1][1] < 2: runs[-1][1] = b
            else: runs.append([a, b])
        for a, b in runs: out += struct.pack('<2H', a - x, b - a) + row[a:b].astype('<u4').tobytes(); x = b
        if x < len(row): out += struct.pack('<2H', len(row) - x, 0)
    return bytes(out)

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
    def trace(b, ss, scale=1):
        """front, through (averaged), four pictures of the ways. scale: pixels of the 1920 x 1080 painting to one of these"""
        g = b.tex(guesses()[..., None], 'f1'); outs = [b.gl.texture((b.w, b.h), 4, dtype='f4') for _ in range(6)]; acc = 0
        n = b.pr['trace']
        for j in range(ss * ss + 1):
            x, y = (.5, .5) if j == 0 else ((((j - 1) % ss) + .5) / ss, ((j - 1) // ss + .5) / ss)
            b.run('trace', outs, [g], {2: (x, y, 1)})
            if j == 0: ways = [b.read(t).copy() for t in outs[2:]]
            else: acc = acc + np.stack([b.read(t) for t in outs[:2]]) / ss ** 2
        return [acc[0], acc[1]] + ways
def roll(c): return c / (1 + np.maximum(c.max(-1, keepdims=True) - .7, 0) * .75)
"""the shader counts in pixels of the painting: a smaller picture is traced by a shader that has been told so"""

def main():
    look = sys.argv[1] if len(sys.argv) > 1 else None
    full = Stage(1920, 1080); t = full.trace(SS // 2)
    small = lambda a: a.reshape(H, 2, W, 2, -1).mean((1, 3))
    rng = np.random.default_rng(1); noise = (rng.random((H, W, 1)) - .5) * .9
    tint = np.exp2((t[2][..., 3:] + t[4][..., 3:]) * (-.072, -1.298, -1.154))      # as lamp does
    q = lambda a: np.clip(np.floor(roll(a[..., :3]) * 255 + .5 + noise), 0, 255).astype(np.uint32)
    word = lambda a: a[..., 2] | a[..., 1] << 8 | a[..., 0] << 16
    glass = (small(t[2][..., 3:] > 0) + small(t[0][..., :3]).sum(-1, keepdims=True) > 0)[..., 0]
    parts = [guesses().tobytes(), pull().tobytes(), rle(np.where(glass, word(q(small(t[0]))) | 1 << 24, 0)), rle(np.where(glass, word(q(small(t[1][..., :3] * tint))) | 1 << 24, 0))]
    byte = lambda a: np.clip(np.round(a * 127.5 + 127.5), 0, 255).astype(np.uint32)
    for k in (2, 4):
        e, x = (np.stack([a[y::4, z::4] for y, z in ((1, 1), (1, 2), (2, 1), (2, 2))]) for a in t[k:k + 2])
        l = e[..., 3].mean(0); pick = e[..., 3].argmax(0)
        e, x = (np.take_along_axis(a, pick[None, ..., None], 0)[0] for a in (e, x)); on = l > .003
        for _ in range(2):                      # a little past the edge of the glass: NeOS smooths between these pixels
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                f = lambda a: np.roll(a, (dy, dx), (0, 1)); put = f(on) & ~on
                e[put], x[put], l[put] = f(e)[put], f(x)[put], f(l)[put]; on = on | put
        n = np.clip(np.round(l * 300), 1, 127).astype(np.uint32)
        parts += [rle(np.where(on, (np.round(e[..., 0] * 65536).astype(np.int64) & 65535).astype(np.uint32) | byte(e[..., 1]) << 16 | byte(e[..., 2]) << 24, 0)),
                  rle(np.where(on, np.clip(np.round(x[..., 0] * 508 + 127), 0, 255).astype(np.uint32) | byte(e[..., 1] + x[..., 1]) << 8 | byte(e[..., 2] + x[..., 2]) << 16 | n << 24 | (x[..., 3] > .5).astype(np.uint32) << 31, 0))]
    with tempfile.TemporaryDirectory() as d:
        g = pull(); l = fluid.Lava(fluid.build(os.path.join(d, 'lava')), g, *fluid.drops(g)); a = l.run(3600); cells = l.picture(); l.close()
        parts.append(fluid.pack(a['lava'][:, :, 1:33] / 65536, a['warmth'][:, :, 1:33] / 65536))
    parts = [p + b'\0' * (-len(p) % 8) for p in parts]
    data = struct.pack('<10I', *np.cumsum([40] + [len(p) for p in parts])[:9], 0) + b''.join(parts)
    dst = look or os.path.join(ROOT, 'assets')
    open(os.path.join(dst, 'knot.bin'), 'wb').write(data); print('knot.bin', len(data), [len(p) for p in parts])
    if look:
        im = lambda a, n: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(look, n))
        im(roll(t[0][..., :3]), 'front.png'); im(roll(t[1][..., :3]), 'through.png')
        a = full.tex(cells[..., [2, 1, 0, 3]], 'f1'); fl = full.gl.texture((2048, 256), 4, dtype='f4'); fl.filter = moderngl.LINEAR, moderngl.LINEAR; fl.repeat_x = fl.repeat_y = False
        full.run('flow', [fl], [a, a], {2: (1,)})
        o = full.gl.texture((1920, 1080), 4, dtype='f4'); full.run('lamp', [o], [full.tex(x) for x in t] + [fl], {1: (0, 0, 1 / 1920, 1 / 1080)}); im(full.read(o)[..., :3], 'lamp.png')
if __name__ == '__main__': main()
