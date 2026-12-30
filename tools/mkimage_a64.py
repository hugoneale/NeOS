#!/usr/bin/env python3
"""Put the drive image behind the AArch64 NeOS image, so that it is loaded into the RAM disk (the first static, DISK).
usage: mkimage_a64.py neos-os-a64.img disk.img out.img
The image's header (P-Language compiler/pca64.py) says where its statics start; the kernel's entry code zeroes them from
the address in the header's word at 0x20 on. The drive goes to the start of the statics and that word moves behind it,
as tools/mkiso_image.py does for the multiboot image on x86."""
import struct, sys
k = bytearray(open(sys.argv[1], 'rb').read()); disk = open(sys.argv[2], 'rb').read()
assert k[0x38:0x3c] == b'ARM\x64', "not an arm64 image"
toff, size, _, zfrom, dend = struct.unpack_from('<5Q', k, 8)
base = 0x40000000 + toff
blob = b'NEOSRAM\0'.ljust(512, b'\0') + disk
assert len(blob) <= 20971520, "disk image larger than the DISK static"
assert len(k) <= zfrom - base, "image overlaps its statics"
k += b'\0' * (zfrom - base - len(k)) + blob
struct.pack_into('<Q', k, 0x20, (zfrom + len(blob) + 15) & ~15)
open(sys.argv[3], 'wb').write(k)
print(f"{sys.argv[3]}: {len(k)} bytes, drive image at {zfrom:#x}")
