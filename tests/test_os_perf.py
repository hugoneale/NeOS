#!/usr/bin/env python3
"""The performance monitor in the whole system (shell/perfmon.p, docs/PERFORMANCE.md), in QEMU with four processors. Its answers are read
from the machine's memory: the numbers have to agree with each other, with what was done (a program opened and ended, pictures drawn) and
with the time QEMU itself used. Then a recording is made from the Task Manager and its entries are read one by one.
Run: tests/test_os_perf.py [--built]   (about 3 minutes; --built: build/neos-os.bin is there already)"""
import os, re, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
# where the monitor's tables are: pq_s loads the address of PQS first, and the others follow it as they stand in the source
fn = {n: int(a, 16) for a, n in (l.split() for l in open('build/neos-os.map'))}
code = open('build/neos-os.bin', 'rb').read()[fn['pq_s'] - 0x100000:][:64]
SRC = open('shell/perfmon.p').read()
K = {m[1]: int(m[2]) for m in re.finditer(r'^const (\w+) (\d+)', SRC, re.M)}
order = [(m[1], int(m[2])) for m in re.finditer(r'^static (\w+) (\d+)', SRC, re.M) if m[1] != 'PQREC']
DISK = 'build/perf-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
q = Q(DISK, kernel='build/neos-os.bin', mem='1024', extra=['-smp', '4', '-accel', 'tcg,thread=multi', '-nic', 'none'])
def mem(a, n):
    f = os.path.abspath('build/perf-mem.bin'); q.cmd('pmemsave', val=a, size=n, filename=f); d = open(f, 'rb').read(); os.remove(f); return d
def find():
    """the address in pq_s whose words are those of PQS: readings that go up, and a speed in MHz"""
    for i in range(len(code) - 8):
        for w in ('<I', '<Q'):
            a = struct.unpack_from(w, code, i)[0]
            if 0x100000 < a < 0x40000000 - 300000 and a % 8 == 0:
                v = struct.unpack('<12q', mem(a, 96))
                if 0 < v[0] < 100000 and 0 < v[3] < 100000 and 50 < v[4] < 20000: return a
    raise SystemExit('FAIL the monitor has made no reading')
def table(name, kind='q'):
    a = base
    for n, size in order:
        if n == name: return struct.unpack('<%d%s' % (size // struct.calcsize(kind), kind), mem(a, size))
        a += size
def now(): return table('PQNOW')
def procs():
    t = table('PQP')[512 * table('PQS')[6]:]; return [t[1 + i * 16:17 + i * 16] for i in range(t[0])]
def used():
    f = open('/proc/%d/stat' % q.p.pid).read().rsplit(')', 1)[1].split(); return (int(f[11]) + int(f[12])) / os.sysconf('SC_CLK_TCK')
def events():
    n = table('PQS')[5]; e = table('PQE'); return [e[(i & 255) * 8:(i & 255) * 8 + 8] for i in range(max(1, n - 255), n + 1)]
def app(name): return int(re.search(r'^const %s (\d+)' % name, open('apps/sdk.p').read(), re.M)[1])
try:
    q.wait_for('B', 1, 120); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 200); time.sleep(8)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=3)
    for i in range(5): q.press('ret', settle=2)
    q.sign_in(ACC); time.sleep(3)
    base = find()
    a = now(); time.sleep(5); b = now()
    check(3 <= b[1] - a[1] <= 7 and b[2] - a[2] >= 3, 'a reading a second: %d in 5 seconds' % (b[1] - a[1]))
    check(b[3] == 4 and 1 <= b[4] <= 4, '%d cores, %d in use, %d MHz' % b[3:6])
    check(b[7] > 0 and b[8] >= 50 and b[9] > 0, 'a second: %d switches, %d interrupts, %d system calls' % b[7:10])
    check(900 << 10 < b[11] <= 1 << 20 and abs(b[12] - b[13] - b[14] - b[15]) <= 8 and min(b[13:16]) > 0,
          'memory: %d MiB, taken %d = kernel %d + desktop %d + programs %d' % tuple(v >> 10 for v in b[11:16]))
    check(b[24] == sum(b[25:28]) and b[23] > 0 and b[24] > 100 and 0 <= b[28] <= 1000,
          '%d pictures a second, %.1f ms each: drawing %.1f, putting together %.1f, sending %.1f; %.1f%% of the screen painted' % (b[23], *(v / 1000 for v in b[24:28]), b[28] / 10))
    # what the machine did, seen from outside. Emulated, every busy clock of the guest costs the host its own; the rest costs next to nothing
    n0, u0, t0 = table('PQS')[0], used(), time.time(); time.sleep(12); d = time.time() - t0; u = (used() - u0) / d
    t, s = table('PQT', 'I'), table('PQS')[3]; busy = [t[(s - i) % 600] - 1 for i in range(10)]; g = sum(busy) / 10 * 4 / 1000
    check(abs(g - u) < .25, 'busy: %.2f of a processor by the monitor, %.2f by the host' % (g, u))
    p = procs(); tot = sum(max(r[5], 0) for r in p); x = now()
    check(abs(tot - x[6]) <= max(len(p), 30), 'the processes\' shares add up to the machine\'s: %d and %d tenths of a percent' % (tot, x[6]))
    names = {(r[0], r[4]) for r in p}
    check({(0, 0), (0, 5), (0, 2)} <= names, 'the desktop, the kernel and the files are in the list')
    # a program of its own: calculator
    A = app('A_CALC'); e0 = table('PQS')[5]
    q.key('meta_l'); time.sleep(2); q.typ('calc'); time.sleep(2); q.press('ret', settle=6)
    row = [r for r in procs() if r[0] == 2 and r[4] == A]
    check(len(row) == 1 and row[0][1] > 0 and row[0][6] > 50 and row[0][6] < 20000 and row[0][11] > 0 and row[0][3] > 0,
          'Calculator has a row: %s' % (row[0][1:15],) if row else 'Calculator has a row: none, there are %s' % sorted(names))
    q.key('alt', 'f4'); time.sleep(5)
    ev = [e for e in events() if e[0] > e0 and e[4] == A]; kinds = [e[2] for e in ev]
    check(1 in kinds and 6 in kinds and 7 in kinds and 2 in kinds, 'it began, opened, closed and ended: %s' % kinds)
    end = [e for e in ev if e[2] == 2]
    check(bool(end) and end[0][6] >= 0 and end[0][7] > 50, 'what it had: %s ms of processor time, at most %s KiB' % (end[0][6:8] if end else ('?', '?')))
    check(not [r for r in procs() if r[0] == 2 and r[4] == A], 'and its row is gone')
    if '--shot' in sys.argv: q.shot(sys.argv[sys.argv.index('--shot') + 1])
finally: q.close(); os.remove(DISK)
sys.exit('%d failed' % len(fails) if fails else 0)
