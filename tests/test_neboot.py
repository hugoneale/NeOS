#!/usr/bin/env python3
"""NeBoot / NeSecure end-to-end test. Boots the real kernel in QEMU with a fresh drive, sets a password through the
keyboard, lets NeSecure encrypt the drive, then checks the drive from outside with an independent Python implementation:
right password unlocks, wrong password does not, every sector is ciphertext and decrypts to the original data.
A second boot checks that a wrong password is refused and the right one reaches the menu.  Run: tests/test_neboot.py"""
import os, subprocess, sys, time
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
q.press('down'); q.press('ret'); q.wait_for('G', 1, 30)        # Bedrock: responders check the drive, read-only
time.sleep(20); q.press('left'); q.press('ret'); q.wait_for('G', 2, 30)   # Check again restarts the checks, once they are through: 480 ticks of 32 ms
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
def vol(s): o = (VOL_LBA + s - 1) * 512; return d[o:o + 512]
bad = [s for s in range(1, NSEC + 1) if vol(s) == volume_plain(s)]
check('no sector is still plaintext', not bad)
check('no plaintext marker anywhere in the volume', b'NEOS-VOL' not in d[VOL_LBA * 512:])
ok = all(crypt_sector(key, s, vol(s)) == volume_plain(s) for s in range(1, NSEC + 1))
check('every sector decrypts to the original data', ok)
check('salt is not zero', h['salt'] != bytes(16))
assets = open('build/assets.pak', 'rb').read(); br = open('build/bedrock.img', 'rb').read()
check('asset pack untouched', d[16 * 512:16 * 512 + len(assets)] == assets)
check('Bedrock partition intact after its read-only write test', d[32784 * 512:32784 * 512 + len(br)] == br)

# boot 2: the drive is encrypted -> NeSecure asks for the password (screen A)
q = Q(DISK)
q.wait_for('A', 1, 60)
t0 = time.time(); q.typ('wrongpass'); q.press('ret'); q.wait_for('K', 1, 60); took = time.time() - t0; q.wait_for('A', 2, 60)
check('a password check stays under 5 s, even emulated (%.1f s)' % took, took < 5)
check('wrong password refused at boot', q.count('E') == 0)
q.typ(PW.decode()); q.press('ret'); q.wait_for('E', 1, 60)
check('right password reaches the NeBoot menu', True)
try:
    q.wait_for('H', 1, 15); auto = True                          # no key: NeOS auto-boots after the countdown
except TimeoutError:
    auto = False
check('menu auto-boots NeOS after the countdown', auto)
# NeOS has the screen and the keyboard from its first picture on (boot/main.p hands over at once), so no key leads back to the
# menu: this machine is switched off as it stands, and a third start goes to the menu and leaves by Exit
q.close()
q = Q(DISK)
q.wait_for('A', 1, 60); q.typ(PW.decode()); q.press('ret'); q.wait_for('E', 1, 60)
q.press('down'); q.press('down'); q.press('down'); q.press('ret'); q.wait_for('I', 1, 30)   # Exit
q.p.wait(timeout=30)
d2 = open(DISK, 'rb').read()
check('the second and the third boot left the encrypted drive unchanged', d2 == d)

# boot 3: a drive sealed before Argon2id (20000 SHA-256 rounds in the header) still opens.  boot 4: a header that asks for an absurd
# amount of memory or work is refused like a wrong password instead of hanging or crashing the machine
import struct
OLD = 'build/test-disk-old.img'
def header_with(cost, kdf_cost):
    kek, vfy = kdf(PW, h['salt'], kdf_cost)
    w = bytearray(d); w[8:16] = struct.pack('<Q', cost); w[48:80] = vfy; w[80:112] = bytes(a ^ b for a, b in zip(key, kek))
    open(OLD, 'wb').write(w)
def boots(marker):
    q = Q(OLD); q.wait_for('A', 1, 60); q.typ(PW.decode()); q.press('ret')
    try: q.wait_for(marker, 1, 120); return True
    except TimeoutError: return False
    finally: q.close()
header_with(20000, 20000)
check('a drive sealed with the earlier password hash still opens', boots('E'))
header_with(0xffffffffffffffff, 1 << 32 | 8)
check('a header with an impossible cost is refused', boots('K'))
os.remove(OLD)
sys.exit(1 if fails else 0)
