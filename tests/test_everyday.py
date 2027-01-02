#!/usr/bin/env python3
"""The small everyday apps in folders of their own: Sticky Notes, Reminders, Contacts, Dictionary and the Clock's alarms, timer and
world clock (pkg/stickies, pkg/reminders, pkg/contacts, pkg/dictionary, pkg/clock; everyday/evd.p is what they share).
Each is driven in the simulator through the drawer, keys and clicks, and looked at through its cells (E 11) and the size of the
file it keeps in Documents (E 12; the first file an app makes in a fresh system is number 22).
Run: tools/build_sim.sh && python3 tests/test_everyday.py
     python3 tests/test_everyday.py --image [--built] [--only clock,notes]   the same apps, and the older ones that grew, as programs in the booted
     NeOS image: each starts as a program of its own, draws, takes keys and leaves the desktop alive (about 5 minutes; QEMU,
     numpy and Pillow needed; pictures in build/everyday-*.png)"""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); os.chdir(ROOT)
from shotlib import Sc
import shot
fails = []
def ask(cmds):
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + cmds) + '\n').encode()
    return subprocess.run(['build/neos-sim'], input=data, capture_output=True).stderr.decode().split('\n')
def first_file():
    """the number of the first new file of a fresh system: it grows with the files NeOS brings along. A note of 13 bytes is made and looked for"""
    make, tries = ['R'] + Sc().app('sticky').t(10).typ('Hi').t(30).c, range(16, 128)
    n = len(shot.login() + make)
    failed = {int(l[1:]) for l in ask(make + ['E 12 %d 13' % k for k in tries]) if l[:1] == 'F' and l[1:].isdigit()}
    found = [k for i, k in enumerate(tries) if n + 1 + i not in failed]
    if len(found) != 1: sys.exit('FAIL Sticky Notes keeps no note of 13 bytes, or more than one file has that size: %s' % found)
    return found[0]
def bell():
    """the middle of the bell in the top bar (UX_BELL, shell/desk.p), wherever the bar has it"""
    for l in ask(['R', 'L']):
        r = l.split()
        if len(l) == 25 and len(r) == 5 and int(r[0]) == 320: return int(r[1]) + int(r[3]) // 2, int(r[2]) + int(r[4]) // 2
    sys.exit('FAIL there is no bell in the top bar')
def around_bell():
    if not os.path.exists('build/neos-sim'): subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
    x = bell()[0]; return slice(10, 60), slice(x - 22, x + 23)
