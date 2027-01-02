#!/usr/bin/env python3
"""The smart part of the search in Start (shell/smart.p, docs/SEARCH.md): people by name and number, apps and settings by what they are for,
and lines that are something to do ("i want a timer for 5 minutes"): what they are read as, what Enter really writes, and taking it back.
Everything is typed into Start in the desktop as a Linux program. Run: tools/build_sim.sh && python3 tests/test_smart.py"""
import datetime, os, re, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT); sys.path.insert(0, 'tools')
import shot
DATA = open('build/assets.bin', 'rb').read()
DAY = (datetime.date(2026, 12, 31) - datetime.date(1970, 1, 1)).days   # a Thursday
CARDS = '''BEGIN:VCARD
VERSION:3.0
FN:Anna Berger
N:Berger;Anna;;;
TEL;TYPE=cell:+44 7700 900123
EMAIL:anna@example.org
END:VCARD
BEGIN:VCARD
FN:Tom Hill
TEL:020 7946 0018
ORG:Leeds Dental
END:VCARD
BEGIN:VCARD
FN:Mia Stone
EMAIL:mia@example.org
END:VCARD
'''
bad = []
def check(what, ok, got=''):
    if not ok: bad.append(what); print('FAIL', what, '|', got)
def run(steps):
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + ['R'] + steps) + '\n').encode(), capture_output=True)
    if p.returncode: sys.exit('the desktop stopped: %s %s' % (p.returncode, p.stderr[-300:]))
    return p.stderr.decode()
INO = int(re.search(r'^A (\d+)', run(['f 0']), re.M)[1])
BASE = ['C 1402 %d' % DAY, 'f 0'] + ['W %d %d' % (INO, b) for b in CARDS.encode()]
OPEN = ['K 255 0'] + ['T'] * 14
SHUT = ['K 27 0'] + ['T'] * 3
def typ(q): return [x for ch in q for x in ('K %d 0' % ord(ch), 'T')]
def rows(qs):
    """for each line typed, the rows of the list, best first"""
    steps = list(BASE) + OPEN
    for q in qs: steps += typ(q) + ['R', 'q', 'Q', 'K 27 0', 'T', 'T']
    out, cur, r = run(steps), [], []
    for l in out.split('\n'):
        if l.startswith('Q '):
            if cur is not None: r.append(cur)
            cur = None
        elif not l.startswith('A ') and (l or cur is not None):
            cur = (cur or []) + ([l] if l else [])
    return r
def files(steps, n=6):
    """the files made after the contacts, by what is in them"""
    out = run(BASE + OPEN + steps + ['X %d' % (INO + 1 + i) for i in range(n)])
    return [m[2] for m in re.finditer(r'^X (\d+) \d+\n(.*?)\nX end$', out, re.M | re.S)]
ENTER, UNDO = ['R', 'K 13 0', 'T', 'R'], ['R', 'K 122 4', 'T', 'R']
if __name__ == '__main__' and '--show' in sys.argv:
    q = sys.argv[-1]
    print(rows([q])[0]); print(files(typ(q) + ENTER)); print(files(typ(q) + ENTER + UNDO))
    sys.exit()

