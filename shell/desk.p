; desk.p: the desktop's four bars and the app drawer. The panels they open are in apps/panels.p.
; The bars run past the screen edges so nothing floats. Every control registers a hit region (ux.p) and does
; something real; what cannot work yet is dimmed and says why. Compact P-Type (lowered by `p op`).
const UX_HIVE 200
const UX_RES 222
const UX_CTL 223
const UX_WCLOSE 250
const UX_WMAX 251
const UX_WMIN 252
const PINS 7
const UX_SCR 260
const UX_KEEP 270
const UX_BACK 271
const SCRW 136      ; the four screen buttons in the top left bar
static DKS 32

; an app tile: the same shape and line weight for every app, coloured by the theme
fn desk_app a:i64 x:i64 y:i64 s:i64
  fb = static FB
  t = ss_get(S_THEME)
  r = s * 2 / 7
  bg = 0xffffff
  al = 34
  fg = 0xf6eeea
  if ss_get(S_DARK) == 0
    bg = 0xffffff
    al = 256
    fg = 0x3a2a30
  end
  if t == 2
    bg = 0xfdfbf6
    fg = 0x7d5a10
    sty(r, 0xc9a44c, 256)
    flat(fb, x - 1, y - 1, s + 2, s + 2)
  end
  sty(r, bg, al)
  flat(fb, x, y, s, s)
  ic(a, x + s / 5, y + s / 5, s * 3 / 5, fg)
endfn

fn desk_card x:i64 y:i64 w:i64 h:i64 r:i64
  fb = static FB
  sty(r, th_ink(), 18)
  flat(fb, x, y, w, h)
endfn
fn desk_box x:i64 y:i64 w:i64 h:i64 col:i64 r:i64
  fb = static FB
  sty(r, col, 256)
  flat(fb, x, y, w, h)
endfn
; a sheet: it may run past the screen edge, which cuts its outer corners off
fn desk_panel x:i64 y:i64 w:i64 h:i64 a:i64
  fb = static FB
  fx_rect(x, y, w, h, 24)
  glass_shadow(fb, 6, 18, 70)
  fxset(FX_STR, 420)
  material(ui_glass(), a, 3, 2, 24)
  fx_rect(x, y, w, h, 24)
  glass(fb, x, y, w, h)
endfn
fn desk_bar x:i64 y:i64 w:i64 v:i64
  fb = static FB
  sty(3, th_ink(), 40)
  flat(fb, x, y, w, 6)
  p = clamp(v, 0, 100)
  desk_box(x, y, imax(w * p / 100, 4), 6, th_acc(), 3)
endfn
fn desk_heading x:i64 y:i64 k:i64
  fb = static FB
  r = utx(F_H2, F_H2_ASC, x, y, k, th_ink())
endfn
; a text button; hot = filled with the accent
fn desk_btn id:i64 x:i64 y:i64 w:i64 k:i64
  s = static DKS
  hot = s.u64[0]
  s.u64[0] = 0
  if hot == 1
    desk_box(x, y, w, 30, th_acc(), 8)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, 0xffffff)
  else
    desk_card(x, y, w, 30, 8)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, th_ink())
  end
  ; the pressable area is 32 px even where the button is drawn a little smaller
  ux_hit(id, x, y - 1, w, 32)
endfn
fn desk_hot v:i64
  s = static DKS
  s.u64[0] = v
endfn

; by the clock: light by day, dark by night
fn desk_tick
  if gget(G_TICK) % 6 == 0
    mode_follow()
  end
endfn

