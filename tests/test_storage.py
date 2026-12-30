#!/usr/bin/env python3
"""NeOS storage tests in QEMU: block drivers (virtio-blk, AHCI, NVMe), the NeSecure volume, NeFS, the VFS, settings and
accounts, across reboots on one disk image.   python3 tests/test_storage.py [virtio|ahci|nvme|huge ...]

Per controller: stage 1 formats and writes, stage 2 reboots and checks, stage 3 stops the machine right after a journal
commit, stage 4 reboots and checks the journal replay, stages 7 and 8 fill the volume and check that settings and accounts are still saved. Python then opens the image with the independent NeSecure
reference (tests/nesecure_ref.py) and checks the NeFS superblock the kernel wrote, that no (mount id, write number) pair is
ever used twice, that a changed bit is reported, and that a power cut between an entry and its data loses nothing."""
import os, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from nesecure_ref import unlock, parse_header, v2_open, v2_places, v2_slots, VOL_LBA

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
    check(kind + ': stage 1 ran all file system tests', sum(1 for l in r if l.startswith('ok')) >= 13, '\n'.join(r))
    data = open(img, 'rb').read(VOL_LBA * 512 + 8 * 512 * 4)
    key = unlock(data[:512], b'neos-volume-pw')
    check(kind + ': independent Python reference unlocks the volume the kernel sealed', key is not None)
    check(kind + ': wrong password does not unlock in Python', unlock(data[:512], b'wrong') is None)
    if key:
        e, p = v2_places(0)
        sb = v2_open(key, 0, data[e:e + 128], data[p:p + 4096])
        check(kind + ': NeFS superblock opens with the reference (magic NEFS0001)', sb is not None and sb[:8] == b'NEFS0001')
        check(kind + ': a changed bit does not open in the reference', v2_open(key, 0, data[e:e + 128], bytes([data[p] ^ 1]) + data[p + 1:p + 4096]) is None)
    check(kind + ': volume on disk is not plaintext', b'NEFS0001' not in data[VOL_LBA * 512:])
    before = open(img, 'rb').read()
    out, rc = boot(kind, img, 2)
    check(kind + ': stage 2 after reboot: wrong password refused, files, settings and account persist',
          rc == 0 and 'FAIL' not in out and sum(1 for l in out.splitlines() if l.startswith('ok  ') and ('refused' in l or 'reboot' in l or 'intact' in l or 'settings' in l or 'right password' in l)) >= 6, out[-2500:])
    out, rc = boot(kind, img, 3)
    check(kind + ': stage 3 stops at the journal commit (exit status 5)', rc == 5 and 'should have stopped' not in out, out[-800:])
    out, rc = boot(kind, img, 4)
    check(kind + ': stage 4 replays the journal and the interrupted change is whole', rc == 0 and 'FAIL' not in out and 'journal was replayed' in out, out[-1500:])
    out, rc = boot(kind, img, 2)
    check(kind + ': stage 2 again after the replay', rc == 0 and 'FAIL' not in out, out[-1500:])
    # a full drive: no more of a file fits, but settings and accounts are still saved, and are there after a restart
    out, rc = boot(kind, img, 7)
    r = [l for l in out.splitlines() if 'full volume' in l or 'kept back' in l]
    check(kind + ': on a full volume a file is refused, and a setting and a password are still saved',
          rc == 0 and 'FAIL' not in out and sum(1 for l in r if l.startswith('ok  ')) == 4, out[-1500:])
    out, rc = boot(kind, img, 8)
    check(kind + ': both are the new ones after a restart, and deleting a file makes room again',
          rc == 0 and 'FAIL' not in out and 'ok  after a restart of the full volume' in out and 'ok  deleting a file makes room' in out, out[-1500:])
    out, rc = boot(kind, img, 2)
    check(kind + ': stage 2 again after the full volume', rc == 0 and 'FAIL' not in out, out[-1500:])
    after = open(img, 'rb').read()
    used = lambda d: {b: v2_slots(d[v2_places(b)[0]:][:128]) for b in range(16384 // 8 // 33 * 32)}
    ua, ub = used(after), used(before)
    now = [(m, q) for v in ua.values() for m, q, g, t in v if any(m)]
    check(kind + ': no nonce was used for two blocks (%d writes on the drive, %d mounts)' % (len(now), len({m for m, q in now})), len(now) == len(set(now)) and len({m for m, q in now}) >= 3)
    old = {(m, q): (b, t) for b, v in ub.items() for m, q, g, t in v if any(m)}
    check(kind + ': no nonce came back after a restart', all(old.get((m, q), (b, t)) == (b, t) for b, v in ua.items() for m, q, g, t in v))
    # power cut: block 0's new entry is on the drive, its data is still the old one
    e, p = v2_places(0)
    b0 = [s for s in ua[0]]; newest = max(b0, key=lambda s: s[2]); prev = min(b0, key=lambda s: s[2])
    cut = bytearray(after); o = e + 64 * b0.index(prev); n = e + 64 * b0.index(newest)
    cut[o:o + 64] = after[n:n + 64]                                          # the slot that matches the data becomes the older one
    cut[n:n + 64] = after[n:n + 16] + (1 << 40).to_bytes(8, 'little') + (newest[2] + 1).to_bytes(8, 'little') + bytes(range(16)) + bytes(16)
    open(img, 'wb').write(cut)
    out, rc = boot(kind, img, 2)
    check(kind + ': an entry written without its data (power cut) still opens the old data', rc == 0 and 'FAIL' not in out, out[-1500:])
    # tampering: one bit of the superblock
    bad = bytearray(after); bad[p + 100] ^= 4; open(img, 'wb').write(bad)
    out, rc = boot(kind, img, 2)
    check(kind + ': one changed bit in the superblock and the drive does not mount', 'FAIL' in out, out[-1500:])
    os.remove(img)

def run_huge(kind='virtio'):
    """a 4 GiB drive, sealed from end to end, with a 100 MiB file on it"""
    d = tempfile.mkdtemp(); img = os.path.join(d, 'disk.img')
    with open(img, 'wb') as f: f.truncate(4 << 30)
    out, rc = boot(kind, img, 5, 1500)
    check('4 GiB drive: a 100 MiB file is written', rc == 0 and 'ok  a volume over the whole drive' in out, out[-1500:])
    with open(img, 'rb') as f: check('4 GiB drive: the header records the whole drive', parse_header(f.read(512))['nsec'] == ((4 << 21) - VOL_LBA) // 8 * 8)
    out, rc = boot(kind, img, 6, 1500)
    check('4 GiB drive: the file is the same after a restart', rc == 0 and 'ok  the 100 MiB file' in out, out[-1500:])
    os.remove(img)

if 'huge' in sys.argv[1:] or len(sys.argv) == 1: run_huge()
kinds = [a for a in sys.argv[1:] if a in ('virtio', 'ahci', 'nvme')] or ([] if 'huge' in sys.argv[1:] else ['virtio', 'ahci', 'nvme'])
for k in kinds: run_kind(k)
print('\n' + ('all storage tests passed' if not fails else 'FAILED: ' + ', '.join(fails)))
sys.exit(1 if fails else 0)
