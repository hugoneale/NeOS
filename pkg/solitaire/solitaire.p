; pkg/solitaire: Solitaire, the patience with seven columns (Klondike). Build the four suits up from the ace; in the columns
; build down, red on black. One card or three are turned from the stock, as often as you like.
; A press picks a card up (and the cards on it), a press on a column or a suit puts it down; a second press on the same card
; sends it home if it fits. Arrows and Enter do the same from the keyboard.
; Cells: the piles are 0 stock, 1 waste, 2 to 5 the suits, 6 to 12 the columns. The 52 cards stand in cells SOL_C on, pile after
; pile, each pile from its bottom card up; a card is suit * 13 + rank, plus 64 when it lies face up (games/kit.p).
const SOL_ST 0       ; 0 nothing dealt, 1 playing, 2 won
const SOL_T0 1       ; the tick of the first move, 0 before it
const SOL_SECS 2     ; seconds it took, once won
const SOL_SELP 3     ; pile + 1 of what is picked up, 0 nothing
const SOL_SELI 4     ; and the first card of it in that pile
const SOL_DRAW 5     ; cards turned at a time in this game: 1 or 3
const SOL_NEXT 6     ; the same for the next game
const SOL_HINT 7     ; a suggestion: (from pile + 1) | card << 8 | (to pile + 1) << 16
const SOL_MSG 8      ; a line on the table: 1 no move left, 2 turn a card, 3 the next game draws this way
const SOL_CURP 9     ; where the keys are: pile + 1, 0 while only the mouse was used
const SOL_CURI 10
; from here on a step can be undone
const SOL_MOVES 16
const SOL_SCORE 17
const SOL_N 18       ; 18 to 30: how many cards each pile holds
const SOL_SHOWN 31   ; how many cards of the waste lie fanned
const SOL_C 32
const SOL_UN 68
static SOL_D 64
static SOL_L 64

fn sol_n win:i64 p:i64 -> i64
  ret as_get(win, SOL_N + p)
endfn

; the cell of the bottom card of pile p
fn sol_at win:i64 p:i64 -> i64
  o = SOL_C
  for i 0 p
    o += as_get(win, SOL_N + i)
  end
  ret o
endfn

fn sol_get win:i64 p:i64 i:i64 -> i64
  ret as_get(win, sol_at(win, p) + i)
endfn

; the top card of pile p, or -1
fn sol_top win:i64 p:i64 -> i64
  n = sol_n(win, p)
  if n == 0
    ret 0 - 1
  end
  ret sol_get(win, p, n - 1)
endfn

; take card i out of pile p
fn sol_rm win:i64 p:i64 i:i64 -> i64
  at = sol_at(win, p) + i
  c = as_get(win, at)
  k = at
  while k < SOL_C + 51
    as_set(win, k, as_get(win, k + 1))
    k += 1
  end
  as_set(win, SOL_N + p, sol_n(win, p) - 1)
  ret c
endfn

; lay card c on pile p
fn sol_add win:i64 p:i64 c:i64
  at = sol_at(win, p) + sol_n(win, p)
  k = SOL_C + 51
  while k > at
    as_set(win, k, as_get(win, k - 1))
    k -= 1
  end
  as_set(win, at, c)
  as_set(win, SOL_N + p, sol_n(win, p) + 1)
endfn

fn sol_new win:i64
  d = static SOL_D
  for i 0 52
    d[i] = i
  end
  gm_tseed()
  gm_shuffle(d, 52)
  nx = as_get(win, SOL_NEXT)
  if nx != 3
    nx = 1
  end
  for i 0 126
    as_set(win, i, 0)
  end
  as_set(win, SOL_NEXT, nx)
  as_set(win, SOL_DRAW, nx)
  as_set(win, SOL_N, 24)
  for i 0 24
    as_set(win, SOL_C + i, d[i])
  end
  k = 24
  for j 0 7
    as_set(win, SOL_N + 6 + j, j + 1)
    j1 = j + 1
    for i 0 j1
      c = d[k]
      if i == j
        c = c | 64
      end
      as_set(win, SOL_C + k, c)
      k += 1
    end
  end
  as_set(win, SOL_ST, 1)
  gm_undo_reset(win)
