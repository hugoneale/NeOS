#!/usr/bin/env python3
"""The mathematics Windows programs find in the sealed box (box/win_math.s), run here as they are and held against this machine's own C
library: ordinary, small, large and special numbers. At most one step of the last bit apart. A Linux program; no virtual machine.
Run: python3 tests/test_winmath.py"""
import ctypes as C, decimal, math, mmap, os, random, struct, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(root, 'tools'))
import genmath
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what, flush=True); fails += not ok
check(open(os.path.join(root, 'box', 'win_math.p')).read() == genmath.text(), 'box/win_math.p is what tools/genmath.py makes of box/win_math.s')
code, at = genmath.code()
mem = mmap.mmap(-1, 8192, prot=mmap.PROT_READ | mmap.PROT_WRITE | mmap.PROT_EXEC); mem.write(code)
base = C.addressof(C.c_char.from_buffer(mem)); L = C.CDLL('libm.so.6'); D, S, P, I = C.c_double, C.c_float, C.c_void_p, C.c_longlong
# numbers with a point go in the same registers here as on Windows; rcx and rdx are the fourth and third whole numbers here
def fn(name, res, *a): return C.CFUNCTYPE(res, *a)(base + at['f_' + name])
def lib(name, res, *a):
    f = getattr(L, name); f.restype = res; f.argtypes = a; return f
def order(x, w):    # the bits as a number that counts steps
    v = struct.unpack('<q' if w == 8 else '<i', struct.pack('<d' if w == 8 else '<f', x))[0]
    return v if v >= 0 else -(v & (1 << (w * 8 - 1)) - 1)
def apart(x, y, w):
    if x != x or y != y: return 0 if x != x and y != y else 1 << 60
    if x == y == 0: return 0 if math.copysign(1, x) == math.copysign(1, y) else 1 << 60
    return abs(order(x, w) - order(y, w))
rnd = random.Random(3)
INF, NAN = math.inf, math.nan
SPECIAL = [0.0, -0.0, 1.0, -1.0, 0.5, -0.5, 2.0, -2.0, 1.5, 2.5, -2.5, 3.0, 0.49999999999999994, -0.49999999999999994, 1e-320, -1e-320, 2.2250738585072014e-308, 1e-20, -1e-20, 1e15, 4503599627370497.5,
           9007199254740993.0, 1e300, -1e300, 1.7976931348623157e308, 709.7, 709.8, -745.1, -745.2, 710.4, 710.5, 1024.0, -1074.0, math.pi, math.pi / 2, math.pi / 4, 0.29, 1 - 2**-53, 1 + 2**-52, INF, -INF, NAN]
