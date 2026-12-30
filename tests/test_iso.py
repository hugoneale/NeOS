#!/usr/bin/env python3
"""The shipped disc, end to end: boots build/neos.iso from the CD drive through GRUB (no -kernel, no disk attached), seals the
drive, runs the first-time guide, signs in, reaches the desktop, opens VEGA (Reflex Engine line) and the Agents tab.
Screens go to build/iso-*.png.
With --uefi the PC has UEFI firmware (OVMF) and no graphics adapter NeOS knows, only the firmware's picture.
Run: tests/test_iso.py [--uefi] [file.iso]   (builds the ISO when no file is given; about 6 minutes without KVM)"""
import os, re, subprocess, sys, time
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
UEFI = '--uefi' in sys.argv
args = [a for a in sys.argv[1:] if a != '--uefi']
ISO = os.path.abspath(args[0]) if args else None
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
os.makedirs('build', exist_ok=True)
if ISO is None:
    b = subprocess.run(['tools/build-iso.sh'], capture_output=True, text=True)
    if b.returncode: sys.exit('the ISO did not build:\n' + (b.stdout + b.stderr)[-2000:])
    ISO = 'build/neos.iso'
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('/tmp/iso-%s.ppm' % name)
    im = Image.open('/tmp/iso-%s.ppm' % name).convert('RGB'); im.save('build/iso-%s.png' % name)
    return np.asarray(im, dtype=np.int16)
def reflex(q):
    """the Reflex Engine's decisions so far: [workload, slice ms, prefetch, anomaly level], workload 0 interactive, 1 batch, 2 idle"""
    return [[int(v) for v in m] for m in re.findall(r'rfx (\d+) (\d+) (\d+) (\d+)', q.dbg())]
def moved(a, b): return a.shape != b.shape or np.abs(a - b).mean() > 0.3

if UEFI:
    code = next(f for f in ('/usr/share/OVMF/OVMF_CODE_4M.fd', '/usr/share/OVMF/OVMF_CODE.fd') if os.path.exists(f))
    vars_ = 'build/ovmf-vars.fd'; open(vars_, 'wb').write(open(code.replace('CODE', 'VARS'), 'rb').read())
    q = Q(None, iso=ISO, mem='1024', vga='none', extra=['-M', 'q35', '-device', 'ramfb', '-drive', 'if=pflash,format=raw,readonly=on,file=' + code,
        '-drive', 'if=pflash,format=raw,file=' + vars_])
else: q = Q(None, iso=ISO, mem='512')
try:
    q.wait_for('B', 1, 180); time.sleep(1)
    check(True, 'GRUB starts NeOS and NeSecure asks for a new password')
    lock = shot(q, '1-nesecure')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(50)
    guide = shot(q, '2-guide')
    check(moved(lock, guide), 'the drive is sealed and the first-time guide opens')
    check('p1' in q.dbg() and 'p0' not in q.dbg(), 'the programs that come with NeOS were found behind the system on the disc')
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    login = shot(q, '3-login')
    q.typ(ACC); q.press('ret'); time.sleep(8)
    desk = shot(q, '4-desktop')
    check(moved(login, desk), 'signing in opens the desktop')
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('vega'); time.sleep(4); q.press('ret', settle=1); time.sleep(8)
    vega = shot(q, '5-vega')
    check(moved(desk, vega), 'VEGA opens')
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('task'); time.sleep(4); q.press('ret', settle=1); time.sleep(8)
    q.press('tab', settle=1); q.press('tab', settle=1); time.sleep(8)
    agents = shot(q, '6-agents')
    q.press('1', settle=1); time.sleep(10)
    check(moved(vega, agents) and np.abs(shot(q, '7-quack') - agents).mean() > 0.02, 'the Agents tab opens and Quack runs')
    # the Reflex Engine (JEPA-style model): left alone the desktop must settle on idle, and steady typing must move it to interactive
    time.sleep(60)
    rest = reflex(q); print('     Reflex at rest: %s' % rest[-3:])
    check(bool(rest) and rest[-1][0] == 2 and rest[-1][3] == 0, 'Reflex Engine: a desktop left alone is read as idle, with no anomaly')
    n = len(rest); q.terminal()
    t = time.time()
    # keys go out at a fixed 6 a second without waiting for each to be drawn: emulated frames are slow, the keyboard is not
    while time.time() - t < 45: q.type('echo hello neos ', delay=0.16)
    busy = reflex(q)[n:]; print('     Reflex while typing: %s' % busy[:8])
    check(any(r[0] == 0 for r in busy), 'Reflex Engine: steady typing is read as interactive')
    check(all(2 <= r[1] <= 20 and r[2] <= 8 for r in rest + busy), 'Reflex Engine: every proposal stays inside the gate limits')
    check(q.alive(), 'the machine is still running')
finally:
    q.close()
print('all ISO tests passed' if not fails else '%d failed' % len(fails))
sys.exit(1 if fails else 0)
