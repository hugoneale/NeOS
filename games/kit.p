; games/kit.p: what the games share (pkg/solitaire, spider, freecell, hearts, chess, mines, mahjong, games). Compact P-Type,
; named in each game's app.txt under `uses`. Every name starts with gm_ or GM_.
;   chance        gm_seed, gm_tseed, gm_rand, gm_shuffle
;   playing cards gm_card, gm_back, gm_slot, gm_pip: a card is suit * 13 + rank (suit 0 spades 1 hearts 2 clubs 3 diamonds, rank 0 ace
;                 to 12 king)
;   undo          gm_undo_push, gm_undo_pop: a row of the window's cells, kept as 16-bit numbers, the last 120 steps
;   scores        gm_begin, gm_win, gm_st: eight numbers a game, kept as text in Documents/Games/<game>, which the Games app reads
; a card in a window of the usual size; the size on the table of now is gm_cw() and gm_ch()
const GM_CW 72
const GM_CH 100
; games, as the score files and the Games app count them
const GM_KLONDIKE 0
const GM_SPIDER 1
const GM_FREECELL 2
const GM_HEARTS 3
const GM_CHESS 4
const GM_MINES 5
const GM_MAHJONG 6
const GM_GAMES 7
; Minesweeper keeps a file for each size of field: the small one is GM_MINES
const GM_MINES_M 8
const GM_MINES_L 9
; what a score file holds, one number a line
const GM_PLAYED 0
const GM_WON 1
const GM_BEST 2      ; the shortest win in seconds, 0 none yet
const GM_TOP 3       ; the highest score
const GM_STREAK 4
const GM_LONGEST 5
const GM_OPEN 6      ; 1 while a game that was begun is not won
const GM_LAST 7      ; the day of the last game (G_DAY), 0 unknown
static GM_R 16
static GM_Z 8
static GM_T 64
static GM_P 64
static GM_S 64
static GM_F 256
static GM_U 32768

; ---------------------------------------------------------------- size
; cards grow with the table: gm_fit is told its size and what a table of 72 x 100 cards needs, and answers in quarters, 4 as they are
; to 10. gm_z makes any other measure grow with them
fn gm_fit fw:i64 fh:i64 nw:i64 nh:i64
  z = static GM_Z
  z.u64[0] = clamp(imin(fw * 4 / nw, fh * 4 / nh), 4, 10)
endfn
fn gm_z v:i64 -> i64
  z = static GM_Z
  k = z.u64[0]
  if k == 0
    ret v
  end
  ret v * k / 4
endfn
fn gm_cw -> i64
  ret gm_z(GM_CW)
endfn
fn gm_ch -> i64
  ret gm_z(GM_CH)
endfn
; a font for letters on a card: a the usual one, b from half as large again, c from twice
fn gm_font a:i64 b:i64 c:i64 -> i64
  v = gm_z(4)
  if v >= 8
    ret c
  end
  if v >= 6
    ret b
  end
  ret a
endfn
; the space between n columns of cards on a table fw wide, and where the first one stands: wide tables keep them together
fn gm_gap fw:i64 n:i64 least:i64 -> i64
  ret imin(imax((fw - n * gm_cw()) / (n + 1), least), gm_cw() * 7 / 10)
endfn
fn gm_left fw:i64 n:i64 g:i64 -> i64
  if g < gm_cw() * 7 / 10
    ret g
  end
  ret (fw - n * gm_cw() - (n - 1) * g) / 2
endfn

; ---------------------------------------------------------------- chance
fn gm_seed v:i64
  r = static GM_R
  s = v * 0x9e3779b97f4a7c15 + 0x632be59bd9b4e019
  if s == 0
    s = 1
  end
  r.u64[0] = s
endfn

; from the clock, and never twice the same in one run
fn gm_tseed
  r = static GM_R
  r.u64[1] = r.u64[1] + 1
  gm_seed(gget(G_TICK) + (gget(G_HM) << 20) + (gget(G_DAY) << 34) + r.u64[1] * 7919)
endfn

; 0 to n - 1
fn gm_rand n:i64 -> i64
  r = static GM_R
  x = r.u64[0]
  x = x ^ (x << 13)
  x = x ^ (x >> 7)
  x = x ^ (x << 17)
  r.u64[0] = x
  ret urem(x >> 11, n)
endfn

