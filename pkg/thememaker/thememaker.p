; pkg/thememaker: six main colours for the whole of NeOS, how windows look, and themes as files. Every change is on the real desktop at
; once, on trial: the desktop works the other colours out, checks that words can be read and holds the trial while this window is in use
; (apps/themes.p). Kept with "Keep this look"; otherwise it goes back 20 seconds after the window is left.
; A theme is a text file in /home/neo/Themes, so NeOS Backup copies it with everything else. Every name starts with thm_ or THM_.
const THM_SEC 0       ; 0 Colours, 1 Windows, 2 My themes
const THM_PICK 1      ; which of the six
const THM_H 2         ; the chosen colour as hue 0..359, strength and brightness 0..100
const THM_S 3
const THM_V 4
const THM_WAIT 5      ; 1: the colour was moved and has not been tried yet; 50..52: one of the sliders of Windows
const THM_MSG 6
const THM_FOCUS 7     ; 1 the name, 2 the exact colour
const THM_NLEN 8
const THM_XLEN 9
const THM_CNT 10
const THM_TOP 11
const THM_ASKS 12     ; the theme that may be deleted, + 1
const THM_SX 13       ; where the sliders lie, and how wide
const THM_SW 14
const THM_SX2 15
const THM_SW2 16
const THM_NUM 17      ; the value of the slider of Windows that is moved
const THM_ROWS 18
const THM_SEEN 19     ; what the three folders looked like when they were last read
const THM_COL 20      ; the colour the sliders stand for, + 1
const THM_MAX 24
const THM_FILE 2048
static THM_NM 64
static THM_HX 16
; for each theme: its file, the folder it is in (0 Themes, 1 Downloads, 2 Desktop), then its main colour, window, words and bar
static THM_L 1216
static THM_LS 2048
static THM_B 4096

fn thm_l i:i64 k:i64 -> i64
  t = static THM_L
  ret t.u64[i * 6 + k]
endfn
fn thm_l_set i:i64 k:i64 v:i64
  t = static THM_L
  t.u64[i * 6 + k] = v
endfn

; ---------------------------------------------------------------- colours
; hue, strength and brightness to a colour
fn thm_rgb h:i64 s:i64 v:i64 -> i64
  top = v * 255 / 100
  low = top * (100 - s) / 100
  f = h % 60
  up = low + (top - low) * f / 60
  dn = top - (top - low) * f / 60
  k = h / 60
  if k == 0
    ret top << 16 | up << 8 | low
  end
  if k == 1
    ret dn << 16 | top << 8 | low
  end
  if k == 2
    ret low << 16 | top << 8 | up
  end
  if k == 3
    ret low << 16 | dn << 8 | top
  end
  if k == 4
    ret up << 16 | low << 8 | top
  end
  ret top << 16 | low << 8 | dn
endfn
; and back, into the window's cells. A grey keeps the hue the strip stands at
fn thm_hsv win:i64 c:i64
  r = (c >> 16) & 255
  g = (c >> 8) & 255
  b = c & 255
  hi = imax(r, imax(g, b))
  lo = imin(r, imin(g, b))
  d = hi - lo
  as_set(win, THM_V, (hi * 100 + 127) / 255)
  s = 0
  if hi > 0
    s = (d * 100 + hi / 2) / hi
  end
  as_set(win, THM_S, s)
  if d > 2
    h = 0
    if hi == r
      h = (g - b) * 60 / d
    else
      if hi == g
        h = 120 + (b - r) * 60 / d
      else
        h = 240 + (r - g) * 60 / d
      end
    end
    as_set(win, THM_H, (h + 360) % 360)
  end
  as_set(win, THM_COL, c + 1)
  thm_hex(win, c)
endfn
fn thm_hex win:i64 c:i64
  t = static THM_HX
  for i 0 6
    d = (c >> (20 - i * 4)) & 15
    if d > 9
      d += 39
    end
    t[i] = 48 + d
  end
  as_set(win, THM_XLEN, 6)
endfn

