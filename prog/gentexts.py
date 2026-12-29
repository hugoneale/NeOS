#!/usr/bin/env python3
"""The strings of one program: its own file, then those of apps/strings.txt. Same output as apps/gentexts.py.
usage: gentexts.py own.txt apps/strings.txt out.p source..."""
import os, re, subprocess, sys, tempfile
own, shared, out, srcs = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
used = {k for s in srcs for k in re.findall(r'\bAT_(\w+)', open(s).read())}
lines = [l for l in open(own, encoding='utf-8').read().splitlines() if l.strip()]
few = lines[0].startswith('#')          # a program that says so takes only the strings its sources name: 80 KB less
lines = lines[few:]
have = {l.split('|')[0] for l in lines}
# all of them, in their order: apps reach a string by counting from another (AT_P_NAME0 + i)
lines += [l for l in open(shared, encoding='utf-8').read().splitlines() if '|' in l and l.split('|')[0] not in have and (not few or l.split('|')[0] in used)]
t = out + '.txt'
open(t, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'apps', 'gentexts.py'), t, out], check=True)
