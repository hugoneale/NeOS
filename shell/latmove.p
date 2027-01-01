; latmove.p: how what Lattice laid out gets from one arrangement to the next. A surface (a window, a bar, a panel) has ONE clock for each
; direction, and every element only remembers how far it was from its new place:
;     drawn = new + (old - new) * d(t)        d: from 1 to 0 as a spring that does not swing
; So whatever is true of both arrangements is true of every picture between them: nothing overlaps or leaves its container on the way, and
; a screen costs one curve and a few multiplications for each element. While a window is only dragged wider its elements follow the hand exactly.
; What stood side by side and will stand one above the other is the one case left: one direction goes first and makes the room (lmo_turn).
; tests/model/motion.py is the same in Python. Compact P-Type (lowered by `p op`). Needs lattice.p, and mo_clock from shell/motion.p.
;   lmo_solve(surface, x, y, w, h)     instead of el_solve: afterwards EC_X to EC_H are where to draw now, EC_A how solid (0 to 256), EC_TW and EC_TH
;                                     the size it is going to (words are broken for that one). The surface's number is above 0
;   lmo_busy(surface)                  1 while it moves
const LM_N 512
const LM_C 16
static LMT 65536         ; for each element: 0 surface << 32 | key, + 1. 1 its form. 2 to 5 how far its edges were from their place, in 256ths of a pixel;
                         ; 6 to 9 how fast they went, in 65536ths of a pixel a millisecond; 10 to 13 where its edges are to be; 14 when it came, 0
                         ; for always, LM_GONE | when it went; 15 last seen
const LM_S 32
static LMS 2048          ; for each surface, 8 cells: 0 its number, 1 since when it moves, 2 which direction goes first, 3 what it is made of, 4 last seen, 5 it is to move
static LMD 64            ; the curve sideways, in 65536ths: 0 what is left of the way, 1 what a speed adds, 2 and 3 the same for the speed itself. 4 to 7 downwards
const LM_W 1180          ; of 65536 a millisecond: there after a third of a second
const LM_FIRST 2097
const LM_WAIT 176
const LM_LONG 1200
const LM_GONE 0x4000000000000000
const LM_OUT 60          ; milliseconds to go, to wait before coming, to come
const LM_HOLD 190
const LM_IN 130

; e to the power of -u, both in 65536ths
fn lmo_exp u:i64 -> i64
  if u >= 786432
    ret 0
  end
  b = (u * 94548) >> 16              ; as a power of two
  n = b >> 16
  f = b & 65535
  p = 630
  p = ((p * f) >> 16) - 3638
  p = (sar(p * f, 16)) + 15743
  p = (sar(p * f, 16)) - 45426
  p = (sar(p * f, 16)) + 65536
  ret p >> n
endfn
; the curve after t milliseconds with speed w, into cells k to k + 3 of LMD
fn lmo_curve k:i64 t:i64 w:i64
  d = static LMD
  d.u64[k] = 65536
  d.u64[k + 1] = 0
  d.u64[k + 2] = 0
  d.u64[k + 3] = 65536 * (1 - el_ge(0 - 1, t))
  if t <= 0
    ret
  end
  e = lmo_exp(w * t)
  if t > LM_LONG
    e = 0
  end
  d.u64[k] = ((65536 + w * t) * e) >> 16
  d.u64[k + 1] = t * e
  d.u64[k + 2] = (w * w * t * e) >> 32
  d.u64[k + 3] = e - ((w * t * e) >> 16)
endfn
fn lmo_row key:i64 now:i64 -> i64
  t = static LMT
  h = key * 0x9e3779b97f4a7c15 >> 55
  free = 0 - 1
  old = 0 - 1
  for j 0 16
    o = ((h + j) & (LM_N - 1)) * LM_C
    if t.u64[o] == key + 1
      ret o
    end
    if t.u64[o] == 0
      if free < 0
        free = o
      end
    end
    if now - t.u64[o + 15] > old
      old = now - t.u64[o + 15]
      if free < 0
        if old > 2000
          free = o
        end
      end
    end
  end
  if free < 0
    free = (h & (LM_N - 1)) * LM_C
  end
  for k 0 LM_C
    t.u64[free + k] = 0
  end
  t.u64[free] = key + 1
  ret free
endfn
fn lmo_surf s:i64 now:i64 -> i64
  t = static LMS
  best = 0
  age = 0 - 1
  for j 0 LM_S
    o = j * 8
    if t.u64[o] == s
      ret o
    end
    if now - t.u64[o + 4] > age
      age = now - t.u64[o + 4]
      best = o
    end
    if t.u64[o] == 0
      best = o
      age = 0x7fffffffffff
    end
  end
  for k 0 8
    t.u64[best + k] = 0
  end
  t.u64[best] = s
  ret best
