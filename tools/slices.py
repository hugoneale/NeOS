#!/usr/bin/env python3
"""The Terminal's commands (apps/neosh.p, apps/cm_*.p) hand pieces of a buffer on inside a call: out(slice(b, 0, n)). `p op` lowers that
to `_t0 = call slice b 0 n`, as if slice were a function, and gives the piece a name that also holds numbers. This makes it the
instruction it is, under a name of its own: _b0. And a text given to a name (t = "...") is taken by that name itself.  slices.py < lowered.p > core.p"""
import re, sys
live, text = {}, {}
for l in sys.stdin:
    if l.startswith('fn '): live = {}
    m = re.match(r'(\s*)(\w+) = (.*)\n?$', l)
    if m:
        pad, to, rest = m.groups()
        rest = re.sub(r'\b_t\d+\b', lambda x: live.get(x[0], x[0]), rest)
        live.pop(to, None)
        if re.fullmatch(r'_q\d+', to): text[to] = rest
        if rest in text: rest = text[rest]
        if rest.startswith('call slice '):
            rest = rest[5:]
            if re.fullmatch(r'_t\d+', to): live[to] = '_b' + to[2:]; to = live[to]
        l = '%s%s = %s\n' % (pad, to, rest)
    else:
        l = re.sub(r'\b_t\d+\b', lambda x: live.get(x[0], x[0]), l)
    sys.stdout.write(l)
