; pkg/modegames, b_view.p: what is on the screen. Every control is told with mdg_ctl, so that the arrow keys and a controller find
; their way by where things are (c_hand.p). Numbers: 10 to 13 the four pages, 14 the search, 20 to 27 a game, 50 to 54 what the
; library shows, 60 Play, 61 on the desktop, 70 71 light and dark, 72 to 74 sizes, 75 Settings.
fn mdg_ctl id:i64 x:i64 y:i64 w:i64 h:i64
  f = static MDG_F
  n = f.u64[0]
  if n < 60
    o = 1 + n * 5
    f.u64[o] = id
    f.u64[o + 1] = x
    f.u64[o + 2] = y
    f.u64[o + 3] = w
    f.u64[o + 4] = h
    f.u64[0] = n + 1
  end
  hit(id, x, y, w, h)
endfn

; the frame round the control the keys are on; what it frames is drawn over it
fn mdg_ring win:i64 id:i64 x:i64 y:i64 wh:i64 r:i64
  if as_get(win, MDG_FOC) != id
    ret
  end
  w = wh >> 16
  h = wh & 65535
  c = 0xffffff
  if mdg_day(win) != 0
    c = 0xc4102c
  end
  rrect(x - 12, y - 12, w + 24, h + 24, pk(r + 12, 0xff5a5f, 105))
  rrect(x - 8, y - 8, w + 16, h + 16, pk(r + 8, c, 256))
  rrect(x - 4, y - 4, w + 8, h + 8, pk(r + 4, mdg_ground(win), 256))
endfn

; a pill with a word: how 0 quiet, 1 chosen. Answers where it ends
fn mdg_pill win:i64 id:i64 x:i64 y:i64 k:i64 how:i64 -> i64
  f = mdg_f(2)
  h = mdg_v(56)
  w = dkw(f, k) + mdg_v(52)
  mdg_ring(win, id, x, y, (w << 16) | h, h / 2)
  c = mdg_ink(win)
  if how == 1
    rrect(x, y, w, h, pk(h / 2, mdg_pale(win), 256))
    c = 0x23131a
  else
    rrect(x, y, w, h, pk(h / 2, mdg_plate(win), 256))
  end
  dkc(f, x, w, y + (h - mdg_lh(f)) / 2, k, c)
  mdg_ctl(id, x, y, w, h)
  ret x + w
endfn
; what a chosen thing stands on
fn mdg_pale win:i64 -> i64
  if mdg_day(win) != 0
    ret 0xffb9bd
  end
  ret 0xffffff
endfn

; the clock as the desktop shows it: 9:41 PM
fn mdg_clock rx:i64 y:i64 f:i64 col:i64
  b = static GM_T
  hm = gget(G_HM)
  hh = hm / 100
  mi = hm % 100
  h2 = hh % 12
  if h2 == 0
    h2 = 12
  end
  n = uw_itoa(b, 0, h2)
  b[n] = 58
  b[n + 1] = 48 + mi / 10
  b[n + 2] = 48 + mi % 10
  b[n + 3] = 32
  b[n + 4] = 65
  if hh >= 12
    b[n + 4] = 80
  end
  b[n + 5] = 77
  gm_say_r(f, rx, y, n + 6, col)
endfn

