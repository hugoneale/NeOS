#!/usr/bin/env python3
"""Writes kernel/confont.p: the letters of the start-up log (kernel/scrlog.p), 8 x 16 dots each, drawn once from JetBrains Mono.
The result is kept in the repository, so that building the kernel needs no font.   tools/mkconfont.py"""
import os
from PIL import Image, ImageDraw, ImageFont
font = ImageFont.truetype('/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Medium.ttf', 13)
out = ['; made by tools/mkconfont.py: 8 x 16 dots for each of the characters 32 to 126, a byte a row, the left dot in bit 7.',
       '; Two words a character in SCF: rows 0-7, then rows 8-15, the first row in the lowest byte', 'static SCF 1520', 'fn scf_init', '  f = static SCF']
for i, ch in enumerate(range(32, 127)):
    im = Image.new('L', (8, 16), 0)
    ImageDraw.Draw(im).text((0, -1), chr(ch), font=font, fill=255)
    rows = [sum((1 << (7 - x)) for x in range(8) if im.getpixel((x, y)) > 96) for y in range(16)]
    for half in range(2):
        v = sum(rows[half * 8 + k] << (8 * k) for k in range(8))
        if v: out.append('  st64 f %d 0x%x' % (i * 2 + half, v))
out.append('endfn')
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'kernel', 'confont.p'), 'w').write('\n'.join(out) + '\n')
