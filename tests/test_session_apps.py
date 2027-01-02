#!/usr/bin/env python3
"""Apps without tabs come back with what they showed (apps/keep.p; docs/TABS.md, "What comes back"), in the simulator: each is brought somewhere,
photographed, and everything is ended; after the restart its window must look the same to the pixel's neighbourhood, unsaved work included, and
not like the app freshly opened. Run: python3 tests/test_session_apps.py [--built] [--show] [an app's name]   (--show keeps build/keep-<app>.png)"""
import io, os, subprocess, sys, zipfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import NEW, Sc
import shot
if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
DATA = open('build/assets.bin', 'rb').read()
CT = 4
def rest(s): s.c += ['T', 'T', 'R'] * 30; return s
def pics(s):
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + s.c) + '\n').encode(), capture_output=True)
    assert p.returncode == 0, 'the simulator ended with %d %s' % (p.returncode, p.stderr[-200:])
    o, i, out = p.stdout, 0, []
    while i < len(o):
        w, h = map(int, o[i:i + 20].split(b'\n', 3)[1].split()); k = i
        for _ in range(3): k = o.index(b'\n', k) + 1
        out.append(np.frombuffer(o[k:k + w * h * 3], np.uint8).reshape(h, w, 3).astype(np.int16)); i = k + w * h * 3
    # where its window stands (sim/sim_linux.p, t)
    return out, [list(map(int, l.split()[2:6])) for l in p.stderr.decode(errors='replace').split('\n') if l[:2] == 'w ']
def pen(s, *pts):
    """a stroke with the button held"""
    (x, y), *more = pts; s.c += ['R', f'M {x} {y}', 'T', 'R', f'D {x} {y}', 'T', 'R']
    for a, b in more:
        for i in range(1, 7): s.c += [f'M {x + (a - x) * i // 6} {y + (b - y) * i // 6}', 'T', 'R']
        x, y = a, b
    s.c += [f'U {x} {y}', 'T', 'T']; return s
APPS = {   # what is opened (None: the script does it), what is done there
    'calculator': lambda s: s.typ('12*34').key(13).typ('+7'),
    'calendar': lambda s: s.key(203).key(203).key(203),
    'notes': lambda s: s.typ('a first note').t(40).key(110, CT, 8).typ('the second one').t(60).key(203, 0, 4),
    'writer': lambda s: s.typ('A letter').key(13).key(98, CT).typ('bold words, never saved'),
    'sheets': lambda s: s.typ('12').key(13).typ('30').key(13).typ('=SUM(A1:A2)').key(13),
    'slides': lambda s: s.typ('The first slide').key(9).typ('with a line of text'),
    'paint': lambda s: pen(pen(s, (700, 400), (900, 500), (800, 600)), (600, 350), (760, 560)),
    'contacts': lambda s: s.typ('ann'),
    'dictionary': lambda s: s.typ('hou').key(203).key(203),
    'reminders': lambda s: s.typ('call the plumb'),
    'photos': lambda s: s.key(201).key(13, 0, 20),
    'viewer': lambda s: s.typ('view lava.nim').key(13, 0, 24).key(43).key(43),
    'font book': lambda s: s.key(203).key(203),
    'clock': lambda s: s.key(9).key(9).key(9).key(32).t(90).key(32).t(5),
    'music': lambda s: s.key(203).key(203),
    'video': lambda s: s.key(203),
    'zip': lambda s: s.key(255, 0, 14).typ('box.zip', 1).key(13, 0, 40),
    'pdf': lambda s: s.key(255, 0, 14).typ('box.pdf', 1).key(13, 0, 60).key(207, 0, 20),
}
MADE = {'music': ('a.wav', 'b.wav', 'c.wav'), 'video': ('a.mp4', 'b.mp4', 'c.mp4'), 'zip': ('box.zip',), 'pdf': ('box.pdf',)}
def data(name):
    if name == 'pdf': return open('tests/pdf/packed.pdf', 'rb').read()
    b = io.BytesIO()
    with zipfile.ZipFile(b, 'w') as z:
        for n in ('one.txt', 'two.txt', 'in/three.txt'): z.writestr(n, 'some words ' * 9)
    return b.getvalue()
def files(name):
    """the files the app is to show, made in the Terminal, which is closed again"""
    s = Sc().click(1257, 359).t(20).app('term').t(8)
    for n in MADE[name]: s.typ('echo x > ' + n, 1).key(13, 0, 3)
    if name in ('zip', 'pdf'):
        d = data(name); s.c += ['W %d 256' % NEW] + ['W %d %d' % (NEW, x) for x in d] + ['E 12 %d %d' % (NEW, len(d))]
    return s.key(204, 2, 20)
def one(name, do):
    # Getting Started, which does not come back, is closed first
    new = lambda: Sc().click(1257, 359).t(20).app(name)
    if name == 'viewer':   # the Terminal opens it, and both come back
        new = lambda: Sc().click(1257, 359).t(20).app('term').t(8).typ('cd Pictures').key(13, 0, 3)
    fresh_ = new
    if name in MADE:   # a fresh one is the app opened by itself, with the same files there
        fresh_ = lambda: files(name).app(name)
        new = fresh_ if name in ('music', 'video') else lambda: files(name)
    a = do(new()); b = rest(fresh_()).t(40)
    a = rest(a).t(60); a.c += ['M 1900 700', 'T', 'T', 'T', 'S', 't', 'z 0', 'T', 'T']; rest(a).t(40); rest(a).c += ['M 1900 700', 'T', 'T', 'T', 'S']
    b.c += ['M 1900 700', 'T', 'T', 'T', 'S']
    ((was, now), wins), ((fresh,), _) = pics(a), pics(b)
    assert len(wins) == 1, '%s: one window is open, not %s' % (name, wins)
    x0, y0, w, h = wins[0]
    # the window and nothing of the desktop around it: what moves there (clock, tiles) says nothing
    part = lambda x: x[y0 + 2:y0 + h - 2, x0 + 2:x0 + w - 2]
    least = 16 if name in ('music', 'video') else 40   # the row that is chosen there is pale
    far = lambda x, y: float((abs(part(x) - part(y)).max(2) > least).mean() * 100)
    if '--show' in sys.argv: Image.fromarray(np.concatenate([was, now, fresh], 1)[::2, ::2].astype(np.uint8)).save('build/keep-%s.png' % name.replace(' ', '-'))
    return name, far(was, now), far(was, fresh)
def main():
    some = [a for a in sys.argv[1:] if a[0] != '-']; bad = 0
    with ThreadPoolExecutor(3) as ex:
        for name, d, f in ex.map(lambda n: one(n, APPS[n]), [n for n in APPS if not some or n in some]):
            ok = d < 0.05 and f > 0.05; bad += not ok
            print('%s %s: %.3f%% differs after the restart, %.3f%% from a fresh one' % ('PASS' if ok else 'FAIL', name, d, f), flush=True)
    print('apps that come back: ' + ('%d failed' % bad if bad else 'all passed')); sys.exit(1 if bad else 0)
main()