fn mdg_bar win:i64 x:i64 y:i64 w:i64
  ink = mdg_ink(win)
  p = as_get(win, MDG_PAGE)
  if p == 4
    p = as_get(win, MDG_FROM)
  end
  dk(F_SUB2, x + 84, y + 21, AT_MDG_NAME, ink)
  tx = x + 84 + dkw(F_SUB2, AT_MDG_NAME) + 28
  for i 0 4
    tw = dkw(F_BTN, AT_MDG_T0 + i) + 36
    if as_get(win, MDG_FOC) == 10 + i
      rrect(tx - 3, y + 11, tw + 6, 46, pk(23, 0xff5a5f, 256))
      rrect(tx, y + 14, tw, 40, pk(20, mdg_ground(win), 256))
    end
    c = ink
    if i == p
      rrect(tx, y + 14, tw, 40, pk(20, mdg_plate(win), 256))
    else
      c = mdg_dim(win)
    end
    dkc(F_BTN, tx, tw, y + 23, AT_MDG_T0 + i, c)
    mdg_ctl(10 + i, tx, y + 14, tw, 40)
    tx += tw + 6
  end
  rx = x + w - 28
  mdg_clock(rx, y + 23, F_BTN, ink)
  rx -= 100
  n = as_get(win, MDG_PADS)
  if n > 0
    b = static GM_T
    m = 0
    if n == 1
      m = gm_app(b, 0, AT_MDG_PAD1)
    else
      m = uw_itoa(b, 0, n)
      b[m] = 32
      m = gm_app(b, m + 1, AT_MDG_PADN)
    end
    gm_say_r(F_SMALL, rx, y + 25, m, mdg_dim(win))
    s = slice b 0 m
    rx -= dtw(F_SMALL, s) + 36
    icon(107, rx, y + 21, 26, PU_ROSE)
    rx -= 20
  end
  mdg_find(win, rx, y)
endfn

; the search at the right of the bar, ending at rx
fn mdg_find win:i64 rx:i64 y:i64
  w = 230
  x = rx - w
  n = as_get(win, MDG_QN)
  on = as_get(win, MDG_TYPE)
  if as_get(win, MDG_FOC) == 14
    rrect(x - 3, y + 11, w + 6, 46, pk(23, 0xff5a5f, 256))
  end
  if on != 0
    rrect(x - 3, y + 11, w + 6, 46, pk(23, 0xff5a5f, 256))
  end
  rrect(x, y + 14, w, 40, pk(20, mdg_plate(win), 256))
  ic(19, x + 14, y + 25, 18, mdg_dim(win))
  cur_area(x, y + 14, w, 40, CU_TEXT)
  q = static MDG_Q
  s = slice q 0 n
  if on != 0
    ln_draw(F_BODY, x + 42, y + 23, s, fit(w - 60, mdg_ink(win)))
  else
    if n == 0
      dk(F_BODY, x + 42, y + 23, AT_MDG_SEARCH, mdg_dim(win))
    else
      dtf(F_BODY, x + 42, y + 23, s, fit(w - 60, mdg_ink(win)))
    end
  end
  mdg_ctl(14, x, y + 14, w, 40)
endfn

; ---------------------------------------------------------------- words about a game, into GM_T; the new length
; "Today", "Yesterday", "5 days ago", "Never"
fn mdg_when b:buf n:i64 day:i64 -> i64
  if day == 0
    ret gm_app(b, n, AT_MDG_NEVER)
  end
  d = gget(G_DAY) - day
  if d <= 0
    ret gm_app(b, n, AT_MDG_TODAY)
  end
  if d == 1
    ret gm_app(b, n, AT_MDG_YDAY)
  end
  n = uw_itoa(b, n, d)
  b[n] = 32
  ret gm_app(b, n + 1, AT_MDG_DAYS)
endfn
; "Played 12 times, won 5"
fn mdg_how win:i64 b:buf g:i64 -> i64
  p = mdg_st(win, g, GM_PLAYED)
  if g == MDG_LAN
    ret gm_app(b, 0, AT_MDG_F3)
  end
  if p == 0
    ret gm_app(b, 0, AT_MDG_NOTYET)
  end
  n = 0
  if p == 1
    n = gm_app(b, 0, AT_MDG_ONCE)
  else
    n = gm_app(b, 0, AT_MDG_S0)
    b[n] = 32
    n = uw_itoa(b, n + 1, p)
    b[n] = 32
    n = gm_app(b, n + 1, AT_MDG_TIMES)
  end
  v = mdg_st(win, g, GM_WON)
  if v > 0
    b[n] = 44
    b[n + 1] = 32
    n = gm_app(b, n + 2, AT_MDG_WONC)
    b[n] = 32
    n = uw_itoa(b, n + 1, v)
  end
  ret n
endfn

