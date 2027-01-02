#!/usr/bin/env python3
"""Change this (shell/change.p, apps/bywords.p), in the simulator: the entry stands in every menu of the right button and names the part that
was pointed at; a wish in words changes only that part, on the real desktop at once; it can be kept, undone, or goes back by itself; words
it does not know are said so. Then a hundred wishes at random: writing stays readable and every control of the bars on the screen.
Run: tests/test_change.py (builds the simulator)"""
import io, os, random, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import Sc, mid, where
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
DATA = open('build/assets.bin', 'rb').read()
NAMES = [l.split('|')[0] for l in open('apps/look.txt').read().splitlines() if l.strip() and l[0] not in '#=']
TEXT = dict(l.split('|', 1) for l in open('apps/strings.txt').read().splitlines() if '|' in l and l[0] != '#')
KEYS = [l.split('|')[0] for l in open('apps/strings.txt').read().splitlines() if '|' in l and l[0] != '#']
HEAD = shot.login() + ['P 17 3', 'R']
WALL, TOP, DOCK, WIN = 1, 2, 3, 4
PARTS = {WALL: (1500, 700), TOP: (620, 34), DOCK: (985, 1040), WIN: (700, 600)}
OWNS = {WALL: 'scene_a scene_b scene_c glow scene seed energy own', TOP: 'bar_top', DOCK: 'bar_dock dock_size dock_search',
        WIN: 'ink muted line card card_opacity accent corner dark glass field text_big own room'}
FILES = Sc().app('files').t(10).c
fails = 0
def check(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(why)), flush=True)
    fails += not ok

def right(x, y): return [f'M {x} {y}', 'T', 'R', f'X {x} {y}', 'T', 'R', 'T', 'R']
def left(x, y): return [f'M {x} {y}', 'T', 'R', f'D {x} {y}', 'T', 'R', f'U {x} {y}', 'T', 'R', 'T', 'R']
def key(c, m=0): return [f'K {c} {m}', 'T']
def typ(t): return sum((key(ord(c)) for c in t), [])
def E(cell, v): return [f'E 38 {cell} {v}']
SHOWN, PART, ALL, LEN, HAS, SAYS, TRIAL = 0, 1, 2, 3, 4, 5, 7
def opened(part): return FILES + right(*PARTS[part]) + key(202) + key(13) + ['T', 'R']      # the last entry of the menu
def say(t): return typ(t) + key(13) + ['T', 'R']
def says(k): return E(SAYS, KEYS.index(k)) if k else E(SAYS, 0)
def sim(lines, pic=False):
    """returns: what went wrong or '', the look after each Q, the rows of the last L, the picture"""
    ls = HEAD + lines + (['T', 'R', 'S'] if pic else [])
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(ls) + '\n').encode(), capture_output=True, timeout=300)
    out = p.stderr.decode(errors='replace').split('\n')
    bad = [ls[int(l[1:]) - 1] for l in out if l[:1] == 'F' and l[1:].strip().isdigit()]
    v = [int(l[2:]) - 1 for l in out if l[:2] == 'Q ']
    n = len(NAMES)
    looks = [dict(zip(NAMES, v[i:i + n])) for i in range(0, len(v), n)]
    # these three are settings as well: -1 means what they are at the start
    for l in looks:
        for k, v0 in (('dark', 0), ('theme', 3), ('text_big', 0)):
            if l[k] == -1: l[k] = v0
    rows = [tuple(map(int, l.split())) for l in out if len(l) == 25 and l.replace(' ', '').isdigit()]
    im = Image.open(io.BytesIO(p.stdout)).convert('RGB') if pic else None
    return ('exit %d' % p.returncode if p.returncode and not bad else ' '.join(bad)), looks, rows, im
