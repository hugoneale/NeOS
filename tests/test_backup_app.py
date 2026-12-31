#!/usr/bin/env python3
"""The Backup app (pkg/backup) and its place in the desktop (shell/backupd.p), in the simulator: the same engine as in the NeOS
image (shell/backup.p), with the file /tmp/neos-sim.backup as the USB drive (sim/backup_sim.p). Driven by the keyboard, and what
is on the drive afterwards is read by the independent reader (tests/backup_ref.py).
  the question   a drive is erased only after the question that names it, and only by the button that Tab has to reach first:
                 Enter alone, Esc and Cancel leave every byte of the drive as it was; a short password is not taken
  backups        set up, a first backup, files changed, a second: the drive holds both, each with every byte right
  looking back   the older backup's files; one file put back beside the changed one (Keep both), then everything (Replace)
  another PC     the drive opened where its key is not kept: a wrong password is refused, the right one opens it
  pulled out     the drive pulled out in the middle of a backup costs that backup and no older one; plugged in again it is
                 backed up by itself, once this computer has made a backup onto it by hand or set it up
Run: python3 tests/test_backup_app.py"""
import os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from shotlib import Sc
import shot
from backup_ref import Drive
IMG, PW, WIN = '/tmp/neos-sim.backup', 'hunter2 hunter2', 2 * 128
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
if '--built' not in sys.argv: subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)

# cells of the window (pkg/backup/backup.p) and inodes of the simulator's first files
SCR, MSG, BAD, SEL = 2, 6, 20, 8
def cell(s, k, v): return s.check(11, WIN + k, v)
def ctrl(s, ch, h=30): return s.key(ord(ch), 4, h)
def run(s, dump=()):
    """the script s; then what the files with the numbers in dump hold. (it ran with every check right, {number: bytes})"""
    lines = shot.login() + s.c + ['X %d' % i for i in dump]
    p = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(lines) + '\n').encode(), capture_output=True)
    out, err = {}, p.stderr
    for i in dump:
        head = b'X %d ' % i; a = err.find(head)
        if a < 0: continue
        nl = err.index(b'\n', a); n = int(err[a + len(head):nl]); out[i] = err[nl + 1:nl + 1 + n]
    wrong = [l for l in err.split(b'\n') if l[:1] == b'F' and l[1:].isdigit()]
    return p.returncode == 0 and not wrong, out
def fresh(mib=24):
    with open(IMG, 'wb') as f: f.truncate(mib << 20)
def setup(s):
    """from the app's first picture to the question whether the drive is to be erased"""
    s.key(13, 0, 4); cell(s, SCR, 1)
    s.typ(PW).key(9).typ(PW).key(13, 0, 4)
    return cell(s, SCR, 2)
# the simulator's first files, found by what they say: their numbers change when the image gets more files
ok, first = run(Sc().t(4), range(2, 80))
def numbered(start): return [i for i, v in first.items() if v.startswith(start)][0]
WELCOME, TODO, LAVA, README = numbered(b'Welcome to NeOS'), numbered(b'- Set a drive password'), numbered(b'Slow red light'), numbered(re.search(r'^C_README\|(NeOS [0-9.]+ core apps)', open('apps/strings.txt').read(), re.M)[1].encode())

# ---------------------------------------------------------------- the question
fresh()
s = Sc().app('backup').t(30); cell(s, 0, 2)                         # the drive is seen: drive 1
s.key(13, 0, 4); cell(s, SCR, 1)
s.typ('short').key(9).typ('short').key(13, 0, 4); cell(s, SCR, 1); cell(s, BAD, 1)
for _ in range(5): s.key(8, 0, 1)
s.key(9)
for _ in range(5): s.key(8, 0, 1)
s.typ(PW).key(9).typ(PW + 'x').key(13, 0, 4); cell(s, SCR, 1); cell(s, BAD, 2)
s.key(8, 0, 1).key(13, 0, 4); cell(s, SCR, 2)                       # the question is shown
s.key(13, 0, 30); cell(s, SCR, 0)                                   # Enter is Cancel
setup(s); s.key(27, 0, 30); cell(s, SCR, 0)                         # so is Esc
setup(s); s.key(9).key(9).key(13, 0, 30); cell(s, SCR, 0)           # Tab twice is Cancel again
ok, _ = run(s)
check(ok, 'the app asks for a password of 8 characters typed twice, then shows the question')
check(open(IMG, 'rb').read() == bytes(24 << 20), 'Enter alone, Esc and Cancel at the question leave every byte of the drive as it was')

