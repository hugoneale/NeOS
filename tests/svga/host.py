#!/usr/bin/env python3
"""A stand-in for the 3D side of VirtualBox's and VMware's graphics card, enough of it to run gpu/svga.p.

QEMU (patched by patch_qemu.py) sends the address of every command buffer here. This program reads the buffer straight from the
guest's memory, checks every command against VMware's published layouts, and draws it with OpenGL. The checks follow what
VirtualBox 7 does with the same command, so a command it would refuse stops the test instead of drawing something anyway.
Shaders take the same road as on Windows: SM 4.0 tokens are packed into a DXBC file, and vkd3d reads that.
Run: host.py GUEST_MEMORY SOCKET OUT_DIR [frames between pictures]. Needs moderngl, numpy, Pillow, vkd3d-compiler, spirv-cross."""
import math, mmap, os, re, socket, struct, subprocess, sys, time
import moderngl
import numpy as np
from PIL import Image

NONE = 0xffffffff
class Refused(Exception): pass
def need(ok, why):
    if not ok: raise Refused(why)

# ---------------------------------------------------------------- shaders
def digest(data):
    """the checksum of a DXBC file: MD5 with its own padding"""
    K = [int(abs(math.sin(i + 1)) * 2 ** 32) & NONE for i in range(64)]
    R = [7, 12, 17, 22] * 4 + [5, 9, 14, 20] * 4 + [4, 11, 16, 23] * 4 + [6, 10, 15, 21] * 4
    st = [0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476]
    n = len(data); full, r = n // 64 * 64, data[n // 64 * 64:]
    head, tail = struct.pack('<I', n * 8), struct.pack('<I', n * 2 | 1)
    if len(r) >= 56: pad = (r + b'\x80' + bytes(64))[:64] + head + bytes(56) + tail
    else: pad = head + (r + b'\x80' + bytes(64))[:56] + tail
    data = data[:full] + pad
    for at in range(0, len(data), 64):
        w = struct.unpack_from('<16I', data, at); a, b, c, d = st
        for i in range(64):
            if i < 16: f, g = (b & c) | (~b & d), i
            elif i < 32: f, g = (d & b) | (~d & c), (5 * i + 1) % 16
            elif i < 48: f, g = b ^ c ^ d, (3 * i + 5) % 16
            else: f, g = c ^ (b | (~d & NONE)), 7 * i % 16
            f = (f + a + K[i] + w[g]) & NONE
            a, d, c, b = d, c, b, (b + ((f << R[i] | f >> (32 - R[i])) & NONE)) & NONE
        st = [(x + y) & NONE for x, y in zip(st, (a, b, c, d))]
    return struct.pack('<4I', *st)

def signature(rows):
    body, names, at = b'', b'', {}
    for name, idx, sv, ty, reg, mask in rows:
        if name not in at: at[name] = 8 + 24 * len(rows) + len(names); names += name.encode() + b'\0'
        body += struct.pack('<6I', at[name], idx, sv, ty, reg, mask | mask << 8)
    b = struct.pack('<2I', len(rows), 8) + body + names
    return b + bytes(-len(b) % 4)

def container(tok, vs):
    """as VirtualBox does it: names are counted in the order of the registers"""
    ins, outs, i = [], [], 2
    while i < tok[1]:
        op, n = tok[i] & 0x7ff, tok[i] >> 24 & 0x7f
        need(n > 0, 'shader token without a length')
        if op in (95, 98): ins.append((tok[i + 2], tok[i + 1] >> 4 & 15))
        if op in (101, 103): outs.append((tok[i + 2], tok[i + 1] >> 4 & 15, op == 103))
        i += n
    need(i == tok[1], 'shader length does not match its tokens')
    I = [('ATTRIB', k, 0, 2 if vs else 3, r, m) for k, (r, m) in enumerate(sorted(ins))]
    O, k = [], 0
    for r, m, pos in sorted(outs):
        if not vs: O.append(('SV_Target', len(O), 0, 3, r, m))
        elif pos: O.append(('SV_Position', 0, 1, 3, r, m))
        else: O.append(('ATTRIB', k, 0, 3, r, m)); k += 1
    parts = [(b'ISGN', signature(I)), (b'OSGN', signature(O)), (b'SHDR', struct.pack('<%dI' % len(tok), *tok))]
    offs, body = [], b''
    for c, d in parts: offs.append(32 + 12 + len(body)); body += c + struct.pack('<I', len(d)) + d
    rest = struct.pack('<6I', 1, 44 + len(body), 3, *offs) + body
    return b'DXBC' + digest(rest) + rest

