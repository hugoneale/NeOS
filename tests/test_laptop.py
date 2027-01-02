#!/usr/bin/env python3
"""A laptop's trackpad, touch screen and keys in the whole system: NeOS boots in a QEMU that has the I2C controllers and the two
devices (tests/qemu-i2chid, which has to be built first) and an ACPI table that names them as real laptops' tables do
(tests/aml/qemu_i2c.asl). The made-up fingers of this script must move the pointer, click and scroll; the keys for the volume must do what they say.
Run: NEOS_QEMU_I2C=<qemu source>/build/qemu-system-x86_64 python3 tests/test_laptop.py [--built]
Without NEOS_QEMU_I2C only the keys are tested, in the QEMU that is installed."""
import os, re, socket, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from PIL import Image, ImageChops
import numpy as np
from qemu_driver import Q
src = open('tests/test_touch.py').read()
exec(src[src.index('# ---- descriptions'):src.index('UP = 1000')])          # the made-up devices' descriptions and fingers
QEMU = os.environ.get('NEOS_QEMU_I2C')
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
W = 'build/laptop'; os.makedirs(W, exist_ok=True)
extra = []; socks = []
if QEMU:
    os.makedirs(W + '/bin', exist_ok=True)
    link = W + '/bin/qemu-system-x86_64'
    if os.path.lexists(link): os.remove(link)
    os.symlink(os.path.abspath(QEMU), link); os.environ['PATH'] = os.path.abspath(W + '/bin') + ':' + os.environ['PATH']
    r = subprocess.run(['iasl', '-p', W + '/i2c', 'tests/aml/qemu_i2c.asl'], capture_output=True, text=True)
    if r.returncode: sys.exit('iasl failed: ' + r.stdout[-2000:])
    open(W + '/pad', 'wb').write(pad(5)); open(W + '/screen', 'wb').write(screen(10))
    extra = ['-nic', 'none', '-L', '/usr/share/qemu', '-L', '/usr/share/seabios', '-acpitable', 'file=%s/i2c.aml' % W]
    for n, what, more in (('p', 'pad', ',fixed=0xfedc5000,addr=0x0c'), ('s', 'screen', ',addr=0x0d')):
        s = '/tmp/neos-i2c-%s-%d.sock' % (n, os.getpid()); socks.append(s)
        extra += ['-chardev', 'socket,id=%s,path=%s,server=on,wait=off' % (n, s), '-device', 'neos-i2chid,chardev=%s,%s=%s/%s%s' % (n, what, W, what, more)]
def shot(name):
    q.shot('%s/%s.ppm' % (W, name)); return Image.open('%s/%s.ppm' % (W, name)).convert('RGB')
def moved(a, b, by=12):
    d = np.asarray(ImageChops.difference(a, b)).max(2) > by
    return d
