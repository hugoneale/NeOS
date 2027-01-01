#!/usr/bin/env python3
"""Lattice (shell/lattice.p, docs/LATTICE.md), as a Linux program: random trees at random sizes. Nothing overlaps, is squashed, sticks out, or
is closer than the scale allows (tests/model/fuzz.py), the P-Type gives the numbers of the model, and a form does not flicker.
Run: python3 tests/test_lattice.py"""
import os, random, struct, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT)
sys.path.insert(0, 'tests/model')
import fuzz
from lattice import *
PL = os.environ.get('PTYPE', '../P-Language'); PC = os.environ.get('PC', PL + '/bootstrap/pc-x86_64')
fails = 0
def check(name, ok):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name); fails += not ok
def build(name, parts):
    os.makedirs('build/lattice', exist_ok=True); b = 'build/lattice/' + name
    open(b + '.p', 'w').write(''.join(open(f).read() for f in parts))
    subprocess.run([sys.executable, PL + '/bin/p', 'op', b + '.p', '-o', b + '.core.p'], check=True, stdout=subprocess.DEVNULL)
    subprocess.run([sys.executable, 'tools/mark_os.py', b + '.core.p', b + '.os.p'], check=True, stdout=subprocess.DEVNULL)
    with open(b + '.os.p') as i, open(b, 'wb') as o: subprocess.run([PC], stdin=i, stdout=o, check=True)
    os.chmod(b, 0o755); return b
def cells(e): return [e['parent'], e['kind'], e['key'], 0, 0, 0, e['px'], e['py'], e['gap'], e['mw'], e['iw'], e['sw'], e['mh'], e['ih'], e['grow'], e['growy'], e['maxw'], e['rank'], e['flags'], e['lh'], e['cols']]
def pack(t, sizes): return [len(t.n), t.density, t.hit, len(sizes)] + [v for e in t.n for v in cells(e)] + [v for z in sizes for v in z]
if __name__ == '__main__':
    bad, n = fuzz.run(range(1500)); check(f'the model: {n} random arrangements, nothing overlaps, is squashed or sticks out{"" if bad is None else ": " + str(bad)}', bad is None)
    check('the model: a window dragged to and fro changes a form once, it does not flicker', fuzz.flicker(range(150)) <= 1)
    prog = build('lattice', ['shell/lattice.p', 'tests/lattice_host.p'])
    data, want = [], []
    for s in range(1200):
        r = random.Random(s + 7); t = fuzz.rnd_tree(r, 60); t.solve(0, 0, 4000, 4000)
        for e in t.n: e['last'] = 0
        lo, hi = t.n[0]['_sm'], max(t.n[0]['_sm'], t.n[0]['_i']) + 200; sizes = [(3, 5, r.randrange(lo, hi), r.choice((0, 0, r.randrange(100, 1500)))) for _ in range(5)]
        data += pack(t, sizes)
        for x, y, w, h in sizes:
            if h == 0: t.solve(x, y, w, 4000); h = t.n[0]['_ih']
            t.solve(x, y, w, h); want.append((s, w, h, t.n[0]['form'], [(0,) * 4 + (0, 1) if e['off'] else (e['x'], e['y'], e['w'], e['h'], e['form'], 0) for e in t.n]))
    p = subprocess.run([prog], input=struct.pack(f'<{len(data)}q', *data), capture_output=True)
    got = struct.unpack(f'<{len(p.stdout) // 8}q', p.stdout); at = 0; diff = None
    for s, w, h, f, rows in want:
        for i, row in enumerate(rows):
            g = got[at:at + 6]; at += 6
            if len(g) == 6 and g[5]: g = (0,) * 5 + (1,)
            if g != row and diff is None: diff = (s, w, h, 'element', i, 'has', g, 'not', row)
    check(f'P-Type gives the numbers of the model: {len(want)} arrangements{"" if diff is None else ": " + str(diff)}', diff is None and p.returncode == 0 and at == len(got))
    t = Tree(); t.add(COL, px=5, py=5, gap=4)                # a screen of 241 elements, over and over
    for i in range(40):
        q = t.add(ROW, 0, px=3, py=2, gap=2, flags=STACK, key=i)
        for j in range(5): t.add(BOX, q, mw=40, iw=90, mh=32, ih=32, rank=j, grow=j & 1)
    data = pack(t, [(0, 0, 300 + i % 700, 2400) for i in range(400)]); t0 = time.time()
    subprocess.run([prog], input=struct.pack(f'<{len(data)}q', *data), stdout=subprocess.DEVNULL); us = (time.time() - t0) / 400 * 1e6
    check(f'a screen of {len(t.n)} elements takes {us:.0f} microseconds, less than 400', us < 400)
    print('lattice: all passed' if not fails else f'lattice: {fails} failed'); sys.exit(1 if fails else 0)
