#!/usr/bin/env python3
"""build/pkgvec.p: packages for the kernel's self tests (kernel/ktest7.p), made from build/user/deny.bin, the program that asks for what it
must not get. pkgvec_load id w copies one into a buffer and returns its size.
  0 good: signed by this build's package key, no rights      1 the same bytes, signed with somebody else's key
  2 signed by this build's key, but with a right nobody knows  3 good, a program that only runs, with two rights: those it has, and no others"""
import os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(root, 'tools'))
import mkpkg
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
udir = sys.argv[1] if len(sys.argv) > 1 else 'user'      # user-a64: the programs as built for AArch64
deny = open(os.path.join(root, 'build', udir, 'deny.bin'), 'rb').read()
loop = open(os.path.join(root, 'build', udir, 'loop.bin'), 'rb').read()
pk = [mkpkg.package(1, 'deny', deny), mkpkg.package(1, 'deny', deny, key=Ed25519PrivateKey.generate()),
      mkpkg.package(1, 'deny', deny, rights=1 << 20), mkpkg.package(1, 'loop', loop, rights=3)]
o = ['fn pkgvec_load id:i64 w:buf -> i64 !hw']
for i, d in enumerate(pk):
    n = len(d); d += b'\0' * (-n % 8)
    o.append('  if eq id %d' % i)
    for j in range(0, len(d), 8): o.append('    st64 w %d 0x%x' % (j // 8, int.from_bytes(d[j:j+8], 'little')))
    o += ['    ret %d' % n, '  end']
print('\n'.join(o + ['  ret 0', 'endfn']))