; the green mark of a game that is open
fn mdg_mark win:i64 g:i64 x:i64 y:i64
  if as_get(win, MDG_ISO + g) == 0
    ret
  end
  rrect(x - 13, y - 13, 26, 26, pk(13, 0x12251c, 200))
  rrect(x - 8, y - 8, 16, 16, pk(8, 0x4fd69a, 256))
endfn

; where the name of a page stands: under the bar, which keeps its height on a small screen
fn mdg_title -> i64
  ret imax(mdg_y(88), mdg_g(4) + 60)
endfn

; a game as a card with its name; f the letters of the name
fn mdg_card win:i64 g:i64 x:i64 y:i64 wh:i64 f:i64
  w = wh >> 16
  h = wh & 65535
  r = mdg_v(24)
  mdg_ring(win, 20 + g, x, y, wh, r)
  art(g, x, y, wh, r)
  dkc(f, x, w, y + h * 88 / 100 - mdg_lh(f) * 6 / 10, AT_MDG_N0 + g, 0xffffff)
  mdg_mark(win, g, x + w - mdg_v(26), y + mdg_v(26))
  mdg_ctl(20 + g, x, y, w, h)
endfn

; the wide card: the game that was played last
fn mdg_hero win:i64 g:i64 x:i64 y:i64 wh:i64
  b = static GM_T
  w = wh >> 16
  h = wh & 65535
  r = mdg_v(28)
  mdg_ring(win, 20 + g, x, y, wh, r)
  art(g, x, y, wh, r | (1 << 8))
  lx = x + mdg_v(36)
  f = mdg_f(5)
  by = y + h - mdg_v(34)
  k = AT_MDG_NEW
  n = mdg_how(win, b, g)
  if mdg_st(win, g, GM_LAST) != 0
    k = AT_MDG_LASTP
    b[n] = 44
    b[n + 1] = 32
    n = mdg_when(b, n + 2, mdg_st(win, g, GM_LAST))
  end
  kp = AT_MDG_PLAY
  if as_get(win, MDG_ISO + g) != 0
    k = AT_MDG_ISOPEN
    kp = AT_MDG_BACKTO
  end
  f1 = mdg_f(1)
  gm_say(f1, lx, by - mdg_lh(f1), n, 0xf3e6ea)
  dk(f, lx, by - mdg_lh(f1) - mdg_lh(f) - 2, AT_MDG_N0 + g, 0xffffff)
  f0 = mdg_f(0)
  dk(f0, lx, by - mdg_lh(f1) - mdg_lh(f) - mdg_lh(f0) - 4, k, 0xe8d6db)
  f2 = mdg_f(2)
  ph = mdg_v(64)
  pw = dkw(f2, kp) + mdg_v(60)
  rrect(x + w - pw - mdg_v(34), by - ph, pw, ph, pk(ph / 2, 0xffffff, 256))
  dkc(f2, x + w - pw - mdg_v(34), pw, by - ph + (ph - mdg_lh(f2)) / 2, kp, 0x1a0c10)
  ; the card goes to the game's page and its button plays: two controls, the smaller one on top
  mdg_ctl(20 + g, x, y, w, h)
  hit(40 + g, x + w - pw - mdg_v(34), by - ph, pw, ph)
endfn

; ---------------------------------------------------------------- pages
fn mdg_home win:i64
  ink = mdg_ink(win)
  f = mdg_f(3)
  g0 = as_get(win, MDG_ORD)
  k = AT_MDG_JUMP
  if mdg_st(win, g0, GM_LAST) + as_get(win, MDG_ISO + g0) == 0
    k = AT_MDG_START
  end
  dk(f, mdg_x(72), mdg_y(94), k, ink)
  h = mdg_v(510)
  mdg_hero(win, g0, mdg_x(72), mdg_y(156), (mdg_v(920) << 16) | h)
  for i 1 3
    mdg_card(win, as_get(win, MDG_ORD + i), mdg_x(594 + i * 428), mdg_y(156), (mdg_v(400) << 16) | h, mdg_f(4))
  end
  dk(f, mdg_x(72), mdg_y(706), AT_MDG_WITH, ink)
  ; those above are not shown twice: the arrow keys would meet them twice
  n = 0
  for g 0 MDG_ALL
    up = 0
    for i 0 3
      if as_get(win, MDG_ORD + i) == g
        up = 1
      end
    end
    if up == 0
      mdg_card(win, g, mdg_x(72 + n * 359), mdg_y(764), (mdg_v(340) << 16) | mdg_v(210), mdg_f(2))
      n += 1
    end
  end
