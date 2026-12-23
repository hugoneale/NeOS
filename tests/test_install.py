#!/usr/bin/env python3
"""Boots the NeOS installer in QEMU, answers its prompts over the serial port, then checks the disk from outside with an
independent Python implementation (MBR, FAT16 via mtools, GRUB, NeSecure header and volume) and boots the installed disk.
usage: tests/test_install.py [virtio|ahci|nvme|ide|all] [--iso]"""
import hashlib, os, subprocess, sys, time, struct, select, hashlib, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nesecure_ref as ns
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B = os.path.join(ROOT, 'build')
PW = b'correct horse battery'
MODS = ['inst/grub-mbr.bin', 'inst/grub-core.bin', 'inst/grub.cfg', 'neos-os.bin', 'assets.pak', 'bedrock.img']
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
    if kind == 'ide': return ['-drive', 'file=%s,format=raw,if=ide' % img]

def run_installer(kind, img, pw=PW, policy='1', iso=False, wrong_first=True):
    a = ['-m', '512']
    if iso: a += ['-cdrom', os.path.join(B, 'neos.iso'), '-boot', 'd', '-qmp', 'unix:/tmp/neos-iso-qmp.sock,server,nowait']
    else: a += ['-kernel', os.path.join(B, 'installer.bin'), '-initrd', ','.join(os.path.join(B, m) for m in MODS)]
    s = Serial(a + drive_args(kind, img))
    try:
        if iso:     # the GRUB menu: second entry is "Install NeOS to a disk"
            import socket, json
            for _ in range(100):
                if os.path.exists('/tmp/neos-iso-qmp.sock'): break
                time.sleep(0.1)
            q = socket.socket(socket.AF_UNIX); q.connect('/tmp/neos-iso-qmp.sock'); f = q.makefile('rw'); f.readline()
            def hmp(c):
                f.write(json.dumps({'execute': 'human-monitor-command', 'arguments': {'command-line': c}}) + '\n'); f.flush(); f.readline()
            f.write(json.dumps({'execute': 'qmp_capabilities'}) + '\n'); f.flush(); f.readline()
            time.sleep(2); hmp('sendkey down'); time.sleep(0.5); hmp('sendkey ret')
        s.expect('Press Enter to continue.', 90); time.sleep(0.3); s.send('\r')
        s.expect('Disks found:'); s.expect('1) ')
        s.line('Install on disk number', '1')
        s.line('anything else goes back:', 'erase')                       # wrong: goes back to the welcome screen
        s.expect('Press Enter to continue.'); s.send('\r')
        s.line('Install on disk number', '1')
        s.line('anything else goes back:', 'ERASE')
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
        return s.buf
    finally:
        s.close()

def sh(*a): return subprocess.run(a, capture_output=True, text=True)

def check_disk(img, pw=PW, policy=0, wipen=0):
    d = open(img, 'rb')
    mbr = d.read(512)
    check(mbr[510:512] == b'\x55\xaa', 'MBR signature')
    ents = [struct.unpack('<B3sB3sII', mbr[446 + 16 * i:462 + 16 * i]) for i in range(4)]
    check(ents[0][0] == 0x80 and ents[0][2] == 0x0e and ents[0][4] == 2048 and ents[0][5] == 32768, 'p1: active FAT16 at 2048, 16 MiB')
    size = os.path.getsize(img) // 512
    check(ents[1][2] == 0xda and ents[1][4] == 34816 and ents[1][5] == size - 34816, 'p2: NeOS drive from 34816 to the end')
    check(ents[2][2] == 0 and ents[3][2] == 0, 'no other partitions')
    boot = open(os.path.join(B, 'inst/grub-mbr.bin'), 'rb').read()
    check(mbr[:440] == boot[:440], 'MBR boot code is GRUB boot.img')
    core = open(os.path.join(B, 'inst/grub-core.bin'), 'rb').read()
    d.seek(512); check(d.read(len(core)) == core, 'GRUB core image embedded at sector 1')
    off = '%s@@%d' % (img, 2048 * 512)
    ls = sh('mdir', '-i', off, '-/', '::')
    check('NEOS' in ls.stdout and 'GRUB' in ls.stdout and 'CFG' in ls.stdout.upper(), 'FAT16 holds /boot/neos.bin and /boot/grub/grub.cfg')
    with tempfile.TemporaryDirectory() as t:
        subprocess.run(['mcopy', '-i', off, '::boot/neos.bin', t + '/k'], check=True)
        subprocess.run(['mcopy', '-i', off, '::boot/grub/grub.cfg', t + '/c'], check=True)
        check(open(t + '/k', 'rb').read() == open(os.path.join(B, 'neos-os.bin'), 'rb').read(), '/boot/neos.bin is the OS image')
        check(open(t + '/c', 'rb').read() == open(os.path.join(B, 'inst/grub.cfg'), 'rb').read(), '/boot/grub/grub.cfg')
    base = 34816 * 512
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
    d.seek(base + 16400 * 512); check(d.read(len(bed)) == bed, 'Bedrock at drive sector 16400')

