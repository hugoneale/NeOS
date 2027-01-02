#!/usr/bin/env python3
"""The clipboard history (shell/clips.p, Super+V), in the simulator: what was copied is listed, the newest first; one is chosen with the
keys or the mouse and lands where the keys are; pinned, deleted, cleared; what a password field holds never gets there.
Run: python3 tests/test_clips.py [--built]   pictures: python3 tests/test_clips.py PREFIX"""
import os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import Sc, where, mid
import shot

if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
SUPER, CTRL = 1, 4
DOWN, UP, DEL, ESC, ENTER = 203, 202, 127, 27, 13
ROW, PIN, GONE, ALL = 3200, 3210, 3220, 3230
ASSETS = open('build/assets.bin', 'rb').read()
CASES = []
def case(name, s): CASES.append((name, s))

Sc.ctrl = lambda s, k: s.key(k, CTRL)
Sc.hist = lambda s: s.key(118, SUPER, 12)
def clip(s, text):
    b = text.encode(); s.check(40, 0, len(b))
    for i, c in enumerate(b): s.check(41, i, c)
    return s
Sc.clip = clip
def has(s, *lengths):
    """the history holds texts of these lengths, the newest first"""
    s.check(42, 0, len(lengths))
    for i, n in enumerate(lengths): s.check(43, i, n)
    return s
Sc.has = has
Sc.all = lambda s: s.ctrl(97).ctrl(99)
def press(s, no): return s.click(*mid(where(s.c, no)))
Sc.press = press

def three(app='note'):
    s = Sc().app(app)
    for t in ('a', 'bb', 'ccc'): s.typ(t).ctrl(97).ctrl(120).t(4)
    return s

case('three texts are listed, the newest first', three().hist().has(3, 2, 1))
case('Enter pastes the newest', three().hist().key(ENTER).all().clip('ccc'))
case('and so does the other Enter', three().hist().key(10).all().clip('ccc'))
case('Down and Enter paste an older one, which moves to the top', three().hist().key(DOWN).key(DOWN).key(ENTER).all().clip('a').t(6).has(1, 3, 2))
case('the mouse pastes one', three().hist().press(ROW + 1).typ('!').all().clip('bb!'))
case('the same text twice is one entry', three().typ('a').ctrl(97).ctrl(120).t(6).has(1, 3, 2))
case('Delete takes one out', three().hist().key(DOWN).key(DEL).has(3, 1))
case('the bin of a row takes it out', three().hist().press(GONE).has(2, 1))
case('P pins, and Clear all leaves what is pinned', three().hist().key(DOWN).key(112).check(44, 1, 1).press(ALL).has(2).check(44, 0, 1))
case('the pin of a row pins it and lets it go', three().hist().press(PIN + 2).check(44, 2, 1).press(PIN + 2).check(44, 2, 0))
case('Super+V again and Esc close it without pasting', three().hist().hist().hist().key(ESC).typ('x').all().clip('x'))
case('a press beside it closes it', three().hist().click(300, 900).typ('x').all().clip('x'))
case('into the search of Start', three().key(255, 0, 14).hist().key(DOWN).key(ENTER).typ('!').all().clip('bb!'))
case('into the Terminal', three().app('term').hist().key(ENTER).all().clip('ccc'))
case('nothing copied: the panel says so and Enter does nothing', Sc().app('note').hist().has().key(ENTER).key(ESC).typ('ok').all().clip('ok'))
many = Sc().app('note')
for i in range(27): many.typ('x').ctrl(97).ctrl(99).key(214).t(3)
case('only the last 25 are kept', many.has(*range(27, 2, -1)))
first = Sc().app('note').typ('x').ctrl(97).ctrl(99).t(4).hist().key(112).key(ESC).key(214)
for i in range(26): first.typ('x').ctrl(97).ctrl(99).key(214).t(3)
case('a pinned one is not pushed out', first.has(*list(range(27, 3, -1)) + [1]).check(44, 24, 1))
SIGNIN = int(re.search(r'^const SP_SIGNIN (\d+)', open('build/setmap.p').read(), re.M).group(1))
pw = three().app('settings')
pw.c += [f'o {SIGNIN}'] + ['T'] * 30
case('a password is not in it', pw.click(*mid(where(pw.c, 3 << 12 | 84))).typ('secret').ctrl(97).ctrl(99).ctrl(120).t(6).has(3, 2, 1))

pre = [a for a in sys.argv[1:] if a[0] != '-']
if pre:
    s = three().typ('The quick brown fox jumps over the lazy dog and goes home to have some tea and a biscuit.').ctrl(97).ctrl(120).t(4)
    s.hist().key(DOWN).key(112).t(6).shot().run(pre[0] + 'clips')
    Sc().app('note').hist().shot().run(pre[0] + 'noclips')
    sys.exit()
def run(c):
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(shot.login() + c[1].c) + '\n').encode(), capture_output=True)
    return p.returncode, p.stderr.decode().strip()
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as ex:
    for (name, _), (rc, err) in zip(CASES, ex.map(run, CASES)):
        print(('PASS ' if rc == 0 else 'FAIL ') + name + ('' if rc == 0 else '  exit %d: %s' % (rc, err)), flush=True)
        fails += rc != 0
print('%d of %d failed' % (fails, len(CASES)) if fails else 'all %d passed' % len(CASES))
sys.exit(fails != 0)
