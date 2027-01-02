#!/usr/bin/env python3
"""NeoGames, the shell of the mode Games (pkg/modegames, shell/modegame.p, docs/MODES.md), checked in the simulator.
  the pages       Tab goes through them, every control is on the screen in both sizes, Esc goes back
  the arrow keys  go to the card that lies that way, and Enter plays it
  a game inside   its menu, back to NeoGames and in again with everything as it was, on the desktop, closed
  standing still  a game that is not in front does not go on
  a controller    the cross, the stick, A, B, X, the middle button
  search          letters leave the games that have them
  kept            light or dark is still there after the shell was unloaded
  scores          a round of Minesweeper that was lost is counted
Run: tests/test_neogames.py [--built] [words of a check ...]   (builds the simulator unless --built)"""
import os, subprocess, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
if '--built' not in sys.argv and subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode: sys.exit('the simulator did not build')
DATA = open('build/assets.bin', 'rb').read()
LEFT, RIGHT, UP, DOWN, ENTER, ESC, TAB, SUPER = 200, 201, 202, 203, 13, 27, 9, 255
SOL, SPI, FREE, HEA, CHE, MIN, MAH, LAN = 144, 145, 146, 147, 148, 149, 150, 160
def T(n=3): return ['T', 'R'] * n
def key(c, m=0, n=2): return [f'K {c} {m}'] + T(n)
def typ(s): return sum((key(ord(c), 0, 1) for c in s), [])
def click(x, y, n=3): return [f'M {x} {y}', 'R', f'D {x} {y}', 'R', f'U {x} {y}'] + T(n)
def mode(n): return key(32, 1) + key(49 + {0: 0, 1: 4, 2: 2, 3: 3}[n]) + T(16)      # the order of the list (mds_at in shell/mode.p)
SMALL = ['P 18 3'] + T(6)
GO = mode(1)
IS = lambda what, v: [f'E 39 {what} {v}']            # sim/sim_linux.p: 10 the mode in front, 14 the game inside, 15 its menu, 21 the page
game = lambda a: IS(14, a)
page = lambda p: IS(21, p)
def pad(b=0, x=0, y=0): return b | (x & 255) << 32 | (y & 255) << 40
def press(b=0, x=0, y=0, n=2): return [f'p {pad(b, x, y)} 1'] + T(n) + ['p 0 1'] + T(2)
A, B, X, MID, PDOWN, PRIGHT = 1, 2, 4, 0x4000, 0x800, 0x2000
def run(steps):
    """(what it printed, its pictures, what went wrong)"""
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + ['R'] + steps) + '\n').encode(), capture_output=True)
    o, i, pics = p.stdout, 0, []
    while i < len(o):
        a = o[i:i + 20].split(b'\n', 3); w, h = map(int, a[1].split()); n = sum(map(len, a[:3])) + 3
        pics.append(np.frombuffer(o, np.uint8, w * h * 3, i + n).reshape(h, w, 3).astype(np.int16)); i += n + w * h * 3
    err = p.stderr.decode()
    return err.split('\n'), pics, '' if p.returncode == 0 else err.strip()[-200:] or 'exit %d' % p.returncode
def boxes(out):
    """the controls of the shell, {number: (x, y, w, h)}"""
    r = {}
    for l in out:
        if len(l) == 25 and int(l.split()[0]) >> 12 >= 2: r[int(l.split()[0]) & 4095] = tuple(map(int, l.split()[1:]))
    return r
same = lambda a, b: int((np.abs(a - b).max(2) > 24).sum())

jobs = []
def case(name, steps, then=None): jobs.append((name, steps, then))

def onscreen(w, h, need):
    def f(out, pics):
        b = boxes(out); bad = {k: v for k, v in b.items() if v[0] < 0 or v[1] < 0 or v[0] + v[2] > w or v[1] + v[3] > h}
        return not bad and not set(need) - set(b), 'outside %s, missing %s' % (bad, set(need) - set(b))
    return f
