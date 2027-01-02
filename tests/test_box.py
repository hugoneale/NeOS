#!/usr/bin/env python3
"""A Windows program from the drive runs in its sealed box, in the booted system: found through the app drawer, opened in Program
Check, started with Run, and what it wrote and how it ended comes back. A program that crashes and one that never ends leave the
desktop as it was, Stop ends the last. The programs are those of tests/win, put into the home folder of a new NeOS by the build.
  python3 tests/test_box.py [--built]"""
import hashlib, os, re, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
from PIL import Image
import numpy as np
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OS = 'build/box-os.bin'
if '--built' not in sys.argv:
    full = '+Programs/fill_%s:%d:190' % (hashlib.sha256(open('tests/win/fill.exe', 'rb').read()).hexdigest()[:8], 7680 << 10)
    env = dict(os.environ, NEOS_SEED=' '.join(['tests/win/%s.exe' % n for n in ('text', 'wild', 'spin', 'files', 'fill', 'net', 'threads', 'typed', 'asks')] + [full]))
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, env=env)
    os.replace('build/neos-os.bin', OS)
DISK = 'build/box-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL); os.truncate(DISK, 96 << 20)     # room for more than a program may have: the volume grows to the end of an NVMe drive
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
PROGS = [l.split()[0] for l in open('prog/PROGS') if l.strip() and l[0] != '#']
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def until(mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def click(x, y, settle=1.5):
    q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))])
    time.sleep(0.4)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
    time.sleep(settle)
def app(name, wait=6):
    q.key('meta_l'); time.sleep(3); q.typ(name); time.sleep(1); q.press('ret', settle=wait)
# Program Check is the second window and the box the third: where they open is known (shell/wm.p wm_open)
ALLOW, SWITCH = (578, 306), (811, 403)      # Program Check's third tab, and the one switch on it
RUN, QUAR, STOP, SAMPLE, SHUT = (288, 807), (740, 807), (864, 222), (332, 328), (925, 160)
def boxes(): return q.count('u1' + chr(97 + PROGS.index('box')))
def ended(how, status, t=40):
    """the next box ended this way (WBW_ in box/win.p), with this exit status"""
    global seen
    seen += 1
    return until('X', seen, t) and re.findall(r'X(\d)([0-9a-f]{8})', wait9())[seen - 1] == (str(how), '%08x' % status)
def wait9(): time.sleep(1); return q.dbg()
def wrote(im): return int((im[262:330, 200:930].sum(axis=2) < 300).sum())      # dark letters in the first lines of the box's page
seen = 0

