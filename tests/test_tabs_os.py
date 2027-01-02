#!/usr/bin/env python3
"""Tabs in the booted NeOS (docs/TABS.md), where each window is a program of its own: a tab of Files, Settings, the Browser and the Text Editor is
pulled out of its window with the mouse and becomes a window under the pointer that shows the same; put back into the row it shows the same
again, the window it left is gone, and its neighbour is untouched. Unsaved text comes along. The middle button closes a tab.
What the row does in every detail is tests/test_tabs.py, in the simulator.
Run: python3 tests/test_tabs_os.py [--built] [app ...]   (about 9 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
only = [a for a in sys.argv[1:] if a[0] != '-']
DISK = 'build/tabs-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

def start(mark='B'):
    q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet'], mem='1024')
    q.wait_for(mark, 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret')
    return q
def to(x, y, wait=0.9):
    q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': int(v) * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]); time.sleep(wait)
def button(down, which='left', wait=0.8): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': which, 'down': down}}]); time.sleep(wait)
def click(x, y, which='left'): to(x, y, 1.5); button(True, which); button(False, which, 2)
def drag(*points):
    """slowly: an emulated machine draws a few pictures a second, and the pointer has to be seen on the way"""
    to(*points[0], 1.5); button(True)
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for i in range(1, 5): to(x0 + (x1 - x0) * i // 4, y0 + (y1 - y0) * i // 4)
    time.sleep(1); button(False)
def shot(name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB')
    im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im.convert('L'), dtype=np.int16)

def shot_of(name): return np.asarray(Image.open('build/%s.png' % name).convert('L'), dtype=np.int16)

X, Y = 120, 70                           # where the first window of an empty desktop opens
def tab(i, x=X, y=Y): return x + 10 + 232 * i + 90, y + 26
def inside(a, x=X, y=Y, w=640, h=330): return a[y + 120:y + 120 + h, x + 20:x + 20 + w]
def like(a, b): return int((abs(a - b) > 60).sum())       # pixels that differ
def settled(name, want, other, x=X, y=Y, t=40):
    """a picture once the window at x, y shows `want` and not `other`; whether it does"""
    end = time.time() + t
    while True:
        a = shot(name)                                         # the pointer's place on the screen is rounded: a pixel to either side is the same place
        if min(like(inside(a, x + i, y + j), want) for i in (-1, 0, 1) for j in (-1, 0, 1)) * 4 < like(inside(a, x, y), other): return True
        if time.time() > end: return False
        time.sleep(2)

def still(name, t=90):
    """a picture of the window once it has stood the same for three looks: on a slow machine a program draws its first picture long after it
    started, and the pictures that follow are all held against this one"""
    end = time.time() + t; a = shot(name); same = 0
    while same < 3 and time.time() < end:
        time.sleep(2.5); b = shot(name); same = same + 1 if like(inside(a), inside(b)) < 40 else 0; a = b
    return a

APPS = {      # how to open it; what makes the second tab show something else
    'files': (lambda: click(985, 1037), lambda: click(X + 110, Y + 135)),
    'settings': (lambda: (q.press('meta_l', settle=2), q.typ('settings'), time.sleep(2), q.press('ret')), lambda: click(X + 110, Y + 200)),
    # the panel with the history belongs to the window, not to a tab: a page that cannot be had says so, and that is the tab's own
    'browser': (lambda: click(1039, 1037), lambda: (q.typ('https://10.0.2.2:1/'), q.press('ret'), time.sleep(8))),
    'editor': (lambda: click(1147, 1037), lambda: q.typ('kept without saving')),
}
q = start()
try:
    time.sleep(1); q.typ(PW); q.press('ret')                    # twice: the drive's password is a new one
    q.wait_for('p1', 1, 150); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.key('alt', 'f4'); time.sleep(3)                          # Getting Started
    for app, (launch, change) in APPS.items():
        if only and app not in only: continue
        n = q.count(prog_mark(app))
        launch(); q.wait_for(prog_mark(app), n + 1, 60); time.sleep(8)
        if app == 'editor': q.typ('the first'); time.sleep(2)
        to(1600, 900); whole = still('tabs-%s-1' % app); first = inside(whole)
        q.key('ctrl', 't'); time.sleep(4); change(); time.sleep(3)
        to(1600, 900); second = inside(still('tabs-%s-2' % app))
        check(like(first, second) > 300, '%s: a second tab shows something of its own' % app)
        # out of the row, down and to the right: the pointer holds the tab at the same place of the new window
        px, py = tab(1); nx, ny = X + 420, Y + 190
        drag((px, py), (px + 40, py + 120), (nx + 100, ny + 24)); to(1600, 900)
        q.wait_for(prog_mark(app), n + 2, 60); check(True, '%s: pulled out it is a window, a program of its own' % app)
        check(settled('tabs-%s-3' % app, second, first, nx, ny), '%s: which shows what the tab showed, under the pointer' % app)
        a = shot('tabs-%s-4' % app)[Y + 60:Y + 185, X + 20:X + 400]; check(like(a, whole[Y + 60:Y + 185, X + 20:X + 400]) < 400, '%s: the window it left shows its other tab' % app)
        drag((nx + 100, ny + 24), (px + 40, py + 120), (px, py)); to(1600, 900)
        check(settled('tabs-%s-5' % app, second, first), '%s: back in the row it shows the same again' % app)
        q.key('ctrl', '1')
        check(settled('tabs-%s-6' % app, first, second), '%s: and its neighbour is as it was' % app)
        # its tabs at the side: the program draws and hears beside them, and knows nothing of it
        # (a page keeps to the middle of its window, so of the browser only the bar with the address)
        high, far = (110, 400) if app == 'browser' else (360, 200)
        def left(a, s): return a[Y + 60:Y + high, X + 20 + s:X + far + s]
        def beside(name, s, want, other):
            for _ in range(15):
                to(1600, 900); a = shot(name)
                if like(left(a, s), want) < max(like(left(a, s), other) // 10, 200): return True
                time.sleep(2)
            return False
        top = left(shot('tabs-%s-a' % app), 0); two = left(shot_of('tabs-%s-2' % app), 0)
        px, py = tab(0); click(px, py, 'right'); click(px + 80, py + 341)
        wide = 264
        check(beside('tabs-%s-side' % app, wide, top, two), '%s: beside its tabs it shows the same, moved' % app)
        click(X + 27, Y + 64)
        check(beside('tabs-%s-fold' % app, 58, top, two), '%s: and when they are folded' % app)
        click(X + 29, Y + 130 + 38 + 19)
        check(beside('tabs-%s-fold2' % app, 58, two, top), '%s: a picture of the folded strip shows its tab' % app)
        click(X + 29, Y + 130 + 38 + 19, 'right'); click(X + 109, Y + 130 + 38 + 19 + 341); time.sleep(2); q.key('ctrl', '1')
        check(settled('tabs-%s-top' % app, first, second), '%s: on top again' % app)
        click(*tab(0), 'middle')
        if app == 'editor':
            time.sleep(2); a = shot('tabs-editor-7'); q.press('esc', settle=2); check(settled('tabs-editor-8', first, second), 'editor: one with unsaved text is not closed without a question')
            break
        to(1600, 900); check(settled('tabs-%s-7' % app, second, first), '%s: the middle button closes a tab, and the other one shows' % app)
        if app == 'files':                                         # and so it is left, for the look after the restart
            px, py = tab(0); click(px, py, 'right'); click(px + 80, py + 341); to(1600, 900); time.sleep(12); was = shot('tabs-restart-1')
        q.key('ctrl', 'w'); time.sleep(5)
    # the choice is the app's, and it is there after a restart
    if not only or 'files' in only:
        q.close()
        q = start('A'); q.wait_for('p1', 1, 150); time.sleep(12); q.sign_in(ACC); n = q.count(prog_mark('files')); click(985, 1037); q.wait_for(prog_mark('files'), n + 1, 60); time.sleep(8); to(1600, 900)
        now = shot('tabs-restart-2'); part = lambda a, d=0: a[Y + d + 48:Y + d + 84, X + d + 4:X + d + 260]     # the head of the column; the second one opens beside Getting Started: 34 further
        check(like(part(was), part(now, 34)) < 60 and abs(int(now[Y + 334, X + 134]) - int(now[Y + 334, X + 334])) > 8, 'files: its tabs are at the side after a restart')
finally:
    q.close()
print('%d failed' % len(fails) if fails else 'tabs work in the booted NeOS')
sys.exit(1 if fails else 0)
