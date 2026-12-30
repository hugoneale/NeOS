#!/usr/bin/env python3
"""The office apps in the simulator (pkg/fontbook, and the ones that follow), driven through the drawer, keys and clicks.
  python3 tests/test_office.py"""
import os, subprocess, sys
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import Sc
import shot
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
os.makedirs('build/office', exist_ok=True)

def sim(name, sc):
    """run the script: its checks must hold; returns the pictures it asked for"""
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + sc.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    check(p.returncode == 0, name + ('' if p.returncode == 0 else '  ' + p.stderr.decode().strip()[-200:]))
    out, i, pics = p.stdout, 0, []
    while i < len(out):
        parts = out[i:i + 20].split(b'\n', 3); w, h = map(int, parts[1].split()); hl = len(parts[0]) + len(parts[1]) + len(parts[2]) + 3
        pics.append(np.asarray(Image.frombytes('RGB', (w, h), out[i + hl:i + hl + w * h * 3])).astype(int)); i += hl + w * h * 3
    return pics
def ink(pic, x, y, w, h):
    """how many pixels in the box are dark: letters on the pale window"""
    return int((pic[y:y + h, x:x + w].sum(axis=2) < 300).sum())

# ---------------------------------------------------------------- Fonts (window 2, cells in pkg/fontbook/fonts.p)
W = 2 * 128
s = Sc().app('fonts').t(30).check(6, 2, 1).check(11, W + 10, 14).shot()
s.key(203, 0, 2).key(203, 0, 2).check(11, W + 0, 2).key(201, 0, 2).check(11, W + 1, 1).shot()
s.click(600, 341).typ('Wwww').t(2).check(11, W + 6, 4).shot()
s.click(977, 341).check(11, W + 7, 3).click(873, 341).click(873, 341).check(11, W + 7, 1)
p = sim('Fonts opens with the 14 faces NeOS brings, arrows choose family and style, the field takes words', s)
if len(p) == 3:
    a, b, c = p
    # the family's name in 40 pixel letters at the top of the right side; the sample below the field
    check(ink(a, 450, 165, 560, 50) > 1000, 'the family is written large in its own typeface (%d dark pixels)' % ink(a, 450, 165, 560, 50))
    check(ink(b, 450, 380, 570, 250) > ink(a, 450, 380, 570, 250) * 0.5 and abs(a - b)[380:630, 450:1020].sum() > 200000, 'another family in bold draws different letters')
    check(abs(b - c)[380:630, 450:1020].sum() > 200000 and ink(c, 450, 380, 570, 250) > 800, 'the user\'s own words are shown in the typeface')
    Image.fromarray(c.astype('uint8')).save('build/office/fonts.png')
else:
    check(False, 'three pictures of Fonts')

print('office: all passed' if not fails else 'office: %d FAILED' % len(fails))
sys.exit(1 if fails else 0)
