#!/usr/bin/env python3
"""NeOS storage tests in QEMU: block drivers (virtio-blk, AHCI, NVMe), the NeSecure volume, NeFS, the VFS, settings and
accounts, across reboots on one disk image.   python3 tests/test_storage.py [virtio|ahci|nvme ...]

Per controller: stage 1 formats and writes, stage 2 reboots and checks, stage 3 stops the machine right after a journal
commit, stage 4 reboots and checks the journal replay. Python then opens the image with the independent NeSecure
reference (tests/nesecure_ref.py) and checks the NeFS superblock the kernel wrote."""
import os, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from nesecure_ref import unlock, crypt_sector, VOL_LBA

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def drive_args(kind, img):
    if kind == 'virtio': return ['-drive', 'file=%s,if=virtio,format=raw' % img]
    if kind == 'ahci': return ['-device', 'ich9-ahci,id=ahci', '-drive', 'file=%s,if=none,id=d0,format=raw' % img, '-device', 'ide-hd,drive=d0,bus=ahci.0']
    return ['-drive', 'file=%s,if=none,id=n0,format=raw' % img, '-device', 'nvme,drive=n0,serial=neos0']

def boot(kind, img, stage, timeout=600):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '512M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'fs=%d' % stage] + drive_args(kind, img)
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout)
    rc = p.returncode
    return p.stdout, ((rc - 1) // 2 if rc and rc & 1 else rc)

def results(out, first):
    lines = out.splitlines()
    i = max([k for k, l in enumerate(lines) if l.startswith(first)] or [0])
    return [l for l in lines[i:] if l.startswith('ok  ') or l.startswith('FAIL ')]

def run_kind(kind):
    d = tempfile.mkdtemp()
    img = os.path.join(d, 'disk.img')
    with open(img, 'wb') as f: f.truncate(64 * 1024 * 1024)
    out, rc = boot(kind, img, 1)
    r = results(out, 'ok  block driver')
    check(kind + ': stage 1 exits cleanly with no failures', rc == 0 and 'FAIL' not in out and 'all tests passed' in out, out[-2500:])
    check(kind + ': stage 1 ran all file system tests', sum(1 for l in r if l.startswith('ok')) >= 18, '\n'.join(r))
    data = open(img, 'rb').read(VOL_LBA * 512 + 8 * 512 * 4)
    key = unlock(data[:512], b'neos-volume-pw')
    check(kind + ': independent Python reference unlocks the volume the kernel sealed', key is not None)
    check(kind + ': wrong password does not unlock in Python', unlock(data[:512], b'wrong') is None)
    if key:
        sec1 = crypt_sector(key, 1, data[VOL_LBA * 512:VOL_LBA * 512 + 512])
        check(kind + ': NeFS superblock decrypts with the reference (magic NEFS0001)', sec1[:8] == b'NEFS0001', sec1[:16])
    raw = data[VOL_LBA * 512:VOL_LBA * 512 + 512]
    check(kind + ': volume sectors on disk are not plaintext', b'NEFS0001' not in raw)
    out, rc = boot(kind, img, 2)
    check(kind + ': stage 2 after reboot: wrong password refused, files, settings and account persist',
          rc == 0 and 'FAIL' not in out and sum(1 for l in out.splitlines() if l.startswith('ok  ') and ('refused' in l or 'reboot' in l or 'intact' in l or 'settings' in l or 'right password' in l)) >= 6, out[-2500:])
    out, rc = boot(kind, img, 3)
    check(kind + ': stage 3 stops at the journal commit (exit status 5)', rc == 5 and 'should have stopped' not in out, out[-800:])
    out, rc = boot(kind, img, 4)
    check(kind + ': stage 4 replays the journal and the interrupted change is whole', rc == 0 and 'FAIL' not in out and 'journal was replayed' in out, out[-1500:])
    out, rc = boot(kind, img, 2)
    check(kind + ': stage 2 again after the replay', rc == 0 and 'FAIL' not in out, out[-1500:])
    os.remove(img)

kinds = [a for a in sys.argv[1:] if a in ('virtio', 'ahci', 'nvme')] or ['virtio', 'ahci', 'nvme']
for k in kinds: run_kind(k)
print('\n' + ('all storage tests passed' if not fails else 'FAILED: ' + ', '.join(fails)))
sys.exit(1 if fails else 0)
