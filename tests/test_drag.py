#!/usr/bin/env python3
"""What is copied from one app into another (docs/APPS.md, "Copy and paste"), in the simulator: text with its looks and the choice after
pasting, pictures in a document and in its file, and the same with the mouse: chosen with the held button, dragged to another window
(shell/carry.p), or pasted with the middle button.   Run: python3 tests/test_drag.py [--built] [OUT_PREFIX for pictures]"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
import shot
if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
DATA = open('build/assets.bin', 'rb').read()
CTRL, SHIFT = 4, 8
def drag(s, a, b, let=True, stops=6):
    (x0, y0), (x1, y1) = a, b
    s.c += ['R', f'M {x0} {y0}', 'T', 'R', f'D {x0} {y0}', 'T', 'R']
    for i in range(1, stops + 1): s.c += [f'M {x0 + (x1 - x0) * i // stops} {y0 + (y1 - y0) * i // stops}', 'T', 'R']
    if let: s.c += [f'U {x1} {y1}', 'T', 'R'] + ['T'] * 8 + ['R']
    return s
def middle(s, x, y): s.c += ['R', f'M {x} {y}', 'T', 'R', f'm {x} {y}', 'T', 'R'] + ['T'] * 14 + ['R']; return s
def clip(s, text):
    b = text.encode(); s.check(40, 0, len(b))
    for i, c in enumerate(b): s.check(41, i, c)
    return s
Sc.carry, Sc.middle, Sc.clip = drag, middle, clip
Sc.ctrl = lambda s, k, h=3: s.key(ord(k), CTRL, h)
Sc.half = lambda s, k: s.key(k, 1, 20).key(27, 0, 8)
Sc.cell = lambda s, win, k, v: s.check(11, win * 128 + k, v)
LEN, LOOK, PICS, ASKS = 0, 7, 12, 13          # wri_mirror in pkg/writer/wri4_ui.p
LEFT, RIGHT, HOME, END = 200, 201, 208, 214
PLAIN, BOLD = 1 | 12 << 4, 0x1000
CASES = []
def case(name, s): CASES.append((name, s))

# ---------------------------------------------------------------- text with its looks, in Writer (window 2)
def styled(): return Sc().app('writer').t(20).ctrl('b').typ('Bold').key(HOME, SHIFT).ctrl('c', 6).key(END).key(13).typ('x ').t(4)
def plain(s): return s.key(LEFT, SHIFT).cell(2, LOOK, PLAIN).key(RIGHT)
case('copying in Writer puts Rich Text beside the text', styled().clip('Bold').check(46, 0, 0))
case('pasted it keeps its look, and there is a choice', styled().ctrl('v').cell(2, LOOK, PLAIN | BOLD).cell(2, ASKS, 3))
case('Ctrl+T: the look of the text around it', plain(styled().ctrl('v').ctrl('t')).cell(2, ASKS, 0))
case('Ctrl+M: this document\'s face and size, still bold', styled().ctrl('v').ctrl('m').cell(2, LOOK, PLAIN | BOLD))
case('and the choice goes with the next key, which is typed', styled().ctrl('v').typ('k').cell(2, ASKS, 0).cell(2, LEN, len('Bold\nx Boldk\n')))
case('one Undo takes the paste back, choice and all', styled().ctrl('v').ctrl('t').ctrl('z').cell(2, LEN, len('Bold\nx \n')))
case('Shift+Enter in the Paste History pastes the text alone', plain(styled().key(118, 1, 12).key(13, SHIFT).t(6)).cell(2, ASKS, 0))
case('the Paste History brings the looks back', styled().key(118, 1, 12).key(13).t(8).cell(2, LOOK, PLAIN | BOLD).cell(2, ASKS, 3))
case('text from an app without looks is pasted as it is there', Sc().app('note').typ('abc').ctrl('a').ctrl('c').t(6).app('writer').t(20).ctrl('b').typ('B').ctrl('v').cell(3, LOOK, PLAIN | BOLD).cell(3, LEN, 5).cell(3, ASKS, 0))
case('styled text in Notes is its letters', styled().app('note').ctrl('v').ctrl('a').ctrl('c').clip('Bold'))

# ---------------------------------------------------------------- pictures in a document
def photo(): return Sc().app('phot').t(20).key(RIGHT, 0, 4).ctrl('c', 6).app('writer').t(20).typ('ab')
case('a picture pasted into Writer is one letter of the text', photo().ctrl('v', 6).cell(3, LEN, 4).cell(3, PICS, 1).typ('c').cell(3, LEN, 5))
case('the same picture twice is kept once', photo().ctrl('v', 6).ctrl('v', 6).cell(3, LEN, 5).cell(3, PICS, 1))
case('copied alone it is a picture again', photo().ctrl('v', 6).typ('z').ctrl('a').ctrl('c', 6).check(46, 0, 0).key(HOME).key(RIGHT).key(RIGHT).key(RIGHT, SHIFT).ctrl('c', 8).check(46, 0, 1).check(46, 2, 192 << 16 | 120))
case('text with a picture in it, copied and pasted here, brings the picture', photo().ctrl('v', 6).ctrl('a').ctrl('c', 6).key(END).ctrl('v', 6).cell(3, LEN, 7))
case('saved and opened again it is there', photo().ctrl('v', 6).typ('c').ctrl('s').typ('aaa').key(13).t(6).ctrl('n').cell(3, LEN, 1).cell(3, PICS, 0).ctrl('o').key(13).t(6).cell(3, LEN, 5).cell(3, PICS, 1))

# ---------------------------------------------------------------- with the mouse. The left app is window 2, Writer at the right window 3
def pair(name): return Sc().app(name).t(20).half(LEFT).app('writer').t(20).half(RIGHT)
PHOTO, LINE, BELOW = (330, 250), (1250, 323), (1250, 560)
case('a picture dragged out of Photos into the text of Writer', pair('phot').typ('Garden party').carry(PHOTO, LINE).cell(3, PICS, 1).cell(3, LEN, 14))
case('below the text it gets a line of its own', pair('phot').typ('Garden party').carry(PHOTO, BELOW).cell(3, PICS, 1).cell(3, LEN, 15))
case('Escape lets go of it', pair('phot').typ('Garden party').carry(PHOTO, BELOW, let=False).key(27, 0, 2).carry(BELOW, BELOW, stops=1).cell(3, PICS, 0).cell(3, LEN, 13))
case('let go on its own window nothing happens', pair('phot').typ('ab').carry(PHOTO, (600, 700)).cell(3, LEN, 3))
case('a press that does not move still chooses the picture', pair('phot').typ('ab').click(330, 250).cell(3, PICS, 0))
def two(): return Sc().app('note').t(20).half(LEFT).app('writer').t(20).half(RIGHT).typ('Garden party').t(3)
case('the held button chooses text in Writer', two().carry((1133, 323), (1420, 323)).ctrl('c', 6).clip('Garden party'))
case('what is chosen in Writer is dragged into Notes', two().carry((1133, 323), (1420, 323)).carry((1180, 323), (500, 300)).typ('!').ctrl('a').ctrl('c', 6).clip('Garden party!'))
case('a press on what is chosen puts the caret there', two().carry((1133, 323), (1420, 323)).click(1180, 323).typ('_').cell(3, LEN, 14))
def note(): return Sc().app('writer').t(20).half(RIGHT).app('note').t(20).half(LEFT).typ('alpha beta').key(13).typ('second').t(3)
case('the held button chooses text in Notes, over lines', note().carry((298, 206), (460, 234)).ctrl('c', 6).clip('alpha beta\nsecond'))
case('and it is dragged into Writer', note().carry((298, 206), (460, 234)).carry((330, 206), LINE).cell(2, LEN, 18))
case('the same in the Editor', Sc().app('editor').t(20).half(LEFT).typ('one two').key(13).typ('three').t(3).carry((60, 190), (700, 212)).ctrl('c', 6).clip('one two\nthree'))
case('the middle button pastes what is chosen, as on Linux', note().carry((298, 206), (460, 206)).middle(*LINE).cell(2, LEN, 11).check(8, 0, 2))
case('with nothing chosen it pastes what was copied last', note().carry((298, 206), (460, 206)).ctrl('c', 6).click(600, 600).middle(*LINE).cell(2, LEN, 11))
case('a file dragged out of Files into Notes is its name', Sc().app('files').t(20).half(LEFT).app('note').t(20).half(RIGHT).carry((400, 462), (1500, 300)).ctrl('a').ctrl('c', 6).clip('README.txt'))
case('a picture dragged into a folder becomes a file there', Sc().app('files').t(20).half(LEFT).app('phot').t(20).half(RIGHT).carry((1290, 250), (600, 700)).t(8).check(8, 0, 2).key(203).key(203).key(203).key(203).ctrl('c', 6).clip('Picture.png'))

pre = [a for a in sys.argv[1:] if a[0] != '-']
if pre:
    s = pair('phot').typ('Garden party, Saturday 9 January').key(13).typ('We open the gate at noon.').t(3).carry(PHOTO, BELOW, let=False).t(8).shot()
    s.run(pre[0] + 'drag'); styled().ctrl('v').t(8).shot().run(pre[0] + 'paste'); sys.exit()
def run(c):
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + c[1].c) + '\n').encode(), capture_output=True)
    cmds = shot.login() + c[1].c
    return p.returncode, ' '.join(repr(cmds[int(l[1:]) - 1]) for l in p.stderr.decode(errors='replace').split('\n') if l[:1] == 'F' and l[1:].strip().isdigit())
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as ex:
    for (name, _), (rc, err) in zip(CASES, ex.map(run, CASES)):
        print(('PASS ' if rc == 0 else 'FAIL ') + name + ('' if rc == 0 else '  exit %d: %s' % (rc, err)), flush=True); fails += rc != 0
print('%d of %d failed' % (fails, len(CASES)) if fails else 'all %d passed' % len(CASES)); sys.exit(1 if fails else 0)
