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
    cmds = shot.login() + sc.c
    bad = ['line %s: %s' % (l[1:], cmds[int(l[1:]) - 1] if l[1:].isdigit() and 0 < int(l[1:]) <= len(cmds) else '?') for l in p.stderr.decode().split()]
    check(p.returncode == 0, name + ('' if p.returncode == 0 else '  checks that did not hold: ' + '; '.join(bad[:12])))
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

# ---------------------------------------------------------------- Writer (cells mirrored by wri_mirror in pkg/writer/wri4_ui.p)
def page(pic): return pic[250:850, 290:1070]
s = Sc().app('writer').t(30).check(6, 2, 1).check(11, W + 0, 1)
s.typ('Quarterly report').key(13).typ('The quick brown fox jumps over the lazy dog. ').key(98, 4).typ('Bold words').check(11, W + 7, 1 | 12 << 4 | 0x1000)
s.key(98, 4).typ(' and ').key(105, 4).typ('italic ones').key(105, 4)
s.typ('. This paragraph is long enough to wrap onto a second line so that setting it to both edges can be seen clearly by anyone.').key(13)
s.typ('First point').key(13).typ('Second point').key(13).typ('Third point').check(11, W + 4, 46).check(11, W + 0, 248).check(11, W + 5, 1)
s.click(430, 362, 1).click(430, 362, 1).click(430, 362, 1).check(11, W + 2, 0).check(11, W + 1, 16)       # three clicks: the paragraph
for i in range(6): s.click(414, 215, 1)                                                                # larger, six times: 28 points
s.click(728, 215).click(245, 215).click(300, 330).click(630, 215).click(630 + 34 * 3 - 208 + 12 + 34 * 5, 277)   # centred, serif, red
s.check(11, W + 7, 2 | 28 << 4 | 3 << 16).check(11, W + 8, 1)
s.click(500, 430).click(816, 215).check(11, W + 8, 3)                                                  # both edges
s.click(420, 476).key(203, 8).key(203, 8).click(868, 215).check(11, W + 8, 4)                           # three lines as bullets
s.click(420, 528).click(1133, 215).check(11, W + 8, 4 | 1 << 6)                                        # the last one further in
s.key(122, 4).check(11, W + 8, 4).key(121, 4).check(11, W + 8, 4 | 1 << 6)                             # undo and redo
s.key(115, 4).check(11, W + 6, 2).typ('report').key(13).t(3).check(11, W + 6, 0).check(11, W + 5, 0).key(208).shot()
s.key(110, 4).t(2).check(11, W + 0, 1).key(111, 4).t(3).check(11, W + 6, 1).shot().key(203).key(13).t(3)
s.check(11, W + 6, 0).check(11, W + 0, 248).check(11, W + 4, 46).key(203).key(203).key(203).key(203).key(203).key(203).key(208).shot()
p = sim('Writer: typing, styles, paragraphs, lists, undo, save as Rich Text, new, open again', s)
if len(p) == 3:
    a, b, c = p
    Image.fromarray(a.astype('uint8')).save('build/office/writer.png')
    Image.fromarray(b.astype('uint8')).save('build/office/writer-open.png'); Image.fromarray(c.astype('uint8')).save('build/office/writer-again.png')
    check(ink(a, 290, 330, 780, 60) > 1500 or (page(a)[80:150].sum(axis=2) < 500).sum() > 1500, 'the heading is drawn large')
    d = (abs(page(a) - page(c)).sum(axis=2) > 60).sum()
    check(d < 40, 'the document read back from its file looks the same as before saving (%d pixels differ)' % d)
else:
    check(False, 'three pictures of Writer')

# a file as WordPad or Word writes it, made in the Terminal, then opened in Writer (window 3)
V = 3 * 128
parts = [r'{\rtf1\ansi\deff0{\fonttbl{\f0\froman\fcharset0 Times New Roman;}', r'{\f1\fmodern Courier New;}}{\colortbl ;\red255\green0\blue0;}',
         r'{\*\generator Riched20 10.0}\viewkind4\uc1\pard\f0\fs40\b Title\b0\par', r"\pard\qc\f1\fs24\cf1 Centred \i mono\i0 , caf\'e9 \u8364?\par}"]
s = Sc().app('terminal').t(20)
for q in parts: s.typ('echo ' + q + ' >> Documents/aaa.rtf').key(13).t(3)
s.app('writer').t(30).check(11, V + 0, 1).key(111, 4).t(3).check(11, V + 6, 1).key(13).t(3)
s.check(11, V + 6, 0).check(11, V + 0, 6 + 21).check(11, V + 7, 2 | 20 << 4 | 0x1000).check(11, V + 8, 0)
s.key(203).check(11, V + 7, 0 | 12 << 4 | 3 << 16).check(11, V + 8, 1).shot()
p = sim('Writer reads Rich Text from another program: faces by likeness, sizes, bold, colour, centring, accents', s)
if len(p) == 1: Image.fromarray(p[0].astype('uint8')).save('build/office/writer-foreign.png')

print('office: all passed' if not fails else 'office: %d FAILED' % len(fails))
sys.exit(1 if fails else 0)
