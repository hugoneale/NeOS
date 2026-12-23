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
BARS = {'app name': (60, 16, 195, 42), 'menu': (219, 18, 245, 38), 'Hive': (1501, 18, 1540, 40), 'agent state': (1551, 20, 1594, 38),
        'search hint': (660, 1040, 900, 1062), 'Load': (1678, 1034, 1714, 1050), 'clock': (1832, 1042, 1900, 1062)}
SCREENS = {
    'desktop': ([], dict(BARS, **{'window title': (165, 80, 290, 102), 'window text': (184, 193, 540, 215)})),
    'files': (app('files'), {'places': (174, 154, 220, 170), 'place': (212, 222, 303, 242), 'button': (936, 212, 992, 232),
                             'column head': (410, 258, 452, 275), 'file name': (410, 330, 500, 350), 'drive': (174, 674, 240, 690)}),
    'settings': (app('sett'), {'section': (214, 210, 340, 228), 'label': (422, 238, 510, 258), 'description': (422, 261, 583, 279)}),
    'controls': (then([], 1591, 1049), {'heading': (1474, 520, 1694, 548), 'tile': (1480, 598, 1554, 614), 'theme name': (1500, 908, 1576, 924),
                                        'footer button': (1606, 976, 1660, 993)}),
}
# the theme swatches in System controls, then the Light mode tile
THEMES = {'lava plasma': None, 'lava clean': 1537, 'marble gold': 1833, 'lava plasma, light mode': 'light'}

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
    pick = []
    if THEMES[theme] == 'light':
        pick = then(then([], 1591, 1049), 1537, 660) + then([], 1591, 1049)
    elif THEMES[theme]:
        pick = then(then([], 1591, 1049), THEMES[theme], 870) + ['T', 'R'] * 14 + then([], 1591, 1049)
    state, boxes = SCREENS[screen]
    state = [l for l in state if not l.startswith('K 49')]
    p = sim(pick + state + ['M 1000 900', 'T', 'R'] + ['T', 'R'] * 8 + ['S'])
    frame = Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):]))
    if os.environ.get('CONTRAST_DUMP'):
        frame.save(f"{os.environ['CONTRAST_DUMP']}/{theme}-{screen}.png")
    return theme, screen, {n: ratio(frame, b) for n, b in boxes.items()}

fails = 0
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for theme, screen, got in pool.map(measure, [(t, s) for t in THEMES for s in SCREENS]):
        low = {n: r for n, r in got.items() if r < FLOOR}
        fails += bool(low)
        print('%s %s, %s: lowest %.1f:1%s' % ('FAIL' if low else 'PASS', theme, screen, min(got.values()),
              ''.join(', %s %.1f' % x for x in low.items())))
print('contrast: all passed' if not fails else f'contrast: {fails} screens failed')
sys.exit(1 if fails else 0)
