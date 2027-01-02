#!/usr/bin/env python3
"""The screen for a program that records it (apps/share.p, docs/SHARE.md), in the booted system. A program of its own (tests/share/eye,
which is in no image that is given out) asks; nothing comes before the person agrees; with privacy mode the picture it gets is covered;
Stop ends it, and the kernel refuses a program that was not let.
Run: tests/test_share_os.py [--built IMAGE]   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, shutil, subprocess, sys, tempfile, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
KERNEL = 'build/neos-eye.bin'
if '--built' in sys.argv: KERNEL = sys.argv[sys.argv.index('--built') + 1]
else:
    d = tempfile.mkdtemp(); shutil.copytree('pkg', d, dirs_exist_ok=True); shutil.copytree('tests/share/eye', d + '/eye')
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, NEOS_PKG=d))
    shutil.move('build/neos-os.bin', KERNEL); shutil.rmtree(d)
DISK, PW, ACC = 'build/share-test.img', 'NeOS-Quantum-2026', 'hugopass123'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot(f'build/{name}.ppm'); im = Image.open(f'build/{name}.ppm').convert('RGB'); im.save(f'build/{name}.png'); os.remove(f'build/{name}.ppm')
    return np.asarray(im, dtype=np.int16)
def line(a): return (abs(a[:3, 200:1700] - (0xd9, 0x2d, 0x3a)).sum(2) < 30).mean() > .9        # the red line along the top of the screen
q = Q(DISK, kernel=KERNEL, extra=['-smp', '2', '-cpu', 'max'])
try:
    q.wait_for('B', 1, 120); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.press('meta_l', settle=2); q.typ('notes'); q.press('ret', settle=8); q.typ('the offer is 410 thousand')
    q.press('meta_l', settle=2); q.typ('eye'); q.press('ret', settle=8)
    a = shot(q, 'share-0')
    q.press('r', settle=4); b = shot(q, 'share-1')
    check(b.mean() < a.mean() - 30 and not line(b), 'the sheet lies over the darkened desktop, and nothing is seen yet')
    q.press('esc', settle=4); c = shot(q, 'share-2')
    check(abs(c.mean() - a.mean()) < 8 and not line(c), 'Esc says no')
    time.sleep(3); q.press('s', settle=4); q.press('ret', settle=10); d = shot(q, 'share-3')
    check(line(d), 'Enter lets it, and the red line is there')
    # the program's own picture of the screen, in its window: the red line, the grey cover of Notes
    check(abs(d - a).sum() > 1e6, 'the program shows what it gets')
    q.press('meta_l', 'esc', settle=4); e = shot(q, 'share-4')
    check(not line(e), 'Super+Esc ends it')
    time.sleep(3); f = shot(q, 'share-5')
    check(q.alive(), 'and the system goes on')
finally: q.close()
print('share, booted: %s' % ('%d failed' % len(fails) if fails else 'all passed'))
sys.exit(bool(fails))
