#!/usr/bin/env python3
"""More files than the desktop used to hold (160 files, 1 MB together), on a larger drive. Folders are copied into each other in the Terminal
until there are over 200 files; the drive, read with the independent reference, has all of them, each the same as the one it was copied
from. After a restart one more file is written and one removed: that and nothing else changes on the drive.
Run: python3 tests/test_files.py [--built]"""
import collections, hashlib, os, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
import nesecure_ref as ns
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
PW, ACC, D = 'NeOS-Quantum-2026', 'hugopass123', 'build/files-test.img'
NVME = ['-drive', 'file=%s,format=raw,if=none,id=d0' % D, '-device', 'nvme,drive=d0,serial=neos0']      # the volume grows to the end of it
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

class Drive:
    """NeFS as kernel/nefs.p lays it out, read from the image"""
    def __init__(s, path):
        s.d = open(path, 'rb').read(); s.key = ns.unlock(s.d[:512], PW.encode()); s.sup = struct.unpack('<12Q', s.block(0)[:96])
    def block(s, b):
        e, p = ns.v2_places(b); t = ns.v2_open(s.key, b, s.d[e:e + 128], s.d[p:p + 4096])
        assert t is not None, 'block %d does not open' % b
        return t
    def inode(s, i): return struct.unpack('<16Q', s.itab(i // 32)[i % 32 * 128:][:128])
    def itab(s, k, seen={}):
        if (id(s), k) not in seen: seen[id(s), k] = s.block(s.sup[4] + k)
        return seen[id(s), k]
    def data(s, i):
        n = s.inode(i); size = n[1]; ptr = list(n[3:13]); cnt = (size + 4095) // 4096
        if cnt > 10: ptr += struct.unpack('<512Q', s.block(n[13]))
        if cnt > 522:
            for q in struct.unpack('<512Q', s.block(n[14])):
                if q and len(ptr) < cnt: ptr += struct.unpack('<512Q', s.block(q))
        return b''.join(s.block(b) if b else bytes(4096) for b in ptr[:cnt])[:size]
    def tree(s, i=1, at=''):
        """path: digest of every file"""
        out, d = {}, s.data(i)
        for o in range(0, len(d), 64):
            ino, t = struct.unpack('<2Q', d[o:o + 16])
            if not ino: continue
            p = at + '/' + d[o + 16:o + 16 + (t >> 8 & 255)].decode()
            if t & 255 == 2: out.update(s.tree(ino, p))
            else: out[p] = hashlib.sha256(s.data(ino)).hexdigest()
        return out

def saved(q, dots):
    """wait until everything typed so far is on the drive: saves come 1.5 s after a change and one may have been under way while the last
    line was typed, so the last one is the one after which none follows for ten seconds"""
    t = last = time.time(); n = q.dbg().count('S0'); done = 0
    while time.time() - last < (10 if done else 120):
        time.sleep(0.5); c = q.dbg().count('S0')
        if c > n: n, done, last = c, 1, time.time()
    print('     saved in %d s, %d pictures drawn meanwhile' % (last - t, q.count('.') - dots))
    return 'S0' in q.dbg()[q.dbg().rindex('S'):]
def line(q, text): q.typ(text); q.press('ret', settle=0.7)
def terminal(q): q.sign_in(ACC); q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)

subprocess.run([sys.executable, 'tools/mkdisk.py', D], check=True, stdout=subprocess.DEVNULL); os.truncate(D, 96 << 20)
q = Q(None, kernel='build/neos-os.bin', extra=NVME)
try:
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    terminal(q)
    for t in ('mkdir t', 'cp Documents t', 'cp Pictures p1', 'cp p1 p2', 'cp p2 p1', 'cp p1 p3'): line(q, t)
    for i in range(5):
        line(q, 'cp t u%d' % i); line(q, 'cp u%d t' % i)
    check(saved(q, q.count('.')), 'everything is saved'); q.shot('build/files-1.ppm')
finally: open('build/files-boot1.log', 'w').write(q.dbg()); q.close()
one = Drive(D).tree(); mine = {p: h for p, h in one.items() if p.startswith('/home/neo/')}
base = {p.split('/', 3)[3]: h for p, h in mine.items() if p.split('/')[3] in ('Pictures', 'Documents')}
copies = collections.Counter(); wrong = []
for p, h in mine.items():
    part = p.split('/')[3:]
    if part[0] in ('Pictures', 'Documents'): continue
    name = '/'.join(part[-2:]) if 'Documents' in part else 'Pictures/' + part[-1]
    if name in base: copies[name] += 1; wrong += [p] * (h != base[name])
many = {v for k, v in copies.items() if k.startswith('Doc')}
check(len(mine) > 200 and many == {63}, '%d files on the drive, every copy there (%s of each)' % (len(mine), sorted(many)))
check(not wrong, 'every copy is the same as the first: %s' % wrong[:3])
q = Q(None, kernel='build/neos-os.bin', extra=NVME)
try:
    q.wait_for('A', 1, 90); time.sleep(1); q.typ(PW); q.press('ret'); t0 = time.time(); q.wait_for('L', 1, 240); print('     read back in %d s' % (time.time() - t0)); q.wait_for('p1', 1, 120); time.sleep(12)
    terminal(q); line(q, 'echo later > later.txt'); line(q, 'rm t/Documents/welcome.txt'); line(q, 'mv u4 moved')
    check(saved(q, q.count('.')), 'saved again'); q.shot('build/files-2.ppm')
finally: open('build/files-boot2.log', 'w').write(q.dbg()); q.close()
two = Drive(D).tree(); want = {p.replace('/neo/u4/', '/neo/moved/'): h for p, h in one.items() if p.startswith('/home/') and p != '/home/neo/t/Documents/welcome.txt'}
got = {p: h for p, h in two.items() if p.startswith('/home/') and p != '/home/neo/later.txt'}
check('/home/neo/later.txt' in two, 'a file written after the restart is there')
diff = sorted(p for p in set(want) | set(got) if want.get(p) != got.get(p))
check(not diff, 'one file removed, a folder of %d files under its new name, and nothing else changed: %s' % (sum('/neo/moved/' in p for p in got), diff[:3]))
print('%d failed' % len(fails) if fails else 'all file tests passed')
sys.exit(1 if fails else 0)
