#!/usr/bin/env python3
"""The line of text every app and the desktop type into (apps/line.p), in the simulator: Ctrl+A, C, X and V, the caret, Shift with the
arrows, in every app that has one; what a password field never gives; what the Terminal said, selected and copied.
Run: python3 tests/test_line.py            pictures of some of it: python3 tests/test_line.py PREFIX"""
import os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import Sc, where, mid
import shot

subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
CTRL, SHIFT = 4, 8
LEFT, RIGHT, UP, HOME, END = 200, 201, 202, 208, 214
A, C, V, X = 97, 99, 118, 120
ASSETS = open('build/assets.bin', 'rb').read()

def clip(s, text):
    """the clipboard holds exactly this"""
    b = text.encode()
    s.check(40, 0, len(b))
    for i, c in enumerate(b): s.check(41, i, c)
    return s
Sc.clip = clip
Sc.ctrl = lambda s, k, more=0: s.key(k, CTRL | more)

CASES = []
def case(name, s): CASES.append((name, s))

def line(name, s, text='hello', cap=True):
    """s has brought the keys to an empty line: it takes, selects, cuts, pastes and changes text in the middle"""
    s.typ(text).ctrl(A).ctrl(X).clip(text)
    s.ctrl(V).ctrl(V).ctrl(A).ctrl(C).clip(text * 2)
    # the last letter is selected and replaced; then one goes in at the start
    s.key(END).key(LEFT, SHIFT).ctrl(X).clip(text[-1]).key(HOME).typ('7').ctrl(A).ctrl(C).clip('7' + (text * 2)[:-1])
    case(name, s)

line('the search in Start', Sc().key(255, 0, 14))
line('Terminal: the command line', Sc().app('term'))
line('Editor: Find', Sc().app('edit').ctrl(102))
line('Editor: the text', Sc().app('edit'))
line('Notes', Sc().app('note'))
line('Sticky Notes', Sc().app('sticky'))
line('Calendar: a new appointment', Sc().app('calen'))
line('Files: search', Sc().app('files').ctrl(102))
line('Settings: search', Sc().app('settings'))
line('Contacts: search', Sc().app('contacts'))
line('Dictionary: search', Sc().app('dictionary'))
line('Reminders: a new one', Sc().app('reminders'))
line('Slides: the title', Sc().app('slides').key(13))
line('Writer: the text', Sc().app('writer'))
line('Sheets: a cell', Sc().app('sheets').typ('a').key(8))

case('a new line in Notes, and Up with Shift selects back over it', Sc().app('note').typ('ab').key(13).typ('cd').key(UP, SHIFT).ctrl(C).clip('\ncd'))
case('what is pasted into one line is one line', Sc().app('note').typ('ab').key(13).typ('cd').ctrl(A).ctrl(C).key(255, 0, 14).ctrl(V).ctrl(A).ctrl(C).clip('ab cd'))
case('Ctrl with Left and Backspace goes by words', Sc().key(255, 0, 14).typ('one two three').ctrl(LEFT).key(8, CTRL).ctrl(A).ctrl(C).clip('one three'))
case('Delete takes the letter after the caret', Sc().key(255, 0, 14).typ('abc').key(HOME).key(127).ctrl(A).ctrl(C).clip('bc'))
case('Calculator: Ctrl+C copies the number, Ctrl+V types one', Sc().app('calc').typ('12').ctrl(C).clip('12').typ('+').ctrl(V).typ('=').ctrl(C).clip('24'))
# a password is pasted and never copied: what was on the clipboard stays
SIGNIN = int(re.search(r'^const SP_SIGNIN (\d+)', open('build/setmap.p').read(), re.M).group(1))
pw = Sc().app('note').typ('kept').ctrl(A).ctrl(C)
pw.app('settings').c += [f'o {SIGNIN}'] + ['T'] * 30
pw.click(*mid(where(pw.c, 3 << 12 | 84))).typ('secret').ctrl(A).ctrl(C).ctrl(X).clip('kept')
# the cells of Settings: 3 is how long what is typed in the first field is
case('the password of Settings cannot be copied or cut', pw.check(11, 3 * 128 + 3, 6))
case('Terminal: Ctrl+A with nothing typed takes what it said', Sc().app('term').typ('clear').key(13).typ('echo one').key(13).typ('echo two').key(13).ctrl(A).ctrl(C)
     .clip('echo one\none\necho two\ntwo'))

# with the mouse: across what the Terminal said, and into the line of a field
t = Sc().app('term').typ('clear').key(13).typ('echo abcdef').key(13)
t.c += ['R']      # drawn, so that the pointer finds the lines
case('Terminal: dragged over with the mouse', t.drag(178, 217, 205, 217).ctrl(C).clip('abc'))
n = Sc().app('files').ctrl(102).typ('abcdef')
case('a press puts the caret between two letters', n.click(1005, 179).typ('-').ctrl(A).ctrl(C).clip('abc-def'))

def run(c):
    lines = shot.login() + c[1].c
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(lines) + '\n').encode(), capture_output=True)
    return p.returncode, p.stderr.decode().strip()
if len(sys.argv) > 1:
    Sc().app('note').typ('The quick brown fox').key(13).typ('jumps over').key(LEFT, CTRL | SHIFT).shot().run(sys.argv[1] + 'note')
    Sc().app('term').typ('ls').key(13).ctrl(A).shot().key(LEFT).typ('echo hello').key(LEFT, CTRL | SHIFT).shot().run(sys.argv[1] + 'term')
    Sc().key(255, 0, 14).typ('weather').key(LEFT, SHIFT).key(LEFT, SHIFT).shot().run(sys.argv[1] + 'start')
    Sc().app('slides').key(13).typ('A new title').key(LEFT, CTRL | SHIFT).shot().run(sys.argv[1] + 'slides')
    Sc().app('files').ctrl(102).typ('read').ctrl(A).shot().run(sys.argv[1] + 'files')
    sys.exit()
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as ex:
    for (name, _), (rc, err) in zip(CASES, ex.map(run, CASES)):
        print(('PASS ' if rc == 0 else 'FAIL ') + name + ('' if rc == 0 else '  exit %d: %s' % (rc, err)), flush=True)
        fails += rc != 0
print('%d of %d failed' % (fails, len(CASES)) if fails else 'all %d passed' % len(CASES))
sys.exit(fails != 0)
