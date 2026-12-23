#!/usr/bin/env python3
"""Put a multiboot2 header in front of a P-Type kernel (whose own multiboot 1 header then sits at 4096, still within its first 8 KiB, so the
same file starts both ways). Multiboot2 is what hands over the firmware's framebuffer and ACPI tables when a PC starts through UEFI.
usage: mb2wrap.py kernel.bin out.bin"""
import struct, sys
k = open(sys.argv[1], 'rb').read()
magic, flags, chk, hdr, load, load_end, bss_end, entry = struct.unpack('<8I', k[:32])
assert magic == 0x1badb002 and hdr == load
def tag(t, *w, flags=0):
    d = struct.pack('<%dI' % len(w), *w); b = struct.pack('<HHI', t, flags, 8 + len(d)) + d
    return b + b'\0' * (-len(b) % 8)
OFF = 4096
tags = tag(2, load - OFF, load, load_end, bss_end)          # where the file goes: this header would be at load - 4096, and is not loaded
tags += tag(3, entry) + tag(5, 1920, 1080, 32, flags=1)      # entry point; a 32-bit picture, 1920 x 1080 when there is one
tags += tag(6, flags=1) + tag(0)                             # modules on page boundaries
n = 16 + len(tags)
h = struct.pack('<4I', 0xe85250d6, 0, n, (-(0xe85250d6 + n)) & 0xffffffff) + tags
open(sys.argv[2], 'wb').write(h.ljust(OFF, b'\0') + k)
