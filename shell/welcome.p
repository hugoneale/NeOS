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
  if th_soda() != 0
    material(lc_tint(0xfff6f5), a * 3 / 4, 3, 2, r)
  else
    c = 0x2b0d17
    if ss_get(S_DARK) != 0
      c = 0x1d1b1a
    end
    material(lc_tint(c), a, 3, 2, r)
  end
  fx_rect(x, y, w, h, r)
  glass(fb, x, y, w, h)
  veil(x, y, w, h, r, 26 << 40 | 0xffffff)
endfn

; the light sheet
fn ws_sheet x:i64 y:i64 w:i64 h:i64 r:i64
  raise(x, y, w, h, r, 1)
  if th_dark() != 0
    rrect(x, y, w, h, pk(r, lc_tint(0x1d1b1a), 252))
    veil(x, y, w, h, r, 14 << 40 | 0xffffff)
  else
    rrect(x, y, w, h, pk(r, lc_tint(0xfffdfd), 252))
    veil(x, y, w, h, r, 26 << 24 | lc_tint(0xc98a96))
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
; how many letters the n bytes of the typed password are
fn pw_letters n:i64 -> i64
  b = static PB
  m = 0
  for i 0 n
    if b[i] & 0xc0 != 0x80
      m += 1
    end
  end
  ret m
endfn
; the typed password as dots, or the hint
fn ws_dots x:i64 y:i64 w:i64
  n = gget(G_PWLEN)
  if n == 0
    ws_caret(x + 50, y)
    ws_t(F_BODY, x + 58, y + 16, T_WS_PWHOLD, th_muted())
    ret
  end
  n = imin(pw_letters(n), (w - 80) / 18)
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
  brand(x + 24, y + 26, 1)
  ws_t(F_SUB, x + 92, y + 33, T_NEOS, on_wall(0xffffff))
  for i 0 6
    ry = y + 104 + i * 50
    if i == st
      rrect(x + 14, ry, WS_SIDE - 28, 42, pk(10, on_wall(0xffffff), 40))
      rrect(x + 24, ry + 9, 24, 24, pk(12, 0xffffff, 256))
      z = dnum(F_SMALL, x + 32, ry + 11, i + 1, lc_tint(0x7a1022))
      ws_t(F_BTN, x + 62, ry + 11, T_WS_S0 + i, on_wall(0xffffff))
    else
      if i < st
        c = lc_tint(0xf0c3c9)
        d = lc_tint(0x5a0f1c)
        if ss_get(S_DARK) != 0
          c = th_far()
          d = th_card()
        end
        rrect(x + 24, ry + 9, 24, 24, pk(12, c, 256))
        ic(52, x + 28, ry + 13, 16, d)
      else
        rrect(x + 24, ry + 9, 24, 24, pk(12, on_wall(0xffffff), 44))
        z = dnum(F_SMALL, x + 32, ry + 11, i + 1, on_wall(0xffffff))
      end
      ws_t(F_BODY, x + 62, ry + 11, T_WS_S0 + i, on_wall(0xf0dfe2))
    end
  end
  ws_t(F_TINY, x + 24, y + WS_H - 40, T_STEPN, on_wall(0xf0dfe2))
endfn

fn draw_setup
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  st = gget(G_STEP)
  ink = th_ink()
  mut = th_muted()
  if th_soda() == 0
    veil(0, 0, W, H, 0, 110 << 40 | 150 << 24 | wall_back())
  end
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
  ws_portrait(cx, cy, 42, F_H1)
