#!/usr/bin/env python3
"""NeoMedia, the shell of the mode Films and music (pkg/modemedia, media/medlib.p, docs/MEDIA.md), in the simulator, with a small library of
films, a show and songs that is made for the test (tests/medialib.py).
  the pages      Tab goes through them, every control is on the screen in both sizes, Esc goes back to where one was
  a film         plays, rests, jumps, shows the words of the file beside it, its chapters, and goes on later where it was left
  a show         the next episode comes by itself, and not when one says stop; seen or not
  music          an album plays one song after the other, in any order, again; the page of the song rests after a minute
  behind         in another mode the song goes on and the film waits
  search         a film, a show, songs by name and by who made them
  kept           how far everything is, as text in Documents/Media, and what was chosen, after the shell was unloaded
  folders        one is taken into the library and left out again
  nothing there  says what to do
Run: tests/test_neomedia.py [--built] [words of a check ...]   (ffmpeg, numpy and Pillow needed; about a minute)"""
import os, re, subprocess, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path[:0] = ['tools', 'tests']
import shot, medialib
if '--built' not in sys.argv and subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode: sys.exit('the simulator did not build')
DATA = open('build/assets.bin', 'rb').read()
LEFT, RIGHT, UP, DOWN, ENTER, ESC, TAB, SPACE = 200, 201, 202, 203, 13, 27, 9, 32
X, Y, L1, R1 = 232, 233, 234, 235
def T(n=3): return ['T', 'R'] * n
def key(c, n=2, m=0): return [f'K {c} {m}'] + T(n)
def typ(s): return sum((key(ord(c), 1) for c in s), [])
def click(x, y, n=3): return [f'M {x} {y}', 'R', f'D {x} {y}', 'R', f'U {x} {y}'] + T(n)
def mode(n): return [f'K 32 1'] + T(2) + key(49 + {0: 0, 1: 4, 2: 2, 3: 3}[n], 16)      # the order of the list (mds_at in shell/mode.p)
SMALL = ['P 18 3'] + T(6)
GO = mode(2) + T(50)                     # the library is read a little in every turn
consts = {k: int(v) for f in ('pkg/modemedia/a_state.p', 'media/filmplay.p') for k, v in re.findall(r'^const (\w+) (\d+)', open(f).read(), re.M)}
strings = [l.split('|')[0] for l in open('pkg/modemedia/strings.txt')]

WIN = 2                                  # the first window is Getting Started
class See:
    """a cell of the window, or a file, and what is asked of it"""
    def __init__(s, steps, name, want): s.steps, s.name, s.want = steps, name, want
def cell(name, want): return [See([f'N {WIN * 128 + consts[name]}'], name, want if callable(want) else lambda v: v == want)]
page = lambda p: cell('MDM_PAGE', consts['MDM_P_' + p])
def mode_is(m): return [f'E 39 10 {m}']
def text(path, want): return [See([f'd {b}' for b in path.encode()] + ['d 0', 'X 0'], path, want)]
def boxes(want): return [See([f'N {WIN * 128}', 'L'], 'controls', want)]

jobs = []
def case(name, steps, pre='lib'): jobs.append((name, steps, pre))

def run(pre, cases):
    """every case is a branch of one simulator that has the library already: (name, ok, why)"""
    lines = shot.login() + ['C 2130 20819'] + (LIB if pre != 'empty' else [])
    if pre == 'small': lines += SMALL
    lines += ['(', ')']                  # what was said up to here belongs to no case
    for _, steps, _ in cases:
        lines.append('(')
        for s in steps: lines += s.steps if isinstance(s, See) else [s]
        lines.append(')')
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(lines) + '\n').encode(), capture_output=True)
    err = p.stderr.decode(errors='replace')
    parts = re.split(r'^B \d{4} (\d{4})\n', err, flags=re.M)
    out = []
    for i, (name, steps, _) in enumerate(cases, 1):
        if i * 2 + 1 >= len(parts): out.append((name, False, 'the simulator ended before it: ' + err[-200:])); continue
        seen, status = parts[i * 2], int(parts[i * 2 + 1])
        see = [s for s in steps if isinstance(s, See)]
        # what this branch said, in order: one answer for each thing that was asked. The library's own lines come before the first branch
        ans = []
        for m in re.finditer(r'^(?:A (\d+)|X \d+ \d+\n(.*?)X end|((?:\d+ +\d+ +\d+ +\d+ +\d+ *\n)+))', seen, re.M | re.S):
            if m[1] is not None: ans.append(('A', int(m[1])))
            elif m[2] is not None: ans.append(('X', m[2]))
            else: ans.append(('L', {int(l.split()[0]) & 4095: tuple(map(int, l.split()[1:])) for l in m[3].split('\n') if l and int(l.split()[0]) >> 12 == WIN}))
        why = 'ended with %d' % status if status else ''
        at = 0
        for t in see:
            if why: break
            k = 'L' if t.steps[-1] == 'L' else 'X' if len(t.steps) > 1 else 'A'
            if k != 'A': at += 1             # the number of the file, said by d 0, or what stands between two lists of controls
            if at < len(ans) and ans[at][0] == k: v = ans[at][1]; at += 1
            elif k == 'L': v = {}            # no control at all: nothing was said
            else: why = 'no answer for ' + t.name; break
            if t.want:
                r = t.want(v)
                if r is False or isinstance(r, str): why = '%s is %s' % (t.name, r if isinstance(r, str) else repr(v)[:300])
        out.append((name, not why, why))
    return out

