#!/usr/bin/env python3
"""The control walk (docs/ROADMAP.md, Milestone 1): every control the shell and the apps register is pressed, and a control
that changes nothing fails. Two runs differ only in the press: one points at the control, the other also clicks it, and
the frames must differ by more than the blur's rounding (2 levels). SECOND gives a control another state to prove itself in. It also measures every live control and fails one smaller than the floor.
Run: python3 tests/test_controls.py [name ...]  (build the simulator first)"""
import io, os, subprocess, sys
import numpy as np
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import NEW, Sc

ASSETS = open('build/assets.bin', 'rb').read()
HEAD = open('tests/script_wm.txt').read().splitlines()[:13]      # setup, login, desktop
HEAD.insert(7, 'K 49 0')                                         # still wallpaper, so only the press can change a frame

def sim(cmds):
    return subprocess.run(['build/neos-sim'], input=ASSETS + ('\n'.join(HEAD + cmds) + '\n').encode(), capture_output=True)

def hits(state):
    out = sim(cmds(state) + ['R', 'L']).stderr.decode().split('\n')
    return [tuple(map(int, l.split())) for l in out if len(l) == 25]

def frames(out):
    """the pictures one after the other: width, height and pixels"""
    i = 0
    while i < len(out):
        assert out[i:i + 3] == b'P6\n', out[i:i + 20]
        w, h = map(int, out[i:i + 20].split(b'\n')[1].split()); head = 17        # sizes are four digits: 1280 0720
        yield np.frombuffer(out, np.uint8, w * h * 3, i + head); i += head + w * h * 3

def presses(state, places):
    """for each place: None if it crashed, else whether pressing there changed the frame. The simulator branches at the state,
    twice for each place (sim_linux.p "("): the pointer resting there, and the press"""
    res = []
    for at_ in range(0, len(places), 4):                 # a few at a time, or the pictures fill the memory
        some, script = places[at_:at_ + 4], []
        for x, y in some:
            to = ['R', f'M {x} {y}', 'T', 'R']; rest = ['T'] * 12 + ['R', 'T'] * 3 + ['S', ')']
            # one picture while the button is down and one after: pressing Clear on an empty calculator changes nothing but must still show the press
            script += ['('] + to + ['T', 'R', 'S'] + rest + ['('] + to + [f'D {x} {y}', 'T', 'R', 'S', f'U {x} {y}'] + rest
        p = sim(state + script)
        ends = [int(l.split()[2]) for l in p.stderr.decode().split('\n') if l.startswith('B ')]
        assert len(ends) == 2 * len(some), p.stderr[-300:]
        if any(ends):                                    # which picture is whose is only sure when all are there
            res += [None if ends[2 * i] or ends[2 * i + 1] else True for i in range(len(some))] if len(some) == 1 else [r for q in some for r in presses(state, [q])]
            continue
        f = frames(p.stdout)
        for _ in some:
            a, b = [next(f), next(f)], [next(f), next(f)]
            res.append(any(len(u) != len(v) or int(np.abs(u.astype(np.int16) - v).max()) > 2 for u, v in zip(a, b)))
    return res

def app(name): return Sc().app(name).t(10).c + ['T', 'R'] * 10      # the dock has drawn in to its width
def then(before, x, y): return before + ['R', f'M {x} {y}', 'T', f'D {x} {y}', 'T', f'U {x} {y}'] + ['T'] * 14 + ['T', 'R'] * 10      # a panel has slid all the way in

def hit(n): return ['R', f'h {n}', 'T', 'g 2', 'T', 'g 3'] + ['T', 'R'] * 8      # a press on a control of the window in front, by its number
TERM = app('term') + ['T', 'R'] * 4

def at(state, ident, win=0):
    """the middle of control `ident` of window `win` (-1: any window), as it is drawn after `state`"""
    for k, x, y, w, h in reversed(hits(state)):
        if k & 4095 == ident and win in (-1, k >> 12):
            return x + w // 2, y + h // 2
    raise SystemExit(f'control {win}:{ident} is not on the screen')

