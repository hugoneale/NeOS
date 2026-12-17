#!/usr/bin/env python3
"""Name the function that contains an address of a bare image: fnat.py image.bin shaken.p addr [addr...]
(functions are emitted in source order, each starting with push rbp; mov rbp,rsp)"""
import re, sys
img = open(sys.argv[1], 'rb').read()
names = [m.group(2) for m in re.finditer(r'^(fn|isr|esr)\s+([\w.]+)', open(sys.argv[2]).read(), re.M)]
starts = [m.start() for m in re.finditer(b'\x55\x48\x89\xe5', img)]
print(len(starts), 'prologues,', len(names), 'functions')
for a in sys.argv[3:]:
    off = int(a, 16) - 0x100000
    i = max(j for j, s in enumerate(starts) if s <= off)
    print(a, 'prologue#', i, 'name guess', names[i] if i < len(names) else '?', '(+%d)' % (off - starts[i]))
