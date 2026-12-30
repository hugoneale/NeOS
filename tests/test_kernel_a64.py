#!/usr/bin/env python3
"""Boots the NeOS AArch64 kernel (tools/build_a64.sh) in QEMU's `virt` machine and checks it: the self-test run on
several machines, programs outside the kernel, forced faults and their panic bundles.   python3 tests/test_kernel_a64.py
The memory, thread, message and program tests are the same source as on x86 (kernel/ktest2.p, ktest3.p, ktest7.p)."""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG = os.path.join(ROOT, 'build', 'neos-a64.img')

def run(append=None, mem='512M', machine='virt', cpu='cortex-a72', timeout=240, cpus=1):
    cmd = ['qemu-system-aarch64', '-M', machine, '-cpu', cpu, '-m', mem, '-smp', str(cpus), '-display', 'none', '-serial', 'stdio', '-monitor', 'none',
           '-chardev', 'null,id=dbg', '-semihosting-config', 'enable=on,target=native,chardev=dbg', '-kernel', IMG]
    if append: cmd += ['-append', append]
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

# 1. the whole self-test run
out, rc = run(mem='256M')
oks = [l for l in out.splitlines() if l.startswith('ok  ')]
check('boot self tests (256 MiB guest)', rc == 0 and 'all tests passed' in out and 'FAIL' not in out, out[-1500:])
check('at least 45 kernel tests ran (%d)' % len(oks), len(oks) >= 45)
for want in ['the kernel runs at EL1', 'the device tree gives memory and the command line', 'timer interrupts reach the kernel through the gic',
             'the nanosecond clock moves with the timer', 'a call to something outside the kernel that is not there returns',
             'frame allocator accounting', 'null page is unmapped, kernel code is mapped', 'heap and frame counts return to their start',
             'a real-time thread preempts the running one', 'call and reply between two threads', 'revoking an endpoint kills every capability',
             'exited threads give their stacks back', 'a yield enters the kernel and returns',
             'a ring 3 process runs and exits', 'write() copies text out of the process', 'a kernel address passed to write() is refused',
             'thirteen ways to pass memory that is not', "a length past the kernel's own buffer is refused", 'three starts of one program do not all get',
             'a package signed by NeOS is taken', "a package signed with somebody else's key is refused", 'a packaged program gets the rights its signed heading names',
             'ring 3 reading kernel memory is a page fault', 'ring 3 running cli is a protection fault', 'ring 3 reading cr3 is a protection fault',
             'ring 3 writing its own code page', 'two processes use the same addresses', 'mmap gives zeroed', 'sleep from ring 3',
             'a ring 3 program opens a window', 'a program that never ends is ended from outside', 'two programs talk over a link',
             'four processes run at once', 'process memory is all returned']:
    check(want, 'ok  ' + want in out, out[-1200:])
check('user faults were logged and the kernel went on', out.count('user process fault: pid') == 4, out[-1200:])
m = re.search(r'pmm: usable frames (\d+)', out)
check('memory comes from the device tree (256 MiB: %s frames)' % (m and m.group(1)), bool(m) and 55000 < int(m.group(1)) < 65536)

# 2. other machines: RAM above 4 GiB, a newer processor, a start at EL2 (as real boards and their firmware do), one at EL1 under
#    secure firmware. QEMU's own EL2 and EL3 have nothing that answers a firmware call: the kernel must get past that
out, rc = run(mem='6G')
check('boot self tests (6 GiB guest)', rc == 0 and 'all tests passed' in out and 'FAIL' not in out, out[-1500:])
check('frames above 4 GiB were exercised', 'no RAM above 4 GiB' not in out)
for name, kw in [('Cortex-A76, the processor of a Raspberry Pi 5', dict(cpu='cortex-a76')), ('newest processor model', dict(cpu='max')),
                 ('started at EL2', dict(machine='virt,virtualization=on')), ('with EL3 present', dict(machine='virt,secure=on'))]:
    out, rc = run(**kw)
    check('boot self tests (%s)' % name, rc == 0 and 'all tests passed' in out and 'FAIL' not in out, out[-1500:])

# 2a. several processors: the others are named in the device tree and started through the firmware
for n in (2, 4, 8):
    out, rc = run(cpus=n)
    check('boot self tests (%d CPUs)' % n, rc == 0 and 'all tests passed' in out and 'FAIL' not in out, out[-1500:])
    check('%d CPUs online' % n, 'smp: cpus online %d' % n in out)
    if n == 4:
        for want in ['every application processor reports in', 'one worker per cpu meets the others', 'a spin lock keeps a shared counter exact',
                     'atomic adds from every cpu are exact', 'unpinned threads spread over more than one cpu', 'four processes run at once']:
            check(want, 'ok  ' + want in out, out[-1200:])
out, rc = run(append='panic=ud', cpus=4)
check('panic bundle with 4 CPUs running', 'NEOS-PANIC 1' in out and 'vec=06' in out and rc == 7, out[-800:])

# 3. forced faults end in a panic bundle with the right kind and exit status 7 (9 for the kernel's own panics). An address no
#    processor has (gp) is a page fault here; a stack that runs out (so) hits the guard page below it, and is still reported,
#    because faults are taken on a stack of their own
for mode, vec in [('ud', '06'), ('gp', '0e'), ('pf', '0e'), ('nl', '0e'), ('wp', '0e'), ('so', '0e')]:
    out, rc = run(append='panic=' + mode)
    ok = 'NEOS-PANIC 1' in out and 'vec=' + vec in out and 'END-PANIC' in out and rc == 7
    check('panic bundle for panic=' + mode, ok, out[-800:])
    if mode == 'so':
        m = re.search(r'far=([0-9a-f]{16})', out); far = int(m.group(1), 16) if m else 0
        check('the stack overflow stopped in the guard page under a thread stack (%x)' % far, 0x4800000000 <= far < 0x4900000000 and far & 0x1ffff < 0x1000)
    if mode == 'wp':
        check('write to kernel code faults (far = start of the image)', 'far=0000000040080000' in out, out[-800:])
    if mode == 'ud':
        check('bundle has registers and the return address', 'x0=' in out and 'x30=' in out and 'bt: ' in out and 'lr=' in out, out[-800:])
out, rc = run(append='panic=df')
check('double free caught by the heap', 'reason=01' in out and rc == 9, out[-500:])

print('\n%d failed' % len(fails) if fails else '\nall AArch64 kernel tests passed')
sys.exit(1 if fails else 0)
