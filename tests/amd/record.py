#!/usr/bin/env python3
"""Takes the last picture NeOS drew on the stand-in (tests/test_gpu.py OUT amd leaves its memory in OUT/amd.vram) and packs everything the chip
needs to draw it again into one file for replay.py, with the picture that should come out.
   python3 tests/amd/record.py OUT/amd.vram neos-frame.bin [check]
check: also runs replay.py against a pretended Linux that hands the commands to the stand-in's engine, so that all but the real chip is tried."""
import ctypes, importlib.util, json, mmap, os, struct, subprocess, sys, tempfile, zlib
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); BASE = 0xf400000000
def names():
    import re
    return {m[1]: int(m[2], 0) for m in re.finditer(r'^const (AMG_\w+) (\w+)', open(HERE + '/../../gpu/amd.p').read(), re.M)}
def library():
    so = os.path.join(tempfile.mkdtemp(), 'libplay.so'); subprocess.run(['cc', '-O3', '-w', '-shared', '-fPIC', '-o', so, HERE + '/play.c', '-lm', '-lpthread'], check=True, stderr=subprocess.DEVNULL); return ctypes.CDLL(so)
LIB = None
def play(mem, head, clear):
    global LIB; LIB = LIB or library(); log = tempfile.mktemp(); c = np.frombuffer(clear, '<u4').copy()
    n = LIB.play(ctypes.c_void_p(mem), ctypes.c_uint64(head['base']), ctypes.c_uint64(head['size']), ctypes.c_uint64(head['commands']), head['words'], ctypes.c_void_p(c.ctypes.data), len(c), log.encode())
    print('the stand-in:', open(log).read().strip()[-400:]); return n
def packets(p):
    i = 0
    while i < len(p):
        if int(p[i]) == 0xffff1000: i += 1; continue
        n = (int(p[i]) >> 16 & 0x3fff) + 2; yield i, int(p[i]) >> 8 & 255, [int(x) for x in p[i:i + n]]; i += n
def frame(vram):
    """our part of the memory, its last buffer of commands, and for each thing drawn: where the commands for it end, into what, with which shader"""
    V = np.memmap(vram, 'u1', 'r'); G = names(); w = lambda a, n: np.frombuffer(bytes(V[a:a + n * 4]), '<u4')
    at = next(a for a in range(0x2000000, len(V) - 0x1000000, 0x400000) if w(a + G['AMG_RING'], 1)[0] == 0xc0004a00)                       # the ring starts with PREAMBLE_CNTL
    r = w(at + G['AMG_RING'], 16384); mark = w(at + G['AMG_MARK'], 1)[0]
    k = [i for i in range(len(r) - 12) if r[i] == 0xc0023f00 and r[i + 4] == 0xc0064900 and r[i + 9] == mark]; assert len(k) == 1, 'the last buffer'
    ib, words = int(r[k[0] + 1]) | int(r[k[0] + 2]) << 32, int(r[k[0] + 3]); p = w(ib - BASE, words); reg, out = {}, []
    for i, op, b in packets(p):
        if op in (0x69, 0x76):
            for j, v in enumerate(b[2:]): reg[op, b[1] + j] = v
        if op == 0x2d:
            c = lambda r: reg[0x69, r]; out.append(dict(at=i, end=i + len(b), picture=(c(0x318) << 8) - BASE, width=(c(0x31a) >> 14) + 1, height=(c(0x31a) & 0x3fff) + 1, pitch=(c(0x1e8) + 1) * 4, plain=c(0x31c) >> 2 & 31 == 10, shader=(reg[0x76, 8], c(0x1e0) >> 30 & 1)))
    return V, at, p, out, w(at + G['AMG_CLEAR'], 904).tobytes(), G
def recipe(chip='renoir'):
    l = [x.split() for x in open(HERE + '/../../gpu/amd/%s.txt' % chip) if x[0] != '#']
    return {x[0]: [int(v, 16) for v in x[1:]] for x in l if x[0] != 'const'}, {x[1]: int(x[2]) for x in l if x[0] == 'const'}
