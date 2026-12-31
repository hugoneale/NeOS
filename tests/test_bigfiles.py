#!/usr/bin/env python3
"""More in the home folder than the memory it is held in (32 MiB): music, films and photos stay on the drive (shell/bigfile.p).
An app made for this test writes a file of 6 MiB into /home/neo/Music, a piece at a time, and reads it back. The drive, read with
the independent reference, has every byte. After a restart the file is listed with its size without being read into memory and
reads back the same; six copies made in the Terminal bring the folder to 42 MiB; then it is moved, its folder renamed, a copy
removed, and in the Files window one copied and one sent to the Recycle bin: the drive follows each step.
The app also reads ahead: three pieces asked for at once, and dropped (kernel/lend.p, shell/bigread.p).
Run: python3 tests/test_bigfiles.py [MiB]"""
import hashlib, os, shutil, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
os.chdir(ROOT)
sys.path.insert(0, 'tools')
from qemu_driver import Q, prog_mark
import nesecure_ref as ns

MB = int(sys.argv[1]) if len(sys.argv) > 1 else 6
COPIES = 6
TOTAL = MB << 20
MUL, ADD = 2685821657736338717, 12345
PW, ACC, D = 'NeOS-Quantum-2026', 'hugopass123', 'build/big-test.img'
NVME = ['-drive', 'file=%s,format=raw,if=none,id=d0' % D, '-device', 'nvme,drive=d0,serial=neos0']
PKG = os.path.join(ROOT, 'build', 'bigtest-pkg')
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

def fill(name):
    return ''.join('  p[%d] = %d\n' % (i, c) for i, c in enumerate(name.encode())) + '  n = %d\n' % len(name)

