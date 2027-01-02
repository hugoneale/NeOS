#!/usr/bin/env python3
"""The contrast map, the translucency test and the colour test (docs/LATTICE.md).
map: every line of words on every screen of tests/test_controls.py, in light and dark, read at 4.5 to 1 on what is really behind it in the
picture, in its worst 32 pixels. The simulator built with TEXTLOG=1 says where each line stands and in which colour; only the ground is measured.
A control that waits may be paler, 2.9 to 1, but never lost. The same pictures are read for spacing (tests/space.py).
glass: shell/ground.p against WCAG worked out here, and against thousands of random things behind the glass: what it promises holds.
colour: the eight purpose colours of apps/sdk.p: writing on each, one lightness, and told apart by eyes that see red, green or blue poorly.
Run: python3 tests/test_ground.py [glass] [colour] [map [part/parts]]   (the map needs TEXTLOG=1 tools/build_sim.sh first; MAP_DUMP=dir keeps the maps)"""
import io, os, random, re, struct, subprocess, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tests')
import space
fails = 0; crowd = {}
def check(name, ok, more=''):
    global fails; fails += not ok; print(('ok   ' if ok else 'FAIL ') + name + (': ' + more if more and not ok else ''), flush=True)
def lum(c):
    c = np.asarray(c, float) / 255; c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4); return c @ np.array([.2126, .7152, .0722])
def ratio(a, b): a, b = lum(a), lum(b); return (np.maximum(a, b) + .05) / (np.minimum(a, b) + .05)
def rgb(c): return np.array([c >> 16 & 255, c >> 8 & 255, c & 255])

def glass():
    from test_lattice import build
    prog = build('ground', ['shell/ground.p', 'tests/ground_host.p']); r = random.Random(3); cases, data = [], []
    for _ in range(4000):
        dark = r.random() < .5; ink = r.randrange(1 << 24)
        sheets = [(r.randrange(1 << 24), r.randrange(0, 257)) for _ in range(r.randint(1, 3))]
        if r.random() < .6: ink, sheets[-1] = (0xf5f1ee, (0x171615, r.randrange(100, 257))) if dark else (0x300f12, (0xf7f1f1, r.randrange(100, 257)))
        cases.append((ink, 450, sheets)); data += [ink, 450, len(sheets)] + [v for s in sheets for v in s]
    out = subprocess.run([prog], input=struct.pack(f'<{len(data)}q', *data), capture_output=True).stdout
    got = np.array(struct.unpack(f'<{len(out) // 8}q', out)).reshape(-1, 5)
    check(f'glass: {len(cases)} stacks of glass came back', len(got) == len(cases))
    rs = np.random.default_rng(5); worst = near = fit = ink_bad = 0; off = 0
    back = np.concatenate([rs.integers(0, 256, (200, 3)), np.array([[0, 0, 0], [255] * 3, [255, 0, 0], [0, 255, 0], [0, 0, 255]])]).astype(float)
    def through(b, s):
        for t, a in s: b = b + (rgb(t) - b) * a / 256
        return b
    for (ink, want, s), (lo, hi, rt, need, better) in zip(cases, got):
        i = rgb(ink); real = ratio(i, through(back, s)).min() * 100
        worst = max(worst, rt - real)                                         # the promise may be lower than the truth, never higher
        if rt != 100:
            ends = min(float(ratio(i, rgb(int(lo)))), float(ratio(i, rgb(int(hi))))) * 100; off = max(off, abs(ends - rt))
        if need <= 256:
            a = ratio(i, through(back, s[:-1] + [(s[-1][0], int(need))])).min() * 100; near += a < want - 3
            fit += 1
        ink_bad += ratio(rgb(int(better)), through(back, s)).min() * 100 < want - 3 and rt < want and ratio(rgb(int(better)), rgb(int(lo))) >= 4.5 and ratio(rgb(int(better)), rgb(int(hi))) >= 4.5
    check(f'glass: what ground.p promises is never more than what is there ({back.shape[0] * len(cases):,} things behind it)', worst < 3, f'{worst:.1f} too much')
    check('glass: its ratio is the one of WCAG 2', off < 3, f'{off:.1f} beside')
    check(f'glass: as solid as it says it has to be, the writing reads ({fit} sheets)', fit > 500 and near == 0, str(near))
    check('glass: ink it corrects reads on every ground it was corrected for', ink_bad == 0, str(ink_bad))
    # the sheets NeOS lays under writing, over anything from black to white
    sheets = {'window in front': (246, 246), 'window behind': (230, 230), 'panel': (238, 238), 'menu': (245, 245), 'flyout': (236, 236)}
    for mode, card, glass_, ink, mut in (('light', 0xf7f1f1, 0xffffff, 0x300f12, 0x664850), ('dark', 0x171615, 0x171615, 0xf5f1ee, 0xbdb5b0)):
        rows = []
        for n, (a, _) in sheets.items():
            tint = card if 'window' in n else glass_; g = through(back, [(tint, a)]); rows.append((n, ratio(rgb(ink), g).min(), ratio(rgb(mut), g).min()))
        check(f'glass: {mode}: words and quiet words on every sheet, over black to white: ' + ', '.join(f'{n} {a:.1f}/{b:.1f}' for n, a, b in rows), all(a >= 4.5 and b >= 4.5 for _, a, b in rows))

