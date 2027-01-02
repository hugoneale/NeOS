#!/usr/bin/env python3
"""The screenshot tool (shell/snip.p, snipcard.p, snipmark.p), in the simulator: a window, an area, a shape, the whole screen, the same
area again, a delay, the pointer, a colour; that what is taken is what was on the screen, pixel for pixel; the card; drawing on it, undo,
crop, and that nothing is left under Cover; pictures kept on top. Saving is tested by tests/test_shot.py.
Run: python3 tests/test_snip.py [--built]   pictures: python3 tests/test_snip.py PREFIX"""
import glob, math, os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from PIL import Image
from shotlib import Sc, where, mid
import shot

if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
PRINT, ESC, ENTER, SHIFT, ALT, CTRL = 209, 27, 13, 8, 2, 4
BAR, TOOL, COL, UNDO, REDO, COPY, CARD, TOP = 3600, 3610, 3620, 3625, 3626, 3627, 3630, 3640
consts = dict(re.findall(r'^const ((?:SCG|MKU)_\w+) (\d+)', open('shell/snip.p').read() + open('shell/snipmark.p').read(), re.M))
K = lambda n: int(consts[n])
TAKEN, DRAWN = K('SCG_C'), K('SCG_R')
ASSETS = open('build/assets.bin', 'rb').read()
CASES = []
def case(name, s): CASES.append((name, s))

Sc.r = lambda s, n=1: (s.c.extend(['T', 'R'] * n), s)[1]
Sc.print = lambda s, mods=0: s.key(PRINT, mods, 2).r()
PLACES = {}
def press(s, no, moved=False):
    """a press on a control. Where it is is asked once, for the simulator takes a second to say; moved: here it is somewhere else"""
    s.r()
    if moved or no not in PLACES:
        at = mid(where(s.c, no) or sys.exit('FAIL control %d is not there' % no))
        if not moved: PLACES[no] = at
    return s.click(*(at if moved else PLACES[no])).r()
Sc.press = press
Sc.cell = lambda s, name, v: s.check(45 if name[:3] == 'SCG' else 47, K(name), v)
Sc.size = lambda s, w, h: s.cell('SCG_MODE', 0).cell('SCG_CW', w).cell('SCG_CH', h)
Sc.px = lambda s, at, v: s.check(48, at, v)
def pull(s, x0, y0, x1, y1, up=True):
    s.c += [f'M {x0} {y0}', 'T', 'R', f'D {x0} {y0}', 'T', 'R']
    for i in range(1, 9): s.c += [f'M {x0 + (x1 - x0) * i // 8} {y0 + (y1 - y0) * i // 8}', 'T']
    s.c += ['R']
    if up: s.c += [f'U {x1} {y1}', 'T', 'R']
    return s
Sc.pull = pull
def still():
    """a desktop on which nothing moves: no tiles, and the Calculator in front"""
    s = Sc(); s.c += ['P 42 1', 'P 10 1']; return s.app('calc').move(1500, 900).r(20)
def area(): return still().print().pull(150, 110, 649, 409).r(3)

# the calculator's window, asked of a picture of it: where it stands is the desktop's to say
W = (155, 105, 760, 640)

