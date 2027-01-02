#!/usr/bin/env python3
"""A program with more code than P-Type's compiler allows one (1 MiB), and with data it only takes when it needs it.
  usage: bigprog.py program.p program.bin P-LANGUAGE
The compiler is the one of the P-Type checkout, built from its own source (selfhost/pc.p) with four numbers changed: the data of a
program begins 4 MiB above its code instead of 1 MiB, the code may fill that room, the data may be 256 MiB, and a function traps for
want of stack 4088 KiB below the start instead of 56 (system call 4096 makes the stack that long; before it only 64 KiB are there).
The statics of the JavaScript engine (JROOM to JROOMZ, apps/js*.p) go behind all others, and the heading of the file names only the
data in front of them: the kernel gives a program that much at its start. The rest is asked for with system call 4096
(kernel/proc.p sys_room) by jx_room in prog/browser.p when the first page with scripts comes. In the same way what the readers of
films and sound need (MROOM to MROOMZ, media/*.p) is asked for by mm_room in apps/webav.p when the first one is to play."""
import os, re, struct, subprocess, sys
src, out, pl = sys.argv[1:4]
pc = os.path.join(os.path.dirname(out), 'pcbig')
s = open(os.path.join(pl, 'selfhost', 'pc.p')).read()
for a, b in (('const UDATA 0x8000100000\n', 'const UDATA 0x8000400000\n'), ('  if ugt n 0xff000\n', '  if ugt n 0x3ff000\n'),
             ('  if ugt dsz 0x8000000\n', '  if ugt dsz 0x10000000\n'), ('const USTK 0xe000\n', 'const USTK 0x3fe000\n')):
    assert s.count(a) == 1, 'selfhost/pc.p has changed: %r is not there once' % a
    s = s.replace(a, b)
first = os.path.join(pl, 'bootstrap', 'pc-x86_64')
def run(cmd, data, to):
    r = subprocess.run([cmd], input=data.encode(), capture_output=True)
    if r.returncode: sys.exit('bigprog: %s: %s %s' % (cmd, r.stderr.decode(), r.stdout[:300].decode('latin1')))
    open(to, 'wb').write(r.stdout)
run(first, s, pc); os.chmod(pc, 0o755)
# the statics of the engine: those of the files between the two marks
size = lambda l: (int(l.split()[2], 0) + 15) & -16
t = open(src).read()
late = []
for a, z in (('JROOM', 'JROOMZ'), ('MROOM', 'MROOMZ')):      # the engine for scripts; the readers of films and sound (apps/webav.p)
    i, j = t.index('static %s ' % a), t.index('static %s ' % z)
    # of the readers only what is large: their few words of state are asked about before there is anything to play
    waits = lambda l: a == 'JROOM' or a in l or size(l) >= 65536
    late += [l for l in re.findall(r'^static \w+ .*\n', t[i:j], re.M) if waits(l)] + ['static %s 16\n' % z]
    t = t[:i] + re.sub(r'^static \w+ .*\n', lambda m: '' if waits(m[0]) else m[0], t[i:j], flags=re.M) + t[j:].replace('static %s 16\n' % z, '', 1)
early = sum(size(l) for l in re.findall(r'^static .*\n', t, re.M))
open(src, 'w').write(t + ''.join(late))
if subprocess.run(['sh', 'tools/pcmap.sh', os.path.abspath(pc), src, out, out[:-4] + '.map']).returncode > 1: sys.exit('bigprog: ' + src)
b = bytearray(open(out, 'rb').read())
code, data = struct.unpack_from('<II', b, 8)
# 16 bytes of the compiler's own come first
assert data == 16 + early + sum(map(size, late)), 'the compiler lays the statics out in another way than this script counts'
struct.pack_into('<I', b, 12, 16 + early)
open(out, 'wb').write(b)
print('bigprog: %s: %d bytes, %d bytes of data at the start and %d with scripts' % (os.path.basename(out), len(b), 16 + early, data), file=sys.stderr)
