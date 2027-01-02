; pkg/modemedia, f_paint.p: how each thing looks. Lattice has said where (EC_X to EC_H), and the thing's tag what it is.
fn mdm_paint win:i64
  n = el_count()
  for i 0 n
    t = el_get(i, EC_TAG)
    if t != 0
      if el_get(i, EC_A) > 90
        mdm_one(win, i, t & 255)
      end
    end
  end
endfn
fn mdm_ta i:i64 -> i64
  ret (el_get(i, EC_TAG) >> 8) & 0xffffffff
endfn
fn mdm_tb i:i64 -> i64
  ret el_get(i, EC_TAG) >> 40
endfn
fn mdm_one win:i64 i:i64 t:i64
  if t == MDM_D_STR
    n = mdm_str(0, mdm_tb(i))
    mdm_say(mdm_ta(i), el_get(i, EC_X), el_get(i, EC_Y), n, fit(el_get(i, EC_W) + 4, el_get(i, EC_COL)))
  end
  if t == MDM_D_PILL
    mdm_pill(win, i)
  end
  if t == MDM_D_HERO
    mdm_hero(win, i)
  end
  if t == MDM_D_CARD
    mdm_card(win, i)
  end
  if t == MDM_D_SIDE
    mdm_side(win, i)
  end
  if t == MDM_D_COVER
    mdm_album_card(win, i)
  end
  if t == MDM_D_ROW
    mdm_row(win, i)
  end
  if t == MDM_D_TITLE
    mdm_big(win, i)
  end
  if t == MDM_D_LINE
    mdm_about_it(win, i)
  end
  if t == MDM_D_SUB
    mdm_from(win, i)
  end
  if t == MDM_D_BAR
    mdm_far(win, i)
  end
  if t == MDM_D_POSTER
    mdm_poster(win, i)
  end
  if t == MDM_D_CHIP
    mdm_chip(win, i)
  end
  if t == MDM_D_CHAP
    mdm_chapter(win, i)
  end
  if t == MDM_D_PLATE
    x = el_get(i, EC_X)
    rrect(x, el_get(i, EC_Y), el_get(i, EC_W), el_get(i, EC_H), pk(mdm_v(24), mdm_plate(win), 256))
  end
  if t == MDM_D_KEYS
    mdm_keys(win, i)
  end
  if t == MDM_D_FOLD
    mdm_folder(win, i)
  end
endfn

; what a chosen thing stands on
fn mdm_pale win:i64 -> i64
  if mdm_day(win) != 0
    ret 0xffb9bd
  end
  ret 0xffffff
endfn
fn mdm_xy i:i64 -> i64
  ret (el_get(i, EC_W) << 16) | el_get(i, EC_H)
endfn

fn mdm_pill win:i64 i:i64
  a = mdm_ta(i)
  id = a & 65535
  how = a >> 16
  b = mdm_tb(i)
  n = 0
  if how == 2
    show = 0
    if id == 34
      show = 1
    end
    n = mdm_play_word(b, show)
  else
    if how >= 4
      n = mdm_season_word(b)
      how -= 4
    else
      n = mdm_str(0, b)
    end
  end
  mdm_button(win, id, (el_get(i, EC_X) << 16) | el_get(i, EC_Y), mdm_xy(i), how, n)
endfn
; a button at xy, wh large, with n letters of MDM_TX: how 0 quiet, 1 and 2 chosen, 3 quiet on a plate
fn mdm_button win:i64 id:i64 xy:i64 wh:i64 how:i64 n:i64
  x = xy >> 16
  y = xy & 65535
  w = wh >> 16
  h = wh & 65535
  r = h / 2
  f = mdm_f(2)
  mdm_ring(win, id, x, y, wh, r)
  c = mdm_ink(win)
  if how == 0
    rrect(x, y, w, h, pk(r, mdm_plate(win), 256))
  end
  if how == 1
    rrect(x, y, w, h, pk(r, mdm_pale(win), 256))
    c = 0x23131a
  end
  if how == 2
    rrect(x, y, w, h, pk(r, mdm_pale(win), 256))
    c = 0x23131a
  end
  if how == 3
    rrect(x, y, w, h, pk(r, mdm_dim(win), 90))
    rrect(x + 1, y + 1, w - 2, h - 2, pk(r - 1, mdm_plate(win), 256))
  end
  s = mdm_sign(id, how)
  tw = imin(mdm_wide(f, n), w - 12)
  tx = x + (w - tw) / 2
  if s != 0
    z = mdm_v(28)
    tx += mdm_v(20)
    ic(s, tx - mdm_v(40), y + (h - z) / 2, z, c)
  end
  mdm_say(f, tx, y + (h - mdm_lh(f)) / 2, n, fit(tw + 4, c))
  mdm_ctl(id, x, y, w, h)
endfn

; how far thing k is, as a line on a picture
fn mdm_line k:i64 x:i64 y:i64 w:i64
  p = ml_far(k, MW_POS)
  l = ml_far(k, MW_LEN) * 1000
  if p > 0
    if l > 0
      rrect(x, y, w, 6, pk(3, 0xffffff, 90))
      rrect(x, y, clamp(w * p / l, 6, w), 6, pk(3, MDM_RED, 256))
    end
  end
endfn
; the tick of what was seen
fn mdm_tick_on x:i64 y:i64
  z = imax(mdm_v(34), 22)
  rrect(x - z, y, z, z, pk(z / 2, 0x1b1016, 210))
  ic(52, x - z + z / 6, y + z / 6, z * 2 / 3, 0x7fe3b4)
endfn

; the name on a card: of an episode its show
fn mdm_name k:i64 -> i64
  if ml_i(k, MI_KIND) == MLK_EPISODE
    ret mdm_lib(0, ml_i(k, MI_GROUP))
  end
  ret mdm_title(k)
endfn
; the line under it: "Series 2, episode 4", or how much is left
fn mdm_under_name k:i64 show:i64 -> i64
  if ml_i(k, MI_KIND) != MLK_EPISODE
    ret mdm_short(k)
  end
  if show != 0
    n = mdm_fact(k, 1, 1)
    g = ml_groupof(k)
    if g >= 0
      if mdm_seen(g) == ml_g(g, MG_COUNT)
        ret mdm_str(0, AT_MDM_ISSEEN1)
      end
    end
    ret n
  end
  n = mdm_season_word(ml_i(k, MI_PART))
  n = mdm_chr(n, 44)
  n = mdm_chr(n, 32)
  n = mdm_str(n, AT_MDM_EPLOW)
  n = mdm_chr(n, 32)
  ret mdm_int(n, ml_i(k, MI_NUM))
endfn

