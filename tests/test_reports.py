#!/usr/bin/env python3
"""One report format for programs, services and the kernel, kept across a restart (roadmap 3.5).

First start: the network service is ended by a real fault. Its report appears in /home/neo/Reports in the same format as a
program's. Then the kernel itself stops by a real fault (the `stoptest` switch) and puts what stopped it on the drive, outside
the file system. Second start: NeOS finds that, writes the kernel's report, takes the record off the drive, and both reports
can be read in the Terminal. A copy of each report goes to the serial line, which is where this test reads them.
Run: tests/test_reports.py [--built] [ide|virtio|ahci|nvme]   (about 6 minutes; QEMU, numpy and Pillow needed)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
ARGS = [a for a in sys.argv[1:] if not a.startswith('--')]
DISK, SER = 'build/report-test.img', 'build/report-serial-%d.log'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what, detail=''):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok:
        fails.append(what)
        if detail: print(detail)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(q, s, wait=3):
    q.typ(s); q.press('ret', settle=wait)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def serial(n): return open(SER % n, errors='replace').read().replace('\r', '') if os.path.exists(SER % n) else ''
def report(text, kind):
    """the report about `kind` in the serial text, as a dict of its lines"""
    i = text.rfind('NeOS report, format 1\n' + kind + ': ')
    if i < 0: return None
    body = text[i:].split('\n\n')[0].split('\n')
    r = {'head': body[0], 'lines': body}
    for l in body[1:]:
        if ': ' in l: k, v = l.split(': ', 1); r[k] = v
    return r
def line_of(path, text):
    """path:number of the only line that reads so"""
    n = [i + 1 for i, l in enumerate(open(path)) if l.strip() == text]
    assert len(n) == 1, 'the line %r is %d times in %s' % (text, len(n), path)
    return '%s:%d' % (path, n[0])
def sector8(): return open(DISK, 'rb').read()[8 * 512:9 * 512]
# the drive: IDE, which the kernel drives itself, or a controller only the disk service reaches (svc/disk.p). There a stopped
# kernel writes its record with the drivers it keeps for that moment alone (blk_emergency in kernel/blkcli.p)
CTRL = {'ide': None, 'virtio': ['-device', 'virtio-blk-pci,drive=d0,disable-modern=on'], 'nvme': ['-device', 'nvme,drive=d0,serial=neos1'],
        'ahci': ['-device', 'ahci,id=ah', '-device', 'ide-hd,drive=d0,bus=ah.0']}[ARGS[0] if ARGS else 'ide']
def start(n, append=''):
    if os.path.exists(SER % n): os.remove(SER % n)
    extra = ['-smp', '2', '-cpu', 'max', '-netdev', 'user,id=n0', '-device', 'e1000,netdev=n0', '-serial', 'file:' + SER % n]
    if append: extra += ['-append', append]
    if CTRL: extra += ['-drive', 'file=%s,format=raw,if=none,id=d0' % DISK, *CTRL]
    return Q(None if CTRL else DISK, kernel='build/neos-os.bin', extra=extra)

# ---------------------------------------------------------------- first start: a service dies, then the kernel stops
q = start(1, 'stoptest')
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.terminal()
    cmd(q, 'services crash', 1)
    check(until(q, 'y1', t=30), 'the service died of a real fault and its report was written')
    r = report(serial(1), 'service')
    check(bool(r) and r.get('service') == 'net' and r.get('what happened') == 'it used memory that is not its own',
          'it says which service and what happened, in words', repr(r))
    check(bool(r) and all(k in r for k in ('clock', 'seconds since start', 'exception', 'at', 'address', 'last system call', 'stack', 'started again, times so far')),
          'it has the clock, the time since start, the exception, where, the last system call and the stack', repr(r))
    check(bool(r) and r.get('exception', '').startswith('14 ') and r.get('at') == '0x1000', 'the exception and the address are the ones of the fault that was made', repr(r))
    # a program stopped by a check of its own source: the report names the function and the line (shell/lines.p)
    cmd(q, 'crash line', 2)
    check(until(q, 'x1', t=30), 'the Terminal read past the end of a buffer and its report was written')
    r = report(serial(1), 'program')
    check(bool(r) and r.get('program') == 'terminal' and r.get('exception', '').startswith('6 '), 'the check in the program stopped it', repr(r))
    # term_past is short and is compiled in place in its caller, so the function is nsh_exec; the line is the one in term_past
    check(bool(r) and r.get('function') == 'nsh_exec' and r.get('line') == line_of('prog/terminal.p', 'c = b[i * 100]'),
          'the report names the function and the line of its source (%s)' % (r or {}).get('line'), repr(r))
    q.press('ret', settle=5)                                     # Open again
    a = shot(q, 'report-1')
    cmd(q, 'cat Reports/net-1.txt', 3)
    b = shot(q, 'report-2')
    check(abs(a - b).sum() > 100000, 'the report can be read in the Terminal')
    t0 = time.time()
    while time.time() - t0 < 150 and 'END-PANIC' not in serial(1): time.sleep(1)
    s1 = serial(1)
    check('NEOS-PANIC' in s1 and 'END-PANIC' in s1 and 'vec=0e' in s1, 'the kernel stopped by a real fault (a page fault in ring 0)')
    time.sleep(3)
finally:
    open('build/report-boot1.log', 'w').write(q.dbg()); q.close()
sec = sector8()
check(sec[:8] == b'NEOSSTOP', 'what stopped it is on the drive, in the sector kept for it')
rip_panic = [l for l in serial(1).split('\n') if l.startswith('rip=')]
rip_panic = rip_panic[-1].split()[0][4:].lstrip('0') if rip_panic else '?'

# ---------------------------------------------------------------- second start: the kernel's report
q = start(2)
try:
    q.wait_for('A', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.sign_in(ACC)
    check(until(q, 'z1', t=60), 'after the restart NeOS found it and wrote the kernel\'s report')
    r = report(serial(2), 'kernel')
    check(bool(r) and r.get('what happened') == 'it used memory that is not its own', 'it says what happened, in the same words as for a program', repr(r))
    check(bool(r) and r.get('exception', '').startswith('14 ') and r.get('address') == '0x0', 'exception 14 at address 0, as it was made', repr(r))
    check(bool(r) and r.get('at') == '0x' + rip_panic, 'the place is the one the panic bundle named (%s)' % rip_panic, repr(r))
    check(bool(r) and r.get('function') == 'rpt_tick' and r.get('line') == line_of('shell/report.p', 'v = ld64 w0 0'),
          'it names the function and the line of its source (%s)' % (r or {}).get('line'), repr(r))
    lines = ([x for x in (r or {}).get('lines', []) if x.startswith('called from, by line:')] or [''])[0].split()[4:]
    print('called from, by line: ' + ' '.join(lines))
    def calls(at, name):
        f, _, n = at.partition(':')
        return os.path.exists(f) and name in open(f).read().split('\n')[int(n or 1) - 1]
    check(len(lines) >= 3 and calls(lines[0], 'rpt_tick'), 'the first caller is the line that calls it, and the callers above have a line too', repr(r))
    check(bool(r) and len([x for x in r['lines'] if x.startswith('called from:')][0].split()) >= 4, 'it names who called whom', repr(r))
    check(bool(r) and not any(l.startswith('r15') or 'rax=' in l for l in r['lines']), 'no register contents left the sealed drive with it')
    q.terminal()
    a = shot(q, 'report-3')
    cmd(q, 'cat Reports/kernel-1.txt', 3)
    b = shot(q, 'report-4')
    check(abs(a - b).sum() > 100000, 'the kernel\'s report can be read in the Terminal')
    cmd(q, 'clear', 1)
    a = shot(q, 'report-5')
    cmd(q, 'cat Reports/net-1.txt', 3)
    b = shot(q, 'report-6')
    check(abs(a - b).sum() > 100000, 'the service\'s report from before the restart is still there')
    check('y1' not in q.dbg(), 'no service died in this start: no new service report')
    time.sleep(8)
finally:
    open('build/report-boot2.log', 'w').write(q.dbg()); q.close()
check(sector8() == bytes(512), 'the record was taken off the drive: one stop, one report')
print('\n%d failed' % len(fails) if fails else '\nall report tests passed')
sys.exit(1 if fails else 0)