; the first n bytes of b in a new order
fn gm_shuffle b:buf n:i64
  i = n - 1
  while i > 0
    j = gm_rand(i + 1)
    t = b[i]
    b[i] = b[j]
    b[j] = t
    i -= 1
  end
endfn

; ---------------------------------------------------------------- words
; app string k added to b at n; the new length
fn gm_app b:buf n:i64 k:i64 -> i64
  a = static ATB
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn

; a game's clock counts from the tick in cell `cell` of its window (0: not begun). It stands while the game hears of no time, which is
; while it is not in front in the mode Games or has its menu open there (docs/MODES.md): the gap is added to where the count began
static GM_BEATS 256

fn gm_beat win:i64 cell:i64
  b = static GM_BEATS
  now = gget(G_TICK)
  last = b.u64[win & 31]
  b.u64[win & 31] = now
  t0 = as_get(win, cell)
  if t0 == 0
    ret
  end
  if now - last > 45
    as_set(win, cell, t0 + imin(now - last, now - t0))
  end
endfn

; seconds as 2:05 added to b at n; the new length
fn gm_clock b:buf n:i64 secs:i64 -> i64
  n = uw_itoa(b, n, secs / 60)
  b[n] = 58
  b[n + 1] = 48 + secs % 60 / 10
  b[n + 2] = 48 + secs % 10
  ret n + 3
endfn

; the scratch buffer games build their lines in
fn gm_say f:i64 x:i64 y:i64 n:i64 col:i64
  b = static GM_T
  s = slice b 0 n
  dt(f, x, y, s, col)
endfn
; the same, ending at rx
fn gm_say_r f:i64 rx:i64 y:i64 n:i64 col:i64
  b = static GM_T
  s = slice b 0 n
  dsr(f, rx, y, s, col)
endfn
; the same, in the middle of w (wc = fit(w, col))
fn gm_say_c f:i64 x:i64 y:i64 n:i64 wc:i64
  b = static GM_T
  s = slice b 0 n
  dsc(f, x, y, s, wc)
endfn

; ---------------------------------------------------------------- the table and the cards
; the cloth the cards lie on: the green of things that run, pale by day and deep by night
fn gm_felt x:i64 y:i64 w:i64 h:i64
  rrect(x, y, w, h, pk(12, pu_tint(PU_GREEN), 256))
endfn

fn gm_red -> i64
  ret 0xc0182c
endfn
fn gm_black -> i64
  ret 0x231519
endfn
fn gm_face -> i64
  if th_dark() != 0
    ret 0xe9e1e3
  end
  ret 0xfffdfd
endfn
fn gm_suit_col su:i64 -> i64
  if su & 1 != 0
    ret gm_red()
  end
  ret gm_black()
endfn

; a suit sign in a square of sq & 255 pixels, an even number: 0 spade, 1 heart, 2 club, 3 diamond. sq >> 8 is how many pixels high
; a row of it is, less 1: finer costs more of a program's drawing list
fn gm_pip su:i64 x:i64 y:i64 sq:i64 col:i64
  s = sq & 255
  st = (sq >> 8) + 1
  p0 = pk(0, col, 256)
  if su == 3
    hh = s / 2
    r = 0
    while r < s
      k = r
      if r >= hh
        k = s - st - r
      end
      hw = (k + st) * (s * 3 / 8) / hh
      rrect(x + hh - hw, y + r, hw * 2, st, p0)
      r += st
    end
    ret
  end
  if su == 1
    d = s * 9 / 16
    pc = pk(d / 2, col, 256)
    rrect(x, y, d, d, pc)
    rrect(x + s - d, y, d, d, pc)
    t0 = d / 2
    n = s - t0
    r = 0
    while r < n
      ins = r * s / (2 * n)
      rrect(x + ins, y + t0 + r, s - 2 * ins, st, p0)
      r += st
    end
    ret
  end
  bh = s * 3 / 4
  sw = s / 6
  sw = sw - sw % 2
  if sw < 2
    sw = 2
  end
  ft = imax(s / 10, 1)
  if su == 0
    d = s * 9 / 16
    pc = pk(d / 2, col, 256)
    n = bh - d / 2
    r = 0
    while r < n
      ins = (n - st - r) * s / (2 * n)
      if ins < 0
        ins = 0
      end
      rrect(x + ins, y + r, s - 2 * ins, st, p0)
      r += st
    end
    rrect(x, y + bh - d, d, d, pc)
    rrect(x + s - d, y + bh - d, d, d, pc)
    rrect(x + s / 2 - sw / 2, y + n, sw, s - n, p0)
    rrect(x + s / 2 - sw * 3 / 2, y + s - ft, sw * 3, ft, p0)
    ret
  end
  d = s * 7 / 16
  d = d + d % 2
  pc = pk(d / 2, col, 256)
  rrect(x + (s - d) / 2, y, d, d, pc)
  rrect(x, y + bh - d, d, d, pc)
  rrect(x + s - d, y + bh - d, d, d, pc)
  rrect(x + s / 2 - d / 4, y + d / 2, d / 2, bh - d, p0)
  rrect(x + s / 2 - sw / 2, y + bh - d / 2, sw, s - bh + d / 2, p0)
  rrect(x + s / 2 - sw * 3 / 2, y + s - ft, sw * 3, ft, p0)
