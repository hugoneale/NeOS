#!/usr/bin/env python3
"""The USB driver outside the kernel in the booted OS: loaded, used, ended and started again without a restart, and never at
the cost of the drive NeOS runs from.

First start: NeOS runs from a USB stick, and the only keyboard that is used is a USB keyboard. The controller's driver, the
keyboard's and the stick's are a process in ring 3 here (svc/usb.p); the kernel keeps the table of drives (kernel/usbcli.p). With
`disktest` on the command line the system writes a file of 768 KiB once the desktop is up while the USB service is ended three
times in the middle of a request (shell/disktest.p): every block has to read back right. The Terminal must refuse to take the
driver out (`modules out usb`), because the system's drive hangs on it. Then the service is crashed by a real fault of its own
(`services crash usb`): it is started again, the keyboard types again and a file is written. The machine is started a second
time: the file of the write test must be on the stick as written.

Third start: NeOS runs from a disk, with a USB controller beside it. `modules out usb` takes the driver out while everything
else runs, `modules in usb` loads it again, and a USB keyboard plugged in then types. A last start without a controller must not
start the driver at all.
Run: tests/test_os_usb.py [--built]   (about 12 minutes; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, SER = 'build/usb-test.img', 'build/usb-serial-%d.log'
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(q, s, wait=3):
    q.typ(s); q.press('ret', settle=wait)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def serial(n): return open(SER % n, errors='replace').read() if os.path.exists(SER % n) else ''
def said(n, what, count, t=30):
    t0 = time.time()
    while time.time() - t0 < t and serial(n).count(what) < count: time.sleep(0.2)
    return serial(n).count(what) >= count
def setup(q):
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
def stick(n, more=()):
    if os.path.exists(SER % n): os.remove(SER % n)
    return Q(None, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-drive', 'file=%s,format=raw,if=none,id=d0' % DISK,
             '-device', 'qemu-xhci,id=ux', '-device', 'usb-storage,drive=d0,bus=ux.0,port=1', '-device', 'usb-kbd,bus=ux.0,port=2',
             '-serial', 'file:' + SER % n, '-append', 'disktest', *more])

# ---------------------------------------------------------------- NeOS runs from a USB stick
print('== NeOS runs from a USB stick, typed on a USB keyboard', flush=True)
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
with open(DISK, 'ab') as f: f.truncate(os.path.getsize(DISK) + (16 << 20))     # room for the test's files (tests/test_os_disk.py)
q = stick(1)
try:
    check(until(q, 'B', t=120), 'NeOS starts from a drive only the USB service can reach')
    s = serial(1)
    check(s.count('service started: usb') == 1 and 'usb mass storage attached' in s and 'usb keyboard attached' in s,
          'the USB service was started as a process outside the kernel and found the stick and the keyboard')
    time.sleep(1)
    setup(q)
    check(q.alive(), 'the drive was unlocked, an account made and signed in to, all typed on the USB keyboard')
    ok = until(q, 'd1', t=240)
    s = serial(1)
    m = re.search(r'disk test: blocks written (\d+), read back right (\d+), times the service was ended in the middle of a request (\d+)', s)
    check(ok and m is not None, 'the write test ran to its end')
    if m:
        w, r, e = map(int, m.groups())
        check(w == 192 and r == 192, '768 KiB written and read back right (%d of 192 blocks written, %d right)' % (w, r))
        check(e >= 3, 'the USB service was ended in the middle of a request and the request was asked again (%d times)' % e)
    check(s.count('service started: usb') >= 4, 'the kernel started the service again each time (%d starts)' % s.count('service started: usb'))
    until(q, 'f1', t=240)
    said(1, 'disk speed', 1, 180)
    m = re.search(r'disk speed: 768 KiB written in ticks of 10 ms (\d+), read in (\d+)', serial(1))
    if m: print('   768 KiB to the stick through the services: written in %.2f s, read in %.2f s' % (int(m.group(1)) / 100, int(m.group(2)) / 100), flush=True)
    # the keyboard of the service that was started last has to be there before anything is typed
    said(1, 'usb keyboard attached', serial(1).count('service started: usb'), 30); time.sleep(2)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    a = shot(q, 'usb-1')
    cmd(q, 'modules', 3)
    b = shot(q, 'usb-2')
    check(abs(a - b).sum() > 20000, 'the Terminal says how the modules stand')
    starts0 = serial(1).count('service started: usb')
    cmd(q, 'modules out usb', 4)
    s = serial(1)
    check(q.count('M0') == 0 and s.count('service started: usb') == starts0 and 'service ended: usb' not in s[s.rfind('service started: usb'):],
          'taking the USB driver out is refused: NeOS runs from a drive it holds')
    cmd(q, 'echo still here > here.txt', 3)
    c = shot(q, 'usb-3')
    cmd(q, 'cat here.txt', 3)
    d = shot(q, 'usb-4')
    check(abs(c - d).sum() > 5000, 'and the stick and the keyboard go on working')
    # a real fault in the driver
    s = serial(1)
    faults0, starts0, kb0 = s.count('user process fault'), s.count('service started: usb'), s.count('usb keyboard attached')
    k0 = q.count('K')
    cmd(q, 'services crash usb', 1)
    check(until(q, 'K', n=k0 + 1, t=20), 'the USB service was ended by a fault of its own')
    t0 = time.time()
    ok = said(1, 'service started: usb', starts0 + 1, 30)
    check(ok and serial(1).count('user process fault') == faults0 + 1, 'the kernel saw it die of a real fault and started it again (%.1f s after the crash)' % (time.time() - t0))
    check(said(1, 'usb keyboard attached', kb0 + 1, 30), 'the new one found the keyboard again (%.1f s after the crash)' % (time.time() - t0))
    time.sleep(2)
    cmd(q, 'echo after the crash > after.txt', 3)
    c = shot(q, 'usb-5')
    cmd(q, 'cat after.txt', 3)
    d = shot(q, 'usb-6')
    check(abs(c - d).sum() > 5000, 'the desktop goes on: typed on the USB keyboard, a file is written to the stick and read after the crash')
    time.sleep(8)
    s = serial(1)
    check('NEOS-PANIC' not in s and q.alive(), 'nothing else stopped: no kernel panic, the machine runs')
    check('service left down' not in s, 'the service was never given up on')
finally:
    open('build/usb-boot1.log', 'w').write(q.dbg()); q.close()
q = stick(2)
try:
    until(q, 'A', t=120); time.sleep(1)
    q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.sign_in(ACC)
    ok = until(q, 'e1', t=180)
    m = re.search(r'disk test after a restart: blocks found right (\d+)', serial(2))
    check(ok and m is not None and int(m.group(1)) == 192,
          'after a restart all 192 blocks are on the stick as written (%s right)' % (m.group(1) if m else 'no answer'))
    check('NEOS-PANIC' not in serial(2), 'no kernel panic in the second start')
finally:
    open('build/usb-boot2.log', 'w').write(q.dbg()); q.close()

# ---------------------------------------------------------------- NeOS runs from a disk: the driver is taken out and loaded again
print('== NeOS runs from a disk: the USB driver is taken out and loaded again', flush=True)
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
if os.path.exists(SER % 3): os.remove(SER % 3)
q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-device', 'qemu-xhci,id=ux',
      '-device', 'usb-kbd,bus=ux.0,port=1,id=kb', '-device', 'usb-tablet,bus=ux.0,port=2', '-serial', 'file:' + SER % 3])
try:
    q.wait_for('B', 1, 120); time.sleep(1)
    s = serial(3)
    check(s.count('service started: usb') == 1 and 'usb keyboard attached' in s and 'usb tablet attached' in s, 'with a controller, the USB driver is loaded and finds keyboard and tablet')
    setup(q)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    # from here the keys come from the PC's own keyboard: the USB one is pulled out
    q.cmd('device_del', id='kb')
    check(said(3, 'usb device removed', 1, 30), 'pulling the USB keyboard out is noticed'); time.sleep(1)
    a = shot(q, 'usb-7')
    cmd(q, 'modules', 3)
    b = shot(q, 'usb-8')
    check(abs(a - b).sum() > 20000, 'the Terminal says how the modules stand (typed on the other keyboard)')
    cmd(q, 'modules out usb', 1)
    check(until(q, 'M0', t=30), 'taken out while the system runs')
    time.sleep(6)
    s = serial(3)
    check(s.count('service started: usb') == 1, 'the watcher does not start it again')
    check('NEOS-PANIC' not in s and q.alive(), 'nothing else stopped: no kernel panic, the machine runs')
    c = shot(q, 'usb-9')
    cmd(q, 'modules', 3)
    d = shot(q, 'usb-10')
    check(abs(c - d).sum() > 20000, 'the Terminal answers and shows it out')
    cmd(q, 'modules in usb', 1)
    check(until(q, 'M0', 2, t=30), 'loaded again from the Terminal')
    check(said(3, 'service started: usb', 2, 30), 'the kernel started its process a second time')
    check(said(3, 'usb tablet attached', 2, 30), 'and it found the tablet again, with no restart')
    kb0 = serial(3).count('usb keyboard attached')
    q.cmd('device_add', driver='usb-kbd', bus='ux.0', port='1', id='kb2')
    check(said(3, 'usb keyboard attached', kb0 + 1, 40), 'a USB keyboard plugged in now is brought in by the driver that was just loaded')
    time.sleep(2)
    e = shot(q, 'usb-11')
    cmd(q, 'uptime', 2)
    f = shot(q, 'usb-12')
    check(abs(e - f).sum() > 5000 and q.alive() and 'NEOS-PANIC' not in serial(3), 'and it types: the desktop goes on')
finally:
    open('build/usb-boot3.log', 'w').write(q.dbg()); q.close()

if os.path.exists(SER % 4): os.remove(SER % 4)
q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-serial', 'file:' + SER % 4])
try:
    q.wait_for('A', 1, 120); time.sleep(10)
    s = serial(4)
    check('service started: usb' not in s, 'without a USB controller the driver is not loaded')
    check('NEOS-PANIC' not in s and q.alive(), 'and the machine runs')
finally:
    q.close()
print('\n%d failed' % len(fails) if fails else '\nthe USB driver is loaded, used, ended and started again without a restart, and the drive NeOS runs from is kept')
sys.exit(1 if fails else 0)
