#!/usr/bin/env python3
"""apps/picxgen.p: the fixed tables of the WebP decoder (apps/picx.p) as one static, PXT. The numbers are those of RFC 6386 (VP8) and of the
WebP lossless format; tools/picx_tables.txt holds them as they stand there. Run: python3 tools/genpicx.py > apps/picxgen.p"""
import os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = {}
for line in open(os.path.join(ROOT, 'tools/picx_tables.txt')):
    if line.strip() and line[0] != '#':
        k, v = line.split(':'); T[k] = [int(x) for x in v.split()]
b = bytes(T['coef']) + bytes(T['update']) + bytes(T['modes'])
b += bytes(3016 - len(b)) + bytes(T['dc']) + b''.join(v.to_bytes(2, 'little') for v in T['ac']) + bytes(T['plane'])
# the eight directions of a 4 x 4 block: for each pixel which of the 15 pixels along its edge (E: L3 L3 L2 L1 L0 X A B C D E F G H H) it is the
# mean of: 0x10 | i for the two from i on, else i for the three around i
X, A, B, C, D, E, F, G, H = range(5, 14); I, J, K, L = 4, 3, 2, 1
def two(i): return 0x10 | i
ve = [[A + x for x in range(4)]] * 4
he = [[[I, J, K, L][y]] * 4 for y in range(4)]
rd = [[X - y + x for x in range(4)] for y in range(4)]
ld = [[B + x + y for x in range(4)] for y in range(4)]
vr = [[two(X), two(A), two(B), two(C)], [X, A, B, C], [I, two(X), two(A), two(B)], [J, X, A, B]]
vl = [[two(A), two(B), two(C), two(D)], [B, C, D, E], [two(B), two(C), two(D), F], [C, D, E, G]]
hd = [[two(I), X, A, B], [two(J), I, two(I), X], [two(K), J, two(J), I], [two(L), K, two(K), J]]
hu = [[two(J), J, two(K), K], [two(K), K, two(L), L], [two(L), L, two(0), two(0)], [two(0)] * 4]
# in the order of the modes: VE HE RD VR LD VL HD HU
for m in (ve, he, rd, vr, ld, vl, hd, hu): b += bytes(v for row in m for v in row)
b += bytes(-len(b) % 8)
print('; made by tools/genpicx.py: do not edit. Offsets into PXT: 0 the coefficients\' probabilities, 1056 those of a change to them, 2112 the\n'
      '; modes\' of 4 x 4 blocks, 3016 the steps for the flat part, 3144 for the rest (16 bits), 3400 near distances, 3520 the directions')
print('static PXT %d' % len(b))
n = len(b) // 8; fns = []
for k in range(0, n, 150):
    print('fn picx_tab%d\n  t = static PXT' % (k // 150)); fns.append(k // 150)
    for i in range(k, min(k + 150, n)): print('  t.u64[%d] = 0x%x' % (i, int.from_bytes(b[i * 8:i * 8 + 8], 'little')))
    print('endfn')
print('fn picx_tab\n' + '\n'.join('  picx_tab%d()' % f for f in fns) + '\nendfn')
