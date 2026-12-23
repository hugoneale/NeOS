; welcome.p: the first-time setup and the sign-in screen. Compact P-Type (lowered by `p op`).
; Five layers, back to front: the lava; a shade over it, so nothing in front has to compete with it; the shadow of the card; the card
; of dark glass; and a light sheet on it with everything that is read or typed. All text stands on a sheet, on dark glass or on the
; shade, never on the lava itself (docs/DESIGN.md, sections 6 and 9; measured by tests/test_contrast.py).
const WS_BACK 74
const WS_RESTART 75
const WS_OFF 76
const WS_W 940
const WS_H 560
const WS_SIDE 292
static WST 32

; ---------------------------------------------------------------- pieces
fn ws_t f:i64 x:i64 y:i64 k:i64 col:i64
  r = utx(f, fasc(f), x, y, k, col)
endfn

; dark glass with light from above and a bright edge at the top
fn ws_glass x:i64 y:i64 w:i64 h:i64 r:i64 a:i64
  fb = static FB
  material(0x2b0d17, a, 3, 2, r)
  fx_rect(x, y, w, h, r)
  glass(fb, x, y, w, h)
  veil(x, y, w, h, r, 26 << 40 | 0xffffff)
endfn

; the light sheet
fn ws_sheet x:i64 y:i64 w:i64 h:i64 r:i64
  raise(x, y, w, h, r, 1)
  if th_dark() != 0
    rrect(x, y, w, h, pk(r, 0x21131a, 252))
    veil(x, y, w, h, r, 14 << 40 | 0xffffff)
  else
    rrect(x, y, w, h, pk(r, 0xfffdfd, 252))
    veil(x, y, w, h, r, 26 << 24 | 0xc98a96)
  end
endfn

; the one button that goes on: filled, lit from above, with its own shadow. hot 0: the other kind, white with an edge
fn ws_btn id:i64 x:i64 y:i64 w:i64 k:i64 hot:i64
  raise(x, y, w, 46, 12, 1)
  tw = utw(F_BTN, k)
  if hot == 0
    edged(x, y, w, 46, 12)
    ws_t(F_BTN, x + (w - tw) / 2, y + 13, k, th_ink())
  else
    rrect(x, y, w, 46, pk(12, th_acc(), 256))
    veil(x, y, w, 46, 12, 38 << 24 | 0x000000)
    rrect(x + 10, y + 1, w - 20, 1, pk(0, 0xffffff, 90))
    ws_t(F_BTN, x + (w - tw) / 2, y + 13, k, 0xffffff)
  end
  ux_hit(id, x, y, w, 46)
endfn

; a text field, always the one that is typed in: a clear edge, a slight hollow at the top, a picture of what belongs in it
fn ws_field x:i64 y:i64 w:i64 g:i64
  rrect(x - 2, y - 2, w + 4, 56, pk(14, th_acc_text(), 90))
  rrect(x, y, w, 52, pk(12, th_acc_text(), 256))
  rrect(x + 2, y + 2, w - 4, 48, pk(10, th_field(), 256))
  veil(x + 2, y + 2, w - 4, 12, 0, 16 << 40 | 0x30121a)
  ic(g, x + 16, y + 16, 20, th_muted())
  cur_area(x, y, w, 52, CU_TEXT)
endfn
fn ws_caret x:i64 y:i64
  rrect(x, y + 14, 2, 24, pk(0, th_ink(), 256))
endfn
; the typed password as dots, or the hint
fn ws_dots x:i64 y:i64 w:i64
  n = gget(G_PWLEN)
  if n == 0
    ws_caret(x + 50, y)
    ws_t(F_BODY, x + 58, y + 16, T_WS_PWHOLD, th_muted())
    ret
  end
  n = imin(n, (w - 80) / 18)
  for i 0 n
    rrect(x + 50 + i * 18, y + 21, 10, 10, pk(5, th_ink(), 256))
  end
  ws_caret(x + 52 + n * 18, y)
endfn

