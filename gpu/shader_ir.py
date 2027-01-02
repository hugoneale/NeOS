"""A small shader language for NeOS, in Python. One source gives two outputs:
  * TGSI text, which virtio-gpu 3D (virglrenderer) takes;
  * DirectX 10 shader tokens (SM 4.0), which VMware's SVGA3D takes, and so VirtualBox and VMware.
Every value is a vector of 1 to 4 components in a register of its own. gpu/shaders.py holds the shaders themselves."""
import struct

F, I = 'f', 'i'

class V:
    """a value: file (t temp, v input, c constant, k immediate), register, components, type, negated"""
    def __init__(s, sh, file, reg, swz, ty=F, neg=False):
        s.sh, s.file, s.reg, s.swz, s.ty, s.neg = sh, file, reg, swz, ty, neg
    n = property(lambda s: len(s.swz))
    def __getattr__(s, name):
        if name and all(ch in 'xyzw' for ch in name):
            return V(s.sh, s.file, s.reg, [s.swz['xyzw'.index(ch)] for ch in name], s.ty, s.neg)
        raise AttributeError(name)
    def __add__(s, o): return s.sh.op('add', s, o)
    __radd__ = __add__
    def __mul__(s, o): return s.sh.op('mul', s, o)
    __rmul__ = __mul__
    def __neg__(s): return V(s.sh, s.file, s.reg, s.swz, s.ty, not s.neg)
    def __sub__(s, o): return s.sh.op('add', s, -s.sh.val(o))
    def __rsub__(s, o): return s.sh.op('add', -s, o)
    def __truediv__(s, o):
        if isinstance(o, (int, float)): return s * (1.0 / o)
        return s.sh.op('div', s, o)
    def __rtruediv__(s, o): return s.sh.op('div', s.sh.val(o), s)
    def __lt__(s, o): return s.sh.op('lt', s, o, ty=I)
    def __ge__(s, o): return s.sh.op('ge', s, o, ty=I)
    def __gt__(s, o): return s.sh.op('lt', s.sh.val(o), s, ty=I)
    def __le__(s, o): return s.sh.op('ge', s.sh.val(o), s, ty=I)
    def __and__(s, o): return s.sh.op('and', s, o, ty=I)
    def __or__(s, o): return s.sh.op('or', s, o, ty=I)
    def __rshift__(s, k): return s.sh.op('ushr', s, k, ty=I)

class Shader:
    def __init__(s, stage, inputs, outputs, consts=0, samplers=0):
        """inputs: list of (components, 'int' | 'flat' | 'linear'); outputs of a vertex shader: list of (components, mode),
        the position comes on top; a pixel shader: how many colour outputs"""
        s.stage, s.inputs, s.outputs, s.consts, s.samplers = stage, inputs, outputs, consts, samplers
        s.code, s.nt, s.depth = [], 0, 0
    # ---- values
    def inp(s, i): return V(s, 'v', i, list(range(s.inputs[i][0])), I if s.inputs[i][1] == 'int' else F)
    def const(s, i): return V(s, 'c', i, [0, 1, 2, 3])
    def val(s, x, ty=F):
        if isinstance(x, V): return x
        if isinstance(x, (int, float)): x = (x,)
        return V(s, 'k', tuple(int(a) if ty == I else float(a) for a in x), list(range(len(x))), ty)
    def temp(s, n, ty=F):
        s.nt += 1
        return V(s, 't', s.nt - 1, list(range(n)), ty)
    def op(s, name, *a, ty=F):
        want = I if name in ('and', 'or', 'ushr', 'itof') else F
        a = [s.val(x, want) for x in a]
        n = 1 if name == 'dp2' else max(x.n for x in a)
        d = s.temp(n, ty)
        s.emit(name, d, *a)
        return d
    def emit(s, name, d, *a): s.code.append((name, d, a))
    # ---- vocabulary
    def vec(s, *parts):
        n = sum(1 if isinstance(p, (int, float)) else p.n for p in parts)
        d = s.temp(n); at = 0
        for p in parts:
            p = s.val(p)
            s.emit('mov', V(s, 't', d.reg, d.swz[at:at + p.n]), p); at += p.n
        return d
    def var(s, x):
        x = s.val(x); d = s.temp(x.n, x.ty); s.emit('mov', d, x); return d
    def set(s, d, x): s.emit('mov', d, s.val(x))
    def floor(s, x): return s.op('floor', x)
    def frac(s, x): return s.op('frac', x)
    def sqrt(s, x): return s.op('sqrt', x)
    def sin(s, x): return s.op('sin', x)
    def exp2(s, x): return s.op('exp2', x)
    def min(s, a, b): return s.op('min', a, b)
    def max(s, a, b): return s.op('max', a, b)
    def clamp(s, x, a, b): return s.min(s.max(x, a), b)
    def abs(s, x): return s.op('max', x, -s.val(x))
    def dot2(s, a, b): return s.op('dp2', a, b)
    def dot(s, a, b): p = a * b; return p.x + p.y + p.z
    def norm(s, a): return a / s.sqrt(s.max(s.dot(a, a), 1e-12))
    def cross(s, a, b): return a.yzx * b.zxy - a.zxy * b.yzx
    def smooth(s, a, b, x): t = s.clamp((x - a) * (1.0 / (b - a)), 0.0, 1.0); return t * t * (3.0 - t * 2.0)
    def itof(s, x): return s.op('itof', x)
    def sel(s, c, a, b):
        a, b = s.val(a), s.val(b)
        d = s.temp(max(a.n, b.n, c.n)); s.emit('sel', d, c, a, b); return d
    def mix(s, a, b, t): a = s.val(a); return a + (s.val(b) - a) * t
    def tex(s, slot, uv):
        d = s.temp(4); s.emit('tex', d, s.vec(uv, 0.0, 0.0), slot); return d
    def out(s, i, x): s.emit('out', i, s.val(x))
    def If(s, c): return Block(s, c)
    def Else(s): return ElseBlock(s)
    def Loop(s, n):
        """n rounds at most; brk() leaves it. What a round hands to the next lives in a var made before the loop"""
        return LoopBlock(s, n)
    def brk(s): s.emit('brk', None)