disk = 'build/laptop-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
q = Q(None, kernel='build/neos-os.bin', extra=['-drive', 'file=%s,format=raw,if=none,id=d0' % disk, '-device', 'nvme,drive=d0,serial=neos0', *extra])
try:
    con = []
    for s in socks: c = socket.socket(socket.AF_UNIX); c.connect(s); con.append(c)
    q.wait_for('B', 1, 180); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    time.sleep(2)
    said = re.findall(r'i2c: [^\n]*', q.dbg())
    if QEMU:
        check('i2c: trackpads and touch screens named by the firmware: 2' in said, 'the ACPI tables name two devices (%s)' % said)
        check('i2c: trackpad 06cb:ce17' in said and 'i2c: touch screen 04f3:2c3f' in said, 'the service starts both')
        con[0].settimeout(1)
        try: got = con[0].recv(99)
        except OSError: got = b''
        check(got[2:] == bytes([0x22, 0, 0x35, 3, 0x23, 0, 4, 0, 5, 3]), 'the trackpad was told to be one (%s)' % got.hex())
        def put(k, frames, gap=0.012):
            for f in frames:
                for r in f: con[k].send(bytes([k, len(r)]) + r)
                time.sleep(gap)
        s = lambda fs: pf(fs, 10, rid=1, conf=False, button=False)
        # a finger on the screen at two places: the pointer is there
        for name, x, y in (('a', 0.3, 0.45), ('b', 0.6, 0.7)):
            put(1, [s([(0, int(3839 * x), int(2159 * y))])] + [s([(0, int(3839 * x), int(2159 * y), 1, 0)])]); time.sleep(1); locals()[name] = shot(name)
        # the pointer's place: what changes when the trackpad moves it from there
        put(0, [pf([(1, 300 + 6 * i, 200)], 5) for i in range(40)] + [pf([(1, 540, 200, 1, 0)], 5)]); time.sleep(1); c = shot('c')
        d = moved(locals()['b'], c, 60); w, h = c.size
        ys, xs = np.nonzero(d); near = (ys > h * .695) & (ys < h * .735)
        xs = xs[near]
        check(len(xs) > 20 and abs(xs.min() - w * .6) < 12 and xs.max() > w * .6 + 200, 'the pointer goes where the screen is touched, and on from there with the trackpad (%s)' % ((xs.min() / w, xs.max() / w) if len(xs) else None,))
        # a tap on the clock, the far right of the top bar, opens something; a tap on the pad elsewhere closes it
        a = shot('d'); put(1, [s([(0, int(3839 * .97), int(2159 * .032))])] * 3 + [s([])]); time.sleep(1.5); b = shot('e')
        check(moved(a, b).mean() > .01, 'a tap on the clock opens its panel (%.3f of the screen changed)' % moved(a, b).mean())
        q.key('esc'); time.sleep(1)
        # take the service out and put it back, as a driver that ended would be: both devices are started again, and the trackpad works
        q.terminal()
        for w in ('out', 'in'): q.typ('modules %s touch' % w); q.press('ret', settle=3)
        time.sleep(4); n = q.dbg().count('i2c: trackpad 06cb:ce17'); a = shot('m1')
        put(0, [pf([(1, 900 - 6 * i, 200)], 5) for i in range(40)] + [pf([(1, 660, 200, 1, 0)], 5)]); time.sleep(1); b = shot('m2')
        d = moved(a, b, 60)[:80]; xs = np.nonzero(d)[1]
        check(n == 2 and len(xs) > 20 and np.ptp(xs) > 150, 'taken out and put back in, the trackpad works again (%d starts, %s)' % (n, np.ptp(xs) if len(xs) else None))
    if QEMU:
        # the key for a darker screen: an event of the embedded controller, which the firmware's own method turns into "darker, please"
        light = lambda n: np.asarray(shot(n)).mean()
        l0 = light('l0'); [(con[0].send(bytes([2, 1, 0x10])), time.sleep(.5)) for _ in range(3)]; time.sleep(4); l1 = light('l1')
        [(con[0].send(bytes([2, 1, 0x11])), time.sleep(.5)) for _ in range(3)]; time.sleep(4); l2 = light('l2')
        check(l1 < l0 * .9 and abs(l2 - l0) < 3, "HP's keys for the light: darker and back (%.0f, %.0f, %.0f)" % (l0, l1, l2))
    a = shot('k0'); q.key('volumeup'); time.sleep(.7); b = shot('k1'); time.sleep(3.5); c = shot('k2')
    d1, d2 = moved(a, b)[:400].mean(), moved(a, c)[:400].mean()
    check(d1 > .01 and d2 < d1 / 4, 'louder: the volume shows, and goes away by itself (%.3f, %.3f)' % (d1, d2))
    q.key('audiomute'); time.sleep(.7); e = shot('k3'); check(moved(b, e)[:400].mean() > .0003, 'silence: the switch in it moves (%.4f)' % moved(b, e)[:400].mean())
    if fails: print('\n'.join(said), q.said())
finally:
    q.close()
print('%d failed' % len(fails) if fails else 'all laptop tests passed')
sys.exit(1 if fails else 0)