PROGRESS, DONE, COUNT = 0x800, 0x840, 0x880              # behind AMG_MARK: how far the commands were read, the chip's own "finished", and a place it counts pixels in
def steps(p, out, mark, parts=False):
    """the picture in small steps, each a whole buffer of commands: when the chip stops, the step says at what. Name, commands, what was drawn last, how many things"""
    R, C = recipe(); note = lambda v: [0xc0033700, 0x100500, mark + PROGRESS & 0xffffffff, mark + PROGRESS >> 32, v]; p = [int(x) for x in p]
    def end(v):
        s = list(R['SETTLE'])
        for k, a in (('AS_EOP', mark + COUNT), ('AS_FENCE', mark + DONE), ('AS_WAIT', mark + DONE)): s[C[k]:C[k] + 2] = [a & 0xffffffff, a >> 32]
        s[C['AS_VALUE']] = s[C['AS_WVALUE']] = v; return s
    def upto(k, only=None, count=None, also=[]):
        """the picture's own commands up to the k-th thing drawn, with a note after each; only: leave out the drawing of all others"""
        w, last = [], 0
        for i, d in enumerate(out[:k]):
            w += p[last:d['at']]; last = d['end']
            if only is None or i == only:
                if count: w += [0xc0002f00, count]
                w += also + p[d['at']:d['end']] + note(i + 1)
        return w
    pad = lambda w: w + [0xffff1000] * (-len(w) % 8)
    if parts: return upto, end, pad
    seen, mix = {out[0]['shader']}, []
    for i, d in enumerate(out[1:], 1):
        if d['shader'] not in seen: seen.add(d['shader']); mix.append(i) if d['plain'] else None
    r = [('nothing at all', [0xffff1000] * 16, None, 0), ('one word written to memory', note(0x4e65), None, 0), ('the chip reports that it finished', end(0x4f53), None, 0),
         ('all settings, nothing drawn', p[:out[0]['at']] + end(1), None, 0), ('one rectangle, cut off before its first pixel', upto(2, 1, 1, [0xc0016900, 0x82, 0]) + end(1), None, 2), ('one see-through rectangle on white', upto(2, 1, 1) + end(2), out[1], 2), ('the wallpaper alone', upto(1) + end(3), out[0], 1)]
    for n, i in enumerate(mix): r.append(('the first %d things' % (i + 1), upto(i + 1) + end(5 + n), out[i], i + 1))
    r.append(('the whole picture, %d things' % len(out), upto(len(out)) + end(99), out[-1], len(out))); return [(n, pad(w), o, k) for n, w, o, k in r]
def change(w, regs):
    """the same commands with some context registers set to something else; regs: number, what becomes of the value"""
    w = list(w)
    for i, op, b in packets(w):
        if op == 0x69:
            for j in range(len(b) - 2):
                if b[1] + j in regs: w[i + 2 + j] = regs[b[1] + j](b[2 + j])
    return w
CUT = {0x311: lambda v: v & ~0x7ff | 0x40003}                                                          # no sorting into tiles
PLAIN = {0x202: lambda v: v | 1, 0x1d5: lambda v: 0, 0x1d6: lambda v: 0, 0x1d7: lambda v: 0, 0x1d8: lambda v: 0}      # two pixels at a time, without the shortcuts of "RB+"
def moved(w, old, new): return change(w, {r: lambda v: (BASE + new) >> 8 if v == (BASE + old) >> 8 else v for r in (0x318, 0x31f, 0x321)})
def anew(w, which):
    """before each thing drawn, everything set so far is set again; "clear": after clearing it all first, as if each were the first"""
    R, C = recipe(); w = list(w); reg, r, last = {}, [], 0
    for i, op, b in packets(w):
        if op in (0x69, 0x76, 0x79, 0x7a):
            for j, v in enumerate(b[2:]): reg[op, (b[1] & 0xffff) + j] = b[1] >> 28, v
        if op == 0x2d:
            r += w[last:i] + (R['PRE'] if which == 'clear' else [])
            for (o, a), (x, v) in reg.items():
                if which == 'clear' or o == which: r += [0xc0010000 | o << 8, a | x << 28, v]
            last = i
    return r + w[last:]
