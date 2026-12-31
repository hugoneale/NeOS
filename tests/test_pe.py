#!/usr/bin/env python3
"""apps/pe.p (reading a Windows program without running it), compiled for Linux with a few lines around it.
Programs written here byte by byte, one for every thing the reader reports; the real Windows programs this machine happens to have,
against the `pefile` library; then thousands of damaged files, which must end in an answer, never in a fault or a long wait.
Run: python3 tests/test_pe.py"""
import os, random, signal, struct, subprocess, sys, tempfile, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PL = os.environ.get('PTYPE') or os.path.join(ROOT, '../P-Language')
sys.path.insert(0, os.path.join(ROOT, 'tools')); sys.path.insert(0, os.path.join(ROOT, 'tests'))
import genpe
HEAD = 'static VD 134217728\n'
MAIN = '''
fn main -> i64 !os
  d = static VD
  n = 0
  loop
    s = slice d n 1048576
    r = syscall 0 0 s
    if le r 0
      break
    end
    n = add n r
    if gt n 133169152
      break
    end
  end
  rc = call pe_scan 0 n
  o = static PES
  r = syscall 1 1 o
  ret 0
endfn
'''
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what); fails += not ok

check(subprocess.run([sys.executable, os.path.join(ROOT, 'tools/genpe.py'), '--check']).returncode == 0, 'apps/pe_tab.p is what tools/genpe.py makes of apps/pe_api.txt')
tmp = tempfile.mkdtemp(); exe = os.path.join(tmp, 'pe')
core = ''.join(subprocess.run([sys.executable, PL + '/bin/p', 'op', os.path.join(ROOT, f)], stdout=subprocess.PIPE, check=True).stdout.decode() for f in ('apps/pe_tab.p', 'apps/pe.p'))
r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=(HEAD + core + MAIN).encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
if r.returncode: sys.exit('compile: ' + r.stderr.decode())
open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)

W = dict(BASE=0, SIZE=1, ERR=2, FORM=3, MACH=4, BITS=5, TYPE=6, SUB=7, DOTNET=8, SIGNED=9, NSEC=10, NDLL=11, NFN=12, NORD=13, ASKS=14, WARN=15,
         OVERLAY=16, ENT=17, TIME=18, ENTRY=19, IBASE=20, ISIZE=21, RELOC=22, INST=23, V_CO=29, V_PROD=30, V_DESC=31, V_VER=32, DAMAGED=33)
CL = genpe.CLASSES
WN = 'WX ENTRY PACKED FEWIMP NODEP TLS ADMIN ODD'.split()
src = open(os.path.join(ROOT, 'apps/pe.p')).read()
for k, v in W.items(): assert 'const PE_%s %d\n' % (k, v) in src, k
for i, c in enumerate(CL): assert 'const PEA_%s %d\n' % (c, 1 << i) in src, c
for i, c in enumerate(WN): assert 'const PEW_%s %d\n' % (c, 1 << i) in src, c

class Scan:
    def __init__(s, data):
        t = time.time()
        p = subprocess.run([exe], input=data, stdout=subprocess.PIPE, timeout=120)
        s.secs = time.time() - t; s.data = data
        s.fault = p.returncode != 0 or len(p.stdout) != 4096
        s.w = struct.unpack('<512Q', p.stdout) if not s.fault else [0] * 512
    def __getattr__(s, k): return s.w[W[k]]
    def asks(s): return {CL[i] for i in range(len(CL)) if s.ASKS >> i & 1}
    def warns(s): return {WN[i] for i in range(len(WN)) if s.WARN >> i & 1}
    def text(s, v, wide=0):
        o, n = v & 0xffffffff, v >> 32
        return s.data[o:o + n * 2].decode('utf-16le') if wide else s.data[o:o + n].decode('latin1')
    def why(s, c): i = CL.index(c); return s.text(s.w[64 + 2 * i]), s.text(s.w[65 + 2 * i])
    def dlls(s): return [(s.text(s.w[128 + 2 * i]), s.w[129 + 2 * i] & 0xffffffff) for i in range(min(s.NDLL, 96))]

