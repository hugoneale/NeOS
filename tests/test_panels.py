#!/usr/bin/env python3
"""The system panels as programs outside the kernel, in the NeOS image (docs/PROGRAMS.md). Quick settings is opened and runs as a
program of its own (prog/ctl.p): its switches and its slider change the settings of the whole desktop, a line of it opens Settings at
the page it names, and when it is made to fault its place says so, the desktop goes on, and it opens again. Then Jepa and kernel
(prog/jepa.p) and Personalise (prog/pers.p): each starts as a program, does what it is for, and is made to fault and opened again.
Run: tests/test_panels.py   (about 6 minutes; QEMU, numpy and Pillow needed)"""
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

def fault(q, word, name):
    """the panel made to fault from the Terminal, then opened again with the button in its place"""
    q.terminal()
    x0, n0 = q.count('x1'), started(q, name)
    cmd(q, 'crash ' + word, 4)
    ok = until(q, 'x1', x0 + 1, t=20) and q.alive()
    click(q, 1600, 565, 6)                                       # Open again
    return ok and started(q, name) == n0 + 1

def seen(q, name, want, t=30):
    """pictures until one is as wanted: the emulator draws about one picture a second, and a click needs two or three of them to show.
    Returns whether it came, and the last picture"""
    end = time.time() + t
    while True:
        a = shot(q, name)
        if want(a) or time.time() > end: return bool(want(a)), a
        time.sleep(1)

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
    click(q, 1528, 264, 1)
    ok, b = seen(q, 'panel-2', lambda b: lum(b, LOW) < lum(a, LOW) - 60 and lum(b, BAR) < lum(a, BAR) - 60)
    check(ok, 'Light mode clicked off in the panel: the whole desktop turns dark (panel %.0f to %.0f, top bar %.0f to %.0f)' % (lum(a, LOW), lum(b, LOW), lum(a, BAR), lum(b, BAR)))
    time.sleep(3)
    click(q, 1528, 264, 1)
    ok, c = seen(q, 'panel-3', lambda c: abs(lum(c, LOW) - lum(a, LOW)) < 6 and abs(lum(c, BAR) - lum(a, BAR)) < 6)
    check(ok, 'and clicked on again it is light as before')
    time.sleep(3)

    # ---- the brightness: a click a quarter along the slider, then at its end
    click(q, 1586, 338, 1)
    ok, d = seen(q, 'panel-4', lambda d: lum(d, BAR) < 0.6 * lum(c, BAR))
    check(ok, 'a click on the brightness slider dims the whole screen (top bar %.0f to %.0f)' % (lum(c, BAR), lum(d, BAR)))
    click(q, 1839, 338, 1)
    ok, e = seen(q, 'panel-5', lambda e: lum(e, BAR) > 0.97 * lum(c, BAR))
    check(ok, 'and a click at its end makes it bright again (%.0f)' % lum(e, BAR))
    time.sleep(3); e = shot(q, 'panel-5')

    # ---- made to fault: its place says so, the desktop goes on, and it opens again
    q.terminal()
    x0 = q.count('x1')
    cmd(q, 'crash quick', 4)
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

    # ---- Jepa and kernel: it only shows, and may see the agents' ledger without the right to act on them
    q.terminal()
    cmd(q, 'open jepa', 7)
    j = shot(q, 'panel-jepa')
    check(started(q, 'jepa') == 1, 'Jepa and kernel runs as a program outside the kernel')
    check((j[150:740, 1460:1890].max(axis=2) < 110).sum() > 4000, 'it shows what the Reflex Engine sees and the numbers of the kernel')
    check(fault(q, 'jepa', 'jepa'), 'made to fault it ends alone and opens again')

    # ---- Personalise: an accent, a look by its name and back
    q.terminal()
    cmd(q, 'open personalise', 7)
    p0 = shot(q, 'panel-pers-1')
    check(started(q, 'pers') == 1, 'Personalise runs as a program outside the kernel')
    bar = lambda a: a[388:392, 1620:1670].reshape(-1, 3).mean(axis=0)        # the filled part of its first slider: the accent
    click(q, 1727, 342, 1)                                        # the blue accent
    ok, p1 = seen(q, 'panel-pers-2', lambda p: bar(p)[2] > bar(p)[0] + 40)
    check(bar(p0)[0] > bar(p0)[2] + 40 and ok, 'an accent clicked in it colours the controls (red %s, then blue %s)' % (bar(p0).round(), bar(p1).round()))
    click(q, 1639, 342, 1)                                        # and the red one again
    ok, p1 = seen(q, 'panel-pers-2b', lambda p: bar(p)[0] > bar(p)[2] + 40)
    click(q, 1785, 620, 1)                                        # the look named Midnight
    ok, p2 = seen(q, 'panel-pers-3', lambda p: lum(p, BAR) < lum(p0, BAR) - 60)
    check(ok, 'a look clicked by its name is tried on the whole desktop (top bar %.0f to %.0f)' % (lum(p0, BAR), lum(p2, BAR)))
    time.sleep(4)                                                 # the panel hears of the trial and offers Undo
    click(q, 1565, 964, 1)                                        # Undo
    ok, p3 = seen(q, 'panel-pers-4', lambda p: abs(lum(p, BAR) - lum(p0, BAR)) < 6)
    check(ok, 'and Undo in the panel takes it back (%.0f)' % lum(p3, BAR))
    check(fault(q, 'personalise', 'pers'), 'made to fault it ends alone and opens again')
finally:
    open('build/panel-boot.log', 'w').write(q.dbg()); q.close()
sys.exit(1 if fails else 0)
