#!/usr/bin/env python3
"""Twin Core, steps T1 to T3 (kernel/hv.p, kernel/hvdev.p, docs/TWIN.md): boots the kernel on an emulated AMD processor and checks that a guest runs
beside NeOS and is held in: its own memory only, no register or port of the host, no guest of its own, and the processor back
whenever its time is up. Also on two and four CPUs, and on a processor that cannot run a guest.   python3 tests/test_hv.py"""
import os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')

def run(cpu, cpus=1, timeout=400):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '512M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-cpu', cpu, '-smp', str(cpus)]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
    try: out, _ = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
    return out, p.returncode

fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

WANT = ['a guest runs in its own processor mode and halts', "the guest's console text reaches NeOS",
        'registers go into the guest and come back', 'the guest sees NeOS as its hypervisor', "the guest's arithmetic is right",
        'a guest that reaches outside its memory is stopped at that address',
        'a guest without paging of its own cannot reach outside its memory either',
        'a guest that never stops is stopped when its time is up', 'NeOS kept its interrupts while that guest held them off',
        'a guest that reads a register of the host gets a fault, not the value', 'a guest cannot start a guest of its own',
        'a guest hands NeOS a result', "two guests with the same addresses do not see each other's memory",
        'a fifth guest is refused', 'guest memory is all returned',
        # T2
        'a 64-bit guest runs with all 64 bits of its registers and memory', 'a guest reads and writes its own special registers',
        "and the host's are as they were", 'two guests taking turns each keep their own vector registers',
        # T3
        'a guest sets its timer, sleeps and is woken by five of its own interrupts', "and they came at the guest timer's pace",
        'an interrupt that comes while the guest has them off arrives the moment it lets them in',
        'a guest sets up its serial port and its text arrives']

# 1. a processor with AMD-V and nested paging, one CPU
out, rc = run('max')
tail = out[-2500:]
check('the kernel finds AMD-V with nested paging', 'twin: AMD-V with nested paging' in out, tail)
check('all boot self tests pass with the guests in them', rc == 1 and 'all tests passed' in out and 'FAIL' not in out, tail)
for w in WANT:
    check(w, 'ok  ' + w in out, tail)
check('the text came from inside the guest', 'twin: the guest wrote: hello from the guest' in out, tail)
# either the processor keeps an unpaged guest apart, or NeOS knows it does not and lets none in: one of the two lines must be there
check('NeOS found out how this processor treats a guest without paging',
      ('is kept apart by this processor' in out) != ('such guests are refused' in out), tail)

# 2. two and four CPUs: a guest also runs on a CPU that is not the first
for n in (2, 4):
    out, rc = run('max', cpus=n)
    check('%d CPUs: all self tests pass' % n, rc == 1 and 'all tests passed' in out and 'FAIL' not in out, out[-2500:])
    check('%d CPUs: a guest runs on another processor' % n, 'ok  a guest runs on another processor' in out, out[-2500:])

# 3. a processor without AMD-V: said in words, no guest, everything else as before
out, rc = run('qemu64,-svm')
check('without AMD-V the kernel says why', 'twin: this processor cannot run a guest: it has no AMD-V' in out, out[-2500:])
check('and starts no guest', 'ok  without AMD-V the kernel says so and starts no guest' in out, out[-2500:])
check('and its other self tests pass', rc == 1 and 'all tests passed' in out and 'FAIL' not in out, out[-2500:])
# 4. AMD-V but no nested paging: refused too, because without it a guest's memory cannot be kept apart
out, rc = run('max,-npt')
check('AMD-V without nested paging is refused', 'cannot run a guest: it has no nested paging' in out and 'all tests passed' in out, out[-2500:])

print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