q = Q(None, kernel=OS, extra=['-drive', 'file=%s,format=raw,if=none,id=d0' % DISK, '-device', 'nvme,drive=d0,serial=neos0', '-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until('p1', t=120), 'the programs of this image are written to /apps on the drive')
    time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    app('text.exe', 8); check(boxes() == 0, 'opening a Windows program looks at it and runs nothing')
    click(*RUN)
    check(ended(0, 7, 90), 'Run starts it in a box: printf, numbers and strings are as in the C library of Windows, and as in the compiler\'s own printf')
    time.sleep(2); a = shot('box-1'); print('letters: %d' % wrote(a))
    check(wrote(a) > 200, 'and what it wrote with printf stands in the window')
    click(*SHUT, 3)
    app('wild.exe', 8); click(*RUN)
    check(ended(1, 0xc0000005), 'a program that writes where nothing is ends alone, as a memory fault')
    time.sleep(2); shot('box-2')
    check(boxes() == 2, 'in a process of its own')
    click(*SHUT, 3)
    app('spin.exe', 8); click(*RUN, 8)
    check(q.count('X') == seen and q.alive(), 'a program that never ends goes on, and so does the desktop'); shot('box-3')
    click(*STOP)
    check(ended(5, 0xc000013a), 'Stop ends it'); time.sleep(2); shot('box-4')
    click(*SHUT, 3)
    click(*RUN, 6); n = boxes(); click(*SHUT, 5)
    check(n == 4 and q.count('X') == seen and q.alive(), 'closing the window ends a running program with it')
    click(*QUAR, 4); click(*RUN, 6); shot('box-5')
    check(boxes() == 4, 'from Quarantine nothing starts')
    app('files.exe', 8); click(*ALLOW, 3); shot('box-7'); click(*RUN)
    check(ended(0, 5), 'files start out switched off: a program that asks for one is refused'); time.sleep(2); shot('box-8')
    click(*SHUT, 3); click(*SWITCH, 3); shot('box-9'); click(*RUN)
    check(ended(0, 7), 'with the switch on it reads and writes in its own folder, and gets nowhere else'); time.sleep(2); shot('box-10')
    click(*SHUT, 3); click(*RUN)
    check(ended(0, 7), 'a second run finds what the first one saved'); time.sleep(2); shot('box-11')
    click(*SHUT, 3)
    app('fill.exe', 8); click(*ALLOW, 3); click(*SWITCH, 3); t = time.time(); click(*RUN)
    check(ended(0, 7, 90), 'a program that tries to fill the drive is stopped at 8 MB and at 200 files'); print('it took %d s' % (time.time() - t)); time.sleep(2); shot('box-12')
    click(*SHUT, 3)
    app('net.exe', 8); click(*RUN)
    check(ended(0, 7), 'a program that calls home by name, number and four libraries is refused each time, and goes on'); time.sleep(2); a = shot('box-13')
    check(int((a[590:606, 240:760].sum(axis=2) < 300).sum()) > 100, 'and the window shows the address it wanted')      # dark letters where otherwise nothing is
    click(*SHUT, 3)
    app('threads.exe', 8); t = time.time(); click(*RUN)
    check(ended(0, 9, 150), 'threads: locks, events, sums with a point, sorting in three threads at once, a fine clock'); print('it took %d s' % (time.time() - t)); time.sleep(2); shot('box-14')
    click(*SHUT, 3)
    app('asks.exe', 8); n = boxes(); click(*RUN, 1); t = time.time(); had = 0
    while time.time() - t < 60 and (boxes() == n or wrote(shot('box-18')) > 40): time.sleep(1)      # its window is open, and its page empty
    for k in ('q', 'up', 'ret'):                                   # each key once the program has asked for it: it calculates for a while first
        t = time.time()
        while time.time() - t < 90:
            now = wrote(shot('box-18'))
            if now > had + 40: break
            time.sleep(1)
        had = now; time.sleep(1); q.press(k, settle=1)
    check(ended(0, 8), 'mathematics, the environment, one key at a time and "press any key" are as on Windows'); time.sleep(2); shot('box-19')
    click(*SHUT, 3)
    app('terminal', 6); q.typ('run typed.exe one "two words" a\\"b c:\\d\\'); q.press('ret', settle=12); a = shot('box-15')
    check(q.count('X') == seen, 'started from the Terminal with arguments, a program that asks something waits for the person')
    for line in ('6 7.4', 'Ada Lovelace', 'x', 'raw', 'wide'):
        q.typ(line)
        if line == '6 7.4': q.press('backspace'); q.typ('5')
        time.sleep(1); shot('box-16') if line[0] == 'A' else None
        q.press('ret', settle=1.5)
    q.key('ctrl', 'z')
    check(ended(0, 6), 'what is typed reaches it: numbers, a line, letters, and the end; and numbers with a point are read to the last bit'); time.sleep(2); shot('box-17')
    click(SHUT[0] + 34, SHUT[1] + 34, 3); click(SHUT[0] + 220, SHUT[1], 3)      # it opened beside the Terminal, which closes after it
    app('sealed', 8); click(*SAMPLE)
    check(ended(0, 7), 'the sample program NeOS brings along runs'); time.sleep(2); shot('box-6')
finally:
    open('build/box-boot.log', 'w').write(q.dbg()); q.close()
sys.exit(1 if fails else 0)
