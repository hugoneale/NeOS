"""Windows programs written byte by byte, for tests/test_pe.py and for the tests that hand one to the desktop.
build() makes one: .text, then .idata with what it imports, .rsrc, .reloc. Nothing here can run: the code is filler."""
import struct
# bytes that measure like machine code (about six bits of randomness a byte), so that a written program is not taken for a packed one
CODE = bytes((i * 7 + (i >> 3) * 13 + (i >> 7) * 5) % 251 if i % 3 else 0x48 + i % 8 for i in range(2048))
def al(n, a): return (n + a - 1) // a * a
def version(co, prod, desc, ver=(1, 2, 3, 4)):
    def node(key, val=b'', typ=1, kids=b'', vlen=None):
        k = (key + '\0').encode('utf-16le'); h = 6 + len(k); body = b'\0' * (al(h, 4) - h) + val
        body += b'\0' * (al(len(body) + h, 4) - len(body) - h) + kids
        return struct.pack('<HHH', h + len(body), len(val) // (2 if typ else 1) if vlen is None else vlen, typ) + k + body
    strs = b''
    for k, v in (('CompanyName', co), ('FileDescription', desc), ('ProductName', prod)):
        if v is None: continue
        n = node(k, (v + '\0').encode('utf-16le')); strs += n + b'\0' * (al(len(n), 4) - len(n))
    fixed = struct.pack('<13I', 0xfeef04bd, 0x10000, ver[0] << 16 | ver[1], ver[2] << 16 | ver[3], 0, 0, 0x3f, 0, 4, 1, 0, 0, 0)
    return node('VS_VERSION_INFO', fixed, 0, node('StringFileInfo', kids=node('040904b0', kids=strs)), vlen=52)
def resources(items, rva):
    """items: {type: bytes}; type -> name 1 -> language 1033 -> the data"""
    n = len(items); dirs = b''; data = b''; ents = b''
    o_name = 16 + 8 * n; o_lang = o_name + 24 * n; o_ent = o_lang + 24 * n; o_data = o_ent + 16 * n
    top = struct.pack('<IIHHHH', 0, 0, 0, 0, 0, n); names = b''; langs = b''
    for i, (ty, d) in enumerate(sorted(items.items())):
        top += struct.pack('<II', ty, 0x80000000 | (o_name + 24 * i))
        names += struct.pack('<IIHHHHII', 0, 0, 0, 0, 0, 1, 1, 0x80000000 | (o_lang + 24 * i))
        langs += struct.pack('<IIHHHHII', 0, 0, 0, 0, 0, 1, 1033, o_ent + 16 * i)
        ents += struct.pack('<IIII', rva + o_data + len(data), len(d), 0, 0); data += d + b'\0' * (al(len(d), 4) - len(d))
    return top + names + langs + ents + data

def build(bits=64, mach=None, imports=(), delay=(), chars=0x22, sub=3, dllch=0x8160, code=None, code_flags=0x60000020, entry=None,
          overlay=b'', cert=b'', res=None, tls=False, dotnet=False, relocs=True, extra=(), bad_import_name=False):
    """a Windows program: .text, then .idata with what it imports, .rsrc, .reloc; extra: more sections as (name, flags, bytes, vsize)"""
    FA, SA = 0x200, 0x1000; ps = bits // 8; code = code if code is not None else CODE
    secs = [(b'.text', code_flags, code, None)]
    idata = bytearray(); fix = []      # .idata is put together with addresses counted from its start, moved later
    def put(b):
        o = len(idata); idata.extend(b); return o
    desc = put(b'\0' * 20 * (len(imports) + 1)); ddesc = put(b'\0' * 32 * (len(delay) + 1))
    for kind, lst, base, step in (('i', imports, desc, 20), ('d', delay, ddesc, 32)):
        for i, (dll, fns) in enumerate(lst):
            no = put((dll.encode() + b'\0') if not bad_import_name else b'\x01\x02\0'); th = []
            for f in fns:
                if isinstance(f, int): th.append(('o', f))
                else: th.append(('n', put(struct.pack('<H', 0) + f.encode() + b'\0' + b'\0' * (len(f) % 2 == 0))))
            if len(idata) % 8: put(b'\0' * (8 - len(idata) % 8))
            ilt = put(b'\0' * ps * (len(th) + 1)); iat = put(b'\0' * ps * (len(th) + 1))
            for j, (k, v) in enumerate(th):
                for t in (ilt, iat): fix.append((t + j * ps, ps, v, k))
            if kind == 'i': fix += [(base + i * step, 4, ilt, 'n'), (base + i * step + 12, 4, no, 'n'), (base + i * step + 16, 4, iat, 'n')]
            else: struct.pack_into('<I', idata, base + i * step, 1); fix += [(base + i * step + 4, 4, no, 'n'), (base + i * step + 12, 4, iat, 'n'), (base + i * step + 16, 4, ilt, 'n')]
    tlso = None
    if tls:
        cbs = put(struct.pack('<QQ' if ps == 8 else '<II', 0x1000, 0)); tlso = put(b'\0' * 40); fix.append((tlso + 3 * ps, ps, cbs, 'va'))
    secs.append((b'.idata', 0xc0000040, idata, None))
    if res is not None: secs.append((b'.rsrc', 0x40000040, None, None))
    if relocs: secs.append((b'.reloc', 0x42000040, struct.pack('<IIHH', 0x1000, 12, 0, 0), None))
    secs += list(extra)
    nhdr = 0x40 + 24 + (240 if ps == 8 else 224) + 40 * len(secs); hsz = al(nhdr, FA)
    ib = 0x140000000 if ps == 8 else 0x400000
    va = al(hsz, SA); fo = hsz; tab = b''; body = b''; rv = {}
    for name, flags, d, vs in secs:
        if name == b'.rsrc': d = resources(res, va)
        if name == b'.idata':
            for o, n, v, k in fix:
                x = v | 1 << (n * 8 - 1) if k == 'o' else v + va + (ib if k == 'va' else 0)
                idata[o:o + n] = x.to_bytes(n, 'little')
            d = bytes(idata)
        rv[name] = (va, len(d)); raw = al(len(d), FA)
        tab += struct.pack('<8sIIIIIIHHI', name, vs if vs is not None else len(d), va, raw, fo if raw else 0, 0, 0, 0, 0, flags)
        body += d + b'\0' * (raw - len(d)); fo += raw; va += al(max(vs or 0, len(d), 1), SA)
    dirs = [(0, 0)] * 16; i0 = rv[b'.idata'][0]
    if imports: dirs[1] = (i0 + desc, 20 * (len(imports) + 1))
    if delay: dirs[13] = (i0 + ddesc, 32 * (len(delay) + 1))
    if res is not None: dirs[2] = rv[b'.rsrc']
    if relocs: dirs[5] = rv[b'.reloc']
    if tls: dirs[9] = (i0 + tlso, 40)
    if dotnet: dirs[14] = (rv[b'.text'][0], 72)
    if cert: dirs[4] = (fo + len(overlay), len(cert))
    ep = rv[b'.text'][0] if entry is None else entry
    mach = mach or (0x8664 if ps == 8 else 0x14c)
    coff = struct.pack('<HHIIIHH', mach, len(secs), 0x5f000000, 0, 0, 240 if ps == 8 else 224, chars | (0x100 if ps == 4 else 0))
    if ps == 8: opt = struct.pack('<HBBIIIIIQIIHHHHHHIIIIHHQQQQII', 0x20b, 14, 0, 0, 0, 0, ep, 0x1000, ib, SA, FA, 6, 0, 0, 0, 6, 0, 0, va, hsz, 0, sub, dllch, 0x100000, 0x1000, 0x100000, 0x1000, 0, 16)
    else: opt = struct.pack('<HBBIIIIIIIIIHHHHHHIIIIHHIIIIII', 0x10b, 14, 0, 0, 0, 0, ep, 0x1000, 0x1000, ib, SA, FA, 6, 0, 0, 0, 6, 0, 0, va, hsz, 0, sub, dllch, 0x100000, 0x1000, 0x100000, 0x1000, 0, 16)
    opt += b''.join(struct.pack('<II', *d) for d in dirs)
    hdr = b'MZ' + b'\0' * 58 + struct.pack('<I', 0x40) + b'PE\0\0' + coff + opt + tab
    return hdr + b'\0' * (hsz - len(hdr)) + body + overlay + cert