endfn
; of radius r, the letter in font f
fn ws_portrait cx:i64 cy:i64 r:i64 f:i64
  raise(cx - r, cy - r, 2 * r, 2 * r, r, 1)
  col = 0x2f1f63
  if th_dark() != 0
    col = 0xd6caff
    rrect(cx - r, cy - r, 2 * r, 2 * r, pk(r, 0x6d5fa6, 256))
    q = r - 1
    rrect(cx - q, cy - q, 2 * q, 2 * q, pk(q, 0x42376b, 256))
    veil(cx - q, cy - q, 2 * q, 2 * q, q, 150 << 24 | 0x5a4c94)
  else
    rrect(cx - r, cy - r, 2 * r, 2 * r, pk(r, 0xffffff, 256))
    q = r - 3
    rrect(cx - q, cy - q, 2 * q, 2 * q, pk(q, 0xd9cffa, 256))
    veil(cx - q, cy - q, 2 * q, 2 * q, q, 120 << 24 | 0x9a86e0)
  end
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
  w = dtw(f, s)
  up = 28
  if f == F_TITLE
    up = 27
  end
  if f == F_H1
    up = 23
  end
  if f == F_SUB
    up = 16
  end
  if f != F_TITLE
    z = dt(f, cx - w / 2, cy - up, s, col)
  else
    udyn(f, cx - w / 2, cy + up, s, col)
  end
endfn

; ---------------------------------------------------------------- sign-in
; Two states. At rest: the day and the time, what goes on, and nothing to fill in. Any key or a click opens it: the wallpaper goes
; soft, the time gets smaller, and the picture, the name and the password come in the middle, under it. A key that writes is the first
; one of the password. Esc, or nobody there for a while, brings the time back. The battery, the network and the power button stay small
; in the upper right corner in both.
; LGW: 0 open, 1 when something was last pressed (tick_real), 2 the power menu is open, 3 the password is shown
static LGW 64
const WS_PWR 77
const WS_EYE 78
fn lgw k:i64 -> i64
  g = static LGW
  ret g.u64[k]
endfn
fn lgw_set k:i64 v:i64
  g = static LGW
  g.u64[k] = v
endfn
; as it is when somebody comes to it: at rest, with nothing of the last time left
fn login_rest
  for i 0 4
    lgw_set(i, 0)
  end
  mo_set(mo.lg_a, 0)
endfn
fn login_close
  wipe_pw()
  gset(G_BAD, 0)
  for i 0 4
    lgw_set(i, 0)
  end
endfn
; milliseconds until another password may be tried, 0 or less: now
fn login_held -> i64
  ret pref_get(4) - mo_clock()
endfn
; once a tick, and before keys and presses are acted on
fn login_anim
  if gget(G_STAGE) != ST_LOGIN
    ret
  end
  if lgw(0) != 0
    idle = tick_real() - lgw(1)
    most = 900
    if gget(G_PWLEN) != 0
      most = 1800
    end
    if idle > most
      if login_held() <= 0
        login_close()
      end
    end
  end
  mo_follow(mo.lg_a, lgw(0) * 256, 260, 32, mo_clock())
endfn
; a key: 1 when it only opened or closed something, 0 when it is one for the password
fn login_key c:i64 -> i64
  lgw_set(1, tick_real())
  if lgw(2) != 0
    lgw_set(2, 0)
    if c == 27
      ret 1
    end
  end
  if c == 27
    login_close()
    ret 1
  end
  if lgw(0) == 0
    lgw_set(0, 1)
    if c >= LN_CHAR
      ret 0
    end
    if c > 32
      if c < 127
        ret 0
      end
    end
    ret 1
  end
  ret 0
endfn

fn draw_login
  W = gget(G_W)
  H = gget(G_H)
  g = clamp(mo_px(mo.lg_a), 0, 256)
  in = fl_left_a()
  dy = fl_left_dx()
  ; over a dark picture the writing is white: the picture steps back
  if on_wall(0xffffff) == 0xffffff
    veil(0, 0, W, H, 0, 118 << 40 | 118 << 24 | wall_back())
  end
  yb = H - 90
  m = ux_mark()
  ; gone by half way, so that two times never stand in each other
  a = in * imax(256 - g * 2, 0) / 256
  if a > 0
    fl_group(0, 0, W, H, a)
    login_time(dy + g * 40 / 256, 1)
    login_tiles(dy + g * 40 / 256, yb)
    kw = dkw(F_SMALL, AT_LG_ANY)
    if kw < W
      z = dk(F_SMALL, (W - kw) / 2, H - 64, AT_LG_ANY, on_wall(0xffffff))
    end
    fl_group_end()
  end
  if lgw(0) != 0
    ux_forget(m)
  end
  m = ux_mark()
  a = in * g / 256
  if a > 0
    fl_group(0, 0, W, H, a)
    login_soft()
    login_open(dy - (256 - g) * 30 / 256)
    fl_group_end()
  end
  if lgw(0) == 0
    ux_forget(m)
  end
  a = fl_pan_a()
  if a > 0
    fl_group(W - 340, 0, 340, 190, a)
    login_corner(24 - fl_pan_dx())
    fl_group_end()
  end