; one row of a question: kind 0 chooses one of several, kind 1 switches on and off
fn ws_row i:i64 x:i64 y:i64 w:i64 kt:i64 on:i64
  kind = kt >> 32
  kd = (kt >> 16) & 0xffff
  k = kt & 0xffff
  raise(x, y, w, 68, 12, 1)
  tx = x + 20
  if kind == 0
    if on != 0
      rrect(x - 1, y - 1, w + 2, 70, pk(13, th_acc_text(), 256))
      rrect(x + 1, y + 1, w - 2, 66, pk(11, mix(th_field(), th_acc_text(), 20), 256))
    else
      edged(x, y, w, 68, 12)
    end
    rrect(x + 18, y + 23, 22, 22, pk(11, th_outline(), 256))
    if on != 0
      rrect(x + 18, y + 23, 22, 22, pk(11, th_acc_text(), 256))
      rrect(x + 25, y + 30, 8, 8, pk(4, th_field(), 256))
    else
      rrect(x + 20, y + 25, 18, 18, pk(9, th_field(), 256))
    end
    tx = x + 56
  else
    edged(x, y, w, 68, 12)
    col = th_outline()
    kx = x + w - 62
    if on != 0
      col = th_acc_text()
      kx = x + w - 42
    end
    rrect(x + w - 66, y + 21, 48, 26, pk(13, col, 256))
    rrect(kx, y + 24, 20, 20, pk(10, 0xffffff, 256))
  end
  ws_t(F_BTN, tx, y + 13, k, th_ink())
  ws_t(F_SMALL, tx, y + 36, kd, th_muted())
  ux_hit(UX_OPT + i, x, y, w, 68)
endfn

fn ws_x -> i64
  ret (gget(G_W) - WS_W) / 2
endfn

; ---------------------------------------------------------------- setup
; the steps at the left: done ones have a tick, the present one stands on a lit pill
fn ws_steps x:i64 y:i64 st:i64
  fb = static FB
  img(I_GMARK, x + 24, y + 28, I_GMARK_W, I_GMARK_H, 256)
  ws_t(F_SUB, x + 80, y + 32, T_NEOS, 0xffffff)
  for i 0 6
    ry = y + 104 + i * 50
    if i == st
      rrect(x + 14, ry, WS_SIDE - 28, 42, pk(10, 0xffffff, 40))
      rrect(x + 24, ry + 9, 24, 24, pk(12, 0xffffff, 256))
      z = dnum(F_SMALL, x + 32, ry + 11, i + 1, 0x7a1022)
      ws_t(F_BTN, x + 62, ry + 11, T_WS_S0 + i, 0xffffff)
    else
      if i < st
        rrect(x + 24, ry + 9, 24, 24, pk(12, 0xf0c3c9, 256))
        ic(52, x + 28, ry + 13, 16, 0x5a0f1c)
      else
        rrect(x + 24, ry + 9, 24, 24, pk(12, 0xffffff, 44))
        z = dnum(F_SMALL, x + 32, ry + 11, i + 1, 0xffffff)
      end
      ws_t(F_BODY, x + 62, ry + 11, T_WS_S0 + i, 0xf0dfe2)
    end
  end
  ws_t(F_TINY, x + 24, y + WS_H - 40, T_STEPN, 0xf0dfe2)
endfn

