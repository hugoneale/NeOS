#!/usr/bin/env python3
"""Game controllers: boots the NeOS kernel in QEMU with four made-up controllers on its xHCI controller (tests/usb_fake.py: an
Xbox 360 pad, an Xbox One pad, a DualShock 4 and an ordinary HID pad) and checks that each is found, gets a place, and that
what is pressed on it arrives as the one layout of kernel/pad.p.   python3 tests/test_pads.py"""
import os, select, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from usb_fake import FakeUsb, Ds4, DualSense, PlainPad, Xbox360, XboxOne

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

BTN = ['a', 'b', 'x', 'y', 'lb', 'rb', 'back', 'start', 'l3', 'r3', 'up', 'down', 'left', 'right', 'guide', 'more']
def state(names=(), lt=0, rt=0, lx=0, ly=0, rx=0, ry=0):
    w = sum(1 << BTN.index(n) for n in names) | lt << 16 | rt << 24
    for k, v in enumerate((lx, ly, rx, ry)): w |= (v & 255) << (32 + 8 * k)
    return w
def show(w):
    s8 = lambda v: v - 256 if v > 127 else v
    return '%s lt %d rt %d sticks %s' % ('+'.join(n for i, n in enumerate(BTN) if w >> i & 1) or '-', w >> 16 & 255, w >> 24 & 255,
                                         [s8(w >> (32 + 8 * k) & 255) for k in range(4)])

class Run:
    def __init__(self, pads, append='padtest', hub=False):
        self.pads = pads
        cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-no-reboot',
               '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-device', 'qemu-xhci,id=x,p2=8,p3=4', '-append', append]
        if hub: cmd += ['-device', 'usb-hub,bus=x.0,port=1']
        for i, p in enumerate(pads):
            cmd += p.qemu_args('p%d' % i, 'bus=x.0,port=1.%d' % (i + 1) if hub else None)
        self.p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.buf = ''
    def pump(self, until, limit):
        t = time.time()
        while not until():
            r, _, _ = select.select([self.p.stdout], [], [], 0.05)
            if r:
                d = os.read(self.p.stdout.fileno(), 65536)
                if not d: break
                self.buf += d.decode(errors='replace')
            if time.time() - t >= limit: break
        return until()
    def lines(self, letter):
        return [(int(l[1]), int(l[3:], 16)) for l in self.buf.splitlines() if len(l) == 19 and l[0] == letter and l[2] == ' ']
    def last(self, place):
        v = [w for i, w in self.lines('J') if i == place]
        return v[-1] if v else None
    def expect(self, name, place, want, limit=5):
        ok = self.pump(lambda: self.last(place) == want, limit)
        got = self.last(place)
        check(name, ok, 'wanted %016x %s\ngot    %s' % (want, show(want), 'nothing' if got is None else '%016x %s' % (got, show(got))))
    def end(self):
        try: self.p.communicate(timeout=20)
        except subprocess.TimeoutExpired: self.p.kill(); self.p.communicate()
        for p in self.pads: p.close()

x360, xone, ds4, plain = Xbox360(), XboxOne(), Ds4(), PlainPad()
fakes = [FakeUsb(d) for d in (x360, xone, ds4, plain)]
f360, fone, fds4, fplain = fakes
r = Run(fakes)
r.pump(lambda: 'game controller test ready' in r.buf, 120)
check('the kernel passes its own tests and reaches the controller test', 'game controller test ready' in r.buf and 'FAIL' not in r.buf, r.buf[-1500:])
check('four controllers are found', r.buf.count('usb game controller attached') == 4, r.buf[-1500:])
r.pump(lambda: len(r.lines('G')) >= 4, 10)
info = dict(r.lines('G'))
kinds = sorted(w >> 32 for w in info.values())
check('each has a place of its own and says what it is', len(info) == 4 and kinds == [10, 10, 11, 12], str({k: hex(v) for k, v in info.items()}))
if len(info) != 4:
    r.p.kill(); r.end(); print('\n%d failed: without the controllers there is nothing more to test' % len(fails)); sys.exit(1)
def place(dev):
    for i, w in info.items():
        if w & 0xffffffff == (dev.vendor | dev.product << 16): return i
    return -1
p360, pone, pds4, pplain = place(x360), place(xone), place(ds4), place(plain)
check('vendor and product of each are known', min(p360, pone, pds4, pplain) >= 0, str({k: hex(v) for k, v in info.items()}))
for f in fakes: f.wait_ready(20)

# Xbox 360
f360.send(Xbox360.report(['a']))
r.expect('Xbox 360: A', p360, state(['a']))
f360.send(Xbox360.report(['b', 'x', 'y', 'lb', 'rb']))
r.expect('Xbox 360: B, X, Y and both shoulders', p360, state(['b', 'x', 'y', 'lb', 'rb']))
f360.send(Xbox360.report(['up', 'left', 'l3', 'r3', 'guide']))
r.expect('Xbox 360: up, left, both sticks pressed, the middle button', p360, state(['up', 'left', 'l3', 'r3', 'guide']))
f360.send(Xbox360.report(['down', 'right'], lt=255, rt=64))
r.expect('Xbox 360: down, right, triggers', p360, state(['down', 'right'], lt=255, rt=64))
f360.send(Xbox360.report([], lx=32767, ly=32767, rx=-32768, ry=-32768))
r.expect('Xbox 360: sticks, up on the stick is negative y', p360, state([], lx=127, ly=-127, rx=-127, ry=127))
f360.send(Xbox360.report([]))
r.expect('Xbox 360: everything let go', p360, state([]))

