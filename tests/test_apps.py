#!/usr/bin/env python3
"""App tests: drive the real shell (build/neos-sim) through Start, keys and clicks and check app state with the simulator's E checks.
   E 6 win used | E 11 cell value (per-window app state, cell = window * 128 + k) | E 12 inode size | E 13 setting value
Run: python3 tests/test_apps.py  (builds the simulator first)"""
import os, subprocess, sys, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import NEW, Sc
import shot

subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
S = open('apps/strings.txt').read()
def string(key):
    return re.search(r'^%s\|(.*)$' % key, S, re.M).group(1).replace('\\n', '\n')
fails = 0
def run(name, sc):
    global fails
    lines = shot.login() + sc.c
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(lines) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip() + f' (exit {p.returncode})'))
    if not ok: fails += 1

# window ids: Getting Started is 1, the first app opened is 2, the next 3 ...
# inodes: root 1, home 2, neo 3, Documents 4, Pictures 5, Desktop 6, Downloads 7, etc 8, system 9, welcome.txt 10 ... images 18-21, typefaces 22-36, first new file NEW

s = Sc().app('calc').t(10)
for ch in '12*3.5+7=': s.key(ord(ch), 0, 1)
s.check(11, 2 * 128 + 1, 490000).check(11, 2 * 128 + 6, 0)
for ch in 'c1/0=': s.key(ord(ch), 0, 1)
s.check(11, 2 * 128 + 6, 2)
run('calculator: 12*3.5+7 = 49, divide by zero is an error', s)

s = Sc().app('calc').t(10)
for ch in '9999999999*9999999999=': s.key(ord(ch), 0, 1)
run('calculator: overflow does not trap', s)

s = Sc().app('term').t(8)
for c in ['echo hi > t.txt', 'mkdir d', 'cp t.txt d', 'cd d', 'ls', 'cd ..', 'rm t.txt', 'echo more >> d/t.txt']:
    s.typ(c, 1).key(13, 0, 2)
s.check(12, NEW + 2, 8)      # d/t.txt (a copy of t.txt) got 'more' on a line of its own: 2 + 1 + 5
run('terminal: echo, mkdir, cp, cd, rm', s)

s = Sc().app('term').t(8)
for c in ['echo hi > t.txt', 'calc (12.5+7.5)*3/4', 'nosuchcommand', 'history', 'ps', 'tree', 'free', 'help']:
    s.typ(c, 1).key(13, 0, 2)
s.check(12, NEW, 2).check(11, 2 * 128 + 4, 8)      # 2-byte file; 8 commands in the history
run('terminal: files, calc, errors, history', s)

# the window of a terminal (apps/termwin.p): cell 40 two parts, 41 the one with the keys, 43 the page of styles; the right part's own cells are
# 64 further on. The file of styles is a new inode after its folder, Interface
def hit(s, n): s.c += ['R', f'h {n}', 'T', 'g 2', 'T', 'g 3'] + ['T', 'R'] * 6; return s
W2 = 2 * 128
s = Sc().app('term').t(8).typ('echo a', 1).key(13, 0, 2).key(100, 12, 6).check(11, W2 + 40, 1).check(11, W2 + 41, 1)
s.typ('cd Documents', 1).key(13, 0, 2).typ('echo one > r.txt', 1).key(13, 0, 2).check(11, W2 + 64, 4).check(11, W2, 3).check(12, NEW, 3)
s.key(203, 1, 2).key(203, 2, 2)
run('terminal: a split window has two terminals, each in a folder of its own', s)
s = Sc().app('term').t(8)
for c in ['clear', 'ls']: s.typ(c, 1).key(13, 0, 2)
s.check(11, W2 + 2, 2).key(100, 12, 6); s.c += ['T', 'R'] * 3; s.check(11, W2 + 2, 3)
run('terminal: split, a listing that was wider than its half is broken into two lines', s)
def styles(**kw):
    """what the file of styles says, as long as no style of one's own is made"""
    v = dict(style=0, classic=0, text_size=1, see_through=0, cursor=0, cursor_classic=1); v.update(kw)
    return len(''.join('%s = %d\n' % k for k in v.items()))
