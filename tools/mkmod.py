#!/usr/bin/env python3
"""Wrap a service image as a module: a signed driver package that NeOS can take in, load and take out while it runs (kernel/mod.p,
docs/MODULES.md).
usage: mkmod.py --name NAME --class 0xCCSSPP [--iface N] [--version N] [--kind N] IN OUT
  0    "NEOSPKG1"
  8    kind (2: a driver)
  16   version of the module
  24   bytes of payload
  32   rights (0 for a driver: what it may touch is its class of device)
  40   the PCI class it drives, as class*65536 + subclass*256 + programming interface
  48   the number of the module interface it was built for (MOD_IFACE)
  56   zero
  64   name, 32 bytes; the first 8 are the name its service answers to (/run/NAME)
  96   folder, 32 bytes (not used by a driver)
  128  SHA-512 of the payload
  192  Ed25519 signature of bytes 0 to 191, with the key updates are signed with (tools/bootkeys.py)
  256  the payload: the image of a ring 3 program
This is the heading of the signed packages of roadmap step 5.11. When that step's own tool is in the tree, modules are made with it and
this file goes."""
import argparse, hashlib, os, struct, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
def package(payload, name, cls, iface=1, version=1, kind=2):
    nm = name.encode()
    assert 0 < len(nm) <= 8, 'a module name has 1 to 8 letters'
    head = b'NEOSPKG1' + struct.pack('<QQQQQQQ', kind, version, len(payload), 0, cls, iface, 0) + nm.ljust(32, b'\0') + bytes(32)
    head += hashlib.sha512(payload).digest()
    assert len(head) == 192
    with tempfile.TemporaryDirectory() as t:
        h = os.path.join(t, 'head'); open(h, 'wb').write(head)
        subprocess.check_call([sys.executable, os.path.join(HERE, 'bootkeys.py'), 'updsign', h, h + '.sig'])
        sig = open(h + '.sig', 'rb').read()
    assert len(sig) == 64
    return head + sig + payload
if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--name', required=True); ap.add_argument('--class', dest='cls', required=True, type=lambda x: int(x, 0))
    ap.add_argument('--iface', type=int, default=1); ap.add_argument('--version', type=int, default=1); ap.add_argument('--kind', type=int, default=2)
    ap.add_argument('src'); ap.add_argument('out')
    a = ap.parse_args()
    d = package(open(a.src, 'rb').read(), a.name, a.cls, a.iface, a.version, a.kind)
    open(a.out, 'wb').write(d); print('%s: module %s, %d bytes' % (a.out, a.name, len(d)))
