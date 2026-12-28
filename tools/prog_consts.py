#!/usr/bin/env python3
"""The desktop's constants a program is built with: every `const` line of the files named, in order. A file given as `file:REGEX` gives
only the names that match.   usage: prog_consts.py file... > consts.p"""
import re, sys
for a in sys.argv[1:]:
    f, _, rx = a.partition(':')
    for l in open(f):
        m = re.match(r'const\s+(\w+)\s+\S+', l)
        if m and (not rx or re.fullmatch(rx, m[1])): print(m[0])
