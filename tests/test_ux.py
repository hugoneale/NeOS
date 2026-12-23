#!/usr/bin/env python3
"""The rules every control follows, checked in the simulator: acting on release, cancelling by sliding off, the menu bar,
double-click on a title bar, the keyboard focus ring and dimmed entries. Run: tests/test_ux.py (builds the simulator)."""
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
def case(name, steps, login=True):
    global fails
    lines = (shot.login() if login else []) + ['R'] + steps
    p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(lines) + '\n').encode(), capture_output=True)
    ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip().replace('\n', ' ')))
    fails += not ok
CLOSE = (737, 88)
TITLE = (300, 88)
case('a press alone does not close a window', [f'D {CLOSE[0]} {CLOSE[1]}'] + T() + ['E 6 1 1'])
case('sliding off before release cancels', [f'D {CLOSE[0]} {CLOSE[1]}', 'R', 'M 900 500', 'U 900 500'] + T() + ['E 6 1 1'])
case('press and release on close closes', click(*CLOSE) + ['T'] * 20 + ['E 6 1 0'])
case('double click on the title bar maximises', click(*TITLE) + click(*TITLE) + ['E 1 1 1'])
case('File menu opens Files', click(230, 16) + click(260, 83) + ['E 6 2 1'])
case('a click outside closes a menu and does nothing else', click(230, 16) + click(900, 600) + ['E 6 2 0', 'E 6 1 1'])
case('Window menu minimises', click(408, 16) + click(450, 83) + ['E 7 1 1'])
case('a dimmed entry does nothing', click(282, 16) + click(320, 151) + ['E 6 1 1', 'E 7 1 0'])
case('Ctrl+Tab moves the focus ring and Enter presses it', key(9, 4) + key(13) + ['T'] * 20 + ['E 6 1 0'])
GEAR, MARBLE, UNDO = (1590, 1049), (1833, 870), (1519, 985)
case('System controls switches the theme', click(*GEAR) + click(*MARBLE) + ['E 13 17 2'])
case('Undo in System controls puts it back', click(*GEAR) + click(*MARBLE) + click(*UNDO) + ['E 13 17 1'])
case('a click outside closes a panel and does nothing else', click(*GEAR) + click(700, 600) + click(*MARBLE) + ['E 13 17 1', 'E 6 1 1'])
case('Escape closes a panel', click(*GEAR) + key(27) + click(*MARBLE) + ['E 13 17 1'])
case('End in System resources closes the app', click(1700, 1049) + click(1868, 835) + ['T'] * 20 + ['E 6 1 0'])
case('a pinned app opens from the bottom bar', click(36, 1048) + ['E 6 2 1'])
case('the search bar opens the app drawer and a tile launches', click(960, 1049) + T(20) + click(700, 560) + ['E 6 2 1'])
print('ux: all passed' if not fails else f'ux: {fails} failed')
sys.exit(1 if fails else 0)
