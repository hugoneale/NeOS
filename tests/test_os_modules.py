#!/usr/bin/env python3
"""Roadmap step 5.12 in the booted OS: load, use and remove a driver without a restart.

Starts the NeOS image with a network adapter. The network's driver and stack are a module here (kernel/mod.p): the system loads it
because the machine has an adapter. From the Terminal `modules` shows it, `modules out` takes it out while everything else runs
(its process ends, the adapter is given back, and the watcher does not start it again), and `modules in` loads it again: the tray
gets its address back, with no restart of anything. A second start without an adapter must not start the driver at all.
Run: tests/test_os_modules.py [--built] [adapter]   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
args = [a for a in sys.argv[1:] if not a.startswith('--')]
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
ADAPTER = {'virtio': 'virtio-net-pci,disable-modern=on', 'e1000': 'e1000', 'rtl8139': 'rtl8139'}[args[0] if args else 'e1000']
DISK, SER = 'build/mod-test.img', 'build/mod-serial.log'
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
def serial(): return open(SER, errors='replace').read() if os.path.exists(SER) else ''
def start(net):
    if os.path.exists(SER): os.remove(SER)
    subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
    return Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-serial', 'file:' + SER] + net)

q = start(['-netdev', 'user,id=n0', '-device', ADAPTER + ',netdev=n0'])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    check(until(q, '~2', t=60) or '~3' in q.dbg(), 'with an adapter, the driver is loaded and has leased an address before anyone signed in')
    check(serial().count('service started: net') == 1, 'it was started once, as a process outside the kernel')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    a = shot(q, 'mod-1')
    cmd(q, 'modules', 3)
    b = shot(q, 'mod-2')
    check(abs(a - b).sum() > 20000, 'the Terminal says how the module stands')
    up0 = q.count('~2') + q.count('~3')
    cmd(q, 'modules out', 1)
    check(until(q, 'M0', t=30), 'taken out while the system runs')
    time.sleep(6)
    s = serial()
    check(s.count('service started: net') == 1 and 'service ended: net' not in s, 'the watcher does not start it again')
    check(q.count('~2') + q.count('~3') == up0, 'no address any more: the network is gone, as asked')
    check('NEOS-PANIC' not in s and q.alive(), 'nothing else stopped: no kernel panic, the machine runs')
    c = shot(q, 'mod-3')
    cmd(q, 'modules', 3)
    d = shot(q, 'mod-4')
    check(abs(c - d).sum() > 20000, 'the Terminal answers and shows it out')
    cmd(q, 'modules in', 1)
    check(until(q, 'M0', 2, t=30), 'loaded again from the Terminal')
    t0 = time.time(); back = False
    while time.time() - t0 < 60:
        if q.count('~2') + q.count('~3') > up0: back = True; break
        time.sleep(0.2)
    check(back, 'the network has its address again (%.1f s after loading), with no restart' % (time.time() - t0))
    s = serial()
    check(s.count('service started: net') == 2, 'the kernel started its process a second time')
    time.sleep(2)
    cmd(q, 'modules in', 5)
    check(q.count('M0') == 2 and q.count('M1') == 0 and serial().count('service started: net') == 2, 'loading what is loaded does nothing')
    e = shot(q, 'mod-5')
    cmd(q, 'uptime', 2)
    f = shot(q, 'mod-6')
    check(abs(e - f).sum() > 5000 and q.alive() and 'NEOS-PANIC' not in serial(), 'the desktop goes on')
finally:
    open('build/mod-boot.log', 'w').write(q.dbg()); q.close()

q = start(['-nic', 'none'])
try:
    q.wait_for('B', 1, 90); time.sleep(15)
    s = serial()
    check('service started: net' not in s, 'without an adapter the driver is not loaded')
    check('NEOS-PANIC' not in s and q.alive(), 'and the machine runs')
finally:
    q.close()
print('\n%d failed' % len(fails) if fails else '\na driver is loaded, used and removed without a restart')
sys.exit(1 if fails else 0)
