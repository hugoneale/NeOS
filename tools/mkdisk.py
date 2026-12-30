#!/usr/bin/env python3
"""Make the demo NeOS drive.
  sector 0          NeSecure header (empty: NeSecure fills it on first boot)
  16 ..             asset pack (fonts, marks, morph path), plain and checked against the SHA-256 compiled into NeBoot
  32784 .. 32911      Bedrock partition (read-only, hash checked)
  32912 ..           the NeOS volume, 4096 sectors, encrypted in place on first boot, and 8 MiB of empty drive behind it"""
import sys
sys.path.insert(0, __file__.rsplit('/', 2)[0] + '/tests')
from nesecure_ref import NSEC, VOL_LBA, volume_plain
ASSET_LBA, BR_LBA = 16, 32784
ROOM = 8 << 20
out = sys.argv[1] if len(sys.argv) > 1 else 'build/disk.img'
d = out.rsplit('/', 1)[0] if '/' in out else '.'
assets = open(d + '/assets.pak', 'rb').read()
br = open(d + '/bedrock.img', 'rb').read()
assert ASSET_LBA * 512 + len(assets) <= BR_LBA * 512 and BR_LBA * 512 + len(br) <= VOL_LBA * 512
img = bytearray(VOL_LBA * 512)
img[ASSET_LBA * 512:ASSET_LBA * 512 + len(assets)] = assets
img[BR_LBA * 512:BR_LBA * 512 + len(br)] = br
with open(out, 'wb') as f:
    f.write(img)
    for s in range(1, NSEC + 1):
        f.write(volume_plain(s))
    # room behind the volume: NeOS takes the whole drive at first start (docs/STORAGE.md). The programs in /apps alone no longer fit
    # in the 2 MiB the volume starts with
    f.write(bytes(ROOM))
print('wrote', out)
