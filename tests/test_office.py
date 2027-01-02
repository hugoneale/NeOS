#!/usr/bin/env python3
"""The office apps in the simulator (pkg/fontbook, and the ones that follow), driven through the drawer, keys and clicks.
  python3 tests/test_office.py"""
import os, re, subprocess, sys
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
ONLY = sys.argv[1] if len(sys.argv) > 1 else ""
if not os.environ.get("NOBUILD"): subprocess.run(["tools/build_sim.sh"], check=True, stdout=subprocess.DEVNULL)
os.makedirs('build/office', exist_ok=True)

def sim(name, sc):
    """run the script: its checks must hold; returns the pictures it asked for. With a word on the command line only the
    scripts whose names hold it are run (for work on one app; the whole run is the test)"""
    if ONLY and ONLY not in name: return []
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
# six pictures: the drawer fades over the first four drawn after it closes
s = Sc().app('fonts').t(30).check(6, 2, 1).check(11, W + 10, 14).shot(6)
s.key(203, 0, 2).key(203, 0, 2).check(11, W + 0, 2).key(201, 0, 2).check(11, W + 1, 1).shot()
s.click(600, 341).typ('Wwww').t(2).check(11, W + 6, 4).shot()
s.click(977, 341).check(11, W + 7, 3).click(873, 341).click(873, 341).check(11, W + 7, 1)
p = sim('Fonts opens with the 14 faces NeOS brings, arrows choose family and style, the field takes words', s)
if len(p) == 8:
    a, b, c = p[5:]
    # the family's name in 40 pixel letters at the top of the right side; the sample below the field
    check(ink(a, 450, 165, 560, 50) > 1000, 'the family is written large in its own typeface (%d dark pixels)' % ink(a, 450, 165, 560, 50))
    check(ink(b, 450, 380, 570, 250) > ink(a, 450, 380, 570, 250) * 0.5 and abs(a - b)[380:630, 450:1020].sum() > 200000, 'another family in bold draws different letters')
    check(abs(b - c)[380:630, 450:1020].sum() > 200000 and ink(c, 450, 380, 570, 250) > 800, 'the user\'s own words are shown in the typeface')
    Image.fromarray(c.astype('uint8')).save('build/office/fonts.png')
else:
    check(bool(ONLY), 'three pictures of Fonts')

def hit(s, *ns):
    """presses on controls of the window in front, by their numbers"""
    for n in ns: s.c += ['R', f'h {n}', 'T', 'g 2', 'T', 'g 3'] + ['T', 'R'] * 6
    return s

# ---------------------------------------------------------------- Writer (cells mirrored by wri_mirror in pkg/writer/wri4_ui.p)
def page(pic): return pic[250:850, 290:1070]
s = Sc().app('writer').t(30).check(6, 2, 1).check(11, W + 0, 1)
s.typ('Quarterly report').key(13).typ('The quick brown fox jumps over the lazy dog. ').key(98, 4).typ('Bold words').check(11, W + 7, 1 | 12 << 4 | 0x1000)
s.key(98, 4).typ(' and ').key(105, 4).typ('italic ones').key(105, 4)
s.typ('. This paragraph is long enough to wrap onto a second line so that setting it to both edges can be seen clearly by anyone.').key(13)
s.typ('First point').key(13).typ('Second point').key(13).typ('Third point').check(11, W + 4, 46).check(11, W + 0, 248).check(11, W + 5, 1)
s.click(430, 362, 1).click(430, 362, 1).click(430, 362, 1).check(11, W + 2, 0).check(11, W + 1, 16)       # three clicks: the paragraph
hit(s, *[22] * 6)                                                                # larger, six times: 28 points
hit(s, 31, 20, 102, 27, 153)   # centred, serif, red
s.check(11, W + 7, 2 | 28 << 4 | 3 << 16).check(11, W + 8, 1)
hit(s.click(500, 430), 33).check(11, W + 8, 3)                                                  # both edges
hit(s.click(420, 476).key(203, 8).key(203, 8), 34).check(11, W + 8, 4)                           # three lines as bullets
hit(s.click(420, 528), 38).check(11, W + 8, 4 | 1 << 6)                                        # the last one further in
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
    check(bool(ONLY), 'three pictures of Writer')

