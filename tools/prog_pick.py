#!/usr/bin/env python3
"""A program outside the kernel is built from the desktop's own app sources with a few functions replaced (prog/sdk.p, prog/<name>.p).
Of several definitions of one function, constant or static this keeps the last, which is how the replacing is done.   usage: prog_pick.py in.p out.p"""
import re, sys
L = open(sys.argv[1]).read().split('\n')
units, cur = [], None
for l in L:
    m = re.match(r'fn\s+([\w.]+)', l)
    if m and cur is None:
        cur = [('fn', m[1]), [l]]
        if l.rstrip().endswith('endfn'): units.append(cur); cur = None
        continue
    if cur is not None:
        cur[1].append(l)
        if l.strip() == 'endfn': units.append(cur); cur = None
        continue
    m = re.match(r'(const|static)\s+(\w+)\s', l)
    units.append([('name', m[2]) if m else None, [l]])
last = {u[0]: i for i, u in enumerate(units) if u[0]}
open(sys.argv[2], 'w').write('\n'.join(l for i, u in enumerate(units) if not u[0] or last[u[0]] == i for l in u[1]))
