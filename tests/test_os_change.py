#!/usr/bin/env python3
"""Change this in the booted system (shell/change.p), with Files as a program outside the kernel in front: Shift+F10, its last entry, a wish
in words. The dock turns dark blue and grows; left alone it goes back after 20 seconds; kept, it is there again after a restart from the
sealed drive. What counts is the picture on the screen.
Run: python3 tests/test_os_change.py [--built]   (about 5 minutes)"""
import os, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from PIL import Image
from qemu_driver import Q, prog_mark
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, D, SER = 'NeOS-Quantum-2026', 'hugopass123', 'build/change-test.img', 'build/change-serial.log'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return im
def dock(q, name):
    """how high the dark blue is in the middle of the dock's left end, and the colour there"""
    im = shot(q, name); W, H = im.size
    blue = lambda p: p[2] > p[0] + 12 and sum(p) < 330
    rows = [sum(blue(im.getpixel((x, y))) for x in range(W // 2 - 420, W // 2 + 420)) for y in range(H - 110, H)]
    return sum(n > 60 for n in rows)
def start(first):
    q = Q(None, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-drive', 'file=%s,format=raw,if=none,id=d0,cache=writethrough' % D, '-device', 'nvme,drive=d0,serial=neos0', '-serial', 'file:' + SER])
    try:
        q.wait_for('B' if first else 'A', 1, 180); time.sleep(1); q.typ(PW); q.press('ret')
        if first: time.sleep(1); q.typ(PW); q.press('ret')
        q.wait_for('p1', 1, 180); time.sleep(12)
        if first:
            q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
            for _ in range(4): q.press('ret', settle=1)
        q.sign_in(ACC)
    except BaseException: q.close(); raise
    return q
def ask(q, words):
    q.press('shift', 'f10', settle=2); q.press('up', settle=1); q.press('ret', settle=2); q.typ(words); q.press('ret', settle=3)

subprocess.run([sys.executable, 'tools/mkdisk.py', D, '128'], check=True, stdout=subprocess.DEVNULL)
q = start(True)
try:
    q.terminal(); m = prog_mark('files'); n = q.count(m); q.typ('open files'); q.press('ret'); q.wait_for(m, n + 1, 40); time.sleep(8)
    check(dock(q, 'change-0') == 0, 'the dock is pale at first')
    ask(q, 'make the dock dark blue and bigger'); a = dock(q, 'change-1')
    check(a > 62, 'the words change the dock on the screen: %d lines of it are dark blue' % a)
    time.sleep(24); check(dock(q, 'change-2') == 0, 'left alone it goes back by itself')
    q.press('esc', settle=2)
    ask(q, 'make the dock dark blue and bigger'); q.press('ret', settle=2); time.sleep(24); a = dock(q, 'change-3')
    check(a > 62, 'kept, it stays: %d lines' % a)
    q.press('esc', settle=2); time.sleep(15)
    s = open(SER, errors='replace').read(); check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'NeOS and Files run on')
finally:
    open('build/change-debug.log', 'w').write(q.dbg()); q.close()
q = start(False)
try:
    time.sleep(10); a = dock(q, 'change-4'); check(a > 62, 'after a restart it is there again: %d lines' % a)
finally: q.close()
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
