; latedit.p: anything Lattice laid out can be changed by hand: put elsewhere among its neighbours, made wider or narrower, given more room,
; hidden. A change is a record beside the screen, not a change of the screen: who (surface and key), what, how much. It is laid over the tree
; before the solver runs, so the result is solved like everything else and cannot overlap, be too small to press or leave its container; and
; taking the record away brings back what NeOS ships. What asks for consent is locked (EF_LOCK), docs/DESIGN.md section 13.
; Compact P-Type (lowered by `p op`). Needs lattice.p and latmove.p.
;   le_apply(surface)            after the tree is said, before lm_solve
;   le_put(surface, key, LP_, v) a change; le_get what it is; le_undo() the last one back; le_reset(surface) all of them
const LE_N 192
static LET 6144          ; cells: 0 surface << 32 | key, + 1. 1 what (LP_). 2 how much. 3 free
const LU_N 64
static LEU 2064          ; what there was before the last changes, the same four cells, a ring; cell 256 how many changes there were, 257 how many can go back
const LP_PLACE 1         ; its place among its neighbours + 1
const LP_WIDE 2          ; wider by so many steps of 16 pixels (or narrower)
const LP_TALL 3
const LP_ROOM 4          ; steps of the scale more inside, and between
const LP_HIDE 5
const LP_GROW 6          ; its share of the room left over + 1

fn le_find who:i64 what:i64 -> i64
  t = static LET
  for j 0 LE_N
    if t.u64[j * 4] == who + 1
      if t.u64[j * 4 + 1] == what
        ret j * 4
      end
    end
  end
  ret 0 - 1
endfn
fn le_get s:i64 key:i64 what:i64 -> i64
  t = static LET
  o = le_find(s << 32 | key, what)
  if o < 0
    ret 0
  end
  ret t.u64[o + 2]
endfn
fn le_write who:i64 what:i64 v:i64 -> i64
  t = static LET
  o = le_find(who, what)
  if o < 0
    for j 0 LE_N
      if t.u64[j * 4] == 0
        o = j * 4
        break
      end
    end
    if o < 0
      ret 0
    end
    t.u64[o] = who + 1
    t.u64[o + 1] = what
  end
  t.u64[o + 2] = v
  if v == 0
    t.u64[o] = 0
  end
  ret 1
endfn
fn le_put s:i64 key:i64 what:i64 v:i64
  u = static LEU
  who = s << 32 | key
  was = le_get(s, key, what)
  if was == v
    ret
  end
  if le_write(who, what, v) == 0
    ret
  end
  o = (u.u64[256] & (LU_N - 1)) * 4
  u.u64[o] = who
  u.u64[o + 1] = what
  u.u64[o + 2] = was
  u.u64[256] += 1
  u.u64[257] = el_min(LU_N, u.u64[257] + 1)
  lm_kick(s)
endfn
fn le_undos -> i64
  u = static LEU
  ret u.u64[257]
endfn
fn le_undo
  u = static LEU
  if u.u64[257] == 0
    ret
  end
  u.u64[256] -= 1
  u.u64[257] -= 1
  o = (u.u64[256] & (LU_N - 1)) * 4
  r = le_write(u.u64[o], u.u64[o + 1], u.u64[o + 2])
  lm_kick(u.u64[o] >> 32)
endfn
fn le_reset s:i64
  t = static LET
  for j 0 LE_N
    if t.u64[j * 4] != 0
      if (t.u64[j * 4] - 1) >> 32 == s
        who = t.u64[j * 4] - 1
        le_put(s, who & 0xffffffff, t.u64[j * 4 + 1], 0)
      end
    end
  end
endfn
fn le_count s:i64 -> i64
  t = static LET
  n = 0
  for j 0 LE_N
    if t.u64[j * 4] != 0
      if (t.u64[j * 4] - 1) >> 32 == s
        n += 1
      end
    end
  end
  ret n
