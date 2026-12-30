#!/usr/bin/env python3
"""Join the parts of the AArch64 build into one source for pca64 (P-Language compiler/pca64.py).

    tools/a64cat.py part.p ... > out.p

NeOS is one source for both machines. What touches the processor or the PC's own chips has a second version in a
folder named a64 (kernel/a64, boot/a64, svc/a64) or in a file whose name starts with a64_. A function, constant,
static or mmio region defined there takes the place of the one with the same name in the other parts, wherever
that is. So the x86 files stay as they are, and an a64 file holds only what differs.
"""
import sys, os, re

def is_a64(path):
    return '/a64/' in '/' + path or os.path.basename(path).startswith(('a64_', 'kgen_a64'))

def units(path):
    """-> list of (kind, name, text): kind 'fn', 'data' (const/static/mmio) or '' for anything else"""
    out, cur, name = [], None, None
    for line in open(path, encoding='utf-8', errors='replace').read().split('\n'):
        t = line.split(';')[0].replace(',', ' ').split()
        if cur is not None:
            cur.append(line)
            if t and t[0] == 'endfn':
                out.append(('fn', name, '\n'.join(cur))); cur = None
            continue
        if t and t[0] == 'fn' and len(t) > 1:
            cur, name = [line], t[1]
        elif t and t[0] in ('const', 'static', 'mmio') and len(t) > 1:
            out.append(('data', t[1], line))
        else:
            out.append(('', None, line))
    if cur is not None: sys.exit(f"a64cat: {path}: missing endfn in fn {name}")
    return out

def main(paths):
    parts = [(p, units(p)) for p in paths]
    over = {(k, n) for p, us in parts if is_a64(p) for k, n, _ in us if k}
    seen = set()
    w = sys.stdout.write
    for p, us in parts:
        w(f"; ==== {p}\n")
        mine = is_a64(p)
        for k, n, text in us:
            if k and not mine and (k, n) in over:
                continue
            if k and mine:
                if (k, n) in seen: sys.exit(f"a64cat: {n} has two AArch64 versions (the second in {p})")
                seen.add((k, n))
            w(text + '\n')

if __name__ == '__main__':
    main(sys.argv[1:])