def image():
    import time
    import numpy as np
    from PIL import Image
    sys.path.insert(0, os.path.join(ROOT, 'tests'))
    from qemu_driver import Q, prog_mark
    if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
    disk = 'build/everyday-test.img'
    subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
    pw, acc = 'NeOS-Quantum-2026', 'hugopass123'
    def check(ok, what):
        print(('PASS ' if ok else 'FAIL ') + what, flush=True)
        if not ok: fails.append(what)
    def shot(q, name):
        q.shot('build/%s.ppm' % name)
        im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
        return np.asarray(im, dtype=np.int16)
    q = Q(disk, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max'])
    try:
        q.wait_for('B', 1, 90); time.sleep(1)
        q.typ(pw); q.press('ret'); time.sleep(1); q.typ(pw); q.press('ret')
        q.wait_for('p1', 1, 120)
        time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
        q.typ(acc); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in(acc)
        if '--only' not in sys.argv or 'due' in sys.argv[sys.argv.index('--only') + 1].split(','):
            # a reminder two minutes from now by the machine's clock (the host's, in UTC), written from the Terminal with Reminders
            # closed: when its minute comes the bell in the top bar gets its mark (shell/due.p)
            import datetime
            def typed(text):
                for part in text.split('|'):
                    q.typ(part); q.press('shift', 'backslash')
                q.press('backspace')
            q.terminal()
            due = datetime.datetime.now(datetime.UTC).replace(tzinfo=None) + datetime.timedelta(minutes=2)
            q.typ('exact '); typed(due.strftime('0|%Y-%m-%d|%H:%M|-|0|x|Tea with Ada')); q.typ(' > Documents/Reminders.txt'); q.press('ret', settle=2)
            a = shot(q, 'everyday-due-0')
            wait = (due.replace(second=0, microsecond=0) - datetime.datetime.now(datetime.UTC).replace(tzinfo=None)).total_seconds() + 30
            time.sleep(max(wait, 0))
            b = shot(q, 'everyday-due')
            os.remove('build/everyday-due-0.png')
            mark = around_bell()
            check(q.alive() and abs(a[mark] - b[mark]).sum() > 500, 'due: a reminder whose minute comes with Reminders closed marks the bell in the booted system')
        if '--only' in sys.argv and 'timer' in sys.argv[sys.argv.index('--only') + 1].split(','):
            # only when asked for, on its own (it takes six minutes, and the bell must be empty before it): the Clock's timer of five
            # minutes is started with the keys, the Clock is closed, and the bell gets its mark when the timer runs out
            q.terminal()
            q.typ('open clock'); q.press('ret', settle=8)
            q.press('tab', settle=1); q.press('tab', settle=1); q.press('spc', settle=5)
            shot(q, 'everyday-timer-open')
            q.press('alt', 'f4', settle=4)
            a = shot(q, 'everyday-timer-0'); mark = around_bell(); t0 = time.time(); rang = 0
            while time.time() - t0 < 420 and rang == 0:
                time.sleep(10)
                b = shot(q, 'everyday-timer')
                if abs(a[mark] - b[mark]).sum() > 500: rang = time.time() - t0
            check(q.alive() and rang > 200, 'timer: started in the Clock, it marks the bell with the Clock closed (after %d s)' % rang)
        # what is typed into each once it is open: the picture must change, and the desktop must still be there
        for name, opened, keys in [('stickies', 'sticky', 'Milk'), ('reminders', 'reminders', 'Call home'), ('contacts', 'contacts', 'Ada'),
                                   ('dictionary', 'dictionary', 'app'), ('clock', 'clock', ' '), ('calc', 'calculator', '12x3'),
                                   ('editor', 'editor', 'hello'), ('notes', 'notes', 'hello'), ('calendar', 'calendar', 'Dentist')]:
            if '--only' in sys.argv and name not in sys.argv[sys.argv.index('--only') + 1].split(','): continue
            q.terminal()
            q.typ('open ' + opened); q.press('ret', settle=8)
            a = shot(q, 'everyday-' + name + '-0')
            q.typ(keys); time.sleep(3)
            b = shot(q, 'everyday-' + name)
            os.remove('build/everyday-' + name + '-0.png')
            check(q.count(prog_mark(name)) >= 1, name + ' starts as a program of its own in the booted system')
            check(q.alive() and abs(a - b).sum() > 2000, name + ': keys reach it and its drawing comes back')
    finally:
        open('build/everyday-boot.log', 'w').write(q.dbg()); q.close()
    print('everyday, in the image: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
    sys.exit(1 if fails else 0)
if '--image' in sys.argv and '--only' not in sys.argv:
    # in two starts: each app is opened from a Terminal of its own, and the desktop holds 15 windows (WMAXW, shell/wm.p)
    rest = sys.argv[1:]
    for part in ('due,stickies,reminders,contacts,dictionary', 'clock,calc,editor,notes,calendar'):
        if subprocess.call([sys.executable, os.path.abspath(__file__)] + rest + ['--only', part]): fails.append(part)
        if '--built' not in rest: rest.append('--built')
    sys.exit(1 if fails else 0)
if '--image' in sys.argv: image()
W = 2 * 128      # the app's window is the second one
F = first_file()           # the file an app makes
FIRST = (1600, 222)        # the first line of the list, under its title and the heading
BELL = (*bell(), 3)        # where to click, and the wait after it
def sim(name, sc):
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + sc.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip()[-200:]), flush=True)
    if not ok: fails.append(name)
CTRL = 4
def _r(s): s.c += ['R', 'T']; return s     # draw once: an app sets some of its cells while it draws
Sc.r = _r
def _clock(s, hhmm): s.c += ['C %d' % hhmm, 'T']; return s     # the time of day, as the kernel would give it
Sc.clock = _clock

