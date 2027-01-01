#!/usr/bin/env python3
"""File jobs (apps/fileop.p): the real shell in the simulator copies, moves, bins and deletes through Files, and the checks read the
job's own cells: what the window shows is those numbers, so a bar that lied would fail here.
   E 26 cell value   a cell of the job (FO_ in apps/fileop.p): 0 state (1 working, 2 waiting for the drive, 3 done, 4 failed, 5 cancelled),
                     6 bytes done, 7 items done, 9 its window, 16 why it failed, 27 1 = it is back where it was
   E 27 inode value  0 nothing there, 1 a file, 2 a folder        E 12 inode value  the size of a file        E 6 window value  open or not
   J 14 n  bytes a slice    J 23 n  removals a slice    J 99 0  cancel    J 100 n  a drive that writes n bytes a tick    J 101 1  it cannot be written
Run: python3 tests/test_fileop.py  (builds the simulator first)"""
import os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import NEW, Sc
import shot

subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
fails = 0
# the number of an app string, as the status line of Files holds it
STR = [l.split('|', 1)[0] for l in open('build/appstrings.txt', encoding='utf-8').read().splitlines() if l.strip() and not l.startswith('#')]
def run(name, sc):
    global fails
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + sc.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip() + f' (exit {p.returncode})'))
    if not ok: fails += 1

def _check(s, a, b, c): s.c.append(f'E {a} {b} {c}'); return s
def _j(s, k, v): s.c.append(f'J {k} {v}'); return s
def _r(s): s.c.append('R'); return s
Sc.check, Sc.j, Sc.r = _check, _j, _r

# Inodes: home (neo) 3, Documents 4, Pictures 5, Desktop 6, Downloads 7, README 17, the four pictures 18 to 21 (three of 69128 bytes
# and one of 69174), then the typefaces, and the first new one NEW. Windows: Getting Started 1, Files 2, the job's window 3. Home lists Desktop, Documents,
# Downloads, Pictures, README.txt, so three times Down selects Pictures and four times README.
SIZES = [69128, 69128, 69128, 69174]
TOTAL = sum(SIZES)
W = 2 * 128
ST, DONEB, DONEN, WIN, WHY, BACK = 0, 6, 7, 9, 16, 27     # a job that ends without a window goes straight back to state 0
def files(row, pre=()):
    s = Sc()
    for k, v in pre: s.j(k, v)
    s.app('files').t(10)
    for i in range(row): s.key(203, 0, 2)
    return s
def copy_pictures(pre=()):
    return files(3, pre).key(99, 4, 2).key(118, 4, 0)      # Ctrl+C, Ctrl+V: the job begins in the paste itself

s = copy_pictures().t(2).check(26, ST, 0).check(6, 3, 0).check(27, NEW, 2)
for i, n in enumerate(SIZES): s.check(12, NEW + 1 + i, n)
s.r().check(11, W + 3, 6)
run('a small copy is done at once and shows no window', s)

# 6000 bytes a slice: one slice in the paste, one per tick. The bar is drawn from these bytes
s = copy_pictures([(14, 6000)]).t(4).check(26, ST, 1).check(26, DONEB, 30000).check(12, NEW + 1, 30000).check(6, 3, 0)
s.t(10).check(26, DONEB, 90000).check(26, DONEN, 2).check(12, NEW + 1, SIZES[0]).check(12, NEW + 2, 90000 - SIZES[0]).check(6, 3, 1).check(26, WIN, 3)
s.t(40).check(26, ST, 3).check(26, DONEB, TOTAL).check(26, DONEN, 5).check(6, 3, 1)
for i, n in enumerate(SIZES): s.check(12, NEW + 1 + i, n)
s.t(40).check(26, ST, 0).check(6, 3, 0)
run('a long copy: the window opens after 400 ms, bytes and items are what is really copied, and it closes itself', s)

s = copy_pictures([(14, 6000)]).t(20).check(26, ST, 1).check(27, NEW, 2).j(99, 0).check(26, ST, 5)
s.check(27, NEW, 0).check(27, NEW + 1, 0).check(27, NEW + 2, 0).check(27, 5, 2)
for i, n in enumerate(SIZES): s.check(12, 18 + i, n)
s.r().check(11, W + 3, 5).check(6, 3, 1).t(90).check(26, ST, 0).check(6, 3, 0)
run('cancelled copy: what was made goes away, the originals are whole, the window says so and then closes', s)

