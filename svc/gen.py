#!/usr/bin/env python3
"""build/svc/*.bin -> build/svcgen.p: `svc_load i dst` writes the image of service i into dst and returns its length; SVI_<NAME> is its
number, SVC_<NAME>_CLASS the PCI class it may drive, SVC_<NAME>_MATCH what it is loaded for as a module. The services come with the system image, not from the drive: they are needed
before a drive is unlocked, and they are covered by whatever checks the system image."""
import os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rows = [l.split() for l in open(os.path.join(root, 'svc', 'SVCS')) if l.strip() and l[0] != '#']
o = ['const SVI_COUNT %d' % len(rows)]
for i, r in enumerate(rows):
    cls, _, match = r[1].partition('/')
    # SVC_<NAME>_MATCH: what a module of it is loaded for (kernel/mod.p): the whole class, or one kind of device in it
    o += ['const SVI_%s %d' % (r[0].upper(), i), 'const SVC_%s_CLASS %s' % (r[0].upper(), cls)]
    if int(cls) >= 0: o.append('const SVC_%s_MATCH %s' % (r[0].upper(), match or hex(int(cls) << 16)))
# An image goes in as the arguments of calls, six words each: about 1.4 bytes of kernel for a byte of image, where a store for
# every word took four. SVW says where the next word goes: the address of the image, and the count so far.
o += ['static SVW 16', 'fn svw a:i64 b:i64 c:i64 d:i64 e:i64 f:i64 !hw', '  w = static SVW', '  i = ld64 w 0', '  x = ld64 w 1',
      '  dst = phys x 262144',
      '  st64 dst i a', '  i = add i 1', '  st64 dst i b', '  i = add i 1', '  st64 dst i c', '  i = add i 1',
      '  st64 dst i d', '  i = add i 1', '  st64 dst i e', '  i = add i 1', '  st64 dst i f', '  i = add i 1', '  st64 w 0 i', 'endfn']
load = ['fn svc_load i:i64 dst:buf -> i64 !hw', '  w = static SVW', '  x = addr dst', '  st64 w 1 x']
for i, r in enumerate(rows):
    d = open(os.path.join(root, 'build', 'svc', r[0] + '.bin'), 'rb').read()
    assert len(d) <= 262144, r[0]
    n = len(d)
    d += b'\0' * (-len(d) % 48)
    assert len(d) <= 262144, r[0]
    words = [int.from_bytes(d[j:j+8], 'little') for j in range(0, len(d), 8)]
    parts = 0
    for k in range(0, len(words), 6):
        if k % 6000 == 0:
            if k: o.append('endfn')
            o.append('fn svc_img%d_%d !hw' % (i, parts)); parts += 1
        o.append('  call svw ' + ' '.join('0x%x' % v for v in words[k:k+6]))
    o.append('endfn')
    load += ['  if eq i %d' % i, '    st64 w 0 0'] + ['    call svc_img%d_%d' % (i, q) for q in range(parts)] + ['    ret %d' % n, '  end']
o += load + ['  ret 0', 'endfn']
print('\n'.join(o))