# ---- Sticky Notes: cell 0 the chosen note + 1, 1 the caret. The file: "== yellow\nHi\n" is 13 bytes
s = Sc().app('sticky').t(10).check(6, 2, 1).typ('Hi').check(11, W, 1).check(11, W + 1, 2).t(30).check(12, F, 13)
sim('Sticky Notes: typing starts a note and it is kept in Documents a moment later', s)
s = Sc().app('sticky').t(10).typ('Hi').key(110, CTRL).typ('Two').check(11, W, 2).t(30).check(12, F, 13 + 12)   # "== pink\nTwo\n"
s.key(9).check(11, W, 1).key(13).typ('more').t(30).check(12, F, 13 + 12 + 5)
sim('Sticky Notes: Ctrl+N starts a second note in the next colour, Tab goes back to the first, Enter breaks the line', s)
s = Sc().app('sticky').t(10).typ('Hi').key(110, CTRL).typ('Two').click(686, 180).check(11, W, 0).t(30).check(12, F, 13)
s.key(122, CTRL).check(11, W, 2).t(30).check(12, F, 25)
sim('Sticky Notes: Delete takes the chosen note away and Ctrl+Z brings it back', s)
s = Sc().app('sticky').t(10).typ('ab').key(200).typ('c').key(8).key(8).key(127).t(30).check(12, F, 11).check(11, W + 1, 0)
sim('Sticky Notes: the caret moves, Backspace and Delete take letters out on either side', s)
s = Sc().app('sticky').t(10).typ('== x').t(30).check(12, F, 10 + 6)     # kept as " == x": a space before it
sim('Sticky Notes: a line that looks like the start of a note is kept as words', s)

# ---- Reminders: cell 0 the view, 1 the chosen + 1. A line "0|-|-|-|0|Reminders|Milk\n" is 25 bytes
HEAD = len('# done|day|time|again (d w m y)|priority 0-3|list|what\n') + len('lists|Reminders\n')
s = Sc().app('reminders').t(10).check(11, W, 2).typ('Milk').key(13).check(11, W + 1, 1).t(30).check(12, F, HEAD + 25)
sim('Reminders: Enter adds one to the list and it is kept in Documents', s)
# Today gives it a day (10 more bytes minus the dash), the time button nine o'clock (4 more)
s = Sc().app('reminders').t(10).typ('Milk').key(13).click(676, 650).t(30).check(12, F, HEAD + 25 + 9).click(929, 650).t(30).check(12, F, HEAD + 25 + 13)
s.click(262, 178).t(3).check(11, W, 0).check(11, W + 1, 0)
sim('Reminders: a day and a time are set with the controls under the list, and it shows under Today', s)
s = Sc().app('reminders').t(10).typ('Milk').key(13).typ('Eggs').key(13).key(100, CTRL).t(30).check(12, F, HEAD + 50)
s.click(262, 286).t(3).check(11, W, 3).click(262, 250).key(203).key(127).t(30).check(12, F, HEAD + 25)
sim('Reminders: Ctrl+D ticks one off, Done lists it, Delete removes the chosen one', s)
s = Sc().app('reminders').t(10).click(262, 692).typ('Home').key(13).check(11, W, 5).typ('Tap').key(13).t(30).check(12, F, HEAD + 5 + len('0|-|-|-|0|Home|Tap\n'))
sim('Reminders: a new list takes what is added while it shows', s)
# every day: ticking it moves it a day on instead of finishing it (cell 0 stays All, the line keeps its length and its 0)
s = Sc().app('reminders').t(10).typ('Pills').key(13).click(676, 650).click(465, 694).t(30).check(12, F, HEAD + 26 + 9).click(411, 276).t(30).check(12, F, HEAD + 26 + 9)
s.click(262, 286).t(3).click(411, 276).t(3).check(11, W + 1, 0)
sim('Reminders: one that comes round every day moves to its next day when it is ticked off', s)

