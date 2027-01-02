#!/usr/bin/env python3
"""Builds the NeoBoot asset pack (fonts, marks, glass render, morph path) and the P-Type constants that locate
every asset in it. The pack sits on the drive's plain boot area; NeoBoot checks its SHA-256 against the value compiled
in here before using a byte of it, so a tampered pack is refused (the 'signed subset of tokens' of the design doc).
  tools/mkassets.py build/assets.bin build/assets_gen.p"""
import unicodedata, hashlib, io, math, re, struct, sys, os
import numpy as np
import glob
from PIL import Image, ImageDraw, ImageFont
import cairosvg

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INTER = '/usr/share/fonts/opentype/inter/Inter-%s.otf'
# Outfit (SIL Open Font License 1.1, assets/fonts): the Lava Lamp Liquid UI face. Inter fills the few symbols it lacks.
OUTFIT = os.path.join(ROOT, 'assets/fonts/Outfit-%s.ttf')
OUT_W = {'300': 'Light', '400': 'Regular', '500': 'Medium', '600': 'SemiBold'}
MONO = '/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-%s.ttf'
# code points above ASCII, packed into single bytes 128.. (gentexts.py uses the same table)
EXTRA = '•·↑↓—…▶✓○●→»×÷−←'
# Inter is the interface (docs/DESIGN.md, section 5); Outfit stays in the wordmark and the start-up
FONTS = [  # name, file, px
    ('F_BODY', INTER % 'Regular', 16), ('F_SMALL', INTER % 'Regular', 15), ('F_ROWT', INTER % 'Medium', 20),
    ('F_TITLE', OUTFIT % '500', 78), ('F_SUB', OUTFIT % '500', 24), ('F_SUB2', OUTFIT % '400', 21),
    ('F_MONO', MONO % 'Regular', 15), ('F_MONO2', MONO % 'Regular', 18), ('F_TERM13', MONO % 'Regular', 40 / 3), ('F_TERM18', MONO % 'Regular', 55 / 3), ('F_TERM22', MONO % 'Regular', 65 / 3),   # the Terminal's: letters 8, 11 and 13 whole pixels wide
    ('F_H2', INTER % 'Medium', 28),
    ('F_BTN', INTER % 'Medium', 16), ('F_CLOCK', INTER % 'Light', 132), ('F_CLOCKX', INTER % 'Light', 260), ('F_WORD', OUTFIT % '500', 58), ('F_TINY', INTER % 'Medium', 13),
    ('F_H1', '/usr/share/fonts/opentype/inter/InterDisplay-SemiBold.otf', 36),
    # what the four small sizes are drawn with while the text is set to Large (txt_big in boot/gfx.p)
    ('F_BODYL', INTER % 'Regular', 18), ('F_SMALLL', INTER % 'Regular', 17), ('F_BTNL', INTER % 'Medium', 18), ('F_TINYL', INTER % 'Medium', 15),
]
# px added above the baseline, so that Inter's letters, and not the lines they stand in, are in the middle of buttons and fields
# (tests/test_centre.py measures it). The sizes that share a row move together, or their baselines would part
DROP = {'F_BODY': 0, 'F_SMALL': -1, 'F_ROWT': 1, 'F_H2': 1, 'F_BTN': 0, 'F_TINY': 0, 'F_BODYL': 0, 'F_SMALLL': -1, 'F_BTNL': 0, 'F_TINYL': 0}
BG = (253, 246, 246)

# the letters behind the 144 of every font: with marks (Latin-1 and Latin Extended-A), then these, by their Unicode numbers. tools/mkassets.py
# writes the list into the pack (A_LET), and letter_of in boot/gfx.p finds a letter's place by it
LETTERS = [0x192, 0x218, 0x219, 0x21a, 0x21b, 0x2c6, 0x2dc, 0x1e9e, 0x2010, 0x2011, 0x2012, 0x2013, 0x2014, 0x2015, 0x2018, 0x2019, 0x201a, 0x201c, 0x201d, 0x201e, 0x2020,
           0x2021, 0x2022, 0x2026, 0x2030, 0x2032, 0x2033, 0x2039, 0x203a, 0x20ac, 0x2116, 0x2122, 0x2190, 0x2191, 0x2192, 0x2193, 0x2194, 0x2212, 0x221a, 0x221e, 0x2248,
           0x2260, 0x2264, 0x2265, 0x25b6, 0x25cb, 0x25cf, 0x2713]
