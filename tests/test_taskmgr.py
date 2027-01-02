#!/usr/bin/env python3
"""The Task Manager: its pages, the recorder and its report, and what the desktop shows of both (docs/APPS.md, "Task Manager").
First the program itself (build/prog/taskmgr.bin) with a desktop and readings made up by tests/taskfake.py, then the whole desktop as a
Linux program with the made-up monitor of tests/perffake.p, whose recorder runs 600 times too fast. No virtual machine.
Run: python3 tests/test_taskmgr.py"""
import os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(ROOT, 'tests'), os.path.join(ROOT, 'tools')]; os.chdir(ROOT)
bad = 0
def check(ok, what):
    global bad
    print(('PASS ' if ok else 'FAIL ') + what, flush=True); bad += not ok

env = dict(os.environ, PRF='tests/perffake.p', SIM='build/neos-sim-perf')
for c, e in ((['tools/build_sim.sh'], env), (['tools/build_progs.sh'], dict(os.environ, ONE='taskmgr'))):
    r = subprocess.run(c, env=e, capture_output=True, text=True)
    if r.returncode: sys.exit('%s failed\n%s' % (c[0], (r.stdout + r.stderr)[-2000:]))
import taskfake, shot
from shotlib import Sc

# ---------------------------------------------------------------- the program
def desk(**k):
    d = taskfake.Desk(**k); d.start(); d.next(30); return d
D = desk()
check(D.sees('Overview') and D.sees('Busiest now') and D.sees('14.2%'), 'it opens with the Overview and the numbers it was given')
for hit, name, words in ((30, 'Processes', ('Browser', 'Wake-ups')), (31, 'Performance', ('Page faults',)), (35, 'Services', ('Network service',)), (36, 'History', ('Browser',)),
                         (32, 'Agents', ('Agents',)), (33, 'Circuits', ('Circuits',)), (37, 'Recordings', ('Start recording',)), (38, 'Options', ('Rows close together',))):
    D.push(hit); D.p.key(0)
    check(all(D.sees(w) for w in words), '%s shows %s' % (name, ' and '.join(words)))
D.push(31)
for m, w in enumerate(('System calls', 'Kernel', 'Read', 'Down', 'Slowest', '86%')):
    D.push(400 + m); D.p.key(0); check(D.sees(w), 'Performance, page %d: %s' % (m + 1, w))
D.push(30); D.push(41); D.p.type('brow'); D.p.key(0)
check(D.sees('Browser') and not D.sees('Sound service'), 'typing in the search leaves only the processes with that name')
D.push(34); D.push(440); D.p.key(0); check(D.sees('Done'), 'Edit layout opens')
D.push(441); D.push(38); D.push(90)
check(any('layout' in f[2] for f in D.fs.n.values()), 'and what is chosen is kept in a file')
# a recording of 36 minutes: the browser slowed the screen, an agent worked, the sound service was started again
D = desk(); D.push(37); D.push(532); D.next(3); D.p.key(0)
check(D.sees('Recording') and D.sees('Mark this moment'), 'Start recording starts the recorder')
D.recn = 2160; D.push(533); D.next(1); D.read(); D.p.key(0)
rep = next((f[3].decode('latin1') for f in D.fs.n.values() if f[2].startswith('Recording ')), '')
check('NeOS performance report' in rep and len(rep) > 2000, 'when it ends the report is saved by itself (%d letters)' % len(rep))
check('Browser slowed the screen' in rep, 'it says which app slowed the screen')
check('Sound service was started again' in rep, 'and that a service was started again')
check('Measured' in rep or 'measured' in rep, 'every reason says how sure it is')
check(not re.search(r'https?://|/home/', rep), 'no page address and no path is in it')
D.push(620); D.p.key(0); check(D.sees('Browser'), 'a moment opens with what ran then')
N = desk(files=D.fs); N.push(37); N.p.key(0); N.push(600); N.next(1); N.p.key(0)
check(N.sees('Browser slowed the screen'), 'opened anew, the earlier report can be read again')
for w, h in ((620, 640), (980, 620)):
    S = desk(w=w, h=h)
    for hit in range(30, 39): S.push(hit); S.p.key(0)
    check(all(0 <= x < w and 0 <= y < h for x, y, v in S.p.texts()), 'every page fits in %d x %d' % (w, h))
P = desk(monitor=False)
for hit in range(30, 39): P.push(hit); P.p.key(0)
P.push(37); P.push(532); P.p.key(0); check(P.sees('no performance'), 'without a monitor it says that it cannot record')

# what a program asks the desktop to draw goes by a number (apps/prog.p): no two have the same, and the curves send the one it knows
UL = re.findall(r'^const (UL_\w+) (\d+)', open('apps/prog.p').read(), re.M)
check(len({n for _, n in UL}) == len(UL), 'every drawing of a program has a number of its own')
check('pl_put(%s |' % dict(UL)['UL_GRAPH'] in open('prog/ptasks.p').read(), 'a program asks for its curves by the number the desktop knows')

# ---------------------------------------------------------------- the desktop
def run(what, sc):
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + sc.c) + '\n').encode()
    r = subprocess.run(['build/neos-sim-perf'], input=data, capture_output=True)
    check(r.returncode == 0, what + ('' if r.returncode == 0 else '  ' + r.stderr.decode()[-200:]))
PERF, TASK = 29, 2 * 128          # the setting that says what stands on the desktop; the first window opened
opts = lambda: Sc().app('task').t(20).click(232, 913)
run('Options puts the processor in the top bar and the strip on the desktop, and takes them away', opts().click(950, 583).check(13, PERF, 1).click(950, 635).check(13, PERF, 3).click(950, 583).check(13, PERF, 2).click(950, 635).check(13, PERF, 0))
run('the pin of the strip takes it away', opts().click(950, 635).t(4).check(13, PERF, 2).click(35, 970).check(13, PERF, 0))
run('the reading in the top bar opens the System Monitor', opts().click(950, 583).t(40).click(1290, 33).t(4).check(6, 3, 1))
rec = lambda: Sc().app('task').t(20).click(232, 476).t(4).click(1250, 539).t(40)
run('Start recording, and Stop under the red time brings the report', rec().click(1250, 33).t(10).click(1230, 290).t(90).check(11, TASK + 50, 1))
run('after 30 minutes the reminder stops it and opens the Task Manager when that was closed', rec().click(1411, 126).t(10).check(6, 2, 0).t(90).click(1770, 234).t(60).check(6, 2, 1))
run('Keep recording leaves it running', rec().click(1411, 126).t(100).click(1560, 234).t(4).check(6, 2, 0))
print('FAILED %d' % bad if bad else 'all Task Manager tests passed'); sys.exit(bool(bad))
