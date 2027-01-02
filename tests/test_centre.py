#!/usr/bin/env python3
"""Signs and words stand in the middle of their buttons, measured on the drawn picture and not by the boxes the code adds up: the cross
of the red Close button, and
the cross on a card of the window switcher. Simulator. Run: python3 tests/test_centre.py   (needs build/neos-sim)"""
import os, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tools')
from shotlib import Sc
fails = 0
def check(name, ok, note=''):
    global fails; fails += not ok; print(('PASS ' if ok else 'FAIL ') + name + (': ' + note if note else ''), flush=True)
def picture(s, name):
    from PIL import Image
    s.t(20).shot().run('/tmp/neos-centre-' + name)
    return np.asarray(Image.open('/tmp/neos-centre-%s0.png' % name).convert('RGB')).astype(int)
def span(m):
    """left, top, right, bottom of what is set in m"""
    y, x = np.where(m); return x.min(), y.min(), x.max() + 1, y.max() + 1
def middle(b): return (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
def near(p, c, d): return np.abs(p - np.array(c)).max(2) <= d
def cross(p, name, least=1):
    """every red disc in p holds a white cross: how far is the middle of the cross from the middle of the disc?"""
    red = near(p, (0xb0, 0x59, 0x6a), 12); n = 0
    ys, xs = np.where(red)
    while len(xs):
        x, y = xs[0], ys[0]; a = p[max(y - 2, 0):y + 28, max(x - 16, 0):x + 18]; r = near(a, (0xb0, 0x59, 0x6a), 12)
        if r.sum() > 200:
            d = span(r); w = near(a[d[1]:d[3], d[0]:d[2]], (255, 255, 255), 6); w[:4] = w[-4:] = False; w[:, :4] = w[:, -4:] = False
            if w.sum() > 12:
                c = span(w); dx = (c[0] + c[2]) / 2 - (d[2] - d[0]) / 2; dy = (c[1] + c[3]) / 2 - (d[3] - d[1]) / 2; n += 1
                check('%s: the cross is in the middle of its disc' % name, dx == 0 and dy == 0, '%.1f right, %.1f down of it' % (dx, dy))
        red[y:y + 28, max(x - 16, 0):x + 18] = False; ys, xs = np.where(red)
    if n < least: check('%s: there are %d red discs with a cross' % (name, least), False, 'found %d' % n)

cross(picture(Sc().app('files'), 'win'), 'window')
s = Sc().app('files').app('calc'); s.c += ['R', 'K 9 6', 'T', 'T', 'T']
cross(picture(s, 'switch'), 'window switcher', 2)

print('centre: all passed' if not fails else 'centre: %d failed' % fails); sys.exit(fails > 0)
