; the plant with its leaves, the board, one branch, the field to ask in and the list of folders
static MDA_SX 16      ; where the slider of the plant is: its left end, its width

; ---------------------------------------------------------------- the plant
; a place of the drawing (sixteenths) on the screen: o the left or top end of the plant there
fn mda_scr v:i64 from:i64 o:i64 sc:i64 -> i64
  ret o + (v - from * 16) * sc / 16384
endfn
fn mda_plant win:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = (wh & 65535) - 46
  sc = clamp(imin(w * 1024 / MDA_TW, h * 1024 / (MDA_TH + 20)), 200, 1400)
  nb = mda_g(1)
  n = mda_g(2)
  t = as_get(win, MDA_T)
  cut = (n * t + 99) / 100
  ; the branches that have a leaf by then; all of them when the line is at its end
  on = (1 << nb) - 1
  if t < 100
    on = 0
    for i 0 n
      if mda_i(i, 6) & 65535 < cut
        on = on | 1 << mda_i(i, 3)
      end
    end
    on = on & (1 << nb) - 1
  end
  ox = x + (w - MDA_TW * sc / 1024) / 2
  oy = y + (h - MDA_TH * sc / 1024) / 2
  sl = mda_big(win, sc, on)
  if sl > 0
    pix_draw(sl, ox, oy, pix_w(sl) << 16 | pix_h(sl), 0, 100)
  end
  show = as_get(win, MDA_SHOW)
  for i 0 n
    mda_is(i, 7, 0)
    if mda_i(i, 6) & 65535 < cut
      if mda_shown(i, show) != 0
        mda_leafat(win, i, ox, oy, sc)
      end
    end
  end
  for b 0 nb
    if on >> b & 1 != 0
      mda_tag(b, x, w, oy, sc)
    end
  end
  if nb == 0
    dkc(F_BODY, x, w, y + h / 3, AT_MDA_BARE, th_muted())
  end
  ; the line to drag back
  sy = y + h + 12
  a = dkw(F_SMALL, AT_MDA_OLD)
  b = dkw(F_SMALL, AT_MDA_NEW)
  dk(F_SMALL, x + 6, sy + 2, AT_MDA_OLD, th_muted())
  sw = w - a - b - 50
  g = dkw(F_SMALL, AT_MDA_GROW)
  if w > 820
    dkr(F_SMALL, x + w - 6, sy + 2, AT_MDA_GROW, th_muted())
    sw = sw - g - 24
  end
  s = static MDA_SX
  s.u64[0] = x + a + 22
  s.u64[1] = sw
  slider(22, x + a + 22, sy, sw, t)
  dk(F_SMALL, x + a + sw + 42, sy + 2, AT_MDA_NEW, th_ink())
  k = as_get(win, MDA_SEL)
  if k > 0
    if mda_i(k - 1, 7) != 0
      mda_bubble(k - 1, x, w)
    end
  end
endfn
; the picture of the plant for scale sc with the branches in on, drawn again when that or the light changed
fn mda_big win:i64 sc:i64 on:i64 -> i64
  w = MDA_TW * sc / 1024
  h = MDA_TH * sc / 1024
  key = (sc | on << 12 | mda_g(1) << 24 | mda_dark() << 30 | 1 << 31) ^ (mda_bg() << 32)
  sl = as_get(win, MDA_PIX)
  if sl > 0
    if as_get(win, MDA_PIXK) == key
      ret sl
    end
    if pix_w(sl) != w
      pix_free(sl)
      sl = 0
    end
  end
  if sl < 1
    sl = pix_new(win, w, h)
    as_set(win, MDA_PIX, sl)
    if sl < 1
      ret 0
    end
  end
  as_set(win, MDA_PIXK, key)
  mda_tree(sl, sc, mda_bg(), on)
  pix_touch(sl, 0, h)
  ret sl
