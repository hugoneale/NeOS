#!/usr/bin/env python3
"""The Tablet (shell/tablet.p, docs/MODES.md) in the booted NeOS image, where the apps are programs outside the kernel and the pointer is
a real USB device: it starts from the mode switcher, an app takes the whole screen, two stand side by side, the home page and its search
open one, the keyboard on the screen types into a program, and back on the desktop the windows are where they were.
Run: tests/test_os_tablet.py [--built] [--pictures FOLDER]   (QEMU with a USB tablet; --pictures keeps every screen, and the dark ones)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
OUT = os.path.abspath(sys.argv[sys.argv.index('--pictures') + 1]) if '--pictures' in sys.argv else ''
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
if OUT: os.makedirs(OUT, exist_ok=True)
DISK = 'build/tablet-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); os.remove('build/%s.ppm' % name)
    im.save('%s/%s.png' % (OUT or 'build', name))
    return np.asarray(im, dtype=np.int16)
def still(q, name, t=40):
    """the picture once two in a row are nearly the same: what moved has arrived (the soda in the glass never stops)"""
    a = shot(q, name); t0 = time.time()
    while time.time() - t0 < t:
        time.sleep(2); b = shot(q, name)
        if (np.abs(a - b).max(2) > 24)[70:960, 300:1600].sum() < 3000: return b
        a = b
    return a
def move(q, x, y): q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, W), ('y', y, H))])
def button(q, down): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
def click(q, x, y, wait=3):
    move(q, x, y); time.sleep(0.5)
    for down in (True, False): button(q, down); time.sleep(0.35)
    time.sleep(wait)
def drag(q, x0, y0, x1, y1):
    move(q, x0, y0); time.sleep(0.5); button(q, True); time.sleep(0.5)
    for i in range(1, 9): move(q, x0 + (x1 - x0) * i // 8, y0 + (y1 - y0) * i // 8); time.sleep(0.2)
    time.sleep(0.5); button(q, False); time.sleep(3)
def mode(q, k): q.key('meta_l', 'spc'); time.sleep(2.5); q.press(k, settle=4)
def ask(q, words): q.key('ctrl', 'spc'); time.sleep(4); q.typ(words); time.sleep(3); q.press('ret'); time.sleep(3); q.press('ret'); time.sleep(6)
def changed(a, b, box):
    """the share of a box that is another picture"""
    x0, y0, x1, y1 = box; return float((np.abs(a - b).max(2) > 24)[y0:y1, x0:x1].mean())
def paper(a, box):
    """the share of a box that is the plain ground of an app in the light"""
    x0, y0, x1, y1 = box; return float((a[y0:y1, x0:x1].min(2) > 232).mean())
def edge(a, x, y0=300, y1=800):
    """whether a card ends at this x: there the brightness changes along most of the line"""
    d = np.abs(a[y0:y1, x - 6:x + 7].mean(2)[:, :-1] - a[y0:y1, x - 6:x + 7].mean(2)[:, 1:]); return float((d.max(1) > 6).mean())

# where things stand (tests/test_tablet.py has the same)
W, H, BARX, GAP = 1920, 1080, 19, 20
LW = (W - 2 * BARX - GAP) * 168 // 256
HOME, FILES, BROWSER, TERMINAL, EDITOR, KEYS = 0, 1, 2, 3, 4, 6
more = 0                                 # apps in the dock beside the five that are always there: it grows by a place for each
def dock(q, i, wait=5):
    k = i + more if i > 5 else i
    click(q, 960 - (7 * 92 + 34 + (92 * more + 17 if more else 0)) // 2 + 46 + 92 * k + 17 * (i > 0) + 17 * (i > 5) + 17 * (i > 5 and more > 0), 1022, wait)
def grid(i): return 276 + 152 * (i % 10), 310 + 132 * (i // 10)
def side(i): return 1355 + 150 * (i % 4), 184 + 132 * (i // 4)
CALENDAR = 4                             # its place from A to Z
ROWS = (('qwertyuiop', 0), ('asdfghjkl', 2), ('zxcvbnm', 5))
def key_at(c):
    """the middle of a key of the keyboard on the screen"""
    r, at, w = next((r, s + 4 * t.index(c), 4) for r, (t, s) in enumerate(ROWS) if c in t) if c.isalpha() else {' ': (3, 6, 26), '\n': (1, 38, 8)}[c]
    return int(352 + (at + w / 2) * 1702 / 64) - 4, 818 + 62 * r + 27
def typed(q, words):
    for c in words: click(q, *key_at(c), wait=0.15)
REST = (1890, 1066)                      # the pointer out of the way

q = Q(DISK, kernel='build/neos-os.bin', mem='1024', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('B', 1, 180); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC); time.sleep(6)
    move(q, *REST); desk = still(q, '01-desktop')
    q.key('meta_l', 'spc'); time.sleep(3); still(q, '02-switcher', 12)
    q.press('2', settle=5); a = still(q, '03-welcome')
    check(changed(a, desk, (640, 975, 1280, 1070)) > .1, 'the switcher leads to the Tablet: its dock has large tiles and names')
    # ---- one app
    n = q.count('u1'); dock(q, TERMINAL, 8); move(q, *REST)
    check(q.count('u1') == n + 1, 'the Terminal, a program outside the kernel, starts from the dock')
    q.typ('help'); q.press('ret', settle=3); a = still(q, '04-terminal')
    check(edge(a, BARX) > .8 and edge(a, W - BARX) > .8, 'and fills the screen from edge to edge')
    dock(q, FILES, 8); move(q, *REST); a = still(q, '05-files')
    check(paper(a, (700, 400, 1880, 900)) > .5, 'so does Files')
    # ---- two side by side
    click(q, W - BARX - 69, 88, 4); move(q, *REST); a = still(q, '06-choose')
    check(edge(a, BARX + LW) > .8, 'its middle button gives a third of the screen away')
    click(q, *side(CALENDAR), wait=8); more = 1; move(q, *REST); a = still(q, '07-two')
    check(edge(a, BARX + LW) > .8 and edge(a, BARX + LW + GAP) > .8, 'and the app chosen stands there')
    drag(q, BARX + LW + GAP // 2, 515, W // 2, 515); move(q, *REST); a = still(q, '08-half')
    check(edge(a, W // 2 - GAP // 2) > .8 and edge(a, W // 2 + GAP // 2) > .8, 'the handle between them brings both to a half')
    # ---- the home page, its search and the keyboard
    dock(q, HOME, 4); move(q, *REST); a = still(q, '09-home')
    check(paper(a, (200, 250, 1720, 940)) > .5, 'Home shows every app')
    click(q, 1550, 130, 4); typed(q, 'edit'); move(q, *REST); a = still(q, '10-search')
    n = q.count('u1'); typed(q, '\n'); time.sleep(8); dock(q, KEYS, 4); move(q, *REST)
    a = still(q, '11-editor'); typed(q, 'hello from the tablet\n'); typed(q, 'typed with a finger'); move(q, *REST); b = still(q, '12-typed')
    check(changed(a, b, (BARX + 20, 120, W - 40, 780)) > .0008, 'the keyboard on the screen types into the Editor that the search found')
    check(changed(a, b, (400, 1000, 1500, 1060)) < .02, 'and stays where it is')
    hide = lambda: click(q, int(352 + 43 * 1702 / 64) - 4, 818 + 186 + 27, 4)
    hide()
    if OUT:
        dock(q, HOME, 3); ask(q, 'turn on dark mode'); move(q, *REST); still(q, '13-dark-home')
        dock(q, FILES, 6); move(q, *REST); still(q, '14-dark-files'); click(q, W - BARX - 69, 88, 4); dock(q, TERMINAL, 6); move(q, *REST); still(q, '15-dark-two')
        dock(q, KEYS, 4); move(q, *REST); still(q, '16-dark-keyboard'); hide(); ask(q, 'turn on light mode'); dock(q, EDITOR, 5)
    # ---- and back
    mode(q, '1'); time.sleep(4); move(q, *REST); a = still(q, '17-desktop-again')
    check(changed(a, desk, (1290, 80, 1500, 300)) < .1, 'back on the desktop the tiles are there')
    check(edge(a, 256, 300, 780) > .5 and edge(a, 1096, 300, 780) > .5, 'and the window of the Editor is as wide as the desktop made it')
    check(q.alive(), 'NeOS still runs')
finally:
    q.close()
    if os.path.exists(DISK): os.remove(DISK)
print('the Tablet in the booted system: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
