#!/usr/bin/env python3
"""P-Type Studio's facts for NeOS (apps/studio.p).
  genstudio.py refresh     ask the P-Type next door (`p studio facts`, `p studio fn`) and write apps/studio.txt
  genstudio.py OUT.p       apps/studio.txt -> `studio_data`, which writes it, packed, into STUZ
apps/studio.txt is kept in the repository, so NeOS builds with any P-Type. One record a line, fields split by |, the first field its kind:
  V version, commit, date, bytes of pc | F sister, name, colour, purpose | P part, title, what it does, lines, protected, functions
  G part number, function, size | S date, commit, reference and pc against C in thousandths | K program, then tenths of ms: C, reference, pc
  C change, title, kind, state, why, what | B program, compiler, then tenths of ms: C, before, after | H check, state, result | T also tried, result
  X kept, experiment, result, area | N file, function, bytes, bytes never reached | W, I line, text (written, after the optimiser)
  M line, offset, never reached, text (machine code)"""
import json, os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, 'apps', 'studio.txt')
CAP, PACKED = 32768, 16384         # STUB and STUZ in apps/studio.p
EXTRA = '•·↑↓—…▶✓○●→»×÷−←'         # apps/gentexts.py
SHOWN = ['fib', 'fnv', 'fill', 'fill64', 'sieve', 'matmul', 'rec', 'get', 'qsort']
FILE = 'examples/bench3.p'
TITLES = dict(hash='Hashing', fib='Recursion', sieve='Sieve', sha='SHA-256', qsort='Sorting', matmul='Matrix')


def refresh():
    pl = os.environ.get('PTYPE', os.path.join(ROOT, '..', 'P-Language'))
    ask = lambda *a: json.loads(subprocess.run([sys.executable, os.path.join(pl, 'bin', 'p'), 'studio', *a], capture_output=True, check=True).stdout)
    d, o = ask('facts'), []
    def rec(*f):
        t = [str(int(x) if isinstance(x, bool) else x).replace('|', '/').replace('\n', ' ') for x in f]
        o.append('|'.join(t))
    rec('V', d['version'], d['commit'], d['date'], d['seed_bytes'])
    for f in d['family']: rec('F', f['id'], f['name'].replace(' P-Type', ''), f['colour'].lstrip('#'), f['purpose'])
    parts = [p for p in d['parts'] if p['id'] in ('lower', 'verify', 'optimise', 'x86_64', 'aarch64', 'riscv64')]
    pc = [f for f in d['functions'] if f['file'] == 'selfhost/pc.p']
    lines = next(p['lines'] for p in d['programs'] if p['file'] == 'selfhost/pc.p')
    big = []
    for i, p in enumerate(parts):
        fs = [f for x in p['files'] for f in x['functions']]
        rec('P', p['id'], p['title'], p['does'], p['lines'], p['protected'], len(fs))
        big += [(i, f['name'], f['lines']) for f in sorted(fs, key=lambda f: -f['lines'])[:6]]
    rec('P', 'pc', 'pc.p', 'The compiler NeOS is built with. It is written in P-Type and compiles itself.', lines, False, len(pc))
    big += [(len(parts), f['name'], f['lines']) for f in sorted(pc, key=lambda f: -f['lines'])[:6]]
    rec('P', 'neos', 'NeOS', 'The kernel, the drivers, the desktop and its programs. This window is one of them.', 0, False, 0)
    for g in big: rec('G', *g)
    for s in d['scores'][-8:]: rec('S', s['date'], s['commit'], round(s['gap_ref'] * 1000), round(s['gap_pc'] * 1000))
    for k, v in d['scores'][-1]['ms'].items(): rec('K', TITLES[k], *(round(v[w] * 10) for w in ('C', 'ref', 'pc')))
    for c in d['changes'][-1:]:
        rec('C', c['id'], c['title'], c['kind'], c['state'], c['why'], c['what'])
        for k in (c['proof'] or {}).get('checks', []):
            rec('H', k['title'], k['state'], k['line'])
            for r in k['details'].get('rows', []):
                if not r['same_code']: rec('B', TITLES[r['kernel']], r['compiler'], *(round(r[w] * 10) for w in ('C', 'before', 'after')))
        for t in c['tried']: rec('T', t['what'], t['result'])
    for x in d['experiments'][::-1]: rec('X', x['kept'], x['what'], x['result'], x['area'])
    src = open(os.path.join(pl, FILE), encoding='utf-8').read().split('\n')
    for n in SHOWN:
        f = next(f for f in d['functions'] if f['file'] == FILE and f['name'] == n); e = ask('fn', FILE, n)
        rec('N', FILE, n, e['bytes'], sum(b - a for a, b in e['dead']))
        for i in range(f['line'], f['line'] + f['lines']): rec('W', i, src[i - 1].split(';')[0].rstrip())
        for s in e['steps']: rec('I', s['line'] or 0, s['text'])
        for m in e['machine']: rec('M', m['line'] or 0, '%x' % m['at'], bool(m.get('dead')), m['text'])
    text = '\n'.join(o) + '\n'
    encode(text)
    open(DATA, 'w', encoding='utf-8').write(text); print(f'apps/studio.txt: {len(text):,} bytes from P-Type {d["commit"]}')