endfn

fn sol_init win:i64
  sol_new(win)
endfn

fn sol_secs win:i64 -> i64
  if as_get(win, SOL_ST) == 2
    ret as_get(win, SOL_SECS)
  end
  t0 = as_get(win, SOL_T0)
  if t0 == 0
    ret 0
  end
  ret (gget(G_TICK) - t0) / 30
endfn

; may card c go on column q
fn sol_can_tab win:i64 c:i64 q:i64 -> i64
  t = sol_top(win, q)
  rk = (c & 63) % 13
  if t < 0
    if rk == 12
      ret 1
    end
    ret 0
  end
  if t & 64 == 0
    ret 0
  end
  if (((t & 63) / 13) ^ ((c & 63) / 13)) & 1 == 0
    ret 0
  end
  if (t & 63) % 13 == rk + 1
    ret 1
  end
  ret 0
endfn

; may card c go on suit pile f
fn sol_can_home win:i64 c:i64 f:i64 -> i64
  t = sol_top(win, f)
  rk = (c & 63) % 13
  if t < 0
    if rk == 0
      ret 1
    end
    ret 0
  end
  if (t & 63) / 13 != (c & 63) / 13
    ret 0
  end
  if (t & 63) % 13 + 1 == rk
    ret 1
  end
  ret 0
endfn

; the suit pile card c fits on, or 0
fn sol_home_for win:i64 c:i64 -> i64
  for f 2 6
    if sol_can_home(win, c, f) != 0
      ret f
    end
  end
  ret 0
endfn

fn sol_score win:i64 d:i64
  as_set(win, SOL_SCORE, imax(as_get(win, SOL_SCORE) + d, 0))
endfn

; before a step: remember how things lie; the first step starts the clock and counts a game played
fn sol_before win:i64
  gm_undo_push(win, SOL_MOVES, SOL_UN)
  if as_get(win, SOL_T0) == 0
    as_set(win, SOL_T0, gget(G_TICK) | 1)
    gm_begin(GM_KLONDIKE)
  end
endfn

; after a step: turn the cards that came free, and see whether the game is won
fn sol_after win:i64
  as_set(win, SOL_MOVES, as_get(win, SOL_MOVES) + 1)
  as_set(win, SOL_SELP, 0)
  as_set(win, SOL_HINT, 0)
  as_set(win, SOL_MSG, 0)
  for p 6 13
    n = sol_n(win, p)
    if n > 0
      at = sol_at(win, p) + n - 1
      c = as_get(win, at)
      if c & 64 == 0
        as_set(win, at, c | 64)
        sol_score(win, 5)
      end
    end
    if as_get(win, SOL_CURP) == p + 1
      as_set(win, SOL_CURI, clamp(as_get(win, SOL_CURI), 0, imax(n - 1, 0)))
    end
  end
  home = sol_n(win, 2) + sol_n(win, 3) + sol_n(win, 4) + sol_n(win, 5)
  if home == 52
    as_set(win, SOL_SECS, sol_secs(win))
    as_set(win, SOL_ST, 2)
    gm_win(GM_KLONDIKE, as_get(win, SOL_SECS), as_get(win, SOL_SCORE))
  end
endfn

; move card i of pile p, and what lies on it, to pile q; 1 when the rules allow it and it is done
fn sol_try win:i64 p:i64 i:i64 q:i64 -> i64
  if p == q
    ret 0
  end
  if q < 2
    ret 0
  end
  n = sol_n(win, p)
  if i < 0
    ret 0
  end
  if i >= n
    ret 0
  end
  c = sol_get(win, p, i)
  if c & 64 == 0
    ret 0
  end
  k = n - i
  d = 0
  if q < 6
    if k != 1
      ret 0
    end
    if sol_can_home(win, c, q) == 0
      ret 0
    end
    if p < 2
      d = 10
    end
    if p >= 6
      d = 10
    end
  else
    if sol_can_tab(win, c, q) == 0
      ret 0
    end
    if p == 1
      d = 5
    end
    if p >= 2
      if p < 6
        d = 0 - 15
      end
    end
  end
  sol_before(win)
  for j 0 k
    sol_add(win, q, sol_rm(win, p, i))
  end
  if p == 1
    as_set(win, SOL_SHOWN, imax(as_get(win, SOL_SHOWN) - 1, 1))
  end
  sol_score(win, d)
  sol_after(win)
  ret 1
