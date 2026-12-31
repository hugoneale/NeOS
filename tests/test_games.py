#!/usr/bin/env python3
"""The games (pkg/solitaire, spider, freecell, hearts, chess, mines, mahjong, games), played in the simulator.
A check can only say whether a cell holds a value, so a test that must know how the cards fell asks about every value a cell can
hold and reads which question did not fail (`probe`). With the deal known, a small model of the rules here in Python finds a way
to win, and the presses that play it are sent to the real game, which has to agree at the end.
  Solitaire     a deal is won press by press; the score file then says 1 played, 1 won, and the Games app shows it
  FreeCell      a deal is solved and won; a move the rules forbid is refused; undo
  Spider        runs are built and leave the table; dealing from the stock; undo
  Minesweeper   the first press is never a mine; every safe field opened wins; a mine loses; marks
  Hearts        a whole hand against the three others: 26 points are given out (or 78 after a moon), nobody breaks a rule
  Mahjong       pairs are taken until the heap is gone, shuffling what is left when no pair is free; undo puts a pair back
  Chess         fool's mate, castling, en passant, promotion, moves the rules forbid; the computer answers and finds a mate in one
  --image       the booted system instead: each game is a program within its 256 KiB, starts from /apps and draws
Run: python3 tests/test_games.py [name ...] | --image"""
import os, random, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import Sc
import shot
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

ASSETS = None
def sim(lines):
    """run a script after setup and sign-in; the numbers of the lines whose check failed, counted within `lines` from 0"""
    global ASSETS
    if ASSETS is None: ASSETS = open('build/assets.bin', 'rb').read()
    pre = shot.login()
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(pre + lines) + '\n').encode(), capture_output=True)
    bad = set()
    for l in p.stderr.decode().split():
        if l[:1] == 'F' and l[1:].isdigit(): bad.add(int(l[1:]) - len(pre) - 1)
    if p.returncode not in (0, 1): raise RuntimeError('the simulator ended with %d: %s' % (p.returncode, p.stderr.decode()[-300:]))
    return bad
def passes(sc):
    return not sim(sc.c)