fn draw_setup
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  st = gget(G_STEP)
  ink = th_ink()
  mut = th_muted()
  veil(0, 0, W, H, 0, 110 << 40 | 150 << 24 | 0x14050a)
  x = ws_x()
  y = (H - WS_H) / 2
  raise(x, y, WS_W, WS_H, 24, 4)
  ws_glass(x, y, WS_W, WS_H, 24, 226)
  ws_steps(x, y, st)
  sx = x + WS_SIDE
  ws_sheet(sx, y + 10, WS_W - WS_SIDE - 10, WS_H - 20, 16)
  cx = sx + 44
  cw = WS_W - WS_SIDE - 10 - 88
  ty = y + 52
  by = y + WS_H - 90
  kt = T_WELCOME
  kd = T_WEL2
  kb = T_CONT
  if st == 1
    kt = T_NAMEQ
    kd = T_WS_NAME2
  end
  if st == 2
    kt = T_PWQ
    kd = T_PW2
  end
  if st == 3
    kt = T_WIPET
    kd = T_WS_WIPE2
  end
  if st == 4
    kt = T_PREFT
    kd = T_WS_PREF2
  end
  if st == 5
    kt = T_DONE
    kd = T_DONE2
    kb = T_WS_FINISH
  end
  ws_t(F_H1, cx, ty, kt, ink)
  ws_t(F_BODY, cx, ty + 54, kd, mut)
  cy = ty + 104
  if st == 0
    kb = T_WS_START
    ws_t(F_BTN, cx, cy, T_WS_CREW, ink)
    cy += 36
    tw = (cw - 40) / 5
    for i 0 5
      px = cx + i * (tw + 10)
      raise(px, cy, tw, 132, 14, 1)
      rrect(px, cy, tw, 132, pk(14, pu_tint((i + 1) % 6), 256))
      veil(px, cy, tw, 132, 14, 90 << 40 | 0xffffff)
      agent_sprite(i, 1, px + tw / 2 - 24, cy + 26)
      lw = utw(F_SMALL, T_WS_A0 + i)
      ws_t(F_SMALL, px + (tw - lw) / 2, cy + 92, T_WS_A0 + i, ink)
    end
  end
  if st == 1
    ws_field(cx, cy, cw, 23)
    n = gget(G_NAMELEN)
    if n == 0
      ws_caret(cx + 50, cy)
      ws_t(F_BODY, cx + 58, cy + 16, T_NAME_DEF, mut)
    else
      b = static NB
      s = slice b 0 n
      w = dtw(F_ROWT, s)
      ; a long name shows its end
      while w > cw - 80
        n -= 1
        o = gget(G_NAMELEN) - n
        s = slice b o n
        w = dtw(F_ROWT, s)
      end
      z = dt(F_ROWT, cx + 50, cy + 13, s, ink)
      ws_caret(cx + 54 + w, cy)
    end
  end
  if st == 2
    ws_field(cx, cy, cw, 21)
    ws_dots(cx, cy, cw)
  end
  if st == 3
    wm = wipe_mode()
    for i 0 3
      ws_row(i, cx, cy - 8 + i * 80, cw, (T_WS_O1 + i) << 16 | (T_WIPE1 + i), sel_flag(wm, i + 1))
    end
  end
  if st == 4
    ws_row(0, cx, cy, cw, 1 << 32 | T_WS_L2 << 16 | T_LAVA_T, 1 - pref_get(P_NOLAVA))
    ws_row(1, cx, cy + 84, cw, 1 << 32 | T_WS_T2 << 16 | T_TIPS_T, 1 - pref_get(P_NOTIPS))
  end
  if st == 5
    ; the face of the new account
    ws_face(cx + 40, cy + 46)
    ws_name(F_H2, cx + 100, cy + 28, ink)
  end
  bw = 168
  ws_btn(UX_OK, cx + cw - bw, by, bw, kb, 1)
  if st == 2
    if gget(G_PWLEN) == 0
      if gget(G_HAS_ACCT) == 0
        rrect(cx + cw - bw, by, bw, 46, pk(12, th_card(), 130))
        ux_hit(UX_OFF + T_WS_PWNEED, cx + cw - bw, by, bw, 46)
      end
    end
  end
  if st > 0
    if st < 5
      ws_btn(WS_BACK, cx, by, 112, T_WS_BACK, 0)
    end
  end
endfn

; ---------------------------------------------------------------- the account
fn ws_name f:i64 x:i64 y:i64 col:i64
  n = gget(G_NAMELEN)
  if n == 0
    ws_t(f, x, y, T_NAME_DEF, col)
  else
    b = static NB
    s = slice b 0 n
    dtf(f, x, y, s, fit(360, col))
  end
endfn
fn ws_name_w f:i64 -> i64
  n = gget(G_NAMELEN)
  if n == 0
    ret utw(f, T_NAME_DEF)
  end
  b = static NB
  s = slice b 0 n
  ret imin(dtw(f, s), 360)
