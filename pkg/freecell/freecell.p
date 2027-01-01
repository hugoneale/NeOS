; pkg/freecell: FreeCell. All 52 cards lie open in eight columns. Build the four suits up from the ace; in the columns build
; down, red on black. Four free places hold one card each, and a run of cards moves at once when the free places and empty
; columns would let you move it card by card.
; A press picks a card up, a press on a place puts it down; a second press on the same card sends it home, or to a free place.
; Cells: the piles are 0 to 3 the free places, 4 to 7 the suits, 8 to 15 the columns. The cards stand in cells FRC_C on, pile
; after pile, each from its bottom card up; a card is suit * 13 + rank (games/kit.p).
const FRC_ST 0       ; 0 nothing dealt, 1 playing, 2 won
const FRC_T0 1
const FRC_SECS 2
const FRC_SELP 3
const FRC_SELI 4
const FRC_SEED 5     ; what this deal was shuffled from, for "Same deal"
const FRC_HINT 7
const FRC_MSG 8      ; 1 no move left, 2 not enough room
const FRC_CURP 9
const FRC_CURI 10
const FRC_MOVES 16
const FRC_N 18       ; 18 to 33: how many cards each pile holds
const FRC_C 36
const FRC_UN 72
static FRC_D 64
static FRC_L 64

fn frc_n win:i64 p:i64 -> i64
  ret as_get(win, FRC_N + p)
endfn

fn frc_at win:i64 p:i64 -> i64
  o = FRC_C
  for i 0 p
    o += as_get(win, FRC_N + i)
  end
  ret o
endfn

fn frc_get win:i64 p:i64 i:i64 -> i64
  ret as_get(win, frc_at(win, p) + i)
endfn

fn frc_top win:i64 p:i64 -> i64
  n = frc_n(win, p)
  if n == 0
    ret 0 - 1
  end
  ret frc_get(win, p, n - 1)
endfn

fn frc_rm win:i64 p:i64 i:i64 -> i64
  at = frc_at(win, p) + i
  c = as_get(win, at)
  k = at
  while k < FRC_C + 51
    as_set(win, k, as_get(win, k + 1))
    k += 1
  end
  as_set(win, FRC_N + p, frc_n(win, p) - 1)
  ret c
endfn

fn frc_add win:i64 p:i64 c:i64
  at = frc_at(win, p) + frc_n(win, p)
  k = FRC_C + 51
  while k > at
    as_set(win, k, as_get(win, k - 1))
    k -= 1
  end
  as_set(win, at, c)
  as_set(win, FRC_N + p, frc_n(win, p) + 1)
endfn

; deal from seed; 0 takes a new one from the clock
fn frc_deal win:i64 seed:i64
  d = static FRC_D
  if seed == 0
    gm_tseed()
    seed = gm_rand(999999) + 1
  end
  gm_seed(seed)
  for i 0 52
    d[i] = i
  end
  gm_shuffle(d, 52)
  for i 0 126
    as_set(win, i, 0)
  end
  as_set(win, FRC_SEED, seed)
  ; column c gets cards c, c + 8, c + 16 ...: dealt in rows, as on a table
  k = 0
  for c 0 8
    i = c
    while i < 52
      as_set(win, FRC_C + k, d[i])
      k += 1
      i += 8
    end
    m = 6
    if c < 4
      m = 7
    end
    as_set(win, FRC_N + 8 + c, m)
  end
  as_set(win, FRC_ST, 1)
  gm_undo_reset(win)
endfn

fn frc_init win:i64
  frc_deal(win, 0)
endfn

fn frc_secs win:i64 -> i64
  if as_get(win, FRC_ST) == 2
    ret as_get(win, FRC_SECS)
  end
  t0 = as_get(win, FRC_T0)
  if t0 == 0
    ret 0
  end
  ret (gget(G_TICK) - t0) / 30
endfn

; may card c lie on card t in a column
fn frc_fits c:i64 t:i64 -> i64
  if ((t / 13) ^ (c / 13)) & 1 == 0
    ret 0
  end
  if t % 13 == c % 13 + 1
    ret 1
  end
  ret 0
endfn