# ---- Contacts: cell 0 the chosen + 1, 4 the line that takes the keys
CARD = len('BEGIN:VCARD\nVERSION:3.0\nEND:VCARD\n')
s = Sc().app('contacts').t(10).key(110, CTRL).check(11, W + 4, 1).typ('Ada Lovelace').key(13).check(11, W + 4, 2).typ('555 0100').key(13).key(27).t(30)
s.check(12, F, CARD + len('FN:Ada Lovelace\nN:Lovelace;Ada;;;\nTEL:555 0100\n'))
sim('Contacts: a new contact is written line by line and kept as a vCard', s)
s = Sc().app('contacts').t(10).key(110, CTRL).typ('Grace Hopper').key(13).key(27).key(110, CTRL).typ('Ada Lovelace').key(13).key(27).t(4)
s.typ('gra').key(202).key(203).check(11, W, 1).key(27).key(203).key(202).check(11, W, 2)
sim('Contacts: the list is in the order of the names, and the search narrows it', s)
s = Sc().app('contacts').t(10).key(110, CTRL).typ('Ada').key(13).key(27).key(110, CTRL).key(27).check(11, W, 0).t(30).check(12, F, CARD + len('FN:Ada\nN:Ada;;;;\n'))
sim('Contacts: a contact with nothing written in it is not kept', s)
s = Sc().app('contacts').t(10).key(110, CTRL).typ('Ada').key(13).key(27).t(30).click(735, 265).t(3).check(11, W, 1).click(735, 265).t(30).check(11, W, 0).check(12, F, 0)
sim('Contacts: Delete asks once more, then removes', s)
s = Sc().app('contacts').t(10).key(110, CTRL).typ('Ada').key(13).key(27).click(522, 265).t(30).check(12, F, CARD + len('FN:Ada\nN:Ada;;;;\nCATEGORIES:Favourite\n'))
s.key(110, CTRL).typ('Bob').key(13).key(27).click(363, 226).t(3).key(203).key(203).check(11, W, 1)
sim('Contacts: a favourite is marked in the file, and Favourites shows only those', s)

# ---- Dictionary: cell 2 the chosen row, 12 your own words that match, 13 and 14 the range of the words that came with it
s = Sc().app('dictionary').t(10).r().check(11, W + 13, 0).check(11, W + 14, 1500)
sim('Dictionary: 1,500 words come with it', s)
import bisect
words = [l.split('|')[0].lower() for l in open('pkg/dictionary/words.txt')]
lo, hi = bisect.bisect_left(words, 'hou'), bisect.bisect_left(words, 'hov')
s = Sc().app('dictionary').t(10).typ('hou').r().check(11, W + 13, lo).check(11, W + 14, hi).key(203).check(11, W + 2, 1).key(27).typ('MON').r()
s.check(11, W + 13, bisect.bisect_left(words, 'mon')).check(11, W + 14, bisect.bisect_left(words, 'moo'))
sim('Dictionary: typing narrows the list to the words that start so, whatever the case', s)
s = Sc().app('dictionary').t(10).typ('zyzzyva').r().check(11, W + 14, 1500).check(11, W + 13, 1500).click(543, 627).t(3).check(11, W + 4, 2)
s.typ('a weevil').key(13).r().check(11, W + 4, 0).check(11, W + 12, 1).check(12, F, len('zyzzyva|n|a weevil\n'))
s.click(625, 335).r().check(11, W + 12, 0).check(12, F, 0)
sim('Dictionary: a word of your own is added to Documents, found again, and removed', s)

