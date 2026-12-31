#!/usr/bin/env python3
"""Zip (pkg/zip). First its packing and unpacking alone, as a Linux program built from the app's own source (tests/zip_host.p), against
Python's zlib in both directions, and with damaged data; then the app in the simulator: a .zip made in Files opens in Python's zipfile,
one made by Python is unpacked, and names that try to leave the folder do not.
Run: python3 tests/test_zip.py [--quick]"""
import io, os, random, re, struct, subprocess, sys, zipfile, zlib
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
PL = os.environ.get('PTYPE', '../P-Language'); PC = os.environ.get('PC', PL + '/bootstrap/pc-x86_64')
quick = '--quick' in sys.argv
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what, flush=True); fails += not ok

os.makedirs('build/ziphost', exist_ok=True)
open('build/ziphost/all.p', 'w').write(''.join(open(f).read() for f in ('pkg/zip/a_unpack.p', 'pkg/zip/b_pack.p', 'tests/zip_host.p')))
subprocess.run([sys.executable, PL + '/bin/p', 'op', 'build/ziphost/all.p', '-o', 'build/ziphost/core.p'], check=True, stdout=subprocess.DEVNULL)
subprocess.run([sys.executable, 'tools/mark_os.py', 'build/ziphost/core.p', 'build/ziphost/os.p'], check=True, stdout=subprocess.DEVNULL)
with open('build/ziphost/os.p') as i, open('build/ziphost/zip', 'wb') as o: subprocess.run([PC], stdin=i, stdout=o, check=True)
os.chmod('build/ziphost/zip', 0o755)
def host(data, unpack=None):
    head = b'd\0\0\0\0' if unpack is None else b'i' + struct.pack('<I', unpack)
    p = subprocess.run(['build/ziphost/zip'], input=head + data, capture_output=True, timeout=60)
    assert p.returncode == 0, 'it stopped with %d' % p.returncode
    return p.stdout[0], struct.unpack('<I', p.stdout[1:5])[0], p.stdout[5:]

R = random.Random(11)
text = b''.join(open('apps/%s.p' % n, 'rb').read() for n in ('sdk', 'panels', 'terminal'))[:120000]
words = [bytes(R.choices(b'abcdefghij', k=R.randrange(2, 9))) for _ in range(300)]
SETS = {'nothing': b'', 'one byte': b'x', 'two': b'ab', 'one letter': b'a' * 200000, 'text': text, 'random': R.randbytes(300000), 'a program': open('build/ziphost/zip', 'rb').read(),
        'words': b' '.join(R.choice(words) for _ in range(120000)), 'exactly 64 KiB': text[:65536], 'one more': text[:65537], 'the first 60 of a text': text[:60], 'the first 200 of a text': text[:200], 'the first 700 of a text': text[:700], 'the first 3000 of a text': text[:3000], 'mixed': text[:90000] + R.randbytes(90000) + b'\0' * 90000 + text[:90000],
        'far repeats': R.randbytes(32768) * 5, 'few symbols, very uneven': b''.join(bytes([i]) * (1 << i) for i in range(18)), 'every byte': bytes(range(256)) * 700}
def both(kv):
    name, d = kv; out = []
    ok, crc, z = host(d)
    try: back = zlib.decompress(z, -15)
    except zlib.error as e: back = e
    ref = len(zlib.compress(d, 6)) - 6
    out.append((ok == 1 and back == d and crc == zlib.crc32(d), 'packed, and zlib reads it: %s, %d bytes to %d (zlib: %d)' % (name, len(d), len(z), ref)))
    out.append((len(z) <= ref * 1.12 + 40, 'and it is about as small: ' + name))
    bad = []
    for level, strat in ((0, 0), (1, 0), (6, 0), (9, 0), (6, zlib.Z_FIXED), (6, zlib.Z_HUFFMAN_ONLY), (6, zlib.Z_RLE)):
        c = zlib.compressobj(level, zlib.DEFLATED, -15, 8, strat); half = len(d) // 2
        s = c.compress(d[:half]) + c.flush(zlib.Z_FULL_FLUSH) + c.compress(d[half:]) + c.flush()
        r = host(s, len(d))
        if r != (1, zlib.crc32(d), d): bad.append((level, strat))
    out.append((not bad, 'unpacked, from zlib in seven ways: %s %s' % (name, bad or '')))
    return out
with ThreadPoolExecutor(4) as ex:
    for res in ex.map(both, SETS.items()):
        for ok, what in res: check(ok, what)

# damaged data: it ends, and never says that all went well with other bytes than the check sum stands for
def hurt(seed):
    r = random.Random(seed); d = bytes(r.choices(b'abcdefgh \n', k=r.randrange(1, 40000))); z = bytearray(zlib.compress(d, r.choice((1, 6, 9)))[2:-4])
    kind = r.randrange(4)
    if kind == 0: z = z[:r.randrange(len(z))]
    elif kind == 1: z = bytearray(r.randbytes(r.randrange(1, 3000)))
    else:
        for _ in range(r.randrange(1, 6)): z[r.randrange(len(z))] ^= 1 << r.randrange(8)
    ok, crc, out = host(bytes(z), len(d))
    return len(out) <= len(d) and (not ok or crc == zlib.crc32(out)) and not (ok and kind == 0)