def differ(a, b): return {k for k in a if a[k] != b[k]}
def lum(c):
    f = lambda v: v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (f(v / 255) for v in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b
def contrast(a, b): x, y = sorted((lum(a), lum(b))); return (y + .05) / (x + .05)

jobs = []
def job(name, lines, then=None, pic=False): jobs.append((name, lines, then, pic))
# ---------------------------------------------------------------- where it is
for p, n in ((WALL, 'the wallpaper'), (TOP, 'the top bar'), (DOCK, 'the dock'), (WIN, 'a window')):
    job(f'right-click {n}: the panel is about {n}', opened(p) + E(SHOWN, 1) + E(PART, p) + E(HAS, 1) + says(None))
# an app in Start: the Start button (UX_START), All apps (UX_DVIEW + 1), and the first app there (UX_PIN + its number)
APP = FILES
for lo, hi in ((1, 1), (383, 383), (2049, 2300)):
    at = where(APP, lo, hi) or sys.exit('FAIL Start has no control %d' % lo)
    if lo < 2048: APP = APP + left(*mid(at)) + ['T', 'R'] * 12
job('an app in Start: windows and menus', APP + right(*mid(at)) + key(202) + key(13) + ['T', 'R'] + E(SHOWN, 1) + E(PART, WIN))
job('the menu key', FILES + key(216) + ['T', 'R'] + key(202) + key(13) + E(SHOWN, 1) + E(PART, WIN))
job('File, Edit and View of the top bar are not about a place', FILES + left(239, 34) + key(202) + key(13) + E(SHOWN, 0))
# ---------------------------------------------------------------- the ready wishes: each is known, and changes only its part
def only(part):
    def f(looks):
        d = differ(*looks)
        if not d: return 'nothing changed'
        return ' '.join(sorted(d - set(OWNS[part].split()) if part else []))
    return f
for part in range(5):
    for i in range(4):
        w = TEXT['BW_C%d' % (part * 4 + i)]
        job(f'"{w}" for {"everything" if not part else TEXT["BW_N%d" % part][7:]}', opened(part or DOCK) + (E(PART, DOCK) + left(1165, 803) + E(ALL, 1) if not part else [])
            + ['Q'] + say(w) + E(TRIAL, 1) + ['Q'], only(part))
# ---------------------------------------------------------------- keep, undo, time
back = lambda looks: ' '.join(differ(looks[0], looks[-1]))
job('Undo puts every number back', opened(DOCK) + ['Q'] + say('bigger and green') + say('darker') + say('undo') + E(TRIAL, 0) + says('BW_WENT') + ['Q'], back)
job('Escape puts it back and closes', opened(WIN) + ['Q'] + say('dark forest') + key(27) + E(SHOWN, 0) + ['Q'], back)
job('after 20 seconds it goes back by itself', opened(WALL) + ['Q'] + say('violet') + ['T'] * 610 + ['R'] + E(TRIAL, 0) + says('BW_WENT') + ['Q'], back)
job('typing starts the time again', opened(WALL) + say('violet') + ['T'] * 500 + typ('g') + ['T'] * 300 + ['R'] + E(TRIAL, 1))
job('Enter on an empty line keeps it, and it stays', opened(DOCK) + ['Q'] + say('bigger') + key(13) + E(TRIAL, 0) + says('BW_KEPT') + ['T'] * 650 + ['Q'],
    lambda l: '' if l[1]['dock_size'] == 52 else l[1]['dock_size'])
job('what was kept can still be undone', opened(DOCK) + ['Q'] + say('bigger') + say('keep') + say('undo') + ['Q'], back)
job('two parts, one after the other: each keeps its own', opened(DOCK) + say('green') + say('keep') + key(27) + right(*PARTS[TOP]) + key(202) + key(13) + say('blue') + say('keep') + ['Q'],
    lambda l: '' if min(l[0]['bar_top'], l[0]['bar_dock']) >= 0 and l[0]['bar_top'] != l[0]['bar_dock'] else l)
job('kept for the next start: interface.txt', opened(DOCK) + say('green') + say('keep') + key(27) + ['K 0 0'] + Sc().app('term').t(8).typ('look file', 1).key(13, 0, 3).c + ['Q'],
    lambda l: '' if l[0]['bar_dock'] >= 0 else 'the file does not hold it')
job('light and dark by hand: a bar keeps its colour', opened(TOP) + say('green') + say('keep') + ['Q', 'P 0 1', 'T', 'T', 'R'] + say('a bit darker') + ['Q'],
    lambda l: '' if l[1]['bar_top'] not in (-1, l[0]['bar_top']) else l[1]['bar_top'])
# ---------------------------------------------------------------- words
job('words it does not know: nothing changes and it says so', opened(DOCK) + ['Q'] + say('flibber the gusset') + E(TRIAL, 0) + says('BW_NOWORD') + ['Q'], back)
job('a question is not a wish', opened(DOCK) + ['Q'] + say('is it blue?') + E(TRIAL, 0) + says('BW_NOWORD') + ['Q'], back)
job('some words known: it says what it left out', opened(DOCK) + say('purple bananas') + E(TRIAL, 1) + says('BW_SOME'))
job('known words that change nothing here', opened(TOP) + ['Q'] + say('rounder') + E(TRIAL, 0) + says('BW_SAME') + ['Q'], back)
job('the part named in the words counts', opened(WALL) + ['Q'] + say('make the dock green') + ['Q'], only(DOCK))
job('"bluer" on a pale bar is blue', opened(TOP) + say('bluer') + ['Q'], lambda l: '' if (l[0]['bar_top'] & 255) > (l[0]['bar_top'] >> 16) + 20 else hex(l[0]['bar_top']))
job('in a terminal: look make the dock green', Sc().app('term').t(8).c + ['Q'] + Sc().typ('look make the dock green', 1).key(13, 0, 3).c + ['Q'], only(DOCK))
job('a whole look takes the place of the parts', opened(DOCK) + say('green') + say('make everything violet') + ['Q'], lambda l: '' if l[0]['bar_dock'] == -1 and l[0]['hue'] == 295 else l)
job('a photo as the wallpaper: it says that the photo is in the way', opened(WALL) + typ('violet') + ['P 40 9'] + key(13)[:1] + E(TRIAL, 0) + says('BW_PHOTO'))
# ---------------------------------------------------------------- the desktop under it
job('a press beside it closes it when nothing is on trial', opened(DOCK) + left(1700, 500) + E(SHOWN, 0))
job('while a change is on trial the desktop can be used', opened(DOCK) + say('green') + left(300, 350) + E(SHOWN, 1) + E(HAS, 0) + E(TRIAL, 1) + ['E 8 0 2'])
job('a press on it does not reach the window under it', opened(TOP) + ['E 11 257 0'] + left(700, 870) + E(SHOWN, 1) + E(HAS, 1) + ['E 11 257 0'])
job('a full window ends above a bigger dock', FILES + ['K 202 1', 'T', 'T', 'R', 'E 1 2 1'] + right(*PARTS[DOCK]) + key(202) + key(13) + say('huge') + ['T', 'R'] * 4 + ['E 5 2 %d' % (1080 - 66 - 94)] + say('undo') + ['T', 'R'] * 4 + ['E 5 2 %d' % (1080 - 66 - 72)])

def one(j):
    name, lines, then, pic = j
    why, looks, rows, im = sim(lines, pic)
    if not why and then: why = then(looks)
    return name, why
# words after the name run only the checks with one of them in their names
if sys.argv[1:]: jobs = [j for j in jobs if any(w in j[0] for w in sys.argv[1:])]
with ThreadPoolExecutor(4) as ex:
    for name, why in ex.map(one, jobs): check(name, not why, why)

if sys.argv[1:]: sys.exit(bool(fails))

# ---------------------------------------------------------------- the writing on a bar of any colour, from the picture
def reads(w):
    why, looks, rows, im = sim(opened(TOP) + say(w) + ['T', 'R'] * 12, True)
    px = [im.getpixel((x, y)) for x in range(170, 440) for y in range(26, 44)]            # the names of the menus
    back = max(set(px), key=px.count)
    return w, max(contrast(back, p) for p in set(px)), why
with ThreadPoolExecutor(4) as ex:
    res = list(ex.map(reads, ['yellow', 'dark yellow', 'bright green', 'dark', 'white', 'lime', 'orange', 'dim blue', 'pale pink', 'a bit darker', 'much darker', 'dusk']))
check('writing on a bar of its own colour: at least 4.5 to 1', min(r[1] for r in res) >= 4.5 and not any(r[2] for r in res), [r for r in res if r[1] < 4.5 or r[2]])

# ---------------------------------------------------------------- a hundred wishes at random
words = [l.split('|')[0].strip() for l in open('apps/lookwords.txt').read().splitlines() if '|' in l and l[0] not in '#@']
def storm(seed):
    r = random.Random(seed)
    s, open_ = FILES, None
    for i in range(20):
        p = r.choice([WALL, TOP, DOCK, WIN])
        s = s + right(*{WALL: (1850, 500), TOP: (620, 34), DOCK: (985, 1040), WIN: (400, 120)}[p]) + key(202) + key(13) + ['T', 'R'] + E(SHOWN, 1)
        s = s + say(' '.join(r.choice(['', 'more ', 'less ', 'much ']) + r.choice(words) for _ in range(r.randint(1, 3)))) + (say('keep') if r.random() < .7 else []) + key(27) + E(SHOWN, 0)
    why, looks, rows, im = sim(s + ['T', 'R', 'Q', 'L'])
    if why: return seed, why
    l = looks[-1]
    hits = {}
    for k, x, y, w, h in rows: hits[k] = (x, y, w, h)
    for need, name in ((1, 'Start'), (36, 'the power button'), (30, 'the NeOS button'), (253, 'Task View')):
        if need not in hits: return seed, name + ' is gone'
        x, y, w, h = hits[need]
        if x < 0 or y < 0 or x + w > 1920 or y + h > 1080: return seed, name + ' is off the screen'
    if l['card'] >= 0 and l['ink'] >= 0:
        c = lambda v: (v >> 16, v >> 8 & 255, v & 255)
        if contrast(c(l['card']), c(l['ink'])) < 4.4: return seed, 'text on cards cannot be read'
    return seed, ''
with ThreadPoolExecutor(4) as ex: res = list(ex.map(storm, range(6)))
check('120 wishes at random: text on cards can be read, and Start, power and the rest are in place', not any(w for _, w in res), [r for r in res if r[1]])
print('all passed' if not fails else '%d failed' % fails)
sys.exit(bool(fails))