def encode(t):
    bad = {c for c in t if not (c == '\n' or 32 <= ord(c) < 127 or c in EXTRA)}
    assert not bad, f'no glyph for {bad}'
    b = bytes(128 + EXTRA.index(c) if c in EXTRA else ord(c) for c in t)
    assert len(b) <= CAP - 8, f'{len(b)} bytes, the buf in apps/studio.p holds {CAP}'
    return b


def pack(d):
    """A byte t below 128: t + 1 bytes follow as they are. From 128: (t - 128) + 4 bytes that lie as far back as the next two bytes say"""
    o, i, lit, seen = bytearray(), 0, 0, {}
    def flush(end):
        for j in range(lit, end, 128): o.append(min(end - j, 128) - 1); o.extend(d[j:min(end, j + 128)])
    def best(i):
        m = (0, 0)
        for p in seen.get(d[i:i + 4], [])[-400:]:
            n = 4
            while n < 131 and i + n < len(d) and d[p + n] == d[i + n]: n += 1
            m = max(m, (n, p))
        return m
    def note(i): seen.setdefault(d[i:i + 4], []).append(i)
    while i < len(d):
        n, p = best(i); note(i)
        if n and best(i + 1)[0] <= n:
            flush(i); o.append(124 + n); o += (i - p).to_bytes(2, 'little')
            for j in range(i + 1, i + n): note(j)
            i += n; lit = i
        else: i += 1
    flush(i); return bytes(o)


def unpack(z):
    o, i = bytearray(), 0
    while i < len(z):
        t = z[i]; i += 1
        if t < 128: o += z[i:i + t + 1]; i += t + 1
        else:
            b = z[i] | z[i + 1] << 8; i += 2
            for _ in range(t - 124): o.append(o[-b])
    return bytes(o)


def lower(out):
    d = encode(open(DATA, encoding='utf-8').read()); b = pack(d); n = len(b); b += b'\0' * (-n % 8)
    assert unpack(b[:n]) == d and n <= PACKED
    o = ['; generated by tools/genstudio.py from apps/studio.txt. Do not edit.', '; packed as pack() in that file says; st_load in apps/studio.p unpacks it', 'fn studio_data -> i64', '  b = static STUZ']
    o += ['  st64 b %d 0x%x' % (i // 8, int.from_bytes(b[i:i + 8], 'little')) for i in range(0, len(b), 8)] + ['  ret %d' % n, 'endfn']
    open(out, 'w').write('\n'.join(o) + '\n')


if __name__ == '__main__': refresh() if sys.argv[1:] == ['refresh'] else lower(sys.argv[1])
