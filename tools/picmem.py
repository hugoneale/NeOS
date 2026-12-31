#!/usr/bin/env python3
"""The NeOS image takes the memory of the sheet of pictures when a picture is first shown (shell/picmem.p) instead of at every start.
usage: picmem.py os-all.p    changes the joined source in place: VIMG becomes a place at a fixed address, pix_room asks for its memory"""
import re, sys
src = open(sys.argv[1]).read()
VA = '0x4200000000'
size = re.search(r'^static VIMG (\d+)$', src, re.M); assert size and int(size[1]) == 2048 * 4096, 'VIMG and PIC_FR in shell/picmem.p'
src = src.replace(size[0], 'mmio VIMG %s %s' % (VA, size[1]), 1)
lines = src.split('\n')
# every function: its first line and the names in it
fns, cur = {}, None
for i, l in enumerate(lines):
    m = re.match(r'fn\s+([\w.]+)', l)
    if m and cur is None: cur = m[1]; fns[cur] = [i, None]
    if cur and l.strip().endswith('endfn'): fns[cur][1] = i; cur = None
a, b = fns['pix_room']
lines[a:b + 1] = ['fn pix_room -> i64', '  r = call pic_mem\n  ret r'] + [''] * (b - a - 2) + ['endfn']      # as many lines as before
hw = {'pix_room'}
for n, (a, b) in fns.items():
    for i in range(a, b + 1):
        if 'static VIMG' in lines[i]: lines[i] = lines[i].replace('static VIMG', 'mmio VIMG'); hw.add(n)
# only a function marked !hw may touch such a place, or call one that does: the mark goes up through the callers
callers = {}
for n, (a, b) in fns.items():
    for l in lines[a + 1:b]:
        for c in re.findall(r'\bcall\s+([\w.]+)', l.split(';', 1)[0]): callers.setdefault(c, set()).add(n)
todo = list(hw)
while todo:
    for c in callers.get(todo.pop(), ()):
        if c not in hw: hw.add(c); todo.append(c)
for n in hw:
    i = fns[n][0]; h = lines[i].split(';', 1)[0].rstrip()
    if '!' not in h: lines[i] = h + ' !hw'
    elif '!hw' not in h: lines[i] = h + ',hw'
src = '\n'.join(lines)
assert 'static VIMG' not in src and 'call pic_mem' in src
open(sys.argv[1], 'w').write(src)
