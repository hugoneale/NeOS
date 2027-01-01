#!/usr/bin/env python3
"""The typeface engine of the office apps (type/tt.p) against a second opinion: every letter of the document typefaces and of Outfit, at
several sizes, must be as wide as the file says and must cover nearly the same pixels as a 16 times finer fill of the outline that
fontTools reads. Made-up bold and italic are checked for sense: bold is
darker and wider, italic leans to the right. Files that are not typefaces must be refused, not crash it.
  python3 tests/test_type.py [--show]"""
import glob, os, struct, subprocess, sys
import numpy as np
from PIL import ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
subprocess.run(['tools/build_typehost.sh'], check=True, stdout=subprocess.DEVNULL)
fails = 0
def check(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else ': ' + why))
    if not ok: fails += 1

def run(data, size, style=0, first=33, last=255):
    """{byte: (advance in 64ths, left, top, picture as array or None)}, or the exit code"""
    p = subprocess.run(['build/type-host'], input=struct.pack('<4I', size, style, first, last) + data, capture_output=True)
    if p.returncode != 0: return p.returncode
    out, o, r = p.stdout, 0, {}
    for c in range(first, last + 1):
        w, h, bx, by, adv = struct.unpack_from('<HHhhI', out, o); o += 12
        pic = None
        if w:
            pic = np.frombuffer(out, np.uint8, w * h, o).reshape(h, w).astype(int); o += w * h
        r[c] = (adv, bx, by, pic)
    return r

