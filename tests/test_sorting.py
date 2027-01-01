#!/usr/bin/env python3
"""Organise in Files (apps/sorting.p, fop_sort in apps/fileop.p), in the simulator: the preview from the menu, the pane and the folder; by subject,
kind and month; in words; with the mouse; Move, and one Undo. What is checked is where the files are afterwards: nothing may move before
Move, and after Undo everything is as it was, folders included.
--many: the same with 1,000 files.
Which files belong together is tests/test_organise.py.   Run: python3 tests/test_sorting.py [--built] [--many]"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
import shot
TRIP, GARDEN = ['Hotel for trip.pdf', 'Trip packing.txt', 'Trip tickets.pdf'], ['Garden budget.xlsx', 'Garden plan.txt', 'Garden seeds.txt']
BILL, PICS = ['Boiler invoice.pdf', 'Water invoice.pdf'], ['IMG_20260314.jpg', 'IMG_20260315.jpg', 'IMG_20260402.jpg', 'Screenshot 12.png']
REST = ['README.txt', 'Report 2026-04.txt', 'Song idea.wav', 'old.zip', 'untitled.txt']
ALL = sorted(TRIP + GARDEN + BILL + PICS + REST, key=str.lower)
D = 'build/orgseed'; os.makedirs(D, exist_ok=True)
for f in os.listdir(D): os.remove(D + '/' + f)
many = '--many' in sys.argv
names = ['%s note %d.txt' % (w, i) for i in range(100) for w in 'apple birch cedar daisy elder fern grape hazel iris jade'.split()] if many else [f for f in ALL if f != 'README.txt']
for f in names: open(f'{D}/{f}'.replace(' ', '%20'), 'w').write(f)
if '--built' not in sys.argv:
    subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, NEOS_SEED=' '.join(f'{ROOT}/{D}/{f}'.replace(' ', '%20') for f in names)))
DATA = open('build/assets.bin', 'rb').read()
def tree(s):
    """the files under the home folder after the steps, as a set of paths with their sizes"""
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + s.c + ['T'] * 6 + ['I']) + '\n').encode(), capture_output=True)
    if p.returncode: return {'it stopped with %d: %s' % (p.returncode, p.stderr[-200:])}
    r = set()
    for l in p.stderr.decode(errors='replace').split('\n'):
        if l[:2] == 'F ': n, *_ = l[2:].rsplit(' ', 2); r.add(n[10:])
        if l[:2] == 'D ': r.add(l[2:][10:] + '/')
    return r
def right(s, x, y): s.c += ['R', f'X {x} {y}', 'T', 'T', 'R', 'T']; return s
def drag(s, a, b):
    s.c += [f'M {a[0]} {a[1]}', 'R', f'D {a[0]} {a[1]}', 'T', 'R']
    for i in range(1, 5): s.c += [f'M {a[0] + (b[0] - a[0]) * i // 4} {a[1] + (b[1] - a[1]) * i // 4}', 'T', 'R']
    s.c += [f'U {b[0]} {b[1]}', 'T', 'R'] + ['T'] * 6 + ['R']; return s
Sc.right, Sc.carry = right, drag
MOVE, CANCEL, SUBJECT, KIND, MONTH = (1240, 180), (1127, 180), (430, 180), (526, 180), (622, 180)
CARD = [(492, 316), (727, 316), (962, 316), (1197, 316)]                     # Garden, Trip, Invoice, Pictures; the first file 28 below
def files(): return Sc().app('files').t(20)
def org(): return files().key(97, 4, 4).click(1190, 577, 6)                         # everything chosen, Organise in the pane
def say(s, *words):
    for w in words: s.typ(w).key(13, 0, 3)
    return s
def go(s): return s.click(*MOVE, 8)
def into(**k): return {f: {'Garden': 'Garden', 'Trip': 'Trip', 'Invoice': 'Invoice', 'Pictures': 'Pictures'}.get(d, d) for d, fs in k.items() for f in fs}
SUBJ = {**into(Garden=GARDEN, Trip=TRIP, Invoice=BILL, Pictures=PICS)}
KINDS = {**{f: 'Documents' for f in ALL if f.rsplit('.')[-1] in ('pdf', 'txt', 'xlsx')}, **into(Pictures=PICS, Music=['Song idea.wav']), 'old.zip': 'Zip files'}
MONTHS = {**{f: '2026-03 March' for f in PICS[:2]}, 'IMG_20260402.jpg': '2026-04 April', 'Report 2026-04.txt': '2026-04 April'}
CASES = []
def case(name, s, to={}): CASES.append((name, s, to))
if many:
    MANY = {f: f.split()[0].capitalize() for f in names}
    case('1,000 files into ten folders', go(org()), MANY)
    case('and one Undo brings all of them home', go(org()).key(122, 4, 8))
    case('scrolled to the end and opened, then moved', go(org().key(213, 5120, 3).key(212, 1280, 3).key(213, 5120, 3)), MANY)
else:
    case('a preview moves nothing', org())
    case('nor does Cancel, nor Esc', org().click(*CANCEL).key(97, 4, 3).click(1190, 577, 6).key(27, 0, 4).key(13, 0, 4))
    case('Move by subject', go(org()), SUBJ)
    case('and one Ctrl+Z takes everything back, the new folders too', go(org()).key(122, 4, 8))
    case('twice there and back', go(go(org()).key(122, 4, 8).key(97, 4, 4).click(1190, 577, 6)).key(122, 4, 8))
    case('by kind: a folder that is there is used', go(org().click(*KIND)), KINDS)
    case('and back: that folder stays', go(org().click(*KIND)).key(122, 4, 8))
    case('by month, from the names', go(org().click(*MONTH)), MONTHS)
    case('and by subject again', go(org().click(*MONTH).click(*SUBJECT)), SUBJ)
    case('from the menu of the right button', go(files().key(97, 4, 4).right(600, 500).click(690, 768, 6)), SUBJ)
    case('only the chosen files', go((lambda s: (s.c.append('O 8'), s.click(700, 531), s.c.append('O 0'), s)[-1])(files().click(700, 487)).click(1190, 577, 6)), into(Garden=GARDEN[:2]))
    case('in words: by kind', go(say(org(), 'sort them by type')), KINDS)
    case('in words: put invoices in Bills', go(say(org(), 'put the invoices in a folder called Bills')), {**SUBJ, **into(Bills=BILL)})
    case('two things into one new folder', go(say(org(), 'move garden and trip into Free time')), {**SUBJ, **{f: 'Free time' for f in GARDEN + TRIP}})
    case('one file by two words', go(say(org(), 'put boiler invoice in House')), {**SUBJ, 'Boiler invoice.pdf': 'House'})
    case('a kind into a folder of the preview', go(say(org(), 'put music in trip')), {**SUBJ, 'Song idea.wav': 'Trip'})
    case('only pictures', go(say(org(), 'only the pictures')), into(Pictures=PICS))
    case('leave', go(say(org(), 'leave the garden files here')), into(Trip=TRIP, Invoice=BILL, Pictures=PICS))
    case('one after the other', go(say(org(), 'by month', 'put song in Sounds', 'keep reports')), {**{k: v for k, v in MONTHS.items() if k[0] != 'R'}, 'Song idea.wav': 'Sounds'})
    case('what is not clear changes nothing', go(say(org(), 'make it nice')), SUBJ)
    case('nor what fits no file', go(say(org(), 'put spaceships in Hangar')), SUBJ)
    case('Enter alone does not move', org().key(13, 0, 3).key(13, 0, 3))
    case('a slash cannot lead out of the folder', go(say(org(), 'put trip in ../../etc')), {**SUBJ, **{f: 'Etc' for f in TRIP}})
    case('a file carried to another folder', go(org().carry((480, 344), CARD[1])), {**SUBJ, GARDEN[0]: 'Trip'})
    case('a file that stays carried to one', go(org().carry((950, 496), CARD[0])), {**SUBJ, 'README.txt': 'Garden'})
    case('carried to those that stay', go(org().carry((480, 344), (962, 437))), {k: v for k, v in SUBJ.items() if k != GARDEN[0]})
    case('carried to a place at the left or the bin nothing happens', org().carry((480, 344), (255, 315)).carry((480, 344), (255, 429)))
    case('chosen, then a press on the folder', go(org().click(480, 344).click(*CARD[3])), {**SUBJ, GARDEN[0]: 'Pictures'})
    case('another place ends the preview', org().click(255, 239).key(13, 0, 3))
    case('Ctrl+V and Delete do nothing in a preview', files().key(97, 4, 3).key(99, 4, 3).click(1190, 577, 6).key(118, 4, 3).key(127, 0, 3))
    s = files(); s.c.append('J 100 60'); s = go(s.key(97, 4, 4).click(1190, 577, 6)); s.c.append('J 99 0'); case('stopped while the drive writes: all is back', s)
    s = files(); s.c += ['J 100 9000', 'J 101 1']; case('a drive that cannot be written: all is back', go(s.key(97, 4, 4).click(1190, 577, 6)).t(12))
if __name__ == '__main__':
    base = tree(files()); fails = 0
    assert set(names) <= base, sorted(base)[:30]
    with ThreadPoolExecutor(4) as ex: got = list(ex.map(lambda c: tree(c[1]), CASES))
    for (name, s, to), t in zip(CASES, got):
        want = (base - set(to)) | {d + '/' + f for f, d in to.items()} | {d + '/' for d in to.values()}
        ok = t == want; fails += not ok
        print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  missing %s, too many %s' % (sorted(want - t)[:8], sorted(t - want)[:8])), flush=True)
    print('organise: all passed' if not fails else 'organise: %d failed' % fails); sys.exit(1 if fails else 0)