case('Print Screen stops the screen and Esc lets it go', still().print().cell('SCG_MODE', 1).key(ESC).cell('SCG_MODE', 0))
case('Super+Shift+S does the same', still().key(115, 9, 2).r().cell('SCG_MODE', 1))
case('the keys do not reach the app meanwhile', Sc().app('note').typ('a').print().typ('xyz').key(ESC).typ('b').key(97, CTRL).key(99, CTRL).check(40, 0, 2))
case('Enter takes the whole screen', still().print().key(ENTER).r().size(1920, 1080))
case('and so does Print Screen again', still().print().key(PRINT).r().size(1920, 1080))
case('Shift+Print Screen takes it at once', still().print(SHIFT).size(1920, 1080))
case('Alt+Print Screen takes the window in front at once', Sc().app('note').t(20).print(ALT).size(880, 600))
case('a press on a window takes it', Sc().app('note').t(20).print().click(700, 500).r(2).size(880, 600))
case('one that is partly covered comes whole, and stays where it lay', Sc().app('note').t(20).print().move(1150, 600).r().click(1150, 600).r(4).size(640, 400).print().click(700, 500).r(2).size(880, 600))
case('a press beside all windows takes the screen', still().print().click(1500, 900).r().size(1920, 1080))
case('an area is as large as it was drawn', area().size(500, 300))
case('also from the lower right to the upper left', still().print().pull(649, 409, 150, 110).r(3).size(500, 300))
case('Esc while it is drawn starts again', still().print().pull(150, 110, 649, 409, False).key(ESC).cell('SCG_MODE', 1).cell('SCG_HELD', 0))
s = still().print().pull(150, 110, 649, 409, False).key(32); s.c += ['M 749 459', 'T', 'U 749 459', 'T', 'R']
case('Space moves the area with the pointer', s.r().size(500, 300).cell('SCG_KX', 250).cell('SCG_KY', 160))
case('the arrows move its corner by a pixel', still().print().pull(150, 110, 649, 409, False).key(201).key(203).check(45, K('SCG_BX'), 650).check(45, K('SCG_BY'), 410))
case('the same area again', area().print().press(BAR + 3).size(500, 300).cell('SCG_KX', 150))
case('it goes to the Paste History over the next moments', area().r(6).cell('SCG_JOB', 0).cell('SCG_NO', 1).print().key(ENTER).r(20).cell('SCG_JOB', 0).cell('SCG_NO', 2))
case('at once when it is pasted', still().print().key(ENTER, 0, 0).key(118, CTRL, 0).cell('SCG_JOB', 0).cell('SCG_NO', 1))
case('three seconds later', still().print().press(BAR + 4).cell('SCG_DELAY', 3).pull(150, 110, 649, 409).cell('SCG_MODE', 0).cell('SCG_CW', 0).t(40).r().cell('SCG_CW', 0).t(70).r(4).size(500, 300))
case('Esc stops the wait', still().print().press(BAR + 4).pull(150, 110, 649, 409).key(ESC).t(110).r(4).cell('SCG_CW', 0))
case('the card goes after a while, and stays while it is pointed at', area().cell('SCG_SAID', 0).t(230).r(2).cell('SCG_CARD', 0).cell('SCG_TH', 0))
case('the bin takes it out', area().press(CARD + 4).cell('SCG_CARD', 0).cell('SCG_NO', 0))
ring = still().print().press(BAR + 1); ring.c += ['M 500 300', 'T', 'D 500 300', 'T']
for i in range(1, 37): ring.c += [f'M {round(400 + 100 * math.cos(i * math.pi / 18))} {round(300 + 100 * math.sin(i * math.pi / 18))}', 'T']
ring.c += ['U 500 300', 'T', 'R']
case('a shape: what is outside it is white', ring.r().size(201, 201).px(TAKEN, 0xffffff).px(TAKEN + 200, 0xffffff).px(TAKEN + 201 * 200, 0xffffff).px(TAKEN + 201 * 201 - 1, 0xffffff))

# drawing on it. The picture is 500 x 300 and is shown at its own size in the middle, so a pixel of the screen is one of it
mark = lambda: area().r(8).press(CARD + 1).r(2).cell('SCG_MODE', 2)
def on(s, x, y):
    """the place on the screen of pixel x y of the picture, when it is 500 x 300"""
    return 710 + x, 355 + y + 0
case('Mark up opens it, Esc closes it', mark().cell('MKU_VX', 710).key(ESC).cell('SCG_MODE', 0))
def draw(s, tool, x0, y0, x1, y1, col=None):
    s.press(TOOL + tool)
    if col is not None: s.press(COL + col)
    return s.pull(710 + x0, VY + y0, 710 + x1, VY + y1)
