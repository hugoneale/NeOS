; latedit.p: anything Lattice laid out can be changed by hand: put elsewhere among its neighbours, made wider or narrower, given more room,
; hidden. A change is a record beside the screen, not a change of the screen: who (surface and key), what, how much. It is laid over the tree
; before the solver runs, so the result is solved like everything else and cannot overlap, be too small to press or leave its container; and
; taking the record away brings back what NeOS ships. What asks for consent is locked (EF_LOCK), docs/DESIGN.md section 13.
; Compact P-Type (lowered by `p op`). Needs lattice.p and latmove.p.
;   le_apply(surface)            after the tree is said, before lmo_solve
;   le_put(surface, key, LP_, v) a change; le_get what it is; le_undo() the last step back, le_redo() again; le_reset(surface) all of them
;   le_other(slot) is asked for when a step changed the whole look: shell/style.p puts that back, and keeps what there was in the same slot
const LE_N 512
static LET 16384         ; cells: 0 surface << 32 | key, + 1. 1 what (LP_). 2 how much. 3 free
const LU_N 256
static LEU 8192          ; what there was before the last changes, a ring: who, what, how much, and which step it belongs to
; cells: 0 goes up with every change, 1 the place in the ring, 2 how many can go back, 3 how many can be done again, 4 1 while the hand holds
; something (le_hold): all it does is one step, 5 the number of the step, 6 behind the last record in use, 7 how many records are about looks
static LEC 64
const LP_PLACE 1         ; its place among its neighbours + 1
const LP_WIDE 2          ; wider by so many steps of 16 pixels (or narrower)
const LP_TALL 3
const LP_ROOM 4          ; steps of the scale more inside, and between
const LP_HIDE 5
const LP_GROW 6          ; its share of the room left over + 1
; how it looks (shell/style.p). Kept under the thing itself, or under its kind (LS_KIND)
const LP_FILL 7          ; its colour + 1
const LP_FORM 8          ; how round its corners are, in pixels + 1; LR_PILL + 1: as round as it is high
const LP_CLEAR 9         ; how much shows through, in hundredths + 1
const LP_DEEP 10         ; its shadow: 1 none, 2 soft, 3 deep
const LP_SIZE 11         ; 1 small, 2 as it ships, 3 large
const LP_SHOW 12         ; of a button with a picture and a word: 1 the picture, 2 the word, 3 both
const LP_LOOK 13         ; never a record: a step in the ring that changed the numbers of the whole look (le_other)
const LR_PILL 255

fn lec k:i64 -> i64
  c = static LEC
  ret c.u64[k]
endfn
fn lec_set k:i64 v:i64
  c = static LEC
  c.u64[k] = v
endfn

fn le_find who:i64 what:i64 -> i64
  t = static LET
  n = lec(6)
  for j 0 n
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
    if v == 0
      ret 1
    end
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
    lec_set(6, el_max(lec(6), o / 4 + 1))
    lec_set(7, lec(7) + el_ge(what, LP_FILL))
  end
  t.u64[o + 2] = v
  lec_set(0, lec(0) + 1)
  if v == 0
    t.u64[o] = 0
    lec_set(7, lec(7) - el_ge(what, LP_FILL))
  end
  ret 1
endfn
; what there was goes into the ring. In a step that is being held only the first time, so that taking it back goes all the way
fn le_note who:i64 what:i64 was:i64
  u = static LEU
  if lec(4) == 0
    lec_set(5, lec(5) + 1)
  end
  g = lec(5)
  p = lec(1)
  n = lec(2)
  for k 0 n
    o = ((p - k - 1) & (LU_N - 1)) * 4
    if u.u64[o + 3] != g
      break
    end
    if u.u64[o] == who
      if u.u64[o + 1] == what
        ret
      end
    end
  end
  o = (p & (LU_N - 1)) * 4
  u.u64[o] = who
  u.u64[o + 1] = what
  u.u64[o + 2] = was
  u.u64[o + 3] = g
  lec_set(1, p + 1)
  lec_set(2, el_min(LU_N, n + 1))
  ; what was taken back is gone once something else is done
  lec_set(3, 0)
