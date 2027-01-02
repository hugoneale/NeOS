#!/usr/bin/env python3
"""The tabs of a window (shell/tabs.p, tabrow.p, tabhand.p; apps/tabs.p; docs/TABS.md), in the simulator: opened, closed, brought back, moved,
torn off into a window of their own, put into another window, grouped, pinned, by mouse and by key; and that what is in a tab goes along
and unsaved work is never lost.   Run: python3 tests/test_tabs.py [--built] [part of a case's name]"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
import shot
if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
DATA = open('build/assets.bin', 'rb').read()
CT, CS, C = 4, 12, 4                      # Ctrl, Ctrl+Shift
PLACE = {n: 201 + 38 * i for i, n in enumerate(('Home', 'Documents', 'Pictures', 'Desktop', 'Downloads', 'System'))}

class T(Sc):
    def look(s): s.c += ['T', 'R', 't']; return s          # one snapshot
    def rest(s): s.c += ['T', 'T', 'R'] * 8; return s       # the row comes to rest
    def pull(s, *pts, up=True, down=True, step=5):
        x0, y0 = pts[0]
        if down: s.c += [f'M {x0} {y0}', 'T', 'R', f'D {x0} {y0}', 'T', 'R']
        for x1, y1 in pts[1:]:
            for i in range(1, step + 1): s.c += [f'M {x0 + (x1 - x0) * i // step} {y0 + (y1 - y0) * i // step}', 'T', 'R']
            x0, y0 = x1, y1
        if up: s.c += [f'U {x0} {y0}'] + ['T', 'R'] * 3
        return s
    def right(s, x, y): s.c += [f'M {x} {y}', 'T', 'R', f'X {x} {y}', 'T', 'R']; return s
    def mid(s, x, y): s.c += ['R', f'm {x} {y}', 'T', 'R']; return s
    def ctrl(s, x, y, m=4): s.c += [f'O {m}']; s.click(x, y); s.c += ['O 0']; return s
def files(*names):
    """Files at 154,104 with a tab for each of these places"""
    s = T().app('files').t(16)
    for i, n in enumerate(names):
        if i: s.key(116, CT, 8)
        if n != 'Home': s.click(255, PLACE[n]).t(4)
    s.c += ['T', 'R'] * 6
    return s
def editor(*texts):
    s = T().app('editor').t(16)
    for i, n in enumerate(texts):
        if i: s.key(116, CT, 8)
        s.typ(n)
    s.c += ['T', 'R'] * 6
    return s

def snaps(s):
    """every snapshot: a list of windows, back to front as numbered: (id, x, y, w, h, shown, [(slot, group, flags, x, w, name)], {group: (colour, folded, name)})"""
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + s.c) + '\n').encode(), capture_output=True)
    assert p.returncode == 0, 'the simulator ended with %d %s' % (p.returncode, p.stderr[-200:])
    out = []; want = s.c.count('t')
    lines = [l for l in p.stderr.decode(errors='replace').split('\n') if l[:2] in ('W ', 't ', 'g ', '= ')]
    cur = None
    for l in lines:
        f = l.split(' ')
        if f[0] == '=': cur = []; out.append(cur)
        elif f[0] == 'W': v = list(map(int, f[1:8])); cur.append([v[0], v[1], v[2], v[3], v[4], v[5], [], {}])
        elif f[0] == 't': cur[-1][6].append((*map(int, f[1:6]), ' '.join(f[6:])))
        else: cur[-1][7][int(f[1])] = (int(f[2]), int(f[3]), ' '.join(f[7:]), int(f[6]))
    assert len(out) == want, (len(out), want)
    return out
def names(w): return [t[5] for t in w[6]]
def front(w): return [t[5] for t in w[6] if t[0] == w[5]][0]
def groups(w): return [w[7][t[1]][2] if t[1] else '-' for t in w[6]]
def all_(sn): return [names(w) for w in sn]

CASES = []
def case(name, s, *want):
    """want: for each snapshot a function of it, or the names of the tabs of each window"""
    CASES.append((name, s, want))
def is_(*wins, fr=None):
    def f(sn): return all_(sn) == [list(w) for w in wins] and (fr is None or [front(w) for w in sn] == list(fr))
    f.says = '%s %s' % (wins, fr); return f
def cmd(s, *c): s.c += list(c); return s
def has(what, fn): fn.says = what; return fn

A, B, D = 'Documents', 'Pictures', 'Desktop'
X = [230, 462, 694, 926]                  # on the names of the first four tabs of a window at 154
Y = 130
# ---- keys
case('Ctrl+T opens one at home and shows it', files(A).look().key(116, CT, 8).look(), is_([A], fr=[A]), is_([A, 'Home'], fr=['Home']))
case('Ctrl+W closes it, the neighbour shows', files(A, B, D).key(119, CT, 6).look(), is_([A, B], fr=[B]))
case('Ctrl+Shift+T brings it back where it was looking', files(A, B, D).key(119, CT, 6).key(119, CT, 6).key(116, CS, 6).look().key(116, CS, 6).look(), is_([A, B]), is_([A, B, D], fr=[D]))
case('Ctrl+Tab, Ctrl+Shift+Tab, Ctrl+1, Ctrl+9', files(A, B, D).key(9, CT, 4).look().key(9, CS, 4).look().key(49, CT, 4).look().key(57, CT, 4).look(), is_([A, B, D], fr=[A]), is_([A, B, D], fr=[D]), is_([A, B, D], fr=[A]), is_([A, B, D], fr=[D]))
case('F6 goes round the controls, Enter on a tab shows it', files(A, B, D).key(217, 0, 3).look().key(217, 0, 1).key(9, CT, 1).key(217, 0, 1).key(13, 0, 6).look(), has('the ring stays on the keys', lambda sn: front(sn[0]) == D), is_([A, B, D], fr=[A]))
case('Ctrl+PgUp and PgDn, with Shift the tab moves', files(A, B, D).key(210, CT, 4).look().key(210, CS, 4).look().key(211, CS, 4).key(211, CS, 4).look(), is_([A, B, D], fr=[B]), is_([B, A, D], fr=[B]), is_([A, D, B], fr=[B]))
case('Ctrl+N opens another window', files(A).key(110, CT, 10).look(), is_([A], ['Home']))
case('the last tab closes the window', files(A).key(119, CT, 20).look(), is_())
# ---- mouse
case('the plus button, a click on a tab, its close button', files(A).click(154 + 262, Y).t(4).look().click(X[0], Y).t(4).look().click(154 + 226, Y).t(8).look(), is_([A, 'Home'], fr=['Home']), is_([A, 'Home'], fr=[A]), is_(['Home']))
case('the middle button closes', files(A, B, D).mid(X[1], Y).t(6).look(), is_([A, D], fr=[D]))
case('closing one by one: the next button comes under the pointer', files(A, B, D, 'Downloads').click(154 + 226, Y).rest().click(154 + 226, Y).t(4).look(), is_([D, 'Downloads']))
case('a tab moves along the row, both ways', files(A, B, D).pull((X[0], Y), (X[1] + 20, Y)).look().pull((X[2], Y), (X[0] - 20, Y)).look(), is_([B, A, D], fr=[A]), is_([D, B, A], fr=[D]))
case('Escape puts it back', files(A, B, D).pull((X[0], Y), (X[2], Y), up=False).look().key(27, 0, 3).look(), is_([B, D, A]), is_([A, B, D]))
case('a press that hardly moves is a click', files(A, B).pull((X[0], Y), (X[0] + 3, Y + 2)).look(), is_([A, B], fr=[A]))
# ---- off and on
off = lambda: files(A, B, D).pull((X[1], Y), (X[1] + 40, 300), (900, 520))
case('torn off it is a window, with what it showed', off().look(), has('two windows, Pictures under the pointer', lambda sn: all_(sn) == [[A, D], [B]] and abs(sn[1][1] - 814) < 12 and abs(sn[1][2] - 496) < 4 and sn[1][3:5] == [1180, 700]))
case('the window goes on being a window', off().pull((1300, 516), (1000, 400)).look(), has('it moved by -300', lambda sn: abs(sn[1][1] - 514) < 12))
case('back into the row, between the others', off().pull((900, 520), (700, 300), (X[1], Y)).look(), is_([A, B, D], fr=[B]))
case('shown there before it is let go, and out again', off().pull((900, 520), (700, 300), (X[1], Y), up=False).look().pull((X[1], Y), (600, 330), down=False).look(), is_([A, B, D], fr=[B]), has('two again', lambda sn: all_(sn) == [[A, D], [B]]))
case('Escape while it is torn off: all as before', files(A, B, D).pull((X[1], Y), (700, 400), up=False).look().key(27, 0, 8).look(), has('two', lambda sn: len(sn) == 2), is_([A, B, D], fr=[B]))
case('Escape over another row: back to its own', off().pull((900, 520), (700, 300), (X[1], Y), up=False).key(27, 0, 8).look(), has('two', lambda sn: all_(sn) == [[A, D], [B]]))
case('the only tab takes its window along and joins', files(A).key(110, CT, 10).pull((188 + 76, 164), (700, 500), (X[1], Y)).t(6).look(), is_([A, 'Home'], fr=['Home']))
case('not into a window of another app', files(A, B).app('settings').t(20).pull((188 + 76, 164), (500, 300), (600, Y)).look(), has('Settings keeps its window', lambda sn: [len(w[6]) for w in sn] == [2, 1]))
case('out of a maximised window it has the size from before', files(A, B).t(2).click(1100, Y, 1).click(1100, Y).t(20).look().pull((100, 90), (600, 400)).t(6).look(), has('maximised', lambda sn: sn[0][3] == 1920), has('two, the new one small', lambda sn: all_(sn) == [[B], [A]] and sn[1][3] == 1180))
# ---- groups
grp = lambda: files(A, B, D, 'Downloads').click(X[0], Y).ctrl(X[1], Y).right(X[0], Y).click(X[0] + 100, 293).typ('Work').key(13, 0, 6)
case('two chosen with Ctrl become a group with a name', grp().look(), has('Work Work - -', lambda sn: groups(sn[0]) == ['Work', 'Work', '-', '-'] and all_(sn) == [[A, B, D, 'Downloads']]))
case('its name folds it; the tab in front is never folded away', grp().click(180, Y).t(6).look().click(180, Y).t(6).look(), has('folded, Desktop shows', lambda sn: sn[0][7][1][1] == 1 and front(sn[0]) == D), has('open', lambda sn: sn[0][7][1][1] == 0))
case('a tab dragged between its tabs joins it, dragged away it leaves', grp().pull((1000, Y), (400, Y)).look().pull((400, Y), (1040, Y)).look(), has('Work x3', lambda sn: groups(sn[0]) == ['Work'] * 3 + ['-']), has('Work x2', lambda sn: groups(sn[0]) == ['Work', 'Work', '-', '-']))
case('the name moves the group', grp().pull((180, Y), (760, Y)).look(), has('at the end, whole', lambda sn: groups(sn[0]) == ['-', '-', 'Work', 'Work'] and names(sn[0])[2:] == [A, B]))
case('and takes it into a window of its own, and back', grp().pull((180, Y), (300, 400), (700, 560)).look().pull((700, 560), (600, 300), (560, Y)).look(), has('Work in the new window', lambda sn: all_(sn) == [[D, 'Downloads'], [A, B]] and groups(sn[1]) == ['Work'] * 2), has('whole again', lambda sn: len(sn) == 1 and sorted(groups(sn[0])) == ['-', '-', 'Work', 'Work']))
case('its box: another colour, ungroup', grp().right(180, Y).click(154 + 10 - 8 + 18 + 30 * 4 + 11, 229).look().key(27, 0, 2).right(180, Y).click(300, 154 + 107 + 34 + 16 + 74).look(), has('rose', lambda sn: sn[0][7][1][0] == 4), has('no group', lambda sn: groups(sn[0]) == ['-'] * 4))
# ---- the Terminal: its tabs are named after their folders, and two of them can share the window (apps/termwin.p)
def hit(s, n): s.c += ['R', f'h {n}', 'T', 'g 2', 'T', 'g 3'] + ['T', 'R'] * 6; return s      # a press on a control by its number (shell/ui.p, UX_)
def term(*dirs):
    s = T().app('term').t(16)
    for i, n in enumerate(dirs):
        if i: s.key(116, CT, 10)
        if n != 'Home': s.typ('cd /home/neo/' + n).key(13, 0, 4)
    s.c += ['T', 'R'] * 6
    return s
case('Terminal: tabs with the names of their folders, the keys as anywhere', term('Documents', 'Pictures').look().key(49, CT, 6).look().key(119, CT, 8).look(), is_([A, B], fr=[B]), is_([A, B], fr=[A]), is_([B]))
case('Terminal: a tab pulled out is a window', term('Documents', 'Pictures').pull((X[1], Y), (X[1] + 40, 300), (1400, 560)).look(), has('two windows', lambda sn: all_(sn) == [[A], [B]]))
case('Terminal: held over the right half a tab comes in beside the one that shows', term('Documents', 'Pictures').key(49, CT, 6).pull((X[1], Y), (X[1] + 40, 300), (900, 450)).t(6).look(), has('one window with one tab', lambda sn: all_(sn) == [[A + ' + ' + B]]))
case('a group has a picture; pressed again it goes', hit(hit(grp().right(180, Y), 783).look(), 783).look(), has('picture 4', lambda sn: sn[0][7][1][3] == 4), has('none', lambda sn: sn[0][7][1][3] == 0))
# ---- the menu
def menu(y): return lambda s: s.right(X[1], Y).click(X[1] + 80, Y + y).rest()
case('pinned it is small and first; closing the others leaves it', menu(131)(files(A, B, D)).look().right(560, Y).click(640, Y + 236).rest().look(), has('Pictures first and small', lambda sn: names(sn[0])[0] == B and sn[0][6][0][4] < 60 and sn[0][6][0][2] & 1), has('Pictures and one more', lambda sn: len(sn[0][6]) == 2 and names(sn[0])[0] == B))
case('duplicate; move to a new window', menu(58)(files(A, B)).look().right(X[1], Y).click(X[1] + 80, Y + 90).t(10).look(), is_([A, B, B], fr=[B]), has('two windows', lambda sn: sorted(map(tuple, all_(sn))) == [(A, B), (B,)]))
# ---- what is in them
case('text goes along, saved or not', editor('one', 'two', 'three').pull((230, Y), (500, 420)).key(97, CT).key(99, CT).key(9, CT, 2).look(), has('unsaved, all three', lambda sn: [len(w[6]) for w in sn] == [2, 1] and all(t[2] & 2 for w in sn for t in w[6])))
case('closing one with unsaved text asks first', editor('one', 'two').key(119, CT, 6).look().key(27, 0, 4).look(), has('still there', lambda sn: len(sn[0][6]) == 2), has('and after Escape', lambda sn: len(sn[0][6]) == 2))
case('closing the window asks for each', editor('one', 'two').key(119, CS, 6).look(), has('still there', lambda sn: len(sn[0][6]) == 2))
def full():
    s = files('Home')
    for i in range(34): s.key(116, CT, 1)
    return s.t(10)
case('32 and no more; every one can still be shown', full().look().key(49, CT, 3).look(), has('32', lambda sn: len(sn[0][6]) == 32 and max(t[3] + t[4] for t in sn[0][6]) < 1180 - 138), has('first', lambda sn: sn[0][5] == 0))

# ---- at the side (shell/tabside.p): rows of 38 from 88 below the window's top
R = [211 + 38 * i for i in range(12)]
def side(s): return s.right(X[0], Y).click(X[0] + 80, Y + 341).rest()
def rows(sn, i=0): return [(t[3], t[4]) for t in sn[i][6]]
case('at the side they stand below each other, and on top again', side(files(A, B, D)).look().right(300, R[1]).click(380, R[1] + 341).rest().look(), has('rows', lambda sn: rows(sn) == [(88, 38), (126, 38), (164, 38)] and front(sn[0]) == D), has('a row', lambda sn: sn[0][6][0][3] == 10 and sn[0][6][0][4] == 232))
case('the app beside them hears the pointer where it draws', side(files(A, B)).click(255 + 264, PLACE[D]).t(4).look(), is_([A, D]))
case('a click shows a tab, its cross closes it, the foot brings it back', side(files(A, B, D)).click(260, R[0]).t(4).look().click(391, R[1]).t(6).look().click(260, 780).t(8).look(), is_([A, B, D], fr=[A]), is_([A, D], fr=[A]), is_([A, B, D], fr=[B]))
case('one is moved down the column', side(files(A, B, D)).pull((260, R[0]), (270, R[2] + 6)).look(), is_([B, D, A], fr=[A]))
case('out of the column it is a window with its tabs at the side, and back into the column', side(files(A, B, D)).pull((260, R[1]), (500, 300), (1100, 500)).t(6).look().pull((1100, 500), (700, 400), (300, R[0] - 8)).t(8).look(), has('two windows, both at the side', lambda sn: sorted(map(tuple, all_(sn))) == [(A, D), (B,)] and all(w[6][0][3] == 88 for w in sn)), has('one again', lambda sn: len(sn) == 1 and sorted(names(sn[0])) == sorted([A, B, D]) and names(sn[0])[0] == B))
case('Escape brings it back into its place in the column', side(files(A, B, D)).pull((260, R[1]), (500, 300), (1100, 500), up=False).key(27).rest().look(), is_([A, B, D]))
case('a group: named, folded, open again', side(files(A, B, D)).right(300, R[0]).click(380, R[0] + 151).typ('Work').key(13).rest().look().click(230, R[0]).rest().look().click(230, R[0]).rest().look(), has('Work - -', lambda sn: groups(sn[0]) == ['Work', '-', '-'] and rows(sn)[0] == (126, 38)), has('no room for it', lambda sn: rows(sn)[0][1] == 0 and rows(sn)[1][0] == 126), has('open', lambda sn: rows(sn)[0][1] == 38))
def pins(n):
    s = side(files(A, B, D, 'Downloads', 'System'))
    for i in range(n):
        y = R[i] if not i else 88 + 104 + 48 + 18 + 38 * 0
        s.right(300, y).click(380, y + 119).rest()
    return s
case('pinned ones stand four to a row above the others', pins(2).look(), has('two pins', lambda sn: [t[2] & 1 for t in sn[0][6]] == [1, 1, 0, 0, 0] and rows(sn)[2][0] == 136))
case('the search leaves what it finds; Enter shows it', side(files(A, B, D)).click(300, 167).typ('pic').rest().look().key(13).rest().look(), has('only Pictures', lambda sn: [w for _, w in rows(sn)] == [0, 38, 0]), has('all, Pictures shows', lambda sn: [w for _, w in rows(sn)] == [38] * 3 and front(sn[0]) == B))
case('folded to the pictures', side(files(A, B, D)).click(181, 168).rest().click(183, 104 + 130 + 19).t(4).look().click(255 + 58, PLACE['Downloads']).t(4).look(), is_([A, B, D], fr=[A]), is_(['Downloads', B, D], fr=['Downloads']))
case('a new window has them where they were put last', side(files(A, B)).key(110, CT, 16).look(), has('both at the side', lambda sn: len(sn) == 2 and all(w[6][0][3] == 88 for w in sn)))
case('a list that is too long rolls to the tab that shows, and with the wheel', side(full()).look().key(49, CT).rest().look(), has('the last is seen', lambda sn: rows(sn)[31][0] + 38 <= 700 - 40), has('the first is seen', lambda sn: rows(sn)[0][0] == 88))
def narrow(x): return side(files(A, B)).pull((1332, 500), (x, 500), step=8).rest()
case('a narrow window folds them, a very narrow one has them on top', narrow(154 + 700).look(), has('folded', lambda sn: 690 < sn[0][3] < 710 and rows(sn)[0] == (130, 38)))
case('a very narrow one has them on top', narrow(154 + 420).look(), has('on top', lambda sn: 400 < sn[0][3] < 440 and rows(sn)[0][0] == 10))
case('the wheel rolls the list, and only the list', cmd(side(full()), 'M 260 400', 'T', 'w 30').rest().look(), has('back at the first', lambda sn: rows(sn)[0][0] == 88 and sn[0][5] == 31))
case('the arrow lists every tab; what is typed is searched, Enter shows it', files(A, B, D).click(1143, Y).t(4).typ('pic').key(13).t(4).look(), is_([A, B, D], fr=[B]))
case('its rows are clicked, or walked with the arrows', files(A, B, D).click(1143, Y).t(4).click(1050, 154 + 56 + 18).t(4).look().click(1143, Y).t(4).key(203).key(203).key(13).t(4).look(), is_([A, B, D], fr=[A]), is_([A, B, D], fr=[D]))
case('all windows of an app follow, those of other apps do not', cmd(files(A, B).key(110, CT, 16).app('settings').t(20), 'P 39 4').rest().look(), has('both of Files at the side, Settings not', lambda sn: [w[6][0][3] for w in sn] == [88, 88, 10]))
case('the View menu has it', files(A, B).click(344, 34).t(5).look().key(202).key(202).key(13).rest().look(), has('on top', lambda sn: sn[0][6][0][3] == 10), has('at the side', lambda sn: rows(sn)[0][0] == 88))
PAGE = [l.split()[2] for l in open('build/setmap.p') if l.startswith('const SP_WINDOWS ')][0]
case('Settings has the choice of every app', cmd(files(A, B).app('settings').t(16), 'o ' + PAGE).t(10).click(1243, 444).rest().look().click(1243, 548).rest().look(), has('Files at the side', lambda sn: [w[6][0][3] for w in sn] == [88, 10]), has('Settings too', lambda sn: [w[6][0][3] for w in sn] == [88, 88]))

# the button in the title bar of every app with tabs, and one choice for all of them (shell/tabrow.p, ts_vdraw)
for name in ('files', 'editor', 'settings', 'browser', 'term'):
    case(name + ': the button puts the tabs at the side, and back on top', hit(hit(T().app(name).t(20), 3197).look(), 3197).look(), has('at the side', lambda sn: rows(sn)[0][0] == 88), has('on top', lambda sn: sn[0][6][0][3] == 10))
case('Settings has one choice for every app', hit(hit(cmd(files(A).app('term').t(16).app('settings').t(16), 'o ' + PAGE).t(10), 121).rest().look(), 120).rest().look(),
     has('all at the side', lambda sn: [w[6][0][3] for w in sn] == [88] * 3), has('all on top', lambda sn: [w[6][0][3] for w in sn] == [10] * 3))

def main(what):
    only = [a for a in sys.argv[1:] if a[0] != '-']
    todo = [c for c in CASES if not only or any(o in c[0] for o in only)]; fails = 0
    def go(c):
        try: return snaps(c[1])
        except AssertionError as e: return str(e)
    with ThreadPoolExecutor(os.cpu_count() or 4) as ex: got = list(ex.map(go, todo))
    for (name, s, want), g in zip(todo, got):
        bad = g if isinstance(g, str) else ''
        if not bad:
            for i, (w, sn) in enumerate(zip(want, g)):
                try: ok = w(sn)
                except Exception as e: ok = False
                if not ok: bad += '\n     look %d: wanted %s\n     got %s' % (i + 1, w.says, [(w2[:6], w2[6], w2[7]) for w2 in sn])
        fails += bool(bad); print(('FAIL ' if bad else 'PASS ') + name + bad, flush=True)
    print(what + ': all passed' if not fails else what + ': %d failed' % fails); sys.exit(1 if fails else 0)
if __name__ == '__main__': main('tabs')
