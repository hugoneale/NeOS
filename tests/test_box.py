#!/usr/bin/env python3
"""A Windows program from the drive runs in its sealed box, in the booted system: found through the app drawer, opened in Program
Check, started with Run, and what it wrote and how it ended comes back. A program that crashes and one that never ends leave the
desktop as it was, Stop ends the last. The programs are those of tests/win, put into the home folder of a new NeOS by the build.
  python3 tests/test_box.py [--built]"""
import os, re, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
from PIL import Image
import numpy as np
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OS = 'build/box-os.bin'
if '--built' not in sys.argv:
    env = dict(os.environ, NEOS_SEED=' '.join('tests/win/%s.exe' % n for n in ('cprog', 'wild', 'spin')))
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, env=env)
    os.replace('build/neos-os.bin', OS)
DISK = 'build/box-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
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

q = Q(DISK, kernel=OS, extra=['-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until('p1', t=120), 'the programs of this image are written to /apps on the drive')
    time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    app('cprog.exe', 8); check(boxes() == 0, 'opening a Windows program looks at it and runs nothing')
    click(*RUN)
    check(ended(0, 7), 'Run starts it in a box; it ends by itself with status 7')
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
    app('sealed', 8); click(*SAMPLE)
    check(ended(0, 7), 'the sample program NeOS brings along runs'); time.sleep(2); shot('box-6')
finally:
    open('build/box-boot.log', 'w').write(q.dbg()); q.close()
sys.exit(1 if fails else 0)
