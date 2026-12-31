#!/usr/bin/env python3
"""A drive that now and then takes many seconds to confirm what it was given (FLUSH CACHE) is slow, not broken: a disk that spins up
again, or a PC with much to write. NeOS is encrypted, started and its programs are put in place on such a drive, on the old-style IDE
port whose driver NeOS keeps in the kernel (boot/hw.p; kernel/ide.p waits the same way).
The pauses are made on this side: a small library makes some of QEMU's fdatasync calls sleep.
Run: tests/test_slowdrive.py [--built]   (about 2 minutes; QEMU and a C compiler needed)"""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, DISK, LIB, LOG = 'NeOS-Quantum-2026', 'build/slow-test.img', os.path.abspath('build/slowsync.so'), os.path.abspath('build/slowsync.log')
PAUSE, EVERY = 8, 250          # seconds, and which of the confirmations take that long. The old wait gave up after two or three
SRC = '''#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <unistd.h>
int fdatasync(int fd) {
    static int (*real)(int); static int n;
    if (!real) real = dlsym(RTLD_NEXT, "fdatasync");
    int r = real(fd);
    if (__sync_add_and_fetch(&n, 1) %% %d == 0) {
        int f = open("%s", O_WRONLY | O_CREAT | O_APPEND, 0644);
        if (f >= 0) { if (write(f, "p", 1) != 1) r = -1; close(f); }
        sleep(%d);
    }
    return r;
}
''' % (EVERY, LOG, PAUSE)
if os.path.exists(LOG): os.remove(LOG)
subprocess.run(['cc', '-shared', '-fPIC', '-O2', '-x', 'c', '-', '-o', LIB, '-ldl'], input=SRC.encode(), check=True)
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
os.environ['LD_PRELOAD'] = LIB
q = Q(DISK, kernel='build/neos-os.bin', extra=['-nic', 'none'])
del os.environ['LD_PRELOAD']
ok = False
try:
    q.wait_for('B', 1, 120); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    end = time.time() + 400
    while time.time() < end and 'p1' not in q.dbg() and 'p0' not in q.dbg(): time.sleep(0.5)
    n = os.path.getsize(LOG) if os.path.exists(LOG) else 0
    ok = 'p1' in q.dbg() and n > 0
    print('%s the drive paused %d times for %d seconds, and the programs of this image are in place all the same%s' % ('PASS' if ok else 'FAIL', n, PAUSE, '' if ok else ': ' + repr(q.said())))
finally:
    q.p.kill()
    for f in (DISK, LIB, LOG):
        if os.path.exists(f): os.remove(f)
sys.exit(0 if ok else 1)
