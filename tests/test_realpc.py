#!/usr/bin/env python3
"""NeOS on a machine built like an ordinary PC of today, as far as QEMU can be one: UEFI firmware, no graphics chip NeOS knows (only
the firmware's picture), the disc written to a USB stick and started from it, no PS/2 port at all, the keyboard and mouse behind a
USB hub, four USB controllers of which three sit behind PCI bridges and a switch, an NVMe drive behind a bridge.
Checks that NeOS starts, finds all of it, takes keys from the keyboard, and deals with a keyboard pulled out and another plugged in.
With --log it starts the menu's third entry, the start-up log, and checks the hardware list and the way from there to the first screen.
Run: tests/test_realpc.py [--log] [file.iso]   (builds the ISO when none is given; about 2 minutes without KVM)"""
import os, shutil, socket, subprocess, sys, threading, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from qemu_driver import Q

LOG = '--log' in sys.argv
args = [a for a in sys.argv[1:] if a != '--log']
ISO = args[0] if args else 'build/neos.iso'
if not args: subprocess.run(['tools/build-iso.sh'], check=True, stdout=subprocess.DEVNULL)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)

code = next(p for p in ('/usr/share/OVMF/OVMF_CODE_4M.fd', '/usr/share/OVMF/OVMF_CODE.fd', '/usr/share/ovmf/OVMF.fd') if os.path.exists(p))
tmp = '/tmp/neos-realpc-%d' % os.getpid(); os.makedirs(tmp, exist_ok=True)
disk = tmp + '/nvme.img'; open(disk, 'wb').truncate(64 << 20)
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
      '-netdev', 'user,id=n0', '-device', 'e1000e,netdev=n0']

def start():
    q = Q.__new__(Q); q.lock = threading.Lock(); q.gpu = False
    sock = tmp + '/qmp.sock'; q.dbg_path = tmp + '/dbg.log'
    for f in (sock, q.dbg_path):
        if os.path.exists(f): os.remove(f)
    q.p = subprocess.Popen(['qemu-system-x86_64', *PC, '-qmp', 'unix:%s,server,nowait' % sock, '-debugcon', 'file:' + q.dbg_path])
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
        d = q.dbg(); shot(q, 'log')
        check('usb controllers running: 4' in d, 'all four USB controllers run, the three behind bridges included')
        check(d.count('\n  usb   ') == 4 and '\n  storage ' in d and '\n  network ' in d, 'the hardware list names USB, storage and network chips')
        check('usb keyboard attached' in d and 'usb hub attached' in d, 'the hub and the keyboard behind it are in the log')
        q.key('a')
        check(wait(q, 'key received: the keyboard works', limit=20), 'a key ends the log and is reported')
        check(wait(q, 'B', limit=60), 'the first screen follows')
        time.sleep(3); shot(q, 'after-log')
    else:
        check(wait(q, 'B', limit=180), 'NeOS starts from the USB stick under UEFI and shows its first screen')
        d = q.dbg()
        check(d.count('usb hub attached') == 1 and 'usb keyboard attached' in d and 'usb mouse attached' in d and 'usb tablet attached' in d
              and 'usb mass storage attached' in d, 'stick, hub, keyboard, mouse and tablet on four controllers are all found')
        check('attach failed' not in d, 'no device failed to start')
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
finally:
    q.close(); shutil.rmtree(tmp, ignore_errors=True)
print('\nall real PC tests passed' if not fails else '\n%d real PC tests failed' % len(fails))
sys.exit(1 if fails else 0)
