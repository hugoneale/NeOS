; desk.p: the desktop's four bars and the app drawer. The panels they open are in apps/panels.p.
; Two floating bars, as in the Milestone 2 pictures. Every control registers a hit region (ux.p) and does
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
const UX_PANELB 274
const UX_DTAB 280
const UX_DFILE 290
const UX_DSET 300
; which tab of the app drawer shows
const G_DTAB 50
const BARX 19
static DRF 128
static DRN 64
static DRT 128
const UX_BACK 271
const SCRW 136      ; the four screen buttons in the top left bar
static DKS 32

; an app in the bars and the drawer: the one tile there is (apps/sdk.p)
fn desk_app a:i64 x:i64 y:i64 s:i64
  app_tile(a, x, y, s)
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

; ---------------------------------------------------------------- the top bar: the app and its menus, the screens, the Hive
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
  W = gget(G_W)
  desk_panel(BARX, 6, W - 2 * BARX, 44, 190)
  mx = static MX
  mark(fb, BARX + 26, 27)
  ux_hit(UX_MENUT, BARX, 6, 48, 44)
  mx.u64[0] = BARX
  r = t_btn(BARX + 56, 16, k, ink)
  x = BARX + 56 + utw(F_BTN, k) + 14
  open = gget(G_MENU)
  for m 1 6
    nm = menu_name(m)
    mw = utw(F_SMALL, nm) + 24
    mx.u64[m] = x
    if open == m + 1
      rrect(x, 12, mw, 32, pk(8, ink, 30))
    end
    r = t_small(x + 12, 18, nm, ink)
    ux_hit(UX_MENUT + m, x, 8, mw, 40)
    x += mw
  end
  ; virtual screens: the one showing is filled, a dot marks one with windows on it
  x += 10
  now = wm_screen_now()
  for n 0 NSCR
    bx = x + n * 34
    if n == now
      desk_box(bx + 4, 14, 24, 28, th_acc(), 8)
      v = dnum(F_SMALL, bx + 12, 18, n + 1, 0xffffff)
    else
      desk_card(bx + 4, 14, 24, 28, 8)
      v = dnum(F_SMALL, bx + 12, 18, n + 1, ink)
      if wm_screen_used(n) != 0
        desk_box(bx + 12, 44, 8, 3, th_acc(), 1)
      end
      ux_hit(UX_SCR + n, bx, 10, 32, 34)
    end
  end
  x += SCRW + 4
  ; a full-screen window has no title bar of its own: its buttons are here
  if full == 1
    draw_winbtns(fb, x, 9, 140)
    ux_hit(UX_WMIN, x + 10, 11, 42, 34)
    ux_hit(UX_WMAX, x + 56, 11, 42, 34)
    ux_hit(UX_WCLOSE, x + 100, 11, 40, 34)
  end
endfn

; the right half: the Hive with its agents, then the panels that belong to it
fn desk_topright
  ink = th_ink()
  W = gget(G_W)
  x = W - BARX - 10
  for i 0 4
    a = A_VEGA
    if i == 1
      a = A_JEPA
    end
    if i == 2
      a = A_DEV
    end
    if i == 3
      a = A_PERS
    end
    px = x - (4 - i) * 42
    if pn_shown(a) != 0
      rrect(px + 2, 11, 36, 34, pk(8, th_acc(), 60))
    end
    ic(app_glyph(a), px + 9, 17, 22, ink)
    ux_hit(UX_PANELB + i, px, 10, 40, 36)
  end
  ax = x - 4 * 42 - 8 - 5 * 46
  for i 0 5
    agent_sprite(i, agent_mood(i), ax + i * 46, 3)
    ux_hit(UX_AGENT + i, ax + i * 46, 8, 46, 40)
  end
  st = T_HIVE_OFF
  hu = HUE_ORANGE
  if agx_have() != 0
    st = T_HIVE_ON
    hu = HUE_GREEN
    if agx_pending() != 0
      st = T_HIVE_ASK1
      hu = HUE_PINK
    end
  end
  pw = utw(F_SMALL, T_HIVE) + utw(F_SMALL, st) + 52
  px = ax - pw - 10
  rrect(px, 12, pw, 32, pk(16, ink, 24))
  if pn_shown(A_HIVE) != 0
    rrect(px, 12, pw, 32, pk(16, th_acc(), 60))
  end
  rrect(px + 14, 24, 8, 8, pk(4, hue_deep(hu), 256))
  r = t_small(px + 30, 19, T_HIVE, ink)
  r = t_small(px + 36 + utw(F_SMALL, T_HIVE), 19, st, ink)
  ux_hit(UX_HIVE, px, 10, pw, 36)
