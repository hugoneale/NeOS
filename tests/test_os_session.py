#!/usr/bin/env python3
"""What comes back in the booted NeOS (shell/session.p, sesskeep.p; docs/TABS.md, "What comes back"): two windows with tabs and text that was
never saved are there again after the power was cut, and after a proper restart; with "Never" nothing is, and nothing stays on the drive.
Every detail of what a tab keeps is tests/test_session.py, in the simulator. Run: python3 tests/test_os_session.py [--built]   (QEMU)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/session-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
USB = ['-device', 'qemu-xhci', '-device', 'usb-tablet', '-smp', '2', '-cpu', 'max']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def start(): return Q(DISK, kernel='build/neos-os.bin', extra=USB, mem='1024')
def shot(q, name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def app(q, name):
    n = q.count(prog_mark(name)); q.press('meta_l', settle=2); q.typ(name); time.sleep(2); q.press('ret'); q.wait_for(prog_mark(name), n + 1, 90); time.sleep(6)
def saved(q, n, t=40):
    """the newest copy on the drive speaks of n windows, and nothing was written for six seconds"""
    end = time.time() + t; was, since = None, time.time()
    while time.time() < end:
        s = re.findall(r'zs(\d)', q.dbg())
        if len(s) != was: was, since = len(s), time.time()
        elif s and s[-1] == str(n) and time.time() - since > 6: return True
        time.sleep(0.5)
    return False
def unlock(q):
    q.wait_for('A', 1, 300); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 600); time.sleep(12)
    m = re.findall(r'z([lx])(\d)', q.dbg()); return ''.join(m[-1]) if m else ''
def off(q):
    q.terminal(); q.typ('restart'); q.press('ret'); end = time.time() + 120
    while time.time() < end and q.alive(): time.sleep(1)
    return not q.alive()
def same(a, b): return float((abs(a - b)[100:960, 60:1400].max(2) > 24).mean())

q = start()
try:
    q.wait_for('B', 1, 300); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, 300); q.key('alt', 'f4'); time.sleep(3)
    app(q, 'files'); q.key('ctrl', 't'); time.sleep(4)
    app(q, 'editor'); q.typ('first tab'); q.key('ctrl', 't'); time.sleep(4); q.typ('never saved')
    check(saved(q, 2), 'start 1: two windows are on the drive'); time.sleep(2); one = shot(q, 'session-1')
finally: q.close()                                            # the power goes: nobody was asked and nothing was said

q = start()
try:
    got = unlock(q); check(got == 'l2', 'start 2, after the power was cut: two windows are to come back (%s)' % got)
    q.sign_in(ACC, 300); q.wait_for(prog_mark('editor'), 1, 90); q.wait_for(prog_mark('files'), 1, 90); time.sleep(14); two = shot(q, 'session-2')
    check(same(one, two) < 0.01, 'the screen is as it was, the unsaved text included (%.2f%% differ)' % (100 * same(one, two)))
    q.typ(' at all'); check(saved(q, 2), 'what is typed on is kept too'); three = shot(q, 'session-3')
    check(off(q), 'it restarts when asked')
finally: q.close()

q = start()
try:
    # the Terminal the restart was typed into is the third
    got = unlock(q); check(got == 'l3', 'start 3, after a restart: the two and the Terminal (%s)' % got)
    q.sign_in(ACC, 300); q.wait_for(prog_mark('terminal'), 1, 90); time.sleep(16); shot(q, 'session-4')
    # an app without tabs, closed and opened again in the same run: its program is a new one, and has what the other one showed
    for _ in range(3): q.key('alt', 'f4'); time.sleep(4)
    check(saved(q, 0), 'the three are closed')
    app(q, 'calculator'); q.typ('12'); q.press('ret', settle=1); q.typ('987'); time.sleep(8); a = shot(q, 'session-5')
    q.key('alt', 'f4'); time.sleep(5); app(q, 'calculator'); time.sleep(3); b = shot(q, 'session-6')
    check(same(a, b) < 0.01, 'the Calculator closed and opened again shows its number (%.2f%% differ)' % (100 * same(a, b)))
    q.key('alt', 'f4'); time.sleep(5)
    # Settings, "Never": it stands where it stands in the simulator, as the only window
    app(q, 'settings'); q.typ('persistence'); time.sleep(3); q.press('ret', settle=5); shot(q, 'session-7')
    for a, v, n in (('x', 750, 1920), ('y', 352, 1080)): q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}}])
    time.sleep(2)
    for d in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': d}}]); time.sleep(1)
    try: q.wait_for('zw0', 1, 40); ok = True
    except TimeoutError: ok = False
    shot(q, 'session-8'); check(ok, '"Never": what was kept is taken off the drive'); time.sleep(4)
    check(q.count('x1') == 0 and q.alive(), 'no program died')
finally: q.close()

q = start()
try:
    got = unlock(q); check(got == 'l0', 'start 4: nothing is to come back (%s)' % got)
    q.sign_in(ACC, 300); time.sleep(20); shot(q, 'session-9'); check(q.count('u1') == 0, 'and nothing opens')
finally: q.close()
print('what comes back, in the system: all passed' if not fails else 'what comes back, in the system: %d failed' % len(fails)); sys.exit(1 if fails else 0)
