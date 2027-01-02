#!/usr/bin/env python3
"""The Theme Maker in the booted system, as a program outside the kernel (pkg/thememaker, apps/themes.p): the arrow keys turn the main colour
of everything on the screen, it stays for as long as the person is at the window, and Ctrl+Alt+Home brings the normal look.   Run: python3 tests/test_os_themes.py [--built]   (about 4 minutes)"""
import os, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from PIL import Image
from qemu_driver import Q, prog_mark
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, D, SER = 'NeOS-Quantum-2026', 'hugopass123', 'build/themes-test.img', 'build/themes-serial.log'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def hue(q, name):
    """how much more green or blue than red the whole picture has: the normal look is pink, so below zero"""
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    r, g, b = im.resize((1, 1), Image.BOX).getpixel((0, 0)); return max(g, b) - r, im.size
subprocess.run([sys.executable, 'tools/mkdisk.py', D, '128'], check=True, stdout=subprocess.DEVNULL)
q = Q(None, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-drive', 'file=%s,format=raw,if=none,id=d0,cache=writethrough' % D, '-device', 'nvme,drive=d0,serial=neos0', '-serial', 'file:' + SER])
try:
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    a, size = hue(q, 'themes-0'); check(a < 0, 'the normal look is pink (%d)' % a)
    m = prog_mark('thememaker'); n = q.count(m)
    q.press('meta_l', settle=2); q.typ('theme maker'); q.press('ret'); q.wait_for(m, n + 1, 60); time.sleep(8)
    for _ in range(24): q.press('left', settle=0.3)       # 24 steps of 6 degrees: from red to blue
    time.sleep(4); b, _ = hue(q, 'themes-1')
    check(b > 8, 'the arrow keys turned all of it to blue (%d)' % b)
    time.sleep(24); b, _ = hue(q, 'themes-2')
    check(b > 8, 'it stays while the person is at the window (%d)' % b)
    s = open(SER, errors='replace').read(); check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'NeOS and the Theme Maker run on')
    q.press('ctrl', 'alt', 'home', settle=4); c, _ = hue(q, 'themes-3')
    check(c < 0, 'Ctrl+Alt+Home: pink again (%d)' % c)
finally:
    open('build/themes-debug.log', 'w').write(q.dbg()); q.close()
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