endfn

; the rank of a card as its letters, into b; how many
fn gm_rank r:i64 b:buf -> i64
  if r == 0
    b[0] = 65
    ret 1
  end
  if r == 9
    b[0] = 49
    b[1] = 48
    ret 2
  end
  if r == 10
    b[0] = 74
    ret 1
  end
  if r == 11
    b[0] = 81
    ret 1
  end
  if r == 12
    b[0] = 75
    ret 1
  end
  b[0] = 49 + r
  ret 1
endfn

; a ring around a card: what is picked up (k 1, the accent), where the keys are (k 2, ink), a suggestion (k 3, amber)
fn gm_ring x:i64 y:i64 w:i64 h:i64 k:i64
  col = th_acc()
  if k == 2
    col = th_ink()
  end
  if k == 3
    col = pu_bar(PU_AMBER)
  end
  rrect(x - 3, y - 3, w + 6, h + 6, pk(11, col, 256))
endfn

; card c face up with its corner at x y. m: 1 picked up, 2 another card lies on it (only its top strip shows), 4 suggested,
; 8 coarse signs (many cards in one window), 16 the keys are here, 32 the small sign under the rank (cards fanned sideways)
fn gm_card c:i64 x:i64 y:i64 m:i64
  b = static GM_T
  t = slice b 56 4
  su = (c & 63) / 13
  rk = (c & 63) % 13
  col = gm_suit_col(su)
  q = 0
  if m & 8 != 0
    q = 256
  end
  if m & 2 == 0
    rrect(x, y + 2, gm_cw(), gm_ch(), pk(gm_z(8), 0x000000, 34))
  end
  if m & 16 != 0
    gm_ring(x, y, gm_cw(), gm_ch(), 2)
  end
  if m & 4 != 0
    gm_ring(x, y, gm_cw(), gm_ch(), 3)
  end
  if m & 1 != 0
    gm_ring(x, y, gm_cw(), gm_ch(), 1)
  end
  rrect(x, y, gm_cw(), gm_ch(), pk(gm_z(8), 0xa8989d, 256))
  rrect(x + 1, y + 1, gm_cw() - 2, gm_ch() - 2, pk(gm_z(8) - 1, gm_face(), 256))
  n = gm_rank(rk, t)
  t = slice b 56 n
  dt(gm_font(F_BTN, F_SUB, F_H2), x + gm_z(7), y + gm_z(3), t, col)
  if m & 32 != 0
    gm_pip(su, x + gm_z(7), y + gm_z(25), gm_z(12) | q, col)
  else
    gm_pip(su, x + gm_cw() - gm_z(19), y + gm_z(7), gm_z(12) | q, col)
  end
  if m & 2 != 0
    ret
  end
  if rk >= 10
    dsc(gm_font(F_H2, F_H1, F_WORD), x, y + gm_z(30), t, fit(gm_cw(), col))
    gm_pip(su, x + gm_cw() / 2 - gm_z(9), y + gm_z(68), gm_z(18), col)
    ret
  end
  gm_pip(su, x + gm_cw() / 2 - gm_z(16), y + gm_z(44), gm_z(32), col)
endfn