class Block:
    def __init__(b, s, c): b.s, b.c = s, c
    def __enter__(b): b.s.emit('if', None, b.c)
    def __exit__(b, *a): b.s.emit('endif', None)
class ElseBlock:
    """follows a Block: takes its endif back"""
    def __init__(b, s): b.s = s
    def __enter__(b):
        assert b.s.code[-1][0] == 'endif'; b.s.code.pop(); b.s.emit('else', None)
    def __exit__(b, *a): b.s.emit('endif', None)

class LoopBlock:
    def __init__(b, s, n): b.s, b.n = s, n
    def __enter__(b):
        b.i = b.s.var(0.0); b.s.emit('loop', None)
        with b.s.If(b.i >= float(b.n)): b.s.brk()
        return b.i
    def __exit__(b, *a): b.s.set(b.i, b.i + 1.0); b.s.emit('endloop', None)

def packed(s):
    """the code with as few registers as it needs: a value keeps its register from its first to its last mention. One that is
    made before a loop and used in it stays until the loop ends, because the next round may want it again"""
    first, last, loops, stack = {}, {}, [], []
    regs = lambda d, a: [x.reg for x in ([d] if isinstance(d, V) else []) + [x for x in a if isinstance(x, V)] if x.file == 't']
    for i, (name, d, a) in enumerate(s.code):
        if name == 'loop': stack.append(i)
        if name == 'endloop': loops.append((stack.pop(), i))
        for g in regs(d, a): first.setdefault(g, i); last[g] = i
    for a, b in loops:                          # the inner ones come first
        for g in first:
            if first[g] < a <= last[g] <= b: last[g] = b
            # made in the loop, used after it: its register is not free for the rest of the loop, nor before it
            if a < first[g] <= b < last[g]: first[g] = a
    free, at, n, ends = [], {}, 0, {}
    for g in last: ends.setdefault(last[g], []).append(g)
    starts = {}
    for g in first: starts.setdefault(first[g], []).append(g)
    for i in range(len(s.code)):
        for g in starts.get(i, []):
            if free: at[g] = free.pop()
            else: at[g] = n; n += 1
        for g in ends.get(i, []): free.append(at[g])
    move = lambda x: V(s, 't', at[x.reg], x.swz, x.ty, x.neg) if isinstance(x, V) and x.file == 't' else x
    return [(name, move(d), tuple(move(x) for x in a)) for name, d, a in s.code], n

