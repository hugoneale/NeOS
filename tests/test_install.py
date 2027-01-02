#!/usr/bin/env python3
"""Boots the NeOS installer in QEMU, answers its prompts over the serial port, then checks the disk from outside with an
independent Python implementation (GPT, FAT16 via mtools, GRUB, NeSecure header and volume) and boots the installed disk, on BIOS and on
UEFI firmware (OVMF, with no graphics adapter NeOS knows, only the firmware's picture).
usage: tests/test_install.py [virtio|ahci|nvme|ide|usb|all] [--iso] [--uefi] [--stick]      --uefi: installs from the ISO on UEFI firmware too
       usb: the target is a USB drive; --stick: the installer itself is started from a USB stick made from the ISO
Needs build/neos.iso and what it is made of: tools/build-iso.sh"""
import hashlib, os, subprocess, sys, time, struct, select, tempfile, uuid, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nesecure_ref as ns
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B = os.path.join(ROOT, 'build')
PW = b'correct horse battery'
MODS = ['inst/grub-mbr.bin', 'inst/grub-core.bin', 'inst/neos.bin.sig', 'inst/neos.bin', 'assets.pak', 'bedrock.img', 'inst/bootx64.efi', 'inst/secureboot.cer', 'inst/neos.env']
fails = 0
def check(ok, what):
    global fails
    print(('ok   ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails += 1

class Serial:
    def __init__(self, args):
        self.p = subprocess.Popen(['qemu-system-x86_64'] + args + ['-serial', 'stdio', '-display', 'none', '-no-reboot'],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open("/tmp/qerr.log","w"))
        os.set_blocking(self.p.stdout.fileno(), False)
        self.buf = b''
    def expect(self, text, timeout=60):
        t = time.time(); text = text.encode()
        while text not in self.buf:
            if time.time() - t > timeout:
                raise TimeoutError('waiting for %r, got %r' % (text, self.buf[-1500:]))
            r, _, _ = select.select([self.p.stdout], [], [], 0.2)
            if r:
                d = self.p.stdout.read(65536)
                if d: self.buf += d.replace(b'\0', b'')
            elif self.p.poll() is not None: break
        i = self.buf.find(text)
        if i < 0: raise EOFError('qemu ended waiting for %r: %r' % (text, self.buf[-1500:]))
        self.buf_before = self.buf[:i]
        self.buf = self.buf[i + len(text):]
    def send(self, s):
        for ch in s:
            self.p.stdin.write(bytes([ch]) if isinstance(ch, int) else ch.encode()); self.p.stdin.flush(); time.sleep(0.03)
    def line(self, prompt, answer, timeout=60):
        self.expect(prompt, timeout); time.sleep(0.2); self.send(answer + '\r')
    def close(self):
        self.p.kill(); self.p.wait()

def drive_args(kind, img):
    if kind == 'virtio': return ['-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'virtio-blk-pci,drive=d0']
    if kind == 'ahci': return ['-machine', 'q35', '-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'ich9-ahci,id=a', '-device', 'ide-hd,drive=d0,bus=a.0']
    if kind == 'nvme': return ['-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'nvme,drive=d0,serial=neos0']
    # a USB drive on a controller of its own; the firmware starts from it (bootindex) when there is nothing else to start from
    if kind == 'usb': return ['-drive', 'file=%s,format=raw,if=none,id=d0' % img, '-device', 'qemu-xhci,id=ux', '-device', 'usb-storage,drive=d0,bus=ux.0,port=1,bootindex=1']
    if kind == 'ide': return ['-drive', 'file=%s,format=raw,if=ide' % img]

def uefi_args(kind):
    code = next(f for f in ('/usr/share/OVMF/OVMF_CODE_4M.fd', '/usr/share/OVMF/OVMF_CODE.fd') if os.path.exists(f))
    # the keyboard is on USB: OVMF puts that controller and an NVMe drive above 4 GiB, as firmware in real PCs does
    v = '/tmp/neos-inst-vars.fd'; open(v, 'wb').write(open(code.replace('CODE', 'VARS'), 'rb').read())     # a PC that never saw this drive
    return ([] if kind == 'ahci' else ['-machine', 'q35']) + ['-vga', 'none', '-device', 'ramfb', '-device', 'qemu-xhci', '-device', 'usb-kbd', '-drive', 'if=pflash,format=raw,readonly=on,file=' + code,
        '-drive', 'if=pflash,format=raw,file=' + v]

def run_installer(kind, img, pw=PW, policy='1', iso=False, uefi=False):
    a = ['-m', '512']
    if uefi: a = ['-m', '1024'] + uefi_args(kind)
    if iso == 'stick':
        # the disc as a USB stick that can be written, which is what a PC is installed from: it must not be offered as a target
        stick = '/tmp/neos-inst-stick.img'; open(stick, 'wb').write(open(os.path.join(B, 'neos.iso'), 'rb').read())
        a += ['-drive', 'file=%s,format=raw,if=none,id=st' % stick, '-device', 'qemu-xhci,id=us', '-device', 'usb-storage,drive=st,bus=us.0,port=1,bootindex=0',
              '-qmp', 'unix:/tmp/neos-iso-qmp.sock,server,nowait']
    elif iso: a += ['-cdrom', os.path.join(B, 'neos.iso'), '-boot', 'd', '-qmp', 'unix:/tmp/neos-iso-qmp.sock,server,nowait']
    else: a += ['-kernel', os.path.join(B, 'installer.bin'), '-initrd', ','.join(os.path.join(B, m) for m in MODS)]
    if os.path.exists('/tmp/neos-iso-qmp.sock'): os.remove('/tmp/neos-iso-qmp.sock')
    s = Serial(a + drive_args(kind, img))
    try:
        if iso:     # the GRUB menu: second entry is "Install NeOS to a disk"
            import socket, json
            for _ in range(100):
                if os.path.exists('/tmp/neos-iso-qmp.sock'): break
                time.sleep(0.1)
            q = socket.socket(socket.AF_UNIX); q.connect('/tmp/neos-iso-qmp.sock'); f = q.makefile('rw'); f.readline()
            def hmp(c):
                f.write(json.dumps({'execute': 'human-monitor-command', 'arguments': {'command-line': c}}) + '\n'); f.flush()
                while not {'return', 'error'} & json.loads(f.readline()).keys(): pass       # events come in between: this is the answer, so a picture is complete
            f.write(json.dumps({'execute': 'qmp_capabilities'}) + '\n'); f.flush(); f.readline()
            if uefi:      # the menu counts down from 3 after the firmware is done, on the serial port too in OVMF
                s.expect('NeOS (run from this disc)', 120); time.sleep(0.5)
            else: time.sleep(2)
            hmp('sendkey down'); time.sleep(0.5); hmp('sendkey ret')
        s.expect('Press Enter to continue.', 90); time.sleep(0.3); s.send('\r')
        s.expect('Disks found:'); s.expect('1) ')
        if kind == 'usb':
            s.expect('USB drive 128 MiB')
            if iso == 'stick':
                s.expect('Install on disk number'); listed = s.buf_before
                check(b'2) ' not in listed and b'not listed: a USB drive that holds the NeOS disc' in listed, 'the stick the installer was started from is not offered as a target')
                s.send('\r'); s.expect('Disks found:')
        if iso: time.sleep(2); check_screen(hmp, 'disk', uefi)
        s.line('Install on disk number', '1')
        s.line('anything else changes nothing:', 'erase')                 # wrong: asked again
        s.expect('Press Enter to continue.'); s.send('\r')
        s.line('anything else changes nothing:', '\x1b')                  # Escape goes one question back
        s.line('Install on disk number', '1')
        s.line('anything else changes nothing:', 'ERASE')
        s.line('Password (8 to 63 characters):', 'short')
        s.expect('needs 8 to 63'); s.expect('Press Enter to continue.'); s.send('\r')
        s.line('Password (8 to 63 characters):', pw.decode())
        s.line('Type it again:', pw.decode() + 'x')
        s.expect('differ'); s.expect('Press Enter to continue.'); s.send('\r')
        s.line('Password (8 to 63 characters):', pw.decode())
        s.line('Type it again:', pw.decode())
        s.line('Choice [1]:', policy)
        if policy == '2': s.line('[10]:', '7')
        s.expect('INSTALL-OK', 240)
        if iso: time.sleep(2); check_screen(hmp, 'done', uefi)
        return s.buf
    finally:
        s.close()

def check_screen(hmp, name, uefi):
    """the installer's picture on the firmware's screen: a light sheet in the pale pink room of Soda Fluid, with a cherry button or bar"""
    from PIL import Image
    path = '/tmp/neos-inst.ppm'; kind = 'uefi' if uefi else 'bios'
    hmp('screendump ' + path); time.sleep(1)
    im = Image.open(path).convert('RGB'); im.save('build/install-%s-%s.png' % (kind, name)); all_ = im.width * im.height
    px = im.getcolors(1 << 24); light = sum(c for c, p in px if min(p) > 235) / all_; room = sum(c for c, (r, g, b) in px if r > 205 and 8 < r - b < 70 and g < 240) / all_
    red = sum(c for c, (r, g, b) in px if r > 150 and g < 60 and b < 80)
    check(light > 0.12 and room > 0.3 and red > 300, 'the installer shows its %s screen (%s, %d x %d)' % (name, kind, *im.size))

def sh(*a): return subprocess.run(a, capture_output=True, text=True)

def check_disk(img, pw=PW, policy=0, wipen=0):
    d = open(img, 'rb')
    mbr = d.read(512); size = os.path.getsize(img) // 512
    boot = open(os.path.join(B, 'inst/grub-mbr.bin'), 'rb').read()
    check(mbr[:440] == boot[:440] and mbr[510:512] == b'\x55\xaa', 'sector 0: GRUB boot.img')
    ents = [struct.unpack('<B3sB3sII', mbr[446 + 16 * i:462 + 16 * i]) for i in range(4)]
    check(ents[0] == (0, b'\0\2\0', 0xee, b'\xff\xff\xff', 1, size - 1) and not any(mbr[462:510]), 'sector 0: one entry over the whole disk that keeps old tools off')
    def gpt(at):
        d.seek(at * 512); h = d.read(512)
        sig, rev, n, crc, _, me, alt, first, last, guid, ent, cnt, es, ecrc = struct.unpack('<8sIIIIQQQQ16sQIII', h[:92])
        d.seek(ent * 512); t = d.read(cnt * es)
        good = sig == b'EFI PART' and rev == 0x10000 and zlib.crc32(h[:16] + b'\0\0\0\0' + h[20:n]) == crc and zlib.crc32(t) == ecrc and me == at and not any(h[92:])
        return good, alt, first, last, uuid.UUID(bytes_le=guid), ent, t
    a, b = gpt(1), gpt(size - 1)
    check(a[0] and a[1] == size - 1 and a[5] == 2, 'the GPT is valid: signature, both checksums, places')
    check(b[0] and b[1] == 1 and b[5] == size - 33 and b[2:5] == a[2:5] and b[6] == a[6], 'the second GPT at the end is valid and the same')
    parts = [struct.unpack('<16s16sQQQ72s', a[6][i * 128:i * 128 + 128]) for i in range(128)]
    got = [(str(uuid.UUID(bytes_le=p[0])), p[2], p[3], p[5].decode('utf-16-le').rstrip('\0')) for p in parts if any(p[0])]
    check(got == [('c12a7328-f81f-11d2-ba4b-00a0c93ec93b', 2048, 67583, 'NeOS start'), ('4e654f53-6472-6976-a5e1-7d1c0b9f2a36', 67584, size - 35, 'NeOS'),
                  ('21686148-6449-6e6f-744e-656564454649', 34, 2047, 'BIOS boot')], 'partitions: EFI system, NeOS up to the second GPT, BIOS boot')
    ids = [uuid.UUID(bytes_le=p[1]) for p in parts[:3]] + [a[4]]
    check(len(set(ids)) == 4 and all(u.version == 4 for u in ids), 'every partition and the disk have a random GUID of their own')
    core = open(os.path.join(B, 'inst/grub-core.bin'), 'rb').read()
    d.seek(34 * 512); check(d.read(len(core)) == core, 'GRUB core image in the BIOS boot partition')
    off = '%s@@%d' % (img, 2048 * 512)
    ls = sh('mdir', '-i', off, '-/', '-b', '::').stdout.split()
    check(sorted(x.lower() for x in ls if not x.endswith('/')) == ['::/boot/neos-b.bin', '::/boot/neos-b.bin.sig', '::/boot/neos.bin', '::/boot/neos.bin.sig', '::/boot/neos.env', '::/efi/boot/bootx64.efi', '::/neos.cer'],
          'FAT16 holds GRUB for UEFI, two system slots with their signatures, the state file and the certificate, and nothing else: no configuration file for GRUB to obey')
    with tempfile.TemporaryDirectory() as t:
        for path, name, what in (('boot/neos.bin', 'neos.bin', 'the OS image'), ('boot/neos.bin.sig', 'neos.bin.sig', "its signature"),
                                 ('boot/neos-b.bin', 'neos.bin', 'the same OS image, in the second slot'), ('boot/neos-b.bin.sig', 'neos.bin.sig', "its signature"),
                                 ('boot/neos.env', 'neos.env', 'the state file: slot a is the system'),
                                 ('EFI/BOOT/BOOTX64.EFI', 'bootx64.efi', 'GRUB for UEFI'), ('NEOS.CER', 'secureboot.cer', 'the Secure Boot certificate')):
            r = sh('mcopy', '-i', off, '::' + path, t + '/f')
            check(r.returncode == 0 and open(t + '/f', 'rb').read() == open(os.path.join(B, 'inst', name), 'rb').read(), '/%s is %s' % (path, what))
            if r.returncode == 0: os.remove(t + '/f')
        subprocess.run(['mcopy', '-i', off, '::boot/neos.bin', t + '/neos.bin'], check=True); subprocess.run(['mcopy', '-i', off, '::boot/neos.bin.sig', t + '/neos.bin.sig'], check=True)
        check(sh(sys.executable, os.path.join(ROOT, 'tools/bootkeys.py'), 'verify', t + '/neos.bin').returncode == 0, 'the signature on the drive is this build\'s signature of the OS image on the drive')
    base = 67584 * 512
    d.seek(base); h = d.read(512)
    check(h[:8] == b'NESECV01' and ns.parse_header(h)['nsec'] == ns.NSEC, 'NeSecure header, 4096-sector volume')
    key = ns.unlock(h, pw)
    check(key is not None, 'the chosen password unlocks the volume (Python reference)')
    check(ns.unlock(h, b'wrong password') is None, 'a wrong password does not')
    words = struct.unpack('<3Q', h[128:152])
    check(words[0] == 0x3130564c4f50454e and words[1] == policy and words[2] == wipen, 'wipe policy recorded (%d, %d)' % (policy, wipen))
    if key:
        ok = True
        for s in (1, 77, 4096):
            d.seek(base + (ns.VOL_LBA + s - 1) * 512)
            ok &= ns.crypt_sector(key, s, d.read(512)) == ns.volume_plain(s)
        check(ok, 'volume sectors decrypt to the NeOS volume content')
    assets = open(os.path.join(B, 'assets.pak'), 'rb').read(); bed = open(os.path.join(B, 'bedrock.img'), 'rb').read()
    d.seek(base + 16 * 512); check(d.read(len(assets)) == assets, 'asset pack at drive sector 16')
    d.seek(base + 32784 * 512); check(d.read(len(bed)) == bed, 'Bedrock at drive sector 32784')

def fat_hash(img):
    with open(img, 'rb') as f: f.seek(2048 * 512); return hashlib.sha256(f.read(65536 * 512)).hexdigest()

def boot_installed(kind, img, pw=PW, uefi=False, old=False):
    """GRUB (from sector 0, or BOOTX64.EFI on UEFI) loads NeBoot from the FAT16 partition; NeBoot finds the NeOS partition (through ATA PIO on IDE, the
    kernel block drivers otherwise), refuses a wrong password and opens the volume with the right one."""
    import socket, json, threading
    from qemu_driver import Q
    class QI(Q):
        def __init__(self):
            sock = '/tmp/neboot-qmp.sock'; self.dbg_path = '/tmp/neboot-dbg.log'
            if os.path.exists(sock): os.remove(sock)
            open('/tmp/neboot-dbg.log', 'w').close()
            self.lock = threading.Lock()
            self.p = subprocess.Popen(['qemu-system-x86_64', '-m', '512', '-display', 'none', '-no-reboot', *(uefi_args(kind) if uefi else ['-vga', 'std', '-boot', 'c']), *(['-kernel', os.path.join(B, 'neos-os.bin')] if old else []),
                '-qmp', 'unix:%s,server,nowait' % sock, '-debugcon', 'file:/tmp/neboot-dbg.log'] + drive_args(kind, img),
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            for _ in range(100):
                if os.path.exists(sock): break
                time.sleep(0.1)
            self.s = socket.socket(socket.AF_UNIX); self.s.connect(sock)
            self.f = self.s.makefile('rw'); self.f.readline(); self.cmd('qmp_capabilities')
    q = QI()
    try:
        q.wait_for('A', 1, 90)
        if old:
            q.typ(pw.decode()); q.press('ret'); q.wait_for('E', 1, 90); q.wait_for('M', 1, 180)
            check(True, 'a drive with the MBR of earlier installers: the password opens it and its file system is there')
            q.p.kill(); q.p.wait(); return
        q.shot('/tmp/neos-inst-boot.ppm')
        check(True, ('UEFI' if uefi else 'BIOS') + ' -> GRUB -> NeBoot from the installed disk shows "Type Password to Access"')
        q.typ('wrongpass'); q.press('ret'); q.wait_for('K', 1, 30); q.wait_for('A', 2, 60)
        check(q.count('E') == 0, 'a wrong password is refused')
        q.typ(pw.decode()); q.press('ret'); q.wait_for('E', 1, 90)
        check(True, 'the installer password reaches the NeBoot menu')
        # let the countdown start NeOS: it puts its file system on the installed drive and nowhere else
        fat = fat_hash(img)
        q.wait_for('M', 1, 180); time.sleep(15)
        check(fat_hash(img) == fat, 'the boot partition is untouched after NeOS has started')
        with open(img, 'rb') as f:
            f.seek(67584 * 512); drive = f.read((ns.VOL_LBA + 64) * 512); h = ns.parse_header(drive[:512])
        room = os.path.getsize(img) // 512 - 34 - 67584 - ns.VOL_LBA
        check(h['nsec'] == room // 8 * 8, 'the volume fills the partition (%d MiB)' % (h['nsec'] >> 11))
        e, p = ns.v2_places(0)
        sb = ns.v2_open(ns.unlock(drive[:512], pw), 0, drive[e:e + 128], drive[p:p + 4096])
        check(sb is not None and sb[:8] == b'NEFS0001', 'the file system is on the NeOS partition')
        q.p.kill(); q.p.wait(); q = QI()
        q.wait_for('A', 1, 90); q.typ(pw.decode()); q.press('ret'); q.wait_for('E', 1, 90)
        q.press('down'); q.press('ret')
        t = time.time()
        while time.time() - t < 90 and 'v1' not in q.dbg() and 'v0' not in q.dbg(): time.sleep(0.5)
        check('v1' in q.dbg(), 'Bedrock finds the installed drive healthy')
    except TimeoutError as e:
        check(False, 'installed disk boot: %s (debug console %r)' % (e, q.dbg()[-60:]))
    q.p.kill(); q.p.wait()

def old_table(img):
    """turn the partition table into the one the installer wrote before it knew GPT: an MBR with types 0x0e and 0xda"""
    size = os.path.getsize(img) // 512
    with open(img, 'r+b') as f:
        f.seek(446); f.write(struct.pack('<B3sB3sII', 0x80, b'\xfe\xff\xff', 0x0e, b'\xfe\xff\xff', 2048, 65536))
        f.write(struct.pack('<B3sB3sII', 0, b'\xfe\xff\xff', 0xda, b'\xfe\xff\xff', 67584, size - 34 - 67584) + b'\0' * 32)
        f.seek(512); f.write(b'\0' * 512 * 33); f.seek((size - 33) * 512); f.write(b'\0' * 512 * 33)

def main():
    kinds = [a for a in sys.argv[1:] if not a.startswith('--')] or ['virtio']
    if kinds == ['all']: kinds = ['virtio', 'ahci', 'nvme', 'ide']
    uefi = '--uefi' in sys.argv
    for kind in kinds:
        print('== %s' % kind, flush=True)
        img = '/tmp/neos-inst-%s.img' % kind
        if os.path.exists(img): os.remove(img)
        with open(img, 'wb') as f: f.truncate(128 << 20)
        out = run_installer(kind, img, iso='stick' if '--stick' in sys.argv else (uefi or '--iso' in sys.argv), uefi=uefi)
        check(True, 'installer reported INSTALL-OK on %s' % kind)
        check_disk(img)
        boot_installed(kind, img)
        boot_installed(kind, img, uefi=True)                    # the same drive in the other kind of PC
        old_table(img); boot_installed(kind, img, old=True)
    print('FAILED %d' % fails if fails else 'all install checks passed')
    sys.exit(1 if fails else 0)
if __name__ == '__main__': main()        # tests/test_rules.py imports the Serial class above
