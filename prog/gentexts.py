#!/usr/bin/env python3
"""The strings of one program: its own file, then those of apps/strings.txt. Same output as apps/gentexts.py.
usage: gentexts.py own.txt apps/strings.txt out.p source..."""
import os, re, subprocess, sys, tempfile
own, shared, out, srcs = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
used = {k for s in srcs for k in re.findall(r'\bAT_(\w+)', open(s).read())}
lines = [l for l in open(own, encoding='utf-8').read().splitlines() if l.strip()]
have = {l.split('|')[0] for l in lines}
# all of them, in their order: apps reach a string by counting from another (AT_P_NAME0 + i)
lines += [l for l in open(shared, encoding='utf-8').read().splitlines() if '|' in l and l.split('|')[0] not in have]
t = out + '.txt'
open(t, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
# every string keeps its number, but only the text of the groups its sources name goes in (a group is what stands before the first _ or number,
# and apps count within one): about 50 KB less on the drive for each program
group = lambda k: re.sub(r'\d+$', '', k.split('_')[0])          # DAY0, DAY1 ... are one group too
groups = {group(k) for k in used}
keys = [l.split('|')[0] for l in lines]
skip = {k for k in keys if k not in have and group(k) not in groups}
# a string the sources count from (AT_DAY0 + d) must have its neighbour here too, or the table was split between two groups
for f in srcs:
    for k in re.findall(r'\bAT_(\w+) *\+', open(f).read()):
        # a string that is not in these tables at all belongs to code the program replaces with its own (the Terminal's `look`
        # runs in the desktop): if anything still named it, the compiler would stop
        if k not in keys: continue
        i = keys.index(k) + 1
        assert i < len(keys) and keys[i] not in skip, '%s counts from AT_%s, but %s was left out' % (f, k, keys[i:i + 1])
open(t + '.skip', 'w').write('\n'.join(k for k in keys if k in skip))
subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'apps', 'gentexts.py'), t, out, t + '.skip'], check=True)
