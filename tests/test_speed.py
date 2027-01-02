#!/usr/bin/env python3
"""A release must not get slower than the one before (docs/PERFORMANCE.md, "Keeping it so"). Both desktops are built as Linux programs, this
one and the one of the release named in tests/speed.txt, and both draw the same scenes on this machine, in turn. What counts is the
processor time of a picture, so neither the speed of the machine nor what else runs on it decides. And the pictures in which little
happens may only paint little: that is counted, not timed.
Run: tests/test_speed.py [--nobuild]   (about 4 minutes; --nobuild: build/neos-sim is there already)"""
import os, resource, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tools')
SLOWER, ROUNDS, N = 1.15, 4, 60
name, commit = next(l.split() for l in open('tests/speed.txt') if l.strip() and l[0] != '#')
BASE = os.path.abspath('build/speed-' + commit[:8])
env = {**os.environ, 'PTYPE': os.path.abspath(os.environ.get('PTYPE', '../P-Language'))}
if '--nobuild' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL, env=env)
if not os.path.exists(BASE + '/build/neos-sim'):
    if subprocess.run(['git', 'cat-file', '-e', commit + '^{commit}'], stderr=subprocess.DEVNULL).returncode:
        subprocess.run(['git', 'fetch', '-q', '--depth', '1', 'origin', commit], check=True)
    os.makedirs(BASE, exist_ok=True)
    tar = subprocess.run(['git', 'archive', commit], check=True, capture_output=True).stdout
    subprocess.run(['tar', 'x', '-C', BASE], input=tar, check=True)
    subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL, env=env, cwd=BASE)
import shot
from shotlib import Sc
L = shot.login()
# a scene: how it is reached, and what happens before each picture
SCENES = {
    'the desktop, nobody touches it': (L + ['T'] * 40, lambda i: ['T'], 600),
    'Files open, nobody touches it': (L + Sc().app('files').t(20).c, lambda i: ['T'], 900),
    'the Calculator, a window without much in it': (L + Sc().app('calc').t(20).c, lambda i: ['T'], 900),
    'the pointer moves over a window': (L + Sc().app('settings').t(20).c, lambda i: ['M %d %d' % (300 + i * 15, 900 - i * 8), 'T'], None),
    'Start is open': (L + Sc().key(255, 0, 20).c, lambda i: ['T'], None),
}
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def run(where, lines):
    """processor seconds of the desktop in folder `where` for these lines, and what it answered"""
    a = open(where + '/build/assets.bin', 'rb').read(); u = resource.getrusage(resource.RUSAGE_CHILDREN)
    p = subprocess.run([where + '/build/neos-sim'], input=a + ('\n'.join(lines) + '\n').encode(), capture_output=True, cwd=where)
    v = resource.getrusage(resource.RUSAGE_CHILDREN)
    assert p.returncode == 0, 'the desktop of %s ended with %d' % (where, p.returncode)
    return v.ru_utime + v.ru_stime - u.ru_utime - u.ru_stime, p.stderr.decode()
def cost(pre, step):
    """milliseconds of a picture, before and now: the scene with its pictures, less the scene alone. Each is run several times, in turn, and
    the quickest run counts: what else the machine does only ever adds"""
    best = {}
    for r in range(ROUNDS):
        for where in (BASE, ROOT):
            for k, more in ((0, []), (1, [l for i in range(N) for l in step(i) + ['R']])):
                t = run(where, pre + more)[0]; best[where, k] = min(best.get((where, k), t), t)
    return [1000 * (best[w, 1] - best[w, 0]) / N for w in (BASE, ROOT)]
print('a picture, in milliseconds of processor time: %s and now' % name)
for what, (pre, step, most) in SCENES.items():
    a, b = cost(pre, step)
    check(b <= a * SLOWER, '%s: %.1f and %.1f (%+.0f%%)' % (what, a, b, 100 * (b - a) / a))
    if most:
        out = run(ROOT, pre + [l for i in range(N) for l in step(i) + ['R', '~ 3']])[1]
        t = [int(l[2:]) for l in out.split('\n') if l.startswith('A ')][N // 2:]
        check(len(t) == N - N // 2 and sum(t) / len(t) <= most, '    %d of 2,040 tiles painted, at most %d' % (sum(t) / max(len(t), 1), most))
sys.exit('%d failed' % len(fails) if fails else 0)