# a file as WordPad or Word writes it, made in the Terminal, then opened in Writer (window 3)
V = 3 * 128
parts = [r'{\rtf1\ansi\deff0{\fonttbl{\f0\froman\fcharset0 Times New Roman;}', r'{\f1\fmodern Courier New;}}{\colortbl ;\red255\green0\blue0;}',
         r'{\*\generator Riched20 10.0}\viewkind4\uc1\pard\f0\fs40\b Title\b0\par', r"\pard\qc\f1\fs24\cf1 Centred \i mono\i0 , caf\'e9 \u8364?\par}"]
s = Sc().app('terminal').t(20)
for q in parts: s.typ('exact ' + q + ' >> Documents/aaa.rtf').key(13).t(3)
s.app('writer').t(30).check(11, V + 0, 1).key(111, 4).t(3).check(11, V + 6, 1).key(13).t(3)
s.check(11, V + 6, 0).check(11, V + 0, 6 + 21).check(11, V + 7, 2 | 20 << 4 | 0x1000).check(11, V + 8, 0)
s.key(203).check(11, V + 7, 0 | 12 << 4 | 3 << 16).check(11, V + 8, 1).shot()
p = sim('Writer reads Rich Text from another program: faces by likeness, sizes, bold, colour, centring, accents', s)
if len(p) == 1: Image.fromarray(p[0].astype('uint8')).save('build/office/writer-foreign.png')

# ---------------------------------------------------------------- Sheets (cells mirrored by sps_mirror in pkg/sheets/sps4_ui.p)
M = 1000000
def go(s, name): return s.key(103, 4).typ(name).key(13)
def put(s, name, text): return go(s, name).typ(text).key(13)
def val(s, name, v): return go(s, name).check(11, W + 2, int(round(v * M)))
s = Sc().app('sheets').t(30).check(6, 2, 1)
rows = [('Month', 'Sales', 'Costs', 'Profit'), ('Jan', '1200', '800.50', '=B2-C2'), ('Feb', '1500', '910', '=B3-C3'), ('Mar', '$1,750.25', '1005', '=B4-C4'),
        ('Apr', '990', '700', '=B5-C5'), ('Total', '=SUM(B2:B5)', '=SUM(C2:C5)', '=SUM(D2:D5)'), ('Share', '=B2/B6', '=ROUND(AVERAGE(C2:C5),1)', '=IF(D6>1000,MAX(D2:D5),0)')]
for r in rows:
    for v in r: s.typ(v).key(9)
    s.key(13).key(27).key(203).key(208)
s.check(11, W + 7, 7).check(11, W + 8, 4)
val(s, 'D2', 399.5).check(11, W + 3, 3); val(s, 'B4', 1750.25).check(11, W + 3, 1 | 2 << 4); val(s, 'B6', 5440.25); val(s, 'B7', 0.220578); val(s, 'C7', 853.9); val(s, 'D7', 745.25)
p = sim('Sheets: numbers, money, text and formulas typed into cells come to the right values', s)

s = Sc().app('sheets').t(30)
for name, text in [('B2', '1200'), ('B3', '1500'), ('B4', '1750.25'), ('B5', '990'), ('C2', '6000'), ('F1', '=1/0'), ('F2', '=F3'), ('F3', '=F2'), ('F4', '=NOPE(1)'), ('F5', '=(0.1+0.2=0.3)+(1/3*3=1)'),
                   ('F6', '=2^10+10%'), ('F7', '=MEDIAN(B2:B5)'), ('F8', '=ROUNDUP(2.341,2)+ROUNDDOWN(2.349,2)+MOD(-7,3)+SQRT(16)+INT(-2.5)+ABS(-3)'),
                   ('F9', '=IF(AND(B2>1000,OR(C2>9000,NOT(0))),COUNT(A1:D5),-1)'), ('F10', '=COUNTA(B1:B6)+PRODUCT(2,3,4)+POWER(9,0.5)'), ('F11', '=IF(B2>0,7,1/0)'),
                   ('F12', '=-B2^2+SUM(B2:B3,10)*2-(3-5)'), ('F13', '=123456789.25*1000'), ('F14', '=$B$2+B$3+$B4'), ('F15', '=A1+'), ('H1', '1'), ('H2', '=H1+1'), ('I1', '=I2+1')]:
    put(s, name, text)
