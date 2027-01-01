#!/usr/bin/env python3
"""Where an answer over HTTPS ends (kernel/https.p, ht_whole): the connection is kept for the next request only when that is known for certain.
The functions run here as a Linux program, on answers handed over in pieces of every length. The connection itself: tests/test_browser.py, part 5."""
import os, random, re, struct, subprocess, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
src = open('kernel/https.p').read()
fn = lambda n: re.search(r'^fn %s .*?^endfn\n' % n, src, re.M | re.S)[0]
prog = 'static HTAN 40\nstatic B 1048576\nstatic L 16\n' + ''.join(fn(n) for n in ('ht_low', 'ht_is', 'ht_heads', 'ht_whole')).replace(' !hw', '').replace('w = phys dst got', 'b = static B\n  w = slice b 0 got') + '''
fn get o:i64 n:i64 -> i64 !os
  b = static B
  at = 0
  while ult at n
    p = add o at
    l = sub n at
    w = slice b p l
    r = syscall 0 0 w
    if le r 0
      ret 0
    end
    at = add at r
  end
  ret 1
endfn
; each case: flags (1 HEAD), how many pieces, then each: its length, its bytes. For each case one byte: what ht_whole said last * 2 + kept, or 9 when it spoke too early
fn main -> i64 !os
  l = static L
  t = static HTAN
  b = static B
  loop
    w = slice l 0 16
    r = syscall 0 0 w
    if ne r 16
      ret 0
    end
    for i 0 5
      st64 t i 0
    end
    v = ld64 l 0
    st64 t 4 v
    n = ld64 l 1
    got = 0
    x = 0
    for i 0 n
      w = slice l 0 8
      r = syscall 0 0 w
      k = ld64 l 0
      r = call get got k
      if ne x 0
        x = 4
      end
      got = add got k
      if eq x 0
        x = call ht_whole 0 got
      end
    end
    k = ld64 t 3
    x = shl x 1
    x = or x k
    st8 l 0 x
    w = slice l 0 1
    r = syscall 1 1 w
  end
  ret 0
endfn
'''
os.makedirs('build', exist_ok=True)
r = subprocess.run([os.environ.get('PTYPE', '../P-Language') + '/bootstrap/pc-x86_64'], input=prog.encode(), capture_output=True)
if r.returncode: sys.exit('test_keep: it does not compile: ' + r.stderr.decode() + '\n'.join(prog.split('\n')[280:286]))
open('build/keep-host', 'wb').write(r.stdout); os.chmod('build/keep-host', 0o755)
rnd = random.Random(7); cases, want = [], []
def case(data, says, kept, head=0, every=False):
    for n in (range(1, len(data)) if every else (1, 2, 3, 7, 1400)):
        ps = [data[i:i + n] for i in range(0, len(data), n)]; cases.append(struct.pack('<QQ', head, len(ps)) + b''.join(struct.pack('<Q', len(p)) + p for p in ps)); want.append((says, kept, data[:90], n))
H = lambda *h, s=b'200 OK', v=b'1.1': b'HTTP/' + v + b' ' + s + b'\r\n' + b''.join(x + b'\r\n' for x in h) + b'\r\n'
CL, TE = b'Content-Length: %d', b'Transfer-Encoding: chunked'
def chunks(b, ext=b'', tail=b''):
    o, i = b'', 0
    while i < len(b): n = rnd.randint(1, 40); p = b[i:i + n]; i += n; o += (b'%x' if n % 2 else b'%X') % len(p) + ext + b'\r\n' + p + b'\r\n'
    return o + b'0\r\n' + tail + b'\r\n'
body = bytes(rnd.randrange(256) for _ in range(300))
case(H(CL % 300) + body, 1, 1, every=True); case(H(b'content-length:300', b'X: y') + body, 1, 1); case(H(CL % 0), 1, 1, every=True); case(H(b'A: b', CL % 5, b'Connection: close') + b'abcde', 1, 0)
case(H(b'A: b', CL % 5, b'Connection: keep-alive') + b'abcde', 1, 1); case(H(TE) + chunks(body), 1, 1, every=True); case(H(TE) + chunks(body, b';a=1f'), 1, 1); case(H(TE) + chunks(body, tail=b'Expires: 0\r\nDigest: 1\r\n'), 1, 1, every=True)
case(H(TE) + chunks(b''), 1, 1, every=True); case(H(b'Server: x') + body, 0, 1); case(H(CL % 301) + body, 0, 1); case(H(TE) + chunks(body)[:-1], 0, 1); case(H(TE) + chunks(body)[:-2], 0, 1)
case(H(CL % 300, v=b'1.0') + body, 1, 0); case(H(s=b'204 No Content'), 1, 1); case(H(CL % 77, s=b'304 Not Modified'), 1, 1); case(H(CL % 77), 1, 1, head=1); case(H(TE), 1, 1, head=1)
case(H(s=b'103 Early Hints') + H(CL % 3) + b'abc', 0, 0); case(H(CL % 3, CL % 5) + b'abcde', 0, 1); case(H(CL % 3, TE) + chunks(b'abc'), 0, 1); case(H(TE, CL % 3) + chunks(b'abc'), 0, 1)
case(H(TE) + b'zz\r\nabc\r\n0\r\n\r\n', 0, 1); case(H(TE) + b'fffffffff\r\nabc', 0, 1); case(H(b'Content-Length: x') + body, 0, 1)
cases.append(struct.pack('<QQQ', 0, 1, 0) ); want.append((0, 0, b'', 0))
one = H(CL % 3) + b'abcd'; cases.append(struct.pack('<QQQ', 0, 1, len(one)) + one); want.append((2, 1, one, 0))
one = H(TE) + chunks(b'abc') + b'x'; cases.append(struct.pack('<QQQ', 0, 1, len(one)) + one); want.append((2, 1, one, 0))
r = subprocess.run(['build/keep-host'], input=b''.join(cases), capture_output=True, timeout=120); bad = 0
for i, (says, kept, d, n) in enumerate(want):
    g = r.stdout[i] if i < len(r.stdout) else None
    if g is None or g >> 1 != says or (says and g & 1 != kept):
        bad += 1; print('FAIL pieces of %d: %r: %s, not (%d, %d)' % (n, d, g if g is None else (g >> 1, g & 1), says, kept)) if bad < 12 else None
# damaged ones: any answer, but no fault
junk = []
for i in range(3000):
    d = bytearray(rnd.choice(cases)[:4000]); n = struct.unpack_from('<Q', d, 8)[0]; ps, o = [], 16
    for _ in range(n):
        if o + 8 > len(d): break
        k = struct.unpack_from('<Q', d, o)[0]; ps.append(bytearray(d[o + 8:o + 8 + k])); o += 8 + k
    for p in ps:
        if p and rnd.random() < .5: p[rnd.randrange(len(p))] = rnd.choice(b'\r\n0:; fFcC\xff')
    junk.append(struct.pack('<QQ', 0, len(ps)) + b''.join(struct.pack('<Q', len(p)) + p for p in ps))
r = subprocess.run(['build/keep-host'], input=b''.join(junk), capture_output=True, timeout=120)
if r.returncode or len(r.stdout) != len(junk): bad += 1; print('FAIL damaged answers: ended with %d after %d of %d' % (r.returncode, len(r.stdout), len(junk)))
print('%d failed' % bad if bad else 'PASS %d answers in pieces, %d damaged ones\nall passed' % (len(want), len(junk))); sys.exit(1 if bad else 0)