; main colour k as it is now, and whether it has one of its own
fn thm_now k:i64 -> i64
  if k == 0
    ret th_acc0()
  end
  if k == 1
    ret th_btn()
  end
  if k == 2
    ret lk_or(LK_BAR_TOP, th_card())
  end
  if k == 3
    ret th_card()
  end
  if k == 4
    ret th_ink()
  end
  if lk_or(LK_SCENE, 0) != 0
    ret lk_or(LK_SCENE_A, th_card())
  end
  ret mix(th_acc0(), th_card(), 190)
endfn
fn thm_has k:i64 -> i64
  v = 0
  if k == 1
    v = lk(LK_BUTTON)
  end
  if k == 2
    v = lk(LK_BAR_TOP)
  end
  if k == 3
    v = lk(LK_CARD)
  end
  if k == 4
    v = lk(LK_INK)
  end
  if k == 5
    v = lk_or(LK_SCENE, 0) - 1
  end
  if v < 0
    ret 0
  end
  ret 1
endfn

; what a change answered: 0, or the token in the way
fn thm_said win:i64 r:i64
  as_set(win, THM_MSG, 0)
  if r != 0
    as_set(win, THM_MSG, AT_THM_DIM)
    if r >= 1000
      as_set(win, THM_MSG, AT_THM_BAD)
    end
  end
endfn
fn thm_try win:i64 v:i64
  thm_said(win, tm_main(as_get(win, THM_PICK), v))
  lk_fresh()
endfn
; the sliders and the field to the chosen one of the six
fn thm_show win:i64
  thm_hsv(win, thm_now(as_get(win, THM_PICK)))
endfn

; the twelve ready colours: deep ones for what carries white words, pale ones for windows, bars and the background
fn thm_ready k:i64 i:i64 -> i64
  deep = 0
  if k < 2
    deep = 1
  end
  if k == 4
    deep = 1
  end
  if i == 10
    if deep != 0
      ret 0x4d545e
    end
    ret 0xf4f4f5
  end
  if i == 11
    if deep != 0
      ret 0x17171a
    end
    ret 0x17171a
  end
  h = i * 36 + 2
  if deep != 0
    ret thm_rgb(h, 78, 72)
  end
  ret thm_rgb(h, 16, 97)
endfn

; ---------------------------------------------------------------- the files
fn thm_dir k:i64 -> i64
  if k == 1
    ret evd_path(AT_THM_PDOWN)
  end
  if k == 2
    ret evd_path(AT_THM_PDESK)
  end
  ret evd_path(AT_THM_PDIR)
endfn
; does the name of file ino end in .theme? Its length without it, or 0
fn thm_is ino:i64 -> i64
  t = static EVDN
  b = static ATB
  if vfs_kind(ino) != VKIND_FILE
    ret 0
  end
  n = vfs_name(ino, t)
  m = atext(AT_THM_EXT)
  if n <= m
    ret 0
  end
  for i 0 m
    if t[n - m + i] != b[i]
      ret 0
    end
  end
  ret n - m
endfn
; the value of token k (a string) in the text b[0..n), or -1
fn thm_val b:buf n:i64 k:i64 -> i64
  a = static ATB
  m = atext(k)
  p = 0
  while p < n
    e = evd_eol(b, n, p)
    if p + m + 3 < e
      ok = 1
      for i 0 m
        if b[p + i] != a[i]
          ok = 0
          break
        end
      end
      if b[p + m] != 32
        ok = 0
      end
      if ok != 0
        q = p + m + 3
        z = e - q
        s = slice b q z
        v = lk_num(s)
        if v >= 0
          ret v
        end
        ret 0 - 1
      end
    end
    p = e + 1
  end
  ret 0 - 1
endfn
; a file, read for its four colours
fn thm_note i:i64 ino:i64 k:i64
  b = static THM_B
  n = evd_load(ino, b, THM_FILE)
  thm_l_set(i, 0, ino)
  thm_l_set(i, 1, k)
  acc = thm_val(b, n, AT_LK_T0 + LK_ACCENT)
  if acc < 0
    acc = 0xc43d4e
  end
  dark = thm_val(b, n, AT_LK_T0 + LK_DARK)
  card = thm_val(b, n, AT_LK_T0 + LK_CARD)
  ink = thm_val(b, n, AT_LK_T0 + LK_INK)
  if card < 0
    card = 0xf7f3f3
    if dark == 1
      card = 0x1b1a19
    end
  end
  if ink < 0
    ink = 0x241418
    if dark == 1
      ink = 0xf5f1ee
    end
  end
  bar = thm_val(b, n, AT_LK_T0 + LK_BAR_TOP)
  if bar < 0
    bar = mix(card, acc, 30)
  end
  thm_l_set(i, 2, acc)
  thm_l_set(i, 3, card)
  thm_l_set(i, 4, ink)
  thm_l_set(i, 5, bar)