s = copy_pictures([(14, 6000)]).t(20).check(8, 0, 3).key(27, 0, 2).check(26, ST, 5).check(27, NEW, 0)
run('Esc in the window cancels the job', s)

# one job at a time: a second paste while the first runs changes nothing
s = copy_pictures([(14, 6000)]).t(3).key(118, 4, 3).check(26, ST, 1).check(27, NEW + 5, 0).t(80).check(27, NEW + 5, 0).check(27, NEW + 4, 1)
run('a second job has to wait: nothing is started twice', s)

# with a drive, the job is over only when its files are written there
s = copy_pictures([(100, 9000)]).check(26, ST, 2).check(27, NEW + 4, 1).t(8).check(26, ST, 2).t(8).check(6, 3, 1)
s.t(24).check(26, ST, 3).t(50).check(26, ST, 0).check(27, NEW, 2).check(6, 3, 0)
run('with a drive: copied here at once, then the window stays until the drive has every file', s)

s = copy_pictures([(100, 9000), (101, 1)]).t(4).check(26, ST, 0).check(26, WHY, 3).check(27, NEW, 0).check(27, NEW + 1, 0).check(27, 18, 1)
s.r().check(11, W + 6, 1 + STR.index('FILES_NODRIVE'))
run('a drive that cannot be written: the copy is taken away again and Files says the drive could not be written', s)
s = copy_pictures([(14, 6000), (100, 9000), (101, 1)]).t(70).check(26, ST, 4).check(26, WHY, 3).check(27, NEW, 0).check(6, 3, 1)
s.t(200).check(26, ST, 4).check(6, 3, 1).key(13, 0, 12).check(6, 3, 0).check(26, ST, 0)
run('a failure that had a window keeps it open with the reason until it is closed', s)

# Ctrl+X on README (17), Enter into Desktop, Ctrl+V: it moves
def cut_readme(pre=()):
    s = files(4, pre).key(120, 4, 2)
    for i in range(4): s.key(202, 0, 2)
    return s.key(13, 0, 3).check(11, W + 0, 6).key(118, 4, 0)
s = cut_readme().t(2).check(26, ST, 0).r().check(11, W + 3, 1).check(27, 17, 1).check(27, NEW, 0)
s.key(122, 4, 3).r().check(11, W + 3, 0)
run('cut and paste moves a file, and Ctrl+Z takes it back', s)
s = cut_readme([(100, 1)]).check(26, ST, 2).t(3).r().check(11, W + 3, 1).j(99, 0).check(26, ST, 0).check(26, BACK, 1).r().check(11, W + 3, 0)
run('cancelled move: it is back where it was', s)
s = cut_readme([(100, 9000), (101, 1)]).t(4).check(26, ST, 0).check(26, WHY, 3).check(26, BACK, 1).r().check(11, W + 3, 0)
run('a move the drive could not take: it is back where it was, and the job says it failed', s)

# Delete sends Pictures to the bin; there, Delete and Enter remove it for good, one thing a slice
def bin_pictures(pre=()):
    return files(3, pre).key(127, 0, 4).click(255, 421).t(3).r().check(11, W + 0, NEW).key(127, 0, 3).key(13, 0, 0)
s = bin_pictures().t(2).check(26, ST, 0).check(27, 5, 0).check(27, 18, 0).check(27, 21, 0)
run('a small delete for good is done at once', s)
s = bin_pictures([(23, 1)]).check(26, ST, 1).check(26, DONEN, 1).check(27, 21, 0).check(27, 20, 1).t(1).check(27, 20, 0).check(27, 19, 1)
s.j(99, 0).check(26, ST, 0).check(26, DONEN, 2).check(27, 19, 1).check(27, 18, 1).check(27, 5, 2).t(5).check(27, 19, 1)
run('cancelled delete: it stops, what is left is untouched, and the count of what is gone is true', s)

