#!/usr/bin/env python3
"""Put the packed programs (build/progs.pak, prog/gen.py) behind the code of a NeOS system file, so that the boot loader loads them
with it. Code and programs share the room from 1 MiB to 6 MiB, where the image's page tables and statics start (kernel/vm.p).
The last 16 bytes of the file are "NEOSPRGT" and the address the pack starts at: shell/usrwin.p finds it by them.
usage: addprogs.py neos-os.bin progs.pak"""
import struct, sys
k = bytearray(open(sys.argv[1], 'rb').read()); pak = open(sys.argv[2], 'rb').read()
CB, TOP = 0x100000, 0x600000
magic, flags, chk, hdr, load, load_end, bss_end, entry = struct.unpack('<8I', k[:32])
assert magic == 0x1badb002 and load == CB and load_end - CB == len(k), 'unexpected kernel image'
code = len(k)
k += b'\0' * (-len(k) % 4096)
start = CB + len(k)
k += pak + b'\0' * (-len(pak) % 8) + b'NEOSPRGT' + struct.pack('<Q', start)
room = TOP - CB - len(k)
if room < 0:
    sys.exit('addprogs: code (%d bytes) and packed programs (%d bytes) are %d bytes more than the 5 MiB below the statics hold.\n'
             'Fewer or smaller programs, a tighter pack (prog/gen.py), or a higher start of the statics in P-Type and a larger system slot.'
             % (code, len(pak), -room))
struct.pack_into('<I', k, 20, CB + len(k))
open(sys.argv[1], 'wb').write(k)
print('%s: %d bytes: code %d, packed programs %d at %#x, room left %d' % (sys.argv[1], len(k), code, len(pak), start, room))