endfn

; a press on the stock: turn cards, or take the waste back when the stock is empty
fn sol_stock win:i64
  as_set(win, SOL_SELP, 0)
  if sol_n(win, 0) == 0
    if sol_n(win, 1) == 0
      ret
    end
    sol_before(win)
    while sol_n(win, 1) > 0
      c = sol_rm(win, 1, sol_n(win, 1) - 1)
      sol_add(win, 0, c & 63)
    end
    as_set(win, SOL_SHOWN, 0)
    if as_get(win, SOL_DRAW) == 1
      sol_score(win, 0 - 100)
    end
    sol_after(win)
    ret
  end
  sol_before(win)
  k = imin(as_get(win, SOL_DRAW), sol_n(win, 0))
  for j 0 k
    c = sol_rm(win, 0, sol_n(win, 0) - 1)
    sol_add(win, 1, c | 64)
  end
  as_set(win, SOL_SHOWN, k)
  sol_after(win)
endfn

; a press on pile p, on its card i (any i for the stock, the waste and the suits)
fn sol_pick win:i64 p:i64 i:i64
  if as_get(win, SOL_ST) != 1
    ret
  end
  as_set(win, SOL_HINT, 0)
  as_set(win, SOL_MSG, 0)
  if p == 0
    sol_stock(win)
    ret
  end
  n = sol_n(win, p)
  if p < 6
    i = n - 1
  end
  sp = as_get(win, SOL_SELP)
  if sp != 0
    sp -= 1
    si = as_get(win, SOL_SELI)
    as_set(win, SOL_SELP, 0)
    if sp == p
      if si == i
        ; the same card again: home with it, if it is the top one and fits
        if si == n - 1
          if p >= 6
            f = sol_home_for(win, sol_get(win, p, si))
            if f != 0
              sol_try(win, p, si, f)
            end
          end
          if p == 1
            f = sol_home_for(win, sol_get(win, p, si))
            if f != 0
              sol_try(win, p, si, f)
            end
          end
        end
        ret
      end
    end
    if sol_try(win, sp, si, p) != 0
      ret
    end
  end
  if i < 0
    ret
  end
  if i >= n
    ret
  end
  if sol_get(win, p, i) & 64 != 0
    as_set(win, SOL_SELP, p + 1)
    as_set(win, SOL_SELI, i)
  end
endfn

; 1 when nothing lies face down and the stock and the waste are empty: the rest plays itself
fn sol_clear win:i64 -> i64
  if as_get(win, SOL_ST) != 1
    ret 0
  end
  if sol_n(win, 0) + sol_n(win, 1) != 0
    ret 0
  end
  for p 6 13
    if sol_n(win, p) > 0
      if sol_get(win, p, 0) & 64 == 0
        ret 0
      end
    end
  end
  ret 1
endfn

; send home every card that fits, until none does
fn sol_finish win:i64
  loop
    did = 0
    for p 1 13
      n = sol_n(win, p)
      if n > 0
        if p == 1
          f = sol_home_for(win, sol_get(win, p, n - 1))
          if f != 0
            did += sol_try(win, p, n - 1, f)
          end
        end
        if p >= 6
          f = sol_home_for(win, sol_get(win, p, n - 1))
          if f != 0
            did += sol_try(win, p, n - 1, f)
          end
        end
      end
    end
    if did == 0
      break
    end
    if as_get(win, SOL_ST) != 1
      break
    end
  end
endfn

; the first card of column p that lies face up
fn sol_first_up win:i64 p:i64 -> i64
  n = sol_n(win, p)
  at = sol_at(win, p)
  for i 0 n
    if as_get(win, at + i) & 64 != 0
      ret i
    end
  end
  ret n
endfn