# ---------------------------------------------------------------- TGSI text
def tgsi(s):
    code, nt = packed(s)
    L = ['VERT' if s.stage == 'vs' else 'FRAG']
    if s.stage == 'vs':
        for i in range(len(s.inputs)): L.append('DCL IN[%d]' % i)
        L.append('DCL OUT[0], POSITION')
        for i in range(len(s.outputs)): L.append('DCL OUT[%d], GENERIC[%d]' % (i + 1, i))
    else:
        for i, (_, mode) in enumerate(s.inputs):
            L.append('DCL IN[%d], GENERIC[%d], %s' % (i, i, 'CONSTANT' if mode == 'flat' else 'LINEAR'))
        for i in range(s.outputs): L.append('DCL OUT[%d], COLOR%s' % (i, '[%d]' % i if i else ''))
    for i in range(s.samplers): L.append('DCL SAMP[%d]' % i)
    for i in range(s.samplers): L.append('DCL SVIEW[%d], 2D, FLOAT' % i)
    if s.consts: L.append('DCL CONST[0..%d]' % (s.consts - 1))
    if nt: L.append('DCL TEMP[0..%d]' % (nt - 1))
    imms, body = [], []
    def src(x, mask):
        """swizzled operand whose component lands where the destination mask wants it"""
        sw = [0, 0, 0, 0]
        for k, comp in enumerate(mask): sw[comp] = x.swz[k if x.n > 1 else 0]
        fill = sw[mask[0]]
        sw = [sw[c] if c in mask else fill for c in range(4)]
        t = ''.join('xyzw'[c] for c in sw)
        if x.file == 'k':
            key = (x.ty, tuple(x.reg) + (0,) * (4 - len(x.reg)))
            if key not in imms: imms.append(key)
            r = 'IMM[%d]' % imms.index(key)
        else: r = {'t': 'TEMP', 'v': 'IN', 'c': 'CONST'}[x.file] + '[%d]' % x.reg
        return ('-' if x.neg else '') + r + '.' + t
    def dst(d, mask=None): return 'TEMP[%d].%s' % (d.reg, ''.join('xyzw'[c] for c in (mask or d.swz)))
    names = dict(mov='MOV', add='ADD', mul='MUL', div='DIV', min='MIN', max='MAX', floor='FLR', frac='FRC', itof='I2F', dp2='DP2',
                 lt='FSLT', ge='FSGE', sel='UCMP', ushr='USHR')
    names['and'], names['or'] = 'AND', 'OR'
    for name, d, a in code:
        if name in ('loop', 'endloop', 'brk'): body.append(dict(loop='BGNLOOP', endloop='ENDLOOP', brk='BRK')[name]); continue
        if name == 'if': body.append('UIF %s' % src(a[0], [0, 1, 2, 3][:1])); continue
        if name == 'else': body.append('ELSE'); continue
        if name == 'endif': body.append('ENDIF'); continue
        if name == 'tex': body.append('TXL %s, %s, SAMP[%d], 2D' % (dst(d), src(a[0], [0, 1, 2, 3]), a[1])); continue
        if name == 'out':
            body.append('MOV OUT[%d], %s' % (d, src(a[0], list(range(a[0].n))))); continue
        if name in ('sqrt', 'sin', 'exp2'):
            for k, c in enumerate(d.swz):
                x = a[0]; one = V(s, x.file, x.reg, [x.swz[k if x.n > 1 else 0]], x.ty, x.neg)
                body.append('%s %s, %s' % (dict(exp2='EX2').get(name, name.upper()), dst(d, [c]), src(one, [0])))
            continue
        if name == 'dp2': body.append('DP2 %s, %s, %s' % (dst(d), src(a[0], [0, 1]), src(a[1], [0, 1]))); continue
        body.append('%s %s, %s' % (names[name], dst(d), ', '.join(src(x, d.swz) for x in a)))
    for i, (ty, v) in enumerate(imms):
        L.append('IMM[%d] %s {%s}' % (i, 'FLT32' if ty == F else 'INT32',
                                     ', '.join(('%.9g' % c if ty == F else str(int(c))) for c in v)))
    body.append('END')
    return '\n'.join(L + ['%3d: %s' % (i, b) for i, b in enumerate(body)]) + '\n'

