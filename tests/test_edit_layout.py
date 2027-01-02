#!/usr/bin/env python3
"""Edit layout in the simulator (shell/latui.p, docs/LATTICE.md): a right click opens it, icons of the top bar and parts of a window are
dragged to another place while the rest makes room, buttons and Undo, Put back, what was changed is kept as text, and that text is read
again when something else has written it, whatever stands in it.
Run: python3 tests/test_edit_layout.py   (build the simulator first: tools/build_sim.sh)"""
import os, re, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); sys.path.insert(0, 'tools')
import shot
data = open('build/assets.bin', 'rb').read(); fails = 0
CTL, NET, VOL, BELL, POWER, LT = 320, 321, 340, 301, 36, 880
src = ''.join(open(f'shell/{f}.p').read() for f in ('desk', 'ux', 'latui', 'edit'))
def const(n): return int(re.search(rf'const {n} (\d+)', src)[1])
CTL, NET, VOL, BELL, LT = (const(n) for n in ('UX_CTL', 'UX_NET', 'UX_VOL', 'UX_BELL', 'UX_EY'))
def F(n): return ['T', 'R'] * n
def key(c): return [f'K {c} 0'] + F(2)
def drag(x0, y0, x1, y1): return [f'M {x0} {y0}'] + F(1) + [f'D {x0} {y0}'] + F(1) + [q for i in range(1, 11) for q in (f'M {x0 + (x1 - x0) * i // 10} {y0 + (y1 - y0) * i // 10}', 'T', 'R')] + F(16) + [f'U {x1} {y1}'] + F(25)
def click(x, y): return [f'M {x} {y}'] + F(1) + [f'D {x} {y}'] + F(1) + [f'U {x} {y}'] + F(25)
def sim(steps): return subprocess.run(['build/neos-sim'], input=data + ('\n'.join(shot.login() + steps) + '\n').encode(), capture_output=True)
def say(name, ok, why=''):
    global fails; print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(why)), flush=True); fails += not ok
def hits(steps):
    r = {}
    for l in sim(steps + ['R', 'L']).stderr.decode(errors='replace').split('\n'):
        if len(l) == 25 and l.replace(' ', '').isdigit():
            k, *b = map(int, l.split()); r[k] = b
    return r
def mid(b): return b[0] + b[2] // 2, b[1] + b[3] // 2
def order(h): return [k for _, k in sorted((h[k][0], k) for k in (CTL, NET, VOL, BELL) if k in h)]
def menu(x, y): return ['R', f'M {x} {y}'] + F(1) + [f'X {x} {y}'] + F(2)
EDIT = menu(900, 650) + key(202) + key(202) + key(13) + F(20)
start = F(6); h = hits(start); first = order(h); say('the top bar as it ships', len(first) == 4, first)
e = hits(start + EDIT); say('a right click and Edit layout: its bar is there', all(LT + i in e for i in range(8)), sorted(e)[-20:])
if fails: sys.exit(1)
a, b = mid(h[CTL]), mid(h[BELL]); moved = start + EDIT + drag(*a, b[0] + 10, b[1]); m = hits(moved)
say('an icon dragged past the others stands last, and they close the gap', order(m) == [k for k in first if k != CTL] + [CTL], order(m))
say('nothing in the bar lies on something else', all(m[p][0] + m[p][2] <= m[q][0] for p, q in zip(order(m), order(m)[1:])), m)
u = hits(moved + click(*mid(m[LT]))); say('Undo puts it back where it was', order(u) == first and u[CTL] == h[CTL], order(u))
hid = moved + click(*mid(m[LT + 6])); g = hits(hid); say('Hide takes it off the bar', CTL not in g, order(g))
r = hits(hid + click(*mid(m[LT + 1]))); say('Put back brings everything back', order(r) == first and r[CTL] == h[CTL], order(r))
done = moved + click(*mid(m[LT + 7])); d = hits(done); say('Done closes the bar and keeps the change', LT not in d and order(d) == order(m), order(d))
def one_step(still):
    """how far the icon is from its new place three ticks after Undo"""
    q = hits(([f'P 10 1'] if still else []) + moved + [f'M {mid(m[LT])[0]} {mid(m[LT])[1]}'] + F(1) + [f'D {mid(m[LT])[0]} {mid(m[LT])[1]}'] + F(1) + [f'U {mid(m[LT])[0]} {mid(m[LT])[1]}'] + F(2)); return abs(q[CTL][0] - h[CTL][0])
