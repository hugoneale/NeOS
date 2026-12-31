#!/usr/bin/env python3
"""Settings (apps/setpages.p, apps/settings.map): every category and every page opens, scrolls to its end and back; the settings
that work change what they should; one that waits has nothing to press and says what it waits for; search, the switch that hides
what waits, and the way back. Run: python3 tests/test_settings.py  (build the simulator first)"""
import os, re, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
exec(open('tests/test_controls.py').read().split('def walk(name):')[0])
sys.path.insert(0, 'apps'); sys.argv = sys.argv[:1] + ['apps/settings.map', '--count']
import importlib.util
src = open('apps/gensettings.py').read().replace('main(*sys.argv[1:3])', '')
G = {}; exec(compile(src, 'gensettings', 'exec'), G)
from PIL import ImageFont
fails = 0
def check(name, cond, why=''):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name + ('' if cond else f'  {why}'), flush=True); fails += not cond
waits, cats = G['read']('apps/settings.map')
pages = [(c, p) for c in cats for p in c['pages']]
rows = [(p, r) for c, p in pages for r in G['rows'](p)]
C = 2 * 128                                              # the cells of window 2: 0 page, 8 first line, 9 typed, 11 last first line

# ---- the words fit the window as it opens (860 px of page)
def f(name, px): return ImageFont.truetype('/usr/share/fonts/opentype/inter/Inter-%s.otf' % name, px)
BODY, SMALL, TINY, H2 = f('Regular', 16), f('Regular', 15), f('Medium', 13), f('Medium', 28)
def ctl(r):
    k, _, v = r['ctl'].partition(':')
    if r['state'] == G['ELSE'] and G['PLACES'][r['place']]: return 88
    if k == 'seg':
        q = v.replace('*', '').split(','); w = len(q) * (max(BODY.getlength(x) for x in q) + 30)
        return 0 if w + max(BODY.getlength(r['name']), SMALL.getlength(r['desc'])) + 70 > 860 else w
    return {'sw': 46, 'sl': 300, 'swatch': 500}.get(k) or max(BODY.getlength(v) + 52, 140)
long_ = [r['name'] for p, r in rows if max(BODY.getlength(r['name']), SMALL.getlength(r['desc'])) + 34 * r['sub'] > 860 - 60 - 42 - ctl(r)]
check('no setting is cut short in the window as it opens', not long_, long_)
long_ = [c['name'] for c in cats if BODY.getlength(c['name']) > 172] + [p['name'] for c, p in pages if H2.getlength(c['name'] + p['name']) > 780]
check('no name of a category or page is cut short', not long_, long_)

# ---- one run of the simulator that goes through every page and tells what it saw
def key(c, n=1): return [f'K {c} 0', 'T'] * n
def t(s): return [x for ch in s for x in key(ord(ch))]
S0 = app('sett')
def told(script):
    """the numbers (N) and the lists of controls (L) a script tells, in order; None if it stopped"""
    p = sim(script); out = []
    for l in p.stderr.decode().split('\n'):
        if l[:2] == 'A ': out.append(int(l[2:]))
        elif len(l) == 25:
            if not out or not isinstance(out[-1], list): out.append([])
            out[-1].append(tuple(map(int, l.split())))
    return out if p.returncode == 0 else None
SEE = ['T', 'R']
def tour(some):
    script = S0[:]
    for i in some:
        script += [f'O {16 + i}'] + SEE + [f'N {C}', 'L', f'N {C + 11}'] + key(203, 60) + SEE + [f'N {C + 8}', 'L', f'N {C}'] + key(202, 60) + SEE + [f'N {C + 8}']
    r = told(script)
    return {i: r[k * 7:k * 7 + 7] for k, i in enumerate(some)} if r else {}
n = os.cpu_count(); jobs = list(range(len(pages)))
with ThreadPoolExecutor(n) as pool:
    seen = {k: v for d in pool.map(tour, [jobs[i::n] for i in range(n)]) for k, v in d.items()}
check(f'all {len(pages)} pages open', len(seen) == len(pages) and all(v[0] == 16 + i for i, v in seen.items()), len(seen))
bad = [pages[i][1]['name'] for i, v in seen.items() if v[3] != v[2] or v[6] != 0]
check('the arrows go to the end of every page and back', not bad, bad)
N = {p['id']: i for i, (c, p) in enumerate(pages)}
def own(l): return [h for h in l if h[0] >> 12 == 2 and 18 < h[0] & 4095 and h[0] & 4095 < 1024 and h[0] & 4095 not in (98, 999)]
# what waits has nothing to press, and what works has something: the controls on a page are those of its settings that work, or open where they do
bad = []
for i, v in seen.items():
    p = pages[i][1]; got = {h[0] & 4095 for h in own(v[1] + v[4])}; got = {g for g in got if not 600 <= g < 664}
    can = [r for r in G['rows'](p) if r['state'] in (1, 4) and r['bind'] not in ('', 'link', 'version', 'wipen') or r['state'] == 2 and G['PLACES'][r['place']]]
    if bool(got) != bool(can): bad.append((p['name'], got))