fn frc_can_home win:i64 c:i64 f:i64 -> i64
  t = frc_top(win, f)
  if t < 0
    if c % 13 == 0
      ret 1
    end
    ret 0
  end
  if t / 13 != c / 13
    ret 0
  end
  if t % 13 + 1 == c % 13
    ret 1
  end
  ret 0
endfn

fn frc_home_for win:i64 c:i64 -> i64
  for f 4 8
    if frc_can_home(win, c, f) != 0
      ret f
    end
  end
  ret 0
endfn

; do the cards of column p from i up form a run
fn frc_run win:i64 p:i64 i:i64 -> i64
  n = frc_n(win, p)
  at = frc_at(win, p)
  k = i
  while k + 1 < n
    if frc_fits(as_get(win, at + k + 1), as_get(win, at + k)) == 0
      ret 0
    end
    k += 1
  end
  ret 1
endfn

; how many cards may move at once to column q
fn frc_room win:i64 q:i64 -> i64
  r = 1
  for p 0 4
    if frc_n(win, p) == 0
      r += 1
    end
  end
  for p 8 16
    if p != q
      if frc_n(win, p) == 0
        r = r * 2
      end
    end
  end
  ret r
endfn

fn frc_before win:i64
  gm_undo_push(win, FRC_MOVES, FRC_UN)
  if as_get(win, FRC_T0) == 0
    as_set(win, FRC_T0, gget(G_TICK) | 1)
    gm_begin(GM_FREECELL)
  end
endfn

; how many cards of the suits of the other colour are home at least: a card up to one above that is needed by nobody
fn frc_safe win:i64 c:i64 -> i64
  rk = c % 13
  if rk < 2
    ret 1
  end
  for f 4 8
    t = frc_top(win, f)
    lo = 0
    if t >= 0
      lo = t % 13 + 1
    end
    ; which suit lies on f: that of its top card; an empty pile may be any suit, so it counts as nothing home
    other = 1
    if t >= 0
      if ((t / 13) ^ (c / 13)) & 1 == 0
        other = 0
      end
    end
    if other != 0
      if lo < rk
        ret 0
      end
    end
  end
  ; both suits of the other colour must have a pile at all
  cnt = 0
  for f 4 8
    t = frc_top(win, f)
    if t >= 0
      if ((t / 13) ^ (c / 13)) & 1 != 0
        cnt += 1
      end
    end
  end
  if cnt < 2
    ret 0
  end
  ret 1
endfn

fn frc_after win:i64
  as_set(win, FRC_MOVES, as_get(win, FRC_MOVES) + 1)
  as_set(win, FRC_SELP, 0)
  as_set(win, FRC_HINT, 0)
  as_set(win, FRC_MSG, 0)
  ; cards nobody needs any more go home by themselves
  loop
    did = 0
    for p 0 16
      go = 1
      if p >= 4
        if p < 8
          go = 0
        end
      end
      t = frc_top(win, p)
      if t < 0
        go = 0
      end
      if go != 0
        f = frc_home_for(win, t)
        if f != 0
          if frc_safe(win, t) != 0
            frc_add(win, f, frc_rm(win, p, frc_n(win, p) - 1))
            did = 1
          end
        end
      end
    end
    if did == 0
      break
    end
  end
  for p 8 16
    if as_get(win, FRC_CURP) == p + 1
      as_set(win, FRC_CURI, clamp(as_get(win, FRC_CURI), 0, imax(frc_n(win, p) - 1, 0)))
    end
  end
  if frc_n(win, 4) + frc_n(win, 5) + frc_n(win, 6) + frc_n(win, 7) == 52
    as_set(win, FRC_SECS, frc_secs(win))
    as_set(win, FRC_ST, 2)
    gm_win(GM_FREECELL, as_get(win, FRC_SECS), 0)
  end
endfn

