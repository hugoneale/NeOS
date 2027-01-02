; pkg/modemedia, e_view.p: what is on the screen. A page says what it holds (mdm_lay_...), Lattice finds the places (shell/lattice.p), and
; mdm_paint draws each thing where it is. Every control is told with mdm_ctl, so that the arrow keys and a controller find their way by
; where things are (f_hand.p).
; Control numbers: 10 to 14 the pages, 15 the search, 16 what plays now, 20 to 29 what a page shows, 30 to 36 a film's or a show's buttons,
; 40 to 49 seasons, 50 to 59 a film's controls, 60 to 69 settings, 70 to 76 a song's, 80 to 86 the quick menu, 90 to 97 chapters, 100 to 199
; the list, as far as it is on the screen, 200 to 219 folders, 300 and 301 the bars for the place and the sound.
const MDM_D_STR 1       ; a word of NeOS: letters, string
const MDM_D_PILL 2      ; a button with a word
const MDM_D_HERO 3      ; the large card
const MDM_D_CARD 4      ; a film, a show
const MDM_D_SIDE 5      ; an album, a picture with words beside it
const MDM_D_COVER 6     ; an album, a picture with words under it
const MDM_D_ROW 7       ; a line of a list
const MDM_D_TITLE 8     ; what the page is about
const MDM_D_LINE 9      ; a line about it
const MDM_D_BAR 10      ; how far
const MDM_D_POSTER 11   ; its picture, large
const MDM_D_CHIP 12     ; a fact
const MDM_D_CHAP 13     ; a chapter
const MDM_D_PLATE 14    ; a plate under what comes after it
const MDM_D_KEYS 15     ; the buttons of a song
const MDM_D_FOLD 16     ; a folder to look in
const MDM_D_SUB 17      ; a smaller line about it
const MDM_SURF 1300

fn mdm_ctl id:i64 x:i64 y:i64 w:i64 h:i64
  f = static MDM_FO
  n = f.u64[0]
  if n < 100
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
fn mdm_ring win:i64 id:i64 x:i64 y:i64 wh:i64 r:i64
  if as_get(win, MDM_FOC) != id
    ret
  end
  w = wh >> 16
  h = wh & 65535
  c = 0xffffff
  if mdm_day(win) != 0
    c = 0xc4102c
  end
  rrect(x - 10, y - 10, w + 20, h + 20, pk(r + 10, MDM_RED, 105))
  rrect(x - 7, y - 7, w + 14, h + 14, pk(r + 7, c, 256))
  rrect(x - 4, y - 4, w + 8, h + 8, pk(r + 4, mdm_ground(win), 256))
endfn

; ---------------------------------------------------------------- saying what a page holds
fn mdm_tag i:i64 kind:i64 a:i64 b:i64 -> i64
  el(i, EC_TAG, kind | ((a & 0xffffffff) << 8) | (b << 40))
  ret i
endfn
fn mdm_es key:i64 f:i64 k:i64 col:i64 -> i64
  w = dkw(f, k)
  i = el_box(key, imin(w, mdm_v(300)), w, mdm_lh(f))
  el(i, EC_COL, col)
  ret mdm_tag(i, MDM_D_STR, f, k)
endfn
; the picture on a button, 0 none
fn mdm_sign id:i64 how:i64 -> i64
  if id == 31
    if how == 1
      ret 42
    end
    ret 64
  end
  if id == 30
    ret 42
  end
  if id == 34
    ret 42
  end
  if id == 35
    ret 42
  end
  if id == 36
    ret 65
  end
  if id == 32
    ret 83
  end
  if id == 33
    ret 52
  end
  ret 0
endfn
; how wide a button with n letters of MDM_TX is
fn mdm_pillw id:i64 how:i64 n:i64 -> i64
  w = mdm_wide(mdm_f(2), n) + mdm_v(52)
  if mdm_sign(id, how) != 0
    w += mdm_v(40)
  end
  ret w
endfn
; how: 0 quiet, 1 chosen, 3 quiet on a plate
fn mdm_ep key:i64 id:i64 k:i64 how:i64 -> i64
  w = mdm_pillw(id, how, mdm_str(0, k))
  i = el_box(key, w, w, mdm_v(56))
  el_flag(i, EF_HIT)
  ret mdm_tag(i, MDM_D_PILL, id | (how << 16), k)
