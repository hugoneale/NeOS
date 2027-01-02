; pkg/spider: Spider. Two packs, 104 cards, in ten columns; 50 more wait in the stock and come ten at a time, one on each column.
; Build down in the columns, any suit on any suit; only a run of one suit moves together. A run of one suit from king to ace
; leaves the table. Eight of them win the game. One suit is the easy game, two harder, four the full one.
; Cells: piles 0 to 9 are the columns, 10 the stock. The cards stand in cells SPD_C on, pile after pile, each from its bottom
; card up; a card is suit * 13 + rank, plus 64 when it lies face up (games/kit.p).
const SPD_ST 0
const SPD_T0 1       ; the tick of the first move; once the game is won, the seconds it took
const SPD_SELP 2
const SPD_SELI 3
const SPD_NEXT 4     ; suits in the next game: 1, 2 or 4
const SPD_HINT 5     ; (from pile + 1) | card << 8 | (to pile + 1) << 16
const SPD_MSG 6
const SPD_CUR 7      ; where the keys are: (pile + 1) | card << 8
const SPD_MOVES 8
const SPD_DONE 9     ; runs that have left the table
const SPD_DSUIT 10   ; and the suit of each, two bits a run
const SPD_N 11       ; 11 to 21
const SPD_C 22       ; 22 to 125: the last two cells of a window are not an app's to use (docs/APPS.md)
const SPD_UN 118
static SPD_D 128
static SPD_L 64

fn spd_n win:i64 p:i64 -> i64
  ret as_get(win, SPD_N + p)
endfn

fn spd_at win:i64 p:i64 -> i64
  o = SPD_C
  for i 0 p
    o += as_get(win, SPD_N + i)
  end
  ret o
endfn

fn spd_get win:i64 p:i64 i:i64 -> i64
  ret as_get(win, spd_at(win, p) + i)
endfn

fn spd_rm win:i64 p:i64 i:i64 -> i64
  at = spd_at(win, p) + i
  c = as_get(win, at)
  k = at
  while k < SPD_C + 103
    as_set(win, k, as_get(win, k + 1))
    k += 1
  end
  as_set(win, SPD_N + p, spd_n(win, p) - 1)
  ret c
endfn

fn spd_add win:i64 p:i64 c:i64
  at = spd_at(win, p) + spd_n(win, p)
  k = SPD_C + 103
  while k > at
    as_set(win, k, as_get(win, k - 1))
    k -= 1
  end
  as_set(win, at, c)
  as_set(win, SPD_N + p, spd_n(win, p) + 1)
endfn

fn spd_new win:i64
  d = static SPD_D
  nx = as_get(win, SPD_NEXT)
  if nx != 2
    if nx != 4
      nx = 1
    end
  end
  for i 0 104
    su = 0
    if nx == 2
      su = (i / 13) & 1
    end
    if nx == 4
      su = (i / 13) & 3
    end
    d[i] = su * 13 + i % 13
  end
  gm_tseed()
  gm_shuffle(d, 104)
  for i 0 126
    as_set(win, i, 0)
  end
  as_set(win, SPD_NEXT, nx)
  k = 0
  for p 0 10
    m = 5
    if p < 4
      m = 6
    end
    as_set(win, SPD_N + p, m)
    for i 0 m
      c = d[k]
      if i == m - 1
        c = c | 64
      end
      as_set(win, SPD_C + k, c)
      k += 1
    end
  end
  as_set(win, SPD_N + 10, 50)
  for i 54 104
    as_set(win, SPD_C + i, d[i])
  end
  as_set(win, SPD_ST, 1)
  gm_undo_reset(win)
endfn

fn spd_init win:i64
  spd_new(win)
endfn

fn spd_secs win:i64 -> i64
  if as_get(win, SPD_ST) == 2
    ret as_get(win, SPD_T0)
  end
  t0 = as_get(win, SPD_T0)
  if t0 == 0
    ret 0
  end
  ret (gget(G_TICK) - t0) / 30
endfn

fn spd_score win:i64 -> i64
  ret imax(500 + as_get(win, SPD_DONE) * 100 - as_get(win, SPD_MOVES), 0)
endfn