; may card i of pile p, with what lies on it, go to pile q: 1 yes, 0 no, 2 only for want of free places
fn frc_may win:i64 p:i64 i:i64 q:i64 -> i64
  if p == q
    ret 0
  end
  if p >= 4
    if p < 8
      ret 0
    end
  end
  n = frc_n(win, p)
  if i < 0
    ret 0
  end
  if i >= n
    ret 0
  end
  c = frc_get(win, p, i)
  k = n - i
  if q < 4
    if k != 1
      ret 0
    end
    if frc_n(win, q) != 0
      ret 0
    end
    ret 1
  end
  if q < 8
    if k != 1
      ret 0
    end
    ret frc_can_home(win, c, q)
  end
  if p >= 8
    if frc_run(win, p, i) == 0
      ret 0
    end
  end
  t = frc_top(win, q)
  if t >= 0
    if frc_fits(c, t) == 0
      ret 0
    end
  end
  if k > frc_room(win, q)
    ret 2
  end
  ret 1
endfn

fn frc_try win:i64 p:i64 i:i64 q:i64 -> i64
  m = frc_may(win, p, i, q)
  if m == 2
    as_set(win, FRC_MSG, 2)
    ret 0
  end
  if m == 0
    ret 0
  end
  frc_before(win)
  k = frc_n(win, p) - i
  for j 0 k
    frc_add(win, q, frc_rm(win, p, i))
  end
  frc_after(win)
  ret 1
endfn

fn frc_pick win:i64 p:i64 i:i64
  if as_get(win, FRC_ST) != 1
    ret
  end
  as_set(win, FRC_HINT, 0)
  as_set(win, FRC_MSG, 0)
  n = frc_n(win, p)
  if p < 8
    i = n - 1
  end
  sp = as_get(win, FRC_SELP)
  if sp != 0
    sp -= 1
    si = as_get(win, FRC_SELI)
    as_set(win, FRC_SELP, 0)
    if sp == p
      if si == i
        ; the same card again: home with it, or else to a free place
        if si == n - 1
          f = frc_home_for(win, frc_get(win, p, si))
          if f != 0
            if frc_try(win, p, si, f) != 0
              ret
            end
          end
          if p >= 8
            for q 0 4
              if frc_n(win, q) == 0
                if as_get(win, FRC_ST) == 1
                  if frc_n(win, p) == n
                    frc_try(win, p, si, q)
                  end
                end
              end
            end
          end
        end
        ret
      end
    end
    if frc_try(win, sp, si, p) != 0
      ret
    end
    if as_get(win, FRC_MSG) != 0
      ret
    end
  end
  if p >= 4
    if p < 8
      ret
    end
  end
  if i < 0
    ret
  end
  if i >= n
    ret
  end
  if p >= 8
    if frc_run(win, p, i) == 0
      ret
    end
  end
  as_set(win, FRC_SELP, p + 1)
  as_set(win, FRC_SELI, i)
endfn

fn frc_hint_set win:i64 p:i64 i:i64 q:i64
  if as_get(win, FRC_HINT) == 0
    as_set(win, FRC_HINT, (p + 1) | (i << 8) | ((q + 1) << 16))
  end
endfn

; the lowest card of column p from which the cards form a run
fn frc_run_from win:i64 p:i64 -> i64
  n = frc_n(win, p)
  i = n - 1
  while i > 0
    if frc_run(win, p, i - 1) == 0
      break
    end
    i -= 1
  end
  ret i
endfn

fn frc_hint win:i64
  as_set(win, FRC_SELP, 0)
  as_set(win, FRC_HINT, 0)
  as_set(win, FRC_MSG, 0)
  if as_get(win, FRC_ST) != 1
    ret
  end
  ; home
  for p 0 16
    n = frc_n(win, p)
    if n > 0
      for f 4 8
        if frc_may(win, p, n - 1, f) == 1
          frc_hint_set(win, p, n - 1, f)
        end
      end
    end
  end
  ; a run, as long as it goes, onto a card of another column; not a whole column onto nothing
  for p 8 16
    n = frc_n(win, p)
    if n > 0
      i = frc_run_from(win, p)
      while i < n
        for q 8 16
          if frc_n(win, q) > 0
            if frc_may(win, p, i, q) == 1
              frc_hint_set(win, p, i, q)
            end
          end
        end
        i += 1
      end
    end
  end
  ; from a free place onto a card
  for p 0 4
    if frc_n(win, p) > 0
      for q 8 16
        if frc_n(win, q) > 0
          if frc_may(win, p, 0, q) == 1
            frc_hint_set(win, p, 0, q)
          end
        end
      end
    end
  end
  ; a card to an empty column or a free place
  for p 8 16
    n = frc_n(win, p)
    if n > 1
      for q 8 16
        if frc_n(win, q) == 0
          frc_hint_set(win, p, n - 1, q)
        end
      end
      for q 0 4
        if frc_n(win, q) == 0
          frc_hint_set(win, p, n - 1, q)
        end
      end
    end
  end
  if as_get(win, FRC_HINT) == 0
    as_set(win, FRC_MSG, 1)
  end
