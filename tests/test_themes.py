#!/usr/bin/env python3
"""The Theme Maker (pkg/thememaker, apps/themes.p, apps/winbtn.p; docs/LOOK.md, "Themes"), in the simulator: one main colour recolours
everything and can be read, a theme goes into a file and comes back from it whole, a file that is no theme or hides something changes
nothing, Ctrl+Alt+Home brings the normal look, the window in use has more colour in its title bar than the ones behind it, and the
eleven looks of its buttons differ and stand where they are pressed.   Run: python3 tests/test_themes.py [--built]   (half a minute)"""
import io, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import Sc, where, mid
if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
DATA = open('build/assets.bin', 'rb').read()
ROWS = [l.split('|') for l in open('apps/look.txt').read().splitlines() if l.strip() and l[0] not in '#=']
NAMES = [r[0] for r in ROWS]
fails = 0
def check(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(why)[:300]))
    fails += not ok
def lum(c): return sum(w * (x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for w, x in zip((.2126, .7152, .0722), [(c >> s & 255) / 255 for s in (16, 8, 0)]))
def contrast(a, b): x, y = sorted((lum(a), lum(b))); return (y + 0.05) / (x + 0.05)

def run(s):
    """the numbers of the look at every Q, and the last picture"""
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + s.c) + '\n').encode(), capture_output=True)
    assert p.returncode == 0, p.stderr[-300:]
    v = [int(l[2:]) - 1 for l in p.stderr.decode().split('\n') if l.startswith('Q ')]
    n = len(NAMES)
    q = [dict(zip(NAMES, v[i:i + n])) for i in range(0, len(v), n)]
    i = p.stdout.rfind(b'P6\n')
    return q, (np.asarray(Image.open(io.BytesIO(p.stdout[i:])).convert('RGB')).astype(int) if i >= 0 else None)
def q(s): s.c.append('Q'); return s
def say(s, text):
    for ch in text: s.c += [f'K {ord(ch)} 0', 'T']
    s.c += ['K 13 0', 'T', 'T', 'T']; return s
def maker(): return Sc().app('theme maker').t(6)
WIN = 2 << 12      # the first window's controls
AT = {}
def press(s, hit):
    """press the app's control `hit` where it is now"""
    r = AT.get(hit) or where(s.c, WIN | hit)
    AT[hit] = r                                     # the window stands at the same place every time
    assert r, 'no control %d' % hit
    return s.click(*mid(r), 5)
def exact(s, k, colour):
    """main colour k by its six digits"""
    press(s, 10 + k); press(s, 23); s.key(ord('a'), 4)
    for ch in '%06x' % colour: s.key(ord(ch))
    return s.key(13).t(3)

def main_colour():
    got = []
    for c in (0x245edb, 0xffe000, 0x1b8a3a, 0x808080):
        r, im = run(q(exact(maker(), 0, c)))
        got.append((c, r[0]))
    check('Main: a colour that carries white words is taken as it is', got[0][1]['accent'] == 0x245edb, got[0])
    check('Main: one that is too light for white words is made deeper until they read', all(contrast(0xffffff, r['accent']) >= 4.5 for _, r in got), got)
def six():
    for card in (0xf7e8cf, 0x17171a, 0x808080):
        s = exact(exact(maker(), 3, card), 4, 0x777777)
        r, _ = run(q(exact(exact(exact(s, 1, 0xff8800), 2, 0x8899aa), 5, 0x203050)))
        r = r[0]
        check('windows %06x: words and quiet words read on them, whatever was asked for' % card,
              r['card'] == card and contrast(r['ink'], card) >= 4.4 and contrast(r['muted'], card) >= 4.4, {k: hex(r[k]) for k in ('card', 'ink', 'muted')})
        check('windows %06x: dark or light is set to what fits' % card, (r['dark'] == 1) == (contrast(0xffffff, card) > contrast(0, card)), r['dark'])
        check('   the button carries white words, the bars carry white or dark ones, the background is its own',
              contrast(0xffffff, r['button']) >= 4.4 and max(contrast(0xffffff, r['bar_top']), contrast(0x1c1216, r['bar_top'])) >= 4.4
              and r['bar_top'] == r['bar_dock'] and r['scene'] == 1 and r['scene_a'] == 0x203050, r)
