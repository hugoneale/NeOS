; pkg/hearts: Hearts for one person and three players the computer plays. Thirteen cards each. Before most hands three cards
; are passed on: to the left, to the right, across, then none. The two of clubs starts; follow the suit that was led if you can.
; Whoever takes a trick takes its points: one for each heart, thirteen for the queen of spades. Taking all 26 gives them to the
; three others instead. The game ends when someone reaches 100, and the lowest score wins.
; Players: 0 you, 1 West, 2 North, 3 East; play goes that way round. A card is suit * 13 + rank (games/kit.p); the ace is high.
const HRT_ST 0       ; 0 choosing cards to pass, 1 playing, 2 the hand is over, 3 the game is over
const HRT_ROUND 1    ; hands played before this one
const HRT_TURN 2
const HRT_LEAD 3     ; who led this trick
const HRT_NTR 4      ; cards in the trick
const HRT_BROKEN 5   ; a heart has been played
const HRT_TRICKS 6   ; tricks played in this hand
const HRT_WAIT 7     ; ticks the finished trick stays on the table
const HRT_CUR 8      ; the card the keys are on, + 1
const HRT_MSG 9      ; a rule that stopped a card: 1 to 4
const HRT_CLK 10     ; ticks, for the pace of the other players
const HRT_SEL 11     ; the cards picked for passing, one bit a place in the hand
const HRT_TR 12      ; 12 to 15: each player's card in the trick, + 1
const HRT_TOT 16     ; 16 to 19: points in the game
const HRT_RP 20      ; 20 to 23: points in this hand
const HRT_HN 24      ; 24 to 27: cards in hand
const HRT_HINT 28    ; a suggested card, + 1
const HRT_MOON 29    ; who took all 26 in the hand just over, + 1
const HRT_BEGUN 30   ; the game counts as played
const HRT_T0 31
const HRT_H 32       ; 32 to 83: the hands, 13 cells each
const HRT_OUT 84     ; 84 to 87: the ranks of each suit that have been played, one bit each
static HRT_D 64
static HRT_X 16

fn hrt_hn win:i64 p:i64 -> i64
  ret as_get(win, HRT_HN + p)
endfn

fn hrt_h win:i64 p:i64 i:i64 -> i64
  ret as_get(win, HRT_H + p * 13 + i)
endfn

; how high a card is in its suit: the two is 0, the ace 12
fn hrt_val c:i64 -> i64
  ret (c % 13 + 12) % 13
endfn

; points a card costs
fn hrt_pts c:i64 -> i64
  if c / 13 == 1
    ret 1
  end
  if c == 11
    ret 13
  end
  ret 0
endfn

; where a card stands in a sorted hand: clubs, diamonds, spades, hearts
fn hrt_ord c:i64 -> i64
  su = c / 13
  o = 0
  if su == 3
    o = 1
  end
  if su == 0
    o = 2
  end
  if su == 1
    o = 3
  end
  ret o * 13 + hrt_val(c)
endfn

fn hrt_rm win:i64 p:i64 i:i64 -> i64
  n = hrt_hn(win, p)
  at = HRT_H + p * 13
  c = as_get(win, at + i)
  k = i
  while k + 1 < n
    as_set(win, at + k, as_get(win, at + k + 1))
    k += 1
  end
  as_set(win, HRT_HN + p, n - 1)
  ret c
endfn

; put card c into the hand of p, in its place
fn hrt_add win:i64 p:i64 c:i64
  n = hrt_hn(win, p)
  at = HRT_H + p * 13
  k = n
  while k > 0
    if hrt_ord(as_get(win, at + k - 1)) < hrt_ord(c)
      break
    end
    as_set(win, at + k, as_get(win, at + k - 1))
    k -= 1
  end
  as_set(win, at + k, c)
  as_set(win, HRT_HN + p, n + 1)
endfn

; does p hold a card of suit su; does p hold card c
fn hrt_has_suit win:i64 p:i64 su:i64 -> i64
  n = hrt_hn(win, p)
  for i 0 n
    if hrt_h(win, p, i) / 13 == su
      ret 1
    end
  end
  ret 0
endfn

fn hrt_find win:i64 p:i64 c:i64 -> i64
  n = hrt_hn(win, p)
  for i 0 n
    if hrt_h(win, p, i) == c
      ret i
    end
  end
  ret 0 - 1
endfn

fn hrt_played win:i64 c:i64 -> i64
  ret (as_get(win, HRT_OUT + c / 13) >> (c % 13)) & 1