endfn
fn thm_scan win:i64
  l = static THM_LS
  c = 0
  for k 0 3
    d = thm_dir(k)
    if d != 0
      n = vfs_list(d, l)
      for i 0 n
        if c < THM_MAX
          if thm_is(l.u64[i]) != 0
            thm_note(c, l.u64[i], k)
            c += 1
          end
        end
      end
    end
  end
  as_set(win, THM_CNT, c)
  as_set(win, THM_TOP, clamp(as_get(win, THM_TOP), 0, imax(c - 1, 0)))
endfn
; the name of theme i into EVDN: its length
fn thm_name i:i64 -> i64
  ret thm_is(thm_l(i, 0))
endfn

fn thm_save win:i64
  t = static THM_NM
  f = static EVDN
  b = static ATB
  n = as_get(win, THM_NLEN)
  while n > 0
    if t[n - 1] != 32
      break
    end
    n -= 1
  end
  if n == 0
    as_set(win, THM_MSG, AT_THM_NONAME)
    as_set(win, THM_FOCUS, 1)
    ret
  end
  as_set(win, THM_NLEN, n)
  d = evd_make(AT_THM_PDIR, AT_THM_PHOME, AT_THM_NDIR, VKIND_DIR)
  if d == 0
    as_set(win, THM_MSG, AT_THM_FULL)
    ret
  end
  m = atext(AT_THM_EXT)
  for i 0 m
    f[n + i] = b[i]
  end
  for i 0 n
    f[i] = t[i]
  end
  m += n
  s = slice f 0 m
  ino = vfs_find(d, s)
  if ino == 0
    ino = vfs_make(d, s, VKIND_FILE)
  end
  o = static THM_B
  s = slice t 0 n
  p = slice o 0 THM_FILE
  n = tm_text(s, p)
  as_set(win, THM_MSG, AT_THM_SAVED)
  ok = 0
  if n > 0
    ok = evd_save(ino, o, n)
  end
  if ok == 0
    as_set(win, THM_MSG, AT_THM_FULL)
  end
  thm_scan(win)
endfn
; theme file ino, tried on everything; its name stands in the field, so that Save keeps it among the themes here
fn thm_use win:i64 ino:i64
  b = static THM_B
  n = 0
  if afs_size(ino) <= THM_FILE
    n = evd_load(ino, b, THM_FILE)
  end
  s = slice b 0 n
  r = tm_open(s)
  lk_fresh()
  thm_said(win, r)
  if r == 0
    f = static EVDN
    t = static THM_NM
    m = 0
    k = thm_is(ino)
    for i 0 k
      if thm_letter(f[i]) != 0
        if m < 30
          t[m] = f[i]
          m += 1
        end
      end
    end
    as_set(win, THM_NLEN, m)
  end
  thm_show(win)
endfn
fn thm_export win:i64 i:i64
  ino = thm_l(i, 0)
  d = thm_dir(2)
  f = static EVDN
  n = vfs_name(ino, f)
  s = slice f 0 n
  if d == 0
    as_set(win, THM_MSG, AT_THM_FULL)
    ret
  end
  j = vfs_find(d, s)
  if j == 0
    j = vfs_make(d, s, VKIND_FILE)
  end
  b = static THM_B
  n = evd_load(ino, b, THM_FILE)
  as_set(win, THM_MSG, AT_THM_OUT)
  if evd_save(j, b, n) == 0
    as_set(win, THM_MSG, AT_THM_FULL)
  end
  thm_scan(win)