def has(*need):
    """the controls are there, and all of them are on the screen"""
    def f(b, w=1920, h=1080):
        bad = {k: v for k, v in b.items() if v[0] < 0 or v[1] < 0 or v[0] + v[2] > w or v[1] + v[3] > h}
        return 'outside the screen %s, missing %s' % (bad, set(need) - set(b)) if bad or set(need) - set(b) else True
    return f
def has_small(*need): return lambda b: has(*need)(b, 1280, 720)
BAR = [10, 11, 12, 13, 14, 15]

# ---------------------------------------------------------------- pages
case('Tab goes through the pages', GO + page('HOME') + key(TAB) + page('FILMS') + key(TAB) + page('SHOWS') + key(TAB) + page('MUSIC') + key(TAB) + page('SET') + key(TAB) + page('HOME') + mode_is(2))
case('L and R of a controller go through them too', GO + key(R1) + page('FILMS') + key(L1) * 2 + page('SET'))
for pre, h in (('lib', has), ('small', has_small)):
    at = '1920 by 1080' if pre == 'lib' else '1280 by 720'
    case('home: every control is there and on the screen, ' + at, GO + cell('MDM_LN', 6) + boxes(h(*BAR, *range(100, 106))), pre)
    case('films, ' + at, GO + key(TAB) + cell('MDM_LN', 3) + boxes(h(*BAR, 20, 21, 22, 23, 100, 101, 102)), pre)
    case('shows, ' + at, GO + key(TAB) * 2 + cell('MDM_LN', 1) + boxes(h(*BAR, 100)), pre)
    case('music, ' + at, GO + key(TAB) * 3 + cell('MDM_LN', 2) + boxes(h(*BAR, 20, 21, 22, 23, 24, 100, 101)), pre)
    case('songs, ' + at, GO + key(TAB) * 3 + key(UP) + key(RIGHT) + key(ENTER, 30) + cell('MDM_TAB', 1) + cell('MDM_LN', 10) + boxes(h(*BAR, *range(100, 109))), pre)
    case('settings, ' + at, GO + key(TAB) * 4 + boxes(h(*BAR, 60, 61, 64, 65, 66, 67, 200, 201, 202, 203, 204, 205)), pre)
    case('the page of a film, ' + at, GO + key(TAB) + key(RIGHT) + key(ENTER, 8) + page('FILM') + cell('MDM_CHN', 5) + boxes(h(*BAR, 31, 32, 33, 310, 311, 312, 313, 314)), pre)
    case('the page of a show, ' + at, GO + key(TAB) * 2 + key(ENTER, 8) + page('SHOW') + cell('MDM_LN', 3) + boxes(h(*BAR, 34, 40, 41, 100, 101, 102)), pre)
    case('an album, ' + at, GO + key(TAB) * 3 + key(ENTER, 8) + page('SONGS') + cell('MDM_LN', 4) + boxes(h(*BAR, 35, 36, 100, 101, 102, 103)), pre)
case('Esc comes back to the card one was on', GO + key(TAB) + key(RIGHT) * 2 + cell('MDM_FOC', 102) + key(ENTER, 8) + page('FILM') + key(ESC) + page('FILMS') + cell('MDM_FOC', 102) + key(ESC) + page('HOME'))
case('the arrow keys go down the songs, the list follows, and up again', GO + key(TAB) * 3 + key(UP) + key(RIGHT) + key(ENTER, 30) + key(DOWN) * 12 + cell('MDM_FOC', lambda v: v >= 107) + cell('MDM_TOP', 1) + key(UP) * 9 + cell('MDM_TOP', 0) + cell('MDM_FOC', 100), 'small')
case('held down right after the page was opened', GO + key(TAB) * 3 + key(UP) + key(RIGHT) + key(ENTER) + key(DOWN, 1) * 12 + cell('MDM_FOC', lambda v: v >= 108), 'small')
case('a press with the pointer opens a film', GO + key(TAB) + click(300, 400, 8) + page('FILM'))

