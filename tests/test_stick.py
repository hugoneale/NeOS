#!/usr/bin/env python3
"""The reader of FAT and exFAT volumes (pkg/usbdrive/a_fat.p), as a Linux program (tools/build_stickhost.sh), against drive
images made by other people's tools: mkfs.fat and mtools for FAT12, FAT16 and FAT32, mkfs.exfat for exFAT (filled by
tests/exfat_make.py, then checked by fsck.exfat and read back by The Sleuth Kit before NeOS sees it).
  good images    every folder and file is found under its name, with its size and every byte (a sum over the contents): long
                 names, names in other alphabets, short names in small letters, hidden files left out, empty files and folders,
                 files in scattered clusters, folders of several clusters, sectors of 512 and 4096 bytes, the volume as the
                 whole drive, in an old-style partition and in a GUID partition
  damaged images chains of clusters that run in a circle or off the end, sizes that are lies, a boot sector that does not add
                 up, names that are too long, a drive cut short, and several hundred images with bytes changed at random in the
                 part that describes the volume: the reader ends by itself each time, says what it could not read, and never
                 reads outside the image (P-Type would stop it: that is a failure here)
Run: python3 tests/test_stick.py [--quick]"""
import os, random, shutil, struct, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
import exfat_make
QUICK = '--quick' in sys.argv
W = os.path.join(ROOT, 'build', 'sticktest'); shutil.rmtree(W, ignore_errors=True); os.makedirs(W)
HOST = os.path.join(ROOT, 'build', 'stick-host')
ENV = dict(os.environ, LANG='C.UTF-8', LC_ALL='C.UTF-8', MTOOLS_SKIP_CHECK='1')
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def sh(*a, **kw): return subprocess.run(a, env=ENV, capture_output=True, **kw)
def need(tool):
    if not shutil.which(tool): sys.exit('test_stick: %s is missing (apt-get install dosfstools mtools exfatprogs sleuthkit gdisk)' % tool)
for t in ('mkfs.fat', 'mcopy', 'mkfs.exfat', 'fsck.exfat', 'fls', 'icat', 'sgdisk'): need(t)
subprocess.run(['tools/build_stickhost.sh'], check=True, stdout=subprocess.DEVNULL)

def fnv(d):
    h = 0xcbf29ce484222325
    for b in d: h = ((h ^ b) * 0x100000001b3) & 0xffffffffffffffff
    return '%016x' % h
def cut(name, room=80):
    """a name as the reader keeps it: whole characters, 80 bytes at most"""
    out = b''
    for ch in name:
        e = ch.encode()
        if len(out) + len(e) > room: break
        out += e
    return out.decode()

