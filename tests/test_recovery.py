#!/usr/bin/env python3
"""The recovery key. Made in Settings with the drive's password, it is on the screen once and after that nowhere in memory; the independent
reference opens the drive with it. At the start-up lock a slip in copying it is said to be one and is not counted as a wrong password, another
drive's key is a wrong password, and the right one, in small letters and without dashes, leads to a new password for the same drive key.
Then it is removed in Settings and opens nothing. Last, sign-in follows the header's number of tries.
python3 tests/test_recovery.py [--built]"""
import os, re, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
import nesecure_ref as ns
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, NEW, D = 'NeOS-Quantum-2026', 'hugopass123', 'chosen-after-1', 'build/recovery.img'
USB = ['-device', 'qemu-xhci', '-device', 'usb-tablet']
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok:
        fails.append(what)
        if 'q' in globals(): print('  the machine said last: %r' % q.dbg()[-400:], flush=True)       # a dot for each frame: shows a desktop that stood still
def head(): return open(D, 'rb').read(512)
def tries(): return struct.unpack_from('<Q', head(), 152)[0]
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def click(q, x, y):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': v * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.4)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
    n = q.count('.'); t = time.time(); time.sleep(1.5)
    while q.count('.') < n + 4 and time.time() - t < 30: time.sleep(0.1)
def changed(h, t=40):
    end = time.time() + t
    while head() == h and time.time() < end: time.sleep(0.2)
    time.sleep(3); return head() != h
def worked(q, r, n=1, t=150):
    """the drive's password was judged for the n-th time with result r (1 done, 2 wrong) and the page has taken the answer. Judging takes
    seconds, on a slow machine many, and until then the page takes no other password"""
    if not until(q, '%', n, t): return False
    time.sleep(0.5); return q.dbg().split('%')[n][:1] == str(r)
def gone(q, t=60):
    """no recovery key in memory any more; a slow machine needs a moment to get to the click that puts it away"""
    end = time.time() + t
    while in_memory(q):
        if time.time() > end: return False
        time.sleep(1)
    return True
def in_memory(q):
    """every recovery key with right check letters that is in the machine's memory"""
    f = os.path.abspath('build/recovery-mem.bin'); q.cmd('pmemsave', val=0, size=512 << 20, filename=f)
    a = ns.RK_LETTERS.encode(); m = open(f, 'rb').read(); os.remove(f)
    found = {k.decode().replace('-', '') for k in re.findall(rb'(?:[%s]{5}-){5}[%s]{5}' % (a, a), m) + re.findall(rb'[%s]{30}' % a, m)}
    return {k for k in found if ns.rk_check(k[:25]) == k[25:]}
def page(q):
    """Settings, Accounts, Drive password and recovery key, Recovery key"""
    q.sign_in(ACC); q.key('meta_l'); time.sleep(3); q.typ('sett'); q.press('ret', settle=4); click(q, 272, 647); click(q, 760, 462); click(q, 1212, 352)

subprocess.run([sys.executable, 'tools/mkdisk.py', D], check=True, stdout=subprocess.DEVNULL)
q = Q(D, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('B', 1, 90); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret'); q.wait_for('p1', 1, 120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    q.press('1', settle=1); q.press('ret', settle=2)                                                     # erase after five wrong passwords
    q.press('ret', settle=1); q.press('ret', settle=1); page(q); q.shot('build/recovery-page.ppm'); h = head()
    q.typ('not-the-password'); q.press('ret'); wrong = worked(q, 2); q.shot('build/recovery-wrong.ppm')
    check(wrong and head() == h and not in_memory(q), "making one needs the drive's password")
    q.typ(PW); q.press('ret'); check(worked(q, 1, 2) and changed(h), 'the drive has a recovery key'); q.shot('build/recovery-key.ppm')
    ks = in_memory(q); check(len(ks) == 1, 'and it is on the page (%d found)' % len(ks)); key = ks.pop() if ks else '0' * 30
    n = head(); master = ns.unlock(n, PW.encode())
    check(master is not None and ns.rk_unlock(n, key) == master, 'the reference opens the drive with it, and still with the password')
    check(n[:160] == h[:160] and n[256:] == h[256:], 'nothing else in the header changed')
    click(q, 1142, 430); away = gone(q); q.shot('build/recovery-done.ppm'); check(away, 'once written down it is nowhere in memory')
finally: q.close()

text = '-'.join(key[i:i + 5] for i in range(0, 30, 5)); slip = ('8' if text[0] != '8' else '9') + text[1:]
other = 'NEOSTESTKEYTESTKEYTESTKEY'.replace('O', '0')[:25]; other += ns.rk_check(other)
q = Q(D, kernel='build/neos-os.bin')
try:
    q.wait_for('A', 1, 60); time.sleep(1); q.shot('build/recovery-lock.ppm')
    q.typ(slip); q.press('ret'); until(q, 'A', 2); time.sleep(1); q.shot('build/recovery-slip.ppm')
    check(q.count('A') == 2 and tries() == 0, 'a slip in copying is not counted as a wrong password')
    q.typ(other); q.press('ret'); until(q, 'A', 3); check(q.count('A') == 3 and tries() == 1, "another drive's key is a wrong password")
    q.typ(key.lower()); q.press('ret'); check(until(q, 'B') and tries() == 0, 'the key opens the drive, in small letters and without dashes'); time.sleep(1); q.shot('build/recovery-new.ppm')
    q.typ(NEW); q.press('ret'); time.sleep(1); q.typ(NEW); q.press('ret'); check(until(q, 'p1', t=120), 'and after a new password NeOS starts'); time.sleep(12)
    n = head(); check(ns.unlock(n, NEW.encode()) == master and ns.unlock(n, PW.encode()) is None, 'the new password opens the same drive key, the forgotten one does not')
    check(ns.rk_unlock(n, key) == master, 'the recovery key stays valid')
finally: q.close()

q = Q(D, kernel='build/neos-os.bin', extra=USB)
try:
    q.wait_for('A', 1, 60); time.sleep(1); q.typ(NEW); q.press('ret'); check(until(q, 'p1', t=120), 'the next start asks for the new password'); time.sleep(12)
    page(q); q.typ(NEW); q.shot('build/recovery-has.ppm'); h = head(); click(q, 990, 382); check(worked(q, 1) and changed(h) and head()[160:256] == bytes(96), 'removed in Settings, nothing of it is left on the drive'); q.shot('build/recovery-gone.ppm')
    check(ns.unlock(head(), NEW.encode()) == master, 'the password still opens it')
finally: q.close()

# what the drive's header says about wrong passwords (the installer writes it there) is what sign-in goes by, not the 5 saved in the settings
with open(D, 'r+b') as f: f.seek(144); f.write(struct.pack('<Q', 3))
q = Q(D, kernel='build/neos-os.bin')
try:
    q.wait_for('A', 1, 60); time.sleep(1); q.typ(NEW); q.press('ret'); q.wait_for('p1', 1, 120); time.sleep(12); q.press('spc', settle=2)
    for i in range(3):
        for _ in range(12): q.press('backspace')
        q.typ('nope%d' % i)
        if i == 2: check('Z' not in q.dbg(), "two wrong sign-ins of the header's three leave the drive as it is")
        try: q.press('ret', settle=3)
        except (OSError, ValueError): pass
    check(until(q, 'Z', t=20), 'the third destroys the key')
finally: q.close()
print('all recovery tests passed' if not fails else '%d failed' % len(fails))
sys.exit(1 if fails else 0)
