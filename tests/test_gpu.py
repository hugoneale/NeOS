#!/usr/bin/env python3
"""The desktop drawn by a graphics card against the desktop drawn by the processor. NeOS runs twice in QEMU: with a virtio-gpu 3D card
(the host draws through OpenGL; software OpenGL will do) and with a plain screen. Both are set up the same way and photographed at the
same places. Run: python3 tests/test_gpu.py [OUT_DIR]   (needs build/neos-os.bin, Xvfb, qemu-system-gui, qemu-system-modules-opengl, x11-apps, imagemagick)
The VirtualBox and VMware driver has a test of its own, by hand: tests/svga/README.md."""
import os, re, subprocess, sys, threading, time
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tests')
from qemu_driver import Q
OUT = sys.argv[1] if len(sys.argv) > 1 else 'build/gpu'; os.makedirs(OUT, exist_ok=True)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
MARK = r'M(?:[a-z]\d)*G([01])'                               # on the debug console when the desktop has looked for a card: 1 found
# the keys to press before each picture; a word is typed
SCENES = [('desktop', []), ('terminal', [('meta_l', 't')]),
          ('system resources', [('esc',), ('meta_l',), 'system', ('ret',)]), ('personalise', [('meta_l',), 'personal', ('ret',)]),
          ('app drawer', [('esc',), ('meta_l',), 'lava']),     # finds lava.nim, a small picture of itself
          ('dark desktop', [('esc',), ('meta_l', 't'), 'look dark 1', ('ret',), 'look keep', ('ret',), 'look accent 0x2f6fd0', ('ret',), 'look keep', ('ret',),       # kept at once: a look on trial goes back after 20 seconds
                            ('alt', 'f4'), ('alt', 'f4'), ('alt', 'f4')])]
fails = 0
def check(name, ok, note=''):
    global fails; fails += not ok; print(('PASS ' if ok else 'FAIL ') + name + (': ' + note if note else ''), flush=True)

class Machine(Q):
    def __init__(s, gpu):
        s.name = 'gpu' if gpu else 'cpu'; disk = 'build/gpu-%s.img' % s.name
        subprocess.run([sys.executable, 'tools/mkdisk.py', disk], check=True, stdout=subprocess.DEVNULL)
        super().__init__(disk, kernel='build/neos-os.bin', gpu=gpu, sock='/tmp/neos-gpu-%s-%d.sock' % (s.name, os.getpid()), log='/tmp/neos-gpu-%s-%d.log' % (s.name, os.getpid()))
    def pace(s, seconds):
        """pictures a second while the pointer moves: a desktop nobody touches rests (shell/scene.p) and says nothing about speed"""
        c, t, k = s.count('.'), time.time(), 1
        while time.time() - t < seconds:
            s.cmd('human-monitor-command', **{'command-line': 'mouse_move %d 0' % k}); k = -k; time.sleep(.25)
        return (s.count('.') - c) / (time.time() - t)
    def frames(s, n, limit=60):
        c, t = s.count('.'), time.time()
        while s.count('.') < c + n and time.time() - t < limit: time.sleep(.05)
        return (s.count('.') - c) / (time.time() - t)
    def picture(s, name):
        s.frames(5); time.sleep(2); p = '%s/%s-%s' % (OUT, name.replace(' ', '-'), s.name)
        s.shot(p + ('.png' if s.gpu else '.ppm'))
        if not s.gpu: Image.open(p + '.ppm').save(p + '.png'); os.remove(p + '.ppm')
        return np.asarray(Image.open(p + '.png').convert('RGB')).astype(int)
    def run(s, got):
        try:
            s.wait_for('B', 1, 90); time.sleep(1)
            s.typ(PW); s.press('ret'); time.sleep(1); s.typ(PW); s.press('ret')
            t = time.time()
            while not re.search(MARK, s.dbg()) and time.time() - t < 90: time.sleep(.2)
            got['driver'] = re.search(MARK, s.dbg()).group(1)
            s.press('ret', settle=.5); s.typ('hugo'); s.press('ret', settle=.5); s.typ(ACC); s.press('ret', settle=.5)
            s.press('ret', settle=.5); s.press('1', settle=.5)
            for _ in range(3): s.press('ret', settle=.5)
            s.typ(ACC); s.press('ret'); s.frames(5)
            for name, keys in SCENES:
                for k in keys:
                    if isinstance(k, str): s.typ(k)
                    else: s.key(*k)
                    s.frames(3)
                got[name] = s.picture(name)
                got['fps ' + name] = s.pace(6)
        except Exception as e: got['error'] = repr(e)
        finally: got['dbg'] = s.dbg()[-200:]; s.close()

x = None
if not os.environ.get('DISPLAY'):                            # wide enough: QEMU's window keeps its corner when it grows from the text screen
    os.environ['DISPLAY'] = ':97'
    x = subprocess.Popen(['Xvfb', ':97', '-screen', '0', '3300x1900x24'], stderr=subprocess.DEVNULL); time.sleep(2)
res = {}
jobs = []
for gpu in (True, False):
    r = res[gpu] = {}; m = Machine(gpu); j = threading.Thread(target=m.run, args=(r,)); j.start(); jobs.append(j)
for j in jobs: j.join()
if x: x.terminate()
g, c = res[True], res[False]
for r, n in ((g, 'with the card'), (c, 'without it')): check('NeOS starts and signs in ' + n, 'error' not in r, r.get('error', '') + (' ' + r['dbg'] if 'error' in r else ''))
check('the card is found and used', g.get('driver') == '1'); check('without a card the processor draws', c.get('driver') == '0')
for name, _ in SCENES:
    if name in g and name in c:
        d = np.abs(g[name] - c[name]); d = d.reshape(1080 // 8, 8, 1920 // 8, 8, 3).mean((1, 3, 4))          # by blocks of 8: the lava may have moved a little
        check('%s: both pictures agree' % name, d.mean() < 4 and (d > 40).mean() < .02, 'mean difference %.1f of 255, %.1f%% of blocks far off' % (d.mean(), (d > 40).mean() * 100))
        if name == SCENES[0][0]: continue                      # the card is still finishing the glass of the lamp
        # The processor draws a desktop twice as fast since 0.16.0 (on GitHub's machines 10.9 pictures a second of the dark desktop where it
        # drew 6.1, 4.5 to 5.3 with a window where it drew 2.2 to 2.7); the card draws as many as before, 21 and 11 to 13. Twice the
        # processor's pace was the measure for the old one.
        check('%s: the card is quicker' % name, g['fps ' + name] > c['fps ' + name] * 1.5, '%.1f frames a second against %.1f' % (g['fps ' + name], c['fps ' + name]))
for who, r in (('the card', g), ('the processor', c)):
    if 'dark desktop' in r:                                       # the clock of the wallpaper stands still on a machine this slow: the change must arrive all the same
        d = r['dark desktop']; wall = d[100:200, 200:1700].mean(); lit = np.percentile(d[250:900].mean(2), 97)
        warm = (d[250:900, :, 2] - d[250:900, :, 0]).max()
        check('dark desktop: %s turns the wallpaper to smoked glass with a trace of the accent' % who, wall < 60 and lit > 60 and warm > 12, 'wall %.0f, lit %.0f, colour %.0f' % (wall, lit, warm))
print('gpu: all passed' if not fails else 'gpu: %d failed' % fails); sys.exit(fails > 0)
