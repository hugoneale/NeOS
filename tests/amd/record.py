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
def steps(p, out, mark):
    """the picture in small steps, each a whole buffer of commands: when the chip stops, the step says at what. Name, commands, what was drawn last, how many things"""
    R, C = recipe(); note = lambda v: [0xc0033700, 0x100500, mark + PROGRESS & 0xffffffff, mark + PROGRESS >> 32, v]; p = [int(x) for x in p]
    def end(v):
        s = list(R['SETTLE'])
        for k, a in (('AS_EOP', mark + COUNT), ('AS_FENCE', mark + DONE), ('AS_WAIT', mark + DONE)): s[C[k]:C[k] + 2] = [a & 0xffffffff, a >> 32]
        s[C['AS_VALUE']] = s[C['AS_WVALUE']] = v; return s
    def upto(k, only=None, count=None):
        """the picture's own commands up to the k-th thing drawn, with a note after each; only: leave out the drawing of all others"""
        w, last = [], 0
        for i, d in enumerate(out[:k]):
            w += p[last:d['at']]; last = d['end']
            if only is None or i == only:
                if count: w += [0xc0002f00, count]
                w += p[d['at']:d['end']] + note(i + 1)
        return w
    full = [1 if not i else 0 for i in range(len(out))]; seen, mix = {out[0]['shader']}, []
    for i, d in enumerate(out[1:], 1):
        if d['shader'] not in seen: seen.add(d['shader']); mix.append(i) if d['plain'] else None
    r = [('nothing at all', [0xffff1000] * 16, None, 0), ('one word written to memory', note(0x4e65), None, 0), ('the chip reports that it finished', end(0x4f53), None, 0),
         ('all settings, nothing drawn', p[:out[0]['at']] + end(1), None, 0), ('one see-through rectangle on white', upto(2, 1, 1) + end(2), out[1], 2), ('the wallpaper alone', upto(1) + end(3), out[0], 1)]
    for n, i in enumerate(mix): r.append(('the first %d things' % (i + 1), upto(i + 1) + end(5 + n), out[i], i + 1))
    r.append(('the whole picture, %d things' % len(out), upto(len(out)) + end(99), out[-1], len(out))); return [(n, w + [0xffff1000] * (-len(w) % 8), o, k) for n, w, o, k in r]