endfn

; where the name of a page stands: under the bar, which keeps its height on a small screen
fn mdm_under -> i64
  ret mdm_g(4) + imax(mdm_v(96), 76)
endfn
fn mdm_foot_y -> i64
  ret mdm_g(4) + mdm_g(6) - mdm_v(62)
endfn
fn mdm_solve win:i64
  p = as_get(win, MDM_PAGE)
  x = mdm_g(3) + mdm_v(72)
  y = mdm_under()
  lmo_calm(imin(ss_get(S_REDUCE), 1))
  lmo_solve(MDM_SURF + p, x, y, mdm_g(5) - mdm_v(144), mdm_foot_y() - mdm_v(20) - y)
  if lmo_busy(MDM_SURF + p) != 0
    mdm_beat(win)
  end
endfn

; an empty place that takes the height left over: one above and one below bring what is between to the middle
fn mdm_spring key:i64
  i = el_box(key, 1, 1, 1)
  el(i, EC_GROWY, 1)
endfn

; the page's name at the left, what it shows at the right: n pills from string k on, v the chosen one
fn mdm_lay_head win:i64 name:i64 id:i64 k:i64 n:i64 v:i64
  r = el_open(EK_ROW, 2)
  el_flag(r, EF_STACK | EF_BETWEEN | EF_MID)
  el_pad(r, 0, 0, 4)
  i = mdm_es(3, mdm_f(4), name, mdm_ink(win))
  r = el_open(EK_ROW, 4)
  el_pad(r, 0, 0, 2)
  for j 0 n
    how = 0
    if j == v
      how = 1
    end
    i = mdm_ep(5 + j, id + j, k + j, how)
    el(i, EC_RANK, 0)
  end
  el_close()
  el_close()
endfn

; the list as a grid: tag is what each is drawn as, w and h what it likes
fn mdm_lay_grid win:i64 tag:i64 w:i64 h:i64
  n = as_get(win, MDM_LN)
  ; as many beside each other as Lattice will find room for
  cols = clamp((mdm_g(5) - mdm_v(144) + 20) / (w * 78 / 100 + 20), 1, 12)
  old = imax(as_get(win, MDM_COLS), 1)
  if cols != old
    ; the row that was first stays on the screen
    as_set(win, MDM_TOP, as_get(win, MDM_TOP) * old / cols)
    as_set(win, MDM_COLS, cols)
  end
  head = mdm_v(56) + 40
  rows = imax((mdm_foot_y() - mdm_v(20) - mdm_under() - head) / (h + 20), 1)
  as_set(win, MDM_ROWS, rows)
  r = el_open(EK_GRID, 20)
  el_pad(r, 0, 0, 5)
  el(r, EC_COLS, cols)
  top = as_get(win, MDM_TOP) * cols
  many = imin(imin(cols * rows, 90), n - top)
  for v 0 many
    i = el_box(1000 + top + v, w * 78 / 100, w, h)
    i = mdm_tag(i, tag, v, top + v)
  end
  ; a last row that is not full keeps the width of the others
  while many < cols
    i = el_box(900 + many, w * 78 / 100, w, h)
    many += 1
  end
  el_close()
endfn
; the list as lines
fn mdm_lay_rows win:i64 h:i64 high:i64
  n = as_get(win, MDM_LN)
  rows = clamp(high / (h + 8), 1, 40)
  as_set(win, MDM_ROWS, rows)
  as_set(win, MDM_COLS, 1)
  r = el_open(EK_COL, 20)
  el_pad(r, 0, 0, 2)
  el(r, EC_GROW, 1)
  top = clamp(as_get(win, MDM_TOP), 0, imax(n - rows, 0))
  as_set(win, MDM_TOP, top)
  many = imin(rows, n - top)
  for v 0 many
    i = el_box(1000 + top + v, mdm_v(420), mdm_v(1776), h)
    i = mdm_tag(i, MDM_D_ROW, v, top + v)
  end
  el_close()
endfn