say('it travels there, and under Reduce motion it is simply there', one_step(0) > 4 and one_step(1) == 0, (one_step(0), one_step(1)))
# ---- the pencil beside the mark in the corner
PEN = const('UX_LTON'); pen = click(*mid(h[PEN])); on = start + pen; w = hits(on)
say('the pencil beside the mark opens Edit layout', all(LT + i in w for i in range(8)) and w[PEN] == h[PEN], sorted(w)[-20:])
w = hits(on + pen); say('pressed again it closes it', LT not in w and order(w) == first, sorted(w)[-20:])
say('it stands clear of the mark and of the menus', 70 <= h[PEN][0] and h[PEN][0] + h[PEN][2] <= h[31][0], (h[PEN], h[31]))
away = on + click(*mid(e[LT + 12])) + click(*mid(e[LT + 7])) + ['M 900 600'] + F(20); w = hits(away)
say('with the top bar hidden it is gone too', PEN not in w or w[PEN][1] < 0, w.get(PEN))
w = hits(away + ['K 98 1'] + F(20) + pen); say('Super+B brings the bar, and the pencil works', LT in w, sorted(w)[-20:])
w = hits(away + EDIT); say('a right click on the desktop works without the bar', LT in w, sorted(w)[-20:])
w = hits(['K 32 1', 'T', 'R', 'K 50 0'] + F(20)); say('the Tablet has no pencil', PEN not in w and 30 in w, sorted(w)[:20])
# ---- kept as text, read again
out = sim(done + F(8) + [f'X {i}' for i in range(2, 200)]).stderr; f = re.search(rb'\nX (\d+) (\d+)\n((?:\d+ \d+ \d+ \d+\n)+)', b'\n' + out)
say('the change is kept as text (layout.txt)', bool(f), out[-200:])
if f:
    no, text = int(f[1]), f[3].decode()
    def write(t): return [f'W {no} 256'] + [f'W {no} {c}' for c in t.encode()] + F(50)
    w = hits(done + write('')); say('emptied by another hand, the bar is as it ships', order(w) == first, order(w))
    w = hits(done + write('') + write(text)); say('written again, the change is back', order(w) == order(m), order(w))
    bad = '200 13 1 99999999\n200 14 2 7\n99999999999 1 1 1\n-5 x y\n200 15 9 4097\n1 2 3\n' + '200 12 1 4099 7 7\n' + 'x' * 300 + '\n200 14 2 4136\n200 15 4 4352\n'
    w = hits(done + write(bad)); o = order(w); say('nonsense in it does no harm: every icon is there, none on another', len(o) == 4 and all(w[p][0] + w[p][2] <= w[q][0] for p, q in zip(o, o[1:])), w)
# ---- the left side of the top bar, and the dock
FILES, WEB, TERM, TASK, FIND = 101, 102, 103, 253, 2
a, b = mid(h[32]), mid(h[34]); w = hits(start + EDIT + drag(*a, b[0] + 20, b[1]))
say('a menu of the top bar dragged past two others', w[33][0] < w[34][0] < w[32][0] and w[33][0] == h[32][0], [w[k] for k in range(31, 36)])
ids = (FILES, WEB, TERM, 105, 106)
a, b = mid(h[WEB]), mid(h[105]); w = hits(start + EDIT + drag(*a, b[0] + 15, b[1]))
say('an app of the dock dragged past two others', sorted(ids, key=lambda k: w[k][0]) == [FILES, TERM, 105, WEB, 106], [w[k] for k in ids])
off = start + EDIT + click(*mid(h[WEB])) + click(*mid(e[LT + 6])); w = hits(off)
say('an app taken off the dock: the dock is that much narrower', WEB not in w and h[TASK][0] - w[TASK][0] == h[1][0] * -1 + w[1][0] == 27, (h[1], w.get(1), h[TASK], w.get(TASK)))
w = hits(off + click(*mid(m[LT + 7])) + ['K 255 0'] + F(14) + [q for c in b'browser' for q in (f'K {c} 0', 'T', 'R')] + ['K 13 0'] + F(40))
say('it shows in the dock again while it runs', 800 in w, sorted(k for k in w if 99 < k < 110 or 799 < k < 805))
# ---- the two bars: attached or floating, always shown, hiding or hidden
def pick(*ks): return start + EDIT + [q for k in ks for q in click(*mid(e[LT + k]))]
DONE = click(*mid(e[LT + 7])); AWAY = ['M 900 620'] + F(20); PEEK = ['K 98 1'] + F(14); FULL = ['K 202 1'] + F(20)
def edge(y): return [f'M 900 {y}'] + F(20)
def bars(h): return BELL in h, 1 in h
w = hits(pick(9, 14) + DONE); say('attached, both stand nearer their edges', bars(w) == (True, True) and w[BELL][1] < h[BELL][1] and w[1][1] > h[1][1], (w.get(BELL), w.get(1)))
w = hits(pick(9, 14, 0, 0) + DONE); say('Undo twice: both float again', w[BELL] == h[BELL] and w[1] == h[1], w[BELL])
w = hits(pick(9, 16, 1) + DONE + AWAY); say('Put back: as they ship', w[BELL] == h[BELL] and w[1] == h[1], w.get(BELL))
auto = pick(11, 16)
say('both are there while the layout is edited', bars(hits(auto + AWAY)) == (True, True))
auto += DONE + AWAY; say('left alone they go', bars(hits(auto)) == (False, False))
say('the pointer against the upper edge brings the top bar, and only it', bars(hits(auto + edge(0))) == (True, False))
say('against the lower edge the dock', bars(hits(auto + edge(1079))) == (False, True))
say('passing by brings nothing', bars(hits(auto + ['M 900 0', 'T', 'R'] + AWAY[:1] + F(3))) == (False, False))
w = hits(auto + edge(0) + click(*mid(h[BELL])) + AWAY); say('the bar stays while what it opened is open', bars(w)[0])
hid = pick(12, 17) + DONE + AWAY; say('hidden, the edges bring nothing', bars(hits(hid + edge(0))) == bars(hits(hid + edge(1079))) == (False, False))
say('Super+B brings both and takes them away', bars(hits(hid + PEEK)) == (True, True) and bars(hits(hid + PEEK + PEEK)) == (False, False))
say('Start brings the dock', 1 in hits(hid + ['K 255 0'] + F(20)))
w = hits(hid + menu(300, 900) + key(202) + key(202) + key(13) + F(20)); say('a right click on the desktop opens Edit layout without any bar', LT in w and bars(w) == (True, True), bars(w))
def room(s):
    """the window in front: where its highest control is"""
    q = hits(s); return sorted((v[1], v[0], k) for k, v in q.items() if k >= 4096)[:1]
