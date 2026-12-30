#!/usr/bin/env python3
"""Append the drive image to a NeBoot multiboot kernel so it loads into the RAM disk (first static, 0x648000).
usage: mkiso_image.py neboot.bin disk.img out.bin"""
import struct, sys
k = bytearray(open(sys.argv[1], 'rb').read()); disk = open(sys.argv[2], 'rb').read()
CB, DATA = 0x100000, 0x648000
magic, flags, chk, hdr, load, load_end, bss_end, entry = struct.unpack('<8I', k[:32])
assert magic == 0x1badb002 and load == CB and load_end - CB <= len(k) <= DATA - CB, "unexpected kernel image"
blob = b'NEOSRAM\0'.ljust(512, b'\0') + disk
HW = open(__file__.rsplit('/', 2)[0] + '/boot/hw.p').read()
assert len(blob) <= int(__import__('re').search(r'^static DISK (\d+)', HW, __import__('re').M)[1]), "disk image larger than the DISK static"
k += b'\0' * (DATA - CB - len(k)) + blob
struct.pack_into('<I', k, 20, DATA + len(blob))
open(sys.argv[3], 'wb').write(k)
print(f"{sys.argv[3]}: {len(k)} bytes, drive image at {DATA:#x}")
