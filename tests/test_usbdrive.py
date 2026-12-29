#!/usr/bin/env python3
"""USB drives while NeOS runs: the kernel (command line `usbdrive`) writes and reads back every USB drive in its block table,
round after round, and this test pulls sticks out and puts them back in the middle.   python3 tests/test_usbdrive.py [name ...]
  replug   a stick is pulled out and put back: the reader in the middle only sees a pause
  other    another stick in its place is another drive: the first one's row answers "gone", never with the other's sectors
  second   a second stick plugged in later is a second drive, also behind a hub
  reader   a card reader with two slots is two drives, and a card that cannot be written is refused with "read-only"
  card     a card taken out of its slot and put back: the reader of that slot waits, the other slot goes on """
import json, os, re, select, socket, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
TMP = tempfile.mkdtemp(prefix='neos-usbdrive-')
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def image(name, mib, mark):
    p = os.path.join(TMP, name)
    with open(p, 'wb') as f:
        f.write(mark.ljust(512, b'\0')); f.truncate(mib << 20)
    return p

class VM:
    def __init__(self, devs):
        self.sock = os.path.join(TMP, 'qmp.sock')
        if os.path.exists(self.sock): os.remove(self.sock)
        self.p = subprocess.Popen(['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-no-reboot',
                                   '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-append', 'usbdrive', '-qmp', 'unix:%s,server,nowait' % self.sock, *devs],
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        for _ in range(100):
            if os.path.exists(self.sock): break
            time.sleep(0.1)
        s = socket.socket(socket.AF_UNIX); s.connect(self.sock); self.f = s.makefile('rw'); self.f.readline(); self.qmp('qmp_capabilities')
        self.buf = ''
    def qmp(self, cmd, **args):
        self.f.write(json.dumps({'execute': cmd, 'arguments': args}) + '\n'); self.f.flush()
        while True:
            r = json.loads(self.f.readline())
            if 'return' in r or 'error' in r: return r
    def pump(self, limit):
        t = time.time()
        while time.time() - t < limit:
            r, _, _ = select.select([self.p.stdout], [], [], 0.2)
            if r:
                d = os.read(self.p.stdout.fileno(), 65536)
                if not d: break
                self.buf += d.decode(errors='replace')
    def wait(self, pattern, limit, start=0):
        """the first match of pattern in what the kernel said from position start on, or None"""
        t = time.time()
        while True:
            m = re.search(pattern, self.buf[start:], re.M)
            if m or time.time() - t >= limit: return m
            self.pump(0.3)
    def here(self): return len(self.buf)
    def end(self):
        self.p.kill(); self.p.wait()

def blockdev(node, path, ro=False):
    return ['-blockdev', 'driver=file,node-name=%s,filename=%s%s' % (node, path, ',read-only=on' if ro else '')]

def t_replug():
    a = image('a.img', 8, b'STICK-A')
    vm = VM(['-device', 'qemu-xhci,id=x', *blockdev('na', a), '-device', 'usb-storage,drive=na,id=s1,bus=x.0,port=1'])
    try:
        check('replug: the stick is a drive and its rounds go well', bool(vm.wait(r'^D\d+ ok 5 back 0', 120)), vm.buf[-800:])
        at = vm.here()
        vm.qmp('device_del', id='s1')
        check('replug: pulling it out is noticed', bool(vm.wait('usb device removed', 20, at)), vm.buf[-600:])
        vm.pump(2.5)                                      # a round is waiting for the drive now
        vm.qmp('device_add', driver='usb-storage', drive='na', id='s2', bus='x.0', port='2')
        m = vm.wait(r'^D\d+ ok \d+ back 1', 30, at)
        check('replug: put back in another socket, the same row goes on', bool(m), vm.buf[-600:])
        vm.wait(r'^D\d+ ok \d+ back 1\n(.*\n)*D\d+ ok \d+ back 1\n(.*\n)*D\d+ ok', 20, at)
        rest = vm.buf[at:]
        check('replug: no round failed, the reader only saw a pause', ' rc ' not in rest and 'FAIL' not in rest, rest[-600:])
        check('replug: it is still one drive', 'drives 2' not in vm.buf, vm.buf[-600:])
    finally: vm.end()

def t_other():
    a = image('a.img', 8, b'STICK-A'); b = image('b.img', 8, b'STICK-B')
    vm = VM(['-device', 'qemu-xhci,id=x', *blockdev('na', a), *blockdev('nb', b), '-device', 'usb-storage,drive=na,id=s1,bus=x.0,port=1'])
    try:
        check('other: the stick works', bool(vm.wait(r'^D0 ok 3 back 0', 120)), vm.buf[-800:])
        at = vm.here()
        vm.qmp('device_del', id='s1')
        vm.wait('usb device removed', 20, at)
        vm.qmp('device_add', driver='usb-storage', drive='nb', id='s2', bus='x.0', port='1')
        check('other: a different stick of the same size in the same socket is a second drive', bool(vm.wait(r'^drives 2', 30, at)), vm.buf[-600:])
        check('other: the first drive answers "gone" (19) once the wait is over', bool(vm.wait(r'^D0 rc 19', 40, at)), vm.buf[-600:])
        check('other: and the new one is written and read on its own row', bool(vm.wait(r'^D1 ok \d+ back 0', 20, at)), vm.buf[-600:])
        vm.end()
        with open(a, 'rb') as f: da = f.read(512)
        with open(b, 'rb') as f: db = f.read(512)
        check('other: neither first sector was touched', da.startswith(b'STICK-A') and db.startswith(b'STICK-B'))
    finally: vm.end()

def t_second():
    a = image('a.img', 8, b'STICK-A'); b = image('b.img', 16, b'STICK-B'); c = image('c.img', 4, b'STICK-C')
    vm = VM(['-device', 'qemu-xhci,id=x', '-device', 'usb-hub,bus=x.0,port=3,id=hub', *blockdev('na', a), *blockdev('nb', b), *blockdev('nc', c),
             '-device', 'usb-storage,drive=na,id=s1,bus=x.0,port=1'])
    try:
        check('second: one drive at the start', bool(vm.wait(r'^drives 1', 120)) and bool(vm.wait(r'^D0 ok 2', 30)), vm.buf[-800:])
        at = vm.here()
        vm.qmp('device_add', driver='usb-storage', drive='nb', id='s2', bus='x.0', port='2')
        check('second: a stick plugged in later is a second drive', bool(vm.wait(r'^drives 2', 30, at)) and bool(vm.wait(r'^D1 ok', 20, at)), vm.buf[-600:])
        vm.qmp('device_add', driver='usb-storage', drive='nc', id='s3', bus='x.0', port='3.2')
        check('second: and one behind a hub a third', bool(vm.wait(r'^drives 3', 30, at)) and bool(vm.wait(r'^D2 ok', 20, at)), vm.buf[-600:])
        vm.wait(r'^D2 ok \d+ back 0\n(.*\n)*D2 ok', 20, at)
        check('second: every round on all three went well', ' rc ' not in vm.buf, vm.buf[-600:])
    finally: vm.end()

def t_reader():
    a = image('a.img', 8, b'CARD-A'); b = image('b.img', 12, b'CARD-B')
    vm = VM(['-device', 'qemu-xhci,id=x', *blockdev('na', a), *blockdev('nb', b, ro=True), '-device', 'usb-bot,id=bot,bus=x.0,port=1',
             '-device', 'scsi-hd,bus=bot.0,lun=0,drive=na', '-device', 'scsi-hd,bus=bot.0,lun=1,drive=nb'])
    try:
        check('reader: two slots are two drives', bool(vm.wait(r'^drives 2', 120)), vm.buf[-800:])
        check('reader: the first card is written and read', bool(vm.wait(r'^D0 ok 3', 30)), vm.buf[-600:])
        check('reader: the card that cannot be written says so (30)', bool(vm.wait(r'^D1 rc 30', 30)), vm.buf[-600:])
        check('reader: and the first card never failed', not re.search(r'^D0 rc', vm.buf, re.M), vm.buf[-600:])
    finally: vm.end()

def t_card():
    a = image('a.img', 8, b'CARD-A'); b = image('b.img', 12, b'CARD-B')
    vm = VM(['-device', 'qemu-xhci,id=x', *blockdev('na', a), *blockdev('nb', b), '-device', 'usb-bot,id=bot,bus=x.0,port=1',
             '-device', 'scsi-hd,bus=bot.0,lun=0,drive=na', '-device', 'scsi-hd,bus=bot.0,lun=1,drive=nb,removable=on,id=card'])
    try:
        check('card: both slots hold a card and both are drives', bool(vm.wait(r'^drives 2', 120)) and bool(vm.wait(r'^D1 ok 3 back 0', 30)), vm.buf[-800:])
        at = vm.here()
        r1 = vm.qmp('blockdev-open-tray', id='card', force=True); r2 = vm.qmp('blockdev-remove-medium', id='card')
        check('card: the emulator took the card out', 'return' in r1 and 'return' in r2, str((r1, r2)))
        vm.pump(4)
        check('card: nothing failed while the card is out: the reader waits', ' rc ' not in vm.buf[at:], vm.buf[-600:])
        r1 = vm.qmp('blockdev-insert-medium', id='card', **{'node-name': 'nb'}); r2 = vm.qmp('blockdev-close-tray', id='card')
        check('card: put back, the same row goes on and no round failed', 'return' in r1 and bool(vm.wait(r'^D1 ok \d+ back 1', 30, at)) and ' rc ' not in vm.buf[at:], vm.buf[-600:])
    finally: vm.end()

ALL = {'card': t_card, 'replug': t_replug, 'other': t_other, 'second': t_second, 'reader': t_reader}
for n in (sys.argv[1:] or list(ALL)): ALL[n]()
print()
print('FAILED: ' + ', '.join(fails) if fails else 'all usb drive tests passed')
sys.exit(1 if fails else 0)