# the same rule as apps/pe.p, written again here from apps/pe_api.txt
TAB = genpe.rows()
def classes(name, exact, prefix):
    key = genpe.norm(name) if exact == 0 else name.lower().encode()
    out = set()
    for h, c, k, n, _ in TAB:
        if k == exact and h == genpe.fnv(key): out.add(CL[c])
        if k == prefix and n <= len(key) and h == genpe.fnv(key[:n]): out.add(CL[c])
    return out
def asks_of(imports):
    out = set()
    for dll, fns in imports:
        d = dll[:-4] if len(dll) > 4 and dll[-4] == '.' else dll
        out |= classes(d, 2, 3)
        for f in fns:
            if isinstance(f, str): out |= classes(f, 0, 1)
    return out

from pemake import al, version, resources, build
# --- programs written here
for bits in (64, 32):
    imp = [('KERNEL32.dll', ['GetStdHandle', 'WriteFile', 'ExitProcess', 'LoadLibraryExW', 'VirtualAllocEx', '_lopen']), ('WS2_32.dll', [1, 2, 115]),
           ('ADVAPI32.dll', ['RegOpenKeyExW', 'RegisterServiceCtrlHandlerW']), ('USER32.dll', ['RegisterClassW', 'SetWindowsHookExA', 'GetClipboardData']),
           ('msvcrt.dll', ['_wfopen', 'printf', '_spawnvp', 'system'])]
    s = Scan(build(bits, imports=imp, delay=[('WININET.dll', ['InternetOpenUrlA'])]))
    want = asks_of(imp + [('WININET.dll', ['InternetOpenUrlA'])])
    check(not s.fault and s.FORM == 1 and s.BITS == bits and s.MACH == (2 if bits == 64 else 1) and s.TYPE == 1 and s.SUB == 3, '%d-bit console program is read as one' % bits)
    check(s.NDLL == 6 and s.NFN == 19 and s.NORD == 3 and s.dlls() == [(d, len(f)) for d, f in imp] + [('WININET.dll', 1)], '%d bits: 6 libraries, 19 functions, 3 of them by number, one asked for late' % bits)
    check(s.asks() == want == {'FILES', 'NET', 'REG', 'PROC', 'REACH', 'WATCH', 'DYN', 'GUI', 'CLIP'}, '%d bits: what it can ask for: %s' % (bits, ' '.join(sorted(s.asks()))))
    check(s.why('REG') == ('RegOpenKeyExW', 'ADVAPI32.dll') and s.why('REACH') == ('VirtualAllocEx', 'KERNEL32.dll') and s.why('NET')[1] in ('WS2_32.dll', 'WININET.dll') and s.why('FILES')[0] == 'WriteFile',
          '%d bits: each answer names the function that showed it (RegisterClassW is not the registry, VirtualAllocEx is not VirtualAlloc)' % bits)
    check(s.warns() == set() and s.RELOC == 1 and s.DAMAGED == 0 and s.OVERLAY == 0 and s.SIGNED == 0, '%d bits: nothing unusual in an ordinary program' % bits)

plain = [('KERNEL32.dll', ['ExitProcess', 'GetStdHandle', 'GetLastError', 'Sleep', 'GetTickCount', 'CloseHandle', 'HeapAlloc', 'HeapFree', 'GetProcessHeap', 'lstrlenW', 'SetLastError'])]
def one(what, want_warn, **k):
    s = Scan(build(imports=k.pop('imports', plain), **k)); check(not s.fault and s.warns() == want_warn, what + ': ' + (' '.join(sorted(s.warns())) or 'no warning')); return s
