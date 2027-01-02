#!/usr/bin/env python3
"""Change this (shell/change.p, shell/edit.p, apps/bywords.p), in the simulator: the entry stands in every menu of the right button and opens
the editor with the part that was pointed at chosen and its line ready; a wish in words changes only that part, at once, and Undo takes it
back; words it does not know are said so. Then wishes at random: writing stays readable and every control of the bars on the screen.
Run: tests/test_change.py [words of the checks to run] (builds the simulator)"""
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
OWNS = {WALL: 'scene_a scene_b scene_c glow scene seed energy own', TOP: 'own', DOCK: 'dock_size dock_search own', WIN: 'text_big own'}
WHAT = {WALL: (0, 0), TOP: (204, 1), DOCK: (204, 2), WIN: (207, 1)}      # the surface and the key that are chosen: LS_BARS, LS_APPW (shell/style.p)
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
SHOWN, SURF, KEY, READY, LEN, SAYS, UNDOS, FILL = 0, 1, 2, 3, 4, 5, 6, 1007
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
def about(p): return E(SHOWN, 1) + E(SURF, WHAT[p][0]) + E(KEY, WHAT[p][1]) + E(READY, 1) + E(LEN, 0) + says(None)
# ---------------------------------------------------------------- where it is
for p, n in ((WALL, 'the wallpaper'), (TOP, 'the top bar'), (DOCK, 'the dock'), (WIN, 'a window')):
    job(f'right-click {n}: the editor is about {n}', opened(p) + about(p))
# an app in Start: the Start button (UX_START), All apps (UX_DVIEW + 1), and the first app there (UX_PIN + its number)
APP = FILES
for lo, hi in ((1, 1), (383, 383), (2049, 2300)):
    at = where(APP, lo, hi) or sys.exit('FAIL Start has no control %d' % lo)
    if lo < 2048: APP = APP + left(*mid(at)) + ['T', 'R'] * 12
job('an app in Start: the editor opens', APP + right(*mid(at)) + key(202) + key(13) + ['T', 'R'] + E(SHOWN, 1))
job('the menu key', FILES + key(216) + ['T', 'R'] + key(202) + key(13) + about(WIN))
job('File, Edit and View of the top bar are not about a place', FILES + left(205, 34) + key(202) + key(13) + E(SHOWN, 0))
# ---------------------------------------------------------------- ready wishes: each is known, and changes only its part
def only(part):
    def f(looks): return ' '.join(sorted(differ(*looks) - set(OWNS[part].split())))
    return f
WISHES = {0: 'Calmer and blue|Forest at night|Warm paper|Surprise me', WALL: 'Calmer and green|Violet|Night sky|Surprise me', TOP: 'Dark blue|Light|Darker|Green',
          DOCK: 'Bigger|Smaller|Dark blue|Hide the search', WIN: 'Warmer|Rounder|Dark|Green'}
for part, ws in WISHES.items():
    for w in ws.split('|'):
        if part: job(f'"{w}" for part {part}', opened(part) + ['Q'] + say(w) + says('LY_DID') + ['Q'], only(part))
        else: job(f'"{w}" for everything', FILES + right(*PARTS[WALL]) + key(202) + key(202) + key(13) + ['Q'] + left(1230, 960) + say(w) + says('LY_DID') + ['Q'], lambda l: '' if differ(*l) else 'nothing changed')
