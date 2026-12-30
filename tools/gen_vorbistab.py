#!/usr/bin/env python3
"""Writes media/vorbistab.p: the 256 steps of loudness a Vorbis floor curve is drawn in (1.06e-7 to 1, each 0.547 dB above the one
before), as whole numbers of 30 fractional bits. Run: python3 tools/gen_vorbistab.py > media/vorbistab.p"""
import math
print('; media/vorbistab.p: the loudness steps of media/vorbis.p. Written by tools/gen_vorbistab.py; change that, not this.')
print('static VDB 2048')
print('fn vorbis_tables')
print('  t = static VDB')
for i in range(256):
    print('  st64 t %d %d' % (i, round(math.exp(0.06296130868913505 * (i - 255)) * (1 << 30))))
print('endfn')
