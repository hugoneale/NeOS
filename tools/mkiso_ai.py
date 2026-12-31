#!/usr/bin/env python3
"""NeOS-AI image: the language model and the drive image ride inside the multiboot kernel file, so GRUB loads both into RAM.
Build the loader with AI_MODEL=model.nem tools/build-boot.sh first: that makes MODEL the first static (0x648000) and DISK the second.
usage: mkiso_ai.py neboot.bin disk.img model.nem out.bin"""
import struct, sys, shutil
CB = 0x100000
kp, dp, mp, op = sys.argv[1:5]
k = bytearray(open(kp, 'rb').read()); disk = open(dp, 'rb').read(); msz = __import__('os').path.getsize(mp)
magic, flags, chk, hdr, load, load_end, bss_end, entry = struct.unpack('<8I', k[:32])
# where the statics begin depends on the compiler that built the image: its entry code starts with cli and a store to that place + 8,
# and the first static lies 0x48000 above it (boot tables and stack come first). 0x648000, or 0x1048000 since code may be 15 MiB
assert k[32:35] == b'\xfa\x89\x1d', "unexpected entry code"
DATA = struct.unpack_from('<I', k, 35)[0] - 8 + 0x48000
assert DATA % 0x200000 == 0x48000 and 0x648000 <= DATA <= 0x4048000, "unexpected place of the statics"
assert magic == 0x1badb002 and load == CB and load_end - CB <= len(k) <= DATA - CB, "unexpected kernel image"
mpad = (msz + 4095) // 4096 * 4096
blob = b'NEOSRAM\0'.ljust(512, b'\0') + disk
HW = open(__file__.rsplit('/', 2)[0] + '/boot/hw.p').read()
assert len(blob) <= int(__import__('re').search(r'^static DISK (\d+)', HW, __import__('re').M)[1]), "disk image larger than the DISK static"
end = DATA + mpad + len(blob)
assert end <= bss_end, "loader was not built with AI_MODEL of this size (bss ends at %#x, image needs %#x)" % (bss_end, end)
k += b'\0' * (DATA - CB - len(k))
struct.pack_into('<I', k, 20, end)
with open(op, 'wb') as o:
    o.write(k)
    with open(mp, 'rb') as m: shutil.copyfileobj(m, o, 1 << 24)
    o.write(b'\0' * (mpad - msz)); o.write(blob)
print(f"{op}: {end - CB} bytes, model at {DATA:#x} ({msz} bytes), drive image at {DATA + mpad:#x}")