; nothing there: what it is, and what to do
fn mdm_lay_empty win:i64 k:i64
  i = mdm_es(30, mdm_f(3), k, mdm_ink(win))
  i = mdm_es(31, mdm_f(1), k + 1, mdm_dim(win))
  r = el_open(EK_ROW, 32)
  el_pad(r, 0, 2, 3)
  i = mdm_ep(33, 62, AT_MDM_AGAIN, 1)
  i = mdm_ep(34, 63, AT_MDM_FOLDERS, 0)
  el_close()
endfn

fn mdm_lay_home win:i64
  l = static MDM_LI
  n = as_get(win, MDM_LN)
  ; the list: up to four films, then up to four albums; the number of the first is in MDM_BS's last word
  b = static MDM_BS
  m = b.u64[63]
  k = AT_MDM_CARRY
  if b.u64[62] == 0
    k = AT_MDM_START
  end
  if n == 0
    i = mdm_es(3, mdm_f(4), AT_MDM_NAME, mdm_ink(win))
    mdm_lay_empty(win, AT_MDM_NONE)
    ret
  end
  if m > 0
    i = mdm_es(10, mdm_f(3), k, mdm_ink(win))
    r = el_open(EK_ROW, 11)
    el_pad(r, 0, 0, 5)
    ; what the albums and the two headings leave
    h = mdm_foot_y() - mdm_v(20) - mdm_under() - mdm_lh(mdm_f(3)) - 24
    if n > m
      h -= mdm_v(176) + mdm_lh(mdm_f(3)) + 48
    end
    h = clamp(h, mdm_v(300), mdm_v(620))
    i = el_box(1000 + l.u32[0], mdm_v(420), mdm_v(880), h)
    el(i, EC_GROW, 2)
    i = mdm_tag(i, MDM_D_HERO, 0, 0)
    for v 1 m
      i = el_box(1000 + l.u32[v], mdm_v(260), mdm_v(360), h)
      el(i, EC_RANK, v)
      el(i, EC_GROW, 1)
      i = mdm_tag(i, MDM_D_CARD, v, v)
    end
    el_close()
  end
  if n > m
    k = AT_MDM_LISTEN
    if b.u64[61] == 0
      k = AT_MDM_HEAR
    end
    i = mdm_es(12, mdm_f(3), k, mdm_ink(win))
    r = el_open(EK_ROW, 13)
    el_pad(r, 0, 0, 5)
    el_flag(r, EF_EVEN)
    for v m n
      i = el_box(12000 + l.u32[v], mdm_v(300), mdm_v(428), mdm_v(176))
      el(i, EC_RANK, v - m)
      el(i, EC_MAXW, mdm_v(600))
      i = mdm_tag(i, MDM_D_SIDE, v, v)
    end
    el_close()
  end
endfn

fn mdm_lay_films win:i64
  p = as_get(win, MDM_PAGE)
  if p == MDM_P_FILMS
    mdm_lay_head(win, AT_MDM_T1, 20, AT_MDM_F0, 4, as_get(win, MDM_FILT))
  else
    i = mdm_es(3, mdm_f(4), AT_MDM_T2, mdm_ink(win))
  end
  if as_get(win, MDM_LN) == 0
    k = AT_MDM_NOFILM
    if p == MDM_P_SHOWS
      k = AT_MDM_NOSHOW
    end
    if p == MDM_P_FILMS
      if as_get(win, MDM_FILT) != 0
        k = AT_MDM_NOFILT
      end
    end
    mdm_lay_empty(win, k)
    ret
  end
  mdm_lay_grid(win, MDM_D_CARD, mdm_v(284), mdm_v(376))
endfn

fn mdm_lay_music win:i64
  t = as_get(win, MDM_TAB)
  mdm_lay_head(win, AT_MDM_T3, 20, AT_MDM_M0, 5, t)
  if as_get(win, MDM_LN) == 0
    k = AT_MDM_NOSONG
    if t == 3
      k = AT_MDM_NOLOVE
    end
    if t == 4
      k = AT_MDM_NOREC
    end
    mdm_lay_empty(win, k)
    ret
  end
  if t == 0
    mdm_lay_grid(win, MDM_D_COVER, mdm_v(284), mdm_v(284) + mdm_lh(mdm_f(2)) + mdm_lh(mdm_f(0)) + 12)
    ret
  end
  if t == 2
    mdm_lay_grid(win, MDM_D_COVER, mdm_v(284), mdm_v(284) + mdm_lh(mdm_f(2)) + mdm_lh(mdm_f(0)) + 12)
    ret
  end
  mdm_lay_rows(win, mdm_v(68), mdm_foot_y() - mdm_under() - mdm_v(56) - 50)
