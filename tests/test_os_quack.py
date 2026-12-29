#!/usr/bin/env python3
"""Quack names what stopped the kernel, after the restart (roadmap 5.3). The kernel is made to stop by a real fault (the
`stoptest` switch: a read through the page that is never there, a minute after the desktop came up) and leaves its record on
the drive. After the restart the kernel's report names the function, and the repair circuit, started from the Terminal, has
Quack read the record through its own tools: the report Quack files (in /home/neo/Reports, copied to the serial line) names
the function too. The expected name is not taken from NeOS: it is looked up here, in the list P-Type wrote when it built the
kernel (build/neos-os.map), from the address the stopping kernel printed.
Run: tests/test_os_quack.py   (about 10 minutes without KVM)"""
import bisect, os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
if not os.path.exists('build/neos-os.map'):
    print('SKIP this P-Type does not write a map of the kernel yet: a stop is reported by address alone'); sys.exit(0)
DISK, SER = 'build/os-quack-test.img', 'build/os-quack-serial%d.log'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what, detail=''):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok:
        fails.append(what)
        if detail: print(detail)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def marks(q, m, n, t):
    end = time.time() + t
    while time.time() < end:
        if q.dbg().count('<' + m) >= n: return True
        time.sleep(0.5)
    return False
def serial(n): return open(SER % n, errors='replace').read().replace('\r', '') if os.path.exists(SER % n) else ''
def report(text, kind):
    i = text.rfind('NeOS report, format 1\n' + kind + ': ')
    if i < 0: return None
    body = text[i:].split('\n\n')[0].split('\n')
    r = {'lines': body}
    for l in body[1:]:
        if ': ' in l: k, v = l.split(': ', 1); r[k] = v
    return r
def start(n, append=''):
    if os.path.exists(SER % n): os.remove(SER % n)
    extra = ['-smp', '2', '-cpu', 'max', '-netdev', 'user,id=n0', '-device', 'e1000,netdev=n0', '-serial', 'file:' + SER % n]
    if append: extra += ['-append', append]
    return Q(DISK, kernel='build/neos-os.bin', extra=extra)
syms = sorted((int(l.split()[0], 16), l.split()[1]) for l in open('build/neos-os.map') if len(l.split()) == 2)
def name_of(addr):
    i = bisect.bisect_right([a for a, _ in syms], addr) - 1
    return syms[i][1] if i >= 0 else '?'

# ---------------------------------------------------------------- first start: the kernel stops
q = start(1, 'stoptest')
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    t0 = time.time()
    while time.time() - t0 < 240 and 'END-PANIC' not in serial(1): time.sleep(1)
    s1 = serial(1)
    check('NEOS-PANIC' in s1 and 'END-PANIC' in s1, 'the kernel stopped by a real fault')
    time.sleep(3)
finally:
    q.close()
rip = [l for l in serial(1).split('\n') if l.startswith('rip=')]
rip = int(rip[-1].split()[0][4:], 16) if rip else 0
want = name_of(rip)
print('the stop was at 0x%x, which the build\'s own list puts in: %s' % (rip, want))

# ---------------------------------------------------------------- second start: the reports
q = start(2)
try:
    q.wait_for('A', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.sign_in(ACC)
    check(until(q, 'z1', t=90), 'after the restart NeOS wrote the kernel\'s report')
    r = report(serial(2), 'kernel')
    check(bool(r) and r.get('function') == want, 'the kernel\'s report names the function the stop was in (%s)' % want, repr(r))
    cn = [l for l in (r['lines'] if r else []) if l.startswith('called from, by name:')]
    check(bool(cn) and len(cn[0].split()) >= 7, 'and who called whom, by name', repr(cn))
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    q.typ('circuit repair'); q.press('ret')
    check(marks(q, '1', 1, 30), 'the repair circuit starts')
    check(marks(q, 'u', 1, 300), 'Quack read the record through its tools and filed a report')
    time.sleep(2)
    r = report(serial(2), 'agent')
    check(bool(r) and r.get('agent') == 'Quack', 'the report is Quack\'s, in the format every report has', repr(r))
    check(bool(r) and r.get('what happened', '').endswith(' in ' + want[:16]),
          'Quack names the function the kernel stopped in (%s)' % want[:16], repr(r))
    check(marks(q, '4', 1, 300), 'the repair circuit runs to its end')
    check(q.dbg().count('<u') == 1, 'one stop, one report from Quack')
finally:
    open('build/os-quack-boot2.log', 'w').write(q.dbg()); q.close()
sys.exit(1 if fails else 0)
