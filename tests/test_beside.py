#!/usr/bin/env python3
"""NeOS installed beside another system, and the other system left as it was (docs/INSTALL.md, roadmap 6.3).
A disk is made the way another system's installer would leave it, with a standard tool (sgdisk): an EFI system partition that holds
that system's boot loader, a Linux partition with files in it (ext4), a partition at the end, and free space between them. Every
sector nothing owns is filled with random bytes, so that a write to any of them shows. Then the NeOS installer is run on it.
What has to hold:
  - nothing at all is written before INSTALL is typed: a wrong choice, a wrong word and going back leave the disk byte for byte the same
  - after the installation every sector outside the chosen free space and the two copies of the partition table is what it was:
    sector 0, the other system's partitions, the gaps
  - the partition table gained NeOS's two lines and lost nothing: the other lines, their names and the disk's name are the same
    bytes, both copies are whole, and sgdisk finds no problem with it
  - the other system still starts, by itself and first, and reads its files
  - NeOS starts from its own partitions (chosen in the other system's menu, as the guide says), takes the password, puts its file
    system on its own partition, and after all that the other system's sectors are still the same
  - the NeOS that stands beside it can be put back with REPAIR, again without a changed sector elsewhere
  - with no free space, a damaged table or the older MBR table, installing beside is not on offer and nothing is changed
usage: tests/test_beside.py          needs build/neos.iso and what it is made of: tools/build-iso.sh; sgdisk, mke2fs, mtools"""
import hashlib, os, shutil, struct, subprocess, sys, tempfile, time, uuid, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nesecure_ref as ns, test_install as ti, test_signed as ts
from test_install import check, B, PW
MIB = 2048
SIZE = 320 * MIB
ESP, ROOT_, HOME = (1 * MIB, 32 * MIB), (36 * MIB, 48 * MIB), (286 * MIB, 32 * MIB)     # first sector, sectors
# the free space lies from 84 to 286 MiB; NeOS takes all of it
FREE = (84 * MIB, 202 * MIB)
P1 = FREE[0]; P2 = P1 + 32768; P2N = FREE[1] - 32768
HOSTNAME = b'the-other-system\n'

def sh(*a, **k): return subprocess.run(a, capture_output=True, text=True, **k)

OTHER_CFG = '''serial --unit=0 --speed=115200
terminal_input console serial
terminal_output console serial
set timeout=6
set default=0
menuentry "The other system" {
  echo OTHER-SYSTEM-STARTED
  insmod part_gpt
  insmod ext2
  if search --no-floppy --file --set=r /etc/hostname; then cat ($r)/etc/hostname; echo OTHER-FILES-READ; fi
  sleep 600
}
menuentry "NeOS" {
  insmod part_gpt
  insmod fat
  search --no-floppy --file --set=root /NEOS.CER
  chainloader /EFI/BOOT/BOOTX64.EFI
  boot
}
'''

