; pkg/modegames: NeoGames, the shell of the mode Games (docs/MODES.md). It covers the whole screen and leaves the top left corner to
; the switcher. a_data.p: the games, what was played and won (Documents/Games, games/kit.p), what the user chose, and measures.
;
; Cells: what is shown, which control the keys are on, and the numbers as last read (from MDG_N on, 8 for a game)
const MDG_PAGE 0      ; 0 home 1 library 2 scores 3 settings 4 the page of a game
const MDG_FOC 1       ; the control the keys are on, 0 none yet
const MDG_GAME 2
const MDG_FROM 3      ; where Esc goes from a game's page
const MDG_FILT 4      ; the library shows: 0 all, 1 cards, 2 board and puzzle, 3 action, 4 those that are open
const MDG_AGE 5
const MDG_READ 6
const MDG_QN 7        ; letters in the search
const MDG_LIGHT 8     ; 1: light and dark as the desktop; 0: always dark
const MDG_SIZE 9      ; the library's pictures: 0 small 1 medium 2 large
const MDG_PADS 10     ; controllers
const MDG_TYPE 11     ; the search has the keys
const MDG_N 16
const MDG_ORD 80      ; the games, the one played last first
const MDG_ISO 88      ; a window of it is open
const MDG_ALL 8
const MDG_LAN 7       ; Lantern, which keeps no scores
static MDG_Q 128
; measures of this frame: 0 the scale (1024 for 1920 x 1080), 1 2 where the drawing starts, 3 4 the window's corner, 5 6 its size
static MDG_L 64
; the controls of this frame: how many, then id x y w h, for the arrow keys
static MDG_F 2568

; lib/fx.p has one too, but only the desktop is built with it
fn mdg_abs v:i64 -> i64
  ret imax(v, 0 - v)
endfn

fn mdg_app g:i64 -> i64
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
  if g == MDG_LAN
    ret A_LANTERN
  end
  ret A_SOLITAIRE
endfn

; 1 cards, 2 board and puzzle, 3 action
fn mdg_kind g:i64 -> i64
  if g <= GM_HEARTS
    ret 1
  end
  if g == MDG_LAN
    ret 3
  end
  ret 2
endfn

fn mdg_st win:i64 g:i64 k:i64 -> i64
  ret as_get(win, MDG_N + g * 8 + k)
endfn

; which of two games comes first: one that is open, then the one played last
fn mdg_rank win:i64 g:i64 -> i64
  r = mdg_st(win, g, GM_LAST) * 16 + 8 - g
  if as_get(win, MDG_ISO + g) != 0
    r += 1 << 40
  end
  ret r
endfn

fn mdg_load win:i64
  for g 0 7
    gm_st_load(g)
    for k 0 8
      as_set(win, MDG_N + g * 8 + k, gm_st(k))
    end
  end
  ; the two larger fields of Minesweeper count with the small one
  for g 8 10
    gm_st_load(g)
    o = MDG_N + GM_MINES * 8
    as_set(win, o + GM_PLAYED, as_get(win, o + GM_PLAYED) + gm_st(GM_PLAYED))
    as_set(win, o + GM_WON, as_get(win, o + GM_WON) + gm_st(GM_WON))
    as_set(win, o + GM_LONGEST, imax(as_get(win, o + GM_LONGEST), gm_st(GM_LONGEST)))
    as_set(win, o + GM_LAST, imax(as_get(win, o + GM_LAST), gm_st(GM_LAST)))
  end
  for k 0 8
    as_set(win, MDG_N + MDG_LAN * 8 + k, 0)
  end
  mdg_alive(win)
  as_set(win, MDG_READ, 1)
endfn

; which games have a window, how many controllers there are, and the order that follows
fn mdg_alive win:i64
  for g 0 MDG_ALL
    as_set(win, MDG_ISO + g, mds_info(1 + mdg_app(g)))
  end
  as_set(win, MDG_PADS, mds_info(0))
  for i 0 MDG_ALL
    as_set(win, MDG_ORD + i, i)
  end
  for i 1 MDG_ALL
    j = i
    while j > 0
      a = as_get(win, MDG_ORD + j)
      b = as_get(win, MDG_ORD + j - 1)
      if mdg_rank(win, a) > mdg_rank(win, b)
        as_set(win, MDG_ORD + j, b)
        as_set(win, MDG_ORD + j - 1, a)
        j -= 1
      else
        j = 0
      end
    end
  end
  as_set(win, MDG_AGE, 0)
endfn

; ---------------------------------------------------------------- what the user chose: Documents/Games/neogames, two numbers
fn mdg_file make:i64 -> i64
  d = gm_dir(make)
  if d == 0
    ret 0
  end
  p = static GM_P
  p.u64[0] = 0x73656d61676f656e
  s = slice p 0 8
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

