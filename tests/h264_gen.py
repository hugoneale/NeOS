"""Writes H.264 films block by block at random, for what x264 never makes: pictures kept for long, the marking commands, lists in another
order, weights for two pictures, blocks stored as they are, gaps in the numbering, the three ways to number pictures. The code is the
plain one (CAVLC) and the blocks have no values left over: those are tested with x264's films."""
import random, struct

class Bits:
    def __init__(s): s.b = []
    def u(s, n, v): s.b += [(v >> (n - 1 - i)) & 1 for i in range(n)]
    def ue(s, v):
        v += 1; n = v.bit_length(); s.u(2 * n - 1, v)
    def se(s, v): s.ue(2 * v - 1 if v > 0 else -2 * v)
    def align(s, bit=0):
        while len(s.b) % 8: s.b.append(bit)
    def nal(s, head):
        s.b.append(1); s.align()
        raw = bytes(int(''.join(map(str, s.b[i:i + 8])), 2) for i in range(0, len(s.b), 8)); o = bytearray([head]); z = 0
        for c in raw:
            if z >= 2 and c <= 3: o.append(3); z = 0
            o.append(c); z = z + 1 if c == 0 else 0
        return bytes(o)

def make(seed, mw=4, mh=3, pictures=14):
    """one film: (settings, picture settings, a list of samples, each a list of pieces); shown in the order it is stored in when there are no B pictures"""
    r = random.Random(seed); c = r.choice
    poct = c([0, 0, 1, 2]); refs = r.randint(1, 4); bi = poct != 2 and c([0, 1, 1]); fnb = 4 + c([0, 1]); gaps = c([0, 1]); wp = c([0, 1]); wb = c([0, 1, 2])
    d8 = c([0, 1]); s = Bits(); s.u(8, 77); s.u(8, 0); s.u(8, 30); s.ue(0); s.ue(fnb - 4); s.ue(poct); offs = []
    if poct == 0: s.ue(4)
    if poct == 1:
        s.u(1, 0); s.se(3); s.se(0); offs = [r.randint(8, 12) for _ in range(r.randint(1, 3))]; s.ue(len(offs))
        for o in offs: s.se(o * 2)
    s.ue(refs); s.u(1, gaps); s.ue(mw - 1); s.ue(mh - 1); s.u(1, 1); s.u(1, d8); s.u(1, 0)
    # how many pictures wait to be shown: said, so that nobody has to guess
    s.u(1, 1); s.u(1, 0); s.u(1, 0); s.u(1, 0); s.u(1, 0); s.u(1, 0); s.u(1, 0); s.u(1, 0); s.u(1, 0)
    s.u(1, 1); s.u(1, 1); s.ue(0); s.ue(0); s.ue(12); s.ue(12); s.ue(refs if poct != 2 else 0); s.ue(refs)
    sps = s.nal(0x67)
    p = Bits(); p.ue(0); p.ue(0); p.u(1, 0); p.u(1, 0); p.ue(0); p.ue(0); p.ue(0); p.u(1, wp); p.u(2, wb); p.se(0); p.se(0); p.se(r.randint(-6, 6)); p.u(1, 1); p.u(1, 0); p.u(1, 0)
    pps = p.nal(0x68)
    info = dict(poct=poct, refs=refs, bi=bi, gaps=gaps, wp=wp, wb=wb, d8=d8, t=[])
    samples = []; short = []; long = {}; fn = 0; mlong = 0; poc = 0; prevref = False; alone = 0; ghosts = set(); sid = {}; lid = {}; seen = {}; mb = mw * mh; mx = 1 << fnb
    for n in range(pictures):
        idr = n == 0 or r.random() < .04
        if idr: short = []; long = {}; fn = 0; poc = 0; mlong = 0; ghosts = set(); sid = {}; lid = {}
        elif prevref: fn = (fn + 1) % mx
        t = 2 if idr else c([0, 0, 1, 1] if bi and len(short) + len(long) else [0])
        isref = idr or t == 0 or alone >= 6 or r.random() < .4; alone = 0 if isref else alone + 1
        if gaps and not idr and prevref and r.random() < .1:
            # pictures that were never sent take the places of the oldest short ones
            for _ in range(r.randint(1, 2)):
                while len(short) + len(long) >= refs and short: short.pop(0)
                if len(short) + len(long) >= refs: break
                short.append(fn); ghosts.add(fn); fn = (fn + 1) % mx
        ghosts &= set(short)
        real = [('s', x) for x in short if x not in ghosts] + [('l', x) for x in long]
        pic = lambda q: (sid if q[0] == 's' else lid)[q[1]]
        if not real: t = 2
        seen[n] = {pic(q) for q in real} if t != 2 else set()
        if not idr and not short and not long: t = 2
        if not idr: poc += 2 * (1 if t != 1 else r.choice([1, 1, 2]))
        info['t'].append('PBI'[t] + ('' if isref else '-') + ('L' if long else '') + str(len(short) + len(long)))
        out = []; have = len(short) + len(long); cuts = sorted({0} | ({r.randrange(1, mb)} if r.random() < .3 else set())) + [mb]
        mark = None
        for k in range(len(cuts) - 1):
            b = Bits(); b.ue(cuts[k]); b.ue(t + 5 if len(cuts) == 2 else t); b.ue(0); b.u(fnb, fn)
            if idr: b.ue(n & 1)
            if poct == 0: b.u(8, poc & 255)
            if poct == 1:
                if k == 0: dp = r.randint(-1, 1) if isref else alone
                b.se(dp)
            # the lists by hand (L), and whether direct blocks may go by the times: only when every picture the first one of the second list
            # can have leaned on is in the first list
            nr = [r.randint(1, have + (r.random() < .3)) if t >= l and t != 2 else 0 for l in (0, 1)]
            L = [[c(real) for _ in range(x)] if x > have or ghosts or r.random() < .6 else None for x in nr]
            if t == 1:
                want = L[0] and L[1] and not seen[pic(L[1][0])] <= {pic(q) for q in L[0]}
                ts = bool(L[0] and L[1] and not want)
                if k == 0: sd0 = c([0, 1])
                sd = 1 if not ts else sd0
                b.u(1, sd); info['t'][-1] += 'ts'[sd] if k == 0 else ''
            if t != 2:
                b.u(1, 1); b.ue(nr[0] - 1)
                if t == 1: b.ue(nr[1] - 1)
                for l in range(1 + (t == 1)):
                    do = L[l] is not None; b.u(1, do)
                    if do:
                        pred = fn
                        for pick in L[l]:
                            if pick[0] == 'l': b.ue(2); b.ue(pick[1]); continue
                            x = pick[1]; d = (x - pred) % mx
                            if d == 0: b.ue(1); b.ue(mx - 1)
                            elif d < mx // 2: b.ue(1); b.ue(d - 1)
                            else: b.ue(0); b.ue(mx - d - 1)
                            pred = x
                        b.ue(3)
                if (t == 0 and wp) or (t == 1 and wb == 1):
                    b.ue(r.randint(0, 6)); b.ue(r.randint(0, 6))
                    for l in range(1 + (t == 1)):
                        for _ in range(nr[l]):
                            f = c([0, 1]); b.u(1, f)
                            if f: b.se(r.randint(-60, 60)); b.se(r.randint(-40, 40))
                            f = c([0, 1]); b.u(1, f)
                            if f:
                                for _ in range(2): b.se(r.randint(-60, 60)); b.se(r.randint(-40, 40))
            info.setdefault('lists', []).append((n, k, fn, [x and [pic(q) for q in x] for x in L], list(short), sorted(ghosts), dict(lid) if long else {}))
            if isref:
                if mark is None:
                    mark = Bits(); moved = {}
                    if idr:
                        lg = r.random() < .3; mark.u(1, 0); mark.u(1, lg); short = [] if lg else [0]; long = {0: 1} if lg else {}; mlong = 1 if lg else 0; after = (short, long)
                    else:
                        s2, l2 = list(short), dict(long); ops = []
                        if r.random() < .5:
                            if r.random() < .6 and mlong < refs: mlong = r.randint(max(mlong, 1), refs); ops.append((4, mlong))
                            if set(s2) - ghosts and r.random() < .3: x = c(sorted(set(s2) - ghosts)); s2.remove(x); ops.append((1, (fn - x) % mx - 1))
                            if set(s2) - ghosts and mlong and r.random() < .5:
                                x = c(sorted(set(s2) - ghosts)); i = r.randrange(mlong); s2.remove(x); l2[i] = 1; moved[i] = sid.get(x, -1); ops.append((3, (fn - x) % mx - 1, i))
                            if l2 and r.random() < .2: x = c(list(l2)); del l2[x]; ops.append((2, x))
                            selflong = mlong and r.random() < .25
                            while len(s2) + len(l2) >= refs:
                                if s2: x = s2.pop(0); ops.append((1, (fn - x) % mx - 1))
                                else: x = c(list(l2)); del l2[x]; ops.append((2, x))
                            if selflong: i = r.randrange(mlong); l2[i] = 1; moved[i] = n; ops.append((6, i))
                            else: s2.append(fn)
                        else:
                            while len(s2) + len(l2) >= refs and s2: s2.pop(0)
                            if len(s2) + len(l2) >= refs: x = c(list(l2)); del l2[x]; ops.append((2, x)); 
                            s2.append(fn)
                        if ops and len(short) + len(long) >= refs and len(s2) + len(l2) > refs: raise ValueError
                        mark.u(1, bool(ops))
                        if ops:
                            for o in ops:
                                mark.ue(o[0])
                                for v in o[1:]: mark.ue(v)
                            mark.ue(0)
                        after = (s2, l2)
                b.b += mark.b
            b.se(0); f = c([0, 0, 1, 2]); b.ue(f)
            if f != 1: b.se(r.randint(-6, 6)); b.se(r.randint(-6, 6))
            blocks(r, b, t, nr, cuts[k + 1] - cuts[k], d8, n)
            out.append(b.nal((0x60 if isref else 0) | (5 if idr else 1)))
        if isref:
            for i in after[1]:
                lid[i] = moved.get(i, lid.get(i, n))
            short, long = after; sid[fn] = n
        prevref = isref
        samples.append(out)
    return sps, pps, samples, (mw * 16, mh * 16), info

