#!/usr/bin/env python3
"""Make a signed package: the one form in which a program, a driver, a model or an agent reaches NeOS from outside the system image
(docs/SECURITY.md, kernel/pkg.p).
usage: mkpkg.py --kind app|driver|model|agent --name NAME [--version N] [--rights fr,fw,...] [--folder PATH] [--a N] [--b N] IN OUT
  --rights  what the program may ask of the desktop, as in prog/PROGS; nothing it does not name here is ever granted
  --folder  the part of the user's files its file rights hold for
  --a --b   for an app: a = how often it is told that time has passed. For a driver: a = the PCI class it may drive
            (class * 65536 + subclass * 256 + programming interface), b = the version of the driver interface it was built for
The file: a heading of 256 bytes, then the payload.
  0 "NEOSPKG1"   8 kind (1 app, 2 driver, 3 model, 4 agent)   16 version   24 bytes of the payload   32 rights   40 a   48 b   56 zero
  64 name (32 bytes)   96 folder (32 bytes)   128 SHA-512 of the payload   192 Ed25519 signature of bytes 0 to 191"""
import argparse, hashlib, os, struct, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
KINDS = {'app': 1, 'driver': 2, 'model': 3, 'agent': 4}
RIGHTS = {'-': 0, 'win': 1, 'fr': 2, 'fw': 4, 'st': 8, 'sy': 16, 'op': 32, 'ag': 64, 'ac': 128, 'nx': 256, 'px': 512, 'ab': 1024, 'sn': 32768, 'tw': 65536, 'rd': 131072, 'bk': 2097152, 'se': 4194304}
def heading(kind, name, payload, version=1, rights=0, folder='', a=0, b=0):
    n, f = name.encode(), folder.encode()
    assert len(n) <= 31 and len(f) <= 31, 'name and folder: at most 31 bytes each'
    return b'NEOSPKG1' + struct.pack('<QQQQQQQ', kind, version, len(payload), rights, a, b, 0) + n.ljust(32, b'\0') + f.ljust(32, b'\0') + hashlib.sha512(payload).digest()
def sign(head, key=None):
    """NeOS's package key (tools/bootkeys.py), or a key handed in (the tests: somebody else's)"""
    assert len(head) == 192
    if key: return key.sign(head)
    with tempfile.TemporaryDirectory() as t:
        open(t + '/h', 'wb').write(head)
        subprocess.check_call([sys.executable, os.path.join(HERE, 'bootkeys.py'), 'pkgsign', t + '/h', t + '/s'])
        return open(t + '/s', 'rb').read()
def package(kind, name, payload, key=None, **kw):
    h = heading(kind, name, payload, **kw); s = sign(h, key)
    assert len(s) == 64
    return h + s + payload
def rights(text): return sum(RIGHTS[r] for r in text.split(',')) if text else 0
if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--kind', required=True, choices=KINDS); ap.add_argument('--name', required=True); ap.add_argument('--version', type=int, default=1)
    ap.add_argument('--rights', default='-'); ap.add_argument('--folder', default='')
    ap.add_argument('--a', type=lambda x: int(x, 0), default=0); ap.add_argument('--b', type=lambda x: int(x, 0), default=0)
    ap.add_argument('IN'); ap.add_argument('OUT'); o = ap.parse_args()
    d = package(KINDS[o.kind], o.name, open(o.IN, 'rb').read(), version=o.version, rights=rights(o.rights), folder=o.folder, a=o.a, b=o.b)
    open(o.OUT, 'wb').write(d); print('%s: %s %s, %d bytes' % (o.OUT, o.kind, o.name, len(d)))