s = Sc().app('term').t(8); hit(s, 3196); s.check(11, W2 + 43, 1)
hit(s, 21); hit(s, 30 + 6); s.t(20).check(12, NEW + 1, styles(classic=1, style=6)).key(27, 0, 3).check(11, W2 + 43, 0)
run('terminal: classic view and a style are chosen on the page of styles and kept in a file', s)
# a file written by hand is read: the ground has the colour of the style, and a line that says nothing changes nothing
s = Sc().app('term').t(8)
for c in ['mkdir Interface', 'echo a > Interface/terminal.txt', 'echo nonsense >> Interface/terminal.txt', 'echo classic = 1 >> Interface/terminal.txt',
          'echo style = 99 >> Interface/terminal.txt', 'echo style = 8 >> Interface/terminal.txt', 'echo own1_background = 0x123456 >> Interface/terminal.txt']: s.typ(c, 1).key(13, 0, 2)
s.t(20); s.c += ['T', 'R'] * 4; s.shot()
p = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode(), capture_output=True)
w, h = map(int, p.stdout.split(b'\n', 3)[1].split()); px = p.stdout[-3 * w * h:]; n = sum(abs(px[i] - 0x12) < 5 and abs(px[i + 1] - 0x34) < 5 and abs(px[i + 2] - 0x56) < 5 for i in range(0, len(px), 3))
print(('PASS ' if p.returncode == 0 and n > 200000 else 'FAIL ') + "terminal: a file of styles written by hand gives the window its colour (%d points)" % n); fails += n <= 200000

# cell 2 of a terminal: how many lines it holds, cell 3: how many lines it is scrolled back
s = Sc().app('term').t(8)
for c in ['clear', 'help pwd']: s.typ(c, 1).key(13, 0, 2)
s.check(11, 2 * 128 + 2, 3)      # the command, how it is written, what it does
for c in ['clear', 'ls nosuch']: s.typ(c, 1).key(13, 0, 2)
s.check(11, 2 * 128 + 2, 2)
s.typ('help all', 1).key(13, 0, 2).key(212, 2 << 8, 3).check(11, 2 * 128 + 3, 6).key(213, 1 << 8, 3).check(11, 2 * 128 + 3, 3)
for _ in range(9): s.key(212, 20 << 8, 3)
s.key(213, 20 << 8, 3).key(213, 20 << 8, 3).check(11, 2 * 128 + 3, 0)
run('terminal: help for one command, the wheel goes back through what was said and stops at both ends', s)
s = Sc().app('term').t(8)
for c in ['mkdir a-folder-with-a-very-long-name', 'cd a-folder-with-a-very-long-name', 'tree /', 'ls /', 'ls -l /', 'echo ' + 'x' * 115]:
    s.typ(c, 1).key(13, 0, 2)
s.typ('y' * 130, 1).check(11, 2 * 128 + 1, 120).t(5)
run('terminal: a long folder, a whole tree, and lines longer than the window', s)

n = len(string('C_WELCOME'))
s = Sc().app('term').t(8)
for c in ['cd Documents', 'edit welcome.txt']:
    s.typ(c, 1).key(13, 0, 3)
s.t(10).typ('abc', 1).key(115, 4, 3).check(12, 10, n + 3)     # Ctrl+S wrote the 3 typed bytes
run('editor: open from the terminal, type, Ctrl+S saves', s)

# the editor is window 3 here: cell 2 length, 4 mode (3 = asking about unsaved work), 5 unsaved
X = 3 * 128
def editing():
    s = Sc().app('term').t(8)
    for c in ['cd Documents', 'edit welcome.txt']: s.typ(c, 1).key(13, 0, 3)
    return s.t(10)
s = editing().typ('abc', 1).check(11, X + 2, n + 3).key(122, 4, 3).check(11, X + 2, n)
run('editor: Ctrl+Z takes back a typed word in one step', s)
s = editing().key(97, 4).key(99, 4).key(118, 4, 3).check(11, X + 2, n).key(118, 4, 3).check(11, X + 2, 2 * n)
s.key(97, 4).key(120, 4, 3).check(11, X + 2, 0).key(118, 4, 3).check(11, X + 2, 2 * n)
run('editor: select all, copy, cut and paste', s)
s = editing().key(201, 8).key(201, 8).key(201, 8).key(127, 0, 3).check(11, X + 2, n - 3).key(122, 4, 3).check(11, X + 2, n)
run('editor: Shift+arrows select, Delete removes the selection', s)
s = editing().typ('a', 1).key(204, 2, 4).check(6, 3, 1).check(11, X + 4, 3).check(12, 10, n)
s.key(27, 0, 4).check(11, X + 4, 0).check(6, 3, 1).key(204, 2, 4).key(13, 0, 30).check(6, 3, 0).check(12, 10, n + 1)
run('editor: closing unsaved work asks first; Save writes it and closes', s)
s = Sc().app('edit').t(10).typ('abc', 1).key(204, 2, 4).check(11, 2 * 128 + 4, 3).check(6, 2, 1)
run('editor: closing a new unsaved document asks too', s)
s = editing().key(97, 4).key(99, 4).app('term').t(8).key(118, 4, 3)
s.check(11, 2 * 128 + 1, min(120, len(string('C_WELCOME').replace('\n', ''))))
run('clipboard: copied text pastes into the terminal', s)