endfn
; the next lmo_solve of s moves everything to its new place, also when no form changed: after an edit
fn lmo_kick s:i64
  t = static LMS
  t.u64[lmo_surf(s, 0) + 5] = 1
endfn
fn lmo_edge i:i64 k:i64 -> i64
  a = el_get(i, EC_X + (k & 1))
  if k >= 2
    a += el_get(i, EC_W + (k & 1))
  end
  ret a
endfn
; which of a and b (lo and hi edges) comes first: 1, -1, or 0 when they share some of it
fn lmo_side alo:i64 ahi:i64 blo:i64 bhi:i64 -> i64
  if ahi <= blo
    ret 1
  end
  if bhi <= alo
    ret 0 - 1
  end
  ret 0
endfn
; 0: both directions together, 1: down first, 2: sideways first, 3: some need the one and some the other, so the new picture fades in.
; Cells 2 to 5 of every row hold where it is drawn now
fn lmo_turn n:i64 -> i64
  t = static LMT
  out = 0
  for i 0 n
    a = el_get(i, EC_ROW)
    if lmo_there(i) != 0
      j = i + 1
      while j < n
        if lmo_there(j) != 0
          b = el_get(j, EC_ROW)
          x0 = lmo_side(t.u64[a + 2] >> 8, t.u64[a + 4] >> 8, t.u64[b + 2] >> 8, t.u64[b + 4] >> 8)
          y0 = lmo_side(t.u64[a + 3] >> 8, t.u64[a + 5] >> 8, t.u64[b + 3] >> 8, t.u64[b + 5] >> 8)
          x1 = lmo_side(lmo_edge(i, 0), lmo_edge(i, 2), lmo_edge(j, 0), lmo_edge(j, 2))
          y1 = lmo_side(lmo_edge(i, 1), lmo_edge(i, 3), lmo_edge(j, 1), lmo_edge(j, 3))
          ; the same order in one direction before and after: that direction keeps them apart
          if (el_ge(x0 * x1, 1) | el_ge(y0 * y1, 1)) == 0
            if x0 * y1 != 0
              out |= 1
            else
              if y0 * x1 != 0
                out |= 2
              end
            end
          end
        end
        j += 1
      end
    end
  end
  ret out
endfn
; a leaf that was there before and still is
fn lmo_there i:i64 -> i64
  t = static LMT
  o = el_get(i, EC_ROW)
  if t.u64[o + 15] == 0
    ret 0
  end
  if t.u64[o + 14] >= LM_GONE
    ret 0
  end
  ret el_leaf(i) * (1 - el_get(i, EC_OFF))
endfn
; where edge k of row o is now, in 256ths of a pixel
fn lmo_at o:i64 k:i64 -> i64
  t = static LMT
  d = static LMD
  c = (k & 1) * 4
  ret t.u64[o + 10 + k] * 256 + sar(t.u64[o + 2 + k] * d.u64[c], 16) + sar(t.u64[o + 6 + k] * d.u64[c + 1], 24)
endfn
fn lmo_set since:i64 how:i64
  a = since
  b = since
  wa = LM_W
  wb = LM_W
  if how == 1
    a = since - LM_WAIT
    wb = LM_FIRST
  end
  if how == 2
    b = since - LM_WAIT
    wa = LM_FIRST
  end
  lmo_curve(0, a, wa)
  lmo_curve(4, b, wb)
endfn
; where edge k of an element that has just come starts from: the same part of its container as it is drawn now, so that it travels with it.
; Containers come before what is in them, so theirs is known
fn lmo_within i:i64 k:i64 -> i64
  t = static LMT
  e = lmo_edge(i, k)
  up = el_get(i, EC_UP)
  if up < 0
    ret e * 256
  end
  c = k & 1
  p = el_get(up, EC_ROW) + 2 + c
  lo = lmo_edge(up, c)
  ret t.u64[p] + (t.u64[p + 2] - t.u64[p]) * (e - lo) / el_max(1, lmo_edge(up, c + 2) - lo)
endfn
; a new arrangement begins: cells 2 to 5 of every row become where it is now, 6 to 9 how fast it goes now
fn lmo_go n:i64
  t = static LMT
  d = static LMD
  for i 0 n
    o = el_get(i, EC_ROW)
    for k 0 4
      c = (k & 1) * 4
      far = t.u64[o + 2 + k]
      v = t.u64[o + 6 + k]
      at_ = lmo_at(o, k)
      if el_ge(0, t.u64[o + 15]) + el_ge(t.u64[o + 14], LM_GONE) != 0
        at_ = lmo_within(i, k)
        v = 0
        far = 0
      end
      t.u64[o + 6 + k] = sar(v * d.u64[c + 3], 16) - sar(far * d.u64[c + 2], 8)
      t.u64[o + 2 + k] = at_
    end
  end
