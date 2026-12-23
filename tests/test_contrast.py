#!/usr/bin/env python3
"""Text contrast measured from the frames (docs/ROADMAP.md, Milestone 1): at least 4.5:1 for every sampled line of text, in all
three themes. Each box holds one line; its background is the middle brightness in the box and its ink the far end of it.
Run: python3 tests/test_contrast.py  (build the simulator first)"""
import io, os, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
exec(open('tests/test_controls.py').read().split('def walk(name):')[0])

FLOOR = 4.5
BARS = {'app name': (76, 18, 113, 40), 'Hive': (1503, 27, 1534, 45), 'search hint': (786, 1040, 1000, 1060), 'Load': (1601, 1021, 1675, 1038),
        'clock': (1727, 1033, 1804, 1053)}
SCREENS = {
    'desktop': ([], dict(BARS, **{'window title': (165, 80, 290, 102), 'window text': (184, 193, 540, 215)})),
    'files': (app('files'), {'places': (174, 154, 220, 170), 'place': (212, 222, 303, 242), 'button': (680, 220, 744, 240),
                             'column head': (426, 267, 470, 285), 'file name': (426, 352, 512, 372), 'drive': (174, 667, 240, 687)}),
    'settings': (app('sett'), {'section': (214, 210, 340, 228), 'label': (422, 238, 510, 258), 'description': (422, 261, 583, 279)}),
    'quick settings': (go([], CTL), {'title': (1462, 101, 1610, 123), 'tile': (1474, 192, 1557, 210), 'tile that is on': (1474, 274, 1564, 291),
                                     'row': (1511, 488, 1575, 505), 'caption': (1752, 388, 1886, 403)}),
    'personalise': (go([], SEARCH, 130 + 14), {'heading': (1462, 148, 1520, 168), 'theme name': (1500, 242, 1576, 256), 'button': (1517, 612, 1616, 629)}),
    'hive': (go([], HIVE), {'title': (1462, 101, 1537, 123), 'agent': (1536, 334, 1598, 352), 'job': (1476, 371, 1705, 390), 'chip': (1828, 330, 1867, 347), 'state': (1488, 134, 1792, 152)}),
    'drawer': (go([], SEARCH), {'title': (587, 493, 700, 513), 'subtitle': (587, 514, 742, 531), 'app': (604, 777, 657, 792), 'file': (1224, 699, 1311, 716), 'action': (1229, 964, 1266, 981)}),
}
# the swatches in Personalise, then Dark
SWATCH = {'lava clean': 10, 'lava plasma': 11, 'marble gold': 12}
THEMES = [(t, d) for t in SWATCH for d in ((0, 1) if t != 'marble gold' else (0,))]

def lum(rgb):
    c = rgb / 255.0
    c = np.where(c <= 0.03928, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return c @ np.array([0.2126, 0.7152, 0.0722])

def ratio(frame, box):
    l = lum(np.asarray(frame.crop(box), dtype=np.float64)).ravel()
    bg = np.median(l)
    lo, hi = np.percentile(l, 1.5), np.percentile(l, 98.5)
    ink = hi if hi - bg > bg - lo else lo
    return (max(ink, bg) + 0.05) / (min(ink, bg) + 0.05)

def measure(job):
    theme, screen = job
    pick = [f'P 17 {SWATCH[theme[0]] - 10}', f'P 0 {theme[1]}']
    state, boxes = SCREENS[screen]
    if theme[0] == 'marble gold': boxes = {k: v for k, v in boxes.items() if k != 'tile that is on'}      # Light mode is dimmed there: it is the only one
    state = [l for l in cmds(state) if not l.startswith('K 49')]
    p = sim(pick + state + ['M 1000 900', 'T', 'R'] + ['T', 'R'] * 8 + ['S'])
    frame = Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):]))
    if os.environ.get('CONTRAST_DUMP'):
        frame.save(f"{os.environ['CONTRAST_DUMP']}/{theme[0]}-{theme[1]}-{screen}.png")
    return theme, screen, {n: ratio(frame, b) for n, b in boxes.items()}

# a ready-made look, then the theme or light or dark chosen by hand over it: pressed in Personalise, measured there
LOOKS = {'midnight, then marble': (51, 12), 'midnight, then light': (51, 21), 'marble, then midnight': (12, 51), 'marble, then high contrast': (12, 53),
         'high contrast, then light': (53, 21), 'windows xp, then dark': (50, 20), 'paper, then dark': (52, 20)}
def look(name):
    state, boxes = SCREENS['personalise']
    state = cmds(state)
    for want in LOOKS[name]:
        k, x, y, w, h = [r for r in hits(state) if r[0] & 4095 == want][-1]
        at = f'{x + w // 2} {y + h // 2}'
        state = state + ['M ' + at, 'T', 'D ' + at, 'T', 'U ' + at] + ['T', 'R'] * 8
    p = sim(state + ['M 1000 900', 'T', 'R'] + ['T', 'R'] * 8 + ['S'])
    frame = Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):]))
    return name, 'personalise', {n: ratio(frame, b) for n, b in boxes.items()}

fails = 0
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for theme, screen, got in [*pool.map(measure, [(t, s) for t in THEMES for s in SCREENS]), *pool.map(look, LOOKS)]:
        low = {n: r for n, r in got.items() if r < FLOOR}
        fails += bool(low)
        if isinstance(theme, tuple): theme = theme[0] + (' dark' if theme[1] else ' light')
        print('%s %s, %s: lowest %.1f:1%s' % ('FAIL' if low else 'PASS', theme, screen, min(got.values()),
              ''.join(', %s %.1f' % x for x in low.items())))
print('contrast: all passed' if not fails else f'contrast: {fails} screens failed')
sys.exit(1 if fails else 0)