_fonts = {}
def reference(path, size, c, S=16):
    """the same letter from the outline as fontTools reads it, filled 16 times finer and averaged: (advance in pixels, picture on a
    480 x 480 canvas with the pen at (40, 240)), without the adjusting to whole pixels that FreeType does for small sizes"""
    from fontTools.ttLib import TTFont
    from fontTools.pens.recordingPen import DecomposingRecordingPen
    from PIL import Image, ImageDraw
    if path not in _fonts:
        f = TTFont(path); _fonts[path] = (f, f.getGlyphSet(), f.getBestCmap(), f['head'].unitsPerEm)
    f, gs, cmap, upem = _fonts[path]
    ch = bytes([c]).decode('cp1252', 'replace')
    if ch == '\ufffd': return None
    name = cmap.get(ord(ch), '.notdef')
    pen = DecomposingRecordingPen(gs); gs[name].draw(pen)
    k = size / upem
    conts, cur = [], []
    def quad(p0, p1, p2):
        return [((1 - t) ** 2 * p0[0] + 2 * t * (1 - t) * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * t * (1 - t) * p1[1] + t * t * p2[1]) for t in [i / 24 for i in range(1, 25)]]
    for op, args in pen.value:
        if op == 'moveTo': cur = [args[0]]
        elif op == 'lineTo': cur.append(args[0])
        elif op == 'qCurveTo':
            pts = list(args)
            if pts[-1] is None:      # no point on the curve: start between the last and the first
                pts = pts[:-1]; start = ((pts[-1][0] + pts[0][0]) / 2, (pts[-1][1] + pts[0][1]) / 2); cur = [start]; pts.append(start)
            for i in range(len(pts) - 1):
                end = pts[i + 1] if i == len(pts) - 2 else ((pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2)
                cur += quad(cur[-1], pts[i], end)
        elif op in ('closePath', 'endPath'):
            if len(cur) > 2: conts.append(cur)
            cur = []
    A = np.zeros((480, 480))
    if not conts: return gs[name].width * k, A
    xs = [40 + x * k for ct in conts for x, y in ct]; ys = [240 - y * k for ct in conts for x, y in ct]
    bx, by = int(min(xs)) - 1, int(min(ys)) - 1
    bw, bh = int(max(xs)) - bx + 3, int(max(ys)) - by + 3
    tot = np.zeros((bh * S, bw * S), int)
    for ct in conts:
        area = sum(ct[i][0] * ct[(i + 1) % len(ct)][1] - ct[(i + 1) % len(ct)][0] * ct[i][1] for i in range(len(ct)))
        im = Image.new('1', (bw * S, bh * S)); ImageDraw.Draw(im).polygon([((40 + x * k - bx) * S - 0.5, (240 - y * k - by) * S - 0.5) for x, y in ct], fill=1)
        tot += np.array(im, dtype=int) * (1 if area > 0 else -1)
    A[by:by + bh, bx:bx + bw] = (tot != 0).reshape(bh, S, bw, S).mean(axis=(1, 3)) * 255
    return gs[name].width * k, A

faces = sorted(glob.glob('assets/fonts/doc/*.ttf')) + ['assets/fonts/Outfit-400.ttf', 'assets/fonts/Outfit-600.ttf']
worst, worstat, n, badadv, alld = 0, '', 0, 0, []
for path in faces:
    data = open(path, 'rb').read()
    for size in (11, 16, 30, 96):
        got = run(data, size)
        if isinstance(got, int):
            check('%s opens' % path, False, 'exit code %d' % got); break
        for c, (adv, bx, by, pic) in got.items():
            ref = reference(path, size, c)
            if ref is None: continue
            ln, A = ref
            if abs(adv / 64 - ln) > 0.52: badadv += 1
            if pic is None:
                if A.sum() > 255 * 2: worst, worstat = 999, '%s %d %d is empty' % (path, size, c)
                continue
            if c == 173: badadv += 0
            B = np.zeros((480, 480))
            x1, y1 = 40 + bx, 240 - by
            B[y1:y1 + pic.shape[0], x1:x1 + pic.shape[1]] = pic
            d = abs(A - B).sum() / max(A.sum(), 255 * 4)
            n += 1; alld.append(d)
            if d > worst: worst, worstat = d, '%s size %d byte %d' % (os.path.basename(path), size, c)
# the reference fills every pixel its outline touches, so it is a sixteenth of a pixel fatter all round: small letters differ most
check('%d letters of %d faces cover the pixels a finer fill of the same outlines covers (half of them within %.1f %% of their ink, the worst within %.1f %%: %s)' % (n, len(faces), np.median(alld) * 100, worst * 100, worstat), n > 10000 and worst < 0.3 and np.median(alld) < 0.07, worstat)
check('every letter is as wide as the file says', badadv == 0, '%d differ' % badadv)

data = open('assets/fonts/doc/NeOSSans-Regular.ttf', 'rb').read()
plain, bold, ital = run(data, 32), run(data, 32, 1), run(data, 32, 2)
ink = lambda r: sum(p.sum() for _, _, _, p in r.values() if p is not None)
check('made-up bold is darker and wider', ink(bold) > ink(plain) * 1.15 and bold[72][0] > plain[72][0], '%d %d' % (ink(bold), ink(plain)))
l = ital[108]; p = plain[108]      # the letter l: its top lies further right than its foot
top = np.average(np.arange(l[3].shape[1]), weights=l[3][1] + 1e-9); foot = np.average(np.arange(l[3].shape[1]), weights=l[3][-2] + 1e-9)
check('made-up italic leans to the right', top - foot > 2 and l[0] == p[0], '%.1f %.1f' % (top, foot))

rng = np.random.default_rng(7)
bad = 0
for k in range(300):
    d = bytearray(data)
    for _ in range(1 + k % 40):
        d[rng.integers(0, len(d))] = rng.integers(0, 256)
    if k % 3 == 0: d = d[:rng.integers(12, len(d))]
    r = subprocess.run(['build/type-host'], input=struct.pack('<4I', 20, k % 4, 33, 255) + bytes(d), capture_output=True)
    if r.returncode < 0 or r.returncode > 8: bad += 1
check('300 damaged typeface files are drawn or refused, none stops the program', bad == 0, '%d stopped it' % bad)
r = subprocess.run(['build/type-host'], input=struct.pack('<4I', 20, 0, 33, 40) + open('/usr/share/fonts/opentype/inter/Inter-Regular.otf', 'rb').read() if os.path.exists('/usr/share/fonts/opentype/inter/Inter-Regular.otf') else b'OTTO' + bytes(200), capture_output=True)
check('a typeface with PostScript outlines is refused', r.returncode == 4, 'exit code %d' % r.returncode)
print('type: all passed' if not fails else 'type: %d FAILED' % fails)
sys.exit(1 if fails else 0)
