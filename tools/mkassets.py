#!/usr/bin/env python3
"""Builds the NeoBoot asset pack (fonts, marks, glass render, morph path) and the P-Type constants that locate
every asset in it. The pack sits on the drive's plain boot area; NeoBoot checks its SHA-256 against the value compiled
in here before using a byte of it, so a tampered pack is refused (the 'signed subset of tokens' of the design doc).
  tools/mkassets.py build/assets.bin build/assets_gen.p"""
import hashlib, io, math, re, struct, sys, os
import numpy as np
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
# Inter is the interface (docs/DESIGN.md, section 5); Outfit stays in the wordmark, the sign-in clock and the start-up
FONTS = [  # name, file, px
    ('F_BODY', INTER % 'Regular', 16), ('F_SMALL', INTER % 'Regular', 15), ('F_ROWT', INTER % 'Medium', 20),
    ('F_TITLE', OUTFIT % '500', 78), ('F_SUB', OUTFIT % '500', 24), ('F_SUB2', OUTFIT % '400', 21),
    ('F_MONO', MONO % 'Regular', 15), ('F_MONO2', MONO % 'Regular', 18), ('F_H2', INTER % 'Medium', 28),
    ('F_BTN', INTER % 'Medium', 16), ('F_CLOCK', OUTFIT % '300', 150), ('F_CLOCKX', OUTFIT % '300', 250), ('F_WORD', OUTFIT % '500', 58), ('F_TINY', INTER % 'Medium', 13),
    ('F_H1', '/usr/share/fonts/opentype/inter/InterDisplay-SemiBold.otf', 36),
]
# px added above the baseline, so Inter's letters sit in the middle of the lines the screens were laid out for
DROP = {'F_BODY': 2, 'F_SMALL': 1, 'F_ROWT': 3, 'F_H2': 3, 'F_BTN': 2, 'F_TINY': 1}
BG = (253, 246, 246)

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
        recs.append((len(bmps), w, h, ox, oy - g.getmetrics()[0], adv))   # oy - asc: top of bitmap relative to the baseline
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

def glass_mark(w):
    """the glass logo of the menu bar: a clear tube tied into an infinity loop, red lava where it crosses itself"""
    k = 16; W = w * k; h = round(w * .66); H = h * k
    im = Image.new('RGBA', (W, H)); r = W * .098
    def at(t):
        x = math.cos(t); y = math.sin(2 * t) * .5
        return W / 2 + x * (W / 2 - r * 1.08), H / 2 + y * (H - r * 2.2) * (1 + .06 * math.cos(t))
    def tube(ts, size, colour, dx=0, dy=0):
        layer = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(layer)
        for t in ts:
            x, y = at(t); q = size * r
            d.ellipse((x + dx * r - q, y + dy * r - q, x + dx * r + q, y + dy * r + q), fill=colour)
        return layer
    # the whole loop first, then the strand that lies on top once more where they cross
    top = math.pi / 2
    for ts, rim, mid in ((np.linspace(0, 2 * math.pi, 1400), np.linspace(0, 2 * math.pi, 1400), 3 * top), (np.linspace(top - 1, top + 1, 500), np.linspace(top - .8, top + .8, 400), top)):
        if mid == top:                                                             # a dark breath around it keeps the two apart
            cut = np.asarray(tube(np.linspace(top - .42, top + .42, 200), 1.14, (0, 0, 0, 255)))[..., 3]
            im.putalpha(Image.fromarray(np.uint8(np.asarray(im)[..., 3] * (1 - cut / 255.))))
        im = Image.alpha_composite(im, tube(rim, 1., (255, 244, 244, 255)))         # the rim catches the light
        im = Image.alpha_composite(im, tube(ts, .74, (158, 130, 138, 255)))         # the clear body
        im = Image.alpha_composite(im, tube(ts, .38, (214, 196, 201, 255), -.14, -.2))
        im = Image.alpha_composite(im, tube([t for t in ts if abs(t - mid) < .46], .56, (186, 22, 30, 255), .02, .04))
        im = Image.alpha_composite(im, tube([t for t in ts if abs(t - mid) < .36], .14, (240, 104, 90, 255), -.18, -.18))
    a = np.asarray(im).astype(float); al = a[..., 3]
    ch = [np.asarray(Image.fromarray(np.uint8(a[..., c] * al / 255)).resize((w, h), Image.LANCZOS)).astype(float) for c in range(3)]
    m = np.asarray(Image.fromarray(np.uint8(al)).resize((w, h), Image.LANCZOS)).astype(float)
    return Image.fromarray(np.uint8(np.dstack([np.clip(c * 255 / np.maximum(m, 1), 0, 255) for c in ch] + [m])), 'RGBA')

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

