; switch.p: moving between windows, as in Windows 11. Alt+Tab, Task View and virtual desktops, the previews over the taskbar,
; the menu of a window (Alt+Space or the right button on its title), show desktop, and moving or sizing with the keys.
; Small pictures of the windows are taken when one of these opens. Compact P-Type (lowered by `p op`).

const UX_ALT 470
const UX_TV 500
const UX_DK 520
const UX_PV 540
const UX_MI 560
const UX_X 600      ; the close button of a card or a desktop: UX_X + the id of what it closes - UX_SA

; ---------------------------------------------------------------- small pictures
const WPW 320
const WPH 200
static WTS 128      ; by window: width << 16 | height of its picture, 0 none
static WTD 128      ; 1: still to be sent to the graphics card
fn th_cx id:i64 -> i64
  ret 120 + ((id - 1) % 3) * WPW
endfn
fn th_cy id:i64 -> i64
  ret ((id - 1) / 3) * WPH
endfn
; draw window id where it would stand, by itself, and keep it small
fn th_take id:i64
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  x = wget(id, W_X)
  y = wget(id, W_Y)
  w = wget(id, W_W)
  h = wget(id, W_H)
  if wm_docked(id) != 0
    x = dock_x(id, w, 0)
  end
  w = clamp(w, 64, W)
  h = clamp(h, 64, H)
  x = clamp(x, 0, W - w)
  y = clamp(y, 0, H - h)
  ox = mo_px(mo.win_x + id)
  oy = mo_px(mo.win_y + id)
  ow = mo_px(mo.win_w + id)
  oh = mo_px(mo.win_h + id)
  oo = mo_px(mo.win_oy + id)
  oa = mo_target(mo.win_a + id) >> 16
  mo_set(mo.win_x + id, x)
  mo_set(mo.win_y + id, y)
  mo_set(mo.win_w + id, w)
  mo_set(mo.win_h + id, h)
  mo_set(mo.win_oy + id, 0)
  mo_set(mo.win_a + id, 255)
  sty(0, ui_glass(), 256)
  flat(fb, x, y, w, h)
  draw_window(fb, id)
  mo_set(mo.win_x + id, ox)
  mo_set(mo.win_y + id, oy)
  mo_set(mo.win_w + id, ow)
  mo_set(mo.win_h + id, oh)
  mo_set(mo.win_oy + id, oo)
  mo_set(mo.win_a + id, oa)
  tw = WPW
  th = h * WPW / w
  if th > WPH
    th = WPH
    tw = w * WPH / h
  end
  b = static THB
  cx = th_cx(id)
  cy = th_cy(id)
  for py 0 th
    y0 = y + py * h / th
    y1 = imin(y0 + h / th / 2, H - 1)
    for px 0 tw
      x0 = x + px * w / tw
      x1 = imin(x0 + w / tw / 2, W - 1)
      a = mix(fb.u32[y0 * W + x0], fb.u32[y0 * W + x1], 128)
      c = mix(fb.u32[y1 * W + x0], fb.u32[y1 * W + x1], 128)
      b.u32[(cy + py) * 1080 + cx + px] = mix(a, c, 128)
    end
  end
  s = static WTS
  s.u64[id] = (tw << 16) | th
  d = static WTD
  d.u64[id] = 1
endfn
; called before anything of the frame is drawn
fn th_capture
  if ov(10) == 0
    ret
  end
  ov_set(10, 0)
  g = gq_on()
  gq_set(0, 0)
  n = ux_mark()
  gsel = gget(G_SEL)
  for i 1 WMAXW
    s = static WTS
    s.u64[i] = 0
    if wget(i, W_USED) != 0
      if wm_dying(i) == 0
        th_take(i)
      end
    end
  end
  ux_forget(n)
  gset(G_SEL, gsel)
  gq_set(0, g)