a, b, c = room(start + FULL), room(pick(9, 14) + DONE + FULL), room(hid + FULL)
say('a full window gets the room: most with no bar, more with one attached', c[0][0] < b[0][0] < a[0][0], (a, b, c))
# ---- the title bar of a window: one layout for all of them, with tabs or without
CLOSE, MAXI, MINI = 3001, 3002, 3003
def app(t): return ['K 255 0'] + F(14) + [q for c in t for q in (f'K {c} 0', 'T', 'R')] + ['K 13 0'] + F(40)
me = next(k >> 12 for k in h if k & 4095 == CLOSE); at = lambda q, k, w=me: q.get(w << 12 | k)
a = mid(at(h, CLOSE)); left = start + EDIT + drag(*a, a[0] - 545, a[1]); w = hits(left)
say('Close dragged to the left of a title bar, the others take its place', at(w, CLOSE)[0] < 700 and at(w, MAXI)[0] == at(h, MAXI)[0] + 46, [at(w, k) for k in (CLOSE, MAXI, MINI)])
g = hits(left + DONE + click(*mid(at(w, CLOSE)))); say('pressed there, it closes the window', at(g, CLOSE) is None)
q = hits(left + DONE + app(b'editor')); n = next(k >> 12 for k in q if k & 4095 == CLOSE and k >> 12 != me); tab = q[n << 12 | 3100][0]
say('in a window with tabs they begin behind it', at(q, CLOSE, n)[0] + 40 < tab, (at(q, CLOSE, n), tab))
g = hits(left + click(*mid(w[LT + 6]))); say('Close cannot be hidden', at(g, CLOSE) is not None)
g = hits(start + EDIT + click(*mid(at(h, MINI))) + click(*mid(e[LT + 6]))); say('another button can', at(g, MINI) is None and at(g, CLOSE) == at(h, CLOSE), at(g, MINI))
q = hits(hid + FULL); say('with no top bar a full window keeps its buttons, and they work', at(q, CLOSE) is not None and at(hits(hid + FULL + click(*mid(at(q, CLOSE)))), CLOSE) is None, at(q, CLOSE))
# ---- a menu: its entries are moved and hidden while the layout is edited. Told apart by their places: a line is higher before some
M, OPEN = 560, menu(300, 700) + F(12)
def rows(h): return [h[k][1] for k in range(M, M + 17) if k in h]
c = hits(start + OPEN); q = hits(start + EDIT + OPEN); say('a menu opens while editing, as it always is', rows(q) == rows(c) and len(rows(c)) == 11, rows(q))
x, y = mid(q[M + 3]); up = start + EDIT + OPEN + drag(x, y, x, q[M][1] + 2); w = rows(hits(up))
say('the first after a line dragged to the top: four stand together', [b - a for a, b in zip(w, w[1:])][:5] == [32, 32, 32, 41, 41], w)
cut = start + EDIT + OPEN + click(*mid(q[M + 2])) + ['K 208 0'] + F(20) + key(27) + DONE
w = hits(cut + OPEN); say('an entry hidden is not in the menu any more', len(rows(w)) == 10 and rows(w)[2] - rows(w)[1] == 41, rows(w))
w = hits(start + EDIT + OPEN + click(*mid(q[M + 9])) + ['K 208 0'] + F(20)); say('the way to change it stays', len(rows(w)) == 11, rows(w))
w = hits(start + EDIT + OPEN + click(*mid(q[M + 2])) + click(*mid(e[LT + 6])) + click(*mid(e[LT + 1])) + DONE + OPEN); say('Hide and Put back on the bar are for it too', rows(w) == rows(c), rows(w))
# ---- the buttons that cannot be used yet say why, each under a number of its own (shell/ux.p, ux_why)
g = hits(start + EDIT); off = sorted(v[0] for k, v in g.items() if 2032 <= k < 2048)
say('the six dimmed buttons are told apart', off == sorted(e[LT + i][0] for i in (0, 2, 3, 4, 5, 6)), off)
print('all passed' if not fails else f'{fails} failed'); sys.exit(fails > 0)
