#!/usr/bin/env python3
"""Several files at once in the booted system, where Files is a program outside the kernel and the desktop does its jobs (apps/fileop.p):
selected with Shift and the arrows, with Ctrl+A and with Ctrl and the mouse, then cut, copied, deleted and brought back with one Undo; one carried to another folder with the mouse; then packed into a .zip
and unpacked by the Zip app (pkg/zip).
What counts is the sealed drive after the machine is off, read with the independent reference (tests/nesecure_ref.py).
Run: python3 tests/test_os_files.py [--built]   (about 7 minutes)"""
import io, os, subprocess, sys, time, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from PIL import Image
from qemu_driver import Q, prog_mark
from nefs_ref import Drive
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, D, SER = 'NeOS-Quantum-2026', 'hugopass123', 'build/files-test.img', 'build/files-serial.log'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name); Image.open('build/%s.ppm' % name).convert('RGB').save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
def keys(q, *ks):
    """one key (or a pair held together) after the other, each with time for the emulator's desktop to come round"""
    for k in ks: q.key(*k.split('+')); time.sleep(1.2)
def saved(q, quiet=8, limit=60):
    t = last = time.time(); n = q.count('S0'); any_ = 0
    while time.time() - last < (quiet if any_ else limit):
        time.sleep(0.5); c = q.count('S0')
        if c > n: n, any_, last = c, 1, time.time()
def point(q, x, y):
    """the pointer into the corner, then out to a place"""
    def move(dx, dy): q.cmd('human-monitor-command', **{'command-line': 'mouse_move %d %d' % (dx, dy)}); time.sleep(0.05)
    for _ in range(24): move(-100, -100)
    while x > 0 or y > 0:                                   # small steps: a fast mouse goes further
        a, b = min(x, 5), min(y, 5); move(a, b); x -= a; y -= b
    time.sleep(1.5)
def button(q, down): q.cmd('human-monitor-command', **{'command-line': 'mouse_button %d' % down}); time.sleep(0.8)
def click(q, x, y): point(q, x, y); button(q, 1); button(q, 0); time.sleep(1.5)
def carry(q, x0, y0, x1, y1):
    """the button goes down at one place and comes up at another"""
    def move(dx, dy): q.cmd('human-monitor-command', **{'command-line': 'mouse_move %d %d' % (dx, dy)}); time.sleep(0.05)
    point(q, x0, y0); button(q, 1); x, y = x1 - x0, y1 - y0
    while x or y: a, b = max(-5, min(x, 5)), max(-5, min(y, 5)); move(a, b); x -= a; y -= b
    time.sleep(2.5); shot(q, 'files-carried'); button(q, 0); time.sleep(1.5)
def hold(q, key, down): q.cmd('input-send-event', events=[{'type': 'key', 'data': {'down': down, 'key': {'type': 'qcode', 'data': key}}}]); time.sleep(0.5)

subprocess.run([sys.executable, 'tools/mkdisk.py', D, '128'], check=True, stdout=subprocess.DEVNULL)
q = Q(None, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-drive', 'file=%s,format=raw,if=none,id=d0' % D, '-device', 'nvme,drive=d0,serial=neos0', '-serial', 'file:' + SER])
try:
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.terminal()
    for c in ['mkdir A1', 'mkdir A2'] + ['echo %s > A1/%s.txt' % (n, n) for n in 'abcde']: q.typ(c); q.press('ret', settle=0.5)
    m = prog_mark('files'); n = q.count(m); q.typ('open files'); q.press('ret'); q.wait_for(m, n + 1, 40); time.sleep(8)
    keys(q, 'up', 'ret', 'shift+down', 'shift+down'); shot(q, 'files-three')          # a, b, c of A1
    keys(q, 'ctrl+x', 'backspace', 'down', 'ret', 'ctrl+v'); saved(q, limit=20); shot(q, 'files-moved')
    keys(q, 'ctrl+a', 'delete'); saved(q, limit=20); shot(q, 'files-binned')
    keys(q, 'ctrl+z'); saved(q, limit=20); shot(q, 'files-undone')
    click(q, 700, 302); shot(q, 'files-click')
    hold(q, 'ctrl', True); click(q, 700, 390); hold(q, 'ctrl', False); shot(q, 'files-ctrl')      # a and c, not b
    keys(q, 'ctrl+c', 'backspace', 'up', 'ret', 'ctrl+v'); saved(q, limit=20); shot(q, 'files-copied')
    # the first file of Documents, carried onto Desktop at the left
    click(q, 290, 273); carry(q, 640, 301, 290, 349); saved(q, limit=20); shot(q, 'files-dropped')
    # the four pictures into one .zip, then out of it again: Zip is a program of its own too
    m = prog_mark('zip'); n = q.count(m)
    click(q, 290, 312); keys(q, 'ctrl+a'); click(q, 1165, 566); q.wait_for(m, n + 1, 60); saved(q, limit=60); time.sleep(4); shot(q, 'files-zip')
    keys(q, 'ret'); saved(q, limit=60); time.sleep(4); shot(q, 'files-unzip')
    s = open(SER, errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'NeOS and Files run on')
finally:
    open('build/files-debug.log', 'w').write(q.dbg()); q.close()
t = Drive(D, PW).tree()
home = sorted(p[10:] for p in t if p.startswith('/home/neo/A'))
check(home == ['A1/a.txt', 'A1/c.txt', 'A1/d.txt', 'A1/e.txt', 'A2/a.txt', 'A2/b.txt', 'A2/c.txt'],
      'three files moved to A2 and brought back from the bin by one Undo, two of them, picked with the mouse, copied to A1: %s' % ' '.join(home))
check(all(v == p[-5:-4].encode() for p, v in t.items() if p.startswith('/home/neo/A')), 'every one holds what it held')
check('/home/neo/Desktop/lava.txt' in t and '/home/neo/Documents/lava.txt' not in t, 'a file carried from Documents onto Desktop with the mouse is there')
pics = {p[19:]: v for p, v in t.items() if p.startswith('/home/neo/Pictures/')}
try:
    z = zipfile.ZipFile(io.BytesIO(pics.pop('Pictures.zip'))); inside = {n: z.read(n) for n in z.namelist()}
    check(len(inside) == 4 and all(pics[n] == v for n, v in inside.items()), 'Pictures.zip holds the four pictures, every byte right')
    check(all(pics.get('Pictures/' + n) == v for n, v in inside.items()), 'and so does the folder it was unpacked into')
except Exception as e: check(False, 'Pictures.zip: %r' % e)
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
