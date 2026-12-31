#!/usr/bin/env python3
"""The Image Viewer's editing in the simulator: quarter turns, a box pulled on the picture and Crop, Save a copy (a PNG beside the
file, which opens again) and the slideshow.
Run: python3 tests/test_viewer.py   (after tools/build_sim.sh)"""
import os, sys, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
from PIL import Image
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
tmp = os.environ.get("VIEW_SHOTS") or tempfile.mkdtemp()
WIN = 3                      # Getting Started is 1, the Terminal 2
STAGE = (0, 0, 1920, 1080)
def cell(k): return WIN * 128 + k
def viewer():
    s = Sc().app('term').t(8)
    for c in ['cd Pictures', 'view sunset.nim']: s.typ(c, 1).key(13, 0, 3)
    return s.t(30).check(11, cell(1), 192).check(11, cell(2), 120)
def frames(s, name):
    rc = s.run(os.path.join(tmp, name))
    out, i = [], 0
    while os.path.exists(os.path.join(tmp, '%s%d.png' % (name, i))): out.append(Image.open(os.path.join(tmp, '%s%d.png' % (name, i))).convert('RGB').crop(STAGE)); i += 1
    return rc, out
def shot(s): return s.move(1500, 900).shot()
A, B = (333, 258, 1022, 687), (545, 258, 811, 687)     # the picture lying and standing, a pixel or two inside its edge
# turns
s = shot(viewer())
shot(s.click(765, 210).check(11, cell(1), 120).check(11, cell(2), 192).check(11, cell(14), 1))
shot(s.click(659, 210).check(11, cell(1), 192).check(11, cell(2), 120))
for i in range(4): s.key(114, 0, 2)
shot(s)
shot(s.key(108, 0, 2).key(108, 0, 2))
rc, f = frames(s, 'a')
if rc == 0 and len(f) == 5:
    bg = f[0].getpixel((240, 470))
    # the area behind the picture lets a little of the desktop through, so its colour differs by a level or two from place to place
    off = lambda x: max(abs(p - q) for p, q in zip(f[1].getpixel((x, 470)), bg))
    check(off(340) < 4 and off(1010) < 4 and off(560) > 20, 'Turn right stands the picture on its side')
    sea, sky = f[1].getpixel((550, 470)), f[1].getpixel((806, 470))
    check(sum(sea) < 250 and sea[2] > sea[1] and sky[2] > sky[0], 'what was below is on the left after a turn to the right (%s, %s)' % (sea, sky))
    check(f[2].crop(A).tobytes() == f[0].crop(A).tobytes(), 'Turn left after it gives every pixel back')
    check(f[3].crop(A).tobytes() == f[0].crop(A).tobytes(), 'four turns to the right are the picture again')
    top, was = f[4].getpixel((700, 262)), f[0].getpixel((700, 683))
    check(max(abs(p - q) for p, q in zip(top, was)) < 12 and f[4].crop(A).tobytes() != f[0].crop(A).tobytes(), 'two turns to the left stand it on its head')
else: check(False, 'turns (%d frames, exit %d)' % (len(f), rc))

# a box pulled on the picture, Crop, Save a copy, and the copy opened again
s = viewer().click(855, 210).check(11, cell(15), 3).check(11, cell(1), 192)
s.c.append('R')
s.drag(560, 380, 760, 480, 8).check(11, cell(8), 1)
shot(s)
shot(s.click(855, 210).check(11, cell(8), 0).check(11, cell(14), 1).check(11, cell(2), 29))
shot(s.click(1061, 210).t(4).check(11, cell(14), 0).check(11, cell(15), 1))
shot(s.key(201, 0, 6).key(200, 0, 6).check(11, cell(2), 29).check(11, cell(14), 0))
rc, f = frames(s, 'b')
if rc == 0 and len(f) == 4:
    C = (580, 420, 780, 525)
    check(f[0].crop(A).tobytes() != f[1].crop(A).tobytes(), 'Crop keeps the box that was pulled')
    check(f[1].crop(C).tobytes() == f[3].crop(C).tobytes(), 'the saved copy opens again with every pixel as it was')
else: check(False, 'crop and save (%d frames, exit %d)' % (len(f), rc))

# the slideshow steps by the clock and stops
s = shot(viewer())
shot(s.click(945, 210).t(100))
shot(s.t(100))
shot(s.key(32, 0, 2).check(11, cell(13), 0).t(120))
rc, f = frames(s, 'c')
if rc == 0 and len(f) == 4:
    check(f[0].crop(A).tobytes() != f[1].crop(A).tobytes() and f[1].crop(A).tobytes() != f[2].crop(A).tobytes(), 'the slideshow goes on to the next picture by itself')
    check(f[2].crop(A).tobytes() == f[3].crop(A).tobytes(), 'Space stops it')
else: check(False, 'slideshow (%d frames, exit %d)' % (len(f), rc))
print('viewer: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
