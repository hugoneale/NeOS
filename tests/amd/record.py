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
def frame(vram):
    """our part of the memory, its last buffer of commands, and the places the commands name"""
    V = np.memmap(vram, 'u1', 'r'); G = names(); w = lambda a, n: np.frombuffer(bytes(V[a:a + n * 4]), '<u4')
    at = next(a for a in range(0x2000000, len(V) - 0x1000000, 0x400000) if w(a + G['AMG_RING'], 1)[0] == 0xc0004a00)                       # the ring starts with PREAMBLE_CNTL
    r = w(at + G['AMG_RING'], 16384); mark = w(at + G['AMG_MARK'], 1)[0]
    k = [i for i in range(len(r) - 12) if r[i] == 0xc0023f00 and r[i + 4] == 0xc0064900 and r[i + 9] == mark]; assert len(k) == 1, 'the last buffer'
    ib, words = int(r[k[0] + 1]) | int(r[k[0] + 2]) << 32, int(r[k[0] + 3]); p = w(ib - BASE, words); reg, out, i = {}, [], 0
    while i < words:
        h = int(p[i]); n = (h >> 16 & 0x3fff) + 1
        if h == 0xffff1000: i += 1; continue
        if h >> 8 & 255 == 0x69:
            for j in range(n - 1): reg[int(p[i + 1]) + j] = int(p[i + 2 + j])
        if h >> 8 & 255 == 0x2d: out.append((reg[0x318] << 8, (reg[0x31a] >> 14) + 1, (reg[0x31a] & 0x3fff) + 1, (reg[0x1e8] + 1) * 4))
        i += 1 + n
    return V, at, ib, words, out, w(at + G['AMG_CLEAR'], 904).tobytes(), G
def main(vram, path, check=False):
    V, at, ib, words, out, clear, G = frame(vram); a, w, h, pitch = out[-1]; end = max([x[0] - BASE + x[3] * x[2] for x in out] + [0]); end = max(end, at + G['AMG_TEX'])
    size = (max(end, int(np.flatnonzero(V[at:at + 0x10000000:4096])[-1]) * 4096 + at + 4096) + 0xffff) & ~0xffff
    mem = mmap.mmap(-1, size); m = np.frombuffer(mem, 'u1'); m[at:] = V[at:size]
    fw, tmr = at + G['AMG_FW'], at + G['AMG_TEX']; m[fw:tmr] = 0; m[at:at + G['AMG_MARK'] + 4096] = 0                                           # neither firmware nor the security processor's part
    for x in out:                                                                                                                           # what is drawn starts as grey noise: an old picture cannot pass for a new one
        if x[1] == w: m[x[0] - BASE:x[0] - BASE + x[3] * x[2]] = 0x55
    head = dict(base=BASE, size=size, commands=ib, words=words, picture=a - BASE, width=w, height=h, pitch=pitch, parts=[]); start = m.copy()
    used = start.reshape(-1, 65536).any(1); edge = np.flatnonzero(np.diff(np.concatenate([[0], used, [0]]))).reshape(-1, 2) * 65536
    head['parts'] = [(int(s), int(e - s)) for s, e in edge]; assert play(m.ctypes.data, head, clear) == 0
    spec = importlib.util.spec_from_file_location('replay', HERE + '/replay.py'); rp = importlib.util.module_from_spec(spec); spec.loader.exec_module(rp)
    want = rp.colours(m[a - BASE:a - BASE + pitch * h].tobytes(), w, h, pitch); j = json.dumps(head).encode()
    open(path, 'wb').write(b'NEOSFRM1' + struct.pack('<I', len(j)) + j + zlib.compress(b''.join(start[s:s + n].tobytes() for s, n in head['parts']) + want, 9)); print(path, os.path.getsize(path) >> 10, 'KiB, commands', words)
    if not check: return 0
    return pretend(rp, path, clear)
def pretend(rp, path, clear):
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
            m = np.frombuffer(mmap.mmap(f.fileno(), st['size']), 'u1'); assert play(m.ctypes.data, dict(base=st['va'][0], size=st['va'][1], commands=va, words=n // 4), clear) == 0; return struct.pack('<3Q', 9, 0, 0)
        if op == rp.WAIT_CS: assert u('<Q', arg[:8])[0] == 9; return bytes(32)
        raise AssertionError('%x' % op)
    rp.fcntl = type('F', (), {'ioctl': staticmethod(ioctl)}); rp.__file__ = os.path.join(tempfile.mkdtemp(), 'x'); name = tempfile.mkstemp()[1]; real = os.open
    rp.os.open = lambda *a: os.dup(f.fileno()) if a[0] == name else real(*a)
    try: rp.main([path], ask=lambda s: 'y', cards=[name])
    finally: os.open = real
    ok = 'THE SAME PICTURE' in open(os.path.dirname(rp.__file__) + '/neos-report.txt').read(); print('PASS' if ok else 'FAIL', 'replay.py draws the recorded picture on a pretended Linux'); return not ok
if __name__ == '__main__': sys.exit(main(sys.argv[1], sys.argv[2], sys.argv[3:] == ['check']))
