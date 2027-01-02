#!/usr/bin/env python3
"""SmartDrivers, first piece: a driver that learns a setting inside fixed limits, and a bad setting that is caught and undone.

1. The learning frame alone (kernel/smart.p) as a Linux program, no virtual machine: tests/smart_host.p walks it through keeping
   a better level, dropping one that is no better, undoing one the device stops working with, not blaming a level when the
   device stays broken without it, a driver that ends in the middle of a trial, three starts without the device seen working,
   and records that are damaged, for another device or outside the limits.
2. The network driver in QEMU, as a service outside the kernel (svc/smartnet.p; the `smartdrv` switch, kernel/ktest13.p), on
   each adapter. This script sends it frames so that it has something to measure. When the kernel suggests a level and the
   driver says it is trying it, this script takes the adapter's link away, as a setting that stops the adapter would, and gives
   it back when the driver says it is going back. Then the kernel ends the driver by a fault in the middle of another trial.

python3 tests/test_smartdrv.py [host] [adapter ...]"""
import json, os, re, socket, subprocess, sys, tempfile, threading, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
PC = os.environ.get('PC', os.path.join(ROOT, '..', 'P-Language', 'bootstrap', 'pc-x86_64'))
ADAPTERS = {'virtio': 'virtio-net-pci,disable-modern=on', 'e1000': 'e1000', 'e1000e': 'e1000e', 'rtl8139': 'rtl8139'}

fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def host():
    src = open(os.path.join(ROOT, 'kernel', 'smart.p')).read() + '\n' + open(os.path.join(ROOT, 'tests', 'smart_host.p')).read()
    exe = os.path.join(ROOT, 'build', 'smart_host')
    os.makedirs(os.path.dirname(exe), exist_ok=True)
    r = subprocess.run([PC], input=src.encode(), stdout=open(exe, 'wb'))
    os.chmod(exe, 0o755)
    code = subprocess.run([exe]).returncode if r.returncode == 0 else -1
    check('the learning frame alone: 85 checks of keeping, undoing, refusing and starting again', code == 0,
          'the first check that did not hold: %d (tests/smart_host.p)' % code)

class Qmp:
    def __init__(self, path):
        for _ in range(100):
            try:
                self.s = socket.socket(socket.AF_UNIX); self.s.connect(path); break
            except OSError: time.sleep(0.1)
        self.f = self.s.makefile('rw')
        self.f.readline()
        self.cmd('qmp_capabilities')
    def cmd(self, execute, **args):
        self.f.write(json.dumps({"execute": execute, 'arguments': args}) + '\n'); self.f.flush()
        while True:
            l = json.loads(self.f.readline())
            if 'return' in l or 'error' in l: return l

def flood(port, stop):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    d = bytes(200)
    while not stop.is_set():
        for _ in range(4):
            try: s.sendto(d, ('127.0.0.1', port))
            except OSError: pass
        time.sleep(0.008)

def machine(ad, port):
    tmp = tempfile.mkdtemp()
    qp = os.path.join(tmp, 'qmp')
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'smartdrv',
           '-qmp', 'unix:%s,server,nowait' % qp,
           '-netdev', 'user,id=n0,hostfwd=udp:127.0.0.1:%d-:7002' % port, '-device', ADAPTERS[ad] + ',netdev=n0,id=nic0']
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    return p, Qmp(qp)

def adapter(ad, port):
    print('== adapter', ad)
    p, q = machine(ad, port)
    stop, flooding = threading.Event(), False
    o, k, cut, cuts, said, seen = '', '', None, 0, [], 0
    timer = threading.Timer(420, p.kill); timer.start()
    try:
        for l in p.stdout:
            o += l
            # a line of the service is written in one piece, and can land in the middle of a line the kernel is writing:
            # take it out, and what is left is the kernel's
            m = re.search(r'smart net: .*', l)
            s = m[0].strip() if m else ''
            if m: said.append(s); k += l[:m.start()]
            else: k += l
            if not flooding and 'smarttest: send frames\n' in k:
                flooding = True
                threading.Thread(target=flood, args=(port, stop), daemon=True).start()
            m = re.findall(r'smarttest: cut the link for level (\d+)\n', k)
            if len(m) > seen: seen, cut = len(m), m[-1]
            # the setting "stops the adapter": the link goes away while the driver tries it, and comes back when it lets go
            if cut is not None and re.match(r'smart net: trying knob 0 level %s\b' % cut, s):
                q.cmd('set_link', name='nic0', up=False); cuts += 1
            if cut is not None and 'going back' in s:
                q.cmd('set_link', name='nic0', up=True); cut = None
            if 'all tests passed' in k or 'some tests failed' in k: break
    finally:
        timer.cancel(); stop.set(); p.kill(); p.wait()
    tail = o[-2500:]
    for l in said: print('   ' + l)
    ok = lambda s: ('ok  smart: ' + s) in k
    check(ad + ': the driver starts with a new record and its written setting', ok('the network driver starts'), tail)
    check(ad + ': it tries other settings by itself while frames come in', ok('it tried other settings'), tail)
    check(ad + ': the setting in use is inside its limits', ok('the setting in use is inside'), tail)
    check(ad + ': a level or a knob that does not exist is not taken', ok('a level or a knob'), tail)
    check(ad + ': the link was taken away during the trial of the suggested level', cuts == 1, tail)
    check(ad + ': the setting that stopped the adapter is undone', ok('a setting that stops the adapter is undone')
          and any('undone and refused' in l and 'works again' in l for l in said), tail)
    check(ad + ': it is refused from then on', ok('the undone setting is refused'), tail)
    check(ad + ': the driver ended in a trial, and the next start undid and refused it', ok('the driver ended in a trial')
          and any('ended in a trial' in l for l in said) and 'user process fault' in o, tail)
    check(ad + ': what was learned is still there after the restart', ok('what was learned is still there'), tail)
    check(ad + ': the network works after each of the two', k.count('ok  smart: the network works') == 2, tail)
    check(ad + ': going back started the adapter again', any('adapter started again' in l for l in said), tail)
    check(ad + ': switched off and forgotten when asked', ok('switched off it keeps'), tail)
    check(ad + ': no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in k, tail)

def main():
    names = sys.argv[1:] or ['host'] + list(ADAPTERS)
    if 'host' in names: host()
    ads = [n for n in names if n != 'host']
    if ads and not os.path.exists(BIN): sys.exit('build first: tools/build.sh')
    for i, ad in enumerate(ads): adapter(ad, 7300 + list(ADAPTERS).index(ad))
    print('\n%d failed' % len(fails) if fails else '\nall smart driver tests passed')
    sys.stdout.flush()
    os._exit(1 if fails else 0)

main()