# ---------------------------------------------------------------- SM 4.0 tokens
OPC = dict(add=0, div=14, dp2=15, frac=26, exp2=25, ge=29, itof=43, lt=49, min=51, max=52, mov=54, sel=55, mul=56, floor=65, sqrt=75, ushr=85)
OPC['and'], OPC['or'], OPC['else'], OPC['endif'], OPC['if'] = 1, 60, 18, 21, 31
def sm4(s):
    code, nt = packed(s)
    out = []
    def ins(op, *toks, ctl=0):
        body = [t for tk in toks for t in tk]
        out.append(op | ctl | (len(body) + 1) << 24); out.extend(body)
    def dstop(typ, reg, mask): return [2 | sum(1 << (4 + c) for c in mask) | typ << 12 | 1 << 20, reg]
    def src(x, mask, scalar=False):
        sw = [0, 0, 0, 0]
        for k, comp in enumerate(mask): sw[comp] = x.swz[k if x.n > 1 else 0]
        sw = [sw[c] if c in mask else sw[mask[0]] for c in range(4)]
        if x.file == 'k':
            v = [x.reg[c] * (-1 if x.neg else 1) for c in sw]
            return [2 | 0 << 2 | 0xe4 << 4 | 4 << 12] + [struct.unpack('<I', struct.pack('<f', c) if x.ty == F else struct.pack('<i', int(c)))[0] for c in v]
        t = 2 | 1 << 2 | sum(sw[c] << (4 + 2 * c) for c in range(4))
        if scalar: t = 2 | 2 << 2 | sw[0] << 4
        head = {'t': 0, 'v': 1, 'c': 8}[x.file]
        t |= head << 12 | (2 if x.file == 'c' else 1) << 20
        idx = [0, x.reg] if x.file == 'c' else [x.reg]
        return ([t | 1 << 31, 1 << 6 | 1] if x.neg else [t]) + idx
    # declarations
    if s.consts: ins(89, [2 | 1 << 2 | 0xe4 << 4 | 8 << 12 | 2 << 20, 0, s.consts])
    for i in range(s.samplers): ins(90, [6 << 12 | 1 << 20, i])
    for i in range(s.samplers): ins(88, [7 << 12 | 1 << 20, i, 0x5555], ctl=3 << 11)
    for i, (n, mode) in enumerate(s.inputs):
        if s.stage == 'vs': ins(95, dstop(1, i, range(n)))
        else: ins(98, dstop(1, i, range(n)), ctl=(1 if mode == 'flat' else 2) << 11)
    if s.stage == 'vs':
        for i, (n, _) in enumerate(s.outputs): ins(101, dstop(2, i, range(n)))
        ins(103, dstop(2, len(s.outputs), range(4)), [1])
    else:
        for i in range(s.outputs): ins(101, dstop(2, i, range(4)))
    ins(104, [max(nt, 1)])
    for name, d, a in code:
        if name == 'if': ins(OPC['if'], src(a[0], [0], True), ctl=1 << 18); continue
        if name in ('loop', 'endloop', 'brk'): ins(dict(loop=48, endloop=22, brk=2)[name]); continue
        if name in ('else', 'endif'): ins(OPC[name]); continue
        if name == 'tex':
            ins(72, dstop(0, d.reg, d.swz), src(a[0], [0, 1, 2, 3]), [2 | 1 << 2 | 0xe4 << 4 | 7 << 12 | 1 << 20, a[1]],
                [6 << 12 | 1 << 20, a[1]], src(s.val(0.0), [0, 1, 2, 3])); continue
        if name == 'out':
            reg = d if s.stage == 'ps' else (len(s.outputs) if d == 0 else d - 1)
            ins(54, dstop(2, reg, range(a[0].n)), src(a[0], list(range(a[0].n)))); continue
        if name == 'sin':
            ins(77, dstop(0, d.reg, d.swz), [13 << 12], src(a[0], d.swz)); continue
        m = [0, 1] if name == 'dp2' else d.swz
        ins(OPC[name], dstop(0, d.reg, d.swz), *[src(x, m) for x in a])
    ins(62)
    return [(1 if s.stage == 'vs' else 0) << 16 | 0x40, len(out) + 2] + out