def many(lo, hi, n=4000): return [rnd.uniform(lo, hi) for _ in range(n)] + [rnd.choice((1, -1)) * 2 ** rnd.uniform(-40, 9) for _ in range(n // 2)]
wide = [struct.unpack('<d', struct.pack('<Q', rnd.getrandbits(64)))[0] for _ in range(3000)]
ones = dict(sin=many(-1e4, 1e4) + many(-2e9, 2e9), cos=many(-1e4, 1e4) + many(-2e9, 2e9), tan=many(-1e4, 1e4) + many(-2e9, 2e9), asin=many(-1, 1), acos=many(-1, 1), atan=many(-50, 50) + wide,
            exp=many(-746, 710), exp2=many(-1080, 1025), expm1=many(-50, 710), log=many(0, 100) + many(.9, 1.1) + wide, log10=many(0, 100) + wide, log2=many(0, 100) + wide, log1p=many(-1, 3), sinh=many(-711, 711),
            cosh=many(-711, 711), tanh=many(-23, 23), asinh=many(-100, 100) + wide, acosh=many(1, 100) + wide, atanh=many(-1, 1), cbrt=many(-1000, 1000) + wide, sqrt=wide, fabs=wide, floor=many(-99, 99) + wide,
            ceil=many(-99, 99) + wide, trunc=many(-99, 99) + wide, round=many(-99, 99) + wide, rint=many(-99, 99) + wide)
big = lambda n, x: n in ('sin', 'cos', 'tan') and 2**31 <= abs(x) < INF      # said in docs/WINAPPS.md: past 2^31 turns are not exact
# the C library here is itself up to 4 steps off for these two: worked out with 50 figures instead
decimal.getcontext().prec = 50; Dec = decimal.Decimal
def exact(f, small): return lambda x: x if x != x or x == 0 or abs(x) < small or abs(x) == INF and small == 0 else math.copysign(float(f(Dec(abs(x)))), x)
def dtanh(x): return Dec(1) if x > 40 else ((2 * x).exp() - 1) / ((2 * x).exp() + 1)
REF = dict(tanh=exact(dtanh, 1e-15), cbrt=exact(lambda x: x ** (Dec(1) / 3), 0))
def compare(name, w, args, limit=1):
    f, g = fn(name, S if w == 4 else D, *[S if w == 4 else D] * len(args[0])), lib(name, S if w == 4 else D, *[S if w == 4 else D] * len(args[0]))
    if name.rstrip('f') in REF: r = REF[name.rstrip('f')]; g = r if w == 8 else lambda x: short(r(x))
    worst, wh = 0, None; off = 0
    for a in args:
        x, y = f(*a), g(*a); d = apart(x, y, w); off += d > 0
        if d > worst: worst, wh = d, (a, x, y)
    check(worst <= limit, '%s: %d numbers, %d differ in the last bit' % (name, len(args), off) + ('' if worst <= limit else '  %d steps apart at %r' % (worst, wh)))
def short(x):
    try: return struct.unpack('<f', struct.pack('<f', x))[0]
    except OverflowError: return math.copysign(INF, x)
for n, xs in ones.items(): compare(n, 8, [(x,) for x in SPECIAL + xs if not big(n, x)])
for n in ones:
    if 'f_%sf' % n in at: compare(n + 'f', 4, [(x,) for x in map(short, SPECIAL + ones[n][:2500]) if not big(n, x)])
pairs = [(x, y) for x in SPECIAL for y in SPECIAL]
wp = [p for p in zip(wide, reversed(wide)) if p[0] == p[0] and p[1] == p[1]]
POW = pairs + [(float(b), float(e)) for b in range(-12, 13) for e in range(-20, 23)] + [(rnd.uniform(0, 50), rnd.uniform(-180, 180)) for _ in range(6000)] + [(rnd.uniform(.99, 1.01), rnd.uniform(-7e4, 7e4)) for _ in range(3000)] + wp
compare('pow', 8, POW); compare('powf', 4, [(short(a), short(b)) for a, b in POW])
check(all(fn('pow', D, D, D)(float(b), float(e)) == float(b ** e) for b in range(2, 13) for e in range(0, 60) if b ** e < 2**53), 'whole powers are whole')
AT = pairs + [(rnd.uniform(-9, 9), rnd.uniform(-9, 9)) for _ in range(5000)] + wp
compare('atan2', 8, AT); compare('atan2f', 4, [(short(a), short(b)) for a, b in AT])
compare('fmod', 8, AT, 0); compare('hypot', 8, [p for p in AT if not (NAN in p or any(v != v for v in p))]); compare('fmin', 8, [p for p in AT if p[0] != p[1]], 0); compare('fmax', 8, [p for p in AT if p[0] != p[1]], 0); compare('copysign', 8, [p for p in AT if p[0] == p[0]], 0)
# those that hand back a second number, or a whole one
z3 = (I, I, P); bad = []
buf = C.create_string_buffer(8); ad = C.addressof(buf)
for x in SPECIAL + many(-1e6, 1e6) + wide:
    r = fn('modf', D, D, *z3)(x, 0, 0, ad); w = struct.unpack('<d', buf.raw)[0]; y = math.modf(x)
    if apart(r, y[0], 8) or apart(w, y[1], 8): bad.append(('modf', x, r, w))
    r = fn('frexp', D, D, *z3)(x, 0, 0, ad); w = struct.unpack('<i', buf.raw[:4])[0]; y = math.frexp(x)
    if apart(r, y[0], 8) or w != y[1]: bad.append(('frexp', x, r, w))
    k = rnd.randint(-1200, 1200); r = fn('ldexp', D, D, I, I, I)(x, 0, 0, k); y = lib('ldexp', D, D, C.c_int)(x, k)
    if apart(r, y, 8): bad.append(('ldexp', x, k, r, y))
    if fn('isnan', C.c_int, D)(x) != (x != x) or fn('finite', C.c_int, D)(x) != math.isfinite(x): bad.append(('isnan', x))
    if x == x and abs(x) < 2**62:
        if fn('llrint', I, D)(x) != round(x) or fn('llround', I, D)(x) != int(lib('round', D, D)(x)): bad.append(('llround', x))
    t = abs(x); c = 2 if x != x else {True: (0x20, 0x40), False: (4, 0x200) if t == INF else (0x10, 0x80) if t < 2.2250738585072014e-308 else (8, 0x100)}[t == 0][math.copysign(1, x) > 0]
    if fn('fpclass', C.c_int, D)(x) != c: bad.append(('fpclass', x, fn('fpclass', C.c_int, D)(x), c))
check(not bad, 'modf, frexp, ldexp, llrint, llround, _isnan, _finite, _fpclass' + (' %s' % bad[:4] if bad else ''))
check([fn('llabs', I, I, I, I, I)(0, 0, 0, v) for v in (5, -5, 0, -2**40)] == [5, 5, 0, 2**40] and [fn('labs', C.c_int, I, I, I, I)(0, 0, 0, v) for v in (7, -7, 0)] == [7, 7, 0], 'labs, llabs')
def inside(x, y): return abs(x - y) < 1e-6
check(all(inside(fn(n, D, D)(x), getattr(math, n)(x)) for n in ('sin', 'cos') for x in (3e9, -1e10, 1e11)), 'turns past 2^31 are still close')
print('ALL PASS' if not fails else '%d FAILED' % fails); sys.exit(1 if fails else 0)
