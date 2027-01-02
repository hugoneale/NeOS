#!/usr/bin/env python3
"""Edit layout in the simulator (shell/latui.p, docs/LATTICE.md): a right click opens it, icons of the top bar and parts of a window are
dragged to another place while the rest makes room, buttons and Undo, Put back, what was changed is kept as text, and that text is read
again when something else has written it, whatever stands in it.
Run: python3 tests/test_edit_layout.py [parts]   (build the simulator first: tools/build_sim.sh; 10 11 runs only those parts)"""
import io, os, re, subprocess, sys, time
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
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
e = hits(start + EDIT); say('a right click and Edit layout: its tools are there', all(LT + i in e for i in range(15)), sorted(e)[-20:])
if fails: sys.exit(1)
a, b = mid(h[CTL]), mid(h[BELL]); moved = start + EDIT + drag(*a, b[0] + 10, b[1]); m = hits(moved)
done = moved + click(*mid(m[LT + 14]))
PEN = const('UX_LTON'); pen = click(*mid(h[PEN])); on = start + pen
# the card of the top bar, and of the dock: tile k of its first two groups (floating, attached, _, _, always, hides, hidden)
BARS = click(*mid(e[LT + 12])); CARD = [hits(start + EDIT + BARS * n) for n in (1, 2)]
def tile(bar, k): return BARS * (1 + bar) + click(*mid(CARD[bar][LT + 36 + k])) + click(*mid(CARD[bar][LT + 16]))
UNDO, BACK = click(*mid(e[LT])), click(*mid(e[LT + 2]))
def pick(*ks): return start + EDIT + [q for k in ks for q in (k if isinstance(k, list) else tile(*k))]
TOP_AT, DOCK_AT, TOP_AUTO, DOCK_AUTO, TOP_NO, DOCK_NO = (0, 1), (1, 1), (0, 5), (1, 5), (0, 6), (1, 6)
DONE = click(*mid(e[LT + 14])); AWAY = ['M 900 620'] + F(20); PEEK = ['K 98 1'] + F(14); FULL = ['K 202 1'] + F(20)
hid = pick(TOP_NO, DOCK_NO) + DONE + AWAY
def app(t): return ['K 255 0'] + F(14) + [q for c in t for q in (f'K {c} 0', 'T', 'R')] + ['K 13 0'] + F(40)
def part0():
    """the bar with the tools"""
    say('an icon dragged past the others stands last, and they close the gap', order(m) == [k for k in first if k != CTL] + [CTL], order(m))
    say('nothing in the bar lies on something else', all(m[p][0] + m[p][2] <= m[q][0] for p, q in zip(order(m), order(m)[1:])), m)
    u = hits(moved + click(*mid(m[LT]))); say('Undo puts it back where it was', order(u) == first and u[CTL] == h[CTL], order(u))
    hid = moved + click(*mid(m[LT + 6])); g = hits(hid); say('Hide takes it off the bar', CTL not in g, order(g))
    r = hits(hid + click(*mid(m[LT + 2]))); say('Put back brings everything back', order(r) == first and r[CTL] == h[CTL], order(r))
    d = hits(done); say('Done closes the bar and keeps the change', LT not in d and order(d) == order(m), order(d))
    def one_step(still):
        """how far the icon is from its new place three ticks after Undo"""
        q = hits(([f'P 10 1'] if still else []) + moved + [f'M {mid(m[LT])[0]} {mid(m[LT])[1]}'] + F(1) + [f'D {mid(m[LT])[0]} {mid(m[LT])[1]}'] + F(1) + [f'U {mid(m[LT])[0]} {mid(m[LT])[1]}'] + F(2)); return abs(q[CTL][0] - h[CTL][0])
    say('it travels there, and under Reduce motion it is simply there', one_step(0) > 4 and one_step(1) == 0, (one_step(0), one_step(1)))
