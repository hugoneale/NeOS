#!/usr/bin/env python3
"""The snapshot of the home folder in the booted NeOS (docs/STORAGE.md, shell/persist.p).

Start 1: first-time guide, sign in. In the Terminal a note is written and a picture copied, and `snapshot now` takes a snapshot.
  Then the note is written over, the picture deleted and a new file made, and `restore` asks for the snapshot at the next start.
Start 2 (same drive, switched off without warning): before the files are read, the note and the picture go back to where they
  were, as they were; the file made after the snapshot stays. The bell says that files were put back.
Start 3: nothing was asked for, so nothing is put back.
Run: tests/test_os_snap.py [--built]   (about 12 minutes; QEMU, numpy and Pillow needed)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/snap-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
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
def click(q, x, y):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.4)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
    time.sleep(3)
def saved(q, s, t=60):
    """type a command that changes a file and wait until the desktop has written the files to the drive ('S' and how many failed)"""
    n = q.count('S0'); q.typ(s); q.press('ret', settle=1)
    try: q.wait_for('S0', n + 1, t)
    except TimeoutError: return False
    time.sleep(1); return True
def asked(q, s, t=30):
    """type a snapshot command, wait for the system's answer ('N' and how it went), and type it again so that the Terminal says it"""
    n = q.count('N'); q.typ(s); q.press('ret', settle=1)
    try: q.wait_for('N', n + 1, t)
    except TimeoutError: return '?'
    time.sleep(1); got = q.dbg().rsplit('N', 1)[1][:1]
    q.typ(s); q.press('ret', settle=1)
    return got
def back(d):
    """what a start put back: {place: bytes} from the lines 'R/home/... size', and the count from 'R=n' (None: nothing was asked)"""
    files = dict((m.group(1), int(m.group(2))) for m in re.finditer(r'R(/home/\S+) (\d+)\n', d))
    m = re.search(r'R=(\d+)\n', d)
    return files, (int(m.group(1)) if m else None)
def blue(img):
    """pixels of the bell's panel in the blue of a card that only tells; the tile behind the panel is violet: less green than red"""
    r = img[122:204, 1554:1888]
    return int(((r[:, :, 2] - r[:, :, 0] > 18) & (r[:, :, 1] - r[:, :, 0] > 6)).sum())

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
    ok = saved(q, 'echo first > note') and saved(q, 'cp Pictures/photo.bmp keep')
    check(ok, 'start 1: a note and a picture are on the drive')
    got = asked(q, 'snapshot now')
    check(got == '0', 'a snapshot is taken (answer %s)' % got)
    ok = saved(q, 'echo the second version > note') and saved(q, 'rm keep') and saved(q, 'echo later > made')
    check(ok and 'F' not in q.dbg().split('N')[-1], 'the note is written over, the picture deleted and a new file made, and all of that is on the drive')
    got = asked(q, 'restore')
    q.typ('snapshot'); q.press('ret', settle=2); shot(q, 'snap-1-asked')
    check(got == '0', 'the snapshot is asked for at the next start (answer %s)' % got)
    time.sleep(3)
finally:
    q.close()
d1 = q.dbg(); f1, n1 = back(d1)
check(n1 is None and not f1, 'in start 1 nothing was put back')

q = Q(DISK, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('A', 1, 300); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12); q.wait_for('g1', 1, 120); time.sleep(3)
    f, n = back(q.dbg())
    check(n == 2 and f.get('/home/neo/note') == 5 and f.get('/home/neo/keep', 0) > 60000, 'start 2: the note as first written and the deleted picture go back to their places before the files are read (%s, %s)' % (f, n))
    q.sign_in(ACC, 300)
    click(q, 1597, 35)
    a = shot(q, 'snap-2-bell')
    check(blue(a) > 10000, "the bell's panel says that files were put back (%d pixels of the card's colour)" % blue(a))
    click(q, 1700, 150)
    b = shot(q, 'snap-3-put-away')
    check(blue(b) < 3000, 'a click puts the note away (%d)' % blue(b))
    q.press('esc', settle=1)
    q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    q.typ('ls -l'); q.press('ret', settle=1); q.typ('cat note'); q.press('ret', settle=1); q.typ('cat made'); q.press('ret', settle=2)
    shot(q, 'snap-4-files')
    ok = saved(q, 'echo third > note')
    check(ok and 'F' not in q.dbg(), 'the note can be changed again, and nothing failed to be written')
    time.sleep(3)
finally:
    q.close()

q = Q(DISK, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('A', 1, 300); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12); q.wait_for('g1', 1, 120); time.sleep(3)
    f, n = back(q.dbg())
    check(n is None and not f, 'start 3: nothing was asked for, and nothing is put back (%s, %s)' % (f, n))
finally:
    q.close()
print('FAILED %d' % len(fails) if fails else 'all snapshot checks passed')
sys.exit(1 if fails else 0)
