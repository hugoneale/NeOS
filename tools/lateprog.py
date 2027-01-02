#!/usr/bin/env python3
"""A program whose largest statics are not there at its start: it asks the kernel for them when it needs them (system call 4096, kernel/proc.p
sys_room; mc_room in prog/terminal.p).
  usage: lateprog.py program.p program.bin P-LANGUAGE NAME ...
The statics that are named go behind all others, and the heading of the file names only the data in front of them: the kernel gives a program
that much. tools/bigprog.py does the same for the Browser. P-Type's compiler puts the texts of a program (`static NAME hex ...`) behind all
statics, and they are copied there at the start, so the compiler is built from its own source (selfhost/pc.p) with one function changed
(tx_place): the texts come before the statics that are named here."""
import os, re, struct, subprocess, sys
src, out, pl, names = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
def run(cmd, data):
    r = subprocess.run([cmd], input=data.encode(), capture_output=True)
    if r.returncode: sys.exit('lateprog: %s: %s %s' % (cmd, r.stderr.decode(), r.stdout[:300].decode('latin1')))
    return r.stdout
t, late = open(src).read(), []
for n in names:
    m = re.search(r'^static %s \d+\n' % n, t, re.M)
    if not m: sys.exit('lateprog: no static %s' % n)
    late.append(m[0]); t = t[:m.start()] + t[m.end():]
t += ''.join(late); open(src, 'w').write(t)
room = sum((int(l.split()[2]) + 15) & -16 for l in late)
s = open(os.path.join(pl, 'selfhost', 'pc.p')).read()
i = s.index('fn tx_place\n'); j = s.index('endfn\n', i); f = s[i:j]
for a, b in (('  ad = vget(VDATA)\n', '  ad = vget(VDATA) - %d\n' % room),
             ('  vset(VDATA, (ad + 15) & -16)\n', '''  ad = (ad + 15) & -16
  z = vget(VNSTA)
  j = z - %d
  while j < z
    s.u64[j * 4 + 2] = s.u64[j * 4 + 2] + ad - vget(VTXA)
    j += 1
  end
  vset(VDATA, ad + %d)
''' % (len(late), room))):
    if f.count(a) != 1: sys.exit('lateprog: tx_place in selfhost/pc.p has changed: %r is not there once' % a)
    f = f.replace(a, b)
pc = os.path.join(os.path.dirname(os.path.abspath(out)), 'pclate')
open(pc, 'wb').write(run(os.path.join(pl, 'bootstrap', 'pc-x86_64'), s[:i] + f + s[j:])); os.chmod(pc, 0o755)
# and where each part of it comes from, next to the program (tools/pcmap.sh, for the line of a crash)
if subprocess.run(['sh', 'tools/pcmap.sh', pc, src, out, out[:-4] + '.map']).returncode > 1: sys.exit('lateprog: ' + src)
b = bytearray(open(out, 'rb').read()); data = struct.unpack_from('<I', b, 12)[0]; base = struct.unpack_from('<Q', b, 24)[0]; early = data - room
# the first of the rooms begins where the data of the heading ends, and nothing in the program stands between that and the second
at = sorted({struct.unpack_from('<Q', b, k + 2)[0] - base for k in range(len(b) - 10) if b[k] & 0xfe == 0x48 and b[k + 1] & 0xf8 == 0xb8})
first, p = (int(late[0].split()[2]) + 15) & -16, [a for a in at if early <= a < data]
if not p or p[0] != early or any(early < a < early + first for a in p): sys.exit('lateprog: the compiler lays the statics out in another way than this script counts')
struct.pack_into('<I', b, 12, early); open(out, 'wb').write(b)
print('lateprog: %s: %d bytes of data at the start, %d with all rooms' % (os.path.basename(out), early, data), file=sys.stderr)
