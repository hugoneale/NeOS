#!/usr/bin/env python3
"""A full drive in the booted NeOS: settings and the account are still saved, and the person is told what is not.

The test's volume holds the system's programs and 800 KiB more (tools/mkdisk.py, room=800), so it is quickly full.
Start 1: first-time guide, sign in. A picture is copied in the Terminal until a copy no longer fits on the drive. Then:
  the bell says so (its red dot, and a card "The drive is full" in its panel);
  dark mode is switched on from the View menu, which the settings store must still write (a second copy, then a rename);
  `poweroff` is held back once, with the bell's panel open, because the copies that did not fit would be gone;
  the copies are deleted, everything is on the drive again and the bell's card goes.
  a picture is saved, the drive is filled to its last block, and the picture grows: four lines that fit in its last block, then a fifth that does not.
Start 2 (same drive, switched off without warning): the sign-in screen and not the guide, dark mode is still on, and the picture
on the drive is the last version that fitted, whole.
Run: tests/test_os_full.py [--built]   (about 12 minutes; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/full-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK, 'room=800'], check=True, stdout=subprocess.DEVNULL)
USB = ['-device', 'qemu-xhci', '-device', 'usb-tablet']
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def cmd(q, s, wait=2):
    q.typ(s); q.press('ret', settle=wait)
def click(q, x, y):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.4)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
    time.sleep(3)
def last_w(q):
    """what the desktop last said of its saving: the digit after the last 'W' (0 all saved, bit 0 files, 1 settings, 2 the drive is full)"""
    d = q.dbg(); i = d.rfind('W')
    return int(d[i + 1]) if i >= 0 and d[i + 1:i + 2].isdigit() else -1
def wait_w(q, want, t=120):
    t0 = time.time()
    while time.time() - t0 < t:
        if last_w(q) in want: return True
        time.sleep(0.5)
    return False
def fill(q, name):
    """copy a picture of 69 KB again and again until a copy no longer fits on the drive; how many copies were made"""
    for i in range(60):
        cmd(q, 'cp Pictures/photo.bmp %s%d' % (name, i), 1)
        if i % 3 == 2 and wait_w(q, {5}, 12): break
    wait_w(q, {5}, 120)
    return i + 1
def rose(img):
    """pixels of the bell's panel in the red of an urgent card, pale in light mode and deep in dark mode. Red and no more green
    than blue: the amber of "the drive is nearly full", which is true of this drive for much of the test, has more green"""
    r = img[122:204, 1554:1888]
    return int(((r[:, :, 0] - r[:, :, 1] > 18) & (np.abs(r[:, :, 1] - r[:, :, 2]) < 14)).sum())
def light(img):
    """share of bright pixels in the Terminal's title bar: nearly all in light mode, nearly none in dark mode"""
    return float((img[88:108, 300:1700].min(axis=2) > 200).mean())