MORE = list(range(0xa0, 0x180)) + LETTERS
GLYPHS = 144 + len(MORE)
def plain(ch):
    """the letter without its mark, for the large sizes, which hold no marked ones: there only a few words of NeOS itself are drawn"""
    p = unicodedata.normalize('NFKD', ch)[0]
    return {'ß': 's', 'æ': 'a', 'Æ': 'A', 'ø': 'o', 'Ø': 'O', 'œ': 'o', 'Œ': 'O', 'ł': 'l', 'Ł': 'L', 'đ': 'd', 'Đ': 'D', '€': 'E', '£': 'L'}.get(ch, p if p < '\x7f' else '?')

def sign_words(c):
    """what a letter or sign is found by on the emoji keyboard: its name, a stroke, other words"""
    n = unicodedata.name(c).lower()
    for a, b in (('latin small letter ', 'small '), ('latin capital letter ', 'capital '), ('latin small ligature ', 'small '), ('latin capital ligature ', 'capital '), ('vulgar fraction ', ''), ('-', ' ')):
        n = n.replace(a, b)
    more = {'£': 'money uk british', '€': 'money', '$': 'money', '¥': 'money yuan', '¢': 'money', '™': 'tm', '½': '1/2', '¼': '1/4', '¾': '3/4', '×': 'times', '…': 'dots', '–': 'hyphen', '—': 'hyphen long', '°': 'temperature'}.get(c, '')
    if c.isalpha() and 'letter' in unicodedata.name(c).lower(): more = ('accent ' + plain(c).lower() + ' ' + more).strip()
    return n + '|' + more

def font_blob(path, px):
    f = ImageFont.truetype(path, px)
    asc, desc = f.getmetrics()
    from fontTools.ttLib import TTFont
    cmap = TTFont(path).getBestCmap()
    fb = None
    if 'Outfit' in path:
        w = OUT_W[path.rsplit('-', 1)[1][:3]]
        fb = ImageFont.truetype(INTER % w, px)
    recs, bmps = [], b''
    for code in range(144):
        ch = chr(code) if code < 128 else (EXTRA[code - 128] if code - 128 < len(EXTRA) else ' ')
        if code < 32: ch = ' '
        if px >= 120 and ch not in '0123456789:': ch = ' '   # the login clock only draws the time: keep the pack small
        g = f if (ord(ch) in cmap or fb is None) else fb
        m = g.getmask2(ch, mode='L')
        mask, (ox, oy) = m[0], m[1]
        w, h = mask.size
        data = bytes(mask) if w and h else b''
        adv = int(round(g.getlength(ch) * 4))
        if px >= 120: adv -= px * 4 // 20   # the time at that size: set tighter, by a twentieth
        recs.append((len(bmps), w, h, ox, oy - g.getmetrics()[0], adv))   # oy - asc: top of bitmap relative to the baseline
        bmps += data
    for u in MORE:
        ch = chr(u); g = f if (u in cmap or fb is None) else fb
        if px > 30: recs.append(recs[ord(plain(ch))]); continue
        m = g.getmask2(ch, mode='L'); mask, (ox, oy) = m[0], m[1]; w, h = mask.size
        recs.append((len(bmps), w, h, ox, oy - g.getmetrics()[0], int(round(g.getlength(ch) * 4)))); bmps += bytes(mask) if w and h else b''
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

L_X, L_Y = 560, 120          # where the Lava Lamp Liquid layers sit on the 1920x1080 start-up screen

def lava_layers():
    src = os.path.join(ROOT, 'assets/src')
    shell = Image.open(os.path.join(src, 'lava-shell.png')).convert('RGBA')
    liq = Image.open(os.path.join(src, 'lava-liquid.png')).convert('RGBA')
    flat = Image.open(os.path.join(src, 'lava-flat.png')).convert('RGBA')
    u = np.load(os.path.join(src, 'lava-flow.npy'))
    px, py = [int(v) for v in open(os.path.join(src, 'lava-pour.txt')).read().split()]
    return shell, liq, flat, u, px + L_X, py + L_Y

