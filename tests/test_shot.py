#!/usr/bin/env python3
"""Screenshots as files and a picture as the desktop's background, in the simulator: after Print Screen and Enter the card's Save keeps
the screen as a PNG in Pictures/Screenshots and the bell says so and opens it; so does Super+Shift+S (the rest: tests/test_snip.py); Photos makes a picture the background and
takes it away again.
Run: python3 tests/test_shot.py   (after tools/build_sim.sh)"""
import os, sys, tempfile
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc, where, mid
from PIL import Image
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
tmp = os.environ.get('SHOT_SHOTS') or tempfile.mkdtemp()
def cell(k, win): return win * 128 + k
def frames(s, name):
    rc = s.run(os.path.join(tmp, name))
    out, i = [], 0
    while os.path.exists(os.path.join(tmp, '%s%d.png' % (name, i))): out.append(Image.open(os.path.join(tmp, '%s%d.png' % (name, i))).convert('RGB')); i += 1
    return rc, out
def Clear():
    """the desktop without its tiles: a clock's hand would be another in every picture"""
    s = Sc(); s.c.append('P 42 1'); return s
SAVE = 3633          # UX_SNC + 3, the card's Save (shell/snipcard.p)
def keep(s, *key):
    """the whole screen, saved; the pointer stays where it was for the picture"""
    s.key(*key, 2).key(13, 0, 10)
    return s.click(*mid(where(s.c, SAVE))).t(4)
# the bell in the top bar (UX_BELL 320) and its first line (UX_NL 2800 and on), asked of the simulator: where they are is the desktop's to say
BELL = mid(where([], 320))
NOTE = where(keep(Clear().app('calc').t(10), 209, 0).click(*BELL).t(4).c, 2800, 2863) or sys.exit('FAIL after Print Screen the bell has no line')
LINE = mid(NOTE)

# Print Screen with the Calculator open; the bell's line opens the picture in the Image Viewer (window 3), which shows the screen
s = Clear().app('calc').t(10).move(1500, 900).shot()
keep(s, 209, 0)
s.click(*BELL).t(4).move(1500, 900); s.c += ['T', 'R'] * 12      # the panel has come in
s.shot().click(*LINE).t(40).check(8, 0, 3).check(11, cell(1, 3), 640).check(11, cell(2, 3), 360).move(1500, 900).shot()
# the second one, with Super+Shift+S, gets a name of its own: the Viewer's Next finds it
keep(s, 115, 9).click(900, 300).key(201, 0, 30).check(11, cell(1, 3), 640).check(11, cell(4, 3), 0).move(1500, 900).shot()
rc, f = frames(s, 'a')
check(rc == 0 and len(f) == 4, 'Print Screen saves a picture, the bell opens it, and a second one is kept beside it (exit %d)' % rc)
if len(f) == 4:
    panel = np.asarray(f[1].crop((NOTE[0], NOTE[1], NOTE[0] + NOTE[2], NOTE[1] + NOTE[3])), dtype=np.int16)
    check((panel.sum(axis=2) < 200).sum() > 150, 'the bell says that the screenshot was saved')
    # the Viewer shows 640 x 360 at 120 %: there the screen as it was, made smaller
    got = np.asarray(f[2].crop((295, 257, 1063, 689)), dtype=np.int16)
    want = np.asarray(f[0].resize((768, 432), Image.BOX), dtype=np.int16)
    d = np.abs(got - want).mean()
    check(d < 12, 'the picture is the screen as it was when the key was pressed (mean difference %.1f)' % d)

# a picture as the background, from Photos, and the theme's own again
s = Clear().app('photos').t(90).move(1500, 900).shot().key(201, 0, 3).key(13, 0, 6).check(13, 40, 0).click(1078, 177).t(20).move(1500, 900).shot()
s.click(1078, 177).t(20).check(13, 40, 0).move(1500, 900).shot()
rc, f = frames(s, 'b')
check(rc == 0 and len(f) == 3, 'Photos sets a picture as the background and takes it away (exit %d)' % rc)
if len(f) == 3:
    edge = lambda im: np.asarray(im.crop((1500, 200, 1900, 800)), dtype=np.int16)
    a, b, c = edge(f[0]), edge(f[1]), edge(f[2])
    # lava.nim is a full rose shape on near white, colours the theme's own background does not have in such an area
    rose = lambda p: ((p[..., 0] > 200) & (p[..., 1] < 100) & (p[..., 2] < 130)).mean()
    check(rose(b) > 0.3 and rose(a) < 0.05, 'the picture fills the desktop behind the windows (rose %.2f, before %.2f)' % (rose(b), rose(a)))
    check(rose(c) < 0.05 and abs(c.mean() - a.mean()) < 25, 'taking it away brings the theme\'s background back (rose %.2f, brightness %.0f, before %.0f)' % (rose(c), c.mean(), a.mean()))
print('shot: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
