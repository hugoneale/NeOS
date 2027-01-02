#!/usr/bin/env python3
"""Picks the state for the desktop's shaders out of what gpu/amd/recipe.c wrote down, twice: for pictures of 64x48 and of 1920x1080. What
depends on the size, the addresses or the constants is left to the driver (gpu/amd.p); all else becomes a fixed list of words.
Use: pick.py REGISTERS.json SMALL.txt LARGE.txt CHIP > gpu/amd/CHIP.txt      (REGISTERS.json: Mesa's src/amd/registers/gfx9.json)
Lines: NAME WORDS...; const NAME NUMBER. PRE starts a command buffer. STATE: what all shaders share. PIPE_S_B_F: shader S (number in
gpu/shaders.py), laid over (B 1) or not, into pictures of format F; its first two words are the shaders' places in CODE, in units of 256
bytes. USER_S: which constant goes into each of the pixel shader's registers from the third on. TEX_F: a texture's description. SAMP_L:
how it is read. SETTLE: between drawing a picture and reading it. CODE: the shaders; HI: the places in it that hold bits 32 on of the
address of the first 4 GiB everything lies in."""
import json, os, struct, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from shaders import SHADERS
BASE = {0x69: 0x28000, 0x76: 0xb000, 0x79: 0x30000, 0x7a: 0x30000, 0x9b: 0xb000}
W0, H0, ADDR = 64, 48, 0xf4
def packets(w):
    i, out = 0, []
    while i < len(w):
        h = w[i]
        if h == 0xffff1000: i += 1; continue
        if h >> 30 != 3: raise SystemExit('no packet: %x' % h)
        n = (h >> 16 & 0x3fff) + 1
        if i + 1 + n > len(w): raise SystemExit('the last packet is cut off: %x' % h)
        out.append((h >> 8 & 255, h, w[i + 1:i + 1 + n])); i += n + 1
    return out
def load(f):
    mem, pipes, cs, marks = {}, [], [], {}
    what, bos = 'init', {}
    for l in open(f):
        l = l.split()
        if l[0] == 'note': what = l[1]
        elif l[0] == 'bo': bos.setdefault(what, []).append(int(l[1], 16))
        elif l[0] == 'mem': mem[int(l[1], 16)] = [int(x, 16) for x in l[2:]]
        elif l[0] == 'pipe': pipes.append((l[1], int(l[2]), int(l[3])))
        elif l[0] == 'cs': cs.append([int(x, 16) for x in l[1:]])
    out = {}
    for p, c in zip(pipes, cs[-len(pipes):]):
        regs, rest = {}, []
        for op, h, b in packets(c):
            if op in BASE:
                for k, v in enumerate(b[1:]): regs[BASE[op] + (b[0] & 0xffff) * 4 + 4 * k] = v
            else: rest.append((op, h, b))
        out[p] = regs, rest
    return mem, bos, out
names = {m['name']: m['map']['at'] for m in reversed(json.load(open(sys.argv[1]))['register_mappings'])}
text = {v: k for k, v in names.items()}
mem, bos, small = load(sys.argv[2]); _, _, large = load(sys.argv[3])
num = {n: i for i, (n, s) in enumerate(SHADERS)}
# the pairs gpu/exec.p uses: all into pictures of format 0, the waves into two floats as well
use = [p for p in small if p[1] == 0 or p == ('wave', 2, 0)]
def must(c, *why):
    if not c: raise SystemExit('pick.py: %s' % (why,))
fbits = lambda f: struct.unpack('<I', struct.pack('<f', f))[0]
# what the driver works out itself; here it is checked that it would come to the same
def sized(w, h):
    return {'PA_SC_WINDOW_SCISSOR_BR': h << 16 | w, 'PA_SC_SCREEN_SCISSOR_BR': h << 16 | w, 'PA_SC_VPORT_SCISSOR_0_BR': h << 16 | w,
        'CB_COLOR0_ATTRIB2': h - 1 | (w - 1) << 14, 'CB_MRT0_EPITCH': w - 1,
        'PA_CL_VPORT_XSCALE': fbits(w / 2), 'PA_CL_VPORT_XOFFSET': fbits(w / 2), 'PA_CL_VPORT_YSCALE': fbits(h / 2), 'PA_CL_VPORT_YOFFSET': fbits(h / 2)}