def part1():
    """the pencil beside the mark in the corner"""
    w = hits(on)
    say('the pencil beside the mark opens Edit layout', all(LT + i in w for i in range(15)) and w[PEN] == h[PEN], sorted(w)[-20:])
    w = hits(on + pen); say('pressed again it closes it', LT not in w and order(w) == first, sorted(w)[-20:])
    say('it stands clear of the mark and of the menus', 70 <= h[PEN][0] and h[PEN][0] + h[PEN][2] <= h[31][0], (h[PEN], h[31]))
    away = on + tile(0, 6) + click(*mid(e[LT + 14])) + ['M 900 600'] + F(20); w = hits(away)
    say('with the top bar hidden it is gone too', PEN not in w or w[PEN][1] < 0, w.get(PEN))
    w = hits(away + ['K 98 1'] + F(20) + pen); say('Super+B brings the bar, and the pencil works', LT in w, sorted(w)[-20:])
    w = hits(away + EDIT); say('a right click on the desktop works without the bar', LT in w, sorted(w)[-20:])
    w = hits(['K 32 1', 'T', 'R', 'K 50 0'] + F(20)); say('the Tablet has no pencil', PEN not in w and 30 in w, sorted(w)[:20])
def part2():
    """kept as text, read again"""
    out = sim(done + F(8) + [f'X {i}' for i in range(2, 200)]).stderr; f = re.search(rb'\nX (\d+) (\d+)\n((?:\d+ \d+ \d+ \d+\n)+)', b'\n' + out)
    say('the change is kept as text (layout.txt)', bool(f), out[-200:])
    if f:
        no, text = int(f[1]), f[3].decode()
        def write(t): return [f'W {no} 256'] + [f'W {no} {c}' for c in t.encode()] + F(50)
        w = hits(done + write('')); say('emptied by another hand, the bar is as it ships', order(w) == first, order(w))
        w = hits(done + write('') + write(text)); say('written again, the change is back', order(w) == order(m), order(w))
        bad = '200 13 1 99999999\n200 14 2 7\n99999999999 1 1 1\n-5 x y\n200 15 9 4097\n1 2 3\n' + '200 12 1 4099 7 7\n' + 'x' * 300 + '\n200 14 2 4136\n200 15 4 4352\n'
        w = hits(done + write(bad)); o = order(w); say('nonsense in it does no harm: every icon is there, none on another', len(o) == 4 and all(w[p][0] + w[p][2] <= w[q][0] for p, q in zip(o, o[1:])), w)
def part3():
    """the left side of the top bar, and the dock"""
    FILES, WEB, TERM, TASK, FIND = 101, 102, 103, 253, 2
    a, b = mid(h[32]), mid(h[34]); w = hits(start + EDIT + drag(*a, b[0] + 20, b[1]))
    say('a menu of the top bar dragged past two others', w[33][0] < w[34][0] < w[32][0] and w[33][0] == h[32][0], [w[k] for k in range(31, 36)])
    ids = (FILES, WEB, TERM, 105, 106)
    a, b = mid(h[WEB]), mid(h[105]); w = hits(start + EDIT + drag(*a, b[0] + 15, b[1]))
    say('an app of the dock dragged past two others', sorted(ids, key=lambda k: w[k][0]) == [FILES, TERM, 105, WEB, 106], [w[k] for k in ids])
    off = start + EDIT + click(*mid(h[WEB])) + click(*mid(e[LT + 6])); w = hits(off)
    say('an app taken off the dock: the dock is that much narrower', WEB not in w and h[TASK][0] - w[TASK][0] == h[1][0] * -1 + w[1][0] == 27, (h[1], w.get(1), h[TASK], w.get(TASK)))
    w = hits(off + click(*mid(m[LT + 14])) + ['K 255 0'] + F(14) + [q for c in b'browser' for q in (f'K {c} 0', 'T', 'R')] + ['K 13 0'] + F(40))
    say('it shows in the dock again while it runs', 800 in w, sorted(k for k in w if 99 < k < 110 or 799 < k < 805))
