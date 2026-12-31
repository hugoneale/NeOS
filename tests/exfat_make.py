#!/usr/bin/env python3
"""Put files into an empty exFAT volume that mkfs.exfat made, for tests/test_stick.py and tests/test_os_stick.py (there is no
tool that does this without mounting the volume, and a test cannot mount). Written from Microsoft's exFAT specification, and
independent of NeOS's reader: what it makes is checked by fsck.exfat and read back by The Sleuth Kit in the test before NeOS
sees it.
  fill(image, tree, base=0)   tree: {'folder/name': bytes | None (an empty folder) | (bytes, valid) (only `valid` bytes written)}
Files take turns between clusters in one piece (no chain in the table) and clusters scattered with a chain."""
import struct

def csum16(data, skip=()):
    s = 0
    for i, b in enumerate(data):
        if i in skip: continue
        s = (((s & 1) << 15) | (s >> 1)) + b & 0xffff
    return s

class Vol:
    def __init__(self, f, base):
        self.f, self.base = f, base
        f.seek(base); b = f.read(512)
        assert b[3:11] == b'EXFAT   ', 'not an exFAT volume'
        self.fat_off, self.fat_len, self.heap, self.nclus, self.root = struct.unpack_from('<IIIII', b, 80)
        self.bsh, self.csh = b[108], b[109]
        self.bps = 1 << self.bsh; self.cl = self.bps << self.csh
        self.n = 0
        # the allocation bitmap is named by a 0x81 entry of the root folder
        r = self.rd(self.root)
        for o in range(0, len(r), 32):
            if r[o] == 0x81:
                self.bm_clus, self.bm_len = struct.unpack_from('<IQ', r, o + 20)
        self.bm = bytearray(self.read_chain(self.bm_clus, self.bm_len, True))
        self.root_end = next(o for o in range(0, len(r), 32) if r[o] == 0)
        self.root_data = bytearray(r)
        self.root_chain = [self.root]
    def off(self, c): return self.base + (self.heap << self.bsh) + (c - 2) * self.cl
    def rd(self, c): self.f.seek(self.off(c)); return self.f.read(self.cl)
    def wr(self, c, d): self.f.seek(self.off(c)); self.f.write(d.ljust(self.cl, b'\0'))
    def read_chain(self, c, n, contiguous):
        out = b''
        while len(out) < n: out += self.rd(c); c += 1
        return out[:n]
    def used(self, c): return self.bm[(c - 2) >> 3] >> ((c - 2) & 7) & 1
    def alloc(self, n, scatter):
        """n free clusters: next to each other, or every second free one"""
        got, c, skip = [], 2, False
        if not scatter:
            while True:
                if all(not self.used(x) for x in range(c, c + n)): got = list(range(c, c + n)); break
                c += 1
                assert c + n <= self.nclus + 2, 'no room'
        else:
            while len(got) < n:
                assert c < self.nclus + 2, 'no room'
                if not self.used(c):
                    if not skip: got.append(c)
                    skip = not skip
                c += 1
        for x in got: self.bm[(x - 2) >> 3] |= 1 << ((x - 2) & 7)
        return got
    def set_fat(self, c, v):
        self.f.seek(self.base + (self.fat_off << self.bsh) + c * 4); self.f.write(struct.pack('<I', v))
    def chain(self, cl):
        for a, b in zip(cl, cl[1:] + [0xffffffff]): self.set_fat(a, b)
    def store(self, data, scatter):
        n = (len(data) + self.cl - 1) // self.cl
        if n == 0: return 0, []
        cl = self.alloc(n, scatter)
        for i, c in enumerate(cl): self.wr(c, data[i * self.cl:(i + 1) * self.cl])
        if scatter or n == 1: self.chain(cl)
        return cl[0], cl
    def entry(self, name, first, size, valid, is_dir, nochain):
        u = name.encode('utf-16-le'); nl = len(u) // 2
        assert 1 <= nl <= 255
        nsec = 1 + (nl + 14) // 15
        ts = (2026 - 1980) << 25 | 12 << 21 | 30 << 16 | 12 << 11
        e0 = bytearray(32); e0[0] = 0x85; e0[1] = nsec
        struct.pack_into('<H', e0, 4, 0x10 if is_dir else 0x20)
        struct.pack_into('<III', e0, 8, ts, ts, ts)
        e1 = bytearray(32); e1[0] = 0xc0; e1[1] = 1 | (2 if nochain else 0); e1[3] = nl
        struct.pack_into('<H', e1, 4, csum16(name.upper().encode('utf-16-le')))
        struct.pack_into('<Q', e1, 8, valid); struct.pack_into('<I', e1, 20, first); struct.pack_into('<Q', e1, 24, size)
        s = e0 + e1
        for i in range(0, nl, 15):
            s += b'\xc1\0' + u[i * 2:i * 2 + 30].ljust(30, b'\0')
        struct.pack_into('<H', s, 2, csum16(s, (2, 3)))
        return bytes(s)
    def add_tree(self, tree):
        """a folder's entries as bytes, its children stored first"""
        out = b''
        for name, v in tree.items():
            self.n += 1
            if isinstance(v, dict):
                body = self.add_tree(v)
                body = body.ljust(max(1, (len(body) + self.cl - 1) // self.cl) * self.cl, b'\0')
                # a folder of several clusters: scattered with a chain in the table, or in one piece without one
                scatter = len(body) > self.cl and self.n % 2 == 0
                first, cl = self.store(body, scatter)
                out += self.entry(name, first, len(body), len(body), True, len(cl) > 1 and not scatter)
            else:
                data, valid = v if isinstance(v, tuple) else (v, len(v))
                scatter = self.n % 2 == 0 and len(data) > self.cl
                first, cl = self.store(data, scatter)
                out += self.entry(name, first, len(data), valid, False, bool(cl) and not scatter and len(cl) > 1)
        return out
    def finish(self, entries):
        d = self.root_data[:self.root_end] + entries
        n = max(1, (len(d) + self.cl - 1) // self.cl)
        d = bytes(d).ljust(n * self.cl, b'\0')
        cl = [self.root] + (self.alloc(n - 1, False) if n > 1 else [])
        for i, c in enumerate(cl): self.wr(c, d[i * self.cl:(i + 1) * self.cl])
        self.chain(cl)
        # the bitmap goes back where it was
        self.f.seek(self.off(self.bm_clus)); self.f.write(self.bm)

def nest(tree):
    out = {}
    for path, v in tree.items():
        d = out; parts = path.split('/')
        for p in parts[:-1]: d = d.setdefault(p, {})
        if v is None: d.setdefault(parts[-1], {})
        else: d[parts[-1]] = v
    return out

def fill(image, tree, base=0):
    with open(image, 'r+b') as f:
        v = Vol(f, base)
        v.finish(v.add_tree(nest(tree)))
