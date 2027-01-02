#!/usr/bin/env python3
"""Text and pictures between programs in the booted NeOS (docs/APPS.md, "Copy and paste"): a picture dragged from Photos into a document
of Writer, text chosen with the mouse there and pasted into Notes with the middle button, the document saved and opened again. Run: tests/test_os_drag.py [--built]   (QEMU)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/drag-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def look(q, n):
    q.shot('build/drag-%d.ppm' % n); return np.asarray(Image.open('build/drag-%d.ppm' % n).convert('RGB')).astype(int)
q = Q(DISK, kernel='build/neos-os.bin', extra=['-device', 'qemu-xhci', '-device', 'usb-tablet'])
W = H = 0
def to(x, y):
    q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': int(v * 32767 / m)}} for a, v, m in (('x', x, W), ('y', y, H))]); time.sleep(0.12)
def button(down, which='left'):
    q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'down': down, 'button': which}}]); time.sleep(0.6)
def drag(x0, y0, x1, y1, let=True):
    to(x0, y0); button(True)
    for i in range(1, 13): to(x0 + (x1 - x0) * i / 12, y0 + (y1 - y0) * i / 12)
    time.sleep(2)
    if let: button(False); time.sleep(4)
def app(name, side):
    q.press('meta_l', settle=2); q.typ(name); time.sleep(2); q.press('ret', settle=10)
    q.key('meta_l', side); time.sleep(3); q.press('esc', settle=2)
def bars(im):
    """the pixels of the test picture's yellow and cyan in the right half, on the white page"""
    r = im[140:, im.shape[1] // 2 + 40:]
    return ((r[:, :, 0] > 220) & (r[:, :, 1] > 190) & (r[:, :, 2] < 40)).sum(), ((r[:, :, 0] < 40) & (r[:, :, 1] > 190) & (r[:, :, 2] > 190)).sum()
try:
    q.wait_for('B', 1, 300); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 600); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, 300)
    app('photos', 'left'); app('writer', 'right')
    q.typ('garden party'); time.sleep(2)
    im = look(q, 1); H, W = im.shape[:2]
    check(sum(bars(im)) < 20, 'Photos at the left, an empty page of Writer at the right (%d x %d)' % (W, H))
    drag(330 * W / 1920, 250, W * 3 / 4, H * 0.6, let=False); look(q, 2); button(False); time.sleep(6)
    y, c = bars(look(q, 3))
    check(y > 800 and c > 800, 'the picture dragged from Photos stands in the document (%d yellow, %d cyan pixels)' % (y, c))
    # Ctrl+Z takes the picture back, and the line it got
    q.key('ctrl', 'z'); time.sleep(2); y, c = bars(look(q, 4))
    check(y + c < 20, 'and one Undo takes it away')
    app('notes', 'left')
    q.press('meta_l', settle=2); q.press('esc', settle=2)
    to(W * 3 / 4, H * 0.7); button(True); button(False); q.key('ctrl', 'a'); time.sleep(1)
    before = look(q, 5); to(600 * W / 1920, 320); button(True, 'middle'); button(False, 'middle'); time.sleep(5); to(600 * W / 1920, 700); time.sleep(2)
    after = look(q, 6)
    box = (slice(190, 225), slice(290 * W // 1920, 500 * W // 1920))
    ink = lambda im: (im[box].sum(axis=2) < 300).sum()
    check(ink(after) > ink(before) + 40, 'the middle button pastes into Notes what is chosen in Writer (%d, then %d dark pixels)' % (ink(before), ink(after)))
    # the picture comes back, goes into a file, and out of it again
    to(W * 3 / 4, H * 0.7); button(True); button(False); q.key('ctrl', 'y'); time.sleep(3); look(q, 7)
    q.key('ctrl', 's'); time.sleep(2); q.typ('party'); q.press('ret', settle=5)
    q.key('ctrl', 'n'); time.sleep(3); y0, c0 = bars(look(q, 8))
    q.key('ctrl', 'o'); time.sleep(3); q.press('down', settle=1); look(q, 9); q.press('ret', settle=6); y, c = bars(look(q, 10))
    check(y0 + c0 < 20 and y > 800 and c > 800, 'saved, closed and opened again it is still there (%d, then %d yellow pixels)' % (y0, y))
finally:
    q.close()
print('%d failed' % len(fails)); sys.exit(bool(fails))
