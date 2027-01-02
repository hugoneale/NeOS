#!/usr/bin/env python3
"""The desktop rests when nobody touches it (docs/DEPTH.md, "When nothing needs drawing"): the whole system in QEMU with four processors.
NeOS 0.16.0 drew the screen again in every round of its loop and kept one processor at 100% for as long as it was on. Measured from
outside, by the time QEMU itself uses: the share of one processor in the first 20 seconds and after that, and that a key brings the
screen back at once. The limits are shares of time, which the desktop keeps to on a slow machine too.
Run: tests/test_os_rest.py [--built]   (about 2 minutes; --built: build/neos-os.bin is there already)"""
import glob, os, subprocess, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/rest-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
q = Q(DISK, kernel='build/neos-os.bin', mem='1024', extra=['-smp', '4', '-accel', 'tcg,thread=multi', '-nic', 'none'])
def used():
    """seconds of processor time of QEMU so far, all its threads"""
    n = 0
    for p in glob.glob('/proc/%d/task/*/stat' % q.p.pid):
        f = open(p).read().rsplit(')', 1)[1].split(); n += int(f[11]) + int(f[12])
    return n / os.sysconf('SC_CLK_TCK')
def share(seconds):
    a, n, t = used(), q.count('.'), time.time(); time.sleep(seconds); d = time.time() - t
    return 100 * (used() - a) / d, (q.count('.') - n) / d
try:
    q.wait_for('B', 1, 120); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 200); time.sleep(8)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=3)
    for i in range(5): q.press('ret', settle=2)
    q.sign_in(ACC); time.sleep(5)
    s, n = share(10)
    check(s < 75, 'nobody touches it: %.0f%% of one processor, %.1f pictures a second' % (s, n))
    # the pointer moves to and fro over a place where nothing answers it: its picture is laid over the desktop's, which has little to draw
    go = [1]
    def move():
        k = 0
        while go[0]:
            q.cmd('human-monitor-command', **{'command-line': 'mouse_move %d 0' % (6 if k // 40 % 2 == 0 else -6)}); k += 1; time.sleep(.03)
    t = threading.Thread(target=move); t.start(); time.sleep(1); s, n = share(10); go[0] = 0; t.join()
    check(s < 80, 'the pointer moves: %.0f%% of one processor, %.1f pictures a second' % (s, n))
    time.sleep(23)
    s, n = share(15)
    check(s < 50, 'after 20 seconds: %.0f%% of one processor, %.1f pictures a second' % (s, n))
    check(n > 0.5, 'and the clock and the tiles are still drawn')
    n, t = q.count('.'), time.time(); q.key('meta_l')
    while q.count('.') < n + 3 and time.time() - t < 10: time.sleep(.01)
    t = time.time() - t
    check(t < 3, 'a key brings the quick pace back: three pictures in %.1f s' % t)
finally: q.close(); os.remove(DISK)
sys.exit('%d failed' % len(fails) if fails else 0)