def lockup_text(text, wt, px, track, color=(48, 15, 18)):
    """a line of Outfit, letter-spaced, as an image (the NeOS / OPERATING SYSTEM lockup)"""
    f = ImageFont.truetype(OUTFIT % wt, px)
    widths = [f.getlength(c) for c in text]
    w = int(sum(widths) + track * (len(text) - 1)) + 8
    asc, desc = f.getmetrics()
    from PIL import ImageDraw
    m = Image.new('L', (w, asc + desc + 4), 0); d = ImageDraw.Draw(m)
    x = 4.0
    for c, cw in zip(text, widths):
        d.text((x, 2), c, font=f, fill=255); x += cw + track
    bb = m.getbbox(); m = m.crop(bb)
    img = Image.new('RGBA', m.size, color + (0,)); img.putalpha(m)
    return img

def sweep_path(px, py):
    """the opening sweep: a cherry comet swings in from the lower left, circles the logo and lands on the pour point"""
    wp = np.array([(-120, 1000), (360, 1040), (1080, 980), (1560, 700), (1500, 300), (1100, 110), (640, 150),
                   (420, 420), (560, 640), (px - 60, py + 30), (px, py)], float)
    pts = []
    P = np.vstack([wp[:1], wp, wp[-1:]])
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for t in np.linspace(0, 1, 200, endpoint=False):
            t2, t3 = t * t, t * t * t
            pts.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    pts.append(wp[-1])
    pts = np.array(pts)
    dd = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
    # ease-in-out along the arc: slow start, fast swing, gentle landing
    n = 900
    s = np.linspace(0, 1, n); s = s * s * (3 - 2 * s)
    uu = s * dd[-1]
    return np.stack([np.interp(uu, dd, pts[:, 0]), np.interp(uu, dd, pts[:, 1])], 1)

# the 3D pictures of the tiles (tools/icons3d renders them in Blender): one square picture for each glyph of shell/icons.p
# that has one, at each of I3D_SIZES. apps/sdk.p `tile` and `icon` pick the size from their own; under 30 px the picture stands without a tile.
# A size after a glyph's name in I3D_ONLY keeps the largest picture to the few tiles that are drawn that large.
I3D_SIZES = [20, 24, 28, 34, 40, 64]
I3D_GLYPHS = 128
I3D_LARGE = {1, 2, 8, 71}     # folders, pictures and texts as tiles in Files
def icons3d():
    out = {}
    src = os.path.join(ROOT, 'assets/src/icons3d')
    for f in sorted(os.listdir(src)):
        if not f.endswith('.png'): continue
        g = int(f.split('-')[0])
        big = Image.open(os.path.join(src, f)).convert('RGBa')
        for k, px in enumerate(I3D_SIZES):
            if px == 64 and g not in I3D_LARGE: continue
            out[(k, g)] = big.resize((px, px), Image.LANCZOS).convert('RGBA')
    return out

