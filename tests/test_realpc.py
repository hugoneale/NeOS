#!/usr/bin/env python3
"""NeOS on a machine built like an ordinary PC of today, as far as QEMU can be one: UEFI firmware, no graphics chip NeOS knows (only
the firmware's picture), the disc written to a USB stick and started from it, no PS/2 port at all, the keyboard and mouse behind a
USB hub, four USB controllers of which three sit behind PCI bridges and a switch, an NVMe drive behind a bridge.
Checks that NeOS starts, finds all of it, takes keys from the keyboard, and deals with a keyboard pulled out and another plugged in.
With --log it starts the menu's third entry, the start-up log, and checks the hardware list and the way from there to the first screen.
With --desktop it goes on from the first screen: sets a password, makes an account, signs in and opens the Terminal.
Both drives of the PC (NVMe and SATA) are laid out as Windows leaves them; every run checks that not one byte of them changed.
Run: tests/test_realpc.py [--log | --desktop] [file.iso]   (builds the ISO when none is given; about 2 minutes without KVM)"""
import hashlib, os, shutil, struct, zlib, socket, subprocess, sys, threading, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from qemu_driver import Q

LOG = '--log' in sys.argv
DESKTOP = '--desktop' in sys.argv
args = [a for a in sys.argv[1:] if not a.startswith('--')]
ISO = args[0] if args else 'build/neos.iso'
if not args: subprocess.run(['tools/build-iso.sh'], check=True, stdout=subprocess.DEVNULL)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)

code = next(p for p in ('/usr/share/OVMF/OVMF_CODE_4M.fd', '/usr/share/OVMF/OVMF_CODE.fd', '/usr/share/ovmf/OVMF.fd') if os.path.exists(p))
tmp = '/tmp/neos-realpc-%d' % os.getpid(); os.makedirs(tmp, exist_ok=True)
def windows_drive(path, seed):
    """A drive as Windows leaves it: a GPT with an EFI partition (FAT), a reserved one and an NTFS one, and data in them."""
    import random, uuid
    rnd = random.Random(seed); n = (64 << 20) // 512; d = bytearray(64 << 20)
    d[446:462] = struct.pack('<B3sB3sII', 0, b'\0\2\0', 0xee, b'\xff\xff\xff', 1, n - 1); d[510:512] = b'\x55\xaa'
    parts = [('c12a7328-f81f-11d2-ba4b-00a0c93ec93b', 2048, 34815), ('e3c9e316-0b5c-4db8-817d-f92df00215ae', 34816, 36863),
             ('ebd0a0a2-b9e5-4433-87c0-68b6b72699c7', 36864, n - 2049)]
    ent = b''.join(struct.pack('<16s16sQQQ72s', uuid.UUID(t).bytes_le, rnd.randbytes(16), a, b, 0, b'') for t, a, b in parts).ljust(16384, b'\0')
    guid = rnd.randbytes(16)
    for me, other, at in ((1, n - 1, 2), (n - 1, 1, n - 33)):
        h = struct.pack('<8sIIIIQQQQ16sQIII', b'EFI PART', 0x10000, 92, 0, 0, me, other, 34, n - 34, guid, at, 128, 128, zlib.crc32(ent))
        h = h[:16] + struct.pack('<I', zlib.crc32(h)) + h[20:]
        d[me * 512:me * 512 + 92] = h; d[at * 512:at * 512 + 16384] = ent
    for _, a, b in parts: d[a * 512:a * 512 + (1 << 20)] = rnd.randbytes(1 << 20)
    fat = b'\xeb\x58\x90MSDOS5.0' + struct.pack('<HBHBHHBHHHII', 512, 1, 32, 2, 0, 0, 0xf8, 0, 63, 255, 2048, 32768)
    b = 2048 * 512; d[b:b + len(fat)] = fat
    d[b + 510:b + 512] = b'\x55\xaa'
    b = 36864 * 512; d[b:b + 11] = b'\xeb\x52\x90NTFS    '; d[b + 510:b + 512] = b'\x55\xaa'
    assert len(d) == n * 512                                   # a backup table out of place is put right by the firmware itself
    open(path, 'wb').write(d)
