#!/usr/bin/env python3
"""Make an update package: one file that NeOS can check and write into its other system slot (docs/SECURITY.md, boot/upd.p).
usage: mkupdate.py SYSTEM NUMBER OUT       SYSTEM: the system file as it lies on a drive (build/inst/neos.bin); NUMBER: its build number
       mkupdate.py SYSTEM +1 OUT           one more than the number tools/genupd.py gives this checkout
The file is written raw to a drive of its own (a USB stick): NeOS looks for it at the start of every other drive.
  0    "NEOSUPD1"
  8    build number
  16   bytes of the system file
  24   bytes of its OpenPGP signature (what GRUB will check)
  32   SHA-512 of the system file
  96   Ed25519 signature of bytes 0 to 95 (what NeOS checks before it writes anything)
  160  the OpenPGP signature, then zeros up to 1024
  1024 the system file, then zeros to a whole sector"""
import hashlib, os, shutil, struct, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
def keys(*a): subprocess.check_call([sys.executable, os.path.join(HERE, 'bootkeys.py'), *a])
def package(system, number, out):
    k = open(system, 'rb').read()
    with tempfile.TemporaryDirectory() as t:
        f = os.path.join(t, 'neos.bin'); shutil.copy(system, f); keys('sign', f); pgp = open(f + '.sig', 'rb').read()
        assert len(pgp) <= 864, 'the OpenPGP signature is longer than the heading has room for'
        head = b'NEOSUPD1' + struct.pack('<QQQ', number, len(k), len(pgp)) + hashlib.sha512(k).digest()
        h = os.path.join(t, 'head'); open(h, 'wb').write(head); keys('updsign', h, h + '.sig'); ed = open(h + '.sig', 'rb').read()
    assert len(head) == 96 and len(ed) == 64
    open(out, 'wb').write((head + ed + pgp).ljust(1024, b'\0') + k + b'\0' * (-len(k) % 512))
if __name__ == '__main__':
    if len(sys.argv) != 4: sys.exit(__doc__)
    import genupd
    n = genupd.number() + 1 if sys.argv[2] == '+1' else int(sys.argv[2])
    package(sys.argv[1], n, sys.argv[3]); print('%s: build %d, %d bytes' % (sys.argv[3], n, os.path.getsize(sys.argv[3])))