def oklab(c):
    c = np.asarray(c, float) / 255; c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m = np.cbrt(c @ np.array([[.4122214708, .2119034982, .0883024619], [.5363325363, .6806995451, .2817188376], [.0514459929, .1073969566, .6299787005]]))
    return m @ np.array([[.2104542553, 1.9779984951, .0259040371], [.7936177850, -2.4285922050, .7827717662], [-.0040720468, .4505937099, -.8086757660]])
# Machado, Oliveira and Fernandes 2009, no red, no green, no blue cones
CVD = {'all colours': np.eye(3), 'no red': [[.152286, 1.052583, -.204868], [.114503, .786281, .099216], [-.003882, -.048116, 1.051998]],
       'no green': [[.367322, .860646, -.227968], [.280085, .672501, .047413], [-.011820, .042940, .968881]], 'no blue': [[1.255528, -.076749, -.178779], [-.078411, .930809, .147602], [.004733, .691367, .303900]]}
def seen(c, m):
    c = np.asarray(c, float) / 255; c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4); c = np.clip(c @ np.array(m).T, 0, 1)
    return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055) * 255
NAMES = ['violet', 'blue', 'green', 'amber', 'red', 'slate', 'teal', 'yellow']
def colour():
    src = open('apps/sdk.p').read().split('fn pu_col')[1]
    row = {int(m[0]): [int(v, 16) for v in m[1:]] for m in re.findall(r'pu_row\((\d), (\w+), (\w+), (\w+)\)', src)}; dk = {int(m[0]): [int(v, 16) for v in m[1:]] for m in re.findall(r'pu_dark\((\d), (\w+), (\w+)\)', src)}
    weak = [(NAMES[p], m, round(float(ratio(rgb(i), rgb(t))), 2)) for p in range(8) for m, t, i in (('light', row[p][0], row[p][2]), ('dark', dk[p][0], dk[p][1])) if ratio(rgb(i), rgb(t)) < 4.5]
    check('colour: the writing of every purpose reads on its fill, light and dark', not weak, str(weak))
    for what, cols, most in (('light fills', [row[p][0] for p in range(8)], .08), ('dark fills', [dk[p][0] for p in range(8)], .08), ('light words', [row[p][2] for p in range(8)], .12), ('dark words', [dk[p][1] for p in range(8)], .10)):
        l = oklab([rgb(c) for c in cols])[:, 0]; check(f'colour: the {what} are of one lightness ({l.min():.2f} to {l.max():.2f})', l.max() - l.min() <= most, str(dict(zip(NAMES, l.round(2)))))
    for what, m in CVD.items():
        lab = oklab(seen([rgb(row[p][1]) for p in range(8)], m)); d = [(np.linalg.norm(lab[a] - lab[b]), NAMES[a], NAMES[b]) for a in range(8) for b in range(a)]
        low = min(d); check(f'colour: bars told apart by eyes with {what}: nearest {low[1]} and {low[2]}, {low[0]:.3f}', low[0] >= .04)

