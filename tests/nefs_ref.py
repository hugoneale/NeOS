"""The sealed drive read without NeOS: its files, for the tests that look at what a session left behind."""
import struct
import nesecure_ref as ns

class Drive:
    """NeFS as kernel/nefs.p lays it out, read from the image (as in tests/test_bigfiles.py)"""
    def __init__(s, path, pw):
        s.f = open(path, 'rb'); s.key = ns.unlock(s.rd(0, 512), pw.encode()); s.sup = struct.unpack('<12Q', s.block(0)[:96]); s.seen = {}
    def rd(s, at, n): s.f.seek(at); return s.f.read(n)
    def block(s, b):
        e, p = ns.v2_places(b); t = ns.v2_open(s.key, b, s.rd(e, 128), s.rd(p, 4096))
        assert t is not None, 'block %d does not open' % b
        return t
    def inode(s, i):
        k = i // 32
        if k not in s.seen: s.seen[k] = s.block(s.sup[4] + k)
        return struct.unpack('<16Q', s.seen[k][i % 32 * 128:][:128])
    def data(s, i):
        n = s.inode(i); size = n[1]; ptr = list(n[3:13]); cnt = (size + 4095) // 4096
        if cnt > 10: ptr += struct.unpack('<512Q', s.block(n[13]))
        if cnt > 522:
            for q in struct.unpack('<512Q', s.block(n[14])):
                if q and len(ptr) < cnt: ptr += struct.unpack('<512Q', s.block(q))
        return b''.join(s.block(b) if b else bytes(4096) for b in ptr[:cnt])[:size]
    def tree(s, i=1, at=''):
        out, d = {}, s.data(i)
        for o in range(0, len(d), 64):
            ino, t = struct.unpack('<2Q', d[o:o + 16])
            if not ino: continue
            p = at + '/' + d[o + 16:o + 16 + (t >> 8 & 255)].decode()
            if t & 255 == 2: out.update(s.tree(ino, p))
            elif p.startswith('/home/neo/'): out[p] = s.data(ino)
        return out
