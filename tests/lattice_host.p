; Lattice (shell/lattice.p) as a Linux program, for tests/test_lattice.py. Standard input, all numbers of 8 bytes: for each tree how many
; elements, density, hit, how many sizes; for each element its container (-1) and the cells EC_KIND to EC_COLS as they stand in an element;
; for each size x, y, width, height, 0 for a height: as tall as the tree likes. Standard output: for each size and element x, y, width, height, form, off.
; With motion (shell/latmove.p) y is the surface's number + 1000000 and x the time; the form is then how solid it is. A width below 0 is a change by
; hand (shell/latedit.p) of the element with that key: the height is LP_ * 256 + 128 + how much; LP_ 0 takes the last one back.
static HIN 16777216
static HCLK 8
fn mo_clock -> i64
  c = static HCLK
  ret c.u64[0]
endfn
fn h_tree a:i64 n:i64
  s = static HIN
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
endfn
fn le_other slot:i64
endfn
static HOUT 33554432
fn el_lines i:i64 w:i64 -> i64
  a = el_get(i, EC_IW)
  ret el_max(1, (a + el_max(1, w) - 1) / el_max(1, w))
endfn
fn h_out n:i64 form:i64 o:i64 -> i64
  d = static HOUT
  for i 0 n
    for k 0 4
      d.u64[o] = el_get(i, EC_X + k)
      o += 1
    end
    d.u64[o] = el_get(i, form)
    d.u64[o + 1] = el_get(i, EC_OFF)
    o += 2
  end
  ret o
endfn
fn h_move tree:i64 at_:i64 sf:i64 w:i64 h:i64 o:i64 -> i64
  s = static HIN
  c = static HCLK
  c.u64[0] = at_
  if w < 0
    what = h >> 8
    if what == 0
      le_undo()
    else
      le_put(sf, 0 - w, what, (h & 255) - 128)
    end
    ret o
  end
  n = s.u64[tree - 4]
  el_begin(s.u64[tree - 3], s.u64[tree - 2])
  h_tree(tree, n)
  le_apply(sf)
  lmo_solve(sf, 0, 0, w, h)
  ret h_out(n, EC_A, o)
endfn
; something that hangs on something: twelve numbers follow, its width, height, side, side now + 1, the anchor, the bounds. Six come out
fn h_float a:i64 o:i64 -> i64
  s = static HIN
  d = static HOUT
  el_anchor(s.u64[a + 4], s.u64[a + 5], s.u64[a + 6], s.u64[a + 7])
  el_bounds(s.u64[a + 8], s.u64[a + 9], s.u64[a + 10], s.u64[a + 11])
  el_float(s.u64[a], s.u64[a + 1], s.u64[a + 2], s.u64[a + 3], 0)
  for k 0 5
    d.u64[o + k] = el_at(k)
  end
  d.u64[o + 5] = 0
  ret o + 6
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
    tree = a
    h_tree(tree, n)
    a += n * 21
    for z 0 sizes
      x = s.u64[a]
      y = s.u64[a + 1]
      w = s.u64[a + 2]
      h = s.u64[a + 3]
      a += 4
      if y == 2000000
        o = h_float(a, o)
        a += 12
      else
        if y >= 1000000
          o = h_move(tree, x, y - 1000000, w, h, o)
        else
      if h == 0
        el_solve(x, y, w, 4000)
        h = el_likes_h()
      end
      el_solve(x, y, w, h)
        o = h_out(n, EC_FORM, o)
        end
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
