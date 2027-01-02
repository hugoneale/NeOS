#!/usr/bin/env python3
"""What the driver for AMD's Ryzen graphics (gpu/amd.p) does when it must not or cannot draw, on the stand-in of tests/amd:
  a chip with a real laptop's numbers is left alone: not one register is written (until AM_ON in gpu/amd.p is set),
  a chip that takes its firmware and then never answers is given up, its display put back as it was, and the processor draws.
That it draws the right picture is tests/test_gpu.py OUT amd.
Run: NEOS_QEMU_AMD=<the QEMU of tests/amd/build.sh> python3 tests/test_amd.py   (needs build/neos-os.bin; about a minute)"""
import os, re, struct, subprocess, sys, threading, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tests')
from qemu_driver import Q
if 'NEOS_QEMU_AMD' not in os.environ: print('SKIP: NEOS_QEMU_AMD does not name a QEMU with the stand-in (tests/amd/build.sh)'); sys.exit(0)
fails = 0
def check(name, ok, note=''):
    global fails; fails += not ok; print(('PASS ' if ok else 'FAIL ') + name + (': ' + note if note else ''), flush=True)
C = dict(l.split()[1:3] for l in open('gpu/amd/renoir-start.txt') if l.startswith('const '))
def run(name, how, got):
    d = 'build/amd/' + name; os.makedirs(d, exist_ok=True); f = {k: os.path.abspath(d + '/' + k) for k in ('vram', 'regs', 'log')}
    for p in f.values(): open(p, 'wb').close()
    subprocess.run([sys.executable, 'tools/mkdisk.py', 'build/amd-%s.img' % name], check=True, stdout=subprocess.DEVNULL); q = None
    try:
        q = Q('build/amd-%s.img' % name, kernel='build/neos-os.bin', sock='/tmp/neos-amd-%s-%d.sock' % (name, os.getpid()), log='/tmp/neos-amd-%s-%d.log' % (name, os.getpid()),
              qemu=(os.environ['NEOS_QEMU_AMD'], '-L', '/usr/share/qemu', '-L', '/usr/share/seabios', '-L', '/usr/lib/ipxe/qemu'),
              extra=('-device', 'neos-lucienne,%s,%s' % (how, ','.join('%s=%s' % x for x in f.items()))))
        q.wait_for('B', 1, 90); time.sleep(1); q.typ('NeOS-Quantum-2026'); q.press('ret'); time.sleep(1); q.typ('NeOS-Quantum-2026'); q.press('ret'); t = time.time()
        while not re.search(r'G[01]', q.dbg()) and time.time() - t < 90: time.sleep(.2)
        m = re.search(r'G([01])', q.dbg()); got['driver'] = m and m.group(1); n = q.count('.'); time.sleep(4); got['frames'] = q.count('.') - n
        r = open(f['regs'], 'rb').read(); reg = lambda k: struct.unpack_from('<I', r, int(C[k]) + int(C['RA_HUBP_STEP']))[0]
        got['shown'] = reg('RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS_HIGH'), reg('RA_HUBPREQ0_PRIMARY_SURFACE_ADDRESS'); got['halted'] = struct.unpack_from('<I', r, int(C['RA_CP_ME_CNTL']))[0]
        got['log'] = open(f['log']).read(); got['dbg'] = q.dbg()[-300:]
    except Exception as e: got['error'] = repr(e)
    finally:
        if q: q.close()
real, dead = {}, {}
T = [threading.Thread(target=run, args=a) for a in (('real', 'real=on', real), ('dead', 'dead=on', dead))]
for t in T: t.start()
for t in T: t.join()
for n, g in (('a real chip', real), ('a chip that never answers', dead)):
    check('%s: NeOS starts and the processor draws' % n, 'error' not in g and g['driver'] == '0' and g['frames'] > 3, g.get('error') or '%d frames in four seconds' % g['frames'])
check('a real chip: nothing was written to it', real.get('log') == '', repr(real.get('log', ''))[:200])
log = dead.get('log', '')
check('a chip that never answers: it had its firmware, and its display is as it was', log.count('firmware') == 9 and dead.get('shown') == (0xf4, 0), str(dead.get('shown')))
check('... it is stopped and the security processor let go', dead.get('halted', 0) & 0x15000000 == 0x15000000 and 'memory back' in log and log.rstrip().endswith('psp ring gone') and 'ERR' not in log, log[-120:].replace('\n', ' | '))
print('amd: all passed' if not fails else 'amd: %d failed' % fails); sys.exit(fails > 0)