endfn
; what a theme's name, which is a file's name too, may be made of
fn thm_letter c:i64 -> i64
  if c == 32
    ret 1
  end
  if c == 45
    ret 1
  end
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  c = evd_lower(c)
  if c >= 97
    if c <= 122
      ret 1
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- the window
fn thm_init win:i64
  for k 0 24
    as_set(win, k, 0)
  end
  thm_show(win)
  thm_scan(win)
endfn

; a slider's line with a colour for every part of it: what = 0 the hues, 1 strength, 2 brightness. v: 0..1000
fn thm_strip win:i64 id:i64 x:i64 y:i64 w:i64 v:i64
  h = as_get(win, THM_H)
  s = as_get(win, THM_S)
  b = as_get(win, THM_V)
  for i 0 36
    x0 = x + w * i / 36
    x1 = x + w * (i + 1) / 36
    c = thm_rgb(i * 10, 80, 86)
    if id == 21
      c = thm_rgb(h, i * 100 / 35, imax(b, 30))
    end
    if id == 22
      c = thm_rgb(h, s, i * 100 / 35)
    end
    rrect(x0, y + 8, x1 - x0, 12, pk(0, c, 256))
  end
  kx = x + w * v / 1000
  rrect(kx - 10, y + 4, 20, 20, pk(10, th_ink(), 256))
  rrect(kx - 9, y + 5, 18, 18, pk(9, 0xffffff, 256))
  rrect(kx - 6, y + 8, 12, 12, pk(6, thm_rgb(h, s, b), 256))
  drag_area(id, x - 8, y, w + 16, 28)
endfn

fn thm_colours win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  pick = as_get(win, THM_PICK)
  lw = w - 330
  for k 0 6
    ry = y + 16 + k * 68
    on = 0
    if k == pick
      on = 1
    end
    row_bg(x + 8, ry, lw - 16, 62, on)
    rrect(x + 20, ry + 11, 40, 40, pk(10, th_edge(), 256))
    rrect(x + 21, ry + 12, 38, 38, pk(9, thm_now(k), 256))
    r = dk(F_BTN, x + 76, ry + 10, AT_THM_C0 + k, ink)
    r = dk(F_SMALL, x + 76, ry + 33, AT_THM_D0 + k, mut)
    if thm_has(k) == 0
      dkr(F_SMALL, x + lw - 24, ry + 12, AT_THM_AUTO, mut)
    end
    hit(10 + k, x + 8, ry, lw - 16, 62)
  end
  ; the chosen one
  px = x + lw
  rrect(px, y + 1, 1, h - 1, pk(0, th_line(), 256))
  px += 24
  pw = 330 - 48
  r = dk(F_ROWT, px, y + 18, AT_THM_C0 + pick, ink)
  as_set(win, THM_SX, px)
  as_set(win, THM_SW, pw)
  r = dk(F_SMALL, px, y + 58, AT_THM_HUE, mut)
  thm_strip(win, 20, px, y + 76, pw, as_get(win, THM_H) * 1000 / 359)
  r = dk(F_SMALL, px, y + 112, AT_THM_SAT, mut)
  thm_strip(win, 21, px, y + 130, pw, as_get(win, THM_S) * 10)
  r = dk(F_SMALL, px, y + 166, AT_THM_VAL, mut)
  thm_strip(win, 22, px, y + 184, pw, as_get(win, THM_V) * 10)
  r = dk(F_BTN, px, y + 232, AT_THM_HEX, ink)
  t = static THM_HX
  n = as_get(win, THM_XLEN)
  s = slice t 0 n
  f = 0
  if as_get(win, THM_FOCUS) == 2
    f = 1
  end
  tfield(px + pw - 120, y + 224, 120, s, f)
  hit(23, px + pw - 120, y + 224, 120, 36)
  r = dk(F_BTN, px, y + 276, AT_THM_READY, ink)
  step = pw / 6
  for i 0 12
    sx = px + (i % 6) * step
    sy = y + 306 + (i / 6) * 44
    rrect(sx, sy, 36, 36, pk(18, th_edge(), 256))
    rrect(sx + 1, sy + 1, 34, 34, pk(17, thm_ready(pick, i), 256))
    hit(30 + i, sx, sy, 36, 36)
  end
  if pick != 0
    if thm_has(pick) != 0
      btn(24, px, y + 410, pw, AT_THM_RESET)
    end
  end
