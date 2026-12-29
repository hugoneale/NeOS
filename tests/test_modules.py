#!/usr/bin/env python3
"""Roadmap step 5.12: modules loaded and removed while running, through one versioned interface. Its check, "load, use and remove a
driver without a restart", at the kernel.

Boots the kernel in QEMU with the `modtest` switch (kernel/ktest9.p) and a row of packages as boot modules. The first is the network's
driver and stack as a signed module (build/mod/net.mod); the kernel has no network service of its own in this run. It must take the
module in, start it because the machine has an adapter, lease an address and echo 4 KiB over TCP through it, mend a fault in it,
then take it out and load it again three times with nothing left behind and nothing else stopping, forget it, and take it in again.
The other packages must each be refused for its own reason: a changed signature, a changed payload, a heading changed after
signing, somebody else's key, a module built for an interface this kernel does not have, a package that is no driver, one cut
short, one whose payload is no program, one that asks for a right only programs have, one with a name too long for a service, and a second module of the same name. A driver for a device the machine does not have is
taken in and not started. A second boot without an adapter must start nothing.
python3 tests/test_modules.py [adapter ...]"""
import os, re, socket, subprocess, sys, threading, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import mkpkg
BIN = os.path.join(ROOT, 'build', 'neos.bin')
OUT = os.path.join(ROOT, 'build', 'modtest')
ADAPTERS = {'virtio': 'virtio-net-pci,disable-modern=on', 'e1000': 'e1000', 'e1000e': 'e1000e', 'rtl8139': 'rtl8139'}

def tcp_echo(srv):
    def one(c):
        try:
            while True:
                d = c.recv(2048)
                if not d: break
                c.sendall(d)
        except OSError: pass
        # slow to close, as a busy server is: the next driver must not run into the connection the last one left behind
        time.sleep(5)
        c.close()
    while True:
        try: c, _ = srv.accept()
        except OSError: return
        threading.Thread(target=one, args=(c,), daemon=True).start()

fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def flip(d, at):
    b = bytearray(d); b[at] ^= 1; return bytes(b)

def driver(payload, name, cls, b=1, kind=2, **kw): return mkpkg.package(kind, name, payload, a=cls, b=b, **kw)

def packages():
    """(file name, what it is, what mod_add must say: a number, or 'ok')"""
    from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
    net = open(os.path.join(ROOT, 'build', 'svc', 'net.bin'), 'rb').read()
    good = open(os.path.join(ROOT, 'build', 'mod', 'net.mod'), 'rb').read()
    other = driver(net, 'net', 0x020000, key=Ed25519PrivateKey.generate())
    rows = [
        ('net.mod', 'the network driver, signed', good, 'ok'),
        ('sig.mod', 'one bit of the signature changed', flip(good, 200), -2),
        ('payload.mod', 'one bit of the payload changed', flip(good, 5000), -3),
        ('head.mod', 'the class changed after signing', flip(good, 42), -2),
        ('other.mod', "signed with somebody else's key", other, -2),
        ('iface.mod', 'built for interface 2', driver(net, 'net2', 0x020000, b=2), -6),
        ('app.mod', 'a signed package that is no driver', driver(net, 'app', 0, kind=1), -5),
        ('radio.mod', 'a driver for a device this machine has not', driver(net, 'radio', 0x0d0000), 'ok'),
        ('short.mod', 'cut short', good[:3000], -1),
        ('noprog.mod', 'signed, but the payload is no program', driver(bytes(range(200)), 'noprog', 0x020000), -8),
        ('rights.mod', 'a driver that asks for a right of programs', driver(net, 'rights', 0x020000, rights=2), -4),
        ('long.mod', 'a name longer than a service can have', driver(net, 'networking', 0x020000), -4),
        ('twice.mod', 'a second module called net', driver(net, 'net', 0x020000, version=2), -9),
    ]
    os.makedirs(OUT, exist_ok=True)
    for f, _, d, _ in rows: open(os.path.join(OUT, f), 'wb').write(d)
    return rows

def boot(rows, adapter):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'modtest',
           '-initrd', ','.join(os.path.join(OUT, r[0]) for r in rows)]
    cmd += ['-netdev', 'user,id=n0', '-device', ADAPTERS[adapter] + ',netdev=n0'] if adapter else ['-nic', 'none']
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    o = ''
    timer = threading.Timer(240, p.kill); timer.start()
    try:
        for l in p.stdout:
            o += l
            if 'all tests passed' in l or 'some tests failed' in l: break
    finally:
        timer.cancel(); p.kill(); p.wait()
    return o

def main():
    if not os.path.exists(BIN): sys.exit('build first: tools/build.sh')
    names = sys.argv[1:] or list(ADAPTERS)
    srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); srv.bind(('127.0.0.1', 7000)); srv.listen(8)
    threading.Thread(target=tcp_echo, args=(srv,), daemon=True).start()
    rows = packages()
    for ad in names:
        print('== adapter', ad)
        o = boot(rows, ad); tail = o[-2500:]
        said = dict((int(a), int(b)) for a, b in re.findall(r'module package (\d+): (-?\d+)', o))
        for i, (f, what, _, want) in enumerate(rows):
            got = said.get(i)
            good = got is not None and (got >= 0 if want == 'ok' else got == want)
            check('%s: %s is %s' % (ad, what, 'taken in' if want == 'ok' else 'refused (%d)' % want), good, 'the kernel said %r\n' % got + tail)
        check(ad + ': a module that is only known does not run', 'ok  module: known but not loaded' in o, tail)
        check(ad + ': the driver is started because the adapter is there, the one without a device is not',
              'ok  module: loaded exactly when' in o and 'modules started for this machine: 1' in o, tail)
        check(ad + ': the loaded driver leases 10.0.2.15', 'ok  module: loaded driver finds' in o, tail)
        check(ad + ': TCP echo of 4 KiB through it', 'ok  module: TCP echo through' in o, tail)
        check(ad + ': it cannot be loaded twice or forgotten while loaded', 'ok  module: a loaded one is not' in o, tail)
        check(ad + ': a fault in it is mended by the watcher', 'ok  module: a fault in a loaded driver' in o, tail)
        check(ad + ': taken out four times: process gone, adapter quiet, not started again, nothing else stopped',
              o.count('ok  module: taken out while running') == 3 and 'ok  module: nothing is left behind' in o, tail)
        check(ad + ': loaded again three times without a restart, TCP echo each time', o.count('ok  module: loaded again without a restart') == 3, tail)
        fr = re.findall(r'pages free with the module out: (\d+)', o)
        if fr: print('   pages free after each taking out: ' + ', '.join(fr))
        check(ad + ': forgotten, its memory is back', 'ok  module: forgotten' in o, tail)
        check(ad + ': handed in again while running, it is started and used', 'ok  module: handed in again' in o, tail)
        check(ad + ': no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
    print('== no adapter')
    o = boot(rows, None); tail = o[-2500:]
    check('no adapter: the network driver is taken in and nothing is started',
          'modules started for this machine: 0' in o and 'ok  module: loaded exactly when' in o, tail)
    check('no adapter: the driver stays out and can be forgotten', 'ok  module: no adapter' in o, tail)
    check('no adapter: no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
    print('\n%d failed' % len(fails) if fails else '\nall module tests passed')
    sys.stdout.flush()
    os._exit(1 if fails else 0)

main()
