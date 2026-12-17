#!/usr/bin/env python3
"""Replace @w0:name@ and @w1:name@ in a P-Type test with the two little-endian words of a 16-byte packed name (P-Type has no string literals)."""
import re, sys
def sub(m):
    b = m.group(2).encode().ljust(16, b'\0')[:16]
    k = int(m.group(1))
    return hex(int.from_bytes(b[8 * k:8 * k + 8], 'little'))
src = open(sys.argv[1]).read()
open(sys.argv[2], 'w').write(re.sub(r'@w([01]):([^@]+)@', sub, src))