endfn

; a film or an episode, and a show: words at the left, its picture at the right
fn mdm_lay_film win:i64
  k = mdm_k(as_get(win, MDM_ARG))
  if k < 0
    ret
  end
  show = 0
  if as_get(win, MDM_PAGE) == MDM_P_SHOW
    show = 1
  end
  high = mdm_foot_y() - mdm_v(40) - mdm_under()
  r = el_open(EK_ROW, 2)
  el_pad(r, 0, 0, 8)
  r = el_open(EK_COL, 3)
  el_pad(r, 0, 0, 4)
  el(r, EC_GROW, 1)
  if show == 0
    mdm_spring(80)
  end
  ; the facts
  r = el_open(EK_ROW, 4)
  el_pad(r, 0, 0, 2)
  for c 0 6
    n = mdm_fact(k, c, show)
    if n > 0
      w = mdm_wide(mdm_f(0), n) + mdm_v(36)
      i = el_box(5 + c, w, w, mdm_v(44))
      el(i, EC_RANK, imin(c, 7))
      i = mdm_tag(i, MDM_D_CHIP, c, k)
    end
  end
  el_close()
  i = el_box(12, mdm_v(400), mdm_v(1000), mdm_lh(mdm_f(5)))
  i = mdm_tag(i, MDM_D_TITLE, show, k)
  n = mdm_about(k, show)
  if n > 0
    i = el_box(13, mdm_v(300), mdm_v(900), mdm_lh(mdm_f(1)))
    i = mdm_tag(i, MDM_D_LINE, show, k)
  end
  r = el_open(EK_ROW, 14)
  el_pad(r, 0, 2, 3)
  if show == 0
    f = ml_far(k, MW_POS)
    if f > 0
      n = mdm_play_word(k, 0)
      w = mdm_pillw(30, 2, n)
      i = el_box(15, w, w, mdm_v(64))
      i = mdm_tag(i, MDM_D_PILL, 30 | (2 << 16), k)
      i = mdm_ep(16, 31, AT_MDM_FRESH, 0)
      el(i, EC_MH, mdm_v(64))
      el(i, EC_IH, mdm_v(64))
    else
      i = mdm_ep(15, 31, AT_MDM_PLAY, 1)
      el(i, EC_MH, mdm_v(64))
      el(i, EC_IH, mdm_v(64))
    end
    w2 = AT_MDM_WANT
    if ml_far(k, MW_MARKS) & 2 != 0
      w2 = AT_MDM_WANTED
    end
    i = mdm_ep(17, 32, w2, 0)
    el(i, EC_RANK, 2)
    w2 = AT_MDM_SEEN
    if ml_far(k, MW_TIMES) > 0
      w2 = AT_MDM_UNSEEN
    end
    i = mdm_ep(18, 33, w2, 0)
    el(i, EC_RANK, 1)
  else
    n = mdm_play_word(k, 1)
    w = mdm_pillw(34, 2, n)
    i = el_box(15, w, w, mdm_v(64))
    i = mdm_tag(i, MDM_D_PILL, 34 | (2 << 16), k)
  end
  el_close()
  if show == 0
    if ml_far(k, MW_POS) > 0
      i = el_box(19, mdm_v(200), mdm_v(640), 6)
      el(i, EC_MAXW, mdm_v(640))
      i = mdm_tag(i, MDM_D_BAR, 0, k)
    end
    n = imin(as_get(win, MDM_CHN), 8)
    if n > 0
      i = el_box(21, 1, 1, mdm_v(40))
      i = mdm_es(22, mdm_f(1), AT_MDM_STRAIGHT, 0xffffff)
      r = el_open(EK_GRID, 23)
      el_pad(r, 0, 0, 3)
      el(r, EC_COLS, 4)
      for c 0 n
        i = el_box(40 + c, mdm_v(190), mdm_v(250), mdm_v(84))
        i = mdm_tag(i, MDM_D_CHAP, c, 0)
      end
      el_close()
    end
  else
    g = ml_groupof(k)
    if g >= 0
      n = imin(ml_g(g, MG_PARTS), 10)
      if n > 1
        r = el_open(EK_ROW, 24)
        el_pad(r, 0, 0, 2)
        for c 0 n
          s = mdm_season(g, c)
          how = 0
          if s == as_get(win, MDM_SEAS)
            how = 1
          end
          m = mdm_season_word(s)
          w = mdm_wide(mdm_f(2), m) + mdm_v(52)
          i = el_box(60 + c, w, w, mdm_v(52))
          i = mdm_tag(i, MDM_D_PILL, 40 + c | ((how + 4) << 16), s)
        end
        el_close()
      end
    end
    used = mdm_v(44) + mdm_lh(mdm_f(5)) + mdm_lh(mdm_f(1)) + mdm_v(64) + mdm_v(52) + 110
    mdm_lay_rows(win, mdm_v(68), high - used)
  end
  if show == 0
    mdm_spring(81)
  end
  el_close()
  ph = imin(high, mdm_v(820))
  i = el_box(70, ph * 50 / 100, ph * 68 / 100, ph)
  el(i, EC_MAXW, ph * 68 / 100)
  el(i, EC_RANK, 3)
  i = mdm_tag(i, MDM_D_POSTER, 0, k)
  el_close()
