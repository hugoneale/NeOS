; tests/vfs_walk.p: the apps' file tree (apps/vfs.p) under random use, checked byte for byte. tests/test_vfs.py builds it with a small
; arena, so that it fills up and has to close its gaps many times. Compact P-Type.
const G_TICK 0
static OUT 64
static MV 16384
static BUFW 8192
static BUFR 8192
static RN 8
static LS 16384
fn gget k:i64 -> i64
  ret 0
endfn
fn pst_bump -> i64
  ret 1
endfn
fn pst_drop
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
fn uw_eq a:buf n:i64 b:buf m:i64 -> i64
  if n != m
    ret 0
  end
  for i 0 n
    if a[i] != b[i]
      ret 0
    end
  end
  ret 1
endfn
fn rnd n:i64 -> i64
  r = static RN
  v = (r.u64[0] * 1103515245 + 12345) & 0x7fffffff
  r.u64[0] = v
  ret (v >> 8) % n
endfn
; the name of file k in NM: "f" and four digits
static NM 32
fn nset k:i64
  b = static NM
  b[0] = 102
  b[1] = 48 + k / 1000 % 10
  b[2] = 48 + k / 100 % 10
  b[3] = 48 + k / 10 % 10
  b[4] = 48 + k % 10
endfn
fn pat k:i64 v:i64 i:i64 -> i64
  ret (k * 7 + v * 13 + i * 31 + (i >> 8)) & 255
endfn
; model words for file k: inode, version, size
fn m k:i64 w:i64 -> i64
  t = static MV
  ret t.u64[k * 3 + w]
endfn
fn mset k:i64 w:i64 v:i64
  t = static MV
  t.u64[k * 3 + w] = v
endfn
fn check n:i64 -> i64
  b = static BUFR
  for k 0 n
    i = m(k, 0)
    if i != 0
      sz = m(k, 2)
      if afs_size(i) != sz
        ret 1000 + k
      end
      s = slice b 0 sz
      if afs_read(i, 0, s, sz) != sz
        ret 2000 + k
      end
      for q 0 sz
        if b[q] != pat(k, m(k, 1), q)
          ret 3000 + k
        end
      end
    end
  end
  ret 0
endfn
fn put k:i64 v:i64 sz:i64 whole:i64 -> i64
  b = static BUFW
  for q 0 sz
    b[q] = pat(k, v, q)
  end
  s = slice b 0 sz
  if whole != 0
    ret afs_put(m(k, 0), s, sz)
  end
  ret 1
endfn
; the number of refusals for want of room; below 0 when something is wrong
fn walk n:i64 steps:i64 -> i64
  nb = static NM
  s = slice nb 0 5
  full = 0
  for t 0 steps
    k = rnd(n)
    nset(k)
    i = m(k, 0)
    what = rnd(8)
    if i == 0
      i = vfs_make(1, s, VKIND_FILE)
      if i == 0
        ret 0 - 1
      end
      mset(k, 0, i)
      mset(k, 1, 0)
      mset(k, 2, 0)
      what = 7
    end
    if what == 0
      if vfs_remove(i) != 1
        ret 0 - 2
      end
      mset(k, 0, 0)
    end
    if what == 1
      ; a copy under the name of a file that is not there
      j = rnd(n)
      if m(j, 0) == 0
        nset(j)
        c = vfs_copy(i, 1, s)
        if c == 0
          full += 1
          if vfs_find(1, s) != 0
            ret 0 - 3
          end
        else
          ; it holds what the first one held: read it back, then make it its own
          if afs_size(c) != m(k, 2)
            ret 0 - 4
          end
          mset(j, 0, c)
          mset(j, 1, 0)
          mset(j, 2, 0)
          vfs_trunc(c, 0)
        end
      end
    end
    if what > 4
      v = t & 1023
      sz = rnd(6000)
      if put(k, v, sz, 1) == 0
        full += 1
      else
        mset(k, 1, v)
        mset(k, 2, sz)
      end
    end
    if t % 50 == 0
      r = check(n)
      if r != 0
        ret 0 - r
      end
    end
  end
  r = check(n)
  ret full - r * 1000000
endfn
fn say v:i64 !os
  b = static OUT
  if v < 0
    b[0] = 45
    v = 0 - v
  else
    b[0] = 32
  end
  for i 0 12
    b[12 - i] = 48 + v % 10
    v = v / 10
  end
  b[13] = 10
  s = slice b 0 14
  r = syscall 1 1 s
endfn
fn main -> i64 !os
  vset(1, V_KIND, VKIND_DIR)
  r = static RN
  r.u64[0] = 42
  say(walk(60, 20000))
  ; every place in the table, then the list in order
  nb = static NM
  s = slice nb 0 5
  for k 0 60
    if m(k, 0) != 0
      z = vfs_remove(m(k, 0))
    end
  end
  made = 0
  for k 0 VMAXINO
    nset((k * 1237) % 2048)
    if vfs_make(1, s, VKIND_FILE) != 0
      made += 1
    end
  end
  say(made)
  l = static LS
  n = vfs_list(1, l)
  bad = 0
  for k 1 n
    if vless(l.u64[k], l.u64[k - 1]) != 0
      bad += 1
    end
  end
  say(n)
  say(bad)
  ret 0
endfn
