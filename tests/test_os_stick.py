#!/usr/bin/env python3
"""A USB stick in the booted system: plugged in while NeOS runs, its files copied into the home folder by the USB drive app
(pkg/usbdrive), a process outside the kernel that is given the stick's sectors read only (shell/stick.p).
  first start    NeOS runs from an NVMe drive. An exFAT stick is plugged in, everything on it is copied to Downloads with the keys;
                 then it is pulled out and a FAT32 stick with a film is plugged in and pulled out in the middle of the copy. The
                 sealed drive, read with the independent reference (tests/nesecure_ref.py), has every file of the first stick with every byte
                 right, and no part of the film. Both sticks are as they were, byte for byte
  second start   the same drive in a USB case, so NeOS runs from a USB drive: the app does not offer that drive, and offers a stick
                 that is plugged in beside it
Run: python3 tests/test_os_stick.py [--built]   (about 8 minutes)"""
import hashlib, os, random, struct, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
import numpy as np
from PIL import Image
from qemu_driver import Q, prog_mark
import exfat_make, nesecure_ref as ns
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, D = 'NeOS-Quantum-2026', 'hugopass123', 'build/stick-test.img'
S1, S2 = 'build/stick-1.img', 'build/stick-2.img'
XHCI = ['-smp', '2', '-cpu', 'max', '-nic', 'none', '-device', 'qemu-xhci,id=ux']
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

class Drive:
    """NeFS as kernel/nefs.p lays it out, read from the image (as in tests/test_bigfiles.py)"""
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
            elif p.startswith('/home/neo/'): out[p] = s.data(ino)
        return out

# ---------------------------------------------------------------- the sticks
R = random.Random(5)
FILES = {'hello.txt': b'Hello from a stick\n', 'song.mp3': R.randbytes(3 << 20), 'film.mp4': R.randbytes((5 << 20) + 777),
         'photos/one.jpg': R.randbytes(400000), 'photos/summer/two.jpg': R.randbytes(70001), 'empty.dat': b'',
         'half written.bin': (R.randbytes(90000), 30000)}
for i in range(12): FILES['notes/note %02d.txt' % i] = b'note %d\n' % i * 40
with open(S1, 'wb') as f: f.truncate(24 << 20)
subprocess.run(['mkfs.exfat', '-q', '-c', '4K', S1], check=True); exfat_make.fill(S1, FILES)
with open(S2, 'wb') as f: f.truncate(72 << 20)
subprocess.run(['mkfs.fat', '-F', '32', '-s', '1', S2], check=True, stdout=subprocess.DEVNULL)
open('build/stick-film.bin', 'wb').write(R.randbytes(40 << 20))
subprocess.run(['mcopy', '-i', S2, 'build/stick-film.bin', '::BIGFILM.MP4'], check=True)
sha = lambda p: hashlib.sha256(open(p, 'rb').read()).hexdigest()
before = sha(S1), sha(S2)
def bytes_of(v): return v if isinstance(v, bytes) else v[0][:v[1]] + bytes(len(v[0]) - v[1])

def shot(q, name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); os.remove('build/%s.ppm' % name)
    im.save('build/%s.png' % name); return np.asarray(im, dtype=np.int16)
def plug(q, img, name, port='3'):
    r = q.cmd('blockdev-add', driver='raw', **{'node-name': name, 'file': {'driver': 'file', 'filename': img}})
    q.cmd('device_add', driver='usb-storage', bus='ux.0', port=port, drive=name, id='dev-' + name)
def pull(q, name): q.cmd('device_del', id='dev-' + name)
def saved(q, quiet=12, limit=240):
    """until a save has ended and none has followed for a while"""
    t = last = time.time(); n = q.count('S0'); any_ = 0
    while time.time() - last < (quiet if any_ else limit):
        time.sleep(0.5); c = q.count('S0')
        if c > n: n, any_, last = c, 1, time.time()
    return last - t
def until(what, limit):
    t = time.time()
    while time.time() - t < limit:
        if what(): return True
        time.sleep(0.5)
    return False
def view(a):
    """what the window shows: a stick's list (the bar with the five folders is there), the picture that asks for a stick, or a copy"""
    if abs(a[684, 729:732].mean() - 221) < 4: return 'list'
    return 'none' if a[395:425, 565:590].mean() < 190 else 'copy'
def shows(q, what, name, limit=60):
    """a picture of the window once it shows that (the emulator's desktop makes about one round a second)"""
    t = time.time()
    while True:
        a = shot(q, name); ok = view(a) == what
        if ok: time.sleep(3); return shot(q, name), True
        if time.time() - t > limit: return a, False
        time.sleep(1)