endfn

; an album, or all by somebody: the picture and what it is at the left, the songs at the right
fn mdm_lay_songs win:i64
  k = mdm_k(as_get(win, MDM_ARG))
  if k < 0
    ret
  end
  high = mdm_foot_y() - mdm_v(40) - mdm_under()
  r = el_open(EK_ROW, 2)
  el_pad(r, 0, 0, 8)
  r = el_open(EK_COL, 3)
  el_pad(r, 0, 0, 4)
  s = imin(mdm_v(520), high - mdm_v(300))
  i = el_box(70, s, s, s)
  el(i, EC_MAXW, s)
  i = mdm_tag(i, MDM_D_POSTER, 1, k)
  i = el_box(12, mdm_v(300), mdm_v(520), mdm_lh(mdm_f(3)))
  i = mdm_tag(i, MDM_D_TITLE, 2 + as_get(win, MDM_WHAT), k)
  i = el_box(13, mdm_v(300), mdm_v(520), mdm_lh(mdm_f(1)))
  i = mdm_tag(i, MDM_D_LINE, 2 + as_get(win, MDM_WHAT), k)
  r = el_open(EK_ROW, 14)
  el_pad(r, 0, 2, 3)
  i = mdm_ep(15, 35, AT_MDM_PLAY, 1)
  i = mdm_ep(16, 36, AT_MDM_ANYHOW, 0)
  el_close()
  el_close()
  mdm_lay_rows(win, mdm_v(68), high)
  el_close()
endfn

fn mdm_lay_now win:i64
  k = mdm_k(as_get(win, MDM_SINO) - 1)
  if k < 0
    i = mdm_es(3, mdm_f(4), AT_MDM_T3, mdm_ink(win))
    i = mdm_es(4, mdm_f(1), AT_MDM_NOTHING, mdm_dim(win))
    ret
  end
  high = mdm_foot_y() - mdm_v(40) - mdm_under()
  quiet = as_get(win, MDM_QUIET)
  r = el_open(EK_ROW, 2)
  el_pad(r, 0, 2, 8)
  s = imin(high - 20, mdm_v(780))
  i = el_box(70, s * 60 / 100, s, s)
  el(i, EC_MAXW, s)
  i = mdm_tag(i, MDM_D_POSTER, 1, k)
  r = el_open(EK_COL, 3)
  el_pad(r, 0, 0, 4)
  el(r, EC_GROW, 1)
  mdm_spring(80)
  i = el_box(4, mdm_v(300), mdm_v(900), mdm_lh(mdm_f(1)))
  i = mdm_tag(i, MDM_D_SUB, 0, k)
  i = el_box(12, mdm_v(400), mdm_v(900), mdm_lh(mdm_f(5)))
  i = mdm_tag(i, MDM_D_TITLE, 8, k)
  i = el_box(13, mdm_v(300), mdm_v(900), mdm_lh(mdm_f(3)))
  i = mdm_tag(i, MDM_D_LINE, 8, k)
  i = el_box(14, mdm_v(300), mdm_v(900), mdm_v(60) + mdm_lh(mdm_f(0)))
  i = mdm_tag(i, MDM_D_BAR, 1, k)
  if quiet == 0
    i = el_box(15, mdm_v(560), mdm_v(900), mdm_v(116))
    i = mdm_tag(i, MDM_D_KEYS, 0, k)
    n = as_get(win, MDM_SQN)
    at = as_get(win, MDM_SQ)
    left = imin(n - at - 1, 3)
    if left > 0
      i = el_box(16, 1, 1, mdm_v(20))
      i = mdm_es(17, mdm_f(1), AT_MDM_UPNEXT, mdm_dim(win))
      for v 0 left
        i = el_box(5000 + at + 1 + v, mdm_v(400), mdm_v(900), mdm_v(68))
        el(i, EC_RANK, v + 1)
        i = mdm_tag(i, MDM_D_ROW, 100 + v, at + 1 + v)
      end
    end
  end
  mdm_spring(81)
  el_close()
  el_close()