def digest(path): return hashlib.sha256(open(path, 'rb').read()).hexdigest()
disk, sata = tmp + '/nvme.img', tmp + '/sata.img'
windows_drive(disk, 1); windows_drive(sata, 2)
before = [digest(disk), digest(sata)]
kvm = ['-enable-kvm', '-cpu', 'host'] if os.access('/dev/kvm', os.W_OK) else ['-cpu', 'max']
PC = ['-M', 'q35,i8042=off', *kvm, '-smp', '4', '-m', '2048', '-vga', 'none', '-display', 'none', '-device', 'ramfb', '-no-reboot',
      '-drive', 'if=pflash,format=raw,readonly=on,file=' + code,
      # the USB stick NeOS starts from, on the first controller
      '-drive', 'if=none,id=stick,file=%s,format=raw,readonly=on' % ISO, '-device', 'qemu-xhci,id=xa',
      '-device', 'usb-storage,drive=stick,bus=xa.0,port=1,bootindex=0',
      # three more controllers behind a bridge and a switch, as on an AMD board; the keyboard and mouse hang on a hub of the last
      '-device', 'pcie-root-port,id=rp1,chassis=1', '-device', 'pcie-root-port,id=rp2,chassis=2', '-device', 'pcie-root-port,id=rp3,chassis=3',
      '-device', 'x3130-upstream,id=up,bus=rp2', '-device', 'xio3130-downstream,id=dn1,bus=up,chassis=4', '-device', 'xio3130-downstream,id=dn2,bus=up,chassis=5',
      '-device', 'qemu-xhci,id=xb,bus=rp1', '-device', 'qemu-xhci,id=xc,bus=dn1', '-device', 'nec-usb-xhci,id=xd,bus=dn2',
      '-device', 'usb-tablet,bus=xb.0',
      '-device', 'usb-hub,bus=xd.0,port=1', '-device', 'usb-kbd,bus=xd.0,port=1.1,id=kb', '-device', 'usb-mouse,bus=xd.0,port=1.2',
      '-drive', 'if=none,id=nv,file=%s,format=raw' % disk, '-device', 'nvme,drive=nv,serial=neos1,bus=rp3',
      '-drive', 'if=none,id=sa,file=%s,format=raw' % sata, '-device', 'ide-hd,drive=sa,bus=ide.0',
      '-netdev', 'user,id=n0']
# the wired chip of the first real PC is a Realtek RTL8125, which QEMU does not have. With NEOS_QEMU_8125 set to a QEMU built by
# tests/qemu-rtl8125/build.sh the PC gets that stand-in behind a bridge, and the test also checks the log's line about it and
# that NeOS leases an address through it. Without, an Intel card as before.
Q8125 = os.environ.get('NEOS_QEMU_8125', '')
QEMU = [Q8125, '-L', '/usr/share/qemu', '-L', '/usr/share/seabios'] if Q8125 else ['qemu-system-x86_64']
pcap = tmp + '/net.pcap'
if Q8125: PC += ['-device', 'pci-bridge,id=pb,chassis_nr=9', '-device', 'rtl8125,netdev=n0,bus=pb,addr=1',
                 '-object', 'filter-dump,id=fd,netdev=n0,file=' + pcap]
else: PC += ['-device', 'e1000e,netdev=n0']
def dhcp_acked():
    # a DHCP acknowledge (message type 5) sent to the PC in the capture
    import struct
    try: d = open(pcap, 'rb').read()
    except OSError: return False
    o = 24
    while o + 16 <= len(d):
        n = struct.unpack('<I', d[o + 8:o + 12])[0]; f = d[o + 16:o + 16 + n]; o += 16 + n
        if f[12:14] == b'\x08\x00' and f[23:24] == b'\x11' and f[34:36] == b'\x00\x43' and b'\x35\x01\x05' in f[282:]: return True
    return False

def start():
    q = Q.__new__(Q); q.lock = threading.Lock(); q.gpu = False
    sock = tmp + '/qmp.sock'; q.dbg_path = tmp + '/dbg.log'
    for f in (sock, q.dbg_path):
        if os.path.exists(f): os.remove(f)
    q.p = subprocess.Popen([*QEMU, *PC, '-qmp', 'unix:%s,server,nowait' % sock, '-debugcon', 'file:' + q.dbg_path])
    for _ in range(100):
        if os.path.exists(sock): break
        time.sleep(0.1)
    q.s = socket.socket(socket.AF_UNIX); q.s.connect(sock); q.f = q.s.makefile('rw'); q.f.readline(); q.cmd('qmp_capabilities')
    return q
def wait(q, text, n=1, limit=120):
    t = time.time()
    while q.dbg().count(text) < n and time.time() - t < limit: time.sleep(0.2)
    return q.dbg().count(text) >= n