class go:
    """press controls by their numbers, one after the other: an int is a shell control, (win, id) one of a window, [x, y] a place.
    Worked out when it is first needed (cmds), because finding a control means drawing the screen it is on"""
    def __init__(self, state, *path): self.state, self.path, self.done = state, path, None
    def get(self):
        if self.done is None:
            state = cmds(self.state)
            for p in self.path:
                state = then(state, *(p if isinstance(p, list) else at(state, *((p,) if isinstance(p, int) else p[::-1]))))
            self.done = state
        return self.done
def cmds(state): return state.get() if isinstance(state, go) else state

# numbers of the shell's controls (shell/ux.p, shell/desk.p)
SEARCH, CLOCK, MENU, HIVE, CTL, PANELB, TAB = 2, 26, 30, 200, 223, 106, 280      # 106: VEGA in the dock
def find(t): return go([], SEARCH).get() + [l for c in t for l in ('K %d 0' % ord(c), 'T', 'R')] + ['T', 'R'] * 4
SYSTEM = 280 + 5      # the group System at the left of All apps: with every app of the image in it, All apps has more than one page
STATES = {
    'desktop': [],
    'app drawer': go([], SEARCH), 'drawer: system': go([], SEARCH, 383, TAB + 5), 'drawer: all apps': go([], SEARCH, 383), 'drawer: change the tiles': go([], SEARCH, 2280),
    'search: dark': find('dark'), 'search: lava': find('lava'), 'search: c': find('c'),
    'quick settings': go([], CTL), 'system resources': go([], SEARCH, 383, SYSTEM, 2048 + 11), 'resources: processor': go([], SEARCH, 383, SYSTEM, 2048 + 11, (2, 11)),
    'hive': go([], HIVE), 'hive: agent': go([], HIVE, (2, 42)), 'vega': go([], SEARCH, 383, SYSTEM, 2048 + 6), 'jepa and kernel': go([], SEARCH, 383, SYSTEM, 2048 + 12), 'devices': go([], SEARCH, 383, SYSTEM, 2048 + 13),
    # made-up devices (V, sim/sim_linux.p): one paired and one found, one paired and open, six digits to compare, a look on offer
    'devices: found': go(['V 6 1', 'V 100 1', 'V 2 2', 'V 9 87', 'V 101 1'], SEARCH, 383, SYSTEM, 2048 + 13), 'devices: one': go(['V 6 1', 'V 100 1'], SEARCH, 383, SYSTEM, 2048 + 13, (2, 20)),
    'devices: compare': ['V 6 1', 'V 100 1', 'V 2 3', 'V 3 4217', 'V 9 60'] + ['T', 'R'] * 16, 'devices: offer': ['V 6 1', 'V 100 1', 'V 102 1'] + ['T', 'R'] * 16,
    'personalise': go([], SEARCH, 383, SYSTEM, 2048 + 14),
    'menu 1': go([], MENU + 1), 'menu 2': go([], MENU + 2), 'menu 3': go([], MENU + 3), 'menu 4': go([], MENU + 4), 'menu 5': go([], MENU + 5), 'power menu': go([], MENU + 6), 'messages': go([], 320), 'messages: some': go(['V 6 1', 'V 100 1', 'V 102 1'], 320),
    'volume': go(['Y 21 1', 'T', 'R'], 340),       # with a sound card
    'files': app('files'), 'editor': app('edit'), 'calculator': app('calc'), 'task manager': app('task'),
    'terminal': app('term'), 'terminal: split': TERM + hit(11), 'terminal: styles': TERM + hit(3196), 'terminal: colours': TERM + hit(3196) + hit(34) + hit(50), 'images': app('images'),
    'notes': Sc().app('notes').t(10).typ('Shopping').key(13).typ('Milk, eggs and bread').t(4).c,
    'audio mixer': app('audio'), 'disk utility': app('disk'),
    'calendar': Sc().app('calen').t(10).typ('Dentist at ten').key(13).typ('Call').t(4).c,
    'studio': app('studio'), 'studio: changes': then(app('studio'), 340, 182), 'studio: functions': then(app('studio'), 447, 182),
    'studio: scoreboard': then(app('studio'), 556, 182), 'studio: history': then(app('studio'), 663, 182),
}
# the Tablet (shell/tablet.p): an app, the page of every app, a side to fill, two side by side, the keyboard
TABLET = ['K 32 1', 'T', 'R', 'K 50 0'] + ['T', 'R'] * 16
STATES.update({'tablet': go(TABLET, 101), 'tablet: home': go(TABLET, 900), 'tablet: a side': go(TABLET, 251), 'tablet: two': go(TABLET, 251, 101),
               'tablet: keyboard': go(TABLET, 901), 'tablet: search': go(TABLET, 900, 902)})