one('code that can be written to', {'WX'}, code_flags=0xe0000020)
one('a start outside the code', {'ENTRY'}, entry=0x3010)
rnd = random.Random(5).randbytes(40000)
s = one('code that looks random (packed or encrypted)', {'PACKED'}, code=rnd); check(7900 < s.ENT <= 8000, 'its randomness is measured as %.3f bits a byte (8 is the most)' % (s.ENT / 1000))
s = one('ordinary code', set(), code=open(exe, 'rb').read()[:30000]); check(4000 < s.ENT < 7000, 'real machine code measures %.3f bits a byte' % (s.ENT / 1000))
one('a section named UPX0 that is empty in the file', {'PACKED', 'WX'}, extra=[(b'UPX0', 0xe0000080, b'', 0x8000)])
one('hardly any imports, and it fetches the rest itself', {'FEWIMP'}, imports=[('KERNEL32.dll', ['LoadLibraryA', 'GetProcAddress'])])
one('built without the two usual protections', {'NODEP'}, dllch=0x8000)
one('code that runs before the start', {'TLS'}, tls=True)
man = b'<assembly><trustInfo><security><requestedPrivileges><requestedExecutionLevel level="requireAdministrator" uiAccess="false"/></requestedPrivileges></security></trustInfo></assembly>'
s = one('asks to run as administrator', {'ADMIN'}, res={24: man, 16: version('Example Company Ltd', 'Example Product', 'An example — for the test', (3, 14, 15, 926))})
check((s.text(s.V_CO, 1), s.text(s.V_PROD, 1), s.text(s.V_DESC, 1), s.V_VER) == ('Example Company Ltd', 'Example Product', 'An example — for the test', 3 << 48 | 14 << 32 | 15 << 16 | 926),
      'what the file says about itself: %s, %s, version %d.%d.%d.%d' % (s.text(s.V_CO, 1), s.text(s.V_PROD, 1), s.V_VER >> 48, s.V_VER >> 32 & 65535, s.V_VER >> 16 & 65535, s.V_VER & 65535))
s = one('a manifest that asks for nothing', set(), res={24: b'<assembly><asInvoker/></assembly>', 16: version(None, 'Only a product', None)})
check(s.V_CO == 0 and s.text(s.V_PROD, 1) == 'Only a product' and s.V_DESC == 0, 'a missing company name is reported as missing')
s = Scan(build(imports=plain, overlay=b'x' * 1000, cert=b'\x10' * 512)); check(s.SIGNED == 1 and s.OVERLAY == 1000 and s.INST == 0, 'a signature is seen (not checked), and 1000 bytes after the program are counted without it')
s = Scan(build(imports=plain, overlay=b'\0' * 4 + b'\xef\xbe\xad\xdeNullsoftInst' + b'z' * 5000)); check(s.INST == 1 and s.OVERLAY == 5020, 'an NSIS installer is recognised by what follows the program')
s = Scan(build(imports=plain, res={24: b'<assembly><assemblyIdentity name="JR.Inno.Setup" type="win32"/></assembly>'}, overlay=b'zlb\x1a' + b'q' * 900)); check(s.INST == 2, 'an Inno Setup installer is recognised by its manifest')
s = Scan(build(imports=plain, overlay=b'junk' * 9 + b'7z\xbc\xaf\x27\x1c' + b'\0' * 64)); check(s.INST == 3, 'a program that carries a 7z archive is reported as carrying one')
s = Scan(build(imports=[('mscoree.dll', ['_CorExeMain'])], dotnet=True)); check(s.DOTNET == 1 and 'FEWIMP' not in s.warns(), 'a .NET program is marked: its imports say nothing about it')
s = Scan(build(chars=0x2022, sub=2, imports=plain, entry=0)); check(s.TYPE == 2 and s.warns() == set(), 'a library (.dll) without a start of its own')
s = Scan(build(sub=1, imports=[('ntoskrnl.exe', ['IoCreateDevice'])])); check(s.TYPE == 3 and 'SYS' in s.asks(), 'a driver (.sys)')
s = Scan(build(mach=0xaa64, imports=plain)); check(s.MACH == 3, 'a program for ARM64')
s = Scan(build(imports=plain, relocs=False)); check(s.RELOC == 0, 'a program that must sit at one address says so')
s = Scan(build(imports=plain, bad_import_name=True)); check(not s.fault and s.DAMAGED == 1 and 'ODD' in s.warns(), 'a library name that is not text is reported as damage')
for name, data, form in (('MS-DOS program', b'MZ' + b'\x90' * 200, 2), ('16-bit Windows program', b'MZ' + b'\0' * 58 + struct.pack('<I', 64) + b'NE' + b'\0' * 100, 3),
                         ('Windows installer package (.msi)', bytes.fromhex('d0cf11e0a1b11ae1') + b'\0' * 600, 4), ('Linux program', open(exe, 'rb').read(), 5),
                         ('macOS program', bytes.fromhex('cffaedfe0700000103000000') + b'\0' * 200, 6), ('zip archive', b'PK\x03\x04' + b'\0' * 100, 7),
                         ('script', b'#!/bin/sh\necho hello\n', 8), ('text file', b'Hello, this is not a program.\n', 0), ('empty file', b'', 0), ('two bytes', b'MZ', 0)):
    s = Scan(data); check(not s.fault and s.FORM == form, 'a %s is told apart (form %d)' % (name, form))