# ---------------------------------------------------------------- set up, two backups, looking back
fresh()
s = Sc().app('backup').t(30)
setup(s); s.key(9).key(13, 0, 40); cell(s, SCR, 0); cell(s, MSG, 13)   # Tab reaches the button that erases
ctrl(s, 'b'); cell(s, MSG, 11)
s.c += ['W %d 33' % README, 'W %d 256' % LAVA]                         # README.txt gets a letter more, lava.txt is emptied
s.t(4); ctrl(s, 'b'); cell(s, MSG, 11)
s.key(203, 0, 2); cell(s, SEL, 1); s.key(13, 0, 30); cell(s, SCR, 3)   # the older backup, second in the list
for _ in range(4): s.key(203, 0, 1)                                    # Documents, Pictures, Desktop, Downloads, README.txt
cell(s, SEL, 4)
ctrl(s, 'p'); cell(s, SCR, 4)                                          # it is not the same as the one in the home folder
s.key(13, 0, 30); cell(s, SCR, 5)                                      # Keep both
ok, mid = run(s, range(2, 120))
check(ok, 'set up after the question; a backup, changes, a second backup; the older one shows its files; a file that differs brings the question')
check(mid.get(README) == first[README] + b'!' and first[README] in [v for k, v in mid.items() if k != README],
      'Keep both: the changed file is as it was, and the one from the backup is beside it')
fresh()                                                                # the same again on an empty drive, and further
s.key(13, 0, 4); cell(s, SCR, 3)
ctrl(s, 'a'); cell(s, SCR, 4)
s.key(9).key(13, 0, 40); cell(s, SCR, 5)                               # Replace mine
ok, end = run(s, range(2, 120))
check(ok, 'everything is put back, with Replace for the files that differ')
have = list(end.values())
check(first[LAVA] in have and first[README] in have and first[README] + b'!' not in have and first[WELCOME] in have,
      'Replace: the files are as they were at the older backup')
d = Drive(IMG); d.unlock(PW.encode()); b = d.backups()
check(len(b) == 2, 'the drive holds two backups, as the independent reader sees it')
f0, f1 = d.files(b[0]), d.files(b[1])
check(f0['/README.txt'][2] == first[README] and f0['/Documents/lava.txt'][2] == first[LAVA] and f1['/README.txt'][2] == first[README] + b'!' and f1['/Documents/lava.txt'][2] == b'',
      'each backup has the files as they were then, every byte')
raw = open(IMG, 'rb').read()
check(first[README][:40] not in raw and b'README' not in raw and PW.encode() not in raw, 'no file, no name and no password is on the drive in the clear')
kept = raw

# ---------------------------------------------------------------- another computer
s = Sc().app('backup').t(30); cell(s, 0, 2)
s.typ('not the password').key(13, 0, 30); cell(s, MSG, 3)
s.typ(PW).key(13, 0, 30); cell(s, MSG, 0)
s.key(13, 0, 30); cell(s, SCR, 3)                                      # the newest backup opens
ctrl(s, 'a'); cell(s, SCR, 4)
s.key(9).key(13, 0, 40); cell(s, SCR, 5)
ok, there = run(s, range(2, 120))
check(ok, 'where its key is not kept the drive wants its password: a wrong one is refused, the right one opens it')
check(first[README] + b'!' in there.values() and b'' in [there.get(i, b'x') for i in range(2, 120)], 'and the newest backup is put back there')
check(open(IMG, 'rb').read() == kept, 'looking at a drive and putting files back writes nothing to it')

# ---------------------------------------------------------------- pulled out, plugged in again
s = Sc().app('backup').t(30)
s.typ(PW).key(13, 0, 30)
s.c += ['W %d 33' % TODO, 'V 114 3']
s.t(4); ctrl(s, 'b', 40); cell(s, 0, 0)                                # the window has no drive any more
ok, _ = run(s)
check(ok, 'the drive pulled out in the middle of a backup: the app says so')
d = Drive(IMG); d.unlock(PW.encode()); b = d.backups()
check(len(b) == 2 and d.files(b[1])['/README.txt'][2] == first[README] + b'!', 'that backup is not on the drive, and the two before it are whole')
# a drive that was only opened here is not backed up by itself; one this computer has backed up to is
s = Sc().app('backup').t(30)
s.typ(PW).key(13, 0, 30)
s.c += ['V 111 1']; s.t(10)
s.c += ['V 111 0']; s.t(60); cell(s, 0, 2)
ok, _ = run(s)
d = Drive(IMG); d.unlock(PW.encode())
check(ok and len(d.backups()) == 2, 'a drive that was only opened on this computer is not backed up by itself when it is plugged in')
s = Sc().app('backup').t(30)
s.typ(PW).key(13, 0, 30); ctrl(s, 'b'); cell(s, MSG, 11)
s.c += ['W %d 33' % TODO, 'V 111 1']; s.t(10)
s.c += ['V 111 0']; s.t(60); cell(s, 0, 2); cell(s, MSG, 11)
ok, _ = run(s)
d = Drive(IMG); d.unlock(PW.encode()); b = d.backups()
check(ok and len(b) == 4 and d.files(b[3])['/Documents/todo.txt'][2] == first[TODO] + b'!', 'after a backup made by hand it is: plugged in again, the drive is backed up by itself')

print('\n%d failed' % len(fails) if fails else '\nbackup app: all passed')
sys.exit(1 if fails else 0)
