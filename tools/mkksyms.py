#!/usr/bin/env python3
"""Pack the kernel's function list (the map P-Type writes: one `16 hex digits, a space, the name` line per function; the lines about places, with a colon, are for tools/mklines.py) into
the small table NeOS reads from its drive to name the place a stop happened at (shell/ksym.p).
  tools/mkksyms.py build/neos-os.map build/ksyms.bin
The table: 'NEOSKSYM', the number of entries, the table's bytes, the address of the function ksym_anchor (the kernel
compares it with its own: a table of another build is not used), 32 bytes kept free; then the entries by rising address:
the address in 4 bytes, the length of the name in 1, the name. Filled up to whole sectors, 256 sectors at most."""
import struct, sys
ents = []
for l in open(sys.argv[1]):
    p = l.split()
    if len(p) == 2 and p[1][0] != ':': ents.append((int(p[0], 16), p[1].encode()[:40]))
ents.sort()
anchor = [a for a, n in ents if n == b'ksym_anchor']
if not anchor: sys.exit('mkksyms: the kernel has no ksym_anchor')
body = b''.join(struct.pack('<IB', a, len(n)) + n for a, n in ents if a < 1 << 32)
out = b'NEOSKSYM' + struct.pack('<QQQ', len(ents), 64 + len(body), anchor[0]) + bytes(32) + body
out += bytes(-len(out) % 512)
if len(out) > 256 * 512: sys.exit('mkksyms: the table has outgrown its 256 sectors')
open(sys.argv[2], 'wb').write(out)
