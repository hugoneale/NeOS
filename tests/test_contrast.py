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
BARS = {'app name': (76, 18, 113, 40), 'Hive': (1274, 20, 1332, 40), 'search hint': (786, 1040, 1000, 1060), 'Load': (1588, 1030, 1620, 1044),
        'clock': (1741, 1040, 1808, 1060)}
SCREENS = {
    'desktop': ([], dict(BARS, **{'window title': (165, 80, 290, 102), 'window text': (184, 193, 540, 215)})),
    'files': (app('files'), {'places': (174, 154, 220, 170), 'place': (212, 222, 303, 242), 'button': (665, 212, 735, 232),
                             'column head': (410, 258, 452, 275), 'file name': (410, 330, 500, 350), 'drive': (174, 674, 240, 690)}),
    'settings': (app('sett'), {'section': (214, 210, 340, 228), 'label': (422, 238, 510, 258), 'description': (422, 261, 583, 279)}),
    'quick settings': (go([], CTL), {'title': (1488, 74, 1618, 94), 'tile': (1474, 160, 1557, 178), 'tile that is on': (1474, 242, 1564, 259),
                                     'row': (1511, 498, 1575, 515), 'caption': (1752, 398, 1886, 413)}),
    'personalise': (go([], SEARCH, 60 + 14), {'heading': (1462, 116, 1520, 136), 'theme name': (1500, 210, 1576, 224), 'button': (1517, 580, 1616, 597)}),
    'hive': (go([], HIVE), {'state': (1494, 126, 1790, 145), 'agent': (1533, 180, 1588, 198), 'job': (1533, 203, 1674, 220), 'chip': (1607, 180, 1713, 195)}),
    'drawer': (go([], SEARCH), {'title': (528, 494, 628, 514), 'subtitle': (528, 517, 671, 532), 'app': (558, 768, 611, 783), 'file': (1164, 590, 1258, 606)}),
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
    state = [l for l in state if not l.startswith('K 49')]
    p = sim(pick + state + ['M 1000 900', 'T', 'R'] + ['T', 'R'] * 8 + ['S'])
    frame = Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):]))
    if os.environ.get('CONTRAST_DUMP'):
        frame.save(f"{os.environ['CONTRAST_DUMP']}/{theme[0]}-{theme[1]}-{screen}.png")
    return theme, screen, {n: ratio(frame, b) for n, b in boxes.items()}

fails = 0
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for theme, screen, got in pool.map(measure, [(t, s) for t in THEMES for s in SCREENS]):
        low = {n: r for n, r in got.items() if r < FLOOR}
        fails += bool(low)
        theme = theme[0] + (' dark' if theme[1] else ' light')
        print('%s %s, %s: lowest %.1f:1%s' % ('FAIL' if low else 'PASS', theme, screen, min(got.values()),
              ''.join(', %s %.1f' % x for x in low.items())))
print('contrast: all passed' if not fails else f'contrast: {fails} screens failed')
sys.exit(1 if fails else 0)
