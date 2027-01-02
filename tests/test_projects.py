#!/usr/bin/env python3
"""The shell of the mode Project (pkg/modeai, docs/MODES.md), checked in the simulator by what it leaves in the user's folders: words become
a project with its plan, tasks are lines of notes that a tick changes and nothing else, a folder from elsewhere becomes a project and comes
off the list again with nothing in it touched, an answer of VEGA's is kept as a note, and every control of every page says what it does.
Run: tests/test_projects.py (builds the simulator)."""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True, stdin=subprocess.DEVNULL).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
ROOT = '/home/neo/Projects'
ENTER, ESC, SPACE = 13, 27, 32
def T(n=3): return ['T'] * n + ['R']
def key(c, m=0, n=2): return [f'K {c} {m}'] + T(n)
def typ(s): return sum((key(ord(c), 0, 1) for c in s), [])
def click(x, y, n=3): return [f'M {x} {y}', f'D {x} {y}', 'R', f'U {x} {y}'] + T(n)
def view(v): return [f'E 39 23 {v}']          # 0 home, 1 plant, 2 board, 3 branch
GO = key(SPACE, 1) + key(52) + T(25)
MODE = lambda m: [f'E 39 10 {m}']
def fnv(b):
    h = 0xcbf29ce484222325
    for c in b: h = (h ^ c) * 0x100000001b3 & (1 << 64) - 1
    return '%016x' % h
def run(steps):
    """(the checks held, what the user's folders hold afterwards as {path: (size, sum) or None for a folder}, the controls without words)"""
    p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(shot.login() + ['R'] + steps + ['I']) + '\n').encode(), capture_output=True)
    tree, mute = {}, []
    for l in p.stderr.decode().split('\n'):
        if l.startswith('D /'): tree[l[2:]] = None
        if l.startswith('F /'):
            path, size, h = l[2:].rsplit(' ', 2); tree[path] = (int(size), h)
        if l.startswith('J '): mute.append(int(l[2:]) & 4095)
        # outside the kernel a program's numbers end at 998 (apps/prog.p)
        if len(l) == 25 and int(l.split()[0]) >> 12 >= 2 and int(l.split()[0]) & 4095 > 998: mute.append(int(l.split()[0]) & 4095)
    return p.returncode == 0, tree, mute
def holds(tree, path, text):
    b = text.encode(); return tree.get(ROOT + '/' + path) == (len(b), fnv(b))
def todo(*lines): return ''.join('- [%s] %s\n' % (('x', l[1:]) if l[0] == '!' else (' ', l)) for l in lines)

# where things are on a screen of 1920 x 1080
PLANT, BOARD, ASKTASK, ASKFIELD = (1275, 98), (1373, 98), (1335, 1026), (800, 1026)
FOLDER_CARD, USE, LAST = (452, 562), (1166, 833), (190, 939)
NEXT = lambda i: (1471, 143 + 52 * i)
BRANCH = lambda i: (160, 331 + 34 * i)
garden = GO + typ('Make me a weather app for the garden') + key(ENTER) + T(4)
W = 'Weather app for the garden/'
LOOK, WORDS, BUILD = ('Draw how it should look', 'Choose the colours'), ('Write what it says',), ('Make the first version', 'Try it yourself', 'Let somebody else try it')
def plan(t, look=LOOK): return holds(t, W + 'Look/Tasks.txt', todo(*look)) and holds(t, W + 'Words/Tasks.txt', todo(*WORDS)) and holds(t, W + 'Build/Tasks.txt', todo(*BUILD))
fresh = run(T())[1]
def docs(t): return {k: v for k, v in t.items() if k.startswith('/home/neo/Documents')}

