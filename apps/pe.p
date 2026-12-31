; apps/pe.p: reads a Windows program (.exe, .dll, .sys) without running it, for the first steps of the install pipeline (docs/WINAPPS.md):
; what kind of file it is, which processor it is for, what its list of imports says it can ask Windows for, and what looks unusual.
; Whole numbers only, no allocation, every read bounded by the file and every loop by a fixed count, so a damaged or hostile file ends
; in an answer, never in a fault or an endless loop (tests/test_pe.py: against the `pefile` library, and thousands of damaged files).
;   pe_scan base size: the file's bytes are VD[base .. base + size). The answer is PE_FORM, and the words of PES below.
; What this can know is what the file says about itself. A program can fetch more code while it runs, so PE_ASKS is "at least", and
; the sealed box it is run in is what holds it to its rights, not this reading.
; Needs apps/pe_tab.p (tools/genpe.py) in front.
const PE_BASE 0
const PE_SIZE 1
; a read went past the end of the file
const PE_ERR 2
; 0 not known, 1 Windows program, 2 MS-DOS program, 3 16-bit Windows, 4 Windows installer package (.msi), 5 Linux program, 6 macOS
; program, 7 archive (zip, jar, apk), 8 script
const PE_FORM 3
const PEF_WIN 1
const PEF_DOS 2
const PEF_WIN16 3
const PEF_MSI 4
const PEF_ELF 5
const PEF_MACHO 6
const PEF_ZIP 7
const PEF_SCRIPT 8
; 1 x86 (32 bits), 2 x64, 3 ARM64, 4 ARM (32 bits), 0 another processor
const PE_MACH 4
const PE_BITS 5
; 1 program, 2 library, 3 driver
const PE_TYPE 6
; Windows' own number: 1 native, 2 with windows, 3 console
const PE_SUB 7
const PE_DOTNET 8
; carries a signature. Nothing here checks it
const PE_SIGNED 9
const PE_NSEC 10
const PE_NDLL 11
const PE_NFN 12
; functions asked for by number, whose names the file does not give
const PE_NORD 13
const PE_ASKS 14
const PE_WARN 15
; bytes after the program itself (an installer's files, mostly), without the signature
const PE_OVERLAY 16
; how random the busiest piece of code looks, in thousandths of a bit a byte: above about 7200 it is packed or encrypted
const PE_ENT 17
const PE_TIME 18
const PE_ENTRY 19
const PE_IBASE 20
const PE_ISIZE 21
; it can be placed at any address
const PE_RELOC 22
; 0 no, 1 NSIS installer, 2 Inno Setup installer, 3 carries an archive
const PE_INST 23
const PE_DLLCH 24
const PE_HDRS 25
const PE_OPT 26
const PE_NDIR 27
const PE_SECT 28
; what the file says about itself: place and length (in letters of two bytes) << 32 of company, product and description; the version as
; four numbers of 16 bits. Nothing proves any of it
const PE_V_CO 29
const PE_V_PROD 30
const PE_V_DESC 31
const PE_V_VER 32
; a place the headers named is outside the file
const PE_DAMAGED 33
const PE_R_OFF 34
const PE_R_LEN 35
const PE_OVAT 36
; for class c: word PE_EV + 2c the first function that showed it (place | length << 32, 0 when only the library did), PE_EV + 2c + 1 its library
const PE_EV 64
; the libraries, at most PE_DLLMAX: place | length << 32, then functions | classes << 32
const PE_DLLS 128
const PE_DLLMAX 96
; the bits of PE_ASKS, in the order of apps/pe_api.txt
const PEA_FILES 1
const PEA_NET 2
const PEA_REG 4
const PEA_PROC 8
const PEA_REACH 16
const PEA_WATCH 32
const PEA_SYS 64
const PEA_CRYPT 128
const PEA_DYN 256
const PEA_GUI 512
const PEA_SOUND 1024
const PEA_CLIP 2048
const PEA_GFX 4096
const PEA_CAPTURE 8192
const PEA_N 14
; the bits of PE_WARN
; code that can also be written to
const PEW_WX 1
; it starts outside its code
const PEW_ENTRY 2
; packed or encrypted: what it does cannot be read from the file
const PEW_PACKED 4
; hardly any imports, and it fetches the rest itself
const PEW_FEWIMP 8
; built without Windows' two usual protections (no-execute data, random addresses)
const PEW_NODEP 16
; runs code before its start
const PEW_TLS 32
; asks to run as administrator
const PEW_ADMIN 64
; the headers do not fit the file
const PEW_ODD 128
const PE_SECMAX 96
static PES 4096
; a section: address, size in memory, place in the file, bytes in the file, flags
static PESEC 3840
; the hash of the first i + 1 letters of the name last hashed
static PEHP 192
static PEHIST 2048

fn pe_get i:i64 -> i64
  s = static PES
  ret s.u64[i]
endfn

fn pe_set i:i64 v:i64
  s = static PES
  s.u64[i] = v
endfn

fn pe_u8 o:i64 -> i64
  s = static PES
  if o u>= s.u64[PE_SIZE]
    s.u64[PE_ERR] = 1
    ret 0
  end
  d = static VD
  ret d[s.u64[PE_BASE] + o]
endfn

fn pe_u16 o:i64 -> i64
  ret pe_u8(o) | (pe_u8(o + 1) << 8)
endfn

fn pe_u32 o:i64 -> i64
  ret pe_u16(o) | (pe_u16(o + 2) << 16)
endfn

fn pe_u64 o:i64 -> i64
  ret pe_u32(o) | (pe_u32(o + 4) << 32)
endfn

; where in the file the byte at address r of the loaded program is, or -1 (not in the file, or nowhere)
fn pe_rva r:i64 -> i64
  s = static PES
  if r u< s.u64[PE_HDRS]
    ret r
  end
  t = static PESEC
  n = s.u64[PE_NSEC]
  for i 0 n
    d = r - t.u64[i * 5]
    if d u< t.u64[i * 5 + 1]
      if d u< t.u64[i * 5 + 3]
        ret t.u64[i * 5 + 2] + d
      end
      ret -1
    end
  end
  ret -1
endfn

; the length of the name at o: letters, digits and signs up to a zero byte. 0 when it is empty, not text or longer than max
fn pe_strlen o:i64 max:i64 -> i64
  n = 0
  loop
    c = pe_u8(o + n)
    if c == 0 break
    if c < 33
      ret 0
    end
    if c > 126
      ret 0
    end
    n += 1
    if n > max
      ret 0
    end
  end
  ret n
endfn

; FNV-1a of the n bytes at o in lower case. PEHP keeps the hash of every start of up to 24 letters
fn pe_hash o:i64 n:i64 -> i64
  hp = static PEHP
  h = 0xcbf29ce484222325
  for i 0 n
    c = pe_u8(o + i)
    if c >= 65
      if c <= 90
        c += 32
      end
    end
    h = (h ^ c) * 0x100000001b3
    if i < 24
      hp.u64[i] = h
    end
  end
  ret h
endfn

; the classes of the name just hashed (h, n letters): kx is the kind for a whole name, kp for a start of one
fn pe_class h:i64 n:i64 kx:i64 kp:i64 -> i64
  pe_tab()
  t = static PETAB
  hp = static PEHP
  m = 0
  for i 0 PET_N
    v = t.u64[i * 2 + 1]
    k = (v >> 8) & 255
    if k == kx
      if t.u64[i * 2] == h
        m |= 1 << (v & 255)
      end
    end
    if k == kp
      l = v >> 16
      if l <= n
        if hp.u64[l - 1] == t.u64[i * 2]
          m |= 1 << (v & 255)
        end
      end
    end
  end
  ret m
endfn

; the classes in m were shown by the function at fo (fl letters, 0: by the library alone) of the library at lo (ll letters)
fn pe_note m:i64 fo:i64 fl:i64 lo:i64 ll:i64
  s = static PES
  s.u64[PE_ASKS] = s.u64[PE_ASKS] | m
  for c 0 PEA_N
    if ((m >> c) & 1) != 0
      e = PE_EV + c * 2
      take = 0
      if s.u64[e + 1] == 0
        take = 1
      end
      if s.u64[e] == 0
        if fl != 0
          take = 1
        end
      end
      if take != 0
        s.u64[e] = 0
        if fl != 0
          s.u64[e] = fo | (fl << 32)
        end
        s.u64[e + 1] = lo | (ll << 32)
      end
    end
  end
endfn

; one imported function, its name at fo
fn pe_fn fo:i64 lo:i64 ll:i64
  n = pe_strlen(fo, 250)
  if n == 0
    pe_set(PE_DAMAGED, 1)
    ret
  end
  ; without leading _ and without the A or W that says which kind of text it takes
  loop
    if n < 2 break
    if pe_u8(fo) != 95 break
    fo += 1
    n -= 1
  end
  m = n
  if n >= 2
    c = pe_u8(fo + n - 1)
    aw = 0
    if c == 65
      aw = 1
    end
    if c == 87
      aw = 1
    end
    if aw != 0
      p = pe_u8(fo + n - 2)
      if p >= 97
        if p <= 122
          m = n - 1
        end
      end
      if p >= 48
        if p <= 57
          m = n - 1
        end
      end
    end
  end
  h = pe_hash(fo, m)
  k = pe_class(h, m, 0, 1)
  if k != 0
    pe_note(k, fo, n, lo, ll)
  end
endfn

; one library: its name at place lo in the file (-1: nowhere), its list of functions at address tr
fn pe_lib lo:i64 tr:i64
  s = static PES
  nd = s.u64[PE_NDLL]
  s.u64[PE_NDLL] = nd + 1
  ll = 0
  dc = 0
  if lo >= 0
    ll = pe_strlen(lo, 120)
  end
  if ll == 0
    s.u64[PE_DAMAGED] = 1
    lo = 0
  else
    m = ll
    if ll > 4
      if pe_u8(lo + ll - 4) == 46
        m = ll - 4
      end
    end
    h = pe_hash(lo, m)
    dc = pe_class(h, m, 2, 3)
  end
  w = s.u64[PE_BITS] >> 3
  to = pe_rva(tr)
  cnt = 0
  if to < 0
    s.u64[PE_DAMAGED] = 1
  else
    loop
      if cnt >= 16384 break
      ; no file is looked at for longer than a real program could need
      if s.u64[PE_NFN] + cnt >= 65536 break
      v = pe_u32(to)
      top = v >> 31
      if w == 8
        hi = pe_u32(to + 4)
        top = hi >> 31
        if hi != 0
          if top == 0
            v = 0xffffffff
          end
        end
        if v == 0
          v = hi
        end
      end
      if v == 0 break
      if s.u64[PE_ERR] != 0 break
      to += w
      cnt += 1
      if top != 0
        s.u64[PE_NORD] = s.u64[PE_NORD] + 1
      else
        fo = pe_rva(v & 0x7fffffff)
        if fo < 0
          s.u64[PE_DAMAGED] = 1
        else
          pe_fn(fo + 2, lo, ll)
        end
      end
    end
  end
  s.u64[PE_NFN] = s.u64[PE_NFN] + cnt
  if dc != 0
    pe_note(dc, 0, 0, lo, ll)
  end
  if nd < PE_DLLMAX
    s.u64[PE_DLLS + nd * 2] = lo | (ll << 32)
    s.u64[PE_DLLS + nd * 2 + 1] = cnt | (dc << 32)
  end
endfn

fn pe_dir i:i64 -> i64
  s = static PES
  if i >= s.u64[PE_NDIR]
    ret 0
  end
  o = s.u64[PE_OPT] + 96 + i * 8
  if s.u64[PE_BITS] == 64
    o += 16
  end
  ret pe_u32(o)
endfn

fn pe_dirsz i:i64 -> i64
  s = static PES
  if i >= s.u64[PE_NDIR]
    ret 0
  end
  o = s.u64[PE_OPT] + 100 + i * 8
  if s.u64[PE_BITS] == 64
    o += 16
  end
  ret pe_u32(o)
endfn

; the imports, and those asked for only when first used
fn pe_imports
  r = pe_dir(1)
  if r != 0
    o = pe_rva(r)
    if o < 0
      pe_set(PE_DAMAGED, 1)
    else
      for i 0 1024
        nm = pe_u32(o + 12)
        ft = pe_u32(o + 16)
        if (nm | ft) == 0 break
        if pe_get(PE_ERR) != 0 break
        tr = pe_u32(o)
        if tr == 0
          tr = ft
        end
        pe_lib(pe_rva(nm), tr)
        o += 20
      end
    end
  end
  r = pe_dir(13)
  if r != 0
    o = pe_rva(r)
    if o >= 0
      for i 0 1024
        at = pe_u32(o)
        nm = pe_u32(o + 4)
        tr = pe_u32(o + 16)
        if (nm | tr) == 0 break
        if pe_get(PE_ERR) != 0 break
        if (at & 1) == 0
          ; an old form that holds addresses of the loaded program
          b = pe_get(PE_IBASE) & 0xffffffff
          nm = (nm - b) & 0xffffffff
          tr = (tr - b) & 0xffffffff
        end
        pe_lib(pe_rva(nm), tr)
        o += 32
      end
    end
  end
endfn

; log2 of x >= 1 with 16 bits after the point
fn pe_log2 x:i64 -> i64
  ip = 0
  y = x
  loop
    if y < 2 break
    y = y >> 1
    ip += 1
  end
  y = x
  if ip > 30
    y = x >> (ip - 30)
  else
    y = x << (30 - ip)
  end
  f = 0
  for i 0 16
    y = (y * y) >> 30
    f = f << 1
    if y >= 0x80000000
      f |= 1
      y = y >> 1
    end
  end
  ret (ip << 16) | f
endfn

; how random n bytes at o look, in thousandths of a bit a byte (8000: every byte value as often as every other). At most about a
; million bytes are looked at, spread evenly
fn pe_entropy o:i64 n:i64 -> i64
  hs = static PEHIST
  for i 0 256
    hs.u64[i] = 0
  end
  if n < 256
    ret 0
  end
  step = n >> 20
  if step < 1
    step = 1
  end
  m = n / step
  for i 0 m
    c = pe_u8(o + i * step)
    hs.u64[c] = hs.u64[c] + 1
  end
  sum = 0
  for i 0 256
    c = hs.u64[i]
    if c != 0
      sum += c * pe_log2(c)
    end
  end
  t = m * pe_log2(m) - sum
  ret (t / m) * 1000 >> 16
endfn

; in the n bytes at o: where the letters packed in w0, w1 and w2 start, or -1. ks is their number, + 256 for letters of one byte,
; + 512 for letters of two
fn pe_find o:i64 n:i64 w0:i64 w1:i64 w2:i64 ks:i64 -> i64
  kl = ks & 255
  st = ks >> 8
  last = n - kl * st
  p = 0
  c0 = w0 & 255
  while p <= last
    if pe_u8(o + p) == c0
      ok = 1
      for i 0 kl
        w = w0
        if i >= 8
          w = w1
        end
        if i >= 16
          w = w2
        end
        k = (w >> ((i & 7) * 8)) & 255
        if st == 2
          if pe_u16(o + p + i * 2) != k
            ok = 0
          end
        else
          if pe_u8(o + p + i) != k
            ok = 0
          end
        end
        if ok == 0 break
      end
      if ok != 0
        ret p
      end
    end
    p += st
  end
  ret -1
endfn

; in the resource folder at rel (counted from the start of the resources): the entry with number id, or the first one when id is -1.
; Its second word, or 0
fn pe_res_ent rel:i64 id:i64 -> i64
  ro = pe_get(PE_R_OFF)
  rl = pe_get(PE_R_LEN)
  if rel + 16 > rl
    ret 0
  end
  nn = pe_u16(ro + rel + 12)
  ni = pe_u16(ro + rel + 14)
  n = nn + ni
  if n > 4096
    n = 4096
  end
  for i 0 n
    e = rel + 16 + i * 8
    if e + 8 > rl
      ret 0
    end
    if id < 0
      ret pe_u32(ro + e + 4)
    end
    if pe_u32(ro + e) == id
      ret pe_u32(ro + e + 4)
    end
  end
  ret 0
endfn

; the first resource of kind ty: its place in the file, or -1; its length goes to PE_R word `into`
fn pe_res ty:i64 into:i64 -> i64
  pe_set(into, 0)
  a = pe_res_ent(0, ty)
  if (a >> 31) == 0
    ret -1
  end
  b = pe_res_ent(a & 0x7fffffff, -1)
  if (b >> 31) == 0
    ret -1
  end
  c = pe_res_ent(b & 0x7fffffff, -1)
  if c == 0
    ret -1
  end
  if (c >> 31) != 0
    ret -1
  end
  if c + 16 > pe_get(PE_R_LEN)
    ret -1
  end
  ro = pe_get(PE_R_OFF)
  o = pe_rva(pe_u32(ro + c))
  n = pe_u32(ro + c + 4)
  if o < 0
    ret -1
  end
  if o + n > pe_get(PE_SIZE)
    ret -1
  end
  pe_set(into, n)
  ret o
endfn

; the text that follows the key packed in w0 and w1 (kl letters) in the version block: place | letters << 32, or 0
fn pe_ver_text vo:i64 vn:i64 w0:i64 w1:i64 kl:i64 -> i64
  p = pe_find(vo, vn, w0, w1, 0, kl + 512)
  if p < 0
    ret 0
  end
  q = p + kl * 2
  if pe_u16(vo + q) != 0
    ret 0
  end
  q = (q + 2 + 3) & -4
  n = 0
  loop
    if q + n * 2 + 2 > vn break
    if pe_u16(vo + q + n * 2) == 0 break
    n += 1
    if n >= 80 break
  end
  if n == 0
    ret 0
  end
  ret (vo + q) | (n << 32)
endfn

; what the file says about itself, and what its manifest asks for
fn pe_resources
  r = pe_dir(2)
  if r == 0
    ret
  end
  o = pe_rva(r)
  n = pe_dirsz(2)
  if o < 0
    ret
  end
  if o + n > pe_get(PE_SIZE)
    n = pe_get(PE_SIZE) - o
  end
  pe_set(PE_R_OFF, o)
  pe_set(PE_R_LEN, n)
  vo = pe_res(16, PE_OVAT)
  vn = pe_get(PE_OVAT)
  if vo >= 0
    if vn > 16384
      vn = 16384
    end
    ; "CompanyName", "ProductName", "FileDescription"
    pe_set(PE_V_CO, pe_ver_text(vo, vn, 0x4e796e61706d6f43, 0x656d61, 11))
    pe_set(PE_V_PROD, pe_ver_text(vo, vn, 0x4e746375646f7250, 0x656d61, 11))
    pe_set(PE_V_DESC, pe_ver_text(vo, vn, 0x63736544656c6946, 0x6e6f6974706972, 15))
    ; the fixed block starts with 0xFEEF04BD
    if vn >= 92
      for i 0 16
        q = vo + 40 + i * 4
        if pe_u32(q) == 0xfeef04bd
          ms = pe_u32(q + 8)
          ls = pe_u32(q + 12)
          pe_set(PE_V_VER, (ms << 32) | ls)
          break
        end
      end
    end
  end
  mo = pe_res(24, PE_OVAT)
  mn = pe_get(PE_OVAT)
  if mo >= 0
    if mn > 65536
      mn = 65536
    end
    ; "requireAdministrator"
    if pe_find(mo, mn, 0x4165726975716572, 0x727473696e696d64, 0x726f7461, 20 + 256) >= 0
      pe_set(PE_WARN, pe_get(PE_WARN) | PEW_ADMIN)
    end
    ; "Nullsoft.NSIS", "Inno.Setup"
    if pe_find(mo, mn, 0x74666f736c6c754e, 0x5349534e2e, 0, 13 + 256) >= 0
      pe_set(PE_INST, 1)
    end
    if pe_find(mo, mn, 0x7465532e6f6e6e49, 0x7075, 0, 10 + 256) >= 0
      pe_set(PE_INST, 2)
    end
  end
  pe_set(PE_OVAT, 0)
endfn

; the name of section i is the kl letters packed in w
fn pe_secname i:i64 w:i64 kl:i64 -> i64
  o = pe_get(PE_SECT) + i * 40
  for j 0 kl
    if pe_u8(o + j) != ((w >> (j * 8)) & 255)
      ret 0
    end
  end
  ret 1
endfn

; the sections: kept for pe_rva, and looked at for what is unusual. The end of the last one in the file
fn pe_sections -> i64
  s = static PES
  t = static PESEC
  n = s.u64[PE_NSEC]
  so = s.u64[PE_SECT]
  size = s.u64[PE_SIZE]
  endf = s.u64[PE_HDRS]
  warn = 0
  ent = 0
  ep = s.u64[PE_ENTRY]
  epok = 0
  for i 0 n
    o = so + i * 40
    vs = pe_u32(o + 8)
    va = pe_u32(o + 12)
    rs = pe_u32(o + 16)
    ra = pe_u32(o + 20)
    fl = pe_u32(o + 36)
    if (fl & 0x80) != 0
      ; holds nothing in the file
      rs = 0
    end
    if ra + rs > size
      warn |= PEW_ODD
      if ra > size
        rs = 0
      else
        rs = size - ra
      end
    end
    if vs < rs
      vs = rs
    end
    t.u64[i * 5] = va
    t.u64[i * 5 + 1] = vs
    t.u64[i * 5 + 2] = ra
    t.u64[i * 5 + 3] = rs
    t.u64[i * 5 + 4] = fl
    if rs != 0
      if ra + rs > endf
        endf = ra + rs
      end
    end
    x = fl & 0x20000000
    if x != 0
      if (fl & 0x80000000) != 0
        warn |= PEW_WX
      end
      if (ep - va) u< vs
        epok = 1
      end
      if rs == 0
        if vs != 0
          ; code that is not in the file: it is unpacked into here
          warn |= PEW_PACKED
        end
      else
        e = pe_entropy(ra, rs)
        if e > ent
          ent = e
        end
      end
    end
    ; "UPX", ".aspack", ".vmp", ".themida", ".MPRESS", ".petite", ".enigma"
    if pe_secname(i, 0x585055, 3) != 0
      warn |= PEW_PACKED
    end
    if pe_secname(i, 0x6b63617073612e, 7) != 0
      warn |= PEW_PACKED
    end
    if pe_secname(i, 0x706d762e, 4) != 0
      warn |= PEW_PACKED
    end
    if pe_secname(i, 0x6164696d6568742e, 8) != 0
      warn |= PEW_PACKED
    end
    if pe_secname(i, 0x53534552504d2e, 7) != 0
      warn |= PEW_PACKED
    end
    if pe_secname(i, 0x6574697465702e, 7) != 0
      warn |= PEW_PACKED
    end
    if pe_secname(i, 0x616d67696e652e, 7) != 0
      warn |= PEW_PACKED
    end
  end
  if ent > 7200
    warn |= PEW_PACKED
  end
  s.u64[PE_ENT] = ent
  if n == 0
    warn |= PEW_ODD
  end
  if epok == 0
    if ep != 0
      warn |= PEW_ENTRY
    end
    if ep == 0
      if s.u64[PE_TYPE] == 1
        warn |= PEW_ENTRY
      end
    end
  end
  s.u64[PE_WARN] = s.u64[PE_WARN] | warn
  ret endf
endfn

; what follows the program in the file: a signature, an installer's files
fn pe_tail endf:i64
  s = static PES
  size = s.u64[PE_SIZE]
  ov = 0
  if endf < size
    ov = size - endf
  end
  co = pe_dir(4)
  cn = pe_dirsz(4)
  if cn != 0
    if co + cn <= size
      if co >= s.u64[PE_HDRS]
        s.u64[PE_SIGNED] = 1
        if co >= endf
          if ov >= cn
            ov -= cn
          end
        end
      end
    end
  end
  s.u64[PE_OVERLAY] = ov
  if ov >= 16
    n = ov
    if n > 65536
      n = 65536
    end
    ; "NullsoftInst", the start of a 7z, a cabinet or a zip archive
    if pe_find(endf, n, 0x74666f736c6c754e, 0x74736e49, 0, 12 + 256) >= 0
      s.u64[PE_INST] = 1
    end
    if s.u64[PE_INST] == 0
      a = pe_find(endf, n, 0x1c27afbc7a37, 0, 0, 6 + 256)
      if a < 0
        a = pe_find(endf, n, 0x4643534d, 0, 0, 4 + 256)
      end
      if a < 0
        a = pe_find(endf, n, 0x04034b50, 0, 0, 4 + 256)
      end
      if a >= 0
        s.u64[PE_INST] = 3
      end
    end
  end
endfn

; the headers of a Windows program at lf. 0, or 1 when they cannot be a program's
fn pe_headers lf:i64 -> i64
  s = static PES
  m = pe_u16(lf + 4)
  mach = 0
  if m == 0x14c
    mach = 1
  end
  if m == 0x8664
    mach = 2
  end
  if m == 0xaa64
    mach = 3
  end
  if m == 0x1c0
    mach = 4
  end
  if m == 0x1c4
    mach = 4
  end
  s.u64[PE_MACH] = mach
  nsec = pe_u16(lf + 6)
  s.u64[PE_TIME] = pe_u32(lf + 8)
  osz = pe_u16(lf + 20)
  ch = pe_u16(lf + 22)
  opt = lf + 24
  mg = pe_u16(opt)
  bits = 0
  if mg == 0x10b
    bits = 32
  end
  if mg == 0x20b
    bits = 64
  end
  if bits == 0
    ret 1
  end
  s.u64[PE_BITS] = bits
  s.u64[PE_OPT] = opt
  s.u64[PE_ENTRY] = pe_u32(opt + 16)
  if bits == 64
    s.u64[PE_IBASE] = pe_u64(opt + 24)
    s.u64[PE_NDIR] = pe_u32(opt + 108)
  else
    s.u64[PE_IBASE] = pe_u32(opt + 28)
    s.u64[PE_NDIR] = pe_u32(opt + 92)
  end
  if s.u64[PE_NDIR] > 16
    s.u64[PE_NDIR] = 16
  end
  ; no more directories than the header has room for
  room = 96
  if bits == 64
    room = 112
  end
  if osz < room
    s.u64[PE_NDIR] = 0
  else
    fit = (osz - room) >> 3
    if s.u64[PE_NDIR] > fit
      s.u64[PE_NDIR] = fit
    end
  end
  s.u64[PE_ISIZE] = pe_u32(opt + 56)
  hd = pe_u32(opt + 60)
  if hd > s.u64[PE_SIZE]
    hd = s.u64[PE_SIZE]
  end
  s.u64[PE_HDRS] = hd
  sub = pe_u16(opt + 68)
  s.u64[PE_SUB] = sub
  dc = pe_u16(opt + 70)
  s.u64[PE_DLLCH] = dc
  ty = 1
  if (ch & 0x2000) != 0
    ty = 2
  end
  if sub == 1
    ty = 3
  end
  s.u64[PE_TYPE] = ty
  if nsec > PE_SECMAX
    nsec = PE_SECMAX
    s.u64[PE_WARN] = PEW_ODD
  end
  s.u64[PE_NSEC] = nsec
  s.u64[PE_SECT] = opt + osz
  if (dc & 0x140) != 0x140
    s.u64[PE_WARN] = s.u64[PE_WARN] | PEW_NODEP
  end
  ret 0
endfn

; code that runs before the program's start
fn pe_tls
  r = pe_dir(9)
  if r == 0
    ret
  end
  o = pe_rva(r)
  if o < 0
    ret
  end
  cb = 0
  if pe_get(PE_BITS) == 64
    cb = pe_u64(o + 24)
  else
    cb = pe_u32(o + 12)
  end
  if cb == 0
    ret
  end
  q = pe_rva(cb - pe_get(PE_IBASE))
  if q < 0
    ret
  end
  if (pe_u32(q) | pe_u32(q + 4)) != 0
    pe_set(PE_WARN, pe_get(PE_WARN) | PEW_TLS)
  end
endfn

fn pe_scan base:i64 size:i64 -> i64
  s = static PES
  for i 0 512
    s.u64[i] = 0
  end
  s.u64[PE_BASE] = base
  s.u64[PE_SIZE] = size
  if size < 4
    ret 0
  end
  a = pe_u32(0)
  form = 0
  if (a & 0xffff) == 0x5a4d
    form = PEF_DOS
  end
  if a == 0x464c457f
    form = PEF_ELF
  end
  if a == 0xfeedface
    form = PEF_MACHO
  end
  if a == 0xfeedfacf
    form = PEF_MACHO
  end
  if a == 0xe011cfd0
    form = PEF_MSI
  end
  if a == 0x04034b50
    form = PEF_ZIP
  end
  if (a & 0xffff) == 0x2123
    form = PEF_SCRIPT
  end
  lf = 0
  if form == PEF_DOS
    if size >= 64
      lf = pe_u32(60)
      if lf u< size
        if lf + 24 <= size
          g = pe_u32(lf)
          if g == 0x4550
            form = PEF_WIN
          end
          if (g & 0xffff) == 0x454e
            form = PEF_WIN16
          end
        end
      end
    end
  end
  s.u64[PE_FORM] = form
  if form != PEF_WIN
    s.u64[PE_ERR] = 0
    ret form
  end
  if pe_headers(lf) != 0
    s.u64[PE_DAMAGED] = 1
    ret form
  end
  endf = pe_sections()
  if pe_dir(5) != 0
    s.u64[PE_RELOC] = 1
  end
  if pe_dir(14) != 0
    s.u64[PE_DOTNET] = 1
  end
  pe_imports()
  pe_resources()
  pe_tls()
  pe_tail(endf)
  if s.u64[PE_DOTNET] == 0
    if s.u64[PE_TYPE] == 1
      if s.u64[PE_NFN] < 10
        if (s.u64[PE_ASKS] & PEA_DYN) != 0
          s.u64[PE_WARN] = s.u64[PE_WARN] | PEW_FEWIMP
        end
      end
    end
  end
  if s.u64[PE_ERR] != 0
    s.u64[PE_DAMAGED] = 1
  end
  if s.u64[PE_DAMAGED] != 0
    s.u64[PE_WARN] = s.u64[PE_WARN] | PEW_ODD
  end
  ret form
endfn