endfn

; does game g belong to what the library shows: the filter, and the letters in the search
fn mdg_fits win:i64 g:i64 v:i64 -> i64
  if v == 4
    if as_get(win, MDG_ISO + g) == 0
      ret 0
    end
  end
  if v >= 1
    if v <= 3
      if mdg_kind(g) != v
        ret 0
      end
    end
  end
  ret 1
endfn
fn mdg_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn
; the letters typed stand somewhere in its name
fn mdg_named win:i64 g:i64 -> i64
  m = as_get(win, MDG_QN)
  if m == 0
    ret 1
  end
  q = static MDG_Q
  b = static GM_T
  n = gm_app(b, 0, AT_MDG_N0 + g)
  for i 0 n
    if i + m <= n
      same = 1
      for j 0 m
        if mdg_low(b[i + j]) != mdg_low(q[j])
          same = 0
        end
      end
      if same != 0
        ret 1
      end
    end
  end
  ret 0
endfn

fn mdg_library win:i64
  b = static GM_T
  ink = mdg_ink(win)
  f = mdg_f(5)
  dk(f, mdg_x(72), mdg_title(), AT_MDG_T1, ink)
  dkr(mdg_f(0), mdg_x(1848), mdg_y(130), AT_MDG_SORT, mdg_dim(win))
  ; what to show, with how many there are
  v = as_get(win, MDG_FILT)
  x = mdg_x(72)
  y = mdg_y(182)
  f2 = mdg_f(2)
  ph = mdg_v(56)
  for k 0 5
    c = 0
    for g 0 MDG_ALL
      c += mdg_fits(win, g, k)
    end
    see = c
    if k != 4
      see = 1
    end
    if see > 0
      n = gm_app(b, 0, AT_MDG_F0 + k)
      b[n] = 32
      b[n + 1] = 32
      n = uw_itoa(b, n + 2, c)
      s = slice b 0 n
      pw = dtw(f2, s) + mdg_v(52)
      mdg_ring(win, 50 + k, x, y, (pw << 16) | ph, ph / 2)
      col = ink
      if k == v
        rrect(x, y, pw, ph, pk(ph / 2, mdg_pale(win), 256))
        col = 0x23131a
      else
        rrect(x, y, pw, ph, pk(ph / 2, mdg_plate(win), 256))
      end
      gm_say_c(f2, x, y + (ph - mdg_lh(f2)) / 2, n, fit(pw, col))
      mdg_ctl(50 + k, x, y, pw, ph)
      x += pw + mdg_v(14)
    end
  end
  mdg_shelf(win, v)
endfn

; the pictures of the library: 8, 6 or 4 in a row
fn mdg_shelf win:i64 v:i64
  b = static GM_T
  z = as_get(win, MDG_SIZE)
  cols = 8 - z * 2
  gap = 28
  tw = (1776 - (cols - 1) * gap) / cols
  th = 312
  if z == 0
    th = 264
  end
  f0 = mdg_f(0)
  i = 0
  for o 0 MDG_ALL
    g = as_get(win, MDG_ORD + o)
    if mdg_fits(win, g, v) != 0
      if mdg_named(win, g) != 0
        x = mdg_x(72 + (i % cols) * (tw + gap))
        y = mdg_y(272 + (i / cols) * (th + 64))
        f = mdg_f(4)
        if z == 0
          f = mdg_f(2)
        end
        mdg_card(win, g, x, y, (mdg_v(tw) << 16) | mdg_v(th), f)
        n = mdg_how(win, b, g)
        s = slice b 0 n
        dtf(f0, x + 4, y + mdg_v(th) + mdg_v(14), s, fit(mdg_v(tw) - 8, mdg_dim(win)))
        i += 1
      end
    end
  end
  if i == 0
    dk(mdg_f(3), mdg_x(72), mdg_y(300), AT_MDG_NONE, mdg_dim(win))
  end