endfn

fn hrt_start win:i64
  as_set(win, HRT_ST, 1)
  as_set(win, HRT_SEL, 0)
  as_set(win, HRT_NTR, 0)
  as_set(win, HRT_WAIT, 0)
  for p 0 4
    if hrt_find(win, p, 27) >= 0
      as_set(win, HRT_TURN, p)
      as_set(win, HRT_LEAD, p)
    end
  end
endfn

; deal the next hand
fn hrt_deal win:i64
  d = static HRT_D
  for i 0 52
    d[i] = i
  end
  gm_tseed()
  gm_shuffle(d, 52)
  for i 2 16
    if i != HRT_CLK
      as_set(win, i, 0)
    end
  end
  for i 20 30
    as_set(win, i, 0)
  end
  for i 84 88
    as_set(win, i, 0)
  end
  for i 0 52
    hrt_add(win, i & 3, d[i])
  end
  if as_get(win, HRT_ROUND) & 3 == 3
    hrt_start(win)
  else
    as_set(win, HRT_ST, 0)
  end
endfn

fn hrt_new win:i64
  for i 0 126
    as_set(win, i, 0)
  end
  hrt_deal(win)
endfn

fn hrt_init win:i64
  hrt_new(win)
endfn

; ---------------------------------------------------------------- the rules
; may p play card i of the hand now: 0 yes, else the rule that says no (1 to 4)
fn hrt_legal win:i64 p:i64 i:i64 -> i64
  c = hrt_h(win, p, i)
  n = hrt_hn(win, p)
  if as_get(win, HRT_NTR) == 0
    if as_get(win, HRT_TRICKS) == 0
      if c != 27
        ret 2
      end
      ret 0
    end
    if c / 13 == 1
      if as_get(win, HRT_BROKEN) == 0
        for k 0 n
          if hrt_h(win, p, k) / 13 != 1
            ret 4
          end
        end
      end
    end
    ret 0
  end
  ls = (as_get(win, HRT_TR + as_get(win, HRT_LEAD)) - 1) / 13
  if c / 13 == ls
    ret 0
  end
  if hrt_has_suit(win, p, ls) != 0
    ret 1
  end
  if as_get(win, HRT_TRICKS) == 0
    if hrt_pts(c) != 0
      for k 0 n
        if hrt_pts(hrt_h(win, p, k)) == 0
          ret 3
        end
      end
    end
  end
  ret 0
endfn

fn hrt_play win:i64 p:i64 i:i64
  c = hrt_rm(win, p, i)
  as_set(win, HRT_TR + p, c + 1)
  as_set(win, HRT_OUT + c / 13, as_get(win, HRT_OUT + c / 13) | (1 << (c % 13)))
  if c / 13 == 1
    as_set(win, HRT_BROKEN, 1)
  end
  n = as_get(win, HRT_NTR) + 1
  as_set(win, HRT_NTR, n)
  as_set(win, HRT_HINT, 0)
  as_set(win, HRT_MSG, 0)
  if n == 4
    as_set(win, HRT_WAIT, 36)
  else
    as_set(win, HRT_TURN, (p + 1) & 3)
  end
  if p == 0
    as_set(win, HRT_CUR, clamp(as_get(win, HRT_CUR), 0, hrt_hn(win, 0)))
    as_set(win, HRT_CLK, 1)
  end
endfn

; the hand is over: count it, and see whether the game is
fn hrt_count win:i64
  as_set(win, HRT_MOON, 0)
  for p 0 4
    if as_get(win, HRT_RP + p) == 26
      as_set(win, HRT_MOON, p + 1)
    end
  end
  m = as_get(win, HRT_MOON)
  if m != 0
    for p 0 4
      as_set(win, HRT_RP + p, 26)
    end
    as_set(win, HRT_RP + m - 1, 0)
  end
  top = 0
  for p 0 4
    t = as_get(win, HRT_TOT + p) + as_get(win, HRT_RP + p)
    as_set(win, HRT_TOT + p, t)
    if t > top
      top = t
    end
  end
  as_set(win, HRT_ST, 2)
  as_set(win, HRT_ROUND, as_get(win, HRT_ROUND) + 1)
  if top >= 100
    as_set(win, HRT_ST, 3)
    if hrt_winner(win) == 0
      gm_win(GM_HEARTS, (gget(G_TICK) - as_get(win, HRT_T0)) / 30, 0)
    else
      gm_lose(GM_HEARTS)
    end
  end
endfn