; do the cards of column p from i up lie face up, in one suit, each one lower than the one under it
fn spd_run win:i64 p:i64 i:i64 -> i64
  n = spd_n(win, p)
  at = spd_at(win, p)
  if as_get(win, at + i) & 64 == 0
    ret 0
  end
  k = i
  while k + 1 < n
    a = as_get(win, at + k) & 63
    b = as_get(win, at + k + 1) & 63
    if a != b + 1
      ret 0
    end
    if b % 13 == 12
      ret 0
    end
    k += 1
  end
  ret 1
endfn

; may card c go on column q: 0 no, 1 yes, 2 yes and onto its own suit, 3 yes, the column is empty
fn spd_fits win:i64 c:i64 q:i64 -> i64
  n = spd_n(win, q)
  if n == 0
    ret 3
  end
  t = spd_get(win, q, n - 1) & 63
  c = c & 63
  if t % 13 != c % 13 + 1
    ret 0
  end
  if t / 13 == c / 13
    ret 2
  end
  ret 1
endfn

fn spd_before win:i64
  gm_undo_push(win, SPD_MOVES, SPD_UN)
  if as_get(win, SPD_T0) == 0
    as_set(win, SPD_T0, gget(G_TICK) | 1)
    gm_begin(GM_SPIDER)
  end
endfn

fn spd_after win:i64
  as_set(win, SPD_MOVES, as_get(win, SPD_MOVES) + 1)
  as_set(win, SPD_SELP, 0)
  as_set(win, SPD_HINT, 0)
  as_set(win, SPD_MSG, 0)
  for p 0 10
    ; a whole run from king to ace on top of a column leaves the table
    n = spd_n(win, p)
    if n >= 13
      kc = spd_get(win, p, n - 13) & 63
      if kc % 13 == 12
        if spd_run(win, p, n - 13) != 0
          su = (spd_get(win, p, n - 1) & 63) / 13
          for j 0 13
            spd_rm(win, p, n - 13)
          end
          dn = as_get(win, SPD_DONE)
          as_set(win, SPD_DSUIT, as_get(win, SPD_DSUIT) | (su << (dn * 2)))
          as_set(win, SPD_DONE, dn + 1)
        end
      end
    end
    n = spd_n(win, p)
    if n > 0
      at = spd_at(win, p) + n - 1
      c = as_get(win, at)
      if c & 64 == 0
        as_set(win, at, c | 64)
      end
    end
  end
  cur = as_get(win, SPD_CUR)
  if cur != 0
    p = (cur & 255) - 1
    as_set(win, SPD_CUR, (p + 1) | (clamp(cur >> 8, 0, imax(spd_n(win, p) - 1, 0)) << 8))
  end
  if as_get(win, SPD_DONE) == 8
    as_set(win, SPD_T0, spd_secs(win))
    as_set(win, SPD_ST, 2)
    gm_win(GM_SPIDER, as_get(win, SPD_T0), spd_score(win))
  end
endfn

fn spd_try win:i64 p:i64 i:i64 q:i64 -> i64
  if p == q
    ret 0
  end
  if p >= 10
    ret 0
  end
  if q >= 10
    ret 0
  end
  n = spd_n(win, p)
  if i < 0
    ret 0
  end
  if i >= n
    ret 0
  end
  if spd_run(win, p, i) == 0
    ret 0
  end
  if spd_fits(win, spd_get(win, p, i), q) == 0
    ret 0
  end
  spd_before(win)
  k = n - i
  for j 0 k
    spd_add(win, q, spd_rm(win, p, i))
  end
  spd_after(win)
  ret 1
endfn

; ten cards from the stock, one on each column; not while a column is empty
fn spd_deal win:i64
  as_set(win, SPD_SELP, 0)
  as_set(win, SPD_HINT, 0)
  if spd_n(win, 10) == 0
    ret
  end
  for p 0 10
    if spd_n(win, p) == 0
      as_set(win, SPD_MSG, 3)
      ret
    end
  end
  spd_before(win)
  for p 0 10
    c = spd_rm(win, 10, spd_n(win, 10) - 1)
    spd_add(win, p, c | 64)
  end
  spd_after(win)
endfn