BAR = [10, 11, 12, 13, 14]; EIGHT = list(range(20, 28))
case('the mode opens on the home page', GO + IS(10, 1) + page(0) + game(0))
case('Tab goes through the pages', GO + key(TAB) + page(1) + key(TAB) + page(2) + key(TAB) + page(3) + key(TAB) + page(0))
for w, h, pre in ((1920, 1080, []), (1280, 720, SMALL)):
    for p, name, need in ((0, 'home', EIGHT + [40]), (1, 'library', EIGHT + [50, 51, 52, 53]), (2, 'scores', EIGHT[:7]), (3, 'settings', [70, 71, 72, 73, 74, 75])):
        case('%s, %d by %d: every control is there and on the screen' % (name, w, h), pre + GO + key(TAB) * p + ['L'], onscreen(w, h, BAR + need))
    case('the page of a game, %d by %d' % (w, h), pre + GO + key(32) + page(4) + ['L'], onscreen(w, h, BAR + [60, 61]))
case('Esc goes back from the page of a game', GO + key(TAB) + key(32) + page(4) + key(ESC) + page(1))
case('a press on a card opens its page', GO + click(1222, 400) + page(4) + game(0))

case('Enter plays the game the keys are on', GO + key(ENTER) + T(12) + game(SOL) + IS(10, 1))
case('right goes right', GO + key(RIGHT) + key(ENTER) + T(12) + game(SPI))
case('right twice, and left again', GO + key(RIGHT) * 2 + key(LEFT) + key(ENTER) + T(12) + game(SPI))
case('down goes down', GO + key(DOWN) + key(RIGHT) * 7 + key(ENTER) + T(12) + game(LAN))
case('down and up again', GO + key(RIGHT) * 2 + key(DOWN) + key(UP) + key(ENTER) + T(12) + game(FREE))

IN = GO + key(ENTER) + T(12) + game(SOL)
case('the Super key opens the menu of a game, and closes it', IN + IS(15, 0) + key(SUPER) + IS(15, 1) + IS(11, 0) + key(SUPER) + IS(15, 0) + game(SOL))
case('Esc closes the menu', IN + key(SUPER) + key(ESC) + IS(15, 0) + game(SOL))
case('the first row goes on with the game', IN + key(SUPER) + key(ENTER) + IS(15, 0) + game(SOL))
case('the second goes to NeoGames', IN + key(SUPER) + key(DOWN) + key(ENTER) + T(8) + game(0) + IS(10, 1) + page(0))
case('the third plays it on the desktop', IN + key(SUPER) + key(DOWN) * 2 + key(ENTER) + T(16) + IS(10, 0) + game(0))
case('the fourth closes it', IN + key(SUPER) + key(DOWN) * 3 + key(ENTER) + T(12) + game(0) + IS(10, 1))
case('Alt+F4 closes it too', IN + key(204, 2) + T(8) + game(0) + IS(10, 1))
case('the bar leads back to NeoGames', IN + click(170, 34) + T(8) + game(0) + IS(10, 1))
case('Super+Space opens the list of modes over a game', IN + key(32, 1) + IS(11, 1) + key(49) + T(16) + IS(10, 0))
case('and the game is still in front when one comes back', IN + mode(0) + IS(10, 0) + GO + IS(10, 1) + game(SOL))

def moved(out, p): d = same(p[0], p[1]); return d > 1000, '%d points changed' % d
def still(make):
    """five seconds away or none: the table and its clock must look the same"""
    def f(out, p):
        _, q, bad = run(make(0))
        if bad or len(q) != len(p): return False, bad or 'no picture'
        d = same(p[-1], q[-1]); return d < 40, '%d points differ from a stay without the wait' % d
    return make(150), f
BACK = key(SUPER) + key(DOWN) + key(ENTER) + T(8) + game(0)
# a press on the stock deals a card, and Solitaire's clock begins
DEAL = click(410, 220) + T(20)
REST = ['M 960 1070', 'R', 'S']
case('a move changes the table', IN + REST + DEAL + REST, moved)
case('in front the clock of a game goes on', IN + DEAL + REST + T(150) + REST, lambda out, p: (0 < same(p[0], p[1]) < 1000, '%d points changed' % same(p[0], p[1])))
case('a game left behind stands still, and is there again with its clock where it was',
     *still(lambda n: IN + DEAL + BACK + T(n) + key(ENTER) + T(8) + game(SOL) + REST))