; the plate with the name at the foot of a card, r the card's corners
fn mdm_label k:i64 show:i64 x:i64 y:i64 w:i64 r:i64
  f = mdm_f(2)
  f0 = mdm_f(0)
  n = mdm_under_name(k, show)
  h = mdm_lh(f) + mdm_v(22)
  bar = 0
  if show == 0
    if ml_far(k, MW_POS) > 0
      bar = 12
    end
  end
  if n > 0
    h += mdm_lh(f0)
  end
  h += bar
  m = mdm_v(10)
  px0 = x + m
  py = y - h - m
  rrect(px0, py, w - m * 2, h, pk(imax(r - m, 6), 0x1b1016, 222))
  tx = px0 + mdm_v(16)
  tw = w - m * 2 - mdm_v(32)
  ty = py + mdm_v(11)
  if n > 0
    mdm_say(f0, tx, ty + mdm_lh(f), n, fit(tw, 0xd8c8ce))
  end
  n = mdm_name(k)
  for j 0 2
    if mdm_wide(f, n) > tw
      ; a long name in smaller letters, before it is cut
      g = mdm_f(1 - j)
      ty += (mdm_lh(f) - mdm_lh(g)) / 2
      f = g
    end
  end
  mdm_say(f, tx, ty, n, fit(tw, 0xffffff))
  if bar != 0
    mdm_line(k, tx, py + h - 14, tw)
  end
endfn

fn mdm_card win:i64 i:i64
  l = static MDM_LI
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  k = mdm_k(l.u32[mdm_tb(i)])
  if k < 0
    ret
  end
  id = 100 + mdm_ta(i)
  r = mdm_v(24)
  show = 0
  if as_get(win, MDM_PAGE) == MDM_P_SHOWS
    show = 1
  end
  mdm_ring(win, id, x, y, (w << 16) | h, r)
  mdm_pic(win, k, x, y, (el_get(i, EC_TW) << 16) | el_get(i, EC_TH), r)
  mdm_label(k, show, x, y + h, w, r)
  if show == 0
    if ml_far(k, MW_TIMES) > 0
      if ml_far(k, MW_POS) == 0
        mdm_tick_on(x + w - mdm_v(14), y + mdm_v(14))
      end
    end
  end
  mdm_ctl(id, x, y, w, h)
endfn

; the large card: what was watched last, with its button
fn mdm_hero win:i64 i:i64
  l = static MDM_LI
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  k = mdm_k(l.u32[mdm_tb(i)])
  if k < 0
    ret
  end
  r = mdm_v(28)
  mdm_ring(win, 100, x, y, (w << 16) | h, r)
  mdm_pic(win, k, x, y, (el_get(i, EC_TW) << 16) | el_get(i, EC_TH), r)
  m = mdm_v(14)
  f = mdm_f(3)
  f1 = mdm_f(1)
  ph = mdm_lh(f) + mdm_lh(f1) + mdm_v(52)
  py = y + h - ph - m
  rrect(x + m, py, w - m * 2, ph, pk(r - m / 2, 0x1b1016, 226))
  ; the button at its right
  n = mdm_str(0, AT_MDM_PLAY)
  if ml_far(k, MW_POS) > 0
    n = mdm_str(0, AT_MDM_GOON)
  end
  f2 = mdm_f(2)
  bw = mdm_wide(f2, n) + mdm_v(100)
  bh = mdm_v(64)
  bx = x + w - m - mdm_v(26) - bw
  by = py + (ph - bh) / 2
  rrect(bx, by, bw, bh, pk(bh / 2, 0xffffff, 256))
  z = mdm_v(28)
  ic(42, bx + mdm_v(26), by + (bh - z) / 2, z, 0x1a0c10)
  mdm_say(f2, bx + mdm_v(66), by + (bh - mdm_lh(f2)) / 2, n, fit(bw, 0x1a0c10))
  tx = x + m + mdm_v(28)
  tw = bx - tx - mdm_v(24)
  n = mdm_name(k)
  mdm_say(f, tx, py + mdm_v(18), n, fit(tw, 0xffffff))
  n = mdm_under_name(k, 0)
  if n > 0
    if ml_i(k, MI_KIND) == MLK_EPISODE
      if ml_far(k, MW_POS) > 0
        n = mdm_chr(n, 44)
        n = mdm_chr(n, 32)
        n = mdm_span(n, ml_far(k, MW_LEN) * 1000 - ml_far(k, MW_POS))
        n = mdm_chr(n, 32)
        n = mdm_str(n, AT_MDM_LEFT)
      end
    end
    mdm_say(f1, tx, py + mdm_v(18) + mdm_lh(f), n, fit(tw, 0xe0d0d6))
  end
  mdm_line(k, tx, py + ph - mdm_v(18), tw)
  mdm_ctl(100, x, y, w, h)
endfn

; an album on the first page: its picture, its name, who by
fn mdm_side win:i64 i:i64
  l = static MDM_LI
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  k = mdm_k(l.u32[mdm_tb(i)])
  if k < 0
    ret
  end
  id = 100 + mdm_ta(i)
  r = mdm_v(22)
  mdm_ring(win, id, x, y, (w << 16) | h, r)
  rrect(x, y, w, h, pk(r, mdm_plate(win), 256))
  m = mdm_v(14)
  q = h - m * 2
  mdm_pic(win, k, x + m, y + m, (q << 16) | q, mdm_v(14))
  tx = x + h + mdm_v(8)
  tw = w - h - mdm_v(28)
  f = mdm_f(2)
  f0 = mdm_f(0)
  ty = y + (h - mdm_lh(f) - mdm_lh(f0) * 2) / 2
  n = mdm_lib(0, mdm_album_of(k))
  mdm_say(f, tx, ty, n, fit(tw, mdm_ink(win)))
  n = mdm_lib(0, mdm_by(k))
  mdm_say(f0, tx, ty + mdm_lh(f), n, fit(tw, mdm_dim(win)))
  n = mdm_tracks(k)
  mdm_say(f0, tx, ty + mdm_lh(f) + mdm_lh(f0), n, fit(tw, mdm_dim(win)))
  mdm_ctl(id, x, y, w, h)
endfn
; the album of song k, or the song when it belongs to none
fn mdm_album_of k:i64 -> i64
  if ml_i(k, MI_GROUP) != 0
    ret ml_i(k, MI_GROUP)
  end
  ret ml_i(k, MI_TITLE)
endfn
fn mdm_by k:i64 -> i64
  if ml_i(k, MI_ALBY) != 0
    ret ml_i(k, MI_ALBY)
  end
  ret ml_i(k, MI_BY)
endfn
; "12 songs, 48 min"
fn mdm_tracks k:i64 -> i64
  g = ml_groupof(k)
  if g < 0
    ret 0
  end
  c = ml_g(g, MG_COUNT)
  f = ml_g(g, MG_FIRST)
  ms = 0
  z = f + c
  for i f z
    ms += ml_i(ml_x(i), MI_MS)
  end
  ret mdm_count(c, ms)