; ---------------------------------------------------------------- top left: the app, its menus, its full-screen window
fn desk_topleft
  fb = static FB
  ink = th_ink()
  f = gget(G_FOCUS)
  k = T_NEOS
  full = 0
  if f != 0
    k = T_APP0 + wget(f, W_APP)
    if wget(f, W_MODE) == M_MAX
      if wget(f, W_MIN) == 0
        full = 1
      end
    end
  end
  mx = static MX
  x = 60 + utw(F_BTN, k) + 14
  end_x = x
  for m 1 6
    end_x += utw(F_SMALL, menu_name(m)) + 24
  end
  w = end_x + SCRW + 20
  if full == 1
    w += 108
  end
  desk_panel(0 - 30, 0 - 30, w + 30, TOPH + 30, 205)
  mark(fb, 28, 27)
  ux_hit(UX_MENUT, 6, 0, 46, TOPH)
  mx.u64[0] = 6
  r = t_btn(60, 16, k, ink)
  open = gget(G_MENU)
  for m 1 6
    nm = menu_name(m)
    mw = utw(F_SMALL, nm) + 24
    mx.u64[m] = x
    if open == m + 1
      sty(8, ink, 30)
      flat(fb, x, 12, mw, 30)
    end
    r = t_small(x + 12, 18, nm, ink)
    ux_hit(UX_MENUT + m, x, 0, mw, TOPH)
    x += mw
  end
  ; virtual screens: the one showing is filled, a dot marks one with windows on it
  x += 10
  now = wm_screen_now()
  for n 0 NSCR
    bx = x + n * 34
    if n == now
      desk_box(bx + 4, 13, 24, 28, th_acc(), 8)
      v = dnum(F_SMALL, bx + 12, 18, n + 1, 0xffffff)
    else
      desk_card(bx + 4, 13, 24, 28, 8)
      v = dnum(F_SMALL, bx + 12, 18, n + 1, ink)
      if wm_screen_used(n) != 0
        desk_box(bx + 12, 44, 8, 3, th_acc(), 1)
      end
      ux_hit(UX_SCR + n, bx, 10, 32, 34)
    end
  end
  x += SCRW + 4
  if full == 1
    x += 8
    for i 0 3
      sty(8, ink, 26)
      flat(fb, x + i * 30, 16, 22, 22)
    end
    for i 0 9
      sty(1, ink, 256)
      flat(fb, x + 7 + i, 23 + i, 2, 2)
      flat(fb, x + 15 - i, 23 + i, 2, 2)
    end
    sty(1, ink, 256)
    flat(fb, x + 36, 22, 10, 2)
    flat(fb, x + 36, 30, 10, 2)
    flat(fb, x + 36, 22, 2, 10)
    flat(fb, x + 44, 22, 2, 10)
    flat(fb, x + 66, 26, 10, 2)
    ux_hit(UX_WCLOSE, x - 3, 12, 28, 30)
    ux_hit(UX_WMAX, x + 27, 12, 28, 30)
    ux_hit(UX_WMIN, x + 57, 12, 28, 30)
  end
endfn

; ---------------------------------------------------------------- top right: the Hive
fn desk_topright
  fb = static FB
  W = gget(G_W)
  x = W - 440
  desk_panel(x, 0 - 30, 470, TOPH + 30, 205)
  ux_hit(UX_HIVE, x, 0, 170, TOPH)
  if pn_shown(A_HIVE) != 0
    desk_card(x + 10, 10, 150, 34, 10)
  end
  r = t_btn(x + 22, 16, T_HIVE, th_ink())
  st = T_HIVE_OFF
  if agx_have() != 0
    st = T_HIVE_ON
    if agx_pending() != 0
      st = T_HIVE_ASK
    end
  end
  r = t_small(x + 72, 18, st, th_muted())
  for i 0 5
    ax = x + 180 + i * 50
    agent_sprite(i, agent_mood(i), ax, 3)
    ux_hit(UX_AGENT + i, ax, 0, 48, TOPH)
  end
endfn