endfn
; the picture of window id inside the box, keeping its shape
fn th_draw id:i64 x:i64 y:i64 bw:i64 bh:i64
  s = static WTS
  t = s.u64[id]
  if t == 0
    ret
  end
  tw = t >> 16
  th = t & 0xffff
  dw = bw
  dh = th * bw / tw
  if dh > bh
    dh = bh
    dw = tw * bh / th
  end
  if dw < 1
    ret
  end
  if dh < 1
    ret
  end
  x = x + (bw - dw) / 2
  y = y + (bh - dh) / 2
  cx = th_cx(id)
  cy = th_cy(id)
  fx_rect(x, y, dw, dh, 6)
  if gq_on() != 0
    d = static WTD
    if d.u64[id] != 0
      d.u64[id] = 0
      gq_up(GT_THUMB, (cy * 1080 + cx) * 4, (cx << 16) | cy, t, 4320)
    end
    gq_winthumb(cx, cy, tw * 1024 / dw)
    ret
  end
  fb = static FB
  b = static THB
  W = gget(G_W)
  H = gget(G_H)
  for py 0 dh
    if y + py >= 0
      if y + py < H
        row = (cy + py * th / dh) * 1080 + cx
        for px 0 dw
          if x + px >= 0
            if x + px < W
              cv = cover(sdf(x + px, y + py))
              if cv > 0
                o = (y + py) * W + x + px
                fb.u32[o] = mix(fb.u32[o], b.u32[row + px * tw / dw], imin(cv, 256))
              end
            end
          end
        end
      end
    end
  end
endfn
; 1 while the pointer is over the box
fn over x:i64 y:i64 w:i64 h:i64 -> i64
  dx = gget(G_MX) - x
  dy = gget(G_MY) - y
  if dx < 0
    ret 0
  end
  if dy < 0
    ret 0
  end
  if dx >= w
    ret 0
  end
  if dy >= h
    ret 0
  end
  ret 1
endfn
; a small round close button in the top right corner of a card
fn card_x key:i64 x:i64 y:i64
  rrect(x, y, 24, 24, pk(12, 0xb0596a, 256))
  for i 0 9
    rrect(x + 8 + i, y + 8 + i, 2, 2, pk(0, 0xffffff, 256))
    rrect(x + 8 + i, y + 16 - i, 2, 2, pk(0, 0xffffff, 256))
  end
  ux_hit(UX_X + key - UX_SA, x - 2, y - 2, 28, 28)
endfn
; one window as a card: its name, then its picture. wh = width << 16 | height of the picture, hot = the chosen one
fn card_win key:i64 id:i64 x:i64 y:i64 wh:i64 hot:i64
  w = wh >> 16
  h = wh & 0xffff
  a = wget(id, W_APP)
  lit = hot
  if over(x - 6, y - 4, w + 12, h + 40) != 0
    lit = 1
  end
  if hot != 0
    rrect(x - 8, y - 6, w + 16, h + 44, pk(12, th_acc(), 256))
  end
  rrect(x - 5, y - 3, w + 10, h + 38, pk(10, th_card(), 250))
  app_tile(a, x, y + 2, 20)
  r = t_small(x + 28, y + 4, T_APP0 + a, th_ink())
  th_draw(id, x, y + 30, w, h)
  ux_hit(key, x - 5, y - 3, w + 10, h + 38)
  if lit != 0
    if key >= UX_ALT
      card_x(key, x + w - 20, y - 1)
    end
  end
endfn
; a snap group as one card: its windows side by side as they stand
fn card_group key:i64 g:i64 x:i64 y:i64 wh:i64 hot:i64
  w = wh >> 16
  h = wh & 0xffff
  if hot != 0
    rrect(x - 8, y - 6, w + 16, h + 44, pk(12, th_acc(), 256))
  end
  rrect(x - 5, y - 3, w + 10, h + 38, pk(10, th_card(), 250))
  r = t_small(x, y + 4, T_SW_GROUP, th_ink())
  for i 1 WMAXW
    if grp_of(i) == g
      z = wm_zone_of(i)
      if z != 0
        if wget(i, W_USED) != 0
          x0 = x + w * (z & 15) / 12
          x1 = x + w * ((z >> 4) & 15) / 12
          y0 = y + 30 + h * ((z >> 8) & 15) / 2
          y1 = y + 30 + h * ((z >> 12) & 15) / 2
          th_draw(i, x0 + 1, y0 + 1, x1 - x0 - 2, y1 - y0 - 2)
        end
      end
    end
  end
  ux_hit(key, x - 5, y - 3, w + 10, h + 38)
endfn
fn win_go id:i64
  if wget(id, W_MIN) != 0
    wm_restore(id)
  else
    wm_raise(id)
  end
endfn