for d, w, h in ((small, 64, 48), (large, 1920, 1080)):
    for p in use:
        for k, v in sized(w, h).items(): must(d[p][0][names[k]] == v, p, k, hex(d[p][0][names[k]]), hex(v))
        for k, n in (('PA_CL_GB_HORZ_CLIP_ADJ', w), ('PA_CL_GB_VERT_CLIP_ADJ', h)):
            got = struct.unpack('<f', struct.pack('<I', d[p][0][names[k]]))[0]; must(abs((32767 - n / 2) / (n / 2) - got) < 1e-4 * got, k, got)
target = {names[k] for k in list(sized(1, 1)) + ['PA_CL_GB_HORZ_CLIP_ADJ', 'PA_CL_GB_VERT_CLIP_ADJ', 'CB_COLOR0_BASE', 'CB_COLOR0_CMASK', 'CB_COLOR0_FMASK', 'CB_COLOR0_INFO', 'CB_COLOR0_ATTRIB']}
user = set(range(0xb030, 0xb0b0)) | set(range(0xb130, 0xb1b0))
place = {names['SPI_SHADER_PGM_LO_VS'], names['SPI_SHADER_PGM_LO_PS']}
for p in use:
    for r in small[p][0]:
        if r not in target | user | place: must(small[p][0][r] == large[p][0][r], p, text[r])
code = next(a for a in bos['other'] if len(mem.get(a, [])) > 1000); must(code & 0xffff == 0)
share = {r: v for r, v in small[use[0]][0].items() if r not in target | user | place and all(small[p][0].get(r, v) == v for p in use)}
# registers only some of them set, always to the same: harmless for the others
for p in use:
    for r, v in small[p][0].items():
        if r not in target | user | place and all(small[q][0].get(r, v) == v for q in use): share[r] = v
