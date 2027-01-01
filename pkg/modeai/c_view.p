; the pages: home, a project as a plant or a board, one branch. What is drawn is laid out for the size of the screen it gets.
; numbers of the controls
const MDA_H_TASK 1200  ; the tick box of leaf i
const MDA_H_OPEN 1400  ; the row of leaf i
const MDA_H_LEAF 1000

; ---------------------------------------------------------------- pieces
fn mda_card x:i64 y:i64 w:i64 h:i64
  rrect(x, y + 3, w, h, pk(18, 0x000000, 26))
  rrect(x, y, w, h, pk(18, mda_eg(), 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(17, mda_cd(), 256))
endfn
; a round button: how 0 quiet, 1 the one to press, 2 the one that is chosen; wh = w << 16 | h
fn mda_pill id:i64 x:i64 y:i64 wh:i64 k:i64 how:i64
  w = wh >> 16
  h = wh & 65535
  col = mda_pillbox(x, y, wh, how)
  dkc(F_BTN, x, w, y + (h - 22) / 2, k, col)
  hit(id, x, y, w, h)
endfn
; its ground; returns the colour of what stands on it
fn mda_pillbox x:i64 y:i64 wh:i64 how:i64 -> i64
  w = wh >> 16
  h = wh & 65535
  r = h / 2
  if how == 1
    rrect(x, y, w, h, pk(r, th_acc(), 256))
    ret 0xffffff
  end
  if how == 2
    rrect(x, y, w, h, pk(r, 0xffffff, 256))
    ret 0x2b1218
  end
  rrect(x, y, w, h, pk(r, mda_eg(), 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(r - 1, mda_two(0xf0dada, 0x2d2226), 256))
  ret th_ink()
endfn
; the letters in field k
fn mda_ft k:i64 -> i64
  ret k * 128
endfn
; what is typed in field k, or the words kh while it is empty; the end shows when it is longer than w. fo = font << 24 | colour
fn mda_ftext win:i64 x:i64 y:i64 w:i64 k:i64 kh:i64
  ink = 0x2b1218
  f = static MDA_F
  n = as_get(win, MDA_LEN + k)
  on = 0
  if as_get(win, MDA_FOC) == k
    on = 1
  end
  if n == 0
    dk(F_BODY, x, y, kh, 0x7a5a62)
    if on != 0
      rrect(x - 3, y, 2, 21, pk(1, ink, 256))
    end
    ret
  end
  a = k * 128
  s = slice f a n
  tw = 0
  loop
    m = k * 128 + n - a
    s = slice f a m
    tw = dtw(F_BODY, s)
    if tw <= w
      break
    end
    a += 1
  end
  dt(F_BODY, x, y, s, ink)
  if on != 0
    rrect(x + tw + 2, y, 2, 21, pk(1, ink, 256))
  end
endfn
; a white field with round ends, h high
fn mda_field win:i64 id:i64 x:i64 y:i64 wh:i64 kk:i64
  w = wh >> 16
  h = wh & 65535
  k = kk >> 16
  rrect(x, y + 4, w, h, pk(h / 2, 0x000000, 40))
  if as_get(win, MDA_FOC) == k
    rrect(x - 2, y - 2, w + 4, h + 4, pk(h / 2 + 2, th_soft(), 256))
  else
    rrect(x - 1, y - 1, w + 2, h + 2, pk(h / 2 + 1, mda_eg(), 256))
  end
  rrect(x, y, w, h, pk(h / 2, 0xfffdfc, 256))
  cur_area(x, y, w, h, CU_TEXT)
  hit(id, x, y, w, h)
endfn
fn mda_tickbox id:i64 x:i64 y:i64 on:i64
  if on != 0
    rrect(x, y, 22, 22, pk(6, 0x23805a, 256))
    ic(52, x + 3, y + 3, 16, 0xffffff)
  else
    rrect(x, y, 22, 22, pk(6, th_muted(), 256))
    rrect(x + 2, y + 2, 18, 18, pk(5, mda_cd(), 256))
  end
  hit(id, x - 6, y - 6, 34, 34)
endfn
; the words of leaf i, cut at w
fn mda_words i:i64 x:i64 y:i64 wc:i64 f:i64
  t = static MDA_X
  n = mda_i(i, 5)
  a = i * 96
  s = slice t a n
  dtf(f, x, y, s, wc)
endfn
; the sign of what leaf i is, 18 pixels
fn mda_sign i:i64 x:i64 y:i64
  k = mda_i(i, 0)
  rrect(x, y, 18, 18, pk(9, 0x2b1218, 60))
  rrect(x + 1, y + 1, 16, 16, pk(8, mda_kindcol(k), 256))
  if k == 2
    rrect(x + 4, y + 4, 10, 10, pk(5, mda_cd(), 256))
  end
  if k == 3
    ic(52, x + 3, y + 3, 12, 0x1f7a52)
  end
endfn

; ---------------------------------------------------------------- the whole screen
fn mda_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if as_get(win, MDA_SIG) == 0
    mda_fresh(win)
  end
  rrect(x, y, w, h, pk(0, mda_bg(), 256))
  v = as_get(win, MDA_VIEW)
  m = 24
  if w >= 1600
    m = 40
  end
  mda_bar(win, x, y, w)
  wh = w << 16 | h
  if as_get(win, MDA_PICK) != 0
    mda_picker(win, x, y, wh)
  else
    if v == 0
      mda_home(win, x, y, wh, m)
    end
    if v == 1
      mda_project(win, x, y, wh, m)
    end
    if v == 2
      mda_project(win, x, y, wh, m)
    end
    if v == 3
      mda_branch(win, x, y, wh, m)
    end
    if v != 0
      mda_askbar(win, x, y, wh, m)
    end
  end
  k = as_get(win, MDA_MSG)
  if k != 0
    tw = dkw(F_BODY, k)
    ty = y + 68
    rrect(x + (w - tw) / 2 - 22, ty, tw + 44, 38, pk(19, 0x2b1218, 240))
    dk(F_BODY, x + (w - tw) / 2, ty + 8, k, 0xffffff)
  end
endfn

fn mda_bar win:i64 x:i64 y:i64 w:i64
  dk(F_SUB2, x + 84, y + 21, AT_MDA_NAME, th_ink())
  p = as_get(win, MDA_PROJ)
  v = as_get(win, MDA_VIEW)
  nw = 0
  if p != 0
    mda_s0()
    mda_sf(p)
    nw = imin(mda_sw(F_BTN), 220) + 44
  end
  tw = 96 + nw
  tx = x + (w - tw) / 2
  rrect(tx - 5, y + 9, tw + 10, 50, pk(25, mda_eg(), 256))
  rrect(tx - 4, y + 10, tw + 8, 48, pk(24, mda_two(0xecd4d4, 0x251c1f), 256))
  how = 0
  if v == 0
    rrect(tx, y + 14, 96, 40, pk(20, 0xffffff, 256))
    dkc(F_BTN, tx, 96, y + 23, AT_MDA_HOME, 0x2b1218)
  else
    dkc(F_BTN, tx, 96, y + 23, AT_MDA_HOME, th_ink())
  end
  hit(1, tx, y + 14, 96, 40)
  if p != 0
    col = th_ink()
    if v != 0
      rrect(tx + 96, y + 14, nw, 40, pk(20, 0xffffff, 256))
      col = 0x2b1218
    end
    mda_sd(F_BTN, tx + 118, y + 23, fit(nw - 36, col))
    hit(2, tx + 96, y + 14, nw, 40)
  end
  rx = x + w - 24
  bw = dkw(F_BTN, AT_MDA_LEAVE) + 40
  mda_pill(4, rx - bw, y + 15, bw << 16 | 38, AT_MDA_LEAVE, 0)
  if agx_have() != 0
    rx = rx - bw - 70
    toggle(3, rx, y + 21, mda_awake())
    if w >= 1100
      dkr(F_SMALL, rx - 12, y + 25, AT_MDA_AGENTS, th_ink())
    end
  end
endfn
; 1 while at least one helper is not paused
fn mda_awake -> i64
  n = agx_count()
  for i 0 n
    if agx_paused(i) == 0
      ret 1
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- home
fn mda_home win:i64 x:i64 y:i64 wh:i64 m:i64
  w = wh >> 16
  h = wh & 65535
  tall = 0
  if h >= 900
    tall = 1
  end
  cw = imin(w - 2 * m, 1500)
  cx = x + (w - cw) / 2
  ty = y + 84 + tall * 36
  f = F_H1
  if tall != 0
    f = F_WORD
  end
  dkc(f, x, w, ty, AT_MDA_TITLE, th_ink())
  fw = imin(cw, 1100)
  fh = 56 + tall * 16
  fy = ty + 60 + tall * 44
  fx = x + (w - fw) / 2
  mda_field(win, 10, fx, fy, fw << 16 | fh, 1 << 16)
  mda_ftext(win, fx + 30, fy + (fh - 22) / 2, fw - 220, 1, AT_MDA_SAY)
  mda_pill(5, fx + fw - 142, fy + 9, 132 << 16 | fh - 18, AT_MDA_PLANIT, 1)
  ; what it is to be: chosen by the words, or pressed
  ky = fy + fh + 18
  t = 0
  for k 0 4
    t += dkw(F_BTN, AT_MDA_K1 + k) + 72
  end
  kx = x + (w - t + 12) / 2
  kind = as_get(win, MDA_KIND)
  for k 0 4
    kw = dkw(F_BTN, AT_MDA_K1 + k) + 60
    how = 0
    if kind == k + 1
      how = 2
    end
    col = mda_pillbox(kx, ky, kw << 16 | 40, how)
    ic(mda_kic(k), kx + 16, ky + 11, 18, col)
    dk(F_BTN, kx + 42, ky + 9, AT_MDA_K1 + k, col)
    hit(6 + k, kx, ky, kw, 40)
    kx += kw + 12
  end
  gy = ky + 66 + tall * 24
  dk(F_SUB, cx, gy, AT_MDA_YOURS, th_ink())
  gy += 48
  mda_grid(win, cx, gy, cw << 16 | y + h - gy - 20, tall)
endfn
fn mda_kic k:i64 -> i64
  if k == 0
    ret 22
  end
  if k == 1
    ret 8
  end
  if k == 2
    ret 5
  end
  ret 4
endfn

; the projects as cards, and last the one that starts from a folder
fn mda_grid win:i64 x:i64 y:i64 wh:i64 tall:i64
  w = wh >> 16
  h = wh & 65535
  per = 3
  if w < 1000
    per = 2
  end
  gap = 22
  cw = (w - gap * (per - 1)) / per
  ch = 164 + tall * 56
  rows = imax((h + gap) / (ch + gap), 1)
  n = mda_g(0)
  all = (n + per) / per
  top = clamp(as_get(win, MDA_TOP), 0, imax(all - rows, 0))
  as_set(win, MDA_TOP, top)
  cells = rows * per
  for c 0 cells
    i = top * per + c
    bx = x + c % per * (cw + gap)
    by = y + c / per * (ch + gap)
    if i < n
      mda_pcard(win, i, bx, by, cw << 16 | ch)
    end
    if i == n
      mda_fcard(bx, by, cw << 16 | ch)
    end
  end
  if n == 0
    mda_para(AT_MDA_NONE, x + cw + gap + 10, y + ch / 2 - 22, imin(w - cw - gap - 20, 460), th_muted())
  end
  if all > rows
    ; where this is in the list
    th = imax(h * rows / all, 30)
    rrect(x + w + 8, y + (h - th) * top / imax(all - rows, 1), 5, th, pk(2, th_muted(), 150))
  end
endfn
fn mda_fcard x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  ; a dashed edge
  col = mda_two(0xb08f94, 0x8a7479)
  k = 0
  while k < w - 40
    rrect(x + 18 + k, y, 7, 2, pk(1, col, 256))
    rrect(x + 18 + k, y + h - 2, 7, 2, pk(1, col, 256))
    k += 13
  end
  k = 0
  while k < h - 40
    rrect(x, y + 18 + k, 2, 7, pk(1, col, 256))
    rrect(x + w - 2, y + 18 + k, 2, 7, pk(1, col, 256))
    k += 13
  end
  icon(1, x + w / 2 - 20, y + h / 2 - 54, 40, PU_AMBER)
  dkc(F_BTN, x, w, y + h / 2 - 4, AT_MDA_FOLDER, th_ink())
  dkc(F_SMALL, x, w, y + h / 2 + 22, AT_MDA_FOLDER2, th_muted())
  hit(11, x, y, w, h)
endfn
fn mda_pcard win:i64 i:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  mda_card(x, y, w, h)
  pw = w * 2 / 5
  sl = mda_small(win, i, pw - 14, h - 24)
  if sl > 0
    pix_draw(sl, x + 14, y + 12, pw - 14 << 16 | h - 24, 0, 100)
  end
  tx = x + pw + 14
  tw = w - pw - 30
  mda_s0()
  mda_sf(mda_p(i, 0))
  ; a long name in smaller letters
  f = F_ROWT
  if mda_sw(f) > tw
    f = F_BTN
  end
  mda_sd(f, tx, y + 16, fit(tw, th_ink()))
  n = mda_p(i, 7)
  if n > 0
    pl = static MDA_PL
    a = i * 128
    s = slice pl a n
    k = imin(evd_wrap(s, n, F_SMALL, tw), 2)
    l = static EVDL
    for j 0 k
      b = a + l.u64[j]
      e = imin(l.u64[j + 1], n) - l.u64[j]
      s = slice pl b e
      dtf(F_SMALL, tx, y + 48 + j * 20, s, fit(tw, th_muted()))
    end
  else
    mda_s0()
    mda_sm(mda_p(i, 2), AT_MDA_BR1)
    mda_sc(44)
    mda_sc(32)
    mda_sm(mda_p(i, 3) + mda_p(i, 4) + mda_p(i, 5) + mda_p(i, 6), AT_MDA_LEAF1)
    mda_sd(F_SMALL, tx, y + 48, fit(tw, th_muted()))
  end
  mda_s0()
  o = mda_p(i, 4)
  bg = mda_two(0xf0dede, 0x46363b)
  ink = th_ink()
  if o > 0
    mda_sm(o, AT_MDA_TODO1)
    bg = 0xfbe3a8
    ink = 0x40290a
  else
    if mda_p(i, 5) > 0
      mda_sk(AT_MDA_DONE)
      bg = 0xcfeedd
      ink = 0x123d2a
    else
      mda_sk(AT_MDA_NOTASK)
    end
  end
  sw = imin(mda_sw(F_SMALL) + 26, tw)
  rrect(tx, y + h - 46, sw, 30, pk(15, bg, 256))
  mda_sd(F_SMALL, tx + 13, y + h - 41, fit(sw - 20, ink))
  hit(100 + i, x, y, w, h)
endfn
; the small plant of project i, drawn again when something in it changed
fn mda_small win:i64 i:i64 w:i64 h:i64 -> i64
  sl = mda_p(i, 8)
  key = (as_get(win, MDA_SIG) * 4 + mda_dark() * 2 + 1) ^ (mda_cd() << 20) ^ mda_p(i, 0)
  if sl > 0
    if mda_p(i, 9) == key
      if pix_w(sl) == w
        if pix_h(sl) == h
          ret sl
        end
      end
    end
    pix_free(sl)
    mda_ps(i, 8, 0)
  end
  sl = pix_new(win, w, h)
  mda_ps(i, 8, sl)
  if sl < 1
    ret 0
  end
  mda_ps(i, 9, key)
  mda_read(mda_p(i, 0))
  sc = imin(w * 1024 / MDA_TW, h * 1024 / MDA_TH)
  mda_tree(sl, sc, mda_cd(), 255)
  n = mda_g(2)
  for j 0 n
    q = mda_spot(j, 0)
    if q != 0
      mda_dot(mda_px(q >> 32, 0), mda_px(q & 0xffffffff, 1), 40, mda_dotcol(mda_i(j, 0)))
    end
  end
  pix_touch(sl, 0, h)
  ret sl
endfn
fn mda_dotcol k:i64 -> i64
  if k == 3
    ret mda_two(0x3f9a72, 0xffffff)
  end
  ret mda_kindcol(k)
endfn
; give back the pictures of the plants
fn mda_nopix win:i64
  for i 0 MDA_NP
    sl = mda_p(i, 8)
    if sl > 0
      pix_free(sl)
    end
    mda_ps(i, 8, 0)
  end
  sl = as_get(win, MDA_PIX)
  if sl > 0
    pix_free(sl)
  end
  as_set(win, MDA_PIX, 0)
endfn

; ---------------------------------------------------------------- a project
fn mda_project win:i64 x:i64 y:i64 wh:i64 m:i64
  w = wh >> 16
  h = wh & 65535
  lw = 224
  rw = 296
  if w >= 1600
    lw = 310
    rw = 440
  end
  top = y + 76
  ph = h - 76 - 104
  mda_left(win, x + m, top, lw << 16 | ph)
  mda_right(win, x + w - m - rw, top, rw << 16 | ph)
  cx = x + m + lw + 18
  cw = w - 2 * m - lw - rw - 36
  mda_s0()
  mda_sf(as_get(win, MDA_PROJ))
  mda_sd(F_H1, cx + 4, top, fit(cw - 210, th_ink()))
  segs(20, cx + cw - 196, top + 4, 2 << 32 | 98, AT_MDA_PLANT << 8 | as_get(win, MDA_VIEW) - 1)
  if as_get(win, MDA_VIEW) == 2
    mda_board(win, cx, top + 60, cw << 16 | ph - 60)
  else
    mda_plant(win, cx, top + 52, cw << 16 | ph - 52)
  end
endfn

; what shows, the branches, and the folder itself
fn mda_left win:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  mda_card(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  dk(F_BTN, x + 20, y + 16, AT_MDA_SHOW, ink)
  yy = y + 44
  for k 0 4
    if as_get(win, MDA_SHOW) == k
      rrect(x + 12, yy, w - 24, 36, pk(10, mda_two(0xf0d6d7, 0x57434a), 256))
    end
    col = ink
    if k == 1
      col = mda_kindcol(1)
    end
    if k == 2
      col = mda_kindcol(2)
    end
    if k == 3
      col = mda_kindcol(4)
    end
    rrect(x + 24, yy + 12, 12, 12, pk(6, col, 256))
    dk(F_BODY, x + 48, yy + 7, AT_MDA_S0 + k, ink)
    mda_s0()
    mda_sn(mda_count(k))
    tw = mda_sw(F_SMALL)
    mda_sd(F_SMALL, x + w - 24 - tw, yy + 9, fit(80, mut))
    hit(30 + k, x + 12, yy, w - 24, 36)
    yy += 38
  end
  yy += 14
  dk(F_BTN, x + 20, yy, AT_MDA_BRANCH, ink)
  yy += 28
  nb = mda_g(1)
  lim = y + h - 120
  for b 0 nb
    if yy + 34 < lim
      rrect(x + 22, yy + 14, 18, 8, pk(4, mda_hue(mda_slot(b), 0), 256))
      mda_s0()
      mda_sf(mda_b(b, 0))
      mda_sd(F_BODY, x + 48, yy + 7, fit(w - 104, ink))
      mda_s0()
      mda_sn(mda_b(b, 1) + mda_b(b, 2) + mda_b(b, 3) + mda_b(b, 4))
      tw = mda_sw(F_SMALL)
      mda_sd(F_SMALL, x + w - 24 - tw, yy + 9, fit(80, mut))
      hit(60 + b, x + 12, yy, w - 24, 34)
      yy += 34
    end
  end
  if mda_g(3) > 0
    mda_s0()
    mda_sm(mda_g(3), AT_MDA_MORE1)
    mda_sd(F_SMALL, x + 24, yy + 4, fit(w - 40, mut))
  end
  yy = y + h - 104
  if as_get(win, MDA_FOC) == 4
    tfw = w - 32 - 66
    f = static MDA_F
    n = as_get(win, MDA_LEN + 4)
    s = slice f 512 n
    tfield(x + 16, yy, tfw, s, 1)
    hit(36, x + 16, yy, tfw, 36)
    hot_set(1)
    btn(37, x + w - 76, yy, 60, AT_MDA_ADD)
  else
    if nb < MDA_NB
      btni(35, x + 16, yy, w - 32, 83 << 16 | AT_MDA_NEWBR)
    end
  end
  yy += 48
  i = mda_which(as_get(win, MDA_PROJ))
  linked = 0
  if i >= 0
    linked = mda_p(i, 1)
  end
  if linked != 0
    btn(39, x + 16, yy, w - 32, AT_MDA_OFF)
  else
    btn(38, x + 16, yy, w - 32, AT_MDA_OPENF)
  end
endfn
; leaves of the kind k shows: 0 all, 1 notes, 2 tasks, 3 files
fn mda_count k:i64 -> i64
  t = 0
  n = mda_g(2)
  for i 0 n
    t += mda_shown(i, k)
  end
  ret t
endfn
fn mda_shown i:i64 k:i64 -> i64
  a = mda_i(i, 0)
  if k == 0
    ret 1
  end
  if k == 1
    if a == 1
      ret 1
    end
  end
  if k == 2
    if a == 2
      ret 1
    end
    if a == 3
      ret 1
    end
  end
  if k == 3
    if a == 4
      ret 1
    end
  end
  ret 0
endfn

; a helper's question, what to do next, and the helpers
fn mda_right win:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  if agx_have() != 0
    a = agx_pending()
    if a != 0
      k = mda_question(a - 2, x, y, w)
      y += k
      h -= k
    end
  end
  mda_card(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  dk(F_BTN, x + 20, y + 16, AT_MDA_NEXT, ink)
  hh = 90
  if agx_have() != 0
    hh = 40 + 5 * 42
  end
  yy = y + 46
  lim = y + h - hh - 20
  n = mda_g(2)
  some = 0
  for i 0 n
    if mda_i(i, 0) == 2
      if yy + 50 <= lim
        if some != 0
          sep(x + 20, yy - 1, w - 40)
        end
        mda_tickbox(MDA_H_TASK + i, x + 20, yy + 14, 0)
        mda_words(i, x + 54, yy + 4, fit(w - 74, ink), F_BODY)
        mda_s0()
        mda_brname(mda_i(i, 3))
        mda_sd(F_SMALL, x + 54, yy + 26, fit(w - 74, mut))
        yy += 52
      end
      some = 1
    end
  end
  if some == 0
    mda_para(AT_MDA_NEXT0, x + 20, yy, w - 40, mut)
  end
  yy = y + h - hh
  dk(F_BTN, x + 20, yy, AT_MDA_HELP, ink)
  yy += 28
  if agx_have() == 0
    mda_para(AT_MDA_HELP0, x + 20, yy, w - 40, mut)
    ret
  end
  for i 0 5
    agent_sprite(i, agent_mood(i), x + 14, yy - 4)
    nm = static MDA_N
    m = agx_name(i, nm)
    s = slice nm 0 m
    dt(F_BODY, x + 68, yy + 9, s, ink)
    st = agx_state(i)
    k = AT_AG_ASLEEP
    if st == 2
      k = AT_AG_AWAKE
    end
    if st == 4
      k = AT_AG_ASKING
    end
    if agx_paused(i) != 0
      k = AT_MDA_PAUSED
    end
    dkr(F_SMALL, x + w - 20, yy + 11, k, mut)
    yy += 42
  end
endfn
fn mda_brname b:i64
  if b == MDA_NB
    mda_sk(AT_MDA_LOOSE)
  else
    mda_sf(mda_b(b, 0))
  end
endfn
; string k in lines no wider than w; returns their height
fn mda_para k:i64 x:i64 y:i64 w:i64 col:i64 -> i64
  t = static MDA_S
  a = static ATB
  n = atext(k)
  for i 0 n
    t[i] = a[i]
  end
  s = slice t 0 n
  m = evd_wrap(s, n, F_SMALL, w)
  l = static EVDL
  for j 0 m
    b = l.u64[j]
    e = imin(l.u64[j + 1], n) - b
    s = slice t b e
    dtf(F_SMALL, x, y + j * 21, s, fit(w, col))
  end
  ret m * 21
endfn
; what helper a wants to do, with its two buttons. Returns its height
fn mda_question a:i64 x:i64 y:i64 w:i64 -> i64
  rrect(x, y, w, 128, pk(18, th_acc(), 256))
  rrect(x + 2, y + 2, w - 4, 124, pk(16, mda_cd(), 256))
  a = clamp(a, 0, 4)
  agent_sprite(a, 2, x + 12, y + 10)
  mda_s0()
  nm = static MDA_N
  m = agx_name(a, nm)
  s = slice nm 0 m
  mda_sb(s)
  mda_sc(32)
  mda_sk(AT_HV_WANTS)
  mda_sd(F_BTN, x + 68, y + 14, fit(w - 82, th_ink()))
  t = agx_pend_tool()
  if t >= 1
    if t <= 20
      dk(F_SMALL, x + 68, y + 38, AT_HV_W1 + t - 1, th_muted())
    end
  end
  half = (w - 44) / 2
  btn(29, x + 16, y + 76, half, AT_AG_DENY)
  hot_set(1)
  btn(28, x + 28 + half, y + 76, half, AT_AG_ALLOW)
  ret 142
endfn
