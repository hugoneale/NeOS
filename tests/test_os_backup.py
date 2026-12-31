#!/usr/bin/env python3
"""Backup in the booted system: a USB drive plugged in while NeOS runs is made a backup drive by the Backup app (pkg/backup), a
process outside the kernel that never gets a sector or a key; the engine runs in a thread of the desktop (shell/backup_os.p).
The drives are disk images in an emulator, never a real drive.
  first PC     NeOS runs from an NVMe drive, with files made in the Terminal. A USB drive is plugged in: the app asks before it
               erases it, and Enter alone erases nothing. Set up, a backup, a change, the drive pulled out and plugged in again
               (it is backed up by itself); a file is deleted and put back from the backup. The backup drive, read with the
               independent reader (tests/backup_ref.py), holds every backup with every byte right and nothing in the clear, and
               the system drive (tests/nefs_ref.py) has the deleted file again
  second PC    a fresh NeOS on another drive: the backup drive wants its password, a wrong one is refused, the right one
               opens it, and everything is put back: the second PC's sealed drive has the first PC's files
  from USB     NeOS running from a USB drive does not offer that drive, and nothing is written to the backup drive beside it
               until it is asked for
Run: python3 tests/test_os_backup.py [--built]   (about 20 minutes without KVM)"""
import hashlib, os, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from PIL import Image
from qemu_driver import Q, prog_mark
from nefs_ref import Drive as System
from backup_ref import Drive as Backup
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, BPW = 'NeOS-Quantum-2026', 'hugopass123', 'backup-drive-pw-1'
D1, D2, USB = 'build/backup-pc1.img', 'build/backup-pc2.img', 'build/backup-usb.img'
XHCI = ['-smp', '2', '-cpu', 'max', '-nic', 'none', '-device', 'qemu-xhci,id=ux']
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
sha = lambda p: hashlib.sha256(open(p, 'rb').read()).hexdigest()
def shot(q, name):
    q.shot('build/%s.ppm' % name); time.sleep(0.5); Image.open('build/%s.ppm' % name).convert('RGB').save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
def plug(q, img, name, port='3'):
    q.cmd('blockdev-add', driver='raw', **{'node-name': name, 'file': {'driver': 'file', 'filename': img, 'cache': {'direct': False, 'no-flush': False}}})
    q.cmd('device_add', driver='usb-storage', bus='ux.0', port=port, drive=name, id='dev-' + name)
def pull(q, name):
    q.cmd('device_del', id='dev-' + name); time.sleep(3); q.cmd('blockdev-del', **{'node-name': name})
def job(q, kind, res, n, limit=300):
    """until the n-th job of that kind has ended that way ("!b", kind, result on the debug console: shell/backup_os.p)"""
    t = time.time(); m = '!b%d%d' % (kind, res)
    while time.time() - t < limit:
        if q.count(m) >= n: return True
        time.sleep(0.5)
    return False
def jobs(q, kind): return sum(q.count('!b%d%d' % (kind, r)) for r in range(10))
def open_app(q):
    q.terminal(); m = prog_mark('backup'); n = q.dbg().count(m)
    q.typ('open backup'); q.press('ret'); t = time.time()
    while time.time() - t < 30 and q.dbg().count(m) == n: time.sleep(0.2)
    ok = q.dbg().count(m) > n; time.sleep(6); return ok
def term(q, *lines):
    q.terminal()
    for l in lines: q.typ(l); q.press('ret', settle=1.5)
def to_app(q):
    """the Backup window to the front again"""
    q.terminal(); q.typ('open backup'); q.press('ret', settle=6)
def first_start(q):
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
def saved(q, quiet=12, limit=120):
    t = last = time.time(); n = q.count('S0'); any_ = 0
    while time.time() - last < (quiet if any_ else limit):
        time.sleep(0.5); c = q.count('S0')
        if c > n: n, any_, last = c, 1, time.time()

with open(USB, 'wb') as f:
    f.write(b'A stick with something on it\n' * 1000); f.truncate(96 << 20)