def sets(regs):
    """as few packets as the addresses allow"""
    out, run = [], []
    def flush():
        if run:
            a = run[0][0]; op, base = (0x69, 0x28000) if 0x28000 <= a < 0x29000 else (0x7a if a in (0x30960, 0x30908) else 0x79, 0x30000) if a >= 0x30000 else (0x76, 0xb000)
            # these two go by an index of their own, which only packet 0x7a takes: 0x79 would read it as part of the register's number
            idx = {0x30960: 4 << 28, 0x30908: 1 << 28}.get(a, 0)
            out.extend([3 << 30 | len(run) << 16 | op << 8, (a - base) // 4 | idx] + [v for _, v in run]); run.clear()
    for a, v in sorted(regs.items()):
        if run and (a != run[-1][0] + 4 or a in (0x30960, 0x30908)): flush()
        run.append((a, v))
        if a in (0x30960, 0x30908): flush()
    flush(); return out
# the same indices as Mesa writes
for p in use[:1]:
    c = [int(x, 16) for x in [l for l in open(sys.argv[2]) if l.startswith('cs')][-len(small)].split()[1:]]
    got = {BASE[op] + (b[0] & 0xffff) * 4: (op, b[0] >> 28) for op, h, b in packets(c) if op in (0x7a, 0x79) }
    for a, (op, i) in got.items():
        mine = {0x30960: (0x7a, 4), 0x30908: (0x7a, 1)}.get(a, (0x79, 0)); must((op, i) == mine, hex(a), op, i)
out = lambda n, w: print(n, *['%x' % x for x in w])
print('# made by gpu/amd/pick.py from what Mesa 25.2.8 does for %s; do not edit' % sys.argv[4])
# recipe.c leaves out the zeros at the end of a piece of memory. The last packet needs its own back: without them it swallows the command after it,
# which was the upper half of the pixel shaders' address, and a real chip fetched them from where another program's had been
def whole(w):
    i, w = 0, list(w)
    while i < len(w): i += 1 if w[i] == 0xffff1000 else (w[i] >> 16 & 0x3fff) + 2
    return w + [0] * (i - len(w))
pre = whole(mem[bos['init'][0]]); on = {BASE[op] + (b[0] & 0xffff) * 4 + 4 * k: v for op, h, b in packets(pre) if op in BASE for k, v in enumerate(b[1:])}; out('PRE', pre)
# the units shaders may run on: with none of them the chip waits for ever (this happened)
for k in ('SPI_SHADER_PGM_RSRC3_PS', 'SPI_SHADER_PGM_RSRC3_VS'): v = {**on, **share}[names[k]]; must(v & 0x7e == 0x7e and v >> 16 & 63, k, hex(v))
out('STATE', sets(share))
T = [names[k] for k in ('CB_COLOR0_BASE', 'PA_CL_VPORT_XSCALE', 'PA_CL_GB_VERT_CLIP_ADJ')]
for f, p in ((0, use[0]), (2, ('wave', 2, 0))):
    print('const CB_INFO_%d %d' % (f, small[p][0][names['CB_COLOR0_INFO']])); print('const CB_ATTRIB_%d %d' % (f, small[p][0][names['CB_COLOR0_ATTRIB']]))
vs_code = set()
for p in use:
    r, rest = small[p]; n, f, b = p
    at = [r[names[k]] - (code >> 8) for k in ('SPI_SHADER_PGM_LO_VS', 'SPI_SHADER_PGM_LO_PS')]; must(all(0 <= x < 4096 for x in at), p)
    out('PIPE_%d_%d_%d' % (num[n], b, f), at + sets({a: v for a, v in r.items() if a not in target | user | place and a not in share}))
    must([r[0xb144 + 4 * i] for i in range(4)] == [0xc0de0000 + i for i in range(4)], 'vertex constants'); must(r[0xb13c] == 0 and r[0xb140] == 0x3344 and max(a for a in r if 0xb130 <= a < 0xb1b0) == 0xb150)
    for op, h, w in rest:                                # nothing in the list this file does not know about
        must(op in (0x37, 0x50, 0x46, 0x2f, 0x2d, 0x49, 0x3c, 0x42, 0x58), hex(op))
for s, n in sorted((num[n], n) for n in {p[0] for p in use}):
    r = small[(n, 0, 0)][0]; u = sorted((a, v) for a, v in r.items() if 0xb03c <= a < 0xb0b0)
    must([a for a, _ in u] == [0xb03c + 4 * i for i in range(len(u))] and all(v >> 16 == 0xc0de for _, v in u), n); out('USER_%d' % s, [v & 0xffff for _, v in u])
s = mem[code - 0x20000]; t = bos['textures']; tex = lambda i: s[i * 24:i * 24 + 24]
for f in range(4):
    d = tex(f); must(d[0] == t[f] >> 8 and d[1] & 0xffff == 0 and d[2] & 0xfffffff == W0 - 1 | (H0 - 1) << 14 and (d[4] >> 13 & 0xffff) >= W0 - 1, 'texture', [hex(x) for x in d], hex(t[f]))
    print('# format %d: %d pixels from line to line' % (f, (d[4] >> 13 & 0xffff) + 1)); out('TEX_%d' % f, d[:8])
    must(not any(d[8:20]) and tex(f)[20:] == tex(0)[20:])
out('SAMP_0', tex(0)[20:24]); out('SAMP_1', tex(4)[20:24])
rest = small[use[0]][1]; i = max(k for k, x in enumerate(rest) if x[0] == 0x50) + 1
settle = [w for op, h, b in rest[i:] for w in [h] + b]; out('SETTLE', settle)
for n, v, hi in (('AS_EOP', rest[i + 2][2][1], ADDR), ('AS_FENCE', rest[i + 3][2][2], ADDR)):      # the two places in memory it names; the first is never read
    must(settle.count(v) in (1, 2)); print('const %s %d' % (n, settle.index(v)))
must([x[0] for x in rest[i:]] == [0x46, 0x46, 0x46, 0x49, 0x3c, 0x42, 0x58] and rest[i + 3][2][4] == 1 and rest[i + 4][2][1] == rest[i + 3][2][2] and rest[i + 4][2][3] == 1)
k = settle.index(rest[i + 3][2][2]); print('const AS_VALUE %d' % (k + 2)); w = settle.index(rest[i + 4][1]); print('const AS_WAIT %d' % (w + 2)); print('const AS_WVALUE %d' % (w + 4))
draw = [(h, b) for op, h, b in rest if op in (0x2f, 0x2d)]; out('DRAW', [w for h, b in draw for w in [h] + b])
v = mem[next(a for a in bos['other'] if a == (ADDR << 32 | small[use[0]][0][0xb138] - 0x28))][10:18]; out('VERT', v)
c = mem[code]; out('CODE', c + [0xbf9f0000] * 64)
out('HI', [i for i, x in enumerate(c) if x >> 23 == 0x160 and x & 0xffff == ADDR])