# ---------------------------------------------------------------- films
FILM = GO + key(TAB) + key(ENTER, 8)            # The Glass Harbour: a picture every four seconds, words beside it, five chapters
PLAY = FILM + key(ENTER, 10)
PLAYS = cell('FLM_ST', 1)
case('a film plays, with the words beside it and its chapters', PLAY + page('WATCH') + PLAYS + cell('MDM_SN', 360) + cell('MDM_CHN', 5) + cell('MDM_SC', 1) + boxes(has(51, 52, 53, 55, 56, 59, 300, 301)))
case('the space bar rests it and goes on', PLAY + key(SPACE) + cell('FLM_ST', 2) + key(SPACE) + PLAYS)
case('its controls go after a while, and the next key brings them back', PLAY + T(150) + boxes(lambda b: 52 not in b) + cell('MDM_BARE', 1) + key(DOWN) + boxes(has(52, 300)) + cell('MDM_BARE', 0))
case('left and right jump ten seconds with the controls away', PLAY + T(150) + key(RIGHT) + cell('FLM_POS', lambda v: 12000 <= v < 24000))
case('the bar takes the arrow keys, and a press on it goes there', PLAY + key(UP) + cell('MDM_FOC', 300) + key(RIGHT) * 6 + cell('FLM_POS', lambda v: 40000 <= v < 75000) + click(960, 927) + cell('FLM_POS', lambda v: 2700000 < v < 3400000))
case('a chapter from the quick menu', PLAY + key(X) + cell('MDM_MENU', 1) + cell('MDM_FOC', 80) + boxes(has(80, 81, 82, 90, 91, 92, 93, 94)) + key(DOWN) * 4 + cell('MDM_FOC', 91) + key(ENTER, 4)
     + cell('FLM_POS', lambda v: 1095000 < v < 1112000) + cell('MDM_MENU', 0))
case('a chapter from the page of the film', FILM + key(DOWN) + key(RIGHT) + key(ENTER, 10) + page('WATCH') + cell('FLM_POS', lambda v: v > 1000000))
case('S turns the words off, and that is kept', PLAY + key(ord('s')) + cell('MDM_SUBS', 0) + cell('MDM_SC', 0) + T(40) + text('/home/neo/Documents/Media/settings.txt', lambda s: s.split('\n')[1] == '0'))
case('plus and minus change the sound', PLAY + key(ord('-')) * 2 + cell('FLM_VOL', 70) + key(ord('+')) + cell('FLM_VOL', 75))
LEFT_AT = PLAY + key(UP) + key(RIGHT) * 9 + key(ESC, 6)
case('left half way it goes on from there', LEFT_AT + page('FILM') + cell('FLM_ST', 0) + cell('MDM_FOC', 30) + text('/home/neo/Documents/Media/watched.txt', lambda s: bool(re.search(r'^[6-9]\d\|6120\|0\|\d{4}-\d\d-\d\d \d\d:\d\d\|0\|/home/neo/Videos/The Glass Harbour \(2021\)\.mp4$', s, re.M)) or s)
     + key(ENTER, 6) + PLAYS + cell('FLM_POS', lambda v: 60000 < v < 105000))
case('and it stands first on the first page', LEFT_AT + key(ESC) * 2 + page('HOME') + T(4) + key(ENTER, 8) + page('WATCH') + cell('FLM_POS', lambda v: v > 60000))
case('from the start, when one wants', LEFT_AT + key(RIGHT) + key(ENTER, 6) + cell('FLM_POS', lambda v: v < 8000))
case('a film seen to its end counts as seen', PLAY + click(1719, 927, 4) + T(140) + page('FILM') + text('/home/neo/Documents/Media/watched.txt', lambda s: '0|6120|1|' in s or s) + key(ESC) + key(UP) + key(RIGHT) + key(ENTER) + cell('MDM_FILT', 1) + cell('MDM_LN', 2))
case('kept for later, and taken out again', FILM + key(RIGHT) + key(ENTER) + key(ESC) + key(UP) + key(RIGHT) * 3 + key(ENTER) + cell('MDM_FILT', 3) + cell('MDM_LN', 1) + key(DOWN) + key(ENTER, 6) + key(RIGHT) + key(ENTER) + key(ESC) + cell('MDM_LN', 0))
case('a film waits while another mode is in front', PLAY + mode(0) + mode_is(0) + cell('FLM_ST', 2) + mode(2) + page('WATCH') + cell('FLM_ST', 2) + key(SPACE) + PLAYS)
case('the sleep timer stops it at the end of a quarter of an hour', PLAY + key(X) + key(DOWN) + key(ENTER) + cell('MDM_SLEEP', 1) + key(ENTER) + cell('MDM_SLEEP', 15) + key(ENTER) * 2 + cell('MDM_SLEEP', 60) + key(ENTER) + cell('MDM_SLEEP', 0))