def trials(p, out, mark, base):
    """the first four things, which lose the third or the fourth at random on the laptop, with one change each. To be done many times over"""
    R, C = recipe(); upto, end, pad = steps(p, out, mark, True); four = upto(4) + end(20); r = []
    num = lambda w, f: [x for i, op, b in packets(w) for x in f(op, b)]                                                     # each packet through f
    add = lambda n, w: r.append((n, pad(list(w))))
    S = R['SETTLE']; before = lambda x: num(four, lambda op, b: x + b if op == 0x2d else b); drop = lambda q: num(four, lambda op, b: [] if q(op, b) else b)
    add('as it is', four)
    add('without the first', num(four, (lambda n=[0]: lambda op, b: (n.__setitem__(0, n[0] + 1), [] if n[0] == 1 else b)[1] if op == 0x2d else b)()))
    add('without the second', num(four, (lambda n=[0]: lambda op, b: (n.__setitem__(0, n[0] + 1), [] if n[0] == 2 else b)[1] if op == 0x2d else b)()))
    add('the second with one rectangle', num(four, lambda op, b: [b[0], 1] if op == 0x2f else b))
    add('all state again', anew(four, 0x69)); add('all shader registers again', anew(four, 0x76)); add('cleared and all again', anew(four, 'clear'))
    add('how to count again', num(four, lambda op, b: [0xc0017a00, 0x10000242, 6, 0xc0017a00, 0x40000258, 0x70007f] + b if op == 0x2d else b))
    add('each drawn twice', num(four, lambda op, b: b + b if op == 0x2d else b))
    add('a pause before each', before([0xc0ff1000] + [0] * 256 + [0xc0ff1000] + [0] * 256)); add('a long pause before each', before(([0xc0ff1000] + [0] * 256) * 12))
    add('a wait for the corners before each', before([0xc0004600, 0x40f])); add('a wait for the pixels before each', before([0xc0004600, 0x410]))
    add('without packing rectangles', num(four, lambda op, b: [b[0], b[1], b[2] & ~0x600000] if op == 0x7a and b[1] & 0xffff == 0x258 else b))
    add('without late room', num(four, lambda op, b: [0 if b[1] + j - 2 == 0x47 and j > 1 else v for j, v in enumerate(b)] if op == 0x76 else b))
    add('all units for corners', num(four, lambda op, b: [0x3fffff if b[1] + j - 2 == 0x46 and j > 1 else v for j, v in enumerate(b)] if op == 0x76 else b))
    add('without tile batches', change(four, {0x311: lambda v: v & ~0x7ff | 0x40003})); add('without the filter for small things', change(four, {0x20c: lambda v: 0}))
    add('without the batch marks', drop(lambda op, b: op == 0x46 and b[1] == 0xe)); add('without the count event', drop(lambda op, b: op == 0x46 and b[1] == 0x115)); add('without the colour event', drop(lambda op, b: op == 0x46 and b[1] == 0x2e))
    add('without emptying the texture cache', drop(lambda op, b: op == 0x58 and b[1] == 0x400000)); add('emptying all caches', num(four, lambda op, b: [b[0], 0x28c40000] + b[2:] if op == 0x58 else b))
    add('without waiting in between', drop(lambda op, b: op == 0x42 or op == 0x49 and b[5] != 20 or op == 0x3c and b[4] != 20))
    add('with DISABLE_DUAL_QUAD', change(four, {0x202: lambda v: v | 1})); add('with pixel counting', change(four, {1: lambda v: 0x11000102}))
    # the chip's own counters after each thing: corners, triangles, pixels
    def look(wait):
        r, n = [0xc0004600, 0x19], 0
        for i, op, b in packets(four):
            r += b
            if op == 0x2d: n += 1; q = mark + COUNTERS + 128 * n; r += wait + [0xc0024600, 0x21e, q & 0xffffffff, q >> 32]
        return r
    add('with the counters', look([])); add('with the counters, waiting', look([0xc0004600, 0x2e, 0xc0004600, 0x410]))
    return sorted(r, key=lambda x: (not x[0].startswith(('as it is', 'with the counters')), x[0].startswith(('without w', 'without the c', 'each', 'cleared'))))       # one that stops the chip ends the test: the useful first, the daring last
