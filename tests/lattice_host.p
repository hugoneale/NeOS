; Lattice (shell/lattice.p) as a Linux program, for tests/test_lattice.py. Standard input, all numbers of 8 bytes: for each tree how many
; elements, density, hit, how many sizes; for each element its container (-1) and the cells E_KIND to E_COLS as they stand in an element;
; for each size x, y, width, height, 0 for a height: as tall as the tree likes. Standard output: for each size and element x, y, width, height, form, off.
static HIN 16777216
static HOUT 33554432
fn el_lines i:i64 w:i64 -> i64
  a = el_get(i, E_IW)
  ret el_max(1, (a + el_max(1, w) - 1) / el_max(1, w))
endfn
fn main -> i64 !os
  s = static HIN
  d = static HOUT
  got = 0
  loop
    if got == 16777216 break
    left = 16777216 - got
    t = slice s got left
    r = syscall 0 0 t
    if r <= 0 break
    got += r
  end
  a = 0
  o = 0
  while a < got / 8
    n = s.u64[a]
    el_begin(s.u64[a + 1], s.u64[a + 2])
    sizes = s.u64[a + 3]
    a += 4
    for i 0 n
      up = s.u64[a]
      g = static ELG
      g.u64[1] = up + 1
      e = el_new(s.u64[a + 1], s.u64[a + 2])
      for k 5 20
        el(e, k, s.u64[a + 1 + k])
      end
      a += 21
    end
    for z 0 sizes
      h = s.u64[a + 3]
      if h == 0
        el_solve(s.u64[a], s.u64[a + 1], s.u64[a + 2], 4000)
        h = el_likes_h()
      end
      el_solve(s.u64[a], s.u64[a + 1], s.u64[a + 2], h)
      a += 4
      for i 0 n
        for k 0 4
          d.u64[o] = el_get(i, E_X + k)
          o += 1
        end
        d.u64[o] = el_get(i, E_FORM)
        d.u64[o + 1] = el_get(i, E_OFF)
        o += 2
      end
    end
  end
  p = 0
  while p < o * 8
    left = o * 8 - p
    u = slice d p left
    r = syscall 1 1 u
    if r <= 0 break
    p += r
  end
  ret 0
endfn
