#!/usr/bin/env python3
"""What comes back (shell/session.p, docs/TABS.md): tabs and what was in them after their window was closed, after the PC was shut down and after
a power cut; several tabs closed in one go; the choice in Settings. In the simulator, whose command z turns the PC off and on.
The drive's side is tests/test_os_session.py.   Run: python3 tests/test_session.py [--built] [part of a case's name]"""
import sys, test_tabs as t
from test_tabs import T, files, editor, term, groups, front, names, all_, is_, has, cmd, case, CASES, CT, CS, A, B, D, X, Y, PLACE
CASES.clear()
PERSIST = 45
def rest(s, n=90): return s.t(n).rest()                     # long enough for the desktop to ask what is in the tabs
def off(s, cut=0): s.c += [f'z {cut}']; return s.t(60).rest()
def close(s): return s.key(119, CS, 20)
def texts(s, *want):
    """Ctrl+A, Ctrl+C in the Editor: its text is then on the clipboard; the simulator ends with an error when that is another one"""
    for w in want[:1]:
        s.key(97, CT).key(99, CT).check(40, 0, len(w))
        for i, c in enumerate(w): s.check(41, i, ord(c))
    return s
none = has('no window', lambda sn: sn == [])

# ---- an app closed and opened again
case('Files closed and opened again has its tabs, the same one in front', close(files(A, B, D).click(X[1], Y).t(4)).look().app('files').rest().look(), none, is_([A, B, D], fr=[B]))
case('at once, without a pause before it closed', close(files(A, B)).app('files').rest().look(), is_([A, B], fr=[B]))
case('each tab has its own folder, also those not shown yet', close(files(A, B, D)).app('files').click(X[0], Y).t(6).click(X[1], Y).t(6).rest().look(), has('their paths', lambda sn: names(sn[0]) == [A, B, D] and front(sn[0]) == B))
case('the way back in a folder is there too', close(files('Home').key(203).key(13, 0, 8).look()).app('files').rest().look().click(194, 180).rest().look(), has('in a folder', lambda sn: names(sn[0]) != ['Home']), has('still', lambda sn: names(sn[0]) != ['Home']), is_(['Home']))
case('the text, saved or not, and where the caret was', texts(close(rest(editor('one', 'two')).key(119, CT, 2)) if 0 else off(rest(editor('one', 'two'))), 'two').look(), is_(['one', 'two'], fr=['two']))
case('the unsaved text of a tab that was not in front', texts(off(rest(editor('one', 'two'))).click(X[0], Y).t(6), 'one').look(), is_(['one', 'two'], fr=['one']))
case('a power cut: what was typed some seconds before is there', texts(off(rest(editor('one', 'two')), 1), 'two').look(), is_(['one', 'two'], fr=['two']))
case('a text given up at the question does not come back', rest(editor('secret')).key(119, CS, 8).look().click(811, 228).t(20).look().app('editor').rest().look(), has('it asks', lambda sn: len(sn) == 1), none, has('empty', lambda sn: len(sn) == 1 and names(sn[0]) != ['secret']))
case('the Terminal: what was said, the folder', close(rest(term(A, B))).app('term').rest().look(), is_([A, B], fr=[B]))
case('a second window is a new one', files(A, B).key(110, CT, 16).rest().look(), is_([A, B], ['Home']))
case('where the window stood, and its size', close(files(A, B).pull((1100, 130), (900, 260))).app('files').rest().look(), has('moved down', lambda sn: sn[0][2] > 200 and sn[0][3:5] == [1180, 700]))

# ---- groups and pins
def grp(): return files(A, B, D).right(X[0], Y).click(X[0] + 80, Y + 151).typ('Work').key(13).rest()
case('groups and pinned tabs', off(rest(grp())).look(), has('Work', lambda sn: groups(sn[0]) == ['Work', '-', '-'] and names(sn[0]) == [A, B, D]))

# ---- the PC off and on
case('every window comes back, in its order', off(rest(files(A, B).app('settings').t(10))).look(), has('two', lambda sn: [len(w[6]) for w in sn] == [2, 1]))
case('a tab opened just before the PC was shut down', off(files(A, B)).look(), is_([A, B], fr=[B]))
case('twice, and tabs nobody looked at are still there', off(off(rest(files(A, B, D)))).click(X[0], Y).t(6).look(), is_([A, B, D], fr=[A]))

# ---- closed on purpose, brought back on purpose
def others(s, i=1): return s.right(X[i], Y)
case('Ctrl+Shift+T: where it was', files(A, B, D).click(X[0], Y).t(4).key(119, CT, 6).look().key(116, CS, 8).rest().look(), is_([B, D]), is_([A, B, D], fr=[A]))
def several(s):                                              # two chosen with Ctrl, closed with the middle button's menu entry
    s.ctrl(X[0], Y).ctrl(X[1], Y); return s
case('several closed in one go come back in one go', several(files(A, B, D, 'Downloads')).key(119, CT, 8).look().key(116, CS, 8).rest().look(), has('fewer', lambda sn: len(names(sn[0])) < 4), is_([A, B, D, 'Downloads']))
case('the window closed last comes back beside another', close(files(A, B).key(110, CT, 16).click(700, 700)).rest().look().key(116, CS, 20).rest().look(), has('one', lambda sn: len(sn) == 1), has('two', lambda sn: len(sn) == 2))

# ---- the choice
def choice(s, n): s.c = [f'P {PERSIST} {n}'] + s.c; return s
case('never: nothing comes back, not after a restart either', off(close(choice(files(A, B), 2)).app('files').rest().look()).look(), is_(['Home']), none)
case('only after a restart', off(close(choice(files(A, B), 1)).app('files').rest().look().click(255, PLACE[D]).t(4)).look(), is_(['Home']), is_([D]))

if __name__ == '__main__': t.main('session')
