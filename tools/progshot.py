"""A picture of what a program outside the kernel draws, without a virtual machine: tests/neos_run.py runs the program, and this paints
its drawing list as the desktop would (apps/prog.p), near enough to judge a layout by: the desktop's fonts, line icons, colours and
pictures, but without its glass and with the 3D icons as flat tiles. The real thing is a screenshot from QEMU.

  p = Program('browser', w=1200, h=760); s = Shot(p, dark=True); ...; s.save('a.png')"""
import glob, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lineicons
I, O = '/usr/share/fonts/opentype/inter/Inter-%s.otf', os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/fonts/Outfit-500.ttf')
M = '/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Regular.ttf'
FONT = {1: (I % 'Regular', 16, 2), 2: (I % 'Regular', 15, 1), 3: (I % 'Medium', 20, 3), 4: (M, 15, 0), 5: (I % 'Medium', 28, 3), 6: (I % 'Medium', 16, 2), 7: (O, 78, 0),
        8: (O, 58, 0), 9: (I % 'Medium', 13, 1), 10: (M, 18, 0), 11: (I.replace('Inter-', 'InterDisplay-') % 'SemiBold', 36, 0), 12: (O, 24, 0), 13: (O, 21, 0)}
EXTRA = '•·↑↓—…▶✓○●→»×÷−←'
COL = {False: {1: 0x300F12, 2: 0x664850, 3: 0xC43D4E, 4: 0xEBD5DA, 5: 0xFFFBFB, 6: 0xC43D4E, 7: 0xD6C9CC, 8: 0xFEFCFC},
       True: {1: 0xF6EAEC, 2: 0xB9A2A8, 3: 0xC43D4E, 4: 0x4A3A40, 5: 0x2A1A21, 6: 0xFFB3B8, 7: 0x5A464E, 8: 0x2C2027}}
S_DARK = int(next(l for l in open(os.path.join(os.path.dirname(O), '../../apps/sdk.p')) if l.startswith('const S_DARK ')).split()[2])
SM = lambda v, n: v - (1 << n) if v >> (n - 1) else v

