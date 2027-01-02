#!/usr/bin/env python3
"""What the driver for AMD's Ryzen graphics (gpu/amd.p) does when it must not or cannot draw, on the stand-in of tests/amd:
  a chip with a real laptop's numbers is left alone: not one register is written (until AM_ON in gpu/amd.p is set),
  the start-up log reads such a chip and says what it found, and still writes nothing,
  a chip that takes its firmware and then never answers is given up, its display put back as it was, and the processor draws.
That it draws the right picture is tests/test_gpu.py OUT amd.
Run: NEOS_QEMU_AMD=<the QEMU of tests/amd/build.sh> python3 tests/test_amd.py   (needs build/neos-os.bin; for the log also\ngrub-mkrescue, grub-efi-amd64-bin, xorriso, mtools and ovmf; about two minutes)"""
import os, re, shutil, struct, subprocess, sys, threading, time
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
def look(got):
    """a PC with UEFI and the real laptop's numbers, started with the log: a small disc with nothing but the kernel file, its drive inside"""
    d = 'build/amd/log'; shutil.rmtree(d, ignore_errors=True); os.makedirs(d + '/iso/boot/grub'); f = {k: os.path.abspath(d + '/' + k) for k in ('vram', 'regs', 'log')}; q = None
    for p in f.values(): open(p, 'wb').close()
    try:
        for c in (['tools/mkdisk.py', 'build/amd-log.img', '2'], ['tools/mkiso_image.py', 'build/neos-os.bin', 'build/amd-log.img', d + '/k'], ['tools/mb2wrap.py', d + '/k', d + '/iso/boot/neos.bin']): subprocess.run([sys.executable, *c], check=True, stdout=subprocess.DEVNULL)
        open(d + '/iso/boot/grub/grub.cfg', 'w').write('insmod all_video\nmultiboot2 /boot/neos.bin bootlog\nset gfxpayload=1920x1080x32,auto\nboot\n')
        subprocess.run(['grub-mkrescue', '-o', d + '/neos.iso', d + '/iso'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        code = next(p for p in ('/usr/share/OVMF/OVMF_CODE_4M.fd', '/usr/share/OVMF/OVMF_CODE.fd') if os.path.exists(p)); out = os.path.abspath(d + '/dbg')
        q = subprocess.Popen([os.environ['NEOS_QEMU_AMD'], '-L', '/usr/share/qemu', '-L', '/usr/share/seabios', '-L', '/usr/lib/ipxe/qemu', '-M', 'q35', '-cpu', 'max', '-m', '2048', '-vga', 'none', '-display', 'none', '-device', 'ramfb', '-no-reboot', '-nic', 'none',
            '-drive', 'if=pflash,format=raw,readonly=on,file=' + code, '-cdrom', d + '/neos.iso', '-debugcon', 'file:' + out, '-device', 'neos-lucienne,real=on,' + ','.join('%s=%s' % x for x in f.items())])
        t = time.time(); text = lambda: open(out, errors='replace').read() if os.path.exists(out) else ''
        while 'Press a key' not in text() and time.time() - t < 150: time.sleep(.5)
        got['text'], got['log'] = text(), open(f['log']).read()
    except Exception as e: got['error'] = repr(e)
    finally:
        if q: q.kill(); q.wait()
real, dead, log_ = {}, {}, {}
T = [threading.Thread(target=run, args=a) for a in (('real', 'real=on', real), ('dead', 'dead=on', dead))]; tools = shutil.which('grub-mkrescue') and os.path.isdir('/usr/lib/grub/x86_64-efi')
if tools: T.append(threading.Thread(target=look, args=(log_,)))
for t in T: t.start()
for t in T: t.join()
for n, g in (('a real chip', real), ('a chip that never answers', dead)):
    check('%s: NeOS starts and the processor draws' % n, 'error' not in g and g['driver'] == '0' and g['frames'] > 3, g.get('error') or '%d frames in four seconds' % g['frames'])
check('a real chip: nothing was written to it', real.get('log') == '', repr(real.get('log', ''))[:200])
if tools:
    l = re.findall(r'^    (AMD graphics|memory|screen|security|engine|NeOS.s own driver could)(.*)', log_.get('text', ''), re.M); n = [len(re.findall(r'\b[0-9a-f]{8}\b', x[1])) for x in l]
    check('the start-up log: it says what the chip has', [x[0][:6] for x in l] == ['AMD gr', 'memory'] + ['screen'] * 4 + ['securi', 'engine', 'NeOS\'s'] and n == [2, 4, 7, 7, 7, 7, 4, 6, 0] and 'draw on this screen: 1920x1080' in l[-1][1], log_.get('error') or ' | '.join(a + b for a, b in l))
    check('... and nothing was written to it', log_.get('log') == '', repr(log_.get('log', ''))[:200])
else: print('SKIP the start-up log: no grub-mkrescue with the UEFI part')
log = dead.get('log', '')
check('a chip that never answers: it had its firmware, and its display is as it was', log.count('firmware') == 9 and dead.get('shown') == (0xf4, 0), str(dead.get('shown')))
check('... it is stopped and the security processor let go', dead.get('halted', 0) & 0x15000000 == 0x15000000 and 'memory back' in log and log.rstrip().endswith('psp ring gone') and 'ERR' not in log, log[-120:].replace('\n', ' | '))
print('amd: all passed' if not fails else 'amd: %d failed' % fails); sys.exit(fails > 0)
