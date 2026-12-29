#!/usr/bin/env python3
"""Release 4's ending test, at the kernel: the network runs as a service outside the kernel, and when it is killed it comes back
by itself while nothing else stops.

Boots the kernel in QEMU with each supported adapter and the `svctest` switch (kernel/ktest8.p). The adapter's driver and the
whole stack run in a ring 3 process (svc/net.p); the checks reach it over a link, the way the desktop does (kernel/netcli.p),
against servers on the host: DHCP, ping, UDP echo (also one larger than a message), DNS, TCP echo of 4 KiB, a refused port.
Then the service is ended twice with a connection open, by a fault of its own and from outside. Each time the kernel must start
it again, the network must work again, and a thread that only counts ticks must not have missed any.
python3 tests/test_services.py [adapter ...]"""
import os, re, socket, struct, subprocess, sys, threading, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
ADAPTERS = {
    'virtio': 'virtio-net-pci,disable-modern=on',
    'e1000': 'e1000',
    'e1000e': 'e1000e',
    'rtl8139': 'rtl8139',
    # the first real PC's chip: the stand-in of tests/qemu-rtl8125 behind a PCI bridge, only with NEOS_QEMU_8125 (see test_net.py)
    'rtl8125': 'rtl8125,bus=br1,addr=3',
}
Q8125 = os.environ.get('NEOS_QEMU_8125', '')

def udp_echo(sock):
    while True:
        try: d, a = sock.recvfrom(4096)
        except OSError: return
        sock.sendto(d, a)

def dns_server(sock):
    while True:
        try: q, a = sock.recvfrom(512)
        except OSError: return
        hdr = q[:2] + b'\x81\x80' + q[4:6] + b'\x00\x01\x00\x00\x00\x00'
        qend = 12
        while q[qend] != 0: qend += q[qend] + 1
        question = q[12:qend + 5]
        ans = b'\xc0\x0c' + struct.pack('>HHIH', 1, 1, 60, 4) + bytes([192, 0, 2, 7])
        sock.sendto(hdr + question + ans, a)

def tcp_echo(srv):
    def one(c):
        try:
            while True:
                d = c.recv(2048)
                if not d: break
                c.sendall(d)
        except OSError: pass
        c.close()
    while True:
        try: c, _ = srv.accept()
        except OSError: return
        threading.Thread(target=one, args=(c,), daemon=True).start()

def serve(kind, port):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM if kind == 'udp' else socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(('127.0.0.1', port))
    if kind == 'tcp': s.listen(8)
    return s

fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def boot(adapter):
    qemu = ['qemu-system-x86_64']
    if adapter == 'rtl8125':
        qemu = [Q8125, '-L', '/usr/share/qemu', '-L', '/usr/share/seabios', '-device', 'pci-bridge,id=br1,chassis_nr=1']
    cmd = qemu + ['-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'svctest',
           '-netdev', 'user,id=n0', '-device', ADAPTERS[adapter] + ',netdev=n0']
    return subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

def main():
    if not os.path.exists(BIN): sys.exit('build first: tools/build.sh')
    names = sys.argv[1:] or list(ADAPTERS)
    if 'rtl8125' in names and not Q8125:
        names.remove('rtl8125')
        print('SKIP rtl8125: needs a QEMU with the stand-in, see tests/qemu-rtl8125/build.sh, and NEOS_QEMU_8125=<that qemu>')
    socks = [serve('udp', 7001), serve('udp', 5353), serve('tcp', 7000)]
    threading.Thread(target=udp_echo, args=(socks[0],), daemon=True).start()
    threading.Thread(target=dns_server, args=(socks[1],), daemon=True).start()
    threading.Thread(target=tcp_echo, args=(socks[2],), daemon=True).start()
    for ad in names:
        print('== adapter', ad)
        p = boot(ad)
        o = ''
        timer = threading.Timer(240, p.kill); timer.start()
        try:
            for l in p.stdout:
                o += l
                if 'all tests passed' in l or 'some tests failed' in l: break
        finally:
            timer.cancel(); p.kill(); p.wait()
        tail = o[-1500:]
        check(ad + ': the service starts outside the kernel', 'ok  network service started' in o, tail)
        check(ad + ': it finds the adapter and leases 10.0.2.15', 'ok  service: adapter found' in o and 'net: ip 10.0.2.15' in o, tail)
        check(ad + ": the kernel's own stack is not running", "ok  the kernel's own stack" in o)
        check(ad + ': ping', 'ok  icmp echo' in o)
        check(ad + ': udp echo, 200 and 600 bytes', 'ok  udp echo' in o, tail)
        check(ad + ': dns', 'ok  dns resolves' in o)
        check(ad + ': tcp 4 KiB echo', 'ok  tcp: connect' in o, tail)
        check(ad + ': tcp refused port', 'ok  tcp: connection to a closed port' in o)
        check(ad + ': a bad socket number is refused', 'ok  service: a socket number' in o)
        check(ad + ': crashed by its own fault, it restarts and nothing else stops', 'ok  service crashed on purpose' in o
              and 'user process fault' in o, tail)
        check(ad + ': ended from outside, it restarts and nothing else stops', 'ok  service ended from outside' in o, tail)
        check(ad + ': tcp echo works after each restart', o.count('ok  service: TCP echo after the restart') == 2, tail)
        m = re.findall(r'back after ticks: (\d+)\s+counted meanwhile: (\d+)', o)
        if m: print('   restart took %s ticks of 10 ms; the counting thread ran %s of them' % (', '.join(a for a, b in m), ', '.join(b for a, b in m)))
        check(ad + ': a program without a grant gets no device', 'ok  a program without a device grant' in o, tail)
        check(ad + ': a claimed device cannot be taken, a foreign port ends the program', 'ok  a second driver cannot' in o, tail)
        check(ad + ': the service is still answering at the end', 'ok  service still answering' in o)
        check(ad + ': no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o, tail)
    print('\n%d failed' % len(fails) if fails else '\nall service tests passed')
    sys.stdout.flush()
    os._exit(1 if fails else 0)

main()