def files():
    s = exact(exact(maker(), 0, 0x7b3fc4), 3, 0xfbf3e0)
    press(s, 2); press(s, 65); q(s)
    press(s, 82)                                    # kept
    press(s, 3); press(s, 90); s.typ('My Look'); s.key(13, 0, 6)
    press(s, 81); q(s)                              # the normal look
    press(s, 200); q(s)                             # the theme again
    press(s, 230)                                   # a copy for someone else
    press(s, 260); press(s, 5); press(s, 200); q(s) # the theme here is deleted: the first one is now the copy on the Desktop
    s.key(208, 6, 4); q(s)                          # Ctrl+Alt+Home
    r, _ = run(s)
    mine, normal, back, copy, keys = r
    own = [k for k in NAMES if k not in ('panel_width', 'panel_side', 'text_big')]
    check('the look was made', mine['accent'] == 0x7b3fc4 and mine['card'] == 0xfbf3e0 and mine['winbtn'] == 5, mine)
    check('"Normal NeOS look" takes all of it away', all(normal[k] == -1 for k in ('accent', 'card', 'ink', 'winbtn', 'front', 'button', 'scene', 'bar_top')), normal)
    check('a saved theme comes back whole', all(back[k] == mine[k] for k in own), [(k, mine[k], back[k]) for k in own if back[k] != mine[k]])
    check('so does the exported copy, after the theme itself was deleted', all(copy[k] == mine[k] for k in own), copy)
    check('Ctrl+Alt+Home: the normal look from the keys', all(keys[k] == -1 for k in ('accent', 'card', 'winbtn')), keys)
def bad():
    good = ['NeOS theme 1', 'name = Test', 'accent = 0x245edb']
    cases = {'no first line': good[1:], 'another first line': ['NeOS theme 2'] + good[1:], 'an unknown token': good + ['run = 5'], 'a value outside its limits': good + ['corner = 99'],
             'words instead of a number': good + ['card = /system/apps'], 'words that could not be read': good + ['dark = 0', 'card = 0xffffff', 'ink = 0xeeeeee'],
             'dark that is no number': good + ['dark = -1']}
    for name, lines in cases.items():
        s = Sc().app('term').t(4)
        for l in lines: say(s, 'echo %s >> Downloads/bad.theme' % l)
        q(s)
        s.app('theme maker').t(6)
        for h in (3, 200):
            r = where(s.c, (3 << 12) | h); assert r, (name, h)
            s.click(*mid(r), 6)
        q(s)
        r, _ = run(s)
        # -1 and the setting as it is are the same for light or dark, the background and larger words
        diff = [(k, r[0][k], r[1][k]) for k in NAMES if r[0][k] != r[1][k] and (r[0][k], r[1][k]) not in ((-1, 0), (-1, 3))]
        check('a file with %s changes nothing' % name, not diff, diff)
    s = Sc().app('term').t(4)
    for l in good + ['by = Someone', 'text_big = 1', 'panel_side = 1']: say(s, 'echo %s >> Downloads/ok.theme' % l)
    s.app('theme maker').t(6)
    for h in (3, 200): s.click(*mid(where(s.c, (3 << 12) | h)), 6)
    r, _ = run(q(s))
    check('a good one is taken, but not what belongs to the person: larger words and where panels stand', r[0]['accent'] == 0x245edb and r[0]['text_big'] != 1 and r[0]['panel_side'] != 1, r[0])
def trial():
    s = exact(maker(), 0, 0x245edb).t(700); q(s)     # longer than a trial, at the window
    s.app('calc').t(700); q(s)                    # and away from it
    r, _ = run(s)
    check('a trial lasts as long as the person is at the window', r[0]['accent'] == 0x245edb, r[0]['accent'])
    check('and goes back by itself after they leave without keeping it', r[1]['accent'] == -1, r[1]['accent'])

