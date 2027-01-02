#!/usr/bin/env python3
"""The small motions of shell/live.p (docs/MOTION.md, "What answers the hand"), on real frames of the Linux simulator:
each goes through frames in between, ends exactly on the still picture, and is not there at all under Reduce motion.
Run: python3 tests/test_idle.py   (build the simulator first: tools/build_sim.sh)"""
import concurrent.futures as cf, os, subprocess, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT); sys.path.insert(0, 'tools')
import shot
from shotlib import Sc
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
ASSETS = open('build/assets.bin', 'rb').read()
def run(a):
    """the frames of a script, cut to a box"""
    lines, (x0, y0, x1, y1), still = a
    pre = shot.login() + (['P 10 1'] if still else []) + ['T', 'R'] * 20
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(pre + lines) + '\n').encode(), capture_output=True)
    if p.returncode: sys.exit('the simulator ended with %d: %s' % (p.returncode, p.stderr[-300:]))
    o, sz = p.stdout, 17 + 1920 * 1080 * 3
    return [np.frombuffer(o[i + 17:i + sz], np.uint8).reshape(1080, 1920, 3)[y0:y1, x0:x1].astype(int) for i in range(0, len(o) - sz + 1, sz)]
W = lambda n: ['T'] * n
S = lambda n: ['S'] * n
def click(x, y): return ['M %d %d' % (x, y), 'D %d %d' % (x, y), 'U %d %d' % (x, y)]
def app(name): s = Sc(); s.key(255, 0, 14).typ(name, 1); s.c.append('K 13 0'); return s.c
s = Sc(); s.c.append('J 14 3000'); s.app('files').t(10)          # a copy slow enough to leave a message
for i in range(3): s.key(203, 0, 2)
COPY = s.key(99, 4, 2).key(118, 4, 0).c
DOCK, FILES = (480, 1010, 1440, 1072), (985, 1042)
# the volume (340) and the bell (320) in the top bar: how far left they stand depends on how long the date is
BAR = {int(l[:5]) & 4095: int(l.split()[1]) for l in subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(shot.login() + ['T', 'R'] * 20 + ['L']) + '\n').encode(),
       capture_output=True).stderr.decode().split('\n') if len(l) == 25 and int(l.split()[2]) == 14}
VOL, MUTE = (BAR[340] + 20, 34), (BAR[340] + 129, 189)
KNOB, BELL = (BAR[340] + 106, 176, BAR[340] + 152, 202), (BAR[320] + 8, 24, BAR[320] + 19, 45)
jobs = {
    'menu': (['X 1500 700'] + S(8), (1500, 700, 1740, 960)),
    'switch': (['Y 21 1'] + W(4) + click(*VOL) + W(20) + S(1) + click(*MUTE) + ['M 1450 220'] + S(14), KNOB),
    'dock': (['M 900 600'] + S(1) + app('calculator') + S(14) + W(20) + S(1), DOCK),
    'hop': (click(*FILES) + S(22), (975, 1000, 976, 1035)),
    'bell': (COPY + W(60) + S(110), BELL),
    'wave': (W(450) + S(150), (960, 1010, 1260, 1066)),
}
with cf.ThreadPoolExecutor(4) as e:
    keys = [(k, still) for k in jobs for still in (0, 1)]
    got = dict(zip(keys, e.map(run, [jobs[k] + (still,) for k, still in keys])))
def far(fr, to=-1): return [float(np.abs(f - fr[to]).mean()) for f in fr]
def moves(d, eps=.3): return sum(1 for x in d if x > eps)

d, q = far(got['menu', 0]), far(got['menu', 1])
check(moves(d) >= 2 and all(a >= b - .2 for a, b in zip(d, d[1:])), 'a menu comes in over a few frames: %s' % ' '.join('%.1f' % x for x in d[:5]))
check(moves(q, .6) == 0, 'under Reduce motion it is simply there')

def knob(f):
    """where the white knob begins on the row through its middle"""
    return int(np.argmax(f[13].min(1) > 235))
a = [knob(f) for f in got['switch', 0]]; b = [knob(f) for f in got['switch', 1]]
mid = [x for x in a[1:] if a[0] + 1 < x < a[-1] - 1]
check(a[-1] - a[0] in (17, 18, 19), 'the switch: its knob stands %d px further when on' % (a[-1] - a[0]))
check(len(mid) >= 1 and a[1:] == sorted(a[1:]), 'the knob slides there: %s' % a[:9])
check(len(set(b[1:])) == 1, 'under Reduce motion it is there at once')

def width(f):
    """the dock, by the hairline of its lower edge: from the first to the last column much paler than the wallpaper under it"""
    row = f[30].min(1); on = np.nonzero(row > row[:20].max() + 6)[0]
    return int(on[-1] - on[0])
w = [width(f) for f in got['dock', 0]]; v = [width(f) for f in got['dock', 1]]
check(w[-1] - w[0] in range(66, 75), 'the dock is %d px wider with one more app' % (w[-1] - w[0]))
# Start was open, and with it the dock is as wide as its sheet: from there it draws in to its new width
m = w.index(max(w))
check(sum(1 for x in w[m:] if w[-1] + 2 < x < w[m] - 2) >= 2 and all(b <= a + 2 for a, b in zip(w[m:], w[m + 1:])), 'it draws in to that: %s' % w[:9])
check(sum(1 for x in v[1:] if abs(x - v[-1]) > 2) <= 1, 'under Reduce motion it is that wide at once: %s' % v[:4])

def top(f): return int(np.argmax(np.abs(f.sum(2)[:, 0] - 750) < 1))
h = [top(f) for f in got['hop', 0]]; k = [top(f) for f in got['hop', 1]]
check(8 <= max(h) - min(h) <= 13 and h[-1] == h[-2] == h[-3], 'an app that opens hops in the dock and lands: %s' % h)
check(max(k) - min(k) <= 1, 'under Reduce motion it stands still')

d, q = far(got['bell', 0]), far(got['bell', 1])
n = moves(d, 4)
check(12 <= n <= 42, 'the bell swings when a message comes, for about a second: %d frames' % n)
check(d[0] < 1 and moves(d[-25:]) == 0, 'before and after that it hangs still')
check(moves(q, 1) == 0, 'under Reduce motion it hangs still all the time')

d, q = far(got['wave', 0], 0), far(got['wave', 1], 0)
on = [i for i, x in enumerate(d) if x > .5]
check(len(on) and on[-1] - on[0] < 60, 'with nobody there a slow wave runs along the dock once: frames %s of 150' % ('%d to %d' % (on[0], on[-1]) if on else 'none'))
check(len(on) and on[0] > 5 and d[-1] < .3, 'the dock is still before it and after it')
check(moves(q, .5) == 0, 'under Reduce motion there is none')
print('%d failed' % len(fails)); sys.exit(1 if fails else 0)
