#!/usr/bin/env python3
"""A picture of what the page engine draws for a page, without starting NeOS: build/web-host (tools/build_webhost.sh) draws, this
paints its calls with the desktop's own fonts.   usage: webshot.py page.html out.png [width]"""
import os, re, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
src = open(os.path.join(ROOT, 'tools/mkassets.py')).read()
INTER = re.search(r"^INTER = '(.*)'", src, re.M)[1]; OUTFIT = os.path.join(ROOT, 'assets/fonts/Outfit-%s.ttf'); MONO = re.search(r"^MONO = '(.*)'", src, re.M)[1]
EXTRA = re.search(r"^EXTRA = '(.*)'", src, re.M)[1]
FONTS = {m[0]: (eval(m[1], {'INTER': INTER, 'OUTFIT': OUTFIT, 'MONO': MONO}), int(m[2])) for m in re.findall(r"\('(F_\w+)', ([^,]+), (\d+)\)", src)}
IDS = {int(n): name for name, n in re.findall(r'const (F_\w+) (\d+)', open(os.path.join(ROOT, 'prog/fonts.p')).read())}
gen = open(os.path.join(ROOT, 'build/assets_gen.p')).read()
ASC = {n: int(v) for n, v in re.findall(r'const (F_\w+)_ASC (\d+)', gen)}

def shot(page, out, width=800):
    dump = subprocess.run([os.path.join(ROOT, 'build/web-host')], input=b'%d\n' % width + page, capture_output=True).stdout
    lines = dump.split(b'\n')
    d = lines[0].split(b' ')
    h = max(int(d[2]), 1)
    im = Image.new('RGB', (width, min(h, 6000)), 'white'); dr = ImageDraw.Draw(im, 'RGBA')
    cache = {}
    for l in lines[1:]:
        if l[:2] == b'R ':
            x, y, w, hh, col, rad, op = l[2:].split(b' ')[:7]
            x, y, w, hh, rad, op = int(x), int(y), int(w), int(hh), int(rad), int(op)
            if w > 0 and hh > 0:
                c = tuple(int(col[i:i + 2], 16) for i in (0, 2, 4)) + (min(op, 255),)
                dr.rounded_rectangle([x, y, x + w - 1, y + hh - 1], radius=min(rad, w // 2, hh // 2), fill=c)
        if l[:2] == b'T ':
            f, x, y, col, text = l[2:].split(b' ', 4)
            name = IDS[int(f)]
            if name not in cache: cache[name] = ImageFont.truetype(*FONTS[name])
            s = ''.join(chr(c) if 32 <= c < 128 else (EXTRA[c - 128] if 128 <= c < 144 else ' ') for c in text)
            dr.text((int(x), int(y) + ASC[name]), s, font=cache[name], fill='#' + col.decode(), anchor='ls')
    im.save(out)
    return dump

if __name__ == '__main__':
    shot(open(sys.argv[1], 'rb').read(), sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 800)
