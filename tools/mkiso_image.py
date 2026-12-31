#!/usr/bin/env python3
"""Append the drive image to a NeBoot multiboot kernel so it loads into the RAM disk (the first static).
usage: mkiso_image.py neboot.bin disk.img out.bin"""
import struct, sys
k = bytearray(open(sys.argv[1], 'rb').read()); disk = open(sys.argv[2], 'rb').read()
CB = 0x100000
magic, flags, chk, hdr, load, load_end, bss_end, entry = struct.unpack('<8I', k[:32])
# where the statics begin depends on the compiler that built the image: its entry code starts with cli and a store to that place + 8,
# and the first static lies 0x48000 above it (boot tables and stack come first). 0x648000, or 0x1048000 since code may be 15 MiB
assert k[32:35] == b'\xfa\x89\x1d', "unexpected entry code"
DATA = struct.unpack_from('<I', k, 35)[0] - 8 + 0x48000
assert DATA % 0x200000 == 0x48000 and 0x648000 <= DATA <= 0x4048000, "unexpected place of the statics"
assert magic == 0x1badb002 and load == CB and load_end - CB <= len(k) <= DATA - CB, "unexpected kernel image"
blob = b'NEOSRAM\0'.ljust(512, b'\0') + disk
HW = open(__file__.rsplit('/', 2)[0] + '/boot/hw.p').read()
assert len(blob) <= int(__import__('re').search(r'^static DISK (\d+)', HW, __import__('re').M)[1]), "disk image larger than the DISK static"
k += b'\0' * (DATA - CB - len(k)) + blob
struct.pack_into('<I', k, 20, DATA + len(blob))
open(sys.argv[3], 'wb').write(k)
print(f"{sys.argv[3]}: {len(k)} bytes, drive image at {DATA:#x}")