# ---------------------------------------------------------------- a show
SHOW = GO + key(TAB) * 2 + key(ENTER, 8)
EP = SHOW + key(ENTER, 10)
ATEND = click(1719, 927, 4) + T(70)
case('its first episode plays, and the one after it comes by itself', EP + PLAYS + ATEND + cell('FLM_ST', 3) + cell('MDM_NEXT', lambda v: v > 0) + boxes(has(57, 58)) + T(320) + PLAYS + cell('MDM_NEXT', 0) + cell('FLM_POS', lambda v: v < 60000)
     + key(ESC, 6) + text('/home/neo/Documents/Media/watched.txt', lambda s: '|1|' in [l for l in s.split('\n') if 'S01E01' in l][0] or s))
case('Enter brings it at once', EP + ATEND + key(ENTER, 6) + PLAYS + cell('MDM_NEXT', 0) + page('WATCH'))
case('and Esc ends it there', EP + ATEND + key(ESC, 6) + page('SHOW') + cell('FLM_ST', 0) + T(320) + cell('FLM_ST', 0))
case('the next and the one before, with the buttons', EP + key(R1, 6) + PLAYS + key(L1, 6) + PLAYS + page('WATCH'))
case('the second series', SHOW + key(DOWN) + key(RIGHT) + key(ENTER) + cell('MDM_SEAS', 2) + cell('MDM_LN', 4))
case('X marks an episode as seen, and Play goes on after it', SHOW + key(DOWN) * 2 + cell('MDM_FOC', 100) + key(X) + key(UP) * 2 + cell('MDM_FOC', 34) + key(ENTER, 8) + PLAYS + key(ESC, 4) + text('/home/neo/Documents/Media/watched.txt', lambda s: 'S01E01' in s))

# ---------------------------------------------------------------- music
ALBUM = GO + key(TAB) * 3 + key(ENTER, 8)
SONG = ALBUM + key(ENTER, 10)
SONGS = cell('MDM_SST', 1)
case('an album plays, and its page says so', SONG + SONGS + cell('MDM_SQN', 4) + cell('MDM_SQ', 0) + T(40) + cell('MDM_SPOS', lambda v: v > 22050) + boxes(has(16, 17)))
case('the space bar rests the song and goes on', SONG + key(SPACE) + cell('MDM_SST', 2) + key(SPACE) + SONGS)
NOW = SONG + key(DOWN) * 2 + cell('MDM_FOC', 16) + key(ENTER, 6) + page('NOW')
case('the page of the song, with every button', NOW + boxes(has(70, 71, 72, 73, 74, 75, 76, 200, 201, 202, 300, 301)))
case('the next one, and back to the start of this one', NOW + key(RIGHT) + key(ENTER, 6) + cell('MDM_SQ', 1) + SONGS + T(110) + key(LEFT) * 2 + cell('MDM_FOC', 71) + key(ENTER, 4) + cell('MDM_SQ', 1) + cell('MDM_SPOS', lambda v: v < 22050) + key(ENTER, 4) + cell('MDM_SQ', 0))
case('a song that waits is played when it is pressed', NOW + key(DOWN) * 2 + cell('MDM_FOC', 201) + key(ENTER, 6) + cell('MDM_SQ', 2) + SONGS)
case('the song after it comes by itself', NOW + key(UP) + cell('MDM_FOC', 300) + key(RIGHT, 1) * 16 + T(700) + cell('MDM_SQ', 1) + SONGS)
case('loved, and then it stands under Loved', NOW + key(X) + key(TAB) * 1 + GO[:0] + click(443 + 75, 34) * 0 + key(ESC) * 0 + key(TAB) * 2 + cell('MDM_PAGE', lambda v: v < 5) + text('/home/neo/Documents/Media/watched.txt', lambda s: bool(re.search(r'\|1\|/home/neo/Music/Glass Songs/01', s)) or s))
case('in any order every song of the album is still there once', ALBUM + key(RIGHT) + key(ENTER, 8) + cell('MDM_SHUF', 1) + SONGS + cell('MDM_SQN', 4) + cell('MDM_SQ', 0))
case('the page rests after a minute, and a key wakes it', NOW + T(1830) + cell('MDM_QUIET', 1) + boxes(lambda b: 72 not in b and 10 not in b) + key(UP) + cell('MDM_QUIET', 0) + boxes(has(72, 10)))
case('the song goes on behind another mode', SONG + mode(0) + mode_is(0) + T(60) + cell('MDM_SPOS', lambda v: v > 60000) + SONGS)
case('a film ends the song', SONG + key(ESC) * 2 + key(TAB) + key(ENTER, 8) + key(ENTER, 8) + page('WATCH') + cell('MDM_SST', 0) + PLAYS)

