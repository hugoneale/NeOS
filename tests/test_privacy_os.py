#!/usr/bin/env python3
"""Privacy mode in the booted system (apps/priv.p), where each app is a program of its own that sends a list of what to draw, and the
desktop covers it (ua_draw in apps/prog.p): two different lines typed into an app give the same window, and the setting is still on after
a restart. What is covered on the desktop itself is checked in the simulator by tests/test_privacy.py.
Run: tests/test_privacy_os.py [--built]   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, PW, ACC = 'build/privacy-test.img', 'NeOS-Quantum-2026', 'hugopass123'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot(f'build/{name}.ppm'); im = Image.open(f'build/{name}.ppm').convert('RGB'); im.save(f'build/{name}.png'); os.remove(f'build/{name}.ppm')
    return np.asarray(im, dtype=np.int16)
def boot(mark='B'):
    q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max']); q.wait_for(mark, 1, 120); time.sleep(1); return q
def red(a):
    """the button of privacy mode in the top bar is filled: more strong colour there than an icon has"""
    p = a[14:52, 116:240]; return ((p.max(2) - p.min(2)) > 90).mean() > 0.4
# where the words are: the line of Reminders, that of the Calendar, all of Notes. The glass around them shows what moves behind it
WIN = {'reminders': (slice(164, 192), slice(396, 920)), 'calendar': (slice(608, 634), slice(834, 1122)), 'notes': (slice(200, 740), slice(240, 1060))}
q = boot()
try:
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    for app in ('reminders', 'calendar', 'notes'):
        q.press('meta_l', settle=2); q.typ(app); q.press('ret', settle=8)
        pics = {}
        for on in (0, 1):
            for v, text in enumerate(('dentist', 'the offer is 410 thousand')):
                q.press('ctrl', 'a', settle=.5); q.press('backspace', settle=.5) if app != 'calendar' else [q.press('backspace') for _ in range(30)]
                q.typ(text); time.sleep(2); pics[on, v] = shot(q, f'privacy-{app}-{on}{v}')[WIN[app]]
            if on == 0: q.press('meta_l', 'shift', 'p', settle=2)
        check(abs(pics[0, 0] - pics[0, 1]).sum() > 3000, f'{app}: what is typed shows with privacy mode off')
        check(abs(pics[1, 0] - pics[1, 1]).sum() == 0, f'{app}: with it on the window is the same whatever is typed')
        check(red(shot(q, 'privacy-bar')), 'the button says so')
        q.press('meta_l', 'shift', 'p', settle=2); q.press('ctrl', 'w', settle=2)
    q.press('meta_l', 'shift', 'p', settle=2)
    time.sleep(8)                                # the settings are written to the drive a little later
    q.close(); q = boot('A')
    q.typ(PW); q.press('ret'); time.sleep(12); q.sign_in(ACC)
    check(red(shot(q, 'privacy-again')), 'after a restart it is still on')
finally: q.close()
print('privacy, booted: %s' % ('%d failed' % len(fails) if fails else 'all passed'))
sys.exit(bool(fails))