endfn

; a small window with its title bar, in the look that button style st has
fn thm_sample x:i64 y:i64 w:i64 st:i64
  bar = wl_mix(th_card(), 1, lk_or(LK_FRONT, 35))
  rrect(x, y, w, 40, pk(8, bar, 256))
  gap = 40
  if st == WB_DOTS
    gap = 28
  end
  if st == WB_BEADS
    gap = 28
  end
  if st == WB_BEVEL
    gap = 30
  end
  cx = x + w / 2
  wb_draw(st << 8 | WB_MIN << 1 | 1, cx - gap, y + 20, bar)
  wb_draw(st << 8 | WB_MAX << 1 | 1, cx, y + 20, bar)
  wb_draw(st << 8 | WB_CLOSE << 1 | 1, cx + gap, y + 20, bar)
endfn

fn thm_windows win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 24
  bw = w - 48
  r = dk(F_BTN, bx, y + 18, AT_THM_FRONT, ink)
  r = dk(F_SMALL, bx, y + 40, AT_THM_FRONTD, mut)
  sx = bx + bw - 280
  as_set(win, THM_SX2, sx)
  as_set(win, THM_SW2, 280)
  slider(50, sx, y + 24, 280, thm_num(win, 50))
  drag_area(50, sx - 8, y + 20, 296, 28)
  r = dk(F_BTN, bx, y + 80, AT_THM_CORNER, ink)
  slider(51, sx, y + 78, 280, thm_num(win, 51))
  drag_area(51, sx - 8, y + 74, 296, 28)
  r = dk(F_BTN, bx, y + 120, AT_THM_SOLID, ink)
  slider(52, sx, y + 118, 280, thm_num(win, 52))
  drag_area(52, sx - 8, y + 114, 296, 28)
  r = dk(F_BTN, bx, y + 172, AT_THM_BTNS, ink)
  cw_ = (bw - 36) / 4
  now = clamp(lk_or(LK_WINBTN, 0), 0, WB_N - 1)
  for i 0 WB_N
    cx = bx + (i % 4) * (cw_ + 12)
    cy = y + 204 + (i / 4) * 98
    if i == now
      rrect(cx - 2, cy - 2, cw_ + 4, 92, pk(12, th_acc(), 256))
    end
    edged(cx, cy, cw_, 88, 10)
    thm_sample(cx + 8, cy + 8, cw_ - 16, i)
    dkc(F_SMALL, cx, cw_, cy + 58, AT_THM_B0 + i, ink)
    hit(60 + i, cx, cy, cw_, 88)
  end
endfn
; where slider id stands, 0 to 100: where it is being moved to, or the look's own
fn thm_num win:i64 id:i64 -> i64
  if as_get(win, THM_WAIT) == id
    ret as_get(win, THM_NUM)
  end
  if id == 50
    ret lk_or(LK_FRONT, 35)
  end
  if id == 51
    ret lk_or(LK_CORNER, 8) * 100 / 24
  end
  ret clamp((lk_or(LK_CARD_OPACITY, 246) - 120) * 100 / 136, 0, 100)
endfn

; a theme as a small desktop: a bar, a window in front with its words and its button
fn thm_tile i:i64 x:i64 y:i64 w:i64 h:i64
  acc = thm_l(i, 2)
  card = thm_l(i, 3)
  ink = thm_l(i, 4)
  rrect(x, y, w, h, pk(8, mix(acc, 0xffffff, 150), 256))
  rrect(x + 4, y + 4, w - 8, 8, pk(4, thm_l(i, 5), 256))
  rrect(x + 14, y + 18, w - 28, h - 24, pk(5, card, 256))
  rrect(x + 14, y + 18, w - 28, 10, pk(4, mix(card, acc, 120), 256))
  rrect(x + 20, y + 34, (w - 40) * 2 / 3, 3, pk(1, ink, 256))
  rrect(x + 20, y + 41, (w - 40) / 2, 3, pk(1, mix(ink, card, 100), 256))
  rrect(x + w - 44, y + h - 18, 24, 8, pk(3, acc, 256))