endfn
fn mda_leafat win:i64 i:i64 ox:i64 oy:i64 sc:i64
  q = mda_spot(i, 0)
  if q == 0
    ret
  end
  x = mda_scr(q >> 32, MDA_OX, ox, sc)
  y = mda_scr(q & 0xffffffff, MDA_OY, oy, sc)
  k = mda_i(i, 0)
  if mda_i(i, 3) != MDA_NB
    p = mda_spot(i, 1)
    px = mda_scr(p >> 32, MDA_OX, ox, sc)
    py = mda_scr(p & 0xffffffff, MDA_OY, oy, sc)
    lx = imin(x, px)
    ly = imin(y, py)
    ic_at(lx, ly, 36, mda_two(0x8a7076, 0xc9b6bb))
    ic_l((px - lx) * 2 / 3, (py - ly) * 2 / 3, (x - lx) * 2 / 3, (y - ly) * 2 / 3)
  end
  mda_is(i, 7, x << 32 | y)
  r = clamp(13 * sc / 1024, 9, 15)
  if as_get(win, MDA_SEL) == i + 1
    rrect(x - r - 5, y - r - 5, r * 2 + 10, r * 2 + 10, pk(r + 5, th_acc(), 256))
  end
  col = mda_kindcol(k)
  if k == 2
    rrect(x - r, y - r, r * 2, r * 2, pk(r, mda_two(0xb87a12, col), 256))
    rrect(x - r + 4, y - r + 4, r * 2 - 8, r * 2 - 8, pk(r - 4, mda_bg(), 256))
  else
    rrect(x - r, y - r, r * 2, r * 2, pk(r, mda_two(0x5a3a42, 0xffffff), 256))
    rrect(x - r + 2, y - r + 2, r * 2 - 4, r * 2 - 4, pk(r - 2, col, 256))
    if k == 3
      ic(52, x - r + 3, y - r + 3, r * 2 - 6, 0x1f7a52)
    end
  end
  hit(MDA_H_LEAF + i, x - r - 3, y - r - 3, r * 2 + 6, r * 2 + 6)
endfn
; the name of branch b at its end
fn mda_tag b:i64 x:i64 w:i64 oy:i64 sc:i64
  p = mda_at(mda_slot(b), 1024)
  ox = x + (w - MDA_TW * sc / 1024) / 2
  px = mda_scr(p >> 32, MDA_OX, ox, sc)
  py = mda_scr(p & 0xffffffff, MDA_OY, oy, sc)
  mda_s0()
  mda_sf(mda_b(b, 0))
  n = mda_b(b, 1) + mda_b(b, 2) + mda_b(b, 3) + mda_b(b, 4)
  if n > MDA_LMAX
    mda_sc(32)
    mda_sc(43)
    mda_sn(n - MDA_LMAX)
  end
  tw = imin(mda_sw(F_BTN), 190)
  pw = tw + 32
  bx = clamp(px - pw / 2, x, x + w - pw)
  by = imax(py - 24 - 30 * sc / 1024, oy - 16)
  bg = 0xffffff
  if n == 0
    bg = mda_two(0xe3cfd0, 0xb5a8ab)
  end
  rrect(bx, by + 3, pw, 36, pk(18, 0x000000, 50))
  rrect(bx, by, pw, 36, pk(18, bg, 256))
  mda_sd(F_BTN, bx + 16, by + 7, fit(tw + 2, 0x2b1218))
  hit(60 + b, bx, by, pw, 36)
endfn
; what the chosen leaf is, and what can be done with it
fn mda_bubble i:i64 x:i64 w:i64
  q = mda_i(i, 7)
  lx = q >> 32
  ly = q & 0xffffffff
  bw = 290
  bx = clamp(lx - bw / 2, x, x + w - bw)
  by = ly + 22
  if by + 120 > gget(G_H) - 120
    by = ly - 142
  end
  mda_card(bx, by, bw, 118)
  mda_sign(i, bx + 16, by + 17)
  mda_words(i, bx + 42, by + 14, fit(bw - 58, th_ink()), F_BTN)
  mda_s0()
  mda_brname(mda_i(i, 3))
  mda_sd(F_SMALL, bx + 42, by + 38, fit(bw - 58, th_muted()))
  hit(47, bx, by, bw, 118)
  k = mda_i(i, 0)
  hot_set(1)
  if k == 2
    btn(46, bx + 16, by + 68, 130, AT_MDA_TICK)
  end
  if k == 3
    btn(46, bx + 16, by + 68, 130, AT_MDA_UNTICK)
  end
  if k == 1
    btn(45, bx + 16, by + 68, 130, AT_MDA_OPEN)
  end
  if k == 4
    btn(45, bx + 16, by + 68, 130, AT_MDA_OPEN)
  end
  btn(48, bx + bw - 16 - 120, by + 68, 120, AT_MDA_CLOSE)
