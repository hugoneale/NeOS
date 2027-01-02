#!/usr/bin/env python3
"""The screenshot tool in the booted NeOS, once with a graphics card that draws the desktop and once without (QEMU twice, as in
tests/test_gpu.py): Print Screen stops the screen, Enter takes it, the card shows it, Mark up opens it. With the card there is no frame in
memory and the picture has to be read back from it: what both machines show must agree.
Run: python3 tests/test_os_snip.py [OUT_DIR] [--gpu | --cpu]   (needs build/neos-os.bin and what tests/test_gpu.py needs)"""
import os, re, subprocess, sys, threading, time
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tests')
from qemu_driver import Q
src = open('tests/test_gpu.py').read()
argv, sys.argv = sys.argv, ['', ([a for a in sys.argv[1:] if a[0] != '-'] or ['build/snip'])[0]]
exec(compile(src[:src.index('class Machine')], 'tests/test_gpu.py', 'exec'))
exec(compile(src[src.index('class Machine'):src.index('x = None')].replace("'build/gpu-%s.img'", "'build/snip-%s.img'").replace('neos-gpu-', 'neos-snip-')
             .replace('gpu=gpu, sock', "gpu=gpu, extra=['-device', 'qemu-xhci', '-device', 'usb-tablet'], sock"), 'tests/test_gpu.py', 'exec'))
def press(s, x, y):
    s.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]); s.frames(3)
    for down in (True, False): s.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}]); s.frames(3)
# keys, or a place to press
SCENES = [('desktop', [('meta_l', 't')]), ('choosing', [('print',)]), ('taken', [('ret',)]), ('mark up', [(1575, 1028)])]
def run(s, got):
    try:
        s.wait_for('B', 1, 120); time.sleep(1)
        s.typ(PW); s.press('ret'); time.sleep(1); s.typ(PW); s.press('ret')
        t = time.time()
        while not re.search(MARK, s.dbg()) and time.time() - t < 120: time.sleep(.2)
        got['driver'] = re.search(MARK, s.dbg()).group(1)
        s.press('ret', settle=.5); s.typ('hugo'); s.press('ret', settle=.5); s.typ(ACC); s.press('ret', settle=.5)
        s.press('ret', settle=.5); s.press('1', settle=.5)
        for _ in range(3): s.press('ret', settle=.5)
        s.typ(ACC); s.press('ret'); s.frames(5)
        for name, keys in SCENES:
            for k in keys:
                if isinstance(k, str): s.typ(k)
                elif isinstance(k[0], int): press(s, *k)
                else: s.key(*k)
                s.frames(4)
            got[name] = s.picture(name)
    except Exception as e: got['error'] = repr(e)
    finally: got['dbg'] = s.dbg()[-200:]; s.close()

x = None
if '--cpu' not in argv and not os.environ.get('DISPLAY'):
    os.environ['DISPLAY'] = ':96'
    x = subprocess.Popen(['Xvfb', ':96', '-screen', '0', '3300x1900x24'], stderr=subprocess.DEVNULL); time.sleep(2)
res, jobs = {}, []
for gpu in [g for g in (True, False) if ('--cpu' if g else '--gpu') not in argv]:
    r = res[gpu] = {}; m = Machine(gpu); j = threading.Thread(target=run, args=(m, r)); j.start(); jobs.append(j)
for j in jobs: j.join()
if x: x.terminate()
for gpu, r in res.items():
    who = 'with the card' if gpu else 'without a card'
    check('NeOS starts, and everything is pressed ' + who, 'error' not in r, r.get('error', '') + (' ' + r['dbg'] if 'error' in r else ''))
    check('the processor draws' if not gpu else 'the card draws', r.get('driver') == str(int(gpu)))
    if 'mark up' not in r: continue
    a, b, c, d = (r[n] for n, _ in SCENES)
    wall = np.s_[14:50, 560:1300]                                 # the top bar: the window under the pointer stays bright
    check('%s: the screen steps back, darker' % who, b[wall].mean() < a[wall].mean() * .75, '%.0f, before %.0f' % (b[wall].mean(), a[wall].mean()))
    # the small picture on the card (shell/snipcard.p): 355 x 200 in the middle of 376, at 1522 752
    small = np.asarray(Image.fromarray(a.astype(np.uint8)).resize((355, 200), Image.BOX)).astype(int)
    off = np.abs(c[752:952, 1532:1887] - small).mean()
    check('%s: the card shows the screen as it was' % who, off < 8, '%.1f of 255 away' % off)
    check('%s: Mark up opens it' % who, np.abs(d - c).mean() > 10)
if len(res) == 2 and all('mark up' in r for r in res.values()):
    for name, _ in SCENES:
        d = np.abs(res[True][name] - res[False][name]).mean(2)
        check('%s: both machines show the same' % name, d.mean() < 6, 'mean difference %.1f of 255' % d.mean())
print('snip: all passed' if not fails else 'snip: %d failed' % fails); sys.exit(fails > 0)
