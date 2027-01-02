#!/usr/bin/env python3
"""Which line of which source file each place in NeOS comes from, so that a report about a crash can name it (docs/REPORTS.md).
  mklines.py OUT KIND:NAME:SOURCE:MAP ...     KIND k the kernel, s a service, p a program; SOURCE what the compiler read; MAP what it wrote
  mklines.py OUT ... names:build/ksyms.bin    the kernel's function list as well (tools/mkksyms.py), for a drive that does not carry it
P-Type writes the map (`map N lines`): each function's address, and for each place in the code the line of SOURCE. SOURCE is many files
joined, lowered to core P-Type and with functions left out, so a line of it is taken back to the file it was written in: by the
function it stands in, whose lines are compared with that function in every source file, and with what `p op` noted about the files it
lowered (build/lines, P_LINES in the build scripts).
OUT goes behind the packed programs (tools/addprogs.py) and is read by shell/lines.p:
  "NEOSLINE", the number of entries; an entry is five words: kind, the name in two, where its bytes begin (from the "N") + their number
  << 32, their number unpacked; then the bytes of each, packed as prog/gen.py packs programs.
  Unpacked: the number of files, then a length and a name for each; the number of functions, then for each by rising address: how far
  it begins behind the one before, a length and its name, the bytes of its places, the places. A place: how far it is behind the one
  before, then the step in lines (the sign lowest) * 2 + 1 when the file changes, and that file's number. Numbers are 7 bits a byte,
  the lowest first. Every function starts again at line 0 of file 0."""
import bisect, difflib, glob, lzma, os, re, struct, sys
from concurrent.futures import ProcessPoolExecutor
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
PL = os.environ.get('PTYPE') or '../P-Language'
HDR = re.compile(r'^(?:fn|isr|esr)\s+([A-Za-z_][\w.]*)')
LZMA = [{'id': lzma.FILTER_LZMA1, 'preset': 9, 'dict_size': 1 << 24, 'lc': 3, 'lp': 0, 'pb': 0}]

def units(lines):
    """(name, first line, line behind the last) of every function"""
    cur = None
    for i, l in enumerate(lines):
        if cur is None:
            m = HDR.match(l)
            if m: cur = (m[1], i)
        if cur and l.rstrip().endswith('endfn'): yield cur[0], cur[1], i + 1; cur = None

FNS = {}        # function -> [(how good a source this is, its lines, where each came from)]
RAW = {}        # function -> [(file, first line, its lines)] in the files as they are written
def sources():
    noted = set()
    for f in sorted(glob.glob('build/lines/*')):
        text, org, at = [], [], ''
        for l in open(f, errors='replace').read().split('\n')[:-1]:
            if l[:1] == '=': at = l[1:]; continue
            n, _, t = l.partition(' ')
            text.append(t); org.append((at, int(n)))
        noted.add(os.path.basename(f).replace('%', '/'))
        for name, a, b in units(text): FNS.setdefault(name, []).append((0, text[a:b], org[a:b]))
    own = [f for f in glob.glob('**/*.p', recursive=True) if not f.startswith(('build/', 'tests/'))]
    pl = glob.glob(PL + '/lib/*.p') + glob.glob(PL + '/selfhost/pc/*.p')
    made = [f for f in glob.glob('build/*.p') if os.path.basename(f) not in ('os-all.p', 'os-shaken.p')] + glob.glob('build/reflex/*.p') + ['build/prog/desk.p']
    for rank, fs in ((1, own), (1, pl), (2, made)):
        for f in sorted(fs):
            if f in noted: rank_ = 3
            else: rank_ = rank
            shown = 'P-Type/' + os.path.relpath(f, PL) if f in pl else f
            text = open(f, errors='replace').read().split('\n')
            for name, a, b in units(text):
                if rank < 2: RAW.setdefault(name, []).append((shown, a + 1, text[a:b]))
                FNS.setdefault(name, []).append((rank_, text[a:b], [(shown, a + 1 + i) for i in range(b - a)]))

JOINED = {}
def written(o):
    """a place in a file the build joined from others, as a place in the one it was written in"""
    f, n = o
    if not f.startswith('build/'): return o
    if f not in JOINED:
        t = open(f, errors='replace').read().split('\n') if os.path.exists(f) else []
        JOINED[f] = (t, [(a, b, name) for name, a, b in units(t)])
    t, us = JOINED[f]
    k = bisect.bisect_right(us, (n - 1, 1 << 30, '')) - 1
    if k >= 0 and us[k][0] <= n - 1 < us[k][1]:
        a, b, name = us[k]
        for g, first, lines in RAW.get(name, ()):
            if lines == t[a:b]: return g, first + n - 1 - a
    return o

