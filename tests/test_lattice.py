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
    prog = build('lattice', ['shell/lattice.p', 'shell/latmove.p', 'shell/latedit.p', 'tests/lattice_host.p'])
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
    # motion: from one width to another, and a third one before it has arrived; every picture is looked at
    data, runs, clock = [], [], 10000
    for s in range(500):
        r = random.Random(s + 99); t = fuzz.rnd_tree(r, 26); t.solve(0, 0, 4000, 4000); lo, hi = t.n[0]['_sm'], max(t.n[0]['_sm'], t.n[0]['_i']) + 60; sf = 1000001 + s; steps = []
        def tall(w): t.solve(0, 0, w, 4000); return t.n[0]['_ih']
        a, b, c = (r.randrange(lo, hi) for _ in range(3)); cut = s % 2
        for w, ms in ((a, 1), (b, 9 if cut else 50), (c if cut else b, 50)):
            h = tall(w)
            for k in range(ms): steps.append((clock, sf, w, h)); clock += 16
        clock += 2000; data += pack(t, steps); runs.append((s, t, steps, cut))
    p = subprocess.run([prog], input=struct.pack(f'<{len(data)}q', *data), capture_output=True); got = struct.unpack(f'<{len(p.stdout) // 8}q', p.stdout); at = 0
    over = [0, 0]; pics = [0, 0]; deep = 0; out = [0, 0]; late = 0
    for s, t, steps, cut in runs:
        for z, (_, _, w, h) in enumerate(steps):
            rows = [got[at + 6 * i:at + 6 * i + 6] for i in range(len(t.n))]; at += 6 * len(t.n); pics[cut] += 1
            live = [i for i, e in enumerate(t.n) if e['kind'] in (BOX, TEXT) and rows[i][4] > 128 and not rows[i][5]]      # what is leaving fades in 60 ms where it stood
            worst = 0
            for k, i in enumerate(live):
                x, y, ww, hh = rows[i][:4]
                for j in live[k + 1:]:
                    X, Y, W, H = rows[j][:4]; worst = max(worst, min(min(x + ww, X + W) - max(x, X), min(y + hh, Y + H) - max(y, Y)))
                q = rows[t.n[i]['parent']] if t.n[i]['parent'] >= 0 else None
                if q and not q[5] and not rows[i][5] and not t.n[t.n[i]['parent']]['over'] and (x < q[0] or x + ww > q[0] + q[2]):
                    out[cut] += 1
            if worst > 1: over[cut] += 1; deep = max(deep, worst if not cut else 0)
        end = rows
        for e in t.n: e['last'] = 0
        late += any(r_[4] not in (0, 256) for r_ in end)
    check(f'motion: {pics[0]} pictures between two arrangements, {over[0]} with an overlap (at most {deep} pixels)', over[0] <= pics[0] // 2000 and deep <= 4 and p.returncode == 0)
    check(f'motion: {pics[1]} pictures where the change was interrupted by another, {over[1]} with an overlap', over[1] <= pics[1] // 100)
    check(f'motion: nothing leaves its container on the way ({out[0]}; interrupted {out[1]}), and everything has arrived at the end ({late})', out[0] == 0 and out[1] <= pics[1] // 1000 and late == 0)
    # by hand: any change of any element, then all taken back
    data, runs = [], []
    for s in range(400):
        r = random.Random(s + 5); t = fuzz.rnd_tree(r, 30); sf = 1001000 + s; t.solve(0, 0, 4000, 4000); w = t.n[0]['_i'] + 400; clock += 3000; steps = [(clock, sf, w, 3000)]; n = r.randrange(1, 9)
        for _ in range(n): steps.append((clock, sf, -r.choice(t.n)['key'], r.choice(((1 << 8) + 129 + r.randrange(6), (2 << 8) + 128 + r.randrange(-5, 9), (3 << 8) + 128 + r.randrange(0, 5), (4 << 8) + 128 + r.choice((-2, -1, 1, 2)), (5 << 8) + 129))))
        steps.append((clock + 2000, sf, w, 3000)); steps += [(clock, sf, -1, 128)] * n; steps.append((clock + 4000, sf, w, 3000)); data += pack(t, steps); runs.append((s, t))
    p = subprocess.run([prog], input=struct.pack(f'<{len(data)}q', *data), capture_output=True); got = struct.unpack(f'<{len(p.stdout) // 8}q', p.stdout); at = 0; bad = []; back = 0; moved = 0
    for s, t in runs:
        pic = []
        for _ in range(3): pic.append([got[at + 6 * i:at + 6 * i + 6] for i in range(len(t.n))]); at += 6 * len(t.n)
        back += pic[0] != pic[2]; moved += pic[0] != pic[1]
        for i, e in enumerate(t.n):
            a = pic[1][i]
            if a[5] or e['parent'] < 0: continue
            q = pic[1][e['parent']]
            if a[0] < q[0] or a[0] + a[2] > q[0] + q[2]: bad.append((s, i, 'sticks out'))
            if e['flags'] & HIT and min(a[2], a[3]) < t.hit: bad.append((s, i, 'too small to press'))
            for j in range(i + 1, len(t.n)):
                b = pic[1][j]
                if t.n[j]['parent'] == e['parent'] and not b[5] and min(a[0] + a[2], b[0] + b[2]) > max(a[0], b[0]) and min(a[1] + a[3], b[1] + b[3]) > max(a[1], b[1]): bad.append((s, i, j, 'overlap'))
    check(f'by hand: {moved} screens changed at random, nothing overlaps or sticks out{": " + str(bad[:3]) if bad else ""}', not bad and moved > 200 and p.returncode == 0)
    check(f'by hand: taking every change back gives the screen as it was ({back} did not)', back == 0)
    # what hangs on something else: inside its bounds, not over its anchor where there is room anywhere, on the side it likes where that has room
    r = random.Random(3); t = Tree(); t.add(BOX, mw=9); data, runs = [], []
    for _ in range(3000):
        b = (r.randrange(0, 50), r.randrange(0, 50), r.randrange(300, 1900), r.randrange(300, 1000)); w, h = r.randrange(40, 600), r.randrange(40, 500); aw, ah = r.randrange(10, 200), r.randrange(10, 60)
        q = (w, h, r.randrange(4), r.randrange(5), r.randrange(b[0], b[0] + b[2] - aw), r.randrange(b[1], b[1] + b[3] - ah), aw, ah) + b; runs.append(q)
    data = [1, 0, 32, len(runs)] + cells(t.n[0])
    for q in runs: data += [0, 2000000, 0, 0, *q]
    p = subprocess.run([prog], input=struct.pack(f'<{len(data)}q', *data), capture_output=True); got = struct.unpack(f'<{len(p.stdout) // 8}q', p.stdout); bad = []
    for i, (w, h, side, now, ax, ay, aw, ah, bx, by, bw, bh) in enumerate(runs):
        x, y, W, H, s, _ = got[i * 6:i * 6 + 6]; rooms = [by + bh - ay - ah - 8 >= h, ay - by - 8 >= h, bx + bw - ax - aw - 8 >= w, ax - bx - 8 >= w]
        if x < bx or y < by or x + W > bx + bw or y + H > by + bh: bad.append((i, 'outside'))
        if any(rooms) and min(x + W, ax + aw) > max(x, ax) and min(y + H, ay + ah) > max(y, ay): bad.append((i, 'over its anchor'))
        if now and rooms[now - 1]: bad += [(i, 'jumped')] if s != now - 1 else []
        elif rooms[side] and s != side: bad.append((i, 'another side than it likes'))
    check(f'anchors: {len(runs)} menus, tips and flyouts, each inside the screen and beside what it hangs on{": " + str(bad[:3]) if bad else ""}', not bad and len(got) == 6 * len(runs))
    print('lattice: all passed' if not fails else f'lattice: {fails} failed'); sys.exit(1 if fails else 0)