; ---------------------------------------------------------------- show desktop, minimise all, the others
static MSET 32
fn visible_here i:i64 -> i64
  if win_here(i) == 0
    ret 0
  end
  if wget(i, W_MIN) != 0
    ret 0
  end
  ret 1
endfn
; put away every window on this desktop but keep; which ones is remembered in slot
fn min_all keep:i64 slot:i64
  m = 0
  for i 1 WMAXW
    if i != keep
      if visible_here(i) != 0
        m = m | (1 << i)
      end
    end
  end
  s = static MSET
  s.u64[slot] = m
  for i 1 WMAXW
    if (m >> i) & 1 != 0
      wm_minimise(i)
    end
  end
endfn
; bring them back, the one that was in front last
fn min_back slot:i64
  s = static MSET
  m = s.u64[slot]
  s.u64[slot] = 0
  loop
    best = 0
    bz = 0x7fffffffffff
    for i 1 WMAXW
      if (m >> i) & 1 != 0
        z = wget(i, W_Z)
        if z < bz
          bz = z
          best = i
        end
      end
    end
    if best == 0
      break
    end
    m = m ^ (1 << best)
    if win_here(best) != 0
      wm_restore(best)
    end
  end
endfn
fn any_visible keep:i64 -> i64
  for i 1 WMAXW
    if i != keep
      if visible_here(i) != 0
        ret 1
      end
    end
  end
  ret 0
endfn
fn show_desktop
  ov_close()
  if any_visible(0) != 0
    min_all(0, 0)
  else
    min_back(0)
  end
endfn
fn wm_others id:i64
  if any_visible(id) != 0
    min_all(id, 1)
  else
    min_back(1)
    wm_raise(id)
  end
endfn

; ---------------------------------------------------------------- virtual desktops
static NDK 8
fn scr_count -> i64
  s = static NDK
  if s.u64[0] == 0
    s.u64[0] = 4
  end
  ret s.u64[0]
endfn
fn scr_new
  s = static NDK
  n = scr_count()
  if n >= 8
    ret
  end
  s.u64[0] = n + 1
  wm_screen(n)
endfn
; close desktop n: its windows go to the one before it
fn scr_close n:i64
  s = static NDK
  c = scr_count()
  if c <= 1
    ret
  end
  to = imax(n - 1, 0)
  cur = wm_screen_now()
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      v = wm_screen_of(i)
      if v == n
        wm_screen_put(i, to)
      end
      if v > n
        wm_screen_put(i, v - 1)
      end
    end
  end
  s.u64[0] = c - 1
  if cur == n
    cur = to
  else
    if cur > n
      cur = cur - 1
    end
  end
  wm_screen_settle(cur)
endfn
fn scr_step d:i64
  n = wm_screen_now() + d
  if n < 0
    ret
  end
  if n >= scr_count()
    ret
  end
  wm_screen(n)
endfn

; ---------------------------------------------------------------- Alt+Tab
static SWL 256      ; a window id, or 1000 + a snap group
static SWN 8
fn swn -> i64
  s = static SWN
  ret s.u64[0]
endfn
fn sw_at k:i64 -> i64
  s = static SWL
  ret s.u64[k]
endfn
fn sw_add v:i64
  s = static SWL
  n = swn()
  if n < 30
    s.u64[n] = v
    c = static SWN
    c.u64[0] = n + 1
  end
endfn
; the windows of this desktop, the last used first, then the snap groups among them
fn sw_build
  c = static SWN
  c.u64[0] = 0
  last = 0x7fffffffffff
  loop
    best = 0
    bz = 0 - 1
    for i 1 WMAXW
      if win_here(i) != 0
        z = wget(i, W_Z) % ZTOP
        if z < last
          if z > bz
            bz = z
            best = i
          end
        end
      end
    end
    if best == 0
      break
    end
    last = bz
    sw_add(best)
  end
  n = swn()
  for k 0 n
    g = grp_of(sw_at(k))
    if grp_size(g) > 1
      have = 0
      for j 0 swn()
        if sw_at(j) == 1000 + g
          have = 1
        end
      end
      if have == 0
        sw_add(1000 + g)
      end
    end
  end
endfn
fn sw_open kind:i64 back:i64
  sw_build()
  n = swn()
  if n == 0
    ret
  end
  ov_close()
  ov_set(0, kind)
  s = 0
  if n > 1
    s = 1
    if gget(G_FOCUS) == 0
      s = 0
    end
    if back != 0
      s = n - 1
    end
  end
  ov_set(2, s)
  ov_set(10, 1)
  gset(G_START, 0)
  gset(G_MENU, 0)
