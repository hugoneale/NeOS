#!/usr/bin/env python3
"""NeoMedia, the shell of the mode Media (pkg/modemedia), in the booted NeOS image, where it is a program outside the kernel:
films, a show and songs come from a USB stick into Videos with the USB drive app, the shell finds them by itself, plays a film with its
words, goes to a chapter, goes on later where it was left, and plays an album that goes on behind the desktop.
Run: tests/test_os_neomedia.py [--built] [--pictures FOLDER]   (QEMU, mkfs.exfat, ffmpeg; with --pictures the whole made-up library, and a
picture of every screen in FOLDER)"""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q, prog_mark
import exfat_make, medialib
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
OUT = sys.argv[sys.argv.index('--pictures') + 1] if '--pictures' in sys.argv else ''
DISK, STICK = 'build/neomedia-test.img', 'build/neomedia-stick.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK, '128'], check=True, stdout=subprocess.DEVNULL)
if OUT: medialib.SIZE = (640, 360); os.makedirs(OUT, exist_ok=True)
FILES = {p[len(medialib.HOME):].split('/', 1)[1]: b for p, b in medialib.files(few=not OUT)}
with open(STICK, 'wb') as f: f.truncate(64 << 20)
subprocess.run(['mkfs.exfat', '-q', '-c', '4K', STICK], check=True); exfat_make.fill(STICK, FILES)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name, keep=False):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); os.remove('build/%s.ppm' % name)
    im.save('%s/%s.png' % (OUT, name) if keep and OUT else 'build/%s.png' % name)
    return np.asarray(im, dtype=np.int16)
def wait_for(q, name, test, t=90):
    """pictures until one passes, at most t seconds"""
    t0 = time.time()
    while True:
        if test(shot(q, name)): return True
        if time.time() - t0 > t: return False
        time.sleep(3)
def still(q, name, t=40):
    """the picture once two in a row are nearly the same: what came in has arrived. Kept with --pictures"""
    a = shot(q, name, True); t0 = time.time()
    while time.time() - t0 < t:
        time.sleep(3); b = shot(q, name, True)
        if (np.abs(a - b).max(2) > 24).sum() < 400: return b
        a = b
    return a
def until(what, limit):
    t = time.time()
    while time.time() - t < limit:
        if what(): return True
        time.sleep(1)
    return False
def gold(a, box):
    """how many points of a box are as bright and warm as the sun in the first film and on its poster"""
    x0, y0, x1, y1 = box; p = a[y0:y1, x0:x1]
    return int(((p[..., 0] > 200) & (p[..., 1] > 120) & (p[..., 1] < 215) & (p[..., 2] < 170) & (p[..., 0] - p[..., 2] > 70)).sum())
dark = lambda a: a[20:30, 600:1500].mean() < 60 and a[1040:1075, 900:1500].mean() < 60
pale = lambda a: int((a[930:1030, 700:1220].min(2) > 225).sum())       # the letters of what is said

