#!/usr/bin/env python3
"""Make the demo NeOS drive.
  sector 0          NeSecure header (empty: NeSecure fills it on first boot)
  16 ..             asset pack (fonts, marks, morph path), plain and checked against the SHA-256 compiled into NeBoot
  32256 .. 32511      the kernel's function names (build/ksyms.bin, when the build made one): plain, not secret, used for
                      naming where a stop happened and for nothing else
  32784 .. 32911      Bedrock partition (read-only, hash checked)
  32912 ..           the NeOS volume: 4096 sectors, encrypted in place on first boot, and then room that has never held anything;
                     NeOS lets the volume grow into it when it first makes its file system (kernel/vol.p, vol_grow)
usage: mkdisk.py [out [size]]    size: how large the volume is to be. `16` (the default): that many MiB. `room=1200`: what the
                                 programs of this build take in /apps and 1200 KiB more, for a test that fills the drive"""
import glob, os, sys
sys.path.insert(0, __file__.rsplit('/', 2)[0] + '/tests')
from nesecure_ref import NSEC, VOL_LBA, volume_plain
ASSET_LBA, BR_LBA = 16, 32784
out = sys.argv[1] if len(sys.argv) > 1 else 'build/disk.img'
d = out.rsplit('/', 1)[0] if '/' in out else '.'
assets = open(d + '/assets.pak', 'rb').read()
br = open(d + '/bedrock.img', 'rb').read()
KSYM_LBA = 32256
assert ASSET_LBA * 512 + len(assets) <= KSYM_LBA * 512, 'the asset pack is too large for its place'
assert BR_LBA * 512 + len(br) <= VOL_LBA * 512
img = bytearray(VOL_LBA * 512)
img[ASSET_LBA * 512:ASSET_LBA * 512 + len(assets)] = assets
img[BR_LBA * 512:BR_LBA * 512 + len(br)] = br
if os.path.exists(d + '/ksyms.bin'):
    ks = open(d + '/ksyms.bin', 'rb').read()
    assert len(ks) <= 256 * 512
    img[KSYM_LBA * 512:KSYM_LBA * 512 + len(ks)] = ks
size = sys.argv[2] if len(sys.argv) > 2 else '16'
if size.startswith('room='):
    # Each program file takes whole blocks of 4 KiB, and one more for what the file system keeps about it. For the files to
    # have that room the volume has to hold more: the file system's own blocks (its first, 17 of journal, the map of the
    # blocks and the inodes, one for every 16 KiB: kernel/vfs.p, vfs_mkfs), and one block in every 33, which holds the seals
    # of the other 32 (kernel/vol.p, vol2_on). Both grow with the programs, so they are counted here and not left to the room
    files = sum((os.path.getsize(p) + 4095) // 4096 + 1 for p in glob.glob(d + '/prog/*.bin')) + int(size[5:]) // 4
    nb = files
    while True:
        raw = nb // 32 * 33 + (nb % 32 + 1 if nb % 32 else 0)
        own = 18 + (nb + 32767) // 32768 + (min(max(raw * 8 >> 5, 128), 8192) + 31) // 32
        if nb - own >= files: break
        nb += 1
    vol = raw * 8
else:
    vol = int(size) * 2048
vol = max(vol, NSEC) // 8 * 8
with open(out, 'wb') as f:
    f.write(img)
    for s in range(1, NSEC + 1):
        f.write(volume_plain(s))
    f.truncate((VOL_LBA + vol) * 512)      # the rest reads as zeros and takes no room on the host until it is written
print('wrote', out)
