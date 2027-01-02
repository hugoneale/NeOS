"""What has to hold for any tree at any size (tests/test_lattice.py runs it)."""
import random, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lattice import *
def rnd_tree(r, most=40):
    t = Tree(r.choice((-1, 0, 0, 0, 1)), r.choice((24, 32, 32, 44)))
    t.add(r.choice((ROW, COL)), key=1, px=r.randrange(7), py=r.randrange(7), gap=r.randrange(1, 7), flags=r.choice((0, STACK)))
    deep = [0]; n = r.randrange(3, most)
    while len(t.n) < n:
        # elements come in the order they are written down: the next one goes into the last container or one around it
        up = []; q = len(t.n) - 1
        while q >= 0:
            if t.n[q]['kind'] not in (BOX, TEXT): up.append(q)
            q = t.n[q]['parent']
        p = up[min(len(up) - 1, r.choice((0, 0, 0, 1, 1, 2)))]; d = deep[p]
        k = r.choice((ROW, COL, GRID, BOX, BOX, BOX, TEXT)) if d < 5 else r.choice((BOX, TEXT))
        a = dict(key=len(t.n) + 1, grow=r.choice((0, 0, 1, 2)), growy=r.choice((0, 0, 1)), rank=r.choice((0, 0, 0, 0, 1, 3, 7)))
        if k == BOX:
            m = r.randrange(8, 90); a.update(mw=m, iw=m + r.choice((0, r.randrange(120))), sw=r.choice((0, r.randrange(8, m + 1))), mh=r.randrange(8, 50), flags=r.choice((0, HIT)))
            a['ih'] = a['mh'] + r.choice((0, r.randrange(60)))
            if r.random() < .2: a['maxw'] = a['iw'] + r.randrange(200)
        elif k == TEXT: a.update(iw=r.randrange(20, 500), mw=r.randrange(16, 60), lh=r.choice((18, 20, 26)))
        else:
            a.update(px=r.randrange(6), py=r.randrange(6), gap=r.randrange(1, 7), cols=r.randrange(1, 6), flags=(r.choice((0, 0, STACK, EVEN, END, BETWEEN)) if k == ROW else r.choice((0, MID, END)) if k == COL else 0))
        t.add(k, p, **a); deep.append(d + 1)
    return t
def check(t, W, H):
    bad = []
    n = t.n
    for i, e in enumerate(n):
        if e['off'] or e['kind'] in (BOX, TEXT): continue
        kids = [n[c] for c in e['kids'] if not n[c]['off']]
        for a in kids:
            if a['w'] < a['_sm']: bad.append((i, 'narrow', a['w'], a['_sm']))
            if a['h'] < a['_mh']: bad.append((i, 'low', a['h'], a['_mh']))
            if a['x'] < e['x'] or a['x'] + a['w'] > e['x'] + e['w']: bad.append((i, 'sticks out sideways', e['form']))
            if a['y'] < e['y'] or a['y'] + a['h'] > e['y'] + e['h'] + e['over']: bad.append((i, 'sticks out down', e['form']))
            if a['flags'] & HIT and min(a['w'], a['h']) < t.hit: bad.append((i, 'too small to press'))
        least = t.sp(e['gap'], 1)
        for j, a in enumerate(kids):
            for b in kids[j + 1:]:
                gx = max(b['x'] - a['x'] - a['w'], a['x'] - b['x'] - b['w']); gy = max(b['y'] - a['y'] - a['h'], a['y'] - b['y'] - b['h'])
                if max(gx, gy) < least: bad.append((i, 'too close', gx, gy, least))
        if e['kind'] == ROW and e['form'] == 0 and any(n[c]['off'] and not e['off'] for c in e['kids']): bad.append((i, 'dropped for nothing'))
    return bad
def run(seeds, sizes=6):
    count = 0
    for s in seeds:
        r = random.Random(s); t = rnd_tree(r); t.solve(0, 0, 4000, 4000); lw = t.n[0]['_sm']; iw = t.n[0]['_i']
        for _ in range(sizes):
            w = r.choice((lw, lw + r.randrange(1, 60), r.randrange(lw, max(iw, lw) + 300)))
            t.solve(3, 5, w, 4000); h = max(r.randrange(t.n[0]['_mh'], t.n[0]['_ih'] + 200), 1); t.solve(3, 5, w, h); count += 1
            b = check(t, w, h)
            if b: return s, w, h, b[:4], count
            a = [(e['x'], e['y'], e['w'], e['h'], e['off']) for e in t.n]; t.solve(3, 5, w, h)
            if a != [(e['x'], e['y'], e['w'], e['h'], e['off']) for e in t.n]: return s, w, h, 'not the same twice', count
    return None, count
def flicker(seeds):
    """a window dragged one pixel to and fro at any width changes its form at most once"""
    worst = 0
    for s in seeds:
        r = random.Random(s); t = rnd_tree(r, 20); t.solve(0, 0, 4000, 4000)
        for _ in range(8):
            w = r.randrange(t.n[0]['_sm'] + 4, max(t.n[0]['_i'], t.n[0]['_sm'] + 5) + 4); seen = []
            for k in range(8): t.solve(0, 0, w + (k & 1) * 3, 4000); seen.append(tuple(e['form'] for e in t.n))
            worst = max(worst, sum(a != b for a, b in zip(seen[1:], seen[2:])))
    return worst
if __name__ == '__main__':
    print(run(range(3000))); print('flicker', flicker(range(300)))