subprocess.run([sys.executable, 'tools/mkdisk.py', D1, '128'], check=True, stdout=subprocess.DEVNULL)
NOTE, LIST = 'the first note', 'milk and bread'
print('== the first PC', flush=True)
q = Q(None, kernel='build/neos-os.bin', extra=XHCI + ['-drive', 'file=%s,format=raw,if=none,id=d0' % D1, '-device', 'nvme,drive=d0,serial=neos0', '-serial', 'file:build/backup-serial-1.log'])
try:
    first_start(q)
    term(q, 'echo %s > note.txt' % NOTE, 'mkdir Lists', 'echo %s > Lists/shop.txt' % LIST)
    check(open_app(q), 'the app starts as a program of its own')
    shot(q, 'backup-none'); before = sha(USB)
    plug(q, USB, 'bk'); check(job(q, 1, 0, 1, 90), 'a USB drive plugged in while NeOS runs is looked at'); time.sleep(4)
    shot(q, 'backup-offer')
    q.press('ret', settle=2); q.typ(BPW); q.press('tab', settle=1); q.typ(BPW); q.press('ret', settle=3)
    shot(q, 'backup-question')
    q.press('ret', settle=5)                                    # Enter is Cancel
    check(jobs(q, 2) == 0 and sha(USB) == before, 'the question is shown, and Enter alone erases nothing: the drive is as it was, byte for byte')
    q.press('ret', settle=2); q.typ(BPW); q.press('tab', settle=1); q.typ(BPW); q.press('ret', settle=3)
    q.press('tab', settle=1); q.press('ret')
    t0 = time.time(); check(job(q, 2, 0, 1, 600), 'after Tab and Enter the drive is set up (%.0f s)' % (time.time() - t0)); time.sleep(5)
    shot(q, 'backup-ready')
    q.key('ctrl', 'b'); t0 = time.time(); check(job(q, 4, 0, 1, 600), 'a first backup (%.0f s)' % (time.time() - t0)); time.sleep(5)
    shot(q, 'backup-first')
    term(q, 'echo %s changed > note.txt' % NOTE, 'echo new > new.txt'); time.sleep(3)
    pull(q, 'bk'); time.sleep(8); shot(q, 'backup-pulled')
    n7 = jobs(q, 7); plug(q, USB, 'bk2', '4')
    check(job(q, 7, 0, n7 + 1, 600), 'pulled out and plugged in again, the drive is backed up by itself'); time.sleep(4)
    term(q, 'rm note.txt', 'rm -r Lists'); time.sleep(3)
    to_app(q); shot(q, 'backup-list')
    q.press('down', settle=2); q.press('ret'); check(job(q, 5, 0, 1, 300), 'the older backup is read'); time.sleep(5)
    shot(q, 'backup-files')
    q.key('ctrl', 'a'); check(job(q, 6, 0, 2, 600), 'everything of it is put back'); time.sleep(5)
    shot(q, 'backup-back')
    q.press('ret', settle=2)
    saved(q, quiet=12, limit=60)
    s = open('build/backup-serial-1.log', errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'and the machine runs')
finally:
    open('build/backup-boot1.log', 'w').write(q.dbg()); q.close()
t = {k: v.rstrip(b'\n') for k, v in System(D1, PW).tree().items()}
check(t.get('/home/neo/Lists/shop.txt') == LIST.encode() and '/home/neo/new.txt' in t, 'the deleted folder is on the system drive again, and what was not in that backup is still there')
check(t.get('/home/neo/note.txt') == NOTE.encode(), 'the deleted file is back as it was at the older backup')
d = Backup(USB); d.unlock(BPW.encode()); b = d.backups()
check(len(b) == 2, 'the backup drive holds two backups, as the independent reader sees it')
if len(b) == 2:
    f0, f1 = [{k: v and (v[0], v[1], v[2].rstrip(b'\n')) for k, v in d.files(r).items()} for r in b]
    check(f0['/note.txt'][2] == NOTE.encode() and f0['/Lists/shop.txt'][2] == LIST.encode() and '/new.txt' not in f0, 'the first has the files as they were then')
    check(f1['/note.txt'][2] == (NOTE + ' changed').encode() and f1['/new.txt'][2] == b'new', 'the second has the changes')
