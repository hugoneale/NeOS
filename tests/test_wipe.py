#!/usr/bin/env python3
"""What follows wrong passwords. The owner chose "after 5" in the first-time guide: the drive's header says so, a try counts even when the power
goes at once, the right password starts the count again, the fifth wrong one in a row destroys the key (at the start-up password and at sign-in
alike), and the drive can be set up anew. With the default, "never", nothing of the kind happens. And from Settings, with the mouse: a new
password for the drive, and erasing it on purpose.   python3 tests/test_wipe.py [--built]"""
import os, shutil, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
import nesecure_ref as ns
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, OS = 'NeOS-Quantum-2026', 'hugopass123', 'build/neos-os.bin'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def head(img): return open(img, 'rb').read(512)
def pol(img): return struct.unpack_from('<4Q', head(img), 128)
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def wrong(q, i, mark='A'):
    """the i-th wrong password of this start; the lock screen comes back after it (its mark: once more than tries)"""
    q.typ('wrong-%d' % i); q.press('ret'); return until(q, mark, i + 1 if mark == 'A' else 1)
D, A, N, S = 'build/wipe.img', 'build/wipe-login.img', 'build/wipe-never.img', 'build/wipe-settings.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', D], check=True, stdout=subprocess.DEVNULL)

q = Q(D, kernel=OS)
try:
    q.wait_for('B', 1, 90); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 120); time.sleep(12)
    check(pol(D)[1] != 1, 'a drive nobody chose for is never erased')
    shutil.copy(D, N)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    q.press('1', settle=1); q.shot('build/wipe-guide.ppm'); q.press('ret', settle=2)
    check(pol(D) == (0x3130564c4f50454e, 1, 5, 0), 'the choice in the guide is on the drive: %s' % (pol(D)[1:],))
    q.press('ret', settle=1); q.press('ret', settle=1); time.sleep(25)
finally: q.close()
shutil.copy(D, A); shutil.copy(D, S)

NEW = 'another-drive-7'
def click(q, x, y, settle=1.5):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.4)
    # as short as can be: down and up within one frame of the desktop
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
    n = q.count('.'); time.sleep(settle)
    t = time.time()
    while q.count('.') < n + 4 and 'Z' not in q.dbg() and time.time() - t < 30: time.sleep(0.1)      # a busy machine: until it has been drawn
def quiet(q):
    n = q.count('.'); t = time.time()
    while q.count('.') < n + 6 and time.time() - t < 60: time.sleep(0.1)       # the password check stops the desktop for as long as it takes
def change(q, *words):
    click(q, 1112, 282)
    for i, w in enumerate(words): q.typ(w); q.press('tab' if i < 2 else 'ret', settle=0.3)
q = Q(S, kernel=OS, extra=['-device', 'qemu-xhci', '-device', 'usb-tablet'])      # from Settings
try:
    q.wait_for('A', 1, 60); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 120); time.sleep(12)
    q.sign_in(ACC); q.key('meta_l'); time.sleep(3); q.typ('sett'); q.press('ret', settle=4)
    click(q, 272, 647); click(q, 760, 462); click(q, 1212, 288); h = head(S); key = ns.unlock(h, PW.encode())
    change(q, 'not-the-password', NEW, NEW); time.sleep(4); quiet(q); q.shot('build/wipe-drive.ppm')
    check(head(S) == h, 'a new drive password needs the current one')
    change(q, PW, NEW, NEW)
    for _ in range(150):
        if head(S) != h: break
        time.sleep(0.2)
    time.sleep(3); q.shot('build/wipe-drive2.ppm'); n = head(S)
    check(ns.unlock(n, NEW.encode()) == key and ns.unlock(n, PW.encode()) is None, 'the new one opens the same key, the old one does not')
    check(n[128:] == h[128:], 'what follows wrong passwords stays as chosen')
