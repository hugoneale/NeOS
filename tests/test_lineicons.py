#!/usr/bin/env python3
"""The line icons (tools/lineicons.py): every one the desktop asks for by number is drawn, whole and with soft edges, at every size
the desktop has a font for. Needs no build. Run: python3 tests/test_lineicons.py"""
import os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import lineicons as L
fails = 0
def check(name, cond):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name)
    fails += not cond

used = {}
for f in subprocess.run(['git', 'ls-files', '*.p'], cwd=ROOT, capture_output=True, text=True).stdout.split() or \
        [os.path.join(d, f) for d in ('apps', 'shell', 'install', 'prog') for f in os.listdir(os.path.join(ROOT, d)) if f.endswith('.p')]:
    for g in re.findall(r'(?<![\w.])ic\((\d+),', open(os.path.join(ROOT, f), errors='ignore').read()):
        used.setdefault(int(g), f)
missing = {g: f for g, f in used.items() if g not in L.ICONS}
check(f'the {len(used)} icons asked for by number are all drawn {missing or ""}', len(used) > 15 and not missing)
src = open(os.path.join(ROOT, 'shell/icons.p')).read()
check('the desktop and the drawings have the same sizes', sorted(int(s) for s in re.findall(r'ret F_IC(\d+) << 8 \| \1\n', src)) == L.SIZES)
cut, hard = [], []
for s in L.SIZES:
    for g, body in L.ICONS.items():
        m = L.mask(body, s)
        # a stroke may touch the edge of its square but not be cut off by it
        if max(m[0].max(), m[-1].max(), m[:, 0].max(), m[:, -1].max()) > 200: cut.append((g, s))
        # 58 and 83, the line and the plus, are straight strokes that fill whole pixels: only their round ends are soft
        if s >= 20 and g not in (58, 83) and len(set(m[(m > 0) & (m < 250)].tolist())) < 4: hard.append((g, s))
check(f'none is cut off at its edge {cut or ""}', not cut)
check(f'curves and corners have soft edges {hard or ""}', not hard)
print('line icons: all passed' if not fails else f'line icons: {fails} failed')
sys.exit(1 if fails else 0)