def part4():
    """the two bars: attached or floating, always shown, hiding or hidden"""
    def edge(y): return [f'M 900 {y}'] + F(20)
    def bars(h): return BELL in h, 1 in h
    w = hits(pick(TOP_AT, DOCK_AT) + DONE); say('attached, both stand nearer their edges', bars(w) == (True, True) and w[BELL][1] < h[BELL][1] and w[1][1] > h[1][1], (w.get(BELL), w.get(1)))
    w = hits(pick(TOP_AT, DOCK_AT, UNDO, UNDO) + DONE); say('Undo twice: both float again', w[BELL] == h[BELL] and w[1] == h[1], w[BELL])
    w = hits(pick(TOP_AT, DOCK_AUTO, BACK) + DONE + AWAY); say('Put back: as they ship', w[BELL] == h[BELL] and w[1] == h[1], w.get(BELL))
    auto = pick(TOP_AUTO, DOCK_AUTO)
    say('both are there while the layout is edited', bars(hits(auto + AWAY)) == (True, True))
    auto += DONE + AWAY; say('left alone they go', bars(hits(auto)) == (False, False))
    say('the pointer against the upper edge brings the top bar, and only it', bars(hits(auto + edge(0))) == (True, False))
    say('against the lower edge the dock', bars(hits(auto + edge(1079))) == (False, True))
    say('passing by brings nothing', bars(hits(auto + ['M 900 0', 'T', 'R'] + AWAY[:1] + F(3))) == (False, False))
    w = hits(auto + edge(0) + click(*mid(h[BELL])) + AWAY); say('the bar stays while what it opened is open', bars(w)[0])
def part8():
    """the two bars hidden"""
    def bars(h): return BELL in h, 1 in h
    def edge(y): return [f'M 900 {y}'] + F(20)
    say('hidden, the edges bring nothing', bars(hits(hid + edge(0))) == bars(hits(hid + edge(1079))) == (False, False))
    say('Super+B brings both and takes them away', bars(hits(hid + PEEK)) == (True, True) and bars(hits(hid + PEEK + PEEK)) == (False, False))
    say('Start brings the dock', 1 in hits(hid + ['K 255 0'] + F(20)))
    w = hits(hid + menu(300, 900) + key(202) + key(202) + key(13) + F(20)); say('a right click on the desktop opens Edit layout without any bar', LT in w and bars(w) == (True, True), bars(w))
def part9():
    """the room the bars leave"""
    def room(s):
        """the window in front: where its highest control is"""
        q = hits(s); return sorted((v[1], v[0], k) for k, v in q.items() if k >= 4096)[:1]
    a, b, c = room(start + FULL), room(pick(TOP_AT, DOCK_AT) + DONE + FULL), room(hid + FULL)
    say('a full window gets the room: most with no bar, more with one attached', c[0][0] < b[0][0] < a[0][0], (a, b, c))
def part5():
    """the title bar of a window: one layout for all of them, with tabs or without"""
    CLOSE, MAXI, MINI = 3001, 3002, 3003
    me = next(k >> 12 for k in h if k & 4095 == CLOSE); at = lambda q, k, w=me: q.get(w << 12 | k)
    a = mid(at(h, CLOSE)); left = start + EDIT + drag(*a, a[0] - 545, a[1]); w = hits(left)
    say('Close dragged to the left of a title bar, the others take its place', at(w, CLOSE)[0] < 700 and at(w, MAXI)[0] == at(h, MAXI)[0] + 46, [at(w, k) for k in (CLOSE, MAXI, MINI)])
    g = hits(left + DONE + click(*mid(at(w, CLOSE)))); say('pressed there, it closes the window', at(g, CLOSE) is None)
    q = hits(left + DONE + app(b'editor')); n = next(k >> 12 for k in q if k & 4095 == CLOSE and k >> 12 != me); tab = q[n << 12 | 3100][0]
    say('in a window with tabs they begin behind it', at(q, CLOSE, n)[0] + 40 < tab, (at(q, CLOSE, n), tab))
    g = hits(left + click(*mid(w[LT + 6]))); say('Close cannot be hidden', at(g, CLOSE) is not None)
    g = hits(start + EDIT + click(*mid(at(h, MINI))) + click(*mid(e[LT + 6]))); say('another button can', at(g, MINI) is None and at(g, CLOSE) == at(h, CLOSE), at(g, MINI))
    q = hits(hid + FULL); say('with no top bar a full window keeps its buttons, and they work', at(q, CLOSE) is not None and at(hits(hid + FULL + click(*mid(at(q, CLOSE)))), CLOSE) is None, at(q, CLOSE))
