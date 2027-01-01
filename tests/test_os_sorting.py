#!/usr/bin/env python3
"""Organise in the booted system (apps/sorting.p), where Files is a program outside the kernel and the desktop moves the files: into folders by
subject, back again with one Undo, then in words. What counts is the sealed drive, read with the independent reference
(tests/nesecure_ref.py): after Move, after Undo, and after the last Move when the machine is off.
Run: python3 tests/test_os_sorting.py [--built] [--many]   (about 4 minutes). --many: 1,000 files, in a system built for this test"""
import os, shutil, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from PIL import Image
from qemu_driver import Q, prog_mark
from nefs_ref import Drive
MANY = '--many' in sys.argv
WORDS = 'apple birch cedar daisy elder fern grape hazel iris jade'.split() if MANY else ['garden', 'trip']
FILES = ['%s-%d.txt' % (w, i) for w in WORDS for i in range(100 if MANY else 2)]
if '--built' not in sys.argv:
    env = dict(os.environ)
    if MANY:
        S = 'build/orgmany'; shutil.rmtree(S, ignore_errors=True); os.makedirs(S)
        for f in FILES: open(S + '/' + f, 'w').write(f)
        env['NEOS_SEED'] = ' '.join('%s/%s/%s' % (ROOT, S, f) for f in FILES)
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, env=env)
PW, ACC, D, SER = 'NeOS-Quantum-2026', 'hugopass123', 'build/sort-test.img', 'build/sort-serial.log'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name): q.shot('build/%s.ppm' % name); Image.open('build/%s.ppm' % name).convert('RGB').save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
def keys(q, *ks):
    for k in ks: q.key(*k.split('+')); time.sleep(1.2)
def saved(q, quiet=8, limit=60):
    t = last = time.time(); n = q.count('S0'); any_ = 0
    while time.time() - last < (quiet if any_ else limit):
        time.sleep(0.5); c = q.count('S0')
        if c > n: n, any_, last = c, 1, time.time()
def click(q, x, y):
    def move(dx, dy): q.cmd('human-monitor-command', **{'command-line': 'mouse_move %d %d' % (dx, dy)}); time.sleep(0.05)
    for _ in range(24): move(-100, -100)
    while x > 0 or y > 0: a, b = min(x, 5), min(y, 5); move(a, b); x -= a; y -= b      # small steps: a fast mouse goes further
    time.sleep(1.5)
    for d in (1, 0): q.cmd('human-monitor-command', **{'command-line': 'mouse_button %d' % d}); time.sleep(0.8)
    time.sleep(1.5)
def preview(q):
    """press Organise until the preview is there: the emulated mouse loses steps while the desktop is busy"""
    for _ in range(4):
        click(q, 1190, 610); shot(q, 'sort-preview'); r, g, b = Image.open('build/sort-preview.png').getpixel((1230, 203))
        if r - g > 80: return True                          # Move is wider than New, which stands there otherwise
    return False
BASE = '/home/neo/' if MANY else '/home/neo/A1/'
def tree(q=None):
    p = D
    if q: p = D + '.now'; q.cmd('stop'); shutil.copyfile(D, p); q.cmd('cont')
    t = {k[len(BASE):]: v for k, v in Drive(p, PW).tree().items() if k.startswith(BASE)}
    return {k: v for k, v in t.items() if k.split('/')[-1] in FILES or k == 'other.txt' or k.split('/')[0].lower() in WORDS + ['green']}
def right(t, want): return {k for k in t if k.endswith('.txt')} == set(want) and all(t[k].strip() == (k.split('/')[-1] if MANY else k.split('/')[-1][:-4]).encode() for k in want)

def settled(q, want):
    """what is on the drive when all of it is written: in the emulator that takes minutes for 1,000 files"""
    end = time.time() + (1200 if MANY else 1)
    while True:
        t = tree(q)
        if right(t, want) or time.time() > end: time.sleep(5); return t
        time.sleep(20)

subprocess.run([sys.executable, 'tools/mkdisk.py', D, '128'], check=True, stdout=subprocess.DEVNULL)
q = Q(None, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-drive', 'file=%s,format=raw,if=none,id=d0,cache=writethrough' % D, '-device', 'nvme,drive=d0,serial=neos0', '-serial', 'file:' + SER])
other = [] if MANY else ['other.txt']
WHERE = ['%s/%s' % (f.split('-')[0].capitalize(), f) for f in FILES] + other
try:
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.terminal()
    if not MANY:
        for c in ['mkdir A1'] + ['echo %s > A1/%s' % (f[:-4], f) for f in FILES + other]: q.typ(c); q.press('ret', settle=0.5)
    m = prog_mark('files'); n = q.count(m); q.typ('open files'); q.press('ret'); q.wait_for(m, n + 1, 40); time.sleep(8)
    if not MANY: keys(q, 'up', 'ret')
    keys(q, 'ctrl+a'); shot(q, 'sort-chosen')
    check(preview(q), 'the preview shows'); click(q, 1240, 212); shot(q, 'sort-moved'); saved(q, limit=30)
    t = settled(q, WHERE); check(right(t, WHERE), 'Move: every file is in the folder of its word on the drive, with what it held (%d files)' % len(t))
    keys(q, 'ctrl+z'); saved(q, limit=30); shot(q, 'sort-undone')
    t = settled(q, FILES + other); check(right(t, FILES + other) and not any(k.split('/')[0] in [w.capitalize() for w in WORDS] for k in t), 'one Undo: every file is back and the folders are gone')
    if not MANY:
        keys(q, 'ctrl+a'); preview(q); q.typ('put garden in Green'); q.press('ret', settle=2); shot(q, 'sort-words')
        click(q, 1240, 212); saved(q, limit=30); shot(q, 'sort-green')
    s = open(SER, errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'NeOS and Files run on')
finally:
    open('build/sort-debug.log', 'w').write(q.dbg()); q.close()
if not MANY:
    t = tree(); check(right(t, ['Green/garden-0.txt', 'Green/garden-1.txt', 'Trip/trip-0.txt', 'Trip/trip-1.txt', 'other.txt']), 'in words, "put garden in Green": %s' % ' '.join(sorted(t)))
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