endfn

; the whole picture out of focus, and a little of the colour the writing does not have
fn login_soft
  W = gget(G_W)
  H = gget(G_H)
  fb = static FB
  a = 90
  if on_wall(0xffffff) == 0xffffff
    a = 60
  end
  if ss_get(S_CONTRAST) != 0
    a = 200
  end
  material(wall_back(), a, 3, 2, 0)
  ; larger than the screen: the rim of the glass is outside it
  glass(fb, 0 - 8, 0 - 8, W + 16, H + 16)
  cur_area(0, 0, W, H, CU_ARROW)
endfn

; the day and the time, in the middle. big: at rest, 0: over the password
fn login_time dy:i64 big:i64
  W = gget(G_W)
  H = gget(G_H)
  f = F_CLOCK
  base = 158
  y = login_top() - dy
  fd = F_ROWT
  if big != 0
    fd = F_H2
    y = H * 78 / 1000 - dy
    base = 172
    if W >= 1200
      if H >= 740
        f = F_CLOCKX
        base = 276
      end
    end
  end
  ink = on_wall(0xffffff)
  day = gget(G_DAY)
  if day != 0
    day -= 1
    v = cal_to_ymd(day)
    kd = AT_DAY0 + cal_weekday(day)
    km = AT_MON1 + v / 100 % 100 - 1
    b = static NB2
    n = uw_utoa(b, 0, v % 100)
    s = slice b 0 n
    gap = 7
    if big != 0
      gap = 9
    end
    w1 = dkw(fd, kd) + gap
    w2 = dtw(fd, s) + gap
    x = (W - w1 - w2 - dkw(fd, km)) / 2
    z = dk(fd, x, y, kd, ink)
    z = dt(fd, x + w1, y, s, ink)
    z = dk(fd, x + w1 + w2, y, km, ink)
  end
  n = clock_text()
  c = static CLK
  s = slice c 0 n
  udyn(f, (W - tbuf_w(f, s)) / 2, y + base, s, ink)
endfn
; where the day stands once it is open: what follows under it is 640 high
fn login_top -> i64
  ret imax((gget(G_H) - 640) * 36 / 100, 6)
endfn

; who, and the password
fn login_open dy:i64
  W = gget(G_W)
  y = login_top() - dy
  cx = W / 2
  login_time(dy, 0)
  ink = on_wall(0xffffff)
  ws_portrait(cx, y + 290, 72, F_TITLE)
  ws_name(F_H2, cx - ws_name_w(F_H2) / 2, y + 386, ink)
  w = imin(420, W - 32)
  x = cx - w / 2
  y += 446
  ; the field, always the one that is typed in, with its button at its end
  raise(x, y, w, 60, 30, 2)
  rrect(x, y, w, 60, pk(30, th_acc(), 256))
  rrect(x + 2, y + 2, w - 4, 56, pk(28, th_card(), 256))
  cur_area(x, y, w, 60, CU_TEXT)
  rrect(x + w - 53, y + 7, 46, 46, pk(23, th_acc(), 256))
  ic(53, x + w - 40, y + 20, 20, 0xffffff)
  ux_hit(UX_OK, x + w - 53, y + 7, 46, 46)
  ux_hint(x + w - 53, y + 7, 46, 46, T_WS_GO)
  tw = login_typed(x + 26, y, w - 136)
  if gget(G_PWLEN) != 0
    eg = th_muted()
    kh = AT_LG_SHOW
    if lgw(3) != 0
      eg = th_acc_text()
      kh = AT_LG_HIDE
    end
    ic(150, x + w - 88, y + 20, 20, eg)
    ux_hit(WS_EYE, x + w - 98, y + 9, 42, 42)
    ux_hint(x + w - 98, y + 9, 42, 42, 512 + kh)
  end
  on = 1
  if ss_get(S_REDUCE) == 0
    on = 1 - tick_real() / 15 % 2
  end
  if on != 0
    rrect(x + 26 + tw, y + 18, 2, 24, pk(0, th_acc(), 256))
  end
  login_line(cx - 200, y + 78, 400)
