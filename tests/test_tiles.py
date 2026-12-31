#!/usr/bin/env python3
"""Live tiles and the sign-in screen, in the simulator (shell/tiles.p, shell/welcome.p): tiles are added, moved, given a size and
removed with the mouse and the keys, no two ever share a cell, what was changed is kept as text and read again, a tile acts where it
stands; and the sign-in screen opens on a key or a click, takes that key as the first of the password, and goes back to rest.
Run: tests/test_tiles.py (builds the simulator)"""
import os, re, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import NEW
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
fails = 0
W = ['T', 'R'] * 12
def key(c, m=0): return [f'K {c} {m}', 'T', 'R', 'T', 'R']
def click(x, y): return [f'M {x} {y}', 'T', 'R', f'D {x} {y}', 'T', 'R', f'U {x} {y}'] + W
def drag(x0, y0, x1, y1):
    return [f'M {x0} {y0}', 'T', 'R', f'D {x0} {y0}', 'T', 'R'] + [q for i in range(1, 9) for q in (f'M {x0 + (x1 - x0) * i // 8} {y0 + (y1 - y0) * i // 8}', 'T', 'R')] + [f'U {x1} {y1}'] + W
def sim(steps): return subprocess.run(['build/neos-sim'], input=data + ('\n'.join(shot.login() + steps) + '\n').encode(), capture_output=True)
def say(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + why), flush=True)
    fails += not ok
def case(name, steps):
    p = sim(steps)
    say(name, p.returncode == 0, p.stderr.decode(errors='replace').strip().replace('\n', ' ')[-200:])
def hits(steps):
    """the controls on the screen: number -> x y w h"""
    out = sim(steps + ['R', 'L']).stderr.decode(errors='replace').split('\n')
    r = {}
    for l in out:
        if len(l) == 25 and l.replace(' ', '').isdigit():
            k, *box = map(int, l.split()); r[k] = box
    return r
def mid(b): return b[0] + b[2] // 2, b[1] + b[3] // 2
def at(steps, k):
    h = hits(steps)
    if k not in h: raise SystemExit(f'FAIL control {k} is not on the screen')
    return h[k]
def tile(i, **v): return [f'E 37 {i * 8 + dict(where=0, what=1, size=2, col=3, row=4)[k]} {n}' for k, n in v.items()]
TL, SIZE, GRIP, DONE, DEL = 2300, 2770, 2774, 2775, 2720
S, M, WIDE, L = range(4)

# ---- the desktop's tiles: 7 of the 17 there are at first, numbers 10 to 16; columns count from the right
CLOSED = click(1257, 355)                                  # Getting Started away
def menu(x, y, back):                                      # the desktop's own menu: back entries up from its end
    return [f'X {x} {y}'] + W + key(202) * back + key(13) + W
def edit():
    """the way into changing the desktop's tiles: the entry whose press opens the tray"""
    for back in range(1, 9):
        s = CLOSED + menu(300, 760, back)
        if sim(s + ['E 37 999 17']).returncode == 0 and DONE in hits(s): return s
    raise SystemExit('FAIL the desktop has no "Change the tiles"')
case('there are 17 tiles at first', CLOSED + ['E 37 999 17'] + tile(16, where=2, what=6, size=M, col=0, row=4))
EDIT = edit()
x, y = mid(at(EDIT, TL + 16 * 8))
PICK = EDIT + click(x, y)
case('a tile is moved with the mouse', EDIT + drag(x, y, x, y + 2 * 88) + tile(16, col=0, row=6))
case('and with the arrow keys', PICK + key(203) + key(203) + tile(16, row=6))
b = at(PICK, SIZE + WIDE)
case('a tile gets the size that is pressed', PICK + click(*mid(b)) + tile(16, size=WIDE))
case('and the one of the keys 1 to 4', PICK + key(49) + tile(16, size=S) + key(52) + tile(16, size=L))
case('Delete takes it away', PICK + key(127) + ['E 37 999 16'])
case('Esc ends it', PICK + key(27) + key(127) + ['E 37 999 17'])

