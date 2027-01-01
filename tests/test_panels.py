#!/usr/bin/env python3
"""The system panels as programs outside the kernel, in the NeOS image (docs/PROGRAMS.md). Quick settings is opened and runs as a
program of its own (prog/ctl.p): its switches and its slider change the settings of the whole desktop, a line of it opens Settings at
the page it names, and when it is made to fault its place says so, the desktop goes on, and it opens again. Then Jepa Kernel
(prog/jepa.p), Personalise (prog/pers.p), System Monitor (prog/res.p), Devices (prog/dev.p) and the Hive with its
conversations (prog/hive.p): each starts as a program, does what it is for, and is made to fault and opened again. Devices is paired
with a second device, which is the other implementation of the protocol in tests/devices_peer.py, by clicks in the panel alone. In
the Hive the one switch stops the agents, a line goes to VEGA, and an agent does its job from its page.
Run: tests/test_panels.py   (about 16 minutes; QEMU, numpy, Pillow and cryptography needed)"""
import os, re, socket, struct, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
from devices_peer import Peer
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
def point(q, x, y):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.4)
def click(q, x, y, settle=3):
    point(q, x, y)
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

def still(q, name, t=20):
    """pictures until the panel has stopped changing. A click counts where the button goes down and comes up on the same control, so
    one made while a panel lays itself out anew is dropped, as it should be"""
    # the curve of the processor in Quick settings (y 404 to 464) moves every second
    def moved(a, b): return max(abs(b[r, 1444:1910] - a[r, 1444:1910]).max() for r in (slice(80, 404), slice(464, 1000)))
    end = time.time() + t; a = shot(q, name)
    while time.time() < end:
        time.sleep(1.2); b = shot(q, name)
        if moved(a, b) < 12: return b
        a = b
    return a
def opened(q, name, t=90, low=980):
    """pictures until the panel's program has drawn: until then its place says "Opening..." in pale writing and nothing else, and a
    loaded machine takes its time over that. Then until it stands still. Returns the picture"""
    seen(q, name, lambda a: int((a[130:low, 1460:1890].max(axis=2) < 110).sum()) > 300, t)
    return still(q, name)
def digits(q):
    m = re.findall(r'd3(\d{6})', q.dbg()); return int(m[-1]) if m else None
def free_port():
    s = socket.socket(); s.bind(('127.0.0.1', 0)); p = s.getsockname()[1]; s.close(); return p
PORT = free_port()

# Quick settings stands at the right side of the screen: the strip under its buttons, and a part of the desktop it does not cover
LOW = (slice(516, 530), slice(1470, 1880))
BAR = (slice(24, 44), slice(600, 1400))
def lum(a, part): return float(a[part].mean())

