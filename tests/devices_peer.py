"""The other side of boot/link.p written independently in Python: pairing and talking over TCP. Used by test_devices.py to check what
goes over the wire against a second implementation, and to cheat."""
import hashlib, hmac, os, socket, struct, time
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat, PrivateFormat, NoEncryption

def raw(pub): return pub.public_bytes(Encoding.Raw, PublicFormat.Raw)
def dh(k, p): return k.exchange(X25519PublicKey.from_public_bytes(p))
def mac(k, m): return hmac.new(k, m, hashlib.sha256).digest()
def pad(b, n): return b + bytes(n - len(b))

class Peer:
    def __init__(self, port, name=b'python'):
        self.port, self.name, self.key = port, pad(name, 32), X25519PrivateKey.generate()
        self.pub = raw(self.key.public_key()); self.kp = self.other = None

    def conn(self):
        s = socket.create_connection(('127.0.0.1', self.port), timeout=10); s.settimeout(12); return s

    @staticmethod
    def rx(s, n):
        b = b''
        while len(b) < n:
            c = s.recv(n - len(b))
            if not c: raise EOFError
            b += c
        return b

    def ask(self, cheat=None):
        """the three messages; returns (socket, digits). cheat 'commit': the third message is not the one committed to"""
        s = self.conn(); e = X25519PrivateKey.generate(); ep = raw(e.public_key())
        p3 = self.pub + ep + os.urandom(16) + self.name
        p1 = hashlib.sha256(p3).digest(); s.sendall(b'P' + p1); p2 = self.rx(s, 112)
        if cheat == 'commit': p3 = p3[:64] + os.urandom(16) + p3[80:]
        s.sendall(p3)
        t = hashlib.sha256(p1 + pad(p2, 128) + pad(p3, 128)).digest()
        digits = int.from_bytes(hashlib.sha256(t + b'  digits').digest()[:8], 'little') % 1000000
        self.k = mac(t, dh(e, p2[32:64]) + dh(e, p2[:32]) + dh(self.key, p2[32:64])); self.p2 = p2
        return s, digits

    def yes(self, s, good=True):
        s.sendall(b'Y' + (mac(self.k, struct.pack('<Q', 0)) if good else os.urandom(32)))

    def their_yes(self, s):
        if self.rx(s, 1) != b'Y': return False
        if self.rx(s, 32) != mac(self.k, struct.pack('<Q', 1)): return False
        self.other = self.p2[:32]
        self.kp = mac(pad(b'neos-device-link', 32), dh(self.key, self.other))
        return True

    def talk(self, msgs=(), kp=None, spoil=False, stay=None):
        """connect as the paired device; returns the list of (kind, bytes) the other side sent"""
        kp = kp or self.kp; s = self.conn(); e = X25519PrivateKey.generate()
        n = os.urandom(16); t = n + mac(kp, pad(b's1', 8) + n)[:16] + raw(e.public_key())
        s.sendall(b'S' + t); er = self.rx(s, 32)
        h = hashlib.sha256(t + er).digest()
        k = mac(kp, h + dh(e, er) + dh(e, self.other) + dh(self.key, er))
        ks, kr = mac(k, struct.pack('<Q', 1)), mac(k, struct.pack('<Q', 2))
        for i, (kind, body) in enumerate([*msgs, (9, b'')]):
            c = ChaCha20Poly1305(ks).encrypt(struct.pack('<QI', i, 0), struct.pack('<Q', kind) + body, None)
            if spoil: c = c[:-1] + bytes([c[-1] ^ 1])
            s.sendall(struct.pack('<H', len(c) - 16) + c)
        out = []; i = 0
        while True:
            c = self.rx(s, struct.unpack('<H', self.rx(s, 2))[0] + 16)
            m = ChaCha20Poly1305(kr).decrypt(struct.pack('<QI', i, 0), c, None); i += 1
            kind = struct.unpack('<Q', m[:8])[0]
            if kind == 9: s.close(); return out
            out.append((kind, m[8:]))
