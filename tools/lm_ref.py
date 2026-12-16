#!/usr/bin/env python3
"""Float reference for NEM1 models (numpy). The P-Type runtime (P-Language lib/lm.p) is checked against this.
usage: lm_ref.py model.nem "text" [ntokens] [--chat]   -> prints token ids, then greedy tokens and the generated text"""
import sys, struct, numpy as np
sys.path.insert(0, __import__('os').path.dirname(__file__))
from mkmodel import H, HI, dq4, dq8

WN = ['wq', 'wk', 'wv', 'wo', 'wgate', 'wup', 'wdown']


class Model:
    def __init__(s, path):
        s.d = open(path, 'rb').read(); h = struct.unpack('<64I', s.d[:256]); s.h = {n: h[i] for i, n in enumerate(H)}
        assert s.h['magic'] == 0x314d454e
        g = s.h; s.V, s.dim, s.ffn, s.nh, s.nkv, s.hd = g['vocab'], g['dim'], g['ffn'], g['n_head'], g['n_kv'], g['hd']
        u32 = lambda o, n: np.frombuffer(s.d, np.uint32, n, o)
        s.tokoff = u32(g['o_tokoff'], s.V + 1); s.tokb = s.d[g['o_tokbytes']:g['o_tokbytes'] + int(s.tokoff[-1])]
        s.merges = np.frombuffer(s.d, np.uint32, g['n_merges_pow2'] * 4, g['o_merges']).reshape(-1, 4)
        s.bytemap = u32(g['o_bytemap'], 256)
        s.rope = np.frombuffer(s.d, np.int16, g['ctx'] * (s.hd // 2) * 2, g['o_rope']).reshape(g['ctx'], s.hd // 2, 2).astype(np.float64) / 32767.0
        s.emb = dq8(s.d[g['o_embed']:g['o_embed'] + s.V * s.dim // 32 * 34], s.V, s.dim, g['emb_sw'])
        s.fnorm = np.frombuffer(s.d, np.int32, s.dim, g['o_fnorm']).astype(np.float64) / 65536
        s.eps = g['eps'] / 2 ** 24; s.L = []
        shp = {'wq': (s.nh * s.hd, s.dim), 'wk': (s.nkv * s.hd, s.dim), 'wv': (s.nkv * s.hd, s.dim), 'wo': (s.dim, s.nh * s.hd),
               'wgate': (s.ffn, s.dim), 'wup': (s.ffn, s.dim), 'wdown': (s.dim, s.ffn)}
        names = ['attn_norm', 'wq', 'bq', 'wk', 'bk', 'wv', 'bv', 'wo', 'ffn_norm', 'wgate', 'wup', 'wdown']
        s.shp = shp; s.names = names
        for i in range(g['n_layer']): s.L.append(i)

    def getL(s, i):
        g = s.h; shp = s.shp; names = s.names
        if True:
            b = g['o_layers'] + i * g['lstride']; sub = struct.unpack('<32I', s.d[b:b + 128]); L = {}
            for j, n in enumerate(names):
                o = b + sub[j]
                if n in ('attn_norm', 'ffn_norm'): L[n] = np.frombuffer(s.d, np.int32, s.dim, o).astype(np.float64) / 65536
                elif n[0] == 'b': L[n] = np.frombuffer(s.d, np.int32, shp['w' + n[1]][0], o).astype(np.float64) / 2 ** 20
                else:
                    r, c = shp[n]; L[n] = dq4(s.d[o:o + r * c // 32 * 18], r, c, sub[16 + WN.index(n)])
            return L

    # ---- tokenizer: byte-level BPE with the Qwen2 pre-split (ASCII approximation, shared with the P-Type code)
    def pretok(s, b):
        out = []; i = 0; n = len(b)
        isl = lambda c: (65 <= c <= 90) or (97 <= c <= 122) or c >= 128
        isd = lambda c: 48 <= c <= 57
        iss = lambda c: c in (32, 9, 10, 11, 12, 13)
        while i < n:
            c = b[i]
            if c == 39 and i + 1 < n:
                j = i
                for suf in (b"s", b"t", b"re", b"ve", b"m", b"ll", b"d"):
                    if b[i + 1:i + 1 + len(suf)].lower() == suf: j = i + 1 + len(suf); break
                if j > i: out.append(b[i:j]); i = j; continue
            k = i
            if not isl(c) and not isd(c) and c not in (10, 13) and k + 1 < n and isl(b[k + 1]): k += 1
            if isl(b[k]):
                while k < n and isl(b[k]): k += 1
                out.append(b[i:k]); i = k; continue
            if isd(c): out.append(b[i:i + 1]); i += 1; continue
            k = i + (1 if c == 32 else 0)
            if k < n and not iss(b[k]) and not isl(b[k]) and not isd(b[k]):
                while k < n and not iss(b[k]) and not isl(b[k]) and not isd(b[k]): k += 1
                while k < n and b[k] in (10, 13): k += 1
                out.append(b[i:k]); i = k; continue
            if iss(c):
                k = i
                while k < n and iss(b[k]): k += 1
                run = b[i:k]; last = max(run.rfind(b"\n"), run.rfind(b"\r"))
                if last >= 0: out.append(b[i:i + last + 1]); i += last + 1; continue
                if k < n and k - i > 1: out.append(b[i:k - 1]); i = k - 1; continue
                out.append(b[i:k]); i = k; continue
            out.append(b[i:i + 1]); i += 1
        return out

    def mrg(s, a, b):
        m = s.merges; mask = len(m) - 1; h = ((int(a) * 0x9E3779B1) ^ (int(b) * 0x85EBCA6B)) & 0xffffffff & mask
        while m[h, 3] != 0xffffffff:
            if m[h, 0] == a and m[h, 1] == b: return int(m[h, 2]), int(m[h, 3])
            h = (h + 1) & mask
        return None

    def encode(s, text):
        ids = []
        for ch in s.pretok(text.encode('utf8')):
            t = [int(s.bytemap[c]) for c in ch]
            while len(t) > 1:
                best = None
                for i in range(len(t) - 1):
                    r = s.mrg(t[i], t[i + 1])
                    if r and (best is None or r[0] < best[0]): best = (r[0], i, r[1])
                if not best: break
                _, i, mg = best; t[i:i + 2] = [mg]
            ids += t
        return ids

    def decode(s, ids): return b''.join(s.tokb[s.tokoff[i]:s.tokoff[i + 1]] for i in ids).decode('utf8', 'replace')

    # ---- transformer
    def rms(s, x, w): return x / np.sqrt((x * x).mean() + s.eps) * w

    def run(s, ids, all_logits=False):
        nh, nkv, hd = s.nh, s.nkv, s.hd; K = [[] for _ in s.L]; V = [[] for _ in s.L]; logits = None; outs = []
        for pos, t in enumerate(ids):
            x = s.emb[t].copy()
            for li in range(len(s.L)):
                L = s.getL(li)
                xb = s.rms(x, L['attn_norm']); q = L['wq'] @ xb + L['bq']; k = L['wk'] @ xb + L['bk']; v = L['wv'] @ xb + L['bv']
                cs = s.rope[pos]

                def rot(u, n):
                    u = u.reshape(n, hd); a, b = u[:, :hd // 2], u[:, hd // 2:]
                    return np.concatenate([a * cs[:, 0] - b * cs[:, 1], b * cs[:, 0] + a * cs[:, 1]], 1)
                q = rot(q, nh); k = rot(k, nkv); K[li].append(k); V[li].append(v.reshape(nkv, hd))
                Ks = np.stack(K[li]); Vs = np.stack(V[li]); o = np.zeros((nh, hd))
                for hh in range(nh):
                    kv = hh // (nh // nkv); sc = Ks[:, kv] @ q[hh] / np.sqrt(hd); sc = np.exp(sc - sc.max()); sc /= sc.sum(); o[hh] = sc @ Vs[:, kv]
                x = x + L['wo'] @ o.reshape(-1)
                xb = s.rms(x, L['ffn_norm']); g = L['wgate'] @ xb; u = L['wup'] @ xb
                x = x + L['wdown'] @ (g / (1 + np.exp(-g)) * u)
            if all_logits or pos == len(ids) - 1: logits = s.emb @ s.rms(x, s.fnorm); outs.append(logits)
        return outs if all_logits else logits

    def chat_ids(s, user, system="You are VEGA, the assistant built into NeOS."):
        g = s.h; e = s.encode
        return [g['im_start']] + e("system\n" + system) + [g['im_end'], g['nl_id'], g['im_start']] + e("user\n" + user) + [g['im_end'], g['nl_id'], g['im_start']] + e("assistant\n")


if __name__ == '__main__':
    m = Model(sys.argv[1]); txt = sys.argv[2]; n = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    ids = m.encode(txt); print('ids', ids); print('roundtrip', repr(m.decode(ids)))
    if n:
        ids = m.chat_ids(txt) if '--chat' in sys.argv else ids; out = []
        for _ in range(n):
            lg = m.run(ids); t = int(lg.argmax()); print(t, round(float(lg[t]), 3), flush=True)
            if t == m.h['eos']: break
            ids.append(t); out.append(t)
        print(repr(m.decode(out)))
