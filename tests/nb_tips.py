#!/usr/bin/env python3
"""Tooltips (docs/TIPS.md): every control of the shell and of every app says what it does, and says it when the pointer has rested for two
seconds: not before, not while a button is down, and gone again when the pointer goes elsewhere or something is pressed.
The screens are those of the control walk (tests/test_controls.py), signing in and setting up, and every app of pkg/: as it opens, and after
each of its buttons.
Run: python3 tests/test_tips.py [name ...]  (build the simulator first)"""
import glob, os, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT); sys.path.insert(0, 'tools'); sys.path.insert(0, 'tests')
src = open('tests/test_controls.py').read()
exec(compile(src[:src.index('# leaving the machine')], 'tests/test_controls.py', 'exec'))

fails = 0
def say(ok, what):
    global fails
    fails += not ok
    print('PASS' if ok else 'FAIL', what, flush=True)

def lines(state, head=None):
    p = sim(state) if head is None else subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(head + state) + '\n').encode(), capture_output=True)
    assert p.returncode == 0, p.stderr[-300:]
    return p.stderr.decode().split('\n')
def bare(state, head=None):
    """(how many controls, the ones that say nothing as (window, number))"""
    out = lines(state + ['R', 'L', 'j'], head)
    return sum(len(l) == 25 for l in out), sorted({(int(l[2:]) >> 12, int(l[2:]) & 4095) for l in out if l.startswith('J ')})

def screen(name):
    n, b = bare(cmds(STATES[name])); return name, n, b

def package(d):
    """an app of pkg/ as it opens, and after each of its buttons"""
    name = next(l[5:].strip() for l in open(d + '/app.txt') if l.startswith('name ')); state = app(name)
    rows = hits(state); n = len(rows)
    seen = {k & 4095: (x + w // 2, y + h // 2) for k, x, y, w, h in rows if k >> 12 >= 2 and k & 4095 < 102}
    # the simulator branches where the app is open (sim_linux.p "("), once for each press
    script = ['R', 'j']
    for i, (x, y) in seen.items(): script += ['('] + then([], x, y) + ['R', 'L', 'j', ')']
    b = set()
    for l in lines(state + script):
        n += len(l) == 25
        # outside the kernel a program's numbers end at 998 (apps/prog.p); here they would not. In a window 999 is its ground, 1024 and
        # 2048 say off and pinned, 3001 and up are the buttons of its frame (shell/ux.p); a shell has none of these
        if len(l) == 25 and int(l.split()[0]) >> 12 >= 2:
            k = int(l.split()[0]) & 4095; own = int(l.split()[0]) >> 12 == max(r[0] for r in rows) >> 12
            assert k < 999 if own and d.startswith('pkg/mode') else k not in range(1000, 1024), (name, l)
        if l.startswith('J '): b.add(int(l[2:]) & 4095)
        if l.startswith('B '):
            assert l.split()[2] == '0000', (name, l)
    return name, n, sorted(b)

if __name__ == '__main__':
    only = sys.argv[1:]
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, n, b in pool.map(screen, [s for s in STATES if not only or s in only]):
            say(n > 0 and not b, '%s: %d controls%s' % (name, n, ''.join('\n     no tooltip: window %d, control %d' % c for c in b)))
        for name, n, b in pool.map(package, [os.path.dirname(f) for f in sorted(glob.glob('pkg/*/app.txt')) if not only or os.path.basename(os.path.dirname(f)) in only]):
            say(n > 0 and not b, '%s: %d controls%s' % (name, n, ''.join('\n     no tooltip: control %d' % c for c in b)))
    if only and only != ["times"]: sys.exit(fails > 0)
    for i in range(1, len(HEAD)):
        n, b = bare([], HEAD[:i])
        if b: say(False, 'setting up and signing in, after %d steps: %s' % (i, b))
    say(True, 'setting up and signing in')
    # the installer: its screens with four disks, the pointer resting on the last one, and on Continue
    subprocess.run(['tools/build-instsim.sh'], check=True, stdout=subprocess.DEVNULL)
    disks = 'G 1920 1080\n' + ''.join('D %d %d 900000000\n' % (i, i + 1) for i in range(4)) + 'M 1 3 0\nO 0 1 900000\nO 1 2 900000\nO 2 3 900000\n'
    err = subprocess.run(['build/inst-sim'], input=ASSETS + (disks + 'P 1010 634\nS 1 0 0 0 0 4\nP 1290 750\n' + ''.join('S %d 0 0 0 1 4\n' % i for i in range(13))).encode(), capture_output=True).stderr.decode().split('\n')
    say('TIP' in err and not any(l.startswith('J') for l in err), 'the installer: every control on its 13 screens' + ''.join(' ' + l for l in err if l.startswith('J')))
    # the two seconds: T and R are a thirtieth of a second each
    x, y = at([], CTL)
    here = lambda n: ['R', f'M {x} {y}'] + ['T', 'R'] * n
    up = lambda state: 'TIP' in lines(state + ['j'])
    say(not up(here(28)), 'nothing yet after 1.9 seconds')
    say(up(here(33)), 'there after 2.2 seconds')
    say(not up(here(20) + [f'M {x + 6} {y}'] + ['T', 'R'] * 20), 'a pointer that moves is not at rest')
    say(not up(here(33) + ['M 960 500'] + ['T', 'R'] * 8), 'gone when the pointer goes elsewhere')
    say(not up(here(33) + [f'D {x} {y}', 'T', 'R', f'U {x} {y}'] + ['T', 'R'] * 45), 'gone after a press, and not back until the pointer has been away')
    say(not up(['R', f'M {x} {y}', 'T', f'D {x} {y}', 'T', f'U {x} {y}'] + ['T', 'R'] * 45), 'nor when it was pressed as soon as the pointer came')
    say(not up(['P 10 1'] + here(20)), 'Reduce motion does not make it come sooner')
    say(not up(['R', 'M 960 300'] + ['T', 'R'] * 45), 'nothing on the bare desktop')
    print('tips: all passed' if not fails else 'tips: %d failed' % fails)
    sys.exit(fails > 0)
