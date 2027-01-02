#!/usr/bin/env python3
"""The emoji keyboard (shell/emoji.p, Super and full stop), and letters with marks, the euro and emoji in the apps (apps/line.p, boot/gfx.p),
in the simulator. Run: python3 tests/test_emoji.py [--built]   pictures: python3 tests/test_emoji.py PREFIX"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import Sc, where, mid
import mkemoji, shot

if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
SUPER, CTRL, SHIFT = 1, 4, 8
LEFT, RIGHT, UP, DOWN, HOME, END, ENTER, ESC, TAB = 200, 201, 202, 203, 208, 214, 13, 27, 9
LETTER = 1 << 24                # a key that is a letter by its number (LN_CHAR)
CELL, GROUP, OVER = 3300, 3400, 3413
ASSETS = open('build/assets.bin', 'rb').read()
CASES = []
def case(name, s): CASES.append((name, s))
Sc.ctrl = lambda s, k, more=0: s.key(k, CTRL | more)
Sc.board = lambda s: s.key(ord('.'), SUPER, 12)
Sc.all = lambda s: s.ctrl(97).ctrl(99)
Sc.press = lambda s, no: s.click(*mid(where(s.c, no)))
def say(s, text):
    for ch in text: s.key(ord(ch) if ord(ch) < 128 else LETTER | ord(ch), 0, 1)
    return s
Sc.say = say
def clip(s, text):
    b = text.encode(); s.check(40, 0, len(b))
    for i, c in enumerate(b): s.check(41, i, c)
    return s
Sc.clip = clip

emo = mkemoji.read()
assert len(emo) > 1000 and len({e[0] for e in emo}) == len(emo), 'assets/emoji.bin: more than a thousand, none twice'
note = lambda: Sc().app('note')
case('Enter types the first one, and the keyboard stays open', note().board().key(ENTER).key(ENTER).key(ESC).all().clip('😀😀'))
case('and so does the other Enter', note().board().key(10).key(ESC).all().clip('😀'))
case('the arrows choose another', note().board().key(RIGHT).key(DOWN).key(ENTER).key(ESC).all().clip(chr(emo[10][0])))
case('a press types one', note().board().press(CELL + 2).key(ESC).all().clip(chr(emo[2][0])))
case('it is found by its name', note().board().typ('birthday').key(ENTER).key(ESC).all().clip('🎂'))
case('and by another word, and by two', note().board().typ('red heart').key(ENTER).key(ESC).all().clip('❤'))
case('the pound and the euro are on it', note().board().typ('pound').key(ENTER).ctrl(97).typ('euro').key(ENTER).key(ESC).all().clip('£€'))
case('letters with marks are on it', note().board().typ('small e with acute').key(ENTER).key(ESC).all().clip('é'))
case('a group is opened with the mouse, and the letters are the last one', note().board().press(GROUP + 9).key(ENTER).key(ESC).all().clip('£'))
case('the ones used lately come first the next time', note().board().typ('guitar').key(ENTER).key(ESC).board().key(ENTER).key(ESC).all().clip('🎸🎸'))
case('it goes where the caret is, not to the end', note().typ('ab').key(LEFT).board().key(ENTER).key(ESC).typ('c').all().clip('a😀cb'))
case('into the search of Start', Sc().key(255, 0, 14).board().key(ENTER).key(ESC).all().clip('😀'))
case('over to the clipboard history and back', note().typ('x').ctrl(97).ctrl(120).t(6).board().press(OVER).key(ENTER).all().clip('x'))
case('nothing is found: Enter types nothing', note().board().typ('qqqq').key(ENTER).key(ESC).typ('a').all().clip('a'))

# every line of text takes them, goes over them as one letter, and takes them out as one
TEXT = 'aé€😀b'
def line(name, s):
    case(name + ': é, €, an emoji', s().say(TEXT).all().clip(TEXT))
    case(name + ': Left and Backspace take a whole letter', s().say(TEXT).key(LEFT).key(8).key(8).typ('-').all().clip('aé-b'))
line('Start', lambda: Sc().key(255, 0, 14))
for app in ('note', 'sticky', 'calen', 'settings', 'contacts', 'dictionary', 'reminders', 'term', 'edit'): line(app, lambda app=app: Sc().app(app))
line('Files: search', lambda: Sc().app('files').ctrl(102))
line('Slides: the title', lambda: Sc().app('slides').key(ENTER))
case('Sheets: a cell', Sc().app('sheets').say(TEXT).all().clip(TEXT))
case('Sheets: a cell that begins with an emoji', Sc().app('sheets').say('😀b').all().clip('😀b'))
case('Writer: é, € and £, and no emoji, which it has no room for', Sc().app('writer').say('aé€😀£').all().clip('aé€£'))
case('Writer: pasted and copied again', note().say('é€“x”').all().app('writer').ctrl(118).typ('!').all().clip('é€“x”!'))
case('Editor: up and down keep the place beside an emoji', Sc().app('edit').say('😀😀x').key(ENTER).typ('abcdef').key(HOME).key(RIGHT).key(RIGHT).key(RIGHT).key(RIGHT).key(UP).typ('-').all().clip('😀😀-x\nabcdef'))
case('Notes: a long line of emoji is broken between them', note().say('😀' * 60).key(UP).typ('a').key(8).all().clip('😀' * 60))

pre = [a for a in sys.argv[1:] if a[0] != '-']
if pre:
    T = 'Café £5 or 7€, naïve Šárka 😀🎉❤ ok – “yes”'
    note().say(T).board().t(6).shot().typ('cake').t(3).shot().run(pre[0] + 'emoji')
    for app in ('edit', 'term', 'sheets', 'writer'): Sc().app(app).say(T).key(ENTER).shot().run(pre[0] + app)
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
