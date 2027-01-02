#!/usr/bin/env python3
"""The Tablet (shell/tablet.p, docs/MODES.md), checked in the simulator: the same windows as the desktop laid out for a finger. One app
fills the screen or two stand side by side with a handle between them, a home page with every app, a dock with names, a keyboard on
the screen, and back on the desktop every window is where it was. Run: tests/test_tablet.py (builds the simulator)."""
import os, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
if '--built' not in sys.argv and subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
SUPER, CTRL = 1, 4
LEFT, RIGHT, UP, DOWN, ENTER, ESC, SUPERKEY = 200, 201, 202, 203, 13, 27, 255
def T(n=3): return ['T'] * n + ['R']
def click(x, y): return [f'M {x} {y}', f'D {x} {y}', 'R', f'U {x} {y}'] + T()
def key(c, m=0): return [f'K {c} {m}'] + T()
def drag(x0, y0, x1, y1):
    return [f'M {x0} {y0}', f'D {x0} {y0}', 'T'] + [f'M {x0 + (x1 - x0) * i // 8} {y0 + (y1 - y0) * i // 8}' for i in range(1, 9)] + ['T', 'R', f'U {x1} {y1}'] + T(6)
def E(what, ident, value): return [f'E {what} {ident} {value}']
def rect(w, x, y, wd, h): return E(2, w, x) + E(3, w, y) + E(4, w, wd) + E(5, w, h)
def mode(w, v): return E(1, w, v)
def away(w, v): return E(7, w, v)
def focus(w): return E(8, 0, w)
def go(r): return click(50, 34) + click(51, 66 + 6 + r * 58 + 29) + T(6)
# what shell/tablet.p says of itself
def on(v): return E(39, 24, v)
def left(a): return E(39, 25, a)
def right(a): return E(39, 26, a)
def home(v): return E(39, 27, v)
def choosing(v): return E(39, 28, v)
def keyboard(v): return E(39, 29, v)
def page(v): return E(39, 31, v)
WELCOME, FILES, BROWSER, TERMINAL, EDITOR, CALC = 0, 1, 2, 3, 5, 7
W, H = 1920, 1080
BARX, TOP, GAP, BAND, TITLE = 19, 66, 20, 116, 44
TALL = H - TOP - BAND
ALL = W - 2 * BARX
def lw(r): return (ALL - GAP) * r // 256
def one(w, tabs=1): return rect(w, BARX, TOP, ALL, TALL) if tabs else rect(w, BARX, TOP - TITLE, ALL, TALL + TITLE)
def first(w, r=168): return rect(w, BARX, TOP, lw(r), TALL)
def second(w, r=168): return rect(w, BARX + lw(r) + GAP, TOP, ALL - GAP - lw(r), TALL)
# the dock: Home, the five that are always there, the keyboard
def dock(i): return click(667 + 92 * i + (17 if i else 0) + (17 if i > 5 else 0), 1022)
HOME, DFILES, DBROWSER, DTERM, DEDIT, DKEYS = 0, 1, 2, 3, 4, 6
HALF = click(W - BARX - 69, 88)          # the middle button of an app with tabs that fills the screen
def grid(i): return click(276 + 152 * (i % 10), 310 + 132 * (i // 10))
def side(i): return click(1355 + 150 * (i % 4), 184 + 132 * (i // 4))
CALCULATOR = 3                           # its place from A to Z
SEARCH = click(1550, 130)
GRIP = BARX + lw(168) + GAP // 2
def kb(row, at, w=4): return int(352 + (at + w / 2) * 1702 / 64) - 4, 818 + 62 * row + 27
def press(*k): return click(*kb(*k))
PLACE = drag(800, 359, 280, 92) + rect(1, 120, 70, 640, 400)
cases = []
def case(name, steps): cases.append((name, shot.login() + ['R'] + PLACE + steps))

case('the second logo of the list is the Tablet, and nothing is loaded for it', go(1) + on(1) + E(39, 4, 2) + E(39, 0, 1) + E(39, 10, 0) + E(39, 12, 0))
case('so is the key 2', key(32, SUPER) + key(50) + on(1))
case('the window in front fills the screen, its title in the top bar', go(1) + left(WELCOME) + home(0) + one(1, 0) + focus(1))
case('back on the desktop it is where it was', go(1) + T(20) + go(0) + on(0) + rect(1, 120, 70, 640, 400) + mode(1, 0) + focus(1))
case('an app from the dock takes the screen, the other waits behind', go(1) + dock(DFILES) + left(FILES) + right(0) + one(2) + away(1, 1) + away(2, 0) + focus(2))
case('and both are on the desktop again', go(1) + dock(DFILES) + go(0) + away(1, 0) + away(2, 0) + rect(1, 120, 70, 640, 400) + mode(2, 0) + focus(2))
case('the dock brings a waiting one back, and a second press leaves it', go(1) + dock(DFILES) + dock(DTERM) + dock(DFILES) + left(FILES) + dock(DFILES) + left(FILES) + home(0) + focus(2))
case('one that was put away on the desktop stays away there', key(DOWN, SUPER) + away(1, 1) + go(1) + home(1) + go(0) + away(1, 1))
case('one that filled the desktop fills it again', key(UP, SUPER) + mode(1, 1) + go(1) + dock(DFILES) + go(0) + mode(1, 1) + rect(1, 0, TOP - TITLE, W, 942 + TITLE))
case('two that stood side by side on the desktop do so here and there', key(LEFT, SUPER) + key(ESC) + click(752, 1038)[:0] + go(1) + on(1) + go(0) + mode(1, 2))

case('Home is a page of every app, and a second press goes back', go(1) + dock(HOME) + home(1) + away(1, 1) + focus(0) + dock(HOME) + home(0) + away(1, 0) + focus(1))
case('so does the Super key, and Esc goes back too', go(1) + key(SUPERKEY) + home(1) + key(ESC) + home(0) + key(SUPERKEY) + key(SUPERKEY) + home(0))
case('an app of the page opens on the whole screen', go(1) + dock(HOME) + T(10) + grid(CALCULATOR) + home(0) + left(CALC) + right(0) + away(1, 1))
case('the page turns with the arrows, the wheel and its dots', go(1) + dock(HOME) + T(10) + page(0) + key(RIGHT) + page(1) + key(LEFT) + page(0)
     + ['M 900 600', 'w %d' % (2 ** 64 - 1)] + T() + page(1) + ['w 1'] + T() + page(0) + click(980, 945) + page(1))
case('a letter typed on it goes into the search', go(1) + dock(HOME) + key(ord('c')) + E(10, 0, 1) + E(18, 10, 1))
case('a press on its search line brings the keyboard, which goes with it', go(1) + dock(HOME) + T(10) + SEARCH + E(10, 0, 1) + keyboard(2) + key(ESC) + T(3) + E(10, 0, 0) + keyboard(0))

case('the middle button gives a side away and asks for which app', go(1) + dock(DFILES) + HALF + choosing(1) + first(2))
case('Esc takes it back', go(1) + dock(DFILES) + HALF + key(ESC) + choosing(0) + one(2))
case('the app chosen stands at that side', go(1) + dock(DFILES) + HALF + T(10) + side(CALCULATOR) + choosing(0) + left(FILES) + right(CALC) + first(2) + second(3))
case('one from the dock does too', go(1) + dock(DFILES) + HALF + dock(DEDIT) + left(FILES) + right(EDITOR) + second(3) + focus(3))
PAIR = go(1) + dock(DFILES) + HALF + dock(DEDIT)
case('a third app takes the place of the one used last', PAIR + dock(DTERM) + left(FILES) + right(TERMINAL) + away(3, 1) + click(600, 800) + focus(2) + dock(DEDIT) + left(EDITOR) + right(TERMINAL) + away(2, 1))
case('the handle moves the line between them, to a third or a half', PAIR + drag(GRIP, 500, 700, 520) + first(2, 86) + second(3, 86) + drag(BARX + lw(86) + 10, 500, 980, 500) + first(2, 128))
case('at the edge one of them gives way', PAIR + drag(GRIP, 500, 1850, 500) + left(FILES) + right(0) + one(2) + away(3, 1))
case('and at the other edge the other', PAIR + drag(GRIP, 500, 60, 500) + left(EDITOR) + right(0) + one(3) + focus(3))
case('the middle button of one of two gives it the whole screen', PAIR + click(W - BARX - 69, 88) + left(EDITOR) + right(0) + one(3))
case('Super with an arrow goes to that side, up fills, down puts away', PAIR + key(LEFT, SUPER) + left(EDITOR) + right(FILES) + key(RIGHT, SUPER) + right(EDITOR) + key(UP, SUPER) + left(EDITOR) + right(0) + key(DOWN, SUPER) + home(1))
case('closing one of two leaves the other on the whole screen', PAIR + click(W - BARX - 23, 88) + left(FILES) + right(0) + one(2))
case('closing the last one leads to the home page', go(1) + dock(DFILES) + click(W - BARX - 23, 88) + T(6) + home(1) + focus(0))
case('neither its title nor its edge moves it', go(1) + dock(DFILES) + drag(900, 88, 500, 500) + one(2) + drag(BARX, 500, 300, 500) + one(2))
case('a panel stands over them and takes no place', go(1) + dock(DFILES) + click(1427, 34) + T(6) + left(FILES) + right(0) + one(2))

case('the keyboard takes the place of the dock, and the app makes room', go(1) + dock(DFILES) + dock(DKEYS) + T(10) + keyboard(1) + rect(2, BARX, TOP, ALL, H - TOP - 284) + press(3, 40, 6) + keyboard(0) + one(2))
FIND = go(1) + dock(HOME) + T(10) + SEARCH + T(10) + T(10)
case('its keys type', FIND + press(2, 13) + press(1, 2) + press(1, 34) + E(18, 10, 3) + press(0, 40, 6) + E(18, 10, 2))
case('Enter starts what was found', FIND + press(2, 13) + press(1, 2) + press(1, 34) + press(2, 13) + T(20) + press(1, 38, 8) + T(6) + left(CALC))
case('what was found stands over the keyboard, where it can be pressed', FIND + press(2, 13) + press(1, 2) + press(1, 34) + T(20) + click(780, 692) + T(6) + left(CALC) + keyboard(0))
case('and on a small screen a button opens the search', ['P 18 3'] + T(4) + go(1) + click(383, 659) + T(10) + click(1133, 106) + T(10) + keyboard(2) + key(ord('c')) + key(ord('a')) + key(ord('l')) + T(20) + click(590, 381) + T(6) + left(CALC))
case('a key that is held types on', FIND + ['M %d %d' % kb(2, 13), 'D %d %d' % kb(2, 13)] + T(25) + ['U %d %d' % kb(2, 13)] + T() + E(18, 10, 6))

SMALL = ['P 18 3'] + T(4)
case('on a small screen everything has its place', go(1) + dock(DFILES) + SMALL + T(6) + rect(2, BARX, TOP, 1280 - 38, 720 - TOP - 104))
case('and the desktop\'s windows are brought inside', go(1) + SMALL + T(6) + go(0) + T(6) + rect(1, 120, 70, 640, 400))
case('locked and signed in again, it is still the Tablet', go(1) + dock(DFILES) + click(1701, 34) + T(12) + click(1560, 96) + T(60) + E(9, 0, 1) + key(ord('N')) + key(ord('e')) + key(ord('o')) + key(ENTER) + T(60) + E(9, 0, 2) + on(1) + one(2))

fails = 0
run = []
import concurrent.futures as cf
def do(c):
    name, lines = c
    try:
        p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(lines) + '\n').encode(), capture_output=True, timeout=120)
    except subprocess.TimeoutExpired:
        return name, '  did not end'
    bad = [lines[int(l[1:].split()[0]) - 1] + (' was ' + l.split()[1] if len(l.split()) > 1 else '') for l in p.stderr.decode(errors='replace').split('\n') if l[:1] == 'F' and l[1:].split() and l[1:].split()[0].isdigit()]
    return name, '' if p.returncode == 0 and not bad else '  exit %d: %s' % (p.returncode, '; '.join(bad) or p.stderr.decode(errors='replace')[-200:])
with cf.ThreadPoolExecutor(4) as ex:
    for name, why in ex.map(do, cases):
        print(('FAIL ' if why else 'PASS ') + name + why, flush=True)
        fails += bool(why)
print('the Tablet: ' + ('all passed' if not fails else f'{fails} of {len(cases)} failed'))
sys.exit(bool(fails))
