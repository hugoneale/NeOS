#!/usr/bin/env python3
"""Boots the NeOS kernel in QEMU and checks it: the full self-test run, forced exceptions and panic bundles,
and keyboard and mouse input arriving through the interrupt layer.   python3 tests/test_kernel.py"""
import json, os, socket, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')

def qemu(args=(), mem='1G', append=None, qmp=None):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', mem, '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot']
    if append: cmd += ['-append', append]
    if qmp: cmd += ['-qmp', 'unix:%s,server,nowait' % qmp]
    return subprocess.Popen(cmd + list(args), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

def run(append=None, mem='1G', timeout=120):
    p = qemu(append=append, mem=mem)
    try: out, _ = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
    code = p.returncode
    return out, ((code - 1) // 2 if code and code & 1 else code)

fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

# 1. the whole self-test run, with RAM above 4 GiB
out, rc = run(mem='6G')
oks = [l for l in out.splitlines() if l.startswith('ok  ')]
check('boot self tests (6 GiB guest)', rc == 0 and 'all tests passed' in out and 'FAIL' not in out, out[-1500:])
check('at least 20 kernel tests ran', len(oks) >= 20, '%d ok lines' % len(oks))
check('frames above 4 GiB were exercised', 'no RAM above 4 GiB' not in out)
out, rc = run(mem='256M')
check('boot self tests (256 MiB guest)', rc == 0 and 'all tests passed' in out, out[-1500:])

# 2. forced faults end in a panic bundle with the right vector and exit status 7 (or 9 for kernel panics)
for mode, vec, status in [('ud', '06', 7), ('gp', '0d', 7), ('pf', '0e', 7), ('nl', '0e', 7), ('wp', '0e', 7), ('so', '08', 7)]:
    out, rc = run(append='panic=' + mode, mem='512M')
    ok = 'NEOS-PANIC 1' in out and 'vec=' + vec in out and 'END-PANIC' in out and rc == status
    check('panic bundle for panic=' + mode, ok, out[-800:])
out, rc = run(append='panic=df', mem='512M')
check('double free caught by the heap', 'reason=01' in out and rc == 9, out[-500:])
out, rc = run(append='panic=wp', mem='512M')
check('write to kernel code faults (cr2 = 0x100000)', 'cr2=0000000000100000' in out)
out, rc = run(append='panic=ud', mem='512M')
check('bundle has registers and a backtrace', 'rax=' in out and 'bt: ' in out and 'cr3=' in out)

# 3. keyboard and mouse through IRQ 1 and IRQ 12
sock = '/tmp/neos-test-qmp.sock'
if os.path.exists(sock): os.remove(sock)
p = qemu(append='kbtest', mem='256M', qmp=sock)
for _ in range(100):
    if os.path.exists(sock): break
    time.sleep(0.1)
s = socket.socket(socket.AF_UNIX); s.connect(sock); f = s.makefile('rw'); f.readline()
def qcmd(c):
    try:
        f.write(json.dumps({'execute': 'human-monitor-command', 'arguments': {'command-line': c}}) + '\n'); f.flush()
    except OSError:
        pass   # the kernel has seen enough input and powered the VM off
f.write(json.dumps({'execute': 'qmp_capabilities'}) + '\n'); f.flush(); f.readline()
buf = ''
t0 = time.time()
import select
while 'R' not in buf.splitlines() and time.time() - t0 < 90:
    r, _, _ = select.select([p.stdout], [], [], 0.5)
    if r: buf += os.read(p.stdout.fileno(), 4096).decode(errors='replace')
time.sleep(0.5)
for k in ['a', 'b', 'c', 'd']:
    qcmd('sendkey ' + k); time.sleep(0.15)
for i in range(6):
    qcmd('mouse_move 8 -5'); time.sleep(0.15)
    qcmd('mouse_button 1'); time.sleep(0.1)
    qcmd('mouse_button 0'); time.sleep(0.1)
try:
    rest, _ = p.communicate(timeout=30)
except subprocess.TimeoutExpired:
    p.kill(); rest, _ = p.communicate()
buf += rest
kb = [l for l in buf.splitlines() if l.startswith('K')]
ms = [l for l in buf.splitlines() if l.startswith('M')]
check('keyboard scancodes arrive (>= 4)', len(kb) >= 4, buf[-600:])
check('mouse packets arrive (>= 2)', len(ms) >= 2, buf[-600:])
check('key a make code is 0x1c (scan set 2)', any(l == 'K1c' for l in kb), '\n'.join(kb))

print('\n%d failed' % len(fails) if fails else '\nall kernel tests passed')
sys.stdout.flush()
os._exit(1 if fails else 0)
