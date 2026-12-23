#!/usr/bin/env python3
"""The control walk (docs/ROADMAP.md, Milestone 1): every control the shell and the apps register is pressed, and a control
that changes nothing fails. Two runs differ only in the press: one points at the control, the other also clicks it, and
the frames must differ. It also measures every live control and fails one smaller than the floor.
Run: python3 tests/test_controls.py [name ...]  (build the simulator first)"""
import os, subprocess, sys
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
    # one picture while the button is down and one after: pressing Clear on an empty calculator changes nothing but must still show the press
    mid += [f'D {x} {y}', 'T', 'R', 'S', f'U {x} {y}'] if click else ['T', 'R', 'S']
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
for i, y in enumerate(range(172, 172 + 9 * 46, 46)):
    STATES[f'settings {i + 1}'] = then(app('sett'), 242 + 34, y + 34) if i else app('sett')

# leaving the machine shows nothing in the simulator: the host acts on it (tests/test_os.py restarts for real)
HOST_ACTS = set()
MIN_W, MIN_H = 32, 32     # the floor in docs/ROADMAP.md

def walk(name):
    state, bad, small, n = STATES[name], [], [], 0
    seen = hits(state)
    off = [b for k, *b in seen if k & 4095 >= 1024]
    for k, x, y, w, h in seen:
        if name != 'desktop' and (k, x, y, w, h) in BASE:
            continue                                  # the bars are pressed once, from the bare desktop
        ident = k & 4095
        if ident == 999 or ident >= 1024 or any(a <= x + w // 2 < a + c and b <= y + h // 2 < b + d for a, b, c, d in off):
            continue                                  # panel backgrounds, and dimmed controls that say why
        n += 1
        text_row = name == 'editor' and ident >= 200     # a line of the text field, not a button
        if name == 'terminal' and ident == 1:
            continue                                  # the terminal's own page
        if (w < MIN_W or h < MIN_H) and not text_row:
            small.append((k >> 12, ident, w, h))
        cx, cy = x + w // 2, y + h // 2
        a, b = press(state, cx, cy, False), press(state, cx, cy, True)
        if a[0] != 0 or b[0] != 0:
            bad.append((k >> 12, ident, x, y, w, h, 'crash'))
        elif a[1] == b[1]:
            bad.append((k >> 12, ident, x, y, w, h, 'nothing changed'))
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
