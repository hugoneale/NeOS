#!/usr/bin/env python3
"""Everything by keyboard (docs/ROADMAP.md, Milestone 1): on every screen Ctrl+Tab reaches every live control and draws the
ring on it, Shift goes back, Enter presses, and arrows move a focused slider. Run: python3 tests/test_keyboard.py"""
import os, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
exec(open('tests/test_controls.py').read().split('def walk(name):')[0])

def live(state):
    return {k for k, x, y, w, h in hits(state) if k & 4095 != 999 and not 1024 <= k & 4095 < 2048}

def visited(state, n, mods=4):
    p = sim(cmds(state) + ['R'] + [f'K 9 {mods}', 'R', 'F'] * n)
    return [int(l[2:]) for l in p.stderr.decode().split('\n') if l.startswith('F ')]

def walk(name):
    want = live(STATES[name])
    got = set(visited(STATES[name], len(want) + 3))
    return name, len(want), sorted(want - got)

fails = 0
def check(name, cond):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name)
    fails += not cond

with ThreadPoolExecutor(os.cpu_count()) as pool:
    for name, n, missed in pool.map(walk, list(STATES)):
        check(f'{name}: Ctrl+Tab reaches all {n} controls' + (f', missed {[(k >> 12, k & 4095) for k in missed]}' if missed else ''), not missed)

fwd, back = visited([], 3), visited([], 3, 4) 
p = sim(['R', 'K 9 4', 'R', 'F', 'K 9 4', 'R', 'F', 'K 9 12', 'R', 'F'])
seen = [int(l[2:]) for l in p.stderr.decode().split('\n') if l.startswith('F ')]
check('Shift goes back to the control before', len(seen) == 3 and seen[2] == seen[0] != seen[1])
# the brightness slider from the keyboard alone: Tab to the gear, Enter, Tab to the slider, left three times
def tab_to(prefix, ident):
    order = visited_after(prefix, 60)
    return ['R'] + ['K 9 4', 'R'] * (order.index(ident) + 1) if ident in order else None

def visited_after(prefix, n):
    p = sim(prefix + ['R'] + ['K 9 4', 'R', 'F'] * n)
    return [int(l[2:]) for l in p.stderr.decode().split('\n') if l.startswith('F ')]

gear = tab_to([], 223)
ok = gear is not None
if ok:
    opened = gear + ['K 13 0'] + ['T', 'R'] * 20
    slider = tab_to(opened, 2 << 12 | 20)
    ok = slider is not None
    if ok:
        p = sim(opened + slider + ['K 200 0', 'R'] * 3 + ['E 13 2 85'])
        ok = p.returncode == 0
check('Tab, Enter and the arrows alone open Quick settings and dim the screen', ok)
print('keyboard: all passed' if not fails else f'keyboard: {fails} failed')
sys.exit(1 if fails else 0)