endfn

; number k of game g as it is written, into GM_T: a count, a time, or a day; 0 when there is nothing to say
fn mdg_fact win:i64 b:buf g:i64 k:i64 -> i64
  v = mdg_st(win, g, GM_PLAYED)
  if k == 1
    v = mdg_st(win, g, GM_WON)
  end
  if k == 2
    v = mdg_st(win, g, GM_BEST)
  end
  if k == 3
    v = mdg_st(win, g, GM_TOP)
  end
  if k == 4
    v = mdg_st(win, g, GM_LONGEST)
  end
  if k == 5
    v = mdg_st(win, g, GM_LAST)
    if v == 0
      ret 0
    end
    ret mdg_when(b, 0, v)
  end
  if v == 0
    ret 0
  end
  if k == 2
    ret gm_clock(b, 0, v)
  end
  ret uw_itoa(b, 0, v)
endfn

fn mdg_scores win:i64
  b = static GM_T
  ink = mdg_ink(win)
  dim = mdg_dim(win)
  f = mdg_f(1)
  f0 = mdg_f(0)
  dk(mdg_f(5), mdg_x(72), mdg_title(), AT_MDG_T2, ink)
  p = 0
  w = 0
  for g 0 7
    p += mdg_st(win, g, GM_PLAYED)
    w += mdg_st(win, g, GM_WON)
  end
  n = uw_itoa(b, 0, p)
  b[n] = 32
  k = AT_MDG_TOTAL
  if p == 1
    k = AT_MDG_TOT1
  end
  n = gm_app(b, n + 1, k)
  b[n] = 44
  b[n + 1] = 32
  n = uw_itoa(b, n + 2, w)
  b[n] = 32
  n = gm_app(b, n + 1, AT_MDG_TWON)
  gm_say_r(f, mdg_x(1848), mdg_y(122), n, ink)
  for k 0 6
    dk(f0, mdg_x(560 + k * 212), mdg_y(234) - 14 - mdg_lh(f0), AT_MDG_S0 + k, dim)
  end
  rh = mdg_v(94)
  for g 0 7
    y = mdg_y(234 + g * 106)
    x = mdg_x(72)
    rw = mdg_v(1776)
    mdg_ring(win, 20 + g, x, y, (rw << 16) | rh, mdg_v(20))
    rrect(x, y, rw, rh, pk(mdg_v(20), mdg_plate(win), 256))
    art(g, x + mdg_v(12), y + mdg_v(12), (mdg_v(110) << 16) | mdg_v(70), mdg_v(12) | (5 << 8))
    dk(mdg_f(3), x + mdg_v(146), y + (rh - mdg_lh(mdg_f(3))) / 2, AT_MDG_N0 + g, ink)
    for k 0 6
      n = mdg_fact(win, b, g, k)
      col = ink
      if n == 0
        b[0] = 45
        n = 1
        col = dim
      end
      gm_say(f, mdg_x(560 + k * 212), y + (rh - mdg_lh(f)) / 2, n, col)
    end
    mdg_ctl(20 + g, x, y, rw, rh)
  end
  dk(f0, mdg_x(72), mdg_y(982), AT_MDG_KEEPS, dim)
endfn

; a row of the settings: what it is, and a line about it
fn mdg_line win:i64 i:i64 k:i64 k2:i64
  y = mdg_y(210 + i * 176)
  h = mdg_v(152)
  rrect(mdg_x(72), y, mdg_v(1776), h, pk(mdg_v(24), mdg_plate(win), 256))
  f = mdg_f(3)
  f1 = mdg_f(1)
  ty = y + (h - mdg_lh(f) - mdg_lh(f1) - 4) / 2
  dk(f, mdg_x(112), ty, k, mdg_ink(win))
  dk(f1, mdg_x(112), ty + mdg_lh(f) + 4, k2, mdg_dim(win))
