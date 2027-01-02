#!/usr/bin/env python3
"""NeoGames, the shell of the mode Games (pkg/modegames), in the booted NeOS image, where it and every game are programs outside the
kernel: it starts from the mode switcher and draws its home page, the arrow keys and Enter play the second game inside it on the whole
screen, its menu leads back, another game is played beside it, goes to the desktop from its menu and stays there.
Run: tests/test_os_neogames.py [--built]   (QEMU with a USB tablet)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/neogames-test.img'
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
mean = lambda a, x0, y0, x1, y1: a[y0:y1, x0:x1].reshape(-1, 3).mean(0)
def home(a, first=0):
    """the cards of the home page, in the order of `first`: Solitaire is rose, Spider violet, FreeCell orange; between the rows the dark
    ground with its pale discs, which reaches the edges of the screen"""
    c = [mean(a, 100, 180, 400, 300), mean(a, 1040, 500, 1400, 580), mean(a, 1470, 500, 1830, 580)]
    is_ = (lambda p: p[0] > p[2] + 40 and p[0] > 200, lambda p: p[2] > p[0] + 30, lambda p: p[0] > p[2] + 70)
    rows = ((0, 1, 2), (1, 0, 2))[first]
    ground, disc = mean(a, 1000, 690, 1200, 740), mean(a, 1450, 690, 1750, 740)
    edge = mean(a, 0, 40, 1920, 50)
    ok = all(is_[k](p) if k != 0 or n == 0 else p[0] > p[2] + 30 for n, (k, p) in enumerate(zip(rows, c)))
    return ok and ground.max() < 70 and disc.max() > ground.max() + 4 and edge.max() < 90
# a table of cards: its pale green to the right and left edge of the screen, under the dark bar of the mode
table = lambda a: near(a, 0xda, 0xf0, 0xe2, (30, 900, 1890, 1040)) > 200000 and mean(a, 1200, 8, 1800, 60).max() < 70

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
    q.key('meta_l', 'spc'); time.sleep(3); q.press('5', settle=10)
    check(wait_for(q, 'neogames-0', home), 'NeoGames shows its home page')
    check(q.count(prog_mark('modegames')) == 1, 'as a program outside the kernel')
    q.press('right', settle=2); q.press('ret', settle=8)
    check(wait_for(q, 'neogames-1', table), 'right and Enter: the second game fills the screen under the bar')
    check(q.count(prog_mark('spider')) == 1, 'it is Spider, a program of its own')
    q.press('meta_l', settle=4); shot(q, 'neogames-2'); q.press('down', settle=1); q.press('ret', settle=5)
    check(wait_for(q, 'neogames-3', lambda a: home(a, 1), 40), 'its menu leads back to NeoGames, where the game played last is now the first')
    q.press('right', settle=2); q.press('ret', settle=8)
    check(wait_for(q, 'neogames-4', table), 'the next game is played beside it')
    check(q.count(prog_mark('solitaire')) == 1, 'it is Solitaire')
    q.press('meta_l', settle=4); q.press('down', settle=1); q.press('down', settle=1); q.press('ret', settle=8)
    check(wait_for(q, 'neogames-5', lambda a: not table(a) and not home(a) and near(a, 0xda, 0xf0, 0xe2, (200, 150, 1700, 950)) > 60000, 40), 'and from its menu it goes to the desktop, in a window')
    q.key('meta_l', 'spc'); time.sleep(3); q.press('5', settle=8)
    check(wait_for(q, 'neogames-6', home, 40), 'NeoGames is as it was left')
    check(q.count(prog_mark('modegames')) == 1 and q.count(prog_mark('solitaire')) == 1, 'and nothing was started twice')
    check(q.alive(), 'NeOS still runs')
finally:
    q.close(); os.path.exists(DISK) and os.remove(DISK)
print('NeoGames in the booted system: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