endfn

fn frc_undo win:i64
  if as_get(win, FRC_ST) != 1
    ret
  end
  gm_undo_pop(win, FRC_MOVES, FRC_UN)
  as_set(win, FRC_SELP, 0)
  as_set(win, FRC_HINT, 0)
  as_set(win, FRC_MSG, 0)
endfn

; ---------------------------------------------------------------- the picture
fn frc_px j:i64 -> i64
  l = static FRC_L
  ret l.u64[0] + j * l.u64[1]
endfn

fn frc_marks win:i64 p:i64 i:i64 -> i64
  m = 0
  n = frc_n(win, p)
  if as_get(win, FRC_SELP) == p + 1
    if i >= as_get(win, FRC_SELI)
      m = 1
    end
  end
  hn = as_get(win, FRC_HINT)
  if hn & 255 == p + 1
    if i >= (hn >> 8) & 255
      m = m | 4
    end
  end
  if hn >> 16 == p + 1
    if i == n - 1
      m = m | 4
    end
    if n == 0
      m = m | 4
    end
  end
  if as_get(win, FRC_CURP) == p + 1
    if p < 8
      m = m | 16
    end
    if i == as_get(win, FRC_CURI)
      m = m | 16
    end
    if n == 0
      m = m | 16
    end
  end
  ret m
endfn

fn frc_column win:i64 p:i64
  l = static FRC_L
  x = frc_px(p - 8)
  y = l.u64[3]
  n = frc_n(win, p)
  if n == 0
    gm_slot(x, y, frc_marks(win, p, 0))
    hit(10 + p, x, y, gm_cw(), gm_ch())
    ret
  end
  at = frc_at(win, p)
  dy = gm_z(26)
  if n > 1
    dy = clamp((l.u64[4] - y - gm_ch()) / (n - 1), gm_z(12), gm_z(26))
  end
  for i 0 n
    m = frc_marks(win, p, i)
    hh = gm_ch()
    if i < n - 1
      m = m | 2
      hh = dy
    end
    gm_card(as_get(win, at + i), x, y, m)
    hit(30 + (p - 8) * 20 + i, x, y, gm_cw(), hh)
    y += dy
  end
endfn

fn frc_toprow win:i64
  l = static FRC_L
  y = l.u64[2]
  for p 0 8
    x = frc_px(p)
    n = frc_n(win, p)
    if n == 0
      gm_slot(x, y, frc_marks(win, p, 0))
    else
      gm_card(frc_get(win, p, n - 1), x, y, frc_marks(win, p, n - 1))
    end
    hit(10 + p, x, y, gm_cw(), gm_ch())
  end
endfn

fn frc_status win:i64 rx:i64 y:i64
  b = static GM_T
  b[0] = 35
  n = uw_itoa(b, 1, as_get(win, FRC_SEED))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_app(b, n + 3, AT_FRC_MOVES)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, FRC_MOVES))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_clock(b, n + 3, frc_secs(win))
  gm_say_r(F_SMALL, rx, y, n, th_muted())
endfn