# several files at once. O n: the keys held with the clicks that follow (4 Ctrl, 8 Shift). Cell 24: how many are selected
def _o(s, n): s.c.append(f'O {n}'); return s
Sc.o = _o
ROW = [268, 312, 356, 400, 444]
DESKTOP, PICTURES, BIN, HOME = 315, 277, 429, 201
def place(s, y): return s.click(255, y, 4)
def pictures(): return place(Sc().app('files').t(20), PICTURES)
s = pictures().key(97, 4, 2).check(11, W + 24, 4).key(99, 4, 2)
place(s, DESKTOP).check(11, W + 24, 0).key(118, 4, 3).r().check(11, W + 3, 4)
for i, n in enumerate([69128, 69128, 69174, 69128]): s.check(12, NEW + i, n)      # by name: bars, lava, photo, sunset
s.key(122, 4, 3).r().check(11, W + 3, 0)
place(s, PICTURES).r().check(11, W + 3, 4)
run('Ctrl+A, copy and paste: four copies, and one Undo takes all of them back', s)
s = pictures().click(700, ROW[1]).o(8).click(700, ROW[3]).o(0).check(11, W + 24, 3).key(120, 4, 2)
place(s, DESKTOP).key(118, 4, 3).r().check(11, W + 3, 3).key(118, 4, 3).r().check(11, W + 3, 3)
place(s, PICTURES).r().check(11, W + 3, 1).key(122, 4, 3).r().check(11, W + 3, 4)
run('Shift with a click selects the rows between; cut and paste moves them, once, and one Undo brings them home', s)
s = pictures().o(4).click(700, ROW[2]).check(11, W + 24, 2).click(700, ROW[3]).click(700, ROW[2]).check(11, W + 24, 2).o(0).key(127, 0, 4)
s.r().check(11, W + 3, 2).check(11, W + 24, 0)
place(s, BIN).r().check(11, W + 3, 2).key(97, 4, 2).click(1193, 444, 4).r().check(11, W + 3, 0)      # Restore
place(s, PICTURES).r().check(11, W + 3, 4)
run('Ctrl with a click adds and removes a row; both go to the bin and both are put back', s)
s = pictures().key(97, 4, 2).key(127, 0, 4)
place(s, BIN).key(97, 4, 2).key(127, 0, 3).r().check(11, W + 4, 4).check(27, 19, 1).key(13, 0, 6)
for i in range(4): s.check(27, 18 + i, 0)
run('several files deleted for good, after one question', s)
s = pictures().key(203, 8, 1).key(203, 8, 2).check(11, W + 24, 3).key(202, 8, 2).check(11, W + 24, 2).key(203, 0, 2).check(11, W + 24, 0)
s.key(97, 4, 2).key(27, 0, 2).check(11, W + 24, 0).key(97, 4, 2).click(700, ROW[1]).check(11, W + 24, 0).check(11, W + 1, 1).check(6, 3, 0)
run('Shift with the arrows selects; an arrow, Esc or a plain click ends the selection', s)
s = files(0).key(97, 4, 2).key(99, 4, 2)
place(s, DESKTOP).key(118, 4, 3).r().check(11, W + 3, 0).check(27, NEW, 0)
run('a selection with a folder that would go into itself: nothing at all is copied', s)
s = files(0).key(102, 4).typ('o').t(3).key(13, 0, 2).key(97, 4, 2).key(127, 0, 4)
place(s, BIN).r().check(11, W + 3, 4).key(122, 4, 4)
place(s, HOME).r().check(11, W + 3, 5)
place(s, 239).r().check(11, W + 3, 3)
run('a folder and files inside it, both found by a search: they stay together, and Undo puts them back', s)
s = files(4).key(99, 4, 2).key(118, 4, 3).key(118, 4, 3).key(118, 4, 3).r().check(11, W + 3, 8)
s.key(102, 4).typ('copy 3.txt').t(3).r().check(11, W + 3, 1)
run('copies of a copy: "README-copy.txt", "README-copy 2.txt"; the ending stays at the end', s)

# Files is a program with its own numbers for its strings: a job may only leave it a word by the numbers both sides share (FN_)
said = re.findall(r'fo_say\((AT_\w+)', open('apps/fileop.p').read())
print(('FAIL ' if said else 'PASS ') + 'the words a job leaves for Files have numbers both sides know' + (f': {said}' if said else '')); fails += bool(said)

print('file jobs: all passed' if fails == 0 else f'file jobs: {fails} failed')
sys.exit(1 if fails else 0)