def squeeze(pack):
    """the pack as the drive holds it: runs of one repeated 32-bit word taken together. u32 times, u32 word, u32 plain words that follow, the words ...
    A run is at least four words, so unpacking in place (packed data at the end of the buffer) never overtakes what is still to be read"""
    w = np.frombuffer(bytes(pack), '<u4')
    edge = np.flatnonzero(np.diff(w)) + 1
    a = np.r_[0, edge]; n = np.diff(np.r_[a, len(w)])
    keep = n >= 4; a, n = a[keep], n[keep]
    out = []; at = 0
    if not len(a) or a[0] != 0: out.append(struct.pack('<3I', 0, 0, a[0] if len(a) else len(w))); out.append(w[:a[0] if len(a) else len(w)].tobytes())
    for i in range(len(a)):
        e = a[i] + n[i]; nxt = a[i + 1] if i + 1 < len(a) else len(w)
        out.append(struct.pack('<3I', n[i], w[a[i]], nxt - e)); out.append(w[e:nxt].tobytes())
    out = b''.join(out)
    return out + bytes(-len(out) % 512)

def main(out_bin, out_p):
    pack = bytearray(b'NEOSAST1' + bytes(56))
    consts = []
    def align():
        while len(pack) % 16: pack.append(0)
    for name, path, px in FONTS:
        recs, bmps, asc, desc = font_blob(path, px)
        asc += DROP.get(name, 0)
        align(); base = len(pack)
        tbl = b''.join(struct.pack('<IHHhhHH', base + 144 * 16 + o, w, h, bx, by, adv, 0) for (o, w, h, bx, by, adv) in recs)
        pack += tbl + bmps
        consts += [(name, base), (name + '_ASC', asc), (name + '_LH', asc + desc)]
    images = [('I_MARK40', flat_mark(40)), ('I_MARK30', flat_mark(30)), ('I_MARK86', flat_mark(86)),
              ('I_MARK104', flat_mark(104)), ('I_MARKW40', flat_mark(40, '#FFFFFF')),
              ('I_MARKW22', flat_mark(22, '#FFFFFF')), ('I_MARK22', flat_mark(22)), ('I_GMARK', glass_mark(46))]
    shell, liq, flat, uflow, lpx, lpy = lava_layers()
    images += [('I_LSHELL', shell), ('I_LLIQ', liq), ('I_LFLAT', flat),
               ('I_WM', lockup_text('NeOS', '500', 118, -2)), ('I_OPS', lockup_text('OPERATING SYSTEM', '400', 25, 9))]
    import cursors                                       # the mouse pointers, one under the other
    images.append(('I_CUR', cursors.strip()))
    # agent characters (tools/mkagentframes.js): strips of AG_FRAMES square frames, frame f starts f*AG_SIZE rows down
    for i, key in enumerate(['quack', 'gremlin', 'wrench', 'herald', 'kestrel']):
        for m, mood in enumerate(['sleep', 'idle', 'working']):
            strip = Image.open(os.path.join(ROOT, 'assets/src/agents/%s-%s.png' % (key, mood))).convert('RGBA')
            images.append(('I_AG%d' % (i * 3 + m), strip))
    for name, img in images:
        align(); base = len(pack); pack += premul(img)
        consts += [(name, base), (name + '_W', img.width), (name + '_H', img.height)]
    consts += [('AG_SIZE', 48), ('AG_FRAMES', 4), ('AG_STEP', consts[[k for k, _ in consts].index('I_AG1')][1] - consts[[k for k, _ in consts].index('I_AG0')][1])]
    align(); base = len(pack); pack += uflow.astype('<u2').tobytes()
    consts += [('U_FLOW', base), ('L_W', shell.width), ('L_H', shell.height), ('L_X', L_X), ('L_Y', L_Y),
               ('L_PX', lpx), ('L_PY', lpy)]
    align(); base = len(pack); pack += open(os.path.join(ROOT, 'assets/knot.bin'), 'rb').read()      # the glass of the lava background (tools/bake_knot.py)
    consts += [('A_KNOT', base)]
    sw = sweep_path(lpx, lpy)
    align(); base = len(pack)
    for x, y in sw:
        pack += struct.pack('<hh', int(round(x * 4)), int(round(y * 4)))
    consts += [('P_SWEEP', base), ('P_SWEEP_N', len(sw))]
    while len(pack) % 512: pack.append(0)
    struct.pack_into('<QQ', pack, 8, len(pack), len(FONTS))
    open(out_bin, 'wb').write(pack)
    pak = squeeze(pack)
    open(os.path.splitext(out_bin)[0] + '.pak', 'wb').write(pak)
    hsh = hashlib.sha256(pack).digest()
    lines = ['; generated by tools/mkassets.py: where everything is in the asset pack, and the pack\'s SHA-256']
    lines += ['const %s %d' % (k, v) for k, v in consts]
    lines.append('const ASSET_BYTES %d' % len(pack))
    lines.append('const ASSET_SECTORS %d' % (len(pak) // 512))              # as packed on the drive
    lines.append('const ASSET_ROOM %d' % (len(pack) + 1024))
    lines.append('static ASSETS %d' % (len(pack) + 1024))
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