endfn
; the choices of row i, ending at the right: n of them from control id and string k on, the one chosen is v
fn mdg_choice win:i64 i:i64 id:i64 k:i64 n:i64 v:i64
  f = mdg_f(2)
  w = 0
  for j 0 n
    w += dkw(f, k + j) + mdg_v(52 + 12)
  end
  x = mdg_x(1808) - w + mdg_v(12)
  y = mdg_y(210 + i * 176) + (mdg_v(152) - mdg_v(56)) / 2
  for j 0 n
    how = 0
    if j == v
      how = 1
    end
    pw = dkw(f, k + j) + mdg_v(52)
    if how == 0
      rrect(x - 1, y - 1, pw + 2, mdg_v(56) + 2, pk(mdg_v(28) + 1, mdg_dim(win), 90))
    end
    x = mdg_pill(win, id + j, x, y, k + j, how) + mdg_v(12)
  end
endfn
fn mdg_setpage win:i64
  dk(mdg_f(5), mdg_x(72), mdg_title(), AT_MDG_T3, mdg_ink(win))
  mdg_line(win, 0, AT_MDG_LOOK, AT_MDG_LOOKN)
  mdg_choice(win, 0, 70, AT_MDG_L0, 2, as_get(win, MDG_LIGHT))
  mdg_line(win, 1, AT_MDG_SIZET, AT_MDG_SIZEN)
  mdg_choice(win, 1, 72, AT_MDG_Z0, 3, as_get(win, MDG_SIZE))
  k = AT_MDG_PADNO
  if as_get(win, MDG_PADS) > 0
    k = AT_MDG_PADYES
  end
  mdg_line(win, 2, AT_MDG_PADT, k)
  dkr(mdg_f(1), mdg_x(1808), mdg_y(562) + (mdg_v(152) - mdg_lh(mdg_f(1))) / 2, AT_MDG_PADG, mdg_dim(win))
  mdg_line(win, 3, AT_MDG_SYS, AT_MDG_SYSN)
  mdg_choice(win, 3, 75, AT_MDG_SYSB, 1, 0 - 1)
endfn

; a word on a dark plate; answers where the next one starts
fn mdg_chip x:i64 y:i64 k:i64 col:i64 -> i64
  f = mdg_f(0)
  w = dkw(f, k) + mdg_v(36)
  rrect(x, y, w, mdg_v(42), pk(mdg_v(21), 0x1b1016, 170))
  dkc(f, x, w, y + (mdg_v(42) - mdg_lh(f)) / 2, k, col)
  ret x + w + mdg_v(12)
endfn

fn mdg_gamepage win:i64
  b = static GM_T
  g = as_get(win, MDG_GAME)
  x = mdg_x(72)
  n = mdg_chip(x, mdg_y(236), AT_MDG_F0 + mdg_kind(g), 0xffffff)
  n = mdg_chip(n, mdg_y(236), AT_MDG_WITH, 0xffffff)
  kp = AT_MDG_PLAY
  if as_get(win, MDG_ISO + g) != 0
    n = mdg_chip(n, mdg_y(236), AT_MDG_ISOPEN, 0x7fe3b4)
    kp = AT_MDG_BACKTO
  end
  dk(mdg_f(6), x - mdg_v(4), mdg_y(284), AT_MDG_N0 + g, 0xffffff)
  f = mdg_f(2)
  y = mdg_y(414)
  dk(f, x, y, AT_MDG_D0 + g, 0xf0e4e8)
  dk(f, x, y + mdg_lh(f) + mdg_v(6), AT_MDG_E0 + g, 0xf0e4e8)
  e = mdg_pill(win, 60, x, mdg_y(522), kp, 1)
  e = mdg_pill(win, 61, e + mdg_v(18), mdg_y(522), AT_MDG_DESK, 0)
  ; the numbers
  if g != MDG_LAN
    f0 = mdg_f(0)
    f1 = mdg_f(1)
    cw2 = mdg_v(178)
    rrect(x, mdg_y(846), cw2 * 6 + mdg_v(32), mdg_v(122), pk(mdg_v(24), 0x1b1016, 190))
    for k 0 6
      cx = x + mdg_v(28) + k * cw2
      sk = AT_MDG_S0 + k
      if k == 3
        sk = AT_MDG_S3
      end
      mdg_cut(f0, cx, mdg_y(870), sk, cw2 - 8)
      n = mdg_fact(win, b, g, k)
      if n == 0
        b[0] = 45
        n = 1
      end
      gm_say(f1, cx, mdg_y(902), n, 0xffffff)
    end
  end
  dkr(mdg_f(0), mdg_x(1848), mdg_y(806), AT_MDG_MORE, 0xffffff)
  for i 0 2
    o = (g + 1 + i) % MDG_ALL
    mdg_card(win, o, mdg_x(1848 - (2 - i) * 246 + 22), mdg_y(846), (mdg_v(224) << 16) | mdg_v(122), mdg_f(0))
  end
