#!/usr/bin/env python3
"""Builds the NeoBoot asset pack (fonts, marks, glass render, morph path) and the P-Type constants that locate
every asset in it. The pack sits on the drive's plain boot area; NeoBoot checks its SHA-256 against the value compiled
in here before using a byte of it, so a tampered pack is refused (the 'signed subset of tokens' of the design doc).
  tools/mkassets.py build/assets.bin build/assets_gen.p"""
import hashlib, io, re, struct, sys, os
import numpy as np
from PIL import Image, ImageFont
import cairosvg

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INTER = '/usr/share/fonts/opentype/inter/Inter-%s.otf'
MONO = '/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-%s.ttf'
# code points above ASCII, packed into single bytes 128.. (gentexts.py uses the same table)
EXTRA = '•·↑↓—…▶✓○●→»'
FONTS = [  # name, file, px
    ('F_BODY', INTER % 'Regular', 17), ('F_SMALL', INTER % 'Regular', 15), ('F_ROWT', INTER % 'SemiBold', 21),
    ('F_TITLE', INTER % 'SemiBold', 72), ('F_SUB', INTER % 'SemiBold', 23), ('F_SUB2', INTER % 'Regular', 20),
    ('F_MONO', MONO % 'Regular', 15), ('F_MONO2', MONO % 'Regular', 18), ('F_H2', INTER % 'SemiBold', 30),
    ('F_BTN', INTER % 'SemiBold', 18), ('F_WORD', INTER % 'SemiBold', 54), ('F_TINY', INTER % 'Medium', 13),
]
BG = (253, 246, 246)

def font_blob(path, px):
    f = ImageFont.truetype(path, px)
    asc, desc = f.getmetrics()
    recs, bmps = [], b''
    for code in range(140):
        ch = chr(code) if code < 128 else (EXTRA[code - 128] if code - 128 < len(EXTRA) else ' ')
        if code < 32: ch = ' '
        m = f.getmask2(ch, mode='L')
        mask, (ox, oy) = m[0], m[1]
        w, h = mask.size
        data = bytes(mask) if w and h else b''
        adv = int(round(f.getlength(ch) * 4))
        recs.append((len(bmps), w, h, ox, oy - asc, adv))   # oy - asc: top of bitmap relative to the baseline
        bmps += data
    return recs, bmps, asc, desc

def premul(img):
    a = np.asarray(img.convert('RGBA')).astype(np.uint32)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    r = r * al // 255; g = g * al // 255; b = b * al // 255
    return ((al << 24) | (r << 16) | (g << 8) | b).astype('<u4').tobytes()

def flat_mark(h, color='#C8102E'):
    svg = open(os.path.join(ROOT, 'assets/src/neos-mark-flat.svg')).read().replace('#C8102E', color)
    vb = [float(v) for v in re.search(r'viewBox="([^"]+)"', svg).group(1).split()]
    w = int(round(h * vb[2] / vb[3]))
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=w * 4, output_height=h * 4)
    return Image.open(io.BytesIO(png)).convert('RGBA').resize((w, h), Image.LANCZOS)

def mark_path(h, step=2.0):
    svg = open(os.path.join(ROOT, 'assets/src/neos-mark-flat.svg')).read()
    vb = [float(v) for v in re.search(r'viewBox="([^"]+)"', svg).group(1).split()]
    s = h / vb[3]
    out = []
    for seg in re.findall(r'M([^Z]+)Z', svg):
        pts = np.array([(float(x), float(y)) for x, y in re.findall(r'([-\d.]+) ([-\d.]+)', seg)]) * s
        pts = np.vstack([pts, pts[:1]])
        d = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
        n = max(8, int(d[-1] / step))
        u = np.linspace(0, d[-1], n)
        out.append(np.stack([np.interp(u, d, pts[:, 0]), np.interp(u, d, pts[:, 1])], 1))
    return out

def glass_mark(target_w):
    # assets/glass_mark.py already renders unpremultiplied RGBA over transparent, matched to the boot background
    img = Image.open(os.path.join(ROOT, 'assets/src/neos-mark-glass.png')).convert('RGBA')
    h = int(round(target_w * img.height / img.width))
    return img.resize((target_w, h), Image.LANCZOS)

