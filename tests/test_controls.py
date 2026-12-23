#!/usr/bin/env python3
"""The control walk (docs/ROADMAP.md, Milestone 1): every control the shell and the apps register is pressed, and a control
that changes nothing fails. Two runs differ only in the press: one points at the control, the other also clicks it, and
the frames must differ by more than the blur's rounding (2 levels). SECOND gives a control another state to prove itself in. It also measures every live control and fails one smaller than the floor.
Run: python3 tests/test_controls.py [name ...]  (build the simulator first)"""
import os, subprocess, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import Sc

ASSETS = open('build/assets.bin', 'rb').read()
HEAD = open('tests/script_wm.txt').read().splitlines()[:13]      # setup, login, desktop
HEAD.insert(7, 'K 49 0')                                         # still wallpaper, so only the press can change a frame

def sim(cmds):
    return subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(HEAD + cmds) + '\n').encode(), capture_output=True)

def hits(state):
    out = sim(state + ['R', 'L']).stderr.decode().split('\n')
    return [tuple(map(int, l.split())) for l in out if len(l) == 24]

def press(state, x, y, click):
    mid = ['R', f'M {x} {y}', 'T', 'R']
    mid += [f'D {x} {y}', 'T', f'U {x} {y}'] if click else ['T']
    p = sim(state + mid + ['T'] * 12 + ['R', 'T'] * 3 + ['S'])
    return p.returncode, p.stdout

def app(name): return Sc().app(name).t(10).c
def then(cmds, x, y): return cmds + ['R', f'M {x} {y}', 'T', f'D {x} {y}', 'T', f'U {x} {y}'] + ['T'] * 14 + ['R', 'T'] * 3

STATES = {
    'desktop': [],
    'app drawer': then([], 960, 1049),
    'system controls': then([], 1591, 1049),
    'system resources': then([], 1716, 1049),
    'hive': then([], 1540, 28),
    'menu 1': then([], 232, 28), 'menu 2': then([], 282, 28), 'menu 3': then([], 337, 28),
    'menu 4': then([], 408, 28), 'menu 5': then([], 477, 28),
    'files': app('files'), 'editor': app('edit'), 'calculator': app('calc'), 'task manager': app('task'),
    'terminal': app('term'), 'images': app('images'), 'vega': app('vega'),
}
for i in range(9):
    STATES[f'settings {i + 1}'] = then(app('sett'), 276, 174 + i * 46) if i else app('sett')

# leaving the machine shows nothing in the simulator: the host acts on it (tests/test_os.py restarts for real)
HOST_ACTS = set()
MIN_W, MIN_H = 32, 32     # the floor in docs/ROADMAP.md

# states where a control that rightly changes nothing at first (the page that is open, clear on an empty calculator) has work to do
CTL = STATES['system controls']
SECOND = {
    'system controls': [then(CTL, 1537, 870)],                                      # another theme chosen
    'files': [then(app('files'), 256, 231)],                                        # another folder open
    'editor': [Sc().app('edit').t(10).typ('some words').key(13).typ('and more').t(4).c],
    'calculator': [then(app('calc'), 223, 401), Sc().app('calc').t(10).typ('7+2').t(4).c],
    'task manager': [then(app('task'), 390, 170), then(app('task'), 300, 256)],     # another tab, a task chosen
}
for i in range(1, 10): SECOND[f'settings {i}'] = [STATES['settings 9' if i < 9 else 'settings 1']]
SECOND['settings 1'].append(then(app('sett'), 639, 440))                            # another screen size
P = STATES['settings 2']
SECOND['settings 2'] += [then(P, 492, 276), then(P, 972, 344)]                       # another theme, light mode
# nothing to change by design: the text of the terminal, and the only wipe rule that can be chosen until the others are built
NO_CHANGE = {('terminal', 1), ('settings 4', 50)}

def changed(state, x, y):
    """None if it crashed, else whether the press changed the frame"""
    a, b = press(state, x, y, False), press(state, x, y, True)
    if a[0] != 0 or b[0] != 0: return None
    if len(a[1]) != len(b[1]): return True               # another screen size
    a, b = (np.frombuffer(f[1], np.uint8).astype(np.int16) for f in (a, b))
    return int(np.abs(a - b).max()) > 2

def top(rows, px, py):
    return [k for k, x, y, w, h in rows if x <= px < x + w and y <= py < y + h][-1]

def walk(name):
    state, bad, small, n = STATES[name], [], [], 0
    rows = hits(state)
    for k, x, y, w, h in rows:
        if name != 'desktop' and (k, x, y, w, h) in BASE:
            continue                                  # the bars are pressed once, from the bare desktop
        ident = k & 4095
        if ident == 999 or ident >= 1024:
            continue                                  # panel backgrounds, and dimmed controls that say why
        n += 1
        text_row = name == 'editor' and ident >= 200     # a line of the text field, not a button
        if (w < MIN_W or h < MIN_H) and not text_row:
            small.append((k >> 12, ident, w, h))
        cx, cy = x + w // 2, y + h // 2
        if (name, ident) in NO_CHANGE or top(rows, cx, cy) & 4095 >= 1024:
            continue                                  # a dimmed cover lies over it
        ok = changed(state, cx, cy)
        for other in SECOND.get(name, []) if ok is False else []:
            there = [r for r in hits(other) if r[0] == k]
            if there and not ok:
                _, x2, y2, w2, h2 = there[-1]
                ok = changed(other, x2 + w2 // 2, y2 + h2 // 2)
        if ok is None: bad.append((k >> 12, ident, x, y, w, h, 'crash'))
        elif not ok: bad.append((k >> 12, ident, x, y, w, h, 'nothing changed'))
    return name, n, bad, small

BASE = set(hits([]))
names = sys.argv[1:] or list(STATES)
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for name, n, bad, small in pool.map(walk, names):
        ok = not bad and not small
        fails += not ok
        print('%s %s: %d controls' % ('PASS' if ok else 'FAIL', name, n))
        for b in bad: print('     dead: window %d id %d at %d,%d %dx%d (%s)' % b)
        for s in small: print('     small: window %d id %d is %dx%d' % s)
print('controls: all passed' if not fails else f'controls: {fails} states failed')
sys.exit(1 if fails else 0)
