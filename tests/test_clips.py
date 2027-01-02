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
ROW, PIN, GONE, ALL, KIND = 3200, 3210, 3220, 3230, 3240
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
case('Ctrl+P pins, and Clear all leaves what is pinned', three().hist().key(DOWN).ctrl(112).check(44, 1, 1).press(ALL).has(2).check(44, 0, 1))
case('the pin of a row pins it and lets it go', three().hist().press(PIN + 2).check(44, 2, 1).press(PIN + 2).check(44, 2, 0))
case('Super+V again and Esc close it without pasting', three().hist().hist().hist().key(ESC).typ('x').all().clip('x'))
case('a press beside it closes it', three().hist().click(300, 900).typ('x').all().clip('x'))
case('into the search of Start', three().key(255, 0, 14).hist().key(DOWN).key(ENTER).typ('!').all().clip('bb!'))
case('into the Terminal', three().app('term').hist().key(ENTER).all().clip('ccc'))
case('nothing copied: the panel says so and Enter does nothing', Sc().app('note').hist().has().key(ENTER).key(ESC).typ('ok').all().clip('ok'))
many = Sc().app('note')
for i in range(27): many.typ('x').ctrl(97).ctrl(99).key(214).t(3)
case('only the last 25 are kept', many.has(*range(27, 2, -1)))
first = Sc().app('note').typ('x').ctrl(97).ctrl(99).t(4).hist().ctrl(112).key(ESC).key(214)
for i in range(26): first.typ('x').ctrl(97).ctrl(99).key(214).t(3)
case('a pinned one is not pushed out', first.has(*list(range(27, 3, -1)) + [1]).check(44, 24, 1))
def says(s, t):
    for c in t: s.key(ord(c), 0, 2)
    return s
case('typing searches, capitals or not, and Enter pastes what is found', says(Sc().app('note').typ('Red Apple').ctrl(97).ctrl(120).t(4).typ('green pear').ctrl(97).ctrl(120).t(4).hist(), 'APPLE'.lower()).key(ENTER).all().clip('Red Apple'))
case('nothing found: Enter does nothing', says(three().hist(), 'zz').key(ENTER).key(ESC).typ('x').all().clip('x'))
LINK = 'https://neos.example/a'
def kinds(): return Sc().app('note').typ(LINK).ctrl(97).ctrl(120).t(4).typ('word').ctrl(97).ctrl(120).t(4).check(45, 0, 1)
case('a link, a text and a picture are known for what they are', kinds().has(10, 4, len(LINK)).check(47, 0, 1).check(47, 1, 0).check(47, 2, 3))
case('Tab goes to the next kind, a press too', kinds().hist().key(9).key(ENTER).all().clip('word'))
case('links alone', kinds().hist().press(KIND + 4).key(ENTER).all().clip(LINK))
case('a picture is on the clipboard with its size, and a text field takes nothing from it', kinds().check(46, 0, 1).check(46, 2, 1920 << 16 | 1080).ctrl(118).typ('x').all().clip('x').check(46, 0, 0))
case('a picture that was chosen is on the clipboard again', kinds().typ('later').ctrl(97).ctrl(120).t(6).check(46, 0, 0).hist().key(DOWN).key(ENTER).t(4).check(46, 0, 1).check(46, 2, 1920 << 16 | 1080))
case('a picture goes with Delete', kinds().hist().key(DEL).key(ESC).has(4, len(LINK)).check(46, 3, 0))
for px, py in ((300, 300), (1900, 300), (300, 1000), (1900, 1000), (960, 540)):
    s = three(); s.c += [f'M {px} {py}', 'T', 'T']; s.hist()
    x, y, w, h = where(s.c, ROW)
    ok = (0 <= x - 8 - px <= 20 or 0 <= px - (x - 8 + 420) <= 20) and y - 128 > 60 and y - 128 + 524 < 1010
    CASES.append((f'it opens next to the pointer at {px} {py}, wholly on the screen', s if ok else None))
C, V = 99, 118
def photo(): return Sc().app('phot').t(20).key(201, 0, 4).ctrl(C).t(6)
case('Photos copies the chosen picture', photo().check(46, 0, 1).check(46, 2, 192 << 16 | 120))
case('Files pastes it as a file, which can be copied again', photo().app('file').t(10).ctrl(V).t(10).key(DOWN, 0, 3).key(DOWN, 0, 3).key(DOWN, 0, 3).key(DOWN, 0, 3).ctrl(C).t(4).check(46, 0, 2).clip('Picture.png'))
case('Paint pastes it, and copies what it shows', photo().app('pain').t(10).ctrl(V).t(6).ctrl(C).t(8).has(len('Picture from Paint'), len('Picture from Photos')).check(46, 2, 192 << 16 | 120))
def readme(): return Sc().app('file').t(20).key(DOWN, 0, 3).key(DOWN, 0, 3).key(DOWN, 0, 3).key(DOWN, 0, 3).ctrl(C).t(4)
case('a file copied in Files is its name in a text, and a file in the history', readme().check(46, 0, 2).check(47, 0, 2).app('note').ctrl(V).typ('!').all().clip('README.txt!'))
case('a file taken from the history is pasted as a file', readme().app('note').typ('x').ctrl(97).ctrl(120).t(6).app('file').t(6).hist().key(DOWN).key(ENTER).t(8).check(46, 0, 2))
SIGNIN = int(re.search(r'^const SP_SIGNIN (\d+)', open('build/setmap.p').read(), re.M).group(1))
pw = three().app('settings')
pw.c += [f'o {SIGNIN}'] + ['T'] * 30
case('a password is not in it', pw.click(*mid(where(pw.c, 3 << 12 | 84))).typ('secret').ctrl(97).ctrl(99).ctrl(120).t(6).has(3, 2, 1))

pre = [a for a in sys.argv[1:] if a[0] != '-']
if pre:
    s = three().typ('The quick brown fox jumps over the lazy dog and goes home to have some tea and a biscuit.').ctrl(97).ctrl(120).t(4)
    s.hist().key(DOWN).ctrl(112).t(6).shot().run(pre[0] + 'clips')
    Sc().app('note').hist().shot().run(pre[0] + 'noclips')
    sys.exit()
def run(c):
    if c[1] is None: return 1, 'it is not there'
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(shot.login() + c[1].c) + '\n').encode(), capture_output=True)
    return p.returncode, p.stderr.decode().strip()
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as ex:
    for (name, _), (rc, err) in zip(CASES, ex.map(run, CASES)):
        print(('PASS ' if rc == 0 else 'FAIL ') + name + ('' if rc == 0 else '  exit %d: %s' % (rc, err)), flush=True)
        fails += rc != 0
print('%d of %d failed' % (fails, len(CASES)) if fails else 'all %d passed' % len(CASES))
sys.exit(fails != 0)