endfn
fn sw_step d:i64
  n = swn()
  if n == 0
    ov_close()
    ret
  end
  ov_set(2, (ov(2) + d + n) % n)
endfn
fn sw_go k:i64
  ov_close()
  if k >= swn()
    ret
  end
  v = sw_at(k)
  if v >= 1000
    grp_restore(v - 1000)
    ret
  end
  if win_here(v) != 0
    win_go(v)
  end
endfn
; Alt+Esc: the window at the back comes to the front
fn sw_cycle
  sw_build()
  f = gget(G_FOCUS)
  for k 0 swn()
    if sw_at(k) == f
      for j 1 swn()
        v = sw_at((k + j) % swn())
        if v < 1000
          if wget(v, W_MIN) == 0
            wm_raise(v)
            ret
          end
        end
      end
    end
  end
endfn
fn sw_draw
  sw_build()
  n = swn()
  if n == 0
    ov_close()
    ret
  end
  if ov(2) >= n
    ov_set(2, n - 1)
  end
  W = gget(G_W)
  H = gget(G_H)
  cols = imin(n, imax((W - 120) / 268, 1))
  rows = (n + cols - 1) / cols
  tw = 240
  th = 150
  if rows * (th + 56) > H - 160
    th = imax((H - 160) / rows - 56, 60)
    tw = th * 8 / 5
  end
  pw = cols * (tw + 28) + 20
  ph = rows * (th + 56) + 24
  px = (W - pw) / 2
  py = (H - ph) / 2
  ux_hit(UX_BLOCK, 0, 0, W, H)
  desk_panel(px, py, pw, ph, 236)
  for k 0 n
    x = px + 10 + (k % cols) * (tw + 28) + 14
    y = py + 22 + (k / cols) * (th + 56)
    v = sw_at(k)
    hot = 0
    if k == ov(2)
      hot = 1
    end
    if v >= 1000
      card_group(UX_ALT + k, v - 1000, x, y, (tw << 16) | th, hot)
    else
      card_win(UX_ALT + k, v, x, y, (tw << 16) | th, hot)
    end
  end
endfn

; ---------------------------------------------------------------- Task View
fn tv_open
  ov_close()
  ov_set(0, OV_TASK)
  ov_set(10, 1)
  ov_set(2, 0)
  gset(G_START, 0)
  gset(G_MENU, 0)
endfn
fn tv_toggle
  if ov(0) == OV_TASK
    ov_close()
  else
    tv_open()
  end
endfn
fn tv_nth k:i64 -> i64
  n = 0
  for i 1 WMAXW
    if win_here(i) != 0
      if n == k
        ret i
      end
      n += 1
    end
  end
  ret 0
endfn
fn tv_count -> i64
  n = 0
  for i 1 WMAXW
    n += win_here(i)
  end
  ret n
endfn
; the desktop as a small box with its windows where they stand
fn tv_desk n:i64 x:i64 y:i64
  W = gget(G_W)
  H = gget(G_H)
  if n == wm_screen_now()
    rrect(x - 4, y - 4, 200, 144, pk(12, th_acc(), 256))
  end
  rrect(x, y, 192, 136, pk(10, th_card(), 250))
  r = t_small(x + 10, y + 7, T_TV_DESK, th_ink())
  v = dnum(F_SMALL, x + 16 + r, y + 7, n + 1, th_ink())
  rrect(x + 6, y + 30, 180, 100, pk(6, th_ink(), 30))
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if wm_dying(i) == 0
        if wm_screen_of(i) == n
          if wget(i, W_MIN) != 1
            dx = clamp(wget(i, W_X) * 180 / W, 0, 170)
            dy = clamp(wget(i, W_Y) * 100 / H, 0, 90)
            dw = clamp(wget(i, W_W) * 180 / W, 10, 180 - dx)
            dh = clamp(wget(i, W_H) * 100 / H, 8, 100 - dy)
            rrect(x + 6 + dx, y + 30 + dy, dw, dh, pk(4, ui_field(), 256))
            app_tile(wget(i, W_APP), x + 6 + dx + dw / 2 - 9, y + 30 + dy + dh / 2 - 9, 18)
          end
        end
      end
    end
  end
  ux_hit(UX_DK + n, x, y, 192, 136)
  if over(x, y, 192, 136) != 0
    if scr_count() > 1
      card_x(UX_DK + n, x + 164, y + 4)
    end
  end