APP = '''; made by tests/test_bigfiles.py. Cells: 0 what it does (1 writes, 2 reads, 3 written, 4 read and the same, 5 read and not the same,
; 6 a write did not go in), 1 how far it is, 2 the file
const BGT_TOTAL %(total)d
static BGT_B 65536
static BGT_P 64
fn bgt_init win:i64
  as_set(win, 0, 0)
endfn
fn bgt_dir -> i64
  p = static BGT_P
%(dir)s  s = slice p 0 n
  ret afs_resolve(1, s)
endfn
fn bgt_file which:i64 make:i64 -> i64
  dir = bgt_dir()
  if dir == 0
    ret 0
  end
  p = static BGT_P
  n = 0
  if which == 0
%(film)s  end
  if which == 1
%(wrote)s  end
  if which == 2
%(read)s  end
  if which == 3
%(ahead)s  end
  s = slice p 0 n
  i = vfs_find(dir, s)
  if i == 0
    if make != 0
      i = vfs_make(dir, s, 1)
    end
  end
  ret i
endfn
fn bgt_note which:i64 c:i64
  i = bgt_file(which, 1)
  p = static BGT_P
  p[40] = c
  s = slice p 40 1
  if i != 0
    r = afs_put(i, s, 1)
  end
endfn
; are the n bytes in BGT_B those of the file from byte off on?
fn bgt_same off:i64 n:i64 -> i64
  b = static BGT_B
  for k 0 n
    j = off + k
    w = (j / 8) * %(mul)d + %(add)d
    if b[k] != ((w >> ((j & 7) * 8)) & 255)
      ret 0
    end
  end
  ret 1
endfn
; reading ahead (kernel/lend.p): 0 when all is as it should be, otherwise which step is not
fn bgt_ahead i:i64 -> i64
  b = static BGT_B
  one = ra_ask(i, 12345, 131072)
  two = ra_ask(i, BGT_TOTAL - 1000, 131072)
  thr = ra_ask(i, BGT_TOTAL + 5, 100)
  if ra_ask(i, 0, 100) != 0 - 1
    ret 1
  end
  if ra_wait(one) != 131072
    ret 2
  end
  ; from an odd place in the buffer to an odd place in memory, over the edge of a page
  t = slice b 0 60001
  if ra_take(one, 7777, t) != 60001
    ret 3
  end
  if bgt_same(12345 + 7777, 60001) == 0
    ret 4
  end
  if ra_wait(two) != 1000
    ret 5
  end
  if ra_take(two, 0, t) != 1000
    ret 6
  end
  if bgt_same(BGT_TOTAL - 1000, 1000) == 0
    ret 7
  end
  if ra_take(two, 1000, t) != 0
    ret 8
  end
  if ra_wait(thr) != 0
    ret 9
  end
  ; buffers it does not hold, or that there are not
  for s 0 9
    if s != one
      if s != two
        if s != thr
          if ra_got(s) != 0 - 9
            ret 10
          end
          if ra_take(s, 0, t) != 0 - 9
            ret 11
          end
        end
      end
    end
  end
  ra_drop(one)
  ra_drop(two)
  ra_drop(thr)
  ; jumps in a film: asked for and dropped at once, over and over, and then one that is wanted
  for k 0 40
    s = ra_ask(i, k * 131072, 131072)
    if s >= 0
      ra_drop(s)
    end
  end
  s = 0 - 1
  for k 0 500
    if s < 0
      s = ra_ask(i, 262144, 65536)
      if s < 0
        bgt_nap()
      end
    end
  end
  if s < 0
    ret 12
  end
  if ra_wait(s) != 65536
    ret 13
  end
  t = slice b 0 65536
  if ra_take(s, 0, t) != 65536
    ret 14
  end
  if bgt_same(262144, 65536) == 0
    ret 15
  end
  ra_drop(s)
  if ra_got(s) != 0 - 9
    ret 16
  end
  ret 0
endfn
fn bgt_nap !os
  r = syscall 3 1
endfn
fn bgt_draw win:i64 x:i64 y:i64 w:i64 h:i64
  nw = dnum(F_H1, x + 32, y + 60, as_get(win, 0), th_ink())
  nw = dnum(F_H1, x + 32, y + 120, as_get(win, 1) >> 20, th_ink())
endfn
fn bgt_click win:i64 hit:i64 x:i64 y:i64
endfn
fn bgt_key win:i64 c:i64 mods:i64
  if c == 119
    i = bgt_file(0, 1)
    if i != 0
      vfs_trunc(i, 0)
      as_set(win, 2, i)
      as_set(win, 1, 0)
      as_set(win, 0, 1)
    end
  end
  if c == 120
    bgt_note(3, 65 + bgt_ahead(bgt_file(0, 0)))
  end
  if c == 114
    i = bgt_file(0, 0)
    if i != 0
      as_set(win, 2, i)
      as_set(win, 1, 0)
      as_set(win, 0, 2)
    end
  end
endfn
fn bgt_tick win:i64
  for q 0 4
    bgt_step(win)
  end
endfn
fn bgt_step win:i64
  st = as_get(win, 0)
  off = as_get(win, 1)
  i = as_get(win, 2)
  b = static BGT_B
  s = slice b 0 65536
  w0 = off / 8
  if st == 1
    for k 0 8192
      b.u64[k] = (w0 + k) * %(mul)d + %(add)d
    end
    r = afs_write(i, off, s, 65536)
    if r != 65536
      as_set(win, 0, 6)
      bgt_note(1, 54)
      ret
    end
    off += 65536
    as_set(win, 1, off)
    if off >= BGT_TOTAL
      as_set(win, 0, 3)
      bgt_note(1, 51)
    end
  end
  if st == 2
    r = afs_read(i, off, s, 65536)
    bad = 0
    if r != 65536
      bad = 1
    end
    for k 0 8192
      if b.u64[k] != (w0 + k) * %(mul)d + %(add)d
        bad = 1
      end
    end
    if afs_size(i) != BGT_TOTAL
      bad = 1
    end
    if bad != 0
      as_set(win, 0, 5)
      bgt_note(2, 53)
      ret
    end
    off += 65536
    as_set(win, 1, off)
    if off >= BGT_TOTAL
      as_set(win, 0, 4)
      bgt_note(2, 52)
    end
  end
endfn
'''

def want():
    h = hashlib.sha256(); w = 0; M = (1 << 64) - 1
    while w < TOTAL // 8:
        h.update(struct.pack('<8192Q', *[((w + k) * MUL + ADD) & M for k in range(8192)])); w += 8192
    return h.hexdigest()

class Drive:
    """NeFS as kernel/nefs.p lays it out, read from the image (as in tests/test_files.py)"""
    def __init__(s, path):
        s.f = open(path, 'rb'); s.key = ns.unlock(s.rd(0, 512), PW.encode()); s.sup = struct.unpack('<12Q', s.block(0)[:96]); s.seen = {}
    def rd(s, at, n): s.f.seek(at); return s.f.read(n)
    def block(s, b):
        e, p = ns.v2_places(b); t = ns.v2_open(s.key, b, s.rd(e, 128), s.rd(p, 4096))
        assert t is not None, 'block %d does not open' % b
        return t
    def inode(s, i):
        k = i // 32
        if k not in s.seen: s.seen[k] = s.block(s.sup[4] + k)
        return struct.unpack('<16Q', s.seen[k][i % 32 * 128:][:128])
    def data(s, i):
        n = s.inode(i); size = n[1]; ptr = list(n[3:13]); cnt = (size + 4095) // 4096
        if cnt > 10: ptr += struct.unpack('<512Q', s.block(n[13]))
        if cnt > 522:
            for q in struct.unpack('<512Q', s.block(n[14])):
                if q and len(ptr) < cnt: ptr += struct.unpack('<512Q', s.block(q))
        return b''.join(s.block(b) if b else bytes(4096) for b in ptr[:cnt])[:size]
    def tree(s, i=1, at=''):
        out, d = {}, s.data(i)
        for o in range(0, len(d), 64):
            ino, t = struct.unpack('<2Q', d[o:o + 16])
            if not ino: continue
            p = at + '/' + d[o + 16:o + 16 + (t >> 8 & 255)].decode()
            if t & 255 == 2: out.update(s.tree(ino, p))
            else: out[p] = hashlib.sha256(s.data(ino)).hexdigest()
        return out
    def free(s): return s.sup[10]