; who has the fewest points; you, when you share the lead
fn hrt_winner win:i64 -> i64
  w = 0
  for p 1 4
    if as_get(win, HRT_TOT + p) < as_get(win, HRT_TOT + w)
      w = p
    end
  end
  ret w
endfn

; the trick is full and was looked at: who takes it
fn hrt_take win:i64
  ld = as_get(win, HRT_LEAD)
  ls = (as_get(win, HRT_TR + ld) - 1) / 13
  w = ld
  best = 0 - 1
  pts = 0
  for p 0 4
    c = as_get(win, HRT_TR + p) - 1
    pts += hrt_pts(c)
    if c / 13 == ls
      if hrt_val(c) > best
        best = hrt_val(c)
        w = p
      end
    end
    as_set(win, HRT_TR + p, 0)
  end
  as_set(win, HRT_RP + w, as_get(win, HRT_RP + w) + pts)
  as_set(win, HRT_NTR, 0)
  as_set(win, HRT_LEAD, w)
  as_set(win, HRT_TURN, w)
  as_set(win, HRT_TRICKS, as_get(win, HRT_TRICKS) + 1)
  if as_get(win, HRT_TRICKS) == 13
    hrt_count(win)
  end
endfn

; ---------------------------------------------------------------- the other players
; how much p wants to be rid of card c when it may throw anything
fn hrt_dump win:i64 p:i64 c:i64 -> i64
  if c == 11
    ret 100
  end
  if c / 13 == 0
    if hrt_val(c) > 10
      if hrt_played(win, 11) == 0
        ret 60 + hrt_val(c)
      end
    end
  end
  if c / 13 == 1
    ret 30 + hrt_val(c)
  end
  ret hrt_val(c)
endfn

; the card p should play now: its place in the hand
fn hrt_think win:i64 p:i64 -> i64
  n = hrt_hn(win, p)
  ntr = as_get(win, HRT_NTR)
  pick = 0 - 1
  bs = 0 - 10000
  ; what the trick holds so far
  ls = 0
  cur = 0 - 1
  pts = 0
  if ntr > 0
    ls = (as_get(win, HRT_TR + as_get(win, HRT_LEAD)) - 1) / 13
    for q 0 4
      t = as_get(win, HRT_TR + q) - 1
      if t >= 0
        pts += hrt_pts(t)
        if t / 13 == ls
          if hrt_val(t) > cur
            cur = hrt_val(t)
          end
        end
      end
    end
  end
  follow = 0
  if ntr > 0
    follow = hrt_has_suit(win, p, ls)
  end
  for i 0 n
    if hrt_legal(win, p, i) == 0
      c = hrt_h(win, p, i)
      v = hrt_val(c)
      s = 0
      if ntr == 0
        ; leading: low cards, hearts late; low spades draw the queen out when someone else holds her
        s = 0 - v * 2
        if c / 13 == 1
          s -= 6
        end
        if c / 13 == 0
          if hrt_played(win, 11) == 0
            if v >= 10
              s -= 30
            else
              if hrt_find(win, p, 11) < 0
                s += 8 + v * 3
              end
            end
          end
        end
      else
        if follow != 0
          if v < cur
            ; under the card that wins: the highest that still goes under, the queen of spades above all
            s = 100 + v
            if c == 11
              s = 200
            end
          else
            ; this card would take the trick
            if ntr == 3
              if pts == 0
                s = v
              else
                s = 0 - v
              end
            else
              s = 0 - v
            end
            if c == 11
              s = 0 - 90
            end
            if c / 13 == 0
              if v > 10
                if hrt_played(win, 11) == 0
                  s -= 40
                end
              end
            end
          end
        else
          s = hrt_dump(win, p, c)
        end
      end
      if s > bs
        bs = s
        pick = i
      end
    end
  end
  ret pick
endfn

; the three cards p passes on, taken out of the hand into HRT_X at p * 3
fn hrt_give win:i64 p:i64
  x = static HRT_X
  for k 0 3
    n = hrt_hn(win, p)
    pick = 0
    bs = 0 - 1
    sp = 0
    for i 0 n
      if hrt_h(win, p, i) / 13 == 0
        sp += 1
      end
    end
    for i 0 n
      c = hrt_h(win, p, i)
      s = hrt_val(c)
      if c / 13 == 1
        s += 4
      end
      if c / 13 == 0
        if hrt_val(c) >= 10
          if sp < 5
            s += 30
          end
        end
      end
      if s > bs
        bs = s
        pick = i
      end
    end
    x[p * 3 + k] = hrt_rm(win, p, pick)
  end
