#!/usr/bin/env python3
"""Writes build/tlsvec.p: Ed25519 test vectors (deterministic signatures from Python's cryptography package) so the
kernel's verifier can be checked at boot. Without the package the vectors are empty and the checks print nothing."""
import sys
out = ["static EDV 512", "", "fn ed_vec n:i64 !hw", "  v = static EDV"]
try:
    from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
    from cryptography.hazmat.primitives import serialization as ser
    rows = []
    for seed_i in range(2):
        sk = Ed25519PrivateKey.from_private_bytes(bytes((i * 9 + seed_i * 31 + 1) & 255 for i in range(32)))
        pk = sk.public_key().public_bytes(ser.Encoding.Raw, ser.PublicFormat.Raw)
        msg = bytes((i * 5 + seed_i) & 255 for i in range(100 + seed_i * 150))
        rows.append((pk, msg, sk.sign(msg)))
    for k, (pk, msg, sig) in enumerate(rows):
        out.append("  if eq n %d" % k)
        blob = pk + sig + msg
        for i in range(0, len(blob), 8):
            chunk = blob[i:i + 8].ljust(8, b'\0')
            out.append("    st64 v %d 0x%x" % (i // 8, int.from_bytes(chunk, 'little')))
        out.append("    st64 v 62 %d" % len(msg))
        out.append("  end")
except ImportError:
    pass
out.append("endfn")
print("\n".join(out))
