#!/usr/bin/env python3
"""The disk service and the files service in the booted OS: end each while files are written, it restarts, and nothing is lost.

Starts the NeOS image from a drive on a virtio-blk, AHCI or NVMe controller. Those controllers are driven by a process of their
own here (svc/disk.p); the kernel has no driver for them, only the client that asks it (kernel/blkcli.p). With `disktest` on the
command line the system writes a file of 768 KiB once the desktop is up, and the disk service is ended three times in the middle of
a request while it does (shell/disktest.p). Every block has to read back right. Then, from the Terminal, the service is crashed by
a real fault of its own and a file is written after it. The same is done to the file system, which is a third process
(svc/files.p, with the drive's key staying in the kernel): a second file is written while that service is ended three times, and
it is crashed from the Terminal too. The machine is started again: both files must be on the drive as written.
Run: tests/test_os_disk.py [--built] [virtio|ahci|nvme ...]   (about 5 minutes a controller; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
args = [a for a in sys.argv[1:] if not a.startswith('--')] or ['virtio', 'ahci', 'nvme']
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
CTRL = {'virtio': ['-device', 'virtio-blk-pci,drive=d0,disable-modern=on'],
        'nvme': ['-device', 'nvme,drive=d0,serial=neos1'],
        'ahci': ['-device', 'ahci,id=ah', '-device', 'ide-hd,drive=d0,bus=ah.0']}
DISK, SER = 'build/disk-test.img', 'build/disk-serial-%d.log'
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
def start(kind, n):
    if os.path.exists(SER % n): os.remove(SER % n)
    return Q(None, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-drive', 'file=%s,format=raw,if=none,id=d0' % DISK,
             *CTRL[kind], '-serial', 'file:' + SER % n, '-append', 'disktest'])

for kind in args:
    print('== controller ' + kind, flush=True)
    P = kind + ': '
    subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
    # the demo drive's volume is 2 MiB, too small for the test's files beside what the system keeps; a volume grows to the end
    # of its drive when it is mounted, so the drive gets 16 MiB more
    with open(DISK, 'ab') as f: f.truncate(os.path.getsize(DISK) + (16 << 20))
    # ------------------------------------------------------------ first start: write with the service dying, then crash it by hand
    q = start(kind, 1)
    try:
        check(until(q, 'B', t=120), P + 'NeOS starts from a drive only the disk service can reach')
        check('service started: disk' in serial(1), P + 'the disk service was started as a process outside the kernel')
        time.sleep(1)
        q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
        until(q, 'p1', t=120); time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
        q.typ(ACC); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in(ACC)
        ok = until(q, 'd1', t=120)
        s = serial(1)
        m = re.search(r'disk test: blocks written (\d+), read back right (\d+), times the service was ended in the middle of a request (\d+)', s)
        check(ok and m is not None, P + 'the write test ran to its end')
        if m:
            w, r, e = map(int, m.groups())
            check(w == 192 and r == 192, P + '768 KiB written and read back right (%d of 192 blocks written, %d right)' % (w, r))
            check(e == 3, P + 'the service was ended %d times in the middle of a request and the request was asked again' % e)
        check(s.count('service started: disk') >= 4, P + 'the kernel started the service again each time (%d starts)' % s.count('service started: disk'))
        ok = until(q, 'f1', t=120)
        s = serial(1)
        m = re.search(r'files test: blocks written (\d+), read back right (\d+), times the service was ended in the middle of a request (\d+)', s)
        check(ok and m is not None, P + 'the write test of the files service ran to its end')
        if m:
            w, r, e = map(int, m.groups())
            check(w == 110 and r == 110, P + '440 KiB written and read back right through the files service (%d of 110 blocks written, %d right)' % (w, r))
            check(e == 3, P + 'the files service was ended %d times in the middle of a request; it mounted again and the request was asked again' % e)
        check(s.count('service started: files') >= 4, P + 'the kernel started the files service again each time (%d starts)' % s.count('service started: files'))
        t0 = time.time()
        while time.time() - t0 < 120 and 'disk speed' not in serial(1): time.sleep(1)
        m = re.search(r'disk speed: 768 KiB written in ticks of 10 ms (\d+), read in (\d+)', serial(1))
        if m: print('   768 KiB through both services: written in %.2f s, read in %.2f s' % (int(m.group(1)) / 100, int(m.group(2)) / 100), flush=True)
        s = serial(1)
        q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
        a = shot(q, 'disk-%s-1' % kind)
        cmd(q, 'services', 3)
        b = shot(q, 'disk-%s-2' % kind)
        check(abs(a - b).sum() > 20000, P + 'the Terminal lists the service')
        faults0, starts0 = s.count('user process fault'), s.count('service started: disk')
        k0 = q.count('K')
        cmd(q, 'services crash disk', 1)
        check(until(q, 'K', n=k0 + 1, t=20), P + 'the service was ended by a fault of its own')
        t0 = time.time()
        while time.time() - t0 < 30 and serial(1).count('service started: disk') == starts0: time.sleep(0.2)
        s = serial(1)
        check(s.count('user process fault') == faults0 + 1, P + 'the kernel saw it die of a real fault')
        check(s.count('service started: disk') == starts0 + 1, P + 'and started it again (%.1f s after the crash)' % (time.time() - t0))
        cmd(q, 'echo after the crash > after.txt', 3)
        c = shot(q, 'disk-%s-3' % kind)
        cmd(q, 'cat after.txt', 3)
        d = shot(q, 'disk-%s-4' % kind)
        check(abs(c - d).sum() > 5000, P + 'the desktop goes on: a file is written and read after the crash')
        faults0, starts0 = serial(1).count('user process fault'), serial(1).count('service started: files')
        k0 = q.count('K')
        cmd(q, 'services crash files', 1)
        check(until(q, 'K', n=k0 + 1, t=20), P + 'the files service was ended by a fault of its own')
        t0 = time.time()
        while time.time() - t0 < 30 and serial(1).count('service started: files') == starts0: time.sleep(0.2)
        check(serial(1).count('user process fault') == faults0 + 1 and serial(1).count('service started: files') == starts0 + 1,
              P + 'the kernel saw it die of a real fault and started it again')
        cmd(q, 'echo after the second crash > after2.txt', 3)
        c = shot(q, 'disk-%s-5' % kind)
        cmd(q, 'cat after2.txt', 3)
        d = shot(q, 'disk-%s-6' % kind)
        check(abs(c - d).sum() > 5000, P + 'the desktop goes on: a file is written and read after that crash too')
        time.sleep(8)
        s = serial(1)
        check('NEOS-PANIC' not in s and q.alive(), P + 'nothing else stopped: no kernel panic, the machine runs')
        check('service left down' not in s, P + 'the service was never given up on')
    finally:
        open('build/disk-boot1.log', 'w').write(q.dbg()); q.close()
    # ------------------------------------------------------------ second start: what was written is on the drive
    q = start(kind, 2)
    try:
        until(q, 'A', t=120); time.sleep(1)
        q.typ(PW); q.press('ret')
        until(q, 'p1', t=120); time.sleep(12)
        q.sign_in(ACC)
        ok = until(q, 'e1', t=120)
        m = re.search(r'disk test after a restart: blocks found right (\d+)', serial(2))
        check(ok and m is not None and int(m.group(1)) == 192,
              P + 'after a restart all 192 blocks are on the drive as written (%s right)' % (m.group(1) if m else 'no answer'))
        ok = until(q, 'h1', t=60)
        m = re.search(r'files test after a restart: blocks found right (\d+)', serial(2))
        check(ok and m is not None and int(m.group(1)) == 110,
              P + 'and all 110 blocks of the file written with the files service ending (%s right)' % (m.group(1) if m else 'no answer'))
        check('NEOS-PANIC' not in serial(2), P + 'no kernel panic in the second start')
    finally:
        open('build/disk-boot2.log', 'w').write(q.dbg()); q.close()
print('\n%d failed' % len(fails) if fails else '\nthe disk service and the files service restart and nothing is lost')
sys.exit(1 if fails else 0)