# the moving frames (assets/src/icons3d/anim, strips of frames one under the other): two as the pointer comes over a picture and,
# for an app, four more of the loop while it is the window in front. At each of I3D_ASIZES, which are I3D_SIZES 1 to 4.
I3D_AFRAMES = 6
I3D_ASIZES = [24, 28, 34, 40]
I3D_DOCK = 34
def icons3d_anim():
    out = {}
    src = os.path.join(ROOT, 'assets/src/icons3d/anim')
    for f in sorted(os.listdir(src)):
        g = int(f.split('-')[0])
        strip = Image.open(os.path.join(src, f)).convert('RGBa'); n = strip.width
        for k in range(strip.height // n):
            fr = strip.crop((0, k * n, n, k * n + n))
            for z, px in enumerate(I3D_ASIZES):
                if k >= 2 and px != I3D_DOCK: continue          # the loop plays in the dock only (tile_frame)
                out[(z, g, k)] = fr.resize((px, px), Image.LANCZOS).convert('RGBA')
    return out

def squeeze(pack):
    """the pack as the drive holds it, and how many bytes more than the pack it needs to be unpacked in place, packed data at the end of the
    buffer. 32-bit words all through: m << 16 | n, d, the m words that come next, and then n words that stood d words back (boot/main.p,
    unpack_assets). What is the same as an earlier place for three words or more is taken from there"""
    w = np.frombuffer(bytes(pack), '<u4'); N = len(w)
    mix = [np.uint64(k) for k in (0x9e3779b97f4a7c15, 0xc2b2ae3d27d4eb4f, 0x165667b19e3779f9)]
    key = (w[:-2] * mix[0]) ^ (w[1:-1] * mix[1]) ^ (w[2:] * mix[2])
    by = np.argsort(key, kind='stable'); same = key[by[1:]] == key[by[:-1]]
    prev = np.full(N, -1, np.int64); prev[by[1:][same]] = by[:-1][same]         # the last place before with the same three words
    there = np.flatnonzero(prev >= 0); nxt = np.full(N + 1, N, np.int64); nxt[there] = there
    nxt = np.minimum.accumulate(nxt[::-1])[::-1].tolist(); prev = prev.tolist()
    out = []; at = used = need = 0
    def put(m, n, d, at, used):
        """one record, in as many pieces as its two lengths need"""
        nonlocal need
        while m or n:
            a = min(m, 65535); b = min(n, 65535) if a == m else 0
            out.append(struct.pack('<2I', a << 16 | b, d if b else 0)); out.append(w[at:at + a].tobytes())
            at += a + b; used += 2 + a; m -= a; n -= b; need = max(need, at - used)
        return at, used
    while at < N:
        j = nxt[at]; n = d = 0
        if j < N:
            q = prev[j]; d = j - q; step = 64
            while j + n < N:
                a = w[j + n:j + n + step]; no = np.flatnonzero(a != w[q + n:q + n + len(a)])
                if len(no): n += int(no[0]); break
                n += len(a); step *= 4
        assert j >= N or n, 'two places with the same key and other words'
        at, used = put(j - at, n, d, at, used)
    out = b''.join(out); pad = -len(out) % 512
    # the end of the packed data stands at the end of the buffer: before every record what is written must stay behind what is still to be read
    return out + bytes(pad), max(need * 4 + len(out) + pad - len(pack), 0)

def main(out_bin, out_p):
    pack = bytearray(b'NEOSAST1' + bytes(56))
    consts = []
    def align():
        while len(pack) % 16: pack.append(0)
    for name, path, px in FONTS:
        recs, bmps, asc, desc = font_blob(path, px)
        asc += DROP.get(name, 0)
        align(); base = len(pack)
        tbl = b''.join(struct.pack('<IHHhhHH', base + len(recs) * 16 + o, w, h, bx, by, adv, 0) for (o, w, h, bx, by, adv) in recs)
        pack += tbl + bmps
        consts += [(name, base), (name + '_ASC', asc), (name + '_LH', asc + desc)]
    import lineicons                                     # the line icons, laid out like letters: a font for each size
    for px in lineicons.SIZES:
        recs, bmps = lineicons.font(px)
        align(); base = len(pack)
        pack += b''.join(struct.pack('<IHHhhHH', base + len(recs) * 16 + o, w, h, bx, by, adv, 0) for (o, w, h, bx, by, adv) in recs) + bmps
        consts.append(('F_IC%d' % px, base))
    images = [('I_MARK40', flat_mark(40)), ('I_MARK30', flat_mark(30)), ('I_MARK86', flat_mark(86)),
              ('I_MARK104', flat_mark(104)), ('I_MARKW40', flat_mark(40, '#FFFFFF')),
              ('I_MARKW22', flat_mark(22, '#FFFFFF')), ('I_MARK22', flat_mark(22))]
    shell, liq, flat, uflow, lpx, lpy = lava_layers()
    images += [('I_LSHELL', shell), ('I_LLIQ', liq), ('I_LFLAT', flat),
               ('I_WM', lockup_text('NeOS', '500', 118, -2)), ('I_OPS', lockup_text('OPERATING SYSTEM', '400', 25, 9))]
    import cursors                                       # the mouse pointers, one under the other
    images.append(('I_CUR', cursors.strip()))
    # agent characters (tools/icons3d/agents.py): strips of AG_FRAMES square frames, frame f starts f*AG_SIZE rows down
    for i, key in enumerate(['quack', 'gremlin', 'wrench', 'herald', 'kestrel']):
        for m, mood in enumerate(['sleep', 'idle', 'working']):
            strip = Image.open(os.path.join(ROOT, 'assets/src/agents/%s-%s.png' % (key, mood))).convert('RGBA')
            images.append(('I_AG%d' % (i * 3 + m), strip))
    # the themes on the Look page of Settings (tools/gen_lookpics.py), one behind the other in the order of the page, corners cut round
    from PIL import ImageDraw
    for i, key in enumerate(['lava', 'marble', 'soda']):
        im = Image.open(os.path.join(ROOT, 'assets/src/look-%s.png' % key)).convert('RGBA')
        m = Image.new('L', (im.width * 4, im.height * 4), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, m.width - 1, m.height - 1), 40, fill=255)
        im.putalpha(m.resize(im.size, Image.LANCZOS)); images.append(('I_LOOK%d' % i, im))
    for name, img in images:
        align(); base = len(pack); pack += premul(img)
        consts += [(name, base), (name + '_W', img.width), (name + '_H', img.height)]
    consts += [('AG_SIZE', 48), ('AG_FRAMES', 4), ('AG_STEP', consts[[k for k, _ in consts].index('I_AG1')][1] - consts[[k for k, _ in consts].index('I_AG0')][1])]
    align(); base = len(pack); pack += uflow.astype('<u2').tobytes()
    consts += [('U_FLOW', base), ('L_W', shell.width), ('L_H', shell.height), ('L_X', L_X), ('L_Y', L_Y),
               ('L_PX', lpx), ('L_PY', lpy)]
    align(); base = len(pack); pack += open(os.path.join(ROOT, 'assets/knot.bin'), 'rb').read()      # the glass of the lava background (tools/bake_knot.py)
    consts += [('A_KNOT', base)]
    # the typefaces for documents (assets/fonts/doc, tools/mkfonts.py) and Outfit, as the files they are: the desktop puts them into
    # /system/fonts when it starts (apps/sheet.p). A list first: for each 4 bytes where, 4 bytes how long, 24 bytes of name
    faces = sorted(glob.glob(os.path.join(ROOT, 'assets/fonts/doc/*.ttf'))) + [OUTFIT % '400', OUTFIT % '600']
    align(); base = len(pack); pack += bytes(32 * len(faces))
    for i, f in enumerate(faces):
        data = open(f, 'rb').read(); name = os.path.basename(f).encode()
        assert len(name) <= 24
        align(); struct.pack_into('<II24s', pack, base + i * 32, len(pack), len(data), name); pack += data
    consts += [('P_FACES', base), ('P_FACES_N', len(faces))]
    pics = icons3d(); at = {}
    for key, im in sorted(pics.items()):
        align(); at[key] = len(pack); pack += premul(im)
    align(); base = len(pack)
    for k in range(len(I3D_SIZES)):
        for g in range(I3D_GLYPHS):
            pack += struct.pack('<I', at.get((k, g), 0))
    consts += [('I3D_TAB', base), ('I3D_GLYPHS', I3D_GLYPHS)]
    apics = icons3d_anim(); aat = {}
    for key, im in sorted(apics.items()):
        align(); aat[key] = len(pack); pack += premul(im)
    align(); base = len(pack)
    for z in range(len(I3D_ASIZES)):
        for g in range(I3D_GLYPHS):
            for k in range(I3D_AFRAMES):
                pack += struct.pack('<I', aat.get((z, g, k), 0))
    consts += [('I3D_ATAB', base), ('I3D_AFRAMES', I3D_AFRAMES)]
    snd = open(os.path.join(ROOT, 'assets/audio/neos-sounds.bin'), 'rb').read()                     # the glass music and the small sounds (tools/mkmusic.py)
    align(); base = len(pack); pack += snd
    snd_n = struct.unpack_from('<I', snd, 8)[0]
    snd_at = struct.unpack_from('<4I', snd, 384 + 16 * (snd_n - 1))
    snd_pcm = (snd_at[3] + snd_at[1] * snd_at[2]) * 2
    consts += [('A_SND', base), ('SND_N', snd_n), ('SND_BYTES', len(snd))]
    sw = sweep_path(lpx, lpy)
    align(); base = len(pack)
    for x, y in sw:
        pack += struct.pack('<hh', int(round(x * 4)), int(round(y * 4)))
    consts += [('P_SWEEP', base), ('P_SWEEP_N', len(sw))]
    # the words Start searches by meaning with, and those an action is made of (shell/smart.p)
    align()
    import gensmart
    base = len(pack); sb = gensmart.blob(); pack += sb
    consts += [('P_SMART', base), ('P_SMART_N', len(sb))] + gensmart.consts()
    # the letters' numbers, and the emoji (tools/mkemoji.py): the numbers in order with each one's place on the keyboard (8 bytes), then in
    # the order of the keyboard the pictures in both sizes, where its words are, and the words; then how many each group has
    align(); base = len(pack); pack += struct.pack('<%dI' % len(LETTERS), *LETTERS); consts += [('A_LET', base), ('LET_N', len(LETTERS)), ('GLYPH_N', GLYPHS)]
    import mkemoji
    emo = mkemoji.read(); align(); consts += [('A_EMO', len(pack)), ('EMO_N', len(emo))]
    for u, i in sorted((e[0], i) for i, e in enumerate(emo)): pack += struct.pack('<2I', u, i)
    for k, z in enumerate(mkemoji.SIZES):
        align(); consts.append(('A_EMO%d' % z, len(pack)))
        for e in emo: pack += e[3][k]
    # the keyboard also has the letters and signs that most keyboards lack, behind the emoji, as a group of their own
    signs = [(ord(c), None, sign_words(c)) for c in '£€$¥¢ƒ©®™°§¶†‡•…–—‘’“”„‚«»‹›¡¿¹²³¼½¾±×÷−≈≠≤≥∞√‰µªº№←↑→↓↔']
    signs += [(u, None, sign_words(chr(u))) for u in sorted((u for u in list(range(0xc0, 0x17f)) + [0x218, 0x219, 0x21a, 0x21b, 0x1e9e] if u not in (0xd7, 0xf7, 0x149)),
        key=lambda u: (plain(chr(u)).lower(), unicodedata.normalize('NFKD', chr(u))[1:], chr(u).isupper(), u))]
    keys = emo + signs; consts.append(('KEY_N', len(keys)))
    align(); consts.append(('A_EMOW', len(pack))); at = len(pack) + 8 * len(keys)
    for e in keys: pack += struct.pack('<2I', at, e[0]); at += len(e[2]) + 1
    for e in keys: pack += e[2].encode() + b'\n'
    align(); consts += [('A_EMOG', len(pack)), ('KEY_GROUPS', len(mkemoji.GROUPS) + 1)]
    pack += struct.pack('<%dI' % (len(mkemoji.GROUPS) + 1), *[sum(e[1] == g for e in emo) for g in range(len(mkemoji.GROUPS))], len(signs))
    # for the graphics inside AMD's processors: commands and shaders made ahead of time, and AMD's firmware (gpu/amd/pack.py)
    import importlib.util
    spec = importlib.util.spec_from_file_location('amdpack', os.path.join(ROOT, 'gpu/amd/pack.py')); amd = importlib.util.module_from_spec(spec); spec.loader.exec_module(amd)
    align(); blob, names = amd.pack(); consts += [('P_AMD', len(pack))] + names; pack += blob
    while len(pack) % 512: pack.append(0)
    struct.pack_into('<QQ', pack, 8, len(pack), len(FONTS))
    open(out_bin, 'wb').write(pack)
    pak, more = squeeze(pack)
    more = (more + 2047) // 1024 * 1024
    assert len(pak) <= (32256 - 16) * 512, 'the packed assets are %d bytes: they have room up to sector 32256 of the drive (tools/mkdisk.py)' % len(pak)
    open(os.path.splitext(out_bin)[0] + '.pak', 'wb').write(pak)
    hsh = hashlib.sha256(pack).digest()
    lines = ['; generated by tools/mkassets.py: where everything is in the asset pack, and the pack\'s SHA-256']
    lines += ['const %s %d' % (k, v) for k, v in consts]
    lines.append('const ASSET_BYTES %d' % len(pack))
    lines.append('const ASSET_SECTORS %d' % (len(pak) // 512))              # as packed on the drive
    lines.append('const ASSET_ROOM %d' % (len(pack) + more))
    # behind the pack, memory that is in no file: four sheets of half a megabyte for the letters that programs draw themselves (apps/sheet.p)
    lines.append('const ASSET_SHEETS %d' % (4 << 19))
    # and behind those, room for EMO_SLOTS emoji as they are drawn (emo_pic in boot/gfx.p)
    lines += ['const A_EMOC %d' % (len(pack) + more + (4 << 19)), 'const EMO_SLOTS 512']
    lines.append('static ASSETS %d' % (len(pack) + more + (4 << 19) + 512 * 28 * 28 * 4))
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
    print('asset pack %d bytes (%d on the drive), sha256 %s' % (len(pack), len(pak), hsh.hex()))

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