RESPONDERS = [  # cold-stored in Bedrock, per the NeOS design document
    ('Quack', 'DEBUGGER', 'Reads the NeSecure header and checks magic, size and encryption progress.'),
    ('Gremlin', 'TESTER', 'Decrypts 64 sample sectors across the volume and checks every signature.'),
    ('Wrench', 'DEVOPS', 'Proves the Bedrock partition is read-only by attempting a write that must be refused.'),
    ('Town Crier', 'HERALD', 'Summarises the findings and offers Load into Normal OS or Stay in Bedrock.'),
]

def bedrock_image():
    """The Bedrock partition: a signed, read-only manifest of the recovery shell and its responders."""
    img = bytearray(b'NEBEDRK1') + struct.pack('<QQQ', 1, 1, len(RESPONDERS))  # version, read-only flag, count
    for name, role, play in RESPONDERS:
        rec = name.encode().ljust(16, b'\0') + role.encode().ljust(16, b'\0') + play.encode().ljust(224, b'\0')
        img += rec
    img += b'NeOS Bedrock recovery shell. Mounted read-only by NeBoot; the ATA driver refuses writes while it runs.'
    while len(img) < 65536: img.append(0)
    return bytes(img)

def main(out_bin, out_p):
    pack = bytearray(b'NEOSAST1' + bytes(56))
    consts = []
    def align():
        while len(pack) % 16: pack.append(0)
    for name, path, px in FONTS:
        recs, bmps, asc, desc = font_blob(path, px)
        align(); base = len(pack)
        tbl = b''.join(struct.pack('<IHHhhHH', base + 140 * 16 + o, w, h, bx, by, adv, 0) for (o, w, h, bx, by, adv) in recs)
        pack += tbl + bmps
        consts += [(name, base), (name + '_ASC', asc), (name + '_LH', asc + desc)]
    images = [('I_MARK40', flat_mark(40)), ('I_MARK30', flat_mark(30)), ('I_MARK86', flat_mark(86)),
              ('I_MARK104', flat_mark(104)), ('I_MARKBIG', flat_mark(300)), ('I_MARKW40', flat_mark(40, '#FFFFFF')),
              ('I_MARKW22', flat_mark(22, '#FFFFFF')), ('I_MARK22', flat_mark(22))]
    gw = glass_mark(560); images.append(('I_GLASS', gw))
    for name, img in images:
        align(); base = len(pack); pack += premul(img)
        consts += [(name, base), (name + '_W', img.width), (name + '_H', img.height)]
    # morph path: contours of the 300 px mark, i16 pairs, a contour ends with (-32768, n)
    align(); base = len(pack); n = 0
    for c in mark_path(300):
        for x, y in c:
            pack += struct.pack('<hh', int(round(x * 4)), int(round(y * 4))); n += 1
        pack += struct.pack('<hh', -32768, 0); n += 1
    consts += [('P_MARK', base), ('P_MARK_N', n)]
    while len(pack) % 512: pack.append(0)
    struct.pack_into('<QQ', pack, 8, len(pack), len(FONTS))
    open(out_bin, 'wb').write(pack)
    hsh = hashlib.sha256(pack).digest()
    lines = ['; generated by tools/mkassets.py: where everything is in the asset pack, and the pack\'s SHA-256']
    lines += ['const %s %d' % (k, v) for k, v in consts]
    lines.append('const ASSET_BYTES %d' % len(pack))
    lines.append('const ASSET_SECTORS %d' % (len(pack) // 512))
    lines.append('static ASSETS %d' % len(pack))
    for i in range(4):
        lines.append('const ASSET_H%d 0x%016x' % (i, struct.unpack('<Q', hsh[i * 8:i * 8 + 8])[0]))
    br = bedrock_image()
    open(os.path.join(os.path.dirname(out_bin), 'bedrock.img'), 'wb').write(br)
    bh = hashlib.sha256(br).digest()
    lines.append('const BR_BYTES %d' % len(br))
    lines.append('const BR_SECTORS %d' % (len(br) // 512))
    for i in range(4):
        lines.append('const BR_H%d 0x%016x' % (i, struct.unpack('<Q', bh[i * 8:i * 8 + 8])[0]))
    open(out_p, 'w').write('\n'.join(lines) + '\n')
    print('asset pack %d bytes, sha256 %s' % (len(pack), hsh.hex()))

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
