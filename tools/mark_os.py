#!/usr/bin/env python3
"""Give every function that reaches a `syscall` the !os mark (core P-Type). App sources are shared with the shell, where the same calls
are plain functions, so the mark cannot stand in the source.   usage: mark_os.py in.p out.p"""
import re, sys
L = open(sys.argv[1]).read().split('\n')
fn, body, head = None, {}, {}
for i, l in enumerate(L):
    m = re.match(r'fn\s+([\w.]+)', l)
    if m: fn = m[1]; head[fn] = i; body[fn] = []
    elif l.strip() == 'endfn': fn = None
    elif fn: body[fn].append(l.split(';')[0])
os = {f for f, b in body.items() if any(re.search(r'\bsyscall\b', x) for x in b)}
calls = {f: {m for x in b for m in re.findall(r'\bcall\s+([\w.]+)', x)} for f, b in body.items()}
while True:
    n = {f for f in body if f not in os and calls[f] & os}
    if not n: break
    os |= n
for f in os:
    if '!os' not in L[head[f]]: L[head[f]] += ' !os'
open(sys.argv[2], 'w').write('\n'.join(L))
