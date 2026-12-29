#!/usr/bin/env python3
"""build/svc/*.bin -> build/svcgen.p: `svc_load i dst` writes the image of service i into dst and returns its length; SVI_<NAME> is its
number, SVC_<NAME>_CLASS the PCI class it may drive. The services come with the system image, not from the drive: they are needed
before a drive is unlocked, and they are covered by whatever checks the system image."""
import os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rows = [l.split() for l in open(os.path.join(root, 'svc', 'SVCS')) if l.strip() and l[0] != '#']
o = ['const SVI_COUNT %d' % len(rows)]
for i, r in enumerate(rows):
    o += ['const SVI_%s %d' % (r[0].upper(), i), 'const SVC_%s_CLASS %s' % (r[0].upper(), r[1])]
o.append('fn svc_load i:i64 dst:buf -> i64')
for i, r in enumerate(rows):
    d = open(os.path.join(root, 'build', 'svc', r[0] + '.bin'), 'rb').read()
    assert len(d) <= 262144, r[0]
    n = len(d)
    d += b'\0' * (-len(d) % 8)
    o.append('  if eq i %d' % i)
    for j in range(0, len(d), 8):
        v = int.from_bytes(d[j:j+8], 'little')
        if v: o.append('    st64 dst %d 0x%x' % (j // 8, v))
    o += ['    ret %d' % n, '  end']
o += ['  ret 0', 'endfn']
print('\n'.join(o))
