#!/usr/bin/env python3
"""Generates build/instgen.p for the NeOS installer: its screens (pc has no string literals), the FAT16 names, the
volume pattern head, and the PS/2 set-1 scan code to ASCII table."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
STRINGS = [l.rstrip('\n') for l in open(os.path.join(HERE, 'strings.txt')) if '|' in l]
def pack(b):
    return [int.from_bytes(b[i:i+8].ljust(8, b'\0'), 'little') for i in range(0, len(b), 8)]
def font(o):
    """the letters 32 to 126 for the firmware's picture: 12 x 24 points, two to a byte (left one low), 144 bytes each"""
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype('/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Regular.ttf', 20)
    o.append('static FONT %d' % (95 * 144))
    for g in range(95):
        im = Image.new('L', (12, 24)); ImageDraw.Draw(im).text((0, 18), chr(32 + g), font=f, fill=255, anchor='ls')
        px = [v // 17 for v in im.tobytes()]
        o.append('fn font_%d !hw\n  f = static FONT' % g)
        for i, w in enumerate(pack(bytes(px[k] | px[k + 1] << 4 for k in range(0, 288, 2)))):
            if w: o.append('  st64 f %d 0x%x' % (g * 18 + i, w))
        o.append('endfn')
    o.append('fn font_init !hw\n%sendfn' % ''.join('  call font_%d\n' % g for g in range(95)))
def main():
    o = []
    for line in STRINGS:
        name, s = line.split('|', 1)
        b = s.encode()
        assert len(b) <= 500, name
        o.append('fn is_%s !hw' % name)
        o.append('  t = static ITXT')
        for i, w in enumerate(pack(b)):
            o.append('  st64 t %d 0x%x' % (i, w))
        o.append('  call cputs t %d' % len(b))
        o.append('endfn\n')
    # FAT16 8.3 names: 8 bytes in one word, the 3-byte extension in another
    for nm, base, ext in [('BOOT', b'BOOT', b''), ('GRUB', b'GRUB', b''), ('NEOSSIG', b'NEOSBI~1', b'SIG'), ('NEOSBIN', b'NEOS', b'BIN'),
                          ('NEOSCER', b'NEOS', b'CER'), ('NEOSB', b'NEOS-B', b'BIN'), ('NEOSBSIG', b'NEOS-B~1', b'SIG'), ('NEOSENV', b'NEOS', b'ENV'),
                          ('EFI', b'EFI', b''), ('BOOTX64', b'BOOTX64', b'EFI'),
                          ('DOT', b'.', b''), ('DOTDOT', b'..', b'')]:
        o.append('const NM_%s0 0x%x' % (nm, int.from_bytes(base.ljust(8, b' '), 'little')))
        o.append('const NM_%s1 0x%x' % (nm, int.from_bytes(ext.ljust(3, b' '), 'little')))
    o.append('fn fat_names b:buf !hw')
    def put(off, bs):
        for i, c in enumerate(bs): o.append('  st8 b %d %d' % (off + i, c))
    put(3, b'NEOSINST'); put(43, b'NEOS BOOT  '); put(54, b'FAT16   ')
    o.append('endfn\n')
    # a signature's name has two dots, which only long-name entries can say: they stand in front of the short one, last part first,
    # bound to it by a checksum, 13 letters to an entry
    def lfn(short, name):
        ck = 0
        for ch in short: ck = ((ck >> 1) | (ck << 7 & 0x80)) + ch & 0xff
        u = name.encode('utf-16-le') + b'\0\0'; n = -(-len(u) // 26); u = u.ljust(n * 26, b'\xff'); out = []
        for k in range(n - 1, -1, -1):
            nm = u[k * 26:k * 26 + 26]
            out.append(bytes([k + 1 | (0x40 if k == n - 1 else 0)]) + nm[:10] + bytes([0x0f, 0, ck]) + nm[10:22] + b'\0\0' + nm[22:26])
        return out
    for fn, e in [('fat_lfn_a', lfn(b'NEOSBI~1SIG', 'neos.bin.sig')[0])] + list(zip(('fat_lfn_b', 'fat_lfn_b2'), lfn(b'NEOS-B~1SIG', 'neos-b.bin.sig'))):
        assert len(e) == 32
        o.append('fn %s b:buf off:i64 !hw' % fn)
        for i, c in enumerate(e):
            if c: o.append('  x = add off %d' % i); o.append('  st8 b x %d' % c)
        o.append('endfn\n')
    o.append('fn gpt_name b:buf off:i64 i:i64 !hw')
    for i, nm in enumerate((b'NeOS start', b'NeOS', b'BIOS boot')):
        o.append('  if eq i %d' % i)
        for k, c in enumerate(nm): o.append('    x = add off %d' % (2 * k)); o.append('    st8 b x %d' % c)
        o.append('  end')
    o.append('endfn\n')
    o.append('fn pat_head b:buf off:i64 !hw')
    for i, c in enumerate(b'NEOS-VOL sector '):
        o.append('  x = add off %d' % i); o.append('  st8 b x %d' % c)
    o.append('endfn\n')
    # PS/2 set 1 make code -> ASCII
    n = {0x02:'1!',0x03:'2@',0x04:'3#',0x05:'4$',0x06:'5%',0x07:'6^',0x08:'7&',0x09:'8*',0x0a:'9(',0x0b:'0)',0x0c:'-_',0x0d:'=+',
         0x10:'qQ',0x11:'wW',0x12:'eE',0x13:'rR',0x14:'tT',0x15:'yY',0x16:'uU',0x17:'iI',0x18:'oO',0x19:'pP',0x1a:'[{',0x1b:']}',
         0x1e:'aA',0x1f:'sS',0x20:'dD',0x21:'fF',0x22:'gG',0x23:'hH',0x24:'jJ',0x25:'kK',0x26:'lL',0x27:';:',0x28:"'" + '"',0x29:'`~',
         0x2b:'\\|',0x2c:'zZ',0x2d:'xX',0x2e:'cC',0x2f:'vV',0x30:'bB',0x31:'nN',0x32:'mM',0x33:',<',0x34:'.>',0x35:'/?',0x39:'  ',
         0x1c:'\r\r',0x0e:'\b\b',0x01:'\x1b\x1b'}
    o.append('fn scan_char sc:i64 sh:i64 -> i64 !hw')
    for sc, ch in sorted(n.items()):
        o.append('  if eq sc %d' % sc)
        o.append('    if eq sh 0\n      ret %d\n    end\n    ret %d' % (ord(ch[0]), ord(ch[1])))
        o.append('  end')
    o.append('  ret 0\nendfn\n')
    font(o)
    sys.stdout.write('\n'.join(o) + '\n')
main()