# ---- Clock: 12 the page, 13 the chosen alarm + 1, 16 to 18 the timer, 19 what rings
s = Sc().app('clock').t(14).click(255, 663).click(250, 580).t(30).check(12, F, len('home|London\ncity|Tokyo\n'))
s.click(715, 282).click(405, 328).t(30).check(12, F, len('home|New York\ncity|Tokyo\n')).click(773, 386).t(30).check(12, F, len('home|New York\n'))
sim('Clock: a city is added to the world clock, your own city is changed, a city is taken away', s)
s = Sc().app('clock').t(14).click(407, 180).check(11, W + 12, 1).click(255, 663).check(11, W + 13, 1).typ('Up').t(30).check(12, F, len('home|London\nalarm|07:00|1|d|Up\n'))
s.click(296, 545).click(549, 545).click(657, 545).t(30).check(12, F, len('home|London\nalarm|08:05|1|w|Up\n')).click(755, 239).t(30).check(12, F, len('home|London\nalarm|08:05|0|w|Up\n'))
s.click(738, 591).t(30).check(12, F, len('home|London\n')).check(11, W + 13, 0)
sim('Clock: an alarm is made, named, set, switched off and deleted, and kept in Documents', s)
# the timer: 1 min, down to 10 s, started; after 11 seconds it rings, and Stop ends that
s = Sc().app('clock').t(14).click(560, 180).click(274, 431).check(11, W + 16, 60)
for _ in range(5): s.click(554, 385, 1)
s.check(11, W + 16, 10).key(32).check(11, W + 17, 1).t(140).key(32).check(11, W + 17, 2).key(32).t(200).check(11, W + 17, 0).check(11, W + 19, 100)
s.click(745, 180).check(11, W + 19, 0)
sim('Clock: the timer counts down, pauses, goes on and rings when it has run out', s)
s = Sc().app('clock').t(14).key(13, 0, 20).check(11, W + 12, 3).check(11, W, 1).key(108, 0, 4).check(11, W + 3, 1).key(13, 0, 4).key(114, 0, 2).check(11, W + 3, 0)
sim('Clock: the stopwatch still starts from the first page, takes a lap and goes back to zero', s)

# an alarm rings in its minute while the Clock is open; "In 5 minutes" puts it off, and it rings again then; one set for Once is off after it rang
s = Sc().clock(659).app('clock').t(14).click(407, 180).click(255, 663).click(657, 545).click(657, 545).click(657, 545).t(30).check(12, F, len('home|London\nalarm|07:00|1|o2026-12-23|\n'))
s.check(11, W + 19, 0).clock(700).t(4).check(11, W + 19, 1).t(30).check(12, F, len('home|London\nalarm|07:00|0|o|\n')).click(624, 180).check(11, W + 19, 0)
s.clock(704).t(4).check(11, W + 19, 0).clock(705).t(4).check(11, W + 19, 1).key(32).check(11, W + 19, 0)
sim('Clock: an alarm rings in its minute, is put off five minutes and rings again', s)
s = Sc().clock(859).app('reminders').t(10).typ('Milk').key(13).click(676, 650).click(929, 650).t(4).check(11, W + 9, 0).clock(900).t(20).check(11, W + 9, 1)
s.click(995, 227).check(11, W + 9, 0)
sim('Reminders: it says so when something is due in this minute', s)

# ---- due while the app is closed (shell/due.p): the desktop reads the two files once a minute and puts what is due in the bell ----
# The bell is at BELL; its first line, left of its buttons, at FIRST. Calendar or the Terminal is window 2, what the note opens is window 3.
def later(s, hhmm): s.c += ['C %d' % hhmm] + ['T'] * 310; return s
s = Sc().app('calen').t(10).click(837, 671, 2).typ('09:45 Tea with Ada').key(13).t(4)
s.click(*BELL).click(*FIRST, 3).check(6, 3, 0)                       # not yet due: the bell is empty
later(s, 945).click(*BELL).click(*FIRST, 6).check(6, 3, 1)           # due, Reminders closed: the note opens Reminders
s.click(*BELL).click(*FIRST, 3).check(6, 4, 0)                       # and it has left the bell
sim('Due: a reminder whose time comes while Reminders is closed stands in the bell and opens Reminders', s)
s = Sc().app('term').t(8).typ('exact alarm|07:30|1|d|Wake up > Documents/Clock.txt', 0).key(13, 0, 3)
later(s, 730).click(*BELL).click(*FIRST, 6).check(6, 3, 1)
sim('Due: an alarm of the Clock file rings while the Clock is closed, and its note opens the Clock', s)
s = Sc().app('term').t(8)
for c in ['exact 0|2026-12-23|09:4 > Documents/Reminders.txt', 'exact alarm|07:3 >> Documents/Clock.txt', 'exact alarm|25:99|1|d| >> Documents/Clock.txt',
          'exact 0|2026-12-23|09:45|-|0|x >> Documents/Reminders.txt', 'exact 0|2026-19-99|09:45|-|0|x|no such day >> Documents/Reminders.txt']:
    s.typ(c, 0).key(13, 0, 3)