endfn

fn thm_themes win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 24
  bw = w - 48
  r = dk(F_BTN, bx, y + 18, AT_THM_SAVEH, ink)
  t = static THM_NM
  n = as_get(win, THM_NLEN)
  s = slice t 0 n
  f = 0
  if as_get(win, THM_FOCUS) == 1
    f = 1
  end
  tfield(bx, y + 46, bw - 120, s, f)
  if n + f == 0
    r = dk(F_BODY, bx + 12, y + 54, AT_THM_NAMEH, mut)
  end
  hit(90, bx, y + 46, bw - 120, 36)
  hot_set(1)
  btn(91, bx + bw - 108, y + 46, 108, AT_THM_SAVE)
  r = dk(F_BTN, bx, y + 106, AT_THM_LISTH, ink)
  r = dk(F_SMALL, bx, y + 128, AT_THM_LISTD, mut)
  c = as_get(win, THM_CNT)
  if c == 0
    r = dk(F_BODY, bx, y + 176, AT_THM_NONE, mut)
    ret
  end
  rows = imax((h - 168) / 76, 1)
  as_set(win, THM_ROWS, rows)
  top = clamp(as_get(win, THM_TOP), 0, imax(c - rows, 0))
  as_set(win, THM_TOP, top)
  if c > rows
    btnv(93, bx + bw - 84, y + 106, 38, 13)
    btnv(94, bx + bw - 38, y + 106, 38, 14)
  end
  nm = static EVDN
  for j 0 rows
    i = top + j
    if i < c
      ry = y + 160 + j * 76
      edged(bx, ry, bw, 68, 10)
      thm_tile(i, bx + 8, ry + 6, 84, 56)
      n = thm_name(i)
      s = slice nm 0 n
      k = thm_l(i, 1)
      ty = ry + 23
      if k != 0
        ty = ry + 13
        r = dk(F_SMALL, bx + 108, ry + 37, AT_THM_IN1 + k - 1, mut)
      end
      dtf(F_BTN, bx + 108, ty, s, fit(bw - 420, ink))
      if as_get(win, THM_ASKS) == i + 1
        r = dk(F_SMALL, bx + bw - 372, ry + 25, AT_THM_ASK, ink)
        hot_set(1)
        btn(5, bx + bw - 204, ry + 16, 92, AT_THM_YES)
        btn(6, bx + bw - 104, ry + 16, 92, AT_THM_NO)
      else
        btn(200 + i, bx + bw - 304, ry + 16, 92, AT_THM_USE)
        btn(230 + i, bx + bw - 204, ry + 16, 92, AT_THM_EXPORT)
        btn(260 + i, bx + bw - 104, ry + 16, 92, AT_THM_DELETE)
      end
    end
  end
endfn

fn thm_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  sec = as_get(win, THM_SEC)
  ty = y + 45
  bh = h - 45 - 60
  ; the colour the sliders stand for was changed somewhere else
  if as_get(win, THM_WAIT) == 0
    if as_get(win, THM_FOCUS) != 2
      if as_get(win, THM_COL) != thm_now(as_get(win, THM_PICK)) + 1
        thm_show(win)
      end
    end
  end
  for k 0 3
    on = 0
    if k == sec
      on = 1
    end
    ry = ty + 14 + k * 42
    row_bg(x + 12, ry, 156, 38, on)
    g = 99
    if k == 1
      g = 40
    end
    if k == 2
      g = 1
    end
    r = dk(F_BTN, x + 28, ry + 9, AT_THM_S0 + k, ink)
    hit(1 + k, x + 12, ry, 156, 38)
  end
  rrect(x + 180, ty, 1, bh, pk(0, th_line(), 256))
  if sec == 0
    thm_colours(win, x + 181, ty, w - 181, bh)
  end
  if sec == 1
    thm_windows(win, x + 181, ty, w - 181, bh)
  end
  if sec == 2
    thm_themes(win, x + 181, ty, w - 181, bh)
  end
  ; what every page has: back, the normal look, and keep
  fy = y + h - 60
  rrect(x + 1, fy, w - 2, 1, pk(0, th_line(), 256))
  btn(80, x + 16, fy + 12, 84, AT_THM_UNDO)
  if lk_can_undo() == 0
    ux_off(x + 16, fy + 12, 84, 36, T_W_UNDO)
  end
  btn(81, x + 108, fy + 12, 176, AT_THM_NORMAL)
  live = lk_trial()
  k = as_get(win, THM_MSG)
  if k == 0
    if live != 0
      k = AT_THM_LIVE
    end
  end
  if k != 0
    r = dk(F_SMALL, x + 300, fy + 21, k, th_muted())
  end
  if live != 0
    hot_set(1)
    btn(82, x + w - 156, fy + 12, 140, AT_THM_KEEP)
  end