# ---- what a line is read as: the first row of the list ("" : nothing to do, "ask" : a question, "app"/"page" : a thing to open)
SAY = [l.split(' => ') for l in """
i want a timer for 5 minutes => Set a timer for 5 minutes | Rings at 14:07
set a timer for an hour and a half => Set a timer for 1 hour 30 minutes | Rings at 15:32
timer 1:30 => Set a timer for 1 minute 30 seconds
countdown half an hour => Set a timer for 30 minutes
twenty five minute timer => Set a timer for 25 minutes
wake me up in 20 minutes => Set a timer for 20 minutes
wake me up at 7 => Set an alarm for 07:00 | Tomorrow
alarm for half past six every day => Set an alarm for 06:30 | Tomorrow, every day
set an alarm for 7:15 on weekdays => Set an alarm for 07:15 | Tomorrow, on weekdays
alarm at 10pm => Set an alarm for 22:00 | Today
remind me to call mum tomorrow at 5pm => Remind me: Call mum | Tomorrow at 17:00
remind me in 20 minutes to check the oven => Remind me: Check the oven | Today at 14:22
please remind me to water the plants every monday => Remind me: Water the plants | Monday 4 January 2027, every week
remember to buy milk => Remind me: Buy milk | No day set
don't forget anna's birthday on 14 january => Remind me: Anna's birthday | Thursday 14 January 2027
dentist on tuesday at 2:30 => Add to Calendar: Dentist | Tuesday 5 January 2027 at 14:30
meeting with tom tomorrow at ten to three => Add to Calendar: Meeting with tom | Tomorrow at 14:50
turn on dark mode => Turn on: Dark mode
night light off => Turn off: Night light
turn the sound off => Turn on: Mute
less animation => Turn on: Reduce motion
volume 40 => Set the volume to 40
turn it down => Set the volume to 45
brightness 80% => Set the brightness to 80
turn off the computer => Shut down
12*7 => 84
what is 15% of 80 => 12
100 / 3 => 33.3333
i remember a song => app
open calculator => app
timer => app
alarm => app
calender => app
remind me => app
555-1234 => ask
what is a black hole => ask
how do i turn on dark mode => ask
write a poem about the sea => ask
anna => Anna Berger | +44 7700 900123
annas number => Anna Berger | +44 7700 900123
email anna => Anna Berger | anna@example.org
who is anna => Anna Berger
call tom => Tom Hill | 020 7946 0018
07700 900 => Anna Berger
7946 0018 => Tom Hill
dental => Tom Hill
""".strip().split('\n')]
def first(r):
    k = r[0].split(' ', 2)
    return {'1': 'app', '2': 'page', '6': 'ask'}.get(k[0]) or k[2]
for (q, want), r in zip(SAY, rows([q for q, _ in SAY])): check('"%s" is read as "%s"' % (q, want), first(r).startswith(want), r[:2])

# ---- what Enter writes, and that Ctrl+Z takes it back; Enter twice does it once
for q, want in [('i want a timer for 5 minutes', r'timer\|\d+\|2026-12-31\|14:07\n'), ('alarm at 7 on weekdays', r'alarm\|07:00\|1\|w\|\n'),
                ('wake me up at 7', r'alarm\|07:00\|1\|o2027-01-01\|\n'),
                ('remind me to pay rent on the 5th', r'0\|2027-01-05\|-\|-\|0\|Reminders\|Pay rent\n'), ('dentist on tuesday at 2:30', r'2027-01-05 14:30 Dentist\n')]:
    f = files(typ(q) + ENTER); check('"%s": the file' % q, re.fullmatch(want, f[0]), f[:2])
    f = files(typ(q) + ENTER + ENTER); check('"%s": Enter twice does it once' % q, re.fullmatch(want, f[0]), f[:2])
    f = files(typ(q) + ENTER + UNDO); check('"%s": Ctrl+Z takes it back' % q, f[0] == '', f[:2])
f = files(typ('i want a timer for 5 minutes')); check('nothing is written before Enter', f[0] == '', f[:1])
# what was there stays: a second alarm, then only that one is taken back
again = typ('alarm at 7') + ENTER + ENTER + ['T'] * 14 + OPEN + typ('alarm at 8') + ENTER
f = files(again); check('a second alarm is added to the first', f[0].count('alarm|') == 2, f[:1])
f = files(again + UNDO); check('taking back the second leaves the first', f[0].count('alarm|') == 1 and '07:00' in f[0], f[:1])
stop = typ('timer for 5 minutes') + ENTER + ENTER + ['T'] * 14 + OPEN + typ('stop the timer') + ENTER
f = files(stop); check('"stop the timer" stops it', 'timer|' not in f[0], f[:1])
def holds(what, steps, *e):
    """checks of the desktop itself (E lines)"""
    p = subprocess.run(['build/neos-sim'], input=DATA + ('\n'.join(shot.login() + ['R'] + BASE + OPEN + steps + list(e)) + '\n').encode(), capture_output=True)
    check(what, p.returncode == 0, [l for l in p.stderr.decode().split('\n') if l.startswith('FAIL')])
