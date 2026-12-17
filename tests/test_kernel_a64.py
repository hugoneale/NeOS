#!/usr/bin/env python3
"""Boots the AArch64 kernel in QEMU's virt machine and checks it: the full self-test run (platform, timer through the
GIC, memory, heap, scheduler, capabilities, IPC) and forced faults ending in a panic bundle with the right exception class.
Needs qemu-system-aarch64 and build/neos-a64.img (tools/build_a64.sh).   python3 tests/test_kernel_a64.py"""
import os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG = os.path.join(ROOT, 'build', 'neos-a64.img')

def run(append=None, mem='256M', timeout=120):
    cmd = ['qemu-system-aarch64', '-M', 'virt,gic-version=2', '-cpu', 'max', '-m', mem, '-nographic', '-no-reboot',
           '-semihosting-config', 'enable=on,target=native', '-kernel', IMG]
    if append: cmd += ['-append', append]
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.stdout, p.returncode
    except subprocess.TimeoutExpired as e:
        return (e.stdout or b'').decode() + '\n<<timeout>>', -1

fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

for mem in ('256M', '1G'):
    out, rc = run(mem=mem)
    check(f'boot self tests ({mem} guest)', rc == 0 and 'all tests passed' in out and 'FAIL' not in out, out[-1500:])
    if mem == '256M':
        n = len([l for l in out.splitlines() if l.startswith('ok  ')])
        check('at least 20 kernel tests ran', n >= 20, f'{n} ok lines')
out, rc = run(mem='1G')
check('RAM size comes from the device tree', 'size MiB 1024' in out, out[:400])

for mode, ec, name, extra in [('ud', 'ec=3c', 'brk (trap)', ''), ('nl', 'ec=25', 'data abort', 'far=0000000000000000'),
                              ('pf', 'ec=25', 'data abort', 'far=0000000300000000'), ('wp', 'ec=25', 'data abort', 'esr=000000009600004f'),
                              ('so', 'ec=25', 'data abort', 'far=00000048')]:
    out, rc = run(append='panic=' + mode, mem='512M')
    ok = 'NEOS-PANIC 1' in out and ec in out and name in out and extra in out and 'END-PANIC' in out and rc == 7
    check('panic bundle for panic=' + mode, ok, out[-900:])
out, rc = run(append='panic=df')
check('double free caught by the heap (exit 9)', 'reason=01' in out and rc == 9, out[-500:])
out, rc = run(append='panic=ud')
check('bundle has registers, pc and tick', 'x0=' in out and 'x30=' in out and 'pc=' in out and 'tick=' in out)
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
