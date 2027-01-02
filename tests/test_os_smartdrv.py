#!/usr/bin/env python3
"""What a driver learned outlives a restart of the PC (docs/SMART.md): the booted desktop, started three times from one drive.

1. Frames come in while the drive is still locked: nothing is tried, because it could not be written down. Once the drive is open
   the network driver tries a setting, but first its note reaches the drive ("dR" on the debug console). Then the machine is
   switched off hard in the middle of the trial, as a setting that stops the whole PC would end it.
2. The next start finds the note: that setting is undone and refused, without anybody having seen the fault.
3. The start after that takes over what was learned, and does not try that setting again. From the Terminal learning is switched off, and everything is forgotten.
Run: tests/test_os_smartdrv.py [--built]   (about 5 minutes; QEMU, numpy and Pillow needed)"""
import os, re, socket, subprocess, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
DISK, SER, PORT = 'build/smartdrv-test.img', 'build/smartdrv-serial.log', 7390
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what, detail=''):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what); print(detail)
def serial(): return open(SER, errors='replace').read() if os.path.exists(SER) else ''
def said(): return re.findall(r'smart net: .*', serial())
def wait(f, t):
    t0 = time.time()
    while time.time() - t0 < t:
        r = f()
        if r: return r
        time.sleep(0.1)
    return None
def start():
    if os.path.exists(SER): os.remove(SER)
    return Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-serial', 'file:' + SER, '-netdev',
             'user,id=n0,hostfwd=udp:127.0.0.1:%d-:7002' % PORT, '-device', 'e1000,netdev=n0', '-audiodev', 'none,id=a0',
             '-device', 'intel-hda', '-device', 'hda-output,audiodev=a0'])
def off(q): q.p.kill(); q.p.wait()
flow = threading.Event()
def flood():
    s, d = socket.socket(socket.AF_INET, socket.SOCK_DGRAM), bytes(200)
    while True:
        # sixteen together, five times a second: a round of the driver's then takes its full three seconds and a trial six, long
        # enough to switch the machine off in one
        if flow.is_set():
            for _ in range(16):
                try: s.sendto(d, ('127.0.0.1', PORT))
                except OSError: pass
        time.sleep(0.2)
threading.Thread(target=flood, daemon=True).start()
def notes(q): return len(re.findall(r'd\.*R', q.dbg()))       # a frame's mark can land between the two letters
def unlock(q, screen='A'):
    q.wait_for(screen, 1, 90); time.sleep(1)

subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
q = start()
try:
    unlock(q, 'B'); flow.set()
    wait(lambda: '~2' in q.dbg() or '~3' in q.dbg(), 60); time.sleep(20)
    check(said() and not any('trying' in l for l in said()), 'while the drive is locked nothing is tried', said())
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    # the first trial, and no power as soon as its note is on the drive
    trying = lambda: said()[-1] if 'trying' in said()[-1] else None
    w = notes(q); tried = wait(trying, 180); wrote = tried and wait(lambda: notes(q) > w and trying() == tried, 5)
    time.sleep(0.5)
    off(q)
    check(wrote, 'with the drive open it tries a setting, writes that down first, and the power goes: ' + str(tried), said())
    level = re.search(r'level (\d)', tried)[1] if tried else '?'

    flow.clear(); q = start(); unlock(q)
    q.typ(PW); q.press('ret')
    t0 = time.time(); died = wait(lambda: [l for l in said() if 'ended in a trial' in l], 240); print('   found %.0f s after the password' % (time.time() - t0))
    check(died and 'level %s ' % level in died[0], 'the next start finds the note, undoes that setting and refuses it', said())
    # first-time set-up, then the desktop
    q.wait_for('p1', 1, 120); time.sleep(8)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    time.sleep(6); off(q)

    q = start(); unlock(q)
    q.typ(PW); q.press('ret')
    took = wait(lambda: [l for l in said() if 'taken over from the drive' in l], 120)
    check(took, 'the start after that takes over what was learned: ' + str(took and took[0]), said())
    check(wait(lambda: re.search(r'smart sound: taken over from the drive', serial()), 20), 'and so does the sound driver, from the same file', serial()[-600:])
    q.sign_in(ACC); q.terminal()
    flow.set(); time.sleep(30); flow.clear()
    check(not any('trying knob 0 level %s ' % level in l for l in said()), 'the refused setting is not tried again', said())
    q.typ('modules learned'); q.press('ret', settle=3); q.shot('build/smartdrv-1.ppm')
    q.typ('modules learned forget'); q.press('ret', settle=3)
    check(wait(lambda: any('forgotten' in l for l in said()), 20), 'forgotten when the Terminal says so', said())
    check(wait(lambda: 'smart sound: forgotten' in serial(), 20), 'by the sound driver too', serial()[-600:])
    q.typ('modules learned off'); q.press('ret', settle=3); flow.set(); n = len(said()); time.sleep(20)
    check(len(said()) == n, 'switched off, it tries nothing under the same frames', said())
    q.typ('modules learned'); q.press('ret', settle=3); q.shot('build/smartdrv-2.ppm')
    q.typ('modules learned on'); q.press('ret', settle=3)
    check(wait(lambda: any('trying' in l for l in said()[n:]), 60), 'switched on again, it learns again', said())
    check('NEOS-PANIC' not in serial() and q.alive(), 'no kernel panic, the machine runs')
finally:
    off(q)
print('\n%d failed' % len(fails) if fails else '\nall saved-learning tests passed')
sys.stdout.flush(); os._exit(1 if fails else 0)