holds('dark mode goes on', typ('turn on dark mode') + ENTER, 'E 13 0 1')
holds('and off again with Ctrl+Z', typ('turn on dark mode') + ENTER + UNDO, 'E 13 0 0')
holds('the volume', typ('volume 40') + ENTER, 'E 13 3 40')
holds('the volume with Ctrl+Z', typ('volume 40') + ENTER + UNDO, 'E 13 3 60')

# ---- the apps take what the search wrote: W is the second window
W = 256
clock = ['K %d 0' % ord(c) for c in 'clock']
def app(q): return typ(q) + ['R', 'K 13 0'] + ['T'] * 40
holds('a timer set here runs in a Clock opened after', typ('timer for 5 minutes') + ENTER + ENTER + ['T'] * 14 + OPEN + app('clock'), 'E 6 2 1', 'E 11 %d 1' % (W + 17))
two = app('clock') + OPEN + typ('timer for 5 minutes') + ENTER + ENTER + ['T'] * 40
holds('a timer set here runs in the Clock that is open', two, 'E 11 %d 1' % (W + 17))
holds('taken back, the open Clock stops it', app('clock') + OPEN + typ('timer for 5 minutes') + ENTER + ['T'] * 40 + UNDO + ['T'] * 40, 'E 11 %d 0' % (W + 17))
f = files(app('clock') + OPEN + typ('timer for 5 minutes') + ENTER + ENTER + ['T'] * 60); check('the open Clock keeps the timer in its file', f[0].count('timer|') == 1, f[:1])
holds('a reminder made here is in Reminders', typ('remind me to pay rent on the 5th') + ENTER + ENTER + ['T'] * 14 + OPEN + app('reminders') + ['R', 'K 203 0', 'T'], 'E 11 %d 1' % (W + 1))
for l in run(['R', 'L']).split('\n'):
    r = l.split()
    if len(l) == 25 and len(r) == 5 and int(r[0]) == 320: BELL = int(r[1]) + int(r[3]) // 2, int(r[2]) + int(r[4]) // 2
def press(x, y, h=6): return ['R', 'M %d %d' % (x, y), 'T', 'D %d %d' % (x, y), 'T', 'U %d %d' % (x, y)] + ['T'] * h
ring = typ('timer for 10 seconds') + ENTER + ENTER
holds('a timer does not ring early', ring + ['T'] * 100 + press(*BELL) + press(1720, 155), 'E 6 2 0')
holds('a timer rings with the Clock closed, and its note opens the Clock', ring + ['T'] * 360 + press(*BELL) + press(1720, 155), 'E 6 2 1')

# ---- by what it is for: the whole list as it stands on the screen, against counting words (docs/RULES.md, 8)
import gensmart as g
apps, pages = g.ids(); T, tab = g.read()
kinds = {}
for n, i in apps.items(): kinds[n] = '1 %d' % i
for n, i in pages.items(): kinds['s:' + n.lower()] = '2 %d' % i
for path in ('tests/data/smart_dev.txt', 'tests/data/smart_test.txt'):
    want = [l.strip().split('|') for l in open(path) if l.strip() and l[0] != ';']
    top = one = 0
    for (q, w), r in zip(want, rows([q for q, _ in want])):
        ok = [kinds.get(x) for x in w.split(',')]
        got = [' '.join(x.split()[:2]) for x in r if x[:2] in ('1 ', '2 ')][:3]
        one += bool(got) and got[0] in ok; top += any(x in ok for x in got)
        if '-v' in sys.argv and not any(x in ok for x in got): print('   ', q, r[:4], ok)
    n, m = g.measure(g.targets(), tab, path); plain = m['plain words']
    print('%s: %d lines, right first %d, among the first three %d; counting words: %d and %d' % (os.path.basename(path), n, one, top, *plain))
    check('better than counting words on ' + path, one > plain[0] and top > plain[1])
check('no more than one in ten missed in the first three (held out)', top >= .9 * n, top)

print('smart search: ' + ('all passed' if not bad else '%d FAILED' % len(bad))); sys.exit(1 if bad else 0)
