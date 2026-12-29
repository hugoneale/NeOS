#!/usr/bin/env python3
"""`fetch` in the Terminal of the booted NeOS: a page over HTTPS, asked for by the desktop, fetched by the network thread
through the network service, the server's certificate checked up to a root NeOS carries (boot/web.p, kernel/https.p).

Here: a server whose certificate no root vouches for is refused and the Terminal says so; a plain http address is not
fetched at all; a name that does not exist is reported; the desktop goes on. With a direct way to the internet (CI has one)
a real site is fetched and its text shown.

Run: tests/test_os_fetch.py [--built]   (about 4 minutes; QEMU, openssl, numpy and Pillow needed)"""
import os, subprocess, sys, tempfile, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
import test_https_live as live
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, SER = 'build/fetch-test.img', 'build/fetch-serial.log'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def cmd(q, s, wait=3):
    q.typ(s); q.press('ret', settle=wait)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def serial(): return open(SER, errors='replace').read() if os.path.exists(SER) else ''
def fetched(q, addr, mark, t=90):
    """ask for addr, wait for the system's word on the debug console ('W' and a digit), then have the Terminal show it"""
    n = q.count(mark)
    cmd(q, 'fetch ' + addr, 2)
    ok = until(q, mark, n + 1, t)
    a = shot(q, 'fetch-a')
    cmd(q, 'fetch', 2)
    b = shot(q, 'fetch-b')
    return ok, abs(a - b).sum()

tmp = tempfile.mkdtemp()
subprocess.run(['openssl', 'req', '-x509', '-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1', '-nodes', '-days', '2',
                '-subj', '/CN=10.0.2.2', '-addext', 'subjectAltName=DNS:10.0.2.2', '-keyout', tmp + '/k.pem', '-out', tmp + '/c.pem'],
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
srv = subprocess.Popen(['openssl', 's_server', '-accept', '4435', '-cert', tmp + '/c.pem', '-key', tmp + '/k.pem', '-tls1_3', '-www', '-quiet'],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
if os.path.exists(SER): os.remove(SER)
q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-netdev', 'user,id=n0', '-device', 'e1000,netdev=n0',
                                                 '-serial', 'file:' + SER])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    check(until(q, '~2', t=60) or '~3' in q.dbg(), 'the network has an address')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    ok, diff = fetched(q, '10.0.2.2:4435', 'W3')
    check(ok, 'a server whose certificate no root vouches for is refused for its certificate')
    check(diff > 20000, 'the Terminal says what came of it')
    ok, diff = fetched(q, 'http://example.com', 'W6', 20)
    check(ok, 'a plain http address is not fetched')
    ok, diff = fetched(q, 'no-such-name.invalid', 'W1', 60)
    check(ok, 'a name without an address is reported as that')
    ok, diff = fetched(q, '10.0.2.2:4436', 'W2', 60)
    check(ok, 'a port nobody listens on is reported as no connection')
    if live.direct():
        ok, diff = fetched(q, 'www.wikipedia.org', 'W0', 120)
        check(ok, 'www.wikipedia.org is fetched over HTTPS in the booted NeOS, its certificate checked')
        check(diff > 20000, 'the Terminal shows the answer')
        shot(q, 'fetch-wikipedia')
        ok, diff = fetched(q, 'https://www.mozilla.org/en-US/', 'W0', 120)
        check(ok, 'https://www.mozilla.org/en-US/ is fetched as well')
        shot(q, 'fetch-mozilla')
    else:
        print('SKIPPED: fetching a real site, no direct way to the internet from here')
    s = serial()
    check('NEOS-PANIC' not in s and q.alive(), 'no kernel panic, the machine runs')
    a = shot(q, 'fetch-c'); cmd(q, 'uptime', 2); b = shot(q, 'fetch-d')
    check(abs(a - b).sum() > 5000, 'the Terminal answers the next command')
finally:
    open('build/fetch-boot.log', 'w').write(q.dbg()); q.close(); srv.kill()
print('\n%d failed' % len(fails) if fails else '\nfetch works in the booted NeOS')
sys.exit(1 if fails else 0)
