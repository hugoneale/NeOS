#!/usr/bin/env python3
"""The apps' file tree (apps/vfs.p) under 20,000 random steps, every file checked byte for byte (tests/vfs_walk.p). The arena is cut down to
128 KiB, so it is full most of the time and has to close its gaps. Then the whole table: 2047 places, and a folder of that size in order.
Run: python3 tests/test_vfs.py"""
import os, re, subprocess, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PL = os.environ.get('PTYPE', '../P-Language')
os.makedirs('build', exist_ok=True)
v = open('apps/vfs.p').read().split('; ---------------------------------------------------------------- seed content')[0]
v, n = re.subn(r'(const VARENA|static VD) \d+', r'\1 131072', v); assert n == 2
open('build/vfs_walk_c.p', 'w').write(v + '\n' + open('tests/vfs_walk.p').read())
subprocess.run([sys.executable, PL + '/bin/p', 'op', 'build/vfs_walk_c.p', '-o', 'build/vfs_walk.p'], check=True)
with open('build/vfs_walk.p') as i, open('build/vfs_walk', 'wb') as o:
    r = subprocess.run([os.environ.get('PC', PL + '/bootstrap/pc-x86_64')], stdin=i, stdout=o, stderr=subprocess.PIPE)
assert r.returncode == 0, r.stderr.decode()
os.chmod('build/vfs_walk', 0o755)
r = subprocess.run(['build/vfs_walk'], capture_output=True, timeout=300); bad = 0
def check(ok, what):
    global bad; bad += not ok; print('PASS' if ok else 'FAIL', what)
out = [int(x) for x in r.stdout.split()]
check(r.returncode == 0 and len(out) == 4, 'the walk ends by itself: %s' % out)
if len(out) == 4:
    check(out[0] > 0, 'every file holds what was written, also after %d writes that found no room' % out[0])
    check(out[1] == 2046 and out[2] == 2046, 'a folder of %d files, and no more than there are places' % out[1])
    check(out[3] == 0, 'in order')
sys.exit(bad > 0)