; the best column for the cards of p from i: its own suit first, then any card, then an empty column; -1 none
fn spd_best win:i64 p:i64 i:i64 -> i64
  c = spd_get(win, p, i)
  r = 0 - 1
  bf = 0
  for q 0 10
    if q != p
      f = spd_fits(win, c, q)
      if f == 3
        f = 1
        if bf == 0
          r = q
          bf = 1
        end
      else
        if f > 0
          f += 1
          if f > bf
            r = q
            bf = f
          end
        end
      end
    end
  end
  ret r
endfn

fn spd_pick win:i64 p:i64 i:i64
  if as_get(win, SPD_ST) != 1
    ret
  end
  as_set(win, SPD_HINT, 0)
  as_set(win, SPD_MSG, 0)
  if p == 10
    spd_deal(win)
    ret
  end
  n = spd_n(win, p)
  sp = as_get(win, SPD_SELP)
  if sp != 0
    sp -= 1
    si = as_get(win, SPD_SELI)
    as_set(win, SPD_SELP, 0)
    if sp == p
      if si == i
        ; the same card again: to the best place there is
        q = spd_best(win, p, si)
        if q >= 0
          spd_try(win, p, si, q)
        end
        ret
      end
    end
    if spd_try(win, sp, si, p) != 0
      ret
    end
  end
  if i < 0
    ret
  end
  if i >= n
    ret
  end
  if spd_run(win, p, i) != 0
    as_set(win, SPD_SELP, p + 1)
    as_set(win, SPD_SELI, i)
  end
endfn

; the lowest card of column p from which the cards form a run
fn spd_run_from win:i64 p:i64 -> i64
  n = spd_n(win, p)
  i = n - 1
  while i > 0
    if spd_run(win, p, i - 1) == 0
      break
    end
    i -= 1
  end
  ret i
endfn

fn spd_hint win:i64
  as_set(win, SPD_SELP, 0)
  as_set(win, SPD_HINT, 0)
  as_set(win, SPD_MSG, 0)
  if as_get(win, SPD_ST) != 1
    ret
  end
  ; best: a whole run onto its own suit; then a whole run onto any card, when a card or a column comes free by it
  for want 0 2
    for p 0 10
      n = spd_n(win, p)
      if n > 0
        i = spd_run_from(win, p)
        c = spd_get(win, p, i)
        for q 0 10
          if q != p
            f = spd_fits(win, c, q)
            ok = 0
            if want == 0
              if f == 2
                ok = 1
              end
            else
              if f == 1
                ok = 1
              end
            end
            ; the same rank under it already: nothing gained by moving
            if i > 0
              u = spd_get(win, p, i - 1)
              if u & 64 != 0
                if (u & 63) % 13 == (c & 63) % 13 + 1
                  if want != 0
                    ok = 0
                  end
                  if (u & 63) / 13 == (c & 63) / 13
                    ok = 0
                  end
                end
              end
            end
            if ok != 0
              if as_get(win, SPD_HINT) == 0
                as_set(win, SPD_HINT, (p + 1) | (i << 8) | ((q + 1) << 16))
              end
            end
          end
        end
      end
    end
  end
  if as_get(win, SPD_HINT) != 0
    ret
  end
  ; an empty column: something to put there
  for q 0 10
    if spd_n(win, q) == 0
      for p 0 10
        if spd_n(win, p) > 1
          i = spd_run_from(win, p)
          if i > 0
            if as_get(win, SPD_HINT) == 0
              as_set(win, SPD_HINT, (p + 1) | (i << 8) | ((q + 1) << 16))
            end
          end
        end
      end
    end
  end
  if as_get(win, SPD_HINT) != 0
    ret
  end
  if spd_n(win, 10) > 0
    as_set(win, SPD_HINT, 11)
    as_set(win, SPD_MSG, 2)
    ret
  end
  as_set(win, SPD_MSG, 1)
endfn

fn spd_undo win:i64
  if as_get(win, SPD_ST) != 1
    ret
  end
  gm_undo_pop(win, SPD_MOVES, SPD_UN)
  as_set(win, SPD_SELP, 0)
  as_set(win, SPD_HINT, 0)
  as_set(win, SPD_MSG, 0)
endfn

