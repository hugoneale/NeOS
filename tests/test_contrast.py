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
BARS = {'app name': (76, 18, 113, 40), 'Hive': (1403, 23, 1438, 45), 'search hint': (731, 1031, 785, 1051), 'day': (1718, 24, 1810, 44),
        'clock': (1822, 24, 1882, 44)}
SYSTEM = 280 + 5      # the group System at the left of All apps: with every app of the image in it, All apps has more than one page
SCREENS = {
    'desktop': ([], dict(BARS, **{'window title': (685, 347, 810, 369), 'window text': (704, 460, 1060, 482)})),
    'settings': (app('sett'), {'section': (426, 450, 541, 470), 'label': (441, 494, 540, 513), 'description': (441, 626, 610, 645), 'say it': (481, 794, 750, 813), 'button': (1052, 795, 1130, 813)}),
    'settings: look': (STATES['settings 4'], {'theme name': (435, 381, 519, 400), 'label': (491, 443, 628, 460), 'description': (491, 464, 700, 482), 'end': (1160, 454, 1235, 470)}),
    'settings: waits': (STATES['settings: sound'], {'what it waits for': (460, 375, 729, 391)}),
    'files': (app('files'), {'places': (174, 154, 220, 170), 'place': (212, 222, 303, 242), 'button': (1230, 529, 1274, 549),
                             'column head': (426, 216, 470, 234), 'file name': (426, 302, 512, 322), 'kind': (1073, 407, 1120, 424), 'drive': (174, 747, 240, 767)}),
    'quick settings': (go([], CTL), {'title': (1462, 101, 1610, 123), 'card': (1525, 155, 1586, 175), 'state': (1525, 177, 1650, 193), 'value': (1846, 277, 1874, 294),
                                     'switch': (1588, 367, 1656, 383), 'computer': (1511, 416, 1610, 436), 'numbers': (1511, 438, 1750, 454), 'button': (1642, 486, 1682, 506),
                                     'messages': (1462, 562, 1560, 582), 'nothing': (1526, 634, 1610, 652), 'message': (1526, 657, 1770, 673)}),
    'personalise': (go([], SEARCH, 383, SYSTEM, 2048 + 14), {'heading': (1462, 148, 1520, 168), 'theme name': (1500, 242, 1576, 256), 'button': (1517, 612, 1616, 629)}),
    'hive': (go([], HIVE), {'title': (1462, 101, 1506, 123), 'agent': (1527, 222, 1578, 241), 'job': (1527, 244, 1673, 264), 'word': (1794, 232, 1858, 249), 'state': (1488, 134, 1792, 152), 'record': (1462, 585, 1795, 606)}),
    'hive: agent': (go([], HIVE, (2, 42)), {'name': (1571, 147, 1648, 170), 'job': (1571, 174, 1674, 192), 'may': (1493, 250, 1570, 268), 'what': (1493, 271, 1806, 290)}),
    'drawer': (go([], SEARCH), {'hint': (618, 1031, 702, 1050), 'key': (1009, 1032, 1033, 1048), 'view chosen': (548, 579, 586, 598), 'view': (616, 579, 677, 598), 'change': (1287, 579, 1382, 598),
                                'every app': (519, 1029, 561, 1051), 'on red': (552, 630, 638, 648), 'plan': (678, 686, 803, 705), 'song': (1008, 631, 1114, 649), 'song, small': (1008, 654, 1153, 671),
                                'agent': (620, 811, 683, 833), 'state': (620, 836, 668, 853), 'note': (896, 850, 986, 867), 'carry on': (532, 971, 627, 988), 'file': (679, 971, 743, 988)}),
    'search': (find('lava'), {'typed': (615, 1031, 647, 1050), 'label': (534, 913, 615, 931), 'best': (588, 946, 658, 970), 'best, folder': (588, 972, 670, 990), 'chosen': (588, 859, 652, 878), 'folder': (588, 880, 647, 896),
                              'other': (588, 777, 706, 796), 'line': (588, 796, 805, 815), 'name': (1082, 890, 1163, 912), 'kind': (1082, 917, 1126, 935), 'button': (1134, 967, 1178, 987), 'second button': (1263, 967, 1365, 987), 'key': (1010, 959, 1044, 975)}),
}
# the swatches in Personalise, then Dark
SWATCH = {'lava clean': 10, 'marble gold': 12, 'soda fluid': 13}
LIGHT_ONLY = ('marble gold',)
THEMES = [(t, d) for t in SWATCH for d in ((0,) if t in LIGHT_ONLY else (0, 1))]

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
    if theme[0] in LIGHT_ONLY: boxes = {k: v for k, v in boxes.items() if k != 'tile that is on'}      # Light mode is dimmed there: it is the only one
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

