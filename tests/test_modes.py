#!/usr/bin/env python3
"""The mode switcher (shell/mode.p, docs/MODES.md), checked in the simulator: the corner at the top left opens the list by a press and
by Super+Space, a press or a key chooses, a shell left behind is kept ready with all it had, the third one loaded lets the one used
longest ago go, a name shows only after the pointer has rested two seconds, and nothing of the desktop is reached from inside a mode.
Run: tests/test_modes.py (builds the simulator)."""
import os, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
fails = 0
def T(n=3): return ['T'] * n + ['R']
def click(x, y): return [f'M {x} {y}', f'D {x} {y}', 'R', f'U {x} {y}'] + T()
def key(c, m=0): return [f'K {c} {m}'] + T()
def case(name, steps):
    global fails
    lines = shot.login() + ['R'] + steps
    p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(lines) + '\n').encode(), capture_output=True)
    ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip().replace('\n', ' ')))
    fails += not ok
# E 39 (sim/sim_linux.p): 0 to 3 the state of a mode (2 in front, 1 kept ready, 0 not loaded), 10 the mode in front, 11 the list,
# 12 shells loaded, 13 the row whose name shows and one more, 21 to 23 the first cell of a shell, and of NeoMedia the page it shows
DESK, GAMES, MEDIA, AI = 0, 1, 2, 3
CORNER = (50, 34)
ROW = {DESK: 0, MEDIA: 2, AI: 3, GAMES: 4}          # the order of the list: the desktop, the Tablet (tests/test_tablet.py), then these
def row(m): return (51, 66 + 6 + ROW[m] * 58 + 29)
REST = 70      # a tick of the simulator is 33 ms
SPACE, ENTER, ESC, SUPER, DOWN = 32, 13, 27, 255, 201
def go(m): return click(*CORNER) + click(*row(m)) + T(20)
case('the desktop is in front and no shell is loaded', ['E 39 10 0', 'E 39 12 0', 'E 39 1 0', 'E 39 0 2'])
case('a press on the corner opens the list, and one beside it closes it', click(*CORNER) + ['E 39 11 1'] + click(700, 600) + ['E 39 11 0', 'E 39 10 0'])
case('Super+Space opens it and Esc closes it', key(SPACE, 1) + ['E 39 11 1'] + key(ESC) + ['E 39 11 0'])
case('a press on a logo goes to that mode', go(GAMES) + ['E 39 10 1', 'E 39 1 2', 'E 39 0 1', 'E 39 11 0'])
case('a number chooses from the keys', key(SPACE, 1) + key(52) + T(20) + ['E 39 10 3'])
case('the arrows and Enter choose', key(SPACE, 1) + key(DOWN) + key(DOWN) + key(ENTER) + T(20) + ['E 39 10 2'])
case('the corner is in the same place in a mode', go(GAMES) + click(*CORNER) + ['E 39 11 1'] + click(*row(DESK)) + T(20) + ['E 39 10 0'])
case('in a mode the Super key alone opens the list', go(GAMES) + key(SUPER) + ['E 39 11 1'] + key(49) + T(20) + ['E 39 10 0'])
# the page it shows is what NeoMedia keeps: two on from the first are the shows
counted = go(MEDIA) + key(9) + key(9) + ['E 39 22 2']
case('a shell left behind is kept ready with all it had', counted + go(AI) + ['E 39 2 1', 'E 39 22 2', 'E 39 12 2'] + go(MEDIA) + ['E 39 22 2'])
case('and it is there after a visit to the desktop', counted + go(DESK) + ['E 39 2 1', 'E 39 12 1'] + go(MEDIA) + ['E 39 10 2', 'E 39 22 2'])
third = counted + go(AI) + go(GAMES)
case('the third shell lets the one used longest ago go', third + ['E 39 12 2', 'E 39 2 0', 'E 39 3 1', 'E 39 1 2'])
case('and that one starts afresh', third + go(MEDIA) + ['E 39 22 0', 'E 39 12 2', 'E 39 3 0'])
# E 6 1: is Getting Started open. Its close button is at 1257, 355, where the shell has nothing
case('a press in a mode reaches nothing of the desktop', go(GAMES) + click(1257, 355) + T(20) + go(DESK) + ['E 6 1 1'])
case('the desktop comes back with its window', go(GAMES) + go(DESK) + ['E 39 10 0', 'E 6 1 1'])
rest = click(*CORNER) + [f'M {row(MEDIA)[0]} {row(MEDIA)[1]}'] + T(4)
case('a name does not show at once', rest + ['E 39 13 0'])
case('it shows after two seconds of rest', rest + T(REST) + ['E 39 13 3'])
case('and goes when the pointer moves on', rest + T(REST) + [f'M {row(AI)[0]} {row(AI)[1]}'] + T(4) + ['E 39 13 0'])
# E 16: the shape of the pointer, 15 none
PARK = ['M 900 1060'] + T(2)
case('in a mode a key puts the pointer away', go(MEDIA) + PARK + key(9) + ['E 16 0 15'])
case('and it is back when it moves', go(MEDIA) + PARK + key(9) + ['M 903 1060', 'R', 'E 16 0 0'])
case('on the desktop it stays', PARK + key(9) + ['R', 'E 16 0 0'])
sys.exit(1 if fails else 0)
