; desk.p: the desktop's four bars, the app drawer and the three panels (Hive, System controls, System resources).
; The bars run past the screen edges so nothing floats. Every control registers a hit region (ux.p) and does
; something real; what cannot work yet is dimmed and says why. Compact P-Type (lowered by `p op`).
const G_FLY 50
const FLY_HIVE 1
const FLY_CTL 2
const FLY_RES 3
const UX_HIVE 200
const UX_HRUN 201
const UX_HALLOW 206
const UX_HDENY 207
const UX_HVEGA 208
const UX_TILE 210
const UX_BRIGHT 216
const UX_SKIN 217
const UX_UNDO 220
const UX_CSET 221
const UX_RES 222
const UX_CTL 223
const UX_TASK 224
const UX_LOCKB 225
const UX_END 230
const UX_WCLOSE 250
const UX_WMAX 251
const UX_WMIN 252
const PINS 7
const UX_SCR 260
const SCRW 136      ; the four screen buttons in the top left bar
static DKH 512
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
    desk_box(x, y, w, 30, th_acc(), 9)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, 0xffffff)
  else
    desk_card(x, y, w, 30, 9)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, th_ink())
  end
  ; the pressable area is 32 px even where the button is drawn a little smaller
  ux_hit(id, x, y - 1, w, 32)
endfn
fn desk_hot v:i64
  s = static DKS
  s.u64[0] = v
endfn

; paint load, sampled six ticks apart, for the resources panel and the quick panel
fn desk_tick
  if gget(G_TICK) % 6 != 0
    ret
  end
  mode_follow()
  h = static DKH
  s = static DKS
  n = s.u64[1]
  if sys_get(SYS_OK) != 0
    h.u64[n % 60] = sys_get(SYS_LOAD)
  else
    h.u64[n % 60] = task_total_paint()
  end
  s.u64[1] = n + 1
endfn
; app memory in KB, over every open window
fn desk_mem -> i64
  t = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      t += app_mem(wget(i, W_APP), i)
    end
  end
  ret (t + 1023) / 1024
endfn
fn desk_open -> i64
  n = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if wm_dying(i) == 0
        n += 1
      end
    end
  end
  ret n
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
      desk_box(bx + 4, 13, 24, 28, th_acc(), 9)
      v = dnum(F_SMALL, bx + 12, 18, n + 1, 0xffffff)
    else
      desk_card(bx + 4, 13, 24, 28, 9)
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
    desk_box(x, 16, 22, 22, 0xe5566d, 8)
    desk_box(x + 30, 16, 22, 22, th_acc(), 8)
    desk_box(x + 60, 16, 22, 22, 0x5b4c52, 8)
    for i 0 9
      sty(1, 0xffffff, 256)
      flat(fb, x + 7 + i, 23 + i, 2, 2)
      flat(fb, x + 15 - i, 23 + i, 2, 2)
    end
    desk_box(x + 36, 22, 10, 10, 0xffffff, 2)
    desk_box(x + 38, 24, 6, 6, th_acc(), 1)
    desk_box(x + 66, 26, 10, 2, 0xffffff, 1)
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
  if gget(G_FLY) == FLY_HIVE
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
          sty(12, 0x240a10, 225)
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
  fl = gget(G_FLY)
  if fl == FLY_CTL
    desk_card(x + 12, y + 10, 108, 42, 12)
  end
  if fl == FLY_RES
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
          sty(12, th_acc(), 40)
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

