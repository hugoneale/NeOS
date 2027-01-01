; The search inside one file (apps/seek.p, its first part) as a Linux program, for tests/test_seek.py. Standard input: a byte with the
; length of the words, 24 bytes with them, then the file. Standard output: 160 bytes, the line found (as in SKS), or nothing.
; It must end whatever it is given.
static HIN 67108864
static HW 32
static ATB 256
static ZIP_NM 64
fn imin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn
fn files_lower c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn
fn afs_size f:i64 -> i64
  w = static HW
  ret w.u64[0]
endfn
fn afs_read f:i64 off:i64 d:buf n:i64 -> i64
  w = static HW
  s = static HIN
  if off < 0
    ret 0
  end
  m = imin(n, w.u64[0] - off)
  if m <= 0
    ret 0
  end
  for i 0 m
    d[i] = s[25 + off + i]
  end
  ret m
endfn
fn afs_write f:i64 off:i64 s:buf n:i64 -> i64
  ret 0
endfn

fn main -> i64 !os
  s = static HIN
  w = static HW
  got = 0
  loop
    room = 67108864 - got
    if room == 0
      break
    end
    t = slice s got room
    r = syscall 0 0 t
    if r <= 0
      break
    end
    got += r
  end
  w.u64[0] = got - 25
  n = s[0]
  q = static SKQ
  for i 0 n
    q[i] = files_lower(s[1 + i])
  end
  sk_set(SK_QN, n)
  zip_crc_init()
  m = seek_open(1)
  while m == 0
    m = seek_piece()
  end
  if m == 2
    o = static SKS
    r = syscall 1 1 o
  end
  ret 0
endfn
