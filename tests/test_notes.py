#!/usr/bin/env python3
"""The Notification Centre (shell/notes.p, notelist.p, notepop.p) in the simulator: a card pops up and goes by itself, a stack opens where it
stands, a source can be quiet or off, Focus holds messages back and says afterwards what came, "Done" ticks a reminder off in its file, and what
is kept survives being packed for the drive and read back. What a press on a question of an agent does is tests/test_hive.py.
Run: python3 tests/test_notes.py (builds the simulator)
     python3 tests/test_notes.py --image [--built]   in QEMU: the messages are there again after the machine was switched off"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import Sc, where, mid
if '--image' in sys.argv:
    import time
    sys.path.insert(0, 'tests')
    from qemu_driver import Q
    if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
    disk, pw, acc = 'build/notes-test.img', 'NeOS-Quantum-2026', 'hugopass123'
    subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
    def picture(q, name):
        from PIL import Image
        q.shot('build/%s.ppm' % name); Image.open('build/%s.ppm' % name).save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    # the debug console (shell/notekeep.p): 'ns' and how many were written, 'nl' and how many were read, as letters from A for none
    def boot(): return Q(disk, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max'])
    q = boot(); ok = False
    try:
        q.wait_for('B', 1, 90); time.sleep(1)
        q.typ(pw); q.press('ret'); time.sleep(1); q.typ(pw); q.press('ret')
        q.wait_for('p1', 1, 120); time.sleep(12)
        q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(acc); q.press('ret', settle=1)
        for _ in range(4): q.press('ret', settle=1)
        q.sign_in(acc)
        for n in 'BC':
            q.press('meta_l', 'shift', 's', settle=2); q.wait_for('ns' + n, 1, 90)
        picture(q, 'notes-cards'); q.press('meta_l', 'n', settle=3); picture(q, 'notes-list'); time.sleep(20)
        q.close(); q = boot()
        q.wait_for('A', 1, 90); time.sleep(1); q.typ(pw); q.press('ret'); q.wait_for('p1', 1, 180); time.sleep(8)
        q.sign_in(acc); ok = q.count('nlC') == 1
        q.press('meta_l', 'n', settle=3); picture(q, 'notes-after')
    except TimeoutError as e: print(e)
    finally: q.close()
    print(('PASS ' if ok else 'FAIL ') + 'two messages are in the list again after the machine was switched off')
    sys.exit(0 if ok else 1)
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
DAY = 20815      # Monday 28 December 2026
BELL, CLEAR, LINE, FOCUS, UNTIL = 320, 362, 2800, 3800, 3813      # the controls: UX_NL and UX_NLQ in shell/notelist.p
# E 45 (sim/sim_linux.p): 0 the kind of the newest card (1 a message, 3 after Focus, 4 a choice, 5 a reminder), 3 how Focus stands, 4 held back
CARD, STANDS, HELD, PAGE, FIRST = 0, 3, 4, 5, 7
def T(n=3): return ['T'] * n + ['R']
def wait(n): return ['T', 'R'] * n
def key(c, m=0): return [f'K {c} {m}'] + T()
def at(steps, lo, hi=None, dx=None):
    r = where(steps, lo, hi)
    if not r: raise LookupError(f'control {lo} is not on the screen')
    x, y = mid(r)
    return (x if dx is None else r[0] + dx), y
def press(steps, *ids, button='D', dx=None):
    for i in ids:
        lo, hi = i if isinstance(i, tuple) else (i, None)
        x, y = at(steps, lo, hi, dx)
        steps = steps + [f'M {x} {y}', f'{button} {x} {y}', 'R', f'U {x} {y}'] + wait(12)
    return steps
def lines(steps):
    """the lines of the list that can be pressed as a whole or have a button, by number"""
    p = run(steps + ['R', 'L'])
    return sorted({int(l.split()[0]) - LINE for l in p.stderr.decode().split('\n') if len(l) == 25 and l.split()[0].isdigit() and 0 <= int(l.split()[0]) - LINE < 64})
def clock(hhmm): return [f'C {hhmm} {DAY}'] + T(4)
def copied(n=1):
    """Files copies Pictures, slowly enough to leave a message each time"""
    s = Sc(); s.c += clock(930) + ['J 14 3000']; s.app('files').t(10)
    for i in range(3): s.key(203, 0, 2)
    for i in range(n): s.key(99, 4, 2).key(118, 4, 0).t(130)
    return s.c + ['R']
def prints(n): return (key(209) + ['T'] * 20) * n + ['R']
def file(path, text):
    b = text.encode()
    return [f'd {ord(c)}' for c in path] + ['d 0'] + [f'a {int.from_bytes(b[i:i + 7], "little")} {len(b[i:i + 7])}' for i in range(0, len(b), 7)]
def run(steps): return subprocess.run(['build/neos-sim'], input=data + ('\n'.join(shot.login() + ['R'] + steps) + '\n').encode(), capture_output=True)
cases = []
def case(name):
    def add(f): cases.append((name, f)); return f
    return add
def judge(c):
    name, f = c
    try:
        r = f()
        if isinstance(r, bool): return name, r, ''
        p = run(r)
        return name, p.returncode == 0, p.stderr.decode().strip().replace('\n', ' ')
    except LookupError as e: return name, False, str(e)

slow = copied()
REM, EMPTY = 34, 0
NOTE = file('home/neo/Documents/Reminders.txt', '0|2026-12-28|09:45|-|0|x|Call the dentist\n')
due = NOTE + clock(930) + clock(945) + T(20)
@case('a message pops up, goes by itself after six seconds and stays in the list')
def _(): return slow + [f'E 45 {CARD} 1'] + ['T'] * 220 + ['R', f'E 45 {CARD} 0', 'E 35 0 1']
@case('the card stays while the pointer is on it')
def _():
    x, y = at(slow, 3900)
    return slow + [f'M {x - 150} {y}'] + wait(220) + [f'E 45 {CARD} 1']
@case('a card is not shown over the list, and opening the list takes it away')
def _(): return press(slow, BELL) + [f'E 45 {CARD} 0', 'E 35 1 0']
@case('Silent: nothing pops up and the list has it; when its time is over one card says what came')
def _():
    quiet = press(clock(930), BELL, FOCUS, 3812, UNTIL) + key(27) + key(27) + [f'E 45 {STANDS} 2'] + prints(2)
    return quiet + [f'E 45 {CARD} 0', f'E 45 {HELD} 2', 'E 35 0 2'] + clock(1001) + T(5) + [f'E 45 {STANDS} 0', f'E 45 {CARD} 3', 'E 35 0 2']
@case('a source that is off leaves nothing, and Undo on its card brings it back')
def _():
    shots = prints(1)
    one = press(shots, BELL); one = press(one, (LINE, LINE + 63), button='X', dx=90); off = press(one, 3822) + key(27) + key(27) + T(4) + [f'E 45 {CARD} 4', 'E 46 401 2']
    return off + ['(', 'P 0 0'] + prints(1) + ['E 35 0 1', ')'] + press(off, 3902)[len(off):] + ['E 46 401 0'] + prints(1) + ['E 35 0 2']
@case('a source that is for the list only does not pop up')
def _():
    one = press(press(prints(1), BELL), (LINE, LINE + 63), button='X', dx=90)
    return press(one, 3821) + key(27) + key(27) + wait(230) + prints(1) + [f'E 45 {CARD} 0', 'E 35 0 2']
@case('several from one source are a stack; a press opens it, and one of them is cleared alone')
def _():
    three = press(prints(3), BELL); shut = len(lines(three)) == 1
    opened = press(three, (LINE, LINE + 63)); rows = lines(opened)
    x, y = at(opened, LINE + rows[-1]); over = opened + [f'M {x} {y}'] + T()
    if not shut or len(rows) != 4: return False
    return press(over, LINE + 64 + rows[-1]) + ['E 35 0 2']
@case('a reminder pops up, and Done ticks it off in its file')
def _():
    done = press(due + [f'E 45 {CARD} 5', 'E 45 9 1'], 3902)
    p = run(done + ['E 45 9 0', 'X 0'])
    return p.returncode == 0 and b'1|2026-12-28|09:45' in p.stderr
@case('Later brings it back in ten minutes')
def _(): return press(due, 3903) + ['E 45 9 0'] + clock(954) + T(20) + ['E 45 9 0'] + clock(955) + T(20) + ['E 45 9 1', f'E 45 {CARD} 5']
@case('what is kept comes back as it was from what goes onto the drive')
def _():
    one = press(press(prints(2), BELL), (LINE, LINE + 63)); rows = lines(one)
    quiet = press(press(one, LINE + rows[-1], button='X', dx=90), 3821) + key(27) + key(27)
    return quiet + ['E 35 0 2', 'E 46 401 1', 'J 90 0', 'T', 'R', 'E 35 0 0', 'E 46 401 0', 'J 90 1', 'T', 'R', 'E 35 0 2', 'E 46 401 1']
@case('a screenshot\'s message opens that picture, also when it was read back')
def _():
    one = press(prints(1) + ['J 90 0', 'T', 'R', 'J 90 1', 'T', 'R'], BELL)
    return ['E 6 2 0'] + press(one, (LINE, LINE + 63)) + wait(30) + ['E 6 2 1', 'E 35 0 0', 'E 11 %d 640' % (2 * 128 + 1)]
@case('Clear all empties the list')
def _(): return press(prints(2), BELL, CLEAR) + ['E 35 0 0']
@case('the wheel moves a list that is longer than the screen')
def _():
    full = press(copied() + prints(12), BELL); full = press(full, (LINE, LINE + 63))
    return full + [f'E 45 {FIRST} 0', f'w {2 ** 64 - 1}'] + T(6) + [f'E 45 {FIRST} 1', 'w 1'] + T(6) + [f'E 45 {FIRST} 0']
for name, k in (('Project', 52), ('NeoMedia', 51), ('NeoGames', 53), ('the Tablet', 50), ('the desktop', 0)):
    @case(f'Super+N opens the list in {name}, and Esc closes it')
    def _(k=k): return (key(32, 1) + key(k) + wait(25) if k else []) + key(110, 1) + ['E 45 12 9'] + key(27) + T(4) + ['E 45 12 0']
@case('Settings chooses Focus and opens the list of apps')
def _():
    s = press(['o 18'] + wait(40), 2 << 12 | 682) + [f'E 45 {STANDS} 2']
    return press(s, 2 << 12 | 689) + T(4) + ['E 45 12 9', f'E 45 {PAGE} 3']
fails = 0
with ThreadPoolExecutor(4) as pool:
    for name, ok, why in pool.map(judge, cases):
        print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + why[-300:]), flush=True)
        fails += not ok
print('notes: ' + ('all passed' if not fails else f'{fails} failed'))
sys.exit(1 if fails else 0)
