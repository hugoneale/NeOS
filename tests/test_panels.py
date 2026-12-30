#!/usr/bin/env python3
"""The system panels as programs outside the kernel, in the NeOS image (docs/PROGRAMS.md). Quick settings is opened and runs as a
program of its own (prog/ctl.p): its switches and its slider change the settings of the whole desktop, a line of it opens Settings at
the page it names, and when it is made to fault its place says so, the desktop goes on, and it opens again.
Run: tests/test_panels.py   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/panel-test.img'
# each start of a program is u1 on the debug console, followed by a letter for which one: a for the first of prog/PROGS
PROGS = [l.split()[0] for l in open('prog/PROGS') if l.strip() and l[0] != '#']
def started(q, name): return q.count('u1' + chr(97 + PROGS.index(name)))
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(q, s, wait=3):
    q.typ(s); q.press('ret', settle=wait)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def click(q, x, y, settle=3):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.4)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
    time.sleep(settle)

# the panel stands at the right side of the screen: its empty lower part, and a part of the desktop it does not cover
LOW = (slice(620, 960), slice(1470, 1880))
BAR = (slice(24, 44), slice(600, 1400))
def lum(a, part): return float(a[part].mean())

q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=120), 'the programs of this image are written to /apps on the drive')
    time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.terminal()
    cmd(q, 'open quick', 6)
    check(started(q, 'ctl') == 1, 'Quick settings runs as a program outside the kernel')
    a = shot(q, 'panel-1')
    words = a[150:310, 1460:1890]
    check(lum(a, LOW) > 200 and (words.max(axis=2) < 110).sum() > 600, 'it draws its switches with the words of the desktop')

    # ---- a switch: Light mode off, and on again
    click(q, 1528, 264, 4)
    b = shot(q, 'panel-2')
    check(lum(b, LOW) < lum(a, LOW) - 60 and lum(b, BAR) < lum(a, BAR) - 60, 'Light mode clicked off in the panel: the whole desktop turns dark (panel %.0f to %.0f, top bar %.0f to %.0f)' % (lum(a, LOW), lum(b, LOW), lum(a, BAR), lum(b, BAR)))
    click(q, 1528, 264, 4)
    c = shot(q, 'panel-3')
    check(abs(lum(c, LOW) - lum(a, LOW)) < 6 and abs(lum(c, BAR) - lum(a, BAR)) < 6, 'and clicked on again it is light as before')

    # ---- the brightness: a click a quarter along the slider, then at its end
    click(q, 1586, 338, 3)
    d = shot(q, 'panel-4')
    check(lum(d, BAR) < 0.6 * lum(c, BAR), 'a click on the brightness slider dims the whole screen (top bar %.0f to %.0f)' % (lum(c, BAR), lum(d, BAR)))
    click(q, 1839, 338, 3)
    e = shot(q, 'panel-5')
    check(lum(e, BAR) > 0.97 * lum(c, BAR), 'and a click at its end makes it bright again (%.0f)' % lum(e, BAR))

    # ---- made to fault: its place says so, the desktop goes on, and it opens again
    q.terminal()
    cmd(q, 'ps', 2); shot(q, 'panel-ps')
    x0 = q.count('x1')
    cmd(q, 'crash 3', 4)
    check(until(q, 'x1', x0 + 1, t=20) and q.alive(), 'Quick settings made to fault ends alone: a report is written and the desktop carries on')
    f = shot(q, 'panel-6')
    check(abs(f[150:560, 1460:1890] - e[150:560, 1460:1890]).mean() > 8, 'its place says that it stopped')
    cmd(q, 'help', 3)
    g = shot(q, 'panel-7')
    check(abs(g[120:980, 980:1430] - f[120:980, 980:1430]).sum() > 20000, 'the Terminal still answers')
    click(q, 1600, 565, 6)                                       # Open again
    h = shot(q, 'panel-8')
    check(started(q, 'ctl') == 2, 'Quick settings can be opened again in the same place')
    check(abs(h[150:310, 1460:1890] - e[150:310, 1460:1890]).mean() < 1, 'and its switches stand as before')

    # ---- a way out: the Network line opens Settings, a program too, at its Network page
    click(q, 1676, 396, 8)
    s = shot(q, 'panel-9')
    check(started(q, 'settings') == 1 and q.alive(), 'the Network line opens Settings')
    # the page shown is the one with the grey pill behind its name in the list at the left: a strip above the words of each line
    rows = [float(s[265 + 46 * i:270 + 46 * i, 300:460].mean()) for i in range(9)]
    check(int(np.argmin(rows)) == 2 and sorted(rows)[1] - min(rows) > 5, 'at its Network page, the third of nine (%s)' % ' '.join('%.0f' % r for r in rows))
finally:
    open('build/panel-boot.log', 'w').write(q.dbg()); q.close()
sys.exit(1 if fails else 0)