endfn
fn tv_draw
  W = gget(G_W)
  H = gget(G_H)
  ux_hit(UX_BLOCK, 0, TOPH, W, H - TOPH - TASKBAND)
  veil(0, 0, W, H - TASKBAND, 0, (190 << 40) | (190 << 24) | wall_back())
  n = tv_count()
  if n == 0
    utc(F_ROWT, F_ROWT_ASC, W / 2, H / 3, T_TV_EMPTY, on_wall(0xffffff))
  end
  if n != 0
    cols = imin(n, imax((W - 80) / 348, 1))
    rows = (n + cols - 1) / cols
    tw = 320
    th = 200
    room = H - TOPH - TASKBAND - 190
    if rows * (th + 56) > room
      th = imax(room / rows - 56, 60)
      tw = th * 8 / 5
    end
    gx = (W - cols * (tw + 28)) / 2 + 14
    gy = TOPH + 12 + (room - rows * (th + 56)) / 2
    for k 0 n
      id = tv_nth(k)
      x = gx + (k % cols) * (tw + 28)
      y = gy + (k / cols) * (th + 56)
      card_win(UX_TV + id, id, x, y, (tw << 16) | th, 0)
    end
  end
  c = scr_count()
  more = 0
  if c < 8
    more = 1
  end
  dw = (c + more) * 206
  x = (W - dw) / 2
  y = H - TASKBAND - 160
  step = 206
  if dw > W - 20
    step = (W - 20) / (c + more)
    x = 10
  end
  for i 0 c
    tv_desk(i, x + i * step + 7, y)
  end
  if more != 0
    bx = x + c * step + 7
    rrect(bx, y, 192, 136, pk(10, th_card(), 210))
    rrect(bx + 84, y + 46, 24, 4, pk(2, th_ink(), 256))
    rrect(bx + 94, y + 36, 4, 24, pk(2, th_ink(), 256))
    utc(F_SMALL, F_SMALL_ASC, bx + 96, y + 90, T_TV_NEW, th_ink())
    ux_hit(UX_DK + 9, bx, y, 192, 136)
  end
  ; a window taken from the grid follows the pointer
  d = ov(8)
  if d != 0
    if iabs(gget(G_MX) - gget(G_PX)) + iabs(gget(G_MY) - gget(G_PY)) > 12
      th_draw(d, gget(G_MX) - 80, gget(G_MY) - 50, 160, 100)
    end
  end
endfn

; ---------------------------------------------------------------- the previews over a pinned app on the taskbar
fn pv_count a:i64 -> i64
  n = 0
  for i 1 WMAXW
    if win_here(i) != 0
      if wget(i, W_APP) == a
        n += 1
      end
    end
  end
  ret n
endfn
fn pv_group a:i64 -> i64
  for i 1 WMAXW
    if win_here(i) != 0
      if wget(i, W_APP) == a
        if wm_zone_of(i) != 0
          if grp_size(grp_of(i)) > 1
            ret grp_of(i)
          end
        end
      end
    end
  end
  ret 0
endfn
; the left edge and the width of the strip of previews for app a, its icon at ix
fn pv_w a:i64 -> i64
  n = pv_count(a)
  if pv_group(a) != 0
    n += 1
  end
  ret n * 228 + 20
endfn
fn pv_x a:i64 -> i64
  ix = dock_mx() + 13 + (a - 1) * 55
  ret clamp(ix + 19 - pv_w(a) / 2, 8, imax(gget(G_W) - pv_w(a) - 8, 8))