s = Sc().app('files').t(10)
s.check(11, 2 * 128 + 0, 3)                       # F_DIR = home (inode 3)
s.key(13, 0, 3).check(11, 2 * 128 + 0, 6)         # Enter on the first row (Desktop) goes in
s.key(8, 0, 3).check(11, 2 * 128 + 0, 3)          # Backspace goes up
run('files: open the home folder, Enter goes in, Backspace goes up', s)

# Recycle bin (inode NEW is the first new one). Files window 2: cell 0 folder, 3 rows, 4 mode
W = 2 * 128
def _r(s): s.c.append('R'); return s
Sc.r = _r
s = Sc().app('files').t(10).r().check(11, W + 3, 5).key(127, 0, 5).r().check(11, W + 3, 4)
s.click(255, 421).t(3).r().check(11, W + 0, NEW).r().check(11, W + 3, 1)
s.click(1193, 494).t(3).r().check(11, W + 3, 0)
s.click(235, 193).t(3).r().check(11, W + 3, 5)
run('files: Delete moves to the Recycle bin, Restore puts it back', s)
s = Sc().app('files').t(10).key(127, 0, 5).key(122, 4, 5).r().check(11, W + 3, 5)
run('files: Ctrl+Z takes back a delete', s)
s = Sc().app('files').t(10).key(127, 0, 5).click(985, 778).t(3).r().check(11, W + 3, 5)
run('files: the Undo button takes back a delete', s)
s = Sc().app('files').t(10).key(127, 0, 5).click(255, 421).t(3).key(127, 0, 4).r().check(11, W + 4, 4).r().check(11, W + 3, 1)
s.key(27, 0, 4).r().check(11, W + 3, 1).key(127, 0, 4).key(13, 0, 4).r().check(11, W + 3, 0).r().check(11, W + 4, 0)
run('files: deleting from the bin asks first, then removes for good', s)

s = Sc().app('files').t(10).key(102, 4).typ('WELC').t(3).r().check(11, W + 12, 4).r().check(11, W + 3, 1)
s.key(27, 0, 4).r().check(11, W + 12, 0).r().check(11, W + 3, 5)
run('files: search looks through the folders underneath, ignoring case; Esc ends it', s)
s = Sc().app('files').t(10).click(1000, 178).typ('readme').key(13, 0, 3).key(13, 0, 30).check(6, 3, 1)
run('files: a search result opens from the search field', s)
s = Sc().app('files').t(10).key(116, 4).t(6).check(11, W + 0, 3)
s.key(13, 0, 6).check(11, W + 0, 6).key(49, 4, 6).check(11, W + 0, 3).key(50, 4, 6).check(11, W + 0, 6)
s.key(119, 4, 6).check(11, W + 0, 3).check(6, 2, 1)
run('files: tabs keep their own folder and close again', s)
s = Sc().app('files').t(10).key(50, 1, 20).check(7, 2, 2).check(7, 1, 2).key(49, 1, 20).check(7, 2, 0).check(7, 1, 0)
run('screens: Super+2 shows an empty screen and Super+1 brings the windows back', s)
s = Sc().app('files').t(10).key(51, 9, 20).check(7, 2, 0).check(7, 1, 2).key(36, 9, 20).check(7, 2, 0).key(49, 1, 20).check(7, 2, 2).check(7, 1, 0)
run('screens: Shift moves the focused window to another screen', s)
s = Sc().app('files').t(10).key(50, 1, 20).app('files').t(10).check(7, 2, 0).check(6, 3, 0)
run('screens: opening an app that is on another screen goes to it', s)

s = Sc().app('calc').t(8).app('task').t(10).key(203, 0, 2).key(203, 0, 2).key(127, 0, 2).t(60).check(6, 2, 0).check(6, 3, 1)
run('task manager: Down, Down, Delete ends the calculator', s)
s = Sc().app('task').t(10).key(9, 0, 1).key(9, 0, 1).t(4).check(11, 2 * 128 + 0, 2).key(9, 0, 1).t(2).check(11, 2 * 128 + 0, 3).key(9, 0, 1).t(2).check(11, 2 * 128 + 0, 0)
run('task manager: Tab walks Processes, Performance, Agents, Circuits (the last two not installed in the simulator) and back', s)

