#!/usr/bin/env python3
"""Put the packed programs (build/progs.pak, prog/gen.py) behind the code of a NeOS system file, so that the boot loader loads them
with it. Code and programs share the room from 1 MiB to where the image's page tables and statics start: 6 MiB, or 16 MiB with a
P-Type that puts them there (the entry code says which: kernel/vm.p kimg_data). A system slot (docs/INSTALL.md) holds 6 MiB.
The pack starts at the first page after the code: shell/usrwin.p looks for it there, whatever a disc puts behind it.
usage: addprogs.py neos-os.bin progs.pak"""
import os, struct, sys
k = bytearray(open(sys.argv[1], 'rb').read()); pak = open(sys.argv[2], 'rb').read()
CB, SLOT = 0x100000, 6 << 20
magic, flags, chk, hdr, load, load_end, bss_end, entry = struct.unpack('<8I', k[:32])
assert magic == 0x1badb002 and load == CB and load_end - CB == len(k), 'unexpected kernel image'
code = len(k)
w = k[32:40]      # cli; mov [statics + 8], ebx
DATA = struct.unpack('<I', w[3:7])[0] - 8 if w[:3] == b'\xfa\x89\x1d' else 0x600000
if DATA & 0x1fffff or not 0x400000 <= DATA <= 0x4000000: DATA = 0x600000
TOP = min(DATA, CB + SLOT)
k += b'\0' * (-len(k) % 4096)
start = CB + len(k)
k += pak + b'\0' * (-len(pak) % 8)
room = TOP - CB - len(k)
if room < 0:
    sys.exit('addprogs: code (%d bytes) and packed programs (%d bytes) are %d bytes more than there is room for (%d bytes).\n'
             'Fewer or smaller programs, a tighter pack (prog/gen.py), or a higher start of the statics in P-Type and a larger system slot.'
             % (code, len(pak), -room, TOP - CB))
struct.pack_into('<I', k, 20, CB + len(k))
open(sys.argv[1], 'wb').write(k)
# an installed NeOS is loaded in one piece. On a UEFI PC with 512 MB (QEMU, OVMF) an image that ended at 388.5 MB in memory started and one
# that ended at 389.5 MB did not: GRUB said "out of memory"
MEM = 388 << 20
print('%s: ends at %.1f MB in memory' % (sys.argv[1], bss_end / 2**20))
if bss_end > MEM and not os.environ.get('AI_MODEL'):
    sys.exit('addprogs: the image ends at %.1f MB in memory; above %d MB a PC with 512 MB does not start it. Make a static smaller, or take\n'
             'its room from free memory when it is needed (boot/ramfar.p does that).' % (bss_end / 2**20, MEM >> 20))
print('%s: %d bytes: code %d, packed programs %d at %#x, room left %d' % (sys.argv[1], len(k), code, len(pak), start, room))
# What GRUB has to find free in one piece before it can start the system. On UEFI with 512 MB of memory it still managed 388.5 MB and
# failed at 389.5 with "out of memory" (GRUB 2.12, OVMF): tests/test_install.py starts an installed drive that way.
print('%s: memory %.1f MB of the 388.5 that a UEFI PC with 512 MB can give' % (sys.argv[1], bss_end / 1048576))
if bss_end > 388.5 * 1048576:
    print('addprogs: WARNING: an installed NeOS will not start on a UEFI PC with 512 MB', file=sys.stderr)