# before the desktop: every step of first-time setup, then sign-in as it opens, after a wrong password and with the tries delayed
def keys(*codes): return [c for k in codes for c in [f'K {k} 0', 'T', 'T']] + ['T', 'R'] * 12
def typed(s): return keys(*map(ord, s))
FRAME = {'title': (826, 314, 960, 352), 'what it is': (826, 366, 1000, 385), 'the step now': (552, 0, 600, 18), 'button': (1256, 744, 1328, 762), 'foot': (514, 780, 610, 794)}
def setup_boxes(step, **more):
    b = dict(FRAME, **more); b['the step now'] = (552, 375 + 50 * step, 588, 393 + 50 * step)
    if step: b['a step done'] = (552, 375, 616, 393)
    if step < 5: b['a step to come'] = (552, 625, 596, 643)
    return b
ROW = {'row': (884, 421, 980, 439), 'row text': (884, 444, 1150, 460)}
REST = {'clock': (750, 168, 1174, 362), 'date': (785, 93, 1135, 117), 'on red': (630, 653, 715, 671), 'plan': (759, 709, 885, 728), 'agents': (1050, 712, 1219, 730), 'any key': (876, 1018, 1046, 1036)}
LOGIN = {'clock': (852, 218, 1070, 318), 'date': (835, 165, 1085, 183), 'name': (887, 553, 1034, 577), 'hint': (788, 625, 910, 645)}
OPEN, WALK = [], ['T'] * 6
for step, press in enumerate([[], keys(13), typed('Neo') + keys(13), typed('secret12') + keys(13), keys(13), keys(13)]):
    WALK = WALK + press
    OPEN.append((f'setup {step + 1}', WALK, setup_boxes(step, **(ROW if step in (3,) else {}))))
del OPEN[2][2]['button']      # dimmed until something is typed
SIGN = WALK + keys(13) + ['T', 'R'] * 30
OPEN += [('sign-in', SIGN, REST), ('sign-in, open', SIGN + keys(32) + ['T', 'R'] * 12, dict(LOGIN, keys=(850, 686, 1070, 704))),
         ('sign-in, wrong password', SIGN + typed('nope') + keys(13), dict(LOGIN, warning=(830, 692, 1090, 712)))]
def opened(job):
    (name, steps, boxes), dark = job
    p = subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join([f'P 0 {dark}'] + steps + ['M 1800 500', 'T', 'R', 'S']) + '\n').encode(), capture_output=True)
    frame = Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):]))
    if os.environ.get('CONTRAST_DUMP'): frame.save(f"{os.environ['CONTRAST_DUMP']}/{name}-{dark}.png")
    return ('before the desktop', dark), name, {n: ratio(frame, b) for n, b in boxes.items()}

# the installer and NeBoot, from their own program (tools/build-instsim.sh)
DISK = ['D 0 2 1000215216', 'D 1 1 65536']
INST = [('welcome', [], 'S 0 0 0 0 0 2', {}), ('disks', ['L 1 0 1'], 'S 1 0 0 0 0 2', {'row': (886, 418, 930, 436), 'row text': (886, 439, 1060, 455)}),
        ('erase', ['L 5 0 ERASE'], 'S 2 0 0 0 1 2', {'label': (826, 500, 1060, 518)}), ('password', ['L 8 1 xxxxxxxx'], 'S 3 0 0 0 1 2', {'warning': (874, 504, 1300, 522)}),
        ('protection', ['L 0 0 '], 'S 5 0 0 0 1 2', ROW), ('work', [], 'S 7 5 0 377 1 2', {'button': (826, 410, 860, 427), 'done': (862, 475, 1000, 493), 'to come': (862, 655, 1040, 673)}), ('installed', [], 'S 8 0 0 0 1 2', {})]
STEP_OF = {'welcome': 0, 'disks': 1, 'erase': 2, 'password': 3, 'protection': 4, 'work': 5, 'installed': None}
BOOT = [('drive password', 'B 0 8', {'title': (750, 400, 1170, 440), 'what it is': (744, 456, 1176, 476), 'foot': (700, 746, 1220, 764), 'bar': (36, 22, 200, 40), 'keys': (776, 1022, 1144, 1040)}),
        ('wrong drive password', 'B 0 21', {'warning': (850, 584, 1070, 602)}),
        ('boot menu', 'B 4 0', {'chosen': (650, 420, 700, 440), 'chosen text': (650, 456, 900, 472), 'another': (650, 526, 780, 546), 'another text': (650, 562, 900, 578), 'keys': (756, 1020, 1160, 1040), 'tag line': (742, 304, 1180, 324)}),
        ('restarting', 'B 8 0', {'title': (860, 508, 1060, 546), 'what it is': (912, 568, 1008, 586)})]