endfn
fn mdm_count c:i64 ms:i64 -> i64
  n = mdm_int(0, c)
  n = mdm_chr(n, 32)
  if c == 1
    n = mdm_str(n, AT_MDM_SONG1)
  else
    n = mdm_str(n, AT_MDM_SONGN)
  end
  if ms > 0
    n = mdm_chr(n, 44)
    n = mdm_chr(n, 32)
    n = mdm_span(n, ms)
  end
  ret n
endfn

; an album or an artist in the grid: the picture, and two lines under it
fn mdm_album_card win:i64 i:i64
  l = static MDM_LI
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  k = mdm_k(l.u32[mdm_tb(i)])
  if k < 0
    ret
  end
  id = 100 + mdm_ta(i)
  f = mdm_f(2)
  f0 = mdm_f(0)
  q = imin(el_get(i, EC_TW), el_get(i, EC_TH) - mdm_lh(f) - mdm_lh(f0) - 12)
  r = mdm_v(22)
  who = 0
  if as_get(win, MDM_TAB) == 2
    who = 1
    r = q / 2
  end
  qx = x + (w - q) / 2
  mdm_ring(win, id, qx, y, (q << 16) | q, r)
  mdm_pic(win, k, qx, y, (q << 16) | q, r)
  ty = y + q + 10
  n = 0
  if who == 0
    n = mdm_lib(0, mdm_album_of(k))
    mdm_mid(f, x, ty, w, n, mdm_ink(win))
    n = mdm_lib(0, mdm_by(k))
  else
    n = mdm_lib(0, mdm_by(k))
    mdm_mid(f, x, ty, w, n, mdm_ink(win))
    n = mdm_by_count(k)
  end
  mdm_mid(f0, x, ty + mdm_lh(f), w, n, mdm_dim(win))
  mdm_ctl(id, x, y, w, h)
endfn
fn mdm_mid f:i64 x:i64 y:i64 w:i64 n:i64 col:i64
  t = mdm_wide(f, n)
  if t > w
    mdm_say(f, x, y, n, fit(w, col))
  else
    mdm_say(f, x + (w - t) / 2, y, n, fit(w, col))
  end
endfn
; how many songs the artist of song k has
fn mdm_by_count k:i64 -> i64
  a = mdm_by(k)
  n = ml_get(ML_N)
  c = 0
  for i 0 n
    if ml_i(i, MI_KIND) == MLK_SONG
      if ml_cmp(mdm_by(i), a) == 0
        c += 1
      end
    end
  end
  ret mdm_count(c, 0)
endfn

; ---------------------------------------------------------------- lines of a list
fn mdm_row win:i64 i:i64
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  a = mdm_ta(i)
  at = mdm_tb(i)
  l = static MDM_LI
  ino = l.u32[at]
  if a >= 100
    q = static MDM_QU
    ino = q.u32[at]
  end
  k = mdm_k(ino)
  if k < 0
    ret
  end
  id = 100 + a
  r = mdm_v(16)
  mdm_ring(win, id, x, y, (w << 16) | h, r)
  c = mdm_plate(win)
  rrect(x, y, w, h, pk(r, c, 200))
  p = as_get(win, MDM_PAGE)
  f = mdm_f(2)
  f0 = mdm_f(0)
  ink = mdm_ink(win)
  dim = mdm_dim(win)
  ty = y + (h - mdm_lh(f)) / 2
  ty0 = y + (h - mdm_lh(f0)) / 2
  on = 0
  if as_get(win, MDM_SINO) == ino + 1
    on = 1
    ink = MDM_RED
    if mdm_day(win) != 0
      ink = 0xc4102c
    end
  end
  ; at the left: a number in an album or a season, else a small picture
  lx = x + mdm_v(18)
  num = 0
  if p == MDM_P_SHOW
    num = 1
  end
  if p == MDM_P_SONGS
    if as_get(win, MDM_WHAT) == 0
      num = 1
    end
  end
  if on != 0
    if num != 0
      z = mdm_v(28)
      ic(11, lx, y + (h - z) / 2, z, ink)
      num = 2
    end
  end
  if num == 1
    v = ml_i(k, MI_NUM)
    if v > 0
      n = mdm_int(0, v)
      mdm_say_r(f, lx + mdm_v(40), ty, n, dim)
    end
  end
  if num == 0
    m = mdm_v(8)
    q2 = h - m * 2
    mdm_pic(win, k, x + m, y + m, (q2 << 16) | q2, mdm_v(10))
    lx = x + h + mdm_v(10)
  else
    lx += mdm_v(62)
  end
  ; at the right: how long, and what is known of it
  rx = mdm_row_end(win, k, x + w - mdm_v(22), y, h)
  n = 0
  if p == MDM_P_SHOW
    n = mdm_episode_name(k)
  else
    n = mdm_row_name(k)
  end
  wide = rx - lx - mdm_v(16)
  by = 0
  if p != MDM_P_SHOW
    by = 1
  end
  if p == MDM_P_SONGS
    if as_get(win, MDM_WHAT) == 0
      by = 0
      if ml_cmp(ml_i(k, MI_BY), mdm_by(k)) != 0
        by = 1
      end
    end
  end
  if by != 0
    ; the second column begins at the same place in every line
    half = x + w * 52 / 100 - lx
    mdm_say(f, lx, ty, n, fit(half - 12, ink))
    n = mdm_row_by(win, k)
    if n > 0
      mdm_say(f0, lx + half, ty0, n, fit(wide - half, dim))
    end
  else
    mdm_say(f, lx, ty, n, fit(wide, ink))
  end
  mdm_ctl(id, x, y, w, h)
endfn
; what stands at the right of a line, ending at rx; where it begins
fn mdm_row_end win:i64 k:i64 rx:i64 y:i64 h:i64 -> i64
  f0 = mdm_f(0)
  ty0 = y + (h - mdm_lh(f0)) / 2
  if as_get(win, MDM_PAGE) == MDM_P_FIND
    n = mdm_kind_word(k)
    mdm_say_r(f0, rx, ty0, n, mdm_dim(win))
    ret rx - mdm_wide(f0, n)
  end
  if ml_i(k, MI_MS) > 0
    n = mdm_clock(0, ml_i(k, MI_MS))
    mdm_say_r(f0, rx, ty0, n, mdm_dim(win))
  end
  rx -= mdm_v(96)
  z = mdm_v(26)
  if ml_i(k, MI_KIND) == MLK_EPISODE
    if ml_far(k, MW_POS) > 0
      w = mdm_v(150)
      mdm_line(k, rx - w, y + h / 2 - 3, w)
      rx -= w + mdm_v(16)
    else
      if ml_far(k, MW_TIMES) > 0
        ic(52, rx - z, y + (h - z) / 2, z, 0x58c796)
        rx -= z + mdm_v(16)
      end
    end
  else
    if ml_far(k, MW_MARKS) & 1 != 0
      ic(70, rx - z, y + (h - z) / 2, z, MDM_RED)
    end
    rx -= z + mdm_v(16)
  end
  ret rx