go(s, 'H2:H300').key(100, 4); go(s, 'I1:I200').key(100, 4)
go(s, 'F1').check(11, W + 3, 4).check(11, W + 2, 1); go(s, 'F2').check(11, W + 3, 4).check(11, W + 2, 4); go(s, 'F4').check(11, W + 2, 2); go(s, 'F15').check(11, W + 2, 6)
val(s, 'F5', 1); val(s, 'F6', 1024.1); val(s, 'F7', 1350); val(s, 'F8', 2.35 + 2.34 + 2 + 4 - 3 + 3); val(s, 'F9', 5); val(s, 'F10', 4 + 24 + 3); val(s, 'F11', 7)
val(s, 'F12', 1200 ** 2 + 2710 * 2 + 2); val(s, 'F13', 123456789250); val(s, 'F14', 1200 + 1500 + 1750.25); val(s, 'H300', 300); val(s, 'I1', 200)
# undo and redo; a copied formula moves its names; one with $ signs does not
put(s, 'D2', '=C2-B2'); put(s, 'B2', '2000'); val(s, 'D2', 4000); s.key(122, 4); val(s, 'D2', 4800); s.key(121, 4); val(s, 'D2', 4000)
go(s, 'D2').key(99, 4); go(s, 'D3').key(118, 4); put(s, 'C3', '1800'); val(s, 'D3', 300); go(s, 'F14').key(99, 4); go(s, 'G15').key(118, 4); val(s, 'G15', 2000 + 1800 + 990)
p = sim('Sheets: errors, exact decimals, 24 functions, chains 300 cells deep either way, undo, copy and paste', s)

s = Sc().app('sheets').t(30)
for r in rows:
    for v in r[:4]: s.typ(v).key(9)
    s.key(13).key(27).key(203).key(208)
go(s, 'A7:D7').key(8); go(s, 'A6:D6').key(8)
go(s, 'B2').click(795, 174); val(s, 'B2', 1750.25).check(11, W + 3, 1 | 2 << 4); val(s, 'D2', 745.25); val(s, 'B5', 990); val(s, 'D5', 290)      # largest sales first
go(s, 'A2').click(693, 174); val(s, 'B2', 990); val(s, 'B5', 1750.25); val(s, 'D5', 745.25)                                                   # months by name: Apr Feb Jan Mar
go(s, 'B2:D5').click(367, 215).check(11, W + 3, 3 | 2 << 4)                                                                                  # money
go(s, 'A1:D5').click(897, 173).check(11, W + 9, 1).t(2).shot().click(897, 173).t(2).shot().click(897, 173).check(11, W + 9, 3).t(2).shot()
s.key(115, 4).check(11, W + 6, 2).typ('budget').key(13).t(3).check(11, W + 6, 0).check(11, W + 5, 0)
s.key(110, 4).t(2).check(11, W + 7, 0).key(111, 4).t(3).check(11, W + 6, 1).check(11, W + 11, 1).key(13).t(3).check(11, W + 6, 0).check(11, W + 7, 5)
val(s, 'D5', 745.25).check(11, W + 3, 3); val(s, 'B5', 1750.25).check(11, W + 3, 1 | 2 << 4); go(s, 'A3').check(11, W + 3, 2)
p = sim('Sheets: sorting moves rows with their formulas, formats, three charts, saving as CSV and opening it again', s)
if len(p) == 3:
    def near(pic, rgb): return int((abs(pic[480:830, 730:1240] - np.array(rgb)).sum(axis=2) < 40).sum())
    for name, pic in zip(('bars', 'lines', 'parts'), p): Image.fromarray(pic.astype('uint8')).save('build/office/sheets-%s.png' % name)
    check(near(p[0], (0x1f, 0x66, 0xc8)) > 3000 and near(p[0], (0x1f, 0x7a, 0x40)) > 1500, 'bars: a column of bars for each series (%d blue, %d green pixels)' % (near(p[0], (0x1f, 0x66, 0xc8)), near(p[0], (0x1f, 0x7a, 0x40))))
    check(100 < near(p[1], (0x1f, 0x66, 0xc8)) < 1500, 'lines: thin lines instead of bars (%d blue pixels)' % near(p[1], (0x1f, 0x66, 0xc8)))
    q = [near(p[2], c) for c in ((0x1f, 0x66, 0xc8), (0xc8, 0x10, 0x2e), (0x1f, 0x7a, 0x40), (0xd9, 0x62, 0x0f))]
    check(min(q) > 3000 and abs(q[3] / sum(q) - 1750.25 / 5440.25) < 0.02, 'parts: four slices, the largest a third of the round (%s)' % q)
