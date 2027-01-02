#!/usr/bin/env python3
"""A program whose large buffers have no memory until it asks for it (the `later` line of pkg/*/app.txt, prog/later.p).
  usage: laterprog.py program.p program.bin COMPILER NAME...
The statics with these names go behind all others, and the heading of the file names only the data in front of them: the kernel gives a
program that much at its start. The rest is asked for with system call 4096 (kernel/proc.p, sys_room). tools/bigprog.py does the same for
the Browser."""
import re, struct, subprocess, sys
src, out, pc, names = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
t = open(src).read(); late = []
for n in names:
    m = re.search(r'^static %s (\d+)[^\n]*\n' % n, t, re.M)
    if not m: sys.exit('laterprog: %s has no static %s' % (src, n))
    late.append(m[0]); t = t.replace(m[0], '', 1)
size = lambda l: (int(l.split()[2], 0) + 15) & -16
early = sum(size(l) for l in re.findall(r'^static .*\n', t, re.M))
# the two meet at the start of a page, so that asking for the first buffer does not find it half there
pad = -(16 + early) % 4096
if pad: late.insert(0, 'static LATEPAD %d\n' % pad)
open(src, 'w').write(t + ''.join(late))
# and where each part of it comes from, next to the program (tools/pcmap.sh, for the line of a crash)
if subprocess.run(['sh', 'tools/pcmap.sh', pc, src, out, out[:-4] + '.map']).returncode > 1: sys.exit('laterprog: ' + src)
b = bytearray(open(out, 'rb').read()); data = struct.unpack_from('<I', b, 12)[0]
assert data == 16 + early + sum(map(size, late)), 'the compiler lays the statics out in another way than this script counts'
struct.pack_into('<I', b, 12, 16 + early)
open(out, 'wb').write(b)
print('laterprog: %s: %.1f MiB of data at the start, %.1f when they are needed' % (out.split('/')[-1], (16 + early) / 2**20, (data - 16 - early) / 2**20), file=sys.stderr)