endfn
; string k cut to w
fn mdg_cut f:i64 x:i64 y:i64 k:i64 w:i64
  b = static GM_P
  n = gm_app(b, 0, k)
  s = slice b 0 n
  dtf(f, x, y, s, fit(w, 0xd8c8ce))
endfn

; ---------------------------------------------------------------- what the keys do, at the foot
fn mdg_hint win:i64 x:i64 k:i64 i:i64 -> i64
  f = mdg_f(0)
  ink = mdg_ink(win)
  y = mdg_y(1018)
  h = mdg_v(40)
  kk = AT_MDG_HK0 + k
  if as_get(win, MDG_PADS) > 0
    kk = AT_MDG_HP0 + k
  end
  w = imax(dkw(f, kk) + mdg_v(22), h)
  rrect(x, y, w, h, pk(h / 2, ink, 256))
  rrect(x + 2, y + 2, w - 4, h - 4, pk(h / 2 - 2, mdg_ground(win), 256))
  ty = y + (h - mdg_lh(f)) / 2
  dkc(f, x, w, ty, kk, ink)
  x += w + mdg_v(12)
  dk(f, x, ty, AT_MDG_H0 + i, ink)
  ret x + dkw(f, AT_MDG_H0 + i) + mdg_v(38)
endfn
fn mdg_foot win:i64
  p = as_get(win, MDG_PAGE)
  x = mdg_x(72)
  if p == 3
    x = mdg_hint(win, x, 0, 4)
  else
    x = mdg_hint(win, x, 0, 0)
    if p != 4
      x = mdg_hint(win, x, 1, 1)
    end
  end
  if p != 0
    x = mdg_hint(win, x, 2, 2)
  end
  if p < 2
    x = mdg_hint(win, x, 3, 3)
  end
  f = mdg_f(0)
  dkr(f, mdg_x(1848), mdg_y(1018) + (mdg_v(40) - mdg_lh(f)) / 2, AT_MDG_HN, mdg_dim(win))
endfn

fn mdg_draw win:i64 x:i64 y:i64 w:i64 h:i64
  mdg_measure(x, y, w, h)
  p = as_get(win, MDG_PAGE)
  tip_page(p)
  if p == 4
    art(as_get(win, MDG_GAME), x, y, (w << 16) | h, 2 << 8)
  else
    how = 0
    if mdg_day(win) != 0
      how = 4 << 8
    end
    art(16, x, y, (w << 16) | h, how)
  end
  if as_get(win, MDG_FOC) == 0
    mdg_first(win)
  end
  if p == 0
    mdg_home(win)
  end
  if p == 1
    mdg_library(win)
  end
  if p == 2
    mdg_scores(win)
  end
  if p == 3
    mdg_setpage(win)
  end
  if p == 4
    mdg_gamepage(win)
  end
  mdg_foot(win)
  mdg_bar(win, x, y, w)
endfn