s = Sc().app('term').t(8)
for c in ['cd Pictures', 'view lava.nim']: s.typ(c, 1).key(13, 0, 3)
s.t(20).check(11, 3 * 128 + 1, 192).check(11, 3 * 128 + 2, 120)
run('image viewer: lava.nim decodes to 192 x 120', s)

# Notes and Calendar keep what is written as files in Documents; the first new file or folder is NEW
s = Sc().app('notes').t(10).typ('Shopping').key(13).typ('Milk').t(40).check(12, NEW + 1, 13).key(110, 4).typ('Two').t(40).check(12, NEW + 2, 3)
run('notes: typing starts a note, and it is kept', s)
s = Sc().app('notes').t(10).typ('ab').key(200).typ('c').key(203).key(8).t(40).check(12, NEW + 1, 2).key(110, 4).key(110, 4).t(4).check(11, W + 1, 0).check(6, 2, 1)
run('notes: the caret moves, and an empty note is not left behind', s)
s = Sc().app('calen').t(10).typ('Dentist').key(13).t(4).check(12, NEW, 19).key(201).typ('Call').key(13).t(4).check(12, NEW, 35).check(11, W, 20811)
run('calendar: an event is added to the chosen day', s)
s = Sc().app('calen').t(10)
for _ in range(9): s.key(201)
run('calendar: the arrows cross into the next year', s.t(4).check(11, W, 20819))

# P-Type Studio: cells 0 screen, 1 part, 2 function, 3 source line, 4 experiment
D = [l.split('|') for l in open('apps/studio.txt', encoding='utf-8').read().splitlines()]
kind = lambda k: [l for l in D if l[0] == k]
first = [int(D[i + 1][1]) for i, l in enumerate(D) if l[0] == 'N']      # where each function starts in its file
s = Sc().app('studio').t(10).check(11, W, 0)
for _ in range(20): s.key(203)
s.check(11, W + 1, len(kind('P')) - 1).key(200).check(11, W, 4)         # down stops at the last part; left goes round to History
for _ in range(len(kind('X')) + 3): s.key(203, 0, 1)
s.check(11, W + 4, len(kind('X')) - 1)
run('studio: the keys walk the map and the experiments, and stop at the ends', s)
s = Sc().app('studio').t(10).key(201).key(201).check(11, W, 2).key(203).check(11, W + 3, first[0]).key(203).check(11, W + 3, first[0] + 1)
for _ in range(len(first) - 1): s.key(13)
s.check(11, W + 2, len(first) - 1).check(11, W + 3, 0).key(203).check(11, W + 3, first[-1]).key(13).check(11, W + 2, 0)
run('studio: Enter goes through the functions, down follows a line', s)
# A Windows program put into the file system byte by byte is opened in Program Check, never in the Editor; tests/test_pe.py checks the reading.
# The cells: 3 the kind of file + 1, 4 what it can ask for, 5 what is unusual, 6 how the move to Quarantine went
sys.path.insert(0, os.path.join(ROOT, 'tests'))
from pemake import build, version
def program(name, data):
    s = Sc().app('term').t(8).typ('echo x > ' + name, 1).key(13, 0, 3)
    s.c += [f'W {NEW} 256'] + [f'W {NEW} {x}' for x in data]
    return s.app(name).t(30).r()      # the file is read when the window is first drawn
exe = build(64, sub=2, imports=[('KERNEL32.dll', ['CreateFileW', 'ExitProcess']), ('WININET.dll', ['InternetOpenUrlA']), ('USER32.dll', ['SetWindowsHookExW'])],
            res={24: b'<assembly><requestedExecutionLevel level="requireAdministrator"/></assembly>', 16: version('Example Software Ltd', 'Free Game Installer', 'x')}, code_flags=0xe0000020)