# ---------------------------------------------------------------- undo, closing
back = lambda looks: ' '.join(differ(looks[0], looks[-1]))
job('Undo puts every number back', opened(DOCK) + ['Q'] + say('bigger and green') + say('darker') + say('undo') + says('BW_WENT') + say('undo') + E(UNDOS, 0) + E(FILL, 0) + ['Q'], back)
job('with nothing to undo it says so', opened(DOCK) + say('undo') + says('BW_NOUNDO'))
job('Escape closes and keeps', opened(DOCK) + say('bigger') + key(27) + E(SHOWN, 0) + ['T'] * 650 + ['Q'], lambda l: '' if l[0]['dock_size'] == 52 else l[0]['dock_size'])
job('Escape rubs the line out first', opened(DOCK) + typ('gre') + E(LEN, 3) + key(27) + E(SHOWN, 1) + E(LEN, 0) + key(27) + E(SHOWN, 0))
job('Enter on an empty line changes nothing', opened(DOCK) + ['Q'] + key(13) + E(SHOWN, 1) + E(UNDOS, 0) + ['Q'], back)
job('two parts, one after the other: each keeps its own', opened(DOCK) + ['Q'] + say('green') + key(27) + right(*PARTS[TOP]) + key(202) + key(13) + say('blue') + E(UNDOS, 2) + ['l %d 7 0' % (204 << 24 | 1), 'Q'] + E(FILL, 0), only(DOCK))
# ---------------------------------------------------------------- words
job('words it does not know: nothing changes and it says so', opened(DOCK) + ['Q'] + say('flibber the gusset') + E(UNDOS, 0) + says('BW_NOWORD') + ['Q'], back)
job('a question is not a wish', opened(DOCK) + ['Q'] + say('is it blue?') + E(UNDOS, 0) + says('BW_NOWORD') + ['Q'], back)
job('some words known: it says what it left out', opened(DOCK) + say('purple bananas') + E(UNDOS, 1) + says('BW_SOME'))
job('the part named in the words counts', opened(WALL) + ['Q'] + say('make the dock green') + ['Q'], lambda l: ' '.join(differ(*l) - {'bar_dock', 'own'}))
job('in a terminal: look make the dock green', Sc().app('term').t(8).c + ['Q'] + Sc().typ('look make the dock green', 1).key(13, 0, 3).c + ['Q'], lambda l: '' if 'bar_dock' in differ(*l) and not differ(*l) - {'bar_dock', 'own'} else differ(*l))
job('a photo as the wallpaper: it says that the photo is in the way', opened(WALL) + typ('violet') + ['P 40 9'] + key(13)[:1] + E(UNDOS, 0) + says('BW_PHOTO'))
job('"hide the search" is about the line, and the dock stays', opened(DOCK) + say('hide the search') + E(1005, 0) + ['Q'], lambda l: '' if l[0]['dock_search'] == 0 else l[0]['dock_search'])
job('a full window ends above a bigger dock', FILES + ['K 202 1', 'T', 'T', 'R', 'E 1 2 1'] + right(*PARTS[DOCK]) + key(202) + key(13) + say('huge') + ['T', 'R'] * 4 + ['Q'], lambda l: '' if l[0]['dock_size'] > 42 else l[0]['dock_size'])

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
    px = [im.getpixel((x, y)) for x in range(200, 480) for y in range(26, 44)]            # the names of the menus
    back = max(set(px), key=px.count)
    return w, max(contrast(back, p) for p in set(px)), why
with ThreadPoolExecutor(4) as ex:
    res = list(ex.map(reads, ['yellow', 'dark yellow', 'bright green', 'dark', 'white', 'lime', 'orange', 'dim blue', 'pale pink', 'a bit darker', 'much darker', 'dusk']))
check('writing on a bar of its own colour: at least 4.5 to 1', min(r[1] for r in res) >= 4.5 and not any(r[2] for r in res), [r for r in res if r[1] < 4.5 or r[2]])

# ---------------------------------------------------------------- a hundred wishes at random
words = [l.split('|')[0].strip() for l in open('apps/lookwords.txt').read().splitlines() if '|' in l and l[0] not in '#@']
words = [w for w in words if not set(w.split()) & {"hide", "hidden", "auto", "autohide", "auto-hide", "using"}]      # a bar sent away is away
def storm(seed):
    r = random.Random(seed)
    s, open_ = FILES, None
    for i in range(20):
        p = r.choice([WALL, TOP, DOCK, WIN])
        s = s + right(*{WALL: (1850, 500), TOP: (620, 34), DOCK: (985, 1040), WIN: (400, 120)}[p]) + key(202) + key(13) + ['T', 'R'] + E(SHOWN, 1)
        s = s + say(' '.join(r.choice(['', 'more ', 'less ', 'much ']) + r.choice(words) for _ in range(r.randint(1, 3)))) + (say('undo') if r.random() < .3 else []) + key(27) + key(27) + ['T', 'R'] * 2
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