; a card face down: the accent of the theme with a pale frame. m as for gm_card
fn gm_back x:i64 y:i64 m:i64
  if m & 2 == 0
    rrect(x, y + 2, gm_cw(), gm_ch(), pk(gm_z(8), 0x000000, 34))
  end
  if m & 16 != 0
    gm_ring(x, y, gm_cw(), gm_ch(), 2)
  end
  if m & 4 != 0
    gm_ring(x, y, gm_cw(), gm_ch(), 3)
  end
  a = mix(th_acc(), 0x201418, 40)
  rrect(x, y, gm_cw(), gm_ch(), pk(gm_z(8), mix(a, 0x000000, 90), 256))
  rrect(x + 1, y + 1, gm_cw() - 2, gm_ch() - 2, pk(gm_z(8) - 1, a, 256))
  rrect(x + 5, y + 5, gm_cw() - 10, gm_ch() - 10, pk(4, mix(a, 0xffffff, 110), 256))
  rrect(x + 7, y + 7, gm_cw() - 14, gm_ch() - 14, pk(3, a, 256))
endfn

; a place where a pile can lie
fn gm_slot x:i64 y:i64 m:i64
  if m & 16 != 0
    gm_ring(x, y, gm_cw(), gm_ch(), 2)
  end
  if m & 4 != 0
    gm_ring(x, y, gm_cw(), gm_ch(), 3)
  end
  rrect(x, y, gm_cw(), gm_ch(), pk(8, th_ink(), 60))
  rrect(x + 2, y + 2, gm_cw() - 4, gm_ch() - 4, pk(6, pu_tint(PU_GREEN), 256))
endfn

; a sheet in the middle of the table with a heading and a line under it, for "You won"; the game adds its buttons below y + 88
fn gm_sheet cx:i64 cy:i64 k1:i64 k2:i64
  x = cx - 190
  y = cy - 80
  rrect(x, y + 3, 380, 160, pk(12, 0x000000, 60))
  rrect(x, y, 380, 160, pk(12, th_edge(), 256))
  rrect(x + 1, y + 1, 378, 158, pk(11, th_field(), 256))
  dkc(F_H2, x, 380, y + 20, k1, th_ink())
  dkc(F_BODY, x, 380, y + 62, k2, th_muted())
endfn

; ---------------------------------------------------------------- undo: cells from..from + n - 1 of a window, n up to 128
; GM_U: word 0 the window + 1 that the steps belong to, 1 how many are kept, 2 where the oldest is; then 120 steps of 256 bytes
fn gm_undo_reset win:i64
  u = static GM_U
  u.u64[0] = win + 1
  u.u64[1] = 0
  u.u64[2] = 0
endfn

fn gm_undo_n win:i64 -> i64
  u = static GM_U
  if u.u64[0] != win + 1
    ret 0
  end
  ret u.u64[1]
endfn

fn gm_undo_push win:i64 from:i64 n:i64
  u = static GM_U
  if u.u64[0] != win + 1
    gm_undo_reset(win)
  end
  c = u.u64[1]
  o = u.u64[2]
  if c == 120
    o = (o + 1) % 120
    c = 119
  end
  at = 32 + ((o + c) % 120) * 128
  for i 0 n
    u.u16[at + i] = as_get(win, from + i)
  end
  u.u64[1] = c + 1
  u.u64[2] = o
endfn

; back one step; 0 when there is none
fn gm_undo_pop win:i64 from:i64 n:i64 -> i64
  u = static GM_U
  if u.u64[0] != win + 1
    ret 0
  end
  c = u.u64[1]
  if c == 0
    ret 0
  end
  c -= 1
  at = 32 + ((u.u64[2] + c) % 120) * 128
  for i 0 n
    as_set(win, from + i, u.u16[at + i])
  end
  u.u64[1] = c
  ret 1
endfn

; ---------------------------------------------------------------- scores, kept as text in Documents/Games
; the name of game g into p; how long it is
fn gm_name g:i64 p:buf -> i64
  p.u64[0] = 0x656b69646e6f6c6b
  n = 8
  if g == GM_SPIDER
    p.u64[0] = 0x726564697073
    n = 6
  end
  if g == GM_FREECELL
    p.u64[0] = 0x6c6c656365657266
    n = 8
  end
  if g == GM_HEARTS
    p.u64[0] = 0x737472616568
    n = 6
  end
  if g == GM_CHESS
    p.u64[0] = 0x7373656863
    n = 5
  end
  if g == GM_MINES
    p.u64[0] = 0x73656e696d
    n = 5
  end
  if g == GM_MAHJONG
    p.u64[0] = 0x676e6f6a68616d
    n = 7
  end
  if g == GM_MINES_M
    p.u64[0] = 0x363173656e696d
    n = 7
  end
  if g == GM_MINES_L
    p.u64[0] = 0x303373656e696d
    n = 7
  end
  ret n
