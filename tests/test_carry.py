#!/usr/bin/env python3
"""Files carried with the mouse (shell/carry.p, files_drag and files_drop in apps/files.p), in the simulator: onto a place, a folder in the list,
a step of the path, the bin and another tab; with Ctrl; several at once; one Undo; and all the ways in which nothing may happen.
What is checked is where the files are afterwards.   Run: python3 tests/test_carry.py [--built] [OUT_PREFIX for pictures]"""
import os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
import shot
if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
DATA = open('build/assets.bin', 'rb').read()
def tree(s):
    """the files under the home folder after the steps, as a set of paths"""
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + s.c + ['T'] * 6 + ['I']) + '\n').encode(), capture_output=True)
    assert p.returncode == 0, p.stderr[-200:]
    return {q[10:] for q in (l.split(' ', 1)[1].rsplit(' ', 2)[0] if l[0] == 'F' else l[2:] for l in p.stderr.decode(errors='replace').split('\n') if l[:2] in ('F ', 'D '))}
def drag(s, a, b, let=True, mods=0, stops=4):
    """down on a, over to b in steps with a picture after each, up"""
    (x0, y0), (x1, y1) = a, b
    s.c += [f'M {x0} {y0}', 'R', f'D {x0} {y0}', 'T', 'R']
    for i in range(1, stops + 1): s.c += [f'M {x0 + (x1 - x0) * i // stops} {y0 + (y1 - y0) * i // stops}', 'T', 'R']
    if let: s.c += [f'O {mods}', f'U {x1} {y1}', 'T', 'R', 'O 0'] + ['T'] * 6 + ['R']
    return s
Sc.carry = drag
HOME, DOCS, PICS, DESK, DOWN, SYS, BIN = [(255, 201 + 38 * i) for i in range(7)]
ROW = [(600, 267 + 44 * i) for i in range(10)]
def docs(): return Sc().app('files').t(20).click(*DOCS).t(6)                       # lava, todo, welcome
def home(): return Sc().app('files').t(20)                                         # Desktop, Documents, Downloads, Pictures, README.txt
def ctrl(s, at): s.c += ['O 4']; s.click(*at); s.c += ['O 0']; return s                  # the first and this one are chosen
CASES = []
def case(name, s, gone=(), come=()): CASES.append((name, s, set(gone), set(come)))
D = 'Documents/'
case('a file onto a place at the left moves there', docs().carry(ROW[0], DESK), [D + 'lava.txt'], ['Desktop/lava.txt'])
case('and Ctrl+Z brings it back', docs().carry(ROW[0], DESK).key(122, 4, 6))
case('with Ctrl it is copied', docs().carry(ROW[1], DOWN, mods=4), [], ['Downloads/todo.txt'])
case('onto the bin it is deleted', docs().carry(ROW[2], BIN), [D + 'welcome.txt'])
case('onto the step Home of the path', docs().carry(ROW[0], (540, 180)), [D + 'lava.txt'], ['lava.txt'])
case('onto a folder in the list', home().carry(ROW[4], ROW[1]), ['README.txt'], [D + 'README.txt'])
case('a folder with what is in it', home().carry(ROW[1], ROW[2]), ['Documents', D + 'lava.txt', D + 'todo.txt', D + 'welcome.txt'], ['Downloads/Documents'] + ['Downloads/' + D + n for n in ('lava.txt', 'todo.txt', 'welcome.txt')])
case('several at once, taken by any of them', docs().key(97, 4, 3).carry(ROW[1], DESK), [D + n for n in ('lava.txt', 'todo.txt', 'welcome.txt')], ['Desktop/' + n for n in ('lava.txt', 'todo.txt', 'welcome.txt')])
case('and one Ctrl+Z for all of them', docs().key(97, 4, 3).carry(ROW[1], DESK).key(122, 4, 6))
case('one that is not among the chosen goes alone', ctrl(docs(), ROW[1]).carry(ROW[2], DESK), [D + 'welcome.txt'], ['Desktop/welcome.txt'])
case('let go in its own folder nothing happens', docs().carry(ROW[0], (600, 600)))
case('nor on a file, on itself, or on System', docs().carry(ROW[0], ROW[1]).carry(ROW[1], (640, 315)).carry(ROW[0], SYS))
case('nor beside the window or on the dock', docs().carry(ROW[0], (1600, 500)).carry(ROW[0], (1100, 1040)))
case('a folder does not go into itself', home().key(97, 4, 3).carry(ROW[4], ROW[1]))
case('Escape lets go of it', docs().carry(ROW[0], DESK, let=False).key(27, 0, 2).carry(DESK, DESK, stops=1))
case('a press that hardly moves is a click', docs().carry(ROW[1], (603, 313), stops=1))
case('in its own folder with Ctrl it is doubled', docs().carry(ROW[0], (600, 600), mods=4), [], [D + 'lava-copy.txt'])
case('onto another tab', docs().key(116, 4, 4).click(*PICS).t(4).carry((600, 309), (450, 174)), ['Pictures/bars.nim'], [D + 'bars.nim'])
case('as tiles', docs().click(1159, 179).t(3).carry((430, 270), DESK), [D + 'lava.txt'], ['Desktop/lava.txt'])
if __name__ == '__main__':
    base = tree(home()); fails = 0
    with ThreadPoolExecutor(4) as ex: got = list(ex.map(lambda c: tree(c[1]), CASES))
    for (name, s, gone, come), t in zip(CASES, got):
        ok = base - t == gone and t - base == come; fails += not ok
        print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  gone %s come %s' % (sorted(base - t), sorted(t - base))), flush=True)
    print('carry: all passed' if not fails else 'carry: %d failed' % fails); sys.exit(1 if fails else 0)