endfn

; the held pointer on slider id
fn thm_drag win:i64 id:i64 ph:i64 x:i64
  if id >= 50
    as_set(win, THM_WAIT, id)
    as_set(win, THM_NUM, slider_val(as_get(win, THM_SX2), as_get(win, THM_SW2), x))
  else
    v = clamp((x - as_get(win, THM_SX)) * 1000 / as_get(win, THM_SW), 0, 1000)
    if id == 20
      as_set(win, THM_H, v * 359 / 1000)
      ; grey has no hue to show: the strip gives it some strength, and some light
      if as_get(win, THM_S) < 8
        as_set(win, THM_S, 40)
      end
      if as_get(win, THM_V) < 12
        as_set(win, THM_V, 40)
      end
    end
    if id == 21
      as_set(win, THM_S, v / 10)
    end
    if id == 22
      as_set(win, THM_V, v / 10)
    end
    as_set(win, THM_WAIT, 1)
    thm_hex(win, thm_rgb(as_get(win, THM_H), as_get(win, THM_S), as_get(win, THM_V)))
  end
  if ph != 2
    thm_apply(win)
  end
endfn
; what a slider was moved to, tried
fn thm_apply win:i64
  k = as_get(win, THM_WAIT)
  if k == 0
    ret
  end
  if k == 1
    thm_try(win, thm_rgb(as_get(win, THM_H), as_get(win, THM_S), as_get(win, THM_V)))
    as_set(win, THM_COL, thm_now(as_get(win, THM_PICK)) + 1)
  else
    v = as_get(win, THM_NUM)
    if k == 50
      pers_try(LK_FRONT, v)
    end
    if k == 51
      pers_try(LK_CORNER, v * 24 / 100)
    end
    if k == 52
      pers_try(LK_CARD_OPACITY, 120 + v * 136 / 100)
    end
    as_set(win, THM_MSG, 0)
    lk_fresh()
  end
  as_set(win, THM_WAIT, 0)
endfn

fn thm_click win:i64 hit:i64 x:i64 y:i64
  ph = hit >> 12
  if hit > 0
    if ph != 0
      thm_drag(win, hit & 4095, ph, x)
      ret
    end
  end
  as_set(win, THM_FOCUS, 0)
  if hit != 5
    ask = as_get(win, THM_ASKS)
    as_set(win, THM_ASKS, 0)
  end
  if hit <= 0
    ret
  end
  as_set(win, THM_MSG, 0)
  if hit <= 3
    as_set(win, THM_SEC, hit - 1)
    if hit == 3
      thm_scan(win)
    end
  end
  if hit == 5
    i = as_get(win, THM_ASKS) - 1
    as_set(win, THM_ASKS, 0)
    if i >= 0
      if i < as_get(win, THM_CNT)
        vfs_remove(thm_l(i, 0))
        thm_scan(win)
        as_set(win, THM_MSG, AT_THM_GONE)
      end
    end
  end
  if hit >= 10
    if hit < 16
      as_set(win, THM_PICK, hit - 10)
      thm_show(win)
    end
  end
  if hit == 23
    as_set(win, THM_FOCUS, 2)
  end
  if hit == 24
    thm_try(win, 0 - 1)
    thm_show(win)
  end
  if hit >= 30
    if hit < 42
      thm_try(win, thm_ready(as_get(win, THM_PICK), hit - 30))
      thm_show(win)
    end
  end
  if hit >= 60
    if hit < 60 + WB_N
      pers_try(LK_WINBTN, hit - 60)
      lk_fresh()
    end
  end
  if hit == 80
    k = AT_THM_NOUNDO
    if lk_undo() != 0
      k = AT_THM_BACK
    end
    as_set(win, THM_MSG, k)
    lk_fresh()
    thm_show(win)
  end
  if hit == 81
    thm_said(win, tm_normal())
    lk_fresh()
    thm_show(win)
  end
  if hit == 82
    if tm_keep() != 0
      as_set(win, THM_MSG, AT_THM_KEPT)
    end
  end
  if hit == 90
    as_set(win, THM_FOCUS, 1)
  end
  if hit == 91
    thm_save(win)
  end
  if hit == 93
    as_set(win, THM_TOP, imax(as_get(win, THM_TOP) - 1, 0))
  end
  if hit == 94
    as_set(win, THM_TOP, as_get(win, THM_TOP) + 1)
  end
  if hit >= 200
    i = (hit - 200) % 30
    if i < as_get(win, THM_CNT)
      if hit < 230
        thm_use(win, thm_l(i, 0))
      else
        if hit < 260
          thm_export(win, i)
        else
          as_set(win, THM_ASKS, i + 1)
        end
      end
    end
  end