check('a page where everything waits has nothing to press, and the others have', not bad, bad)
small = [(pages[i][1]['name'], h[0] & 4095, h[3:]) for i, v in seen.items() for h in own(v[1] + v[4]) if h[0] & 4095 < 1024 and (h[3] < 32 or h[4] < 32)]
check('nothing to press is smaller than 32 x 32', not small, small)
r = told(S0 + [x for i in range(len(cats)) for x in ['O 16'] + SEE + ['L']])
nav = {h[0] & 4095: h for h in r[0] if h[0] >> 12 == 2}
def press(h): x, y = h[1] + h[3] // 2, h[2] + h[4] // 2; return [f'M {x} {y}', 'T', f'D {x} {y}', 'T', f'U {x} {y}'] + SEE
r = told(S0 + SEE + [x for i in range(len(cats)) for x in press(nav[1 + i]) + [f'N {C}']])
check(f'all {len(cats)} places in the list at the left open', r == list(range(len(cats))), r)

# ---- what works: page, control, setting cell (E 13) and the value after a press
LIVE = [('display', 21, 15, 1), ('display', 20, 2, 50), ('display', 26, 18, 3), ('colours', 31, 0, 1), ('colours', 29, 19, 1), ('colours', 34, 1, 2), ('clock', 72, 16, 1),
        ('contrast', 61, 13, 1), ('motion', 60, 10, 1), ('signin', 67, 12, 2), ('wrongpw', 51, 7, 1)]
def spot(place, ident, more=[]):
    """presses that open a place and press a control there"""
    s = S0 + [f'O {place}'] + SEE + more
    for k in range(3):
        at_ = [h for h in told(s + SEE + ['L'])[-1] if h[0] == 2 << 12 | ident]
        if at_: return s + SEE + press(at_[-1])
        s = s + key(203, 4)
    raise SystemExit(f'no control {ident} at {place}')
def ok(s): return sim(s).returncode == 0
def cell(s, k, v): return s + [f'E 11 {C + k} {v}']
IDS = {l.split()[1]: int(l.split()[2]) for l in open('build/setmap.p') if l.startswith('const S')}
def live(j):
    """page (its id in the map), control, setting and the value it has after the press"""
    return None if ok(spot(IDS['SP_' + j[0].upper()], j[1]) + [f'E 13 {j[2]} {j[3]}']) else j
FIX = {'contrast': 'vision'}
with ThreadPoolExecutor(n) as pool: bad = [b for b in pool.map(live, [(FIX.get(j[0], j[0]), *j[1:]) for j in LIVE]) if b]
check(f'{len(LIVE)} settings set what they say', not bad, bad)

marble = spot(IDS['SC_LOOK'], 96)
check('a theme by its picture; Marble is light', ok(marble + ['E 13 17 2', 'E 13 0 0']))
undo = [h for h in told(marble + SEE + ['L'])[-1] if h[0] == 2 << 12 | 98][-1]
check('Undo puts the theme before it back', ok(marble + press(undo) + ['E 13 17 3']))

# ---- search, the switch, the way back
D = IDS['SP_DISPLAY']
s = S0 + t('hdr')
check('letters search at once', ok(cell(s, 9, 3)))
check('Enter opens the first result, at the setting', ok(cell(cell(s + SEE + key(13) + SEE, 0, D), 9, 0)))
check('Esc ends the search', ok(cell(cell(s + key(27), 9, 0), 0, 0)))
check('the name before the arrow goes back up', ok(cell(spot(D, 17), 0, IDS['SC_SYSTEM'])))
check('Backspace goes back up', ok(cell(S0 + [f'O {D}'] + SEE + key(8), 0, IDS['SC_SYSTEM'])))
off = spot(0, 99)
check('the switch on Home is kept with the settings', ok(off + ['E 13 29 0']))
left = {h[0] & 4095 for h in told(off + SEE + ['L'])[-1] if h[0] >> 12 == 2 and h[0] & 4095 < 16}
want = {1 + i for i, c in enumerate(cats) if i == 0 or any(r['state'] in (1, 2, 4) for p in c['pages'] for r in G['rows'](p))}
check('with it off, only places with something that works stay', left == want, (left, want))
check('search then finds nothing that waits', ok(cell(off + t('hdr') + SEE + key(13), 9, 3)))
f0 = spot(IDS['SP_SIGNIN'], 84)
check('the sign-in password has its own page', ok(cell(cell(f0, 0, 120), 1, 1)))
check('a letter typed there goes in the password, not in the search', ok(cell(cell(f0 + t('ab'), 3, 2), 9, 0)))
check('leaving the page wipes what was typed', ok(cell(f0 + t('ab') + key(27) + press(nav[1]), 3, 0)))
print('settings: all passed' if not fails else f'settings: {fails} failed'); sys.exit(1 if fails else 0)
