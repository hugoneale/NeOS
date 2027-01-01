#!/usr/bin/env python3
"""The rules every control follows, checked in the simulator: acting on release, cancelling by sliding off, the menu bar,
double-click on a title bar, the keyboard focus ring and dimmed entries. Run: tests/test_ux.py (builds the simulator)."""
import os, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import Sc
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
fails = 0
def T(n=3): return ['T'] * n + ['R']
def click(x, y): return [f'M {x} {y}', f'D {x} {y}', 'R', f'U {x} {y}'] + T()
def key(c, m=0): return [f'K {c} {m}'] + T()
def case(name, steps, login=True):
    global fails
    lines = (shot.login() if login else []) + ['R'] + steps
    p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(lines) + '\n').encode(), capture_output=True)
    ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip().replace('\n', ' ')))
    fails += not ok
CLOSE = (1257, 355)      # Getting Started opens in the middle of the screen: at 640, 337 on 1920 x 1080
TITLE = (820, 355)
case('a press alone does not close a window', [f'D {CLOSE[0]} {CLOSE[1]}'] + T() + ['E 6 1 1'])
case('sliding off before release cancels', [f'D {CLOSE[0]} {CLOSE[1]}', 'R', 'M 1500 500', 'U 1500 500'] + T() + ['E 6 1 1'])
case('press and release on close closes', click(*CLOSE) + ['T'] * 20 + ['E 6 1 0'])
case('double click on the title bar maximises', click(*TITLE) + click(*TITLE) + ['E 1 1 1'])
case('File menu opens Files', click(230, 16) + click(260, 83) + ['E 6 2 1'])
case('a click outside closes a menu and does nothing else', click(230, 16) + click(900, 600) + ['E 6 2 0', 'E 6 1 1'])
case('Window menu minimises', click(408, 16) + click(450, 83) + ['E 7 1 1'])
case('a dimmed entry does nothing', click(282, 16) + click(320, 151) + ['E 6 1 1', 'E 7 1 0'])
case('Ctrl+Tab moves the focus ring and Enter presses it', key(9, 4) + key(13) + ['T'] * 20 + ['E 6 1 0'])
case('Super+T opens a Terminal and closes the Start panel, which would take what is typed', click(650, 1039) + ['E 18 9 1'] + key(116, 1) + ['T'] * 6 + ['E 18 9 0', 'E 6 2 1'])
# shell controls by number, wherever the layout puts them (tests/test_controls.py)
def where(steps, ident, win=0):
    lines = shot.login() + ['R'] + steps + ['R', 'L']
    p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(lines) + '\n').encode(), capture_output=True)
    for l in reversed(p.stderr.decode().split('\n')):
        if len(l) == 25:
            k, x, y, w, h = map(int, l.split())
            if k == win << 12 | ident: return x + w // 2, y + h // 2
    raise SystemExit(f'control {win}:{ident} is not on the screen')
def press(steps, *path):
    """press controls one after the other: an int is the shell's, (win, id) belongs to a window"""
    for q in path:
        w, i = (0, q) if isinstance(q, int) else q
        steps = steps + click(*where(steps, i, w)) + ['T', 'R'] * 12
    return steps
CTL, HIVE, VEGA = 223, 200, 106      # VEGA opens from its place in the bottom bar
SYSTEM = 280 + 5      # the group System at the left of All apps: with every app of the image in it, All apps has more than one page
case('Personalise switches the theme', press([], 2, 383, SYSTEM, 2048 + 14, (2, 12)) + ['E 13 17 2'])
case('Quick settings: a tile switches', press([], CTL, (2, 10)) + ['E 13 15 1'])
case('Quick settings: the middle of the volume slider is half loud', press(['Y 21 1', 'T', 'R'], CTL, (2, 21)) + ['E 13 3 50'])
# the messages (shell/notes.p): a copy that takes over two seconds leaves one behind the bell, a quick one none. E 35: 0 kept, 1 not
# seen, 2 needing an answer. E 9: the stage, 1 the sign-in screen
BELL, CLEAR, NOTE = 320, 362, 310
def copied(slice_):
    s = Sc(); s.c.append(f'J 14 {slice_}'); s.app('files').t(10)
    for i in range(3): s.key(203, 0, 2)                      # Pictures
    return s.key(99, 4, 2).key(118, 4, 0).t(130).c + ['R']