def settled(q, quiet=25, limit=900):
    """wait until a save has ended and none follows for `quiet` seconds: while a file is written or copied one comes every ten seconds"""
    t = last = time.time(); n = q.dbg().count('S0'); done = 0
    while time.time() - last < (quiet if done else limit):
        time.sleep(0.5); c = q.dbg().count('S0')
        if int(time.time() - t) % 20 == 0: open('build/big-now.log', 'w').write(q.dbg()); q.shot('build/big-now.ppm')
        if c > n: n, done, last = c, 1, time.time()
    open('build/big-now.log', 'w').write(q.dbg()); print('     .. waited %d s, %d saves so far' % (time.time() - t, n), flush=True)
    return last - t
def line(q, text, settle=0.7): q.typ(text); q.press('ret', settle=settle)
def find(q, name):
    q.press('ctrl', 'f', settle=1); q.typ(name); q.press('ret', settle=1)
def app(q):
    """the test's app, from the Terminal; then the keys go to it"""
    n = q.count('u1'); line(q, 'open bigtest'); t0 = time.time()
    while time.time() - t0 < 30 and q.count('u1') == n: time.sleep(0.2)
    time.sleep(4)

shutil.rmtree(PKG, ignore_errors=True); shutil.copytree('pkg', PKG)
os.makedirs(os.path.join(PKG, 'bigtest'))
open(os.path.join(PKG, 'bigtest', 'app.txt'), 'w').write('id 250\nname Bigtest\nsize 520 360\nicon 60 slate\nprefix bgt\nrights fr,fw\nfolder /home\ntick 1\n')
open(os.path.join(PKG, 'bigtest', 'strings.txt'), 'w').write('BGT_HELLO|Big files\n')
ind = lambda t, n: ''.join(' ' * n + l + '\n' for l in t.splitlines())
open(os.path.join(PKG, 'bigtest', 'bigtest.p'), 'w').write(APP % {'total': TOTAL, 'mul': MUL, 'add': ADD, 'dir': fill('/home/neo/Music'),
    'film': ind(fill('film.bin'), 2), 'wrote': ind(fill('wrote'), 2), 'read': ind(fill('read'), 2), 'ahead': ind(fill('ahead'), 2)})