endfn

fn mdm_lay_find win:i64
  i = mdm_es(3, mdm_f(4), AT_MDM_SEARCH, mdm_ink(win))
  if as_get(win, MDM_LN) == 0
    k = AT_MDM_LOOKFOR
    if as_get(win, MDM_QN) > 0
      k = AT_MDM_NOHIT
    end
    i = mdm_es(4, mdm_f(1), k, mdm_dim(win))
    ret
  end
  mdm_lay_rows(win, mdm_v(68), mdm_foot_y() - mdm_under() - mdm_lh(mdm_f(4)) - 40)
endfn

; a line of the settings: what it is, a line about it, and what can be chosen: n from control id and string k on, v the chosen one
fn mdm_lay_set win:i64 key:i64 what:i64 id:i64 k:i64 nv:i64
  r = el_open(EK_ROW, key)
  el_flag(r, EF_MID | EF_STACK | EF_BETWEEN)
  el_pad(r, 6, 4, 5)
  el(r, EC_TAG, MDM_D_PLATE)
  c = el_open(EK_COL, key + 1)
  el_pad(c, 0, 0, 1)
  i = mdm_es(key + 2, mdm_f(3), what, mdm_ink(win))
  i = mdm_es(key + 3, mdm_f(1), what + 1, mdm_dim(win))
  el_close()
  c = el_open(EK_ROW, key + 4)
  el_pad(c, 0, 0, 2)
  n = nv & 15
  for j 0 n
    how = 3
    if j == nv >> 4
      how = 1
    end
    i = mdm_ep(key + 5 + j, id + j, k + j, how)
  end
  el_close()
  el_close()
endfn
fn mdm_lay_settings win:i64
  i = mdm_es(3, mdm_f(4), AT_MDM_T4, mdm_ink(win))
  ; where to look
  r = el_open(EK_COL, 20)
  el_pad(r, 6, 4, 3)
  el(r, EC_TAG, MDM_D_PLATE)
  i = mdm_es(21, mdm_f(3), AT_MDM_WHERE, mdm_ink(win))
  i = mdm_es(22, mdm_f(1), AT_MDM_WHERE2, mdm_dim(win))
  g = el_open(EK_GRID, 23)
  el_pad(g, 0, 0, 3)
  el(g, EC_COLS, 6)
  l = static MDM_LI
  n = imin(as_get(win, MDM_LN), 12)
  for v 0 n
    i = el_box(30 + v, mdm_v(200), mdm_v(280), mdm_v(60))
    i = mdm_tag(i, MDM_D_FOLD, v, l.u32[v])
  end
  el_close()
  el_close()
  mdm_lay_set(win, 100, AT_MDM_SSUB, 60, AT_MDM_OFF, 2 | (as_get(win, MDM_SUBS) << 4))
  mdm_lay_set(win, 120, AT_MDM_SLOOK, 64, AT_MDM_L0, 2 | (as_get(win, MDM_LIGHT) << 4))
  mdm_lay_set(win, 140, AT_MDM_SKEPT, 66, AT_MDM_OPENIT, 1 | (9 << 4))
  mdm_lay_set(win, 160, AT_MDM_SSYS, 67, AT_MDM_OPENSET, 1 | (9 << 4))