endfn

; pass the cards on: yours are the three picked
fn hrt_pass win:i64
  x = static HRT_X
  sel = as_get(win, HRT_SEL)
  if popcnt(sel) != 3
    ret
  end
  k = 0
  i = 12
  while i >= 0
    if (sel >> i) & 1 != 0
      x[k] = hrt_rm(win, 0, i)
      k += 1
    end
    i -= 1
  end
  for p 1 4
    hrt_give(win, p)
  end
  dir = as_get(win, HRT_ROUND) & 3
  to = 1
  if dir == 1
    to = 3
  end
  if dir == 2
    to = 2
  end
  for p 0 4
    for j 0 3
      hrt_add(win, (p + to) & 3, x[p * 3 + j])
    end
  end
  hrt_start(win)
endfn

; a press on card i of your hand
fn hrt_card win:i64 i:i64
  st = as_get(win, HRT_ST)
  if i >= hrt_hn(win, 0)
    ret
  end
  as_set(win, HRT_HINT, 0)
  if st == 0
    sel = as_get(win, HRT_SEL)
    if (sel >> i) & 1 != 0
      as_set(win, HRT_SEL, sel ^ (1 << i))
      ret
    end
    if popcnt(sel) < 3
      as_set(win, HRT_SEL, sel | (1 << i))
    end
    ret
  end
  if st != 1
    ret
  end
  if as_get(win, HRT_TURN) != 0
    ret
  end
  if as_get(win, HRT_WAIT) != 0
    ret
  end
  r = hrt_legal(win, 0, i)
  if r != 0
    as_set(win, HRT_MSG, r)
    ret
  end
  if as_get(win, HRT_BEGUN) == 0
    as_set(win, HRT_BEGUN, 1)
    as_set(win, HRT_T0, gget(G_TICK))
    gm_begin(GM_HEARTS)
  end
  hrt_play(win, 0, i)
endfn

fn hrt_hint win:i64
  st = as_get(win, HRT_ST)
  if st == 0
    ; the three the computer would pass: try on a copy of nothing, just mark the highest
    as_set(win, HRT_SEL, 0)
    n = hrt_hn(win, 0)
    for k 0 3
      pick = 0
      bs = 0 - 1
      for i 0 n
        if (as_get(win, HRT_SEL) >> i) & 1 == 0
          c = hrt_h(win, 0, i)
          s = hrt_val(c)
          if c / 13 == 1
            s += 4
          end
          if c == 11
            s += 30
          end
          if s > bs
            bs = s
            pick = i
          end
        end
      end
      as_set(win, HRT_SEL, as_get(win, HRT_SEL) | (1 << pick))
    end
    ret
  end
  if st == 1
    if as_get(win, HRT_TURN) == 0
      if as_get(win, HRT_WAIT) == 0
        as_set(win, HRT_HINT, hrt_think(win, 0) + 1)
      end
    end
  end
endfn

; time passes: a full trick lies for a moment, then the others play one card at a time
fn hrt_tick win:i64
  gm_beat(win, HRT_T0)
  if as_get(win, HRT_ST) != 1
    ret
  end
  w = as_get(win, HRT_WAIT)
  if w > 0
    as_set(win, HRT_WAIT, w - 1)
    if w == 1
      hrt_take(win)
      as_set(win, HRT_CLK, 1)
    end
    ret
  end
  p = as_get(win, HRT_TURN)
  if p == 0
    ret
  end
  k = as_get(win, HRT_CLK) + 1
  as_set(win, HRT_CLK, k)
  if k % 14 != 0
    ret
  end
  i = hrt_think(win, p)
  if i >= 0
    hrt_play(win, p, i)
  end
endfn

; ---------------------------------------------------------------- the picture
fn hrt_name p:i64 -> i64
  if p == 1
    ret AT_HRT_WEST
  end
  if p == 2
    ret AT_HRT_NORTH
  end
  if p == 3
    ret AT_HRT_EAST
  end
  ret AT_HRT_YOU
endfn