; ---------------------------------------------------------------- the bottom panel: pinned, search, system
fn desk_bottom
  fb = static FB
  ink = th_ink()
  mut = th_muted()
  W = gget(G_W)
  H = gget(G_H)
  y = H - TASKBAND
  ; pinned applications
  desk_panel(0 - 30, y, 14 + PINS * 56 + 40, TASKBAND + 30, 196)
  mxp = gget(G_MX)
  myp = gget(G_MY)
  f = gget(G_FOCUS)
  for i 0 PINS
    a = i + 1
    ix = 14 + i * 56
    desk_app(a, ix, y + 9, 44)
    ux_hit(UX_DOCK + a, ix, y + 5, 52, 52)
    id = wm_find(a)
    if id != 0
      pw = 10
      if id == f
        pw = 20
      end
      desk_box(ix + 22 - pw / 2, H - 5, pw, 3, th_acc(), 1)
    end
    if myp >= y
      if mxp >= ix
        if mxp < ix + 52
          k = T_APP0 + a
          lw = utw(F_SMALL, k) + 24
          lx = imax(ix + 22 - lw / 2, 4)
          sty(8, 0x240a10, 225)
          flat(fb, lx, y - 36, lw, 28)
          utc(F_SMALL, F_SMALL_ASC, lx + lw / 2, y - 30, k, 0xffffff)
        end
      end
    end
  end
  ; search, in the middle: the app drawer grows out of it
  sx = sb_x()
  bw = sb_w()
  desk_panel(sx, y, bw, TASKBAND + 30, 200)
  desk_card(sx + 12, y + 10, bw - 24, 42, 12)
  ic(19, sx + 26, y + 20, 22, mut)
  ql = gget(G_QLEN)
  drawer = gget(G_START)
  if ql == 0
    r = t_body(sx + 60, y + 21, T_SEARCH, mut)
    if drawer != 0
      desk_box(sx + 54, y + 20, 2, 22, th_acc(), 1)
    end
  else
    q = static QB
    s = slice q 0 ql
    udyn(F_BODY, sx + 60, y + 21 + F_BODY_ASC, s, ink)
  end
  ux_hit(UX_SEARCH, sx, y, bw, TASKBAND)
  ; system: network, controls, load at a glance, clock
  x = W - 420
  desk_panel(x, y, 450, TASKBAND + 30, 196)
  if pn_shown(A_CTL) != 0
    desk_card(x + 12, y + 10, 108, 42, 12)
  end
  if pn_shown(A_RES) != 0
    desk_card(x + 132, y + 10, 168, 42, 12)
  end
  ns = gget(G_NET)
  lit = 0
  if ns == 1
    lit = 1
  end
  if ns == 2
    lit = 3
  end
  if ns == 3
    lit = 4
  end
  for i 0 4
    sty(1, ink, 60)
    if i < lit
      sty(1, ink, 235)
    end
    bh = i * 4 + 6
    flat(fb, x + 26 + i * 7, y + 41 - bh, 4, bh)
  end
  ux_hit(UX_NET, x + 18, y + 12, 46, 38)
  ic(4, x + 78, y + 19, 24, ink)
  ux_hit(UX_CTL, x + 70, y + 12, 42, 38)
  desk_card(x + 138, y + 12, 156, 38, 12)
  ic(9, x + 148, y + 20, 22, th_acc())
  r = t_small(x + 178, y + 14, T_LOAD, mut)
  r = t_small(x + 178, y + 31, T_MEM, mut)
  ; measured by the kernel; empty where nothing measures (never a made-up number)
  load = 0
  mem = 0
  if sys_get(SYS_OK) != 0
    load = sys_get(SYS_LOAD)
    mem = sys_get(SYS_RAMUSED) * 100 / imax(sys_get(SYS_RAM), 1)
  end
  desk_bar(x + 228, y + 21, 58, load)
  desk_bar(x + 228, y + 38, 58, mem)
  ux_hit(UX_RES, x + 138, y + 12, 156, 38)
  cn = clock_str()
  b = static TBC
  sl = slice b 0 cn
  cwid = tbuf_w(F_BTN, sl)
  udyn(F_BTN, x + 402 - cwid, y + 22 + F_BTN_ASC, sl, ink)
  ux_hit(UX_CLOCK, x + 396 - cwid, y + 12, cwid + 16, 38)
endfn

