#!/usr/bin/env python3
"""The programs NeOS brings along come out of their packing byte for byte (shell/unlz.p, prog/gen.py), and damaged packing is told or
gives wrong bytes, but never leaves the two buffers (P-Type would stop the program). A Linux program; needs build/prog (tools/build-os.sh)."""
import os, random, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'prog'); sys.argv = ['gen.py', 'tab']
import contextlib, io
with contextlib.redirect_stdout(io.StringIO()): import gen
PL = os.environ.get('PTYPE', '../P-Language')
rnd = random.Random(7)
all_ = b''.join(open('build/prog/%s.bin' % p[0], 'rb').read() for p in gen.progs)
# room for all programs, as the system takes it (prog/gen.py); noise does not get smaller, so the packing has as much
main = '''
static UPZ ROOM
static UPK ROOM
fn uw_pack_byte i:i64 -> i64
  z = static UPZ
  c = ld8 z i
  ret c
endfn
fn rd b:buf o:i64 n:i64 -> i64 !os
  k = 0
  while ult k n
    j = add o k
    m = sub n k
    s = slice b j m
    r = syscall 0 0 s m
    if le r 0
      ret k
    end
    k = add k r
  end
  ret k
endfn
fn main -> i64 !os
  z = static UPZ
  h = static LZH
  r = call rd h 0 16
  n = ld64 h 0
  want = ld64 h 1
  r = call rd z 0 n
  ok = call unlz n want
  o = static UPK
  if ne ok 0
    call lz_calls o want
  end
  k = 0
  while ult k want
    m = sub want k
    s = slice o k m
    r = syscall 1 1 s m
    k = add k r
  end
  r = sub 1 ok
  ret r
endfn
'''.replace('ROOM', str((len(all_) + 65536) & -4096))
low = subprocess.run([sys.executable, PL + '/bin/p', 'op', 'shell/unlz.p'], check=True, capture_output=True, text=True).stdout
# in the image the pack is read from where it lies in memory, which takes the right to touch the hardware; here it is a buffer
low = low.replace(' !hw\n', '\n')
os.makedirs('build', exist_ok=True)
code = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=(low + '\nstatic LZH 16\n' + main).encode(), check=True, capture_output=True).stdout
open('build/unlz-test', 'wb').write(code); os.chmod('build/unlz-test', 0o755)
def run(z, want): return subprocess.run(['build/unlz-test'], input=len(z).to_bytes(8, 'little') + want.to_bytes(8, 'little') + z, capture_output=True, timeout=60)
bad = 0
def check(ok, what):
    global bad
    print(('PASS ' if ok else 'FAIL ') + what); bad += not ok
z = gen.pack(all_); r = run(z, len(all_))
check(r.returncode == 0 and r.stdout == all_, 'all %d programs, %d bytes from %d' % (len(gen.progs), len(all_), len(z)))
small = [b'a', b'ab' * 40000, bytes(70000), rnd.randbytes(50000), bytes(rnd.choice(b'abcd') for _ in range(60000)), all_[:300000][::-1]]
small += [b''.join(rnd.choice([rnd.randbytes(rnd.randrange(1, 40)), bytes(rnd.randrange(1, 400)), all_[k:k + 200]]) for k in rnd.sample(range(len(all_) - 200), 300)) for _ in range(20)]
check(all((lambda r: r.returncode == 0 and r.stdout == d)(run(gen.pack(d), len(d))) for d in small), '%d other contents: one byte, repeats, zeros, noise, mixtures' % len(small))
hurt = 0
for _ in range(60):
    y = bytearray(z[:20000]); y[rnd.randrange(1, 20000)] ^= 1 << rnd.randrange(8)
    r = run(bytes(y), 200000); hurt += r.returncode in (0, 1)
check(hurt == 60 and run(z[:5000], len(all_)).returncode == 1, 'damaged or cut short: it ends in order each time')
sys.exit(1 if bad else 0)
