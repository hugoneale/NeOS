#!/usr/bin/env python3
"""Put the packed programs (build/progs.pak, prog/gen.py) behind the code of a NeOS system file, so that the boot loader loads them
with it. Code and programs share the room from 1 MiB to where the image's page tables and statics start: 6 MiB, or 16 MiB with a
P-Type that puts them there (the entry code says which: kernel/vm.p kimg_data). A system slot (docs/INSTALL.md) holds 12,288,000 bytes.
The pack starts at the first page after the code: shell/usrwin.p looks for it there, whatever a disc puts behind it.
Behind it, when there is one, comes which source line each place belongs to (build/lines.pak, tools/mklines.py), for shell/lines.p. It
is left out when it does not fit: a report then gives addresses without lines.
usage: addprogs.py neos-os.bin progs.pak [lines.pak]"""
import os, re, struct, sys
k = bytearray(open(sys.argv[1], 'rb').read()); pak = open(sys.argv[2], 'rb').read()
CB, SLOT = 0x100000, 3000 * 4096 - 4096        # a slot is 3000 clusters of 4 KiB (install/inst.p SLOT_CL); the disc's heading (tools/mb2wrap.py) takes a little of it
# the three places that know the size of a slot have to agree: a system that looks for its programs in less room than they may fill
# starts without them
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def const(path, name): return int(re.search(r'^const %s (\d+)' % name, open(os.path.join(ROOT, path)).read(), re.M)[1])
assert const('shell/usrwin.p', 'SLOT_BYTES') == const('install/inst.p', 'SLOT_CL') * 4096 == SLOT + 4096, 'the size of a system slot differs between shell/usrwin.p, install/inst.p and tools/addprogs.py'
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
if len(sys.argv) > 3 and os.path.exists(sys.argv[3]):
    ln = open(sys.argv[3], 'rb').read(); ln += b'\0' * (-len(ln) % 8)
    if len(ln) <= room: k += ln; room -= len(ln)
    else: print('addprogs: no room for the source lines (%d bytes, %d left)' % (len(ln), room))
if room < 0:
    sys.exit('addprogs: code (%d bytes) and packed programs (%d bytes) are %d bytes more than there is room for (%d bytes).\n'
             'Fewer or smaller programs, a tighter pack (prog/gen.py), or a higher start of the statics in P-Type and a larger system slot.'
             % (code, len(pak), -room, TOP - CB))
struct.pack_into('<I', k, 20, CB + len(k))
open(sys.argv[1], 'wb').write(k)
print('%s: %d bytes: code %d, packed programs %d at %#x, room left %d' % (sys.argv[1], len(k), code, len(pak), start, room))