def sat(a): a = a.reshape(-1, 3); return float(np.median(a.max(1) - a.min(1)))
def front():
    """the title bars of two windows of the same app's kind, in front and behind"""
    for look, least in (('ls', 8), ('look midnight', 6), ('look front 100', 60)):
        s = Sc().app('calc').t(4).app('term').t(4); say(s, look)
        a = where(s.c, (2 << 12) | 3001); b = where(s.c, (3 << 12) | 3001)
        s.c += ['T', 'R'] * 16 + ['S']
        _, im = run(s)
        # left of the three buttons, where nothing is written
        strip = lambda r: im[r[1] + 12:r[1] + 20, r[0] - 170:r[0] - 110]
        f, g = sat(strip(b)), sat(strip(a))
        check('`%s`: the title bar in use has more colour than the one behind it' % look, f >= g + least, (f, g))
    # the corners of a window go with the look's number: square ones are filled up to the edge
    at = []
    for n in (0, 8):
        s = Sc().app('term').t(4); say(s, 'look front 100'); say(s, 'look keep'); say(s, 'look corner %d' % n); say(s, 'look keep')
        b = where(s.c, (2 << 12) | 3001); s.c += ['T', 'R'] * 16 + ['S']
        _, im = run(s)
        bar, edge = im[b[1] + 4, b[0] - 150], im[b[1] + 1, b[0] + b[2] - 2]
        at.append(int(np.abs(bar - edge).sum()))
    check('`look corner 0` makes windows square, 8 leaves them round', at[0] < 40 < at[1], at)
def buttons():
    def one(i):
        s = Sc().app('calc').t(4)
        s.app('term').t(4); say(s, 'look winbtn %d' % i); s.c += ['T', 'R'] * 16 + ['S']
        b = where(s.c, (3 << 12) | 3001)
        return b, run(s)[1]
    with ThreadPoolExecutor(4) as ex: got = list(ex.map(one, range(11)))
    cut = [im[b[1]:b[1] + b[3], b[0] + b[2] - 130:b[0] + b[2]] for b, im in got]
    same = [(i, j) for i in range(11) for j in range(i) if np.abs(cut[i] - cut[j]).sum() < 9000]
    check('eleven looks of the buttons, each another', not same, same)
    small = [(i, b) for i, (b, _) in enumerate(got) if b[2] < 26 or b[3] < 26]
    check('each leaves at least 26 points to press', not small, small)
    # the cross stands in the middle of its button: turned over, left for right and top for bottom, it covers the same points
    # (beads have no sign, words are measured by tests/test_centre.py, and the hanging panes of glass are 5 points shorter below)
    off = []
    for i, (b, im) in enumerate(got):
        if i in (4, 9): continue
        x, y = b[0] + b[2] // 2, b[1] + b[3] // 2 - 5 * (i == 6); c = im[y - 6:y + 6, x - 6:x + 6]
        m = np.abs(c - np.median(c, (0, 1))).max(2); m = m > m.max() * .7                  # the sign without its soft edge
        if m.sum() < 12 or (m != m[:, ::-1]).any() or (m != m[::-1]).any(): off.append((i, int(m.sum())))
    check('the cross stands in the middle of Close in every look', not off, off)
    # pressed in the middle of Close, whatever it looks like, the window goes
    def shut(i):
        s = Sc().app('term').t(4); say(s, 'look winbtn %d' % i)
        b = where(s.c, (2 << 12) | 3001)
        s.click(*mid(b), 12)
        return where(s.c, (2 << 12) | 3001)
    with ThreadPoolExecutor(4) as ex: left = [i for i, r in enumerate(ex.map(shut, range(11))) if r]
    check('Close closes in every look', not left, left)

JOBS = [main_colour, six, files, bad, trial, front, buttons]
only = [a for a in sys.argv[1:] if a[0] != '-']
with ThreadPoolExecutor(4) as ex:
    for f in [ex.submit(j) for j in JOBS if not only or j.__name__ in only]:
        try: f.result()
        except Exception as e: check('runs to the end', False, repr(e))
print('%d failed' % fails if fails else 'all passed'); sys.exit(bool(fails))