endfn

; ---------------------------------------------------------------- the board: a column for each branch
fn mda_board win:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  nb = mda_g(1)
  cols = nb
  if mda_b(MDA_NB, 1) + mda_b(MDA_NB, 2) + mda_b(MDA_NB, 3) + mda_b(MDA_NB, 4) > 0
    cols += 1
  end
  fits = clamp(w / 250, 1, 6)
  fits = imin(fits, imax(cols, 1))
  cw = imin((w + 14) / fits - 14, 420)
  top = clamp(as_get(win, MDA_TOP), 0, imax(cols - fits, 0))
  as_set(win, MDA_TOP, top)
  for c 0 fits
    b = c + top
    if b < cols
      if b == nb
        b = MDA_NB
      end
      mda_column(win, b, x + c * (cw + 14), y, cw << 16 | h)
    end
  end
  if cols > fits
    ; more columns than fit: which ones show. The wheel goes through them
    tw = w * fits / cols
    rrect(x + (w - tw) * top / (cols - fits), y + h + 7, tw, 4, pk(2, th_muted(), 150))
  end
  if cols == 0
    dkc(F_BODY, x, w, y + h / 3, AT_MDA_BARE, th_muted())
  end
endfn
fn mda_column win:i64 b:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  mda_card(x, y, w, h)
  s = 8
  if b != MDA_NB
    s = mda_slot(b)
  end
  rrect(x + 16, y + 20, 18, 8, pk(4, mda_hue(s, 0), 256))
  mda_s0()
  mda_brname(b)
  mda_sd(F_BTN, x + 42, y + 13, fit(w - 60, th_ink()))
  hit(60 + b, x + 8, y + 6, w - 16, 36)
  yy = y + 48
  lim = y + h - 30
  n = mda_g(2)
  show = as_get(win, MDA_SHOW)
  left = 0
  ; what is to do comes first, then the notes and files, then what is done
  for pass 0 3
    for i 0 n
      if mda_i(i, 3) == b
        if mda_pass(mda_i(i, 0)) == pass
          if mda_shown(i, show) != 0
            if yy + 40 <= lim
              mda_row(i, x + 10, yy, w - 20)
              yy += 44
            else
              left += 1
            end
          end
        end
      end
    end
  end
  if left > 0
    mda_s0()
    mda_sc(43)
    mda_sn(left)
    mda_sc(32)
    mda_sk(AT_MDA_ANDMORE)
    mda_sd(F_SMALL, x + 20, y + h - 28, fit(w - 40, th_muted()))
  end
endfn
fn mda_pass k:i64 -> i64
  if k == 2
    ret 0
  end
  if k == 3
    ret 2
  end
  ret 1
endfn
; leaf i as a row: a task with its box, a note or a file that opens
fn mda_row i:i64 x:i64 y:i64 w:i64
  k = mda_i(i, 0)
  rrect(x, y, w, 40, pk(10, mda_two(0xf9ecec, 0x33222a), 256))
  col = th_ink()
  if k == 3
    col = th_muted()
  end
  if k == 1
    file_icon(x + 8, y + 8, 0)
    hit(MDA_H_OPEN + i, x, y, w, 40)
  end
  if k == 4
    file_icon(x + 8, y + 8, 0)
    hit(MDA_H_OPEN + i, x, y, w, 40)
  end
  if k == 2
    mda_tickbox(MDA_H_TASK + i, x + 10, y + 9, 0)
  end
  if k == 3
    mda_tickbox(MDA_H_TASK + i, x + 10, y + 9, 1)
  end
  mda_words(i, x + 42, y + 9, fit(w - 52, col), F_BODY)
endfn

