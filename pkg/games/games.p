; pkg/games: Games, the place for every game that comes with NeOS. For each one: what it is, how often it was played and won,
; the best time and the longest run of wins (read from Documents/Games, where the games keep them: games/kit.p), and a button
; that opens it. A card at the end says how busy the machine is, as the kernel measures it.
; Cells: 16 + game * 8 + what (GM_PLAYED ...): the numbers as last read. Minesweeper's three sizes are added together.
const GML_SEL 0      ; the game the keys are on, + 1
const GML_AGE 1      ; ticks since the numbers were read
const GML_READ 2
const GML_N 16

fn gml_load win:i64
  for g 0 7
    gm_st_load(g)
    for k 0 8
      as_set(win, GML_N + g * 8 + k, gm_st(k))
    end
  end
  ; the two larger fields of Minesweeper
  for g 8 10
    gm_st_load(g)
    o = GML_N + GM_MINES * 8
    as_set(win, o + GM_PLAYED, as_get(win, o + GM_PLAYED) + gm_st(GM_PLAYED))
    as_set(win, o + GM_WON, as_get(win, o + GM_WON) + gm_st(GM_WON))
    as_set(win, o + GM_LONGEST, imax(as_get(win, o + GM_LONGEST), gm_st(GM_LONGEST)))
  end
  as_set(win, GML_AGE, 0)
  as_set(win, GML_READ, 1)
endfn

fn gml_init win:i64
  for i 0 126
    as_set(win, i, 0)
  end
  gml_load(win)
endfn

; the app that plays game g
fn gml_app g:i64 -> i64
  if g == GM_SPIDER
    ret A_SPIDER
  end
  if g == GM_FREECELL
    ret A_FREECELL
  end
  if g == GM_HEARTS
    ret A_HEARTS
  end
  if g == GM_CHESS
    ret A_CHESS
  end
  if g == GM_MINES
    ret A_MINES
  end
  if g == GM_MAHJONG
    ret A_MAHJONG
  end
  ret A_SOLITAIRE
endfn

; "Played 12, won 5 · best 2:05 · 3 in a row"
fn gml_line win:i64 g:i64 x:i64 y:i64
  b = static GM_T
  o = GML_N + g * 8
  pl = as_get(win, o + GM_PLAYED)
  if pl == 0
    dk(F_SMALL, x, y, AT_GML_NEVER, th_muted())
    ret
  end
  n = gm_app(b, 0, AT_GML_PLAYED)
  b[n] = 32
  n = uw_itoa(b, n + 1, pl)
  b[n] = 44
  b[n + 1] = 32
  n = gm_app(b, n + 2, AT_GML_WON)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, o + GM_WON))
  bt = as_get(win, o + GM_BEST)
  if bt > 0
    b[n] = 44
    b[n + 1] = 32
    n = gm_app(b, n + 2, AT_GML_BEST)
    b[n] = 32
    n = gm_clock(b, n + 1, bt)
  end
  lg = as_get(win, o + GM_LONGEST)
  if lg > 1
    b[n] = 44
    b[n + 1] = 32
    n = uw_itoa(b, n + 2, lg)
    b[n] = 32
    n = gm_app(b, n + 1, AT_GML_RUN)
  end
  gm_say(F_SMALL, x, y, n, th_ink())
endfn

fn gml_card win:i64 g:i64 x:i64 y:i64 w:i64
  b = static ATB
  lifted(x, y, w, 104, 12)
  if as_get(win, GML_SEL) == g + 1
    rrect(x, y, w, 104, pk(12, th_soft(), 256))
    rrect(x + 2, y + 2, w - 4, 100, pk(10, th_field(), 256))
  end
  app_tile(gml_app(g), x + 20, y + 20, 48)
  dk(F_ROWT, x + 84, y + 14, AT_GML_N0 + g, th_ink())
  n = atext(AT_GML_D0 + g)
  s = slice b 0 n
  dtf(F_SMALL, x + 84, y + 44, s, fit(w - 84 - 16, th_muted()))
  gml_line(win, g, x + 84, y + 70)
  btn(10 + g, x + w - 78, y + 10, 68, AT_GML_PLAY)
  hit(10 + g, x, y, w, 104)
endfn

