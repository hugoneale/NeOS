#!/usr/bin/env python3
"""Make the demo NeOS drive.
  sector 0          NeSecure header (empty: NeSecure fills it on first boot)
  16 ..             asset pack (fonts, marks, morph path), plain and checked against the SHA-256 compiled into NeBoot
  32256 .. 32511      the kernel's function names (build/ksyms.bin, when the build made one): plain, not secret, used for
                      naming where a stop happened and for nothing else
  32784 .. 32911      Bedrock partition (read-only, hash checked)
  32912 ..           the NeOS volume, 4096 sectors, encrypted in place on first boot"""
import sys
sys.path.insert(0, __file__.rsplit('/', 2)[0] + '/tests')
from nesecure_ref import NSEC, VOL_LBA, volume_plain
ASSET_LBA, BR_LBA = 16, 32784
out = sys.argv[1] if len(sys.argv) > 1 else 'build/disk.img'
d = out.rsplit('/', 1)[0] if '/' in out else '.'
assets = open(d + '/assets.pak', 'rb').read()
br = open(d + '/bedrock.img', 'rb').read()
assert ASSET_LBA * 512 + len(assets) <= BR_LBA * 512 and BR_LBA * 512 + len(br) <= VOL_LBA * 512
img = bytearray(VOL_LBA * 512)
img[ASSET_LBA * 512:ASSET_LBA * 512 + len(assets)] = assets
img[BR_LBA * 512:BR_LBA * 512 + len(br)] = br
import os
if os.path.exists(d + '/ksyms.bin'):
    ks = open(d + '/ksyms.bin', 'rb').read()
    assert len(ks) <= 256 * 512
    img[32256 * 512:32256 * 512 + len(ks)] = ks
with open(out, 'wb') as f:
    f.write(img)
    for s in range(1, NSEC + 1):
        f.write(volume_plain(s))
print('wrote', out)