; ---------------------------------------------------------------- one branch
fn mda_branch win:i64 x:i64 y:i64 wh:i64 m:i64
  w = wh >> 16
  h = wh & 65535
  top = y + 76
  b = as_get(win, MDA_BR)
  bw = dkw(F_BTN, AT_MDA_WHOLE) + 62
  col = mda_pillbox(x + m, top, bw << 16 | 40, 0)
  ic(85, x + m + 14, top + 11, 18, col)
  dk(F_BTN, x + m + 38, top + 9, AT_MDA_WHOLE, col)
  hit(40, x + m, top, bw, 40)
  mda_s0()
  mda_brname(b)
  tw = mda_sd(F_H1, x + m + bw + 20, top - 3, fit(w / 2, th_ink()))
  mda_s0()
  mda_sm(mda_b(b, 1), AT_MDA_NOTE1)
  mda_sc(44)
  mda_sc(32)
  mda_sm(mda_b(b, 2) + mda_b(b, 3), AT_MDA_TASK1)
  mda_sc(44)
  mda_sc(32)
  mda_sm(mda_b(b, 4), AT_MDA_FILE1)
  mda_sd(F_BODY, x + m + bw + 40 + tw, top + 12, fit(w / 3, th_muted()))
  cy = top + 60
  ch = h - 76 - 60 - 104
  iw = w - 2 * m - 36
  aw = iw * 27 / 100
  cw = iw * 30 / 100
  mw = iw - aw - cw
  mda_notes(win, b, x + m, cy, aw << 16 | ch)
  mda_tasklist(win, b, x + m + aw + 18, cy, mw << 16 | ch)
  mda_files(win, b, x + m + aw + mw + 36, cy, cw << 16 | ch)
endfn
; the note of branch b that shows, as a leaf number, or -1
fn mda_thenote win:i64 b:i64 -> i64
  want = as_get(win, MDA_NOTE)
  n = mda_g(2)
  f = 0 - 1
  k = 0
  for i 0 n
    if mda_i(i, 0) == 1
      if mda_i(i, 3) == b
        if k <= want
          f = i
        end
        k += 1
      end
    end
  end
  ret f
endfn
; the notes as paper: the one chosen with its words, the others under it
fn mda_notes win:i64 b:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  ink = 0x2b1218
  rrect(x, y + 3, w, h, pk(18, 0x000000, 26))
  rrect(x, y, w, h, pk(18, 0xfff6e0, 256))
  i = mda_thenote(win, b)
  btni(41, x + 16, y + h - 52, w - 32, 83 << 16 | AT_MDA_NNOTE)
  if i < 0
    dk(F_BODY, x + 24, y + 24, AT_MDA_NONOTE, 0x6b4a30)
    ret
  end
  mda_words(i, x + 24, y + 18, fit(w - 48, ink), F_BTN)
  hit(42, x + 10, y + 10, w - 20, 36)
  ; the other notes, by name
  ny = y + h - 62
  n = mda_g(2)
  k = 0
  for j 0 n
    if mda_i(j, 0) == 1
      if mda_i(j, 3) == b
        if j != i
          if ny > y + h / 2
            ny -= 32
            mda_words(j, x + 24, ny + 4, fit(w - 48, 0x6b4a30), F_BODY)
            hit(200 + k, x + 10, ny, w - 20, 30)
          end
        end
        k += 1
      end
    end
  end
  if k > 1
    rrect(x + 24, ny - 8, w - 48, 1, pk(0, 0xd9c8a8, 256))
  end
  t = static MDA_T0
  m = evd_load(mda_i(i, 1), t, 6000)
  s = slice t 0 m
  c = evd_wrap(s, m, F_BODY, w - 48)
  l = static EVDL
  yy = y + 52
  for j 0 c
    p = l.u64[j]
    e = imin(l.u64[j + 1], m) - p
    if e > 0
      if t[p + e - 1] == 10
        e -= 1
      end
    end
    ; its tasks stand in the list beside it
    pe = p + e
    is = mda_mark(t, pe, p)
    if yy + 24 < ny - 10
      if is == 0
        s = slice t p e
        dtf(F_BODY, x + 24, yy, s, fit(w - 40, ink))
        yy += 25
      end
    end
  end
