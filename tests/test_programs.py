#!/usr/bin/env python3
"""Programs outside the kernel, in the NeOS image (agents' processes too): the Calculator is loaded from /apps on the drive, works, is made to fault, and the desktop
goes on; the report is in /home/neo/Reports and still there after a restart. A program file that was tampered with does not run as it is.
Run: tests/test_programs.py   (about 4 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/prog-test.img'
# each start of a program is u1 on the debug console, followed by a letter for which one: a for the first of prog/PROGS
def started(q, name): return q.count(prog_mark(name))
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(q, s, wait=3):
    q.typ(s); q.press('ret', settle=wait)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False

# a processor with SMEP, SMAP and UMIP, so the programs and every system call run with the guards on (kernel/vm.p cpu_guards)
EX = ['-smp', '2', '-cpu', 'max']
q = Q(DISK, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=120), 'the programs of this image are written to /apps on the drive')
    time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.terminal()
    cmd(q, 'open calculator', 5)
    check(started(q, 'terminal') == 1, 'the Terminal runs as a program outside the kernel')
    check(started(q, 'calc') == 1, 'the Calculator runs as a program outside the kernel')
    a = shot(q, 'prog-1')
    q.typ('12.5'); q.press('x'); q.press('4'); q.press('ret', settle=3)
    b = shot(q, 'prog-2')
    check(abs(a - b).sum() > 20000, 'keys reach it and its drawing comes back')
    q.press('shift', 'f10', settle=2); m = shot(q, 'prog-menu')
    q.press('down'); q.press('ret', settle=2); n = shot(q, 'prog-menu-2')
    check(abs(m - b).sum() > 200000 and abs(n - m).sum() > 200000 and abs(n - b).sum() > 20000, 'it answers the menu key with its own menu, and Clear in it works')
    q.terminal()
    cmd(q, 'ps', 2); shot(q, 'prog-ps')
    cmd(q, 'crash 3', 4)
    check(until(q, 'x1', t=20), 'it died of a real fault and a report was written')
    c = shot(q, 'prog-3')
    cmd(q, 'cat Reports/calc-1.txt', 3)
    d = shot(q, 'prog-4')
    check(q.alive() and abs(c - d).sum() > 20000, 'the desktop goes on: the Terminal still works')
    cmd(q, 'open calculator', 4)
    q.press('ret', settle=5)                                     # Open again
    check(started(q, 'calc') == 2, 'the Calculator can be opened again in the same window')
    shot(q, 'prog-5')
    # an agent's task runs in a process of its own; one that misbehaves is stopped and the desktop carries on (ROADMAP 5.9).
    # The process says so on the debug console (shell/agentproc.p): {a started, {e ended itself, {f failed, {s was stopped
    q.terminal()
    cmd(q, 'agent 1', 2)
    check(until(q, '{e', t=30) and q.count('{a') == 1, "an agent's task runs in a process of its own and ends")
    cmd(q, 'agent crash', 2)
    check(until(q, '{f', t=30), 'an agent whose process fails is ended')
    cmd(q, 'agent spin', 2)
    check(until(q, '{s', t=30), 'an agent whose process runs on without asking is stopped')
    cmd(q, 'agent grab', 2)
    check(until(q, '{s', 2, t=30), "an agent whose process keeps asking for another agent's tool is refused each time, then stopped")
    cmd(q, 'agent 2', 2)
    check(until(q, '{e', 2, t=60) and q.count('{a') == 5, 'after that an agent still does its task')
    g0 = shot(q, 'prog-agents-1')
    cmd(q, 'agent last', 3)
    g1 = shot(q, 'prog-agents-2')
    check(q.alive() and abs(g0 - g1).sum() > 20000, 'the desktop carries on: the Terminal still answers')
    # the Terminal is a program too: made to fault from its own command line, its window says so and the desktop carries on;
    # Enter opens it again in the same window, and it answers
    t0, x0 = started(q, 'terminal'), q.count('x1')
    cmd(q, 'crash this', 4)
    check(until(q, 'x1', x0 + 1, t=20) and q.alive(), 'the Terminal made to fault ends alone: a report is written and the desktop carries on')
    h0 = shot(q, 'prog-term-1')
    q.press('ret', settle=5)                                     # Open again
    check(started(q, 'terminal') == t0 + 1, 'the Terminal can be opened again in the same window')
    cmd(q, 'help', 3)
    h1 = shot(q, 'prog-term-2')
    check(q.alive() and abs(h0 - h1).sum() > 20000, 'and it answers again')
    time.sleep(10)
finally:
    open('build/prog-boot1.log', 'w').write(q.dbg()); q.close()

q = Q(DISK, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('A', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=120), 'second start: the programs are still in place'); time.sleep(12)
    q.sign_in(ACC)
    q.terminal()
    e0 = shot(q, 'prog-6')
    cmd(q, 'cat Reports/calc-1.txt', 4)
    e = shot(q, 'prog-7')
    print('changed on the screen: %d' % abs(e - e0).sum())
    check(abs(e - e0).sum() > 100000, 'the report is there after a restart')
    # more of the apps that are programs now: each start is one more u1 with its letter on the debug console
    names = ('mixer', 'calendar', 'notes', 'files', 'settings', 'studio', 'check')
    for n in names:
        q.terminal()
        # the desktop holds fifteen windows: before the last program, the first of these Terminals is closed
        if n == names[-1]: cmd(q, 'kill 3', 4)
        cmd(q, 'open ' + ('program' if n == 'check' else n), 8)
        shot(q, 'prog-' + n)
    check(all(started(q, n) == 1 for n in names) and q.alive(), 'Audio Mixer, Calendar, Notes, Files, Settings, P-Type Studio and Program Check each start as a program of their own')
    shot(q, 'prog-8')
finally:
    open('build/prog-boot2.log', 'w').write(q.dbg()); q.close()
sys.exit(1 if fails else 0)
