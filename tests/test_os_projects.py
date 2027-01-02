#!/usr/bin/env python3
"""The shell of the mode Project (pkg/modeai) in the booted NeOS image, where it is a program outside the kernel: it starts from the mode
switcher, words typed into it become a project on the sealed drive, its plant is drawn by the program and shown, a task is ticked with the
pointer and the tick is in the note, and it is there again with everything after a visit to the desktop.
Run: tests/test_os_projects.py [--built]   (QEMU with a USB tablet)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/projects-test.img'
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
def click(q, x, y, wait=6):
    q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))])
    time.sleep(0.5)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}]); time.sleep(0.4)
    time.sleep(wait)
def near(a, r, g, b, box):
    """how many pixels of box have about this colour"""
    x0, y0, x1, y1 = box; p = a[y0:y1, x0:x1]
    return int(((abs(p[..., 0] - r) < 14) & (abs(p[..., 1] - g) < 14) & (abs(p[..., 2] - b) < 14)).sum())
def wait_for(q, name, test, t=90):
    """pictures until one passes, at most t seconds; the last one and whether it did"""
    t0 = time.time()
    while True:
        a = shot(q, name)
        if test(a): return True
        if time.time() - t0 > t: return False
        time.sleep(3)
# the plant's three first branches, each in its own part of the picture: rose at the left, blue at the right, green up the middle
PLANT = (380, 150, 1410, 930)
plant = lambda a: near(a, 0xf2, 0x8a, 0x9c, PLANT) > 1500 and near(a, 0x7d, 0xb4, 0xf5, PLANT) > 1500 and near(a, 0x74, 0xd3, 0xa8, PLANT) > 800
GREEN_TICK = lambda a: near(a, 0x23, 0x80, 0x5a, (560, 180, 620, 480)) > 200

q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    time.sleep(8)
    q.key('meta_l', 'spc'); time.sleep(3); q.press('4', settle=12)
    check(q.count(prog_mark('modeai')) == 1, 'the shell runs as a program outside the kernel')
    shot(q, 'projects-0')
    click(q, 718, 334, wait=2)      # an app
    q.typ('Garden', gap=0.15); time.sleep(3); shot(q, 'projects-1'); q.press('ret')
    check(wait_for(q, 'projects-2', plant), 'the words become a project, and the program draws its plant')
    # the branch "Look", and the first of its tasks
    click(q, 160, 331); click(q, 582, 206, wait=2)
    check(wait_for(q, 'projects-3', GREEN_TICK, 40), 'a press ticks a task off')
    click(q, 1818, 34, wait=8)
    q.key('meta_l', 'spc'); time.sleep(3); q.press('4', settle=8)
    check(wait_for(q, 'projects-4', GREEN_TICK, 40), 'after a visit to the desktop it stands as it was left')
    check(q.count(prog_mark('modeai')) == 1, 'and was not started again')
    click(q, 1818, 34, wait=8)
    q.terminal(); q.typ('cd Projects'); q.press('ret', settle=3)
    for d in ('Garden', 'Look'): q.typ('cd ' + d); q.press('ret', settle=3)
    q.typ('cat Tasks.txt'); q.press('ret', settle=5); shot(q, 'projects-5')
    check(q.alive(), 'NeOS still runs')
finally:
    q.close(); os.path.exists(DISK) and os.remove(DISK)
print('projects in the booted system: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