endfn
; what is typed, w wide at most: dots, or the letters when they are asked for. -> how wide it came out
fn login_typed x:i64 y:i64 w:i64 -> i64
  n = gget(G_PWLEN)
  if n == 0
    ws_t(F_BODY, x + 10, y + 20, T_WS_PWHOLD, th_muted())
    ret 0
  end
  if lgw(3) != 0
    b = static PB
    from = 0
    s = slice b 0 n
    tw = dtw(F_ROWT, s)
    while tw > w
      ; the end of it is what is being typed
      from += 1
      left = n - from
      s = slice b from left
      tw = dtw(F_ROWT, s)
    end
    z = dt(F_ROWT, x, y + 17, s, th_ink())
    ret tw + 3
  end
  n = imin(pw_letters(n), w / 20)
  for i 0 n
    rrect(x + i * 20, y + 24, 12, 12, pk(6, th_ink(), 256))
  end
  ret n * 20 + 1
endfn

; the upper right corner: the battery, the network, and the power button with its two ways to turn the computer off
fn login_corner y:i64
  W = gget(G_W)
  ink = on_wall(0xffffff)
  x = W - 72
  if lgw(2) != 0
    rrect(x, y, 44, 44, pk(22, ink, 40))
  end
  login_ic(WS_PWR, x, y, 18, 512 + AT_LG_PWR)
  x -= 44
  net = clamp(gget(G_NET), 0, 3)
  a = 256
  if net == 0
    a = 130
  end
  ic(10, x + 12, y + 12, 20, mix(wall_back(), ink, a))
  ux_hint(x, y, 44, 44, T_WS_NET0 + imin(net, 2))
  v = sys_get(SYS_BATT)
  if (sys_get(SYS_BATST) & 16) * sys_get(SYS_OK) != 0
    if v >= 0
      b = static NB2
      n = uw_utoa(b, 0, v)
      s = slice b 0 n
      x -= dtw(F_BTN, s) + dkw(F_BTN, AT_TL_PC) + 10
      z = dt(F_BTN, x, y + 11, s, ink)
      z = dk(F_BTN, x + z, y + 11, AT_TL_PC, ink)
      ic(20, x - 28, y + 12, 20, ink)
    end
  end
  if lgw(2) == 0
    ret
  end
  x = W - 28 - 212
  y += 52
  desk_panel(x, y, 212, 100, 244)
  login_row(WS_RESTART, x + 6, y + 6, 51, T_P1)
  login_row(WS_OFF, x + 6, y + 50, 18, T_WS_POWER)
endfn
fn login_row id:i64 x:i64 y:i64 g:i64 k:i64
  ic(g, x + 14, y + 12, 20, th_ink())
  ws_t(F_BTN, x + 46, y + 13, k, th_ink())
  ux_hit(id, x, y, 200, 44)
endfn

; what goes on, before anybody is in: how much and when, never what or with whom (shell/tiles.p). What plays can be paused from here
fn login_tiles dy:i64 yb:i64
  W = gget(G_W)
  H = gget(G_H)
  n = 2
  if tl_player() != 0
    n = 3
  end
  n = imin(n, imax((W - 36) / 312, 1))
  w = imin((W - 48 - (n - 1) * 12) / n, 340)
  y = H * 59 / 100 - dy
  if y + (w - 12) / 2 + 60 > yb
    ret
  end
  x = (W - n * w - (n - 1) * 12) / 2
  tln_set(11, 1)
  tl_tile(TK_CAL, TL_W, TL_ILOCK, x, y, w)
  x += w + 12
  if n == 3
    tl_tile(TK_MUS, TL_W, TL_ILOCK + 1, x, y, w)
    x += w + 12
  end
  if n > 1
    tl_tile(TK_HIVE, TL_W, TL_ILOCK + 2, x, y, w)
  end
  tln_set(11, 0)