def installer():
    script, jobs = list(DISK), []
    for name, before, draw, more in INST:
        script += before + [draw]; at = STEP_OF[name]
        b = setup_boxes(at or 0, **more)
        if at is None: del b['the step now']
        if name in ('work', 'installed'): b.pop('a step to come', None)
        jobs.append(('installer', name, b))
    for name, draw, boxes in BOOT: script.append(draw); jobs.append(('start-up', name, boxes))
    out = subprocess.run(['build/inst-sim'], input=ASSETS + ('\n'.join(script) + '\n').encode(), capture_output=True).stdout
    size = 17 + 1920 * 1080 * 3
    for i, (what, name, boxes) in enumerate(jobs):
        frame = Image.open(io.BytesIO(out[i * size:(i + 1) * size]))
        if os.environ.get('CONTRAST_DUMP'): frame.save(f"{os.environ['CONTRAST_DUMP']}/{what}-{name}.png")
        yield what, name, {n: ratio(frame, b) for n, b in boxes.items()}

subprocess.run(['tools/build-instsim.sh'], check=True, stdout=subprocess.DEVNULL)
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for theme, screen, got in [*pool.map(measure, [(t, s) for t in THEMES for s in SCREENS]), *pool.map(look, LOOKS), *pool.map(opened, [(o, d) for o in OPEN for d in (0, 1)]), *installer()]:
        low = {n: r for n, r in got.items() if r < FLOOR}
        fails += bool(low)
        if isinstance(theme, tuple): theme = theme[0] + (' dark' if theme[1] else ' light')
        print('%s %s, %s: lowest %.1f:1%s' % ('FAIL' if low else 'PASS', theme, screen, min(got.values()),
              ''.join(', %s %.1f' % x for x in low.items())))
# what is not writing but has to be seen: 3:1 (docs/DESIGN.md, section 12). The marks of the open apps in the dock and the line
# icons of the places in Files, in every theme and in Soda Fluid's dark mode too; a closed app has no mark
PARTS = {'mark of an open app': (974, 1059, 996, 1068), 'mark of the app in front': (1078, 1059, 1108, 1068),
         'home': (176, 190, 202, 213), 'documents': (176, 228, 202, 251), 'pictures': (176, 266, 202, 289), 'desktop': (176, 304, 202, 327),
         'downloads': (176, 342, 202, 365), 'system': (176, 380, 202, 403), 'recycle bin': (176, 418, 202, 441), 'drive': (176, 504, 202, 527)}
def parts(theme):
    got = {}
    for state, names in ((Sc().app('files').app('term').t(10).c, list(PARTS)[:2]), (app('files'), list(PARTS)[2:])):
        p = sim([f'P 17 {SWATCH[theme[0]] - 10}', f'P 0 {theme[1]}'] + state + ['M 1000 900', 'T', 'R'] + ['T', 'R'] * 8 + ['S'])
        frame = Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):]))
        for n in names:
            l = lum(np.asarray(frame.crop(PARTS[n]), dtype=np.float64)).ravel(); bg = np.median(l)
            got[n] = max((max(v, bg) + 0.05) / (min(v, bg) + 0.05) for v in np.percentile(l, (3, 97)))
        if names[0] == 'mark of an open app': closed = np.ptp(lum(np.asarray(frame.crop((1028, 1059, 1050, 1068)), dtype=np.float64)))
    return theme, got, closed
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for theme, got, closed in pool.map(parts, THEMES):
        low = {n: r for n, r in got.items() if r < 3}
        bad = bool(low) or closed > 0.2
        fails += bad
        print('%s %s, open apps and places: lowest %.1f:1%s' % ('FAIL' if bad else 'PASS', theme[0] + (' dark' if theme[1] else ' light'), min(got.values()),
              ''.join(', %s %.1f' % x for x in low.items()) + (', a mark under a closed app' if closed > 0.2 else '')))
# the Terminal's own styles (apps/termlook.p): every colour of writing on its ground, on a command's bar and on the line being typed
import re
def rgb(v): return np.array([[[v >> 16, v >> 8 & 255, v & 255]]], dtype=np.float64)
for n, line in re.findall(r'if s == (\d)\n    ret tms_of9\(k, (.*)\)', open('apps/termlook.p').read()):
    v = [int(x, 16) for x in line.split(', ')]; c = [x for w in v[:4] for x in (w >> 24, w & 0xffffff)] + [v[4]]
    l = [float(lum(rgb(x)).ravel()[0]) for x in c]
    low = min((max(l[a], l[b]) + 0.05) / (min(l[a], l[b]) + 0.05) for a in range(1, 6) for b in (0, 7, 8))
    fails += low < FLOOR
    print('%s style %s of the Terminal: lowest %.1f:1' % ('FAIL' if low < FLOOR else 'PASS', n, low))
print('contrast: all passed' if not fails else f'contrast: {fails} screens failed')
sys.exit(1 if fails else 0)
