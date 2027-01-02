#!/usr/bin/env python3
"""The console lines a service says, as functions: pr_<NAME> puts the text of that name from the kernel's string tables
(kernel/strings_*.txt) on the service's console line, letter by letter with its own `putc`.   usage: gen_text.py [--words] NAME ..."""
import glob, os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
text = {}
for f in sorted(glob.glob(os.path.join(root, 'kernel', 'strings_*.txt'))):
    for l in open(f):
        l = l.rstrip('\n')
        if '|' in l and l[0] != '#': k, v = l.split('|', 1); text[k] = v
o = []
# --words: eight letters to a call of putw, which the service has once; a `putc` for each letter is compiled in place and costs
# some sixty bytes a letter
words = '--words' in sys.argv
for name in [a for a in sys.argv[1:] if a != '--words']:
    o.append('fn pr_%s' % name)
    b = text[name].encode()
    if words:
        o += ['  call putw 0x%x' % int.from_bytes(b[i:i+8], 'little') for i in range(0, len(b), 8)]
    else:
        o += ['  call putc %d' % c for c in b]
    o.append('endfn')
print('\n'.join(o))