def small(seed):
    r = random.Random(seed); k = r.randrange(1, 400); a = r.randrange(len(text) - k); d = text[a:a + k] if seed % 2 else bytes(r.choices(b'abcde', k=k)); ok, crc, z = host(d)
    try: return zlib.decompress(z, -15) == d
    except zlib.error: return False
with ThreadPoolExecutor(4) as ex: good = sum(ex.map(small, range(200)))
check(good == 200, 'short files of every kind: %d of 200 read back by zlib' % good)
n = 60 if quick else 400
with ThreadPoolExecutor(4) as ex: good = sum(ex.map(hurt, range(n)))
check(good == n, 'damaged data: %d of %d end by themselves, and none writes more than it said' % (good, n))

# ---------------------------------------------------------------- the app
from shotlib import NEW, Sc
import shot
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
def sim(s):
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True); return p.returncode, p.stderr
def _c(s, a, b, c): s.c.append(f'E {a} {b} {c}'); return s
Sc.check = _c
def files_of(err):
    """what the X commands printed: inode -> bytes"""
    out, at = {}, 0
    while True:
        m = re.compile(rb'X (\d+) (\d+)\n').search(err, at)
        if not m: return out
        n = min(int(m[2]), 16000); out[int(m[1])] = err[m.end():m.end() + n]; at = m.end() + n
W = 2 * 128            # Files is window 2, Zip window 3
Z = 3 * 128
ORDER = ['welcome.txt', 'todo.txt', 'lava.txt']
# Documents, all of it: Ctrl+A and the Zip button. The .zip is the first new file, NEW
s = Sc().app('files').t(20).click(255, 239, 4).key(97, 4, 2).click(1107, 444 + 88).t(60).check(6, 3, 1).check(11, Z + 0, 1).check(11, Z + 4, 4).check(27, NEW, 1)
s.c += ['X %d' % i for i in list(range(8, 22)) + [NEW]]
code, err = sim(s); F = files_of(err)
check(code == 0, 'Files, everything in Documents, Zip: the app packs it and shows what is in it' + ('' if code == 0 else ' ' + err[-80:].decode(errors='replace')))
try:
    z = zipfile.ZipFile(io.BytesIO(F[NEW])); names = z.namelist()
    check(z.testzip() is None and sorted(names) == sorted(ORDER) and all(z.read(n) in F.values() for n in names), 'and Python opens it: %s' % ' '.join(names))
except Exception as e: check(False, 'and Python opens it: %r' % e)

# one made elsewhere: folders, a file that is only stored, one with a password, one in a form that is not known, and names that try to get out
def made():
    b = io.BytesIO(); z = zipfile.ZipFile(b, 'w', zipfile.ZIP_DEFLATED)
    z.writestr('photos/', b''); z.writestr('photos/a.txt', b'first ' * 40); z.writestr('photos/deep/b.txt', b'second'); z.writestr('stored.bin', bytes(range(200)), zipfile.ZIP_STORED)
    z.writestr('../../../etc/out.txt', b'out'); z.writestr('/abs.txt', b'abs'); z.writestr('..\\back.txt', b'back'); z.writestr('empty', b'')
    z.writestr('a name that is far longer than thirty-one letters.text', b'long'); z.writestr('caf\u00e9.txt', b'accent')
    z.writestr('lzma.txt', b'lzma' * 30, zipfile.ZIP_LZMA); z.writestr('photos/a.txt/x', b'under a file'); z.close()
    return b.getvalue()
def put(data, name='t.zip'):
    s = Sc().app('term').t(8).typ('echo x > ' + name, 1).key(13, 0, 3); s.c += [f'W {NEW} 256'] + [f'W {NEW} {x}' for x in data]; return s
def look(s):
    """close the Terminal and open the file in Files, which stands last in the home folder"""
    return s.key(204, 2, 10).app('files').t(20).key(102, 4).typ('.zip').t(3).key(13, 0, 2).key(13, 0, 30)
s = look(put(made())).key(13, 0, 60)
s.c += ['X %d' % i for i in range(NEW, NEW + 26)]
code, err = sim(s); F = files_of(err); got = [F[i] for i in sorted(F) if i > NEW]
want = [b'first ' * 40, b'second', bytes(range(200)), b'out', b'abs', b'back', b'long', b'accent', b'under a file']
check(code == 0 and all(w in got for w in want), 'a .zip made elsewhere is unpacked, folders and stored files too: %d of %d' % (sum(w in got for w in want), len(want)))
# from the search over the dock the same file goes to Zip too, not to the Editor: with the Terminal closed its window is the second
code, err = sim(put(made()).key(204, 2, 10).key(255, 0, 14).typ('t.zip', 1).key(13, 0, 40).check(6, 2, 1).check(11, W + 0, 1))
check(code == 0, 'opened from the search, a .zip goes to Zip as it does from Files' + ('' if code == 0 else ' ' + err[-60:].decode(errors='replace')))
s = look(put(made())).key(13, 0, 60).check(11, Z + 0, 1).check(11, Z + 4, 1).check(11, Z + 5, 10).check(11, Z + 6, 1).check(11, Z + 7, 0)
s.key(27, 0, 2)
code, err = sim(s); check(code == 0, 'ten files unpacked, and the one in a form NeOS does not know is counted' + ('' if code == 0 else ' ' + err[-60:].decode(errors='replace')))

print('zip: all passed' if not fails else f'zip: {fails} failed'); sys.exit(1 if fails else 0)
