#!/usr/bin/env python3
"""Power off and restart, as a PC does them: through the ports its own ACPI tables name.
nvme  a file is written and `poweroff` typed at once: the machine goes off by itself, the drive was told to write out its memory after the last
      write, and the file is on the drive (read with the independent reference). The next start goes on to `restart`.
uefi  the disc on UEFI firmware on a PC whose power port is not the one most virtual machines have.
Run: tests/test_power.py [nvme] [uefi]   (builds the image and the disc; --built skips that)"""
import json, os, re, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
import nesecure_ref as ns
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
which = [a for a in sys.argv[1:] if not a.startswith('--')] or ['nvme', 'uefi']
if '--built' not in sys.argv:
    subprocess.run(['tools/build-iso.sh' if 'uefi' in which else 'tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
PW, ACC, TEXT = 'NeOS-Quantum-2026', 'hugopass123', 'written in the last second'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def first(q):
    q.wait_for('B', 1, 180); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    terminal(q)
def terminal(q): q.sign_in(ACC); q.terminal()
def gone(q, timeout=60):
    """why the machine ended, in QEMU's words, or None when it is still there"""
    q.s.settimeout(timeout)
    try:
        for line in q.f:
            r = json.loads(line)
            if r.get('event') == 'SHUTDOWN': q.p.wait(20); return r['data']['reason']
    except (TimeoutError, OSError): pass
    return None
def leave(q, word):
    """type the command; the machine may be gone before it can say that it saw the last key"""
    q.typ(word); q.f.flush(); q.f.write(json.dumps({'execute': 'human-monitor-command', 'arguments': {'command-line': 'sendkey ret'}}) + '\n'); q.f.flush()
    why = gone(q)
    try: q.f.close()
    except OSError: pass                                       # the other end has gone with the machine
    return why

def nvme():
    disk, log = 'build/power-test.img', 'build/power-trace.log'
    subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
    ex = ['-drive', 'file=%s,format=raw,if=none,id=d0' % disk, '-device', 'nvme,drive=d0,serial=neos0', '-D', log, '-trace', 'pci_nvme_flush_ns', '-trace', 'pci_nvme_write']
    q = Q(None, kernel='build/neos-os.bin', extra=ex)
    try:
        first(q); time.sleep(5)
        q.typ('echo %s > last.txt' % TEXT); q.press('ret')
        why = leave(q, 'poweroff')
        check(why == 'guest-shutdown', 'poweroff turns the machine off (%s)' % why)
    finally: open('build/power-boot1.log', 'w').write(q.dbg()); q.close()
    ops = re.findall(r'pci_nvme_(write|flush_ns)', open(log).read())
    check('write' in ops and ops[-1] == 'flush_ns', 'the last thing the drive hears is to write out its memory (%d writes, %d flushes)' % (ops.count('write'), ops.count('flush_ns')))
    d = open(disk, 'rb').read(); key = ns.unlock(d[:512], PW.encode()); found = 0
    for b in range(ns.parse_header(d[:512])['nsec'] // 8):
        e, p = ns.v2_places(b)
        if p + 4096 > len(d): break                    # the sectors hold the blocks' tags as well: fewer blocks than sectors / 8
        t = ns.v2_open(key, b, d[e:e + 128], d[p:p + 4096])
        found += t is not None and t.startswith(TEXT.encode())
    check(found >= 1, 'the file written just before is on the drive')
    q = Q(None, kernel='build/neos-os.bin', extra=ex)
    try:
        q.wait_for('A', 1, 90); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 120); time.sleep(12)
        terminal(q); why = leave(q, 'restart')
        check(why == 'guest-reset', 'restart restarts it (%s)' % why)
    finally: q.close()

def uefi():
    code = next(f for f in ('/usr/share/OVMF/OVMF_CODE_4M.fd', '/usr/share/OVMF/OVMF_CODE.fd') if os.path.exists(f))
    v = 'build/ovmf-power.fd'; open(v, 'wb').write(open(code.replace('CODE', 'VARS'), 'rb').read())
    q = Q(None, iso='build/neos.iso', mem='1024', extra=['-M', 'pc', '-drive', 'if=pflash,format=raw,readonly=on,file=' + code, '-drive', 'if=pflash,format=raw,file=' + v])
    try:
        first(q)
        ports = q.cmd('human-monitor-command', **{'command-line': 'info mtree'})['return']
        at = re.search(r'([0-9a-f]{16})-[0-9a-f]{16} \(prio \d+, i/o\): acpi-cnt', ports)
        check(bool(at) and '0000000000000604' not in at.group(1), 'this PC has its power control at another port (%s)' % (at and at.group(1).lstrip('0')))
        why = leave(q, 'poweroff')
        check(why == 'guest-shutdown', 'poweroff turns it off too (%s)' % why)
    finally: q.close()

for w in which: globals()[w]()
print('%d failed' % len(fails) if fails else 'all power tests passed')
sys.exit(1 if fails else 0)
