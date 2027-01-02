#!/usr/bin/env python3
"""The menu of the right button (shell/ctx.p), in the simulator: every place answers with a menu, an entry does what it says, a dimmed
one does nothing and leaves the menu open, and the keys work it. Run: tests/test_menus.py (builds the simulator)"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import Sc
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
DATA = open('build/assets.bin', 'rb').read()
HEAD = shot.login() + ['P 17 3', 'R']                   # signed in, still wallpaper
MI, OFF, MENU = 560, 1024, 6                            # UX_MI (shell/switch.p), UX_OFF (shell/ux.p), OV_MENU (shell/snap.p)
fails = []

def sim(lines):
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(HEAD + lines) + '\n').encode(), capture_output=True, timeout=120)
    return p.returncode, p.stderr.decode(errors='replace').split('\n')
def app(name): return Sc().app(name).t(10).c
def typed(name, text): return Sc().app(name).t(10).typ(text, 1).c
def right(x, y): return ['R', f'M {x} {y}', 'T', 'R', f'X {x} {y}', 'T', 'R', 'T', 'R']
def left(x, y=34): return ['R', f'M {x} {y}', 'T', 'R', f'D {x} {y}', 'T', 'R', f'U {x} {y}', 'T', 'R', 'T', 'R']
def key(c, m=0): return ['R', f'K {c} {m}', 'T', 'R', 'T', 'R']
def E(what, ident, value): return [f'E {what} {ident} {value}']
def cell(win, k, v): return E(11, win * 128 + k, v)
def shows(v): return E(21, 0, MENU if v else 0)

def entries(state):
    """the menu as it stands after state: for each entry its middle and whether it can be used, from the top"""
    rc, out = sim(state + ['R', 'L'])
    rows = [tuple(map(int, l.split())) for l in out if len(l) == 25 and l.replace(' ', '').isdigit()]
    tops = [i for i, r in enumerate(rows) if 252 <= r[3] < 420 and r[0] & 4095 == 999]                  # the menu's own ground; its entries come after it
    if rc or not tops: return []
    return sorted((y + h // 2, x + w // 2, k & 4095 < OFF or k & 4095 >= 2048) for k, x, y, w, h in rows[tops[-1] + 1:] if w == rows[tops[-1]][3] - 12 and h == 32)

def case(name, state, count, pick=None, after=()):
    """state ends with a menu open that has count entries; pick (from 0) is pressed, then after must hold"""
    why = ''
    es = entries(state)
    if len(es) != count: why = f'{len(es)} entries, not {count}'
    elif pick is not None or after:
        steps = shows(1)
        if pick is not None:
            y, x, live = es[pick]
            steps += [f'M {x} {y}', 'T', 'R', f'D {x} {y}', 'T', 'R', f'U {x} {y}'] + ['T', 'R'] * 12 + shows(0 if live else 1)
        rc, out = sim(state + steps + list(after))
        if rc: why = 'exit %d: %s' % (rc, ' '.join(repr((HEAD + state + steps + list(after))[int(l[1:]) - 1]) for l in out if l[:1] == 'F' and l[1:].strip().isdigit()))
    return name, why

F, ROW, BLANK = app('files'), (500, 352), (700, 600)         # Files is window 2; its third row, and the empty part of its list
COPIED = F + right(*ROW) + key(27) + key(99, 4)
DESK = right(1500, 700)
CASES = [
    # the desktop, the bars and what is in them
    ('desktop: Files', DESK, 11, 0, E(6, 2, 1)),
    ('desktop: a new desktop', DESK, 11, 4, E(22, 1, 5)),
    ('desktop: Settings', DESK, 11, 7, E(6, 2, 1)),
    ('a bar where it is empty: show the desktop', F + right(620, 34), 7, 1, E(7, 2, 1)),
    ('dock: open an app that is closed', right(985, 1040), 3, 0, E(6, 2, 1)),
    ('dock: minimise an open app', F + right(985, 1040), 5, 1, E(6, 2, 1) + E(7, 2, 1)),
    ('dock: close an open app', F + right(985, 1040), 5, 2, E(6, 2, 0)),
    ('volume: Mute is dimmed without a sound device', right(1559, 34), 5, 0, E(13, 27, 0)),
    ('volume: the mixer', right(1559, 34), 5, 1, E(6, 2, 1)),
    ('power: lock', right(1688, 34), 6, 0, E(9, 0, 1)),
    ('clock: the calendar', right(1800, 34), 4, 0, E(6, 2, 1)),
    ('NeOS button: a new Terminal', right(60, 34), 10, 2, E(6, 2, 1)),
    # windows
    ('title bar: maximise', app('note') + right(300, 126), 10, 4, E(1, 2, 1)),
    ('title bar: Restore is dimmed', app('note') + right(300, 126), 10, 0, E(1, 2, 0)),
    ('title bar: close', app('note') + right(300, 126), 10, 7, E(6, 2, 0)),
    # Files
    ('Files, a row: the one pointed at is chosen', F + right(*ROW), 10, None, cell(2, 1, 2)),
    ('Files, a row: Rename asks for the name', F + right(*ROW), 10, 5, cell(2, 4, 3)),
    ('Files, a row: Delete takes all that are selected', F + key(97, 4) + right(*ROW), 10, 6, E(6, 2, 1)),
    ('Files, empty space: New folder asks for the name', F + right(*BLANK), 9, 0, cell(2, 4, 1)),
    ('Files, empty space: Paste is dimmed with nothing copied', F + right(*BLANK), 9, 2, ()),
    ('Files, empty space: Paste after Copy', COPIED + right(*BLANK), 9, 2, ()),
    ('Files, empty space: Sort by size', F + right(*BLANK), 9, 5, cell(2, 13, 2)),
    ('Files, empty space: Organise this folder', F + right(*BLANK), 9, 6, cell(2, 4, 6)),
    ('Files, several files: Organise', F + key(97, 4) + right(*ROW), 10, 8, cell(2, 4, 6)),
    # text
    ('Editor: Select all', typed('edit', 'hello') + right(400, 400), 8, 4, cell(2, 13, 1) + cell(2, 1, 5)),
    ('Editor: Undo', typed('edit', 'hello') + right(400, 400), 8, 0, cell(2, 2, 0)),
    ('Editor: Copy what is selected, then Paste', typed('edit', 'hello') + key(97, 4) + key(99, 4) + key(201) + right(400, 400), 8, 3, cell(2, 2, 10)),
    ('Notes', typed('note', 'hello') + right(700, 400), 7, None, ()),
    ('Calculator: Paste types the number', typed('edit', '42') + key(97, 4) + key(99, 4) + app('calc') + right(300, 300), 4, 0, cell(3, 1, 420000)),
    ('Calculator: Clear', typed('calc', '12') + right(300, 300), 4, 2, cell(2, 1, 0)),
    ('Terminal', app('term') + right(500, 400), 9, None, ()),
    ('Calendar', app('calen') + right(500, 500), 5, None, ()),
    ('Settings: no Paste where no line takes the keys', app('settings') + right(1000, 600), 10, None, ()),     # the window's own, with where its tabs stand
    ('an app without a menu of its own: its window\'s', app('mixer') + right(400, 400), 9, 7, E(6, 2, 0)),
    # the top bar: File, Edit and View hold what the app in front can do, then what every app has
    ('File, with Files in front: New folder', F + left(205), 12, 0, cell(2, 4, 1)),
    ('File, with Files in front: Close window', F + left(205), 12, 11, E(6, 2, 0)),
    ('Edit, with Files in front: Paste is dimmed', F + left(253), 5, 3, ()),
    ('View, with Files in front: Sort by size', F + left(310), 9, 3, cell(2, 13, 2)),
    ('View, with Files in front: Dark look', F + left(310), 9, 4, E(13, 0, 1)),
    ('View, with Files in front: tiles', F + left(310), 9, 0, cell(2, 27, 1)),
    ('New in Files answers a press with a menu', F + left(1267, 178), 3, 0, cell(2, 4, 1)),
    ('Edit, with the Editor in front: Select all', typed('edit', 'hello') + left(241), 6, 4, cell(2, 13, 1) + cell(2, 1, 5)),
    ('Edit, with an app that has nothing to edit', left(330), 3, 0, E(21, 25, 3)),
    ('the pointer over the next title opens that menu', F + left(205), 12, None, E(21, 25, 2) + ['M 253 34', 'T', 'R', 'T', 'R'] + shows(1) + E(21, 25, 3)),
    ('Right goes to the next title, Left back', F + left(205), 12, None, key(201) + E(21, 25, 3) + key(200) + key(200) + E(21, 25, 1)),
    ('a press on the title closes its menu', F + left(205), 12, None, left(205) + shows(0)),
    ('Window: tick for Always on top', F + left(382), 9, 3, ()),
    # keys
    ('Escape closes it', DESK, 11, None, key(27) + shows(0)),
    ('a press beside it closes it', DESK, 11, None, ['M 900 300', 'D 900 300', 'T', 'R', 'U 900 300', 'T', 'R'] + shows(0)),
    ('Down and Enter choose', DESK, 11, None, key(203) + E(21, 2, 0) + key(13) + shows(0) + E(6, 2, 1)),
    ('Up starts at the end', DESK, 11, None, key(202) + E(21, 2, 10)),
    ('the menu key', F + key(216), 10, None, key(203) + key(27) + shows(0) + E(6, 2, 1)),
    ('the menu key with no window', right(700, 336) + key(202) + key(202) + key(202) + key(13) + key(216), 11, None, ()),
]
if __name__ == '__main__':
    with ThreadPoolExecutor(4) as ex:
        for name, why in ex.map(lambda c: case(*c), CASES):
            print(('FAIL ' if why else 'PASS ') + name + ('  ' + why if why else ''), flush=True)
            fails += [name] if why else []
    print('%d of %d passed' % (len(CASES) - len(fails), len(CASES)))
    sys.exit(bool(fails))
