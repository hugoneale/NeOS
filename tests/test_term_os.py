#!/usr/bin/env python3
"""The Terminal's window in the booted NeOS (docs/APPS.md, "The Terminal"), where it is a program of its own: a compile goes on in a tab that is
not shown and its tab gets a point, green or rose; two terminals share the window; a style and the classic view are there again in the next
window. What the page and the row do in every detail is tests/test_apps.py and tests/test_tabs.py, in the simulator.
Run: python3 tests/test_term_os.py [--built]   (about 3 minutes; QEMU, numpy and Pillow needed)"""
import os, shutil, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, STICK, T = 'build/term-test.img', 'build/term-xfer.img', 'build/termt'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
with open(DISK, 'ab') as f: f.truncate(os.path.getsize(DISK) + (24 << 20))
os.makedirs(T, exist_ok=True); shutil.copy('user/hello.p', T + '/hello.p')
open(T + '/wrong.p', 'w').write('target user\nfn main -> i64 !os\n  x = add 1\n  ret x\nendfn\n')
subprocess.run([sys.executable, 'tools/xfer.py', 'make', STICK, '--room', '8', T + '/hello.p', T + '/wrong.p'], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(s, wait=3): q.typ(s); q.press('ret', settle=wait)
def to(x, y, wait=0.9):
    q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': int(v) * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]); time.sleep(wait)
def button(down, wait=0.8): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}]); time.sleep(wait)
def click(x, y): to(x, y, 1.5); button(True); button(False, 2)
def drag(*points):
    to(*points[0], 1.5); button(True)
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for i in range(1, 7): to(x0 + (x1 - x0) * i // 6, y0 + (y1 - y0) * i // 6, 0.25)
    time.sleep(1.5); button(False, 3)
X, Y, W, H = 120, 70, 980, 620
def dot(a, i):
    """the colour of the point on tab i: 'green', 'rose' or ''"""
    b = a[Y + 8:Y + 42, X + 10 + 232 * i + 186:X + 10 + 232 * i + 206]; r, g, c = b[..., 0], b[..., 1], b[..., 2]
    if int(((r - g > 50) & (r - c > 30)).sum()) > 20: return 'rose'
    return 'green' if int(((g - r > 50) & (g - c > 20)).sum()) > 20 else ''
def wait_dot(i, t=40):
    end = time.time() + t
    while time.time() < end:
        d = dot(shot('term-dot'), i)
        if d: return d
        time.sleep(1.5)
    return ''
EX = ['-m', '1024', '-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet', '-drive', 'file=%s,format=raw,if=none,id=d0' % DISK, '-device', 'virtio-blk-pci,drive=d0,disable-modern=on',
      '-drive', 'file=%s,format=raw,if=none,id=d1,cache=directsync' % STICK, '-device', 'nvme,drive=d1,serial=transfer']
q = Q(None, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 150); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC); q.key('alt', 'f4'); time.sleep(3)
    q.press('meta_l', settle=2); q.typ('terminal'); time.sleep(2); q.press('ret'); q.wait_for(prog_mark('terminal'), 1, 60); time.sleep(6)
    cmd('import', 2); q.wait_for('^0', 1, 120); time.sleep(2); cmd('ls', 2); shot('term-1')
    q.key('ctrl', 't'); time.sleep(4); to(1600, 900); a = shot('term-2')
    check(not dot(a, 0) and not dot(a, 1), 'two tabs, no point on either')
    q.key('ctrl', '1'); time.sleep(3); q.typ('pc hello.p hello.bin'); q.press('ret'); q.key('ctrl', '2')
    got = wait_dot(0); shot('term-3'); check(got == 'green', 'a compile ends in a tab that is not shown: a green point (%s)' % got)
    q.key('ctrl', '1'); time.sleep(4); a = shot('term-4'); check(not dot(a, 0), 'shown, the point goes')
    q.typ('pc wrong.p wrong.bin'); q.press('ret'); q.key('ctrl', '2')
    got = wait_dot(0); shot('term-5'); check(got == 'rose', 'one that fails: a rose point (%s)' % got)
    # the first tab comes in beside the second one
    x, y = X + 100, Y + 26; before = shot('term-6')
    drag((x, y), (x + 40, y + 120), (X + 760, Y + 340)); to(1600, 900); time.sleep(2); a = shot('term-7')
    check(abs(a - before)[Y + 60:Y + 560, X + 520:X + 960].sum() > 200000, 'dragged over the right half a tab comes in beside the other')
    cmd('cd Documents', 2); cmd('ls', 2); b = shot('term-8')
    check(abs(a - b)[Y + 60:Y + 560, X + 520:X + 960].sum() > 50000 and abs(a - b)[Y + 110:Y + 560, X + 20:X + 460].sum() < 50000, 'what is typed goes to that half alone')
    # a style, and the classic view: by the file, which the program reads while it runs
    cmd('cd /home/neo', 2); cmd('mkdir Interface', 2); cmd('echo style = 5 > Interface/terminal.txt', 2); cmd('echo classic = 1 >> Interface/terminal.txt', 2); cmd('echo style = 5 >> Interface/terminal.txt', 4)
    def blue(a, x0, x1): return float((abs(a[Y + 80:Y + 560, x0:x1] - np.array([1, 0x24, 0x56])).max(2) < 12).mean())
    a = shot('term-9'); check(blue(a, X + 20, X + 460) > 0.7 and blue(a, X + 520, X + 960) > 0.7, 'a style from the file is in both halves')
    q.key('ctrl', 'shift', 'w'); time.sleep(4); n = q.count(prog_mark('terminal'))
    q.press('meta_l', settle=2); q.typ('terminal'); time.sleep(2); q.press('ret'); q.wait_for(prog_mark('terminal'), n + 1, 60); time.sleep(6); cmd('ls', 3)
    a = shot('term-10'); check(blue(a, X + 20, X + 900) > 0.7, 'and in the next window')
    check(q.count('x1') == 0 and q.alive(), 'no program died')
finally: q.close()
print('terminal in the system: all passed' if not fails else 'terminal in the system: %d failed' % len(fails)); sys.exit(1 if fails else 0)