endfn
; and then how far that is from where it is to be
fn lmo_from n:i64 how:i64 now:i64
  t = static LMT
  for i 0 n
    o = el_get(i, EC_ROW)
    off = el_get(i, EC_OFF)
    for k 0 4
      at_ = t.u64[o + 2 + k]
      to = lmo_edge(i, k)
      if off != 0
        ; it goes where it stands
        to = sar(at_, 8)
      end
      far = at_ - to * 256
      if off + el_ge(how, 3) != 0
        far = 0
        t.u64[o + 6 + k] = 0
      end
      t.u64[o + 2 + k] = far
      if t.u64[o + 14] < LM_GONE
        t.u64[o + 10 + k] = to
      end
    end
    if how == 3
      if off == 0
        t.u64[o + 14] = now - LM_HOLD
      end
    end
  end
endfn
; element i as it is drawn now
fn lmo_put i:i64 now:i64 new:i64 wait:i64
  t = static LMT
  o = el_get(i, EC_ROW)
  el(i, EC_TW, el_get(i, EC_W))
  el(i, EC_TH, el_get(i, EC_H))
  when = t.u64[o + 14]
  a = 256
  if el_get(i, EC_OFF) == 0
    for k 0 4
      t.u64[o + 10 + k] = lmo_edge(i, k)
    end
    ; what comes waits until the others have made room
    if when >= LM_GONE
      when = now + wait
    end
    if t.u64[o + 15] == 0
      when = now + wait
    end
    if new != 0
      when = 0
    end
    if when != 0
      a = el_max(0, el_min(256, (now - when - LM_HOLD) * 256 / LM_IN))
    end
  else
    if when < LM_GONE
      when = LM_GONE | now
    end
    if new + el_ge(0, t.u64[o + 15]) != 0
      when = LM_GONE
    end
    a = el_max(0, 256 - (now - (when ^ LM_GONE)) * 256 / LM_OUT)
  end
  t.u64[o + 14] = when
  t.u64[o + 15] = now + el_ge(0, now)
  t.u64[o + 1] = el_get(i, EC_FORM)
  el(i, EC_A, a)
  x0 = sar(lmo_at(o, 0) + 128, 8)
  y0 = sar(lmo_at(o, 1) + 128, 8)
  el(i, EC_W, sar(lmo_at(o, 2) + 128, 8) - x0)
  el(i, EC_H, sar(lmo_at(o, 3) + 128, 8) - y0)
  el(i, EC_X, x0)
  el(i, EC_Y, y0)
endfn
static LMC 8
fn lmo_calm on:i64
  c = static LMC
  c.u64[0] = on
endfn
fn lmo_solve s:i64 x:i64 y:i64 w:i64 h:i64
  n = el_count()
  if n == 0
    ret
  end
  t = static LMT
  q = static LMS
  now = mo_clock()
  u = lmo_surf(s, now)
  ; not seen for a while: it begins as it is, nothing travels
  new = el_ge(now - q.u64[u + 4], 700)
  if q.u64[u + 4] == 0
    new = 1
  end
  for i 0 n
    o = lmo_row(s << 32 | el_get(i, EC_KEY), now)
    el(i, EC_ROW, o)
    el(i, EC_LAST, t.u64[o + 1] * (1 - new))
  end
  el_solve(0, 0, w, h)
  ; under Reduce motion every layout is simply there
  c = static LMC
  new |= c.u64[0]
  made = n
  for i 0 n
    made = (made ^ (el_get(i, EC_KEY) + (el_get(i, EC_FORM) << 32) + (el_get(i, EC_OFF) << 40) + (el_get(i, EC_NEXT) << 44))) * 0x100000001b3
  end
  if new != 0
    q.u64[u + 1] = now - 2 * LM_LONG
    q.u64[u + 2] = 0
  end
  lmo_set(now - q.u64[u + 1], q.u64[u + 2])
  if new == 0
    if (made ^ q.u64[u + 3]) | q.u64[u + 5] != 0
      lmo_go(n)
      how = lmo_turn(n)
      lmo_from(n, how, now)
      q.u64[u + 1] = now
      q.u64[u + 2] = how
      lmo_set(0, how)
    end
  end
  q.u64[u + 3] = made
  q.u64[u + 4] = now + el_ge(0, now)
  q.u64[u + 5] = 0
  wait = 0
  if (q.u64[u + 2] + 1) & 2 != 0
    wait = LM_WAIT
  end
  for i 0 n
    lmo_put(i, now, new, wait)
    el(i, EC_X, el_get(i, EC_X) + x)
    el(i, EC_Y, el_get(i, EC_Y) + y)
  end
endfn
fn lmo_busy s:i64 -> i64
  q = static LMS
  for j 0 LM_S
    if q.u64[j * 8] == s
      ret el_ge(LM_WAIT * el_ge(q.u64[j * 8 + 2], 1) + 260, mo_clock() - q.u64[j * 8 + 1])
    end
  end
  ret 0
endfn