; ---------------------------------------------------------------- the Hive panel
fn desk_hive
  fb = static FB
  ink = th_ink()
  mut = th_muted()
  W = gget(G_W)
  x = W - 470
  h = 520
  desk_panel(x, TOPH - 30, 500, h + 30, 236)
  ux_hit(UX_BLOCK, x, TOPH, 470, h)
  y = TOPH + 14
  desk_heading(x + 24, y, T_HIVE)
  r = t_small(x + 24, y + 38, T_HIVE_SUB, mut)
  have = agx_have()
  pend = agx_pending()
  for i 0 5
    ry = y + 64 + i * 66
    desk_card(x + 14, ry, 442, 60, 14)
    agent_sprite(i, agent_mood(i), x + 22, ry + 6)
    r = t_btn(x + 80, ry + 9, T_AG0 + i, ink)
    r = t_small(x + 80, ry + 33, T_AGD0 + i, mut)
    if have == 0
      r = t_small(x + 370, ry + 22, T_HIVE_NONE, mut)
    else
      desk_btn(UX_HRUN + i, x + 372, ry + 15, 72, T_RUN)
    end
  end
  ry = y + 398
  if pend != 0
    desk_card(x + 14, ry, 442, 58, 14)
    desk_box(x + 14, ry + 12, 3, 34, th_acc(), 1)
    r = t_small(x + 30, ry + 21, T_HIVE_ASK, ink)
    desk_hot(1)
    desk_btn(UX_HALLOW, x + 256, ry + 14, 90, T_ALLOW)
    desk_btn(UX_HDENY, x + 354, ry + 14, 90, T_DENY)
  else
    if have != 0
      r = t_small(x + 30, ry + 12, T_HIVE_LEDGER, mut)
      v = dnum(F_SMALL, x + 30, ry + 32, agx_ledger(), ink)
      k = T_HIVE_OK
      if agx_verify() != 0
        k = T_HIVE_BROKEN
      end
      r = t_small(x + 80, ry + 32, k, ink)
    else
      r = t_small(x + 30, ry + 20, T_HIVE_ABSENT, mut)
    end
  end
  desk_card(x + 14, y + 464, 442, 34, 12)
  ic(6, x + 28, y + 471, 20, th_acc())
  r = t_small(x + 60, y + 474, T_HIVE_VEGA, mut)
  ux_hit(UX_HVEGA, x + 14, y + 464, 442, 34)
endfn

; ---------------------------------------------------------------- system controls
fn desk_tile i:i64 x:i64 y:i64
  on = 0
  icon = 12
  if i == 0
    on = ss_get(S_NIGHT)
    icon = 14
  end
  if i == 1
    on = ss_get(S_REDUCE)
    icon = 17
  end
  if i == 2
    on = ss_get(S_CONTRAST)
    icon = 12
  end
  if i == 3
    on = 1 - ss_get(S_DARK)
    icon = 12
  end
  if i == 4
    on = 1 - imin(pref_get(P_NOLAVA), 1)
    icon = 6
  end
  if i == 5
    on = ss_get(S_CLOCK24)
    icon = 9
  end
  fg = th_ink()
  if on != 0
    desk_box(x, y, 140, 62, th_acc(), 14)
    fg = 0xffffff
  else
    desk_card(x, y, 140, 62, 14)
  end
  ic(icon, x + 12, y + 9, 20, fg)
  r = t_small(x + 12, y + 38, T_C0 + i, fg)
  ux_hit(UX_TILE + i, x, y, 140, 62)
  if i == 3
    if ss_get(S_THEME) == 2
      ux_off(x, y, 140, 62, T_W_MARBLE)
    end
  end
endfn
fn desk_controls
  fb = static FB
  ink = th_ink()
  mut = th_muted()
  W = gget(G_W)
  H = gget(G_H)
  x = W - 470
  h = 520
  y = H - TASKBAND - h
  desk_panel(x, y, 500, h + 30, 236)
  ux_hit(UX_BLOCK, x, y, 470, h)
  desk_heading(x + 24, y + 16, T_CONTROLS)
  for i 0 6
    desk_tile(i, x + 18 + (i % 3) * 148, y + 60 + (i / 3) * 70)
  end
  ; brightness works; volume and radios wait for their drivers and say so
  ic(12, x + 24, y + 211, 22, ink)
  br = ss_get(S_BRIGHT)
  desk_bar(x + 62, y + 219, 330, br)
  desk_box(x + 52 + 330 * br / 100, y + 212, 20, 20, 0xffffff, 10)
  v = dnum(F_SMALL, x + 412, y + 214, br, mut)
  ux_hit(UX_BRIGHT, x + 62, y + 204, 330, 36)
  ic(11, x + 24, y + 247, 22, mut)
  desk_bar(x + 62, y + 255, 330, ss_get(S_VOL))
  ux_off(x + 18, y + 242, 430, 32, T_W_AUDIO)
  ic(10, x + 24, y + 283, 22, mut)
  r = t_small(x + 62, y + 286, T_RADIOS, mut)
  ux_off(x + 18, y + 278, 430, 32, T_W_RADIO)
  r = t_small(x + 24, y + 320, T_THEME, mut)
  for i 0 3
    px = x + 18 + i * 148
    if ss_get(S_THEME) == i
      desk_box(px - 3, y + 341, 146, 62, th_acc(), 14)
    end
    sc = 0x33101a
    if i == 1
      sc = 0x9c12c4
    end
    if i == 2
      sc = 0xf4f1ec
    end
    desk_box(px, y + 344, 140, 56, sc, 12)
    if i == 0
      desk_box(px + 18, y + 372, 70, 22, 0xd2491c, 11)
    end
    if i == 1
      desk_box(px + 10, y + 370, 120, 12, 0xff1c5c, 6)
    end
    if i == 2
      desk_box(px + 14, y + 370, 112, 5, 0xb8892a, 2)
    end
    ux_hit(UX_SKIN + i, px, y + 344, 140, 56)
    utc(F_SMALL, F_SMALL_ASC, px + 70, y + 408, T_SK0 + i, ink)
  end
  desk_btn(UX_UNDO, x + 18, y + h - 50, 104, T_UNDO)
  if theme_can_undo() == 0
    ux_off(x + 18, y + h - 50, 104, 30, T_W_UNDO)
  end
  desk_btn(UX_CSET, x + 130, y + h - 50, 104, T_APP4)
  for i 0 3
    desk_btn(UX_POWER + i, x + 242 + i * 72, y + h - 50, 68, T_P0 + i)
  end
