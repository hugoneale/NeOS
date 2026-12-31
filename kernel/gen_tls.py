#!/usr/bin/env python3
"""Writes build/tlsgen.p: the SHA-256 and SHA-512 round constants as init functions (pc has no data tables)."""
import hashlib
def primes(n):
    r, k = [], 2
    while len(r) < n:
        if all(k % p for p in r): r.append(k)
        k += 1
    return r
def frac_root(p, root, bits):
    # floor(frac(p ** (1/root)) * 2**bits) with exact integer arithmetic
    n = p << (bits * root)
    lo, hi = 0, 1 << (bits + 8)
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if mid ** root <= n: lo = mid
        else: hi = mid - 1
    return lo & ((1 << bits) - 1)
P = primes(80)
k256 = [frac_root(p, 3, 32) for p in P[:64]]
k512 = [frac_root(p, 3, 64) for p in P[:80]]
h512 = [frac_root(p, 2, 64) for p in P[:8]]
h384 = [frac_root(p, 2, 64) for p in P[8:16]]
o = ["static SHK256 256", "static SHK512 640", "static SHK_OK 8", ""]
o.append("fn sha_kinit !hw")
o.append("  f = static SHK_OK")
o.append("  v = ld64 f 0")
o.append("  if ne v 0\n    ret\n  end")
o.append("  t = static SHK256")
for i, k in enumerate(k256): o.append("  st32 t %d 0x%x" % (i, k))
o.append("  u = static SHK512")
for i, k in enumerate(k512): o.append("  st64 u %d 0x%x" % (i, k))
o.append("  st64 f 0 1")
o.append("endfn\n")
o.append("fn sha512_h0 w:buf !hw")
for i, k in enumerate(h512): o.append("  st64 w %d 0x%x" % (i, k))
o.append("endfn")
o.append("fn sha384_h0 w:buf !hw")
for i, k in enumerate(h384): o.append("  st64 w %d 0x%x" % (i, k))
o.append("endfn")
# Ed25519 constants as 16 limbs of 16 bits
P25519 = 2**255 - 19
def limbs(v): return [(v >> (16 * i)) & 0xffff for i in range(16)]
D = (-121665 * pow(121666, P25519 - 2, P25519)) % P25519
I = pow(2, (P25519 - 1) // 4, P25519)
By = 4 * pow(5, P25519 - 2, P25519) % P25519
def recover_x(y):
    x2 = (y * y - 1) * pow(D * y * y + 1, P25519 - 2, P25519) % P25519
    x = pow(x2, (P25519 + 3) // 8, P25519)
    if (x * x - x2) % P25519: x = x * I % P25519
    if x & 1: x = P25519 - x
    return x
Bx = recover_x(By)
consts = [(64, D), (65, 2 * D % P25519), (66, Bx), (67, By), (68, I)]
o.append("fn ed_consts !hw")
for slot, v in consts:
    o.append("  a = call fslot %d" % slot)
    o.append("  w = phys a 128")
    for i, l in enumerate(limbs(v)): o.append("  st64 w %d 0x%x" % (i, l))
o.append("endfn")
L = 2**252 + 27742317777372353535851937790883648493
o.append("fn ed_L_get i:i64 -> i64")
o.append("  r = 0")
for i, b in enumerate(L.to_bytes(32, 'little')):
    if b: o.append("  if eq i %d\n    r = %d\n  end" % (i, b))
o.append("  ret r\nendfn")
LABELS = {1: "derived", 2: "c hs traffic", 3: "s hs traffic", 4: "c ap traffic", 5: "s ap traffic",
          6: "key", 7: "iv", 8: "finished", 9: "res master"}
OUTLEN = {6: 32, 7: 12}
o.append("; writes the HkdfLabel for label id at dst: returns its length is not needed; layout below")
o.append("fn tls_label_len id:i64 -> i64")
for k, v in LABELS.items():
    o.append("  if eq id %d\n    ret %d\n  end" % (k, len(v)))
o.append("  ret 0\nendfn")
o.append("fn tls_label_out id:i64 -> i64")
for k in LABELS:
    o.append("  if eq id %d\n    ret %d\n  end" % (k, OUTLEN.get(k, 32)))
o.append("  ret 32\nendfn")
o.append("fn tls_label_put id:i64 dst:i64 !hw")
o.append("  w = phys dst 32")
for k, v in LABELS.items():
    o.append("  if eq id %d" % k)
    for i, ch in enumerate(v): o.append("    st8 w %d %d" % (i, ord(ch)))
    o.append("  end")
o.append("endfn")

# TLS 1.2 (RFC 5246, RFC 7627): the labels of its PRF. Writes label id at dst and returns its length
LABELS12 = {1: "extended master secret", 2: "master secret", 3: "key expansion", 4: "client finished", 5: "server finished"}
o.append("fn tls12_label id:i64 dst:i64 -> i64 !hw")
o.append("  w = phys dst 32")
for k, v in LABELS12.items():
    o.append("  if eq id %d" % k)
    for i, ch in enumerate(v): o.append("    st8 w %d %d" % (i, ord(ch)))
    o.append("    ret %d" % len(v))
    o.append("  end")
o.append("  ret 0\nendfn")

# AES S-box, inverse S-box and round constants
def _gmul(a, b):
    r = 0
    while b:
        if b & 1: r ^= a
        a <<= 1
        if a & 0x100: a ^= 0x11b
        b >>= 1
    return r
def _inv(a):
    if a == 0: return 0
    for b in range(1, 256):
        if _gmul(a, b) == 1: return b
SB = []
for a in range(256):
    x = _inv(a); y = x
    for _ in range(4):
        x = ((x << 1) | (x >> 7)) & 255
        y ^= x
    SB.append(y ^ 0x63)
ISB = [0] * 256
for i, v in enumerate(SB): ISB[v] = i
o.append("static AESS 512")
o.append("static AESI 8")
o.append("fn aes_init !hw")
o.append("  f = static AESI")
o.append("  v = ld64 f 0")
o.append("  if ne v 0\n    ret\n  end")
o.append("  t = static AESS")
for i in range(256):
    o.append("  st8 t %d %d" % (i, SB[i]))
    o.append("  st8 t %d %d" % (256 + i, ISB[i]))
o.append("  st64 f 0 1")
o.append("endfn")

lab = b"TLS 1.3, server CertificateVerify"
o.append("; the CertificateVerify label (33 bytes) and a zero byte at va + 64")
o.append("fn tls_cv_label va:i64 !hw")
o.append("  w = phys va 100")
for i, ch in enumerate(lab): o.append("  st8 w %d %d" % (64 + i, ch))
o.append("  st8 w %d 0" % (64 + len(lab)))
o.append("endfn")
# ---- public websites: the two NIST curves and the object identifiers of certificates
CURVES = [
 (8, 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff,
     0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551,
     0x5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b,
     0x6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296,
     0x4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5),
 (12, 2**384 - 2**128 - 2**96 + 2**32 - 1,
     0xffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973,
     0xb3312fa7e23ee7e4988e056be3f82d19181d9c6efe8141120314088f5013875ac656398d8a2ed19d2a85c8edd3ec2aef,
     0xaa87ca22be8b05378eb1c71ef320ad746e1d3b628ba79b9859f741e082542a385502f25dbf55296c3a545e3872760ab7,
     0x3617de4a96262c6f5d9e98bf9292dc29f8f41dbd289a147ce9da3113b5f0b8c00a60b1ce1d7e819d7a431d7c90ea0e5f)]
o.append("; curve cv (0 P-256, 1 P-384) into w: words 0 p, 16 n, 32 b, 48 Gx, 64 Gy (limbs of 32 bits), 80 the number of limbs")
o.append("fn ec_consts cv:i64 w:buf")
for cv, (L, *vals) in enumerate(CURVES):
    o.append("  if eq cv %d" % cv)
    for k, v in enumerate(vals):
        assert k != 3 or (vals[4] ** 2 - vals[3] ** 3 + 3 * vals[3] - vals[2]) % vals[0] == 0
        for i in range(16):
            o.append("    st64 w %d 0x%x" % (16 * k + i, (v >> (32 * i)) & 0xffffffff))
    o.append("    st64 w 80 %d" % L)
    o.append("  end")
o.append("endfn")
OIDS = [(1, "2a864886f70d010101"), (2, "2a864886f70d01010b"), (3, "2a864886f70d01010c"), (4, "2a864886f70d01010d"),
        (5, "2a8648ce3d0201"), (6, "2a8648ce3d030107"), (7, "2b81040022"), (8, "2a8648ce3d040302"), (9, "2a8648ce3d040303"),
        (10, "2a8648ce3d040304"), (11, "2b6570"), (12, "551d11"), (13, "551d13"), (14, "551d0f"), (15, "551d25"),
        (16, "2b06010505070301"), (17, "551d2500")]
o.append("; which object identifier the two words are (its bytes, lowest first): 1 rsaEncryption, 2 3 4 RSA with SHA-256 384 512,")
o.append(";   5 an elliptic curve key, 6 P-256, 7 P-384, 8 9 10 ECDSA with SHA-256 384 512, 11 Ed25519, 12 subjectAltName,")
o.append(";   13 basicConstraints, 14 keyUsage, 15 extKeyUsage, 16 serverAuth, 17 any use; 0 none of them")
o.append("fn oid_code n:i64 lo:i64 hi:i64 -> i64")
for code, hx in OIDS:
    b = bytes.fromhex(hx)
    o.append("  if eq n %d\n    if eq lo 0x%x\n      if eq hi 0x%x\n        ret %d\n      end\n    end\n  end"
             % (len(b), int.from_bytes(b[:8], 'little'), int.from_bytes(b[8:], 'little'), code))
o.append("  ret 0\nendfn")
print("\n".join(o))