def shot(q, name):
    from PIL import Image
    q.shot(tmp + '/s.ppm'); time.sleep(0.5); Image.open(tmp + '/s.ppm').save('build/realpc-%s.png' % name)

q = start()
try:
    if LOG:
        t = time.time()                                        # the menu's last entry: the arrow key also stops the countdown
        while time.time() - t < 40 and 'NeOS' not in q.dbg(): q.key('down'); time.sleep(0.4)
        q.key('ret')
        check(wait(q, 'Press a key'), 'the start-up log comes up and reaches its end')
        check('processor clock, MHz: ' in q.dbg() and ', known from the ' in q.dbg(), 'the log names the processor clock and what it was measured with (boot/clock.p)')
        d = q.dbg(); shot(q, 'log')
        check('usb controllers running: 4' in d, 'all four USB controllers run, the three behind bridges included')
        check(d.count('\n  usb   ') == 4 and '\n  storage ' in d and '\n  network ' in d, 'the hardware list names USB, storage and network chips')
        check('usb keyboard attached' in d and 'usb hub attached' in d, 'the hub and the keyboard behind it are in the log')
        if Q8125: check('Realtek RTL8125: chip version 641 (8125B), address 52:54:00:12:34:56' in d and 'cable: link, address from the router: 10.0.2.15' in d,
                        'the log says the RTL8125 runs, its version and address, that the cable has a link and the address the router gave')
        q.key('a')
        check(wait(q, 'key received: the keyboard works', limit=20), 'a key ends the log and is reported')
        check(wait(q, 'B', limit=60), 'the first screen follows')
        time.sleep(3); shot(q, 'after-log')
    elif DESKTOP:
        check(wait(q, 'B', limit=180), 'NeOS starts from the USB stick under UEFI and shows its first screen')
        time.sleep(1)
        for _ in range(2): q.typ('NeOS-Quantum-2026'); q.press('ret'); time.sleep(1)
        check(wait(q, 'p1', limit=180), 'the password is taken and the desktop part starts')
        time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
        q.typ('hugopass123'); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in('hugopass123'); q.terminal(); q.typ('services'); q.press('ret', settle=3)
        shot(q, 'desktop'); time.sleep(10)
        check(q.alive(), 'the desktop runs')
    else:
        check(wait(q, 'B', limit=180), 'NeOS starts from the USB stick under UEFI and shows its first screen')
        d = q.dbg()
        check(d.count('usb hub attached') == 1 and 'usb keyboard attached' in d and 'usb mouse attached' in d and 'usb tablet attached' in d
              and 'usb mass storage attached' in d, 'stick, hub, keyboard, mouse and tablet on four controllers are all found')
        check('attach failed' not in d, 'no device failed to start')
        if Q8125:
            t = time.time()
            while not dhcp_acked() and time.time() - t < 60: time.sleep(1)
            check(dhcp_acked(), 'NeOS leases an address through the RTL8125 stand-in')
        time.sleep(2); n = q.count('k')
        for ch in 'neos': q.key(ch); time.sleep(0.3)
        t = time.time()
        while q.count('k') < n + 4 and time.time() - t < 20: time.sleep(0.2)
        check(q.count('k') >= n + 4, 'keys typed on the keyboard behind the hub arrive (no PS/2 port in this PC)')
        shot(q, 'typed')
        q.cmd('device_del', id='kb')
        check(wait(q, 'usb device removed', limit=30), 'pulling the keyboard out is noticed')
        q.cmd('device_add', driver='usb-kbd', bus='xb.0', id='kb2')
        check(wait(q, 'usb keyboard attached', n=2, limit=40), 'a keyboard plugged into another controller is brought in')
        time.sleep(1); n = q.count('k')
        for ch in 'ab': q.key(ch); time.sleep(0.3)
        t = time.time()
        while q.count('k') < n + 2 and time.time() - t < 20: time.sleep(0.2)
        check(q.count('k') >= n + 2, 'and its keys arrive')
    q.close()
    for p, h, what in ((disk, before[0], 'NVMe'), (sata, before[1], 'SATA')):
        check(digest(p) == h, 'not one byte of the Windows %s drive was changed' % what)
finally:
    q.close(); shutil.rmtree(tmp, ignore_errors=True)
print('\nall real PC tests passed' if not fails else '\n%d real PC tests failed' % len(fails))
sys.exit(1 if fails else 0)
