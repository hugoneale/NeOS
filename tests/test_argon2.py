#!/usr/bin/env python3
"""boot/argon2.p against the reference library (argon2-cffi): compiled for Linux with a few lines around it, so it runs in a second.
Run: python3 tests/test_argon2.py"""
import os, struct, subprocess, sys, tempfile, time
from argon2.low_level import hash_secret_raw, Type
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PC = os.environ.get('PC') or os.path.join(os.environ.get('PTYPE') or os.path.join(ROOT, '../P-Language'), 'bootstrap/pc-x86_64')
MAIN = '''
static MEM 268438528
static TIN 256
static TOUT 32
fn main -> i64 !os
  b = static TIN
  r = syscall 0 0 b
  o = static TOUT
  mem = static MEM
  call argon2id mem b o
  r = syscall 1 1 o
  ret 0
endfn
'''
exe = os.path.join(tempfile.mkdtemp(), 'a2')
src = open(os.path.join(ROOT, 'boot/argon2.p')).read() + MAIN
open(exe, 'wb').write(subprocess.run([PC], input=src.encode(), stdout=subprocess.PIPE, check=True).stdout)
os.chmod(exe, 0o755)
bad = 0
for m, t, pw in [(8, 1, b'x'), (16, 2, b'password'), (64, 3, b'NeOS-Quantum-2026'), (1000, 1, b'a' * 63), (1027, 3, b''), (65536, 3, b'NeOS-Quantum-2026'), (262144, 1, b'q')]:
    salt = bytes(range(16)); t0 = time.time()
    out = subprocess.run([exe], input=struct.pack('<3Q', m, t, len(pw)) + salt + pw, stdout=subprocess.PIPE).stdout
    dt = time.time() - t0
    ok = out == hash_secret_raw(pw, salt, time_cost=t, memory_cost=m, parallelism=1, hash_len=32, type=Type.ID)
    bad += not ok
    print('%s %d KiB, %d passes, password of %d bytes (%.2f s)' % ('PASS' if ok else 'FAIL', m, t, len(pw), dt))
sys.exit(1 if bad else 0)