; look for a step worth taking and show it
fn sol_hint win:i64
  as_set(win, SOL_SELP, 0)
  as_set(win, SOL_HINT, 0)
  as_set(win, SOL_MSG, 0)
  if as_get(win, SOL_ST) != 1
    ret
  end
  ; a card that can go home
  for p 1 13
    n = sol_n(win, p)
    ok = 0
    if p == 1
      ok = 1
    end
    if p >= 6
      ok = 1
    end
    if n == 0
      ok = 0
    end
    if ok != 0
      f = sol_home_for(win, sol_get(win, p, n - 1))
      if f != 0
        as_set(win, SOL_HINT, (p + 1) | ((n - 1) << 8) | ((f + 1) << 16))
        ret
      end
    end
  end
  ; a column's open cards to another column, when that turns a card or frees a place for a king that waits
  for p 6 13
    n = sol_n(win, p)
    if n > 0
      i = sol_first_up(win, p)
      c = sol_get(win, p, i)
      go = 1
      if i == 0
        if (c & 63) % 13 == 12
          go = 0
        end
      end
      if go != 0
        for q 6 13
          if q != p
            if sol_can_tab(win, c, q) != 0
              if as_get(win, SOL_HINT) == 0
                as_set(win, SOL_HINT, (p + 1) | (i << 8) | ((q + 1) << 16))
              end
            end
          end
        end
      end
    end
  end
  if as_get(win, SOL_HINT) != 0
    ret
  end
  n = sol_n(win, 1)
  if n > 0
    c = sol_get(win, 1, n - 1)
    for q 6 13
      if sol_can_tab(win, c, q) != 0
        if as_get(win, SOL_HINT) == 0
          as_set(win, SOL_HINT, 2 | ((n - 1) << 8) | ((q + 1) << 16))
        end
      end
    end
  end
  if as_get(win, SOL_HINT) != 0
    ret
  end
  if sol_n(win, 0) + sol_n(win, 1) > 0
    as_set(win, SOL_HINT, 1 | (1 << 16))
    as_set(win, SOL_MSG, 2)
    ret
  end
  as_set(win, SOL_MSG, 1)
endfn

fn sol_undo win:i64
  if as_get(win, SOL_ST) != 1
    ret
  end
  gm_undo_pop(win, SOL_MOVES, SOL_UN)
  as_set(win, SOL_SELP, 0)
  as_set(win, SOL_HINT, 0)
  as_set(win, SOL_MSG, 0)
endfn

; ---------------------------------------------------------------- the picture
fn sol_px j:i64 -> i64
  l = static SOL_L
  ret l.u64[0] + j * l.u64[1]
endfn

; the marks of a card or place: picked up, suggested, under the keys
fn sol_marks win:i64 p:i64 i:i64 -> i64
  m = 0
  if as_get(win, SOL_SELP) == p + 1
    if i >= as_get(win, SOL_SELI)
      m = 1
    end
  end
  hn = as_get(win, SOL_HINT)
  if hn & 255 == p + 1
    if p == 0
      m = m | 4
    end
    if i >= (hn >> 8) & 255
      m = m | 4
    end
  end
  if hn >> 16 == p + 1
    if i == sol_n(win, p) - 1
      m = m | 4
    end
    if sol_n(win, p) == 0
      m = m | 4
    end
  end
  if as_get(win, SOL_CURP) == p + 1
    if p < 6
      m = m | 16
    end
    if i == as_get(win, SOL_CURI)
      m = m | 16
    end
    if sol_n(win, p) == 0
      m = m | 16
    end
  end
  ret m
endfn

; how far apart the open cards of column p lie, so that the column fits above the edge of the table
fn sol_dy win:i64 p:i64 -> i64
  l = static SOL_L
  n = sol_n(win, p)
  dn = sol_first_up(win, p)
  up = n - dn
  if up < 2
    ret gm_z(26)
  end
  room = l.u64[4] - l.u64[3] - gm_ch() - dn * gm_z(8)
  ret clamp(room / (up - 1), gm_z(12), gm_z(26))
endfn