cases = {
 'it opens on its home page and makes nothing by itself': (GO + T(40) + MODE(3) + view(0), lambda t: t == fresh),
 'words become a folder, a first note and a plan': (garden + view(1), lambda t: holds(t, W + 'About.txt', 'Make me a weather app for the garden\n') and plan(t)),
 'a kind that is pressed counts for more than the words': (GO + typ('a letter to the sea') + click(718, 334) + key(ENTER) + T(4),
    lambda t: ROOT + '/Letter to the sea/Build' in t and ROOT + '/Letter to the sea/Draft' not in t),
 'words that say nothing of a kind make a project without a plan': (GO + typ('Holiday') + key(ENTER) + T(4) + view(1),
    lambda t: {k for k in t if k.startswith(ROOT + '/')} == {ROOT + '/Holiday', ROOT + '/Holiday/About.txt'}),
 'two of the same name get a number': (GO + (typ('Holiday') + key(ENTER) + T(4) + key(ESC)) * 2, lambda t: ROOT + '/Holiday 2/About.txt' in t),
 'a tick changes its own line and nothing else': (garden + click(*NEXT(1)), lambda t: plan(t, (LOOK[0], '!' + LOOK[1]))),
 'and comes off again on the board': (garden + click(*NEXT(0)) + click(*BOARD) + view(2) + click(400, 240), lambda t: plan(t)),
 'what is written below becomes a task of the project': (garden + click(*ASKFIELD) + typ('Ring the shop') + click(*ASKTASK) + typ('Pay') + click(*ASKTASK),
    lambda t: holds(t, W + 'Tasks.txt', todo('Ring the shop', 'Pay')) and plan(t)),
 'and of the branch that is open': (garden + click(*BRANCH(1)) + view(3) + typ('Ask Mum') + key(ENTER), lambda t: holds(t, W + 'Words/Tasks.txt', todo(WORDS[0], 'Ask Mum'))),
 'a new branch is a new folder': (garden + click(190, 891) + typ('Sensors') + key(ENTER) + T(4), lambda t: W + 'Sensors' in str(t) and t[ROOT + '/' + W + 'Sensors'] is None),
 'a new note opens on the desktop, where one goes with it': (garden + click(*BRANCH(0)) + click(300, 942) + T(20) + MODE(0), lambda t: ROOT + '/' + W + 'Look/Note.txt' in t),
 'a line of a note is a task, and its tick is written into that note': (garden + click(*BRANCH(0)) + click(300, 942) + T(20) + typ('The numbers first.') + key(10)
    + typ('- [ ] Ask Mum') + key(115, 4) + T(8) + GO + view(3) + click(582, 298), lambda t: holds(t, W + 'Look/Note.txt', 'The numbers first.\n- [x] Ask Mum\n') and plan(t)),
 'a folder from elsewhere becomes a project, and nothing in it changes': (GO + click(*FOLDER_CARD) + click(900, 379) + click(*USE) + T(6) + view(1),
    lambda t: holds(t, 'Folders.txt', '/home/neo/Documents\n') and docs(t) == docs(fresh)),
 'it comes off the list, and the folder stays': (GO + click(*FOLDER_CARD) + click(900, 379) + click(*USE) + T(6) + click(*LAST) + view(0),
    lambda t: holds(t, 'Folders.txt', '') and docs(t) == docs(fresh)),
 "VEGA's answer is kept as a note": (garden + click(*ASKFIELD) + typ('hello') + key(ENTER) + T(40) + click(460, 955), lambda t: ROOT + '/' + W + 'Note.txt' in t),
 'Esc goes back a step at a time': (garden + click(*BRANCH(0)) + view(3) + key(ESC) + view(1) + key(ESC) + view(0) + key(ESC) + view(0) + MODE(3), lambda t: True),
 'its fields select, copy and paste': (GO + typ('Holi') + key(97, 4) + key(99, 4) + key(201) + key(118, 4) + key(ENTER) + T(4), lambda t: holds(t, 'HoliHoli/About.txt', 'HoliHoli\n')),
 'it is kept ready with what was typed': (garden + key(ESC) + typ('Holi') + click(1818, 34) + T(20) + MODE(0) + GO + typ('day') + key(ENTER) + T(4), lambda t: holds(t, 'Holiday/About.txt', 'Holiday\n')),
}
words = ['L', 'j']
pages = {
 'home': garden + key(ESC), 'the list of folders': GO + click(*FOLDER_CARD) + click(900, 379), 'the plant': garden, 'a leaf': garden + click(669, 501),
 'the board': garden + click(*BOARD), 'a branch': garden + click(*BRANCH(0)), 'an answer': garden + click(*ASKFIELD) + typ('hello') + key(ENTER) + T(40),
}
fails = 0
def say(ok, what, more=''):
    global fails
    fails += not ok
    print(('PASS ' if ok else 'FAIL ') + what + ('' if ok else more), flush=True)
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for (name, (_, good)), (ok, tree, _) in zip(cases.items(), pool.map(lambda c: run(c[0]), cases.values())):
        good = good(tree); say(ok and good, name, '  ' + ('a check failed' if not ok else str([k for k in tree if k.startswith(ROOT)])))
    for name, (ok, _, mute) in zip(pages, pool.map(lambda s: run(s + words), pages.values())):
        say(ok and not mute, 'every control says what it does: ' + name, '  ' + str(mute))
sys.exit(1 if fails else 0)