def translate(tok, vs):
    p = '/tmp/neos-svga-%d' % os.getpid()
    open(p + '.dxbc', 'wb').write(container(tok, vs))
    r = subprocess.run(['vkd3d-compiler', '-x', 'dxbc-tpf', '-b', 'spirv-binary', '-o', p + '.spv', p + '.dxbc'], capture_output=True, text=True)
    need(r.returncode == 0, 'shader refused: ' + r.stderr)
    r = subprocess.run(['spirv-cross', '--version', '430', p + '.spv'], capture_output=True, text=True)
    need(r.returncode == 0, 'shader: ' + r.stderr)
    g = r.stdout
    if vs:
        g = re.sub(r'\bo(\d)\b', r'io\1', re.sub(r'\bv(\d)\b', r'a\1', g)).replace('binding = 0, std140', 'binding = 1, std140').replace('cb1_struct', 'vs_struct')
        g = re.sub(r'\) out (\w+) io([1-9])', r') flat out \1 io\2', g)  # OpenGL wants the same word on both sides
        # the clip square of DirectX has +1 on top like OpenGL's, but its first row in memory is the top one: turn it
        g = re.sub(r'\}\s*$', '    gl_Position.y = -gl_Position.y;\n}\n', g)
    else: g = re.sub(r'\bv(\d)\b', r'io\1', g)
    return g

# ---------------------------------------------------------------- the device
FORMATS = {37: (1, None), 93: (1, (1, 'f1')), 123: (8, (4, 'f2')), 125: (8, (2, 'f4')), 141: (4, (4, 'f1'))}       # bytes a pixel, OpenGL form
TABLE = [32, 32, 32, 1024, 128, 16, 32, 64, 2048, 20, 32, 32]                                # bytes of an entry of context table n

class Surface:
    def __init__(s, flags, fmt, w, h): s.flags, s.fmt, s.w, s.h, s.mob, s.tex, s.fbo, s.buf = flags, fmt, w, h, NONE, None, None, None