endfn
fn mda_tasklist win:i64 b:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  mda_card(x, y, w, h)
  dk(F_BTN, x + 24, y + 18, AT_MDA_S2, th_ink())
  n = mda_g(2)
  all = mda_b(b, 2) + mda_b(b, 3)
  rows = imax((h - 50 - 68) / 46, 1)
  top = clamp(as_get(win, MDA_TOP), 0, imax(all - rows, 0))
  as_set(win, MDA_TOP, top)
  k = 0
  yy = y + 50
  for pass 2 4
    for i 0 n
      if mda_i(i, 0) == pass
        if mda_i(i, 3) == b
          if k >= top
            if k < top + rows
              mda_row(i, x + 16, yy, w - 32)
              yy += 46
            end
          end
          k += 1
        end
      end
    end
  end
  if all == 0
    dk(F_BODY, x + 24, yy + 4, AT_MDA_NOTASKS, th_muted())
  end
  if all > rows
    th = imax((h - 118) * rows / all, 24)
    rrect(x + w - 9, y + 50 + (h - 118 - th) * top / imax(all - rows, 1), 4, th, pk(2, th_muted(), 150))
  end
  f = static MDA_F
  on = 0
  if as_get(win, MDA_FOC) == 3
    on = 1
  end
  m = as_get(win, MDA_LEN + 3)
  s = slice f 384 m
  fy = y + h - 54
  tfield(x + 16, fy, w - 120, s, on)
  if m == 0
    dk(F_BODY, x + 32, fy + 8, AT_MDA_ADDTASK, th_muted())
  end
  hit(43, x + 16, fy, w - 120, 36)
  hot_set(1)
  btn(44, x + w - 92, fy, 76, AT_MDA_ADD)
endfn
fn mda_files win:i64 b:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  mda_card(x, y, w, h)
  dk(F_BTN, x + 24, y + 18, AT_MDA_S3, th_ink())
  n = mda_g(2)
  yy = y + 50
  left = 0
  for i 0 n
    if mda_i(i, 0) == 4
      if mda_i(i, 3) == b
        if yy + 42 < y + h - 90
          mda_row(i, x + 16, yy, w - 32)
          yy += 46
        else
          left += 1
        end
      end
    end
  end
  if yy == y + 50
    mda_para(AT_MDA_NOFILE, x + 24, yy + 2, w - 48, th_muted())
  end
  if left > 0
    mda_s0()
    mda_sc(43)
    mda_sn(left)
    mda_sc(32)
    mda_sk(AT_MDA_ANDMORE)
    mda_sd(F_SMALL, x + 24, yy + 4, fit(w - 48, th_muted()))
  end
  btn(38, x + 16, y + h - 52, w - 32, AT_MDA_OPENF)
endfn

; ---------------------------------------------------------------- the field to ask in, and the answer over it
fn mda_askbar win:i64 x:i64 y:i64 wh:i64 m:i64
  w = wh >> 16
  h = wh & 65535
  fw = imin(w - 2 * m, 1100)
  fx = x + (w - fw) / 2
  fy = y + h - 82
  if as_get(win, MDA_WAIT) != 0
    mda_answer(win, fx, fy, fw)
  else
    if as_get(win, MDA_ANS) != 0
      mda_answer(win, fx, fy, fw)
    end
  end
  mda_field(win, 23, fx, fy, fw << 16 | 58, 2 << 16)
  tile(app_glyph(A_VEGA), fx + 10, fy + 10, 38, app_purpose(A_VEGA))
  ta = dkw(F_BTN, AT_MDA_ASTASK) + 36
  mda_ftext(win, fx + 64, fy + 18, fw - 64 - 110 - ta, 2, AT_MDA_ASK)
  rrect(fx + fw - 102 - ta, fy + 9, ta, 40, pk(20, 0xf3e3e3, 256))
  dkc(F_BTN, fx + fw - 102 - ta, ta, fy + 18, AT_MDA_ASTASK, 0x2b1218)
  hit(25, fx + fw - 102 - ta, fy + 9, ta, 40)
  mda_pill(24, fx + fw - 94, fy + 9, 84 << 16 | 40, AT_MDA_ASKB, 1)