VY = 60 + (1080 - 190 - 300) // 2
case('undo and redo', draw(draw(mark(), 0, 20, 20, 90, 90), 2, 100, 50, 200, 150).cell('MKU_N', 2).press(UNDO).cell('MKU_N', 1).key(122, CTRL).cell('MKU_N', 0).key(121, CTRL).press(REDO).cell('MKU_N', 2))
case('a new one after undo takes the place of the old', draw(draw(mark(), 3, 20, 20, 90, 90).press(UNDO), 3, 30, 30, 80, 80).cell('MKU_N', 1).cell('MKU_ALL', 1))
case('a press alone draws no box', draw(mark(), 3, 50, 50, 50, 50).cell('MKU_N', 0))
cov = draw(mark(), 6, 100, 60, 299, 99, 4).press(COPY).r(8).size(500, 300)
for x, y in ((100, 60), (299, 60), (100, 99), (299, 99), (200, 80), (101, 61)): cov.px(TAKEN + y * 500 + x, 0x300f12)
case('Cover is one solid colour to its last pixel in the copy', cov)
case('a copy is a new picture of the history', draw(mark(), 2, 20, 20, 200, 200).key(99, CTRL).r(8).cell('SCG_NO', 2))
case('Crop leaves the part, and undo brings the rest back', draw(mark(), 7, 100, 50, 299, 149).cell('MKU_CW', 200).cell('MKU_CH', 100).press(UNDO).cell('MKU_CW', 500).press(REDO).key(ENTER).r(4).size(200, 100))
words = mark().press(TOOL + 4).click(800, 500).r().typ('Hi there')
case('words are typed into it', words.cell('MKU_TYPE', 1).key(8).key(ENTER).cell('MKU_TYPE', 0).cell('MKU_N', 1))
case('no words, no mark', mark().press(TOOL + 4).click(800, 500).r().cell('MKU_N', 1).key(ESC).cell('MKU_N', 0).cell('SCG_MODE', 2))
case('what was drawn is there again when Mark up is opened again', draw(mark(), 0, 20, 20, 90, 90).key(ESC).r(2).press(CARD + 1).r(2).cell('MKU_N', 1))
case('and gone for the next screenshot', draw(mark(), 0, 20, 20, 90, 90).key(ESC).print().pull(200, 200, 400, 300).r(8).press(CARD + 1, True).r(2).cell('MKU_N', 0))
case('a full list takes no more and nothing breaks', (lambda s: [s.click(720 + i % 40 * 12, VY + 20 + i // 40 * 40, 1) for i in range(140)] and s.r(2).cell('MKU_N', 128).key(ENTER).r(4).size(500, 300))(mark().press(TOOL + 5)))

# on top
top = lambda: area().r(8).press(CARD + 2).r(2)
case('Keep on top puts it where it was', top().check(46, 0, 1).cell('SCG_CARD', 0))
case('it can be dragged, and its cross closes it', top().pull(300, 300, 900, 700).move(900, 700).r(2).press(TOP + 3, True).check(46, 0, 0))
case('three at most: the oldest makes room', (lambda s: [s.print().pull(150, 110, 649, 409).r(8).press(CARD + 2) for i in range(4)] and s.check(46, 0, 3))(still()))
case('a screen fills it alone', top().print().key(ENTER).r(20).press(CARD + 2, True).r(2).check(46, 0, 1))
case('Mark up from there, and a copy', top().move(300, 300).r(2).press(TOP + 1).r(3).cell('SCG_MODE', 2).key(ENTER).r(8).size(500, 300).cell('SCG_NO', 2))

pre = [a for a in sys.argv[1:] if a[0] != '-']
if pre:
    s = Sc().app('browser').app('photos').t(60).print().move(600, 400).r().shot()
    s.pull(300, 150, 1250, 700, False).shot(); s.c += ['U 1250 700']; s.r(8).shot().press(CARD + 1, True).r(2)
    vy = 60 + (1080 - 190 - 551) // 2; vx = 485
    for tool, col, box in ((2, 0, (440, 80, 240, 300)), (3, 0, (480, 180, 700, 350)), (6, 4, (80, 340, 280, 380))):
        s.press(TOOL + tool).press(COL + col).pull(vx + box[0], vy + box[1], vx + box[2], vy + box[3])
    s.press(TOOL + 5).press(COL + 2).click(vx + 120, vy + 430).r().click(vx + 220, vy + 430).r()
    s.press(TOOL + 4).press(COL + 0).click(vx + 300, vy + 430).r().typ('Use this one').key(ENTER).move(1700, 900).r(2).shot()
    s.run(pre[0] + 'snip'); sys.exit()
def run(c):
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(shot.login() + c[1].c) + '\n').encode(), capture_output=True)
    return p.returncode, p.stderr.decode().strip()
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as ex:
    for (name, _), (rc, err) in zip(CASES, ex.map(run, CASES)):
        print(('PASS ' if rc == 0 else 'FAIL ') + name + ('' if rc == 0 else '  exit %d: %s' % (rc, err[-200:])), flush=True)
        fails += rc != 0

# pixel for pixel: the frame that was on the screen, and the same places in the picture. Night light is on, and must not be in it
def frame(s, name):
    with tempfile.TemporaryDirectory() as d:
        s.run(d + '/' + name); return [Image.open(f).convert('RGB').copy() for f in sorted(glob.glob(d + '/' + name + '*.png'))]
plain = frame(still().shot(), 'a')[0]
pts = [(x, y) for x in range(150, 650, 71) for y in range(110, 410, 43)]
s = still(); s.c += ['P 15 1']; s.print().pull(150, 110, 649, 409).r(3)
for x, y in pts:
    r, g, b = plain.getpixel((x, y)); s.px(TAKEN + (y - 110) * 500 + x - 150, r << 16 | g << 8 | b)
rc, err = run(('', s)); fails += rc != 0
print(('PASS' if rc == 0 else 'FAIL') + ' %d places of the picture are what was on the screen, without the night light %s' % (len(pts), err[-200:]))
# a colour, in the window: the background is alive
r, g, b = plain.getpixel(pts[8]); s = still().print().press(BAR + 6).click(*pts[8]).r().cell('SCG_MODE', 0).check(40, 0, 7)
for i, c in enumerate('#%02X%02X%02X' % (r, g, b)): s.check(41, i, ord(c))
rc, err = run(('', s)); fails += rc != 0
print(('PASS' if rc == 0 else 'FAIL') + ' a colour that is pressed is on the clipboard as #%02X%02X%02X %s' % (r, g, b, err[-200:]))
print('%d of %d failed' % (fails, len(CASES) + 2) if fails else 'all %d passed' % (len(CASES) + 2))
sys.exit(fails != 0)
