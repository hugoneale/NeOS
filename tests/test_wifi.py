#!/usr/bin/env python3
"""Boots NeOS under QEMU against the simulated access point (tests/wifi_ap.py) and checks the Wi-Fi station."""
import os, subprocess, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wifi_ap

BIN = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'neos.bin')
fails = 0
def check(name, cond, detail=''):
    global fails
    print(('PASS  ' if cond else 'FAIL  ') + name)
    if not cond:
        fails += 1
        if detail: print(detail)

def session(extra, nic, port):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'wifitest ' + extra,
           '-netdev', 'socket,id=n0,listen=127.0.0.1:%d' % port, '-device', nic + ',netdev=n0']
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    done = []; log = []; box = {}
    def run(): box['ap'] = wifi_ap.serve(port, lambda: bool(done), log)
    th = threading.Thread(target=run); th.start()
    try: out, _ = p.communicate(timeout=90)
    except subprocess.TimeoutExpired:
        p.kill(); out, _ = p.communicate(); out += '\n<<timeout>>'
    done.append(1); th.join()
    d = {}
    for l in out.splitlines():
        if l.startswith('KAT '):
            _, n, h = l.split(' ', 2); d[n] = h.strip()
    return d, out, box.get('ap'), log

def main():
    port = 5600
    for nic in ['virtio-net-pci,disable-modern=on', 'e1000', 'rtl8139']:
        port += 1
        d, out, ap, log = session('', nic, port)
        tag = nic.split(',')[0]
        check('%s: adapter found' % tag, d.get('wnk', '0') != '0', out[-800:])
        check('%s: scan sees the network' % tag, d.get('wsc') == '1', str(d))
        check('%s: WPA2 handshake completes' % tag, d.get('wco') == '1', '%s\n%s' % (d, log))
        check('%s: state is connected' % tag, d.get('wst') == '5')
        check('%s: DHCP over the air gives an address' % tag, d.get('wdh') == '1' and d.get('wip') == '0a090014', str(d))
        check('%s: ping through CCMP works' % tag, d.get('wpg') == '1' and ap and ap.stats['echo'] >= 1, str(d))
        check('%s: replayed and corrupted frames are dropped' % tag, d.get('wdr') == '2', str(d))
        check('%s: frames were decrypted' % tag, d.get('wdc') == '1')
        if nic.startswith('virtio'): first = (d, ap)
    port += 1
    d, out, ap, log = session('wifibad', 'virtio-net-pci,disable-modern=on', port)
    check('wrong passphrase: connection refused', d.get('wco') == '0' and d.get('wfc') in ('4', '5'), '%s\n%s' % (d, log))
    check('wrong passphrase: access point saw a bad MIC', ap is not None and ap.stats['badmic'] == 1, str(log))
    check('wrong passphrase: no traffic carried', 'wdh' not in d)
    print('all wifi tests passed' if not fails else '%d wifi test(s) FAILED' % fails)
    sys.exit(1 if fails else 0)

main()