endfn
fn mda_answer win:i64 fx:i64 fy:i64 fw:i64
  n = as_get(win, MDA_ANS)
  if as_get(win, MDA_WAIT) != 0
    mda_card(fx, fy - 66, fw, 52)
    dk(F_BODY, fx + 24, fy - 52, AT_MDA_THINK, th_ink())
    k = gget(G_TICK) / 12 % 4
    for i 0 k
      rrect(fx + 32 + dkw(F_BODY, AT_MDA_THINK) + i * 10, fy - 41, 5, 5, pk(2, th_acc(), 256))
    end
    ret
  end
  a = static MDA_A
  s = slice a 0 n
  c = evd_wrap(s, n, F_BODY, fw - 48)
  show = imin(c, 9)
  ch = show * 24 + 84
  y = fy - 14 - ch
  mda_card(fx, y, fw, ch)
  l = static EVDL
  for j 0 show
    p = l.u64[j]
    e = imin(l.u64[j + 1], n) - p
    if e > 0
      if a[p + e - 1] == 10
        e -= 1
      end
    end
    s = slice a p e
    dtf(F_BODY, fx + 24, y + 18 + j * 24, s, fit(fw - 44, th_ink()))
  end
  hit(49, fx, y, fw, ch)
  hot_set(1)
  btn(26, fx + 20, y + ch - 52, 150, AT_MDA_KEEP)
  btn(27, fx + 182, y + ch - 52, 110, AT_MDA_CLOSE)
endfn

; ---------------------------------------------------------------- which folder?
fn mda_picker win:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  pw = 620
  ph = imin(h - 160, 680)
  px = x + (w - pw) / 2
  py = y + 84 + (h - 84 - ph) / 3
  mda_card(px, py, pw, ph)
  ink = th_ink()
  dk(F_SUB, px + 28, py + 20, AT_MDA_PICKT, ink)
  dk(F_SMALL, px + 28, py + 54, AT_MDA_PICKS, th_muted())
  d = as_get(win, MDA_PICK)
  b = static MDA_S
  n = vfs_path(d, b)
  s = slice b 0 n
  rrect(px + 20, py + 84, pw - 40, 40, pk(10, mda_two(0xf3e2e2, 0x35252b), 256))
  icon(1, px + 30, py + 92, 24, PU_AMBER)
  dtf(F_BODY, px + 64, py + 93, s, fit(pw - 100, ink))
  l = static MDA_L
  n = mda_subs(d)
  rows = (ph - 134 - 72) / 38
  top = clamp(as_get(win, MDA_PTOP), 0, imax(n - rows, 0))
  as_set(win, MDA_PTOP, top)
  for k 0 rows
    i = top + k
    if i < n
      mda_s0()
      mda_sf(l.u64[i])
      icon(1, px + 30, py + 141 + k * 38, 24, PU_AMBER)
      mda_sd(F_BODY, px + 64, py + 142 + k * 38, fit(pw - 110, ink))
      hit(140 + k, px + 20, py + 134 + k * 38, pw - 40, 36)
    end
  end
  if n == 0
    dk(F_BODY, px + 30, py + 142, AT_MDA_NOSUB, th_muted())
  end
  fy = py + ph - 54
  home = evd_path(AT_P_HOME)
  if d != home
    btn(12, px + 20, fy, 120, AT_MDA_UP)
  end
  btn(14, px + pw - 320, fy, 120, AT_MDA_CANCEL)
  if d != home
    hot_set(1)
    btn(13, px + pw - 188, fy, 168, AT_MDA_USE)
  end
endfn
; the folders in d into MDA_L, without hidden ones and the projects' own; how many
fn mda_subs d:i64 -> i64
  l = static MDA_L
  n = vfs_list(d, l)
  m = 0
  r = mda_root(0)
  nm = static MDA_N
  for k 0 n
    i = l.u64[k]
    if vget(i, V_KIND) == VKIND_DIR
      vfs_name(i, nm)
      if nm[0] != 46
        if i != r
          l.u64[m] = i
          m += 1
        end
      end
    end
  end
  ret m
endfn
