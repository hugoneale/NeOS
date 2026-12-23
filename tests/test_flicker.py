#!/usr/bin/env python3
"""Flicker and half-drawn frames: every picture that reaches the screen is watched, not only the last one. NeOS runs in QEMU with a
virtio-gpu 3D card and with a plain screen. In both, the app drawer is opened and searched in, then a program is opened.
  - while the drawer stays open, no picture may show it without its light panel (with the card it did, when the next frame was
    noted while the card still read the last one)
  - a program's window may never be an empty white sheet while the program loads
Run: python3 tests/test_flicker.py [OUT_DIR]   (needs what tests/test_gpu.py needs)"""
import os, re, subprocess, sys, threading, time
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tests')
from qemu_driver import Q
OUT = sys.argv[1] if len(sys.argv) > 1 else 'build/flicker'; os.makedirs(OUT, exist_ok=True)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
MARK = r'M(?:[a-z]\d)*G([01])'
PANEL = (slice(760, 900), slice(700, 1100))     # inside the drawer, below the search results: nothing but the panel
CARD = (slice(250, 500), slice(250, 650))       # the middle of the first program window
fails = 0
def check(name, ok, note=''):
    global fails; fails += not ok; print(('PASS ' if ok else 'FAIL ') + name + (': ' + note if note else ''), flush=True)

class Screen:
    """the picture on the X server's screen, read from the server's own memory: fast enough to see single frames"""
    def __init__(s, n):
        d = os.path.abspath('%s/x%d' % (OUT, n)); os.makedirs(d, exist_ok=True); s.file = d + '/Xvfb_screen0'
        s.name = ':%d' % n; s.at = None
        s.p = subprocess.Popen(['Xvfb', s.name, '-screen', '0', '3300x1900x24', '-fbdir', d], stderr=subprocess.DEVNULL); time.sleep(2)
    def read(s):
        if s.at is None:
            raw = np.memmap(s.file, np.uint8, 'r')
            word = lambda i: int.from_bytes(bytes(raw[4 * i:4 * i + 4]), 'big')
            line, start = word(12), word(0) + word(19) * 12
            full = raw[start:start + 1900 * line].reshape(1900, line // 4, 4)[:, :3300, :3]
            lit = np.asarray(full).max(2) > 0                  # the root window is black around QEMU's window
            x, y = int(lit.any(0).argmax()), int(lit.any(1).argmax())
            s.at = full[y:y + 1080, x:x + 1920]
        return np.array(s.at[:, :, ::-1])
    def close(s): s.p.terminate()

def watch(grab, action):
    """run action and keep every different picture seen meanwhile"""
    seen, last = [], None
    t = threading.Thread(target=action); t.start()
    while t.is_alive():
        f = grab(); small = f[::4, ::4].astype(np.int16)
        if last is None or (np.abs(small - last).sum(2) > 60).sum() > 20: seen.append(f); last = small
        time.sleep(.004)
    t.join()
    return seen

def run(gpu):
    name = 'with the card' if gpu else 'without it'; tag = 'gpu' if gpu else 'cpu'
    disk = 'build/flicker-%s.img' % tag
    subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
    x = None
    if gpu: x = Screen(96); os.environ['DISPLAY'] = x.name
    s = Q(disk, kernel='build/neos-os.bin', gpu=gpu, sock='/tmp/neos-fl-%s-%d.sock' % (tag, os.getpid()), log='/tmp/neos-fl-%s-%d.log' % (tag, os.getpid()))
    def frames(n, limit=60):
        c, t = s.count('.'), time.time()
        while s.count('.') < c + n and time.time() - t < limit: time.sleep(.05)
    def grab():
        if gpu: return x.read()
        p = '%s/grab.ppm' % OUT; s.shot(p); return np.asarray(Image.open(p).convert('RGB')).copy()
    try:
        s.wait_for('B', 1, 120); time.sleep(1)
        s.typ(PW); s.press('ret'); time.sleep(1); s.typ(PW); s.press('ret')
        t = time.time()
        while not re.search(MARK, s.dbg()) and time.time() - t < 120: time.sleep(.2)
        check('the card is %s %s' % ('used' if gpu else 'absent', name), re.search(MARK, s.dbg()).group(1) == ('1' if gpu else '0'))
        s.press('ret', settle=.5); s.typ('hugo'); s.press('ret', settle=.5); s.typ(ACC); s.press('ret', settle=.5)
        s.press('ret', settle=.5); s.press('1', settle=.5)
        for _ in range(3): s.press('ret', settle=.5)
        s.typ(ACC); s.press('ret'); frames(5); time.sleep(3)
        s.press('meta_l'); frames(5); time.sleep(3)
        def search():
            for _ in range(3 if gpu else 2):
                for c in 'calc': s.typ(c); time.sleep(.7)
                for _ in range(4): s.press('backspace'); time.sleep(.7)
        seen = watch(grab, search)
        light = [(f[PANEL][:, :, 1] > 170).mean() for f in seen]
        bad = [i for i, v in enumerate(light) if v < .7]
        if bad: Image.fromarray(seen[bad[0]]).save('%s/drawer-%s.png' % (OUT, tag))
        check('the drawer keeps its panel while typing, ' + name, not bad and len(seen) >= 8, '%d of %d pictures see-through' % (len(bad), len(seen)))
        s.typ('calc'); time.sleep(1)
        def open_app():
            s.press('ret'); frames(5); time.sleep(4)
        seen = watch(grab, open_app)
        blank = [i for i, f in enumerate(seen) if (f[CARD].min(2) > 215).mean() > .999]
        if blank: Image.fromarray(seen[blank[0]]).save('%s/blank-%s.png' % (OUT, tag))
        Image.fromarray(seen[-1]).save('%s/opened-%s.png' % (OUT, tag))
        check('a program window is never blank while it loads, ' + name, not blank, '%d of %d pictures' % (len(blank), len(seen)))
    except Exception as e:
        check('NeOS runs ' + name, False, repr(e) + ' ' + s.dbg()[-200:])
    finally:
        s.close()
        if x: x.close()

for gpu in (True, False): run(gpu)
print('flicker: all passed' if not fails else 'flicker: %d failed' % fails); sys.exit(fails > 0)
