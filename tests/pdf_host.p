; The PDF reader's file side (pkg/pdf, without its window) as a Linux program, for tests/test_pdf.py. Standard input: six
; numbers of 4 bytes (length of a typeface, length of a PDF file, what to do, and three for it), the typeface, the PDF file,
; then a name. What to do: 0 write what every page says ("PAGE n things letters pictures shapes", then its words);
; 1 sign page a at (b, c) points from its top left with the name, and write the file that results.
static IN 8388608
static OUT 64
static HX 64

fn afs_size ino:i64 -> i64
  x = static HX
  ret x.u64[ino]
endfn

fn afs_read ino:i64 off:i64 dst:buf n:i64 -> i64
  b = static IN
  x = static HX
  base = 24
  if ino == 2
    base = 24 + x.u64[1]
  end
  for i 0 n
    dst[i] = b[base + off + i]
  end
  ret n
endfn

const F_SMALL 2
const F_BODY 1
const F_ROWT 3
const F_H2 5
const F_H1 11
const F_MONO 4
const F_MONO2 10
const VKIND_FILE 1
const VKIND_DIR 2
fn sheet_clip x:i64 y:i64 w:i64 h:i64
endfn
fn sheet_put off:i64 s:buf -> i64
  ret 0
endfn
fn sheet_run x:i64 y:i64 col:i64 recs:buf
endfn
fn dt f:i64 x:i64 y:i64 s:buf col:i64 -> i64
  ret 0
endfn
fn dtw f:i64 s:buf -> i64
  ret 0
endfn
fn fasc f:i64 -> i64
  ret 0
endfn
fn afs_resolve cwd:i64 p:buf -> i64
  ret 0
endfn
fn vfs_find dir:i64 name:buf -> i64
  ret 0
endfn
fn vfs_make dir:i64 name:buf kind:i64 -> i64
  ret 0
endfn
fn vfs_kind i:i64 -> i64
  ret 0
endfn
fn vfs_name i:i64 dst:buf -> i64
  ret 0
endfn
fn vfs_list dir:i64 out:buf -> i64
  ret 0
endfn
fn imin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn
fn imax a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn
fn clamp v:i64 lo:i64 hi:i64 -> i64
  if v < lo
    ret lo
  end
  if v > hi
    ret hi
  end
  ret v
endfn

fn h_num v:i64 !os
  o = static OUT
  n = 0
  loop
    o[40 - n] = 48 + v % 10
    n += 1
    v = v / 10
    if v == 0
      break
    end
  end
  o[41] = 32
  st = 41 - n
  n1 = n + 1
  t = slice o st n1
  r = syscall 1 1 t
endfn

fn h_out s:buf !os
  off = 0
  n = len(s)
  while off < n
    m = imin(n - off, 65536)
    t = slice s off m
    r = syscall 1 1 t
    if r <= 0
      break
    end
    off += r
  end
endfn

fn main -> i64 !os
  b = static IN
  x = static HX
  o = static OUT
  f = static PDF_F
  tx = static PDF_TX
  sn = static PDF_SN
  n = 0
  loop
    t = slice b n 65536
    r = syscall 0 0 t
    if r <= 0
      break
    end
    n += r
    if n > 8300000
      break
    end
  end
  x.u64[1] = b.u32[0]
  x.u64[2] = b.u32[1]
  what = b.u32[2]
  if x.u64[2] > 4000000
    ret 3
  end
  face = tt_open(1)
  if face < 0
    ret 4
  end
  pdf_s(PDF_FAM, 0)
  pdf_s(PDF_FAM + 1, 0)
  pdf_s(PDF_FAM + 2, 0)
  pdf_s(PDF_NFONT, 0)
  m = x.u64[2]
  r = afs_read(2, 0, f, m)
  pdf_s(PDF_FLEN, m)
  if pdf_tables() == 0
    ret 5
  end
  if pdf_g(PDF_ENC) != 0
    ret 6
  end
  if pdf_pages() == 0
    ret 7
  end
  np = pdf_g(PDF_NPAGES)
  if what == 0
    for i 0 np
      ok = pdf_page_read(i)
      o.u64[0] = 0x2045474150
      t = slice o 0 5
      h_out(t)
      h_num(i + 1)
      h_num(pdf_g(PDF_ND))
      h_num(pdf_g(PDF_NT))
      h_num(pdf_g(PDF_NIMG))
      h_num(pdf_g(PDF_NPP))
      h_num(ok)
      o[0] = 10
      t = slice o 0 1
      h_out(t)
      k = pdf_g(PDF_NT)
      t = slice tx 0 k
      h_out(t)
      o[0] = 10
      t = slice o 0 1
      h_out(t)
    end
    ret 0
  end
  ; sign
  base = 24 + x.u64[1] + x.u64[2]
  k = imin(n - base, 90)
  for i 0 k
    sn[i] = b[base + i]
  end
  pdf_s(PDF_SNN, k)
  pdf_s(PDF_SGP, b.u32[3])
  pdf_s(PDF_SGX, b.u32[4] << 16)
  pdf_s(PDF_SGY, b.u32[5] << 16)
  pdf_s(PDF_SGF, face)
  e = pdf_sign_write()
  if e == 0
    ret 8
  end
  t = slice f 0 e
  h_out(t)
  ret 0
endfn