endfn
const PVH 208
fn pv_hover x:i64 y:i64
  o = ov(0)
  if o == OV_PEEK
    a = ov(1)
    top = gget(G_H) - TASKBAND - PVH - 6
    keep = 0
    if y >= top
      if x >= pv_x(a) - 10
        if x < pv_x(a) + pv_w(a) + 10
          keep = 1
        end
      end
    end
    k = ux_key(x, y)
    b = k - UX_DOCK
    if b >= 1
      if b <= PINS
        if b != a
          keep = 0
          if pv_count(b) != 0
            ov_set(1, b)
            ov_set(10, 1)
            keep = 1
          end
        end
      end
    end
    if keep == 0
      ov_close()
    end
    ret
  end
  if o != OV_NONE
    ret
  end
  k = ux_key(x, y)
  b = k - UX_DOCK
  t = 0
  ; after a click on an icon its previews wait until the pointer has been away
  if b != ov(17)
    ov_set(17, 0)
  end
  if b == ov(17)
    b = 0
  end
  if b >= 1
    if b <= PINS
      if gget(G_START) + gget(G_MENU) + gget(G_DRAG) == 0
        if pv_count(b) != 0
          t = 0 - b
        end
      end
    end
  end
  if t == 0
    if ov(8) < 0
      ov_set(8, 0)
    end
    ret
  end
  if ov(8) != t
    ov_set(8, t)
    ov_set(7, mo_clock())
  end
endfn
fn pv_tick
  if ov(0) != OV_NONE
    ret
  end
  t = ov(8)
  if t >= 0
    ret
  end
  if mo_clock() - ov(7) < 500
    ret
  end
  ov_set(8, 0)
  a = 0 - t
  if pv_count(a) == 0
    ret
  end
  ov_set(0, OV_PEEK)
  ov_set(1, a)
  ov_set(10, 1)
endfn
fn pv_draw
  a = ov(1)
  if pv_count(a) == 0
    ov_close()
    ret
  end
  x = pv_x(a)
  y = gget(G_H) - TASKBAND - PVH - 2
  desk_panel(x, y, pv_w(a), PVH, 240)
  ux_hit(UX_BLOCK, x, y, pv_w(a), PVH)
  k = 0
  for i 1 WMAXW
    if win_here(i) != 0
      if wget(i, W_APP) == a
        card_win(UX_PV + i, i, x + 24 + k * 228, y + 16, (200 << 16) | 140, 0)
        k += 1
      end
    end
  end
  g = pv_group(a)
  if g != 0
    card_group(UX_PV + 40, g, x + 24 + k * 228, y + 16, (200 << 16) | 140, 0)
  end
endfn

; ---------------------------------------------------------------- the menu of a window
const MI_N 8
fn menu_open id:i64 x:i64 y:i64
  ov_close()
  ov_set(0, OV_MENU)
  ov_set(1, id)
  ov_set(4, clamp(x, 8, gget(G_W) - 260))
  ov_set(5, clamp(y, TOPH, gget(G_H) - MI_N * 32 - TASKBAND - 20))
  ov_set(2, 0 - 1)
  gset(G_START, 0)
  gset(G_MENU, 0)
endfn
fn menu_word i:i64 -> i64
  if i == 0
    ret T_WM_RESTORE
  end
  if i == 1
    ret T_WM_MOVE
  end
  if i == 2
    ret T_WM_SIZE
  end
  if i == 3
    ret T_M_MIN
  end
  if i == 4
    ret T_WM_MAXI
  end
  if i == 5
    ret T_M_ONTOP
  end
  if i == 6
    ret T_WM_ALL
  end
  ret T_M_CLOSE
endfn
fn menu_can id:i64 i:i64 -> i64
  m = wget(id, W_MODE)
  if i == 0
    if m == M_NORMAL
      ret 0
    end
  end
  if i == 1
    if m != M_NORMAL
      ret 0
    end
  end
  if i == 2
    if m == M_MAX
      ret 0
    end
    ret 1 - wm_docked(id)
  end
  if i == 4
    if m == M_MAX
      ret 0
    end
    ret 1 - wm_docked(id)
  end
  ret 1
endfn
fn menu_run i:i64
  id = ov(1)
  if menu_can(id, i) == 0
    ret
  end
  ov_close()
  if win_here(id) == 0
    ret
  end
  if i == 0
    wm_set_mode(id, M_NORMAL)
    wm_raise(id)
  end
  if i == 1
    kb_begin(id, OV_MOVE)
  end
  if i == 2
    kb_begin(id, OV_SIZE)
  end
  if i == 3
    wm_minimise(id)
  end
  if i == 4
    wm_set_mode(id, M_MAX)
  end
  if i == 5
    wm_set_ontop(id, wm_ontop(id) ^ 1)
  end
  if i == 6
    wm_every_set(id, wm_every(id) ^ 1)
  end
  if i == 7
    wm_close(id)
  end
