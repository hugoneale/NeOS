#!/usr/bin/env python3
"""Tree-shake a concatenated P-Type source: keep only functions reachable from `main` (and interrupt/exception
handlers, which the IDT reaches by address). The bare-metal image has a hard cap of about 1 MiB of code (pc error 94);
the combined kernel + desktop + apps + VEGA image only fits once the test code and unused helpers are left out.
usage: shake.py in.p out.p [--stub fn=value ...] [--keep fn ...]
--keep names a function that is reached without being called by name (the AArch64 exception handler, which the compiler's entry
code calls); it stays, with all it reaches, when it exists.
--stub replaces a function body by `ret value`: the NeOS image stubs the USB Wi-Fi hooks of the NIC layer, which would pull
WPA2, AES and the TLS tables (about 70 KB of code) into an image that does not use them.
"""
import re, sys
args = sys.argv[1:]
stubs = {}
while '--stub' in args:
    i = args.index('--stub'); k, v = args[i + 1].split('='); stubs[k] = v; del args[i:i + 2]
keeps = set()
while '--keep' in args:
    i = args.index('--keep'); keeps.add(args[i + 1]); del args[i:i + 2]
src = open(args[0]).read().split('\n')
units, cur, name = [], None, None
hdr = re.compile(r'^(fn|isr|esr)\s+([A-Za-z_][\w.]*)')
for ln in src:
    m = hdr.match(ln)
    if m and cur is None:
        cur = [ln]; name = (m.group(1), m.group(2))
        if ln.rstrip().endswith('endfn'): units.append((name, cur)); cur = None
        continue
    if cur is not None:
        cur.append(ln)
        if ln.strip() == 'endfn':
            units.append((name, cur)); cur = None
    else:
        units.append((None, [ln]))
fns = {u[0][1]: u for u in units if u[0]}
tok = re.compile(r'[A-Za-z_][\w.]*')
for n, v in stubs.items():
    u = fns[n]; u[1][1:] = ['  ret ' + v, 'endfn']
keep, todo = set(), [n for (k, n) in (u[0] for u in units if u[0]) if n == 'main' or n in keeps or k in ('isr', 'esr')]
while todo:
    n = todo.pop()
    if n in keep: continue
    keep.add(n)
    for ln in fns[n][1][1:]:
        ln = ln.split(';', 1)[0]
        for t in tok.findall(ln):
            if t in fns and t not in keep: todo.append(t)
# statics and constants only dropped code names go too: the compiler holds 512 statics. The first static stays, the RAM disk lies there
used = {t for (n, ls) in units if n and n[1] in keep for l in ls for t in tok.findall(l.split(';', 1)[0])}
dec = re.compile(r'^(static|const|mmio)\s+([A-Za-z_][\w.]*)(.*)')
decs = [dec.match(ls[0].split(';', 1)[0]) for n, ls in units if not n]
for m in reversed([m for m in decs if m]):
    if m[2] in used: used |= set(tok.findall(m[3]))
first = next((m[2] for m in decs if m and m[1] == 'static'), None)
out, dropped = [], 0
for name, lines in units:
    if name and name[1] not in keep: dropped += 1; continue
    m = None if name else dec.match(lines[0])
    if m and m[2] not in used and m[2] != first: continue
    out.extend(lines)
open(args[1], 'w').write('\n'.join(out))
sys.stderr.write(f"shake: kept {len(keep)} functions, dropped {dropped}\n")