endfn
fn mdm_kind_word k:i64 -> i64
  d = ml_i(k, MI_KIND)
  w = AT_MDM_KSONG
  if d == MLK_FILM
    w = AT_MDM_KFILM
  end
  if d == MLK_EPISODE
    w = AT_MDM_KSHOW
  end
  if d == MLK_OWN
    w = AT_MDM_KOWN
  end
  if d == MLK_REC
    w = AT_MDM_KREC
  end
  ret mdm_str(0, w)
endfn
; an episode in the list of its season: its name, the number stands beside it
fn mdm_episode_name k:i64 -> i64
  t = ml_i(k, MI_TITLE)
  if t != 0
    ret mdm_lib(0, t)
  end
  ret mdm_title(k)
endfn
; in the search a show is one line with the show's name
fn mdm_row_name k:i64 -> i64
  ret mdm_name(k)
endfn
fn mdm_row_by win:i64 k:i64 -> i64
  d = ml_i(k, MI_KIND)
  if d == MLK_SONG
    n = mdm_lib(0, ml_i(k, MI_BY))
    if as_get(win, MDM_PAGE) != MDM_P_NOW
      if ml_i(k, MI_GROUP) != 0
        if n > 0
          n = mdm_chr(n, 44)
          n = mdm_chr(n, 32)
        end
        n = mdm_lib(n, ml_i(k, MI_GROUP))
      end
    end
    ret n
  end
  if d == MLK_EPISODE
    ret mdm_fact(k, 1, 1)
  end
  if ml_i(k, MI_YEAR) > 0
    ret mdm_int(0, ml_i(k, MI_YEAR))
  end
  ret 0
endfn

; ---------------------------------------------------------------- the page of one thing
fn mdm_big win:i64 i:i64
  a = mdm_ta(i)
  k = mdm_tb(i)
  f = mdm_f(5)
  c = 0xffffff
  n = 0
  if a == 0
    n = mdm_title(k)
  end
  if a == 1
    n = mdm_lib(0, ml_i(k, MI_GROUP))
  end
  if a == 2
    f = mdm_f(3)
    n = mdm_lib(0, mdm_album_of(k))
    c = mdm_ink(win)
  end
  if a == 3
    f = mdm_f(3)
    n = mdm_lib(0, mdm_by(k))
    c = mdm_ink(win)
  end
  if a == 8
    n = mdm_lib(0, ml_i(k, MI_TITLE))
    c = mdm_ink(win)
  end
  mdm_say(f, el_get(i, EC_X), el_get(i, EC_Y), n, fit(el_get(i, EC_W), c))
endfn
fn mdm_about_it win:i64 i:i64
  a = mdm_ta(i)
  k = mdm_tb(i)
  f = mdm_f(1)
  c = 0xf0e4e8
  n = 0
  if a < 2
    n = mdm_about(k, a)
  end
  if a == 2
    n = mdm_lib(0, mdm_by(k))
    if ml_i(k, MI_YEAR) > 0
      n = mdm_chr(n, 44)
      n = mdm_chr(n, 32)
      n = mdm_int(n, ml_i(k, MI_YEAR))
    end
    c = mdm_dim(win)
  end
  if a == 3
    n = mdm_by_count(k)
    c = mdm_dim(win)
  end
  if a == 8
    f = mdm_f(3)
    n = mdm_lib(0, ml_i(k, MI_BY))
    c = mdm_dim(win)
  end
  mdm_say(f, el_get(i, EC_X), el_get(i, EC_Y), n, fit(el_get(i, EC_W), c))
endfn
; over the name of the song that plays: what it is out of
fn mdm_from win:i64 i:i64
  k = mdm_tb(i)
  if ml_i(k, MI_GROUP) == 0
    ret
  end
  n = mdm_lib(0, ml_i(k, MI_GROUP))
  mdm_say(mdm_f(1), el_get(i, EC_X), el_get(i, EC_Y), n, fit(el_get(i, EC_W), mdm_dim(win)))
endfn
fn mdm_poster win:i64 i:i64
  k = mdm_tb(i)
  r = mdm_v(28)
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_TW)
  h = el_get(i, EC_TH)
  if mdm_ta(i) == 1
    h = imin(w, h)
    w = h
  end
  ; a soft edge, so that a dark picture does not run into the dark
  rrect(x - 2, y - 2, w + 4, h + 4, pk(r + 2, 0xffffff, 40))
  mdm_pic(win, k, x, y, (w << 16) | h, r)
endfn
fn mdm_chip win:i64 i:i64
  show = 0
  if as_get(win, MDM_PAGE) == MDM_P_SHOW
    show = 1
  end
  n = mdm_fact(mdm_tb(i), mdm_ta(i), show)
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  f = mdm_f(0)
  rrect(x, y, w, h, pk(h / 2, mdm_plate(win), 256))
  mdm_mid(f, x, y + (h - mdm_lh(f)) / 2, w, n, 0xffffff)
endfn
; a chapter: when it begins, and its name
fn mdm_chapter win:i64 i:i64
  c = mdm_ta(i)
  m = static MTC
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  r = mdm_v(18)
  mdm_ring(win, 310 + c, x, y, (w << 16) | h, r)
  rrect(x, y, w, h, pk(r, mdm_plate(win), 256))
  f = mdm_f(1)
  f0 = mdm_f(0)
  ty = y + (h - mdm_lh(f) - mdm_lh(f0)) / 2
  n = mdm_chapter_name(c)
  mdm_say(f, x + mdm_v(18), ty, n, fit(w - mdm_v(36), 0xffffff))
  n = mdm_clock(0, m.u64[c * 8])
  mdm_say(f0, x + mdm_v(18), ty + mdm_lh(f), n, fit(w - mdm_v(36), 0xd8c8ce))
  mdm_ctl(310 + c, x, y, w, h)
endfn
fn mdm_chapter_name c:i64 -> i64
  m = static MTC
  b = static MDM_TX
  o = c * 64 + 8
  n = 0
  for j 0 56
    if m[o + n] != 0
      if j == n
        b[n] = m[o + n]
        n += 1
      end
    end
  end
  if n == 0
    n = mdm_str(0, AT_MDM_CHAPTER)
    n = mdm_chr(n, 32)
    n = mdm_int(n, c + 1)
  end
  ret n
endfn

