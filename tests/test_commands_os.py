#!/usr/bin/env python3
"""The Terminal's own commands (docs/COMMANDS.md) in the booted NeOS, where the Terminal is a program of its own and what it asks about the PC
comes from the kernel (shell/machine.p, boot/netask.p). What they say goes into a file, over the transfer drive (`export`) and is read here. What
each command does in every detail is tests/test_commands.py, in the simulator.
Run: python3 tests/test_commands_os.py [--built]   (about 8 minutes; QEMU, numpy and Pillow needed)"""
import hashlib, os, re, shutil, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, STICK, T = 'build/cmds-test.img', 'build/cmds-xfer.img', 'build/cmdst'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
with open(DISK, 'ab') as f: f.truncate(os.path.getsize(DISK) + (24 << 20))
os.makedirs(T, exist_ok=True); shutil.copy('user/hello.p', T + '/hello.p')
subprocess.run([sys.executable, 'tools/xfer.py', 'make', STICK, '--room', '8', T + '/hello.p'], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(s, wait=3): q.typ(s); q.press('ret', settle=wait)
EX = ['-m', '1024', '-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet', '-drive', 'file=%s,format=raw,if=none,id=d0' % DISK, '-device', 'virtio-blk-pci,drive=d0,disable-modern=on',
      '-drive', 'file=%s,format=raw,if=none,id=d1,cache=directsync' % STICK, '-device', 'nvme,drive=d1,serial=transfer', '-netdev', 'user,id=n0', '-device', 'virtio-net-pci,netdev=n0']
q = Q(None, kernel='build/neos-os.bin', extra=EX)
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 150); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC); q.key('alt', 'f4'); time.sleep(3)
    q.press('meta_l', settle=2); q.typ('terminal'); time.sleep(2); q.press('ret'); q.wait_for(prog_mark('terminal'), 1, 60); time.sleep(6)
    cmd('say start > o.txt', 1)
    def said(line, wait=2): cmd('%s >>o.txt;say @@ >>o.txt' % line, wait)
    LINES = ['machine', 'processor', 'network', 'hardware', 'drives', 'tasks', 'memory', 'load', 'traffic', 'me', 'dark on', 'dark', 'dark off', 'volume 35', 'volume', 'password 24', 'password 24', 'newid',
             'range 1 300 | hash', 'list | count -lines', 'windows', 'apps calc', 'room', 'now', 'services', 'paste',
             # what needs the large rooms (nsh_need, apps/neosh.p), which are not there when the Terminal starts
             'range 1 30000 | order -numbers -back | first 1', 'range 1 20000 | shuffle | total', 'range 1 30000 | flip | last 1', 'words -count n.txt | count -lines', 'primes 100000 | count -lines', 'blank z.bin 300000', 'same z.bin z.bin', 'differ n.txt m.txt | last 1']
    cmd('range 1 3000 > n.txt', 1); cmd('range 1 2999 > m.txt', 1)
    for l in LINES: said(l)
    cmd("say 'repeat 3 do' > s.neo", 1); cmd("say 'say $it $1' >>s.neo", 1); cmd('say end >>s.neo', 1); said('script s.neo tea | flip')
    cmd('clear', 1); cmd('ping 10.0.2.2', 6); cmd('lookup 10.0.2.3', 4); shot('commands-1')
    cmd('tasks', 2); cmd('hardware', 2); shot('commands-2')
    cmd('export o.txt', 2); q.wait_for('^0', 1, 60); time.sleep(3); cmd('help', 3); shot('commands-3')
    check(q.count('x1') == 0 and q.alive(), 'no program died')
finally: q.close()
if subprocess.run([sys.executable, 'tools/xfer.py', 'get', STICK, 'o.txt', T + '/o.txt']).returncode: print('FAIL nothing came back'); sys.exit(1)
got = open(T + '/o.txt', encoding='latin-1').read().split('start\n', 1)[1].split('@@\n')
s = dict(zip(LINES + ['script'], got)); two = [v for l, v in zip(LINES, got) if l == 'password 24']
if '-v' in sys.argv:
    for l, v in zip(LINES + ['script'], got): print('>', l); print(v, end='')
def has(l, *w):
    miss = [x for x in w if not re.search(x, s.get(l, ''))]
    check(not miss, '%s: %s' % (l, 'as it should be' if not miss else 'no %s in %r' % (miss, s.get(l, '')[:400])))
has('machine', 'NeOS', r'cores +2', 'memory', '1920 x 1080'); has('processor', 'QEMU|CPU|Intel|AMD', 'sse3', 'aes'); has('network', 'connected', r'address +10\.0\.2\.15', r'router +10\.0\.2\.2', '52:54:00:12:34:')
has('hardware', 'NVMe drive', 'graphics', 'network', '1af4:', ' at 0\\.'); has('drives', 'virtual drive|SATA drive|drive', r'\d MB'); has('tasks', 'Terminal', 'memory'); has('memory', 'in use', '%'); has('load', 'processor', '%')
has('traffic', r'in +[\d.]+ [KMB]', 'packets'); has('me', '^hugo\n$'); has('dark', '^on\n$'); has('volume', '^35\n$'); has('newid', '^[0-9a-f]{8}-[0-9a-f]{4}-4'); has('windows', 'Terminal'); has('apps calc', 'Calculator')
has('range 1 300 | hash', hashlib.sha256(''.join('%d\n' % i for i in range(1, 301)).encode()).hexdigest()); has('range 1 30000 | order -numbers -back | first 1', '^30000\n$'); has('range 1 20000 | shuffle | total', '^200010000\n$'); has('range 1 30000 | flip | last 1', '^1\n$'); has('primes 100000 | count -lines', '9592')
has('words -count n.txt | count -lines', '^3000\n$'); has('same z.bin z.bin', 'same'); has('differ n.txt m.txt | last 1', '3000')
has('now', r'20\d\d, \d\d:\d\d'); has('services', '.'); has('script', '^3 tea\n2 tea\n1 tea\n$')
check(len(two) == 2 and two[0] != two[1] and all(len(x) == 25 for x in two), 'two passwords of chance are two')
print('commands in the system: all passed' if not fails else 'commands in the system: %d failed' % len(fails)); sys.exit(1 if fails else 0)