COUNTERS = 0x900
def ranges(b): return (np.flatnonzero(np.diff(np.concatenate([[0], b, [0]]))).reshape(-1, 2) * 4096).tolist()
def main(vram, path, check=False):
    V, at, p, out, clear, G = frame(vram); w, h = out[-1]['width'], out[-1]['height']; end = max([x['picture'] + x['pitch'] * x['height'] for x in out] + [at + G['AMG_TEX']])
    size = (max(end, int(np.flatnonzero(V[at:at + 0x10000000:4096])[-1]) * 4096 + at + 4096) + 0xffff) & ~0xffff; mk = BASE + at + G['AMG_MARK']; todo = [x + ({},) for x in steps(p, out, mk)]; many = trials(p, out, mk, None); orders = size
    size += sum((len(s[1]) * 4 + 255 & ~255) for s in todo + many) + 0xffff & ~0xffff; mem = mmap.mmap(-1, size); m = np.frombuffer(mem, 'u1'); m[at:orders] = V[at:orders]
    fw, tmr = at + G['AMG_FW'], at + G['AMG_TEX']; m[fw:tmr] = 0; m[at:at + G['AMG_MARK'] + 4096] = 0                                           # neither firmware nor the security processor's part
    c = np.frombuffer(mem, '<u4', (G['AMG_VERT'] - G['AMG_CODE']) // 4, at + G['AMG_CODE']); n = int(np.flatnonzero(c)[-1]) + 1; c[n:] = 0xbf810000       # behind the shaders "end": one that runs on stops there
    for x in out:                                                                                                                           # what is drawn starts as grey noise: an old picture cannot pass for a new one
        if x['width'] == w: m[x['picture']:x['picture'] + x['pitch'] * x['height']] = 0x55
    spec = importlib.util.spec_from_file_location('replay', HERE + '/replay.py'); rp = importlib.util.module_from_spec(spec); spec.loader.exec_module(rp)
    head = dict(base=BASE, size=size, progress=at + G['AMG_MARK'] + PROGRESS, done=at + G['AMG_MARK'] + DONE, steps=[], parts=[]); o = orders
    for n, x, d, k, more in todo: m[o:o + len(x) * 4] = np.array(x, '<u4').view('u1'); head['steps'].append(dict(name=n, commands=BASE + o, words=len(x), things=k, **(dict({q: d[q] for q in ('picture', 'width', 'height', 'pitch')}, fill=255 if n.startswith('one see') else 0xaa if more else -1) if d else {}), **{a: b for a, b in more.items() if a != 'like'})); o += len(x) * 4 + 255 & ~255
    head['trials'] = []
    for n, x in many: m[o:o + len(x) * 4] = np.array(x, '<u4').view('u1'); head['trials'].append(dict(name=n, commands=BASE + o, words=len(x))); o += len(x) * 4 + 255 & ~255
    head['mark'] = at + G['AMG_MARK']; head['counters'] = at + G['AMG_MARK'] + COUNTERS; mid = lambda d, x, y: d['picture'] + d['pitch'] * y + x * 4
    head['spots'] = [[mid(out[2], 960, 540), mid(out[2], 650, 330), mid(out[2], 1290, 760)], [mid(out[3], 87, 57), mid(out[3], 5, 5), mid(out[3], 170, 110)]]        # a pixel each in the middle and near two corners of the third and the fourth thing
    start = m.copy(); used = start.reshape(-1, 65536).any(1); edge = np.flatnonzero(np.diff(np.concatenate([[0], used, [0]]))).reshape(-1, 2) * 65536; head['parts'] = [(int(s), int(e - s)) for s, e in edge]; want, known = [], {}
    for s, t in zip(head['steps'], todo):
        do = dict(head, **s)
        if t[4] and t[4]['like'] != t[1]: x = np.array(t[4]['like'], '<u4').view('u1'); do.update(commands=BASE + orders, words=len(x) // 4)      # the stand-in knows one way only: what should come out is the same
        m[:] = start; now = lambda: rp.colours(m[s['picture']:s['picture'] + s['pitch'] * s['height']].tobytes(), s['width'], s['height'], s['pitch'])
        if 'picture' in s:
            if s['fill'] >= 0: m[s['picture']:s['picture'] + s['pitch'] * s['height']] = s['fill']
            old = now()
        before = m.copy()
        if do['commands'] != s['commands']: m[orders:orders + len(x)] = x
        assert play(m.ctypes.data, do, clear) == 0, s['name']; m[orders:] = start[orders:]; s['pages'] = ranges((m != before).reshape(-1, 4096).any(1)); s['after'] = [int(np.frombuffer(mem, '<u4', 1, head[k])[0]) for k in ('progress', 'done')]
        if 'picture' in s:
            new = now(); k = known.setdefault(hash(new), sum(map(len, want))); s['want'] = k
            if k == sum(map(len, want)): want.append(new)
            s['moved'] = round(rp.compare(old, new)[0], 4); assert s['moved'] > 0.01, s       # so that nothing drawn is not taken for the same
    j = json.dumps(head).encode(); open(path, 'wb').write(b'NEOSFRM2' + struct.pack('<I', len(j)) + j + zlib.compress(b''.join(start[s:s + n].tobytes() for s, n in head['parts']) + b''.join(want), 9)); print(path, os.path.getsize(path) >> 10, 'KiB,', len(todo), 'steps')
    if not check: return 0
    kids = []                                                     # four pretended chips at once: a good one, one that stops, one that draws nothing, one that loses what goes into the first blur's buffer
    for a in ((), (5,), (0, 1), (0, 0, out[3]['picture'])):
        k = os.fork(); kids.append(k) if k else os._exit(pretend(rp, path, clear, *a))
    return max([os.waitstatus_to_exitcode(os.waitpid(k, 0)[1]) for k in kids])
def pretend(rp, path, clear, hang=0, lazy=0, lossy=0):
    """Linux as replay.py sees it, as far as it asks; every number it sends is looked at"""
    f = tempfile.TemporaryFile(); st = {}
    def ioctl(fd, op, arg):
        assert len(arg) == op >> 16 & 0x3fff, '%x: %d bytes' % (op, len(arg)); u = struct.unpack
        if op == rp.INFO:
            p, n, q = u('<QII', arg[:16]); r = bytearray(n)
            if q == 0x16: struct.pack_into('<5I', r, 0, 0x164c, 0, 0xa1, 0xc2, 0x8e)
            ctypes.memmove(p, bytes(r), n); return arg
        if op == rp.GEM_CREATE: st['size'] = u('<Q', arg[:8])[0]; f.truncate(st['size']); return struct.pack('<4Q', 7, 0, 0, 0)
        if op == rp.GEM_MMAP: assert arg[0] == 7; return struct.pack('<Q', 0)
        if op == rp.GEM_VA: h, _, o, fl, va, off, n = u('<4I3Q', arg[:40]); assert (h, o, fl, off) == (7, 1, 14, 0); st['va'] = va, n; return arg
        if op == rp.CTX: return struct.pack('<4I', 3, 0, 0, 0) if arg[0] == 1 else bytes(16)
        if op == rp.CS:
            c, l, n, _, t = u('<4IQ', arg); assert (c, l, n) == (3, 0, 2); ch = [u('<IIQ', ctypes.string_at(x, 16)) for x in u('<2Q', ctypes.string_at(t, 16))]
            assert [x[:2] for x in ch] == [(6, 6), (1, 8)]; bo = u('<4IQ', ctypes.string_at(ch[0][2], 24)); assert bo[2:4] == (1, 8) and u('<I', ctypes.string_at(bo[4], 4))[0] == 7
            _, fl, va, n, ip, _, _ = u('<IIQIIII', ctypes.string_at(ch[1][2], 32)); assert fl == ip == 0 and st['va'][0] <= va and va + n <= sum(st['va']) and n % 32 == 0
            st['n'] = st.get('n', 0) + 1
            if st['n'] == hang or lazy and st['n'] > 5: return struct.pack('<3Q', 9, 0, 0)
            m = np.frombuffer(mmap.mmap(f.fileno(), st['size']), 'u1'); was = m[lossy:lossy + 655360].copy(); bad = play(m.ctypes.data, dict(base=st['va'][0], size=st['va'][1], commands=va, words=n // 4), clear)
            if lossy: m[lossy:lossy + 655360] = was
            assert not bad or st['n'] > 16; return struct.pack('<3Q', 9, 0, 0)            # some of the variations use ways the stand-in does not know and grumbles about
        if op == rp.WAIT_CS:
            assert u('<Q', arg[:8])[0] == 9
            if st['n'] == hang: st['w'] = st.get('w', 0) + 1; raise_ = st['w'] > 2; assert st['w'] < 4
            else: return bytes(32)
            if raise_: raise OSError(62, 'Timer expired')
            return struct.pack('<Q24x', 1)
        raise AssertionError('%x' % op)
    rp.fcntl = type('F', (), {'ioctl': staticmethod(ioctl)}); rp.__file__ = os.path.join(tempfile.mkdtemp(), 'x'); name = tempfile.mkstemp()[1]; real = os.open
    rp.os.open = lambda *a: os.dup(f.fileno()) if a[0] == name else real(*a)
    try: rp.main([path], ask=lambda s: 'y', cards=[name], times=2)
    finally: os.open = real
    text = open(os.path.dirname(rp.__file__) + '/neos-report.txt').read()
    if lossy: ok = 'the first 4 things\n' in text and 'memory changed' in text and 'NOT THE SAME' in text and text.count('third lost   0, fourth lost   2') == text.count('fourth lost') > 20
    elif lazy: ok = text.count('NOT THE SAME') == text.count('mean difference') > 9 and 'pictures not the same' in text
    elif hang: ok = 'step %d of' % hang in text and 'DID NOT FINISH: ETIME' in text and 'step %d of' % (hang + 1) not in text and 'THE CHIP STOPPED' in text
    else: ok = 'THE SAME PICTURE' in text and text.count('third lost   0, fourth lost   0') > 20
    print('PASS' if ok else 'FAIL', 'replay.py on a pretended Linux ' + ('that restarts the chip at step %d says so and stops' % hang if hang else 'whose chip draws nothing says so at every step' if lazy else 'whose chip loses one buffer says where' if lossy else 'draws every step as recorded')); return not ok
if __name__ == '__main__': sys.exit(main(sys.argv[1], sys.argv[2], sys.argv[3:] == ['check']))