endfn

; ---------------------------------------------------------------- system resources: what is really running
fn desk_res
  fb = static FB
  ink = th_ink()
  mut = th_muted()
  W = gget(G_W)
  H = gget(G_H)
  x = W - 470
  h = 520
  y = H - TASKBAND - h
  desk_panel(x, y, 500, h + 30, 236)
  ux_hit(UX_BLOCK, x, y, 470, h)
  desk_heading(x + 24, y + 16, T_RESOURCES)
  desk_card(x + 14, y + 58, 442, 120, 14)
  ok = sys_get(SYS_OK)
  k = T_SCREEN
  if ok != 0
    k = T_CPULOAD
  end
  r = t_small(x + 28, y + 68, k, ink)
  hist = static DKH
  s = static DKS
  n = s.u64[1]
  mx = 400000
  if ok != 0
    mx = 100
  end
  for i 0 60
    mx = imax(mx, hist.u64[i])
  end
  cnt = imin(n, 60)
  for i 0 cnt
    idx = n - cnt + i
    bh = hist.u64[idx % 60] * 76 / mx
    bh = imax(bh, 2)
    desk_box(x + 28 + (60 - cnt + i) * 7, y + 168 - bh, 5, bh, th_acc(), 2)
  end
  ; memory, drive, uptime
  if ok != 0
    used = sys_get(SYS_RAMUSED)
    total = imax(sys_get(SYS_RAM), 1)
    r = t_small(x + 26, y + 190, T_RAMUSE, ink)
    v = dnum(F_SMALL, x + 390, y + 190, used, mut)
    desk_bar(x + 26, y + 213, 426, used * 100 / total)
  else
    r = t_small(x + 26, y + 190, T_APPMEM, ink)
    kb = desk_mem()
    v = dnum(F_SMALL, x + 390, y + 190, kb, mut)
    r = t_small(x + 394 + v, y + 190, T_KB, mut)
    desk_bar(x + 26, y + 213, 426, kb * 100 / 4096)
  end
  disk = 0
  if ok != 0
    disk = sys_get(SYS_DISK)
  end
  if disk > 0
    free = sys_get(SYS_DISKFREE)
    r = t_small(x + 26, y + 228, T_DISKFREE, ink)
    v = dnum(F_SMALL, x + 390, y + 228, free / 1024, mut)
    desk_bar(x + 26, y + 251, 426, (disk - free) * 100 / disk)
  else
    r = t_small(x + 26, y + 228, T_DRIVE, ink)
    used = vfs_used() / 1024
    v = dnum(F_SMALL, x + 390, y + 228, used, mut)
    r = t_small(x + 394 + v, y + 228, T_KB, mut)
    desk_bar(x + 26, y + 251, 426, vfs_used() * 100 / 1048576)
  end
  r = t_small(x + 26, y + 266, T_UPTIME, ink)
  secs = gget(G_TICK) * 33 / 1000
  if ok != 0
    secs = sys_get(SYS_UP)
  end
  v = dnum(F_SMALL, x + 330, y + 266, secs, mut)
  r = t_small(x + 336 + v, y + 266, T_SECS, mut)
  r = t_small(x + 26, y + 296, T_OPEN, mut)
  row = 0
  for i 1 WMAXW
    if row < 4
      if wget(i, W_USED) != 0
        if wm_dying(i) == 0
          ry = y + 318 + row * 38
          desk_card(x + 14, ry, 442, 34, 9)
          a = wget(i, W_APP)
          r = t_small(x + 28, ry + 9, T_APP0 + a, ink)
          kb = (app_mem(a, i) + 1023) / 1024
          v = dnum(F_SMALL, x + 270, ry + 9, kb, mut)
          r = t_small(x + 274 + v, ry + 9, T_KB, mut)
          desk_btn(UX_END + i, x + 388, ry + 2, 60, T_END)
          row += 1
        end
      end
    end
  end
  if row == 0
    r = t_small(x + 28, y + 326, T_NOTHING, mut)
  end
  desk_btn(UX_TASK, x + 14, y + h - 44, 442, T_APP9)
