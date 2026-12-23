#!/usr/bin/env python3
"""build/prog/*.bin -> build/proggen.p: `prog_name i dst` writes the name of program i, `prog_load i dst` its bytes; both return the length."""
import os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
names = [l.split()[0] for l in open(os.path.join(root, 'prog', 'PROGS')) if l.strip() and l[0] != '#']
def put(d, w='dst'):
    d += b'\0' * (-len(d) % 8)
    return ['    st64 %s %d 0x%x' % (w, j // 8, int.from_bytes(d[j:j+8], 'little')) for j in range(0, len(d), 8)]
o = ['const PROG_N %d' % len(names)]
for fn, data in (('prog_name', lambda n: n.encode()), ('prog_load', lambda n: open(os.path.join(root, 'build', 'prog', n + '.bin'), 'rb').read())):
    o.append('fn %s i:i64 dst:buf -> i64' % fn)
    for i, n in enumerate(names):
        d = data(n)
        o += ['  if eq i %d' % i] + put(d) + ['    ret %d' % len(d), '  end']
    o += ['  ret 0', 'endfn']
print('\n'.join(o))