; how far: a thin line on a film's page; of the song that plays one to take hold of, with the times under it
fn mdm_far win:i64 i:i64
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  if mdm_ta(i) == 0
    mdm_line(mdm_tb(i), x, y, w)
    ret
  end
  ms = mdm_song_ms(win)
  at = mdm_song_at(win)
  mdm_seekbar(win, x, y + mdm_v(18), w, (at << 32) | ms)
  f0 = mdm_f(0)
  n = mdm_clock(0, at)
  mdm_say(f0, x, y + mdm_v(44), n, fit(w, mdm_dim(win)))
  n = mdm_clock(0, ms)
  mdm_say_r(f0, x + w, y + mdm_v(44), n, mdm_dim(win))
endfn
; a bar for the place: at << 32 | of, both in ms
fn mdm_seekbar win:i64 x:i64 y:i64 w:i64 v:i64
  at = v >> 32
  ms = imax(v & 0xffffffff, 1)
  q = clamp(w * at / ms, 0, w)
  on = 0
  if as_get(win, MDM_FOC) == 300
    on = 4
  end
  c = mdm_ink(win)
  rrect(x, y, w, 8, pk(4, c, 70))
  rrect(x, y, q, 8, pk(4, MDM_RED, 256))
  z = 20 + on
  rrect(x + q - z / 2, y + 4 - z / 2, z, z, pk(z / 2, c, 256))
  as_set(win, MDM_BARX, x)
  as_set(win, MDM_BARW, w)
  mdm_ctl(300, x, y - 14, w, 36)
  ux_slider((win << 12) | 300, x, y - 14, w, 36)
endfn
; how loud, 0 to 100
fn mdm_volbar win:i64 x:i64 y:i64 w:i64
  v = as_get(win, FLM_VOL)
  c = mdm_ink(win)
  z = mdm_v(28)
  g = 11
  if v == 0
    g = 36
  end
  ic(g, x, y + 4 - z / 2, z, c)
  x += z + mdm_v(12)
  w -= z + mdm_v(12)
  q = w * v / 100
  rrect(x, y, w, 8, pk(4, c, 70))
  rrect(x, y, q, 8, pk(4, c, 256))
  on = 0
  if as_get(win, MDM_FOC) == 301
    on = 6
  end
  rrect(x + q - 8 - on / 2, y - 4 - on / 2, 16 + on, 16 + on, pk(8 + on / 2, c, 256))
  as_set(win, MDM_VOLX, x)
  as_set(win, MDM_VOLW, w)
  mdm_ctl(301, x - 6, y - 14, w + 12, 36)
  ux_slider((win << 12) | 301, x - 6, y - 14, w + 12, 36)
endfn

; a round button with a picture: how 0 quiet, 1 lit, 2 the large one
fn mdm_round win:i64 id:i64 x:i64 y:i64 z:i64 gh:i64
  g = gh & 255
  how = gh >> 8
  mdm_ring(win, id, x, y, (z << 16) | z, z / 2)
  c = mdm_ink(win)
  if how == 2
    rrect(x, y, z, z, pk(z / 2, mdm_pale(win), 256))
    c = 0x1a0c10
  else
    rrect(x, y, z, z, pk(z / 2, mdm_plate(win), 235))
  end
  if how == 1
    c = MDM_RED
  end
  q = z * 46 / 100
  ic(g, x + (z - q) / 2, y + (z - q) / 2, q, c)
  mdm_ctl(id, x, y, z, z)
endfn
; the buttons of the song that plays
fn mdm_keys win:i64 i:i64
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  k = mdm_tb(i)
  s = mdm_v(68)
  b = mdm_v(96)
  g = mdm_v(14)
  cy = y + h / 2
  sy = cy - s / 2
  mdm_round(win, 70, x, sy, s, 65 | (as_get(win, MDM_SHUF) << 8))
  x += s + g
  mdm_round(win, 71, x, sy, s, 61)
  x += s + g
  p = 42
  if as_get(win, MDM_SST) == 1
    p = 41
  end
  mdm_round(win, 72, x, cy - b / 2, b, p | 512)
  x += b + g
  mdm_round(win, 73, x, sy, s, 62)
  x += s + g
  r = as_get(win, MDM_REP)
  p = 66
  if r == 2
    p = 67
  end
  mdm_round(win, 74, x, sy, s, p | (imin(r, 1) << 8))
  x += s + g
  p = 103
  how = 0
  if ml_far(k, MW_MARKS) & 1 != 0
    p = 70
    how = 1
  end
  mdm_round(win, 75, x, sy, s, p | (how << 8))
  x += s + g
  how = 0
  if as_get(win, MDM_SLEEP) != 0
    how = 1
  end
  mdm_round(win, 76, x, sy, s, 14 | (how << 8))
  x += s + g * 2
  left = el_get(i, EC_X) + w - x
  if left > mdm_v(120)
    mdm_volbar(win, x, cy - 4, imin(left, mdm_v(260)))
  end
endfn

; a folder to look in, or not
fn mdm_folder win:i64 i:i64
  x = el_get(i, EC_X)
  y = el_get(i, EC_Y)
  w = el_get(i, EC_W)
  h = el_get(i, EC_H)
  id = 200 + mdm_ta(i)
  d = mdm_tb(i)
  r = mdm_v(16)
  on = ml_chosen(d)
  mdm_ring(win, id, x, y, (w << 16) | h, r)
  c = mdm_ink(win)
  if on != 0
    rrect(x, y, w, h, pk(r, mdm_pale(win), 256))
    c = 0x23131a
  else
    rrect(x, y, w, h, pk(r, mdm_dim(win), 90))
    rrect(x + 1, y + 1, w - 2, h - 2, pk(r - 1, mdm_plate(win), 256))
  end
  f = mdm_f(1)
  z = mdm_v(28)
  g = 1
  if on != 0
    g = 52
  end
  ic(g, x + mdm_v(18), y + (h - z) / 2, z, c)
  b = static MDM_TX
  n = vfs_name(d, b)
  mdm_say(f, x + mdm_v(58), y + (h - mdm_lh(f)) / 2, n, fit(w - mdm_v(72), c))
  mdm_ctl(id, x, y, w, h)
endfn

