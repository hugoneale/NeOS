#!/usr/bin/env python3
"""Privacy mode (apps/priv.p, docs/PRIVACY.md), in the simulator. The leak test: the same steps are done twice with two different sets of
private content, and with privacy mode on the two pictures must be the same to the last pixel; with it off they must differ, so that
the content was really on the screen. Then the button, its list, the shortcut, "Show this window", and what stays readable.
Run: python3 tests/test_privacy.py [--built] [--only WORD]   pictures: python3 tests/test_privacy.py --built --show PREFIX"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import Sc, where, mid
import shot

if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
ONLY = sys.argv[sys.argv.index('--only') + 1] if '--only' in sys.argv else ''
SHOW = sys.argv[sys.argv.index('--show') + 1] if '--show' in sys.argv else ''
ASSETS = open('build/assets.bin', 'rb').read()
SUPER, CTRL, SHIFT = 1, 4, 8
ENTER, ESC, TAB, RIGHT = 13, 27, 9, 204
S_PRIV, ON = 5, 4096 | 1
UX_PM, UX_PMT, UX_PMSHOW, UX_PMHIDE, UX_BELL = 868, 870, 3526, 3542, 320
# two sets of private content. Each pair is as many letters on the keys as the other after `pad`, so both runs take the same time
WHO = ('Ada Lovelace', 'Bo Li')
WHAT = ('The offer is 410 thousand, tell nobody', 'Dentist')
WORD = ('Qzebra', 'Qx')

def typ(s, text, room=44):
    """types text; the rest of the time is waited, so that clocks and motion stand where they do in the other run"""
    for ch in text: s.key(ord(ch), 0, 1)
    for _ in range(room - len(text)): s.c += ['R', 'T']
    return s
Sc.pad = typ
def rest(s, n=40):
    s.c += ['T', 'R'] * n; return s
Sc.rest = rest
def put(s, path, text, size=0):
    """a file, with the folders on the way"""
    for ch in path: s.c.append(f'd {ord(ch)}')
    s.c.append('d 0'); b = text if isinstance(text, bytes) else text.encode() + b' ' * (size - len(text))
    for i in range(0, len(b), 7): s.c.append(f'a {int.from_bytes(b[i:i+7], "little")} {len(b[i:i+7])}')
    return s
Sc.put = put
def away(s): s.move(1900, 700); return s
Sc.away = away
def frames(s, built='build/neos-sim'):
    p = subprocess.run([built], input=ASSETS + ('\n'.join(shot.login() + s.c) + '\n').encode(), capture_output=True)
    if p.returncode: print(p.stderr.decode()[-400:])
    out, i, r = p.stdout, 0, []
    while i < len(out):
        q = out[i:i+24].split(b'\n', 3); w, h = map(int, q[1].split()); i += len(q[0]) + len(q[1]) + len(q[2]) + 3
        r.append((w, h, out[i:i + w*h*3])); i += w*h*3
    return r
def save(f, name):
    from PIL import Image
    Image.frombytes('RGB', f[:2], f[2]).save(name)
def differ(a, b):
    """the box of what is not the same in two pictures, or None"""
    from PIL import Image, ImageChops
    return ImageChops.difference(Image.frombytes('RGB', a[:2], a[2]), Image.frombytes('RGB', b[:2], b[2])).getbbox()

# ---------------------------------------------------------------- where private content is on the screen
LEAK = []
def leak(name, steps): LEAK.append((name, steps))
def files(s, v): return s.put('/home/neo/Documents/' + WORD[v] + '.txt', WHAT[v], 64)
def due(s, v): return s.put('/home/neo/Documents/Reminders.txt', f'0|2026-12-23|10:30|-|0|x|{WHAT[v]}\n', 90)
Sc.due = due
def clock(s, hm): s.c.append(f'C {hm} 20810'); return s
Sc.clock = clock
def raw(s, *c): s.c += c; return s
Sc.raw = raw

leak('Files: names of files', lambda s, v: files(s, v).app('files').click(238, 238).rest())
leak('Files: the name of a folder, in the path and on its tab', lambda s, v: s.put('/home/neo/Documents/' + WORD[v] + '/a.txt', 'a').app('files').click(238, 238).rest(20).key(ENTER).rest())
leak('Start: a file among the results', lambda s, v: files(s, v).key(255, 0, 14).typ('q').rest())
leak('Notes: what is written there', lambda s, v: s.app('note').pad(WHAT[v]).rest())
leak('Text editor: what is written there', lambda s, v: s.app('edit').pad(WHAT[v]).rest())
leak('Terminal: what was typed', lambda s, v: s.app('terminal').pad('echo ' + WHAT[v]).key(ENTER).rest())
leak('Calendar: an event', lambda s, v: s.app('calendar').pad(WHAT[v]).key(ENTER).rest())
leak('Calendar: an event half typed', lambda s, v: s.app('calendar').pad(WHAT[v]).rest())
leak('Reminders: a reminder', lambda s, v: s.app('reminders').pad(WHAT[v]).key(ENTER).rest())
leak('Reminders: one half typed', lambda s, v: s.app('reminders').pad(WHAT[v]).rest())
leak('Sticky Notes', lambda s, v: s.app('sticky').pad(WHAT[v]).rest())
leak('Contacts: a name half looked for', lambda s, v: s.app('contacts').pad(WHO[v]).rest())
leak('Hive: a question to VEGA', lambda s, v: s.app('vega').pad(WHAT[v]).rest())
leak('the list of what was copied', lambda s, v: s.app('calc').app('note').pad(WHAT[v]).key(97, CTRL).key(120, CTRL).key(118, SUPER).rest())
leak('the overview of windows', lambda s, v: s.app('note').pad(WHAT[v]).app('reminders').pad(WHO[v]).key(TAB, SUPER).rest())
leak('the tiles on the desktop', lambda s, v: s.app('note').pad(WHAT[v]).key(119, CTRL).app('calendar').pad(WHO[v]).key(ENTER).key(119, CTRL).key(100, SUPER).rest())
leak('the calendar on the desktop: a reminder', lambda s, v: s.clock(1028).rest(4).due(v).rest())
# copying onto a drive that cannot be written fails, and that is said behind the bell with the name of the file
leak('the bell: what a message says', lambda s, v: files(s, v).app('files').click(238, 238).rest(10).click(464, 308).key(99, CTRL).click(242, 314).rest(10).raw('J 100 50', 'J 101 1').key(118, CTRL).rest(60).key(119, CTRL).rest(10).click(*BELL).rest())
def bmp(v):
    px = [(40, 40, 220), (220, 160, 30)][v]
    return b'BM' + (54 + 32*32*3).to_bytes(4, 'little') + bytes(4) + (54).to_bytes(4, 'little') + (40).to_bytes(4, 'little') + (32).to_bytes(4, 'little') * 2 + b'\1\0\x18\0' + bytes(24) + bytes(px[(x // 8 + y // 8) % 2 ^ v] for y in range(32) for x in range(32) for _ in range(3))
leak('Photos: the pictures', lambda s, v: s.put('/home/neo/Pictures/Aa.bmp', bmp(v)).app('photos').rest(80))
leak('Photos: one picture, large', lambda s, v: s.put('/home/neo/Pictures/Aa.bmp', bmp(v)).app('photos').rest(60).key(ENTER).rest(60))

# a picture of the screen, and everything it is shown in afterwards (shell/snip.p). Shift+Print Screen takes all of it at once
def seen(s, v): return s.app('note').pad(WHAT[v]).rest(40).key(209, SHIFT).rest(16)
Sc.seen = seen
MARK, KEEP = (1575, 1028), (1700, 1028)                    # the buttons of the card in the corner, under a picture of 355 x 200
leak('the card of a screenshot', lambda s, v: s.seen(v).key(119, CTRL).rest(10))
leak('a picture kept on top', lambda s, v: s.seen(v).click(*KEEP).rest(10).key(119, CTRL).rest(20))
leak('drawing on a screenshot', lambda s, v: s.seen(v).click(*MARK).rest(20))
leak('the list of what was copied: a picture', lambda s, v: s.put('/home/neo/Pictures/Aa.bmp', bmp(v)).app('photos').rest(60).key(99, CTRL).rest(20).key(118, SUPER).rest())
# the button stays down: what is carried hangs at the pointer
def hold(s, a, b):
    s.raw(f'M {a[0]} {a[1]}', 'R', f'D {a[0]} {a[1]}', 'T', 'R')
    for i in range(1, 5): s.raw(f'M {a[0] + (b[0] - a[0]) * i // 4} {a[1] + (b[1] - a[1]) * i // 4}', 'T', 'R')
    return s
Sc.hold = hold
leak('a file carried with the mouse', lambda s, v: files(s, v).app('files').click(238, 238).rest(10).hold((600, 311), (1500, 800)).rest(10))
leak('a picture carried with the mouse', lambda s, v: s.put('/home/neo/Pictures/Aa.bmp', bmp(v)).app('photos').rest(60).hold((420, 300), (1500, 800)).rest(20))
leak('Theme Maker: the name of a theme', lambda s, v: s.app('theme maker').click(234, 267).rest(6).click(460, 214).pad(WORD[v], 10).key(ENTER).rest(20))

bad = 0
def check(ok, what):
    global bad
    print(('ok   ' if ok else 'FAIL ') + what, flush=True)
    if not ok: bad += 1
pool = ThreadPoolExecutor(os.cpu_count() or 2)
def start(on): return Sc().rest(4)
# on before the content is there, and once more switched on over it: nothing drawn earlier may stay
def one(steps, v, how):
    s = Sc().rest(4)
    if how == 'on': s.c += [f'P {S_PRIV} {ON}'] + ['T', 'R'] * 20
    else: s.c += ['T', 'R'] * 20
    steps(s, v)
    if how == 'late': s.key(112, SUPER | SHIFT)
    else: s.rest(1)
    return frames(s.away().rest(25).shot())[-1]
Sc0 = Sc().rest(4)
b = where(Sc0.c, UX_BELL)
BELL = mid(b) if b else (1590, 33)
jobs = [(n, {(v, h): pool.submit(one, f, v, h) for v in (0, 1) for h in ('off', 'on', 'late')}) for n, f in LEAK if ONLY in n]
for k, (n, j) in enumerate(jobs):
    r = {a: f.result() for a, f in j.items()}
    if SHOW: [save(r[0, h], f'{SHOW}{k}-{h}.png') for h in ('off', 'on')]
    d = {h: differ(r[0, h], r[1, h]) for h in ('off', 'on', 'late')}
    check(d['off'] is not None, f'{n}: seen with privacy mode off')
    check(d['on'] is None, f'{n}: the same picture whatever is private' + (f' (differs in {d["on"]})' if d['on'] else ''))
    check(d['late'] is None, f'{n}: and when it is switched on over it' + (f' (differs in {d["late"]})' if d['late'] else ''))
    if SHOW and (d['on'] or d['late']): [save(r[v, h], f'{SHOW}{k}-{h}{v}.png') for v in (0, 1) for h in ('on', 'late')]
# ---------------------------------------------------------------- the button, its list, one window
def there(s, no): return where(s.c, no) is not None
def press(s, no, right=False):
    q = where(s.c, no)
    if q is None: return s.raw('E 40 0 99999')
    x, y = mid(q)
    return s.raw(f'M {x} {y}', 'T', 'R', f'X {x} {y}').rest(12) if right else s.click(x, y).rest(12)
Sc.press = press
def same(a, b): return differ(a, b) is None
def last(s): return frames(Sc.shot(away(Sc.rest(copy(s), 12)).rest(30)))[-1]
def copy(s): n = Sc(); n.c = list(s.c); return n
def done(r):
    with ThreadPoolExecutor(os.cpu_count() or 2) as ex: return list(zip(ex.map(lambda c: c[0](), r), [w for _, w in r]))
def controls():
    r = []
    note = lambda: Sc().rest(4).app('note').typ('abc')
    COVER = UX_PMSHOW + 2            # Getting Started is window 1
    on = note().press(UX_PM)
    r.append((lambda: there(on, COVER), 'the button covers a window'))
    r.append((lambda: there(note().key(112, SUPER | SHIFT).rest(12), COVER), 'Super+Shift+P does the same'))
    r.append((lambda: not there(copy(on).press(UX_PM), COVER), 'a second press takes the covers off'))
    shown = copy(on).press(COVER)
    r.append((lambda: not there(shown, COVER), 'Show this window takes the cover off that window'))
    lst = copy(shown).press(UX_PM, True)
    r.append((lambda: there(lst, UX_PMT) and there(lst, UX_PMHIDE + 2), 'the right button opens the list, which names the window that is shown'))
    # a picture taken before: pressed Mark up afterwards it stays covered; and the key works while the screen stands still
    after = [Sc().rest(4).seen(v).key(112, SUPER | SHIFT).rest(12).click(*MARK).rest(20) for v in (0, 1)]
    r.append((lambda: same(*map(last, after)) and there(after[0], 3610), 'an old screenshot stays covered when it is drawn on'))
    r.append((lambda: there(note().rest(20).key(209).rest(12).key(112, SUPER | SHIFT).rest(12), COVER), 'Super+Shift+P while a screenshot is chosen: back to the desktop, covered'))
    r.append((lambda: there(lst.press(UX_PMHIDE + 2).key(ESC).rest(12), COVER), 'Cover again covers it'))
    off = copy(shown).press(UX_PM).press(UX_PM)
    r.append((lambda: there(off, COVER), 'switched off and on again, a window that was shown is covered'))
    own = copy(on).press(UX_PM, True).press(UX_PMT + 3).key(ESC).rest(12)
    r.append((lambda: not there(own, COVER), 'with "Calendar, notes and contacts" off, Notes is not covered'))
    r.append((lambda: there(copy(own).app('terminal').rest(12), UX_PMSHOW + 3), 'and the Terminal still is'))
    return r
# ---------------------------------------------------------------- the screen for a program that shows or records it (apps/share.p)
UX_SHW, UX_SHYES, UX_SHALL, UX_SHNO, UX_SHEND, UX_SHKEEP, UX_SHOPEN = 3558, 3574, 3575, 3576, 3577, 3578, 3579
def seen(s):
    """the picture the program gets from here on; 2 x 2 when it gets none"""
    return frames(away(copy(s)).raw('h 0 2').rest(30).raw('h 0 2').rest(3).raw('v'))[-1]
def close(a, b):
    """the same but for the typing bar, which blinks, and what moves in the glass"""
    return a[:2] == b[:2] and sum(abs(x - y) > 40 for x, y in zip(a[2], b[2])) < 400
def ask(v=0, more=lambda s: s): return more(files(Sc().rest(4), v).app('note').pad(WHAT[v]).app('recorder')).raw('h 3 1').rest(20)
def sharing():
    r, got = [], lambda f: f[0] > 2
    a, b = ask(0), ask(1)
    r.append((lambda: there(a, UX_SHYES) and not got(seen(a)), 'a program that asks gets nothing before the person answers'))
    yes = [copy(s).press(UX_SHYES) for s in (a, b)]; p = [seen(s) for s in yes]
    r.append((lambda: got(p[0]) and same(*p), 'with privacy mode it gets the same picture whatever is private'))
    r.append((lambda: p[0][:2] == (1280, 720), 'which is 1280 x 720 of the whole screen'))
    allp = [seen(copy(s).press(UX_SHALL)) for s in (a, b)]
    r.append((lambda: got(allp[0]) and not same(*allp), 'with "everything" it gets what is there'))
    r.append((lambda: not got(seen(copy(a).press(UX_SHNO))) and not got(seen(copy(a).key(ESC))), 'Cancel and Esc give it nothing'))
    r.append((lambda: there(copy(a).key(ENTER).rest(12), UX_SHEND), 'Enter takes the one with privacy mode'))
    r.append((lambda: not got(seen(copy(yes[0]).press(UX_SHEND))) and not got(seen(copy(yes[0]).key(ESC, SUPER).rest(4))), 'Stop and Super+Esc end it, and the last picture is gone'))
    q = copy(yes[0]).key(112, SUPER | SHIFT).rest(20)
    r.append((lambda: there(q, UX_SHKEEP) and same(*[seen(copy(s).key(112, SUPER | SHIFT).rest(20).press(UX_SHKEEP)) for s in yes]), 'privacy mode asks before it goes off, and "Keep it covered" keeps it'))
    r.append((lambda: not same(*[seen(copy(s).key(112, SUPER | SHIFT).rest(20).press(UX_SHOPEN)) for s in yes]), '"Show everything" shows everything'))
    one = [seen(x(copy(a).press(UX_SHW + 2).press(UX_SHALL))) for x in (lambda s: s, lambda s: s.app('calc'))]
    r.append((lambda: got(one[0]) and one[0][0] < 1280 and close(*one), 'one window: nothing that lies over it is in the picture'))
    r.append((lambda: not there(Sc().rest(4).app('recorder').app('note').raw('h 2 1').rest(20), UX_SHYES), 'a program behind another window cannot ask'))
    return r
if not ONLY or ONLY == 'sharing':
    for ok, what in done(sharing()): check(ok, what)
if not ONLY or ONLY == 'controls':
    for ok, what in done(controls()): check(ok, what)
print('privacy: %s' % ('%d failed' % bad if bad else 'all passed'))
sys.exit(bad != 0)