class Shot:
    def __init__(s, p, dark=False):
        s.p, s.dark, s.pix, s.n, s.fast, s.f = p, dark, {}, 0, 0, {k: ImageFont.truetype(a, b) for k, (a, b, c) in FONT.items()}
        env = p.env
        def envd():
            e = bytearray(env()); struct.pack_into('<q', e, (16 + S_DARK) * 8, int(s.dark)); return bytes(e)
        p.calls['d_lc_col'] = lambda w, d, r: w[1]
        p.env = envd; p.textw = lambda f, t: s.width(f, t.decode('latin1'))
        p.calls.update(d_pix_new=s.new, d_pix_put=s.put, d_pix_box=s.box, d_pix_free=lambda w, d, r: 1 if s.pix.pop(w[0], None) is not None else 0, d_pix_fast=s.bind, pix_rows=s.rows)
    def width(s, f, t): return int(round(s.f.get(f, s.f[1]).getlength(s.uni(t))))
    @staticmethod
    def uni(t): return ''.join(c if ord(c) < 128 else EXTRA[ord(c) - 128] if ord(c) - 128 < len(EXTRA) else ' ' for c in t)
    def new(s, w, d, r): s.n = s.n % 60 + 1; s.pix[s.n] = np.full((w[1], w[0]), 0xffffff, np.uint32); return s.n
    def put(s, w, d, r): a = s.pix[w[0]].reshape(-1); v = np.frombuffer(d, '<u4'); a[w[1] // 4:w[1] // 4 + len(v)] = v; return 1
    def box(s, w, d, r):
        v = np.frombuffer(d, '<u4').reshape(-1, w[2]); x, y = w[1] >> 16, w[1] & 65535; s.pix[w[0]][y:y + len(v), x:x + w[2]] = v; return 1
    def bind(s, w, d, r): s.fast = w[0]; return 1
    def rows(s, a, n, w, stride):
        y, k = w & 65535, w >> 16 & 65535; b = s.p.get(a, n); pw = s.pix[s.fast].shape[1]
        for i in range(k): s.pix[s.fast][y + i] = np.frombuffer(b[i * stride:i * stride + pw * 4], '<u4')
        return 1
    def rgb(s, c):
        if c & 0x1000000: c = COL[s.dark].get(c & 255, COL[s.dark][1])
        return (c >> 16 & 255, c >> 8 & 255, c & 255)
    def fill(s, x, y, w, h, r, col, a):
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, s.p.w), min(y + h, s.p.h)
        if x1 <= x0 or y1 <= y0: return
        m = Image.new('L', (w * 4, h * 4), 0) if r and w * h < 4e6 else None
        if m: ImageDraw.Draw(m).rounded_rectangle((0, 0, w * 4 - 1, h * 4 - 1), r * 4, fill=a); m = m.resize((w, h), Image.BOX); s.im.paste(col, (x, y), m)
        else: s.im.paste(col, (x0, y0, x1, y1), Image.new('L', (x1 - x0, y1 - y0), a))
    def draw(s):
        W, H = s.p.w, s.p.h; s.im = Image.new('RGB', (W, H), s.rgb(0x1000005)); d = ImageDraw.Draw(s.im)
        for k, a, x, y, w, h, c, t in s.p.draw():
            x, y = SM(x, 64) if x >> 63 else x, SM(y, 64) if y >> 63 else y
            if k == 2: s.fill(x, y, w, h, min(c >> 48 & 32767, min(w, h) // 2), s.rgb(c & 0x1ffffff), min(c >> 32 & 65535, 255))
            elif k == 4: s.fill(x, y, h, 1, 0, s.rgb(0x1000004), 255)
            elif k == 3:
                f = s.f.get(a & 255, s.f[1]); t = s.uni(t); al, mw = c >> 32 & 3, h; tw = s.width(a & 255, t)
                if al == 2: x -= tw
                elif mw and al == 1: x += max((mw - tw) // 2, 0)
                elif mw and tw > mw:
                    while t and s.width(a & 255, t + '…') > mw: t = t[:-1]
                    t += '…'
                d.text((x, y + FONT.get(a & 255, FONT[1])[2]), t, s.rgb(c & 0x1ffffff), f)
            elif k in (8, 9, 10):
                z = h; b = lineicons.ICONS.get(a & 255) or lineicons.ICONS[2]
                if k == 10: s.fill(x, y, z, z, z // 4, s.rgb(0x1000008), 255); x += z // 5; y += z // 5; z -= z // 5 * 2
                m = Image.fromarray(lineicons.mask(b, z).astype(np.uint8)); s.im.paste(s.rgb(c & 0x1ffffff if k == 8 else 0x5B9BDD), (x, y), m)
            elif k == 7:
                s.fill(x, y, w, 36, 8, s.rgb(0x1000003 if a >> 16 & 1 else 0x1000007), 255)
                if not a >> 16 & 1: s.fill(x + 1, y + 1, w - 2, 34, 7, s.rgb(0x1000008), 255)
                f = s.f[6]; d.text((x + (w - s.width(6, t)) // 2, y + 10), s.uni(t), (255, 255, 255) if a >> 16 & 1 else s.rgb(0x1000001), f)
            elif k == 26:
                v = np.frombuffer(s.p.raw(t), '<u2').astype(float); xs = np.linspace(0, len(v) - 1, w); y0 = h - 2 - np.interp(xs, np.arange(len(v)), v) * (h - 4) / 1000
                m = Image.new('L', (w, h), 0); e = ImageDraw.Draw(m)
                for i in range(w): e.line((i, int(y0[i]), i, h), fill=64)
                e.line([(i, float(y0[i])) for i in range(w)], fill=255, width=2); s.im.paste(s.rgb(c & 0x1ffffff), (x, y), m)
            elif k == 28 and a & 255 in s.pix:
                q = s.pix[a & 255]; z = (a >> 8) & 0x3ff; z = z or 100; sx, sy = c >> 32 if c >> 32 < 65536 else 0, c & 0xffffffff
                xs = np.clip(sx + np.arange(w) * 100 // z, 0, q.shape[1] - 1); ys = np.clip(sy + np.arange(h) * 100 // z, 0, q.shape[0] - 1)
                v = q[np.ix_(ys.astype(int), xs.astype(int))]; s.im.paste(Image.fromarray(np.dstack([v >> 16 & 255, v >> 8 & 255, v & 255]).astype(np.uint8)), (x, y))
        return s.im
    def save(s, f): s.draw().save(f); return f