# the editor (shell/edit.p): the pencil (UX_LTON), its tools and the card (UX_EY + n); what is pressed on the desktop is chosen
EDIT, TOOL = go([], 879), 3680
STATES.update({'edit': EDIT, 'edit: everything': go(EDIT, TOOL + 7), 'edit: everything, violet': go(EDIT, TOOL + 7, TOOL + 28), 'edit: dock': go(EDIT, [950, 1040]), 'edit: dock, dark blue': go(EDIT, [950, 1040], TOOL + 7, TOOL + 26),
               'edit: a colour of your own': go(EDIT, [950, 1040], TOOL + 7, TOOL + 30), 'edit: window': go(EDIT, [1000, 345]), 'edit: window, green': go(EDIT, [1000, 345], TOOL + 7, TOOL + 27),
               'edit: windows, charcoal': go(EDIT, [1000, 345], TOOL + 7, TOOL + 18, TOOL + 25), 'edit: bars, red': go(EDIT, [950, 1040], TOOL + 7, TOOL + 18, TOOL + 29),
               'edit: part': go(EDIT, [1490, 34]), 'edit: menu': go(EDIT, TOOL + 7, MENU + 2), 'edit: larger text': go(EDIT, TOOL + 10, TOOL + 36 + 9 * 4 + 1)})
# Program Check with a Windows program written here (tests/pemake.py), put into a file byte by byte and opened from the drawer
sys.path.insert(0, os.path.join(ROOT, 'tests'))
from pemake import build
PROG = Sc().app('term').t(8).typ('echo x > setup.exe', 1).key(13, 0, 3)
PROG.c += [f'W {NEW} 256'] + [f'W {NEW} {x}' for x in build(64, sub=2, imports=[('KERNEL32.dll', ['CreateFileW', 'ExitProcess']), ('WININET.dll', ['InternetOpenUrlA'])], code_flags=0xe0000020)]
STATES['program check'] = PROG.click(1110, 126).t(12).app('setup.exe').t(30).key(27, 0, 12).c       # the Terminal is closed first
TOOL = Sc().app('term').t(8).typ('echo x > tool.exe', 1).key(13, 0, 3)
TOOL.c += [f'W {NEW} 256'] + [f'W {NEW} {x}' for x in build(64, sub=3, imports=[('KERNEL32.dll', ['CreateFileW', 'ExitProcess'])])]
STATES['program check: allow'] = TOOL.click(1110, 126).t(12).app('tool.exe').t(30).key(27, 0, 12).click(578, 306).t(6).c      # what the user lets it have
STATES['program check: none'] = app('program check')
# Settings: every category, and the pages where something works (their numbers: build/setmap.p). A setting that waits is no control
def setting(place, *more): return app('sett') + [f'o {place}'] + list(more) + ['T', 'R'] * 3
SET = {l.split()[1]: int(l.split()[2]) for l in open('build/setmap.p') if l[:7] in ('const S', )}
SETPAGES = ('DISPLAY', 'SOUND', 'NOTICES', 'POWER', 'STORAGE', 'ABOUT', 'COLOURS', 'LOCKSCREEN', 'MOTION', 'ASSISTANT', 'CREW', 'INSTALLED', 'YOU', 'SIGNIN',
            'DRIVEKEY', 'ONLINE', 'CLOCK', 'VISION', 'CALM', 'WRONGPW', 'TRACES', 'UPDATE')
for i in range(SET['SM_CATS']): STATES[f'settings {i}'] = setting(i)
for w in SETPAGES: STATES['settings: ' + w.lower()] = setting(SET['SP_' + w])
# the pages behind a button: from which page, and the button
for w, page, b in (('password', 'SIGNIN', 84), ('drive password', 'DRIVEKEY', 85), ('recovery key', 'DRIVEKEY', 86), ('erase', 'WRONGPW', 88), ('app list', 'INSTALLED', 89)):
    STATES['settings: ' + w] = go(setting(SET['SP_' + page]), (2, b))