def part6():
    """a menu: its entries are moved and hidden while the layout is edited. Told apart by their places: a line is higher before some"""
    M, OPEN = 560, menu(300, 700) + F(12)
    def rows(h): return [h[k][1] for k in range(M, M + 17) if k in h]
    c = hits(start + OPEN); q = hits(start + EDIT + OPEN); say('a menu opens while editing, as it always is', rows(q) == rows(c) and len(rows(c)) == 11, rows(q))
    x, y = mid(q[M + 3]); up = start + EDIT + OPEN + drag(x, y, x, q[M][1] + 2); w = rows(hits(up))
    say('the first after a line dragged to the top: four stand together', [b - a for a, b in zip(w, w[1:])][:5] == [32, 32, 32, 41, 41], w)
    cut = start + EDIT + OPEN + click(*mid(q[M + 2])) + ['K 208 0'] + F(20) + key(27) + DONE
    w = hits(cut + OPEN); say('an entry hidden is not in the menu any more', len(rows(w)) == 10 and rows(w)[2] - rows(w)[1] == 41, rows(w))
    w = hits(start + EDIT + OPEN + click(*mid(q[M + 9])) + ['K 208 0'] + F(20)); say('the way to change it stays', len(rows(w)) == 11, rows(w))
    w = hits(start + EDIT + OPEN + click(*mid(q[M + 2])) + click(*mid(e[LT + 6])) + click(*mid(e[LT + 2])) + DONE + OPEN); say('Hide and Put back on the bar are for it too', rows(w) == rows(c), rows(w))
def part7():
    """the buttons that cannot be used yet say why, each under a number of its own (shell/ux.p, ux_why)"""
    g = hits(start + EDIT); off = sorted(v[0] for k, v in g.items() if 2032 <= k < 2048)
    say('the seven dimmed tools are told apart', off == sorted(e[LT + i][0] for i in range(7)), off)
# what things look like: colour, form, see-through, shadow, size of the text, for one thing, all of its kind or everything (shell/style.p)
def pic(steps): return Image.open(io.BytesIO(sim(steps + F(20) + ['S']).stdout)).convert('RGB')
def near(a, b, d=40): return sum(abs(p - q) for p, q in zip(a, b)) <= d
def blue(c): return c[2] > c[0] + 25 and sum(c) < 330
def green(c): return c[1] > c[0] + 25 and c[1] > c[2]
def tint(c): return c[1] > c[0] + 5 and c[1] > c[2] + 3
def more(a, b): return a[1] - a[0] > b[1] - b[0] + 5
def go(s, *ks):
    """one press after the other, each where its place is by then"""
    for k in ks: s = s + click(*mid(hits(s)[LT + k]))
    return s
