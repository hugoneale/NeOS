#!/usr/bin/env python3
"""Battery, mains, lid, power button and sleep, in a virtual machine that is given a battery.
QEMU has no battery, so the test hands it one more ACPI table (tests/aml/qemu_battery.asl) whose methods read their state from
the second serial port, and plays the laptop's embedded controller on the other end of that port.
kernel  the kernel alone (`acpitest`): tables load without an error, and five readings follow what the "controller" says
os      the booted desktop: the tray's battery fills and empties, goes red when low and shows the bolt on mains; `sleep`
        darkens the screen until a key, the power button sends it to sleep and wakes it, and so does the lid
plain   the desktop without the extra table: no battery is shown, nothing of the firmware is run
Run: tests/test_battery.py [kernel] [os] [plain]   (--built: do not build first)"""
import os, re, socket, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
which = [a for a in sys.argv[1:] if not a.startswith('--')] or ['kernel', 'os', 'plain']
if '--built' not in sys.argv:
    if 'kernel' in which: subprocess.run(['tools/build.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if 'os' in which or 'plain' in which: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
os.makedirs('build/aml', exist_ok=True)
r = subprocess.run(['iasl', '-p', 'build/aml/qemu_battery', 'tests/aml/qemu_battery.asl'], capture_output=True, text=True)
if r.returncode: sys.exit('iasl failed: ' + r.stdout[-2000:])
TABLE = ['-acpitable', 'file=build/aml/qemu_battery.aml']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
DISCH, CHARGE, LOW, MAINS, IN, LIDSHUT = 1, 2, 4, 8, 16, 32
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

class EC:
    """the other end of the second serial port"""
    def __init__(self, path):
        self.path = path
        if os.path.exists(path): os.remove(path)
        self.arg = ['-serial', 'unix:%s,server,nowait' % path]
    def open(self):
        for _ in range(100):
            if os.path.exists(self.path): break
            time.sleep(0.1)
        self.s = socket.socket(socket.AF_UNIX); self.s.connect(self.path)
    def say(self, flags, pct=None):
        self.s.send(bytes(([pct] if pct is not None else []) + [0x80 | flags]))          # the state last: it closes the message

def kernel():
    ec = EC('/tmp/neos-ec-%d.sock' % os.getpid())
    p = subprocess.Popen(['qemu-system-x86_64', '-kernel', 'build/neos.bin', '-m', '512M', '-display', 'none', '-serial', 'stdio', *ec.arg,
                          '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'acpitest', *TABLE],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    ec.open(); ec.say(IN | DISCH, 73)
    lines, seen = [], 0
    try:
        for line in p.stdout:
            lines.append(line.rstrip())
            if line.startswith('bat '):
                seen += 1
                if seen == 2: ec.say(IN | MAINS | CHARGE, 40)
                if seen == 3: ec.say(MAINS)
                if seen == 4: ec.say(IN | DISCH | LOW | LIDSHUT, 3)
    finally:
        try: p.wait(60)
        except subprocess.TimeoutExpired: p.kill()
    head = [l for l in lines if l.startswith('acpi: ')]
    bats = [l.split()[1:] for l in lines if l.startswith('bat ')]
    check(len(head) == 1 and bool(re.match(r'acpi: tables 2, names \d+, errors 0, batteries 1$', head[0])), "QEMU's own tables and the battery table load without an error (%s)" % (head and head[0]))
    # present percent state rate remaining full design mV unit mains minutes lid
    want = {'on battery at 73 %, 175 minutes left': '1 73 1 12000 35040 48000 50000 11100 0 0 175 1',
            'charging at 40 % on mains, 144 minutes to full': '1 40 2 12000 19200 48000 50000 11100 0 1 144 1',
            'battery taken out, on mains': '0 -1 0 -1 -1 -1 -1 -1 -1 1 -1 1',
            'nearly empty at 3 %, lid closed': '1 3 5 12000 1440 48000 50000 11100 0 0 7 0'}
    for what, w in want.items(): check(w.split() in bats, 'the kernel reads: %s' % what)
    if fails: print('\n'.join(lines[-30:]))

def boot(extra, ec=None):
    disk = 'build/battery-test.img'
    subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
    q = Q(None, kernel='build/neos-os.bin', extra=['-drive', 'file=%s,format=raw,if=none,id=d0' % disk, '-device', 'nvme,drive=d0,serial=neos0', *extra])
    if ec: ec.open()
    q.wait_for('B', 1, 180); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    return q

def wait_mark(q, mark, n=1, timeout=30):
    t = time.time()
    while q.dbg().count(mark) < n:
        if time.time() - t > timeout: return False
        time.sleep(0.2)
    return True

def tray(q, name):
    """the battery in the top bar: the picture, and how many of its inner pixels are bright, red, dark"""
    from PIL import Image
    path = 'build/battery-%s.ppm' % name
    time.sleep(2.5); q.shot(path)
    im = Image.open(path).convert('RGB')
    im.save(path[:-3] + 'png')
    # the battery stands left of the quick settings, 474 pixels from the bar's right edge (shell/desk.p), with a bolt before it on
    # mains; the part of the bar from the Hive's pill to the bell holds it, and neither the clock nor the account's disc
    w, h = im.size
    box = im.crop((w - 560, 0, w - 300, 64))
    box.save('build/battery-%s-bar.png' % name)
    return im, box

def os_():
    ec = EC('/tmp/neos-ec-%d.sock' % os.getpid())
    q = boot(['-serial', 'null', *ec.arg, *TABLE], ec)
    try:
        head = re.findall(r'acpi: tables 2, names \d+, errors 0, batteries 1', q.dbg())
        check(len(head) == 1, 'the desktop starts with the battery table loaded and no error')
        check(wait_mark(q, '[100;0;1]'), 'at first: full, on mains')
        shots = {}
        ec.say(IN | DISCH, 73); check(wait_mark(q, '[73;1;0]'), 'unplugged at 73 %: the system follows within seconds'); shots['73'] = tray(q, '73')
        ec.say(IN | DISCH, 12); check(wait_mark(q, '[12;1;0]'), 'down to 12 %'); shots['12'] = tray(q, '12')
        ec.say(IN | MAINS | CHARGE, 40); check(wait_mark(q, '[40;2;1]'), 'plugged in at 40 %: charging'); shots['40'] = tray(q, '40')
        ec.say(MAINS); check(wait_mark(q, '[x;0;1]'), 'battery taken out'); shots['none'] = tray(q, 'none')
        ec.say(IN | DISCH, 73); wait_mark(q, '[73;1;0]', 2)
        # what the top bar shows: find the battery's fill by colour inside the icon
        def fill(box):
            import numpy as np
            a = np.asarray(box).astype(int)
            red = ((a[..., 0] > 190) & (a[..., 1] < 130) & (a[..., 2] < 150)).sum()
            return int(red)
        # the fill is 11 pixels long when full and 6 high: at 12 % it is one red column
        check(fill(shots['12'][1]) >= 4 and fill(shots['73'][1]) == 0 and fill(shots['40'][1]) == 0, 'the tray battery is red at 12 %% and at no other time (%d, %d, %d red pixels)' % (fill(shots['12'][1]), fill(shots['73'][1]), fill(shots['40'][1])))
        import numpy as np
        d = lambda a, b: int((np.abs(np.asarray(shots[a][1]).astype(int) - np.asarray(shots[b][1]).astype(int)).sum(2) > 60).sum())
        check(d('73', '40') > 20 and d('73', 'none') > 20 and d('40', 'none') > 10, 'and looks different at 73 %%, charging at 40 %% and without a battery (%d, %d, %d pixels differ)' % (d('73', '40'), d('73', 'none'), d('40', 'none')))
        # the Terminal
        q.terminal()
        q.typ('battery'); q.press('ret', settle=2); q.shot('build/battery-terminal.ppm')
        # sleep from the Terminal, a key wakes
        def asleep(n, how):
            ok = wait_mark(q, 'z', n, 20); time.sleep(1.5); q.shot('build/battery-asleep.ppm')
            from PIL import Image
            dark = Image.open('build/battery-asleep.ppm').convert('L').getextrema()[1]
            check(ok and dark == 0, '%s: the screen goes dark (brightest pixel %d)' % (how, dark))
        z0 = q.dbg().count('z')
        q.typ('sleep'); q.key('ret')
        asleep(z0 + 1, '`sleep` in the Terminal')
        Z0 = q.dbg().count('Z')
        q.key('spc'); check(wait_mark(q, 'Z', Z0 + 1, 20), 'a key wakes it')
        time.sleep(3); q.shot('build/battery-woke.ppm')
        g = q.count('g2'); q.typ(ACC); q.key('ret')
        try: q.wait_for('g2', g + 1, 90); ok = True
        except TimeoutError: ok = False
        check(ok, 'after waking the password is asked for, and the desktop is back')
        time.sleep(3)
        # the power button
        q.cmd('system_powerdown'); asleep(z0 + 2, 'the power button')
        q.cmd('system_powerdown'); check(wait_mark(q, 'Z', Z0 + 2, 20), 'the power button again wakes it')
        time.sleep(3); g = q.count('g2'); q.typ(ACC); q.key('ret'); q.wait_for('g2', g + 1, 90); time.sleep(3)
        # the lid
        ec.say(IN | DISCH | LIDSHUT); asleep(z0 + 3, 'closing the lid')
        ec.say(IN | DISCH); check(wait_mark(q, 'Z', Z0 + 3, 20), 'opening the lid wakes it')
        time.sleep(3); g = q.count('g2'); q.typ(ACC); q.key('ret'); q.wait_for('g2', g + 1, 90); time.sleep(3)
        q.shot('build/battery-after.ppm')
        check(q.alive() and 'NEOS-PANIC' not in q.dbg(), 'the system is still running after three sleeps')
    finally:
        open('build/battery-os.log', 'w').write(q.dbg()); q.close()

def plain():
    q = boot([])
    try:
        time.sleep(4)
        head = re.findall(r'acpi: tables \d+, names \d+, errors 0, batteries 0', q.dbg())
        check(len(head) == 1, 'without the table: no battery, no error (%s)' % (head and head[0]))
        check(not re.search(r'\[[0-9x]+;\d;\d\]', q.dbg()), 'and no battery reading is ever reported')
        tray(q, 'plain')
    finally: q.close()

for w in which: {'kernel': kernel, 'os': os_, 'plain': plain}[w]()
print('%d failed' % len(fails) if fails else 'all battery and sleep tests passed')
sys.exit(1 if fails else 0)
