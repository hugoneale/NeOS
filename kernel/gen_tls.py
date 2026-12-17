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
print("\n".join(o))