endfn

fn mdm_lay win:i64
  p = as_get(win, MDM_PAGE)
  el_begin(0, 32)
  r = el_open(EK_COL, 1)
  el_pad(r, 0, 0, 5)
  if p == MDM_P_HOME
    mdm_lay_home(win)
  end
  if p == MDM_P_FILMS
    mdm_lay_films(win)
  end
  if p == MDM_P_SHOWS
    mdm_lay_films(win)
  end
  if p == MDM_P_MUSIC
    mdm_lay_music(win)
  end
  if p == MDM_P_SET
    mdm_lay_settings(win)
  end
  if p == MDM_P_FILM
    mdm_lay_film(win)
  end
  if p == MDM_P_SHOW
    mdm_lay_film(win)
  end
  if p == MDM_P_SONGS
    mdm_lay_songs(win)
  end
  if p == MDM_P_NOW
    mdm_lay_now(win)
  end
  if p == MDM_P_FIND
    mdm_lay_find(win)
  end
  el_close()
  mdm_solve(win)
endfn

; ---------------------------------------------------------------- words about a thing, into MDM_TX
; fact c: 0 length, 1 size, 2 sound, 3 words, 4 year, 5 how often seen. Of a show: 0 series, 1 episodes, 2 how many seen, 4 the year
fn mdm_fact k:i64 c:i64 show:i64 -> i64
  if show != 0
    g = ml_groupof(k)
    if g < 0
      ret 0
    end
    if c == 0
      n = mdm_int(0, ml_g(g, MG_PARTS))
      n = mdm_chr(n, 32)
      if ml_g(g, MG_PARTS) == 1
        ret mdm_str(n, AT_MDM_SERIES1)
      end
      ret mdm_str(n, AT_MDM_SERIESN)
    end
    if c == 1
      n = mdm_int(0, ml_g(g, MG_COUNT))
      n = mdm_chr(n, 32)
      if ml_g(g, MG_COUNT) == 1
        ret mdm_str(n, AT_MDM_EPI1)
      end
      ret mdm_str(n, AT_MDM_EPIN)
    end
    if c == 2
      n = mdm_int(0, mdm_seen(g))
      n = mdm_chr(n, 32)
      ret mdm_str(n, AT_MDM_ISSEEN)
    end
    if c == 4
      if ml_g(g, MG_YEAR) > 0
        ret mdm_int(0, ml_g(g, MG_YEAR))
      end
    end
    ret 0
  end
  if c == 0
    if ml_i(k, MI_MS) > 0
      ret mdm_span(0, ml_i(k, MI_MS))
    end
  end
  if c == 1
    h = ml_i(k, MI_H)
    w = ml_i(k, MI_W)
    if w >= 3800
      ret mdm_str(0, AT_MDM_4K)
    end
    if w >= 1900
      ret mdm_str(0, AT_MDM_FULLHD)
    end
    if w >= 1270
      ret mdm_str(0, AT_MDM_HD)
    end
    if h > 0
      n = mdm_int(0, w)
      n = mdm_chr(n, 32)
      n = mdm_chr(n, 120)
      n = mdm_chr(n, 32)
      ret mdm_int(n, h)
    end
  end
  if c == 2
    if ml_i(k, MI_FLAGS) & 3 == 1
      if ml_i(k, MI_W) > 0
        ret mdm_str(0, AT_MDM_SILENT)
      end
    end
  end
  if c == 3
    b = static MDM_BS
    if b.u64[60] == ml_i(k, MI_INO)
      ret mdm_str(0, AT_MDM_WORDS)
    end
  end
  if c == 4
    if ml_i(k, MI_YEAR) > 0
      ret mdm_int(0, ml_i(k, MI_YEAR))
    end
  end
  if c == 5
    if ml_far(k, MW_TIMES) > 0
      ret mdm_str(0, AT_MDM_ISSEEN1)
    end
  end
  ret 0
endfn
; episodes of show g that were seen to the end
fn mdm_seen g:i64 -> i64
  f = ml_g(g, MG_FIRST)
  e = f + ml_g(g, MG_COUNT)
  n = 0
  for i f e
    if ml_far(ml_x(i), MW_TIMES) > 0
      n += 1
    end
  end
  ret n
