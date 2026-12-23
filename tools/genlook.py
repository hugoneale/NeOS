#!/usr/bin/env python3
"""apps/look.txt -> build/lookgen.p (token numbers, limits, named looks) and build/looktexts.txt (their names, for apps/gentexts.py)"""
import sys
tok, looks = [], []
for l in open('apps/look.txt').read().splitlines():
    if not l.strip() or l[0] == '#': continue
    if l[0] == '=': looks.append([x.strip() for x in l[1:].split('|')])
    else: tok.append(l.split('|'))
names = [t[0] for t in tok]
o = ['const LK_%s %d' % (n.upper(), i) for i, n in enumerate(names)] + ['const LK_N %d' % len(tok), 'const LK_LOOKS %d' % len(looks)]
def table(fn, vals, extra=''):
    o.append('fn %s k:i64 -> i64' % fn)
    for i, v in enumerate(vals): o.extend(['  if eq k %d' % i, '    ret %s' % v, '  end'])
    o.extend(['  ret 0', 'endfn'])
table('lk_min', [t[1] for t in tok]); table('lk_max', [t[2] for t in tok]); table('lk_kind', [int(t[3] == 'c') for t in tok])
# token k of look i, or -2 when that look leaves it alone
o.append('fn lk_look i:i64 k:i64 -> i64')
for i, (name, word, vals) in enumerate(looks):
    o.append('  if eq i %d' % i)
    for a in vals.split():
        n, v = a.split('='); o.extend(['    if eq k %d' % names.index(n), '      ret %s' % v, '    end'])
    o.append('  end')
o.extend(['  ret -2', 'endfn'])
open('build/lookgen.p', 'w').write('\n'.join(o) + '\n')
open('build/looktexts.txt', 'w').write(''.join('LK_T%d|%s\n' % (i, n) for i, n in enumerate(names)) + ''.join('LK_W%d|%s\nLK_NM%d|%s\n' % (i, l[1], i, l[0]) for i, l in enumerate(looks)))