later(s, 945).click(*BELL).click(*FIRST, 6).check(6, 3, 0)
sim('Due: lines that are cut short or make no sense are passed over without a fault', s)

# an alarm for once carries its day: tomorrow's does not ring today, today's does, and the Clock, opened after, has switched it off
s = Sc().app('term').t(8).typ('exact alarm|07:30|1|o2026-12-24|Dentist > Documents/Clock.txt', 0).key(13, 0, 3)
later(s, 730).click(*BELL).click(*FIRST, 6).check(6, 3, 0)
sim('Due: an alarm for once that is meant for tomorrow keeps quiet today', s)
s = Sc().app('term').t(8).typ('exact alarm|07:30|1|o2026-12-23|Dentist > Documents/Clock.txt', 0).key(13, 0, 3)
later(s, 730).click(*BELL).click(*FIRST, 3).check(6, 3, 1).t(40).check(12, F, len('home|London\nalarm|07:30|0|o|Dentist\n'))
s.key(204, 2, 30).check(6, 3, 0).clock(735).click(*BELL).click(*FIRST, 3).check(6, 3, 0)
s.app('clock').t(40).check(12, F, len('home|London\nalarm|07:30|0|o|Dentist\n'))
# opened only after its minute, without the note: the day is over, so it is switched off then too
s2 = Sc().app('term').t(8).typ('exact alarm|07:30|1|o2026-12-23|Dentist > Documents/Clock.txt', 0).key(13, 0, 3).clock(735).app('clock').t(40)
s2.check(12, F, len('home|London\nalarm|07:30|0|o|Dentist\n')).check(11, 3 * 128 + 19, 0)
sim('Clock: an alarm for once whose day is over is switched off when the Clock opens', s2)
sim('Due: an alarm for once rings on its day with the Clock closed, and the Clock then finds it switched off', s)
# the timer: 10 s, started, the Clock closed; it runs out in the bell, and the note opens the Clock
def timer10():
    s = Sc().app('clock').t(14).click(560, 180).click(274, 431)
    for _ in range(5): s.click(554, 385, 1)
    return s.check(11, W + 16, 10).key(32).check(11, W + 17, 1)
s = timer10().t(20).key(204, 2, 30).check(6, 2, 0).click(*BELL).click(*FIRST, 3).check(6, 2, 0)
s.t(330).click(*BELL).click(*FIRST, 6).check(6, 2, 1).check(11, W + 17, 0)
sim('Due: a timer runs out while the Clock is closed, stands in the bell and opens the Clock', s)
s = Sc().app('clock').t(14).click(560, 180).click(274, 431).check(11, W + 16, 60).key(32).t(20).key(204, 2, 30).check(6, 2, 0)
s.t(60).app('clock').t(14).check(11, W + 17, 1).check(11, W + 12, 2).key(32).check(11, W + 17, 2).t(20).key(204, 2, 30)
s.t(1900).click(*BELL).click(*FIRST, 3).check(6, 2, 0)
sim('Due: the Clock, opened again, takes up its running timer; a paused timer does not ring', s)
s = Sc().app('term').t(8).typ('exact timer|99999999|2026-12-23|09:45 > Documents/Clock.txt', 0).key(13, 0, 40)
s.clock(945).t(40).click(*BELL).click(*FIRST, 3).check(6, 3, 0).clock(946).t(40).click(*BELL).click(*FIRST, 6).check(6, 3, 1)
sim('Due: a timer rings by the clock too, when the ticks run slow', s)
s = Sc().app('term').t(8).typ('exact timer|99999999|2026-12-23|09:30 > Documents/Clock.txt', 0).key(13, 0, 40)
s.typ('exact timer|12|2026 >> Documents/Clock.txt', 0).key(13, 0, 40).clock(947).t(40).click(*BELL).click(*FIRST, 3).check(6, 3, 0)
sim('Due: a timer left from long ago, or a line cut short, does not ring', s)

print('everyday: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
sys.exit(1 if fails else 0)
