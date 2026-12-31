#!/usr/bin/env python3
"""Paint (pkg/paint) in the simulator: the held pointer draws, shapes follow it and leave nothing behind, fill, the colour picker,
undo and its undo, zoom, and a painting that is saved as PNG and opened again shows the same pixels.
Run: python3 tests/test_paint.py   (after tools/build_sim.sh)"""
import os, sys, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
from PIL import Image
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
tmp = os.environ.get("PAINT_SHOTS") or tempfile.mkdtemp()
WIN = 2                      # Getting Started is window 1
CX, CY = 338, 213            # where the canvas begins on the screen at 100 %
RED, BLUE, WHITE = (0xc8, 0x10, 0x2e), (0x1f, 0x6f, 0xe0), (255, 255, 255)
def cell(k): return WIN * 128 + k
def drag(s, x0, y0, x1, y1, n=10):
    s.c.append('R')           # draw, so that the canvas is there to press on
    return Sc.drag(s, x0, y0, x1, y1, n)
def paint(): return Sc().app('paint').t(60)
def frames(s, name):
    rc = s.run(os.path.join(tmp, name))
    out, i = [], 0
    while os.path.exists(os.path.join(tmp, '%s%d.png' % (name, i))): out.append(Image.open(os.path.join(tmp, '%s%d.png' % (name, i))).convert('RGB')); i += 1
    return rc, out
def at(im, x, y): return im.getpixel((CX + x, CY + y))
def tool(s, i): return s.click(215, 226 + i * 40)
def colour(s, i): return s.click(290 + (i % 14) * 28, 727 + (i // 14) * 28)

# a brush stroke, then a blue box pulled out and back in: only the last box stays
s = drag(paint(), CX + 60, CY + 60, CX + 260, CY + 60, 10).check(11, cell(13), 1).check(11, cell(17), 1)
tool(s, 4); colour(s, 8)
s.c += ['R', 'M %d %d' % (CX + 300, CY + 100), 'T', 'D %d %d' % (CX + 300, CY + 100), 'T', 'M %d %d' % (CX + 600, CY + 400), 'T', 'T',
        'M %d %d' % (CX + 400, CY + 200), 'T', 'U %d %d' % (CX + 400, CY + 200), 'T', 'T', 'T']
s.shot()
rc, f = frames(s, 'a')
check(rc == 0 and len(f) == 1, 'Paint opens and takes a stroke')
if f:
    im = f[0]
    check(at(im, 160, 60) == RED and at(im, 160, 75) == WHITE, 'the brush leaves a red line where the pointer went')
    check(at(im, 300, 150) == BLUE and at(im, 350, 101) == BLUE and at(im, 350, 150) == WHITE, 'a box is drawn as its outline')
    check(at(im, 590, 390) == WHITE and at(im, 500, 399) == WHITE, 'the larger box it was on the way is gone')

# fill, pick, undo and undo again
s = paint()
tool(s, 5); drag(s, CX + 100, CY + 100, CX + 300, CY + 300, 6)
tool(s, 6); colour(s, 8); s.click(CX + 200, CY + 200).move(1500, 900).shot()
tool(s, 7); s.click(CX + 200, CY + 200).check(11, cell(2), 0x1f6fe0)
s.click(441, 178).move(1500, 900).shot().click(441, 178).move(1500, 900).shot()
rc, f = frames(s, 'b')
if len(f) == 3:
    check(at(f[0], 200, 200) == BLUE and at(f[0], 105, 105) == WHITE and at(f[0], 101, 200) == RED, 'fill colours the inside of the oval and stops at its rim')
    check(at(f[1], 200, 200) == WHITE and at(f[1], 101, 200) == RED, 'Undo takes the fill back')
    check(at(f[2], 200, 200) == BLUE, 'Undo again brings it back')
else: check(False, 'fill, pick and undo (%d frames, exit %d)' % (len(f), rc))

# zoom: at 200 % one canvas pixel is two on the screen, and the pointer still lands on the pixel under it
s = paint().click(562, 178).check(11, cell(4), 200)
drag(s, 700, 400, 700, 400, 1).shot()
rc, f = frames(s, 'c')
if f:
    im = f[0]
    check(im.getpixel((697, 399)) == RED and im.getpixel((700, 380)) == WHITE, 'at 200 % a dot lands under the pointer')
else: check(False, 'zoom')

# save, start anew, open the saved file: the same picture
s = drag(paint(), CX + 60, CY + 60, CX + 260, CY + 200, 10)
tool(s, 6); colour(s, 6); s.click(CX + 500, CY + 400)
s.key(115, 4, 6).check(11, cell(22), 1).check(11, cell(13), 0).move(1500, 900).shot()
s.click(205, 178).t(3).shot()
s.click(283, 178).t(3).click(400, 325).t(6).check(11, cell(15), 0).move(1500, 900).shot()
rc, f = frames(s, 'd')
if len(f) == 3:
    box = (CX, CY, CX + 640, CY + 480)
    check(at(f[1], 500, 400) == WHITE and at(f[1], 60, 60) == WHITE, 'New gives a white canvas')
    check(f[0].crop(box).tobytes() == f[2].crop(box).tobytes(), 'the saved painting opens again with every pixel as it was')
else: check(False, 'save and open (%d frames, exit %d)' % (len(f), rc))
print('paint: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