# --- real programs, against pefile
# A machine can hold thousands (GitHub's do) and some keep pefile, which is Python, busy for many minutes. So: looking for them
# and reading them have an end, small ones come first, and what was left out is said. Our own reader gets no such mercy: see `slow`.
LOOK, READ, EACH = 20, 90, 10      # seconds: to look for programs, to read them all, and for pefile to read one
class Late(BaseException): pass      # not an Exception: pefile catches those itself
def late(*_): raise Late
signal.signal(signal.SIGALRM, late)
def programs():
    """every program under the places that have some, until the time is up; PE_FILES names more"""
    out = set(os.environ.get('PE_FILES', '').split()); end = time.time() + LOOK
    for top, ends in (('/usr/lib', ('.exe', '.efi')), ('/usr/local/lib', ('.exe',)), ('/opt', ('.exe',)), ('/usr/share', ('.exe',))):
        for d, _, fs in os.walk(top):
            if time.time() > end: return out
            out |= {os.path.join(d, f) for f in fs if f.endswith(ends)}
    return out
def first(f):
    try: return open(f, 'rb').read(4096)
    except OSError: return b''
# one of each: tools bring the same few along many times over, and not everything named .exe is a program
real = {(os.path.getsize(f), h): f for f in programs() for h in [first(f)] if h[:2] == b'MZ' and len(h) >= 64}
real = [f for _, f in sorted((k[0], f) for k, f in real.items())]; real = real[::max(1, len(real) // 60)][:60]      # small to large, spread over all sizes
try: import pefile
except ImportError: pefile = None
if not pefile: print('SKIP real programs: the pefile library is not installed (tools/setup.sh)')
elif not real: print('SKIP real programs: none on this machine (name some in PE_FILES)')
else:
    bad = []; seen = set(); n = left = 0; slow = 0.0; end = time.time() + READ
    for f in real:
        if time.time() > end: left += 1; continue
        d = open(f, 'rb').read()
        if d[:2] != b'MZ' or len(d) > 120 << 20 or hash(d) in seen: continue
        seen.add(hash(d))
        t = time.time(); s = Scan(d); slow = max(slow, time.time() - t)
        signal.alarm(EACH)
        try: pe = pefile.PE(data=d)
        except pefile.PEFormatError: continue
        except Late: left += 1; continue
        finally: signal.alarm(0)
        n += 1; imp = []
        for e in getattr(pe, 'DIRECTORY_ENTRY_IMPORT', []) + getattr(pe, 'DIRECTORY_ENTRY_DELAY_IMPORT', []):
            imp.append((e.dll.decode('latin1'), [i.name.decode('latin1') if i.name else (i.ordinal or 0) for i in e.imports]))
        strs = {}
        for fi in getattr(pe, 'FileInfo', []) or []:
            for x in fi:
                for st in getattr(x, 'StringTable', []): strs.update({k.decode(): v.decode() for k, v in st.entries.items()})
        want = dict(MACH={0x14c: 1, 0x8664: 2, 0xaa64: 3, 0x1c0: 4, 0x1c4: 4}.get(pe.FILE_HEADER.Machine, 0), BITS=64 if pe.OPTIONAL_HEADER.Magic == 0x20b else 32,
                    NSEC=len(pe.sections), ENTRY=pe.OPTIONAL_HEADER.AddressOfEntryPoint, IBASE=pe.OPTIONAL_HEADER.ImageBase, SUB=pe.OPTIONAL_HEADER.Subsystem,
                    NDLL=len(imp), NFN=sum(len(f) for _, f in imp), NORD=sum(isinstance(x, int) for _, f in imp for x in f),
                    SIGNED=int(pe.OPTIONAL_HEADER.DATA_DIRECTORY[4].Size > 0), DOTNET=int(pe.OPTIONAL_HEADER.DATA_DIRECTORY[14].VirtualAddress > 0))
        got = {k: getattr(s, k) for k in want}
        ok = not s.fault and got == want and s.asks() == asks_of(imp) and s.dlls() == [(dl, len(f)) for dl, f in imp][:96]
        for key, word in (('CompanyName', s.V_CO), ('ProductName', s.V_PROD), ('FileDescription', s.V_DESC)):
            ok = ok and s.text(word, 1) == strs.get(key, '')[:80]
        if not ok: bad.append((f, {k: (got[k], want[k]) for k in want if got[k] != want[k]}, s.asks() ^ asks_of(imp)))
    check(not bad, '%d real Windows programs on this machine read the same as pefile reads them%s' % (n, ''.join('\n     %s %s %s' % b for b in bad[:5])))
    print('     %d programs taken, %d left out because pefile took too long; our slowest answer took %.2f s' % (len(real), left, slow), flush=True)
    check(slow < 10, 'no real program keeps our reader busy')

# --- damaged files
rng = random.Random(1); base = [build(64, imports=imp, delay=[('WININET.dll', ['InternetOpenUrlA'])], res={24: man, 16: version('A', 'B', 'C')}, tls=True, overlay=b'o' * 300, cert=b'c' * 64),
                               build(32, imports=imp, res={16: version('A', 'B', 'C')})]
for f in real[:3]:
    d = open(f, 'rb').read()
    if len(d) < 400000: base.append(d)
N = int(os.environ.get('PE_FUZZ', '3000')); faults = 0; slow = 0.0; forms = {}
for i in range(N):
    d = bytearray(rng.choice(base)); k = rng.randrange(6)
    if k == 0:
        for _ in range(rng.randrange(1, 12)): d[rng.randrange(len(d))] = rng.randrange(256)
    elif k == 1:
        for _ in range(rng.randrange(1, 8)): d[rng.randrange(min(len(d), 0x400))] = rng.randrange(256)       # headers
    elif k == 2: d = d[:rng.randrange(len(d))]
    elif k == 3:
        o = rng.randrange(len(d) - 4); d[o:o + 4] = struct.pack('<I', rng.choice([0, 1, 0xffffffff, 0x7fffffff, 0x80000000, len(d), len(d) - 1, rng.randrange(1 << 32)]))
    elif k == 4:
        o = rng.randrange(0x40, min(len(d), 0x3000)) & ~3
        for j in range(o, min(o + rng.randrange(4, 400), len(d))): d[j] = 0xff
    else:
        a, b = rng.randrange(len(d)), rng.randrange(len(d)); n = rng.randrange(1, 300); d[a:a + n] = d[b:b + n]
    try: s = Scan(bytes(d))
    except subprocess.TimeoutExpired: faults += 1; continue
    faults += s.fault; slow = max(slow, s.secs); forms[s.FORM] = forms.get(s.FORM, 0) + 1
check(faults == 0 and slow < 20, '%d damaged programs: %d faults, the slowest answer took %.2f s (%d were still read as Windows programs)' % (N, faults, slow, forms.get(1, 0)))
# the worst case made on purpose: as many libraries and functions as the reader will look at
many = Scan(build(imports=[('L%d.dll' % i, ['CreateFileW'] * 300) for i in range(400)]))
check(not many.fault and many.secs < 20 and many.NDLL == 400, 'a program with 400 libraries and 120,000 imports is answered in %.2f s (looked at: %d)' % (many.secs, many.NFN))
print('\n%s' % ('ALL PASS' if not fails else '%d FAILED' % fails)); sys.exit(1 if fails else 0)