def main(vram, path, check=False):
    V, at, p, out, clear, G = frame(vram); w, h = out[-1]['width'], out[-1]['height']; end = max([x['picture'] + x['pitch'] * x['height'] for x in out] + [at + G['AMG_TEX']])
    size = (max(end, int(np.flatnonzero(V[at:at + 0x10000000:4096])[-1]) * 4096 + at + 4096) + 0xffff) & ~0xffff; todo = steps(p, out, BASE + at + G['AMG_MARK']); orders = size
    size += sum((len(s[1]) * 4 + 255 & ~255) for s in todo) + 0xffff & ~0xffff; mem = mmap.mmap(-1, size); m = np.frombuffer(mem, 'u1'); m[at:orders] = V[at:orders]
    fw, tmr = at + G['AMG_FW'], at + G['AMG_TEX']; m[fw:tmr] = 0; m[at:at + G['AMG_MARK'] + 4096] = 0                                           # neither firmware nor the security processor's part
    c = np.frombuffer(mem, '<u4', (G['AMG_VERT'] - G['AMG_CODE']) // 4, at + G['AMG_CODE']); n = int(np.flatnonzero(c)[-1]) + 1; c[n:] = 0xbf810000       # behind the shaders "end": one that runs on stops there
    for x in out:                                                                                                                           # what is drawn starts as grey noise: an old picture cannot pass for a new one
        if x['width'] == w: m[x['picture']:x['picture'] + x['pitch'] * x['height']] = 0x55
    spec = importlib.util.spec_from_file_location('replay', HERE + '/replay.py'); rp = importlib.util.module_from_spec(spec); spec.loader.exec_module(rp)
    head = dict(base=BASE, size=size, progress=at + G['AMG_MARK'] + PROGRESS, done=at + G['AMG_MARK'] + DONE, steps=[], parts=[]); o = orders
    for n, x, d, k in todo: m[o:o + len(x) * 4] = np.array(x, '<u4').view('u1'); head['steps'].append(dict(name=n, commands=BASE + o, words=len(x), things=k, **(dict({q: d[q] for q in ('picture', 'width', 'height', 'pitch')}, fill=255 if n.startswith('one see') else -1) if d else {}))); o += len(x) * 4 + 255 & ~255
    start = m.copy(); used = start.reshape(-1, 65536).any(1); edge = np.flatnonzero(np.diff(np.concatenate([[0], used, [0]]))).reshape(-1, 2) * 65536; head['parts'] = [(int(s), int(e - s)) for s, e in edge]; want = []
    for s in head['steps']:
        m[:] = start; now = lambda: rp.colours(m[s['picture']:s['picture'] + s['pitch'] * s['height']].tobytes(), s['width'], s['height'], s['pitch'])
        if 'picture' in s:
            if s['fill'] >= 0: m[s['picture']:s['picture'] + s['pitch'] * s['height']] = s['fill']
            old = now()
        assert play(m.ctypes.data, dict(head, **s), clear) == 0, s['name']; s['after'] = [int(np.frombuffer(mem, '<u4', 1, head[k])[0]) for k in ('progress', 'done')]
        if 'picture' in s: want.append(now()); s['moved'] = round(rp.compare(old, want[-1])[0], 4); assert s['moved'] > 0.01, s       # so that nothing drawn is not taken for the same
    j = json.dumps(head).encode(); open(path, 'wb').write(b'NEOSFRM2' + struct.pack('<I', len(j)) + j + zlib.compress(b''.join(start[s:s + n].tobytes() for s, n in head['parts']) + b''.join(want), 9)); print(path, os.path.getsize(path) >> 10, 'KiB,', len(todo), 'steps')
    return pretend(rp, path, clear) or pretend(rp, path, clear, 5) or pretend(rp, path, clear, 0, 1) if check else 0
def pretend(rp, path, clear, hang=0, lazy=0):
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
            if st['n'] == hang or lazy and st['n'] > 4: return struct.pack('<3Q', 9, 0, 0)
            m = np.frombuffer(mmap.mmap(f.fileno(), st['size']), 'u1'); assert play(m.ctypes.data, dict(base=st['va'][0], size=st['va'][1], commands=va, words=n // 4), clear) == 0; return struct.pack('<3Q', 9, 0, 0)
        if op == rp.WAIT_CS:
            assert u('<Q', arg[:8])[0] == 9
            if st['n'] == hang: st['w'] = st.get('w', 0) + 1; raise_ = st['w'] > 2; assert st['w'] < 4
            else: return bytes(32)
            if raise_: raise OSError(62, 'Timer expired')
            return struct.pack('<Q24x', 1)
        raise AssertionError('%x' % op)
    rp.fcntl = type('F', (), {'ioctl': staticmethod(ioctl)}); rp.__file__ = os.path.join(tempfile.mkdtemp(), 'x'); name = tempfile.mkstemp()[1]; real = os.open
    rp.os.open = lambda *a: os.dup(f.fileno()) if a[0] == name else real(*a)
    try: rp.main([path], ask=lambda s: 'y', cards=[name])
    finally: os.open = real
    text = open(os.path.dirname(rp.__file__) + '/neos-report.txt').read()
    if lazy: ok = text.count('NOT THE SAME') == text.count('mean difference') > 9 and 'pictures not the same' in text
    elif hang: ok = 'step %d of' % hang in text and 'DID NOT FINISH: ETIME' in text and 'step %d of' % (hang + 1) not in text and 'THE CHIP STOPPED' in text
    else: ok = 'THE SAME PICTURE' in text
    print('PASS' if ok else 'FAIL', 'replay.py on a pretended Linux ' + ('that restarts the chip at step %d says so and stops' % hang if hang else 'whose chip draws nothing says so at every step' if lazy else 'draws every step as recorded')); return not ok
if __name__ == '__main__': sys.exit(main(sys.argv[1], sys.argv[2], sys.argv[3:] == ['check']))