endfn

; the folder Documents/Games, made when make is not 0; 0 when the game was given no files or there is no Documents
fn gm_dir make:i64 -> i64
  p = static GM_P
  p.u64[0] = 0x656e2f656d6f682f
  p.u64[1] = 0x656d75636f442f6f
  p.u64[2] = 0x73746e
  s = slice p 0 19
  docs = afs_resolve(1, s)
  if docs == 0
    ret 0
  end
  p.u64[0] = 0x73656d6147
  s = slice p 0 5
  d = vfs_find(docs, s)
  if d == 0
    if make != 0
      d = vfs_make(docs, s, VKIND_DIR)
    end
  end
  ret d
endfn

fn gm_file g:i64 make:i64 -> i64
  d = gm_dir(make)
  if d == 0
    ret 0
  end
  p = static GM_P
  n = gm_name(g, p)
  s = slice p 0 n
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

fn gm_st k:i64 -> i64
  t = static GM_S
  ret t.u64[k]
endfn

fn gm_st_put k:i64 v:i64
  t = static GM_S
  t.u64[k] = v
endfn

; the numbers of game g; all 0 when it was never played. 1 when there is a file
fn gm_st_load g:i64 -> i64
  t = static GM_S
  for i 0 8
    t.u64[i] = 0
  end
  f = gm_file(g, 0)
  if f == 0
    ret 0
  end
  b = static GM_F
  n = imin(afs_size(f), 255)
  if n <= 0
    ret 1
  end
  s = slice b 0 n
  n = afs_read(f, 0, s, n)
  k = 0
  v = 0
  some = 0
  for i 0 n
    c = b[i]
    if c == 10
      if some != 0
        if k < 8
          t.u64[k] = v
        end
        k += 1
      end
      v = 0
      some = 0
    end
    if c >= 48
      if c <= 57
        if v < 100000000
          v = v * 10 + c - 48
        end
        some = 1
      end
    end
  end
  if some != 0
    if k < 8
      t.u64[k] = v
    end
  end
  ret 1
endfn

fn gm_st_save g:i64
  f = gm_file(g, 1)
  if f == 0
    ret
  end
  t = static GM_S
  b = static GM_F
  n = 0
  for i 0 8
    n = uw_itoa(b, n, t.u64[i])
    b[n] = 10
    n += 1
  end
  s = slice b 0 n
  afs_put(f, s, n)
endfn

; a game of g has begun (its first move): one more played; a game left unfinished ends the run of wins
fn gm_begin g:i64
  gm_st_load(g)
  gm_st_put(GM_PLAYED, gm_st(GM_PLAYED) + 1)
  if gm_st(GM_OPEN) != 0
    gm_st_put(GM_STREAK, 0)
  end
  gm_st_put(GM_OPEN, 1)
  d = gget(G_DAY)
  if d > 0
    gm_st_put(GM_LAST, d)
  end
  gm_st_save(g)
endfn

; that game is won, in secs seconds with this score (0 where a game has none)
fn gm_win g:i64 secs:i64 score:i64
  gm_st_load(g)
  gm_st_put(GM_WON, gm_st(GM_WON) + 1)
  if secs > 0
    b = gm_st(GM_BEST)
    if b == 0
      gm_st_put(GM_BEST, secs)
    end
    if secs < b
      gm_st_put(GM_BEST, secs)
    end
  end
  if score > gm_st(GM_TOP)
    gm_st_put(GM_TOP, score)
  end
  gm_st_put(GM_STREAK, gm_st(GM_STREAK) + 1)
  if gm_st(GM_STREAK) > gm_st(GM_LONGEST)
    gm_st_put(GM_LONGEST, gm_st(GM_STREAK))
  end
  gm_st_put(GM_OPEN, 0)
  gm_st_save(g)
endfn

; that game is lost or given up: the run of wins ends
fn gm_lose g:i64
  gm_st_load(g)
  gm_st_put(GM_STREAK, 0)
  gm_st_put(GM_OPEN, 0)
  gm_st_save(g)
endfn

; that game ended with nobody winning: the run of wins stays as it is
fn gm_draw g:i64
  gm_st_load(g)
  gm_st_put(GM_OPEN, 0)
  gm_st_save(g)
endfn