else:
    check(bool(ONLY), 'three pictures of Sheets')

# ---------------------------------------------------------------- Slides (cells mirrored by sld_mirror in pkg/slides/sld2_ui.p)
def stage(pic): return pic[240:710, 420:1250]
s = Sc().app('slides').t(30).check(6, 2, 1).check(11, W + 0, 1)
s.key(13).typ('NeOS in one hour').key(13).check(11, W + 8, 2).typ('What it is and where it goes').check(11, W + 3, 16).check(11, W + 4, 28).check(11, W + 2, 0)
s.key(109, 4).check(11, W + 0, 2).check(11, W + 1, 1).check(11, W + 2, 1).typ('Why another system').key(13)
s.typ('Small enough to read').key(13).typ('Fast on old machines').key(13).key(9).typ('boots in seconds').key(13).typ('no background work').key(13).key(9, 8).typ('Yours: no account needed')
body = 'Small enough to read\nFast on old machines\n\tboots in seconds\n\tno background work\nYours: no account needed'
s.check(11, W + 4, len(body)).key(27).click(830, 780).check(11, W + 8, 3).typ('Mention the boot time.').check(11, W + 10, 22).key(27)
s.click(885, 216).check(11, W + 2, 2).key(122, 4).check(11, W + 2, 1).key(121, 4).check(11, W + 2, 2).key(122, 4)
s.key(100, 4).check(11, W + 0, 3).check(11, W + 1, 2).check(11, W + 4, len(body)).click(483, 216).check(11, W + 1, 1).key(116, 4).check(11, W + 7, 1)
s.key(115, 4).check(11, W + 6, 2).typ('talk').key(13).t(3).check(11, W + 6, 0).check(11, W + 5, 0).shot()
s.key(110, 4).t(2).check(11, W + 0, 1).check(11, W + 7, 0).key(111, 4).t(3).check(11, W + 6, 1).key(13).t(3).check(11, W + 0, 3).check(11, W + 7, 1)
s.key(203).check(11, W + 1, 1).check(11, W + 4, len(body)).check(11, W + 10, 22).check(11, W + 2, 1).shot()
s.key(112, 4).check(11, W + 9, 1).t(2).shot().key(201).check(11, W + 1, 2).key(201).check(11, W + 9, 0)
p = sim('Slides: titles, points one step in, notes, layouts, undo, duplicate, move, themes, save as Markdown, open, the show', s)
if len(p) == 3:
    a, b, c = p
    Image.fromarray(a.astype('uint8')).save('build/office/slides.png'); Image.fromarray(c.astype('uint8')).save('build/office/slides-show.png')
    d = (abs(stage(a) - stage(b)).sum(axis=2) > 60).sum()
    check(d < 40, 'the slide read back from its file looks the same as before saving (%d pixels differ)' % d)
    dark = (stage(a).sum(axis=2) < 200).mean()
    check(dark > 0.5, 'the Lava theme paints the slide dark (%d%% of it)' % (dark * 100))
    check((c[200:1000, 200:1700].sum(axis=2) < 200).mean() > 0.6 and abs(c - a)[300:700].sum() > 1000000, 'the show takes the whole window')
else:
    check(bool(ONLY), 'three pictures of Slides')

s = Sc().app('terminal').t(20)
for q in ['# Hello', '- one', '- two', '---', '# Second', 'Plain line', '<!-- notes: say hi -->']: s.typ('exact ' + q + ' >> Documents/aaa.md').key(13).t(3)
s.app('slides').t(30).key(111, 4).t(3).check(11, V + 6, 1).key(13).t(3).check(11, V + 0, 2).check(11, V + 2, 1).check(11, V + 3, 5).check(11, V + 4, 7)
s.key(203).check(11, V + 3, 6).check(11, V + 4, 10).check(11, V + 10, 6)
p = sim('Slides reads Markdown written elsewhere: headings, points, notes', s)

