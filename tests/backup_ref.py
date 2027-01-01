"""An independent reader of a NeOS backup drive (docs/BACKUP.md), used by the tests to check shell/backup.p: nothing here is
shared with that code. The sealing is done by the `cryptography` library, the password's key by the Argon2 reference library."""
import hashlib, struct
from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
from cryptography.exceptions import InvalidTag
import nesecure_ref as ns

BLK, PAY, HEAD_A, HEAD_N, DATA0 = 4096, 4056, 8, 32, 72

class Damaged(Exception):
    pass

class Drive:
    def __init__(self, path):
        self.f = open(path, 'rb')
        self.key = None

    def block(self, b):
        self.f.seek(b * BLK)
        d = self.f.read(BLK)
        if len(d) != BLK: raise Damaged('block %d is past the end' % b)
        return d

    def header(self):
        """the header's fields, from the first of the two copies that is one; None when this is no backup drive"""
        for b in (0, 1):
            h = self.block(b)
            if h[:8] == b'NEOSBKUP' and struct.unpack_from('<Q', h, 8)[0] == 1:
                self.h = h
                self.blocks, self.cost = struct.unpack_from('<2Q', h, 16)
                self.salt, self.name = h[32:48], h[48:64]
                return h
        return None

    def unlock(self, pw):
        """the drive's key from the password; False when the password is wrong"""
        h = self.header()
        if h is None: raise Damaged('not a backup drive')
        kek = ns.kdf(pw, self.salt, self.cost)[0]
        try:
            self.key = ChaCha20Poly1305(kek).decrypt(h[64:76], h[80:128], h[:64])
        except InvalidTag:
            return False
        return True

    def use_key(self, key):
        if self.header() is None: raise Damaged('not a backup drive')
        self.key = key

    def unseal(self, b, kind):
        """the 4056 clear bytes of sealed block b"""
        d = self.block(b)
        sub = ns.hchacha(self.key, d[:16])
        try:
            return ChaCha20Poly1305(sub).decrypt(b'\0\0\0\0' + d[16:24], d[24:], self.name + struct.pack('<2Q', b, kind))
        except InvalidTag:
            raise Damaged('block %d does not open as kind %d' % (b, kind))

    def blob(self, extents, size, kind):
        """size clear bytes that lie in the blocks of a list of (first block, blocks)"""
        out = []
        need = (size + PAY - 1) // PAY
        for first, n in extents:
            if first < DATA0 and kind != 1: raise Damaged('an extent below the sealed part')
            if first + n > self.blocks: raise Damaged('an extent past the end')
            for b in range(first, first + n):
                if len(out) < need: out.append(self.unseal(b, kind))
        if len(out) != need: raise Damaged('extents hold %d blocks, %d needed' % (len(out), need))
        return b''.join(out)[:size]

    def head_copy(self, a):
        """(times written, [backup records]) of copy a of the list of backups, or None when it is not whole"""
        first = HEAD_A + a * HEAD_N
        try:
            c = self.unseal(first, 1)
            if c[:8] != b'NEBKHEAD': return None
            seq, n, nxt, used = struct.unpack_from('<4Q', c, 8)
            if n > 1000 or used != 128 + n * 128: return None
            c = self.blob([(first, HEAD_N)], used, 1)
        except Damaged:
            return None
        if hashlib.sha256(c[128:]).digest() != c[64:96]: return None
        recs = []
        for i in range(n):
            w = struct.unpack_from('<16Q', c, 128 + i * 128)
            recs.append(dict(id=w[0], time=w[1], files=w[2], bytes=w[3], added=w[4], list_bytes=w[5],
                             list_extents=[(w[8 + j * 2], w[9 + j * 2]) for j in range(w[6])]))
        return seq, recs

    def backups(self):
        """the records of the backups, oldest first, from the newer whole copy of the list"""
        both = [c for c in (self.head_copy(0), self.head_copy(1)) if c]
        if not both: raise Damaged('no whole list of backups')
        return max(both, key=lambda c: c[0])[1]

    def files(self, rec, contents=True):
        """{path: None for a folder, or (size, sha256 hex, bytes or None)} of one backup; every file's bytes are read and checked"""
        m = self.blob(rec['list_extents'], rec['list_bytes'], 2)
        if m[:8] != b'NEBKLIST': raise Damaged('not a list of files')
        n, xn = struct.unpack_from('<2Q', m, 8)
        if len(m) != 64 + n * 128 + xn * 16: raise Damaged('a list of files of the wrong length')
        ext = [struct.unpack_from('<2Q', m, 64 + n * 128 + j * 16) for j in range(xn)]
        out, paths = {}, []
        for e in range(n):
            w = struct.unpack_from('<8Q', m, 64 + e * 128)
            kind, nl, par = w[0] & 255, (w[0] >> 8) & 255, w[0] >> 32
            name = m[64 + e * 128 + 64:64 + e * 128 + 64 + nl].decode('latin1')
            if par == 0xffffffff: path = '/' + name
            else:
                if par >= e or paths[par] is None: raise Damaged('an entry inside something that is no folder before it')
                path = paths[par] + '/' + name
            paths.append(path if kind == 2 else None)
            if kind == 0: continue
            if kind == 2: out[path] = None; continue
            size, x0, xc = w[1], w[3] & 0xffffffff, w[3] >> 32
            sha = m[64 + e * 128 + 32:64 + e * 128 + 64].hex()
            data = None
            if contents:
                data = self.blob(ext[x0:x0 + xc], size, 3)
                if hashlib.sha256(data).hexdigest() != sha: raise Damaged('the bytes of %s do not add up to its sum' % path)
            out[path] = (size, sha, data)
        return out

    def used_blocks(self):
        """every block a backup on the drive stands on, with how many backups use it"""
        use = {}
        for rec in self.backups():
            mine = set()
            for first, n in rec['list_extents']: mine.update(range(first, first + n))
            m = self.blob(rec['list_extents'], rec['list_bytes'], 2)
            n, xn = struct.unpack_from('<2Q', m, 8)
            for j in range(xn):
                first, cnt = struct.unpack_from('<2Q', m, 64 + n * 128 + j * 16)
                mine.update(range(first, first + cnt))
            for b in mine: use[b] = use.get(b, 0) + 1
        return use