env = dict(os.environ, NEOS_PKG=PKG)
try:
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=env)
    subprocess.run([sys.executable, 'tools/mkdisk.py', D, str(MB * (COPIES + 3) + 24)], check=True, stdout=subprocess.DEVNULL)
    digest = want()
    q = Q(None, kernel='build/neos-os.bin', extra=NVME)
    try:
        q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
        q.wait_for('p1', 1, 180); time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in(ACC); q.terminal()
        line(q, 'mkdir Music'); settled(q, quiet=4, limit=60)
        app(q); t0 = time.time(); q.press('w')
        took = settled(q); print('     %d MiB written in about %d s' % (MB, took), flush=True)
        q.shot('build/big-1.ppm')
        q.press('r'); took = settled(q, limit=600); print('     read back in about %d s' % took, flush=True)
        q.shot('build/big-2.ppm'); q.press('x'); settled(q, limit=120)
    finally: open('build/big-boot1.log', 'w').write(q.dbg()); q.close()
    d = Drive(D); one = d.tree(); free1 = d.free()
    check(one.get('/home/neo/Music/wrote') == hashlib.sha256(b'3').hexdigest(), 'the app wrote a file of %d MiB' % MB)
    check(one.get('/home/neo/Music/film.bin') == digest, 'every byte of it is on the drive')
    check(one.get('/home/neo/Music/read') == hashlib.sha256(b'4').hexdigest(), 'the app read it back the same')
    code = [c for c in range(65, 90) if one.get('/home/neo/Music/ahead') == hashlib.sha256(bytes([c])).hexdigest()]
    check(code == [65], 'three pieces asked for ahead: any place, the end of the file, dropped and asked again, none of another holder' + ('' if code == [65] else ' (step %s)' % [c - 65 for c in code]))
    q = Q(None, kernel='build/neos-os.bin', extra=NVME)
    try:
        q.wait_for('A', 1, 90); time.sleep(1); q.typ(PW); q.press('ret'); t0 = time.time(); q.wait_for('L', 1, 240)
        took = time.time() - t0; print('     the home folder was read in %d s' % took, flush=True); q.wait_for('p1', 1, 120); time.sleep(12)
        q.sign_in(ACC); q.terminal()
        line(q, 'rm Music/read'); settled(q, quiet=4, limit=60)
        app(q); q.press('r'); settled(q, limit=600)
        q.terminal()
        line(q, 'mkdir Films'); line(q, 'cd Music')
        for c in range(COPIES): line(q, 'cp film.bin copy%d.bin' % c)
        took = settled(q, limit=900); print('     %d copies of it made in about %d s' % (COPIES, took), flush=True); q.shot('build/big-3.ppm')
        line(q, 'mv film.bin ../Films'); settled(q, limit=300)
    finally: open('build/big-boot2.log', 'w').write(q.dbg()); q.close()
    d = Drive(D); two = d.tree(); free2 = d.free()
    check(two.get('/home/neo/Music/read') == hashlib.sha256(b'4').hexdigest(), 'after a restart the file reads back the same, from the drive')
    good = sum(two.get('/home/neo/Music/copy%d.bin' % c) == digest for c in range(COPIES))
    check(good == COPIES, '%d of %d copies made in the Terminal have every byte: %d MiB in the home folder, which holds 32 in memory' % (good, COPIES, MB * (COPIES + 1)))
    check(two.get('/home/neo/Films/film.bin') == digest and '/home/neo/Music/film.bin' not in two, 'moved to another folder, it is there and no longer where it was')
    q = Q(None, kernel='build/neos-os.bin', extra=NVME)
    try:
        q.wait_for('A', 1, 90); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('L', 1, 240); q.wait_for('p1', 1, 120); time.sleep(12)
        q.sign_in(ACC); q.terminal()
        line(q, 'mv Films Cinema'); line(q, 'rm Music/copy0.bin'); settled(q, limit=120)
        # the Files window: its copies and moves are jobs of apps/fileop.p, not the Terminal's commands
        line(q, 'open files', settle=3)
        find(q, 'copy1.bin'); q.press('ctrl', 'c', settle=1); q.press('esc', settle=1); q.press('ctrl', 'v', settle=1); settled(q, limit=300)
        find(q, 'copy2.bin'); q.press('delete', settle=1); settled(q, limit=120); q.shot('build/big-files.ppm')
        # out of /home it cannot go; a copy that is written over is what was written; and the power goes while another is under way
        q.terminal(); line(q, 'mv Music/copy3.bin /etc'); line(q, 'mv Music/copy4.bin /apps')
        line(q, 'cp Music/copy5.bin short.bin'); line(q, 'echo short > short.bin'); settled(q, limit=120)
        line(q, 'cp Music/copy5.bin half.bin', settle=1.5)
    finally: open('build/big-boot3.log', 'w').write(q.dbg()); q.close()
    d = Drive(D); three = d.tree(); free3 = d.free()
    check(three.get('/home/neo/Cinema/film.bin') == digest and not any(p.startswith('/home/neo/Films/') for p in three), 'its folder renamed, it is under the new name')
    check(three.get('/home/neo/copy1.bin') == digest == three.get('/home/neo/Music/copy1.bin'), 'copied in the Files window, both have every byte')
    check('/home/neo/Music/copy2.bin' not in three and any(p.startswith('/home/') and h == digest and 'copy2' in p for p, h in three.items()), 'deleted in the Files window, it is whole in the Recycle bin (%s)' % [p for p in three if 'copy2' in p])
    check(all(three.get('/home/neo/Music/copy%d.bin' % c) == digest for c in (3, 4)) and any(p.startswith('/apps/') for p in three) and '/etc/copy3.bin' not in three, 'moving one out of the home folder is refused, and it stays where it was')
    print('     short.bin: %s' % (three.get('/home/neo/short.bin') or 'none')[:12])
    check(three.get('/home/neo/short.bin') in (digest, hashlib.sha256(b'short').hexdigest(), hashlib.sha256(b'short\n').hexdigest()), 'a copy written over at once is the one or the other, whole')
    check(three.get('/home/neo/half.bin') in (None, digest), 'the power went during a copy: there is no half file under its name')
    check('/home/neo/Music/copy0.bin' not in three and '/home/neo/Music/copy1.bin' in three and (free3 - free2 >= TOTAL // 4096 or any(p.startswith('/.snap/') and h == digest for p, h in three.items())), 'a copy removed is gone; its room is free again (%d blocks more) or the snapshot holds it until the room is needed' % (free3 - free2))
finally:
    # leave the system as tools/build-os.sh makes it, for the tests that follow
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
print('%d failed' % len(fails) if fails else 'all big file tests passed')
sys.exit(1 if fails else 0)