R = random.Random(7)
LONG = 'A very long name that goes on and on, far past what a short name could ever hold, and then some more words.txt'
def tree(big=60000, many=40):
    t = {'hello.txt': b'Hello from a stick\n', 'EMPTY.DAT': b'', 'Song One.mp3': R.randbytes(big),
         'photos/IMG_0001.JPG': R.randbytes(big // 3), 'photos/holiday 2026/beach at noon.jpeg': R.randbytes(5000),
         'photos/holiday 2026/deeper/and deeper/last.txt': b'deep\n', 'empty folder': None,
         'Über café – 写真.txt': 'früh\n'.encode(), LONG: b'long\n', 'film.MP4': R.randbytes(big * 2 + 123)}
    for i in range(many): t['many/file %03d.bin' % i] = R.randbytes(17 * i)
    return t
def expected(t):
    out = set()
    for path, v in t.items():
        parts = [cut(p) for p in path.split('/')]
        for i in range(1, len(parts) + (v is None)): out.add('D /' + '/'.join(parts[:i]))
        if v is not None:
            data, valid = v if isinstance(v, tuple) else (v, len(v))
            data = data[:valid] + bytes(len(data) - valid)
            out.add('F /%s %d %s' % ('/'.join(parts), len(data), fnv(data)))
    return out
def run(img, timeout=20):
    """what the reader says about an image: (ended by itself, lines)"""
    try:
        r = subprocess.run([HOST], stdin=open(img, 'rb'), capture_output=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return False, ['(did not end)']
    return r.returncode == 0, r.stdout.decode('utf-8', 'replace').splitlines()

def partition(img, mib, how):
    """an empty image with one partition from 1 MiB on; the offset of the volume in bytes"""
    with open(img, 'wb') as f: f.truncate(mib << 20)
    if how == 'mbr':
        e = struct.pack('<BBBBBBBBII', 0, 0, 0, 0, 0x0c, 0, 0, 0, 2048, (mib << 11) - 2048)
        with open(img, 'r+b') as f: f.seek(446); f.write(e.ljust(64, b'\0') + b'\x55\xaa')
    else:
        r = sh('sgdisk', '-n', '1:2048:0', '-t', '1:0700', img); assert r.returncode == 0, r.stderr
    return 2048 * 512
def fat_image(name, bits, mib, t, sector=512, cluster=None, part=None):
    img = os.path.join(W, name + '.img'); off = 0
    if part: off = partition(img, mib, part)
    else:
        with open(img, 'wb') as f: f.truncate(mib << 20)
    a = ['mkfs.fat', '-F', str(bits), '-S', str(sector), '-n', 'NEOSTEST']
    if cluster: a += ['-s', str(cluster)]
    if off: a += ['--offset', str(off // 512)]
    r = sh(*a, img, *([str(((mib << 20) - off) // 1024)] if off else [])); assert r.returncode == 0, r.stderr.decode()
    at = img + ('@@%d' % off if off else '')
    src = os.path.join(W, name + '.src'); os.makedirs(src)
    for path, v in t.items():
        p = os.path.join(src, path)
        if v is None: os.makedirs(p, exist_ok=True); continue
        os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(v)
    # scatter: fill, take every second filler away, then copy the real files into the holes
    fill = os.path.join(W, 'fill.bin'); open(fill, 'wb').write(bytes(3000))
    for i in range(24): sh('mcopy', '-i', at, fill, '::F%02d.TMP' % i)
    for i in range(0, 24, 2): sh('mdel', '-i', at, '::F%02d.TMP' % i)
    for top in sorted(os.listdir(src)):
        r = sh('mcopy', '-s', '-i', at, os.path.join(src, top), '::'); assert r.returncode == 0, r.stderr.decode()
    for i in range(1, 24, 2): sh('mdel', '-i', at, '::F%02d.TMP' % i)
    # a hidden file is not listed, and neither is the volume's own name
    sh('mcopy', '-i', at, fill, '::SECRET.SYS'); sh('mattrib', '-i', at, '+h', '::SECRET.SYS')
    return img
def exfat_image(name, mib, t, cluster=None, part=None):
    img = os.path.join(W, name + '.img'); off = 0
    if part:
        off = partition(img, mib, part)
        # mkfs.exfat has no offset: make the volume alone and put it in its place
        vol = img + '.vol'
        with open(vol, 'wb') as f: f.truncate((mib << 20) - off - (1 << 20))
    else:
        vol = img
        with open(vol, 'wb') as f: f.truncate(mib << 20)
    a = ['mkfs.exfat', '-L', 'NEOSTEST'] + (['-c', cluster] if cluster else [])
    r = sh(*a, vol); assert r.returncode == 0, r.stderr.decode()
    exfat_make.fill(vol, t)
    r = sh('fsck.exfat', '-n', vol)
    check(r.returncode == 0, '%s: fsck.exfat finds the volume the test made in order' % name)
    # The Sleuth Kit reads the same folders and files out of it
    r = sh('fls', '-r', '-p', '-f', 'exfat', vol)
    seen = {}
    for l in r.stdout.decode().splitlines():
        a, _, path = l.partition('\t')
        if '*' not in a and not path.startswith('$'): seen[path] = (a[0], a.split()[1].rstrip(':'))
    same = r.returncode == 0
    for path, v in t.items():
        if path not in seen: same = False; continue
        if v is None: same = same and seen[path][0] == 'd'; continue
        data, valid = v if isinstance(v, tuple) else (v, len(v))
        got = sh('icat', '-f', 'exfat', vol, seen[path][1]).stdout
        same = same and seen[path][0] == 'r' and len(got) == len(data) and got[:valid] == data[:valid]
    check(same, '%s: The Sleuth Kit reads the same %d folders and files out of it' % (name, len(t)))
    if part:
        with open(img, 'r+b') as f: f.seek(off); f.write(open(vol, 'rb').read())
        os.remove(vol)
    return img

def good(name, img, t, kind):
    ok, lines = run(img)
    want = expected(t)
    got = set(l for l in lines if l[:1] in 'DF')
    other = [l for l in lines if l[:1] not in 'DFV']
    miss, extra = sorted(want - got), sorted(got - want)
    check(ok and lines[:1] == ['V %d' % kind], '%s: opened as %s' % (name, ['nothing', 'FAT12', 'FAT16', 'FAT32', 'exFAT'][kind]) + ('' if ok else ' (the reader stopped)'))
    check(not miss and not extra and not other, '%s: all %d folders and files found, every byte right' % (name, len(want))
          + ('' if not (miss or extra or other) else ': missing %s, not expected %s, said %s' % (miss[:3], extra[:3], other[:3])))

# ---------------------------------------------------------------- good images
IMGS = {}
t = tree(big=20000, many=20); IMGS['fat12'] = (fat_image('fat12', 12, 2, t), t, 1)
t = tree(); IMGS['fat16'] = (fat_image('fat16', 16, 16, t), t, 2)
t = tree(); IMGS['fat32'] = (fat_image('fat32', 32, 40, t, cluster=1), t, 3)
t = tree(many=240); IMGS['fat32-mbr'] = (fat_image('fat32-mbr', 32, 66, t, cluster=2, part='mbr'), t, 3)
t = tree(); IMGS['fat16-gpt'] = (fat_image('fat16-gpt', 16, 20, t, part='gpt'), t, 2)
t = tree(); IMGS['fat32-4k'] = (fat_image('fat32-4k', 32, 80, t, sector=4096, cluster=1), t, 3)
xt = lambda: dict(tree(many=120), **{'half written.bin': (R.randbytes(30000), 9000), 'never written.bin': (bytes(5000), 0)})
t = xt(); IMGS['exfat'] = (exfat_image('exfat', 8, t, cluster='512'), t, 4)
t = xt(); IMGS['exfat-32k'] = (exfat_image('exfat-32k', 24, t, cluster='32K'), t, 4)
t = xt(); IMGS['exfat-mbr'] = (exfat_image('exfat-mbr', 12, t, cluster='4K', part='mbr'), t, 4)
t = xt(); IMGS['exfat-gpt'] = (exfat_image('exfat-gpt', 24, t, part='gpt'), t, 4)
for name, (img, t, kind) in IMGS.items(): good(name, img, t, kind)

# a drive NeOS does not read is said to be none, and one with nothing on it too
blank = os.path.join(W, 'blank.img'); open(blank, 'wb').write(bytes(1 << 20))
check(run(blank) == (True, ['V 0']), 'an empty drive: no volume')
noise = os.path.join(W, 'noise.img'); open(noise, 'wb').write(R.randbytes(1 << 20))
check(run(noise) == (True, ['V 0']), 'a drive of random bytes: no volume')
tiny = os.path.join(W, 'tiny.img'); open(tiny, 'wb').write(b'\xeb' * 100)
check(run(tiny) == (True, ['V 0']), 'a drive smaller than a sector: no volume')
ext = os.path.join(W, 'ext4.img')
with open(ext, 'wb') as f: f.truncate(8 << 20)
if shutil.which('mkfs.ext4'):
    sh('mkfs.ext4', '-q', ext); check(run(ext) == (True, ['V 0']), 'a Linux volume (ext4): no volume NeOS reads')

# ---------------------------------------------------------------- damaged images
def damaged(name, src, change, expect=None):
    """a copy of image src with change(bytearray) applied: the reader ends by itself, and expect(lines) holds"""
    d = bytearray(open(IMGS[src][0], 'rb').read()); change(d)
    img = os.path.join(W, 'bad.img'); open(img, 'wb').write(d)
    ok, lines = run(img)
    good_lines = all(len(l) < 1100 for l in lines) and len(lines) < 200000
    check(ok and good_lines and (expect is None or expect(lines)), name + ('' if ok else ' (the reader stopped or did not end)')
          + ('' if not ok or expect is None or expect(lines) else ': it said %s' % lines[:4]))
def put(off, fmt, *v):
    return lambda d: struct.pack_into(fmt, d, off, *v)
novol = lambda l: l == ['V 0']
has_e = lambda l: any(x.startswith('E ') for x in l)

# the boot sector of a FAT volume
damaged('FAT: 0 bytes in a sector: not opened', 'fat16', put(11, '<H', 0), novol)
damaged('FAT: 513 bytes in a sector: not opened', 'fat16', put(11, '<H', 513), novol)
damaged('FAT: 0 sectors in a cluster: not opened', 'fat16', put(13, 'B', 0), novol)
damaged('FAT: 3 sectors in a cluster: not opened', 'fat16', put(13, 'B', 3), novol)
damaged('FAT: no table of clusters: not opened', 'fat16', put(16, 'B', 0), novol)
damaged('FAT: a table of 0 sectors: not opened', 'fat16', put(22, '<H', 0), novol)
damaged('FAT: a table too small for its clusters: not opened', 'fat16', put(22, '<H', 1), novol)
damaged('FAT: more sectors than the drive has: not opened', 'fat16', lambda d: (put(19, '<H', 0)(d), put(32, '<I', 0x7fffffff)(d)), novol)
damaged('FAT: reserved sectors past the end: not opened', 'fat16', put(14, '<H', 0xffff), novol)
damaged('FAT32: the root folder at a cluster that is not there: not opened', 'fat32', put(44, '<I', 0x0ffffff0), novol)
damaged('FAT32: the root folder at cluster 0: not opened', 'fat32', put(44, '<I', 0), novol)
damaged('a drive cut short in the middle of the volume: not opened', 'fat32', lambda d: d.__delitem__(slice(len(d) // 2, None)), novol)

def fat_geo(d):
    bps, spc, rsvd, nf, rootent = struct.unpack_from('<HBHBH', d, 11)
    fatsz = struct.unpack_from('<H', d, 22)[0] or struct.unpack_from('<I', d, 36)[0]
    return bps, spc, rsvd, nf, rootent, fatsz
def fat16_all(v):
    def f(d):
        bps, spc, rsvd, nf, rootent, fatsz = fat_geo(d)
        for c in range(2, fatsz * bps // 2): struct.pack_into('<H', d, rsvd * bps + c * 2, v(c))
    return f
def fat32_all(v):
    def f(d):
        bps, spc, rsvd, nf, rootent, fatsz = fat_geo(d)
        for c in range(2, min(fatsz * bps // 4, 90000)): struct.pack_into('<I', d, rsvd * bps + c * 4, v(c))
    return f
only_ef = lambda l: l[0][0] == 'V' and l[0] != 'V 0'
damaged('FAT16: every cluster points at itself: nothing runs for ever', 'fat16', fat16_all(lambda c: c), only_ef)
damaged('FAT16: every cluster points at cluster 2', 'fat16', fat16_all(lambda c: 2), only_ef)
damaged('FAT16: every cluster points past the end of the volume', 'fat16', fat16_all(lambda c: 0xffe0), lambda l: only_ef(l) and has_e(l))
damaged('FAT16: every cluster is the last one: files cut short are said to be damaged', 'fat16', fat16_all(lambda c: 0xffff), lambda l: only_ef(l) and has_e(l))
damaged('FAT16: every cluster is free', 'fat16', fat16_all(lambda c: 0), lambda l: only_ef(l) and has_e(l))
damaged('FAT32: every cluster points at the one before it', 'fat32', fat32_all(lambda c: max(2, c - 1)), only_ef)
damaged('FAT32: every cluster points at itself, the root folder too: it ends', 'fat32', fat32_all(lambda c: c), only_ef)
damaged('FAT32: every cluster is marked bad', 'fat32', fat32_all(lambda c: 0x0ffffff7), only_ef)

def fat_root(d):
    bps, spc, rsvd, nf, rootent, fatsz = fat_geo(d)
    return (rsvd + nf * fatsz) * bps
def each_entry(change):
    """change(d, o) for every used short entry of the root folder of a FAT12 or FAT16 image"""
    def f(d):
        r = fat_root(d)
        for o in range(r, r + 512 * 8, 32):
            if d[o] not in (0, 0xe5) and d[o + 11] & 0x3f != 0x0f: change(d, o)
    return f
damaged('FAT16: every file says it is 4 GiB long: each ends as damaged where its clusters end', 'fat16',
        each_entry(lambda d, o: struct.pack_into('<I', d, o + 28, 0xffffffff)), lambda l: only_ef(l) and has_e(l))
damaged('FAT16: every entry starts at cluster 0xfff0', 'fat16', each_entry(lambda d, o: struct.pack_into('<H', d, o + 26, 0xfff0)), only_ef)
damaged('FAT16: every entry starts at cluster 1', 'fat16', each_entry(lambda d, o: struct.pack_into('<H', d, o + 26, 1)), only_ef)
damaged('FAT16: every entry is a folder that starts where the root folder\'s first entry does (folders inside themselves)', 'fat16',
        each_entry(lambda d, o: (struct.pack_into('B', d, o + 11, 0x10), struct.pack_into('<H', d, o + 26, 2))), only_ef)
def lfn_lies(d):
    r = fat_root(d)
    for o in range(r, r + 512 * 8, 32):
        if d[o + 11] & 0x3f == 0x0f: d[o] = 0x40 | 0x3f       # "part 63 of the name, and the last"
damaged('FAT16: long names that claim 63 parts: the short names are shown', 'fat16', lfn_lies, only_ef)
def lfn_sum(d):
    r = fat_root(d)
    for o in range(r, r + 512 * 8, 32):
        if d[o + 11] & 0x3f == 0x0f: d[o + 13] ^= 0x55
damaged('FAT16: long names that do not belong to their short names: the short names are shown', 'fat16', lfn_sum,
        lambda l: only_ef(l) and not any('very long name' in x for x in l) and any('AVERYL~1' in x.upper() for x in l))
damaged('FAT16: a root folder with no end mark, full of the same entry', 'fat16',
        lambda d: [d.__setitem__(slice(o, o + 32), b'SAME    TXT\x20' + bytes(14) + struct.pack('<HI', 3, 10)) for o in range(fat_root(d), fat_root(d) + 512 * 32, 32)], only_ef)

# exFAT
damaged('exFAT: sectors of 2 bytes: not opened', 'exfat', put(108, 'B', 1), novol)
damaged('exFAT: sectors of 2^40 bytes: not opened', 'exfat', put(108, 'B', 40), novol)
damaged('exFAT: clusters of 2^200 sectors: not opened', 'exfat', put(109, 'B', 200), novol)
damaged('exFAT: a volume longer than the drive: not opened', 'exfat', put(72, '<Q', 1 << 60), novol)
damaged('exFAT: a volume of 2^64 - 1 sectors: not opened', 'exfat', put(72, '<Q', (1 << 64) - 1), novol)
damaged('exFAT: more clusters than fit: not opened', 'exfat', put(92, '<I', 0xffffffff), novol)
damaged('exFAT: the table of clusters past the end: not opened', 'exfat', put(80, '<I', 0xfffffff0), novol)
damaged('exFAT: the table of clusters too short: not opened', 'exfat', put(84, '<I', 1), novol)
damaged('exFAT: clusters start past the end: not opened', 'exfat', put(88, '<I', 0xfffffff0), novol)
damaged('exFAT: the root folder at cluster 1: not opened', 'exfat', put(96, '<I', 1), novol)
damaged('exFAT: no table of clusters: not opened', 'exfat', put(110, 'B', 0), novol)
def x_geo(d):
    fat_off, fat_len, heap, nclus, root = struct.unpack_from('<IIIII', d, 80)
    return fat_off << d[108], heap << d[108], (1 << d[108]) << d[109], nclus, root
def x_fat_all(v):
    def f(d):
        fat, heap, cl, nclus, root = x_geo(d)
        for c in range(2, nclus + 2): struct.pack_into('<I', d, fat + c * 4, v(c))
    return f
damaged('exFAT: every cluster points at itself', 'exfat', x_fat_all(lambda c: c), only_ef)
damaged('exFAT: every cluster points past the end', 'exfat', x_fat_all(lambda c: 0xfffffff0), only_ef)
damaged('exFAT: every cluster is free', 'exfat', x_fat_all(lambda c: 0), only_ef)
def x_entries(change):
    """change(d, o) for every slot in use of the root folder's first clusters"""
    def f(d):
        fat, heap, cl, nclus, root = x_geo(d)
        r = heap + (root - 2) * cl
        for o in range(r, r + min(cl * 2, 8192), 32):
            if d[o] & 0x80: change(d, o)
    return f
def x_resum(d):
    """put the sums of the root folder's sets right again, so that only the lie inside is tested"""
    fat, heap, cl, nclus, root = x_geo(d)
    r = heap + (root - 2) * cl; o = r
    while o < r + min(cl * 2, 8192):
        if d[o] == 0x85:
            n = (d[o + 1] + 1) * 32
            struct.pack_into('<H', d, o + 2, exfat_make.csum16(d[o:o + n], (2, 3))); o += n
        else: o += 32
def x_lie(change):
    return lambda d: (x_entries(change)(d), x_resum(d))
damaged('exFAT: a changed byte in every set: sets that do not add up are left out', 'exfat',
        x_entries(lambda d, o: d.__setitem__(o + 6, d[o + 6] ^ 1) if d[o] == 0x85 else None),
        lambda l: only_ef(l) and not any(x.startswith('F /hello.txt') for x in l))
damaged('exFAT: every set says 255 slots follow', 'exfat', x_entries(lambda d, o: d.__setitem__(o + 1, 255) if d[o] == 0x85 else None), only_ef)
damaged('exFAT: names of 255 letters in sets of three slots (sums right)', 'exfat', x_lie(lambda d, o: d.__setitem__(o + 3, 255) if d[o] == 0xc0 else None), only_ef)
damaged('exFAT: every file is 2^63 bytes long (sums right)', 'exfat', x_lie(lambda d, o: struct.pack_into('<Q', d, o + 24, 1 << 63) if d[o] == 0xc0 else None), only_ef)
damaged('exFAT: every file is 1 GiB long and in one piece (sums right): each ends as damaged at the end of the volume', 'exfat',
        x_lie(lambda d, o: (struct.pack_into('<Q', d, o + 24, 1 << 30), d.__setitem__(o + 1, 3), struct.pack_into('<Q', d, o + 8, 1 << 30)) if d[o] == 0xc0 else None),
        lambda l: only_ef(l) and has_e(l))
damaged('exFAT: every entry starts at cluster 0xfffffff0 (sums right)', 'exfat', x_lie(lambda d, o: struct.pack_into('<I', d, o + 20, 0xfffffff0) if d[o] == 0xc0 else None), only_ef)
damaged('exFAT: every entry is a folder that is the root folder (sums right): the walk ends', 'exfat',
        x_lie(lambda d, o: struct.pack_into('<H', d, o + 4, 0x10) if d[o] == 0x85 else struct.pack_into('<I', d, o + 20, x_geo(d)[4]) if d[o] == 0xc0 else None), only_ef)

# partition tables
damaged('a partition that starts past the end of the drive: no volume', 'fat32-mbr', put(446 + 8, '<I', 0xfffffff0), novol)
damaged('four partitions that all point at the table itself: no volume', 'fat32-mbr',
        lambda d: d.__setitem__(slice(446, 510), struct.pack('<BBBBBBBBII', 0, 0, 0, 0, 0x0c, 0, 0, 0, 0, 100) * 4), novol)
damaged('a GUID table that says it has 4 billion partitions of 1 byte: no volume', 'fat16-gpt', lambda d: struct.pack_into('<II', d, 512 + 80, 0xffffffff, 1), novol)
damaged('a GUID table kept past the end of the drive: no volume', 'fat16-gpt', put(512 + 72, '<Q', 1 << 62), novol)
damaged('a GUID table whose partitions all start past the end: no volume', 'fat16-gpt',
        lambda d: [struct.pack_into('<Q', d, 1024 + i * 128 + 32, (1 << 63) + i) for i in range(32)], novol)

# bytes changed at random in the part that describes the volume: boot sector, table of clusters, first folders
def meta_span(src):
    d = open(IMGS[src][0], 'rb').read(4096 * 300)
    return len(d)
N = 40 if QUICK else 250
for src in ('fat12', 'fat16', 'fat32', 'fat16-gpt', 'exfat', 'exfat-mbr'):
    base = bytearray(open(IMGS[src][0], 'rb').read())
    off = 1 << 20 if ('mbr' in src or 'gpt' in src) else 0
    kind = IMGS[src][2]
    if kind == 4:
        fat, heap, cl, nclus, root = x_geo(base[off:off + 512])
        spans = [(off, 512), (off + fat, 4096), (off + heap + (root - 2) * cl, 4096), (off + heap, 16384)]
    else:
        bps, spc, rsvd, nf, rootent, fatsz = fat_geo(base[off:off + 512])
        rootoff = (rsvd + nf * fatsz) * bps
        spans = [(off, 90), (off + rsvd * bps, 4096), (off + rootoff, 8192), (off + rootoff + rootent * 32, 16384)]
    if off: spans.append((0, 2048))
    rr = random.Random(hash(src) & 0xffff if False else len(src) * 1000 + kind)
    ended = 0; opened = 0
    for it in range(N):
        d = bytearray(base)
        for k in range(rr.choice((1, 1, 2, 4, 16, 64))):
            a, n = rr.choice(spans); o = a + rr.randrange(n)
            how = rr.randrange(4)
            if how == 0: d[o] = rr.randrange(256)
            elif how == 1: d[o] ^= 1 << rr.randrange(8)
            elif how == 2: d[o:o + 4] = struct.pack('<I', rr.choice((0, 1, 2, 0xffffffff, 0x7fffffff, 0xfffffff7, rr.randrange(1 << 32))))
            else: d[o:o + rr.randrange(1, 64)] = bytes(rr.randrange(1, 64))[:max(0, len(d) - o)]
        d = d[:len(base)]
        img = os.path.join(W, 'bad.img'); open(img, 'wb').write(d)
        ok, lines = run(img)
        if not ok:
            keep = os.path.join(W, 'failed-%s-%d.img' % (src, it)); shutil.copy(img, keep)
            print('  %s, image %d: the reader stopped or did not end; kept as %s' % (src, it, keep))
        ended += ok; opened += lines[:1] not in ([], ['V 0'])
    check(ended == N, '%s: %d images with bytes changed at random, the reader ended by itself on %d (%d still opened as a volume)' % (src, N, ended, opened))


# ---------------------------------------------------------------- the app, in the simulator
# the same files, chosen and copied with the keys: what is in the home folder afterwards is what was on the stick
sys.path.insert(0, os.path.join(ROOT, 'tools'))
from shotlib import Sc
import shot
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
STICK = '/tmp/neos-sim.stick'
LATIN = 'AAAAAAACEEEEIIIIDNOOOOOxOUUUUYTsaaaaaaaceeeeiiiidnooooo-ouuuuyty'
def plain(name):
    out = ''
    for ch in cut(name):
        u = ord(ch)
        out += ch if 32 <= u < 127 else LATIN[u - 0xc0] if 0xc0 <= u < 0x100 else '-' if 0x2010 <= u <= 0x2015 else '_'
    return out
def saved(name):
    """the name a file gets in NeOS: 31 letters at most, its ending kept"""
    n = plain(name)
    if len(n) <= 31: return n
    at = next((len(n) - k for k in range(1, 9) if n[len(n) - k] == '.'), len(n))
    return n[:31 - (len(n) - at)] + n[at:]
def copied(t, into):
    out = set()
    for l in expected(t):
        what, rest = l[0], l[2:]
        path, tail = (rest, '') if what == 'D' else (rest.rsplit(' ', 2)[0], ' ' + ' '.join(rest.rsplit(' ', 2)[1:]))
        out.add('%s /home/neo/%s/%s%s' % (what, into, '/'.join(saved(p) for p in path[1:].split('/')), tail))
    return out
def sim(sc, img):
    if os.path.exists(STICK): os.remove(STICK)
    if img: shutil.copy(img, STICK)
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + sc.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    if os.path.exists(STICK): os.remove(STICK)
    err = p.stderr.decode('utf-8', 'replace').splitlines()
    tree = [l for l in err if l[:7] in ('D /home', 'F /home')]
    return p.returncode, tree, [l for l in err if l not in tree]
def cell(s, k, v): return s.check(11, 2 * 128 + k, v)
app = lambda: Sc().app('usb').t(20)
PHASE, NSEL, DEST, NOTE, OK, HAD, BAD, LEFT = 0, 5, 6, 7, 8, 9, 10, 11
def x(s): s.c.append('I'); return s
rc, tree0, err = sim(x(app()), None)
check(rc == 0 and tree0, 'the app opens without a stick, and says to plug one in' + ('' if rc == 0 else ': %s' % err[-2:]))
tree0 = set(tree0)
for name in ('fat12', 'fat16', 'exfat', 'exfat-mbr'):
    img, t, kind = IMGS[name]
    nf = sum(v is not None for v in t.values())
    # Ctrl+A chooses all, 5 is Downloads, Ctrl+C copies
    s = app(); cell(s, PHASE, 1).key(97, 4).key(53).key(99, 4).t(120)
    cell(cell(cell(cell(cell(s, PHASE, 1), NOTE, 1), OK, nf), BAD, 0), LEFT, 0)
    rc, tree, err = sim(x(s), img)
    got, want = set(tree) - tree0, copied(t, 'Downloads')
    check(rc == 0 and got == want, '%s: all chosen and copied to Downloads: %d folders and files, every byte right' % (name, len(want))
          + ('' if rc == 0 and got == want else ': %s missing %s extra %s' % (err[-2:], sorted(want - got)[:3], sorted(got - want)[:3])))
img, t, kind = IMGS['exfat-mbr']
plainn = sum(v is not None and all(plain(p) == saved(p) == p for p in k.split('/')[-1:]) for k, v in t.items()); nf = sum(v is not None for v in t.values())
s = app().key(97, 4).key(53).key(99, 4).t(120).key(97, 4).key(99, 4).t(120)
cell(cell(cell(s, NOTE, 1), HAD, plainn), OK, nf - plainn)
rc, tree, err = sim(x(s), img)
check(rc == 0, 'copied a second time: the %d files that are there already are not copied again, the %d whose names had to change are kept beside the first' % (plainn, nf - plainn) + ('' if rc == 0 else ': %s' % err[-2:]))
check(copied(t, 'Downloads') <= set(tree), 'and nothing that was there was replaced')
# the folder photos: third in the list; Enter opens it, Backspace goes up again
s = app().key(203).key(203); cell(s, 3, 2).key(13); cell(s, 21, 1).key(8); cell(s, 21, 0)
rc, tree, err = sim(s, img); check(rc == 0, 'arrows move, Enter opens a folder, Backspace goes up' + ('' if rc == 0 else ': %s' % err[-2:]))
# the first file chosen says where to: the picture in photos goes to Pictures
s = app().key(203).key(203).key(13).key(203).key(32); cell(cell(s, NSEL, 1), DEST, 1).key(99, 4).t(30); cell(s, OK, 1)
rc, tree, err = sim(x(s), img); got = set(tree) - tree0
check(rc == 0 and got == {'F /home/neo/Pictures/IMG_0001.JPG %d %s' % (len(t['photos/IMG_0001.JPG']), fnv(t['photos/IMG_0001.JPG']))}, 'a picture is offered Pictures, and goes there' + ('' if rc == 0 else ': %s' % err[-2:]))
s = app(); s.c.append('V 110 1'); s.t(30); cell(s, PHASE, 0); s.c.append('V 110 0'); s.t(30); cell(s, PHASE, 1)
rc, tree, err = sim(s, img); check(rc == 0, 'a stick pulled out is gone from the window, and is shown again when it is back' + ('' if rc == 0 else ': %s' % err[-2:]))
rc, tree, err = sim(cell(app(), PHASE, 4), noise); check(rc == 0, 'a stick NeOS cannot read is said to be one' + ('' if rc == 0 else ': %s' % err[-2:]))
# a stick whose files end before their size does: they are not kept, and it says how many
d = bytearray(open(IMGS['fat16'][0], 'rb').read()); fat16_all(lambda c: 0xffff)(d); bad = os.path.join(W, 'bad.img'); open(bad, 'wb').write(d)
s = app().key(97, 4).key(53).key(99, 4).t(120)
rc, tree, err = sim(x(s), bad); want = copied(IMGS['fat16'][1], 'Downloads'); got = set(tree) - tree0
check(rc == 0 and {l for l in got if l[0] == 'F'} < want, 'from a damaged stick only whole files are kept (%d of %d)' % (sum(l[0] == 'F' for l in got), nf) + ('' if rc == 0 else ': %s' % err[-2:]))

print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
