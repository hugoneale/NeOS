#!/usr/bin/env python3
"""The keyboard layouts in the booted OS, from the keys of the keyboard on. The drive's and the account's password have signs in them that
a UK keyboard has elsewhere, and are typed as keys. With the UK layout chosen in Settings the same keys have to open the account again, and
after a restart the drive too; the signs have to come out in the Terminal as they are printed on the keys.
Run: python3 tests/test_os_keys.py [--built]   (about 5 minutes without KVM)"""
import os, subprocess, sys, time
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); sys.path.insert(0, 'tests')
import numpy as np
from PIL import Image
from qemu_driver import Q
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
DISK = 'build/keys-test.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
# as keys: shift-2 is @ on an American keyboard and " on a UK one, shift-3 # and a pound sign, backslash \ and #
PW = [*'neos-quantum', 'shift-2', 'shift-3', 'backslash']
ACC = [*'hugopass', 'shift-2', 'shift-3', 'backslash', 'shift-apostrophe']
NEW = [*'newdrive', 'shift-3', 'shift-2', 'backslash', 'shift-3']
SIGNS = ['shift-3', 'shift-2', 'shift-apostrophe', 'backslash', 'less', 'shift-less', 'alt_r-4']
def keys(q, ks):
    for k in ks:
        n = q.count('k') + 1
        q.key(*{'-': ['minus']}.get(k, k.split('-') if len(k) > 1 else [k])); q.wait_for('k', n); time.sleep(.06)
def shot(q, name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def boot(): return Q(None, kernel='build/neos-os.bin', extra=['-nic', 'none', '-device', 'qemu-xhci', '-device', 'usb-tablet', '-drive', 'file=%s,format=raw,if=none,id=d0' % DISK, '-device', 'nvme,drive=d0,serial=neos0'])
def sign_in(q, t=90):
    n = q.count('g2'); keys(q, ACC); q.press('ret'); ok = q.wait_for('g2', n + 1, t); time.sleep(3); return ok is not False
def click(q, x, y):
    q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]); time.sleep(.6)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}]); time.sleep(.2)
    time.sleep(3)
q = boot()
try:
    q.wait_for('B', 1, 180); time.sleep(1)
    keys(q, PW); q.press('ret'); time.sleep(1); keys(q, PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); keys(q, ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    sign_in(q); check(q.count('g2') > 0, 'an account with signs in its password opens')
    def find(what, name): q.key('ctrl', 'spc'); time.sleep(5); q.typ(what); time.sleep(4); q.press('ret', settle=1); time.sleep(8); return shot(q, name)
    def signs(name):                                 # only the letters are compared later: the pointer and the caret are elsewhere
        q.terminal(); keys(q, SIGNS); time.sleep(2); return shot(q, name)
    us = signs('keys-us'); q.press('esc', settle=1); q.key('alt', 'f4'); time.sleep(3)
    a = find('keyboard layout', 'keys-settings'); click(q, 582, 332); b = shot(q, 'keys-chosen')
    check((abs(a - b).max(2) > 12)[310:360, 450:890].mean() > .01, 'Settings: UK is chosen')
    q.key('alt', 'f4'); time.sleep(3)
    uk = signs('keys-uk'); d = (abs(us - uk).max(2) > 60)[200:240, 94:158]
    check(d.sum() > 60, 'the same keys write other signs in the Terminal (%d dots differ)' % d.sum())
    q.press(*['backspace'] * len(SIGNS)); q.typ('lock'); q.press('ret'); time.sleep(8); q.press('ret', settle=1)
    n = q.count('g2'); keys(q, ACC); time.sleep(1); shot(q, 'keys-lock'); q.press('ret'); q.wait_for('g2', n + 1, 90); time.sleep(3)
    check(q.count('g2') > n, "the account's password opens with the same keys, set before the layout was changed")
    find('drive password', 'keys-drive'); click(q, 1278, 356); shot(q, 'keys-drive'); click(q, 1178, 350)
    keys(q, PW); q.press('tab'); keys(q, NEW); q.press('tab'); keys(q, NEW); time.sleep(1); shot(q, 'keys-drive2'); q.press('ret'); time.sleep(20); shot(q, 'keys-drive3')
finally: q.close()
q = boot()
try:
    q.wait_for('A', 1, 180); time.sleep(1)
    keys(q, NEW); q.press('ret'); q.wait_for('p1', 1, 120)
    check(q.count('p1') > 0, 'a drive password with a pound sign in it, chosen with the UK layout, unlocks the drive with the same keys')
    time.sleep(12); q.press('ret', settle=1); sign_in(q); check(q.count('g2') > 0, 'and so does the account after a restart')
    q.key('alt', 'f4'); time.sleep(3); again = signs('keys-again'); d = (abs(uk - again).max(2) > 60)[200:240, 94:158]
    check(d.sum() < 10, 'the layout is still UK (%d dots differ)' % d.sum())
finally: q.close()
print('%d failed' % len(fails) if fails else 'all keyboard tests in the OS passed')
sys.exit(bool(fails))