endfn

; the c-th season show g has, and what it is called
fn mdm_season g:i64 c:i64 -> i64
  f = ml_g(g, MG_FIRST)
  e = f + ml_g(g, MG_COUNT)
  n = 0 - 1
  last = 0 - 1
  for i f e
    s = ml_i(ml_x(i), MI_PART)
    if s != last
      last = s
      n += 1
      if n == c
        ret s
      end
    end
  end
  ret 0
endfn
fn mdm_season_word s:i64 -> i64
  if s == 0
    ret mdm_str(0, AT_MDM_EXTRA)
  end
  n = mdm_str(0, AT_MDM_SERIES)
  n = mdm_chr(n, 32)
  ret mdm_int(n, s)
endfn

; the episode to go on with: the last one begun or the one after the last seen; the first one when nothing was seen
fn mdm_goon g:i64 -> i64
  f = ml_g(g, MG_FIRST)
  e = f + ml_g(g, MG_COUNT)
  k = ml_x(f)
  when = 0
  for i f e
    j = ml_x(i)
    if ml_i(j, MI_LINE) != 0
      if ml_far(j, MW_POS) + ml_far(j, MW_TIMES) > 0
        if ml_far(j, MW_WHEN) >= when
          when = ml_far(j, MW_WHEN)
          k = j
        end
      end
    end
  end
  if ml_far(k, MW_POS) == 0
    if ml_far(k, MW_TIMES) > 0
      n = ml_next(k, 1)
      if n >= 0
        ret n
      end
      ret ml_x(f)
    end
  end
  ret k
endfn

; "Carry on from 42:10", "Carry on, episode 4", "Play episode 1"
fn mdm_play_word k:i64 show:i64 -> i64
  if show == 0
    n = mdm_str(0, AT_MDM_FROM)
    n = mdm_chr(n, 32)
    ret mdm_clock(n, ml_far(k, MW_POS))
  end
  g = ml_groupof(k)
  if g < 0
    ret mdm_str(0, AT_MDM_PLAY)
  end
  j = mdm_goon(g)
  w = AT_MDM_PLAYEP
  if mdm_seen(g) + ml_far(j, MW_POS) > 0
    w = AT_MDM_CARRYEP
  end
  n = mdm_str(0, w)
  n = mdm_chr(n, 32)
  if ml_i(j, MI_PART) > 1
    n = mdm_int(n, ml_i(j, MI_PART))
    n = mdm_chr(n, 46)
  end
  ret mdm_int(n, ml_i(j, MI_NUM))
endfn

; the line under the name: of an episode its show and series, of a show nothing yet
fn mdm_about k:i64 show:i64 -> i64
  if show == 0
    if ml_i(k, MI_KIND) == MLK_EPISODE
      n = mdm_lib(0, ml_i(k, MI_GROUP))
      n = mdm_chr(n, 44)
      n = mdm_chr(n, 32)
      b = static MDM_TX
      for i 0 n
        b[512 + i] = b[i]
      end
      m = mdm_season_word(ml_i(k, MI_PART))
      for i 0 m
        b[512 + n + i] = b[i]
      end
      z = n + m
      for i 0 z
        b[i] = b[512 + i]
      end
      ret z
    end
  end
  ret 0
endfn

; the small line on a card: how much is left, how long it is, how many of a show were seen
fn mdm_short k:i64 -> i64
  if ml_i(k, MI_KIND) == MLK_EPISODE
    ret 0
  end
  f = ml_far(k, MW_POS)
  if f > 0
    n = mdm_span(0, ml_far(k, MW_LEN) * 1000 - f)
    n = mdm_chr(n, 32)
    ret mdm_str(n, AT_MDM_LEFT)
  end
  if ml_far(k, MW_TIMES) > 0
    ret mdm_str(0, AT_MDM_ISSEEN1)
  end
  if ml_i(k, MI_MS) > 0
    ret mdm_span(0, ml_i(k, MI_MS))
  end
  if ml_i(k, MI_YEAR) > 0
    ret mdm_int(0, ml_i(k, MI_YEAR))
  end
  ret 0
endfn
