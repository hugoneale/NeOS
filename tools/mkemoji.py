#!/usr/bin/env python3
"""The emoji of NeOS: small pictures of Google's Noto Color Emoji (SIL Open Font License 1.1, assets/EMOJI-LICENSE.txt), their groups,
names and the words the emoji keyboard finds them by. Run by hand when the font changes; the result, assets/emoji.bin, is in the repository.
  tools/mkemoji.py NotoColorEmoji.ttf data-by-group.json en.xml
data-by-group.json is from the npm package unicode-emoji-json (MIT, made from Unicode's emoji-test.txt), en.xml from Unicode's CLDR
(common/annotations). Every emoji that is one letter of Unicode is taken: flags, families and skin colours are several, and are not.
The file is zlib: how many (4 bytes), then for each, in the order of the keyboard: its number (4 bytes), its group (1 byte), its words
(1 byte how long, then the text: the name, a stroke, other words), and for each size in SIZES a palette of 16 colours (premultiplied ARGB)
and half a byte a pixel, the left one in the lower half. read() gives them back, and tools/mkassets.py puts them in the asset pack."""
import json, os, re, struct, sys, zlib
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets/emoji.bin')
SIZES = (20, 28)
GROUPS = ['Smileys & Emotion', 'People & Body', 'Animals & Nature', 'Food & Drink', 'Travel & Places', 'Activities', 'Objects', 'Symbols']
PAL = 16

def read():
    """[(number, group, words, [the picture in each size, as it is stored])]"""
    d = zlib.decompress(open(OUT, 'rb').read()); n, = struct.unpack_from('<I', d); at = 4; out = []
    for _ in range(n):
        u, g, k = struct.unpack_from('<IBB', d, at); at += 6
        w = d[at:at + k].decode(); at += k; pics = []
        for s in SIZES: pics.append(d[at:at + PAL * 4 + s * s // 2]); at += PAL * 4 + s * s // 2
        out.append((u, g, w, pics))
    return out

def few(px):
    """the pixels (n, 4) in at most PAL colours: the palette, and a number for each pixel. The first colour is nothing at all"""
    px = px.astype(np.float32); idx = np.zeros(len(px), 'u1'); pal = np.zeros((PAL, 4), np.float32)
    live = px[:, 3] > 3; p = px[live]
    boxes = [np.arange(len(p))]
    while len(boxes) < PAL - 1:                          # cut the box that is spread the most, in the middle of its widest colour
        sp = [(float(p[b].var(0).max()) * len(b), i) for i, b in enumerate(boxes)]; v, i = max(sp)
        if v < 1: break
        b = boxes.pop(i); k = p[b].var(0).argmax(); o = b[np.argsort(p[b][:, k])]; boxes += [o[:len(o) // 2], o[len(o) // 2:]]
    c = np.array([p[b].mean(0) for b in boxes])
    for _ in range(8):
        near = ((p[:, None] - c[None]) ** 2).sum(2).argmin(1)
        for i in range(len(c)):
            if (near == i).any(): c[i] = p[near == i].mean(0)
    pal[1:1 + len(c)] = c; idx[live] = near + 1
    q = np.clip(pal + .5, 0, 255).astype(np.uint32); q[:, :3] = np.minimum(q[:, :3], q[:, 3:])
    return (q[:, 3] << 24 | q[:, 0] << 16 | q[:, 1] << 8 | q[:, 2]).astype('<u4'), idx

def main(font, groups, notes):
    from PIL import Image, ImageDraw, ImageFont
    from fontTools.ttLib import TTFont
    import html
    f = ImageFont.truetype(font, 109); cmap = TTFont(font).getBestCmap()
    words = {html.unescape(m.group(1)): html.unescape(m.group(2)) for m in re.finditer(r'<annotation cp="([^"]+)">([^<]*)<', open(notes, encoding='utf8').read())}
    out = []
    for g in json.load(open(groups, encoding='utf8')):
        if g['name'] not in GROUPS: continue
        for e in g['emojis']:
            s = e['emoji'].replace('\ufe0f', '')
            if len(s) != 1 or ord(s) not in cmap or ord(s) < 0x2000: continue
            have = []
            for w in re.sub(r'[^a-z0-9 ]', ' ', (e['name'] + ' ' + words.get(s, '').replace('|', ' ')).lower()).split():
                if w not in have and w not in ('of', 'the', 'and', 'with', 'in', 'a', 'on'): have.append(w)
            # the name is kept as it is said; what else it is found by comes behind a stroke
            name = re.sub(r'[^ -~]', '', e['name'].replace('“', '').replace('”', '').replace('’', "'"))
            line = name + '|' + ' '.join(w for w in have if w not in name.lower().split())
            while len(line) > 250: line = line.rsplit(' ', 1)[0]
            big = Image.new('RGBA', (136, 136)); ImageDraw.Draw(big).text((0, 0), s, font=f, embedded_color=True)
            box = big.getbbox()
            if box is None: continue
            # the picture of every letter of this font is 136 by 128; they stand in the middle of a square
            sq = Image.new('RGBA', (136, 136)); sq.paste(big.crop(box), ((136 - box[2] + box[0]) // 2, (136 - box[3] + box[1]) // 2))
            a = np.asarray(sq).astype(np.float32); a = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3]])
            rec = struct.pack('<IBB', ord(s), GROUPS.index(g['name']), len(line)) + line.encode()
            for z in SIZES:
                sm = np.dstack([np.asarray(Image.fromarray(a[..., k]).resize((z, z), Image.LANCZOS)) for k in range(4)])
                pal, idx = few(np.clip(sm, 0, 255).reshape(-1, 4)); rec += pal.tobytes() + (idx[::2] | idx[1::2] << 4).tobytes()
            out.append(rec)
    open(OUT, 'wb').write(zlib.compress(struct.pack('<I', len(out)) + b''.join(out), 9))
    print(len(out), 'emoji,', os.path.getsize(OUT), 'bytes')

if __name__ == '__main__': main(*sys.argv[1:])
