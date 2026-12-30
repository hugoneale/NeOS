#!/usr/bin/env python3
"""For the page engine on the host (tools/build_webhost.sh): how far every byte moves the pen in each of the desktop's fonts, read out of
the asset pack, by the numbers a program names the fonts with (prog/fonts.p).   usage: webadv.py build/assets.bin build/assets_gen.p"""
import re, struct, sys
pack = open(sys.argv[1], 'rb').read()
offs = dict(re.findall(r'const (F_\w+) (\d+)', open(sys.argv[2]).read()))
ids = dict(re.findall(r'const (F_\w+) (\d+)', open('prog/fonts.p').read()))
print('static HADV 8192')
print('fn hadv_init')
print('  t = static HADV')
for name, n in ids.items():
    base = int(offs[name])
    for code in range(144):
        adv = struct.unpack_from('<H', pack, base + code * 16 + 12)[0]
        print('  t.u16[%d] = %d' % (int(n) * 256 + code, adv))
print('endfn')