# no two tiles share a cell, whatever is dropped on whatever
SPAN = {S: (1, 1), M: (2, 2), WIDE: (4, 2), L: (4, 4)}
def layout(steps, folder=range(2, 200)):
    """the tiles as they were kept: Interface/tiles.txt, found by what is in it"""
    p = sim(steps + ['T', 'R'] * 40 + [f'X {i}' for i in folder])
    m = re.search(rb'((?:(?:start|desk) \d+ \d+ \d+ \d+\n)+)', p.stderr)
    return m and m[1].decode(errors='replace')
def clash(text):
    used = {}
    for l in text.split('\n')[:-1]:
        where, what, size, col, row = l.split()
        w, h = SPAN[int(size)]
        for c in range(int(col), int(col) + w):
            for r in range(int(row), int(row) + h):
                if (where, c, r) in used: return f'tile {what} lies on {used[where, c, r]}'
                used[where, c, r] = what
    return ''
messy = EDIT + drag(x, y, x - 180, y - 180) + drag(x, y - 176, x - 350, y - 350) + drag(x - 180, y, x, y - 352)
text = layout(messy)
say('what was changed is kept as text', bool(text), 'Interface/tiles.txt was not found')
if text:
    say('no two tiles lie on each other after three rough moves', not clash(text), clash(text) + ' in ' + text.replace('\n', ', '))

# ---- a tile acts where it stands
case('a press on the clock opens Clock', CLOSED + click(x, y) + W + ['E 6 1 1'])
case('under a window it takes no press', CLOSED + key(255) + [c for ch in 'files' for c in key(ord(ch))] + key(13) + W * 2 + key(202, 1) + W + ['E 1 1 1'] + click(x, y) + ['E 6 2 0'])

# ---- the sign-in screen
LOCK = CLOSED + click(1688, 34) + click(1560, 96) + ['T', 'R'] * 45 + ['E 9 0 1', 'E 36 0 0']
def typed(t): return [c for ch in t for c in key(ord(ch))]
case('at rest after the lock, and a click opens it', LOCK + click(300, 900) + ['E 36 0 1'])
case('the key that opens it is the first of the password', LOCK + typed('Neo') + ['E 36 0 1'] + key(13) + ['T'] * 45 + ['E 9 0 2'])
case('Enter and the space bar only open it', LOCK + key(32) + ['E 36 0 1'] + typed('Neo') + key(13) + ['T'] * 45 + ['E 9 0 2'])
case('Esc goes back and forgets what was typed', LOCK + typed('Ne') + key(27) + ['E 36 0 0'] + typed('Neo') + key(13) + ['T'] * 45 + ['E 9 0 2'])
case('a wrong password stays out', LOCK + typed('Nex') + key(13) + ['T'] * 45 + ['E 9 0 1', 'E 36 0 1'])
case('after half a minute with nothing typed it rests again', LOCK + click(300, 900) + ['T'] * 960 + ['E 36 0 0'])
case('and what was typed is gone after a minute', LOCK + typed('Ne') + ['T'] * 960 + ['E 36 0 1'] + ['T'] * 960 + ['E 36 0 0'])
OPEN = LOCK + typed('Neo') + W
SHOW, PWR, OK, OFF = 78, 77, 70, 76
eye = mid(at(OPEN, SHOW))
case('the eye shows the password, and signing in puts that away', OPEN + click(*eye) + ['E 36 3 1'] + key(13) + ['T'] * 45 + ['E 9 0 2', 'E 36 3 0', 'E 36 0 0'])
case('the arrow signs in', OPEN + click(*mid(at(OPEN, OK))) + ['T'] * 45 + ['E 9 0 2'])
case('nothing on the resting screen can be pressed that is not on it', LOCK + click(*eye) + ['E 36 3 0', 'E 36 0 1'])
pw = mid(at(LOCK, PWR))
POWER = LOCK + click(*pw)
case('the power button only opens its menu', POWER + ['E 36 2 1', 'E 30 0 0'] + click(300, 900) + ['E 36 2 0', 'E 36 0 0', 'E 30 0 0'])
case('Power off is there', POWER + click(*mid(at(POWER, OFF))) + ['E 31 0 4'])
print('tiles: all passed' if not fails else f'tiles: {fails} failed')
sys.exit(1 if fails else 0)
