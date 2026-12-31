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
# linear light of each 8-bit step of sRGB, 65535 is full: what apps/gene.p works its colours out in
lin = [round(65535 * (c / 255 / 12.92 if c <= 10 else ((c / 255 + 0.055) / 1.055) ** 2.4)) for c in range(256)]
o += ['fn gn_lin_fill t:buf'] + ['  st64 t %d %d' % (i, v) for i, v in enumerate(lin)] + ['endfn']
# the words of apps/lookwords.txt, known by a number worked out from their letters (gn_hash)
def wh(w):
    h = 7
    for ch in w.encode(): h = (h * 131 + ch) & 0xffffffff
    return h
CLS = {'trigger': 1, 'skip': 4, 'more': 2, 'less': 3, 'random': 5, 'part': 6}
words = {}
def add(w, cls, ops):
    h = wh(w)
    assert h not in words or words[h][0] == w, 'two words with one number: %s, %s' % (w, words.get(h))
    words[h] = (w, cls, ops)
for l in open('apps/lookwords.txt').read().splitlines():
    l = l.strip()
    if not l or l[0] == '#': continue
    if l[0] == '@':
        k, *ws = l[1:].split()
        for w in ws:
            w, _, v = w.partition(':')
            add(w.replace('_', ' '), CLS[k], [int(v)] if v else [])
        continue
    w, ops = [x.strip() for x in l.split('|')]
    enc = []
    for a in ops.split():
        for mode, ch in ((1, '='), (2, '+'), (2, '-')):
            if ch in a:
                n, v = a.split(ch); v = int(v) * (-1 if ch == '-' else 1)
                lo, hi = int(tok[names.index(n)][1], 0), int(tok[names.index(n)][2], 0)
                assert mode == 2 or lo <= v <= hi, l
                enc.append(names.index(n) << 20 | mode << 16 | (v + 32768)); break
        else: raise SystemExit('lookwords.txt: ' + l)
    add(' '.join(w.split()), 0, enc)
o += ['const GN_H_BACK %d' % wh('back'), 'const GN_H_REVERT %d' % wh('revert')]
ws = list(words.items())
o += ['fn gn_word h:i64 -> i64'] + sum((['  if eq h %d' % h, '    ret %d' % (i + 1), '  end'] for i, (h, _) in enumerate(ws)), []) + ['  ret 0', 'endfn']
o += ['fn gn_cls w:i64 -> i64'] + sum((['  if eq w %d' % (i + 1), '    ret %d' % v[1], '  end'] for i, (h, v) in enumerate(ws) if v[1]), []) + ['  ret 0', 'endfn']
o += ['fn gn_op w:i64 j:i64 -> i64']
for i, (h, v) in enumerate(ws):
    if not v[2]: continue
    o.append('  if eq w %d' % (i + 1))
    for j, e in enumerate(v[2]): o += ['    if eq j %d' % j, '      ret %d' % e, '    end']
    o += ['    ret 0', '  end']
o += ['  ret 0', 'endfn']
open('build/lookgen.p', 'w').write('\n'.join(o) + '\n')
open('build/looktexts.txt', 'w').write(''.join('LK_T%d|%s\n' % (i, n) for i, n in enumerate(names)) + ''.join('LK_W%d|%s\nLK_NM%d|%s\n' % (i, l[1], i, l[0]) for i, l in enumerate(looks)))
