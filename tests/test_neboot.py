#!/usr/bin/env python3
"""NeBoot / NeSecure end-to-end test. Boots the real kernel in QEMU with a fresh drive, sets a password through the
keyboard, lets NeSecure encrypt the drive, then checks the drive from outside with an independent Python implementation:
right password unlocks, wrong password does not, every sector is ciphertext and decrypts to the original data.
A second boot checks that a wrong password is refused and the right one reaches the menu.  Run: tests/test_neboot.py"""
import os, subprocess, sys
sys.path.insert(0, os.path.dirname(__file__))
from qemu_driver import Q
from nesecure_ref import *

os.chdir(os.path.join(os.path.dirname(__file__), '..'))
subprocess.run(['tools/build-boot.sh'], check=True, stdout=subprocess.DEVNULL)
DISK = 'build/test-disk.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW = b'NeOS-Quantum-2026'
fails = []
def check(name, ok):
    print(('PASS ' if ok else 'FAIL ') + name)
    if not ok: fails.append(name)

# boot 1: first run, no header -> "set a password" (screen B), confirm (C), encrypt (D), menu (E)
q = Q(DISK)
q.wait_for('B', 1, 60)
q.typ('short'); q.press('ret'); q.wait_for('k', 6)
check('short password refused (still on set-password screen)', q.count('C') == 0)
for _ in range(5): q.press('backspace')
q.typ(PW.decode()); q.press('ret'); q.wait_for('C', 1, 30)
q.typ(PW.decode()); q.press('ret')
q.wait_for('D', 1, 120); q.wait_for('E', 1, 180)
q.press('down'); q.press('ret'); q.wait_for('G', 1, 30)        # Bedrock checks run on a healthy drive
q.press('esc'); q.wait_for('E', 2, 30)
q.press('down'); q.press('ret'); q.wait_for('F', 1, 30)        # Terminal
q.typ('poweroff'); q.press('ret'); q.wait_for('I', 1, 30)
q.p.wait(timeout=30)
d = open(DISK, 'rb').read()
h = parse_header(d[:512])
check('header magic NESECV01', h['magic'] == MAGIC)
check('all 4096 sectors marked encrypted', h['done'] == NSEC and h['nsec'] == NSEC)
key = unlock(d[:512], PW)
check('right password unlocks from outside (reference implementation)', key is not None)
check('wrong password does not unlock', unlock(d[:512], b'NeOS-Quantum-2027') is None)
bad = [s for s in range(1, NSEC + 1) if d[s*512:(s+1)*512] == volume_plain(s)]
check('no sector is still plaintext', not bad)
check('no plaintext marker anywhere in the data area', b'NEOS-VOL' not in d[512:])
ok = all(crypt_sector(key, s, d[s*512:(s+1)*512]) == volume_plain(s) for s in range(1, NSEC + 1))
check('every sector decrypts to the original data', ok)
check('salt is not zero', h['salt'] != bytes(16))

# boot 2: the drive is encrypted -> NeSecure asks for the password (screen A)
q = Q(DISK)
q.wait_for('A', 1, 60)
q.typ('wrongpass'); q.press('ret'); q.wait_for('K', 1, 30); q.wait_for('A', 2, 60)
check('wrong password refused at boot', q.count('E') == 0)
q.typ(PW.decode()); q.press('ret'); q.wait_for('E', 1, 60)
check('right password reaches the NeBoot menu', True)
q.press('down'); q.press('down'); q.press('down'); q.press('ret'); q.wait_for('I', 1, 30)   # Exit
q.p.wait(timeout=30)
d2 = open(DISK, 'rb').read()
check('second boot left the encrypted drive unchanged', d2 == d)
sys.exit(1 if fails else 0)
