"""The mouse pointers, drawn here from shapes (our own artwork): black with a white edge and a soft shadow, so they stand out on light
and on dark. Used by tools/mkassets.py; run alone to look at them: python3 tools/cursors.py out.png
Every picture is SIZE square. HOT is the point in it that points."""
import math, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter
SIZE, S = 40, 8                                       # pixels, and how much larger it is drawn before it is made small
INK, EDGE = (18, 8, 12), (255, 255, 255)
NAMES = ['arrow', 'text', 'hand', 'ew', 'ns', 'nwse', 'nesw'] + ['wait%d' % i for i in range(8)] + ['none']
HOT = {'arrow': (9, 6), 'hand': (15, 6)}              # the others point with their middle

def mask(): return Image.new('L', (SIZE * S, SIZE * S), 0)
def up(pts): return [(x * S, y * S) for x, y in pts]
def grow(m, px): return m.filter(ImageFilter.GaussianBlur(px * S / 2)).point(lambda v: 255 if v > 12 else 0)
def capsule(d, a, b, r):
    d.line(up([a, b]), fill=255, width=int(2 * r * S))
    for x, y in (a, b): d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=255)

def finish(body, edge=1.5, ink=INK, rim=EDGE, inside=None):
    """a filled shape, its edge and its shadow, made small"""
    outer = grow(body, edge)
    shadow = Image.new('L', body.size, 0); shadow.paste(outer, (0, int(1.2 * S)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(1.5 * S)).point(lambda v: int(v * .42))
    im = Image.new('RGBA', body.size, (10, 2, 5, 0)); im.putalpha(shadow)
    for m, col in ((outer, rim), (body, ink)) + (((inside, rim),) if inside else ()):
        im = Image.composite(Image.new('RGBA', body.size, col + (255,)), im, m)
    return im.resize((SIZE, SIZE), Image.LANCZOS)

def arrow():
    m = mask(); k = 1.12; x0, y0 = HOT['arrow']
    pts = [(0, 0), (0, 17.2), (4.1, 13.5), (6.7, 19.6), (9.6, 18.4), (7.0, 12.4), (12.3, 12.0)]
    ImageDraw.Draw(m).polygon(up([(x0 + .6 + x * k, y0 + 1 + y * k) for x, y in pts]), fill=255)
    return finish(m)

def text():
    m = mask(); d = ImageDraw.Draw(m); c = 20
    d.rectangle(up([(c - .8, 12), (c + .8, 28)]), fill=255)
    for y, s in ((11, 1), (29, -1)):
        d.line(up([(c - 3.8, y), (c - 1.6, y + .5 * s), (c, y + 2 * s), (c + 1.6, y + .5 * s), (c + 3.8, y)]), fill=255, width=int(1.6 * S), joint='curve')
    return finish(m, 1.1)

def hand():
    m = mask(); d = ImageDraw.Draw(m); x, y = HOT['hand']; x += .5; y += 2.4
    capsule(d, (x, y), (x, y + 12), 1.9)                                             # the finger that points
    for i, top in enumerate((7.2, 7.8, 9.0)): capsule(d, (x + 3.9 * (i + 1), y + top), (x + 3.9 * (i + 1), y + 14), 1.9)
    capsule(d, (x - 4.2, y + 10.6), (x + .4, y + 16.4), 1.9)                         # the thumb
    d.polygon(up([(x - 1.9, y + 10), (x + 13.6, y + 10), (x + 13.6, y + 15.5), (x + 11.2, y + 21), (x + 1.8, y + 21), (x - 1.4, y + 17.5)]), fill=255)
    lines = mask(); e = ImageDraw.Draw(lines)
    for i in range(3): e.line(up([(x + 1.95 + 3.9 * i, y + 8.6), (x + 1.95 + 3.9 * i, y + 13)]), fill=255, width=int(.8 * S))
    return finish(m, 1.3, EDGE, INK, lines)

def resize(turn):
    m = mask(); d = ImageDraw.Draw(m); c = 20
    d.rectangle(up([(c - 6, c - 1.1), (c + 6, c + 1.1)]), fill=255)
    for s in (-1, 1): d.polygon(up([(c + s * 10.4, c), (c + s * 5, c - 4.6), (c + s * 5, c + 4.6)]), fill=255)
    return finish(m.rotate(turn, Image.BICUBIC), 1.4)

def wait(k):
    """a ring of eight dots; the light runs round it"""
    m = mask(); d = ImageDraw.Draw(m); c = 20
    d.ellipse([(c - 10) * S, (c - 10) * S, (c + 10) * S, (c + 10) * S], fill=255)
    im = finish(m, 1.3); d2 = ImageDraw.Draw(im := im.resize((SIZE * S, SIZE * S), Image.LANCZOS))
    for i in range(8):
        a = math.tau * i / 8 - math.pi / 2; x, y = c + 6 * math.cos(a), c + 6 * math.sin(a)
        f = 1 - ((k - i) % 8) / 8
        d2.ellipse([(x - 1.5) * S, (y - 1.5) * S, (x + 1.5) * S, (y + 1.5) * S], fill=tuple(int(p + (q - p) * f) for p, q in zip((70, 40, 48), (255, 190, 180))) + (255,))
    return im.resize((SIZE, SIZE), Image.LANCZOS)

def draw(name):
    if name == 'none': return Image.new('RGBA', (SIZE, SIZE))        # the pointer put away while the keys are used (shell/mode.p)
    if name.startswith('wait'): return wait(int(name[4:]))
    if name in ('ew', 'ns', 'nwse', 'nesw'): return resize({'ew': 0, 'ns': 90, 'nwse': -45, 'nesw': 45}[name])
    return {'arrow': arrow, 'text': text, 'hand': hand}[name]()

def strip():
    im = Image.new('RGBA', (SIZE, SIZE * len(NAMES)))
    for i, n in enumerate(NAMES): im.paste(draw(n), (0, i * SIZE))
    return im

if __name__ == '__main__':
    Z = 5; out = Image.new('RGB', (SIZE * Z * 8, SIZE * Z * 2), (250, 244, 244))
    out.paste((58, 16, 28), (0, SIZE * Z, out.width, out.height))
    for row in range(2):
        for i, n in enumerate(NAMES[:8]):
            p = draw(n).resize((SIZE * Z, SIZE * Z), Image.NEAREST); out.paste(p, (i * SIZE * Z, row * SIZE * Z), p)
    out.save(sys.argv[1])