# Xbox One and Series
check('Xbox One: it was told to switch on', r.pump(lambda: xone.on, 5), str(fone.received))
fone.send(XboxOne.report(['a', 'y', 'menu']))
r.expect('Xbox One: A, Y, menu', pone, state(['a', 'y', 'start']))
fone.send(XboxOne.report(['b', 'x', 'view', 'lb', 'rb', 'l3', 'r3']))
r.expect('Xbox One: B, X, view, shoulders, sticks pressed', pone, state(['b', 'x', 'back', 'lb', 'rb', 'l3', 'r3']))
fone.send(XboxOne.report(['up', 'right'], lt=1023, rt=512, lx=-32768, ly=32767, rx=16384, ry=-16384))
r.expect('Xbox One: directions, triggers and sticks', pone, state(['up', 'right'], lt=255, rt=128, lx=-127, ly=-127, rx=64, ry=64))
n = xone.guide(fone, True)
check('Xbox One: the Xbox button is answered, so that it is said once (said %d times)' % n, 1 <= n <= 2)
r.expect('Xbox One: the Xbox button, with what was held', pone, state(['up', 'right', 'guide'], lt=255, rt=128, lx=-127, ly=-127, rx=64, ry=64))
fone.send(XboxOne.report(['a']))
r.expect('Xbox One: the Xbox button stays down through other reports', pone, state(['a', 'guide']))
xone.guide(fone, False)
r.expect('Xbox One: the Xbox button let go', pone, state(['a']))
fone.send(XboxOne.report([]))
r.expect('Xbox One: everything let go', pone, state([]))

# DualShock 4
fds4.send(Ds4.report(['cross']))
r.expect('DualShock 4: cross is A', pds4, state(['a']))
fds4.send(Ds4.report(['circle', 'square', 'triangle', 'l1', 'r1']))
r.expect('DualShock 4: circle B, square X, triangle Y, shoulders', pds4, state(['b', 'x', 'y', 'lb', 'rb']))
fds4.send(Ds4.report(['share', 'l3', 'ps', 'touchpad', 'up', 'left']))
r.expect('DualShock 4: share, left stick, PS, touchpad, up and left', pds4, state(['back', 'l3', 'guide', 'more', 'up', 'left']))
fds4.send(Ds4.report(['l2', 'r2', 'down'], l2=200, r2=17, lx=0, ly=255, rx=255, ry=0))
r.expect('DualShock 4: triggers by how far, sticks, down', pds4, state(['down'], lt=200, rt=17, lx=-127, ly=127, rx=127, ry=-127))
fds4.send(Ds4.report([]))
r.expect('DualShock 4: everything let go, sticks in the middle', pds4, state([]))

# an ordinary pad
fplain.send(PlainPad.report(['a', 'y', 'start', 'right']))
r.expect('ordinary pad: A, Y, start, right', pplain, state(['a', 'y', 'start', 'right']))
fplain.send(PlainPad.report(['lt', 'rb', 'r3'], lx=255, ly=0, rx=0, ry=255))
r.expect('ordinary pad: a trigger that is a button counts as fully pressed; sticks', pplain, state(['rb', 'r3'], lt=255, lx=127, ly=-127, rx=-127, ry=127))
fplain.send(PlainPad.report([]))
r.expect('ordinary pad: everything let go', pplain, state([]))

# pulled out and put back
fds4.unplug()
check('a controller pulled out gives up its place', r.pump(lambda: (pds4, 0) in r.lines('G'), 10), r.buf[-600:])
fplain.send(PlainPad.report(['b']))
r.expect('the others go on', pplain, state(['b']))
n0 = len(r.lines('G'))
fds4.plug()
ok = r.pump(lambda: len(r.lines('G')) > n0, 15)
check('put back, it has the free place again', ok and r.lines('G')[-1][0] == pds4 and r.lines('G')[-1][1] == info[pds4], str(r.lines('G')[-3:]))
fds4.wait_ready(10)
fds4.send(Ds4.report(['triangle']))
r.expect('and is read as before', pds4, state(['y']))

# back and start together end the test
f360.send(Xbox360.report(['back', 'start']))
r.pump(lambda: 'all tests passed' in r.buf, 30)
check('the kernel ends its run without a failure', 'all tests passed' in r.buf and 'FAIL' not in r.buf, r.buf[-800:])
r.end()

# behind a hub, as on most PCs
fakes = [FakeUsb(Xbox360()), FakeUsb(DualSense())]
r = Run(fakes, hub=True)
r.pump(lambda: len(r.lines('G')) >= 2, 120)
check('two controllers behind a hub are found', len(dict(r.lines('G'))) == 2, r.buf[-1200:])
for f in fakes: f.wait_ready(20)
info = dict(r.lines('G'))
p0 = [i for i, w in info.items() if w >> 32 == 11]
if p0:
    fakes[0].send(Xbox360.report(['x'], lx=-32768))
    r.expect('behind a hub: X and the stick', p0[0], state(['x'], lx=-127))
p1 = [i for i, w in info.items() if w >> 32 == 10]
if p1:
    fakes[1].send(DualSense.report(['cross', 'r1', 'options', 'ps', 'mute', 'down', 'right'], lx=0, ry=255, l2=10, r2=250, seq=77))
    r.expect('DualSense: buttons, direction, stick and triggers', p1[0], state(['a', 'rb', 'start', 'guide', 'down', 'right'], lx=-127, ry=127, lt=10, rt=250))
fakes[0].send(Xbox360.report(['back', 'start']))
r.pump(lambda: 'all tests passed' in r.buf, 30)
r.end()

print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