fn sol_column win:i64 p:i64
  l = static SOL_L
  x = sol_px(p - 6)
  y = l.u64[3]
  n = sol_n(win, p)
  if n == 0
    gm_slot(x, y, sol_marks(win, p, 0))
    hit(10 + p, x, y, gm_cw(), gm_ch())
    ret
  end
  at = sol_at(win, p)
  dy = sol_dy(win, p)
  for i 0 n
    c = as_get(win, at + i)
    m = sol_marks(win, p, i)
    hh = gm_ch()
    if i < n - 1
      m = m | 2
      hh = dy
    end
    if c & 64 == 0
      gm_back(x, y, m)
      y += gm_z(8)
    else
      gm_card(c, x, y, m)
      hit(30 + (p - 6) * 20 + i, x, y, gm_cw(), hh)
      y += dy
    end
  end
endfn

fn sol_toprow win:i64
  l = static SOL_L
  y = l.u64[2]
  x = sol_px(0)
  if sol_n(win, 0) > 0
    gm_back(x, y, sol_marks(win, 0, 0))
  else
    gm_slot(x, y, sol_marks(win, 0, 0))
    if sol_n(win, 1) > 0
      ic(51, x + gm_cw() / 2 - 12, y + gm_ch() / 2 - 12, 24, th_muted())
    end
  end
  hit(10, x, y, gm_cw(), gm_ch())
  n = sol_n(win, 1)
  x = sol_px(1)
  if n > 0
    k = clamp(as_get(win, SOL_SHOWN), 1, imin(n, 3))
    for j 0 k
      i = n - k + j
      m = 34
      if j == k - 1
        m = sol_marks(win, 1, i)
      end
      gm_card(sol_get(win, 1, i), x + j * gm_z(18), y, m)
    end
    hit(11, x + (k - 1) * gm_z(18), y, gm_cw(), gm_ch())
  else
    if as_get(win, SOL_CURP) == 2
      gm_slot(x, y, 16)
    end
  end
  for f 2 6
    x = sol_px(f + 1)
    n = sol_n(win, f)
    if n == 0
      gm_slot(x, y, sol_marks(win, f, 0))
    else
      gm_card(sol_get(win, f, n - 1), x, y, sol_marks(win, f, n - 1))
    end
    hit(10 + f, x, y, gm_cw(), gm_ch())
  end
endfn

; Score 120   Moves 14   2:05, ending at rx
fn sol_status win:i64 rx:i64 y:i64
  b = static GM_T
  n = gm_app(b, 0, AT_SOL_SCORE)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, SOL_SCORE))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_app(b, n + 3, AT_SOL_MOVES)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, SOL_MOVES))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_clock(b, n + 3, sol_secs(win))
  gm_say_r(F_SMALL, rx, y, n, th_muted())
endfn

fn sol_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if as_get(win, SOL_ST) == 0
    sol_new(win)
  end
  ty = y + TITLEH + 12
  btn(1, x + 16, ty, 110, AT_SOL_NEW)
  btn(2, x + 134, ty, 76, AT_SOL_UNDO)
  btn(3, x + 218, ty, 76, AT_SOL_HINT)
  three = 0
  if as_get(win, SOL_NEXT) == 3
    three = 1
  end
  segs(4, x + 306, ty, (2 << 32) | 104, (AT_SOL_D1 << 8) | three)
  sol_status(win, x + w - 20, ty + 9)
  fx = x + 12
  fy = ty + 48
  fw = w - 24
  fh = y + h - 12 - fy
  gm_felt(fx, fy, fw, fh)
  l = static SOL_L
  gm_fit(fw, fh, 700, 600)
  g = gm_gap(fw, 7, 4)
  l.u64[0] = fx + gm_left(fw, 7, g)
  l.u64[1] = gm_cw() + g
  l.u64[2] = fy + 16
  l.u64[3] = fy + 16 + gm_ch() + 20
  l.u64[4] = fy + fh - 36
  sol_toprow(win)
  for p 6 13
    sol_column(win, p)
  end
  msg = as_get(win, SOL_MSG)
  ink = pu_ink(PU_GREEN)
  if msg == 1
    dkc(F_SMALL, fx, fw, fy + fh - 26, AT_SOL_NOHINT, ink)
  end
  if msg == 2
    dkc(F_SMALL, fx, fw, fy + fh - 26, AT_SOL_DRAWHINT, ink)
  end
  if msg == 3
    dkc(F_SMALL, fx, fw, fy + fh - 26, AT_SOL_NEXT, ink)
  end
  if sol_clear(win) != 0
    hot_set(1)
    btn(6, fx + fw / 2 - 70, fy + fh - 60, 140, AT_SOL_FINISH)
  end
  if as_get(win, SOL_ST) == 2
    gm_sheet(fx + fw / 2, fy + fh / 2, AT_SOL_WON, AT_SOL_WON2)
    hot_set(1)
    btn(1, fx + fw / 2 - 70, fy + fh / 2 + 24, 140, AT_SOL_AGAIN)
  end