STATES['settings: search'] = Sc().app('sett').t(10).typ('dark').t(6).c

# a screenshot: choosing, its card, drawing on it, and kept on top (shell/snip.p)
SHOT = app('calc') + ['K 209 0', 'T', 'R']
def taken(*presses):
    s = SHOT + ['M 200 200', 'T', 'R', 'D 200 200', 'T', 'M 300 300', 'T', 'M 700 500', 'T', 'R', 'U 700 500'] + ['T', 'R'] * 10
    return go(s, *presses)
STATES.update({'screenshot': SHOT, 'screenshot: card': taken(), 'screenshot: mark up': taken(3631), 'screenshot: on top': taken(3632)})
# leaving the machine shows nothing in the simulator: the host acts on it (tests/test_os.py restarts for real)
HOST_ACTS = set()
MIN_W, MIN_H = 32, 32     # the floor in docs/ROADMAP.md

# states where a control that rightly changes nothing at first (the page that is open, clear on an empty calculator) has work to do
SECOND = {'terminal: styles': [TERM + hit(3196) + hit(34)], 
    'personalise': [go(STATES['personalise'], (2, 12)), go(STATES['personalise'], (2, 21))],  # another theme chosen
    'resources: processor': [STATES['system resources']], 'system resources': [STATES['resources: processor']],
    'drawer: system': [STATES['app drawer']], 'drawer: a to z': [STATES['drawer: system']], 'app drawer': [STATES['drawer: system']],
    'files': [then(app('files'), 256, 231), then(app('files'), 700, 312)],                                      # another folder open
    'editor': [Sc().app('edit').t(10).typ('some words').key(13).typ('and more').t(4).c],
    'calculator': [then(app('calc'), 223, 401), Sc().app('calc').t(10).typ('7+2').t(4).c],
    'notes': [Sc().app('notes').t(10).typ('First').key(110, 4).typ('Second').t(4).c],
    'calendar': [Sc().app('calen').t(10).key(201).key(201).t(4).c],
    'studio': [STATES['studio: changes'], then(app('studio'), 549, 376)], 'studio: changes': [STATES['studio']],
    'studio: functions': [STATES['studio'], then(STATES['studio: functions'], 236, 269)],
    'studio: scoreboard': [STATES['studio']], 'studio: history': [STATES['studio'], then(STATES['studio: history'], 400, 263)],
    'task manager': [then(app('task'), 390, 170), then(app('task'), 300, 256)],     # another tab, a task chosen
}
SECOND['program check'] = [go(STATES['program check'], (3, 11))]                            # the second tab open
SECOND['screenshot'] = [go(SHOT, 3601)]                                                     # Freehand chosen
SECOND['screenshot: mark up'] = [taken(3631, 3612, 3621)]                                   # another tool, another colour
for w in STATES:
    if w[:8] == 'settings': SECOND[w] = [STATES['settings 0' if w != 'settings 0' else 'settings 13']]
def other(w, *cells): SECOND['settings: ' + w].append(setting(SET['SP_' + w.upper()], *cells))
SECOND['settings 4'] += [setting(4, 'P 17 2')]                                                          # another theme
other('colours', 'P 0 1', 'P 1 3', 'P 19 0')
other('colours', 'P 0 0', 'P 19 1')
other('wrongpw', 'P 7 2')
other('display', 'P 18 2')
# nothing to change by design: the text of the terminal
NO_CHANGE = {('vega', 1), ('hive', 1), ('hive: agent', 1), ('devices: one', 31), ('terminal', 1)} | {('settings: online', i) for i in range(101, 105)}      # the plain simulator has no online AI service: tests/test_bridge_ui.py

def top(rows, px, py):
    return [k for k, x, y, w, h in rows if x <= px < x + w and y <= py < y + h][-1]

def dim(ident):
    """a cover that says why, or a number the walk leaves alone; the screenshot tool's own are pressed (UX_SNB to UX_SNF, shell/snip.p), and so are the editor's (UX_EY)"""
    return ident >= 1024 and not 3600 <= ident < 3660 and not 3680 <= ident < 3800