class Host:
    def __init__(s, mem, out, every):
        f = os.open(mem, os.O_RDWR); s.m = np.memmap(mem, np.uint8, 'r+'); s.out, s.every = out, every
        s.gl = moderngl.create_standalone_context(backend='egl', require=430)
        s.gl.gc_mode = 'auto'; s.ub = [s.gl.buffer(reserve=4096, dynamic=True) for _ in (0, 1)]; s.started = False; s.frames = 0; s.draws = 0; s.t0 = time.time(); s.busy = 0.0
        s.reset()
    def reset(s):
        s.tab, s.mobs, s.surf, s.ctx, s.cot = {}, {}, {}, None, {}
        s.srv, s.rtv, s.smp, s.bld, s.lay, s.sh, s.prog = {}, {}, {}, {}, {}, {}, {}
        s.many = {}                                                   # framebuffers of several pictures
        s.screen = None
    def u32(s, a, n): return np.frombuffer(s.m[a:a + 4 * n].tobytes(), np.uint32)
    # ---- memory
    def mob(s, i, ofs, n):
        need(i in s.mobs, 'MOB %d does not exist' % i); base, size = s.mobs[i]
        need(0 <= ofs and ofs + n <= size, 'outside MOB %d: %d + %d of %d' % (i, ofs, n, size))
        return base + ofs
    def sid(s, i): need(i in s.surf, 'surface %d does not exist' % i); return s.surf[i]
    def room(s, t, i): need(t in s.cot and i < s.cot[t], 'number %d does not fit context table %d' % (i, t))
    def tex(s, x):
        if x.tex is None:
            n, ty = FORMATS[x.fmt][1]
            x.tex = s.gl.texture((x.w, x.h), n, dtype=ty)
            if x.fmt == 141: x.tex.swizzle = 'BGRA'               # memory order: blue first
            x.fbo = s.gl.framebuffer([x.tex]) if x.flags & 1 << 24 else None
        return x.tex
    # ---- one buffer
    def submit(s, low, high):
        ha = (high << 32 | low) & ~0x3f; q = low & 0x3f
        h = s.u32(ha, 16); t = time.time()
        def answer(st, off=0):
            s.m[ha + 4:ha + 8] = np.frombuffer(struct.pack('<I', off), np.uint8); s.m[ha:ha + 4] = np.frombuffer(struct.pack('<I', st), np.uint8)
        status, _, _, _, flags, n = (int(v) for v in h[:6]); pa = int(h[6]) | int(h[7]) << 32
        if status or flags & ~3 or n > 1 << 22 or n & 3: return s.fail('buffer header', answer, 4, 0)
        c = [int(v) for v in s.u32(pa, n // 4)]
        if q == 0x3f:
            need(c[0] == 1 and len(c) == 3, 'only starting a queue'); s.started = bool(c[1]); return answer(1)
        need(s.started, 'queue 0 was not started')
        s.dx = int(h[9]) if flags & 2 else NONE; i = 0
        if s.dx != NONE and s.ctx is None: return s.fail('drawing without a context', answer, 3, 0)
        while i < len(c):
            size = c[i + 1]
            try:
                need(size % 4 == 0 and i + 2 + size // 4 <= len(c), 'command length')
                f = getattr(s, 'c%d' % c[i], None); need(f, 'unknown command')
                f(*c[i + 2:i + 2 + size // 4])
            except Refused as e: return s.fail('command %d %s: %s' % (c[i], c[i + 2:i + 2 + min(size // 4, 14)], e), answer, 3, i * 4)
            except TypeError as e: return s.fail('command %d with %d words: %s' % (c[i], size // 4, e), answer, 3, i * 4)
            i += 2 + size // 4
        s.busy += time.time() - t; answer(1)
    def fail(s, why, answer, st, off):
        print('REFUSED', why, flush=True); answer(st, off)
    # ---- objects
    def c1115(s, t, lo, hi, size, valid, depth):
        need(t < 6 and size >= valid and depth in (3, 4), 'object table'); need(depth == 3 or size <= 4096, 'one page only'); s.tab[t] = size
    def c1135(s, i, depth, lo, hi, size):
        need(i * 16 < s.tab.get(0, 0), 'MOB number does not fit the table'); need(i not in s.mobs, 'MOB %d exists' % i); need(depth in (3, 4) and 0 < size <= 1 << 27, 'MOB form')
        need(depth == 3 or size <= 4096, 'one page only'); base = (hi << 32 | lo) << 12
        need(base + size <= len(s.m), 'MOB outside memory'); s.mobs[i] = (base, size)
    def c1094(s, i): need(i in s.mobs, 'MOB %d' % i); del s.mobs[i]
    def c1134(s, i, flags, fmt, mips, samples, autogen, w, h, d, layers, pad):
        need(i * 64 < s.tab.get(1, 0), 'surface number does not fit the table'); need(fmt in FORMATS, 'format %d' % fmt); need(mips == 1 and d == 1 and w and h, 'size')
        if fmt == 37: need(h == 1 and flags & (1 << 4 | 1 << 20 | 1 << 22), 'a buffer needs a use')
        if flags & 1 << 22: need(flags == 1 << 22, 'a constant buffer is nothing else')
        s.surf[i] = Surface(flags, fmt, w, h)
        if fmt == 37: s.surf[i].buf = np.zeros(w, np.uint8)
    def c1098(s, i): s.sid(i); del s.surf[i]
    def c1099(s, i, m): x = s.sid(i); need(m == NONE or m in s.mobs, 'MOB %d' % m); x.mob = m
    def box(s, x, bx, by, bz, w, h, d):
        need(bx + w <= x.w and by + h <= x.h and w and h and (bz, d) == (0, 1), 'box %s of %dx%d' % ((bx, by, w, h), x.w, x.h))
    def put(s, x, bx, by, w, h, data): s.tex(x).write(data.tobytes(), viewport=(bx, by, w, h), alignment=1)
    def c1101(s, i, face, mip, *b):
        x = s.sid(i); s.box(x, *b); bx, by, _, w, h, _ = b; px = FORMATS[x.fmt][0]; pitch = x.w * px
        a = s.mob(x.mob, by * pitch + bx * px, (h - 1) * pitch + w * px)
        if x.fmt == 37: x.buf[bx:bx + w] = s.m[a:a + w]; x.fresh = True; return
        s.put(x, bx, by, w, h, np.stack([s.m[a + k * pitch:a + k * pitch + w * px] for k in range(h)]))
    def c1210(s, src, ofs, pitch, slices, dst, sub, *b):
        x, y = s.sid(src), s.sid(dst); need(x.fmt == 37 and y.fmt != 37 and sub == 0, 'from a buffer into a picture'); s.box(y, *b)
        bx, by, _, w, h, _ = b; row = w * FORMATS[y.fmt][0]; need(pitch >= row, 'row length'); need(ofs + (h - 1) * pitch + row <= x.w, 'outside the buffer')
        s.put(y, bx, by, w, h, np.stack([x.buf[ofs + k * pitch:ofs + k * pitch + row] for k in range(h)]))
    def c1104(s, i):
        x = s.sid(i); d = np.frombuffer(s.tex(x).read(), np.uint8); a = s.mob(x.mob, 0, len(d)); s.m[a:a + len(d)] = d
    # ---- the screen
    def c1124(s, i, w, h, x, y, flags, dpi): need(i == 0 and w and h, 'screen'); need(4 in s.tab, 'screen table'); s.screen = [w, h, None]
    def c1125(s, i): need(s.screen, 'no screen'); s.screen = None
    def c1126(s, i, sid, face, mip):
        x = s.sid(sid); need(s.screen and x.flags & 1 << 16 and [x.w, x.h] == s.screen[:2], 'picture does not suit the screen'); s.screen[2] = x
    def c1127(s, i, x, y, w, h):
        need(s.screen and s.screen[2], 'nothing on the screen'); need(s.screen[2].mob != NONE, 'the shown picture has no MOB'); s.frames += 1
        if s.every and s.frames % s.every == 0: s.picture()
    def picture(s, name='screen.png'):
        if not s.screen or not s.screen[2]: return
        x = s.screen[2]; a = np.frombuffer(s.tex(x).read(), np.uint8).reshape(x.h, x.w, 4)
        Image.fromarray(a[:, :, 2::-1]).save(os.path.join(s.out, 'part.png')); os.replace(os.path.join(s.out, 'part.png'), os.path.join(s.out, name))
    # ---- the drawing context
    def c1143(s, i): need(i == 0 and 5 in s.tab, 'context'); s.ctx = dict(cb={}, res=[NONE] * 5, smp=[NONE] * 5, sh={}, vb={})
    def c1144(s, i): need(s.ctx is not None, 'no context'); s.ctx = None; s.cot = {}; s.prog = {}
    def c1145(s, i, m, valid): need(m in s.mobs and s.mobs[m][1] >= 8192 and not valid, 'context memory')
    def c1207(s, i, m, t, valid): need(m in s.mobs and t < 12, 'context table'); s.cot[t] = s.mobs[m][1] // TABLE[t]
    def view(s, sid, fmt, dim, flag): x = s.sid(sid); need(x.fmt == fmt and dim == 3 and x.flags & flag, 'view of surface %d' % sid); return x
    def c1185(s, i, sid, fmt, dim, mip, first, mips, layers): s.room(2, i); s.srv[i] = s.view(sid, fmt, dim, 1 << 23); need(mips == 1, 'levels')
    def c1187(s, i, sid, fmt, dim, mip, first, layers): s.room(0, i); s.rtv[i] = s.view(sid, fmt, dim, 1 << 24)
    def c1191(s, i, *d):
        s.room(3, i); need(len(d) % 6 == 0, 'layout'); s.lay[i] = [d[k:k + 6] for k in range(0, len(d), 6)]
        need(all(e[2] in (59, 48) and e[3] == (e[4] == 1) for e in s.lay[i]), 'layout'); need([e[5] for e in s.lay[i]] == list(range(len(d) // 6)), 'registers in order')
    def c1193(s, i, flags, *d):
        s.room(4, i); need(len(d) == 24, 'blend'); b = struct.pack('<24I', *d)
        for k in range(8): r = b[k * 12:k * 12 + 12]; need(1 <= r[1] <= 17 and 1 <= r[2] <= 17 and 1 <= r[3] <= 5 and 1 <= r[4] <= 17 and 1 <= r[5] <= 17 and 1 <= r[6] <= 5, 'blend factor')
        need(not b[0] or b[1:7] == bytes((2, 6, 1, 2, 6, 1)), 'this blend is not drawn here'); s.bld[i] = b[0]
    def c1195(s, i, a, b, c, d): s.room(5, i); need(a & 0xff == 0 and all(1 <= v <= 8 for v in struct.pack('<2I', c, d)) and 1 <= (a >> 16 & 255) <= 8, 'depth')
    def c1197(s, i, *d): s.room(6, i); need(len(d) == 7 and d[0] & 255 == 3 and d[0] >> 8 & 255 == 1, 'fill')
    def c1199(s, i, filt, addr, bias, aniso, *d):
        s.room(7, i); need(filt in (0, 20) and len(d) == 6, 'filter'); a = addr & 255; need(a in (1, 3) and addr == a * 0x10101, 'edges'); need(1 <= (aniso >> 8 & 255) <= 8, 'comparison')
        s.smp[i] = s.gl.sampler(repeat_x=a == 1, repeat_y=a == 1, filter=(moderngl.LINEAR,) * 2 if filt else (moderngl.NEAREST,) * 2)
    def c1201(s, i, ty, n): s.room(10, i); need(ty in (1, 2) and n % 4 == 0 and n >= 8, 'shader'); s.sh[i] = [ty, n, None]
    def c1203(s, cid, i, m, ofs):
        need(cid == 0 and i in s.sh, 'shader'); ty, n, _ = s.sh[i]; tok = [int(v) for v in s.u32(s.mob(m, ofs, n), n // 4)]
        need(tok[0] == (0x10040 if ty == 1 else 0x40), 'shader version'); need(tok[1] * 4 <= n, 'shader length'); s.sh[i][2] = translate(tok[:tok[1]], ty == 1)
    # ---- state
    def live(s): need(s.dx == 0, 'needs a drawing stream')
    def c1148(s, slot, ty, sid, ofs, n):
        s.live(); x = s.sid(sid); need(slot == 0 and x.flags == 1 << 22 and ofs + n <= x.w and n % 16 == 0 and ofs % 256 == 0, 'constants'); s.ctx['cb'][ty] = x.buf[ofs:ofs + n].tobytes()
    def c1149(s, first, ty, *v): s.live(); need(ty == 2 and all(k == NONE or k in s.srv for k in v), 'textures'); s.ctx['res'][first:first + len(v)] = v
    def c1150(s, i, ty): s.live(); need(i in s.sh and s.sh[i][0] == ty and s.sh[i][2], 'shader %d' % i); s.ctx['sh'][ty] = i
    def c1151(s, first, ty, *v): s.live(); need(ty == 2 and all(k in s.smp for k in v), 'samplers'); s.ctx['smp'][first:first + len(v)] = v
    def c1157(s, i): s.live(); need(i in s.lay, 'layout'); s.ctx['lay'] = i
    def c1158(s, first, *v): s.live(); s.ctx['vb'] = {first + k: v[3 * k:3 * k + 3] for k in range(len(v) // 3)}
    def c1160(s, t): s.live(); need(t == 5, 'strips only'); s.ctx['top'] = t
    def c1161(s, ds, *v):
        s.live(); need(ds == NONE and 1 <= len(v) <= 8 and all(k in s.rtv for k in v), 'target'); need(len({(s.rtv[k].w, s.rtv[k].h) for k in v}) == 1, 'targets of one size'); s.ctx['rt'] = v
    def c1162(s, i, *f): s.live(); need(i in s.bld and len(f) == 5 and f[4] == NONE, 'blend'); s.ctx['bl'] = i
    def c1163(s, i, ref): s.live(); s.ctx['ds'] = i
    def c1164(s, i): s.live(); s.ctx['ras'] = i
    def c1174(s, pad, *v): s.live(); s.ctx['vp'] = struct.unpack('<6f', struct.pack('<6I', *v))
    def c1178(s, dst, ds, src, ss, x, y, z, w, h, d, sx, sy, sz):
        s.live(); a, b = s.sid(dst), s.sid(src); s.box(a, x, y, z, w, h, d); s.box(b, sx, sy, sz, w, h, d); need(a.fmt == b.fmt and dst != src, 'copy')
        s.tex(a); s.tex(b)
        from_ = b.fbo or s.gl.framebuffer([b.tex]); from_.use(); a.tex.write(from_.read((sx, sy, w, h), 4, dtype='f1', alignment=1), viewport=(x, y, w, h), alignment=1)
    def c1154(s, verts, n, v0, i0):
        s.live(); c = s.ctx; need(verts == 4 and not v0 and not i0 and {'lay', 'top', 'rt', 'bl', 'ds', 'ras', 'vp'} <= set(c) and {1, 2} <= set(c['sh']), 'state is missing')
        ts = [s.rtv[k] for k in c['rt']]; t = ts[0]; key = (c['sh'][1], c['sh'][2], t.fmt)
        for x in ts: s.tex(x)
        if key not in s.prog:
            ps = s.sh[key[1]][2]
            if t.fmt == 141: ps = re.sub(r'\}\s*$', '    o0 = o0.bgra;\n}\n', ps)
            s.prog[key] = s.gl.program(vertex_shader=s.sh[key[0]][2], fragment_shader=ps)
        p = s.prog[key]
        need(c['vp'] == (0, 0, t.w, t.h, 0, 1), 'viewport %s of %s' % (c['vp'], (t.w, t.h)))
        for name in p:
            m = re.fullmatch(r'SPIRV_Cross_Combinedt(\d)s(\d)', name)
            if m:
                k = int(m[1]); need(c['res'][k] != NONE and c['smp'][k] != NONE, 'texture %d is missing' % k); x = s.srv[c['res'][k]]
                need(all(x is not y for y in ts), 'draws into the texture it reads'); s.tex(x).use(k); s.smp[c['smp'][k]].use(k); p[name].value = k
        for ty, b in ((1, 1), (2, 0)):
            need(ty in c['cb'], 'constants of stage %d' % ty); s.ub[b].write(c['cb'][ty]); s.ub[b].bind_to_uniform_block(b)
        bufs = []
        for k, step in ((0, 0), (1, 1)):
            sid, stride, ofs = c['vb'][k]; x = s.sid(sid); need(x.flags & 1 << 20 and ofs % 4 == 0 and ofs + stride * (n if step else 4) <= x.w, 'vertex buffer %d' % k)
            f = ['%di' % (4 if e[2] == 48 else 2) for e in s.lay[c['lay']] if e[0] == k]
            names = ['a%d' % e[5] for e in s.lay[c['lay']] if e[0] == k]
            raw = x.buf[ofs:ofs + stride * (n if step else 4)].tobytes(); used = []
            for f1, nm in zip(f, names): used.append(nm if nm in p else None)
            fmt = ' '.join(f1 if u else '%dx4' % int(f1[0]) for f1, u in zip(f, used)); bufs.append((s.gl.buffer(raw), fmt + ('/i' if step else '/v'), *[u for u in used if u]))
        va = s.gl.vertex_array(p, bufs)
        fb = t.fbo
        if len(ts) > 1:
            if c['rt'] not in s.many: s.many[c['rt']] = s.gl.framebuffer([x.tex for x in ts])
            fb = s.many[c['rt']]
        fb.use(); fb.viewport = (0, 0, t.w, t.h)
        if s.bld[c['bl']]: s.gl.enable(moderngl.BLEND); s.gl.blend_func = moderngl.ONE, moderngl.ONE_MINUS_SRC_ALPHA
        else: s.gl.disable(moderngl.BLEND)
        va.render(moderngl.TRIANGLE_STRIP, vertices=4, instances=n); s.draws += 1
        va.release()
        for b in bufs: b[0].release()

def main():
    mem, sock, out = sys.argv[1:4]; every = int(sys.argv[4]) if len(sys.argv) > 4 else 0
    if os.path.exists(sock): os.remove(sock)
    l = socket.socket(socket.AF_UNIX); l.bind(sock); l.listen(1); print('ready', flush=True)
    c, _ = l.accept(); h = Host(mem, out, every); os.makedirs(out, exist_ok=True)
    while True:
        b = c.recv(8, socket.MSG_WAITALL)
        if len(b) < 8: break
        if not os.path.exists(os.path.join(out, 'dead')):               # a test plays a card that stopped answering by creating this file
            try: h.submit(*struct.unpack('<2I', b))
            except Refused as e: print('REFUSED', e, flush=True)
        c.send(b'\1')
        ask = os.path.join(out, 'ask')                         # a test asks for the picture by creating this file
        if h.frames and os.path.exists(ask): h.picture(); os.remove(ask)
    print('frames %d draws %d seconds in the host %.1f' % (h.frames, h.draws, h.busy), flush=True)
main()