endfn

; a round button with a picture; its name shows when it is pointed at
fn login_ic id:i64 x:i64 y:i64 g:i64 k:i64
  ic(g, x + 12, y + 12, 20, on_wall(0xffffff))
  ux_hit(id, x, y, 44, 44)
  if lgw(2) == 0
    ux_hint(x, y, 44, 44, k)
  end
endfn
; under the field: what went wrong or how long to wait, else the two keys
fn login_line x:i64 y:i64 w:i64
  mid = x + w / 2
  left = pref_get(4) - mo_clock()
  if left > 0
    k1 = utw(F_BODY, T_WS_WAIT)
    k2 = utw(F_BODY, T_WS_SEC)
    sec = left / 1000 + 1
    b = static NB2
    n = uw_utoa(b, 0, sec)
    s = slice b 0 n
    nw = dtw(F_BODY, s)
    tx = mid - (k1 + k2 + nw + 12) / 2
    ws_warn(x, y, w)
    ws_t(F_BODY, tx, y + 9, T_WS_WAIT, 0x7d1526)
    z = dnum(F_BODY, tx + k1 + 6, y + 9, sec, 0x7d1526)
    ws_t(F_BODY, tx + k1 + nw + 11, y + 9, T_WS_SEC, 0x7d1526)
    ret
  end
  if gget(G_BAD) != 0
    ws_warn(x, y, w)
    k = T_LOGIN_BAD
    if gget(G_BAD) == 2
      ; one try left before the drive is erased
      k = T_LOGIN_LAST
    end
    ws_t(F_BODY, mid - utw(F_BODY, k) / 2, y + 9, k, 0x7d1526)
    ret
  end
  z = dk(F_SMALL, mid - dkw(F_SMALL, AT_LG_KEYS) / 2, y + 2, AT_LG_KEYS, on_wall(0xffffff))
endfn
fn ws_warn x:i64 y:i64 w:i64
  rrect(x, y, w, 40, pk(10, 0xf9dad9, 256))
endfn
; ---------------------------------------------------------------- presses
fn welcome_click key:i64
  id = key & 4095
  st = gget(G_STEP)
  if gget(G_STAGE) == ST_LOGIN
    lgw_set(1, tick_real())
    if id == WS_PWR
      lgw_set(2, 1 - lgw(2))
      ret
    end
    if lgw(2) != 0
      lgw_set(2, 0)
      if id == 0
        ret
      end
    end
    ; a press on nothing in particular opens it, as a key does
    if id == 0
      lgw_set(0, 1)
      ret
    end
    if id == WS_EYE
      lgw_set(3, 1 - lgw(3))
    end
    if id == UX_OK
      do_enter_login()
    end
    if id == WS_RESTART
      power_do(1)
    end
    if id == WS_OFF
      power_do(2)
    end
    ; what plays can be paused and changed at rest; nothing else on this screen opens anything
    a = id - UX_TL - (TL_ILOCK + 1) * 8
    if a > 0
      if a < 4
        if tl_player() != 0
          tl_press(TK_MUS, a)
        end
      end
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
; one line of Getting Started: a picture and a sentence that breaks when it is narrow
fn start_line i:i64 g:i64 pu:i64 k:i64
  r = el_open(EK_ROW, 10 + i)
  el_pad(r, 0, 0, 3)
  el(r, EC_GROW, 1)
  el_flag(r, EF_UNIT)
  b = el_box(20 + i, 32, 32, 32)
  el(b, EC_TAG, pu << 16 | g)
  t = lt_text(30 + i, F_BODY, k | CT_T, th_ink())
  el(t, EC_GROW, 1)
  ; it breaks only when there is no room for one column
  el(t, EC_MW, 360)
  el(t, EC_SW, 176)
  el_close()