; ---------------------------------------------------------------- the app drawer, grown out of the search bar
fn sp_x -> i64
  ret (gget(G_W) - SP_W) / 2
endfn
fn sp_y -> i64
  ret gget(G_H) - TASKBAND - SP_H
endfn
fn draw_start fb:buf
  ink = th_ink()
  mut = th_muted()
  x = sp_x()
  oy = mo_px(mo.st_oy)
  y = sp_y() + oy
  desk_panel(x, y, SP_W, SP_H - 6, 236)
  ux_hit(UX_BLOCK, x, y, SP_W, SP_H)
  ql = gget(G_QLEN)
  k = T_PINNED
  if ql != 0
    k = T_RESULTS
  end
  r = t_btn(x + 36, y + 24, k, ink)
  n = 0
  for a 1 NAPPS
    if app_matches(a, ql) != 0
      nm = T_APP0 + a
      if ql == 0
        c = n % 5
        row = n / 5
        ix = x + 40 + c * 136
        iy = y + 66 + row * 128
        desk_app(a, ix + 24, iy, 72)
        utc(F_SMALL, F_SMALL_ASC, ix + 60, iy + 84, nm, ink)
        ux_hit(UX_PIN + a, ix, iy - 6, 120, 110)
      else
        iy = y + 62 + n * 56
        if n == 0
          sty(8, th_acc(), 40)
          fb2 = static FB
          flat(fb2, x + 28, iy, SP_W - 56, 52)
        end
        desk_app(a, x + 40, iy + 5, 42)
        r = t_body(x + 100, iy + 16, nm, ink)
        ux_hit(UX_PIN + a, x + 28, iy, SP_W - 56, 52)
      end
      n += 1
    end
  end
  for i 0 3
    px = x + SP_W - 390 + i * 124
    desk_btn(UX_POWER + i, px, y + SP_H - 44, 116, T_M_LOCK + i)
  end
endfn

; a look on trial: keep it, or it goes back by itself (apps/look.p)
fn desk_trial
  left = lk_trial()
  if left == 0
    ret
  end
  x = (gget(G_W) - 520) / 2
  y = TOPH + 12
  desk_panel(x, y, 520, 56, 240)
  ux_hit(UX_BLOCK, x, y, 520, 56)
  a = dk(F_SMALL, x + 20, y + 19, AT_PN_TRIAL, th_ink())
  b = dnum(F_SMALL, x + 20 + a, y + 19, left, th_ink())
  dk(F_SMALL, x + 20 + a + b, y + 19, AT_PN_TSEC, th_ink())
  desk_hot(1)
  desk_btn(UX_KEEP, x + 316, y + 13, 90, T_KEEP)
  desk_btn(UX_BACK, x + 414, y + 13, 90, T_UNDO)
endfn

; ---------------------------------------------------------------- what the controls do
; a click on a shell control; 1 if it was one of ours. Called before anything else on the desktop.
fn desk_click id:i64 x:i64 y:i64 -> i64
  if id == UX_KEEP
    r = lk_keep()
    ret 1
  end
  if id == UX_BACK
    r = lk_undo()
    ret 1
  end
  if id == UX_HIVE
    pn_toggle(A_HIVE)
    ret 1
  end
  a = id - UX_AGENT
  if a >= 0
    if a < 5
      pn_toggle(A_HIVE)
      ret 1
    end
  end
  if id == UX_CTL
    pn_toggle(A_CTL)
    ret 1
  end
  if id == UX_NET
    pn_toggle(A_CTL)
    ret 1
  end
  if id == UX_RES
    pn_toggle(A_RES)
    ret 1
  end
  a = id - UX_SCR
  if a >= 0
    if a < NSCR
      wm_screen(a)
      ret 1
    end
  end
  f = gget(G_FOCUS)
  if id == UX_WCLOSE
    wm_close(f)
    ret 1
  end
  if id == UX_WMAX
    wm_toggle_max(f)
    ret 1
  end
  if id == UX_WMIN
    wm_minimise(f)
    ret 1
  end
  ret 0
endfn
