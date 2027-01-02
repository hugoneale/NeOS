#!/usr/bin/env python3
"""The picture apps as programs outside the kernel, in the booted NeOS image: Paint starts from /apps, its canvas comes from the
desktop's sheet of pictures, the held pointer draws on it, the painting is saved as PNG and the Image Viewer shows that file.
Run: tests/test_os_pictures.py [--built]   (QEMU with a USB tablet; about 10 minutes without KVM)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/pictures-test.img'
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
    """the corner and size of the all-white rectangle in the middle of the white rows: the empty canvas. A window behind it is white too"""
    w = (a.min(2) >= 254)
    ys = np.nonzero(w.sum(1) >= 600)[0]
    if len(ys) < 400: return None
    y = (ys[0] + ys[-1]) // 2
    ends = np.flatnonzero(np.diff(np.concatenate(([0], w[y].astype(int), [0]))))       # where a run of white begins, where it ends, ...
    x0, x1 = max(zip(ends[::2], ends[1::2]), key=lambda r: r[1] - r[0])
    full = w[:, x0:x1].all(1); y0 = y1 = y
    while y0 > 0 and full[y0 - 1]: y0 -= 1
    while y1 < len(full) and full[y1]: y1 += 1
    return int(x0), int(y0), int(x1 - x0), int(y1 - y0)
def reds(a): return int(((abs(a[..., 0] - 0xc8) < 6) & (abs(a[..., 1] - 0x10) < 6) & (abs(a[..., 2] - 0x2e) < 6)).sum())
def red_ink(a):
    """the same stroke in a picture made smaller without squares: its edge is red mixed with the white beside it, and counts from half on"""
    t = (255 - a[..., 1]) / (255 - 0x10)
    return int(((t >= .5) & (abs(a - (255 + (np.array([0xc8, 0x10, 0x2e]) - 255) * t[..., None])) < 8).all(-1)).sum())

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
    # Photos first: its small pictures are worked out in the program and shown from the desktop's sheet
    cmd(q, 'open photos', 8)
    check(q.count(prog_mark('photos')) == 1, 'Photos runs as a program outside the kernel')
    t0 = time.time(); n = 0
    while time.time() - t0 < 240:
        p = shot(q, 'pictures-0')
        n = int(((p[..., 0] == 255) & (p[..., 1] == 224) & (p[..., 2] == 0)).sum())       # the yellow of the test bars, in two files
        if n > 1500: break
        time.sleep(6)
    check(n > 1500, 'the small pictures of the Pictures folder show (%d yellow pixels after %d s)' % (n, time.time() - t0))
    # the second picture as the desktop's background, asked for by the program, and the theme's own again
    # how much of the gap between the Terminal's window and the taskbar has lava.nim's rose, which the theme's own background never has there
    rose = lambda a: float((a[1000:1008, 600:1700, 0] - a[1000:1008, 600:1700, 1] > 90).mean())
    e0 = rose(shot(q, 'pictures-w0'))
    q.press('right', settle=2); q.press('ret', settle=1)
    # until the picture is shown large the button at that place is another one
    for _ in range(15):
        time.sleep(4); a = shot(q, 'pictures-w0b')
        if ((a[..., 0] > 200) & (a[..., 1] < 120) & (a[..., 2] > 60) & (a[..., 2] < 140)).sum() > 100000: break
    at(q, 1112, 212); button(q, True); button(q, False)
    e1 = e0
    for _ in range(10):
        time.sleep(6); e1 = rose(shot(q, 'pictures-w1'))
        if e1 > 0.5: break
    check(e0 < 0.05 and e1 > 0.5, 'Photos makes a picture the desktop\'s background (rose below the windows went from %.2f to %.2f)' % (e0, e1))
    at(q, 1112, 212); button(q, True); button(q, False)
    e2 = e1
    for _ in range(10):
        time.sleep(6); e2 = rose(shot(q, 'pictures-w2'))
        if e2 < 0.05: break
    check(e2 < 0.05, 'and gives the theme\'s background back (%.2f)' % e2)
    at(q, 1500, 800); button(q, True); button(q, False); time.sleep(2)
    cmd(q, 'kill 3', 6)
    cmd(q, 'open paint', 8)
    check(q.count(prog_mark('paint')) == 1, 'Paint runs as a program outside the kernel')
    # a slow machine needs a while to hand the program its memory and to take the first canvas over
    t0 = time.time()
    while True:
        a = shot(q, 'pictures-1'); box = white_box(a)
        if box or time.time() - t0 > 120: break
        time.sleep(5)
    print('  the canvas showed after %d s' % (time.time() - t0), flush=True)
    check(box is not None and box[2] == 640 and box[3] == 480, 'its canvas of 640 x 480 is shown: %s' % (box,))
    if box:
        x, y = box[0], box[1]
        r0 = reds(a)
        drag(q, [(x + 80, y + 80), (x + 200, y + 120), (x + 320, y + 260), (x + 500, y + 300)])
        # without KVM the desktop draws a few frames a second and takes the program's changes at that pace: wait until they are all there
        r1 = r0
        for _ in range(20):
            time.sleep(6); b = shot(q, 'pictures-2'); r = reds(b)
            if r == r1 and r > r0: break
            r1 = r
        check(r1 - r0 > 1500 and tuple(b[y + 300, x + 500]) != (255, 255, 255), 'the held pointer draws a red stroke to where the button came up (%d red pixels more)' % (r1 - r0))
        q.key('ctrl', 's'); time.sleep(20)
        shot(q, 'pictures-3')
        at(q, 1500, 700); button(q, True); button(q, False); time.sleep(2)      # the Terminal behind Paint takes the keys again
        cmd(q, 'kill 3', 4)
        # Paint is closed first: on this machine of 512 MB the Viewer's 90 MB do not fit beside it
        cmd(q, 'view Pictures/Painting.png', 10)
        for _ in range(30):
            c = shot(q, 'pictures-4')
            if red_ink(c) > 1500: break
            time.sleep(6)
        check(q.count(prog_mark('viewer')) == 1 and red_ink(c) > 1500, 'the painting was saved as PNG and the Image Viewer shows it (%d red pixels)' % red_ink(c))
        # a quarter turn in the Viewer: the stroke that lay wider than high now stands
        def red_box(a):
            a = a[250:695, 220:1140]          # where the Viewer shows its picture
            m = (abs(a[..., 0] - 0xc8) < 6) & (abs(a[..., 1] - 0x10) < 6) & (abs(a[..., 2] - 0x2e) < 6)
            ys, xs = np.nonzero(m.any(1))[0], np.nonzero(m.any(0))[0]
            return (int(xs[-1] - xs[0]), int(ys[-1] - ys[0])) if len(xs) else (0, 0)
        b0 = red_box(c)
        q.typ('r'); b1 = b0
        for _ in range(20):
            time.sleep(6); d = shot(q, 'pictures-5'); b1 = red_box(d)
            if b1[1] > b1[0]: break
        check(b0[0] > b0[1] and b1[1] > b1[0], 'R in the Image Viewer turns the picture (the stroke was %s, is %s)' % (b0, b1))
        q.key('ctrl', 's'); time.sleep(25)
        before = shot(q, 'pictures-6')
        check(q.count(prog_mark('viewer')) == 1 and 'stopped' not in q.dbg()[-400:], 'Save a copy leaves the Viewer running')
        # Print Screen, Enter, Save: the desktop keeps the screen as a PNG, and the Viewer's Next finds nothing new in Pictures itself
        q.key('print'); time.sleep(8); q.press('ret', settle=8)
        # Save on the card in the corner (shell/snipcard.p): a picture of 1920 x 1080 is 200 high there, and the button stands under it
        at(q, 1813, 1028); button(q, True); button(q, False); time.sleep(60)
        at(q, 1500, 700); button(q, True); button(q, False); time.sleep(2)
        cmd(q, 'view Pictures/Screenshots/Screenshot.png', 10)
        # what the Viewer shows is the screen as it was, made smaller: 1920 x 1080 fits into its frame as 768 x 432. It is read row by row over
        # the picture before, so it is looked at until it is all there
        small = np.asarray(Image.fromarray(before.astype(np.uint8)).resize((768, 432), Image.BOX), dtype=np.int16); off = 255.0
        for _ in range(20):
            time.sleep(6); e = shot(q, 'pictures-7')
            off = min(float(abs(e[256 + b:688 + b, 294 + a:1062 + a] - small).mean()) for a in range(-3, 4) for b in range(-3, 4))
            if off < 12: break
        check(off < 12, 'Print Screen saved the screen as a PNG and the Viewer shows it (%.1f of 255 away from the screen made smaller)' % off)
    check(q.alive(), 'the desktop is still up')
finally:
    open('build/pictures-boot.log', 'w').write(q.dbg()); q.close()
print('pictures in the image: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