def open_app(q):
    q.terminal(); m = prog_mark('usbdrive'); n = q.dbg().count(m)
    q.typ('open usb'); q.press('ret'); t = time.time()
    while time.time() - t < 30 and q.dbg().count(m) == n: time.sleep(0.2)
    ok = q.dbg().count(m) > n; time.sleep(5); return ok

subprocess.run([sys.executable, 'tools/mkdisk.py', D, '128'], check=True, stdout=subprocess.DEVNULL)
print('== NeOS runs from its own drive', flush=True)
q = Q(None, kernel='build/neos-os.bin', extra=XHCI + ['-drive', 'file=%s,format=raw,if=none,id=d0' % D, '-device', 'nvme,drive=d0,serial=neos0', '-serial', 'file:build/stick-serial-1.log'])
try:
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    check(open_app(q), 'the app starts as a program of its own')
    none = shot(q, 'stick-none')
    plug(q, S1, 'one'); a, ok = shows(q, 'list', 'stick-files')
    check(ok, 'a stick plugged in while NeOS runs shows its files')
    q.key('ctrl', 'a'); time.sleep(2); q.key('5'); time.sleep(2); q.key('ctrl', 'c')
    t0 = time.time(); until(lambda: q.count('U3') > 3, 90); a, ok = shows(q, 'copy', 'stick-copying', 30); b = a
    until(lambda: abs(shot(q, 'stick-copying-2') - a)[380:560, 200:950].sum() > 2000, 60); b = np.asarray(Image.open('build/stick-copying-2.png'), dtype=np.int16)
    check(ok and view(b) == 'copy' and abs(b - a)[380:560, 200:950].sum() > 2000, 'the window tells how far the copy is, and goes on telling')
    a, ok = shows(q, 'list', 'stick-copied', 420); check(ok, 'the copy ends: 9 MiB after about %.0f s' % (time.time() - t0))
    pull(q, 'one'); b, ok = shows(q, 'none', 'stick-pulled'); check(ok, 'the stick is gone from the window when it is pulled out')
    plug(q, S2, 'two', '4'); a, ok = shows(q, 'list', 'stick-second'); check(ok, 'the next stick, FAT32, shows its files')
    n3 = q.count('U3')
    q.key('spc'); time.sleep(2); q.key('4'); time.sleep(2); q.key('ctrl', 'c'); check(until(lambda: q.count('U3') > n3 + 1, 90), 'its film is being copied')
    shot(q, 'stick-film')
    pull(q, 'two'); t0 = time.time(); time.sleep(2)
    # the desktop goes on at once: the Terminal behind it takes a command
    q.terminal(); q.typ('echo alive > alive.txt'); q.press('ret')
    time.sleep(30); shot(q, 'stick-after'); saved(q, quiet=12, limit=30)
    s = open('build/stick-serial-1.log', errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'a stick pulled out in the middle of a copy stops nothing else')
finally:
    open('build/stick-boot1.log', 'w').write(q.dbg()); q.close()
t = Drive(D).tree()
bad = [p for p, v in FILES.items() if t.get('/home/neo/Downloads/' + p) != bytes_of(v)]
check(not bad, 'the sealed drive has all %d files of the stick, every byte right' % len(FILES) + (': not %s' % bad[:4] if bad else ''))
check(any(p.endswith('alive.txt') for p in t), 'the desktop took a command while the stick was missing')
check(not any('BIGFILM' in p.upper() for p in t), 'nothing is left of the film whose stick was pulled out')
check((sha(S1), sha(S2)) == before, 'both sticks are as they were, byte for byte')

print('== NeOS runs from a USB drive', flush=True)
q = Q(None, kernel='build/neos-os.bin', extra=XHCI + ['-drive', 'file=%s,format=raw,if=none,id=d0' % D, '-device', 'usb-storage,drive=d0,bus=ux.0,port=1', '-serial', 'file:build/stick-serial-2.log'])
try:
    q.wait_for('A', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 180); time.sleep(12); q.sign_in(ACC)
    check(open_app(q), 'the app starts')
    time.sleep(12); a = shot(q, 'stick-self')
    check(view(a) == 'none', 'the drive NeOS runs from is not offered: the window asks for a stick')
    plug(q, S1, 'one'); b, ok = shows(q, 'list', 'stick-beside')
    check(ok, 'a stick beside it is')
    s = open('build/stick-serial-2.log', errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s, 'and the machine runs')
finally:
    q.close()
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