endfn

; ---------------------------------------------------------------- the bottom bar: pinned apps, search, system
; its side margin: as in the picture on a wide screen, less on a small one
fn dock_mx -> i64
  ret clamp((gget(G_W) - 1240) / 7, 10, 96)
endfn

fn desk_bottom
  fb = static FB
  ink = th_ink()
  mut = th_muted()
  W = gget(G_W)
  H = gget(G_H)
  y = H - TASKBAND + 4
  mx0 = dock_mx()
  desk_panel(mx0, y, W - 2 * mx0, 52, 190)
  mxp = gget(G_MX)
  myp = gget(G_MY)
  f = gget(G_FOCUS)
  for i 0 PINS
    a = i + 1
    ix = mx0 + 12 + i * 52
    desk_app(a, ix, y + 6, 38)
    ux_hit(UX_DOCK + a, ix - 5, y + 2, 48, 48)
    id = wm_find(a)
    if id != 0
      pw = 8
      if id == f
        pw = 20
      end
      desk_box(ix + 19 - pw / 2, y + 46, pw, 3, th_acc(), 1)
    end
    if myp >= y
      if mxp >= ix - 5
        if mxp < ix + 43
          dock_tip(ix + 19, y, T_APP0 + a)
        end
      end
    end
  end
  gx = mx0 + 12 + PINS * 52
  rrect(gx, y + 12, 1, 28, pk(0, ink, 90))
  ; every app: the same drawer as the search field
  for i 0 9
    rrect(gx + 16 + i % 3 * 9, y + 14 + i / 3 * 9, 5, 5, pk(2, ink, 230))
  end
  ux_hit(UX_START, gx + 8, y + 6, 40, 40)
  ; search
  sx = sb_x()
  bw = sb_w()
  drawer = gget(G_START)
  if drawer != 0
    halo(sx, y + 6, bw, 40, (20 << 16) | 10, (200 << 24) | hue_deep(HUE_BLUE))
    rrect(sx - 2, y + 4, bw + 4, 44, pk(22, hue_deep(HUE_PINK), 200))
  end
  rrect(sx, y + 6, bw, 40, pk(20, th_card(), 236))
  rrect(sx, y + 6, bw, 40, pk(20, ink, 14))
  ic(19, sx + 14, y + 16, 20, mut)
  ql = gget(G_QLEN)
  if ql == 0
    if drawer != 0
      desk_box(sx + 42, y + 15, 2, 22, th_acc(), 1)
    end
    r = t_small(sx + 46, y + 17, T_SEARCH, mut)
  else
    q = static QB
    s = slice q 0 ql
    v = dtf(F_BODY, sx + 46, y + 15, s, fit(bw - 70, ink))
    desk_box(sx + 48 + v, y + 15, 2, 22, th_acc(), 1)
  end
  ux_hit(UX_SEARCH, sx, y + 6, bw, 40)
  ; network, controls, load at a glance, clock
  cn = clock_str()
  b = static TBC
  sl = slice b 0 cn
  cwid = tbuf_w(F_BTN, sl)
  rx = W - mx0 - 16
  udyn(F_BTN, rx - cwid, y + 15 + F_BTN_ASC, sl, ink)
  ux_hit(UX_CLOCK, rx - cwid - 8, y + 6, cwid + 18, 40)
  lx = rx - 90 - 134
  if pn_shown(A_RES) != 0
    rrect(lx - 4, y + 4, 126, 44, pk(8, th_acc(), 60))
  end
  r = utx(F_TINY, F_TINY_ASC, lx + 4, y + 5, T_LOAD, ink)
  load = 0
  mem = 0
  ; measured by the kernel; empty where nothing measures (never a made-up number)
  if sys_get(SYS_OK) != 0
    load = sys_get(SYS_LOAD)
    mem = sys_get(SYS_RAMUSED) * 100 / imax(sys_get(SYS_RAM), 1)
  end
  pn_curve(lx + 4, y + 23, (110 << 16) | 16, 0, 100, HUE_GREEN)
  rrect(lx + 4, y + 42, 110, 3, pk(1, ink, 40))
  if mem > 0
    rrect(lx + 4, y + 42, 110 * mem / 100, 3, pk(1, hue_deep(HUE_VIOLET), 256))
  end
  ux_hit(UX_RES, lx - 4, y + 4, 126, 44)
  gx = lx - 50
  if pn_shown(A_CTL) != 0
    rrect(gx, y + 8, 38, 36, pk(8, th_acc(), 60))
  end
  ic(4, gx + 8, y + 15, 22, ink)
  ux_hit(UX_CTL, gx, y + 6, 40, 40)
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
    al = 70
    if i < lit
      al = 235
    end
    bh = i * 4 + 6
    rrect(gx - 34 + i * 7, y + 35 - bh, 4, bh, pk(1, ink, al))
  end
  ux_hit(UX_NET, gx - 42, y + 6, 40, 40)
