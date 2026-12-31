#!/usr/bin/env python3
"""The buffers named in kernel/LATE are taken from the frame allocator at start-up, not carried by the image (kernel/late.p says why).
usage: latemem.py os-all.p [kernel/LATE]    changes the joined source of the full image in place and prints what it moved

    NAME when asked        in the list: no late_take for it, and `const LATE_NAME k`, `const LATE_NAME_BYTES n` at ; LATE_CONSTS
    static NAME bytes      is taken out
    b = static NAME        becomes  _lq = static LATE / _la = ld64 _lq k / b = phys _la bytes
    ; LATE_LIST            becomes  one `call late_take k bytes` for each buffer
and every function that now touches memory by its address, with all of its callers, carries the mark !hw."""
import os, re, sys
path = sys.argv[1]
rows = [l.split('#')[0].split() for l in open(sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'kernel', 'LATE'))]
rows = [r for r in rows if r]
assert all(r[1:] in ([], ['when', 'asked']) for r in rows), 'kernel/LATE: a line is NAME, or NAME when asked'
names = [r[0] for r in rows]
# a buffer `when asked` is not taken at start-up: its owner asks for it (late_try) and gives it back (late_give)
asked = {r[0] for r in rows if len(r) > 1}
assert len(names) == len(set(names)), 'kernel/LATE names a buffer twice'
lines = open(path).read().split('\n')
src = '\n'.join(lines)
cap = int(re.search(r'^const LATE_MAX (\d+)$', src, re.M)[1])
assert len(names) <= cap, 'kernel/LATE has more buffers than LATE_MAX in kernel/late.p'
size, slot = {}, {n: k for k, n in enumerate(names)}
for i, l in enumerate(lines):
    m = re.match(r'static (\w+) (\d+)\s*$', l)
    if m and m[1] in slot:
        assert m[1] not in size, 'static %s is declared twice' % m[1]
        size[m[1]] = int(m[2]); lines[i] = '; static %s %s: taken at start-up (kernel/late.p)' % (m[1], m[2])
missing = [n for n in names if n not in size]
assert not missing, 'kernel/LATE names buffers this image does not have: %s' % ' '.join(missing)
# every function: where it begins and ends
fns, cur = {}, None
for i, l in enumerate(lines):
    m = re.match(r'fn\s+([\w.]+)', l)
    if m and cur is None: cur = m[1]; fns[cur] = [i, None]
    if cur and l.strip() == 'endfn': fns[cur][1] = i; cur = None
use = re.compile(r'^(\s*)(\w+) = static (\w+)\s*$')
hw, out_of = set(), {}
for n, (a, b) in fns.items():
    for i in range(a + 1, b):
        m = use.match(lines[i])
        if m and m[3] in slot:
            ind, var, name = m[1], m[2], m[3]
            lines[i] = '%s_lq = static LATE\n%s_la = ld64 _lq %d\n%s%s = phys _la %d' % (ind, ind, slot[name], ind, var, size[name])
            hw.add(n); out_of[name] = out_of.get(name, 0) + 1
a, b = fns['late_init']
mark = [i for i in range(a, b) if lines[i].strip() == '; LATE_LIST']
assert len(mark) == 1, 'kernel/late.p: the line ; LATE_LIST in late_init'
lines[mark[0]] = '\n'.join('  call late_take %d %d' % (slot[n], size[n]) for n in names if n not in asked)
mark = [i for i, l in enumerate(lines) if l.strip() == '; LATE_CONSTS']
assert len(mark) == 1, 'kernel/late.p: the line ; LATE_CONSTS'
lines[mark[0]] = '\n'.join('const LATE_%s %d\nconst LATE_%s_BYTES %d' % (n, slot[n], n, size[n]) for n in names if n in asked)
left = [l for l in lines if re.search(r'\bstatic (%s)\b' % '|'.join(names), l.split(';', 1)[0])]
assert not left, 'a use of a late buffer in a form this tool does not know: %r' % left[:3]
unused = [n for n in names if n not in out_of]
assert not unused, 'kernel/LATE names buffers nothing uses: %s' % ' '.join(unused)
# only a function marked !hw may use `phys`, or call one that does: the mark goes up through the callers
callers = {}
for n, (a, b) in fns.items():
    for l in lines[a + 1:b]:
        for c in re.findall(r'\bcall\s+([\w.]+)', l.split(';', 1)[0]): callers.setdefault(c, set()).add(n)
todo = list(hw)
while todo:
    for c in callers.get(todo.pop(), ()):
        if c not in hw: hw.add(c); todo.append(c)
marked = 0
for n in hw:
    i = fns[n][0]; h = lines[i].split(';', 1)[0].rstrip()
    if '!' not in h: lines[i] = h + ' !hw'; marked += 1
    elif not re.search(r'[!,]hw\b', h): lines[i] = h + ',hw'; marked += 1
open(path, 'w').write('\n'.join(lines))
total = sum(size.values())
print('latemem: %d buffers, %.1f MiB out of the image (%d uses, %d functions newly marked !hw)' % (len(names), total / 1048576, sum(out_of.values()), marked))