; the last card: what the machine is doing
fn gml_perf win:i64 x:i64 y:i64 w:i64
  b = static GM_T
  rrect(x, y, w, 104, pk(12, pu_tint(PU_GREEN), 256))
  ink = pu_ink(PU_GREEN)
  dk(F_ROWT, x + 20, y + 14, AT_GML_PERF, ink)
  if sys_get(SYS_OK) == 0
    dk(F_SMALL, x + 20, y + 46, AT_GML_NOPERF, ink)
    dk(F_SMALL, x + 20, y + 70, AT_GML_NOREC, ink)
    ret
  end
  ld = clamp(sys_get(SYS_LOAD), 0, 100)
  n = gm_app(b, 0, AT_GML_CPU)
  b[n] = 32
  n = uw_itoa(b, n + 1, ld)
  b[n] = 32
  b[n + 1] = 37
  gm_say(F_SMALL, x + 20, y + 44, n + 2, ink)
  rrect(x + 190, y + 50, w - 210, 6, pk(3, ink, 50))
  rrect(x + 190, y + 50, imax((w - 210) * ld / 100, 6), 6, pk(3, pu_bar(PU_GREEN), 256))
  n = gm_app(b, 0, AT_GML_MEM)
  b[n] = 32
  n = uw_itoa(b, n + 1, sys_get(SYS_RAMUSED))
  b[n] = 32
  n = gm_app(b, n + 1, AT_GML_OF)
  b[n] = 32
  n = uw_itoa(b, n + 1, sys_get(SYS_RAM))
  b[n] = 32
  n = gm_app(b, n + 1, AT_GML_MB)
  b[n] = 44
  b[n + 1] = 32
  n = gm_app(b, n + 2, AT_GML_UP)
  b[n] = 32
  n = uw_itoa(b, n + 1, sys_get(SYS_UP) / 60)
  b[n] = 32
  n = gm_app(b, n + 1, AT_GML_MIN)
  gm_say(F_SMALL, x + 20, y + 70, n, ink)
endfn

fn gml_draw win:i64 x:i64 y:i64 w:i64 h:i64
  b = static GM_T
  if as_get(win, GML_READ) == 0
    gml_load(win)
  end
  dk(F_H2, x + 24, y + TITLEH + 12, AT_GML_TITLE, th_ink())
  ; all games together, at the right
  pl = 0
  wn = 0
  for g 0 7
    pl += as_get(win, GML_N + g * 8 + GM_PLAYED)
    wn += as_get(win, GML_N + g * 8 + GM_WON)
  end
  n = uw_itoa(b, 0, pl)
  b[n] = 32
  n = gm_app(b, n + 1, AT_GML_ALL)
  b[n] = 44
  b[n + 1] = 32
  n = uw_itoa(b, n + 2, wn)
  b[n] = 32
  n = gm_app(b, n + 1, AT_GML_ALLWON)
  gm_say_r(F_SMALL, x + w - 24, y + TITLEH + 24, n, th_muted())
  dk(F_SMALL, x + 24, y + TITLEH + 52, AT_GML_SUB, th_muted())
  top = y + TITLEH + 88
  cw2 = (w - 48 - 16) / 2
  for g 0 7
    gml_card(win, g, x + 24 + (g & 1) * (cw2 + 16), top + (g / 2) * 120, cw2)
  end
  gml_perf(win, x + 24 + cw2 + 16, top + 360, cw2)
endfn

fn gml_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, GML_SEL, 0)
  if hit >= 10
    if hit < 17
      launch(gml_app(hit - 10))
    end
  end
endfn

fn gml_key win:i64 c:i64 mods:i64
  s = as_get(win, GML_SEL) - 1
  if c >= 200
    if c <= 203
      if s < 0
        s = 0
        c = 0
      end
      if c == 202
        if s >= 2
          s -= 2
        end
      end
      if c == 203
        if s + 2 < 7
          s += 2
        end
      end
      if c == 200
        if s > 0
          s -= 1
        end
      end
      if c == 201
        if s < 6
          s += 1
        end
      end
      as_set(win, GML_SEL, s + 1)
      ret
    end
  end
  if c == 13
    if s >= 0
      launch(gml_app(s))
    end
  end
endfn

; the numbers are read again every two seconds, so that a game just won shows
fn gml_tick win:i64
  a = as_get(win, GML_AGE) + 1
  as_set(win, GML_AGE, a)
  if a >= 60
    gml_load(win)
  end
endfn