endfn

; the name of a pinned app, above it
fn dock_tip cx:i64 y:i64 k:i64
  lw = utw(F_SMALL, k) + 24
  lx = imax(cx - lw / 2, 4)
  rrect(lx, y - 36, lw, 28, pk(8, 0x240a10, 225))
  utc(F_SMALL, F_SMALL_ASC, lx + lw / 2, y - 30, k, 0xffffff)
endfn

; ---------------------------------------------------------------- the app drawer, above the search field
; what each tab holds: 0 all, 1 apps, 2 files, 3 settings, 4 web (waits for the browser)
fn sp_x -> i64
  ret (gget(G_W) - SP_W) / 2
endfn
fn sp_y -> i64
  ret gget(G_H) - TASKBAND - SP_H - 4
endfn

fn dr_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; 1 when the search text stands somewhere in s
fn dr_has s:buf -> i64
  q = static QB
  ql = gget(G_QLEN)
  n = len(s)
  at = 0
  while at + ql <= n
    good = 1
    for k 0 ql
      if dr_low(s[at + k]) != dr_low(q[k])
        good = 0
      end
    end
    if good != 0
      ret 1
    end
    at += 1
  end
  ret 0
endfn

; the files the drawer shows, into DRF: those that match, or the ones used last; at most mx, returns how many
fn dr_files mx:i64 -> i64
  f = static DRF
  nb = static DRN
  bin = files_path(AT_P_BIN)
  ql = gget(G_QLEN)
  n = 0
  for i 2 VMAXINO
    ok = 0
    if vfs_kind(i) == VKIND_FILE
      ok = 1
      if ql != 0
        nl = vfs_name(i, nb)
        s = slice nb 0 nl
        ok = dr_has(s)
      end
      if ok != 0
        if bin != 0
          if vfs_is_under(i, bin) != 0
            ok = 0
          end
        end
      end
    end
    if ok != 0
      ; newest first
      p = n
      while p > 0
        if vfs_time(f.u64[p - 1]) >= vfs_time(i)
          break
        end
        if p < mx
          f.u64[p] = f.u64[p - 1]
        end
        p -= 1
      end
      if p < mx
        f.u64[p] = i
        n = imin(n + 1, mx)
      end
    end
  end
  ret n
endfn

fn dr_set_has i:i64 -> i64
  if gget(G_QLEN) == 0
    ret 1
  end
  b = static ATB
  n = atext(AT_ST_SYSTEM + i)
  s = slice b 0 n
  ret dr_has(s)
endfn

fn dr_open_file ino:i64
  gset(G_START, 0)
  gset(G_QLEN, 0)
  if file_kind(ino) == 2
    app_open_file(A_IMG, ino)
  else
    app_open_file(A_EDIT, ino)
  end
endfn

; Enter: the first thing on the list
fn dr_go
  ql = gget(G_QLEN)
  tab = gget(G_DTAB)
  if tab < 2
    for a 1 NAPPS
      if app_matches(a, ql) != 0
        launch(a)
        ret
      end
    end
  end
  if tab != 1
    if tab != 2
      for i 0 9
        if dr_set_has(i) != 0
          settings_open(i)
          ret
        end
      end
    end
    if tab != 3
      if dr_files(1) != 0
        f = static DRF
        dr_open_file(f.u64[0])
      end
    end
  end
