; apps/organise.p as a Linux program, for tests/test_organise.py. Standard input: a byte, how to sort (1 to 3); then for each entry a byte
; (0 a file, 1 a folder, 2 a file of the place, 3 a folder of the place), two bytes of month, a byte with the length of the name, the name.
; Standard output, a line for each: "e group" for an entry, "g what value count taken name" for a group.
static HIN 4194304
static HOUT 1048576
static HW 32
static HN 64
fn hput c:i64
  w = static HW
  d = static HOUT
  k = w.u64[0]
  d[k] = c
  w.u64[0] = k + 1
endfn
fn hnum v:i64
  if v < 0
    hput(45)
    v = 0 - v
  end
  if v >= 10
    hnum(v / 10)
  end
  hput(48 + v % 10)
endfn
fn main -> i64 !os
  s = static HIN
  got = 0
  loop
    room = 4194304 - got
    t = slice s got room
    r = syscall 0 0 t
    if r <= 0
      break
    end
    got += r
  end
  or_begin()
  at = 1
  while at < got
    k = s[at]
    m = s[at + 1] | (s[at + 2] << 8)
    n = s[at + 3]
    at += 4
    u = slice s at n
    if k >= 2
      or_seen(u, n, k - 2, at)
    else
      e = or_add(u, n, k, m | or_month(u, n))
    end
    at += n
  end
  gs = or_run(s[0])
  n = orb(0)
  for e 0 n
    hput(101)
    hput(32)
    hnum(or_of(e))
    hput(10)
  end
  nm = static HN
  for g 0 gs
    hput(103)
    hput(32)
    hnum(or_gkind(g))
    hput(32)
    v = or_gval(g)
    hnum(v)
    hput(32)
    hnum(or_gcount(g))
    l = or_gname(g, nm)
    hput(32)
    hnum(or_taken(nm, l))
    hput(32)
    for i 0 l
      hput(nm[i])
    end
    hput(10)
  end
  w = static HW
  n = w.u64[0]
  d = static HOUT
  at = 0
  while n > 0
    t = slice d at n
    r = syscall 1 1 t
    if r <= 0
      break
    end
    at += r
    n -= r
  end
  ret 0
endfn