# ---------------------------------------------------------------- PDF Reader (cells: pdf_mirror in pkg/pdf/pdf5_ui.p). tests/test_pdf.py has the file side
def put_pdf():
    """a script that has put tests/pdf/packed.pdf into Documents, and the file's number"""
    s = Sc().app('terminal').t(20).typ('echo zqzq > Documents/report.pdf').key(13).t(3)
    q = Sc(); q.c = s.c + ['X %d' % i for i in range(16, 400)]
    e = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + q.c) + '\n').encode(), capture_output=True).stderr
    m = re.search(rb'X (\d+) \d+\nzqzq', e); n = int(m[1]); d = open('tests/pdf/packed.pdf', 'rb').read()
    s.c += ['W %d 256' % n] + ['W %d %d' % (n, b) for b in d] + ['E 12 %d %d' % (n, len(d))]
    return s
if not ONLY or 'PDF' in ONLY:
    s = put_pdf().app('pdf reader').t(30).check(6, 3, 1).check(11, V + 9, 0).key(111, 4).t(3).check(11, V + 11, 1).key(13).t(4)
    s.check(11, V + 9, 1).check(11, V + 0, 2).check(11, V + 1, 0).check(11, V + 4, 160).shot()
    s.key(102, 4).typ('fox').check(11, V + 6, 30).check(11, V + 7, 0).key(13).check(11, V + 7, 1).shot()
    s.key(8).key(8).key(8).typ('courier').check(11, V + 6, 0).key(13).check(11, V + 1, 1).check(11, V + 6, 1).key(27)
    s.key(ord('1')).key(13).check(11, V + 1, 0).key(43).check(11, V + 4, 200).key(201).check(11, V + 18, 80).check(11, V + 1, 0).key(ord('w')).check(11, V + 4, 160)
    s.key(201).check(11, V + 1, 1).key(200).check(11, V + 1, 0).key(32).key(32).t(2).shot()
    s.click(980, 208).check(11, V + 5, 4).typ('Ada Lovelace').key(13).check(11, V + 8, 1).click(700, 600).check(11, V + 8, 2)
    s.click(1100, 208).t(4).check(11, V + 8, 0).check(11, V + 9, 1).check(11, V + 0, 2).shot().key(111, 4).t(2).check(11, V + 11, 2)
    p = sim('PDF Reader: open, find on this page and the next, go to a page, zoom, move sideways, sign, the signed copy opens', s)
    s = put_pdf().typ('echo zz >> Documents/sums.csv').key(13).t(2).app('report.pdf').check(6, 3, 1).check(11, V + 9, 1).check(11, V + 0, 2)
    s.app('sums.csv').check(6, 4, 1).check(11, 4 * 128 + 5, 0)
    s.typ('5').key(13).check(11, 4 * 128 + 5, 1).app('sums.csv').check(11, 4 * 128 + 6, 3).key(27).check(11, 4 * 128 + 6, 0).check(11, 4 * 128 + 5, 1)
    sim('PDF and CSV files open in their apps from the drawer, and a sheet with unsaved work asks before it gives way', s)
    if len(p) == 4:
        a, b, c, d = p
        check(ink(a, 300, 300, 800, 580) > 8000, 'the page is on screen (%d dark pixels)' % ink(a, 300, 300, 800, 580))
        yel = lambda q: int(((q[240:880, 200:1200, 0] > 240) & (q[240:880, 200:1200, 2] < 190) & (q[240:880, 200:1200, 1] > 200)).sum())
        check(yel(a) < 50 and yel(b) > 3000, 'what was looked for is marked (%d yellow pixels)' % yel(b))
        red = ((c[240:880, 200:1200] == [204, 26, 26]).all(axis=2)).sum()
        check(red > 20000, 'the filled box and circle are painted in the colour of the file (%d pixels)' % red)
        blue = (abs(d - c)[560:615, 690:930].sum(axis=2) > 60).sum()
        check(blue > 600, 'the name stands where it was clicked, read back from the signed file (%d pixels)' % blue)
        Image.fromarray(d.astype('uint8')).save('build/office/pdf.png')
    else:
        check(False, 'four pictures of PDF Reader')

print('office: all passed' if not fails else 'office: %d FAILED' % len(fails))
sys.exit(1 if fails else 0)