endfn
fn le_put s:i64 key:i64 what:i64 v:i64
  was = le_get(s, key, what)
  if was == v
    ret
  end
  if le_write(s << 32 | key, what, v) == 0
    ret
  end
  lmo_kick(s)
  le_note(s << 32 | key, what, was)
endfn
; from le_hold(1) to le_hold(0) everything is one step
fn le_hold on:i64
  if on != 0
    if lec(4) == 0
      lec_set(5, lec(5) + 1)
    end
  end
  lec_set(4, on)
endfn
fn le_held -> i64
  ret lec(4)
endfn
fn le_ver -> i64
  ret lec(0)
endfn
fn le_undos -> i64
  ret lec(2)
endfn
fn le_redos -> i64
  ret lec(3)
endfn
; the entry at o of the ring and what there is now change places
fn le_swap o:i64
  u = static LEU
  who = u.u64[o]
  what = u.u64[o + 1]
  if what == LP_LOOK
    le_other(u.u64[o + 2])
    lec_set(0, lec(0) + 1)
    ret
  end
  s = who >> 32
  was = le_get(s, who & 0xffffffff, what)
  r = le_write(who, what, u.u64[o + 2])
  u.u64[o + 2] = was
  lmo_kick(s)
endfn
fn le_undo
  u = static LEU
  g = 0 - 1
  while lec(2) > 0
    o = ((lec(1) - 1) & (LU_N - 1)) * 4
    if g < 0
      g = u.u64[o + 3]
    end
    if u.u64[o + 3] != g
      break
    end
    le_swap(o)
    lec_set(1, lec(1) - 1)
    lec_set(2, lec(2) - 1)
    lec_set(3, lec(3) + 1)
  end
endfn
fn le_redo
  u = static LEU
  g = 0 - 1
  while lec(3) > 0
    o = (lec(1) & (LU_N - 1)) * 4
    if g < 0
      g = u.u64[o + 3]
    end
    if u.u64[o + 3] != g
      break
    end
    le_swap(o)
    lec_set(1, lec(1) + 1)
    lec_set(2, lec(2) + 1)
    lec_set(3, lec(3) - 1)
  end
endfn
; all changes of a surface are taken away, in one step
fn le_reset s:i64
  t = static LET
  was = lec(4)
  le_hold(1)
  n = lec(6)
  for j 0 n
    if t.u64[j * 4] != 0
      if (t.u64[j * 4] - 1) >> 32 == s
        who = t.u64[j * 4] - 1
        le_put(s, who & 0xffffffff, t.u64[j * 4 + 1], 0)
      end
    end
  end
  lec_set(4, was)
endfn
; and those of one thing on it
fn le_clear s:i64 key:i64
  was = lec(4)
  le_hold(1)
  for what LP_PLACE LP_LOOK
    le_put(s, key, what, 0)
  end
  lec_set(4, was)
endfn
; whether there is any change at all
fn le_any -> i64
  t = static LET
  n = lec(6)
  for j 0 n
    if t.u64[j * 4] != 0
      ret 1
    end
  end
  ret 0
endfn
; whether anything at all has a look of its own: nearly always not, and then nobody has to ask further
fn le_looks -> i64
  ret lec(7)
endfn
fn le_count s:i64 -> i64
  t = static LET
  n = 0
  m = lec(6)
  for j 0 m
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
    if el_get(i, EC_KEY) == key
      ret i
    end
  end
  ret 0 - 1
endfn
; how many elements stand before i in its container
fn le_place i:i64 -> i64
  up = el_get(i, EC_UP)
  if up < 0
    ret 0
  end
  c = el_get(up, EC_KID)
  n = 0
  while c >= 0
    if c == i
      ret n
    end
    n += 1
    c = el_get(c, EC_NEXT)
  end
  ret n