endfn

fn desk_fly
  f = gget(G_FLY)
  if f == FLY_HIVE
    desk_hive()
  end
  if f == FLY_CTL
    desk_controls()
  end
  if f == FLY_RES
    desk_res()
  end
endfn

; ---------------------------------------------------------------- what the controls do
fn desk_toggle_fly n:i64
  gset(G_START, 0)
  gset(G_MENU, 0)
  if gget(G_FLY) == n
    gset(G_FLY, 0)
  else
    gset(G_FLY, n)
  end
endfn
; a click on a shell control; 1 if it was one of ours. Called before anything else on the desktop.
fn desk_click id:i64 x:i64 y:i64 -> i64
  open = gget(G_FLY)
  if id == UX_HIVE
    desk_toggle_fly(FLY_HIVE)
    ret 1
  end
  a = id - UX_AGENT
  if a >= 0
    if a < 5
      desk_toggle_fly(FLY_HIVE)
      ret 1
    end
  end
  if id == UX_CTL
    desk_toggle_fly(FLY_CTL)
    ret 1
  end
  if id == UX_NET
    desk_toggle_fly(FLY_CTL)
    ret 1
  end
  if id == UX_RES
    desk_toggle_fly(FLY_RES)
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
  if open == 0
    ret 0
  end
  a = id - UX_HRUN
  if a >= 0
    if a < 5
      agx_run(a)
      ret 1
    end
  end
  if id == UX_HALLOW
    agx_approve(1)
    ret 1
  end
  if id == UX_HDENY
    agx_approve(0)
    ret 1
  end
  if id == UX_HVEGA
    gset(G_FLY, 0)
    launch(6)
    ret 1
  end
  a = id - UX_TILE
  if a >= 0
    if a < 6
      if a == 0
        set_flip(S_NIGHT)
      end
      if a == 1
        set_flip(S_REDUCE)
        mo_speed_set(1 + ss_get(S_REDUCE) * 11)
      end
      if a == 2
        set_flip(S_CONTRAST)
      end
      if a == 3
        ss_put(S_AUTO, 0)
        set_flip(S_DARK)
      end
      if a == 4
        toggle_pref(P_NOLAVA)
      end
      if a == 5
        set_flip(S_CLOCK24)
      end
      ret 1
    end
  end
  if id == UX_BRIGHT
    bx = gget(G_W) - 470 + 62
    ss_put(S_BRIGHT, clamp((x - bx) * 100 / 330, 20, 100))
    ret 1
  end
  a = id - UX_SKIN
  if a >= 0
    if a < 3
      theme_set(a)
      ret 1
    end
  end
  if id == UX_UNDO
    theme_undo()
    ret 1
  end
  if id == UX_CSET
    gset(G_FLY, 0)
    launch(4)
    ret 1
  end
  if id == UX_TASK
    gset(G_FLY, 0)
    launch(9)
    ret 1
  end
  a = id - UX_END
  if a > 0
    if a < WMAXW
      wm_close(a)
      ret 1
    end
  end
  a = id - UX_POWER
  if a >= 0
    if a < 3
      gset(G_FLY, 0)
      power_do(a)
      ret 1
    end
  end
  if id == UX_BLOCK
    ret 1
  end
  ; anywhere else only closes the panel
  gset(G_FLY, 0)
  ret 1
endfn
