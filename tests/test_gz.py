#!/usr/bin/env python3
"""What a site packed for the way (apps/gz.p): unpacked here as a Linux program and held against Python's zlib; damaged ones are refused or end
as something else, never in a fault."""
import gzip, io, os, random, struct, subprocess, sys, zlib
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); os.makedirs('build', exist_ok=True)
PL = os.environ.get('PTYPE', '../P-Language')
low = lambda f: subprocess.run([sys.executable, PL + '/bin/p', 'op', f], check=True, capture_output=True).stdout
open('build/gz-all.p', 'wb').write(low('apps/gz.p') + low('tests/gz_host.p'))
subprocess.run([sys.executable, 'tools/mark_os.py', 'build/gz-all.p', 'build/gz-os.p'], check=True)
r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=open('build/gz-os.p', 'rb').read(), capture_output=True)
if r.returncode: sys.exit('test_gz: it does not compile: ' + r.stderr.decode())
open('build/gz-host', 'wb').write(r.stdout); os.chmod('build/gz-host', 0o755)
rnd = random.Random(5); cases = []; bad = 0
def pack(d, level=9, strategy=0, wbits=31): c = zlib.compressobj(level, 8, wbits, 9, strategy); return c.compress(d) + c.flush()
def run(cs):
    r = subprocess.run(['build/gz-host'], input=b''.join(struct.pack('<QQ', len(z), room) + z for z, room in cs), capture_output=True, timeout=300); o, i = [], 0
    while i + 8 <= len(r.stdout):
        n = struct.unpack_from('<q', r.stdout, i)[0]; i += 8
        if n < 0: o.append(None)
        else: o.append(r.stdout[i:i + n]); i += n
    return r.returncode, o
text = open('docs/BROWSER.md', 'rb').read() + open('apps/web.p', 'rb').read()
data = [b'', b'a', b'abc' * 5, text, bytes(rnd.randrange(256) for _ in range(70000)), b'\0' * 300000, bytes(rnd.choice(b'ab') for _ in range(50000)), text[:33000] * 3, bytes(int(rnd.expovariate(.04)) & 255 for _ in range(90000))]
want = []
for d in data:
    for level in (0, 1, 6, 9):
        for st in (0, zlib.Z_HUFFMAN_ONLY, zlib.Z_FIXED, zlib.Z_RLE): cases.append((pack(d, level, st), 2 * len(d) + 4000)); want.append(d)
b = io.BytesIO(); g = gzip.GzipFile('a name.html', 'wb', 9, b, 1); g.write(text); g.close(); cases.append((b.getvalue(), len(text) * 2)); want.append(text)
z = pack(text); z = z[:3] + bytes([2 | 4 | 8 | 16]) + z[4:10] + b'\5\0extra' + b'n\0' + b'c\0' + b'12' + z[10:]; cases.append((z, len(text) * 2)); want.append(text)
cases.append((pack(text), len(text) // 2)); want.append(None)      # no room
rc, got = run(cases)
for i, w in enumerate(want):
    if i >= len(got) or got[i] != w: bad += 1; print('FAIL case %d: %s, not %s' % (i, 'nothing' if i >= len(got) else got[i] and len(got[i]), w and len(w))) if bad < 9 else None
junk = []
small = [pack(d[:3000], l, s) for d in data[2:] for l, s in ((9, 0), (9, zlib.Z_FIXED), (0, 0))]
for i in range(20000):
    z = bytearray(rnd.choice(small))
    for _ in range(rnd.randint(1, 4)): z[rnd.randrange(10 if rnd.random() < .95 and len(z) > 20 else 0, len(z))] = rnd.randrange(256)
    if rnd.random() < .2: z = z[:rnd.randrange(len(z))]
    junk.append((bytes(z), rnd.choice((len(z), 4000, 9000)) if len(z) <= 4000 else 9000))
rc2, got2 = run(junk)
if rc or rc2 or len(got2) != len(junk): bad += 1; print('FAIL ended with %d and %d, after %d of %d damaged ones' % (rc, rc2, len(got2), len(junk)))
print('%d failed' % bad if bad else 'PASS %d packed texts are as they were, %d damaged ones do no harm (%d refused)\nall passed' % (len(want), len(junk), sum(g is None for g in got2))); sys.exit(1 if bad else 0)
