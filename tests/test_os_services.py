#!/usr/bin/env python3
"""Release 4's ending test, in the booted OS: kill the network service, it restarts, and nothing else stops.

Starts the NeOS image with a network adapter. The network is a process of its own here (svc/net.p); the kernel has no network
code besides the client that asks it. From the Terminal `services` shows it, and `services crash` ends it by a real fault.
The kernel must start it again, the tray must get its address back, and the desktop and the Terminal must have gone on meanwhile.
Run: tests/test_os_services.py [--built] [adapter]   (about 3 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
args = [a for a in sys.argv[1:] if not a.startswith('--')]
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
ADAPTER = {'virtio': 'virtio-net-pci,disable-modern=on', 'e1000': 'e1000', 'rtl8139': 'rtl8139'}[args[0] if args else 'e1000']
DISK, SER = 'build/svc-test.img', 'build/svc-serial.log'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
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

if os.path.exists(SER): os.remove(SER)
q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-netdev', 'user,id=n0', '-device', ADAPTER + ',netdev=n0',
                                                 '-serial', 'file:' + SER])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    check(until(q, '~2', t=60) or '~3' in q.dbg(), 'the network service has leased an address before anyone signed in')
    check('service started: net' in serial(), 'it was started as a process outside the kernel')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    a = shot(q, 'svc-1')
    cmd(q, 'services', 3)
    b = shot(q, 'svc-2')
    check(abs(a - b).sum() > 20000, 'the Terminal lists the service')
    up0 = q.count('~2') + q.count('~3')
    faults0 = serial().count('user process fault')
    starts0 = serial().count('service started: net')
    cmd(q, 'services crash', 1)
    check(until(q, 'K', t=20), 'the service was ended by a fault of its own')
    t0 = time.time()
    back = False
    while time.time() - t0 < 60:
        if q.count('~2') + q.count('~3') > up0: back = True; break
        time.sleep(0.2)
    took = time.time() - t0
    s = serial()
    check(s.count('user process fault') == faults0 + 1 and 'service ended: net' in s, 'the kernel saw it die of a real fault')
    check(s.count('service started: net') == starts0 + 1, 'the kernel started it again')
    check(back, 'the network has its address again (%.1f s after the crash)' % took)
    check('NEOS-PANIC' not in s and q.alive(), 'nothing else stopped: no kernel panic, the machine runs')
    c = shot(q, 'svc-3')
    time.sleep(3)
    cmd(q, 'services', 3)
    d = shot(q, 'svc-4')
    check(abs(c - d).sum() > 20000, 'the desktop goes on: the Terminal answers and shows the restart')
    cmd(q, 'uptime', 2)
    e = shot(q, 'svc-5')
    check(abs(e - d).sum() > 5000, 'and still answers the next command')
finally:
    open('build/svc-boot.log', 'w').write(q.dbg()); q.close()
print('\n%d failed' % len(fails) if fails else '\nthe network service restarts and nothing else stops')
sys.exit(1 if fails else 0)