endfn

fn sol_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, SOL_CURP, 0)
  if hit == 1
    sol_new(win)
  end
  if hit == 2
    sol_undo(win)
  end
  if hit == 3
    sol_hint(win)
  end
  if hit == 4
    as_set(win, SOL_NEXT, 1)
    as_set(win, SOL_MSG, 3)
  end
  if hit == 5
    as_set(win, SOL_NEXT, 3)
    as_set(win, SOL_MSG, 3)
  end
  if hit == 6
    sol_finish(win)
  end
  if hit >= 10
    if hit < 23
      sol_pick(win, hit - 10, 0)
    end
  end
  if hit >= 30
    if hit < 170
      sol_pick(win, 6 + (hit - 30) / 20, (hit - 30) % 20)
    end
  end
  if hit == 0
    as_set(win, SOL_SELP, 0)
  end
endfn

; the keys walk over the piles: the top row is the stock, the waste and the four suits, under it the seven columns
fn sol_walk win:i64 c:i64
  p = as_get(win, SOL_CURP) - 1
  i = as_get(win, SOL_CURI)
  if p < 0
    p = 6
    i = sol_n(win, 6) - 1
    c = 0
  end
  if c == 200
    if p != 0
      if p != 6
        p -= 1
      end
    end
    i = sol_n(win, p) - 1
  end
  if c == 201
    if p != 5
      if p != 12
        p += 1
      end
    end
    i = sol_n(win, p) - 1
  end
  if c == 202
    if p >= 6
      if i > sol_first_up(win, p)
        i -= 1
      else
        ; the place above a column: stock, waste, nothing, then the suits
        p = p - 6
        if p == 2
          p = 1
        end
        if p > 2
          p -= 1
        end
        i = sol_n(win, p) - 1
      end
    end
  end
  if c == 203
    if p < 6
      if p >= 2
        p += 1
      end
      p += 6
      i = sol_n(win, p) - 1
    else
      if i < sol_n(win, p) - 1
        i += 1
      end
    end
  end
  as_set(win, SOL_CURP, p + 1)
  as_set(win, SOL_CURI, imax(i, 0))
endfn

fn sol_key win:i64 c:i64 mods:i64
  if c >= 200
    if c <= 203
      sol_walk(win, c)
      ret
    end
  end
  if c == 13
    c = 32
  end
  if c == 32
    p = as_get(win, SOL_CURP) - 1
    if p < 0
      sol_walk(win, 0)
      ret
    end
    if as_get(win, SOL_ST) == 2
      sol_new(win)
      ret
    end
    sol_pick(win, p, as_get(win, SOL_CURI))
    ret
  end
  if c == 27
    as_set(win, SOL_SELP, 0)
    as_set(win, SOL_HINT, 0)
  end
  if c >= 65
    if c <= 90
      c += 32
    end
  end
  if c == 110
    sol_new(win)
  end
  if c == 117
    sol_undo(win)
  end
  if c == 122
    sol_undo(win)
  end
  if c == 104
    sol_hint(win)
  end
  if c == 100
    sol_pick(win, 0, 0)
  end
  if c == 102
    if sol_clear(win) != 0
      sol_finish(win)
    end
  end
  if c == 49
    as_set(win, SOL_NEXT, 1)
    as_set(win, SOL_MSG, 3)
  end
  if c == 51
    as_set(win, SOL_NEXT, 3)
    as_set(win, SOL_MSG, 3)
  end
endfn

fn sol_tick win:i64
  gm_beat(win, SOL_T0)
endfn