fn frc_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if as_get(win, FRC_ST) == 0
    frc_deal(win, 0)
  end
  ty = y + TITLEH + 12
  btn(1, x + 16, ty, 110, AT_FRC_NEW)
  btn(4, x + 134, ty, 104, AT_FRC_AGAINDEAL)
  btn(2, x + 246, ty, 76, AT_FRC_UNDO)
  btn(3, x + 330, ty, 76, AT_FRC_HINT)
  frc_status(win, x + w - 20, ty + 9)
  fx = x + 12
  fy = ty + 48
  fw = w - 24
  fh = y + h - 12 - fy
  gm_felt(fx, fy, fw, fh)
  l = static FRC_L
  gm_fit(fw, fh, 740, 600)
  g = gm_gap(fw, 8, 4)
  l.u64[0] = fx + gm_left(fw, 8, g)
  l.u64[1] = gm_cw() + g
  l.u64[2] = fy + 16
  l.u64[3] = fy + 16 + gm_ch() + 20
  l.u64[4] = fy + fh - 36
  ; a line parts the free places from the suits
  rrect(fx + fw / 2, fy + 16, 1, gm_ch(), pk(0, pu_ink(PU_GREEN), 60))
  frc_toprow(win)
  for p 8 16
    frc_column(win, p)
  end
  msg = as_get(win, FRC_MSG)
  if msg == 1
    dkc(F_SMALL, fx, fw, fy + fh - 26, AT_FRC_NOHINT, pu_ink(PU_GREEN))
  end
  if msg == 2
    dkc(F_SMALL, fx, fw, fy + fh - 26, AT_FRC_ROOM, pu_ink(PU_GREEN))
  end
  if as_get(win, FRC_ST) == 2
    gm_sheet(fx + fw / 2, fy + fh / 2, AT_FRC_WON, AT_FRC_WON2)
    hot_set(1)
    btn(1, fx + fw / 2 - 70, fy + fh / 2 + 24, 140, AT_FRC_AGAIN)
  end
endfn

fn frc_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, FRC_CURP, 0)
  if hit == 1
    frc_deal(win, 0)
  end
  if hit == 2
    frc_undo(win)
  end
  if hit == 3
    frc_hint(win)
  end
  if hit == 4
    frc_deal(win, as_get(win, FRC_SEED))
  end
  if hit >= 10
    if hit < 26
      frc_pick(win, hit - 10, 0)
    end
  end
  if hit >= 30
    if hit < 190
      frc_pick(win, 8 + (hit - 30) / 20, (hit - 30) % 20)
    end
  end
  if hit == 0
    as_set(win, FRC_SELP, 0)
  end
endfn

fn frc_walk win:i64 c:i64
  p = as_get(win, FRC_CURP) - 1
  i = as_get(win, FRC_CURI)
  if p < 0
    p = 8
    i = frc_n(win, 8) - 1
    c = 0
  end
  if c == 200
    if p & 7 != 0
      p -= 1
    end
    i = frc_n(win, p) - 1
  end
  if c == 201
    if p & 7 != 7
      p += 1
    end
    i = frc_n(win, p) - 1
  end
  if c == 202
    if p >= 8
      if i > 0
        i -= 1
      else
        p -= 8
        i = 0
      end
    end
  end
  if c == 203
    if p < 8
      p += 8
      i = frc_n(win, p) - 1
    else
      if i < frc_n(win, p) - 1
        i += 1
      end
    end
  end
  as_set(win, FRC_CURP, p + 1)
  as_set(win, FRC_CURI, imax(i, 0))
endfn

fn frc_key win:i64 c:i64 mods:i64
  if c >= 200
    if c <= 203
      frc_walk(win, c)
      ret
    end
  end
  if c == 13
    c = 32
  end
  if c == 32
    p = as_get(win, FRC_CURP) - 1
    if as_get(win, FRC_ST) == 2
      frc_deal(win, 0)
      ret
    end
    if p < 0
      frc_walk(win, 0)
      ret
    end
    frc_pick(win, p, as_get(win, FRC_CURI))
    ret
  end
  if c == 27
    as_set(win, FRC_SELP, 0)
    as_set(win, FRC_HINT, 0)
  end
  if c >= 65
    if c <= 90
      c += 32
    end
  end
  if c == 110
    frc_deal(win, 0)
  end
  if c == 114
    frc_deal(win, as_get(win, FRC_SEED))
  end
  if c == 117
    frc_undo(win)
  end
  if c == 122
    frc_undo(win)
  end
  if c == 104
    frc_hint(win)
  end
endfn

fn frc_tick win:i64
  gm_beat(win, FRC_T0)
endfn