COLOUR, SCOPE, SWATCH = 7, 17, 24
TOPP, DOCKP, WINP = (700, 20), (1282, 1036), (1100, 395)      # a bare place of the top bar, the dock and the window
def part10():
    """the colour and the form of the dock, of all bars and of everything"""
    dock = start + EDIT + click(950, 1040); b = pic(dock); one = go(dock, COLOUR, SWATCH + 2); a = pic(one)
    say('the dock alone is dark blue', blue(a.getpixel(DOCKP)) and near(a.getpixel(TOPP), b.getpixel(TOPP)), (a.getpixel(DOCKP), a.getpixel(TOPP)))
    u = pic(one + UNDO); say('Undo: as it was', near(u.getpixel(DOCKP), b.getpixel(DOCKP), 6), u.getpixel(DOCKP))
    u = pic(one + UNDO + click(*mid(e[LT + 1]))); say('Redo: dark blue again', blue(u.getpixel(DOCKP)), u.getpixel(DOCKP))
    both = go(dock, COLOUR, SCOPE + 1, SWATCH + 2); a = pic(both); say('All bars: both', blue(a.getpixel(DOCKP)) and blue(a.getpixel(TOPP)) and not blue(a.getpixel(WINP)), [a.getpixel(q) for q in (DOCKP, TOPP, WINP)])
    a = pic(both + BACK + DONE); u = pic(start + EDIT + DONE); say('Put back: as it ships', all(near(a.getpixel(q), u.getpixel(q), 6) for q in (DOCKP, TOPP)), [a.getpixel(q) for q in (DOCKP, TOPP)])
def part11():
    """a window, a button, and everything"""
    win = start + EDIT + click(1000, 345); b = pic(win); one = go(win, COLOUR, SWATCH + 3); a = pic(one + DONE); u = pic(start + EDIT + DONE)
    say('the window has a tint of green, and keeps it after Done', tint(a.getpixel(WINP)) and near(a.getpixel(DOCKP), u.getpixel(DOCKP), 12), (a.getpixel(WINP), a.getpixel(DOCKP), u.getpixel(DOCKP)))
    a = pic(go(win, COLOUR, SCOPE + 2, SWATCH + 3) + DONE)
    say('Everything: window, bar and dock all turn to green', all(more(a.getpixel(q), u.getpixel(q)) for q in (WINP, TOPP, DOCKP)), [(a.getpixel(q), u.getpixel(q)) for q in (WINP, TOPP, DOCKP)])
    t = F(4) + [q for c in b'dark blue' for q in (f'K {c} 0', 'T', 'R')] + ['K 13 0']
    a = pic(win + click(*mid(e[LT + 13])) + t); say('said in words: the window is dark blue', a.getpixel(WINP)[2] > a.getpixel(WINP)[0] + 15 and sum(a.getpixel(WINP)) < 200, a.getpixel(WINP))
    a = pic(win + click(*mid(e[LT + 13])) + [q for c in b'xyzzy' for q in (f'K {c} 0', 'T', 'R')] + ['K 13 0']); say('words it does not know change nothing', near(a.getpixel(WINP), b.getpixel(WINP), 6), a.getpixel(WINP))
def part12():
    """the size of the text"""
    s = go(start + EDIT, 10); w = hits(s); g = [k for k in range(36 + 9 * 4, 40 + 9 * 4) if LT + k in w]
    say('it offers two sizes', len(g) == 2, g)
    big = s + click(*mid(w[LT + g[1]])); a = hits(big); say('Large: the words of the bar take more room', a[31][2] > h[31][2], (a[31], h[31]))
    a = hits(big + UNDO); say('Undo: as it was', a[31] == h[31], (a[31], h[31]))
    a = hits(big + click(*mid(e[LT + 2])) + DONE); say('Put back too', a[31] == h[31], (a[31], h[31]))
