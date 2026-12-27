#!/usr/bin/env python3
"""Boots the NeOS kernel in QEMU with an xHCI controller and USB keyboard, mouse, tablet and mass storage, and checks
enumeration, the HID parser (mouse, tablet, precision touchpad, keyboard), mass storage read/write, and real input
events injected over QMP.   python3 tests/test_usb.py"""
import json, os, select, socket, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

img = os.path.join(tempfile.gettempdir(), 'neos-usb-test.img')
with open(img, 'wb') as f:
    d = bytearray(1 << 20); d[0:8] = b'NEOSUSB0'
    f.write(d)

DEV = ['-device', 'qemu-xhci,p2=8,p3=4', '-device', 'usb-kbd,id=kbd', '-device', 'usb-mouse,id=mouse',
       '-device', 'usb-tablet,id=tab', '-drive', 'if=none,id=u0,file=%s,format=raw' % img, '-device', 'usb-storage,drive=u0']
def qemu(append=None, qmp=None, devs=True):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot']
    if devs: cmd += DEV
    if append: cmd += ['-append', append]
    if qmp: cmd += ['-qmp', 'unix:%s,server,nowait' % qmp]
    return subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

# 1. boot self tests with the devices present
p = qemu()
try: out, _ = p.communicate(timeout=120)
except subprocess.TimeoutExpired:
    p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
check('boot self tests pass with USB devices', 'all tests passed' in out and 'FAIL' not in out, out[-1500:])
for name, text in [('pci scan', 'pci bus scan finds'), ('xhci runs', 'xhci controller resets and runs'),
                   ('keyboard enumerates', 'usb keyboard attached'), ('mouse enumerates', 'usb mouse attached'),
                   ('tablet enumerates', 'usb tablet attached'), ('mass storage enumerates', 'usb mass storage attached, sectors 2048'),
                   ('hid keyboard to scan codes', 'hid keyboard report becomes scan code set 2'),
                   ('hid mouse report decode', 'hid mouse buttons and relative motion'),
                   ('hid tablet and descriptor parser', 'hid report descriptor parser'),
                   ('touchpad swipe', 'touchpad swipe moves the pointer'), ('touchpad tap', 'touchpad tap becomes a click'),
                   ('touchpad scroll', 'touchpad two-finger motion becomes scroll'),
                   ('mass storage read', 'usb mass storage reads a known sector'), ('mass storage write', 'usb mass storage write reads back')]:
    check(name, text in out, out[-1200:] if text not in out else '')
check('mass storage sector 0 is NEOSUSB0', 'usb ms sector 0: 4e454f5355534230' in out)
with open(img, 'rb') as f:
    f.seek(3 * 512); data = f.read(512)
check('written sector reached the disk image', data[:4] == bytes([13, 20, 27, 34]), repr(data[:8]))

# 2. no USB hardware: the same kernel boots and the parser tests still pass
p = qemu(devs=False)
try: out, _ = p.communicate(timeout=120)
except subprocess.TimeoutExpired:
    p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
check('boots without a USB controller', 'all tests passed' in out and 'no xhci controller' in out, out[-800:])

# 3. real input events through the xHCI interrupt endpoints
sock = '/tmp/neos-usb-qmp.sock'
if os.path.exists(sock): os.remove(sock)
p = qemu(append='usbtest', qmp=sock)
for _ in range(100):
    if os.path.exists(sock): break
    time.sleep(0.1)
s = socket.socket(socket.AF_UNIX); s.connect(sock); f = s.makefile('rw'); f.readline()
def qmp(cmd, **args):
    f.write(json.dumps({'execute': cmd, 'arguments': args}) + '\n'); f.flush()
    while True:
        r = json.loads(f.readline())
        if 'return' in r or 'error' in r: return r
qmp('qmp_capabilities')
buf = ''
t0 = time.time()
def pump(until, limit):
    global buf
    t = time.time()
    while until not in buf:
        r, _, _ = select.select([p.stdout], [], [], min(limit, 0.3))
        if r: buf += os.read(p.stdout.fileno(), 65536).decode(errors='replace')
        if time.time() - t >= limit: break
pump('usb input test ready', 90)
check('kernel reached the input test', 'usb input test ready' in buf, buf[-600:])
time.sleep(0.3)
def key(k):
    for down in (True, False):
        qmp('input-send-event', events=[{'type': 'key', 'data': {'down': down, 'key': {'type': 'qcode', 'data': k}}}])
        time.sleep(0.05)
for k in ['a', 'b']: key(k)
for i in range(3):
    qmp('input-send-event', events=[{'type': 'rel', 'data': {'axis': 'x', 'value': 9}}, {'type': 'rel', 'data': {'axis': 'y', 'value': -4}}])
    time.sleep(0.08)
for xv in (16384, 8192, 24576):
    qmp('input-send-event', events=[{'type': 'abs', 'data': {'axis': 'x', 'value': xv}}, {'type': 'abs', 'data': {'axis': 'y', 'value': 32767}}])
    time.sleep(0.08)
try:
    rest, _ = p.communicate(timeout=30); buf += rest
except subprocess.TimeoutExpired:
    p.kill(); rest, _ = p.communicate(); buf += rest
lines = buf.splitlines()
keys = [l[1:] for l in lines if l.startswith('K')]
ptrs = [int(l[1:], 16) for l in lines if l.startswith('P') and len(l) == 17]
check('usb keyboard: a make, break, b make (set 2)', keys[:6] == ['1c', 'f0', '1c', '32', 'f0', '32'], str(keys))
rel = [w for w in ptrs if w & 15 == 0]
ab = [w for w in ptrs if w & 15 == 1]
check('usb mouse: relative motion arrives', any(((w >> 16) & 0xffff) == 9 and ((w >> 32) & 0xffff) == 0xfffc for w in rel), str([hex(w) for w in rel]))
check('usb tablet: absolute position arrives', any(((w >> 16) & 0xffff) == 16384 and ((w >> 32) & 0xffff) == 32767 for w in ab), str([hex(w) for w in ab]))
check('usb tablet: other positions scale correctly', any(((w >> 16) & 0xffff) == 24576 for w in ab) and any(((w >> 16) & 0xffff) == 8192 for w in ab), str([hex(w) for w in ab]))