def blocks(r, b, t, nr, n, d8, pic):
    run = 0; c = r.choice
    def ref(l):
        if nr[l] == 1: return
        v = r.randrange(nr[l])
        if nr[l] == 2: b.u(1, 1 - v)
        else: b.ue(v)
    def mv(): b.se(int(r.gauss(0, 9))); b.se(int(r.gauss(0, 9)))
    for i in range(n):
        if t != 2:
            if r.random() < .25: run += 1; continue
            b.ue(run); run = 0
        if t == 2 or r.random() < (.12 if pic else .5):
            b.ue(25 + (0, 5, 23)[(2, 0, 1).index(t)]); b.align(); base = r.randrange(256); dx = r.randint(-9, 9); dy = r.randint(-9, 9); z = c([0, 4, 90])
            for y in range(16):
                for x in range(16): b.u(8, max(0, min(255, base + dx * x + dy * y + r.randint(-z, z))))
            for y in range(16):
                for x in range(8): b.u(8, max(0, min(255, 128 + dx * x - dy * (y & 7) + r.randint(-z, z) // 2)))
            continue
        if t == 0:
            k = r.choice([0, 1, 2, 3]); b.ue(k)
            if k < 3:
                parts = 1 if k == 0 else 2
                for _ in range(parts): ref(0)
                for _ in range(parts): mv()
            else:
                sub = [r.randrange(4) for _ in range(4)]
                for x in sub: b.ue(x)
                for _ in sub: ref(0)
                for x in sub:
                    for _ in range((1, 2, 2, 4)[x]): mv()
        else:
            k = r.randrange(23); b.ue(k)
            if 1 <= k <= 3:
                w = [k]
                for l in (0, 1):
                    if k & (1 << l): ref(l)
                for l in (0, 1):
                    if k & (1 << l): mv()
            elif 4 <= k <= 21:
                a = [(1, 1), (2, 2), (1, 2), (2, 1), (1, 3), (2, 3), (3, 1), (3, 2), (3, 3)][(k - 4) >> 1]
                for l in (0, 1):
                    for x in a:
                        if x & (1 << l): ref(l)
                for l in (0, 1):
                    for x in a:
                        if x & (1 << l): mv()
            elif k == 22:
                S = [(0, 0), (1, 1), (2, 1), (3, 1), (1, 2), (1, 2), (2, 2), (2, 2), (3, 2), (3, 2), (1, 4), (2, 4), (3, 4)]
                sub = [r.randrange(13) for _ in range(4)]
                for x in sub: b.ue(x)
                for l in (0, 1):
                    for x in sub:
                        if S[x][0] & (1 << l): ref(l)
                for l in (0, 1):
                    for x in sub:
                        if S[x][0] & (1 << l):
                            for _ in range(S[x][1]): mv()
        b.ue(0)
    if run: b.ue(run)

def annexb(f): return b''.join(b'\0\0\0\1' + x for x in [f[0], f[1]] + [p for s in f[2] for p in s])

def mp4(f, rate=25):
    """the film in the smallest MP4 file that says all that is needed"""
    sps, pps, samples, (w, h) = f[:4]
    box = lambda t, *a: struct.pack('>I', 8 + sum(map(len, a))) + t + b''.join(a)
    full = lambda t, *a: box(t, b'\0\0\0\0', *a)
    I = lambda *v: struct.pack('>%dI' % len(v), *v)
    data = [b''.join(struct.pack('>I', len(p)) + p for p in s) for s in samples]; n = len(data)
    ftyp = box(b'ftyp', b'isom' + I(0) + b'isomavc1'); mdat = box(b'mdat', *data)
    avcc = box(b'avcC', bytes([1]) + sps[1:4] + b'\xff\xe1' + struct.pack('>H', len(sps)) + sps + b'\1' + struct.pack('>H', len(pps)) + pps)
    avc1 = box(b'avc1', bytes(6) + struct.pack('>H', 1) + bytes(16) + struct.pack('>HH', w, h) + I(0x480000, 0x480000, 0) + struct.pack('>H', 1) + bytes(32) + struct.pack('>Hh', 24, -1), avcc)
    key = [i + 1 for i, s in enumerate(samples) if s[0][0] & 31 == 5]
    stbl = box(b'stbl', full(b'stsd', I(1), avc1), full(b'stts', I(1, n, 1)), full(b'stss', I(len(key), *key)), full(b'stsc', I(1, 1, n, 1)),
               full(b'stsz', I(0, n, *map(len, data))), full(b'stco', I(1, len(ftyp) + 8)))
    minf = box(b'minf', full(b'vmhd', bytes(8)), box(b'dinf', full(b'dref', I(1), box(b'url ', I(1)))), stbl)
    mdia = box(b'mdia', full(b'mdhd', I(0, 0, rate, n, 0x55c40000)), full(b'hdlr', I(0) + b'vide' + bytes(13)), minf)
    M = I(0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000)
    trak = box(b'trak', box(b'tkhd', I(7, 0, 0, 1, 0, n * 1000 // rate, 0, 0, 0, 0), M, I(w << 16, h << 16)), mdia)
    return ftyp + mdat + box(b'moov', full(b'mvhd', I(0, 0, 1000, n * 1000 // rate, 0x10000, 0x1000000, 0, 0), M, bytes(24), I(2)), trak)