endfn
; a round picture with the first letter of the name, centred
fn ws_face cx:i64 cy:i64
  raise(cx - 42, cy - 42, 84, 84, 42, 1)
  rrect(cx - 42, cy - 42, 84, 84, pk(42, 0xffffff, 256))
  rrect(cx - 39, cy - 39, 78, 78, pk(39, 0xd9cffa, 256))
  veil(cx - 39, cy - 39, 78, 78, 39, 120 << 24 | 0x9a86e0)
  b = static WST
  nm = static NB
  b[0] = 78
  if gget(G_NAMELEN) != 0
    b[0] = nm[0]
    if b[0] >= 97
      if b[0] <= 122
        b[0] = b[0] - 32
      end
    end
  end
  s = slice b 0 1
  w = dtw(F_H1, s)
  z = dt(F_H1, cx - w / 2, cy - 23, s, 0x2f1f63)
endfn

; ---------------------------------------------------------------- sign-in
const WL_W 460
const WL_H 372
fn draw_login
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  ink = th_ink()
  mut = th_muted()
  mid = W / 2
  veil(0, 0, W, H / 2, 0, 170 << 40 | 96 << 24 | 0x14050a)
  veil(0, H / 2, W, H - H / 2, 0, 96 << 40 | 190 << 24 | 0x14050a)
  ; the clock and the date
  top = H * 7 / 100
  if H < 900
    top = 10
  end
  n = clock_text()
  b = static CLK
  s = slice b 0 n
  w = tbuf_w(F_CLOCK, s)
  udyn(F_CLOCK, mid - w / 2 + 2, top + F_CLOCK_ASC + 4, s, 0x14050a)
  udyn(F_CLOCK, mid - w / 2, top + F_CLOCK_ASC, s, 0xffffff)
  y = top + 190
  day = gget(G_DAY)
  if day != 0
    day -= 1
    v = cal_to_ymd(day)
    kd = AT_DAY0 + cal_weekday(day)
    km = AT_MON1 + v / 100 % 100 - 1
    a = dkw(F_H2, kd)
    m = dkw(F_H2, km)
    dw = 18
    if v % 100 > 9
      dw = 36
    end
    x = mid - (a + m + dw + 20) / 2
    z = dk(F_H2, x, y, kd, 0xffffff)
    z = dnum(F_H2, x + a + 10, y, v % 100, 0xffffff)
    z = dk(F_H2, x + a + 20 + dw, y, km, 0xffffff)
  end
  ; the card
  x = mid - WL_W / 2
  y += 76
  raise(x, y, WL_W, WL_H, 24, 4)
  ws_glass(x, y, WL_W, WL_H, 24, 200)
  ws_sheet(x + 10, y + 10, WL_W - 20, WL_H - 20, 16)
  ws_face(mid, y + 78)
  ws_name(F_H2, mid - ws_name_w(F_H2) / 2, y + 138, ink)
  fx = x + 46
  fy = y + 204
  fw = WL_W - 92
  ws_field(fx, fy, fw, 21)
  ws_dots(fx, fy, fw - 44)
  ; the arrow signs in
  rrect(fx + fw - 46, fy + 6, 40, 40, pk(8, th_acc(), 256))
  veil(fx + fw - 46, fy + 6, 40, 40, 8, 38 << 24 | 0x000000)
  ic(53, fx + fw - 36, fy + 16, 20, 0xffffff)
  ux_hit(UX_OK, fx + fw - 46, fy + 6, 40, 40)
  cur_area(fx + fw - 46, fy + 6, 40, 40, CU_ARROW)
  hy = fy + 74
  left = pref_get(4) - mo_clock()
  if left > 0
    k1 = utw(F_BODY, T_WS_WAIT)
    k2 = utw(F_BODY, T_WS_SEC)
    sec = left / 1000 + 1
    nw = 9
    q = sec
    while q > 9
      nw += 10
      q = q / 10
    end
    tx = mid - (k1 + k2 + nw + 12) / 2
    ws_warn(x + 30, hy, WL_W - 60)
    ws_t(F_BODY, tx, hy + 9, T_WS_WAIT, 0x7d1526)
    z = dnum(F_BODY, tx + k1 + 6, hy + 9, sec, 0x7d1526)
    ws_t(F_BODY, tx + k1 + nw + 12, hy + 9, T_WS_SEC, 0x7d1526)
  else
    if gget(G_BAD) != 0
      ws_warn(x + 30, hy, WL_W - 60)
      k = T_LOGIN_BAD
      if gget(G_BAD) == 2
        ; one try left before the drive is erased
        k = T_LOGIN_LAST
      end
      ws_t(F_BODY, mid - utw(F_BODY, k) / 2, hy + 9, k, 0x7d1526)
    else
      ws_t(F_BODY, mid - utw(F_BODY, T_LOGIN_H) / 2, hy + 9, T_LOGIN_H, mut)
    end
  end
  ; the crew, asleep until somebody signs in
  cy = y + WL_H + 34
  if cy + 80 < H - 20
    cw = utw(F_BODY, T_CREW) + 5 * 54 + 64
    x = mid - cw / 2
    raise(x, cy, cw, 72, 20, 2)
    ws_glass(x, cy, cw, 72, 20, 190)
    for i 0 5
      agent_sprite(i, 0, x + 18 + i * 54, cy + 12)
    end
    ws_t(F_BODY, x + 18 + 5 * 54 + 18, cy + 26, T_CREW, 0xffffff)
  end
  ; restart and power off
  ws_power(W - 128, H - 72, WS_RESTART, 51)
  ws_power(W - 72, H - 72, WS_OFF, 18)
