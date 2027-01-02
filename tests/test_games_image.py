#!/usr/bin/env python3
"""Games in the booted NeOS image, with Lantern (pkg/lantern) as the game: a program outside the kernel that is given a fast picture,
the whole screen, controllers, held keys and sound with little delay (docs/GAMES.md). The controller is made up (tests/usb_fake.py).
  its picture is in its window; a held key moves the light for as long as it is held, a controller's stick does the same
  F fills the screen: nothing of the desktop is left on it, and the way out is written there
  the Windows key, Alt+Tab and the controller's middle button each bring the desktop back, whatever the game does
  while another window has the keys the game stands still, and gets neither keys nor controller
  what it plays is heard; it ends like any other program, and the system goes on
Run: python3 tests/test_games_image.py [--built]   (QEMU with SDL sound, numpy, Pillow; about three minutes without KVM)"""
import os, subprocess, sys, tempfile, time
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
from qemu_driver import Q, prog_mark
from usb_fake import FakeUsb, Xbox360
fails = []
T0 = time.time()
def check(ok, what):
    print('%s %s  [%d s]' % ('PASS' if ok else 'FAIL', what, time.time() - T0), flush=True)
    if not ok: fails.append(what)
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
TMP = tempfile.mkdtemp(); OUT = os.path.join(TMP, 'out.raw')
os.environ.update(SDL_AUDIODRIVER='disk', SDL_DISKAUDIOFILE=OUT)
DISK, PW, ACC = 'build/games-test.img', 'NeOS-Quantum-2026', 'hugopass123'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
pad = Xbox360(); fake = FakeUsb(pad)
q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-audiodev', 'sdl,id=snd0,out.frequency=44100,out.format=s16,out.channels=2',
      '-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0', '-device', 'qemu-xhci,id=ux', *fake.qemu_args('p0', 'bus=ux.0')])
def shot(name=None):
    p = 'build/games-%s.ppm' % (name or 'x')
    q.shot(p); im = Image.open(p).convert('RGB'); os.remove(p)
    if name: im.save(p[:-3] + 'png')
    return np.asarray(im, dtype=np.int16)
def light(a):
    """where the light is: the middle of the dots of its own colour, and how many there are"""
    m = np.abs(a - np.array([255, 246, 220])).max(2) < 6
    if not full(a): m[960:] = False; m[:64] = False      # not the desktop's bars, whose icons have that colour too
    y, x = np.nonzero(m)
    # the words of a round that has ended are nearly that colour too, but wide
    return (float(np.median(x)), float(np.median(y)), len(x)) if len(x) > 20 and np.ptp(x) < 70 and np.ptp(y) < 70 else None
def full(a):
    """the cave reaches the corners and lies where the desktop has its bars: dark and blue, not red. A spark or a stone may cover two of them"""
    c = [a[4, 4], a[4, -5], a[-5, 4], a[-5, -5], a[1050, 960], a[24, 300]]
    return sum(bool(p[2] >= p[0] and p.max() < 90) for p in c) >= 4
def seen(limit=15):
    """the light, waited for: it flickers for the first second of a round, which takes the emulated machine many times as long"""
    t = time.time(); p = None
    while p is None and time.time() - t < limit: p = light(shot())
    return p
def until(f, limit=20):
    t = time.time()
    while time.time() - t < limit:
        if f(): return True
        time.sleep(0.3)
    return False
def hold(key, down): q.cmd('input-send-event', events=[{'type': 'key', 'data': {'down': down, 'key': {'type': 'qcode', 'data': key}}}])
def moved(how, stop, want, secs=1.5):
    """the light before, during and after something is held; want -1 to the left, 1 to the right. In its window a picture takes the
    emulated machine most of a second, and the game passes over what it could not show: there it takes longer"""
    a = seen(); how(); time.sleep(secs); b = seen(3); stop(); time.sleep(1.2)
    if not a or not b: return False, (a, b)
    return (b[0] - a[0]) * want > 25, (round(a[0]), round(b[0]))