fn mdg_prefs win:i64
  as_set(win, MDG_LIGHT, 0)
  as_set(win, MDG_SIZE, 1)
  f = mdg_file(0)
  if f == 0
    ret
  end
  b = static GM_F
  s = slice b 0 4
  if afs_size(f) < 3
    ret
  end
  n = afs_read(f, 0, s, 3)
  if b[0] == 49
    as_set(win, MDG_LIGHT, 1)
  end
  v = b[2] - 48
  if v >= 0
    if v <= 2
      as_set(win, MDG_SIZE, v)
    end
  end
endfn

fn mdg_keep win:i64
  f = mdg_file(1)
  if f == 0
    ret
  end
  b = static GM_F
  b[0] = 48 + as_get(win, MDG_LIGHT)
  b[1] = 10
  b[2] = 48 + as_get(win, MDG_SIZE)
  b[3] = 10
  s = slice b 0 4
  afs_put(f, s, 4)
endfn

fn mdg_init win:i64
  for i 0 126
    as_set(win, i, 0)
  end
  mdg_prefs(win)
  mdg_load(win)
endfn

; ---------------------------------------------------------------- measures and colours
fn mdg_g k:i64 -> i64
  l = static MDG_L
  ret l.u64[k]
endfn
; a measure of the drawing (1920 x 1080) on this screen
fn mdg_v n:i64 -> i64
  l = static MDG_L
  ret (n * l.u64[0] + 512) >> 10
endfn
fn mdg_x n:i64 -> i64
  l = static MDG_L
  ret l.u64[1] + mdg_v(n)
endfn
fn mdg_y n:i64 -> i64
  l = static MDG_L
  ret l.u64[2] + mdg_v(n)
endfn
fn mdg_measure x:i64 y:i64 w:i64 h:i64
  l = static MDG_L
  k = imin(w * 1024 / 1920, h * 1024 / 1080)
  l.u64[0] = k
  l.u64[1] = x + (w - ((1920 * k + 512) >> 10)) / 2
  l.u64[2] = y + (h - ((1080 * k + 512) >> 10)) / 2
  l.u64[3] = x
  l.u64[4] = y
  l.u64[5] = w
  l.u64[6] = h
  f = static MDG_F
  f.u64[0] = 0
endfn

; the letters by their rank: 0 small 1 reading 2 buttons 3 headings 4 a name on a card 5 the name on the wide card 6 a page's name
fn mdg_f r:i64 -> i64
  big = 0
  if mdg_g(0) >= 860
    big = 1
  end
  if r == 0
    if big != 0
      ret F_BODY
    end
    ret F_SMALL
  end
  if r == 1
    if big != 0
      ret F_SUB2
    end
    ret F_BODY
  end
  if r == 2
    if big != 0
      ret F_SUB
    end
    ret F_BTN
  end
  if r == 3
    if big != 0
      ret F_SUB
    end
    ret F_SUB
  end
  if r == 4
    if big != 0
      ret F_SUB
    end
    ret F_SUB
  end
  if r == 5
    if big != 0
      ret F_WORD
    end
    ret F_H1
  end
  if big != 0
    ret F_TITLE
  end
  ret F_WORD
endfn
fn mdg_lh f:i64 -> i64
  if f == F_SMALL
    ret F_SMALL_LH
  end
  if f == F_BODY
    ret F_BODY_LH
  end
  if f == F_BTN
    ret F_BTN_LH
  end
  if f == F_SUB2
    ret F_SUB2_LH
  end
  if f == F_SUB
    ret F_SUB_LH
  end
  if f == F_H2
    ret F_H2_LH
  end
  if f == F_H1
    ret F_H1_LH
  end
  if f == F_WORD
    ret F_WORD_LH
  end
  ret F_TITLE_LH
endfn

; NeoGames by day, when the user chose the desktop's own light
fn mdg_day win:i64 -> i64
  if as_get(win, MDG_LIGHT) == 0
    ret 0
  end
  if as_get(win, MDG_PAGE) == 4
    ret 0
  end
  if th_dark() != 0
    ret 0
  end
  ret 1
endfn
fn mdg_ink win:i64 -> i64
  if mdg_day(win) != 0
    ret 0x23131a
  end
  ret 0xffffff
endfn
fn mdg_dim win:i64 -> i64
  if mdg_day(win) != 0
    ret 0x5f434b
  end
  ret 0xd2bfc5
endfn
; a plate things stand on
fn mdg_plate win:i64 -> i64
  if mdg_day(win) != 0
    ret 0xfffaf8
  end
  ret 0x2b1b21
endfn
fn mdg_ground win:i64 -> i64
  if mdg_day(win) != 0
    ret 0xf6e0dc
  end
  ret 0x150b0f
endfn
