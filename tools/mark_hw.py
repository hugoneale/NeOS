#!/usr/bin/env python3
"""Give every function of a file that reaches one marked !hw the !hw mark (core P-Type). Backup's engine (shell/backup.p) is one
source for the simulator and the tests' Linux program, where it touches no hardware, and for the NeOS image, where what it asks
for its drive, its thread and the user's files does: so the mark cannot stand in the source.
usage: mark_hw.py in.p out.p other.p...     the others are only read, for the names of their functions that have the mark"""
import re, sys
hw = set()
for p in sys.argv[3:]:
    for l in open(p, errors='replace'):
        m = re.match(r'fn\s+([\w.]+)', l)
        if m and re.search(r'\s!hw\b', l.split(';')[0]): hw.add(m[1])
L = open(sys.argv[1]).read().split('\n')
fn, body, head = None, {}, {}
for i, l in enumerate(L):
    m = re.match(r'fn\s+([\w.]+)', l)
    if m:
        fn = m[1]; head[fn] = i; body[fn] = []
        if re.search(r'\s!hw\b', l.split(';')[0]): hw.add(fn)
    elif l.strip() == 'endfn': fn = None
    elif fn: body[fn].append(l.split(';')[0])
calls = {f: {m for x in b for m in re.findall(r'\b(?:call|fnaddr)\s+([\w.]+)', x)} for f, b in body.items()}
while True:
    n = {f for f in body if f not in hw and calls[f] & hw}
    if not n: break
    hw |= n
for f in body:
    if f in hw and not re.search(r'\s!hw\b', L[head[f]].split(';')[0]): L[head[f]] += ' !hw'
open(sys.argv[2], 'w').write('\n'.join(L))
