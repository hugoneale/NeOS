#!/usr/bin/env python3
"""The USB driver outside the kernel, as a module: loaded, used, ended and started again without a restart, at the kernel.

Boots the kernel in QEMU with the `usbmod` switch (kernel/ktest11.p), an xHCI controller with a keyboard and a stick, and
build/mod/usb.mod as a boot module. The kernel's own USB code stays out of the run: the controller's driver, hubs, keyboards
and the drives' commands come from the signed package and run as a process in ring 3. The kernel must take the module in, start
it because the machine has a controller, write the stick and read it back, and get the keys typed here. Then the driver is
ended twice in the middle of 120 writes (each time the kernel finds the same drive again and asks again: every block must read
back right), and once by a fault while a key is held (the key must be let go). It is taken out and loaded again twice with
nothing left behind and a counting thread never missing a beat, and the drive holds what was written before. What is on the
stick is checked from the host at the end. A second boot without a controller must start nothing.
python3 tests/test_usbmod.py"""
import json, os, re, select, socket, subprocess, sys, tempfile, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
MOD = os.path.join(ROOT, 'build', 'mod', 'usb.mod')
TMP = tempfile.mkdtemp(prefix='neos-usbmod-')
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    if not cond:
        fails.append(name)
        if detail: print(detail)

