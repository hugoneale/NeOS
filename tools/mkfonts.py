#!/usr/bin/env python3
"""The typefaces NeOS brings along for documents (assets/fonts/doc/*.ttf), made once from the Liberation faces and kept in the
repository, so a build needs neither this script nor those faces.

Liberation Sans, Serif and Mono have the widths of Arial, Times New Roman and Courier New, which is what letters, reports and PDF
files written elsewhere expect. They are under the SIL Open Font License 1.1 with the reserved names Liberation, Arimo, Tinos and
Cousine. What is made here is a modified version (only the Western European letters, no hinting), so by the licence it carries
another name: NeOS Sans, NeOS Serif, NeOS Mono. The licence and the copyright lines stay in every file and in
assets/fonts/doc/LICENSE.txt.

  usage: mkfonts.py [folder with the Liberation .ttf files]      needs fontTools"""
import os, sys
from fontTools import subset
from fontTools.ttLib import TTFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = sys.argv[1] if len(sys.argv) > 1 else '/usr/share/fonts/truetype/liberation'
OUT = os.path.join(ROOT, 'assets', 'fonts', 'doc')
FAMILY = {'Sans': 'NeOS Sans', 'Serif': 'NeOS Serif', 'Mono': 'NeOS Mono'}
STYLE = {'Regular': 'Regular', 'Bold': 'Bold', 'Italic': 'Italic', 'BoldItalic': 'Bold Italic'}
# every letter a byte of a document can stand for: Windows-1252, the code page of RTF and of PDF's standard encoding
CODES = sorted({ord(bytes([b]).decode('cp1252', 'replace')) for b in range(32, 256)} - {0xfffd} | {0x2212, 0x2022, 0x25cf, 0xfb01, 0xfb02})

def make(kind, style):
    f = TTFont(os.path.join(SRC, 'Liberation%s-%s.ttf' % (kind, style)))
    opt = subset.Options()
    opt.hinting = False
    opt.layout_features = []
    opt.name_IDs = [0, 1, 2, 3, 4, 6, 13, 14]
    opt.notdef_outline = True
    opt.drop_tables += ['GSUB', 'GPOS', 'GDEF', 'DSIG', 'gasp', 'FFTM', 'kern', 'hdmx', 'VDMX', 'LTSH']
    s = subset.Subsetter(opt)
    s.populate(unicodes=CODES)
    s.subset(f)
    fam, sty = FAMILY[kind], STYLE[style]
    full = fam if sty == 'Regular' else fam + ' ' + sty
    for rec in list(f['name'].names):
        i = rec.nameID
        if i == 1: rec.string = fam
        elif i == 2: rec.string = sty
        elif i == 3: rec.string = 'NeOS:' + full
        elif i == 4: rec.string = full
        elif i == 6: rec.string = full.replace(' ', '')
    name = '%s-%s.ttf' % (fam.replace(' ', ''), style)
    f.save(os.path.join(OUT, name))
    return name, os.path.getsize(os.path.join(OUT, name))

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for kind in FAMILY:
        for style in STYLE:
            n, b = make(kind, style)
            total += b
            print('%-28s %6d bytes' % (n, b))
    print('together %d bytes' % total)