# 4. more reports than a transfer ring has places: 150 key presses (300 reports) and more than 600 tablet positions
if os.path.exists(sock): os.remove(sock)
p = qemu(append='usbtest usblong', qmp=sock)
for _ in range(100):
    if os.path.exists(sock): break
    time.sleep(0.1)
s = socket.socket(socket.AF_UNIX); s.connect(sock); f = s.makefile('rw'); f.readline(); qmp('qmp_capabilities')
buf = ''; pump('usb input test ready', 90); time.sleep(0.3)
def more(n):
    for i in range(n):
        try:
            if i % 8 < 2 and presses[0] < 300:
                qmp('input-send-event', events=[{'type': 'key', 'data': {'down': presses[0] % 2 == 0, 'key': {'type': 'qcode', 'data': 'a'}}}]); presses[0] += 1
            qmp('input-send-event', events=[{'type': 'abs', 'data': {'axis': 'x', 'value': 1000 + (i * 97) % 30000}}, {'type': 'abs', 'data': {'axis': 'y', 'value': 9000}}])
        except (OSError, ValueError): return                    # the kernel has seen enough and stopped
        time.sleep(0.02); pump('\0', 0)
presses = [0]; more(1600)
try: rest, _ = p.communicate(timeout=10)
except subprocess.TimeoutExpired: p.kill(); rest, _ = p.communicate()
lines = (buf + rest).splitlines()
keys = sum(l.startswith('K') and len(l) == 3 for l in lines); ptrs = sum(l.startswith('P') and len(l) == 17 for l in lines)
check('usb keyboard and tablet go on after 255 reports each (%d key bytes, %d positions)' % (keys, ptrs), keys >= 420 and ptrs >= 600)

NEVER = '\x01never\x02'                                     # pump until the time is up
# 5. a real PC: the keyboard sits behind a hub (two of them here), and things are plugged in and pulled out while NeOS runs
if os.path.exists(sock): os.remove(sock)
HUB = ['-device', 'qemu-xhci,id=x', '-device', 'usb-hub,bus=x.0,port=1', '-device', 'usb-hub,bus=x.0,port=1.2',
       '-device', 'usb-kbd,bus=x.0,port=1.2.1,id=hk', '-device', 'usb-tablet,bus=x.0,port=1.1']
p = subprocess.Popen(['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-no-reboot',
                      '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', *HUB, '-append', 'usbtest usblong', '-qmp', 'unix:%s,server,nowait' % sock],
                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
for _ in range(100):
    if os.path.exists(sock): break
    time.sleep(0.1)
s = socket.socket(socket.AF_UNIX); s.connect(sock); f = s.makefile('rw'); f.readline(); qmp('qmp_capabilities')
buf = ''; pump('usb input test ready', 90); time.sleep(0.3)
check('two hubs, and the keyboard and tablet behind them, enumerate',
      buf.count('usb hub attached, ports 8') == 2 and 'usb keyboard attached' in buf and 'usb tablet attached' in buf, buf[-600:])
def klines(): return [l[1:] for l in buf.splitlines() if l.startswith('K') and len(l) == 3]
def wait_keys(n, limit=20):
    t = time.time()
    while len(klines()) < n and time.time() - t < limit: pump(NEVER, 0.2)
key('a'); wait_keys(3)
check('a key typed behind two hubs arrives', klines()[:3] == ['1c', 'f0', '1c'], str(klines()))
qmp('input-send-event', events=[{'type': 'key', 'data': {'down': True, 'key': {'type': 'qcode', 'data': 'b'}}}]); wait_keys(4)
qmp('device_del', id='hk'); pump('usb device removed', 20)
check('pulling the keyboard out is noticed', 'usb device removed' in buf, buf[-400:])
wait_keys(6, 5)
check('the key that was held is let go', klines()[3:6] == ['32', 'f0', '32'], str(klines()))
before = buf.count('usb keyboard attached')
qmp('device_add', driver='usb-kbd', bus='x.0', port='1.2.3', id='hk2')
t = time.time()
while buf.count('usb keyboard attached') == before and time.time() - t < 30: pump(NEVER, 0.3)
check('plugging a keyboard into the hub brings it in', buf.count('usb keyboard attached') == before + 1, buf[-400:])
time.sleep(0.5); n = len(klines()); key('c'); wait_keys(n + 3)
check('and its keys arrive', klines()[n:n + 3] == ['21', 'f0', '21'], str(klines()[n:]))
before = buf.count('usb mouse attached')
qmp('device_add', driver='usb-mouse', bus='x.0', port='3', id='m2')
t = time.time()
while buf.count('usb mouse attached') == before and time.time() - t < 30: pump(NEVER, 0.3)
check('plugging a mouse into the controller itself brings it in', buf.count('usb mouse attached') == before + 1, buf[-400:])
gone = buf.count('usb device removed')
qmp('device_del', id='m2')
t = time.time()
while buf.count('usb device removed') == gone and time.time() - t < 20: pump(NEVER, 0.3)
check('and pulling it out is noticed', buf.count('usb device removed') == gone + 1, buf[-400:])
p.kill(); p.communicate()


print('\nall usb tests passed' if not fails else '\n%d usb tests failed' % len(fails))
sys.exit(1 if fails else 0)