; ---------------------------------------------------------------- the picture
fn spd_marks win:i64 p:i64 i:i64 -> i64
  m = 0
  n = spd_n(win, p)
  if as_get(win, SPD_SELP) == p + 1
    if i >= as_get(win, SPD_SELI)
      m = 1
    end
  end
  hn = as_get(win, SPD_HINT)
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
  cur = as_get(win, SPD_CUR)
  if cur & 255 == p + 1
    if i == cur >> 8
      m = m | 16
    end
    if n == 0
      m = m | 16
    end
    if p == 10
      m = m | 16
    end
  end
  ret m
endfn

fn spd_column win:i64 p:i64
  l = static SPD_L
  x = l.u64[0] + p * l.u64[1]
  y = l.u64[2]
  n = spd_n(win, p)
  if n == 0
    gm_slot(x, y, spd_marks(win, p, 0))
    hit(10 + p, x, y, gm_cw(), gm_ch())
    ret
  end
  at = spd_at(win, p)
  dn = 0
  for i 0 n
    if as_get(win, at + i) & 64 == 0
      dn += 1
    end
  end
  dy = gm_z(24)
  if n - dn > 1
    dy = clamp((l.u64[3] - y - gm_ch() - dn * gm_z(8)) / (n - dn - 1), gm_z(10), gm_z(24))
  end
  for i 0 n
    c = as_get(win, at + i)
    m = spd_marks(win, p, i)
    hh = gm_ch()
    if i < n - 1
      m = m | 10
      hh = dy
    end
    if c & 64 == 0
      gm_back(x, y, m)
      y += gm_z(8)
    else
      gm_card(c, x, y, m)
      hit(30 + p * 40 + imin(i, 39), x, y, gm_cw(), hh)
      y += dy
    end
  end
endfn

; under the columns: the runs that are done at the left, the stock at the right
fn spd_foot win:i64 fx:i64 fw:i64 y:i64
  dn = as_get(win, SPD_DONE)
  ds = as_get(win, SPD_DSUIT)
  for i 0 dn
    m = 2
    if i == dn - 1
      m = 0
    end
    gm_card(((ds >> (i * 2)) & 3) * 13 + 12, fx + 16 + i * gm_z(20), y, m)
  end
  k = spd_n(win, 10) / 10
  x = fx + fw - 16 - gm_cw()
  if k == 0
    gm_slot(x, y, spd_marks(win, 10, 0))
  end
  for i 0 k
    m = 2
    if i == k - 1
      m = spd_marks(win, 10, 0)
    end
    gm_back(x - (k - 1 - i) * gm_z(14), y, m)
  end
  hit(20, x - imax(k - 1, 0) * gm_z(14), y, gm_cw() + imax(k - 1, 0) * gm_z(14), gm_ch())
endfn

fn spd_status win:i64 rx:i64 y:i64
  b = static GM_T
  n = gm_app(b, 0, AT_SPD_SCORE)
  b[n] = 32
  n = uw_itoa(b, n + 1, spd_score(win))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_app(b, n + 3, AT_SPD_MOVES)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, SPD_MOVES))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_clock(b, n + 3, spd_secs(win))
  gm_say_r(F_SMALL, rx, y, n, th_muted())
endfn