s = program('setup.exe', exe).check(6, 3, 1).check(11, 3 * 128 + 3, 2).check(11, 3 * 128 + 4, 1 | 2 | 32 | 512).check(11, 3 * 128 + 5, 1 | 64)
run('program check: a Windows program opens there: files, network, keys and windows; rewritable code, asks for administrator', s)
# the buttons are at the bottom of the window (apps/check.p): Run is greyed out, Move to Quarantine moves the file
s.click(452, 340).t(6).check(11, 3 * 128 + 1, 1).click(770, 842).t(6).check(11, 3 * 128 + 6, 1).click(770, 842).t(6).check(11, 3 * 128 + 6, 1)
s.app('term').t(8).typ('cd Quarantine', 1).key(13, 0, 3).typ('echo y >> setup.exe', 1).key(13, 0, 3).check(12, NEW, len(exe) + 3)
run('program check: the second tab, then the program is moved to Quarantine, once', s)
# what a program may have is off, is switched on for exactly this file, and is off again when the file has changed by one byte (apps/perm.p)
con = build(64, sub=3, imports=[('KERNEL32.dll', ['CreateFileW', 'ExitProcess'])])
M, LINE = 3 * 128 + 7, 64 + len(' files tool.exe\n')
s = program('tool.exe', con).click(612, 340).t(6).r().check(11, M, 1).click(845, 437).t(6).r().check(11, M, 2).check(12, NEW + 3, LINE)
s.click(845, 437).t(6).r().check(11, M, 1).check(12, NEW + 3, 0).click(845, 437).t(6).r().check(11, M, 2).check(12, NEW + 3, LINE)
s.app('term').t(8).typ('echo y >> tool.exe', 1).key(13, 0, 3).check(12, NEW, len(con) + 3).app('tool.exe').t(30)
run('program check: files are allowed for exactly one file, and not once it has changed', s.click(300, 160).t(4).click(612, 340).t(8).r().check(11, M, 1))
run('program check: a file that only starts like a program is told apart (MS-DOS)', program('old.exe', b'MZ' + b'\x90' * 90).check(11, 3 * 128 + 3, 3))
run('program check: a Linux program is told apart', program('tool', b'\x7fELF' + b'\0' * 90).check(11, 3 * 128 + 3, 6))

# PNG and JPEG files put into the file system byte by byte; tests/test_pic.py checks the pixels
import io
from PIL import Image
for name, fmt in (('a.png', 'PNG'), ('b.jpeg', 'JPEG')):
    b = io.BytesIO(); Image.new('RGB', (900, 30), (200, 16, 46)).save(b, fmt)
    s = Sc().app('term').t(8).typ('echo x > ' + name, 1).key(13, 0, 3)
    s.c += ['W %d 256' % NEW] + ['W %d %d' % (NEW, x) for x in b.getvalue()]
    s.typ('view ' + name, 1).key(13, 0, 3).t(20).check(11, 3 * 128 + 4, 0).check(11, 3 * 128 + 1, 640).check(11, 3 * 128 + 2, 21).check(11, 3 * 128 + 5, 900)
    run('image viewer: a %s of 900 x 30 opens and is fitted' % fmt, s)

# the interface as numbers (apps/look.p): tokens are 0 ink, 3 card, 5 accent, 6 corner
def look(*cmds):
    s = Sc().app('term').t(8)
    for c in cmds: s.typ(c, 1).key(13, 0, 3)
    return s
# G_NESEC (52) is what the drive's start-up check is told: 0x20000 erase now, 0x10000 | choice << 8 | tries
# Privacy and security, Wrong passwords and erasing
def secur(): return Sc().app('sett').t(10).click(272, 773).t(3).click(760, 402).t(3)
run('security: never is the choice of a new drive', secur().check(13, 7, 0).check(18, 52, 0))
run('security: erase after wrong attempts, one try fewer', secur().click(706, 332).t(3).click(1162, 390).check(13, 7, 1).check(13, 8, 9).check(18, 52, 0x10109))
erase = lambda pw: secur().click(882, 332).t(3).click(1212, 448).t(3).typ(pw, 1).click(1172, 334)
run('security: erase this drive only with the right password', erase('Nope').check(18, 52, 0x1020a))
run('security: erase this drive', erase('Neo').check(18, 52, 0x20000))
# Accounts, Signing in (0) or Drive password and recovery (1), Change: fields 1 to 3 have their lengths in cells 3 to 5, which are emptied once the change is done. In the simulator the password is Neo
def acct(which, *words):
    s = Sc().app('sett').t(10).click(272, 647).t(3).click(760, 402 + 60 * which).t(3).click(1212, 288).t(3).click(1112, 282)
    for i, w in enumerate(words): s.typ(w, 1).key(9 if i < 2 else 13, 0, 3)
    return s
