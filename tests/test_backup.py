#!/usr/bin/env python3
"""Backup (shell/backup.p) as a Linux program on disk images (tests/backup_host.p), checked by a reader that shares nothing with it
(tests/backup_ref.py). What it proves: a backup holds every file of the home folder, byte for byte; a file that did not change is
not written again; a fresh computer opens the drive with the password and gets everything back; a file that is there and differs
is never replaced unless that was asked for; a full drive gives up the oldest backups and no others; with the drive pulled out
at any write whatsoever, every backup that was finished is still whole; a damaged block is reported, never put back as a file.
No real drive is touched: the drive is a file. Run: python3 tests/test_backup.py [--quick]"""
import hashlib, os, shutil, struct, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
import backup_ref
quick = '--quick' in sys.argv
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what, flush=True); fails += not ok

subprocess.run(['tools/build_backuphost.sh'], check=True, stdout=subprocess.DEVNULL)
D = 'build/backuphost'
COST = 1 << 32 | 64          # Argon2id, one pass over 64 KiB: the test is not about how long a guess takes
PW = 'correct-horse'

def gen(size, seed):
    """the made-up bytes tests/backup_host.p writes for a seed"""
    out, s = bytearray(), seed
    for _ in range((size + 7) // 8):
        s = (s * 6364136223846793005 + 1442695040888963407) & (1 << 64) - 1
        out += struct.pack('<Q', s)
    return bytes(out[:size])
_sha = {}
def sha(size, seed):
    if (size, seed) not in _sha: _sha[size, seed] = hashlib.sha256(gen(size, seed)).hexdigest()
    return _sha[size, seed]

def image(name, mb, junk=True):
    p = os.path.join(D, name)
    with open(p, 'wb') as f:
        f.truncate(mb << 20)
        if junk: f.write(os.urandom(1 << 20))      # what was on the stick before
    return p

def run(img, cmds):
    """the answers of the test program, one for each command: (letter, [words], [lines of a listing])"""
    p = subprocess.run(['build/backup-host'], input=('\n'.join(cmds) + '\n').encode(), stdout=subprocess.PIPE, close_fds=False, timeout=600,
                       preexec_fn=lambda: os.dup2(os.open(img, os.O_RDWR), 3))
    assert p.returncode == 0, 'the test program stopped with %d after %r' % (p.returncode, p.stdout[-200:])
    out, lines, i = [], p.stdout.decode('latin1').split('\n'), 0
    while i < len(lines):
        l = lines[i]; i += 1
        if not l: continue
        body = []
        if l[0] in 'th':
            while lines[i] != '.': body.append(lines[i]); i += 1
            i += 1
        out.append((l[0], l[2:].split(), body))
    return out

def tree(body):
    """{path: None | (size, sha)} of a listing"""
    t = {}
    for l in body:
        if l[0] == 'D': t[l[2:]] = None
        else: w = l[2:].rsplit(' ', 2); t[w[0]] = (int(w[1]), w[2])
    return t

class Home:
    """the home folder as the test means it to be: {path: None for a folder, (size, seed) for a file}, and the commands that make it"""
    def __init__(self): self.f, self.c = {}, []
    def mkdir(self, p): self.f[p] = None; self.c.append('m /home' + p); return self
    def write(self, p, size, seed): self.f[p] = (size, seed); self.c.append('w /home%s %d %d' % (p, size, seed)); return self
    def remove(self, p):
        for q in [q for q in self.f if q == p or q.startswith(p + '/')]: del self.f[q]
        self.c.append('d /home' + p); return self
    def rename(self, p, name):
        new = p.rsplit('/', 1)[0] + '/' + name
        for q in [q for q in self.f if q == p or q.startswith(p + '/')]: self.f[new + q[len(p):]] = self.f.pop(q)
        self.c.append('n /home%s %s' % (p, name)); return self
    def take(self): c, self.c = self.c, []; return c
    def want(self): return {p: (None if v is None else (v[0], sha(*v))) for p, v in self.f.items()}
    def again(self):
        """the commands that make all of it from nothing, for a new run of the test program"""
        return ['m /home' + p if v is None else 'w /home%s %d %d' % (p, *v) for p, v in sorted(self.f.items(), key=lambda kv: kv[0].count('/'))]

def drive(img, pw=PW):
    d = backup_ref.Drive(img)
    assert d.unlock(pw.encode()), 'the reference reader could not open the drive with the password'
    return d
def read_all(img):
    """{backup number: {path: None | (size, sha)}} as the reference reader finds it, every byte of every file read and checked"""
    d = drive(img)
    return {r['id']: {p: (v and v[:2]) for p, v in d.files(r).items()} for r in d.backups()}, d.backups()
def whole(img, models, what):
    """every backup on the drive is one the test made, and holds exactly what the home folder held then"""
    try:
        got, recs = read_all(img)
    except backup_ref.Damaged as e:
        check(False, '%s: the reference reader: %s' % (what, e)); return {}
    bad = [i for i in got if i not in models or got[i] != models[i]]
    check(not bad, '%s: %d backup(s) on the drive, each whole and as the home folder was%s' % (what, len(got), '' if not bad else ' (not so: %s)' % bad))
    return got

# ---------------------------------------------------------------- a first backup, and what changes
img = image('a.img', 64)
h = Home().mkdir('/neo').mkdir('/neo/Documents').mkdir('/neo/Pictures').mkdir('/neo/Documents/deep').mkdir('/neo/Documents/deep/deeper')
h.write('/neo/Documents/letter.txt', 1000, 1).write('/neo/Documents/table.bin', 300000, 2).write('/neo/film.bin', 6000000, 3)
h.write('/neo/empty', 0, 0).write('/neo/Documents/deep/deeper/a-name-of-thirty-one-letter.txt', 4056, 4).write('/neo/exact.bin', 4056 * 3, 5)
h.write('/neo/Pictures/one-over.bin', 4057, 6)
for i in range(120 if quick else 300): h.write('/neo/Pictures/p%03d.jpg' % i, 700 + i * 37, 100 + i)
models = {}
junk = open(img, 'rb').read(1 << 20)
a = run(img, ['f %s %d' % (PW, COST)] + h.take() + ['T 1000', 'b', 'q', 'T 2000', 'b', 'q', 'l'])
b1, b2 = [x for x in a if x[0] == 'b']; q1, q2 = [int(x[1][0]) for x in a if x[0] == 'q']
models[1] = models[2] = h.want()
check(a[0][1] == ['0'] and b1[1][0] == '0' and b1[1][1] == '1', 'a drive becomes a backup drive and takes a first backup')
raw = open(img, 'rb').read()
check(raw[:8] == b'NEOSBKUP' and raw[510:512] == b'\x55\xaa' and raw[4096:8192] == raw[:4096] and raw[512:4096] == bytes(3584)
      and junk[8192:] not in raw and raw[-(1 << 20):] == bytes(1 << 20), 'what was at the start and the end of the drive is written over')
size = sum(v[0] for v in h.f.values() if v)
blocks = sum((v[0] + 4055) // 4056 for v in h.f.values() if v)
check(int(b1[1][2]) == blocks * 4096, 'the first backup writes each file once, in blocks that hold 4056 of its bytes: %s bytes for %d' % (b1[1][2], size))
check(b2[1][0] == '0' and int(b2[1][2]) == 0 and q2 - q1 <= 3, 'a second backup with nothing changed writes no file again: %d writes to the drive' % (q2 - q1))
plain = [p for p, v in h.f.items() if v and v[0] >= 64 and gen(*v)[:64] in raw]
check(not plain, 'no file\'s bytes are on the drive in clear')
names = [p for p in h.f if len(p.rsplit('/', 1)[1]) > 6 and p.rsplit('/', 1)[1].encode() in raw]
check(not names, 'no file\'s name is on the drive in clear')
whole(img, models, 'after two backups')

# a new run knows nothing of what it read before: everything is read again, found on the drive by its sum, and not written
a = run(img, h.again() + ['o ' + PW, 'T 3000', 'b'])
b3 = [x for x in a if x[0] == 'b'][0]; models[3] = h.want()
check(b3[1][0] == '0' and int(b3[1][2]) == 0, 'after a restart of the computer, a backup with nothing changed still writes no file again')

h.c = h.again()
h.write('/neo/Documents/letter.txt', 1200, 7).write('/neo/copy-of-table.bin', 300000, 2).rename('/neo/film.bin', 'film2.bin').remove('/neo/Pictures/p001.jpg')
h.rename('/neo/Documents/deep', 'moved').mkdir('/neo/New').write('/neo/New/n.txt', 10, 8)
a = run(img, h.take() + ['o ' + PW, 'T 4000', 'b', 'l'])
b4 = [x for x in a if x[0] == 'b'][0]; models[4] = h.want()
check(b4[1][0] == '0' and int(b4[1][2]) == 2 * 4096, 'changed, copied, renamed and moved files: only the two files with new bytes are written (%s bytes)' % b4[1][2])
got = whole(img, models, 'after four backups')
check(sorted(got) == [1, 2, 3, 4] and got.get(1) != got.get(4), 'the older versions are still there beside the new one')
recs = read_all(img)[1]
check([r['time'] for r in recs] == [1000, 2000, 3000, 4000] and recs[3]['files'] == sum(1 for v in h.f.values() if v), 'each backup says when it was made and how many files it holds')

# ---------------------------------------------------------------- a fresh computer
a = run(img, ['o wrong-password', 'l', 'o ' + PW, 'l', 'v 3', 't', 'r - 1', 'h', 'v 0', 't', 'v 9'])
check(a[0][1] == ['3'] and a[1][1] == ['0'], 'a wrong password opens nothing')
check(a[2][1] == ['0'] and a[3][1][0] == '4', 'the right one on a fresh computer finds the four backups')
check(tree(a[5][2]) == models[4] and tree(a[9][2]) == models[1], 'the newest and the oldest backup list what the home folder held')
nf = sum(1 for v in h.f.values() if v)
check(a[6][1] == ['0', str(nf), '0', '0', '0'] and tree(a[7][2]) == models[4], 'everything is put back: %d files, each byte for byte' % nf)
check(a[10][1] == ['8'], 'a backup that is not there is not looked at')
key = run(img, ['o ' + PW, 's'])[1][1][0]
a = run(img, ['k ' + key, 'l', 'k ' + '00' * 32])
check(a[0][1] == ['0'] and a[1][1][0] == '4' and a[2][1] == ['4'], 'the computer that made the drive opens it with the key it kept, and with no other')
other = image('other.img', 8)
a = run(other, ['o ' + PW, 'b'])
check(a[0][1] == ['2'] and a[1][1][0] == '10' and open(other, 'rb').read(1 << 20) != bytes(1 << 20), 'a drive that is no backup drive is not opened and not written to')
tiny = image('tiny.img', 1)
check(run(tiny, ['f %s %d' % (PW, COST)])[0][1] == ['9'], 'a drive too small for a backup is refused')

# ---------------------------------------------------------------- putting back into a home folder that has files
def home_now():
    """the home folder with one file changed, one gone, one new, a folder gone"""
    n = Home(); n.f = dict(h.f); n.c = h.again()
    n.write('/neo/Documents/letter.txt', 900, 50).remove('/neo/Documents/table.bin').write('/neo/mine.txt', 5, 51).remove('/neo/Documents/moved')
    n.write('/neo/film2.bin', 6000000, 52)
    return n
lost = sum(1 for p, v in h.f.items() if v and (p == '/neo/Documents/table.bin' or p.startswith('/neo/Documents/moved/')))
n = home_now(); a = run(img, n.take() + ['o ' + PW, 'v 3', 'r - 0', 'h'])
check(a[-2][1] == ['0', str(lost), str(nf - lost - 2), '2', '0'] and tree(a[-1][2]) == n.want(),
      'asked what putting back would do: %d files missing, 2 differ, and nothing is touched' % lost)
n = home_now(); a = run(img, n.take() + ['o ' + PW, 'v 3', 'r - 1', 'h'])
want = dict(n.want())
for p, v in models[4].items():
    if p not in want: want[p] = v
check(a[-2][1] == ['0', str(lost), str(nf - lost - 2), '2', '0'] and tree(a[-1][2]) == want, 'put back what is missing: the two files that differ stay as they are')
n = home_now(); a = run(img, n.take() + ['o ' + PW, 'v 3', 'r - 2', 'h'])
both = dict(want); both['/neo/Documents/letter (2).txt'] = models[4]['/neo/Documents/letter.txt']; both['/neo/film2 (2).bin'] = models[4]['/neo/film2.bin']
check(a[-2][1] == ['0', str(lost + 2), str(nf - lost - 2), '2', '0'] and tree(a[-1][2]) == both, 'keep both: the backup\'s version comes beside the file, with (2) in its name')
n = home_now(); a = run(img, n.take() + ['o ' + PW, 'v 3', 'r - 3', 'h'])
repl = dict(models[4]); repl['/neo/mine.txt'] = (5, sha(5, 51))
check(a[-2][1] == ['0', str(lost + 2), str(nf - lost - 2), '2', '0'] and tree(a[-1][2]) == repl, 'replace, when asked: the backup\'s version takes the file\'s place; a file the backup does not know stays')
n = home_now(); a = run(img, n.take() + ['o ' + PW, 'v 3', 'r /neo/Documents/moved 1', 'h', 'r /neo/Documents/letter.txt 3', 'h', 'r /neo/nothing 1'])
one = dict(n.want())
for p, v in models[4].items():
    if p.startswith('/neo/Documents/moved'): one[p] = v
ok = a[-5][1][:2] == ['0', '1'] and tree(a[-4][2]) == one
one['/neo/Documents/letter.txt'] = models[4]['/neo/Documents/letter.txt']
check(ok and a[-3][1] == ['0', '1', '0', '1', '0'] and tree(a[-2][2]) == one and a[-1][1] == ['-1'], 'one folder and one file are put back alone')
n = Home(); n.mkdir('/neo').write('/neo/Documents', 3, 60)
a = run(img, n.take() + ['o ' + PW, 'v 0', 'r /neo/Documents/letter.txt 3', 'h'])
check(a[-2][1][0] == '0' and a[-2][1][4] == '1' and tree(a[-1][2]) == n.want(), 'a file where a folder was: nothing is put into it and nothing replaced')
n = Home(); n.mkdir('/neo')
a = run(img, n.take() + ['o ' + PW, 'v 0', 'r /neo/film.bin 1', 'h'])
check(a[-2][1] == ['0', '1', '0', '0', '0'] and tree(a[-1][2]) == {'/neo': None, '/neo/film.bin': models[1]['/neo/film.bin']}, 'a file from the oldest backup, which the newest no longer has under that name')

# ---------------------------------------------------------------- a file that is written to while the backup reads it
shutil.copy(img, D + '/w.img')
seen = set()
for k in (range(1, 34, 3) if quick else range(1, 34)):
    n = Home(); n.f = dict(h.f); n.c = h.again()
    a = run(D + '/w.img', n.take() + ['o ' + PW, 'i %d /home/neo/film2.bin 6100000 77' % k, 'T 5000', 'b'])
    bb = a[-1][1]
    d = drive(D + '/w.img'); r = d.backups()[-1]; fs = d.files(r)      # the reader checks every file against its sum
    v = fs.get('/neo/film2.bin')
    is_old, is_new = v and v[:2] == (6000000, sha(6000000, 3)), v and v[:2] == (6100000, sha(6100000, 77))
    rest = {p: (x and x[:2]) for p, x in fs.items() if p != '/neo/film2.bin'} == {p: x for p, x in models[4].items() if p != '/neo/film2.bin'}
    if not (bb[0] == '0' and (is_old or is_new) and rest): check(False, 'a large file written to at step %d of a backup: %s' % (k, bb)); break
    seen.add('old' if is_old else 'new')
else:
    check(seen == {'old', 'new'}, 'a large file written to at any step of a backup is in it whole, as it was before or as it is after, never mixed')

# ---------------------------------------------------------------- damage
def flip(path, block, at=100):
    with open(path, 'r+b') as f:
        f.seek(block * 4096 + at); c = f.read(1); f.seek(block * 4096 + at); f.write(bytes([c[0] ^ 1]))
dm = D + '/dmg.img'; shutil.copy(img, dm)
d = drive(dm); recs = d.backups(); use = d.used_blocks()
# a block that only the film stands on: one of the largest run of blocks used by all four backups
m = d.blob(recs[3]['list_extents'], recs[3]['list_bytes'], 2); ne, nx = struct.unpack_from('<2Q', m, 8)
film = None
for e in range(ne):
    w = struct.unpack_from('<8Q', m, 64 + e * 128)
    if w[1] == 6000000: film = struct.unpack_from('<2Q', m, 64 + ne * 128 + (w[3] & 0xffffffff) * 16)
flip(dm, film[0] + 700)
n = Home(); n.mkdir('/neo').write('/neo/film2.bin', 9, 61)
a = run(dm, n.take() + ['o ' + PW, 'v 3', 'r /neo/film2.bin 3', 'h', 'r /neo/Documents 1', 'h'])
t2 = tree(a[-1][2])
check(a[-4][1] == ['0', '0', '0', '1', '1'] and tree(a[-3][2]) == n.want(), 'a file with a damaged block on the drive is not put back, and the file it was to replace stays')
check(a[-2][1][0] == '0' and a[-2][1][4] == '0' and all(t2.get(p) == v for p, v in models[4].items() if p.startswith('/neo/Documents')), 'the files beside it are put back')
try:
    d.files(recs[3]); check(False, 'the reference reader sees the damage too')
except backup_ref.Damaged:
    check(True, 'the reference reader sees the damage too')
shutil.copy(img, dm); d = drive(dm)
newer = max((0, 1), key=lambda c: d.head_copy(c)[0])
flip(dm, 8 + newer * 32)
a = run(dm, ['o ' + PW, 'l'])
check(a[0][1] == ['0'] and a[1][1][0] == '3', 'with the newer copy of the list of backups damaged, the older copy opens: three backups')
flip(dm, 8 + (1 - newer) * 32)
a = run(dm, ['o ' + PW, 'b'])
check(a[0][1] == ['4'] and a[1][1][0] == '10', 'with both copies damaged the drive is reported as damaged and not written to')
shutil.copy(img, dm); flip(dm, 0, 3)
check(run(dm, ['o ' + PW, 'l'])[1][1][0] == '4', 'with the first block damaged, its copy opens the drive')
for at in (20, 40, 50, 70, 90, 120):
    shutil.copy(img, dm); flip(dm, 0, at)
    r1 = run(dm, ['o ' + PW, 'l']); flip(dm, 1, at); r2 = run(dm, ['o ' + PW])
    if r1[1][1][0] != '4' or r2[0][1][0] not in '34': check(False, 'byte %d of the header changed: %s, in both copies: %s' % (at, r1, r2)); break
else:
    check(True, 'a header changed in any part opens by its copy; changed in both it does not open, even with the right password')

# ---------------------------------------------------------------- a full drive
img = image('full.img', 12)
h = Home().mkdir('/neo').write('/neo/stays.bin', 1500000, 1)
models, cmds, n_b = {}, ['f %s %d' % (PW, COST)], 0
rounds = 14
for i in range(rounds):
    h.write('/neo/changes.bin', 1200000, 1000 + i).write('/neo/small%d.txt' % i, 3000, 2000 + i)
    cmds += h.take() + ['T %d' % (1000 * (i + 1)), 'b']; models[i + 1] = h.want()
a = [x for x in run(img, cmds) if x[0] == 'b']
pruned = sum(int(x[1][3]) for x in a)
check(all(x[1][0] == '0' for x in a) and pruned > 0, '%d backups onto a drive with room for a few: all are made, %d older ones were given up' % (rounds, pruned))
got = whole(img, models, 'the full drive')
check(sorted(got) == list(range(rounds - len(got) + 1, rounds + 1)) and len(got) >= 3, 'the ones given up are the oldest: %s are left' % sorted(got))
d = drive(img); use = d.used_blocks()
free = int(a[-1][1][5])
check(free == d.blocks - 72 - len(use), 'the count of free blocks is what the reference reader counts: %d' % free)
before = open(img, 'rb').read()
h.write('/neo/huge.bin', 13 << 20, 5)
a = run(img, h.again() + ['o ' + PW, 'T 99000', 'b', 'l'])
check(a[-2][1][0] == '5' and a[-2][1][3] == '0' and a[-1][1][0] == str(len(got)) and open(img, 'rb').read() == before,
      'a file larger than the drive: no room, said so, and not one byte of the drive is changed')
h.remove('/neo/huge.bin'); h.write('/neo/big.bin', 7 << 20, 6)
a = run(img, h.again() + ['o ' + PW, 'T 99000', 'b', 'l'])
models[rounds + 1] = h.want()
check(a[-2][1][0] == '0' and int(a[-2][1][3]) >= 5, 'a large new file: %s older backups are given up for it, and it is made' % a[-2][1][3])
left = sorted(whole(img, models, 'after that'))
h.write('/neo/big.bin', 9 << 20, 7)
before = open(img, 'rb').read()
a = run(img, h.again() + ['o ' + PW, 'T 99500', 'b', 'l'])
got = whole(img, models, 'when the newest backup alone leaves no room for the next')
check(a[-2][1][0] == '5' and sorted(got) == left and open(img, 'rb').read() == before, 'then there is no room, and no older backup is given up for nothing')

# ---------------------------------------------------------------- the drive pulled out at any write
def cuts(base, h0, change, models0, label, step=1):
    """base: an image; change: what happens in the home folder; then a backup with the drive gone at write k, for every k"""
    n = Home(); n.f = dict(h0.f); n.c = h0.again(); change(n)
    pre = n.take() + ['o ' + PW, 'T 500000']
    shutil.copy(base, D + '/cut.img')
    a = run(D + '/cut.img', pre + ['q', 'b', 'q'])
    writes = int(a[-1][1][0]) - int(a[-3][1][0]); assert a[-2][1][0] == '0', a[-2]
    new_id = max(models0) + 1
    m = dict(models0); m[new_id] = n.want()
    kinds, bad = set(), 0
    ks = list(range(1, writes + 1, step)) + [writes]
    for k in ks:
        shutil.copy(base, D + '/cut.img')
        a = run(D + '/cut.img', pre + ['x %d' % k, 'b'])
        if a[-1][1][0] == '0': bad += 1; print('  write %d of %d: the backup says it was made' % (k, writes)); continue
        try:
            got, recs = read_all(D + '/cut.img')
        except backup_ref.Damaged as e:
            bad += 1; print('  write %d of %d: %s' % (k, writes, e)); continue
        if any(i not in m or got[i] != m[i] for i in got) or not got or max(got) < max(models0):
            bad += 1; print('  write %d of %d: left %s' % (k, writes, sorted(got))); continue
        kinds.add((len(got), new_id in got))
        # and the drive goes on being a backup drive
        if k % 4 == 1 or k == writes:
            a = run(D + '/cut.img', pre + ['T 600000', 'b'])
            m2 = dict(m); m2[max(got) + 1] = n.want()
            try:
                g2 = read_all(D + '/cut.img')[0]
            except backup_ref.Damaged as e:
                g2 = {0: str(e)}
            if a[-1][1][0] != '0' or any(i not in m2 or g2[i] != m2[i] for i in g2) or max(g2) != max(got) + 1:
                bad += 1; print('  write %d of %d: the backup after it: %s, left %s' % (k, writes, a[-1][1], sorted(g2)))
    check(bad == 0, '%s: the drive pulled out at each of %d writes (%d tried): the newest finished backup and every other one left are whole, and the next backup works' % (label, writes, len(ks)))
    return kinds

img = image('cutbase.img', 16)
h = Home().mkdir('/neo').mkdir('/neo/Documents').write('/neo/a.bin', 400000, 1).write('/neo/Documents/b.txt', 5000, 2).write('/neo/c.bin', 4300000, 3)
models = {1: h.want()}
cmds = ['f %s %d' % (PW, COST)] + h.take() + ['T 1000', 'b']
h.write('/neo/Documents/b.txt', 6000, 4); models[2] = h.want(); cmds += h.take() + ['T 2000', 'b']
run(img, cmds)
def change(n): n.write('/neo/a.bin', 500000, 9).write('/neo/Documents/new.txt', 100, 10).write('/neo/c.bin', 4400000, 11)
kinds = cuts(img, h, change, models, 'a backup', 3 if quick else 1)
check(kinds == {(2, False)}, 'until the last write is done the new backup does not exist, and the two before it do')

# the same where the backup has to give up an old one to find room
img = image('cutfull.img', 12)
h = Home().mkdir('/neo').write('/neo/stays.bin', 1500000, 1)
models, cmds = {}, ['f %s %d' % (PW, COST)]
for i in range(10):
    h.write('/neo/changes.bin', 1200000, 1000 + i); cmds += h.take() + ['T %d' % (1000 * (i + 1)), 'b']; models[i + 1] = h.want()
run(img, cmds)
left = sorted(read_all(img)[0])
def change(n): n.write('/neo/changes.bin', 2500000, 3000)
kinds = cuts(img, h, change, models, 'a backup that gives up old ones', 3 if quick else 1)
check(len(kinds) > 1 and all(not new for _, new in kinds), 'there the older backups go one at a time, each given up whole before its room is used: %s left at some point' % sorted(k for k, _ in kinds))

# pulled out while the drive is being made a backup drive: it is no backup drive yet, or an empty one, and can be made one again
img = image('cutfmt.img', 24)
ok = True
for k in list(range(1, 136, 9)) + [134, 135, 136, 137, 138, 139]:
    shutil.copy(D + '/a.img', img)
    with open(img, 'r+b') as f: f.truncate(24 << 20)
    a = run(img, ['x %d' % k, 'f %s %d' % (PW, COST)])
    b = run(img, ['o ' + PW, 'l'])
    if a[1][1] != ['1'] or b[0][1][0] not in '0234' or (b[0][1][0] == '0' and b[1][1][0] != '0'): ok = False; print('  write', k, a, b)
    c = run(img, ['f %s %d' % (PW, COST), 'l'])
    if c[0][1] != ['0'] or c[1][1][0] != '0': ok = False; print('  write', k, 'again', c)
check(ok, 'pulled out while a drive is being made a backup drive: never a drive that opens with old backups on it, and it can be made one again')

print('backup: all passed' if not fails else f'backup: {fails} failed'); sys.exit(1 if fails else 0)
