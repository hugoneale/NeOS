#!/usr/bin/env python3
"""What gpu/amd.p needs besides itself, in one piece for the asset pack (tools/mkassets.py): the commands and shaders of renoir.txt (gpu/amd/
pick.py), the lists of renoir-start.txt (gpu/amd/start.py) and AMD's firmware (assets/firmware/amdgpu). pack() gives the bytes and the
constants: AMD_<block> is where a block starts, in words of 32 bits, AMD_<block>_N how many it has.
AMD_PIPES: for shader * 4 + blend * 2 + (1 when the picture has two floats a pixel) where its block starts and how long it is.
AMD_USERS: for each shader the same of its list of constants. AMD_FW: for each piece of firmware its number for the chip, where it starts, its bytes."""
import os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__)); FW = os.path.join(HERE, '..', '..', 'assets', 'firmware', 'amdgpu')
def firmware():
    """(number of the kind, bytes) in the order Linux hands them over; the headers are described in its amdgpu_ucode.h"""
    def part(name):
        d = open(os.path.join(FW, 'renoir_%s.bin' % name), 'rb').read(); size, head, major, minor = struct.unpack_from('<IIHH', d)
        n, at = struct.unpack_from('<II', d, 20); assert size == len(d) and at + n <= size, name
        return d, n, at, (major, minor)
    out = []
    for k, name in ((3, 'ce'), (2, 'pfp'), (1, 'me')): d, n, at, v = part(name); assert v[0] == 1; out.append((k, d[at:at + n]))
    d, n, at, v = part('mec'); jt, jn = struct.unpack_from('<II', d, 36); assert v[0] == 1 and (jt + jn) * 4 <= n
    out += [(4, d[at:at + n - jn * 4]), (5, d[at + jt * 4:at + (jt + jn) * 4])]
    d, n, at, v = part('rlc'); assert v == (2, 1), v
    # rlc_firmware_header_v2_1: after the 104 bytes of version 2.0 the length of the direct list, then version, feature, size, place of three lists
    lists = [struct.unpack_from('<II', d, 104 + 4 + 16 * i + 8) for i in range(3)]
    for k, (n2, at2) in zip((22, 20, 21), lists): assert 0 < n2 and at2 + n2 <= len(d); out.append((k, d[at2:at2 + n2]))
    return out + [(8, d[at:at + n])]
def pack():
    blocks, consts = {}, []
    for f in ('renoir.txt', 'renoir-start.txt'):
        for l in open(os.path.join(HERE, f)):
            w = l.split()
            if l[0] == '#' or not w: continue
            if w[0] == 'const': consts.append((w[1], int(w[2])))
            else: blocks[w[0]] = [int(x, 16) for x in w[1:]]
    words, at = [], {}
    def put(n, w): at[n] = len(words), len(w); words.extend(w)
    put('PIPES', [0] * 128); put('USERS', [0] * 32); put('FW', [0] * 48)
    for n, w in blocks.items(): put(n, w)
    for n in blocks:
        if n.startswith('PIPE_'):
            s, b, f = map(int, n.split('_')[1:]); i = (s * 4 + b * 2 + (f == 2)) * 2; words[i:i + 2] = at[n]
        if n.startswith('USER_'): i = at['USERS'][0] + int(n[5:]) * 2; words[i:i + 2] = at[n]
    fw = firmware()
    for k, (kind, d) in enumerate(fw):
        put('fw', struct.unpack('<%dI' % ((len(d) + 3) // 4), d + bytes(-len(d) % 4))); i = at['FW'][0] + k * 3; words[i:i + 3] = [kind, at['fw'][0], len(d)]
    consts += [('AMD_FW_COUNT', len(fw))]
    for n, (a, k) in at.items():
        if not n.startswith(('PIPE_', 'USER_', 'fw')): consts += [('AMD_' + n, a), ('AMD_%s_N' % n, k)]
    return struct.pack('<%dI' % len(words), *words), consts
if __name__ == '__main__':
    b, c = pack(); print(len(b), 'bytes'); [print('const %s %d' % x) for x in c]