endfn

fn thm_key win:i64 c:i64 mods:i64
  f = as_get(win, THM_FOCUS)
  if c == 27
    as_set(win, THM_FOCUS, 0)
    as_set(win, THM_ASKS, 0)
    thm_show(win)
    ret
  end
  if f == 1
    if c == 13
      as_set(win, THM_FOCUS, 0)
      thm_save(win)
      ret
    end
    t = static THM_NM
    if c >= 32
      if c < 127
        if thm_letter(c) == 0
          ret
        end
      end
    end
    n = ln_edit(t, as_get(win, THM_NLEN), 30, c)
    ; what was pasted may hold other letters
    m = 0
    for i 0 n
      if thm_letter(t[i]) != 0
        t[m] = t[i]
        m += 1
      end
    end
    as_set(win, THM_NLEN, m)
    ret
  end
  if f == 2
    t = static THM_HX
    n = as_get(win, THM_XLEN)
    if c != 13
      n = ln_edit(t, n, 7, c)
      as_set(win, THM_XLEN, n)
    end
    o = 0
    if n == 7
      if t[0] == 35
        o = 1
      end
    end
    if n - o == 6
      b = static EVDN
      b[0] = 35
      for i 0 6
        b[1 + i] = t[o + i]
      end
      s = slice b 0 7
      v = lk_num(s)
      if v >= 0
        thm_try(win, v)
      end
    end
    if c == 13
      as_set(win, THM_FOCUS, 0)
      thm_show(win)
    end
    ret
  end
  if c == 212
    as_set(win, THM_TOP, imax(as_get(win, THM_TOP) - 1, 0))
  end
  if c == 213
    as_set(win, THM_TOP, as_get(win, THM_TOP) + 1)
  end
  if c == 200
    thm_step(win, 0 - 1)
  end
  if c == 201
    thm_step(win, 1)
  end
  if as_get(win, THM_SEC) == 0
    k = as_get(win, THM_PICK)
    if c == 202
      k = imax(k - 1, 0)
    end
    if c == 203
      k = imin(k + 1, 5)
    end
    if k != as_get(win, THM_PICK)
      as_set(win, THM_PICK, k)
      thm_show(win)
    end
  end
endfn
; left and right turn the hue of the chosen colour
fn thm_step win:i64 d:i64
  if as_get(win, THM_SEC) == 0
    thm_drag(win, 20, 2, as_get(win, THM_SX) + as_get(win, THM_SW) * ((as_get(win, THM_H) + d * 6 + 360) % 360) / 359)
    thm_apply(win)
  end
endfn

fn thm_tick win:i64
  thm_apply(win)
  tm_hold()
endfn

; a theme file opened from Files: on everything at once, and its name ready to be saved here
fn thm_open win:i64 ino:i64
  as_set(win, THM_SEC, 2)
  thm_scan(win)
  if thm_is(ino) != 0
    thm_use(win, ino)
  else
    as_set(win, THM_MSG, AT_THM_BAD)
  end
endfn