endfn
; Getting Started, placed by Lattice: one column, or two where the window is wide enough
fn start_app x:i64 y:i64 w:i64 h:i64 win:i64
  el_begin(0, 32)
  r = el_open(EK_COL, 1)
  el_pad(r, 6, 4, 5)
  h1 = el_open(EK_ROW, 2)
  el_pad(h1, 0, 0, 4)
  el(h1, EC_GROW, 1)
  t = lt_text(3, F_H2, T_GS0 | CT_T, th_ink())
  el(t, EC_GROW, 1)
  m = el_box(4, I_MARK30_W + 14, I_MARK30_W + 14, I_MARK30_H + 12)
  el(m, EC_RANK, 1)
  el_close()
  g = el_open(EK_GRID, 5)
  el_pad(g, 0, 0, 3)
  el(g, EC_COLS, 2)
  if tab_on() != 0
    ; what is another way on the Tablet (shell/tablet.p)
    start_line(0, 22, PU_BLUE, T_TB_G1)
    start_line(1, 27, PU_VIOLET, T_TB_G1 + 1)
    start_line(2, 48, PU_SLATE, T_TB_G1 + 2)
    start_line(3, 5, PU_TEAL, T_TB_G1 + 3)
    start_line(4, 6, PU_VIOLET, T_GS1 + 4)
    start_line(5, 27, PU_AMBER, T_TB_G1 + 4)
  else
    start_line(0, 22, PU_BLUE, T_GS1)
    start_line(1, 27, PU_VIOLET, T_GS1 + 1)
    start_line(2, 48, PU_SLATE, T_GS1 + 2)
    start_line(3, 7, PU_TEAL, T_GS1 + 3)
    start_line(4, 6, PU_VIOLET, T_GS1 + 4)
    start_line(5, 66, PU_AMBER, T_GS6)
  end
  el_close()
  el_close()
  s = LS_WIN + A_START
  lt_solve(s, x, y + TITLEH, w, h - TITLEH)
  lt_fit(win, el_likes_h() + TITLEH)
  n = el_count()
  i = 0
  while i < n
    k = el_get(i, EC_KIND)
    if el_get(i, EC_Y) + el_get(i, EC_H) > y + h
      ; no room left and the window cannot grow
      k = EK_COL
    end
    if k == EK_TEXT
      lt_say(i)
    end
    if k == EK_BOX
      if lt_a(i) != 0
        bx = el_get(i, EC_X)
        by = el_get(i, EC_Y)
        bw = el_get(i, EC_W)
        ani_fade(bx, by, bw, el_get(i, EC_H), lt_a(i))
        if i == m
          brand(bx, by, 1)
        else
          tile(el_get(i, EC_TAG) & 0xffff, bx, by, 32, el_get(i, EC_TAG) >> 16)
        end
        ani_fade_end()
      end
    end
    i += 1
  end
  lt_over(s, win)
endfn
fn plain_app x:i64 y:i64 wh:i64 a:i64 win:i64
  w = wh & 0xffff
  bx = x + 28
  if a == 0
    start_app(x, y, w, wh >> 16, win)
  end
  if a == 2
    ; no web engine yet: say so in the middle of the page, not only on a dimmed field
    bw = w - 56
    edged(bx, y + 60, bw, 38, 8)
    ws_t(F_BODY, bx + 16, y + 69, T_BROW1, th_muted())
    ux_off(bx, y + 60, bw, 38, T_NOWEB)
    tile(2, x + w / 2 - 36, y + 190, 72, PU_BLUE)
    ws_t(F_ROWT, x + (w - utw(F_ROWT, T_APP0 + 2)) / 2, y + 282, T_APP0 + 2, th_ink())
    ws_t(F_BODY, x + (w - utw(F_BODY, T_NOWEB)) / 2, y + 314, T_NOWEB, th_muted())
  end
endfn