def origins(src):
    """for each line of the joined source: (file, line), or None"""
    lines = src.split('\n'); out = [None] * (len(lines) + 1)
    bare = lambda ls: [l.split(';', 1)[0].strip().replace(' !os', '').replace(' !hw', '') if l[:1] != ';' else l for l in ls]
    lost = []
    for name, a, b in units(lines):
        have = bare(lines[a:b]); best = None
        for rank, text, org in FNS.get(name, ()):
            t = bare(text)
            if t == have: q = 1.0
            elif len(t) == len(have): q = sum(x == y for x, y in zip(t, have)) / len(t)
            else: q = -1
            if best is None or (-q, rank) < best[0]: best = ((-q, rank), t, org)
            if q == 1.0 and rank == 0: break
        if best is None: lost.append(name); continue
        if best[0][0] > -0.5:      # lines were put in or taken out: the ones that are still there say where the others are
            best = None
            for rank, text, org in FNS[name]:
                t = bare(text); m = difflib.SequenceMatcher(None, t, have, False); q = m.ratio()
                if best is None or (-q, rank) < best[0]: best = ((-q, rank), t, org, m)
            _, t, org, m = best; at = org[0]; to = {}
            for i, j, n in m.get_matching_blocks():
                for k in range(n): to[j + k] = org[i + k]
            for j in range(len(have)): at = to.get(j, at); out[a + 1 + j] = at
        else:
            for j, o in enumerate(best[2]): out[a + 1 + j] = o
    return [written(o) if o else None for o in out], lost

def num(o, x):
    while x > 127: o.append(x & 127 | 128); x >>= 7
    o.append(x)

def table(src, mapf):
    fns, places = [], []
    for l in open(mapf):
        a, w = l.split()
        if w[0] == ':': places.append((int(a, 16), int(w[1:], 16)))
        else: fns.append((int(a, 16), w))
    org, lost = origins(open(src).read())
    fns.sort(); files = {}; o = bytearray(); was = 0; k = 0; named = 0
    while k < len(places) and places[k][0] < fns[0][0]: k += 1
    for i, (start, name) in enumerate(fns):
        end = fns[i + 1][0] if i + 1 < len(fns) else 1 << 62
        rec = bytearray(); pa, pl, pf = start, 0, 0; first = True
        while k < len(places) and places[k][0] < end:
            a, n = places[k]; k += 1
            at = org[n] if n < len(org) else None
            if at is None: f, line = pf, 0
            else: f, line = files.setdefault(at[0], len(files)), at[1]; named += 1
            if (f, line) == (pf, pl) and not first: continue
            first = False
            num(rec, a - pa); d = line - pl
            num(rec, ((d << 1 if d >= 0 else (-d << 1) | 1) << 1) | (f != pf))
            if f != pf: num(rec, f)
            pa, pl, pf = a, line, f
        nm = name.encode()[:40]
        num(o, start - was); was = start
        o.append(len(nm)); o += nm; num(o, len(rec)); o += rec
    h = bytearray(); num(h, len(files))
    for f in files: b = f.encode()[-120:]; h.append(len(b)); h += b
    num(h, len(fns))
    return bytes(h + o), len(places), named, lost

def find(t, addr):
    """what shell/lines.p does, for the tests: (function, file, line) of an address"""
    p = 0
    def g():
        nonlocal p; v = s = 0
        while True:
            c = t[p]; p += 1; v |= (c & 127) << s; s += 7
            if c < 128: return v
    def w():
        nonlocal p; n = t[p]; p += n + 1; return t[p - n:p].decode()
    files = [w() for _ in range(g())]; best = None; at = 0
    for _ in range(g()):
        at += g()
        if at > addr: break
        name = w(); n = g(); best = (name, at, p, p + n); p += n
    if best is None: return None
    name, a, p, e = best; f = line = 0; got = (0, 0)
    while p < e:
        a += g(); v = g(); d = v >> 2; line += -d if v & 2 else d
        if v & 1: f = g()
        if a > addr: break
        got = (f, line)
    return name, files[got[0]] if got[1] else '', got[1]

def unpack(pak, kind, name):
    n = struct.unpack_from('<Q', pak, 8)[0]
    for i in range(n):
        k, a, b, c, full = struct.unpack_from('<Q8s8sQQ', pak, 16 + 40 * i)
        if k == ord(kind) and (a + b).rstrip(b'\0') == name.encode():
            at, size = c & 0xffffffff, c >> 32
            return lzma.decompress(pak[at:at + size], format=lzma.FORMAT_RAW, filters=LZMA)[:full]

def one(arg):
    if arg.startswith('names:'): kind, name, t, note = 'n', 'ksyms', open(arg[6:], 'rb').read(), None
    else:
        kind, name, src, mapf = arg.split(':')
        t, n, named, lost = table(src, mapf); note = (name, n, named, lost)
    return kind, name, len(t), lzma.compress(t, format=lzma.FORMAT_RAW, filters=LZMA), note

if __name__ == '__main__':
    out, args = sys.argv[1], sys.argv[2:]
    sources()
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as ex: ents = list(ex.map(one, args))
    head, body, at = bytearray(), bytearray(), 16 + 40 * len(ents)
    for kind, name, full, z, note in ents:
        assert len(name) <= 16, name
        nm = name.encode().ljust(16, b'\0')
        head += struct.pack('<Q16sQQ', ord(kind), nm, at + len(body) | len(z) << 32, full); body += z
        if note and '-v' in os.environ.get('MKLINES', ''): print('mklines: %s: %d places, %d with a line; not found: %s' % (note[0], note[1], note[2], ' '.join(note[3]) or '-'))
    open(out, 'wb').write(b'NEOSLINE' + struct.pack('<Q', len(ents)) + head + body)
    n, m = sum(e[4][1] for e in ents if e[4]), sum(e[4][2] for e in ents if e[4])
    print('%s: %d places in %d programs, %.2f %% with their line; %d bytes' % (out, n, len(ents), 100 * m / max(n, 1), 16 + len(head) + len(body)))
