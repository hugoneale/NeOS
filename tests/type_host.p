; The typeface engine (type/tt.p) as a Linux program, for tests/test_type.py. Standard input: a .ttf file. Arguments are not
; read: the test writes what it wants in front of the file as four numbers of 4 bytes each: size, made-up style, first byte, last byte.
; Standard output, for each byte: 8 bytes as tt_picture leaves them, 4 bytes of advance in 64ths, then the picture.
static IN 4194304
static OUT 8
static HX 64

fn afs_size ino:i64 -> i64
  x = static HX
  ret x.u64[0]
endfn

fn afs_read ino:i64 off:i64 dst:buf n:i64 -> i64
  b = static IN
  for i 0 n
    dst[i] = b[16 + off + i]
  end
  ret n
endfn

fn sheet_put off:i64 s:buf -> i64
  ret 1
endfn

fn sheet_run x:i64 y:i64 col:i64 s:buf
endfn

fn main -> i64 !os
  b = static IN
  o = static TTO
  w = static OUT
  x = static HX
  t = slice b 0 8
  n = 0
  loop
    t = slice b n 65536
    r = syscall 0 0 t
    if r <= 0
      break
    end
    n += r
    if n > 4000000
      break
    end
  end
  x.u64[0] = n - 16
  f = tt_open(1)
  if f < 0
    ret 2 - f
  end
  size = b.u32[0]
  st = b.u32[1]
  last = b.u32[3] + 1
  for c b.u32[2] last
    m = tt_picture(f, tt_glyph_of(f, c), size, st)
    t = slice o 0 8
    r = syscall 1 1 t
    w.u32[0] = tt_adv(f | (st << 8), size, c)
    t = slice w 0 4
    r = syscall 1 1 t
    if m > 8
      m8 = m - 8
      t = slice o 8 m8
      r = syscall 1 1 t
    end
  end
  ret 0
endfn
