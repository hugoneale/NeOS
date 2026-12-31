#!/usr/bin/env python3
"""A picture as the desktop's background lives through a restart: files get new numbers at every start, and the one before it in the
folder is deleted first, so only its name finds it again.
Run: tests/test_os_wallpaper.py [--built]   (QEMU with a USB tablet; about 5 minutes without KVM)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/wallpaper-test.img'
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
def cmd(q, s, wait=3):
    q.typ(s); q.press('ret', settle=wait)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def at(q, x, y):
    q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))])
    time.sleep(0.3)
def button(q, down):
    q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}]); time.sleep(0.3)
def drag(q, pts):
    at(q, *pts[0]); button(q, True)
    for p in pts[1:]: at(q, *p)
    button(q, False); time.sleep(10)
def white_box(a):
    """the largest all-white rectangle's corner and size: the empty canvas"""
    w = (a.min(2) >= 254)
    rows = w.sum(1); ys = np.nonzero(rows >= 600)[0]
    if len(ys) < 400: return None
    y0, y1 = ys[0], ys[-1]
    xs = np.nonzero(w[(y0 + y1) // 2])[0]
    return int(xs[0]), int(y0), int(xs[-1] - xs[0] + 1), int(y1 - y0 + 1)
def reds(a): return int(((abs(a[..., 0] - 0xc8) < 6) & (abs(a[..., 1] - 0x10) < 6) & (abs(a[..., 2] - 0x2e) < 6)).sum())

q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    check(until(q, 'p1', t=180), 'the programs of this image are written to /apps on the drive')
    time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.terminal()
    # bars.nim comes first in the folder; without it the numbers after a restart are other ones
    cmd(q, 'rm Pictures/bars.nim', 3)
    # how much of the gap between the Terminal's window and the taskbar has lava.nim's rose, which the theme's own background never has there
    rose = lambda a: float((a[1000:1008, 600:1700, 0] - a[1000:1008, 600:1700, 1] > 90).mean())
    e0 = rose(shot(q, 'wallpaper-0'))
    cmd(q, 'open photos', 8)
    q.press('ret', settle=1)
    for _ in range(20):
        time.sleep(4); a = shot(q, 'wallpaper-1')
        if ((a[..., 0] > 200) & (a[..., 1] < 120) & (a[..., 2] > 60) & (a[..., 2] < 140)).sum() > 100000: break
    at(q, 1112, 212); button(q, True); button(q, False)
    e1 = e0
    for _ in range(10):
        time.sleep(6); e1 = rose(shot(q, 'wallpaper-2'))
        if e1 > 0.5: break
    check(e0 < 0.05 and e1 > 0.5, 'the picture is the background (rose below the windows went from %.2f to %.2f)' % (e0, e1))
    time.sleep(15)      # settings and files reach the drive
finally:
    open('build/wallpaper-boot.log', 'w').write(q.dbg()); q.close()
q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('A', 1, 90); time.sleep(1)
    q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 180); time.sleep(12)
    q.sign_in(ACC)
    e2 = 0
    for _ in range(12):
        time.sleep(6); a = shot(q, 'wallpaper-3'); e2 = rose(a)
        if e2 > 0.5: break
    area = int(((a[..., 0] > 200) & (a[..., 1] < 120) & (a[..., 2] > 60) & (a[..., 2] < 140)).sum())
    check(e2 > 0.5 and area > 100000, 'after a restart it is the same picture (rose %.2f there, %d rose pixels)' % (e2, area))
    check(q.alive(), 'the desktop is up')
finally:
    open('build/wallpaper-boot2.log', 'w').write(q.dbg()); q.close()
print('wallpaper in the image: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