; ---------------------------------------------------------------- the bar at the top, the line at the foot
fn mdm_bar win:i64 x:i64 y:i64 w:i64
  ink = mdm_ink(win)
  p = as_get(win, MDM_PAGE)
  ; a page of one thing belongs to the page it was opened from
  if p > MDM_P_SET
    p = mdm_root(win)
  end
  dk(F_SUB2, x + 84, y + 21, AT_MDM_NAME, ink)
  tx = x + 84 + dkw(F_SUB2, AT_MDM_NAME) + 28
  for i 0 5
    tw = dkw(F_BTN, AT_MDM_T0 + i) + 36
    if as_get(win, MDM_FOC) == 10 + i
      rrect(tx - 3, y + 11, tw + 6, 46, pk(23, MDM_RED, 256))
      rrect(tx, y + 14, tw, 40, pk(20, mdm_ground(win), 256))
    end
    c = ink
    if i == p
      rrect(tx, y + 14, tw, 40, pk(20, mdm_plate(win), 256))
    else
      c = mdm_dim(win)
    end
    dkc(F_BTN, tx, tw, y + 23, AT_MDM_T0 + i, c)
    mdm_ctl(10 + i, tx, y + 14, tw, 40)
    tx += tw + 6
  end
  rx = x + w - 28
  n = mdm_hour(0, mdm_now())
  mdm_say_r(F_BTN, rx, y + 23, n, ink)
  rx -= 104
  mdm_search(win, rx, y)
endfn
; the search at the right of the bar, ending at rx
fn mdm_search win:i64 rx:i64 y:i64
  w = 230
  x = rx - w
  n = as_get(win, MDM_QN)
  on = as_get(win, MDM_TYPE)
  if as_get(win, MDM_FOC) == 15
    on |= 2
  end
  if on != 0
    rrect(x - 3, y + 11, w + 6, 46, pk(23, MDM_RED, 256))
  end
  rrect(x, y + 14, w, 40, pk(20, mdm_plate(win), 256))
  ic(19, x + 14, y + 25, 18, mdm_dim(win))
  cur_area(x, y + 14, w, 40, CU_TEXT)
  q = static MDM_SE
  s = slice q 0 n
  if on & 1 != 0
    ln_draw(F_BODY, x + 42, y + 23, s, fit(w - 60, mdm_ink(win)))
  else
    if n == 0
      dk(F_BODY, x + 42, y + 23, AT_MDM_SEARCH, mdm_dim(win))
    else
      dtf(F_BODY, x + 42, y + 23, s, fit(w - 60, mdm_ink(win)))
    end
  end
  mdm_ctl(15, x, y + 14, w, 40)
endfn

; what a key does, at the foot: k the key (0 Enter 1 X 2 Esc 3 letters), i the word
fn mdm_hint win:i64 x:i64 k:i64 i:i64 -> i64
  f = mdm_f(0)
  ink = mdm_ink(win)
  y = mdm_foot_y()
  h = mdm_v(40)
  kk = AT_MDM_HK0 + k
  if k > 1
    ; the line of Shift + Enter stands between
    kk += 1
  end
  if k == 1
    if as_get(win, MDM_SST) != 0
      ; the space bar is for the song that plays
      kk = AT_MDM_HS1
    end
  end
  if as_get(win, MDM_PADS) > 0
    kk = AT_MDM_HP0 + k
  end
  w = imax(dkw(f, kk) + mdm_v(22), h)
  rrect(x, y, w, h, pk(h / 2, ink, 256))
  rrect(x + 2, y + 2, w - 4, h - 4, pk(h / 2 - 2, mdm_ground(win), 256))
  ty = y + (h - mdm_lh(f)) / 2
  dkc(f, x, w, ty, kk, ink)
  x += w + mdm_v(12)
  dk(f, x, ty, AT_MDM_H0 + i, ink)
  ret x + dkw(f, AT_MDM_H0 + i) + mdm_v(38)
endfn
fn mdm_foot win:i64
  p = as_get(win, MDM_PAGE)
  x = mdm_g(3) + mdm_v(72)
  ; what Enter does, and what X does: -1 nothing
  a = 4
  b = 0 - 1
  if p == MDM_P_HOME
    a = 0
    b = 1
  end
  if p == MDM_P_FILMS
    b = 0
  end
  if p == MDM_P_SHOWS
    b = 0
  end
  if p == MDM_P_MUSIC
    t = as_get(win, MDM_TAB)
    if t == 0
      b = 0
    end
    if t & 1 == 1
      a = 0
      b = 3
    end
    if t == 4
      a = 0
      b = 3
    end
  end
  if p == MDM_P_SET
    a = 2
  end
  if p == MDM_P_FILM
    a = 2
  end
  if p == MDM_P_SHOW
    a = 0
    b = 7
  end
  if p == MDM_P_SONGS
    a = 0
    b = 3
  end
  if p == MDM_P_NOW
    a = 2
    b = 3
  end
  if p != MDM_P_NOW
    ; on a button, not on something of the list
    foc = as_get(win, MDM_FOC)
    if foc < 100
      a = 2
      b = 0 - 1
    end
    if foc >= 200
      a = 2
      b = 0 - 1
    end
  end
  x = mdm_hint(win, x, 0, a)
  if b >= 0
    x = mdm_hint(win, x, 1, b)
  end
  if p != MDM_P_HOME
    x = mdm_hint(win, x, 2, 5)
  end
  if p < MDM_P_SET
    x = mdm_hint(win, x, 3, 6)
  end
  mdm_plays(win, x)
endfn
; at the right of the foot: the song that plays, or how the library is being read, or why something did not play
fn mdm_plays win:i64 left:i64
  f = mdm_f(0)
  rx = mdm_g(3) + mdm_g(5) - mdm_v(72)
  y = mdm_foot_y()
  h = mdm_v(44)
  ty = y + (h - mdm_lh(f)) / 2
  k = mdm_k(as_get(win, MDM_SINO) - 1)
  if k >= 0
    if as_get(win, MDM_PAGE) != MDM_P_NOW
      n = mdm_lib(0, ml_i(k, MI_TITLE))
      tw = imin(mdm_wide(f, n), imax(rx - left - mdm_v(190), mdm_v(120)))
      w = tw + mdm_v(112)
      x = rx - w
      mdm_ring(win, 16, x, y, (w << 16) | h, h / 2)
      rrect(x, y, w, h, pk(h / 2, mdm_plate(win), 256))
      z = mdm_v(26)
      g = 42
      if as_get(win, MDM_SST) == 1
        g = 41
      end
      mdm_say(f, x + mdm_v(20), ty, n, fit(tw + 2, mdm_ink(win)))
      mdm_ctl(16, x, y, w - h - mdm_v(8), h)
      bx = x + w - h - mdm_v(4)
      ic(g, bx + (h - z) / 2, y + (h - z) / 2, z, mdm_ink(win))
      mdm_ctl(17, bx, y, h, h)
      ret
    end
  end
  n = 0
  if as_get(win, MDM_ERR) != 0
    n = mdm_str(0, AT_MDM_NOPLAY)
  end
  if ml_get(ML_STATE) != 0
    n = mdm_str(0, AT_MDM_LOOKING)
  end
  if n > 0
    mdm_say_r(f, rx, ty, n, mdm_dim(win))
  end
endfn

