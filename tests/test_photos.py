#!/usr/bin/env python3
"""Photos (pkg/photos) in the simulator: the pictures of the Pictures folder come up as small pictures one after the other, one opens
large, the arrows and the slideshow step through them, an album is a folder in Pictures, Delete asks first, and a picture goes on
to Paint.
Run: python3 tests/test_photos.py   (after tools/build_sim.sh)"""
import os, sys, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
from PIL import Image
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
tmp = os.environ.get('PHOTO_SHOTS') or tempfile.mkdtemp()
def cell(k, win=2): return win * 128 + k
def photos(): return Sc().app('photos').t(90)
def frames(s, name):
    rc = s.run(os.path.join(tmp, name))
    out, i = [], 0
    while os.path.exists(os.path.join(tmp, '%s%d.png' % (name, i))): out.append(Image.open(os.path.join(tmp, '%s%d.png' % (name, i))).convert('RGB')); i += 1
    return rc, out
def colours(im, box): return len(set(im.crop(box).resize((40, 30), Image.NEAREST).getdata()))

# window 2 at 114,92 (980 x 700): the first small picture at 316,200, each 176 further
T0 = (322, 206, 322 + 160, 206 + 120)
s = photos().check(11, cell(3), 4).check(11, cell(0), 0).move(1500, 900).shot()
s.key(201, 0, 3).check(11, cell(1), 1).key(13, 0, 6).check(11, cell(0), 1).move(1500, 900).shot()
s.key(201, 0, 6).check(11, cell(1), 2).key(200, 0, 4).key(200, 0, 4).check(11, cell(1), 0).key(27, 0, 4).check(11, cell(0), 0)
rc, f = frames(s, 'a')
check(rc == 0 and len(f) == 2, 'Photos opens with the four pictures of the Pictures folder, and the keys choose and open one')
if len(f) == 2:
    check(all(colours(f[0], (T0[0] + 176 * i, T0[1], T0[2] + 176 * i, T0[3])) > 3 for i in range(4)), 'each has its small picture')
    big = f[1].crop((330, 200, 1060, 720))
    check(sum(1 for p in big.resize((60, 40), Image.NEAREST).getdata() if p[0] > 200 and p[1] < 120 and 60 < p[2] < 140) > 300, 'the lava lamp is shown large')

# the slideshow steps on by itself; Space stops it
s = photos().key(32, 0, 4).check(11, cell(0), 1).check(11, cell(1), 0).t(60).check(11, cell(1), 0).t(40).check(11, cell(1), 1).t(90).check(11, cell(1), 2)
s.key(32, 0, 4).check(11, cell(11), 0).t(110).check(11, cell(1), 2)
check(s.run(os.path.join(tmp, 'b')) == 0, 'the slideshow goes to the next picture every three seconds until it is stopped')

# Delete asks first; a press somewhere else calls it off
s = photos().key(13, 0, 6).click(920, 162).check(11, cell(14), 1).check(11, cell(3), 4).click(900, 400).check(11, cell(14), 0)
s.click(920, 162).click(920, 162).t(4).check(11, cell(3), 3).check(11, cell(14), 0)
check(s.run(os.path.join(tmp, 'c')) == 0, 'Delete asks first, then the picture is gone from the folder')

# a folder in Pictures is an album; a picture goes on to Paint
s = Sc().app('term').t(8).typ('cd Pictures', 1).key(13, 0, 3).typ('mkdir Trip', 1).key(13, 0, 6)
s.app('photos').t(90).check(11, cell(15, 3), 1).check(11, cell(3, 3), 4).click(230, 279).t(40).check(11, cell(3, 3), 0).click(230, 243).t(40).check(11, cell(3, 3), 4)
check(s.run(os.path.join(tmp, 'd')) == 0, 'a folder in Pictures is listed as an album, and a press shows what is in it')
s = photos().key(13, 0, 6).click(780, 162).t(40).check(6, 3, 1).check(11, cell(4, 3), 200).check(11, cell(22, 3), 0).move(1500, 900).shot()
rc, f = frames(s, 'e')
check(rc == 0, 'Edit in Paint opens Paint')
if f:
    px = list(f[0].crop((300, 200, 1100, 760)).resize((80, 56), Image.NEAREST).getdata())
    check(sum(1 for p in px if p == (255, 224, 0)) > 20 and sum(1 for p in px if p == (224, 0, 224)) > 20, 'with the picture on its canvas')
print('photos: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