endfn
fn ws_warn x:i64 y:i64 w:i64
  rrect(x, y, w, 40, pk(10, 0xf9dad9, 256))
endfn
fn ws_power x:i64 y:i64 id:i64 g:i64
  raise(x, y, 44, 44, 14, 2)
  ws_glass(x, y, 44, 44, 14, 200)
  ic(g, x + 12, y + 12, 20, 0xffffff)
  ux_hit(id, x, y, 44, 44)
endfn

; ---------------------------------------------------------------- presses
fn welcome_click key:i64
  id = key & 4095
  st = gget(G_STEP)
  if gget(G_STAGE) == ST_LOGIN
    if id == UX_OK
      do_enter_login()
    end
    if id == WS_RESTART
      power_do(1)
    end
    if id == WS_OFF
      power_do(2)
    end
    ret
  end
  if id == UX_OK
    do_enter_setup()
    ret
  end
  if id == WS_BACK
    if st > 0
      gset(G_STEP, st - 1)
    end
    ret
  end
  i = id - UX_OPT
  if i < 0
    ret
  end
  if i > 2
    ret
  end
  if st == 3
    wipe_guide(i + 1)
  end
  if st == 4
    if i == 0
      toggle_pref(P_NOLAVA)
    end
    if i == 1
      toggle_pref(P_NOTIPS)
    end
  end
endfn

; ---------------------------------------------------------------- the two windows with nothing behind them but words
; Getting Started, and the browser until there is one
fn start_line i:i64 x:i64 y:i64 g:i64 pu:i64
  tile(g, x, y, 32, pu)
  ws_t(F_BODY, x + 46, y + 7, T_GS1 + i, th_ink())
endfn
fn plain_app x:i64 y:i64 w:i64 a:i64
  bx = x + 28
  by = y + 60
  if a == 0
    ws_t(F_H2, bx, by, T_GS0, th_ink())
    by += 54
    start_line(0, bx, by, 22, PU_BLUE)
    start_line(1, bx, by + 44, 27, PU_VIOLET)
    start_line(2, bx, by + 88, 48, PU_SLATE)
    start_line(3, bx, by + 132, 7, PU_TEAL)
    start_line(4, bx, by + 176, 6, PU_VIOLET)
    ws_t(F_BODY, bx + 46, by + 227, T_GS6, th_ink())
    tile(66, bx, by + 220, 32, PU_AMBER)
  end
  if a == 2
    edged(bx, y + 60, 420, 38, 8)
    ws_t(F_BODY, bx + 16, y + 69, T_BROW1, th_muted())
    ux_off(bx, y + 60, 420, 38, T_NOWEB)
  end
endfn
