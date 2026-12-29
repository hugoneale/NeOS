#!/usr/bin/env python3
"""build/updkey.p: what NeOS knows about updates when it is built. The number of this build (an update must carry a higher one) and the
public key an update's heading must be signed with (tools/bootkeys.py, tools/mkupdate.py).
The number is NEOS_BUILD when given, else the count of commits, so a later build of the same history is always higher."""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
def number():
    if os.environ.get('NEOS_BUILD'): return int(os.environ['NEOS_BUILD'])
    try: return int(subprocess.check_output(['git', '-C', HERE, 'rev-list', '--count', 'HEAD'], stderr=subprocess.DEVNULL))
    except Exception: return 1
def key(cmd, fn):
    with tempfile.TemporaryDirectory() as t:
        subprocess.check_call([sys.executable, os.path.join(HERE, 'bootkeys.py'), cmd, t + '/k']); k = open(t + '/k', 'rb').read()
    assert len(k) == 32
    print('fn %s k:buf !hw' % fn)
    for i in range(4): print('  st64 k %d 0x%x' % (i, int.from_bytes(k[i * 8:i * 8 + 8], 'little')))
    print('endfn')
if __name__ == '__main__':
    if sys.argv[1:] == ['pkg']: key('pkgpub', 'pkg_pubkey')        # build/pkgkey.p: the key a package must be signed with (kernel/pkg.p)
    else: print('const UPD_VERSION %d' % number()); key('updpub', 'upd_pubkey')
