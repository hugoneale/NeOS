#!/usr/bin/env python3
"""F1 to F12 and the keys for sound and light (shell/fkeys.p), on the simulator. How the keys of a real keyboard become these
numbers is tests/test_laptop.py's. Run: python3 tests/test_fkeys.py"""
import os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
exec(open('tests/test_controls.py').read().split('def walk(name):')[0])
fails = 0
def check(name, cond, more=''):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name + (' (%s)' % more if more and not cond else '')); fails += not cond
def says(name, *c):
    p = sim(list(c)); e = [l for l in p.stderr.decode().split('\n') if l[:1] == 'F' and l[1:5].isdigit()]
    check(name, not e and p.returncode == 0, '%s, exit %d' % (e, p.returncode))
K = lambda c, mods=0: ['K %d %d' % (c, mods), 'T', 'R']
BRIGHT, VOL, MUTE = 2, 3, 27

F2, F3, F4, F1, F5, F7, F9, F10, F11, F12, SILENT, QUIET, LOUD, PLAY, NEXT, PREV, STOP, DIM, LIGHT = 205, 206, 207, *range(218, 234)
says('louder and quieter by five', 'P 3 50', *K(LOUD), 'E 90 3 55', *K(QUIET), *K(QUIET), 'E 90 3 45')
says('no louder than all of it, no quieter than nothing', 'P 3 98', *K(LOUD) * 3, 'E 90 3 100', *K(QUIET) * 25, 'E 90 3 0')
says('silence, and back', 'P 27 0', *K(SILENT), 'E 90 27 1', *K(SILENT), 'E 90 27 0')
says('louder ends the silence, quieter does not', 'P 3 50', 'P 27 1', *K(QUIET), 'E 90 27 1', *K(LOUD), 'E 90 27 0')
says('the volume shows and goes away by itself', *K(LOUD), 'E 91 0 10', *['T', 'R'] * 90, 'E 91 0 0')
says('each press keeps it longer', *(K(LOUD) + ['T', 'R'] * 20) * 3, 'E 91 0 10', *['T', 'R'] * 90, 'E 91 0 0')
says('opened by hand it stays', *go([], 340).get(), *K(LOUD), *['T', 'R'] * 90, 'E 91 0 10')
says('brighter and darker, never dark', 'P 2 50', *K(LIGHT), 'E 90 2 60', *K(DIM) * 9, 'E 90 2 20')
says('a player that is not there is not missed', *K(PLAY), *K(NEXT), *K(PREV), *K(STOP), 'E 9 0 2')
W1 = lambda a: list(app(a)) + ['T', 'R'] * 6
says('F11 fills the screen and gives it back', *W1('files'), 'E 8 0 2', 'E 1 2 0', *K(F11), 'E 1 2 1', *K(F11), 'E 1 2 0')
says('Alt+F4 closes, Alt+F2 does not', *W1('files'), *K(F2, 2), 'E 6 2 1', *K(F4, 2), *['T', 'R'] * 20, 'E 6 2 0')
base = sim(W1('edit') + ['S']).stdout
same = sim(W1('edit') + [x for c in (F7, F9, F10, F12, F2, F5) for x in K(c)] + ['S']).stdout
a, b = list(frames(base))[0].astype(int), list(frames(same))[0].astype(int)
check('the others write nothing into a text', (abs(a - b) > 40).mean() < .0002, '%.5f' % (abs(a - b) > 40).mean())
found = lambda c: list(frames(sim(W1('edit') + c + ['T', 'R'] * 4 + ['S']).stdout))[0]
check('F3 finds, as Ctrl+F does', (found(K(F3)) == found(K(102, 4))).mean() > .999 and (found(K(F3)) != found([])).mean() > .0005)
print('%d failed' % fails if fails else 'all F key tests passed')
raise SystemExit(bool(fails))