endfn
; element i becomes number p of its container
fn le_move i:i64 p:i64
  up = el_get(i, EC_UP)
  if up < 0
    ret
  end
  ; taken out
  c = el_get(up, EC_KID)
  if c == i
    el(up, EC_KID, el_get(i, EC_NEXT))
  else
    while c >= 0
      if el_get(c, EC_NEXT) == i
        el(c, EC_NEXT, el_get(i, EC_NEXT))
        break
      end
      c = el_get(c, EC_NEXT)
    end
  end
  ; and put in
  c = el_get(up, EC_KID)
  if p <= 0
    el(i, EC_NEXT, c)
    el(up, EC_KID, i)
    ret
  end
  if c < 0
    el(i, EC_NEXT, 0 - 1)
    el(up, EC_KID, i)
    ret
  end
  n = 1
  while n < p
    d = el_get(c, EC_NEXT)
    if d < 0
      break
    end
    c = d
    n += 1
  end
  el(i, EC_NEXT, el_get(c, EC_NEXT))
  el(c, EC_NEXT, i)
endfn
fn le_apply s:i64
  t = static LET
  n = lec(6)
  for j 0 n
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
    w = el_max(el_get(i, EC_MW), el_max(0, el_get(i, EC_IW)) + v * 16)
    if v < 0
      ; narrower: it may not grow over that either
      el(i, EC_GROW, 0)
    end
    el(i, EC_IW, el_min(w, 1600))
    if v > 0
      if el_leaf(i) == 0
        el(i, EC_MW, el_get(i, EC_MW) + v * 16)
      end
    end
  end
  if what == LP_TALL
    el(i, EC_IH, el_min(1200, el_max(el_get(i, EC_MH), el_get(i, EC_IH) + v * 16)))
  end
  if what == LP_ROOM
    if el_leaf(i) == 0
      if el_get(i, EC_GAP) != 0
        el(i, EC_GAP, el_max(1, el_min(8, el_get(i, EC_GAP) + v)))
      end
      if el_get(i, EC_PX) != 0
        el(i, EC_PX, el_max(1, el_min(8, el_get(i, EC_PX) + v)))
      end
      if el_get(i, EC_PY) != 0
        el(i, EC_PY, el_max(1, el_min(8, el_get(i, EC_PY) + v)))
      end
    end
  end
  if what == LP_GROW
    el(i, EC_GROW, v - 1)
  end
  if what == LP_HIDE
    le_take(i)
  end
endfn
; out of its container: it is solved as if it were not there, and keeps its number in the list
fn le_take i:i64
  up = el_get(i, EC_UP)
  if up < 0
    ret
  end
  le_move(i, 1000000)
  c = el_get(up, EC_KID)
  if c == i
    el(up, EC_KID, 0 - 1)
  end
  while c >= 0
    if el_get(c, EC_NEXT) == i
      el(c, EC_NEXT, 0 - 1)
    end
    c = el_get(c, EC_NEXT)
  end
  el(i, EC_FLAGS, el_get(i, EC_FLAGS) | EF_GONE)
endfn

; for keeping them: cell k of record j: 0 the surface, -1 when the place is free, 1 the key, 2 what, 3 how much
fn le_rec j:i64 k:i64 -> i64
  t = static LET
  who = t.u64[j * 4] - 1
  if k == 0
    if who < 0
      ret 0 - 1
    end
    ret who >> 32
  end
  if k == 1
    ret who & 0xffffffff
  end
  ret t.u64[j * 4 + k - 1]
endfn
; the least and the most a hand can have done, side by side
fn le_least what:i64 -> i64
  if what >= LP_FILL
    ret 1
  end
  ret 0 - 40
endfn
fn le_most what:i64 -> i64
  if what == LP_FILL
    ret 0x1000000
  end
  if what == LP_CLEAR
    ret 101
  end
  if what >= LP_DEEP
    ret 3
  end
  ret 256
endfn
; a record as it was kept, how much + 4096. A file can hold anything: what no hand could have done is not taken
fn le_back s:i64 key:i64 what:i64 v:i64
  if s u> 65535
    ret
  end
  if key u> 0xffffff
    ret
  end
  if (what - 1) u>= LP_SHOW
    ret
  end
  v -= 4096
  if v < le_least(what)
    ret
  end
  if v > le_most(what)
    ret
  end
  r = le_write(s << 32 | key, what, v)
endfn
fn le_none
  t = static LET
  for j 0 LE_N
    t.u64[j * 4] = 0
  end
  lec_set(6, 0)
  lec_set(7, 0)
  lec_set(0, lec(0) + 1)
endfn