# ---------------------------------------------------------------- GLSL (Vulkan), for the compilers of real graphics chips (gpu/intel)
def glsl(s):
    """One file of GLSL 4.50. Colour outputs at location 0.., textures as set 0 binding 0.., the constants as push constants.
    Comparisons give -1 or 0 in whole numbers, as in the two forms above"""
    L = ['#version 450']
    ty = lambda n, t: (['float', 'vec2', 'vec3', 'vec4'] if t == F else ['int', 'ivec2', 'ivec3', 'ivec4'])[n - 1]
    for i, (n, mode) in enumerate(s.inputs):
        flat = 'flat ' if mode == 'flat' and s.stage == 'ps' else ''
        L.append('layout(location=%d) %sin %s v%d;' % (i, flat, ty(4 if s.stage == 'vs' else n, I if mode == 'int' else F), i))
    if s.stage == 'vs':
        for i, (n, mode) in enumerate(s.outputs): L.append('layout(location=%d) %sout %s o%d;' % (i, 'flat ' if mode == 'flat' else '', ty(n, F), i + 1))
    else:
        for i in range(s.outputs): L.append('layout(location=%d) out vec4 o%d;' % (i, i))
    for i in range(s.samplers): L.append('layout(set=0,binding=%d) uniform sampler2D s%d;' % (i, i))
    used = sorted({x.reg for _, _, a in s.code for x in a if isinstance(x, V) and x.file == 'c'})
    s.used_consts = used[-1] + 1 if used else 0
    if used: L.append('layout(push_constant) uniform K { vec4 c[%d]; };' % s.used_consts)
    L.append('void main() {')
    temps = {}
    for _, d, a in s.code:
        for x in ([d] if isinstance(d, V) else []) + [x for x in a if isinstance(x, V)]:
            if x.file == 't': assert temps.setdefault(x.reg, x.ty) == x.ty
    for r, t in sorted(temps.items()): L.append('%s t%d = %s(0);' % (ty(4, t), r, ty(4, t)))
    num = lambda v, t: ('intBitsToFloat(%d)' % struct.unpack('<i', struct.pack('<f', v))[0]) if t == F else '%d' % v
    def src(x, n):
        """the operand as n components"""
        sw = [x.swz[k if x.n > 1 else 0] for k in range(n)]
        if x.file == 'k':
            t = '%s(%s)' % (ty(n, x.ty), ','.join(num(x.reg[c], x.ty) for c in sw)) if n > 1 else num(x.reg[sw[0]], x.ty)
        else: t = ('c[%d]' if x.file == 'c' else x.file + '%d') % x.reg + ('.' + ''.join('xyzw'[c] for c in sw))
        return '(-%s)' % t if x.neg else t
    two = dict(add='+', mul='*', div='/', ushr='>>'); two['and'], two['or'] = '&', '|'
    one = dict(floor='floor', frac='fract', sqrt='sqrt', sin='sin', exp2='exp2')
    for name, d, a in s.code:
        if name == 'if': L.append('if (%s != 0) {' % src(a[0], 1)); continue
        if name in ('else', 'endif', 'loop', 'endloop', 'brk'):
            L.append({'else': '} else {', 'endif': '}', 'loop': 'for (;;) {', 'endloop': '}', 'brk': 'break;'}[name]); continue
        if name == 'out':
            if s.stage == 'vs' and d == 0: L.append('gl_Position = %s;' % src(a[0], 4))
            else:
                n = 4 if s.stage == 'ps' else s.outputs[d - 1][0]
                L.append('o%d = %s;' % (d, src(a[0], n)))
            continue
        n = d.n; to = 't%d.%s = ' % (d.reg, ''.join('xyzw'[c] for c in d.swz))
        if name == 'tex': L.append(to + 'textureLod(s%d, %s, 0.0);' % (a[1], src(a[0], 2)))
        elif name == 'mov': L.append(to + src(a[0], n) + ';')
        elif name == 'itof': L.append(to + '%s(%s);' % (ty(n, F), src(a[0], n)))
        elif name == 'ushr': L.append(to + '%s(%s(%s) >> %s(%s));' % (ty(n, I), 'u' + ty(n, I) if n > 1 else 'uint', src(a[0], n), 'u' + ty(n, I) if n > 1 else 'uint', src(a[1], n)))
        elif name in two: L.append(to + '%s %s %s;' % (src(a[0], n), two[name], src(a[1], n)))
        elif name in ('min', 'max'): L.append(to + '%s(%s, %s);' % (name, src(a[0], n), src(a[1], n)))
        elif name == 'dp2': L.append(to + 'dot(%s, %s);' % (src(a[0], 2), src(a[1], 2)))
        elif name in one: L.append(to + '%s(%s);' % (one[name], src(a[0], n)))
        elif name in ('lt', 'ge'):
            p = [(src(V(s, a[0].file, a[0].reg, [a[0].swz[k if a[0].n > 1 else 0]], a[0].ty, a[0].neg), 1),
                  src(V(s, a[1].file, a[1].reg, [a[1].swz[k if a[1].n > 1 else 0]], a[1].ty, a[1].neg), 1)) for k in range(n)]
            L.append(to + '%s(%s);' % (ty(n, I), ','.join('%s %s %s ? -1 : 0' % (x, '<' if name == 'lt' else '>=', y) for x, y in p)))
        elif name == 'sel':
            part = lambda x, k: src(V(s, x.file, x.reg, [x.swz[k if x.n > 1 else 0]], x.ty, x.neg), 1)
            L.append(to + '%s(%s);' % (ty(n, d.ty), ','.join('%s != 0 ? %s : %s' % tuple(part(x, k) for x in a) for k in range(n))))
        else: raise NotImplementedError(name)
    return '\n'.join(L + ['}']) + '\n'