def part13():
    """the settings on a page of Settings (apps/setpages.p, laid out by Lattice): moved, hidden, and there again after Put back"""
    page = next(int(l.split()[2]) for l in open('build/setmap.p') if l.startswith('const SP_DISPLAY '))
    s = start + app(b'settings') + [f'o {page}'] + F(3); q = hits(s)
    ARROW = lambda q: next((v[1] for k, v in q.items() if 600 <= k & 4095 < 664 and k >> 12), None)      # the arrow of Night light: where its row stands
    SLIDE = lambda q: next((v for k, v in q.items() if k & 4095 == 20 and k >> 12), None)                 # the slider of Brightness, the first
    say('the page is there', ARROW(q) and SLIDE(q) and ARROW(q) > SLIDE(q)[1], sorted(q)[-9:])
    if not ARROW(q): return
    x, y = SLIDE(q)[0] - 300, ARROW(q) + 17; ed = s + EDIT[:0] + pen + F(10)
    w = hits(ed + drag(x, y, x, SLIDE(q)[1] - 20) + DONE); say('Night light dragged above Brightness stands there', ARROW(w) and ARROW(w) < SLIDE(w)[1], (ARROW(w), SLIDE(w)))
    gone = ed + click(x, y) + ['K 208 0'] + F(20); w = hits(gone + DONE); say('hidden with Delete it is not on the page', ARROW(w) is None and SLIDE(w) == SLIDE(q), (ARROW(w), SLIDE(w)))
    w = hits(gone + UNDO + DONE); say('Undo brings it back to its place', ARROW(w) == ARROW(q), (ARROW(w), ARROW(q)))
def part14():
    """the tools and parts of an app (apps/frame.p): in Notes one is hidden, moved, and there again; in a narrow window nothing stands outside it"""
    own = lambda steps: {k & 4095: v for k, v in hits(steps).items() if k >> 12}      # the places to press in windows; 999 is the window itself
    s = start + app(b'notes'); q = own(s); ok = all(k in q for k in (2, 3, 6)); say('Notes has its row of tools', ok, q)
    if not ok: return
    ed = s + pen + F(10); gone = ed + click(*mid(q[2])) + ['K 208 0'] + F(20)
    w = own(gone + DONE); say('the first tool hidden with Delete is gone, the others stay', 2 not in w and 3 in w and 6 in w, sorted(w))
    w = own(gone + UNDO + DONE); say('Undo brings it back to its place', w.get(2) == q[2], (w.get(2), q[2]))
    w = own(ed + drag(*mid(q[2]), q[6][0] + q[6][2] - 4, mid(q[6])[1]) + DONE); say('dragged past the others it stands after them', w[2][0] > w[6][0] and w[3][0] < q[3][0], (w[2], w[3], w[6]))
    def narrow(name):
        o = start + app(name); x, y, wd, h = own(o)[999]
        t = own(o + drag(x + wd - 1, y + h - 60, x + 300, y + h - 60)); bx, by, bw, bh = t[999]
        return name.decode(), bw, wd, {k: v for k, v in t.items() if v[0] < bx - 8 or v[0] + v[2] > bx + bw + 8}
    with ThreadPoolExecutor(4) as ex:
        for name, bw, wd, out in ex.map(narrow, (b'notes', b'files', b'calc', b'paint', b'calendar', b'writer', b'music', b'pdf reader')):
            say(f'{name}: in the narrowest window every control stands inside it', bw < wd - 60 and not out, (bw, wd, out))
# every part starts from the same few screens, so they are looked at once and the parts run side by side
def run(f):
    global fails; r, w = os.pipe(); pid = os.fork()
    if pid: os.close(w); return f, r, pid
    os.close(r); os.dup2(w, 1); fails = 0
    t = time.time()
    try: f()
    except Exception as x: say(f'{f.__doc__}: went through', False, repr(x))
    print(f'  {f.__doc__}: {time.time() - t:.0f} s'); sys.stdout.flush(); os._exit(min(fails, 99))
busy = []
todo = [part4, part5, part14, part13, part9, part8, part10, part11, part12, part0, part1, part2, part3, part6, part7]
only = [a for a in sys.argv[1:]]
if only: todo = [f for f in todo if f.__name__[4:] in only]
while todo or busy:
    while todo and len(busy) < (os.cpu_count() or 2): busy.append(run(todo.pop(0)))
    f, r, pid = busy.pop(0); print(os.fdopen(r).read(), end='', flush=True); fails += os.waitpid(pid, 0)[1] >> 8
print('all passed' if not fails else f'{fails} failed'); sys.exit(fails > 0)