NEW = '/home/neo/Videos/Low Water (2020).mp4'
case('a film that came while the desktop was in front is there when one comes back', GO + key(TAB) + cell('MDM_LN', 3) + mode(0) + [f'd {b}' for b in NEW.encode()] + [See(['d 0'], 'the file', None)] + ['a 0 7'] + mode(2) + T(50) + cell('MDM_LN', 4))

# ---------------------------------------------------------------- search, folders, kept, nothing
case('letters search: the show, a film and a band have these', GO + typ('har') + page('FIND') + cell('MDM_LN', 6) + key(ENTER) + key(ENTER, 8) + page('SHOW') + key(ESC) + page('FIND') + key(ESC) + page('HOME'))
case('a song by its name', GO + typ('silver') + cell('MDM_LN', 1) + key(ENTER) + key(ENTER, 8) + SONGS + cell('MDM_SQN', 6) + cell('MDM_SQ', 5))
case('nothing has these letters', GO + typ('qqq') + cell('MDM_LN', 0) + key(ESC) * 2 + page('HOME'))
FOLD = GO + key(TAB) * 4 + cell('MDM_FOC', 200) + key(RIGHT) * 5 + cell('MDM_FOC', 205) + key(ENTER, 40)
case('Videos is left out of the library, and comes back', FOLD + text('/home/neo/Documents/Media/folders.txt', lambda s: s.split() == ['/home/neo/Music'] or s) + key(TAB) * 2 + page('FILMS') + cell('MDM_LN', 0) + boxes(has(62, 63)) + key(RIGHT) + cell('MDM_FOC', 63) + key(ENTER, 6) + page('SET')
     + key(RIGHT) * 5 + key(ENTER, 60) + key(TAB) * 2 + cell('MDM_LN', 3))
case('what was chosen is kept after the shell was unloaded', GO + key(TAB) * 4 + key(DOWN) * 2 + key(RIGHT) * 0 + cell('MDM_FOC', lambda v: v in (64, 65)) + key(RIGHT) + key(ENTER, 40) + cell('MDM_LIGHT', 1) + mode(1) + mode(3) + ['E 39 2 0'] + GO + page('HOME') + cell('MDM_LIGHT', 1))
case('with nothing there it says what to do', GO + cell('MDM_LN', 0) + boxes(has(*BAR, 62, 63)) + key(TAB, 20) + boxes(has(62, 63)) + key(TAB, 20) + boxes(has(62)) + key(TAB, 20) + boxes(has(62, 20, 21)), 'empty')

only = [a for a in sys.argv[1:] if a != '--built']
jobs = [j for j in jobs if not only or any(o in j[0] for o in only)]
LIB = medialib.script(medialib.files(few=True)) if any(j[2] != 'empty' for j in jobs) else []
groups = []
for pre in ('lib', 'small', 'empty'):
    js = [j for j in jobs if j[2] == pre]
    n = min(len(js), {'lib': 6, 'small': 2, 'empty': 1}[pre])
    groups += [(pre, js[i::n]) for i in range(n)]
fails = 0
with ThreadPoolExecutor(min(os.cpu_count(), 4)) as ex:
    for res in ex.map(lambda g: run(*g), groups):
        for name, ok, why in res:
            fails += not ok; print('PASS' if ok else 'FAIL', name + ('' if ok else ': ' + why), flush=True)
print('NeoMedia: ' + ('all passed' if not fails else '%d of %d failed' % (fails, len(jobs))))
sys.exit(1 if fails else 0)
