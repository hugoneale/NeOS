#!/usr/bin/env python3
"""The disc puts NeOS back on a drive and keeps the files (docs/SECURITY.md, docs/INSTALL.md).
A drive is installed and started once, so that it holds an account and a file system. Then everything NeOS starts from is destroyed: the
boot loader in both its places and the whole boot partition with both system slots. The drive no longer starts. The installer is asked
to REPAIR it. What has to hold:
  - on an empty disk REPAIR is not on offer, and typing it changes nothing
  - after the repair the partition table, the NeSecure header and every sector of the sealed volume are byte for byte what they were
  - the boot partition is what a fresh installation writes: both slots, signatures, state file, GRUB
  - the drive starts again, the old password opens it, and it shows the sign-in screen of the account made before, not the first-time guide
usage: tests/test_repair.py          needs build/neos.iso and what it is made of: tools/build-iso.sh"""
import hashlib, os, shutil, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import test_install as ti, test_signed as ts
from test_install import check, B
from test_slots import Disk, start
P1, P2, VOL = 2048, 34816, 16528
ACC = 'hugopass123'

def installer(img):
    return ti.Serial(['-m', '512', '-kernel', os.path.join(B, 'installer.bin'), '-initrd', ','.join(os.path.join(B, m) for m in ti.MODS)] + ti.drive_args('virtio', img))
def pick(s):
    s.expect('Press Enter to continue.', 90); time.sleep(0.3); s.send('\r')
    s.expect('Disks found:'); s.expect('1) '); s.line('Install on disk number', '1')

def kept(img):
    """what a repair must not touch: sector 0's partition entries, both partition tables, the NeSecure header, the sealed volume"""
    size = os.path.getsize(img) // 512; h = hashlib.sha256()
    with open(img, 'rb') as f:
        f.seek(440); h.update(f.read(72)); f.seek(512); h.update(f.read(33 * 512)); f.seek((size - 33) * 512); h.update(f.read(33 * 512))
        f.seek(P2 * 512); h.update(f.read(16 * 512))
        f.seek((P2 + VOL) * 512)
        while True:
            b = f.read(1 << 20)
            if len(b) <= 33 * 512: break
            h.update(b if f.tell() < size * 512 else b[:-33 * 512])
    return h.hexdigest()

def main():
    img = '/tmp/neos-repair.img'; blank = '/tmp/neos-repair-blank.img'
    for p in (img, blank):
        if os.path.exists(p): os.remove(p)
        with open(p, 'wb') as f: f.truncate(128 << 20)
    s = installer(blank)
    try:
        pick(s); s.expect('anything else changes nothing:')
        check(b'REPAIR' not in s.buf, 'an empty disk is not offered a repair')
        time.sleep(0.2); s.send('REPAIR\r'); s.expect('Press Enter to continue.', 30)
        with open(blank, 'rb') as f: check(not any(f.read(4 << 20)), 'typing REPAIR for an empty disk changes nothing')
    finally: s.close()
    ti.run_installer('virtio', img)
    q = Disk(img)
    try:      # the first start: NeOS puts its file system on the drive, and the guide makes the account
        q.unlock(); q.wait_for('g0', 1, 120); time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in(ACC, 180); time.sleep(20)
    finally: q.close()
    before = kept(img)
    with open(img, 'r+b') as f:      # GRUB at the start of the disk and in its partition, and the whole boot partition: gone
        f.seek(0); f.write(os.urandom(440)); f.seek(34 * 512); f.write(os.urandom(2014 * 512)); f.seek(P1 * 512); f.write(os.urandom(32768 * 512))
    check(kept(img) == before, 'the damage is to the system only (the check of what must be kept sees no change)')
    v = ts.VM(img, 'bios')
    try: check(not v.wait(v.started, 25), 'the damaged drive does not start')
    finally: v.close()
    s = installer(img)
    try:
        pick(s); s.expect('type REPAIR instead.', 30)
        check(True, 'the installer sees NeOS on the drive and offers to put it back with the files kept')
        s.line('anything else changes nothing:', 'REPAIR')
        s.expect('REPAIR-OK', 240)
        check(b'Password' not in s.buf and b'Sealing' not in s.buf and b'partition table' not in s.buf, 'it asks for no new password, seals nothing and writes no partition table')
    finally: s.close()
    check(kept(img) == before, 'partition tables, NeSecure header and every sector of the sealed volume are byte for byte what they were')
    off = '%s@@%d' % (img, P1 * 512)
    ls = ti.sh('mdir', '-i', off, '-/', '-b', '::').stdout.split()
    check(sorted(x.lower() for x in ls if not x.endswith('/')) == ['::/boot/neos-b.bin', '::/boot/neos-b.bin.sig', '::/boot/neos.bin', '::/boot/neos.bin.sig', '::/boot/neos.env', '::/efi/boot/bootx64.efi', '::/neos.cer'],
          'the boot partition is as a fresh installation writes it')
    with tempfile.TemporaryDirectory() as t:
        for path, name in (('boot/neos.bin', 'neos.bin'), ('boot/neos-b.bin', 'neos.bin'), ('boot/neos.bin.sig', 'neos.bin.sig'), ('EFI/BOOT/BOOTX64.EFI', 'bootx64.efi')):
            r = ti.sh('mcopy', '-n', '-i', off, '::' + path, t + '/f')
            check(r.returncode == 0 and open(t + '/f', 'rb').read() == open(os.path.join(B, 'inst', name), 'rb').read(), '/%s is this disc\'s' % path)
            if r.returncode == 0: os.remove(t + '/f')
    a = start(img, 'uefi'); check(a == 'old', 'the repaired drive starts on UEFI as well (%s)' % a)
    q = Disk(img)
    try:
        q.unlock()
        ok = True
        try: q.wait_for('g1', 1, 240)
        except TimeoutError: ok = False
        check(ok and 'g0' not in q.dbg(), 'the old password opens the drive, and it shows the sign-in screen of the account made before, not the first-time guide')
        if ok:
            time.sleep(3)
            try: q.sign_in(ACC, 180); check(True, 'the account\'s password signs in')
            except TimeoutError: check(False, 'the account\'s password signs in')
    finally: q.close()
    print('FAILED %d' % ti.fails if ti.fails else 'all repair checks passed')
    sys.exit(1 if ti.fails else 0)
if __name__ == '__main__': main()