def rate(secs=4):
    n, t = q.count('.'), time.time(); time.sleep(secs); return (q.count('.') - n) / (time.time() - t)
def again():
    """a round that has ended is begun anew, so that there is a light to look at"""
    if seen(6) is None: q.press('spc', settle=1)
try:
    q.wait_for('B', 1, 180); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 900); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    fake.wait_ready()
    q.terminal(); q.typ('open lantern'); q.press('ret', settle=6)
    check(q.count(prog_mark('lantern')) == 1, 'Lantern starts as a program of its own')
    q.press('spc', settle=2)
    at = seen(); a = shot('window')
    check(at is not None and not full(a), 'its picture is in its window, the desktop around it (%s)' % (at,))
    again(); ok, at = moved(lambda: hold('right', True), lambda: hold('right', False), 1, 7)
    check(ok, 'a held key moves the light for as long as it is held (%s)' % (at,))
    again(); ok, at = moved(lambda: fake.send(Xbox360.report(lx=-32000)), lambda: fake.send(Xbox360.report()), -1, 7)
    check(ok, 'and so does the stick of a controller (%s)' % (at,))
    r1 = rate()
    again(); q.press('f', settle=0.5)
    said = []
    def filled():
        a = shot(); f = full(a)
        if f: said.append(int((a[40:88, 700:1220].min(2) > 225).sum()))
        return f and said[-1] > 200
    until(filled, 10)
    check(full(shot('full')), 'F fills the screen: nothing of the desktop is left on it')
    check(said and max(said) > 200, 'the way out is written on the screen')
    check(until(lambda: light(shot()) is not None, 5), 'the game\'s own picture is what fills it')
    r2 = rate()
    print('     pictures a second on this emulated machine: %.1f in the window, %.1f filling the screen' % (r1, r2))
    # towards the side with room: on a fast machine the stick has brought the light to the cave's left wall by now
    again(); p = seen(); key, way = ('right', 1) if p and p[0] < 960 else ('left', -1)
    ok, at = moved(lambda: hold(key, True), lambda: hold(key, False), way)
    check(ok, 'the keys work there too (%s)' % (at,))
    q.key('meta_l')
    check(until(lambda: not full(shot()), 10), 'the Windows key brings the desktop back')
    time.sleep(1); q.press('esc', settle=1)
    # the drawer the key may have opened is away; the controller's Y fills the screen again and its middle button leaves
    # held for longer than one picture takes in the window here: a game sees what is down at that moment
    fake.send(Xbox360.report(['y'])); time.sleep(3); fake.send(Xbox360.report())
    check(until(lambda: full(shot()), 10), 'Y on the controller fills the screen')
    fake.send(Xbox360.report(['guide'])); time.sleep(0.6); fake.send(Xbox360.report())
    check(until(lambda: not full(shot()), 10), 'its middle button brings the desktop back')
    q.press('f', settle=0.5); ok = until(lambda: full(shot()), 10)
    q.key('alt', 'tab')
    check(ok and until(lambda: not full(shot()), 10), 'Alt+Tab leaves too'); time.sleep(2)
    # another window has the keys now
    q.terminal()
    a = shot('behind'); time.sleep(0.5)
    fake.send(Xbox360.report(lx=32000)); time.sleep(1.5); b = shot(); fake.send(Xbox360.report())
    la, lb = light(a), light(b)
    check(la is None and lb is None or (la and lb and abs(la[0] - lb[0]) < 3), 'behind another window the game stands still and the controller is not its own (%s, %s)' % (la, lb))
    snd = np.fromfile(OUT, dtype='<i2') if os.path.exists(OUT) else np.zeros(2)
    check(len(snd) > 0 and np.abs(snd.astype(int)).max() > 1000, 'what the game plays is heard (loudest %d)' % np.abs(snd.astype(int)).max())
    check(q.alive() and 'NEOS-PANIC' not in q.dbg(), 'the system is still up')
finally:
    open('build/games-boot.log', 'w').write(q.dbg()); q.close(); fake.close()
print('games in the image: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
sys.exit(1 if fails else 0)