endfn

; a row of results: the first one is what Enter opens
fn dr_row id:i64 x:i64 y:i64 first:i64
  if first == 0
    rrect(x, y, 580, 44, pk(8, th_acc(), 40))
    rrect(x, y + 10, 3, 24, pk(1, th_acc(), 256))
  end
  ux_hit(id, x, y, 580, 44)
endfn

; a file as a small sheet of paper with its first lines on it, or a picture
fn dr_file i:i64 x:i64 y:i64
  f = static DRF
  ino = f.u64[i]
  nb = static DRN
  hu = HUE_ORANGE
  k = file_kind(ino)
  if k == 2
    hu = HUE_PINK
  end
  rrect(x, y, 112, 76, pk(8, hue_pale(hu), 256))
  rrect(x, y, 112, 76, pk(8, hue_deep(hu), 16))
  if k == 2
    ic(8, x + 40, y + 22, 32, hue_deep(hu))
  else
    tb = static DRT
    n = afs_read(ino, 0, tb, 120)
    a = 0
    for ln 0 3
      e = a
      while e < n
        if tb[e] == 10
          break
        end
        e += 1
      end
      m = imin(e - a, 40)
      if m > 0
        s = slice tb a m
        dtf(F_TINY, x + 8, y + 8 + ln * 20, s, fit(96, th_ink()))
      end
      a = imin(e + 1, n)
    end
  end
  nl = vfs_name(ino, nb)
  s = slice nb 0 nl
  tw = imin(dtw(F_TINY, s), 112)
  dtf(F_TINY, x + (112 - tw) / 2, y + 80, s, fit(114, th_ink()))
  ux_hit(UX_DFILE + i, x, y, 112, 98)
endfn

