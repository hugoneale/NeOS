#!/usr/bin/env python3
"""The console lines a service says, as functions: pr_<NAME> puts the text of that name from the kernel's string tables
(kernel/strings_*.txt) on the service's console line, letter by letter with its own `putc`.   usage: gen_text.py NAME ..."""
import glob, os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
text = {}
for f in sorted(glob.glob(os.path.join(root, 'kernel', 'strings_*.txt'))):
    for l in open(f):
        l = l.rstrip('\n')
        if '|' in l and l[0] != '#': k, v = l.split('|', 1); text[k] = v
o = []
for name in sys.argv[1:]:
    o.append('fn pr_%s' % name)
    o += ['  call putc %d' % c for c in text[name].encode()]
    o.append('endfn')
print('\n'.join(o))