def make_disk(img, t):
    """the disk as another system left it"""
    with open(img, 'wb') as f:
        for _ in range(SIZE // MIB): f.write(os.urandom(MIB * 512))
    r = sh('sgdisk', '-o', '-n', '1:%d:%d' % (ESP[0], ESP[0] + ESP[1] - 1), '-t', '1:ef00', '-c', '1:EFI System Partition',
           '-n', '2:%d:%d' % (ROOT_[0], ROOT_[0] + ROOT_[1] - 1), '-t', '2:8300', '-c', '2:root',
           '-n', '3:%d:%d' % (HOME[0], HOME[0] + HOME[1] - 1), '-t', '3:8302', '-c', '3:home', img)
    assert r.returncode == 0, r.stdout + r.stderr
    # its boot loader, where firmware looks first
    cfg = t + '/other.cfg'; open(cfg, 'w').write(OTHER_CFG); efi = t + '/other.efi'
    r = sh('grub-mkstandalone', '-O', 'x86_64-efi', '-o', efi, 'boot/grub/grub.cfg=' + cfg); assert r.returncode == 0, r.stderr
    fat = t + '/esp.img'
    with open(fat, 'wb') as f: f.truncate(ESP[1] * 512)
    for c in (['mformat', '-i', fat, '-v', 'OTHER', '::'], ['mmd', '-i', fat, '::EFI', '::EFI/BOOT'], ['mcopy', '-i', fat, efi, '::EFI/BOOT/BOOTX64.EFI']):
        r = sh(*c); assert r.returncode == 0, r.stderr
    # its files
    d = t + '/root'; shutil.rmtree(d, ignore_errors=True); os.makedirs(d + '/etc'); os.makedirs(d + '/home/hugo'); open(d + '/etc/hostname', 'wb').write(HOSTNAME)
    open(d + '/home/hugo/thesis.bin', 'wb').write(os.urandom(5 << 20))
    ext = t + '/root.img'
    r = sh('mke2fs', '-q', '-t', 'ext4', '-O', '^metadata_csum_seed,^orphan_file', '-d', d, ext, '%dk' % (ROOT_[1] // 2)); assert r.returncode == 0, r.stderr
    with open(img, 'r+b') as f:
        f.seek(ESP[0] * 512); f.write(open(fat, 'rb').read()); f.seek(ROOT_[0] * 512); f.write(open(ext, 'rb').read())

def table(img):
    """the first copy of the partition table: (heading, its 128 lines)"""
    with open(img, 'rb') as f:
        f.seek(512); h = f.read(512); f.seek(1024); e = f.read(16384)
    return h, [e[i * 128:i * 128 + 128] for i in range(128)]

def kept(img, own=(P1, FREE[1])):
    """everything NeOS has no business with: sector 0, and every sector outside its own space and the two copies of the table"""
    size = os.path.getsize(img) // 512; h = hashlib.sha256()
    with open(img, 'rb') as f:
        h.update(f.read(512))
        for a, b in ((34, own[0]), (own[0] + own[1], size - 33)):
            f.seek(a * 512); left = (b - a) * 512
            while left:
                d = f.read(min(left, 1 << 20)); h.update(d); left -= len(d)
    return h.hexdigest()
def part(img, p):
    with open(img, 'rb') as f: f.seek(p[0] * 512); return hashlib.sha256(f.read(p[1] * 512)).hexdigest()
def whole(img):
    h = hashlib.sha256()
    with open(img, 'rb') as f:
        for d in iter(lambda: f.read(1 << 20), b''): h.update(d)
    return h.hexdigest()

def installer(img):
    return ti.Serial(['-m', '512', '-kernel', os.path.join(B, 'installer.bin'), '-initrd', ','.join(os.path.join(B, m) for m in ti.MODS)] + ti.drive_args('virtio', img))
def pick(s):
    s.expect('Press Enter to continue.', 90); time.sleep(0.3); s.send('\r')
    s.expect('Disks found:'); s.expect('1) '); s.line('Install on disk number', '1')

def refused(img, what, words, t):
    """a disk NeOS will not go beside: the reason is given, only the whole disk is offered, and looking changed nothing"""
    before = whole(img); s = installer(img)
    try:
        pick(s); s.expect('Choice (nothing is changed yet):', 30); said = s.buf_before.decode('latin-1')
        check(words in said and 'Free space of' not in said and '1) The whole disk' in said, what + ': the installer says why, and offers only the whole disk')
    finally: s.close()
    check(whole(img) == before, what + ': the disk is unchanged')

class VM(ts.VM):
    """a PC with UEFI firmware that keeps its settings in its own flash memory, as real ones do. (The firmware of tests/test_signed.py
    cannot write its flash and keeps them in a file on the first EFI partition instead: here that would be a write to the other system.)"""
    def __init__(self, img):
        import socket
        self.t = tempfile.mkdtemp(prefix='neos-beside-vm-'); self.fw = 'uefi'
        sock = self.t + '/qmp'; self.dbgp = self.t + '/dbg'; self.serp = self.t + '/serial'; open(self.dbgp, 'w').close()
        v = self.t + '/vars.fd'; shutil.copy(ts.VARS, v)
        a = ['qemu-system-x86_64', '-display', 'none', '-no-reboot', '-qmp', 'unix:%s,server,nowait' % sock, '-debugcon', 'file:' + self.dbgp, '-serial', 'file:' + self.serp,
             '-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'virtio-blk-pci,drive=d0', '-m', '1024', '-machine', 'q35', '-vga', 'none', '-device', 'ramfb',
             '-device', 'qemu-xhci', '-device', 'usb-kbd', '-drive', 'if=pflash,format=raw,readonly=on,file=' + ts.CODE, '-drive', 'if=pflash,format=raw,file=' + v]
        self.p = subprocess.Popen(a, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            if os.path.exists(sock): break
            time.sleep(0.1)
        self.s = socket.socket(socket.AF_UNIX); self.s.connect(sock); self.f = self.s.makefile('rw'); self.f.readline(); self.cmd('qmp_capabilities')

def start(img, neos, t):
    """start the disk on UEFI firmware. neos: choose NeOS in the other system's menu, unlock it and let it run. Returns what the serial port saw"""
    v = VM(img)
    def typ(text):
        for ch in text: v.hmp('sendkey ' + ('spc' if ch == ' ' else ch)); time.sleep(0.15)
    def dbg(): return open(v.dbgp).read()
    try:
        ok = v.wait(lambda: 'The other system' in v.screen(), 120)
        if not neos:
            v.wait(lambda: 'OTHER-SYSTEM-STARTED' in v.screen(), 60); time.sleep(3)
            return v.screen()
        if not ok: return 'no menu'
        time.sleep(1); v.hmp('sendkey down'); time.sleep(0.5); v.hmp('sendkey ret')
        if not v.wait(lambda: 'A' in dbg(), 120): return 'NeBoot did not come up: ' + v.screen()[-300:]
        time.sleep(2); typ(PW.decode()); v.hmp('sendkey ret')
        if not v.wait(lambda: 'E' in dbg(), 120): return 'the password did not open the drive'
        if neos == 'menu': return 'unlocked'
        if not v.wait(lambda: 'M' in dbg(), 240): return 'NeOS did not start'
        time.sleep(25)
        return 'started'
    finally: v.close()

def main():
    t = tempfile.mkdtemp(prefix='neos-beside-'); img = t + '/disk.img'
    make_disk(img, t)
    h0, e0 = table(img); sec0 = kept(img); parts0 = [part(img, p) for p in (ESP, ROOT_, HOME)]; all0 = whole(img)
    check(sh('sgdisk', '--verify', img).stdout.count('No problems found') == 1, 'the disk as the other system left it: three partitions, free space, a sound table')

    # --- looking, choosing wrongly, typing the wrong word, going back: nothing is written
    s = installer(img)
    try:
        pick(s); s.expect('Choice (nothing is changed yet):', 30); said = s.buf_before.decode('latin-1')
        check('EFI system partition 32 MiB' in said and 'Linux 48 MiB' in said and 'Linux 32 MiB' in said, 'the installer lists what is on the disk')
        check('1) Free space of 202 MiB. Everything listed above is kept.' in said and '2) The whole disk. EVERYTHING ON IT IS ERASED.' in said and '3)' not in said,
              'it offers the free space, whole MiB of it, and the whole disk')
        time.sleep(0.2); s.send('7\r'); s.expect('not one of the choices'); s.expect('Press Enter to continue.'); s.send('\r')
        s.line('Choice (nothing is changed yet):', '1')
        s.expect('anything else changes nothing:', 30); said = s.buf_before.decode('latin-1')
        check('What is already on it is not changed' in said and 'Free space of 202 MiB' in said and 'ERASE' not in said, 'the confirmation says what is kept and asks for INSTALL, not ERASE')
        time.sleep(0.2); s.send('install\r'); s.expect('Press Enter to continue.'); s.send('\r')
        s.line('anything else changes nothing:', 'ERASE'); s.expect('Press Enter to continue.'); s.send('\r')
        s.line('anything else changes nothing:', '\x1b')
        s.line('Choice (nothing is changed yet):', '2')
        s.expect('ALL DATA ON THIS DISK WILL BE ERASED', 30); s.line('anything else changes nothing:', 'INSTALL'); s.expect('Press Enter to continue.'); s.send('\r')
        s.line('anything else changes nothing:', '\x1b'); s.expect('Choice (nothing is changed yet):', 30)
    finally: s.close()
    check(whole(img) == all0, 'wrong choices, wrong words and going back: not one byte of the disk has changed')

    # --- the installation
    s = installer(img)
    try:
        pick(s); s.line('Choice (nothing is changed yet):', '1'); s.line('anything else changes nothing:', 'INSTALL')
        s.line('Password (8 to 63 characters):', PW.decode()); s.line('Type it again:', PW.decode()); s.line('Choice [1]:', '1')
        s.expect('INSTALL-OK', 300); out = s.buf_before.decode('latin-1')
        check('FAILED' not in out and 'installed beside what was on this disk' in out, 'the installer reports INSTALL-OK and says the other system was kept')
    finally: s.close()
    check(kept(img) == sec0, 'every sector outside the free space and the partition table is byte for byte what it was (sector 0 too)')
    check([part(img, p) for p in (ESP, ROOT_, HOME)] == parts0, "the other system's three partitions are byte for byte what they were")
    h1, e1 = table(img); size = SIZE
    new = [i for i in range(128) if e1[i] != e0[i]]
    check(new == [3, 4] and not any(e0[3]) and not any(e0[4]), 'the partition table: two empty lines were filled, every other line is the same bytes')
    check(h1[56:72] == h0[56:72] and h1[24:56] == h0[24:56] and h1[72:88] == h0[72:88] and h1[:16] == h0[:16], "the table's heading: the disk's name and its limits are the same; only the checksums changed")
    got = [(str(uuid.UUID(bytes_le=e1[i][:16])), *struct.unpack('<QQ', e1[i][32:48]), e1[i][56:].decode('utf-16-le').rstrip('\0')) for i in new]
    check(got == [('c12a7328-f81f-11d2-ba4b-00a0c93ec93b', P1, P2 - 1, 'NeOS start'), ('4e654f53-6472-6976-a5e1-7d1c0b9f2a36', P2, P2 + P2N - 1, 'NeOS')],
          "NeOS's two partitions fill the free space and nothing else")
    with open(img, 'rb') as f:
        f.seek((size - 33) * 512); eb = f.read(16384); hb = f.read(512)
    crc = lambda h: zlib.crc32(h[:16] + b'\0\0\0\0' + h[20:92])
    check(eb == b''.join(e1) and struct.unpack_from('<I', h1, 16)[0] == crc(h1) and struct.unpack_from('<I', hb, 16)[0] == crc(hb)
          and struct.unpack_from('<I', h1, 88)[0] == zlib.crc32(eb) == struct.unpack_from('<I', hb, 88)[0], 'both copies of the table are whole and the same')
    v = sh('sgdisk', '--verify', img).stdout
    check(v.count('No problems found') == 1, 'sgdisk finds no problem with the table' + ('' if 'No problems found' in v else ': ' + v[-300:]))
    ext = t + '/root-after.img'
    with open(img, 'rb') as f, open(ext, 'wb') as o: f.seek(ROOT_[0] * 512); o.write(f.read(ROOT_[1] * 512))
    check(sh('e2fsck', '-fn', ext).returncode == 0, "the other system's file system checks clean")
    off = '%s@@%d' % (img, P1 * 512); ls = sh('mdir', '-i', off, '-/', '-b', '::').stdout.lower().split()
    check('::/efi/boot/bootx64.efi' in ls and '::/boot/neos.bin' in ls and '::/boot/neos-b.bin' in ls, "NeOS's start partition holds its boot loader and both system slots")
    with open(img, 'rb') as f: f.seek(P2 * 512); hd = f.read(512)
    check(hd[:8] == b'NESECV01' and ns.unlock(hd, PW) is not None and ns.unlock(hd, b'wrong password') is None, 'the NeOS drive is sealed with the chosen password')

    # --- the other system, and NeOS
    scr = start(img, False, t)
    check('OTHER-SYSTEM-STARTED' in scr and 'OTHER-FILES-READ' in scr, 'the other system still starts first, by itself, and reads its files')
    r = start(img, True, t)
    check(r == 'started', 'NeOS starts from its own partitions, chosen in the other system\'s menu, and the password opens it' + ('' if r == 'started' else ': ' + r))
    check(kept(img) == sec0 and [part(img, p) for p in (ESP, ROOT_, HOME)] == parts0, 'after NeOS has run, the other system and every sector outside NeOS\'s space are still the same')
    check(table(img) == (h1, e1), 'and so is the partition table')
    with open(img, 'rb') as f:
        f.seek(P2 * 512); drive = f.read((ns.VOL_LBA + 64) * 512)
    hh = ns.parse_header(drive[:512]); e, p = ns.v2_places(0)
    sb = ns.v2_open(ns.unlock(drive[:512], PW), 0, drive[e:e + 128], drive[p:p + 4096])
    check(hh['nsec'] == (P2N - ns.VOL_LBA) // 8 * 8 and sb is not None and sb[:8] == b'NEFS0001', 'NeOS put its file system on its own partition and filled it, not the disk (%d MiB)' % (hh['nsec'] >> 11))
    scr = start(img, False, t)
    check('OTHER-SYSTEM-STARTED' in scr and 'OTHER-FILES-READ' in scr, 'the other system starts as before')

    # --- NeOS put back beside it
    with open(img, 'rb') as f: f.seek((P2 + ns.VOL_LBA) * 512); vol = hashlib.sha256(f.read((P2N - ns.VOL_LBA) * 512)).hexdigest()
    with open(img, 'r+b') as f: f.seek(P1 * 512); f.write(os.urandom(32768 * 512))
    s = installer(img)
    try:
        pick(s); s.expect('Choice (nothing is changed yet):', 30); said = s.buf_before.decode('latin-1')
        check('NeOS start 16 MiB' in said and '1) Repair the NeOS on this disk.' in said and '2) The whole disk.' in said, 'a disk that holds NeOS beside another system: repair is offered, and the whole disk')
        time.sleep(0.2); s.send('1\r'); s.line('anything else changes nothing:', 'REPAIR'); s.expect('REPAIR-OK', 300)
    finally: s.close()
    with open(img, 'rb') as f: f.seek((P2 + ns.VOL_LBA) * 512); vol2 = hashlib.sha256(f.read((P2N - ns.VOL_LBA) * 512)).hexdigest()
    check(kept(img) == sec0 and [part(img, p) for p in (ESP, ROOT_, HOME)] == parts0 and table(img) == (h1, e1), 'the repair changed nothing of the other system, sector 0 or the partition table')
    check(vol2 == vol, "the repair kept NeOS's sealed volume byte for byte")
    r = start(img, 'menu', t)
    check(r == 'unlocked', 'the repaired NeOS starts and the old password opens it' + ('' if r == 'unlocked' else ': ' + r))

    # --- the fence: an installer with a fault that makes it treat the disk as its own is stopped by the kernel
    src = open(os.path.join(B, 'installer-all.p')).read(); at = src.index('fn do_install'); line = '  bes = call gp_get GP_MODE\n'
    cut = src.index(line, at); src = src[:cut] + '  bes = 0\n' + src[cut + len(line):]
    open(t + '/broken-all.p', 'w').write(src)
    assert sh(sys.executable, os.path.join(ti.ROOT, 'tools/shake.py'), t + '/broken-all.p', t + '/broken.p').returncode == 0
    pc = os.environ.get('PC') or os.path.join(os.environ.get('PTYPE', os.path.join(ti.ROOT, '../P-Language')), 'bootstrap/pc-x86_64')
    with open(t + '/broken.p', 'rb') as i, open(t + '/broken.bin', 'wb') as o: assert subprocess.run([pc], stdin=i, stdout=o).returncode == 0
    fen = t + '/fence.img'; make_disk(fen, t); f0 = kept(fen); fp = [part(fen, p) for p in (ESP, ROOT_, HOME)]; ft = table(fen)
    s = ti.Serial(['-m', '512', '-kernel', t + '/broken.bin', '-initrd', ','.join(os.path.join(B, m) for m in ti.MODS)] + ti.drive_args('virtio', fen))
    try:
        pick(s); s.line('Choice (nothing is changed yet):', '1'); s.line('anything else changes nothing:', 'INSTALL')
        s.line('Password (8 to 63 characters):', PW.decode()); s.line('Type it again:', PW.decode()); s.line('Choice [1]:', '1')
        s.expect('INSTALL-FAILED', 300); out = s.buf_before.decode('latin-1')
        check('write error at sector' in out, 'an installer made to clear the start of the disk as if it had all of it: the kernel refuses the write and the installation stops')
    finally: s.close()
    check(kept(fen) == f0 and [part(fen, p) for p in (ESP, ROOT_, HOME)] == fp and table(fen) == ft, 'and the other system, sector 0 and the partition table are untouched by it')

    # --- disks NeOS will not go beside
    full = t + '/full.img'; make_disk(full, t)
    assert sh('sgdisk', '-n', '4:%d:%d' % (FREE[0], FREE[0] + FREE[1] - 1), '-t', '4:8300', full).returncode == 0
    s = installer(full); before = whole(full)
    try:
        pick(s); s.expect('Choice (nothing is changed yet):', 30); said = s.buf_before.decode('latin-1')
        check('no free space of at least 64 MiB' in said and 'Free space of' not in said and '1) The whole disk' in said, 'a full disk: the installer says to make room in the other system, and offers only the whole disk')
    finally: s.close()
    check(whole(full) == before, 'a full disk: unchanged')
    bad = t + '/bad.img'; shutil.copy(full, bad); make_disk(bad, t)
    with open(bad, 'r+b') as f: f.seek((SIZE - 20) * 512); f.write(b'\xff' * 512)        # one sector of the second copy of the table
    refused(bad, 'a disk whose two partition tables differ', 'damaged or unusual', t)
    # a table whose checksums are right but whose partitions run into each other is not relied on either
    make_disk(bad, t)
    with open(bad, 'r+b') as f:
        f.seek(1024); e = bytearray(f.read(16384)); struct.pack_into('<Q', e, 40, ROOT_[0] + 10); c = zlib.crc32(bytes(e))
        for at, ents in ((1, 2), (SIZE - 1, SIZE - 33)):
            f.seek(at * 512); h = bytearray(f.read(512)); struct.pack_into('<I', h, 88, c); struct.pack_into('<I', h, 16, 0); struct.pack_into('<I', h, 16, zlib.crc32(bytes(h[:92])))
            f.seek(at * 512); f.write(h); f.seek(ents * 512); f.write(e)
    refused(bad, 'a table with sound checksums whose partitions overlap', 'damaged or unusual', t)
    mbr = t + '/mbr.img'
    with open(mbr, 'wb') as f:
        f.write(os.urandom(SIZE * 512)); f.seek(0); f.write(b'\0' * 1024)
        f.seek(446); f.write(struct.pack('<B3sB3sII', 0x80, b'\xfe\xff\xff', 0x83, b'\xfe\xff\xff', 2048, 100000) + b'\0' * 48 + b'\x55\xaa')
    refused(mbr, 'a disk with the older MBR table', 'older kind of partition table', t)
    shutil.rmtree(t, ignore_errors=True)
    print('FAILED %d' % ti.fails if ti.fails else 'all checks passed: NeOS installs beside another system and leaves it untouched')
    sys.exit(1 if ti.fails else 0)
if __name__ == '__main__': main()