def maps(part='0/1'):
    global STATES
    import importlib.util; argv, sys.argv = sys.argv, ['x']
    g = {'__file__': os.path.join(ROOT, 'tests/test_contrast.py'), '__name__': 'm'}; exec(open('tests/test_contrast.py').read().split('def measure(job):')[0], g); sys.argv = argv
    A = g['ASSETS']; STATES = g['STATES']; k, m = map(int, part.split('/'))
    pale = {tuple(int(v) for v in rgb(a) + ((rgb(b) - rgb(a)) * 72 // 256)) for a, b in ((0x664850, 0xffffff), (0xbdb5b0, 0x2f2c2a))}       # off_ink in apps/setpages.p
    def seen(lines):
        """the lines of words no sheet of glass drawn after them lies over (font 0 is a sheet, its last number its height)"""
        keep, over = [], []
        for l in reversed(lines):
            if l[3] == 0: over.append(l); continue
            if not any(x <= l[0] and l[0] + l[2] <= x + w and y <= l[1] - 6 and l[1] <= y + h for x, y, w, _, h in over): keep.append(l)
        return list(dict.fromkeys(keep[::-1]))
    def shot(n, theme, dark):
        st = [l for l in g['cmds'](STATES[n]) if not l.startswith('K 49')]
        p = subprocess.run(['build/neos-sim-words'], input=A + ('\n'.join(g['HEAD'] + [f'P 17 {theme}', f'P 0 {dark}'] + st + ['M 1000 900', 'T', 'R'] + ['T', 'R'] * 4 + ['u', 'L', 'S']) + '\n').encode(), capture_output=True)
        err = p.stderr.decode().split('\n'); raw = [tuple(map(int, l.split()[1:])) for l in err if l.startswith('w ')]; w = seen(raw)
        all_ = [tuple(map(int, l.split())) for l in err if len(l) == 25 and l[0] != 'w']; waits = [h for h in all_ if 1024 <= h[0] & 4095 < 2048]
        if (theme, dark) == (3, 0): crowd.update({(f[0], str(f[1:])): n for f in space.faults(n, raw, all_, A)})
        return w, waits, np.asarray(Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):])))
    def cap(f): return max(6, struct.unpack_from('<H', A, f + 72 * 16 + 6)[0])
    def read(w, f):
        """each line: its box, and its ratio where it is worst; None: another window is over it"""
        for line in w:
            x, y, wd, fn, col = line; h = cap(fn); ink = rgb(col); x0, y0 = max(0, x), max(0, y - h); box = f[y0:y + 1, x0:min(1920, x + wd)].astype(int)
            if box.shape[0] < 5 or box.shape[1] < 4: continue
            on = np.abs(box - ink).max(2) <= 10; worst = None; li = lum(ink)
            for s in range(0, box.shape[1], 32):
                if on[:, s:s + 32].sum() < 3: continue
                b = box[:, s:s + 32].reshape(-1, 3); far = b[np.argsort(-np.abs(lum(b) - li))[:max(4, len(b) // 4)]]
                r = float(ratio(ink, np.median(far, 0))); worst = r if worst is None else min(worst, r)
            yield line, (x0, y0, wd, h), worst
    looks = [(0, 0), (0, 1), (2, 0), (3, 0), (3, 1)]
    desk = {(t, d): set() for t, d in looks}
    jobs = [(n, 3, d) for n in STATES for d in (0, 1)] + [(n, t, d) for n in ('app drawer', 'quick settings', 'settings 4', 'files', 'calendar', 'menu 1', 'hive') for t, d in looks if t != 3]
    only = os.environ.get('MAP_ONLY'); jobs = [j for j in jobs if not only or j[0].startswith(only)]
    jobs = jobs[k::m]; firsts = [('desktop', t, d) for t, d in looks]
    def one(j):
        w, waits, f = shot(*j); return j, w, waits, f, list(read(w, f))
    total = covered = 0; weak = []; crowd.clear()
    with ThreadPoolExecutor(os.cpu_count()) as e:
        for (n, t, d), w, waits, f, rows in list(e.map(one, firsts)):
            desk[t, d] = {(l[0], l[1]) for l in w}; rows_ = [(b, r) for _, b, r in rows if r is not None and r < 4.5]; total += len(rows); weak += [(round(r, 2), n, t, d, b) for b, r in rows_]
        for (n, t, d), w, waits, f, rows in e.map(one, [j for j in jobs if j[0] != 'desktop']):
            pic = Image.fromarray(f).convert('L').convert('RGB') if os.environ.get('MAP_DUMP') else None
            for l, b, r in rows:
                if (l[0], l[1]) in desk[t, d]: continue       # the desktop's own lines were read on the desktop
                if r is None: covered += 1; continue
                total += 1; wait = any(np.abs(rgb(l[4]) - p).max() <= 2 for p in pale) or any(x - 2 <= b[0] and y - 2 <= b[1] and b[0] + b[2] <= x + w_ + 2 and b[1] + b[3] <= y + h_ + 4 for _, x, y, w_, h_ in waits)
                floor = 2.9 if wait else 4.5
                if r < floor: weak.append((round(r, 2), n, t, d, b))
                if pic: ImageDraw.Draw(pic).rectangle((b[0] - 2, b[1] - 3, b[0] + b[2] + 2, b[1] + b[3] + 4), outline=(40, 200, 90) if r >= 7 else (230, 200, 60) if r >= 4.5 else (255, 140, 40) if r >= floor else (255, 40, 40), width=2)
            if pic: pic.save(f"{os.environ['MAP_DUMP']}/{n.replace(' ', '_').replace(':', '')}-{t}-{d}.png")
    for v in sorted(weak)[:40]: print('    weak', *v)
    for (rule, where), n in sorted(crowd.items())[:40]: print('    space', n, rule, where)
    check('map: no words on other words, at the edge of a button or off its middle, no control over another, no uneven gaps', not crowd, f'{len(crowd)} places')
    check(f'map: {total:,} lines of words on {len(jobs)} pictures read at 4.5 to 1 where they are worst ({covered:,} more were under something else)', not weak and (only or total > 1000), f'{len(weak)} do not')

if __name__ == '__main__':
    a = sys.argv[1:] or ['glass', 'colour', 'map']
    if 'glass' in a: glass()
    if 'colour' in a: colour()
    if 'map' in a: maps(a[a.index('map') + 1] if a[-1] != 'map' else '0/1')
    print('all passed' if not fails else f'{fails} failed'); sys.exit(fails > 0)
