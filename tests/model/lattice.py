"""lattice.py: Lattice, the way NeOS lays out everything it draws, as a model in Python. shell/lattice.p is the same in P-Type and has to
give the same numbers (tests/test_lattice.py). docs/LATTICE.md explains it.

An element is a dict: kind, parent, kids (in order), and what it wants. Distances are steps of the spacing scale, never pixels."""
SCALE = [0, 4, 8, 12, 16, 20, 24, 32, 48]
ROW, COL, GRID, BOX, TEXT = range(5)
EVEN, STACK, HIT, MID, SCROLL, LOCK, END, BETWEEN = 1, 2, 4, 8, 16, 32, 64, 128
OWN = 1024                                  # a container in a row that is no taller than it needs
BIG = 1 << 20
SLACK = 8                                    # how much wider than needed before a form comes back: no flicker while a window is dragged

def el(kind, parent=-1, **k):
    d = dict(kind=kind, parent=parent, kids=[], px=0, py=0, gap=0, mw=0, iw=0, sw=0, mh=0, ih=0, grow=0, growy=0, maxw=BIG, rank=0, flags=0, key=0, lh=0, cols=8,
             x=0, y=0, w=0, h=0, form=0, off=0, last=0, over=0)
    d.update(k); return d

class Tree:
    def __init__(s, density=0, hit=32): s.n, s.density, s.hit = [], density, hit
    def add(s, kind, parent=-1, **k):
        i = len(s.n); s.n.append(el(kind, parent, **k))
        if parent >= 0: s.n[parent]['kids'].append(i)
        return i

    def sp(s, step, tight=0):
        """a step of the scale in pixels, one step closer when tight, a step closer or wider with the density"""
        if step == 0: return 0
        return SCALE[min(8, max(1, step + s.density - tight))]

    # ---- a form of a container: 0 as meant, 1 tight, 2 short labels too, 3.. without the elements of rank 7, 6, .. 1, then stacked
    def form_w(s, e, f):
        """how wide the content must be, at least, in form f"""
        tight = f >= 1; n = total = most = 0
        for c in e['kids']:
            c = s.n[c]
            if f >= 3 and c['rank'] >= 10 - min(f, 9): continue
            w = c['_sm'] if f >= 2 else c['_mm']
            n += 1; total += w; most = max(most, w)
        if e['flags'] & EVEN: total = most * n
        return total + max(0, n - 1) * s.sp(e['gap'], tight) + 2 * s.sp(e['px'], tight)

    def up_w(s, e):
        """_i: what it likes, _mm: the least as meant, _sm: the least it can live with at all"""
        k = e['kind']
        if k in (BOX, TEXT):
            m = e['mw']; i = max(m, e['iw']); sm = min(m, e['sw']) if e['sw'] else m
            if e['flags'] & HIT: m, i, sm = max(m, s.hit), max(i, s.hit), max(sm, s.hit)
            e['_i'], e['_mm'], e['_sm'] = i, m, sm; return
        kids = [s.n[c] for c in e['kids']]; pad = 2 * s.sp(e['px']); tp = 2 * s.sp(e['px'], 1); n = len(kids)
        mi = max([c['_i'] for c in kids], default=0); mm = max([c['_mm'] for c in kids], default=0); ms = max([c['_sm'] for c in kids], default=0)
        if k == COL: i, m, sm = mi + pad, mm + pad, ms + tp
        elif k == GRID:
            c = min(n, e['cols']); i = mi * c + max(0, c - 1) * s.sp(e['gap']) + pad; m, sm = mm + pad, ms + tp
        else:
            i = (mi * n if e['flags'] & EVEN else sum(c['_i'] for c in kids)) + max(0, n - 1) * s.sp(e['gap']) + pad
            m = s.form_w(e, 0); sm = s.form_w(e, 9)
            if e['flags'] & STACK: sm = min(sm, ms + tp)
        m = min(max(m, e['mw']), i) if e['mw'] <= i else e['mw']; i = max(i, e['iw'], m)
        e['_i'], e['_mm'], e['_sm'] = i, m, min(sm, m)

    def share(s, e, kids, room, short, even):
        """room between kids: all get what they like and the rest by weight, or all give way in proportion to what they can spare"""
        like = [c['_i'] for c in kids]; least = [c['_sm'] if short else c['_mm'] for c in kids]; n = len(kids)
        if even:
            return [room * (j + 1) // n - room * j // n for j in range(n)]
        need = sum(like)
        if need > room:
            spare = sum(a - b for a, b in zip(like, least)); lack = min(need - room, spare); out = []; acc = 0
            for a, b in zip(like, least):
                was = acc * lack // spare if spare else 0; acc += a - b; out.append(a - ((acc * lack // spare if spare else 0) - was))
            return out
        out = like[:]; left = room - need; open_ = [c['grow'] for c in kids]
        for _ in range(4):
            W = sum(open_)
            if left <= 0 or W == 0: break
            acc = used = 0; give = left
            for j in range(n):
                if open_[j] == 0: continue
                was = acc * give // W; acc += open_[j]; g = acc * give // W - was
                top = max(kids[j]['maxw'], like[j])
                if out[j] + g >= top: g = top - out[j]; open_[j] = 0
                out[j] += g; used += g
            left -= used
        return out

    def pick(s, e, w):
        """the first form that fits: break points come from what is inside, no one writes them down"""
        last = e['last']; stack = e['flags'] & STACK
        for f in range(10):
            if 3 <= f and not any(s.n[c]['rank'] == 10 - f for c in e['kids']): continue
            if s.form_w(e, f) + (SLACK if f < last else 0) <= w: return f
        return 10 if stack else 9

    def down_w(s, e):
        k = e['kind']; w = e['w']
        if k in (BOX, TEXT) or e['off']:
            for c in e['kids']: s.n[c]['off'] = 1
            return
        kids = [s.n[c] for c in e['kids']]
        if k == ROW:
            f = e['form'] = s.pick(e, w)
            if 3 <= f:
                for c in kids:
                    if c['rank'] > 0 and c['rank'] >= 10 - min(f, 9) and f < 10: c['off'] = 1
            if f < 10:
                on = [c for c in kids if not c['off']]; n = len(on); g = s.sp(e['gap'], f >= 1); p = s.sp(e['px'], f >= 1)
                if n == 0: return
                room = max(0, w - 2 * p - (n - 1) * g); ws = s.share(e, on, room, f >= 2, e['flags'] & EVEN); x = e['x'] + p
                left = max(0, room - sum(ws)); fl = e['flags']
                if fl & END: x += left
                between = left if fl & BETWEEN and n > 1 else 0
                for j, c in enumerate(on):
                    c['x'] = x + (between * j // (n - 1) if n > 1 else 0); c['w'] = ws[j]; x += ws[j] + g
                return
        elif k == GRID:
            old, was = e['last'] >> 1, e['last'] & 1; tight = int(max([c['_mm'] for c in kids], default=0) + 2 * s.sp(e['px']) + SLACK * was > w)
            g = s.sp(e['gap'], tight); p = s.sp(e['px'], tight); m = max([c['_sm'] if tight else c['_mm'] for c in kids], default=1)
            cols = min(len(kids), e['cols'], max(1, (w - 2 * p + g) // max(1, m + g))) or 1
            if old and cols > old and (w - 2 * p + g - SLACK) // max(1, m + g) < cols: cols = old
            e['form'] = cols * 2 + tight; room = max(0, w - 2 * p - (cols - 1) * g)
            for j, c in enumerate(kids):
                j %= cols; a = room * j // cols; c['x'] = e['x'] + p + a + j * g; c['w'] = room * (j + 1) // cols - a
            return
        # a column, or a row that stands up
        tight = e['form'] >= 1 if k == ROW else int(e['_mm'] + SLACK * e['last'] > w)
        if k == COL: e['form'] = tight
        p = s.sp(e['px'], tight); room = max(0, w - 2 * p)
        for c in kids:
            c['x'] = e['x'] + p; c['w'] = min(room, max(c['maxw'], c['_i'])) if c['grow'] or k == ROW or c['kind'] in (TEXT, ROW, COL, GRID) else min(room, c['_i'])
            if e['flags'] & END: c['x'] += room - c['w']
            elif e['flags'] & MID and k == COL: c['x'] += (room - c['w']) // 2

    def lines(s, e, w): return max(1, -(-e['iw'] // max(1, w)))
    def tall(s, e): return e['kind'] in (COL,) or (e['kind'] == ROW and e['form'] == 10)

    def up_h(s, e):
        k = e['kind']
        if e['off']: e['_ih'] = e['_mh'] = 0; return
        if k in (BOX, TEXT):
            m = e['mh']
            if k == TEXT: m = s.lines(e, e['w']) * e['lh']
            i = max(m, e['ih'])
            if e['flags'] & HIT: m, i = max(m, s.hit), max(i, s.hit)
            e['_ih'], e['_mh'] = i, m; return
        kids = [s.n[c] for c in e['kids'] if not s.n[c]['off']]; n = len(kids); py = 2 * s.sp(e['py']); pt = 2 * s.sp(e['py'], 1); g = s.sp(e['gap']); gt = s.sp(e['gap'], 1)
        if s.tall(e):
            i = sum(c['_ih'] for c in kids) + max(0, n - 1) * g + py
            keep = [c for c in kids if c['rank'] == 0] if k == COL else kids
            m = sum(c['_mh'] for c in keep) + max(0, len(keep) - 1) * gt + pt
        elif k == GRID:
            i, m = py, pt; c = e['form'] >> 1
            for j in range(0, n, c):
                i += max(q['_ih'] for q in kids[j:j + c]) + (g if j else 0); m += max(q['_mh'] for q in kids[j:j + c]) + (gt if j else 0)
        else: i = max([c['_ih'] for c in kids], default=0) + py; m = max([c['_mh'] for c in kids], default=0) + pt
        if e['flags'] & SCROLL: m = min(m, max(e['mh'], 2 * s.hit))
        e['_mh'] = max(m, e['mh']); e['_ih'] = max(i, e['ih'], e['_mh'])

    def down_h(s, e):
        k = e['kind']; h = e['h']
        if k in (BOX, TEXT): return
        if e['off']: return
        kids = [s.n[c] for c in e['kids'] if not s.n[c]['off']]; n = len(kids)
        if n == 0: return
        if s.tall(e):
            # the same ladder downwards: closer, then without what can go, then it scrolls
            tight = 0; g = s.sp(e['gap']); p = s.sp(e['py'])
            least = lambda q, g, p: sum(c['_mh'] for c in q) + (len(q) - 1) * g + 2 * p
            if least(kids, g, p) > h:
                tight = 1; g = s.sp(e['gap'], 1); p = s.sp(e['py'], 1)
                for r in range(7, 0, -1):
                    if least(kids, g, p) <= h or k != COL: break
                    for c in kids:
                        if c['rank'] == r: c['off'] = 1
                    kids = [c for c in kids if not c['off']]
            n = len(kids)
            if n == 0: return
            need = least(kids, g, p); e['over'] = max(0, need - h); room = max(h, need) - 2 * p - (n - 1) * g
            fake = [dict(_i=c['_ih'], _mm=c['_mh'], _sm=c['_mh'], grow=c['growy'], maxw=BIG) for c in kids]
            hs = s.share(e, fake, room, 0, 0); y = e['y'] + p
            for c, q in zip(kids, hs): c['y'] = y; c['h'] = q; y += q + g
            return
        rows = e['form'] >> 1 if k == GRID else n
        big = sum(max(c['_ih'] for c in kids[j:j + rows]) for j in range(0, n, rows)); nr = -(-n // rows)
        small = sum(max(c['_mh'] for c in kids[j:j + rows]) for j in range(0, n, rows))
        t = int(big + (nr - 1) * s.sp(e['gap']) + 2 * s.sp(e['py']) > h); g = s.sp(e['gap'], t); p = s.sp(e['py'], t)
        fake = []
        for j in range(0, n, rows):
            q = kids[j:j + rows]; fake.append(dict(_i=max(c['_ih'] for c in q), _mm=max(c['_mh'] for c in q), _sm=0, grow=1, maxw=BIG))
        need = small + (nr - 1) * g + 2 * p; e['over'] = max(0, need - h)
        hs = s.share(e, fake, max(h, need) - 2 * p - (nr - 1) * g, 0, 0); y = e['y'] + p
        for r in range(nr):
            for c in kids[r * rows:(r + 1) * rows]:
                H = hs[r]
                if k == ROW and not c['growy'] and (c['kind'] in (BOX, TEXT) or c['flags'] & OWN): H = min(H, c['_ih'])
                c['h'] = H; c['y'] = y + (hs[r] - H) // 2
            y += hs[r] + g

    def solve(s, x, y, w, h):
        n = s.n
        for e in n: e['off'] = 0; e['over'] = 0
        for e in reversed(n): s.up_w(e)
        n[0].update(x=x, y=y, w=w, h=h)
        for e in n: s.down_w(e)
        for e in reversed(n): s.up_h(e)
        for e in n:
            if e['parent'] >= 0 and n[e['parent']]['off']: e['off'] = 1
            s.down_h(e)
        for e in n: e['last'] = e['form']
        return s
