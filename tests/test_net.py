#!/usr/bin/env python3
"""Boots the NeOS kernel in QEMU with each supported network adapter and checks the network stack against
servers running on the host (QEMU user-mode networking maps 10.0.2.2 to the host's loopback):
DHCP, ARP, ICMP, UDP echo, DNS, TCP client (4 KiB echo), refused TCP port, TCP server through a port forward.
python3 tests/test_net.py [adapter ...]"""
import os, socket, struct, subprocess, sys, threading, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
ADAPTERS = {
    'virtio': 'virtio-net-pci,disable-modern=on',
    'e1000': 'e1000',
    'e1000e': 'e1000e',
    'rtl8139': 'rtl8139',
    # the PC's own chip. QEMU has no model of it: this is the stand-in of tests/qemu-rtl8125, behind a PCI bridge as on the PC
    'rtl8125': 'rtl8125,bus=br1,addr=3',
}
Q8125 = os.environ.get('NEOS_QEMU_8125', '')

def udp_echo(sock):
    while True:
        try: d, a = sock.recvfrom(2048)
        except OSError: return
        sock.sendto(d, a)

def dns_server(sock):
    while True:
        try: q, a = sock.recvfrom(512)
        except OSError: return
        # echo the question, answer with a compressed name pointing at it: neos.test A 192.0.2.7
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

def boot(adapter, extra='', fwd=None):
    nd = 'user,id=n0' + (',hostfwd=tcp:127.0.0.1:%d-:8080' % fwd if fwd else '')
    qemu = ['qemu-system-x86_64']
    if adapter == 'rtl8125':
        qemu = [Q8125, '-L', '/usr/share/qemu', '-L', '/usr/share/seabios', '-device', 'pci-bridge,id=br1,chassis_nr=1']
    cmd = qemu + ['-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'nettest ' + extra,
           '-netdev', nd, '-device', ADAPTERS[adapter] + ',netdev=n0']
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
        p = boot(ad, 'tcpsrv' if ad == 'virtio' else '', fwd=18080 if ad == 'virtio' else None)
        out = []
        reply = {}
        def client():
            time.sleep(0.2)
            end = time.time() + 60
            while time.time() < end and not reply:
                try:
                    c = socket.create_connection(('127.0.0.1', 18080), timeout=3)
                    c.sendall(b'hello neos')
                    c.settimeout(5)
                    reply['d'] = c.recv(64)
                    c.close()
                except OSError:
                    time.sleep(0.5)
        t = None
        try:
            lines = ''
            t0 = time.time()
            started = False
            while time.time() - t0 < 120:
                l = p.stdout.readline()
                if not l: break
                lines += l
                if 'listening on port 8080' in l and ad == 'virtio':
                    t = threading.Thread(target=client, daemon=True); t.start()
                if 'all tests passed' in l or 'some tests failed' in l: break
        finally:
            p.kill(); p.wait()
        o = lines
        check(ad + ': adapter found', 'ok  network adapter found' in o, o[-800:])
        check(ad + ': dhcp lease 10.0.2.15', 'ok  dhcp' in o and 'net: ip 10.0.2.15' in o, o[-800:])
        check(ad + ': arp for the gateway', 'ok  gateway hardware address' in o)
        check(ad + ': icmp echo to the gateway', 'ok  icmp echo' in o)
        check(ad + ': network status word is 3', 'ok  network status word' in o)
        check(ad + ': ipv6 router advertisement, neighbour discovery, echo', 'ok  ipv6:' in o, o[-500:])
        check(ad + ': udp echo', 'ok  udp echo' in o)
        check(ad + ': dns', 'ok  dns resolves' in o)
        check(ad + ': tcp 4 KiB echo', 'ok  tcp: connect, echo' in o, o[-600:])
        check(ad + ': tcp refused port', 'ok  tcp: connection to a closed port' in o)
        if ad == 'virtio':
            check(ad + ': tcp server answers a host client', 'ok  tcp: accept' in o and reply.get('d') == b'hello neos', repr(reply) + o[-500:])
        if ad == 'rtl8125':
            check(ad + ': the stand-in has no complaint about the driver', 'stand-in complaints 00000000' in o, o[-300:])
        check(ad + ': no FAIL lines', 'FAIL' not in o.replace('FAIL ' + 'x', ''), o[-800:])
    print('\n%d failed' % len(fails) if fails else '\nall network tests passed')
    sys.stdout.flush()
    os._exit(1 if fails else 0)

main()