fn spd_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if as_get(win, SPD_ST) == 0
    spd_new(win)
  end
  ty = y + TITLEH + 12
  btn(1, x + 16, ty, 110, AT_SPD_NEW)
  btn(2, x + 134, ty, 76, AT_SPD_UNDO)
  btn(3, x + 218, ty, 76, AT_SPD_HINT)
  nx = as_get(win, SPD_NEXT)
  ch = 0
  if nx == 2
    ch = 1
  end
  if nx == 4
    ch = 2
  end
  segs(4, x + 306, ty, (3 << 32) | 100, (AT_SPD_S1 << 8) | ch)
  spd_status(win, x + w - 20, ty + 9)
  fx = x + 12
  fy = ty + 48
  fw = w - 24
  fh = y + h - 12 - fy
  gm_felt(fx, fy, fw, fh)
  l = static SPD_L
  gm_fit(fw, fh, 820, 620)
  g = gm_gap(fw, 10, 2)
  l.u64[0] = fx + gm_left(fw, 10, g)
  l.u64[1] = gm_cw() + g
  l.u64[2] = fy + 16
  l.u64[3] = fy + fh - gm_ch() - 40
  for p 0 10
    spd_column(win, p)
  end
  spd_foot(win, fx, fw, fy + fh - gm_ch() - 16)
  msg = as_get(win, SPD_MSG)
  my = fy + fh - 60
  if msg == 1
    dkc(F_SMALL, fx, fw, my, AT_SPD_NOHINT, pu_ink(PU_GREEN))
  end
  if msg == 2
    dkc(F_SMALL, fx, fw, my, AT_SPD_DEALHINT, pu_ink(PU_GREEN))
  end
  if msg == 3
    dkc(F_SMALL, fx, fw, my, AT_SPD_EMPTY, pu_ink(PU_GREEN))
  end
  if msg == 4
    dkc(F_SMALL, fx, fw, my, AT_SPD_NEXT, pu_ink(PU_GREEN))
  end
  if as_get(win, SPD_ST) == 2
    gm_sheet(fx + fw / 2, fy + fh / 2, AT_SPD_WON, AT_SPD_WON2)
    hot_set(1)
    btn(1, fx + fw / 2 - 70, fy + fh / 2 + 24, 140, AT_SPD_AGAIN)
  end
endfn

fn spd_mode win:i64 s:i64
  as_set(win, SPD_NEXT, s)
  as_set(win, SPD_MSG, 4)
  ; nothing played yet: deal that game at once
  if as_get(win, SPD_T0) == 0
    spd_new(win)
  end
endfn

fn spd_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, SPD_CUR, 0)
  if hit == 1
    spd_new(win)
  end
  if hit == 2
    spd_undo(win)
  end
  if hit == 3
    spd_hint(win)
  end
  if hit == 4
    spd_mode(win, 1)
  end
  if hit == 5
    spd_mode(win, 2)
  end
  if hit == 6
    spd_mode(win, 4)
  end
  if hit >= 10
    if hit <= 20
      spd_pick(win, hit - 10, 0)
    end
  end
  if hit >= 30
    if hit < 430
      spd_pick(win, (hit - 30) / 40, (hit - 30) % 40)
    end
  end
  if hit == 0
    as_set(win, SPD_SELP, 0)
  end
endfn

fn spd_key win:i64 c:i64 mods:i64
  if c >= 200
    if c <= 203
      cur = as_get(win, SPD_CUR)
      p = (cur & 255) - 1
      i = cur >> 8
      if p < 0
        p = 0
        i = spd_n(win, 0) - 1
        c = 0
      end
      if c == 200
        if p > 0
          p -= 1
        end
        i = spd_n(win, p) - 1
      end
      if c == 201
        if p < 9
          p += 1
        end
        i = spd_n(win, p) - 1
      end
      if c == 202
        if i > 0
          if spd_get(win, p, i - 1) & 64 != 0
            i -= 1
          end
        end
      end
      if c == 203
        if i < spd_n(win, p) - 1
          i += 1
        end
      end
      as_set(win, SPD_CUR, (p + 1) | (imax(i, 0) << 8))
      ret
    end
  end
  if c == 13
    c = 32
  end
  if c == 32
    if as_get(win, SPD_ST) == 2
      spd_new(win)
      ret
    end
    cur = as_get(win, SPD_CUR)
    if cur != 0
      spd_pick(win, (cur & 255) - 1, cur >> 8)
    end
    ret
  end
  if c == 27
    as_set(win, SPD_SELP, 0)
    as_set(win, SPD_HINT, 0)
  end
  if c >= 65
    if c <= 90
      c += 32
    end
  end
  if c == 110
    spd_new(win)
  end
  if c == 117
    spd_undo(win)
  end
  if c == 122
    spd_undo(win)
  end
  if c == 104
    spd_hint(win)
  end
  if c == 100
    spd_pick(win, 10, 0)
  end
  if c == 49
    spd_mode(win, 1)
  end
  if c == 50
    spd_mode(win, 2)
  end
  if c == 52
    spd_mode(win, 4)
  end
endfn

fn spd_tick win:i64
  if as_get(win, SPD_ST) == 1
    gm_beat(win, SPD_T0)
  end
endfn