raw = open(USB, 'rb').read()
check(NOTE.encode() not in raw and b'shop.txt' not in raw and BPW.encode() not in raw and b'A stick with something' not in raw[:16 << 20],
      'no file, no name and no password is on the drive in the clear, and what was at its start is gone')
check(d.cost >> 32 != 0, 'the password is made hard to guess with Argon2id (%d passes, %d MiB)' % (d.cost >> 32, (d.cost & 0xffffffff) >> 10))

print('== a second PC', flush=True)
subprocess.run([sys.executable, 'tools/mkdisk.py', D2, '128'], check=True, stdout=subprocess.DEVNULL)
kept = sha(USB)
q = Q(None, kernel='build/neos-os.bin', extra=XHCI + ['-drive', 'file=%s,format=raw,if=none,id=d0' % D2, '-device', 'nvme,drive=d0,serial=neos1', '-serial', 'file:build/backup-serial-2.log'])
try:
    first_start(q)
    check(open_app(q), 'the app starts')
    plug(q, USB, 'bk'); check(job(q, 1, 0, 1, 90), 'the backup drive is looked at'); time.sleep(4)
    shot(q, 'backup-locked')
    q.typ('not-the-password'); q.press('ret'); check(job(q, 3, 3, 1, 600), 'a wrong password is refused'); time.sleep(3)
    q.typ(BPW); q.press('ret'); check(job(q, 3, 0, 1, 600), 'the right one opens it'); time.sleep(5)
    check(jobs(q, 7) == 0 and jobs(q, 4) == 0, 'and no backup of this PC is made by itself')
    shot(q, 'backup-opened')
    q.press('ret'); check(job(q, 5, 0, 1, 300), 'the newest backup is read'); time.sleep(5)
    q.key('ctrl', 'a'); check(job(q, 6, 0, 2, 600), 'everything is put back'); time.sleep(5)
    shot(q, 'backup-newpc')
    q.press('ret', settle=2); saved(q, quiet=12, limit=60)
    s = open('build/backup-serial-2.log', errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'and the machine runs')
finally:
    open('build/backup-boot2.log', 'w').write(q.dbg()); q.close()
t = {k: v.rstrip(b'\n') for k, v in System(D2, PW).tree().items()}
check(t.get('/home/neo/note.txt') == (NOTE + ' changed').encode() and t.get('/home/neo/Lists/shop.txt') == LIST.encode() and t.get('/home/neo/new.txt') == b'new',
      "the second PC's sealed drive has the first PC's files, every byte")
check(sha(USB) == kept, 'opening a backup drive and putting files back writes nothing to it')

print('== NeOS runs from a USB drive', flush=True)
q = Q(None, kernel='build/neos-os.bin', extra=XHCI + ['-drive', 'file=%s,format=raw,if=none,id=d0' % D2, '-device', 'usb-storage,drive=d0,bus=ux.0,port=1', '-serial', 'file:build/backup-serial-3.log'])
try:
    q.wait_for('A', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 180); time.sleep(12); q.sign_in(ACC)
    check(open_app(q), 'the app starts')
    time.sleep(15); shot(q, 'backup-self')
    check(jobs(q, 1) == 0, 'the drive NeOS runs from is not offered and not even looked at')
    q.press('ret', settle=2); q.typ(BPW); q.press('tab', settle=1); q.typ(BPW); q.press('ret', settle=3); q.press('tab', settle=1); q.press('ret', settle=8)
    check(jobs(q, 2) == 0, 'and the keys that would set up a drive do nothing')
    plug(q, USB, 'bk'); check(job(q, 1, 0, 1, 90), 'a backup drive beside it is looked at'); time.sleep(6)
    shot(q, 'backup-beside')
    s = open('build/backup-serial-3.log', errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s, 'and the machine runs')
finally:
    q.close()
check(sha(USB) == kept, 'nothing was written to the backup drive')
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
