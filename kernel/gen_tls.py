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
print("\n".join(o))
