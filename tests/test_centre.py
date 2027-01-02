#!/usr/bin/env python3
"""Signs and words stand in the middle of their buttons, measured on the drawn picture and not by the boxes the code adds up: the cross
of the red Close button, the cross on a card of the window switcher, and the letters of every font that
buttons are written in. Simulator. Run: python3 tests/test_centre.py   (needs build/neos-sim)"""
import os, re, struct, sys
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

# the letters: a button is 36 high and its word is drawn 8 down, a line of small words 20 high in the same way; what the eye sees as the
# middle of a word lies between the middle of a capital and the middle of a small letter
gen = dict(re.findall(r'^const (\w+) (\w+)', open('build/assets_gen.p').read(), re.M)); pack = open('build/assets.bin', 'rb').read()
def part(f, ch):
    off, w, h, bx, by, adv, _ = struct.unpack_from('<IHHhhHH', pack, int(gen[f], 0) + ord(ch) * 16)
    return int(gen[f + '_ASC'], 0) + by + h / 2
for f, down, high in (('F_BTN', 8, 36), ('F_BODY', 8, 36), ('F_SMALL', 7, 30), ('F_TINY', 2, 20)):
    a, b = down + part(f, 'H') - high / 2, down + part(f, 'x') - high / 2
    check('%s: words stand in the middle of a button' % f, -1 <= a <= 1 and a + b <= 3, 'a capital %.1f, a small letter %.1f below it' % (a, b))
print('centre: all passed' if not fails else 'centre: %d failed' % fails); sys.exit(fails > 0)
