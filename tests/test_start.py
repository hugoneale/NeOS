#!/usr/bin/env python3
"""Starts NeOS many times and looks at the first screen of each start: it has to show something. Two parts of the kernel once used the PCI
registers at the same moment, and about one start in twenty stayed black (kernel/ktestblk.p has the exact test).   python3 tests/test_start.py [starts, 24] [--built]"""
import os, shutil, subprocess, sys, time
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
A = [a for a in sys.argv[1:] if a.isdigit()]
if '--one' in sys.argv:                                      # a worker: its own drive, screenshots and QEMU
    me = os.getpid(); d, f = 'build/start-%d.img' % me, '/tmp/start-%d.ppm' % me
    shutil.copy('build/start.img', d); bad = 0
    for _ in range(int(A[0])):
        q = Q(d, kernel='build/neos-os.bin', extra=['-smp', '2'])
        try:
            q.wait_for('B', 1, 60); time.sleep(1); q.shot(f)
            bad += max(hi for _, hi in Image.open(f).convert('RGB').getextrema()) == 0
        finally: q.close()
    os.remove(d); os.remove(f); sys.exit(bad)
n = int(A[0]) if A else 24
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
subprocess.run([sys.executable, 'tools/mkdisk.py', 'build/start.img'], check=True, stdout=subprocess.DEVNULL)
ps = [subprocess.Popen([sys.executable, os.path.abspath('tests/test_start.py'), str(n // 3), '--one']) for _ in range(3)]
codes = [p.wait() for p in ps]; os.remove('build/start.img')
bad = sum(codes)
print('%s %d starts, %s' % ('FAIL' if bad else 'PASS', n // 3 * 3, 'black or failed: %d' % bad if bad else 'each shows its first screen'))
sys.exit(1 if bad else 0)