; ---------------------------------------------------------------- a film that plays
fn mdm_watch win:i64 x:i64 y:i64 w:i64 h:i64
  rrect(x, y, w, h, pk(0, 0, 256))
  flm_draw(win, x, y, w, h)
  up = mdm_controls(win)
  m = mdm_v(72)
  if up == 0
    mdm_words(win, y + h - mdm_v(60))
    ret
  end
  ph = mdm_v(190)
  py = y + h - ph - mdm_v(36)
  mdm_words(win, py - mdm_v(20))
  px0 = x + m
  pw = w - m * 2
  rrect(px0, py, pw, ph, pk(mdm_v(32), 0x150b0f, 232))
  ; what it is, and when it ends
  k = mdm_k(as_get(win, FLM_INO) - 1)
  f = mdm_f(2)
  f0 = mdm_f(0)
  tx = px0 + mdm_v(36)
  tw = pw - mdm_v(72)
  ty = py + mdm_v(20)
  if k >= 0
    n = mdm_name(k)
    if ml_i(k, MI_KIND) == MLK_EPISODE
      n = mdm_chr(n, 44)
      n = mdm_chr(n, 32)
      b = static MDM_TX
      for i 0 n
        b[512 + i] = b[i]
      end
      q = mdm_title(k)
      for i 0 q
        b[512 + n + i] = b[i]
      end
      n += q
      for i 0 n
        b[i] = b[512 + i]
      end
    end
    mdm_say(f, tx, ty, n, fit(tw - mdm_v(300), 0xffffff))
  end
  at = as_get(win, FLM_POS)
  ms = as_get(win, FLM_MS)
  if ms > 0
    n = mdm_str(0, AT_MDM_ENDS)
    n = mdm_chr(n, 32)
    n = mdm_hour(n, mdm_now() + (ms - at) / 60000)
    mdm_say_r(f0, tx + tw, ty + (mdm_lh(f) - mdm_lh(f0)) / 2, n, 0xd8c8ce)
  end
  ; where it is
  by = ty + mdm_lh(f) + mdm_v(18)
  n = mdm_clock(0, at)
  c1 = mdm_v(92)
  mdm_say(f0, tx, by + 4 - mdm_lh(f0) / 2, n, fit(c1, 0xffffff))
  n = mdm_clock(0, ms)
  mdm_say_r(f0, tx + tw, by + 4 - mdm_lh(f0) / 2, n, 0xffffff)
  mdm_seekbar(win, tx + c1, by, tw - c1 * 2, (at << 32) | ms)
  mdm_film_marks(win, tx + c1, by, tw - c1 * 2, ms)
  mdm_film_keys(win, px0, by + mdm_v(28), pw)
  if as_get(win, MDM_NEXT) != 0
    mdm_up_next(win, px0 + pw, py - mdm_v(24))
  else
    if as_get(win, MDM_MENU) != 0
      mdm_quick(win, px0 + pw, py - mdm_v(20), y + mdm_v(40))
    end
  end
endfn
; where the chapters begin, on the bar
fn mdm_film_marks win:i64 x:i64 y:i64 w:i64 ms:i64
  n = as_get(win, MDM_CHN)
  m = static MTC
  if ms <= 0
    ret
  end
  for c 1 n
    at = m.u64[c * 8]
    if at < ms
      rrect(x + w * at / ms - 1, y - 2, 3, 12, pk(1, 0x150b0f, 200))
    end
  end
endfn
; are the controls on the screen: for four seconds after the last key or move, and while it rests
fn mdm_controls win:i64 -> i64
  if as_get(win, FLM_ST) != 1
    ret 1
  end
  if as_get(win, MDM_MENU) != 0
    ret 1
  end
  if gget(G_TICK) - as_get(win, MDM_SHOW) < 130
    ret 1
  end
  ret 0
endfn
fn mdm_film_keys win:i64 x:i64 y:i64 w:i64
  s = mdm_v(60)
  b = mdm_v(76)
  g = mdm_v(14)
  k = mdm_k(as_get(win, FLM_INO) - 1)
  ep = 0
  if k >= 0
    if ml_i(k, MI_KIND) == MLK_EPISODE
      ep = 1
    end
  end
  all = s * 2 + b + g * 2
  if ep != 0
    all += s * 2 + g * 2
  end
  cx = x + (w - all) / 2
  sy = y + (b - s) / 2
  if ep != 0
    mdm_round(win, 50, cx, sy, s, 61)
    cx += s + g
  end
  mdm_round(win, 51, cx, sy, s, 63)
  cx += s + g
  p = 42
  if as_get(win, FLM_ST) == 1
    p = 41
  end
  mdm_round(win, 52, cx, y, b, p | 512)
  cx += b + g
  mdm_round(win, 53, cx, sy, s, 64)
  cx += s + g
  if ep != 0
    mdm_round(win, 54, cx, sy, s, 62)
  end
  lx = x + mdm_v(36)
  mdm_round(win, 59, lx, sy, s, 85)
  mdm_volbar(win, lx + s + mdm_v(24), y + b / 2 - 4, mdm_v(230))
  rx = x + w - mdm_v(36) - s
  how = 0
  if as_get(win, MDM_MENU) != 0
    how = 1
  end
  mdm_round(win, 56, rx, sy, s, 69 | (how << 8))
  if as_get(win, MDM_SN) > 0
    mdm_round(win, 55, rx - s - g, sy, s, 68 | (as_get(win, MDM_SUBS) << 8))
  end
endfn
; the words spoken, ending at y
fn mdm_words win:i64 y:i64
  c = as_get(win, MDM_SC) - 1
  if c < 0
    ret
  end
  t = static SBT
  b = static MDM_TX
  at = sb_get(c, SB_TEXT)
  ln = sb_get(c, SB_LEN)
  f = mdm_f(3)
  lh = mdm_lh(f)
  ; the lines from the last one up
  e = ln
  while e > 0
    a = e
    while a > 0
      if t[at + a - 1] == 10
        break
      end
      a -= 1
    end
    n = imin(e - a, 240)
    for j 0 n
      b[j] = t[at + a + j]
    end
    if n > 0
      w = imin(mdm_wide(f, n), mdm_g(5) - mdm_v(160))
      x = mdm_g(3) + (mdm_g(5) - w) / 2
      y -= lh + 8
      rrect(x - 14, y, w + 28, lh + 8, pk(10, 0, 190))
      mdm_say(f, x, y + 4, n, fit(w + 4, 0xffffff))
    end
    e = a - 1
  end