; "West 23" with what this hand has cost so far, in the middle of w at x y
fn hrt_label win:i64 p:i64 x:i64 y:i64 w:i64
  b = static GM_T
  n = gm_app(b, 0, hrt_name(p))
  b[n] = 32
  b[n + 1] = 32
  n = uw_itoa(b, n + 2, as_get(win, HRT_TOT + p))
  rp = as_get(win, HRT_RP + p)
  if as_get(win, HRT_ST) == 1
    if rp > 0
      b[n] = 32
      b[n + 1] = 43
      n = uw_itoa(b, n + 2, rp)
    end
  end
  col = pu_ink(PU_GREEN)
  f = F_SMALL
  if as_get(win, HRT_ST) == 1
    if as_get(win, HRT_TURN) == p
      if as_get(win, HRT_WAIT) == 0
        f = F_BTN
      end
    end
  end
  gm_say_c(f, x, y, n, fit(w, col))
endfn

fn hrt_others win:i64 fx:i64 fy:i64 fw:i64 fh:i64
  ; North: a row of backs at the top
  n = hrt_hn(win, 2)
  x = fx + fw / 2 - (gm_cw() + imax(n - 1, 0) * gm_z(14)) / 2
  for i 0 n
    m = 2
    if i == n - 1
      m = 0
    end
    gm_back(x + i * gm_z(14), fy + 36, m)
  end
  hrt_label(win, 2, fx, fy + 10, fw)
  ; West and East: a column each
  for s 0 2
    p = 1 + s * 2
    n = hrt_hn(win, p)
    x = fx + 20
    if s == 1
      x = fx + fw - 20 - gm_cw()
    end
    y = fy + fh / 2 - 60 - (gm_ch() + imax(n - 1, 0) * gm_z(10)) / 2
    for i 0 n
      m = 2
      if i == n - 1
        m = 0
      end
      gm_back(x, y + i * gm_z(10), m)
    end
    hrt_label(win, p, x - 20, y - 26, gm_cw() + 40)
  end
endfn

fn hrt_trick win:i64 cx:i64 cy:i64
  for k 0 4
    p = (as_get(win, HRT_LEAD) + k) & 3
    c = as_get(win, HRT_TR + p) - 1
    if c >= 0
      x = cx - gm_cw() / 2
      y = cy - gm_ch() / 2
      if p == 0
        y += gm_z(44)
      end
      if p == 2
        y -= gm_z(44)
      end
      if p == 1
        x -= gm_z(64)
      end
      if p == 3
        x += gm_z(64)
      end
      gm_card(c, x, y, 0)
    end
  end
endfn

fn hrt_mine win:i64 fx:i64 fw:i64 y:i64
  n = hrt_hn(win, 0)
  st = as_get(win, HRT_ST)
  step = gm_z(40)
  x = fx + fw / 2 - (gm_cw() + imax(n - 1, 0) * step) / 2
  for i 0 n
    m = 0
    yy = y
    if (as_get(win, HRT_SEL) >> i) & 1 != 0
      yy -= gm_z(18)
      m = 1
    end
    if as_get(win, HRT_HINT) == i + 1
      m = m | 4
      yy -= gm_z(18)
    end
    if as_get(win, HRT_CUR) == i + 1
      m = m | 16
    end
    gm_card(hrt_h(win, 0, i), x + i * step, yy, m | 32)
    ww = step
    if i == n - 1
      ww = gm_cw()
    end
    hit(30 + i, x + i * step, yy, ww, gm_ch() + y - yy)
  end
  hrt_label(win, 0, fx, y - 50, fw)
endfn

; the sheet after a hand: what it cost each player, and the totals
fn hrt_sheet win:i64 cx:i64 cy:i64
  b = static GM_T
  x = cx - 190
  y = cy - 130
  rrect(x, y + 3, 380, 260, pk(12, 0x000000, 60))
  rrect(x, y, 380, 260, pk(12, th_edge(), 256))
  rrect(x + 1, y + 1, 378, 258, pk(11, th_field(), 256))
  st = as_get(win, HRT_ST)
  n = 0
  if st == 3
    w = hrt_winner(win)
    if w == 0
      n = gm_app(b, 0, AT_HRT_YOUWON)
    else
      n = gm_app(b, 0, hrt_name(w))
      b[n] = 32
      n = gm_app(b, n + 1, AT_HRT_WONG)
    end
  else
    m = as_get(win, HRT_MOON)
    if m != 0
      n = gm_app(b, 0, hrt_name(m - 1))
      b[n] = 32
      n = gm_app(b, n + 1, AT_HRT_MOON)
    else
      n = gm_app(b, 0, AT_HRT_HAND)
      b[n] = 32
      n = uw_itoa(b, n + 1, as_get(win, HRT_ROUND))
    end
  end
  f = F_ROWT
  if n > 30
    f = F_SMALL
  end
  gm_say_c(f, x, y + 18, n, fit(380, th_ink()))
  dkr(F_SMALL, x + 250, y + 56, AT_HRT_ROUND, th_muted())
  dkr(F_SMALL, x + 340, y + 56, AT_HRT_TOTAL, th_muted())
  for p 0 4
    ry = y + 82 + p * 28
    dk(F_BODY, x + 40, ry, hrt_name(p), th_ink())
    n = uw_itoa(b, 0, as_get(win, HRT_RP + p))
    gm_say_r(F_BODY, x + 250, ry, n, th_ink())
    n = uw_itoa(b, 0, as_get(win, HRT_TOT + p))
    gm_say_r(F_BODY, x + 340, ry, n, th_ink())
  end
  hot_set(1)
  if st == 3
    btn(1, cx - 70, y + 206, 140, AT_HRT_AGAIN)
  else
    btn(3, cx - 70, y + 206, 140, AT_HRT_NEXT)
  end