def walk(name):
    state, bad, small, n, todo = cmds(STATES[name]), [], [], 0, []
    rows = hits(state)
    for k, x, y, w, h in rows:
        if name != 'desktop' and (k, x, y, w, h) in BASE:
            continue                                  # the bars are pressed once, from the bare desktop
        ident = k & 4095
        if ident == 999 or dim(ident):
            continue                                  # panel backgrounds, and dimmed controls that say why
        if name[:8] == 'settings' and name != 'settings 0' and k >> 12 == 2 and ident < 17:
            continue                                  # the list at the left is pressed once, from the categories
        n += 1
        text_row = (name, ident >= 100) == ('notes', True) or name in ('editor', 'studio: functions') and ident >= 200     # a line of the text field, not a button
        if name[:8] == 'terminal' and ident in (1, 2):
            continue                                  # a terminal's own page, and the ground of the page of styles
        if (w < MIN_W or h < MIN_H) and not text_row:
            small.append((k >> 12, ident, w, h))
        cx, cy = x + w // 2, y + h // 2
        if (name, ident) in NO_CHANGE or dim(top(rows, cx, cy) & 4095):
            continue                                  # a dimmed cover lies over it
        todo.append(((k, x, y, w, h), (cx, cy)))
    dead = []
    for (row, _), ok in zip(todo, presses(state, [at_ for _, at_ in todo])):
        if ok is None: bad.append((row[0] >> 12, row[0] & 4095, *row[1:], 'crash'))
        elif not ok: dead.append(row)
    for other in SECOND.get(name, []) if dead else []:
        other = cmds(other); there = {r[0]: r for r in hits(other)}
        again = [r for r in dead if r[0] in there]
        spots = [(x + w // 2, y + h // 2) for _, x, y, w, h in (there[r[0]] for r in again)]
        for row, ok in zip(again, presses(other, spots)):
            if ok is None: bad.append((row[0] >> 12, row[0] & 4095, *row[1:], 'crash'))
            if ok is not False: dead.remove(row)
    bad += [(row[0] >> 12, row[0] & 4095, *row[1:], 'nothing changed') for row in dead]
    return name, n if rows else -1, bad, small

BASE = set(hits([]))
names = sys.argv[1:] or list(STATES)
fails = 0
with ThreadPoolExecutor(os.cpu_count()) as pool:
    for name, n, bad, small in pool.map(walk, names):
        ok = n >= 0 and not bad and not small             # -1: not even the bars, so nothing was drawn
        fails += not ok
        print('%s %s: %d controls' % ('PASS' if ok else 'FAIL', name, n), flush=True)
        for b in bad: print('     dead: window %d id %d at %d,%d %dx%d (%s)' % b)
        for s in small: print('     small: window %d id %d is %dx%d' % s)

# sliders follow the pointer while the button is down, also when it leaves the track, and stay where it let go
def drag(name, ident, win):
    state = cmds(STATES[name]); x, y = at(state, ident, win)
    seen = []
    for go_on in ([], [f'M {x + 60} {y + 90}', 'T', 'R'], [f'M {x + 60} {y + 90}', 'T', f'M {x - 90} {y + 90}', f'U {x - 90} {y + 90}', f'M {x} {y}'] + ['T', 'R'] * 6):
        p = sim(state + ['R', f'M {x} {y}', 'T', f'D {x} {y}', 'T', 'R'] + go_on + ['S'])
        img = np.asarray(Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):]))).astype(int)[y - 2:y + 3, :].sum((0, 2))
        seen.append(img)
    return all(np.abs(a - b)[x - 100:x + 70].max() > 200 for a, b in zip(seen, seen[1:]))
if not sys.argv[1:]:
    for name, ident, win in (('volume', 341, 0), ('quick settings', 20, 2), ('audio mixer drag', 1, 2), ('personalise', 40, 2)):
        if name == 'audio mixer drag': STATES[name] = ['Y 21 1'] + app('audio')
        ok = drag(name, ident, win); fails += not ok
        print('%s %s: the slider follows the pointer' % ('PASS' if ok else 'FAIL', name.replace(' drag', '')), flush=True)
print('controls: all passed' if not fails else f'controls: {fails} states failed')
sys.exit(1 if fails else 0)