def probe(sc, cells, values):
    """what the cells of window 2 hold after script sc: {cell: value}; a cell that holds none of `values` is missing"""
    out, cells, values = {}, list(cells), list(values)
    per = max(1, 9000 // len(values))             # a failed check is told by a line number of four digits
    for i in range(0, len(cells), per):
        part = cells[i:i + per]
        qs = [(c, v) for c in part for v in values]
        bad = sim(sc.c + ['E 11 %d %d' % (2 * 128 + c, v) for c, v in qs])
        for k, (c, v) in enumerate(qs):
            if len(sc.c) + k not in bad: out[c] = v
    return out
def copy(sc):
    s = Sc(); s.c = list(sc.c); return s
W = 2 * 128                                       # the first app opened is window 2; it opens at 154, 104
WX, WY = 154, 104
def cell(s, k, v, win=2): return s.check(11, win * 128 + k, v)

RED = lambda c: (c // 13) & 1
RK = lambda c: c % 13

# ================================================================= Solitaire
class Klondike:
    """the rules as pkg/solitaire has them: piles 0 stock, 1 waste, 2-5 suits, 6-12 columns; a card is (number, face up)"""
    def __init__(s, piles): s.p = [list(x) for x in piles]; s.moves = 0
    def clone(s):
        k = Klondike(s.p); k.moves = s.moves; return k
    def can_tab(s, c, q):
        if not s.p[q]: return RK(c) == 12
        t, up = s.p[q][-1]
        return up and RED(t) != RED(c) and RK(t) == RK(c) + 1
    def can_home(s, c, f):
        if not s.p[f]: return RK(c) == 0
        t = s.p[f][-1][0]
        return t // 13 == c // 13 and RK(t) + 1 == RK(c)
    def home_for(s, c):
        for f in range(2, 6):
            if s.can_home(c, f): return f
        return 0
    def after(s):
        s.moves += 1
        for p in range(6, 13):
            if s.p[p] and not s.p[p][-1][1]: s.p[p][-1] = (s.p[p][-1][0], True)
    def move(s, p, i, q):
        s.p[q] += s.p[p][i:]; del s.p[p][i:]; s.after()
    def stock(s):
        if not s.p[0]:
            s.p[0] = [(c, False) for c, _ in reversed(s.p[1])]; s.p[1] = []
        else:
            c, _ = s.p[0].pop(); s.p[1].append((c, True))
        s.after()
    def won(s): return sum(len(s.p[f]) for f in range(2, 6)) == 52
    def first_up(s, p):
        for i, (c, up) in enumerate(s.p[p]):
            if up: return i
        return len(s.p[p])
    def options(s):
        """(weight, kind, from pile, card, to pile)"""
        o = []
        for p in [1] + list(range(6, 13)):
            if s.p[p]:
                f = s.home_for(s.p[p][-1][0])
                if f: o.append((8, 'm', p, len(s.p[p]) - 1, f))
        for p in range(6, 13):
            if not s.p[p]: continue
            i = s.first_up(p); c = s.p[p][i][0]
            for q in range(6, 13):
                if q != p and s.can_tab(c, q) and not (i == 0 and RK(c) == 12):
                    o.append((10 if i > 0 else 3, 'm', p, i, q))
        if s.p[1]:
            c = s.p[1][-1][0]
            for q in range(6, 13):
                if s.can_tab(c, q): o.append((4, 'm', 1, len(s.p[1]) - 1, q))
        return o
def klondike_solve(start, rnd, tries=400):
    for _ in range(tries):
        k, path, idle = start.clone(), [], 0
        while len(path) < 400:
            if k.won(): return path
            o = k.options()
            if o and (idle < 2 or rnd.random() < 0.9):
                tot = sum(w for w, *_ in o); r = rnd.random() * tot
                for w, kind, p, i, q in o:
                    r -= w
                    if r <= 0: break
                path.append((p, i, q)); k.move(p, i, q); idle = 0
            else:
                if not k.p[0] and not k.p[1]: break
                n = len(k.p[0]) + len(k.p[1])
                path.append('stock'); k.stock(); idle += 1
                if idle > 2 * n + 4: break
    return None
def klondike_xy(k, p, i, w=760, h=720):
    """where on the screen card i of pile p lies (the middle of its top edge strip), as sol_draw lays the table out"""
    fx, fy, fw = WX + 12, WY + 44 + 12 + 48, w - 24
    fh = WY + h - 12 - fy
    g = (fw - 7 * 72) // 8
    px = lambda j: fx + g + j * (72 + g)
    y1, y2, low = fy + 16, fy + 16 + 100 + 20, fy + fh - 36
    if p == 0: return px(0) + 36, y1 + 50
    if p == 1: return px(1) + 36, y1 + 50
    if p < 6: return px(p + 1) + 36, y1 + 50
    n = len(k.p[p])
    if n == 0: return px(p - 6) + 36, y2 + 50
    dn = k.first_up(p); up = n - dn
    dy = 26 if up < 2 else max(12, min(26, (low - y2 - 100 - dn * 8) // (up - 1)))
    y = y2
    for j in range(i): y += 8 if not k.p[p][j][1] else dy
    return px(p - 6) + 36, y + 5

def t_solitaire():
    N, C = 18, 32
    rnd = random.Random(7)
    won = False
    for attempt in range(8):
        s = Sc().app('solitaire').t(10 + attempt * 3)
        for _ in range(attempt): s.key(ord('n'), 0, 2 + attempt)
        got = probe(s, range(N, N + 13), range(53))
        sizes = [got[N + p] for p in range(13)]
        if attempt == 0: check(sizes == [24, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7], 'Solitaire deals 24 to the stock and 1 to 7 cards to the columns')
        cards = probe(s, range(C, C + 52), range(128))
        seq = [cards[C + i] for i in range(52)]
        if attempt == 0:
            check(sorted(c & 63 for c in seq) == list(range(52)), 'all 52 cards are there, each once')
            ups = [i for i, c in enumerate(seq) if c & 64]
            check(len(ups) == 7, 'only the last card of each column lies face up')
        piles, at = [], 0
        for n in sizes:
            piles.append([(c & 63, bool(c & 64)) for c in seq[at:at + n]]); at += n
        start = Klondike(piles)
        path = klondike_solve(start, rnd)
        if path is None: continue
        # play it: a press on the card, a press on the pile it goes to
        k = start.clone()
        for step in path:
            if step == 'stock':
                s.click(*klondike_xy(k, 0, 0), 2); k.stock()
            else:
                p, i, q = step
                s.click(*klondike_xy(k, p, i), 2)
                s.click(*klondike_xy(k, q, max(len(k.p[q]) - 1, 0)), 2)
                k.move(p, i, q)
        cell(s, 0, 2); cell(s, 16, k.moves)
        for f in range(2, 6): cell(s, N + f, 13)
        # the Games app is window 3: its first numbers are Solitaire's, played and won
        s.app('games').t(70)
        cell(s, 16, 1, 3); cell(s, 17, 1, 3)
        check(passes(s), 'a deal of Solitaire is won in %d steps; the score file says 1 played, 1 won and Games shows it' % k.moves)
        won = True
        break
    check(won, 'a deal that can be won was found within 8 deals')
    # rules: a card that does not fit stays where it is; undo; three cards at a time
    s = Sc().app('solitaire').t(10)
    got = probe(s, range(C, C + 52), range(128))
    piles, at = [], 0
    for n in [24, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7]:
        piles.append([(got[C + i] & 63, bool(got[C + i] & 64)) for i in range(at, at + n)]); at += n
    k = Klondike(piles)
    bad = [(p, q) for p in range(6, 13) for q in range(6, 13) if p != q and not k.can_tab(k.p[p][-1][0], q)][0]
    p, q = bad
    s.click(*klondike_xy(k, p, len(k.p[p]) - 1), 2).click(*klondike_xy(k, q, len(k.p[q]) - 1), 2)
    cell(s, 16, 0); cell(s, N + p, len(k.p[p])); cell(s, N + q, len(k.p[q]))
    s.key(ord('d'), 0, 2); cell(s, N, 23); cell(s, N + 1, 1); cell(s, 16, 1)
    s.key(ord('u'), 0, 2); cell(s, N, 24); cell(s, N + 1, 0); cell(s, 16, 0)
    s.key(ord('3'), 0, 2).key(ord('n'), 0, 2).key(ord('d'), 0, 2); cell(s, N, 21); cell(s, N + 1, 3); cell(s, 5, 3)
    check(passes(s), 'a card that does not fit stays; D turns a card and U takes that back; three at a time in the next game')

# ================================================================= FreeCell
class FreeCell:
    """piles 0-3 free places, 4-7 suits, 8-15 columns, as pkg/freecell has them, with the cards that go home by themselves"""
    def __init__(s, piles): s.p = [list(x) for x in piles]
    def key(s): return (tuple(sorted(tuple(x) for x in s.p[:4])), tuple(tuple(x) for x in s.p[4:8]), tuple(sorted(tuple(x) for x in s.p[8:])))
    def fits(s, c, t): return RED(c) != RED(t) and RK(t) == RK(c) + 1
    def can_home(s, c, f):
        if not s.p[f]: return RK(c) == 0
        t = s.p[f][-1]
        return t // 13 == c // 13 and RK(t) + 1 == RK(c)
    def home_for(s, c):
        for f in range(4, 8):
            if s.can_home(c, f): return f
        return 0
    def safe(s, c):
        if RK(c) < 2: return True
        other = [s.p[f][-1] for f in range(4, 8) if s.p[f] and RED(s.p[f][-1]) != RED(c)]
        return len(other) == 2 and all(RK(t) + 1 >= RK(c) for t in other)
    def auto(s):
        did = True
        while did:
            did = False
            for p in list(range(4)) + list(range(8, 16)):
                if s.p[p]:
                    t = s.p[p][-1]; f = s.home_for(t)
                    if f and s.safe(t): s.p[f].append(s.p[p].pop()); did = True
    def may(s, p, q):
        if p == q or not s.p[p]: return False
        c = s.p[p][-1]
        if q < 4: return not s.p[q]
        if q < 8: return s.can_home(c, q)
        return not s.p[q] or s.fits(c, s.p[q][-1])
    def move(s, p, q): s.p[q].append(s.p[p].pop()); s.auto()
    def won(s): return sum(len(s.p[f]) for f in range(4, 8)) == 52
    def moves(s):
        o = []
        srcs = [p for p in list(range(4)) + list(range(8, 16)) if s.p[p]]
        free = next((q for q in range(4) if not s.p[q]), None)
        empty = next((q for q in range(8, 16) if not s.p[q]), None)
        for p in srcs:
            c = s.p[p][-1]
            f = s.home_for(c)
            if f: o.append((p, f))
            for q in range(8, 16):
                if q != p and s.p[q] and s.fits(c, s.p[q][-1]): o.append((p, q))
            if empty is not None and not (p >= 8 and len(s.p[p]) == 1): o.append((p, empty))
            if free is not None and p >= 8: o.append((p, free))
        return o
    def cost(s):
        h = 0
        for p in range(8, 16):
            col = s.p[p]
            for i, c in enumerate(col):
                h += 2
                # a card that lies on a lower one of its suit has to be dug out
                if any(d // 13 == c // 13 and RK(d) < RK(c) for d in col[:i]): h += 3
                if i and not s.fits(c, col[i - 1]): h += 1
        return h + 3 * sum(1 for q in range(4) if s.p[q])
def freecell_solve(start, limit=150000):
    import heapq
    seen, n = {start.key()}, 0
    heap = [(start.cost(), 0, start, [])]
    while heap and n < limit:
        _, _, st, path = heapq.heappop(heap)
        if st.won(): return path
        for p, q in st.moves():
            t = FreeCell(st.p); t.move(p, q)
            k = t.key()
            if k in seen: continue
            seen.add(k); n += 1
            heapq.heappush(heap, (t.cost() + len(path) // 4, n, t, path + [(p, q)]))
    return None
def freecell_xy(k, p, w=780, h=720):
    fx, fy, fw = WX + 12, WY + 44 + 12 + 48, w - 24
    fh = WY + h - 12 - fy
    g = (fw - 8 * 72) // 9
    px = lambda j: fx + g + j * (72 + g)
    y1, y2, low = fy + 16, fy + 16 + 120, fy + fh - 36
    if p < 8: return px(p) + 36, y1 + 50
    n = len(k.p[p])
    if n == 0: return px(p - 8) + 36, y2 + 50
    dy = 26 if n < 2 else max(12, min(26, (low - y2 - 100) // (n - 1)))
    return px(p - 8) + 36, y2 + (n - 1) * dy + 40

def t_freecell():
    N, C = 18, 36
    won = False
    for attempt in range(6):
        s = Sc().app('freecell').t(10 + attempt * 2)
        for _ in range(attempt): s.key(ord('n'), 0, 2 + attempt)
        got = probe(s, range(C, C + 52), range(52))
        seq = [got[C + i] for i in range(52)]
        if attempt == 0: check(sorted(seq) == list(range(52)), 'FreeCell deals all 52 cards, each once')
        piles, at = [[] for _ in range(8)], 0
        for n in [7, 7, 7, 7, 6, 6, 6, 6]:
            piles.append(seq[at:at + n]); at += n
        start = FreeCell(piles)
        if attempt == 0:
            # a move the rules forbid: a card onto one it does not fit; then a card to a free place, and undo
            p, q = [(p, q) for p in range(8, 16) for q in range(8, 16) if p != q and not start.fits(start.p[p][-1], start.p[q][-1])][0]
            r = copy(s)
            r.click(*freecell_xy(start, p), 2).click(*freecell_xy(start, q), 2)
            cell(r, 16, 0); cell(r, N + p, len(start.p[p])); cell(r, N + q, len(start.p[q]))
            check(passes(r), 'a card that does not fit stays where it is')
        path = freecell_solve(start)
        if path is None: continue
        k = FreeCell(start.p); steps = 0
        k.auto()
        for p, q in path:
            s.click(*freecell_xy(k, p), 2).click(*freecell_xy(k, q), 2)
            k.move(p, q); steps += 1
        cell(s, 0, 2); cell(s, 16, steps)
        check(passes(s), 'a deal of FreeCell is solved and won in %d moves, cards nobody needs going home by themselves' % steps)
        won = True
        # the same deal again, one move, undo
        k = FreeCell(start.p); k.auto()
        r = Sc().app('freecell').t(10 + attempt * 2)
        for _ in range(attempt): r.key(ord('n'), 0, 2 + attempt)
        p, q = path[0]
        before = [len(x) for x in k.p]
        r.click(*freecell_xy(k, p), 2).click(*freecell_xy(k, q), 2); cell(r, 16, 1)
        r.key(ord('u'), 0, 2); cell(r, 16, 0)
        for i in range(16): cell(r, N + i, before[i])
        r.key(ord('h'), 0, 2)
        check(passes(r), 'undo puts the card back')
        break
    check(won, 'a deal of FreeCell that the test can solve was found within 6 deals')

# ================================================================= Spider (one suit)
class Spider:
    def __init__(s, cols, stock): s.c = [list(x) for x in cols]; s.stock = list(stock); s.done = 0; s.moves = 0
    def clone(s):
        k = Spider(s.c, s.stock); k.done, k.moves = s.done, s.moves; return k
    def run_from(s, p):
        col = s.c[p]; i = len(col) - 1
        while i > 0 and col[i - 1][1] and col[i - 1][0] == col[i][0] + 1: i -= 1
        return i
    def after(s):
        s.moves += 1
        for col in s.c:
            if len(col) >= 13 and all(col[-13 + j] == (12 - j, True) for j in range(13)):
                del col[-13:]; s.done += 1
            if col and not col[-1][1]: col[-1] = (col[-1][0], True)
    def move(s, p, i, q): s.c[q] += s.c[p][i:]; del s.c[p][i:]; s.after()
    def deal(s):
        for p in range(10): s.c[p].append((s.stock.pop(), True))
        s.after()
    def options(s):
        o = []
        for p in range(10):
            if not s.c[p]: continue
            i0 = s.run_from(p)
            for i in range(i0, len(s.c[p])):
                r = s.c[p][i][0]
                for q in range(10):
                    if q == p: continue
                    if s.c[q]:
                        if s.c[q][-1][0] == r + 1:
                            under = s.c[p][i - 1] if i else None
                            if i == i0:
                                if under and under[1] and under[0] == r + 1: continue
                                o.append((12 if (i == 0 or not under[1]) else 5, p, i, q))
                            elif len(s.c[q]) - s.run_from(q) + len(s.c[p]) - i > len(s.c[p]) - i0:
                                o.append((2, p, i, q))
                    elif i == i0 and i > 0:
                        o.append((3, p, i, q))
        return o
def spider_play(start, rnd, tries=300):
    best = (0, [])
    for _ in range(tries):
        k, path = start.clone(), []
        while len(path) < 600 and k.done < 8:
            o = k.options()
            if o and rnd.random() < 0.97:
                tot = sum(w for w, *_ in o); r = rnd.random() * tot
                for w, p, i, q in o:
                    r -= w
                    if r <= 0: break
                path.append((p, i, q)); k.move(p, i, q)
            elif k.stock and all(k.c):
                path.append('deal'); k.deal()
            elif not o: break
        if k.done > best[0]:
            # keep the path up to the last run that left the table
            best = (k.done, path)
            if k.done == 8: break
    return best
def spider_xy(k, p, i, w=880, h=740):
    fx, fy, fw = WX + 12, WY + 44 + 12 + 48, w - 24
    fh = WY + h - 12 - fy
    g = (fw - 10 * 72) // 11
    x = fx + g + p * (72 + g) + 36
    y, low = fy + 16, fy + fh - 100 - 40
    col = k.c[p]; n = len(col)
    if n == 0: return x, y + 50
    dn = sum(1 for c in col if not c[1])
    dy = 24 if n - dn < 2 else max(10, min(24, (low - y - 100 - dn * 8) // (n - dn - 1)))
    for j in range(i): y += 8 if not col[j][1] else dy
    return x, y + 4

def t_spider():
    N, C = 11, 22
    rnd = random.Random(11)
    s = Sc().app('spider').t(10)
    got = probe(s, range(C, C + 104), list(range(13)) + list(range(64, 77)))
    seq = [got.get(C + i, -1) for i in range(104)]
    check(-1 not in seq and sorted(c & 63 for c in seq) == sorted(list(range(13)) * 8), 'Spider with one suit deals eight runs of spades, 104 cards')
    cols, at = [], 0
    for p in range(10):
        n = 6 if p < 4 else 5
        cols.append([(c & 63, bool(c & 64)) for c in seq[at:at + n]]); at += n
    check(all(sum(1 for c in col if c[1]) == 1 for col in cols), '54 cards lie in the columns, the last of each face up, 50 wait in the stock')
    start = Spider(cols, [c & 63 for c in seq[54:]])
    done, path = spider_play(start, rnd)
    k = start.clone()
    for step in path:
        if step == 'deal':
            s.key(ord('d'), 0, 2); k.deal()
        else:
            p, i, q = step
            s.click(*spider_xy(k, p, i), 2)
            s.click(*spider_xy(k, q, max(len(k.c[q]) - 1, 0)), 2)
            k.move(p, i, q)
    cell(s, 9, k.done); cell(s, 8, k.moves)
    for p in range(10): cell(s, N + p, len(k.c[p]))
    cell(s, N + 10, len(k.stock))
    if done == 8: cell(s, 0, 2)
    check(passes(s) and done >= 1, 'Spider played for %d steps as the rules allow: %d of 8 runs built and off the table%s'
          % (len(path), done, ', the game won' if done == 8 else ''))
    # a card onto one it does not follow is refused; dealing lays ten cards; undo takes them back
    s = Sc().app('spider').t(10)
    k = start.clone()
    p, q = [(p, q) for p in range(10) for q in range(10) if p != q and k.c[q][-1][0] != k.c[p][-1][0] + 1][0]
    s.click(*spider_xy(k, p, len(k.c[p]) - 1), 2).click(*spider_xy(k, q, len(k.c[q]) - 1), 2)
    cell(s, 8, 0); cell(s, N + p, len(k.c[p]))
    s.key(27, 0, 2).key(ord('d'), 0, 2); cell(s, N + 10, 40); cell(s, N, 7)
    s.key(ord('u'), 0, 2); cell(s, N + 10, 50); cell(s, N, 6)
    s.key(ord('2'), 0, 3); cell(s, 4, 2)
    check(passes(s), 'a card that does not follow is refused; D deals ten cards, U takes them back; 2 starts a game with two suits')

# ================================================================= Minesweeper
def mines_xy(i, cs=40, w=9, h=9, ww=900, wh=640):
    top = WY + 44 + 12 + 48
    room = WY + wh - 44 - top
    bx = WX + (ww - cs * w) // 2
    by = top + (room - cs * h) // 2
    return bx + (i % w) * cs + cs // 2, by + (i // w) * cs + cs // 2

def t_mines():
    s = Sc().app('minesweeper').t(10)
    cell(s, 0, 0); cell(s, 3, 9); cell(s, 4, 9); cell(s, 5, 10)
    s.click(*mines_xy(40), 2)
    cell(s, 0, 1)
    got = probe(s, range(32, 32 + 81), [a + b for a in (0, 16, 32) for b in range(9)])
    f = [got.get(32 + i, -1) for i in range(81)]
    mines = [i for i in range(81) if f[i] & 16]
    check(-1 not in f and len(mines) == 10, 'Minesweeper lays ten mines on the small field after the first press')
    near = [i for i in mines if abs(i % 9 - 4) <= 1 and abs(i // 9 - 4) <= 1]
    check(not near and f[40] == 32, 'no mine on the field pressed first or next to it: it opens with nothing around')
    def count(i): return sum(1 for j in mines if j != i and abs(j % 9 - i % 9) <= 1 and abs(j // 9 - i // 9) <= 1)
    check(all((f[i] & 15) == count(i) for i in range(81) if i not in mines), 'every number is the count of mines around its field')
    w = copy(s)
    for i in range(81):
        if i not in mines: w.click(*mines_xy(i), 1)
    cell(w, 0, 2); cell(w, 7, 71); cell(w, 6, 10)
    w.app('games').t(70)
    cell(w, 16 + 5 * 8, 1, 3); cell(w, 17 + 5 * 8, 1, 3)
    check(passes(w), 'opening all 71 safe fields wins, every mine gets its mark, and the score file counts a win')
    l = copy(s)
    l.click(*mines_xy(mines[0]), 2); cell(l, 0, 3); cell(l, 14, mines[0] + 1)
    l.click(*mines_xy(mines[1]), 2); cell(l, 0, 3)
    l.key(ord('n'), 0, 2); cell(l, 0, 0); cell(l, 7, 0)
    check(passes(l), 'a press on a mine loses the game; N starts again')
    m = copy(s)
    closed = [i for i in range(81) if not f[i] & 32]
    m.key(203, 0, 1)
    # walk the keys to a closed field: from the middle (40) to closed[0]
    t = closed[0]
    for _ in range(abs(t // 9 - 4)): m.key(200 if t // 9 < 4 else 201, 0, 1)
    for _ in range(abs(t % 9 - 4)): m.key(202 if t % 9 < 4 else 203, 0, 1)
    cell(m, 9, t + 1)
    m.key(ord('f'), 0, 2); cell(m, 6, 1); cell(m, 32 + t, f[t] | 64)
    m.key(32, 0, 2); cell(m, 0, 1); cell(m, 32 + t, f[t] | 64)
    m.key(ord('f'), 0, 2); cell(m, 6, 0)
    m.key(ord('3'), 0, 3); cell(m, 3, 30); cell(m, 4, 16); cell(m, 5, 99)
    check(passes(m), 'F marks the field under the keys, a marked field does not open, F again takes the mark off; 3 gives 30 by 16 with 99 mines')

# ================================================================= Hearts
def t_hearts():
    s = Sc().app('hearts').t(10)
    cell(s, 0, 0)
    for p in range(4): cell(s, 24 + p, 13)
    s.key(ord('h'), 0, 2).key(ord('p'), 0, 4)
    cell(s, 0, 1)
    for p in range(4): cell(s, 24 + p, 13)
    check(passes(s), 'Hearts deals 13 cards each; three are passed on and everyone holds 13 again')
    hands = probe(s, range(32, 84), range(52))
    cards = sorted(hands.values())
    check(cards == list(range(52)), 'after passing every card is still there once')
    # the others take their time: wait for your turn, then play the card the hint names
    played = 0
    for _ in range(150):
        st = probe(s, [0, 2, 7], range(64))
        if st.get(0) != 1: break
        if st.get(2) == 0 and st.get(7) == 0:
            s.key(ord('h'), 0, 2).key(13, 0, 2); played += 1
        else: s.t(20)
    check(played == 13, 'you play 13 cards, one a trick, each the card the hint names')
    cell(s, 0, 2); cell(s, 6, 13); cell(s, 1, 1)
    for p in range(4): cell(s, 24 + p, 0)
    ok = passes(s)
    pts = probe(s, range(16, 24), range(27))
    tot, rp = [pts.get(16 + p, -1) for p in range(4)], [pts.get(20 + p, -1) for p in range(4)]
    check(ok and sum(rp) in (26, 78) and tot == rp, 'a hand of 13 tricks against the three others: %s points, 26 in all (78 after a moon)' % rp)
    s.key(13, 0, 4); cell(s, 0, 0); cell(s, 1, 1)
    for p in range(4): cell(s, 24 + p, 13)
    # a card that may not be played: in the first trick only the two of clubs may lead, or the suit must be followed
    check(passes(s), 'Enter deals the next hand, which passes to the right')
    s = Sc().app('hearts').t(10).key(ord('h'), 0, 2).key(ord('p'), 0, 4).t(200)
    # every card of your hand is tried; a refusal leaves 13 cards and names the rule
    if probe(s, [4], range(5))[4] == 0:
        mine = probe(s, range(32, 45), range(52))
        bad = [i for i in range(13) if mine[32 + i] != 27]
        s.key(203, 0, 1)
        for _ in range(bad[0]): s.key(203, 0, 1)
        s.key(13, 0, 2); cell(s, 24, 13); cell(s, 9, 2)
        check(passes(s), 'you hold the two of clubs: any other card is refused, with the rule that says so')
    else:
        lead = probe(s, range(12, 16), range(53))
        suit = [v - 1 for v in lead.values() if v][0] // 13
        mine = probe(s, range(32, 45), range(52))
        have = [i for i in range(13) if mine[32 + i] // 13 == suit]
        other = [i for i in range(13) if mine[32 + i] // 13 != suit]
        if have and other:
            s.key(203, 0, 1)
            for _ in range(other[0]): s.key(203, 0, 1)
            s.key(13, 0, 2); cell(s, 24, 13); cell(s, 9, 1)
            check(passes(s), 'a card of another suit is refused while you can follow, with the rule that says so')

# ================================================================= Mahjong
def t_mahjong():
    s = Sc().app('mahjong').t(10)
    cell(s, 0, 1); cell(s, 3, 144)
    s.key(ord('h'), 0, 2).key(13, 0, 2); cell(s, 3, 142); cell(s, 10, 1)
    s.key(ord('u'), 0, 2); cell(s, 3, 144); cell(s, 10, 0)
    check(passes(s), 'Mahjong lays 144 tiles; H and Enter take a free pair, U puts it back')
    pairs = probe(s, [12], range(200))[12]
    check(pairs >= 1, 'a new heap has free pairs (%d)' % pairs)
    # Shuffle lays what is left anew, with a pair free
    m = copy(s); m.key(ord('h'), 0, 1).key(13, 0, 1).key(ord('s'), 0, 2); cell(m, 3, 142); cell(m, 11, 1)
    check(passes(m) and probe(m, [12], range(200))[12] >= 1, 'Shuffle lays the 142 tiles left anew, with a pair free')
    # take pairs until the heap is gone; when no two free tiles are alike, shuffle what is left
    base, left, mixes = Sc().app('mahjong').t(10), 144, 0
    for rounds in range(12):
        t = copy(base)
        for _ in range(left // 2): t.key(ord('h'), 0, 1).key(13, 0, 1)
        now = probe(t, [3], range(0, 145, 2))[3]
        if now == 0: break
        for _ in range((left - now) // 2): base.key(ord('h'), 0, 1).key(13, 0, 1)
        left = now
        stuck = copy(base); cell(stuck, 12, 0)
        check(passes(stuck), 'with %d tiles left no two free tiles are alike' % left)
        base.key(ord('s'), 0, 2); mixes += 1
    final = copy(base)
    for _ in range(left // 2): final.key(ord('h'), 0, 1).key(13, 0, 1)
    cell(final, 3, 0); cell(final, 0, 2)
    final.app('games').t(70); cell(final, 16 + 6 * 8, 1, 3); cell(final, 17 + 6 * 8, 1, 3)
    check(passes(final), 'the heap is cleared and the game is won (shuffled %d times on the way)' % mixes)

# ================================================================= Chess
def sq_xy(name):
    return WX + 36 + (ord(name[0]) - 97) * 62 + 31, WY + 44 + 12 + 52 + (8 - int(name[1])) * 62 + 31
def sqn(name): return (8 - int(name[1])) * 8 + ord(name[0]) - 97
def mv(s, a, b, wait=3):
    s.click(*sq_xy(a), 2).click(*sq_xy(b), wait); return s
NOBODY = (WX + 36 + 62 * 8 + 28 + 2 * 78 + 39, WY + 44 + 12 + 52 + 80 + 18)
BLACK = (WX + 36 + 62 * 8 + 28 + 39, WY + 44 + 12 + 52 + 80 + 18)
B = 32
def t_chess():
    s = Sc().app('chess').t(10)
    back = [4, 2, 3, 5, 6, 3, 2, 4]
    for i in range(8):
        cell(s, B + i, back[i] + 8); cell(s, B + 8 + i, 9); cell(s, B + 48 + i, 1); cell(s, B + 56 + i, back[i])
    cell(s, 24, 0); cell(s, 25, 15)
    check(passes(s), 'Chess sets up the board, White to move')
    # two people: the shortest mate there is
    s = Sc().app('chess').t(10).click(*NOBODY, 3)
    mv(s, 'f2', 'f3'); mv(s, 'e7', 'e5'); mv(s, 'g2', 'g4')
    cell(s, 31, 0); cell(s, 29, 3)
    mv(s, 'd8', 'h4')
    cell(s, 31, 1); cell(s, 24, 0); cell(s, 30, 1); cell(s, B + sqn('h4'), 13)
    mv(s, 'e2', 'e4'); cell(s, 29, 4)
    check(passes(s), 'two people at the board: 1. f3 e5 2. g4 Qh4 is checkmate, and no move follows it')
    # moves the rules forbid
    s = Sc().app('chess').t(10).click(*NOBODY, 3)
    mv(s, 'e2', 'e5'); cell(s, 29, 0)
    mv(s, 'e7', 'e5'); cell(s, 29, 0)                      # not Black's turn
    mv(s, 'b1', 'd2'); cell(s, 29, 0)                      # own pawn in the way
    mv(s, 'e2', 'e4'); mv(s, 'f7', 'f6'); mv(s, 'd1', 'h5'); cell(s, 30, 1); cell(s, 29, 3)
    mv(s, 'a7', 'a6'); cell(s, 29, 3)                      # leaves the king in check
    mv(s, 'g7', 'g6'); cell(s, 29, 4); cell(s, 30, 0)
    s.key(ord('u'), 0, 2); cell(s, 29, 3); cell(s, 30, 1); cell(s, B + sqn('g7'), 9)
    check(passes(s), 'a pawn does not go three steps, nobody moves out of turn or into check; U takes a move back')
    # castling both ways, en passant, promotion
    s = Sc().app('chess').t(10).click(*NOBODY, 3)
    game = ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5', 'e1g1', 'd7d6', 'd2d4', 'c8g4', 'd4d5', 'd8d7', 'a2a4', 'e8c8']
    for m in game: mv(s, m[:2], m[2:])
    cell(s, B + sqn('g1'), 6); cell(s, B + sqn('f1'), 4); cell(s, B + sqn('h1'), 0)
    cell(s, B + sqn('c8'), 14); cell(s, B + sqn('d8'), 12); cell(s, B + sqn('a8'), 0); cell(s, 25, 0)
    # Black's pawn steps two fields, past the pawn on a5, which takes it in passing
    mv(s, 'a4', 'a5'); mv(s, 'b7', 'b5')
    cell(s, 26, sqn('b6') + 1)
    mv(s, 'a5', 'b6'); cell(s, B + sqn('b5'), 0); cell(s, B + sqn('b6'), 1); cell(s, B + sqn('a5'), 0); cell(s, 29, 17)
    for m in ['g4f3', 'b6a7', 'h7h6']: mv(s, m[:2], m[2:])
    # a pawn takes only where a piece stands; on the last row it waits to be told what to become
    mv(s, 'a7', 'b8'); cell(s, 29, 20)
    mv(s, 'a7', 'a8'); cell(s, 11, (sqn('a7') | sqn('a8') << 8) + 65536); cell(s, 29, 20)
    s.key(ord('n'), 0, 3); cell(s, B + sqn('a8'), 2); cell(s, B + sqn('a7'), 0); cell(s, 29, 21); cell(s, 30, 0); cell(s, 11, 0)
    check(passes(s), 'castling short and long, taking in passing, and a pawn that becomes a knight on the last row')
    # against the computer: it answers; and given a mate in one it plays it
    s = Sc().app('chess').t(10)
    mv(s, 'e2', 'e4', 12); cell(s, 29, 2); cell(s, 24, 0); cell(s, 9, 0)
    s.key(ord('u'), 0, 2); cell(s, 29, 0)
    check(passes(s), 'the computer answers 1. e4 with a move of its own; U takes both back')
    s = Sc().app('chess').t(10).click(*NOBODY, 3)
    mv(s, 'f2', 'f3'); mv(s, 'e7', 'e5'); mv(s, 'g2', 'g4')
    s.click(*BLACK, 12)
    cell(s, 31, 1); cell(s, B + sqn('h4'), 13)
    check(passes(s), 'handed a mate in one, the computer plays Qh4')
    s = Sc().app('chess').t(10).key(ord('h'), 0, 3)
    hint = probe(s, [17], [(a | b << 8) + 65536 for a in range(48, 64) for b in range(32, 48)])
    check(17 in hint, 'H suggests a first move for White')

def t_image():
    """the booted system: every game starts from /apps as a program of its own and draws its table"""
    import time
    from qemu_driver import Q, prog_mark
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
    for g in GAMES:
        n = os.path.getsize('build/prog/%s.bin' % g)
        check(n <= 256 * 1024, '%s is a program of %d KiB, within the 256 a program may have' % (g, (n + 1023) // 1024))
    DISK = 'build/games-test.img'
    subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
    PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
    q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max'])
    try:
        q.wait_for('B', 1, 180); time.sleep(1)
        q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
        q.wait_for('p1', 1, 600)
        time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
        q.typ(ACC); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in(ACC)
        for g in GAMES:
            # through Start, as a person would: Super, the name, Enter
            q.press('meta_l', settle=2); q.typ(NAMES.get(g, g)); time.sleep(1); q.press('ret', settle=8)
            ok = q.count(prog_mark(g)) == 1 and q.alive()
            # a hint, then a new game: the program takes keys and draws again
            q.typ('h'); time.sleep(1); q.shot('build/games-%s.ppm' % g)
            check(ok and q.alive(), '%s starts in the booted system as a program of its own' % g)
    finally:
        open('build/games-boot.log', 'w').write(q.dbg()); q.close()
NAMES = {'mines': 'minesweeper'}
GAMES = ['solitaire', 'spider', 'freecell', 'hearts', 'chess', 'mines', 'mahjong', 'games']

TESTS = {'solitaire': t_solitaire, 'freecell': t_freecell, 'spider': t_spider, 'mines': t_mines, 'hearts': t_hearts,
         'mahjong': t_mahjong, 'chess': t_chess}
if __name__ == '__main__':
    subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
    if '--image' in sys.argv: t_image()
    else:
        for n in (sys.argv[1:] or TESTS): TESTS[n]()
    print('games: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
    sys.exit(1 if fails else 0)
