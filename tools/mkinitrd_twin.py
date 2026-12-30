#!/usr/bin/env python3
"""Writes a small RAM disk (cpio, uncompressed) for the Linux guest test: a static busybox, /dev/console and an /init that
says it runs, does a sum, and asks for a restart.   tools/mkinitrd_twin.py busybox out.cpio"""
import sys
def ent(name, mode, data=b'', rdev=(0, 0), ino=[0]):
    ino[0] += 1
    n = name.encode() + b'\0'
    h = b'070701' + b''.join(b'%08X' % x for x in (ino[0], mode, 0, 0, 1, 0, len(data), 0, 0, rdev[0], rdev[1], len(n), 0))
    out = h + n
    out += b'\0' * (-len(out) % 4)
    out += data + b'\0' * (-len(data) % 4)
    return out
INIT = b"""#!/bin/busybox sh
/bin/busybox echo "NeOS-TWIN: Linux user space is running"
/bin/busybox uname -srm
/bin/busybox echo "NeOS-TWIN: 6 times 7 is $((6*7))"
/bin/busybox reboot -f
"""
bb = open(sys.argv[1], 'rb').read()
o = ent('dev', 0o40755) + ent('dev/console', 0o20600, rdev=(5, 1)) + ent('bin', 0o40755) + ent('bin/busybox', 0o100755, bb)
o += ent('init', 0o100755, INIT) + ent('TRAILER!!!', 0)
open(sys.argv[2], 'wb').write(o + b'\0' * (-len(o) % 512))