case('a quick copy leaves no message', copied(2000000) + ['E 35 0 0'])
slow = copied(3000)
case('a long copy leaves one message, not seen yet', slow + ['E 35 0 1', 'E 35 1 1', 'E 35 2 0'])
case('the bell shows it, and then it is seen', press(slow, BELL) + ['E 35 0 1', 'E 35 1 0'])
case('Clear empties the list', press(slow, BELL, CLEAR) + ['E 35 0 0'])
case('Quick settings shows the messages under its switches too', press(slow, CTL) + ['E 35 1 0'])
case('Clear works there, and the panel stays', press(slow, CTL, CLEAR) + ['E 35 0 0', 'E 7 4 0'])
case('a full drive needs an answer', press(['Y 44 4', 'T', 'R'], BELL) + ['E 35 2 1', 'E 6 2 0'])
case('pressing that line opens Disk Utility', press(['Y 44 4', 'T', 'R'], BELL, NOTE + 3) + ['E 6 2 1'])
case('Quick settings: Lock shows the sign-in screen', press([], CTL, (2, 35)) + ['T', 'R'] * 60 + ['E 9 0 1'])
case('Quick settings: Power opens the menu and does nothing by itself', press([], CTL, (2, 36)) + ['E 30 0 0', 'E 9 0 2'])
case('and its Lock works from there', press([], CTL, (2, 36), 560) + ['T', 'R'] * 60 + ['E 9 0 1'])
# the Look page of Settings: a theme by its picture, the corners tried and not kept (E 14 6: the corner tried + 1), and the ways on
LOOK = Sc().app('sett').t(10).c + ['R']
case('Look: a press on a picture takes that theme', press(LOOK, (2, 5), (2, 96)) + ['E 13 17 2'])
case('Look: the corner slider tries a value, and it goes back by itself', press(LOOK, (2, 5), (2, 159), (2, 45)) + ['E 14 6 13'] + ['T'] * 640 + ['E 14 6 0'])
case('Home: More opens Personalise', press(LOOK, (2, 47)) + ['E 6 3 1'])
case('Escape puts a docked panel away', press([], CTL) + ['E 7 2 0'] + key(27) + ['E 7 2 1'])
case('Escape still reaches an app: it ends a search in Files', press([], 101) + key(102, 4) + key(97) + ['E 11 268 1'] + key(27) + ['E 11 268 0'])
case('its button puts a panel away and brings it back', press([], CTL, CTL) + ['E 7 2 1'] + press(press([], CTL, CTL), CTL)[len(press([], CTL, CTL)):] + ['E 7 2 0'])
case('End in System resources closes the app', press([], 2, 383, SYSTEM, 2048 + 11, (2, 100), (2, 200)) + ['T'] * 20 + ['E 6 1 0'])
# the Hive is one panel (apps/panels.p): cell 9 of its window is the page (0 the agents, 1 a conversation), cell 4 with whom (0 VEGA)
PAGE, WHO = 2 * 128 + 9, 2 * 128 + 4
case('the Hive opens on the agents', press([], HIVE) + [f'E 11 {PAGE} 0'])
case('an agent\'s row opens its page, and back returns to the agents', press([], HIVE, (2, 42)) + [f'E 11 {PAGE} 1', f'E 11 {WHO} 2'] + press(press([], HIVE, (2, 42)), (2, 8))[len(press([], HIVE, (2, 42))):] + [f'E 11 {PAGE} 0'])
case('asking for VEGA anywhere opens the Hive on VEGA\'s conversation, not a second panel', press([], 2, 383, SYSTEM, 2048 + 6) + [f'E 11 {PAGE} 1', f'E 11 {WHO} 0', 'E 6 3 0'])
case('what is typed under the agents goes to VEGA and opens the conversation', press([], HIVE) + key(104) + key(105) + key(13) + [f'E 11 {PAGE} 1', f'E 11 {WHO} 0'])
# panels: mode 8 right, 9 left, 0 a window
case('a panel opens docked at the right, inside the screen', press([], HIVE) + ['E 1 2 8', 'E 2 2 1442', 'E 4 2 468'])
case('its square button makes it a window and docks it again', press([], HIVE, (2, 3002)) + ['E 1 2 0'] + press(press([], HIVE, (2, 3002)), (2, 3002))[len(press([], HIVE, (2, 3002))):] + ['E 1 2 8'])
def drag(x0, y0, x1, y1): return [f'M {x0} {y0}', f'D {x0} {y0}', 'T'] + [f'M {x0 + (x1 - x0) * i // 8} {y0 + (y1 - y0) * i // 8}' for i in range(1, 9)] + ['T', f'U {x1} {y1}'] + ['T', 'R'] * 12
case('dragging its title pulls a panel out into a window', press([], HIVE) + drag(1600, 84, 900, 300) + ['E 1 2 0'])
case('dropped at the left edge it docks there', press([], HIVE) + drag(1600, 84, 1, 400) + ['E 1 2 9', 'E 2 2 10'])
case('a second panel on the same side puts the first away', press([], HIVE, 2, 383, SYSTEM, 2048 + 11) + ['E 7 2 1', 'E 7 3 0', 'E 1 3 8'])
case('Super and the arrows move a panel: left, window, away', press([], HIVE) + key(200, 1) + ['E 1 2 9'] + key(202, 1) + ['E 1 2 0'] + key(203, 1) + ['E 7 2 1'])
case('closed as a window, a panel opens as a window again', press([], HIVE, (2, 3002), (2, 3001)) + ['T', 'R'] * 20 + press(press([], HIVE, (2, 3002), (2, 3001)) + ['T', 'R'] * 20, HIVE)[len(press([], HIVE, (2, 3002), (2, 3001))) + 40:] + ['E 1 2 0'])
case('a panel that comes up by itself does not take the keyboard', ['V 6 1', 'V 100 1', 'V 2 3', 'V 3 4217', 'V 9 60'] + ['T', 'R'] * 16 + ['E 6 2 1', 'E 8 0 1'])
# always on top: Getting Started (window 1) is under Files (2) after a click on Files, unless it is pinned
over = click(230, 16) + click(260, 83) + ['T', 'R'] * 20
case('a window under another is not hit', over + click(800, 450) + ['E 8 0 2'])
pin = click(*where([], 34)) + click(*where(click(*where([], 34)), 563)) + ['T', 'R'] * 4
case('Always on top keeps a window above the one in use', pin + over + click(800, 450) + ['E 8 0 1'])
case('a pinned app opens from the dock', press([], 101) + ['E 6 2 1'])
def find(t): return press([], 2) + sum((key(ord(c)) for c in t), [])
UP, DOWN = 202, 203
case('search: Enter opens the app that is first', find('calc') + key(13) + ['E 6 2 1'])
case('search: a switch changes where it stands, and the search stays open', find('dark') + key(13) + ['E 13 0 1', 'E 18 9 1'] + key(13) + ['E 13 0 0'])
case('search: Up goes to the next one, which stands above it', find('dark') + key(UP) + key(13) + ['E 13 19 1', 'E 13 0 0'])
case('search: a word from inside a file finds it, and Enter opens it', find('wallpaper'[:0] + 'welcome to') + ['E 6 2 0'] + key(13) + ['E 6 2 1', 'E 18 9 0'])
case('search: after a file opened its words stay while the search fades, and the next search starts empty', find('welcome to') + key(13) + ['E 18 9 0', 'E 18 10 10'] + press([], 2) + ['E 18 9 1', 'E 18 10 0'])
case('search: Tab hands the words to VEGA', find('hello') + key(9) + [f'E 11 {PAGE} 1', f'E 11 {WHO} 0', 'E 18 9 0'])
case('search: the pointer on a row chooses it', find('dark') + ['T', 'R'] * 20 + ['M 700 890', 'T', 'R', 'E 18 55 1'])
case('search: Show in Files opens the folder', press(find('lava'), 381) + ['E 6 2 1', 'E 18 9 0'])
case('Start: All apps and back to the tiles', press([], 2, 383) + ['E 18 56 1'] + press(press([], 2, 383), 382)[len(press([], 2, 383)):] + ['E 18 56 0'])
case('Start: a press into its search field leaves it open', press([], 2, 2) + ['E 18 9 1'])
case('Start: Escape clears what is typed first, then closes', find('dark') + key(27) + ['E 18 9 1'] + key(27) + ['E 18 9 0'])
case('the search bar opens the app drawer and a tile launches', press([], 2, 383, 2048 + 1) + ['E 6 2 1'])
case('search finds a setting and Enter opens it', press([], 2) + key(110) + key(101) + key(116) + key(119) + key(13) + ['T', 'R'] * 10 + ['E 6 2 1'])
case('search finds a file and Enter opens it', press([], 2, 383, 282) + key(116) + key(111) + key(100) + key(13) + ['T', 'R'] * 10 + ['E 6 2 1'])
case('search finds an app by the name under its icon', press([], 2) + [l for c in b'monitor' for l in key(c)] + key(13) + ['T', 'R'] * 10 + ['E 6 2 1', 'E 1 2 8'])
# the pointer says what it is over (E 16: 0 arrow, 1 text, 3 and 4 an edge to pull), and the edges resize
case('the pointer is an arrow over the wallpaper', ['M 1000 900'] + T() + ['E 16 0 0'])
case('the pointer is a text mark over the line of the search', press([], 2) + ['T', 'R'] * 20 + ['M 760 1040'] + T() + ['E 16 0 1'])
case('the pointer turns at the right edge of a window', ['M 1278 500'] + T() + ['E 16 0 3'])
case('the right edge makes a window wider', drag(1278, 500, 1378, 500) + ['E 4 1 740', 'E 5 1 400'])
case('the lower edge makes a window taller', drag(900, 735, 900, 795) + ['E 4 1 640', 'E 5 1 460'])
# setup with the mouse alone
START, NEXT, BACK = (1292, 753), (1292, 753), (882, 753)
case('setup: the button goes on and Back goes back', ['T'] * 6 + click(*START) + click(*NEXT) + click(*BACK) + ['E 9 0 0', 'E 17 0 1'], login=False)
case('setup: the password step waits for a password', ['T'] * 6 + click(*START) + click(*NEXT) + click(*NEXT) + click(*NEXT) + ['E 17 0 2'], login=False)
print('ux: all passed' if not fails else f'ux: {fails} failed')
sys.exit(1 if fails else 0)
