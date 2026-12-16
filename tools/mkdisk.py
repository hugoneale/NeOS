#!/usr/bin/env python3
"""Make the demo NeOS drive: sector 0 empty (NeSecure fills it on first boot), then 4096 plaintext volume sectors."""
import sys
sys.path.insert(0, __file__.rsplit('/', 2)[0] + '/tests')
from nesecure_ref import NSEC, volume_plain
out = sys.argv[1] if len(sys.argv) > 1 else 'build/disk.img'
with open(out, 'wb') as f:
    f.write(bytes(512))
    for s in range(1, NSEC + 1):
        f.write(volume_plain(s))
print('wrote', out)