endfn
; the next episode, when this one has ended: its corner at rx, by
fn mdm_up_next win:i64 rx:i64 by:i64
  k = mdm_k(as_get(win, FLM_INO) - 1)
  n = ml_next(k, 1)
  if n < 0
    ret
  end
  w = mdm_v(620)
  h = mdm_v(230)
  x = rx - w
  y = by - h
  rrect(x, y, w, h, pk(mdm_v(28), 0x150b0f, 240))
  ph = h - mdm_v(40)
  pw = ph * 2 / 3
  mdm_pic(win, n, x + mdm_v(20), y + mdm_v(20), (pw << 16) | ph, mdm_v(16))
  tx = x + pw + mdm_v(44)
  tw = x + w - tx - mdm_v(20)
  f0 = mdm_f(0)
  f = mdm_f(2)
  s = (as_get(win, MDM_NEXT) - gget(G_TICK)) / 30 + 1
  c = mdm_str(0, AT_MDM_NEXTIN)
  c = mdm_chr(c, 32)
  c = mdm_int(c, clamp(s, 1, 10))
  ty = y + mdm_v(26)
  mdm_say(f0, tx, ty, c, fit(tw, 0xd8c8ce))
  c = mdm_title(n)
  mdm_say(f, tx, ty + mdm_lh(f0) + 4, c, fit(tw, 0xffffff))
  bh = mdm_v(56)
  c = mdm_str(0, AT_MDM_PLAYNOW)
  bw = mdm_wide(f, c) + mdm_v(52)
  byy = y + h - bh - mdm_v(24)
  mdm_button(win, 57, (tx << 16) | byy, (bw << 16) | bh, 1, c)
  c = mdm_str(0, AT_MDM_STOP)
  mdm_button(win, 58, ((tx + bw + mdm_v(14)) << 16) | byy, ((mdm_wide(f, c) + mdm_v(52)) << 16) | bh, 0, c)
endfn
; the quick menu: its right edge at rx, its foot at by, no higher than top
fn mdm_quick win:i64 rx:i64 by:i64 top:i64
  rh = mdm_v(58)
  w = mdm_v(560)
  n = as_get(win, MDM_CHN)
  ms = as_get(win, FLM_POS)
  m = static MTC
  here = 0
  for c 0 n
    if m.u64[c * 8] <= ms
      here = c
    end
  end
  see = imin(n, 7)
  from = clamp(here - 2, 0, n - see)
  if as_get(win, MDM_BARN) != 0
    from = clamp(as_get(win, MDM_BARN) - 1, 0, n - see)
  end
  as_set(win, MDM_BARN, from + 1)
  h = rh * (3 + see) + mdm_v(36)
  if n > 0
    h += mdm_lh(mdm_f(0)) + mdm_v(18)
  end
  x = rx - w
  y = imax(by - h, top)
  rrect(x, y, w, h, pk(mdm_v(28), 0x150b0f, 242))
  x += mdm_v(18)
  w -= mdm_v(36)
  y += mdm_v(18)
  v = AT_MDM_NONEHERE
  if as_get(win, MDM_SN) > 0
    v = AT_MDM_OFF + as_get(win, MDM_SUBS)
  end
  mdm_choice(win, 80, x, y, w, v)
  y += rh
  mdm_choice(win, 81, x, y, w, mdm_sleep_word(win))
  y += rh
  mdm_choice(win, 82, x, y, w, 0)
  y += rh
  if n == 0
    ret
  end
  y += mdm_v(10)
  dk(mdm_f(0), x + mdm_v(18), y, AT_MDM_CHAPTERS, 0xd8c8ce)
  y += mdm_lh(mdm_f(0)) + mdm_v(8)
  for c 0 see
    mark = 0
    if from + c == here
      mark = 1
    end
    mdm_choice_at(win, 90 + c, x, y, w, m.u64[(from + c) * 8] | (mark << 40))
    y += rh
  end
endfn
fn mdm_sleep_word win:i64 -> i64
  s = as_get(win, MDM_SLEEP)
  if s == 0
    ret AT_MDM_OFF
  end
  if s == 1
    ret AT_MDM_ATEND
  end
  if s == 15
    ret AT_MDM_S15
  end
  if s == 30
    ret AT_MDM_S30
  end
  ret AT_MDM_S60
endfn
; a line of the quick menu, string v at the right
fn mdm_choice win:i64 id:i64 x:i64 y:i64 w:i64 v:i64
  h = mdm_v(52)
  f = mdm_f(1)
  n = 0
  if id == 80
    n = mdm_str(0, AT_MDM_QSUB)
  end
  if id == 81
    n = mdm_str(0, AT_MDM_QSLEEP)
  end
  if id == 82
    n = mdm_str(0, AT_MDM_FRESH)
  end
  mdm_choice_bed(win, id, x, y, w)
  ty = y + (h - mdm_lh(f)) / 2
  mdm_say(f, x + mdm_v(18), ty, n, fit(w, 0xffffff))
  if v != 0
    dkr(f, x + w - mdm_v(18), ty, v, 0xffc9cc)
  end
  mdm_ctl(id, x, y, w, h)
endfn
fn mdm_choice_bed win:i64 id:i64 x:i64 y:i64 w:i64
  h = mdm_v(52)
  if as_get(win, MDM_FOC) == id
    rrect(x, y, w, h, pk(mdm_v(16), 0xffffff, 256))
    rrect(x + 3, y + 3, w - 6, h - 6, pk(mdm_v(16) - 3, 0x3a262d, 256))
  end
endfn
; a chapter in it; v = when | playing now << 40
fn mdm_choice_at win:i64 id:i64 x:i64 y:i64 w:i64 v:i64
  h = mdm_v(52)
  f = mdm_f(1)
  ty = y + (h - mdm_lh(f)) / 2
  mdm_choice_bed(win, id, x, y, w)
  c = 0xffffff
  if v >> 40 != 0
    c = 0xff9a9e
  end
  n = mdm_chapter_name(as_get(win, MDM_BARN) - 1 + id - 90)
  mdm_say(f, x + mdm_v(18), ty, n, fit(w - mdm_v(130), c))
  n = mdm_clock(0, v & 0xffffffffff)
  mdm_say_r(f, x + w - mdm_v(18), ty, n, c)
  mdm_ctl(id, x, y, w, h)
endfn

; ---------------------------------------------------------------- everything
fn mdm_draw win:i64 x:i64 y:i64 w:i64 h:i64
  mdm_measure(x, y, w, h)
  n = mdm_cover_turn()
  p = as_get(win, MDM_PAGE)
  tip_page(p)
  if as_get(win, MDM_FOC) == 0
    mdm_first(win)
  end
  if p == MDM_P_WATCH
    mdm_watch(win, x, y, w, h)
    ret
  end
  how = 0
  if mdm_day(win) != 0
    how = 4 << 8
  end
  art(16, x, y, (w << 16) | h, how)
  mdm_lay(win)
  mdm_paint(win)
  if p == MDM_P_NOW
    if as_get(win, MDM_QUIET) != 0
      ret
    end
  end
  mdm_foot(win)
  mdm_bar(win, x, y, w)
endfn