endfn
fn menu_draw
  id = ov(1)
  if win_here(id) == 0
    ov_close()
    ret
  end
  x = ov(4)
  y = ov(5)
  desk_panel(x, y, 252, MI_N * 32 + 16, 245)
  ux_hit(UX_BLOCK, x, y, 252, MI_N * 32 + 16)
  for i 0 MI_N
    iy = y + 8 + i * 32
    col = th_ink()
    if menu_can(id, i) == 0
      col = th_muted()
    else
      if i == ov(2)
        rrect(x + 6, iy, 240, 32, pk(8, th_ink(), 30))
      end
      ux_hit(UX_MI + i, x + 6, iy, 240, 32)
    end
    r = t_body(x + 30, iy + 6, menu_word(i), col)
    on = 0
    if i == 5
      on = wm_ontop(id)
    end
    if i == 6
      on = wm_every(id)
    end
    if on != 0
      rrect(x + 14, iy + 12, 8, 8, pk(4, th_acc(), 256))
    end
  end
endfn
fn menu_key c:i64
  if c == 27
    ov_close()
    ret
  end
  s = ov(2)
  id = ov(1)
  d = 0
  if c == 202
    d = MI_N - 1
  end
  if c == 203
    d = 1
  end
  if d != 0
    if s < 0
      s = MI_N - 1
      if d == 1
        s = MI_N - 1
      end
    end
    loop
      s = (s + d) % MI_N
      if menu_can(id, s) != 0
        break
      end
    end
    ov_set(2, s)
    ret
  end
  if s >= 0
    if c == 13
      menu_run(s)
      ret
    end
    if c == 10
      menu_run(s)
    end
  end
endfn

; ---------------------------------------------------------------- moving and sizing with the arrows
static KBS 32
fn kb_begin id:i64 kind:i64
  s = static KBS
  s.u64[0] = wget(id, W_X)
  s.u64[1] = wget(id, W_Y)
  s.u64[2] = wget(id, W_W)
  s.u64[3] = wget(id, W_H)
  ov_set(0, kind)
  ov_set(1, id)
  wm_raise(id)
endfn
fn kb_key c:i64
  id = ov(1)
  s = static KBS
  if c == 27
    wset(id, W_X, s.u64[0])
    wset(id, W_Y, s.u64[1])
    wm_configure(id, s.u64[2], s.u64[3])
    ov_close()
    ret
  end
  if c == 13
    ov_close()
    ret
  end
  if c == 10
    ov_close()
    ret
  end
  dx = 0
  dy = 0
  if c == 200
    dx = 0 - 20
  end
  if c == 201
    dx = 20
  end
  if c == 202
    dy = 0 - 20
  end
  if c == 203
    dy = 20
  end
  if ov(0) == OV_MOVE
    wset(id, W_X, clamp(wget(id, W_X) + dx, 0 - wget(id, W_W) + 100, gget(G_W) - 100))
    wset(id, W_Y, clamp(wget(id, W_Y) + dy, TOPH, gget(G_H) - TASKBAND - 44))
    ret
  end
  w = clamp(wget(id, W_W) + dx, MINW, gget(G_W) - wget(id, W_X))
  h = clamp(wget(id, W_H) + dy, MINH, wa_y() + wa_h() - wget(id, W_Y))
  wm_configure(id, w, h)
endfn

; ---------------------------------------------------------------- what lies over the desktop: drawing, pointer, keys
fn ov_draw
  o = ov(0)
  if o == OV_ASSIST
    sa_draw()
  end
  if o == OV_FLY
    fly_draw()
  end
  if o == OV_ALT
    sw_draw()
  end
  if o == OV_STICKY
    sw_draw()
  end
  if o == OV_TASK
    tv_draw()
  end
  if o == OV_PEEK
    pv_draw()
  end
  if o == OV_MENU
    menu_draw()
  end
  bar_draw()