class VM:
    def __init__(self, devs):
        self.sock = os.path.join(TMP, 'qmp.sock')
        if os.path.exists(self.sock): os.remove(self.sock)
        self.p = subprocess.Popen(['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio', '-no-reboot', '-nic', 'none',
                                   '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-append', 'usbmod', '-initrd', MOD,
                                   '-qmp', 'unix:%s,server,nowait' % self.sock, *devs], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        for _ in range(100):
            if os.path.exists(self.sock): break
            time.sleep(0.1)
        s = socket.socket(socket.AF_UNIX); s.connect(self.sock); self.f = s.makefile('rw'); self.f.readline(); self.qmp('qmp_capabilities')
        self.buf = ''
    def qmp(self, cmd, **args):
        self.f.write(json.dumps({'execute': cmd, 'arguments': args}) + '\n'); self.f.flush()
        while True:
            r = json.loads(self.f.readline())
            if 'return' in r or 'error' in r: return r
    def key(self, k, down):
        self.qmp('input-send-event', events=[{'type': 'key', 'data': {'down': down, 'key': {'type': 'qcode', 'data': k}}}])
    def pump(self, limit):
        t = time.time()
        while time.time() - t < limit:
            r, _, _ = select.select([self.p.stdout], [], [], 0.2)
            if r:
                d = os.read(self.p.stdout.fileno(), 65536)
                if not d: return False
                self.buf += d.decode(errors='replace')
        return True
    def wait(self, pattern, limit, n=1):
        t = time.time()
        while len(re.findall(pattern, self.buf)) < n and time.time() - t < limit:
            if not self.pump(0.3): break
        return len(re.findall(pattern, self.buf)) >= n
    def end(self):
        try: self.qmp('quit')
        except Exception: pass
        try: self.p.wait(timeout=5)
        except Exception: self.p.kill()
        try: self.f.close()
        except OSError: pass                                   # the kernel went off by itself

def main():
    if not os.path.exists(BIN) or not os.path.exists(MOD): sys.exit('build first: tools/build.sh')
    img = os.path.join(TMP, 'stick.img')
    with open(img, 'wb') as f:
        f.write(b'NEOS-USBMOD-STICK'.ljust(512, b'\0')); f.truncate(16 << 20)
    print('== an xHCI controller, a keyboard and a stick')
    vm = VM(['-device', 'qemu-xhci,id=x', '-device', 'usb-kbd,bus=x.0,port=1', '-drive', 'file=%s,format=raw,if=none,id=s0,cache=directsync' % img,
             '-device', 'usb-storage,drive=s0,bus=x.0,port=2'])
    try:
        if vm.wait('usb module: type a now', 120):
            time.sleep(0.5); vm.key('a', True); time.sleep(0.1); vm.key('a', False)
        if vm.wait('usb module: hold b now', 240):
            time.sleep(0.5); vm.key('b', True)
            vm.wait(r'usb module: a key held', 60)
            time.sleep(0.5); vm.key('b', False)
        if vm.wait('usb module: type a now', 240, 2):
            # the driver was only just loaded: the key is pressed until the kernel has seen it
            for _ in range(20):
                vm.key('a', True); time.sleep(0.1); vm.key('a', False)
                if vm.wait('usb module: a key typed after', 1): break
        vm.wait('all tests passed|some tests failed', 240)
    finally:
        vm.end()
    o = vm.buf; tail = o[-3000:]
    check('the signed USB driver is taken in', re.search(r'module package 0: \d+', o) is not None and 'ok  usb module: the signed' in o, tail)
    check('a module that is only known does not run', 'ok  usb module: known but not loaded' in o, tail)
    check('it is started because the controller is there', 'ok  usb module: loaded exactly when' in o and 'modules started for this machine: 1' in o, tail)
    m = re.search(r'controllers and devices found: (\d+) (\d+)', o)
    check('the driver, in its own process, finds the controller, the keyboard and the stick (%s)' % (m and m[1] + ' controller, devices ' + m[2]),
          m is not None and int(m[1]) == 1 and int(m[2]) >= 2 and 'ok  usb module: the loaded driver finds' in o
          and 'usb keyboard attached' in o and 'usb mass storage attached' in o, tail)
    check('the stick is written and read back through it', 'ok  usb module: a stick is written' in o, tail)
    check('keys typed here arrive in the kernel', 'ok  usb module: keys typed on the host' in o, tail)
    e = re.search(r'ended in the middle of a write: (\d+), blocks read back right: (\d+), requests asked again: (\d+)', o)
    check('ended twice in the middle of 120 writes: the drive is found again each time and every block reads back right (%s)' % (e and 'asked again %s times' % e[3]),
          e is not None and e[1] == '2' and e[2] == '120' and int(e[3]) >= 2 and 'ok  usb module: ended twice' in o, tail)
    check('a key held when the driver dies of a fault is let go', 'ok  usb module: a key held' in o, tail)
    check('after the fault the watcher has started it again, and the drive holds what was written', 'ok  usb module: after the fault' in o, tail)
    check('taken out three times: process gone, controller quiet, not started again, nothing else stopped',
          o.count('ok  usb module: taken out while running') == 2 and 'ok  usb module: nothing is left behind' in o, tail)
    check('loaded again twice without a restart: the same drive is back, holds what was written and is written again',
          o.count('ok  usb module: loaded again without a restart') == 2, tail)
    check('a key typed after all that arrives', 'ok  usb module: a key typed after' in o, tail)
    fr = re.findall(r'pages free with the module out: (\d+)', o)
    if fr: print('   pages free after each taking out: ' + ', '.join(fr))
    check('no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
    # what is on the stick, seen from the host: the blocks of the 120 writes
    d = open(img, 'rb').read()
    good = 0
    for i in range(120):
        want = b''.join((((k * 2654435761) + i + 100) & 0xffffffff).to_bytes(8, 'little') for k in range(512))
        good += d[(512 + i * 8) * 512:(512 + i * 8) * 512 + 4096] == want
    check('on the stick itself, all 120 blocks are as written (%d)' % good, good == 120)
    print('== no USB controller')
    vm = VM([])
    try: vm.wait('all tests passed|some tests failed', 120)
    finally: vm.end()
    o = vm.buf; tail = o[-2500:]
    check('no controller: the driver is taken in and nothing is started', 'modules started for this machine: 0' in o and 'ok  usb module: loaded exactly when' in o, tail)
    check('no controller: the driver stays out and can be forgotten', 'ok  usb module: no controller' in o, tail)
    check('no controller: no FAIL lines, no kernel panic', 'FAIL' not in o and 'NEOS-PANIC' not in o and 'all tests passed' in o, tail)
    print('\n%d failed' % len(fails) if fails else '\nthe USB driver is loaded, used, ended and started again without a restart')
    sys.stdout.flush()
    os._exit(1 if fails else 0)

main()