fn draw_start fb:buf
  ink = th_ink()
  mut = th_muted()
  x = sp_x()
  y = sp_y() + mo_px(mo.st_oy)
  desk_panel(x, y, SP_W, SP_H, 240)
  ux_hit(UX_BLOCK, x, y, SP_W, SP_H)
  rrect(x + 8, y + 8, SP_W - 16, SP_H - 16, pk(12, th_card(), 170))
  ql = gget(G_QLEN)
  tab = gget(G_DTAB)
  bx = x + 24
  r = t_btn(bx, y + 16, T_DRAWER, ink)
  k = AT_DR_SUB
  if ql != 0
    k = AT_DR_SUB2
  end
  dk(F_TINY, bx, y + 40, k, mut)
  tx = x + SP_W - 24 - 420
  rrect(tx, y + 18, 420, 36, pk(18, ink, 16))
  for i 0 5
    col = ink
    if i == tab
      rrect(tx + i * 84 + 2, y + 20, 80, 32, pk(16, th_acc(), 256))
      col = 0xffffff
    end
    dkc(F_SMALL, tx + i * 84, 84, y + 27, AT_DR_T0 + i, col)
    if i < 4
      ux_hit(UX_DTAB + i, tx + i * 84, y + 19, 84, 34)
    else
      ux_off(tx + i * 84, y + 19, 84, 34, T_W_WEB)
    end
  end
  rrect(x + 8, y + 64, SP_W - 16, 1, pk(0, th_line(), 256))
  top = y + 76
  grid = 0
  if ql == 0
    if tab < 2
      grid = 1
    end
  end
  if grid != 0
    gy = top
    if tab == 0
      r = t_btn(bx, top, T_PINNED, ink)
      for i 0 4
        a = 1
        if i == 1
          a = A_TERM
        end
        if i == 2
          a = A_VEGA
        end
        if i == 3
          a = A_HIVE
        end
        cx = bx + i * 148
        rrect(cx, top + 28, 136, 84, pk(12, ink, 10))
        desk_app(a, cx + 46, top + 36, 44)
        utc(F_TINY, F_TINY_ASC, cx + 68, top + 88, T_APP0 + a, ink)
        ux_hit(UX_PIN + a, cx, top + 28, 136, 84)
      end
      gy = top + 126
    end
    r = t_btn(bx, gy, T_ALLAPPS, ink)
    n = 0
    for a 1 NAPPS
      show = 1
      if tab == 0
        ; the favourites are already above
        if a == A_FILES
          show = 0
        end
        if a == A_TERM
          show = 0
        end
        if a == A_VEGA
          show = 0
        end
        if a == A_HIVE
          show = 0
        end
      end
      if show != 0
        ix = bx + n % 5 * 118
        iy = gy + 34 + n / 5 * 96
        desk_app(a, ix + 32, iy, 48)
        utc(F_TINY, F_TINY_ASC, ix + 56, iy + 56, T_APP0 + a, ink)
        ux_hit(UX_PIN + a, ix, iy - 6, 114, 86)
        n += 1
      end
    end
  else
    n = 0
    if tab < 2
      for a 1 NAPPS
        if app_matches(a, ql) != 0
          if n < 9
            iy = top + n * 48
            dr_row(UX_PIN + a, bx, iy, n)
            desk_app(a, bx + 12, iy + 6, 32)
            r = t_body(bx + 60, iy + 12, T_APP0 + a, ink)
            n += 1
          end
        end
      end
    end
    want = 0
    if tab == 0
      want = 1
    end
    if tab == 3
      want = 1
    end
    if want != 0
      for i 0 9
        if dr_set_has(i) != 0
          if n < 9
            iy = top + n * 48
            dr_row(UX_DSET + i, bx, iy, n)
            ic(set_glyph(i), bx + 16, iy + 10, 24, hue_deep(HUE_BLUE))
            dk(F_BODY, bx + 60, iy + 12, AT_ST_SYSTEM + i, ink)
            dkr(F_TINY, bx + 566, iy + 15, AT_DR_INSET, mut)
            n += 1
          end
        end
      end
    end
    if tab == 2
      n = dr_files(9)
      f = static DRF
      nb = static DRN
      for i 0 n
        iy = top + i * 48
        dr_row(UX_DFILE + i, bx, iy, i)
        ino = f.u64[i]
        ic(5, bx + 16, iy + 10, 24, hue_deep(HUE_ORANGE))
        nl = vfs_name(ino, nb)
        s = slice nb 0 nl
        dtf(F_BODY, bx + 60, iy + 12, s, fit(300, ink))
        pl = vfs_name(vfs_parent(ino), nb)
        s = slice nb 0 pl
        dsr(F_TINY, bx + 566, iy + 15, s, mut)
      end
    end
    if n == 0
      dk(F_BODY, bx, top + 12, AT_DR_NONE, mut)
    end
  end
  ; the right column: files, and the ways to leave
  rx = x + SP_W - 24 - 236
  rrect(rx - 20, y + 65, 1, SP_H - 74, pk(0, th_line(), 256))
  if tab != 2
    dk(F_BTN, rx, top, AT_DR_RECENT, ink)
    n = dr_files(4)
    for i 0 n
      dr_file(i, rx + i % 2 * 124, top + 30 + i / 2 * 112)
    end
    if n == 0
      dk(F_SMALL, rx, top + 34, AT_DR_NOFILE, mut)
    end
  end
  qy = y + SP_H - 150
  rrect(rx, qy, 236, 1, pk(0, th_line(), 256))
  dk(F_BTN, rx, qy + 14, AT_DR_QUICK, ink)
  for i 0 3
    hu = HUE_ORANGE
    g = 21
    if i == 1
      hu = HUE_GREEN
      g = 40
    end
    if i == 2
      hu = HUE_PINK
      g = 18
    end
    px = rx + i * 80
    tile(g, px + 16, qy + 46, 44, hu)
    utc(F_TINY, F_TINY_ASC, px + 38, qy + 98, T_P0 + i, ink)
    ux_hit(UX_POWER + i, px, qy + 42, 76, 78)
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
  a = id - UX_PANELB
  if a >= 0
    if a < 4
      if a == 0
        pn_toggle(A_VEGA)
      else
        pn_toggle(A_JEPA + a - 1)
      end
      ret 1
    end
  end
  if gget(G_START) != 0
    a = id - UX_DTAB
    if a >= 0
      if a < 4
        gset(G_DTAB, a)
        ret 1
      end
    end
    a = id - UX_DFILE
    if a >= 0
      if a < 9
        fl = static DRF
        dr_open_file(fl.u64[a])
        ret 1
      end
    end
    a = id - UX_DSET
    if a >= 0
      if a < 9
        gset(G_START, 0)
        settings_open(a)
        ret 1
      end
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
