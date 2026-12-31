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
        else: cur[-1][7][int(f[1])] = (int(f[2]), int(f[3]), ' '.join(f[6:]))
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
def has(what, fn): fn.says = what; return fn

A, B, D = 'Documents', 'Pictures', 'Desktop'
X = [230, 462, 694, 926]                  # on the names of the first four tabs of a window at 154
Y = 130
# ---- keys
case('Ctrl+T opens one at home and shows it', files(A).look().key(116, CT, 8).look(), is_([A], fr=[A]), is_([A, 'Home'], fr=['Home']))
case('Ctrl+W closes it, the neighbour shows', files(A, B, D).key(119, CT, 6).look(), is_([A, B], fr=[B]))
case('Ctrl+Shift+T brings it back where it was looking', files(A, B, D).key(119, CT, 6).key(119, CT, 6).key(116, CS, 6).look().key(116, CS, 6).look(), is_([A, B]), is_([A, B, D], fr=[D]))
case('Ctrl+Tab, Ctrl+Shift+Tab, Ctrl+1, Ctrl+9', files(A, B, D).key(9, CT, 4).look().key(9, CS, 4).look().key(49, CT, 4).look().key(57, CT, 4).look(), is_([A, B, D], fr=[A]), is_([A, B, D], fr=[D]), is_([A, B, D], fr=[A]), is_([A, B, D], fr=[D]))
case('F6 goes round the controls, Enter on a tab shows it', files(A, B, D).key(217, 0, 3).look().key(9, CT, 3).key(13, 0, 6).look().key(27, 0, 3), has('the ring stays on the keys', lambda sn: front(sn[0]) == D), has('another tab', lambda sn: all_(sn) == [[A, B, D]] and front(sn[0]) != D))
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
case('out of a maximised window it has the size from before', files(A, B).t(2).click(1150, Y, 1).click(1150, Y).t(20).look().pull((100, 90), (600, 400)).t(6).look(), has('maximised', lambda sn: sn[0][3] == 1920), has('two, the new one small', lambda sn: all_(sn) == [[B], [A]] and sn[1][3] == 1180))
# ---- groups
grp = lambda: files(A, B, D, 'Downloads').click(X[0], Y).ctrl(X[1], Y).right(X[0], Y).click(X[0] + 100, 293).typ('Work').key(13, 0, 6)
case('two chosen with Ctrl become a group with a name', grp().look(), has('Work Work - -', lambda sn: groups(sn[0]) == ['Work', 'Work', '-', '-'] and all_(sn) == [[A, B, D, 'Downloads']]))
case('its name folds it; the tab in front is never folded away', grp().click(180, Y).t(6).look().click(180, Y).t(6).look(), has('folded, Desktop shows', lambda sn: sn[0][7][1][1] == 1 and front(sn[0]) == D), has('open', lambda sn: sn[0][7][1][1] == 0))
case('a tab dragged between its tabs joins it, dragged away it leaves', grp().pull((1000, Y), (400, Y)).look().pull((400, Y), (1040, Y)).look(), has('Work x3', lambda sn: groups(sn[0]) == ['Work'] * 3 + ['-']), has('Work x2', lambda sn: groups(sn[0]) == ['Work', 'Work', '-', '-']))
case('the name moves the group', grp().pull((180, Y), (760, Y)).look(), has('at the end, whole', lambda sn: groups(sn[0]) == ['-', '-', 'Work', 'Work'] and names(sn[0])[2:] == [A, B]))
case('and takes it into a window of its own, and back', grp().pull((180, Y), (300, 400), (700, 560)).look().pull((700, 560), (600, 300), (560, Y)).look(), has('Work in the new window', lambda sn: all_(sn) == [[D, 'Downloads'], [A, B]] and groups(sn[1]) == ['Work'] * 2), has('whole again', lambda sn: len(sn) == 1 and sorted(groups(sn[0])) == ['-', '-', 'Work', 'Work']))
case('its box: another colour, ungroup', grp().right(180, Y).click(154 + 10 - 8 + 18 + 30 * 4 + 11, 229).look().key(27, 0, 2).right(180, Y).click(300, 154 + 0 + 107 + 34 + 16).look(), has('rose', lambda sn: sn[0][7][1][0] == 4), has('no group', lambda sn: groups(sn[0]) == ['-'] * 4))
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

if __name__ == '__main__':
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
    print('tabs: all passed' if not fails else 'tabs: %d failed' % fails); sys.exit(1 if fails else 0)