q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet',
      '-device', 'virtio-net-pci,netdev=n0', '-netdev', 'user,id=n0,hostfwd=tcp:127.0.0.1:%d-:5870' % PORT])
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
    a = opened(q, 'panel-1', low=520)      # below that the desktop itself draws the messages
    check(started(q, 'ctl') == 1, 'Quick settings runs as a program outside the kernel')
    words = a[140:400, 1460:1890]
    check(lum(a, LOW) > 200 and (words.max(axis=2) < 110).sum() > 600, 'it draws its switches with the words of the desktop')

    # ---- a switch: Dark on, and off again
    click(q, 1510, 358, 1)
    ok, b = seen(q, 'panel-2', lambda b: lum(b, LOW) < lum(a, LOW) - 60 and lum(b, BAR) < lum(a, BAR) - 60)
    check(ok, 'Dark clicked in the panel: the whole desktop turns dark (panel %.0f to %.0f, top bar %.0f to %.0f)' % (lum(a, LOW), lum(b, LOW), lum(a, BAR), lum(b, BAR)))
    time.sleep(3)
    click(q, 1510, 358, 1)
    ok, c = seen(q, 'panel-3', lambda c: abs(lum(c, LOW) - lum(a, LOW)) < 6 and abs(lum(c, BAR) - lum(a, BAR)) < 6)
    check(ok, 'and clicked again it is light as before')
    time.sleep(3)

    # ---- the brightness: a click a quarter along the slider, then at its end
    click(q, 1592, 283, 1)
    ok, d = seen(q, 'panel-4', lambda d: lum(d, BAR) < 0.6 * lum(c, BAR))
    check(ok, 'a click on the brightness slider dims the whole screen (top bar %.0f to %.0f)' % (lum(c, BAR), lum(d, BAR)))
    click(q, 1829, 283, 1)
    ok, e = seen(q, 'panel-5', lambda e: lum(e, BAR) > 0.97 * lum(c, BAR))
    check(ok, 'and a click at its end makes it bright again (%.0f)' % lum(e, BAR))
    point(q, 1400, 1000); time.sleep(3); e = shot(q, 'panel-5')    # the pointer on the bare wallpaper: everything in the panel has a word of help

    # ---- made to fault: its place says so, the desktop goes on, and it opens again
    q.terminal()
    x0 = q.count('x1')
    cmd(q, 'crash quick', 4)
    check(until(q, 'x1', x0 + 1, t=20) and q.alive(), 'Quick settings made to fault ends alone: a report is written and the desktop carries on')
    # the mark comes when the program has ended; the picture of it comes a frame or two later
    ok, f = seen(q, 'panel-6', lambda a: abs(a[150:560, 1460:1890] - e[150:560, 1460:1890]).mean() > 8)
    check(ok, 'its place says that it stopped')
    cmd(q, 'help', 3)
    ok, g = seen(q, 'panel-7', lambda a: abs(a[120:980, 980:1430] - f[120:980, 980:1430]).sum() > 20000)
    check(ok, 'the Terminal still answers')
    click(q, 1600, 333, 6)                                       # Open again
    point(q, 1400, 1000)                                         # where it was before, so that no switch lies under it
    h = opened(q, 'panel-8', low=520)
    check(started(q, 'ctl') == 2, 'Quick settings can be opened again in the same place')
    check(abs(h[140:400, 1460:1890] - e[140:400, 1460:1890]).mean() < 1, 'and its switches stand as before')

    # ---- a way out: the Network card opens Settings, a program too, at its Network page
    click(q, 1560, 172, 8)
    # the page shown is the one with the grey pill behind its name in the list at the left: a strip above the words of each line.
    # Settings is a program too, and its window says "Opening..." until it has drawn
    def strips(a): return [float(a[309 + 42 * i:313 + 42 * i, 381:467].mean()) for i in range(15)]
    ok, s = seen(q, 'panel-9', lambda a: int(np.argmin(strips(a))) == 3 and sorted(strips(a))[1] - min(strips(a)) > 5, 60)
    check(started(q, 'settings') == 1 and q.alive(), 'the Network card opens Settings')
    check(ok, 'at its Network page, the fourth of fifteen (%s)' % ' '.join('%.0f' % r for r in strips(s)))

    # ---- Jepa Kernel: it only shows, and may see the agents' ledger without the right to act on them
    q.terminal()
    cmd(q, 'open jepa', 7)
    j = opened(q, 'panel-jepa')
    check(started(q, 'jepa') == 1, 'Jepa Kernel runs as a program outside the kernel')
    check((j[150:740, 1460:1890].max(axis=2) < 110).sum() > 4000, 'it shows what the Reflex Engine sees and the numbers of the kernel')
    check(fault(q, 'jepa', 'jepa'), 'made to fault it ends alone and opens again')

    # ---- Personalise: an accent, a look by its name and back
    q.terminal()
    cmd(q, 'open personalise', 7)
    p0 = opened(q, 'panel-pers-1')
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

    # ---- System Monitor: the curves, the list of what runs, its search, and ending everything
    q.terminal()
    cmd(q, 'open monitor', 8)
    r0 = opened(q, 'panel-res-1')
    check(started(q, 'res') == 1, 'System Monitor runs as a program outside the kernel')
    box = r0[235:275, 1782:1890].astype(int)                      # the processor's curve, in green
    green = ((box[..., 1] > box[..., 0] + 15) & (box[..., 1] > box[..., 2] + 5)).sum()
    check(green > 200, 'the curve of the last minute is drawn for it by the desktop (%d green points)' % green)
    rows = lambda a: int((a[540:890, 1460:1890].max(axis=2) < 110).sum())      # the writing in the list of tasks
    n0 = rows(r0)
    q.typ('pers')
    ok, r1 = seen(q, 'panel-res-2', lambda a: 100 < rows(a) < n0 // 6)
    check(n0 > 2000 and ok, 'it lists what runs, and typing in its search leaves Personalise alone in the list (%d to %d)' % (n0, rows(r1)))
    for i in range(4): q.press('backspace', settle=0.3)           # Esc would put a docked panel away
    ok, r2 = seen(q, 'panel-res-3', lambda a: rows(a) > n0 * 2 // 3)
    left = lambda a: a[120:980, 60:900]
    click(q, 1740, 966, 4)                                        # Force Quit All
    click(q, 1740, 966, 1)                                        # and yes
    ok, r3 = seen(q, 'panel-res-4', lambda a: abs(left(a) - left(r2)).mean() > 25 and rows(a) < n0 * 2 // 3)
    check(ok and q.alive(), 'asked twice, it closes every other window and the desktop carries on')
    check(fault(q, 'monitor', 'res'), 'made to fault it ends alone and opens again')

    # ---- Devices: paired with a second device by the six digits, text both ways, what that device may do here, and a fault
    q.terminal()
    cmd(q, 'open devices', 8)
    opened(q, 'panel-dev-1')
    check(started(q, 'dev') == 1, 'Devices runs as a program outside the kernel')
    tone = lambda a: float((a[150:190, 1700:1880, 0] - a[150:190, 1700:1880, 2]).mean())   # blue: this device; amber: the digits; grey: one device
    named = lambda a: int((a[310:356, 1510:1640].max(axis=2) < 110).sum())                # the line of the first paired device
    said = lambda a: int((a[700:940, 1460:1890].max(axis=2) < 110).sum())                 # what was said, at the foot of the panel
    ok, a = seen(q, 'panel-dev-1', lambda a: tone(a) < -15)
    check(ok and named(a) == 0, 'it shows this device, and no other yet')
    peer = Peer(PORT, b'python'); n0 = q.count('d1')
    still(q, 'panel-dev-1')
    click(q, 1565, 470, 1)                                        # Make visible
    check(until(q, 'd1', n0 + 1, t=30), 'Make visible, clicked in the panel, opens this device to others for two minutes')
    sk, d = peer.ask()
    ok = until(q, 'd3', t=40); ok2, a = seen(q, 'panel-dev-2', lambda a: tone(a) > 25)
    check(ok and ok2 and digits(q) == d, 'another device asks: the panel shows the six digits that both have (%06d)' % d)
    still(q, 'panel-dev-2')
    click(q, 1778, 320, 1)                                        # Same on both
    try: yes = peer.their_yes(sk); peer.yes(sk)
    except (OSError, EOFError): yes = False
    ok = until(q, 'd5', t=40); sk.close()
    ok2, a = seen(q, 'panel-dev-3', lambda a: tone(a) < -15 and named(a) > 100)
    check(yes and ok and ok2, 'Same on both, clicked in the panel: the two are paired and the other one is listed')
    still(q, 'panel-dev-3')
    click(q, 1600, 332, 1)                                        # the paired device
    ok, a = seen(q, 'panel-dev-4', lambda a: abs(tone(a)) < 8)
    check(ok, 'a click on it opens it: what was said with it, and what it may do here')
    s0 = said(a)
    q.typ('good evening'); q.press('ret', settle=1)
    st = (1, struct.pack('<5Q', 12, 4096, 1000, 60, 0)); heard = []; end = time.time() + 30
    while (2, b'good evening') not in heard and time.time() < end:
        try: heard += peer.talk([st])
        except (OSError, EOFError): pass
        time.sleep(1)
    ok, a = seen(q, 'panel-dev-5', lambda a: said(a) > s0 + 150)
    check((2, b'good evening') in heard and ok, 'a line typed in the panel arrives at the other device and stands in the panel')
    s1 = said(a)
    try: peer.talk([st, (2, b'hello from python')])
    except (OSError, EOFError): pass
    ok, a = seen(q, 'panel-dev-6', lambda a: said(a) > s1 + 150)
    check(ok, 'what the other device writes shows in the panel, read through the desktop: the program has no right to the files')
    sat = lambda a: float((a[206:228, 1832:1872].max(axis=2) - a[206:228, 1832:1872].min(axis=2)).mean())
    t0 = sat(a)
    still(q, 'panel-dev-6')
    click(q, 1852, 216, 1)                                        # May ask the agents here
    ok, a = seen(q, 'panel-dev-7', lambda a: sat(a) > t0 + 20)
    check(ok, 'the switch for what that device may ask of the agents here turns on (%d to %d)' % (t0, sat(a)))
    check(fault(q, 'devices', 'dev'), 'made to fault it ends alone and opens again')
    ok, a = seen(q, 'panel-dev-8', lambda a: tone(a) < -15 and named(a) > 100)
    check(ok, 'and the paired device is still listed: the pairing is kept by the desktop, not by the program')

    # ---- Hive: the agents and their one switch, a line to VEGA, an agent's job from its page, VEGA asked for by name, and a fault
    HROWS = (slice(212, 544), slice(1462, 1890))                  # the five agents
    HSW = (slice(128, 154), slice(1844, 1890))                    # the one switch
    HTALK = (slice(250, 930), slice(1460, 1890))                  # a conversation
    HJOB = (slice(210, 240), slice(1470, 1880))                   # an agent's job: a button in the accent colour
    ink = lambda a, part: int((a[part].max(axis=2) < 110).sum())
    hue = lambda a, part: float((a[part].max(axis=2) - a[part].min(axis=2)).mean())
    home = lambda a: hue(a, HSW) > 50 and ink(a, HROWS) > 1800
    halt = lambda a: float((a[190:246, 1470:1880, 0] - a[190:246, 1470:1880, 2]).mean())      # the amber notice that all is stopped
    def listed(a, y0, y1):
        # a line of the agents' record: who, a gap, and what was done. The sentence that nothing was done yet has no gap
        return ink(a, (slice(y0, y1), slice(1567, 1890))) > 100 and ink(a, (slice(y0, y1), slice(1530, 1560))) == 0
    def mine(a):
        t = a[HTALK]; return int(((t[:, :, 2] - t[:, :, 1] > 8) & (t.min(axis=2) > 190)).sum())
    def answer(a):
        # dark pixels of what stands below the last line of mine in a conversation: the answer to it
        t = a[HTALK]; m = ((t[:, :, 2] - t[:, :, 1] > 8) & (t.min(axis=2) > 190)).sum(axis=1)
        rows = np.nonzero(m > 100)[0]
        return 0 if len(rows) == 0 else int((t[rows[-1] + 4:].max(axis=2) < 110).sum())
    q.terminal()
    cmd(q, 'open hive', 6)
    ok, a = seen(q, 'panel-hive-1', home)
    check(started(q, 'hive') == 1 and ok and not listed(a, 582, 606),
          'Hive runs as a program outside the kernel and lists the agents, read through the desktop')
    still(q, 'panel-hive-1')
    click(q, 1866, 141, 1)                                        # the one switch
    ok, a = seen(q, 'panel-hive-2', lambda a: hue(a, HSW) < 20 and halt(a) > 15 and listed(a, 655, 680))
    check(ok, 'the one switch, clicked in the panel, stops every agent, and the record kept by the desktop says who did it')
    still(q, 'panel-hive-2')
    click(q, 1866, 141, 1)
    ok, a = seen(q, 'panel-hive-3', lambda a: home(a) and halt(a) < 8)
    check(ok, 'and clicked again it lets them work again')
    q.typ('hello hive'); q.press('ret', settle=1)
    ok, a = seen(q, 'panel-hive-4', lambda a: mine(a) > 4000 and answer(a) > 400)
    check(ok, 'a line typed in the panel goes to VEGA: its conversation opens with the line and the answer (%d, %d)' % (mine(a), answer(a)))
    still(q, 'panel-hive-4')
    click(q, 1482, 170, 1)                                        # back
    ok, a = seen(q, 'panel-hive-5', home)
    still(q, 'panel-hive-5')
    click(q, 1675, 240, 1)                                        # the first agent
    ok2, a = seen(q, 'panel-hive-5', lambda a: hue(a, HJOB) > 60 and mine(a) < 1000)
    check(ok and ok2, 'back, and a click on an agent opens its page: its job, and what it may do on its own')
    still(q, 'panel-hive-5')
    click(q, 1676, 226, 1)                                        # its job
    ok, a = seen(q, 'panel-hive-6', lambda a: mine(a) > 4000 and answer(a) > 200, t=60)
    check(ok, 'its job, clicked there, is done by the agent: the words of the job and what it found stand in its conversation')
    still(q, 'panel-hive-6')
    click(q, 1482, 170, 1)
    ok, a = seen(q, 'panel-hive-7', lambda a: home(a) and listed(a, 582, 606) and listed(a, 608, 632))
    check(ok, 'and what it did is on the record, which the panel reads line by line through the desktop')
    q.terminal()
    cmd(q, 'open vega', 4)
    ok, a = seen(q, 'panel-hive-8', lambda a: mine(a) > 4000 and answer(a) > 400 and hue(a, HJOB) < 30)
    check(ok and started(q, 'hive') == 1, 'VEGA asked for by name: the desktop tells the running panel, and it shows the conversation with VEGA')
    check(fault(q, 'hive', 'hive'), 'made to fault it ends alone and opens again')
    ok, a = seen(q, 'panel-hive-9', lambda a: home(a) and listed(a, 582, 606))
    check(ok, 'and the record is as it was: the agents and what they did belong to the desktop, not to the program')
finally:
    open('build/panel-boot.log', 'w').write(q.dbg()); q.close()
sys.exit(1 if fails else 0)