q = Q(DISK, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('B', 1, 300); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, 300)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    check(wait_w(q, {0}, 60), 'start 1: with room on the drive everything is saved')
    a = shot(q, 'full-1-room')
    made = fill(q, 'c')
    check(last_w(q) == 5, '%d pictures are copied and do not all fit: the desktop knows files are not on the drive, and that it is full (%d)' % (made, last_w(q)))
    time.sleep(3)
    t0 = time.time(); click(q, 1597, 35)
    b = shot(q, 'full-2-bell')
    while rose(b) <= 10000 and time.time() - t0 < 30:          # one click; a busy machine draws the panel late
        time.sleep(1); b = shot(q, 'full-2-bell')
    check(rose(a) < 3000 and rose(b) > 10000, 'the bell\'s panel shows a card for it, %d s after the click (%d pixels of the card\'s colour, %d before)' % (time.time() - t0, rose(b), rose(a)))
    q.press('esc', settle=1)
    # dark mode, from the View menu: a setting changed while the drive is full
    check(light(a) > 0.8, 'the desktop is in light mode (%.2f)' % light(a))
    click(q, 343, 36); click(q, 374, 135)
    time.sleep(8)                                              # the settings are looked at every two seconds
    c = shot(q, 'full-3-dark')
    check(light(c) < 0.2, 'dark mode is switched on (%.2f)' % light(c))
    check(last_w(q) == 5, 'the setting was written to the full drive: only files are reported as not saved (%d)' % last_w(q))
    click(q, 960, 500)
    cmd(q, 'poweroff', 5)
    d = shot(q, 'full-4-held')
    check(q.alive() and rose(d) > 10000, 'poweroff is held back the first time, and the bell\'s panel says what would be lost')
    q.press('esc', settle=1)
    click(q, 960, 500)
    for i in range(made): cmd(q, 'rm c%d' % i, 1)
    check(wait_w(q, {0}, 180), 'the copies are deleted: everything is on the drive again (%d)' % last_w(q))
    time.sleep(3)
    click(q, 1597, 35)
    e = shot(q, 'full-5-clear')
    check(rose(e) < 3000, 'and the bell\'s card is gone (%d)' % rose(e))
    q.press('esc', settle=1); click(q, 960, 500)
    # a file that is on the drive gets a new version that does not fit: the one on the drive has to stay whole.
    # A picture of 69174 bytes ends 458 bytes before the end of its last block, so 600 bytes more need one block more
    cmd(q, 'clear'); n0 = q.count('S0'); cmd(q, 'cp Pictures/photo.bmp n')
    check(until(q, 'S0', n=n0 + 1, t=60) and last_w(q) == 0, 'a picture is copied and written to the drive')
    fill(q, 'd')
    check(last_w(q) == 5, 'the drive is filled again (%d)' % last_w(q))
    time.sleep(12)
    late = q.dbg()[q.dbg().rfind('W0'):]
    for name in sorted(set(re.findall(r'F/home/neo/(d\d+) ', late))): cmd(q, 'rm ' + name)
    check(wait_w(q, {0}, 120), 'the copies that did not fit are deleted (%d)' % last_w(q))
    for i in range(20):                                        # the last blocks, one at a time
        cmd(q, 'echo x > e%d' % i, 5)
        if last_w(q) == 5: break
    check(last_w(q) == 5, 'small files take the last blocks, until one no longer fits (%d files)' % i)
    time.sleep(8)
    for name in sorted(set(re.findall(r'F/home/neo/(e\d+) ', q.dbg()[q.dbg().rfind('W0'):]))): cmd(q, 'rm ' + name)
    check(wait_w(q, {0}, 120), 'without it everything is on the drive, and no block is free')
    for i in range(4): cmd(q, 'echo ' + 'a' * 100 + ' >> n', 6)
    check(last_w(q) == 0, 'four lines of 101 bytes are added to the first picture and saved: they fit in its last block')
    cmd(q, 'echo ' + 'a' * 100 + ' >> n')
    check(wait_w(q, {5}, 120) and '/home/neo/n ' in q.dbg()[q.dbg().rfind('W0'):], 'a fifth line needs one block more: that version does not fit')
    time.sleep(15)                                             # and is tried once more
    check('NEOS-PANIC' not in q.dbg() and q.alive(), 'nothing stopped')
finally:
    open('build/full-boot1.log', 'w').write(q.dbg())
    q.close()

q = Q(DISK, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('A', 1, 300); time.sleep(1)
    q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 600); time.sleep(12)
    check(until(q, 'g1', t=60) and 'g0' not in q.dbg(), 'start 2: the sign-in screen, not the first-time guide: the account was saved')
    q.sign_in(ACC, 300)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    f = shot(q, 'full-6-again')
    check(light(f) < 0.2, 'dark mode is still on after the restart (%.2f)' % light(f))
    # The picture on the drive must be the last version that fitted, whole: the one with four lines added, not a part of the one
    # with five. `ls -l` shows sizes for a folder, to a tenth of a KB, and a line is 101 bytes: the same file is made again here
    # and both are copied into Pictures. Of the six there, four show 67.5 KB, and these two 67.9 (with the fifth line it would be 68.0).
    # Three commands stand above the list, 50 pixels each; a line of it is 22 pixels high, and the size stands in front
    cmd(q, 'cp Pictures/photo.bmp r')
    for i in range(4): cmd(q, 'echo ' + 'a' * 100 + ' >> r')
    cmd(q, 'clear'); cmd(q, 'cp n Pictures'); cmd(q, 'cp r Pictures'); cmd(q, 'ls -l Pictures'); time.sleep(3)
    g = shot(q, 'full-7-whole')
    rows = [g[279 + 22 * k:301 + 22 * k, 50:122] for k in range(6)]
    same = sorted(sum(1 for r in rows if np.abs(r - x).max() < 40) for x in rows)
    check(all((r.max(axis=2) > 120).sum() > 60 for r in rows) and same == [2, 2, 4, 4, 4, 4],
          'the picture on the drive is the last version that fitted, whole (%s)' % same)
finally:
    open('build/full-boot2.log', 'w').write(q.dbg())
    q.close()
print('\n' + ('all full-drive tests passed' if not fails else 'FAILED: ' + ', '.join(fails)))
sys.exit(1 if fails else 0)