run('accounts: a new password typed two different ways is refused', acct(0, 'Neo', 'abcd', 'abce').check(11, 2 * 128 + 4, 4))
run('accounts: the sign-in password changes', acct(0, 'Neo', 'abcd', 'abcd').check(11, 2 * 128 + 4, 0))
run('accounts: a new drive password has at least 8 characters', acct(1, 'x', 'short', 'short').check(11, 2 * 128 + 4, 5).check(18, 52, 0))
run('accounts: a new drive password goes to the start-up check', acct(1, 'x', 'long-enough', 'long-enough').check(11, 2 * 128 + 4, 0).check(18, 52, 0x40000))
run('look: a value is tried and goes back by itself', look('look corner 3').check(14, 6, 3 + 1).t(640).check(14, 6, 0))
run('look: kept, then undone', look('look corner 3', 'look keep').t(640).check(14, 6, 3 + 1).typ('look undo', 1).key(13, 0, 3).check(14, 6, 0))
run('look: out of range, unreadable and unknown are refused', look('look corner 99', 'look muted 0xf0e0e4', 'look nonsense 4').check(14, 6, 0).check(14, 1, 0))
run('look: windows xp by name, and back', look('look windows xp').check(14, 5, 0x245edb + 1).check(14, 6, 3 + 1).check(13, 0, 0).typ('look undo', 1).key(13, 0, 3).check(14, 5, 0))
run('look: a file is read, a wrong line changes nothing', look('look corner 3', 'look keep', 'cd Interface', 'echo corner = 9 > interface.txt', 'look file').check(14, 6, 9 + 1)
    .typ('look undo', 1).key(13, 0, 3).typ('echo corner = red > interface.txt', 1).key(13, 0, 3).typ('look file', 1).key(13, 0, 3).check(14, 6, 3 + 1))
s = Sc().app('vega').t(8).typ('Make it look like Windows XP', 1).key(13, 0, 3).check(14, 5, 0x245edb + 1).typ('keep', 1).key(13, 0, 3).t(640).check(14, 5, 0x245edb + 1)
run('VEGA: "Make it look like Windows XP", kept, without a language model', s)
s = Sc().app('term').t(8).typ('echo every word of a longer line counts > w.txt', 1).key(13, 0, 3)
s.check(12, NEW, len('every word of a longer line counts'))
run('terminal: a line of more than six words, with the file name at its end', s)
# chats: file 1 of the Chats folder is a new inode after the folder; the size says what was written
s = Sc().app('term').t(8).typ('chat vega hello', 1).key(13, 0, 3)
s.check(12, NEW + 1, len('> hello\n') + len('< ' + string('CH_NOMODEL') + '\n'))
run('chat: a question and the answer are kept in a file', s)
s = Sc().app('term').t(8).typ('chat vega make it look like windows xp', 1).key(13, 0, 3).check(14, 5, 0x245edb + 1)
for i in range(60): s.typ('chat vega hello', 0).key(13, 0, 1)
run('chat: the look changes on request, and a long chat drops its oldest part', s)
s = Sc().app('calc').t(8).app('term').t(30).check(15, 0, 1).check(15, 4, 3).check(15, 5, 1)
run('task list: the last row is the window opened last', s)

s = Sc()
for a in ['files', 'sett', 'edit', 'term', 'calc', 'imag', 'task']: s.app(a).t(6)
s.shot(2)
run('smoke: all apps open and render', s)

# a file that is no plain text: its bytes past the letters of a font once made Start read outside the font (a crash on some starts)
s = Sc().app('term').t(8)
for c in ['cd Pictures', 'mv photo.bmp raw.txt']: s.typ(c, 1).key(13, 0, 3)
s.check(27, NEW, 1)
for b in (144, 200, 255): s.check(33, b, 1)
s.key(255, 0, 20).t(10).shot().typ('raw', 1).t(20).shot()
run('Start: the preview of a file that is no plain text', s)