q = Q(DISK, kernel='build/neos-os.bin', mem='1024', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-device', 'qemu-xhci,id=ux'])
try:
    q.wait_for('B', 1, 180); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC); time.sleep(6)
    # ---- nothing there yet
    q.key('meta_l', 'spc'); time.sleep(3); q.press('3', settle=10)
    check(wait_for(q, 'neomedia-none', dark), 'NeoMedia starts from the switcher')
    check(q.count(prog_mark('modemedia')) == 1, 'as a program outside the kernel')
    still(q, 'neomedia-none')
    q.key('meta_l', 'spc'); time.sleep(3); q.press('1', settle=6)
    # ---- the stick, and everything on it into Videos
    q.terminal(); q.typ('open usb'); q.press('ret', settle=12)
    q.cmd('blockdev-add', driver='raw', **{'node-name': 'one', 'file': {'driver': 'file', 'filename': STICK}})
    q.cmd('device_add', driver='usb-storage', bus='ux.0', port='3', drive='one', id='dev-one'); time.sleep(15)
    q.key('ctrl', 'a'); time.sleep(2); q.key('4'); time.sleep(2); q.key('ctrl', 'c')
    check(until(lambda: q.count('U3') > 3, 90), 'the files of the stick are being copied into Videos')
    n, t0 = q.count('U3'), time.time()
    while time.time() - t0 < 900:
        time.sleep(15); m = q.count('U3')
        if m == n: break
        n = m
    shot(q, 'neomedia-stick'); q.cmd('device_del', id='dev-one'); time.sleep(4)
    # ---- the shell finds them by itself
    q.key('meta_l', 'spc'); time.sleep(3); q.press('3', settle=10)
    check(wait_for(q, 'neomedia-home', lambda a: dark(a) and gold(a, (60, 130, 1860, 1000)) > 3000, 240), 'the library was read by itself: posters are on the first page')
    if OUT: time.sleep(90)                     # every film looked into, every poster there
    still(q, 'neomedia-home', 60)
    q.press('tab', settle=3)
    if OUT: time.sleep(30)
    still(q, 'neomedia-films', 60)
    if OUT: q.press('right', settle=2)         # the first film of the whole library has no poster
    q.press('ret', settle=4)
    check(wait_for(q, 'neomedia-film', lambda a: gold(a, (1100, 130, 1860, 1000)) > 1500, 60), 'the page of the film has its poster at the right')
    q.press('ret', settle=6)
    check(wait_for(q, 'neomedia-watch', lambda a: gold(a, (300, 100, 1620, 800)) > 8000, 60), 'the film plays on the whole screen')
    shot(q, 'neomedia-watch', True)
    time.sleep(8)                              # the bar has gone; words stand 8 of every 10 seconds, so one picture alone can fall between two of them
    check(wait_for(q, 'neomedia-words', lambda a: pale(a) > 800, 30), 'with the words beside it')
    if OUT: shot(q, 'neomedia-words', True)
    q.press('m', settle=3); still(q, 'neomedia-menu', 12)
    for _ in range(5): q.press('down', settle=1)
    b = shot(q, 'neomedia-menu-2', True); q.press('ret', settle=6); a = shot(q, 'neomedia-chapter', True)
    check(np.abs(a - b)[100:800, 200:1300].mean() > 1, 'a chapter from the menu: another picture')
    q.press('esc', settle=3); q.press('esc', settle=4) if gold(shot(q, 'neomedia-back'), (1100, 130, 1860, 1000)) < 1500 else None
    a = still(q, 'neomedia-back'); check(gold(a, (1100, 130, 1860, 1000)) > 1500, 'Esc leads back to its page, which now says from where it goes on')
    q.press('esc', settle=3); q.press('esc', settle=3); time.sleep(30 if OUT else 0); a = still(q, 'neomedia-carry', 40)
    # ---- shows and music
    for _ in range(2): q.press('tab', settle=3)
    if OUT: time.sleep(15)
    still(q, 'neomedia-shows'); q.press('ret', settle=4); time.sleep(20 if OUT else 0); still(q, 'neomedia-show'); q.press('esc', settle=3)
    q.press('tab', settle=3); time.sleep(20 if OUT else 0); still(q, 'neomedia-music', 60)
    q.press('ret', settle=4); a = still(q, 'neomedia-album'); q.press('ret', settle=6)
    b = shot(q, 'neomedia-plays', True)
    check((np.abs(a - b).max(2) > 24)[1030:1070, 1650:1860].sum() > 300, 'a song plays: it stands at the foot')
    for _ in range(8 if OUT else 6):
        q.press('down', settle=1)
    q.press('ret', settle=5); still(q, 'neomedia-now', 20)
    q.key('meta_l', 'spc'); time.sleep(3); q.press('1', settle=8); shot(q, 'neomedia-desk', True)
    check(q.count(prog_mark('modemedia')) == 1 and q.alive(), 'the desktop is in front and the shell still runs')
    q.key('meta_l', 'spc'); time.sleep(3); q.press('3', settle=8); a = shot(q, 'neomedia-again'); time.sleep(6); b = shot(q, 'neomedia-again', True)
    check((np.abs(a - b).max(2) > 24).sum() > 20, 'and back in it the song goes on')
    if OUT:
        q.press('esc', settle=3); q.press('esc', settle=3)
        q.typ('har'); time.sleep(4); still(q, 'neomedia-search'); q.press('esc', settle=3); q.press('esc', settle=3)
        q.press('tab', settle=3)
        still(q, 'neomedia-settings')
    check(q.alive(), 'NeOS still runs')
finally:
    q.close()
    for f in (DISK, STICK): os.path.exists(f) and os.remove(f)
print('NeoMedia in the booted system: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