endfn
; a click on something of the overlay; k = the control. 1 when it was used
fn ov_click k:i64 -> i64
  o = ov(0)
  if o == OV_NONE
    ret 0
  end
  id = k & 4095
  if k >> 12 != 0
    id = 0
  end
  if o == OV_MENU
    a = id - UX_MI
    if a >= 0
      if a < MI_N
        menu_run(a)
        ret 1
      end
    end
    ov_close()
    ret 0
  end
  c = id - UX_X
  if c >= 0
    if c < 120
      ov_shut(c + UX_SA)
      ret 1
    end
  end
  if o == OV_ASSIST
    a = id - UX_SA
    if a >= 0
      if a < 16
        sa_pick(a)
        ret 1
      end
    end
    sa_done()
    ret 1
  end
  if o == OV_ALT
    a = id - UX_ALT
    if a >= 0
      if a < 30
        sw_go(a)
      end
    end
    ret 1
  end
  if o == OV_STICKY
    a = id - UX_ALT
    if a >= 0
      if a < 30
        sw_go(a)
        ret 1
      end
    end
    ov_close()
    ret 1
  end
  if o == OV_TASK
    a = id - UX_TV
    if a >= 0
      if a < 16
        ov_close()
        win_go(a)
        ret 1
      end
    end
    a = id - UX_DK
    if a >= 0
      if a < 8
        wm_screen(a)
        ov_close()
        ret 1
      end
      if a == 9
        scr_new()
        tv_open()
        ret 1
      end
    end
    if gget(G_MY) >= gget(G_H) - TASKBAND
      ov_close()
      ret 0
    end
    if gget(G_MY) < TOPH
      ov_close()
      ret 0
    end
    ov_close()
    ret 1
  end
  if o == OV_PEEK
    a = id - UX_PV
    if a >= 0
      if a < 16
        ov_close()
        win_go(a)
        ret 1
      end
      if a == 40
        g = pv_group(ov(1))
        ov_close()
        grp_restore(g)
        ret 1
      end
    end
    ov_close()
    ret 0
  end
  ret 0
endfn
; the close button of the card or desktop with control id k
fn ov_shut k:i64
  if k >= UX_DK
    if k < UX_DK + 8
      scr_close(k - UX_DK)
      tv_open()
      ret
    end
  end
  id = 0
  if k >= UX_PV
    if k < UX_PV + 16
      id = k - UX_PV
    end
  end
  if k >= UX_TV
    if k < UX_TV + 16
      id = k - UX_TV
    end
  end
  if k >= UX_ALT
    if k < UX_ALT + 30
      v = sw_at(k - UX_ALT)
      if v < 1000
        id = v
      end
    end
  end
  if id == 0
    ret
  end
  o = ov(0)
  wm_close(id)
  ; unsaved work asks first, over everything
  if wm_dying(id) == 0
    ov_close()
    ret
  end
  if o == OV_PEEK
    ov_close()
    ret
  end
  ov_set(10, 1)
endfn
fn ov_key c:i64 mods:i64 -> i64
  o = ov(0)
  if o == OV_NONE
    ret 0
  end
  ; Super and the Alt release are handled by the desktop itself
  if o == OV_FLY
    if ov(9) != 0
      fly_key(c)
      ret 1
    end
    ov_close()
    if c == 27
      ret 1
    end
    ret 0
  end
  if o == OV_PEEK
    ov_close()
    ret 0
  end
  if o == OV_MENU
    menu_key(c)
    ret 1
  end
  if o == OV_MOVE
    kb_key(c)
    ret 1
  end
  if o == OV_SIZE
    kb_key(c)
    ret 1
  end
  if o == OV_ASSIST
    if (mods & 1) != 0
      sa_done()
      ret 0
    end
    sa_key(c)
    ret 1
  end
  if o == OV_TASK
    if c == 27
      ov_close()
      ret 1
    end
    if c == 9
      if (mods & 3) == 0
        ux_next()
        ret 1
      end
    end
    ret 0
  end
  ; Alt+Tab
  if c == 254
    if o == OV_ALT
      sw_go(ov(2))
    end
    ret 1
  end
  if c == 27
    ov_close()
    ret 1
  end
  if c == 9
    if (mods & 8) != 0
      sw_step(0 - 1)
    else
      sw_step(1)
    end
    ret 1
  end
  if c == 201
    sw_step(1)
    ret 1
  end
  if c == 200
    sw_step(0 - 1)
    ret 1
  end
  if c == 13
    sw_go(ov(2))
    ret 1
  end
  if c == 10
    sw_go(ov(2))
    ret 1
  end
  ret 1
endfn
fn ov_tick
  fly_tick()
  pv_tick()
endfn
