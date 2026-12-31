#!/usr/bin/env python3
"""Where the full image ends in memory, read from its multiboot header, and a stop when that is too high.
usage: tools/imgend.py build/neos-os.bin [limit in MiB]

The boot loader needs room for the whole image, statics included, in one piece. An installed NeOS on a UEFI PC with 512 MB starts
while the image ends below about 388 MiB (measured with OVMF and GRUB; tests/test_install.py nvme --uefi is the real check). The
build stops 4 MiB before that, so the one who adds a large static hears it from the build and not from a PC that does not start:
put the buffer in kernel/LATE (kernel/late.p) instead."""
import struct, sys
d = open(sys.argv[1], 'rb').read(8192)
for off in range(0, 8192 - 32, 4):
    magic, flags, check = struct.unpack_from('<3I', d, off)
    if magic == 0x1BADB002 and (magic + flags + check) & 0xffffffff == 0:
        end = struct.unpack_from('<5I', d, off + 12)[3]
        break
else:
    sys.exit('imgend: no multiboot header in ' + sys.argv[1])
mib = end / 1048576
print('the image ends at %.1f MiB' % mib)
if len(sys.argv) > 2 and mib > float(sys.argv[2]):
    sys.exit('imgend: that is above %s MiB, and a UEFI PC with 512 MB would not start it. Large buffers go in kernel/LATE' % sys.argv[2])