endfn

fn hrt_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if hrt_hn(win, 0) + as_get(win, HRT_ST) + as_get(win, HRT_NTR) == 0
    hrt_new(win)
  end
  ty = y + TITLEH + 12
  btn(1, x + 16, ty, 110, AT_HRT_NEW)
  btn(2, x + 134, ty, 76, AT_HRT_HINT)
  dkr(F_SMALL, x + w - 20, ty + 9, AT_HRT_KEYS, th_muted())
  fx = x + 12
  fy = ty + 48
  fw = w - 24
  fh = y + h - 12 - fy
  gm_felt(fx, fy, fw, fh)
  gm_fit(fw, fh, 800, 610)
  st = as_get(win, HRT_ST)
  cx = fx + fw / 2
  cy = fy + fh / 2 - 60
  hrt_others(win, fx, fy, fw, fh)
  hrt_trick(win, cx, cy)
  hrt_mine(win, fx, fw, fy + fh - gm_ch() - 20)
  my = fy + fh - gm_ch() - 96
  ink = pu_ink(PU_GREEN)
  if st == 0
    dkc(F_BODY, fx, fw, cy - 40, AT_HRT_PICK, ink)
    if popcnt(as_get(win, HRT_SEL)) == 3
      hot_set(1)
    end
    btn(4, cx - 120, cy, 240, AT_HRT_PASS1 + (as_get(win, HRT_ROUND) & 3))
  end
  if st == 1
    msg = as_get(win, HRT_MSG)
    if msg != 0
      dkc(F_SMALL, fx, fw, my, AT_HRT_R1 + msg - 1, ink)
    else
      if as_get(win, HRT_TURN) == 0
        if as_get(win, HRT_WAIT) == 0
          dkc(F_SMALL, fx, fw, my, AT_HRT_TURN, ink)
        end
      end
    end
  end
  if st >= 2
    hrt_sheet(win, cx, fy + fh / 2 - 30)
  end
endfn

fn hrt_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, HRT_CUR, 0)
  if hit == 1
    hrt_new(win)
  end
  if hit == 2
    hrt_hint(win)
  end
  if hit == 3
    if as_get(win, HRT_ST) == 2
      hrt_deal(win)
    end
  end
  if hit == 4
    if as_get(win, HRT_ST) == 0
      hrt_pass(win)
    end
  end
  if hit >= 30
    if hit < 43
      hrt_card(win, hit - 30)
    end
  end
endfn

fn hrt_key win:i64 c:i64 mods:i64
  cur = as_get(win, HRT_CUR)
  n = hrt_hn(win, 0)
  if c == 200
    as_set(win, HRT_CUR, clamp(cur - 1, 1, imax(n, 1)))
    ret
  end
  if c == 201
    as_set(win, HRT_CUR, clamp(cur + 1, 1, imax(n, 1)))
    ret
  end
  if c == 13
    c = 32
  end
  st = as_get(win, HRT_ST)
  if c == 32
    if st == 2
      hrt_deal(win)
      ret
    end
    if st == 3
      hrt_new(win)
      ret
    end
    hn = as_get(win, HRT_HINT)
    if hn != 0
      hrt_card(win, hn - 1)
      ret
    end
    if cur > 0
      hrt_card(win, cur - 1)
    end
    ret
  end
  if c >= 65
    if c <= 90
      c += 32
    end
  end
  if c == 110
    hrt_new(win)
  end
  if c == 104
    hrt_hint(win)
  end
  if c == 112
    if st == 0
      hrt_pass(win)
    end
  end
endfn