case('and while its menu is open', *still(lambda n: IN + DEAL + key(SUPER) + T(n) + key(SUPER) + T(6) + IS(15, 0) + REST))
case('two games open at once, each as it was left',
     *still(lambda n: IN + DEAL + BACK + typ('spider') + key(ENTER) * 2 + T(12) + game(SPI) + T(n) + BACK + typ('solitaire') + key(ENTER) * 2 + T(12) + game(SOL) + REST))

case('the cross and A of a controller', GO + press(PRIGHT) + press(A) + T(12) + game(SPI))
case('the left stick', GO + press(x=120) + press(A) + T(12) + game(SPI))
case('a stick that is hardly pushed does nothing', GO + press(x=40) + press(A) + T(12) + game(SOL))
case('a direction that is held goes on', GO + [f'p {pad(PDOWN)} 1'] + T(4) + [f'p {pad(PRIGHT)} 1', 'T', 'R'] * 70 + ['p 0 1'] + T(2) + press(A) + T(12) + game(LAN))
case('X opens the page of a game and B goes back', GO + press(X) + page(4) + press(B) + page(0))
case('the middle button opens the list of modes', GO + press(MID) + IS(11, 1) + press(MID) + IS(11, 0))
case('and in a game its menu', IN + press(MID) + IS(15, 1) + press(PDOWN) + press(A) + T(8) + game(0))
case('a controller does nothing to the desktop', press(PRIGHT) + press(A) + IS(10, 0) + IS(12, 0))

def found(*g): return lambda out, p: (set(boxes(out)) & set(EIGHT) == set(g), 'there are %s' % sorted(set(boxes(out)) & set(EIGHT)))
case('letters search', GO + typ('ch') + page(1) + ['L'], found(24))
case('two games have these letters', GO + typ('s') + typ('o') + ['L'], found(20))
case('a search without an answer, and Esc leaves it', GO + typ('zz') + ['L'], found())
case('and Esc brings the games back', GO + typ('zz') + key(ESC) + ['L'], found(*EIGHT))
case('only the card games', GO + key(TAB) + ['L'] + click(228, 210) + ['L'], lambda out, p: (len(out) > 20, ''))

def light(out, p): a, b = (float(np.median(x[200:1000, 1880:])) for x in p); return a < 60 and b > 200, 'before %d, after %d' % (a, b)
case('light as the desktop is kept after the shell was unloaded',
     ['M 1500 500'] + GO + ['S'] + key(TAB) * 3 + key(RIGHT) + key(ENTER) + T(4) + mode(2) + IS(12, 2) + mode(3) + IS(1, 0) + GO + page(0) + ['S'], light)

# fields are opened along a row until a mine ends the round; then Scores counts one game played
MINES = GO + typ('mine') + key(ENTER) * 2 + T(12) + game(MIN)
row = [s for i in range(12) for s in click(560 + i * 76, 420, 1) + click(560 + i * 76, 760, 1)]
def score(out, p): d = same(p[0][:, 600:1800], p[1][:, 600:1800]); return d > 60, '%d points changed' % d
case('a round that was lost is counted in Scores', GO + key(TAB) * 2 + ['M 5 1075', 'R', 'S'] + key(TAB) * 2 + MINES[len(GO):] + row + T(20) + BACK
     + key(ESC) + key(TAB) * 0 + click(443, 34) + page(2) + ['M 5 1075'] + T(3) + ['S'], score)

only = [a for a in sys.argv[1:] if a != '--built']
jobs = [j for j in jobs if not only or any(o in j[0] for o in only)]
def do(j):
    out, pics, bad = run(j[1])
    if bad: return j[0], False, bad
    if not j[2]: return j[0], True, ''
    ok, why = j[2](out, pics); return j[0], ok, why
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as ex:
    for name, ok, why in ex.map(do, jobs):
        fails += not ok; print('PASS' if ok else 'FAIL', name + ('' if ok else ': ' + why), flush=True)
print('NeoGames: ' + ('all passed' if not fails else '%d of %d failed' % (fails, len(jobs))))
sys.exit(1 if fails else 0)