# one release, one number: whatever a screen or a file says about itself has to be the version in /etc
# ---- Calculator: scientific, programmer and converter modes (Ctrl+1 to Ctrl+4 choose the mode) ----
# The keys beside the keypad are clicked: twenty places, four to a row, from (575, 301) in a window opened at its first place.
def calc_in(mode, keys):
    s = Sc().app('calc').t(10).key(49 + mode, 4, 1)
    for k in keys:
        if isinstance(k, int): s.click(575 + k % 4 * 81 + 34, 301 + k // 4 * 70 + 31, 1)
        else: s.key(ord(k), 0, 1)
    s.c += ['R', 'T']
    return s.check(11, 2 * 128 + 6, 0)
CE = 2 * 128 + 1
for name, keys, want in [('sin 30 = 0.5', ['3', '0', 4], 5000), ('cos 60 = 0.5', ['6', '0', 5], 5000), ('tan 45 = 1', ['4', '5', 6], 10000),
                         ('2nd sin 0.5 = 30', ['.', '5', 0, 4], 300000), ('2nd tan 1 = 45', ['1', 0, 6], 450000), ('ln 2 = 0.6931', ['2', 8], 6931),
                         ('log 1000 = 3', ['1', '0', '0', '0', 9], 30000), ('e^-1 = 0.3679', ['1', 'n', 10], 3679), ('sqrt 2 = 1.4142', ['2', 13], 14142),
                         ('2^10 = 1024', ['2', '^', '1', '0', '='], 10240000), ('2^0.5 = 1.4142', ['2', 14, '.', '5', '='], 14142),
                         ('5! = 120', ['5', 16], 1200000), ('2*(3+4) = 14', ['2', '*', '(', '3', '+', '4', ')', '='], 140000),
                         ('10 mod 3 = 1', ['1', '0', 19, '3', '='], 10000), ('in radians, sin pi = 0', [1, 7, 4], 0)]:
    run('calculator, scientific: ' + name, calc_in(1, keys).check(11, CE, want))
run('calculator, scientific: the root of a negative number is an error, not a trap', Sc().app('calc').t(10).key(50, 4, 1).typ('4n').click(575 + 81 + 34, 301 + 210 + 31, 1).check(11, 2 * 128 + 6, 3))
for name, keys, want in [('hex ff AND 3c = 3c', [0, 'f', 'f', 12, '3', 'c', '='], 0x3c), ('255 XOR 15 = 240', ['2', '5', '5', 14, '1', '5', '='], 240),
                         ('1 << 10 = 1024', ['1', 16, '1', '0', '='], 1024), ('NOT 0 is all 64 bits', ['0', 15], 2 ** 64 - 1),
                         ('binary 101 + 1 = 110', [3, '1', '0', '1', '+', '1', '='], 6), ('17 mod 5 = 2', ['1', '7', '%', '5', '='], 2)]:
    run('calculator, programmer: ' + name, calc_in(2, keys).check(11, CE, want))
# converter: cell 26 is the answer and cell 25 how many decimals it carries; the kinds are two to a row from (575, 301), 32 apart
s = calc_in(3, '12.5').check(11, 2 * 128 + 25, 8).check(11, 2 * 128 + 26, 4101049868)
run('calculator, converter: 12.5 metres is 41.01049868 feet', s)
s = Sc().app('calc').t(10).key(52, 4, 1).click(585, 301 + 32 + 15, 1).typ('100').t(1)
s.c += ['R', 'T']
run('calculator, converter: 100 Celsius is 212 Fahrenheit', s.check(11, 2 * 128 + 26, 2120000))
s = Sc().app('calc').t(10).key(52, 4, 1).click(585 + 160, 301 + 96 + 15, 1).click(575 + 292, 491, 1).click(575 + 292, 491, 1).typ('1').t(1)
s.c += ['R', 'T']
run('calculator, converter: 1 kilobyte is 1000 bytes', s.check(11, 2 * 128 + 9, 7).check(11, 2 * 128 + 10, 2).check(11, 2 * 128 + 26, 100000000000))

# ---- Text Editor: replace, go to a line, wrap, documents past the old 16 KiB (window 2: cell 1 caret, 2 length, 4 mode, 16 wrap) ----
E2 = 2 * 128
T = 'a cat and a cat and a Cat'
s = Sc().app('edit').t(10).typ(T, 1).key(104, 4, 2).check(11, E2 + 4, 4).typ('cat', 1).key(9, 0, 1).typ('horse', 1)
s.click(873, 228, 2).check(11, E2 + 2, 31).key(27, 0, 1).key(122, 4, 2).check(11, E2 + 2, 25)
run('editor: Ctrl+H, All replaces every match whatever its capitals; Ctrl+Z takes it back in one step', s)
s = Sc().app('edit').t(10).typ(T, 1).key(104, 4, 2).typ('cat', 1).key(9, 0, 1).typ('horse', 1).key(13, 0, 1).check(11, E2 + 2, 25).check(11, E2 + 1, 5)
run('editor: Enter in Replace selects the first match, then replaces it and selects the next', s.key(13, 0, 1).check(11, E2 + 2, 27).check(11, E2 + 1, 17))
s = Sc().app('edit').t(10).typ('a', 1).key(13, 0, 1).typ('b', 1).key(13, 0, 1).typ('c', 1).key(103, 4, 1).check(11, E2 + 4, 5).typ('2', 1).key(13, 0, 1)
run('editor: Ctrl+G goes to a line', s.check(11, E2 + 1, 2).check(11, E2 + 4, 0))
# 81 letters fit a row of the window as it opens; 300 typed fold into rows that start at 0, 81, 162 and 243
s = Sc().app('edit').t(10).typ('ab ' * 100, 0).key(208, 0, 2).check(11, E2 + 1, 0).click(580, 179, 2).check(11, E2 + 16, 1)
s.key(97, 4, 1).key(208, 0, 2)
s.c += ['R', 'T']
run('editor: Wrap folds a long line; Home goes to the start of the row, not of the line', s.check(11, E2 + 1, 243))
s = Sc().app('edit').t(10).typ('0123456789abcdef' * 8, 0)
for i in range(8): s.key(97, 4, 1).key(99, 4, 1).key(118, 4, 1).key(118, 4, 1)
run('editor: a document grows past 16 KiB', s.check(11, E2 + 2, 32768))

# ---- Notes: lists to tick and folders (cell 0 the open note, 1 length, 2 caret, 11 folder) ----
s = Sc().app('notes').t(10).typ('Shopping').key(13).key(108, 4, 1).typ('Milk').key(13).typ('Eggs').t(40).check(12, NEW + 1, 26)
s.click(459, 273, 2).check(11, W + 2, 26).t(40).check(12, NEW + 1, 26)        # a click on the box ticks it: the caret stays where it was
s.key(13).check(11, W + 1, 31).key(13).check(11, W + 1, 27)
run('notes: Ctrl+L starts a list to tick, Enter goes on with it, Enter on an empty box ends it', s)
s = Sc().app('notes').t(10).click(383, 233, 2).check(11, W + 12, 1).typ('Work').key(13, 0, 3).check(11, W + 11, 1).check(11, W, 0)
s.typ('Plan').t(40).check(11, W, NEW + 2).check(12, NEW + 2, 4).click(185, 233, 3).check(11, W + 11, 0).check(11, W, 0)
s.click(347, 233, 3).check(11, W, NEW + 2).click(787, 179, 3).check(11, W + 11, 0).check(11, W, NEW + 2)
run('notes: + names a folder, a note starts inside it, the arrows step between folders, Move takes the note along', s)
s = Sc().app('notes').t(10).typ('0123456789abcdef' * 8, 0)
for i in range(6): s.key(99, 4, 1).key(118, 4, 2)
run('notes: a note grows past the old 4,000 characters', s.t(40).check(11, W + 1, 8192).check(12, NEW + 1, 8192))

# ---- Calendar: events that come round again, and Remind me (cell 4 how it comes round, 5 remind, 16.. where the day's events start) ----
s = Sc().app('calen').t(10).typ('Dentist').key(13).t(4).typ('Gym').click(954, 632, 2).check(11, W + 4, 2).key(13).t(4).check(12, NEW, 19 + 17)
s.r().check(11, W + 16, 0).check(11, W + 17, 19).key(203).r().check(11, W, 20817).check(11, W + 16, 19)
run('calendar: an event set to Week is there a week later too, and is written as 2026-12-23+w', s)
s = Sc().app('calen').t(10).click(837, 671, 2).check(11, W + 5, 1).typ('09:30 Standup').key(13).t(4).check(12, NEW, 25).check(12, NEW + 1, 46)
run('calendar: with Remind me on, the event is written into Reminders.txt as well, with its time', s)

want = re.search(r'VERSION=(\d+\.\d+)', string('C_OSREL')).group(1)
said = {(f, v) for f in ('apps/strings.txt', 'tools/gentext.py', 'boot/gentexts.py', 'kernel/gen.py', 'kernel/a64/gen.py')
        for v in re.findall(r'(?:NeOS|neos|neosh|Terminal|Version|MANAGER|NeBoot|NeoBoot|NeSecure) v?(\d+\.\d+)', open(f).read())}
old = sorted(x for x in said if x[1] != want)
print(('PASS ' if not old else 'FAIL ') + f'every version label says {want}' + (f': {old}' if old else '')); fails += bool(old)

print('apps: all passed' if fails == 0 else f'apps: {fails} failed')
sys.exit(1 if fails else 0)
