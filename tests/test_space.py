#!/usr/bin/env python3
"""The spacing of every app in a folder (pkg/), on a screen of 1920 x 1080 and on one of 1280 x 720, measured from what was drawn
(tests/space.py). The desktop, its panels, Settings and the built-in apps are measured by the map of tests/test_ground.py.
Run: TEXTLOG=1 tools/build_sim.sh, then python3 tests/test_space.py [app ...]; SPACE_DUMP=dir keeps the pictures"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path[:0] = ['tests', 'tools']
import genapps, space
g = {'__file__': os.path.join(ROOT, 'tests/test_controls.py'), '__name__': 'm'}; argv, sys.argv = sys.argv, ['x']
exec(open('tests/test_controls.py').read().split('def walk(name):')[0], g); sys.argv = argv
A = g['ASSETS']; fails = 0
SMALL = ['P 18 3'] + ['T'] * 4 + ['R']

def check(name, ok, more=''):
    global fails; fails += not ok; print(('ok   ' if ok else 'FAIL ') + name + (': ' + more if more and not ok else ''), flush=True)

def one(job):
    """the app is found by its name in Start and opened with Enter, as a person does it"""
    app, small = job
    start = g['cmds'](g['go'](SMALL if small else [], g['SEARCH']))
    typed = [l for c in app['name'].lower() for l in ('K %d 0' % ord(c), 'T', 'R')] + ['T', 'T', 'R', 'K 13 0'] + ['T', 'T', 'T', 'R'] * 8
    end = ['M 1270 712' if small else 'M 1910 1070', 'T', 'R', 'u', 'L'] + (['S'] if os.environ.get('SPACE_DUMP') else [])
    head = [l for l in g['HEAD'] if not l.startswith('K 49')] + ['P 17 3', 'P 0 0']
    p = subprocess.run(['build/neos-sim-words'], input=A + ('\n'.join(head + start + typed + end) + '\n').encode(), capture_output=True)
    err = p.stderr.decode(errors='replace').split('\n'); name = app['dir'] + (': small' if small else '')
    words = [tuple(map(int, l.split()[1:])) for l in err if l.startswith('w ')]; controls = [tuple(map(int, l.split())) for l in err if len(l) == 25 and l[0] != 'w']
    if os.environ.get('SPACE_DUMP'): open(f"{os.environ['SPACE_DUMP']}/{name.replace(': ', '-')}.ppm", 'wb').write(p.stdout[p.stdout.rfind(b'P6\n'):])
    opened = any(a >> 12 == 2 for a, *_ in controls)                            # window 1 is Getting Started
    return name, opened and p.returncode == 0, space.faults(name, words, controls, A), len(words), len(controls)

apps = [a for a in genapps.load() if not sys.argv[1:] or a['dir'] in sys.argv[1:]]
with ThreadPoolExecutor(os.cpu_count()) as e: res = list(e.map(one, [(a, s) for a in apps for s in (0, 1)]))
shut = [n for n, ok, *_ in res if not ok]; bad = [(n, *f) for n, _, fs, *_ in res for f in fs]
for b in bad[:60]: print('    ', *b)
check(f'{len(res)} pictures of {len(apps)} apps, {sum(r[3] for r in res):,} lines of words and {sum(r[4] for r in res):,} controls', not shut, f'not open: {shut}')
check('no words on other words, at the edge of a button or off its middle, no control over another, no uneven gaps', not bad, f'{len(bad)} places')
print('all passed' if not fails else f'{fails} failed'); sys.exit(fails > 0)