finally: q.close()
q = Q(S, kernel=OS, extra=['-device', 'qemu-xhci', '-device', 'usb-tablet'])
try:
    q.wait_for('A', 1, 60); time.sleep(1); wrong_old = (q.typ(PW), q.press('ret'), until(q, 'A', 2))[2]
    q.typ(NEW); q.press('ret'); check(wrong_old and until(q, 'p1', t=120), 'the next start asks for the new one'); time.sleep(12)
    q.sign_in(ACC); q.key('meta_l'); time.sleep(3); q.typ('sett'); q.press('ret', settle=4)
    click(q, 272, 773); click(q, 760, 402); click(q, 882, 332); click(q, 1212, 448); q.typ(ACC); q.shot('build/wipe-erase.ppm')
    check(pol(S)[1] == 2 and 'Z' not in q.dbg(), 'choosing to erase by hand erases nothing yet')
    click(q, 1172, 334, 0); check(until(q, 'Z', t=20), 'Erase this drive destroys the key'); time.sleep(1)
finally: q.close()
check(head(S) == bytes(512), 'nothing is left of the header then')

q = Q(A, kernel=OS)                                           # at sign-in
try:
    q.wait_for('A', 1, 60); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 120); time.sleep(12)
    q.press('spc', settle=2)
    for i in range(5):
        for _ in range(12): q.press('backspace')
        q.typ('nope%d' % i)
        if i == 4: check('Z' not in q.dbg(), 'four wrong sign-ins leave the drive as it is'); q.shot('build/wipe-login.ppm')
        try: q.press('ret', settle=3)
        except (OSError, ValueError): pass
    check(until(q, 'Z', t=20), 'the fifth wrong sign-in destroys the key')
    q.p.wait(20)
    check(q.p.poll() is not None, 'and the machine starts again')
finally: q.close()
check(head(A) == bytes(512), 'nothing is left of the header')

q = Q(D, kernel=OS)                                           # at the start-up password
try:
    q.wait_for('A', 1, 60); time.sleep(1); wrong(q, 1); wrong(q, 2)
    check(pol(D)[3] == 2, 'wrong passwords are counted on the drive (%d)' % pol(D)[3])
    n0 = q.count('K'); q.typ('wrong-3'); q.press('ret')
    for _ in range(100):
        if pol(D)[3] == 3: break
        time.sleep(0.02)
    check(q.count('A') == 3, 'the third counts before the answer is on screen')
finally: q.close()                                            # the power goes
q = Q(D, kernel=OS)
try:
    q.wait_for('A', 1, 60); time.sleep(1)
    check(pol(D)[3] == 3, 'and still counts after the power was cut')
    q.typ(PW); q.press('ret'); check(until(q, 'p1', t=120) and pol(D)[3] == 0, 'the right password opens the drive and the count starts again')
finally: q.close()
old = head(D)
q = Q(D, kernel=OS)
try:
    q.wait_for('A', 1, 60); time.sleep(1)
    for i in range(1, 5): wrong(q, i)
    time.sleep(1); q.shot('build/wipe-last.ppm')
    check(q.count('A') == 5 and head(D)[:112] == old[:112], 'four wrong passwords: still there, with a warning')
    wrong(q, 5, 'Z'); check(until(q, 'B', t=20) and head(D) == bytes(512), 'the fifth destroys the key, and NeBoot offers a new setup')
    time.sleep(1); q.shot('build/wipe-gone.ppm')
    q.typ('A-new-password-1'); q.press('ret'); time.sleep(1); q.typ('A-new-password-1'); q.press('ret')
    check(until(q, 'p1', t=150), 'the drive works again with a new password')
    k = ns.unlock(head(D), b'A-new-password-1')
    check(k is not None and k != ns.unlock(old, PW.encode()), 'under a new key')
finally: q.close()

q = Q(N, kernel=OS)                                           # the default
try:
    q.wait_for('A', 1, 60); time.sleep(1); h = head(N)
    for i in range(1, 8): wrong(q, i)
    q.typ(PW); q.press('ret'); check(until(q, 'p1', t=120) and 'Z' not in q.dbg() and head(N) == h, 'never means never: seven wrong passwords change nothing')
finally: q.close()
for f in (D, A, N, S): os.remove(f)
print('all wipe tests passed' if not fails else '%d failed' % len(fails))
sys.exit(1 if fails else 0)