endfn
; the element of the tree with this key, or -1
fn le_at key:i64 -> i64
  n = el_count()
  for i 0 n
    if el_get(i, E_KEY) == key
      ret i
    end
  end
  ret 0 - 1
endfn
; how many elements stand before i in its container
fn le_place i:i64 -> i64
  up = el_get(i, E_UP)
  if up < 0
    ret 0
  end
  c = el_get(up, E_KID)
  n = 0
  while c >= 0
    if c == i
      ret n
    end
    n += 1
    c = el_get(c, E_NEXT)
  end
  ret n
endfn
; element i becomes number p of its container
fn le_move i:i64 p:i64
  up = el_get(i, E_UP)
  if up < 0
    ret
  end
  ; taken out
  c = el_get(up, E_KID)
  if c == i
    el(up, E_KID, el_get(i, E_NEXT))
  else
    while c >= 0
      if el_get(c, E_NEXT) == i
        el(c, E_NEXT, el_get(i, E_NEXT))
        break
      end
      c = el_get(c, E_NEXT)
    end
  end
  ; and put in
  c = el_get(up, E_KID)
  if p <= 0
    el(i, E_NEXT, c)
    el(up, E_KID, i)
    ret
  end
  if c < 0
    el(i, E_NEXT, 0 - 1)
    el(up, E_KID, i)
    ret
  end
  n = 1
  while n < p
    d = el_get(c, E_NEXT)
    if d < 0
      break
    end
    c = d
    n += 1
  end
  el(i, E_NEXT, el_get(c, E_NEXT))
  el(c, E_NEXT, i)
endfn
fn le_apply s:i64
  t = static LET
  for j 0 LE_N
    o = j * 4
    if t.u64[o] != 0
      if (t.u64[o] - 1) >> 32 == s
        i = le_at((t.u64[o] - 1) & 0xffffffff)
        if i >= 0
          if el_has(i, EF_LOCK) == 0
            le_one(i, t.u64[o + 1], t.u64[o + 2])
          end
        end
      end
    end
  end
endfn
fn le_one i:i64 what:i64 v:i64
  if what == LP_PLACE
    le_move(i, v - 1)
  end
  if what == LP_WIDE
    w = el_max(el_get(i, E_MW), el_max(0, el_get(i, E_IW)) + v * 16)
    if v < 0
      ; narrower: it may not grow over that either
      el(i, E_GROW, 0)
    end
    el(i, E_IW, el_min(w, 1600))
    if v > 0
      if el_leaf(i) == 0
        el(i, E_MW, el_get(i, E_MW) + v * 16)
      end
    end
  end
  if what == LP_TALL
    el(i, E_IH, el_min(1200, el_max(el_get(i, E_MH), el_get(i, E_IH) + v * 16)))
  end
  if what == LP_ROOM
    if el_leaf(i) == 0
      if el_get(i, E_GAP) != 0
        el(i, E_GAP, el_max(1, el_min(8, el_get(i, E_GAP) + v)))
      end
      if el_get(i, E_PX) != 0
        el(i, E_PX, el_max(1, el_min(8, el_get(i, E_PX) + v)))
      end
      if el_get(i, E_PY) != 0
        el(i, E_PY, el_max(1, el_min(8, el_get(i, E_PY) + v)))
      end
    end
  end
  if what == LP_GROW
    el(i, E_GROW, v - 1)
  end
  if what == LP_HIDE
    le_take(i)
  end
endfn
; out of its container: it is solved as if it were not there, and keeps its number in the list
fn le_take i:i64
  up = el_get(i, E_UP)
  if up < 0
    ret
  end
  le_move(i, 1000000)
  c = el_get(up, E_KID)
  if c == i
    el(up, E_KID, 0 - 1)
  end
  while c >= 0
    if el_get(c, E_NEXT) == i
      el(c, E_NEXT, 0 - 1)
    end
    c = el_get(c, E_NEXT)
  end
  el(i, E_FLAGS, el_get(i, E_FLAGS) | EF_GONE)
endfn