def fat_hash(img):
    with open(img, 'rb') as f: f.seek(2048 * 512); return hashlib.sha256(f.read(32768 * 512)).hexdigest()

def boot_installed(kind, img, pw=PW):
    """GRUB from the MBR loads NeBoot from the FAT16 partition; NeBoot finds the NeOS partition (through ATA PIO on IDE, the
    kernel block drivers otherwise), refuses a wrong password and opens the volume with the right one."""
    import socket, json, threading
    from qemu_driver import Q
    class QI(Q):
        def __init__(self):
            sock = '/tmp/neboot-qmp.sock'; self.dbg_path = '/tmp/neboot-dbg.log'
            if os.path.exists(sock): os.remove(sock)
            open('/tmp/neboot-dbg.log', 'w').close()
            self.lock = threading.Lock()
            self.p = subprocess.Popen(['qemu-system-x86_64', '-m', '512', '-vga', 'std', '-display', 'none', '-no-reboot', '-boot', 'c',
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
        q.shot('/tmp/neos-inst-boot.ppm')
        check(True, 'GRUB -> NeBoot from the installed disk shows "Type Password to Access"')
        q.typ('wrongpass'); q.press('ret'); q.wait_for('K', 1, 30); q.wait_for('A', 2, 60)
        check(q.count('E') == 0, 'a wrong password is refused')
        q.typ(pw.decode()); q.press('ret'); q.wait_for('E', 1, 90)
        check(True, 'the installer password reaches the NeBoot menu')
        # let the countdown start NeOS: it puts its file system on the installed drive and nowhere else
        fat = fat_hash(img)
        q.wait_for('M', 1, 180); time.sleep(15)
        check(fat_hash(img) == fat, 'the boot partition is untouched after NeOS has started')
        with open(img, 'rb') as f:
            f.seek(34816 * 512); drive = f.read((ns.VOL_LBA + 64) * 512); h = ns.parse_header(drive[:512])
        room = os.path.getsize(img) // 512 - 34816 - ns.VOL_LBA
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

def main():
    kinds = [a for a in sys.argv[1:] if not a.startswith('--')] or ['virtio']
    if kinds == ['all']: kinds = ['virtio', 'ahci', 'nvme', 'ide']
    for kind in kinds:
        print('== %s' % kind, flush=True)
        img = '/tmp/neos-inst-%s.img' % kind
        if os.path.exists(img): os.remove(img)
        with open(img, 'wb') as f: f.truncate(128 << 20)
        out = run_installer(kind, img, iso='--iso' in sys.argv)
        check(True, 'installer reported INSTALL-OK on %s' % kind)
        check_disk(img)
        boot_installed(kind, img)
    print('FAILED %d' % fails if fails else 'all install checks passed')
    sys.exit(1 if fails else 0)
main()
