#!/usr/bin/env python3
"""P-Type's own compiler runs inside NeOS (ROADMAP 5.14): NeOS compiles a small program, and then its own kernel, to the same bytes
as the build machine. The sources come in on a transfer drive (`import`), `pc source result` compiles them in a process of its own
that was given those two files and nothing else, and the results go back out on the drive (`export`) to be compared here, byte for
byte. A source with a mistake is refused with the compiler's own message and leaves no result.
Run: tests/test_pc_inside.py   (about 6 minutes; QEMU, numpy and Pillow needed)"""
import os, shutil, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
PL = os.environ.get('PTYPE', '../P-Language')
PC = os.environ.get('PC', PL + '/bootstrap/pc-x86_64')
if '--built' not in sys.argv:
    subprocess.run(['tools/build.sh'], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, STICK, T = 'build/pcin-test.img', 'build/pcin-xfer.img', 'build/pcin'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
# room for the kernel's source and for what is compiled from it: NeOS takes the whole drive at its first start
with open(DISK, 'ab') as f: f.truncate(os.path.getsize(DISK) + (24 << 20))
os.makedirs(T, exist_ok=True)
shutil.copy('user/hello.p', T + '/hello.p')
shutil.copy('build/kernel.p', T + '/kernel.p')
open(T + '/wrong.p', 'w').write('target user\nfn main -> i64 !os\n  x = add 1\n  ret x\nendfn\n')
def host(src):
    r = subprocess.run([PC], stdin=open(src, 'rb'), capture_output=True)
    return r.returncode, r.stdout, r.stderr.decode()
subprocess.run([sys.executable, 'tools/xfer.py', 'make', STICK, '--room', '8', T + '/hello.p', T + '/wrong.p', T + '/kernel.p'], check=True)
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

# the system's drive on a virtio controller and the transfer drive on NVMe: the drives a PC has are driven by the disk service, and
# that is where a second drive is looked for
EX = ['-smp', '2', '-cpu', 'max', '-drive', 'file=%s,format=raw,if=none,id=d0' % DISK, '-device', 'virtio-blk-pci,drive=d0,disable-modern=on',
      '-drive', 'file=%s,format=raw,if=none,id=d1,cache=directsync' % STICK, '-device', 'nvme,drive=d1,serial=transfer']
q = Q(None, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=120), 'the programs of this image, the compiler among them, are written to /apps on the drive')
    time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    cmd(q, 'import', 2)
    check(until(q, '^0', t=120), 'import brings the three sources in from the transfer drive')
    time.sleep(2); cmd(q, 'ls -l', 2); shot(q, 'pcin-1')
    cmd(q, 'pc hello.p hello.bin', 1)
    check(until(q, '}e', t=60) and q.count('}a') == 1, 'pc compiles a small program in a process of its own')
    time.sleep(2); shot(q, 'pcin-2')
    cmd(q, 'pc wrong.p wrong.bin', 1)
    check(until(q, '}f', t=60), 'a source with a mistake is refused')
    time.sleep(2); a = shot(q, 'pcin-3')
    red = ((a[..., 0] - a[..., 1] > 80) & (a[..., 0] - a[..., 2] > 50))[140:990, 60:1000].sum(1)
    check(int(((red > 25) & (red < 600)).sum()) >= 8, 'and the Terminal shows what the compiler said')      # rows with red letters; the line being typed has a whole red edge
    t0 = time.time()
    cmd(q, 'pc kernel.p neos.bin', 1)
    check(until(q, '}e', 2, t=600), 'pc compiles the NeOS kernel inside NeOS (%d s on this machine)' % (time.time() - t0))
    time.sleep(2); b = shot(q, 'pcin-4')
    check(q.alive() and abs(a - b).sum() > 2000, 'the desktop goes on and the Terminal says how it went')
    cmd(q, 'export wrong.bin', 3)
    cmd(q, 'export hello.bin', 1)
    check(until(q, '^0', 2, t=60), 'export puts the small program on the transfer drive')
    time.sleep(2)
    cmd(q, 'export neos.bin', 1)
    check(until(q, '^0', 3, t=180), 'export puts the kernel NeOS compiled on the transfer drive')
    time.sleep(3); shot(q, 'pcin-5')
finally:
    q.close()
sys.path.insert(0, 'tools')
import xfer
img = open(STICK, 'rb').read()
on = {n: img[l * 512:l * 512 + s] for n, s, l in xfer.entries(img)}
rc, want, _ = host(T + '/hello.p')
check(rc == 0 and on.get('hello.bin') == want, 'the small program is the same %d bytes as on the build machine' % len(want))
kern = open('build/neos.bin', 'rb').read()
check(host(T + '/kernel.p')[1] == kern and on.get('neos.bin') == kern, 'the kernel NeOS compiled is the same %d bytes as build/neos.bin' % len(kern))
rc, _, msg = host(T + '/wrong.p')
check(rc == 1 and 'wrong.bin' not in on, 'the source with the mistake left no result (the build machine says: %s)' % msg.strip())
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
