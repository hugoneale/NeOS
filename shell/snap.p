; snap.p: Windows 11 snapping. Zones, snap layouts (the flyout over the maximise button, Super+Z and the bar at the top while a
; window is dragged), Snap Assist, snap groups, and resizing from every edge, with windows that share a border moving together.
; Compact P-Type (lowered by `p op`).
;
; A zone is x0 | x1 << 4 | y0 << 8 | y1 << 12: columns x0..x1 of twelve, rows y0..y1 of two, of the work area.

; what lies over the desktop (OV cell 0)
const OV_NONE 0
const OV_FLY 1
const OV_ASSIST 2
const OV_ALT 3
const OV_STICKY 4
const OV_TASK 5
const OV_MENU 6
const OV_PEEK 7
const OV_MOVE 8
const OV_SIZE 9
; OV cells: 1 the window, 2 the choice, 3 the layout, 4 5 a place, 6 columns already filled, 7 when a hover began, 8 what is hovered,
; 9 opened by the keys, 10 thumbnails wanted, 11 shake to minimise is on, 12 windows Snap Assist has placed, 13 peek at the desktop,
; 14 the window minimised last, 15 the layout under a dragged window, 16 the flyout took this press, 17 the icon just clicked
static OV 256
; resize in progress: what each window's sides do, and where the drag began
static RSZ 192
static RSR 640
static WZN 128
static WGRP 128
const UX_FLY 400
const UX_SA 450

fn ov k:i64 -> i64
  s = static OV
  ret s.u64[k]
endfn
fn ov_set k:i64 v:i64
  s = static OV
  s.u64[k] = v
endfn
fn ov_close
  ov_set(0, OV_NONE)
  ov_set(7, 0)
  ov_set(8, 0)
  ; no menu is open or awaited (shell/ctx.p)
  ov_set(22, 0)
  ov_set(25, 0)
endfn

; ---------------------------------------------------------------- zones
fn zone_of_mode m:i64 -> i64
  z = 0
  if m == M_MAX
    z = 0x20c0
  end
  if m == M_LEFT
    z = 0x2060
  end
  if m == M_RIGHT
    z = 0x20c6
  end
  if m == M_TL
    z = 0x1060
  end
  if m == M_TR
    z = 0x10c6
  end
  if m == M_BL
    z = 0x2160
  end
  if m == M_BR
    z = 0x21c6
  end
  ret z
endfn
fn mode_of_zone z:i64 -> i64
  r = M_ZONE
  for m M_MAX M_DOCKR
    if zone_of_mode(m) == z
      r = m
    end
  end
  ret r
endfn
fn zone_x z:i64 -> i64
  ret gget(G_W) * (z & 15) / 12
endfn
fn zone_w z:i64 -> i64
  ret gget(G_W) * ((z >> 4) & 15) / 12 - zone_x(z)
endfn
fn zone_y z:i64 -> i64
  ret wa_y() + wa_h() * ((z >> 8) & 15) / 2
endfn
fn zone_h z:i64 -> i64
  ret wa_y() + wa_h() * ((z >> 12) & 15) / 2 - zone_y(z)
endfn
; the cells of a zone as bits, to see which zones overlap
fn zone_mask z:i64 -> i64
  m = 0
  a = (z >> 8) & 15
  b = (z >> 12) & 15
  c = z & 15
  d = (z >> 4) & 15
  for cy a b
    for cx c d
      m = m | (1 << (cy * 12 + cx))
    end
  end
  ret m
endfn

; ---------------------------------------------------------------- the layouts Windows 11 offers
fn lay_count -> i64
  if gget(G_W) >= 1600
    ret 6
  end
  ret 4
endfn
; the i-th layout offered on this screen: narrow screens leave out the three columns
fn lay_at i:i64 -> i64
  if lay_count() == 6
    ret i
  end
  if i == 0
    ret 0
  end
  if i == 1
    ret 1
  end
  ret i + 1
endfn
fn lay_zones l:i64 -> i64
  if l == 2
    ret 3
  end
  if l == 3
    ret 3
  end
  if l == 4
    ret 4
  end
  if l == 5
    ret 3
  end
  ret 2
endfn
fn lay_zone l:i64 i:i64 -> i64
  k = l * 4 + i
  t = static LAYT
  ret t.u64[k]
endfn
static LAYT 192
fn lay_put k:i64 z:i64
  t = static LAYT
  t.u64[k] = z
endfn
fn snap_init
  lay_put(0, 0x2060)
  lay_put(1, 0x20c6)
  lay_put(4, 0x2080)
  lay_put(5, 0x20c8)
  lay_put(8, 0x2040)
  lay_put(9, 0x2084)
  lay_put(10, 0x20c8)
  lay_put(12, 0x2060)
  lay_put(13, 0x10c6)
  lay_put(14, 0x21c6)
  lay_put(16, 0x1060)
  lay_put(17, 0x10c6)
  lay_put(18, 0x2160)
  lay_put(19, 0x21c6)
  lay_put(20, 0x2030)
  lay_put(21, 0x2093)
  lay_put(22, 0x20c9)
  s = static OV
  for i 0 22
    s.u64[i] = 0
  end
endfn

; ---------------------------------------------------------------- putting a window in a zone
fn wm_zone_of id:i64 -> i64
  m = wget(id, W_MODE)
  if m == M_ZONE
    t = static WZN
    ret t.u64[id]
  end
  if m >= M_LEFT
    if m <= M_BR
      ret zone_of_mode(m)
    end
  end
  ret 0
endfn
fn wm_keep_rect id:i64
  wset(id, W_RX, wget(id, W_X))
  wset(id, W_RY, wget(id, W_Y))
  wset(id, W_RW, wget(id, W_W))
  wset(id, W_RH, wget(id, W_H))
endfn
fn wm_zone id:i64 z:i64
  m = mode_of_zone(z)
  if m != M_ZONE
    wm_set_mode(id, m)
    ; a second snap to the same side after the shared border was moved: back to the true half
    zone_place(id, z)
    ret
  end
  if wget(id, W_MODE) == M_NORMAL
    if gget(G_DRAG) != id
      wm_keep_rect(id)
    end
  end
  wset(id, W_MODE, M_ZONE)
  t = static WZN
  t.u64[id] = z
  zone_place(id, z)
endfn
fn zone_place id:i64 z:i64
  wset(id, W_X, zone_x(z))
  wset(id, W_Y, zone_y(z))
  wm_configure(id, zone_w(z), zone_h(z))
endfn

; ---------------------------------------------------------------- snap groups
; windows that stand side by side are a group: the taskbar and Alt+Tab bring them back together
fn grp_of id:i64 -> i64
  g = static WGRP
  ret g.u64[id]
endfn
fn grp_set id:i64 v:i64
  g = static WGRP
  g.u64[id] = v
endfn
fn win_here id:i64 -> i64
  if wget(id, W_USED) == 0
    ret 0
  end
  if wm_dying(id) != 0
    ret 0
  end
  if wm_screen_of(id) != wm_screen_now()
    ret 0
  end
  ret 1
endfn
fn grp_size g:i64 -> i64
  n = 0
  if g == 0
    ret 0
  end
  for i 1 WMAXW
    if grp_of(i) == g
      if wget(i, W_USED) != 0
        if wm_dying(i) == 0
          if wm_zone_of(i) != 0
            n += 1
          end
        end
      end
    end
  end
  ret n
endfn
; make the group around window id: id and every snapped window that does not overlap it, from the front
fn grp_form id:i64
  grp_set(id, 0)
  z = wm_zone_of(id)
  if z == 0
    ret
  end
  cover = zone_mask(z)
  g = gget(G_SERIAL) + 1
  gset(G_SERIAL, g)
  last = 0x7fffffffffff
  n = 1
  loop
    best = 0
    bz = 0 - 1
    for i 1 WMAXW
      if i != id
        if win_here(i) != 0
          if wget(i, W_MIN) == 0
            zz = wget(i, W_Z)
            if zz < last
              if zz > bz
                bz = zz
                best = i
              end
            end
          end
        end
      end
    end
    if best == 0
      break
    end
    last = bz
    o = wm_zone_of(best)
    if o != 0
      m = zone_mask(o)
      if (m & cover) == 0
        cover = cover | m
        grp_set(best, g)
        n += 1
      end
    end
  end
  if n > 1
    grp_set(id, g)
  end
endfn
fn grp_restore g:i64
  for i 1 WMAXW
    if grp_of(i) == g
      if wget(i, W_USED) != 0
        if wm_zone_of(i) != 0
          wm_restore(i)
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- Snap Assist
; after a window is snapped, the other windows are offered for the places still empty
fn sa_candidate i:i64 -> i64
  if win_here(i) == 0
    ret 0
  end
  if wget(i, W_MIN) != 0
    ret 0
  end
  if pn_is(wget(i, W_APP)) != 0
    ret 0
  end
  if i == ov(1)
    ret 0
  end
  if (ov(12) >> i) & 1 != 0
    ret 0
  end
  ret 1
endfn
; the first zone of the layout with nothing in it, or -1
fn sa_zone -> i64
  l = ov(3)
  n = lay_zones(l)
  for i 0 n
    if (zone_mask(lay_zone(l, i)) & ov(6)) == 0
      ret i
    end
  end
  ret 0 - 1
endfn
fn sa_any -> i64
  for i 1 WMAXW
    if sa_candidate(i) != 0
      ret 1
    end
  end
  ret 0
endfn
fn sa_begin id:i64 l:i64 zi:i64
  ov_close()
  ov_set(1, id)
  ov_set(3, l)
  ov_set(6, zone_mask(lay_zone(l, zi)))
  ov_set(12, 1 << id)
  if sa_zone() < 0
    ret
  end
  if sa_any() == 0
    ret
  end
  ov_set(0, OV_ASSIST)
  ov_set(2, 0)
  ov_set(10, 1)
endfn
fn sa_pick id:i64
  l = ov(3)
  zi = sa_zone()
  if zi < 0
    ov_close()
    ret
  end
  z = lay_zone(l, zi)
  wm_zone(id, z)
  wm_raise(id)
  ov_set(6, ov(6) | zone_mask(z))
  ov_set(12, ov(12) | (1 << id))
  ov_set(2, 0)
  if sa_zone() < 0
    ov_close()
    grp_form(id)
    ret
  end
  if sa_any() == 0
    ov_close()
    grp_form(id)
  end
endfn
fn sa_done
  id = ov(1)
  ov_close()
  grp_form(id)
  wm_raise(id)
endfn
; snap window id into zone zi of layout l, and offer the rest of the layout
fn snap_to id:i64 l:i64 zi:i64
  wm_zone(id, lay_zone(l, zi))
  wm_raise(id)
  grp_form(id)
  sa_begin(id, l, zi)
endfn
; after a snap to a half or a quarter from the edge of the screen or from the keys
fn sa_after id:i64
  z = wm_zone_of(id)
  grp_form(id)
  for i 0 2
    l = i * 4
    n = lay_zones(l)
    for j 0 n
      if lay_zone(l, j) == z
        sa_begin(id, l, j)
        ret
      end
    end
  end
endfn
fn sa_count -> i64
  n = 0
  for i 1 WMAXW
    if sa_candidate(i) != 0
      n += 1
    end
  end
  ret n
endfn
fn sa_nth k:i64 -> i64
  n = 0
  for i 1 WMAXW
    if sa_candidate(i) != 0
      if n == k
        ret i
      end
      n += 1
    end
  end
  ret 0
endfn
fn sa_key c:i64
  n = sa_count()
  s = ov(2)
  if c == 27
    sa_done()
    ret
  end
  if n == 0
    sa_done()
    ret
  end
  if c == 201
    s = (s + 1) % n
  end
  if c == 9
    s = (s + 1) % n
  end
  if c == 200
    s = (s + n - 1) % n
  end
  ov_set(2, s)
  if c == 13
    sa_pick(sa_nth(s))
  end
  if c == 10
    sa_pick(sa_nth(s))
  end
endfn
fn sa_draw
  zi = sa_zone()
  if zi < 0
    ov_close()
    ret
  end
  z = lay_zone(ov(3), zi)
  zx = zone_x(z) + 8
  zy = zone_y(z) + 8
  zw = zone_w(z) - 16
  zh = zone_h(z) - 16
  ux_hit(UX_BLOCK, 0, 0, gget(G_W), gget(G_H))
  desk_panel(zx, zy, zw, zh, 200)
  n = sa_count()
  if n == 0
    ov_close()
    ret
  end
  cols = 1
  while cols * cols < n
    cols += 1
  end
  if cols * 196 > zw
    cols = imax(zw / 196, 1)
  end
  rows = (n + cols - 1) / cols
  tw = imin(320, (zw - 16) / cols - 16)
  th = tw * 5 / 8
  if rows * (th + 46) > zh
    th = imax(zh / rows - 46, 40)
    tw = th * 8 / 5
  end
  gx = zx + (zw - cols * (tw + 16)) / 2
  gy = zy + (zh - rows * (th + 46)) / 2
  for k 0 n
    id = sa_nth(k)
    x = gx + (k % cols) * (tw + 16) + 8
    y = gy + (k / cols) * (th + 46)
    hot = 0
    if k == ov(2)
      hot = 1
    end
    card_win(UX_SA + id, id, x, y, (tw << 16) | th, hot)
  end
endfn

; ---------------------------------------------------------------- the snap layouts flyout and the drag bar
const FLYT 100      ; one layout in the flyout
const FLYH 66
fn fly_cols -> i64
  if lay_count() == 6
    ret 3
  end
  ret 2
endfn
fn fly_w -> i64
  ret fly_cols() * (FLYT + 10) + 14
endfn
fn fly_h -> i64
  ret (lay_count() / fly_cols()) * (FLYH + 10) + 14
endfn
; the top left corner of layout number i of a flyout at ox oy; bar: all in one row
fn fly_tx i:i64 ox:i64 bar:i64 -> i64
  if bar != 0
    ret ox + 12 + i * (FLYT + 10)
  end
  ret ox + 12 + (i % fly_cols()) * (FLYT + 10)
endfn
fn fly_ty i:i64 oy:i64 bar:i64 -> i64
  if bar != 0
    ret oy + 12
  end
  ret oy + 12 + (i / fly_cols()) * (FLYH + 10)
endfn
; which zone of which layout is at dx dy from the top left of the flyout: layout * 8 + zone + 1, or 0
fn fly_at dx:i64 dy:i64 bar:i64 -> i64
  n = lay_count()
  for i 0 n
    l = lay_at(i)
    tx = dx - fly_tx(i, 0, bar)
    ty = dy - fly_ty(i, 0, bar)
    m = lay_zones(l)
    for j 0 m
      z = lay_zone(l, j)
      x0 = FLYT * (z & 15) / 12
      x1 = FLYT * ((z >> 4) & 15) / 12
      y0 = FLYH * ((z >> 8) & 15) / 2
      y1 = FLYH * ((z >> 12) & 15) / 2
      if tx >= x0
        if tx < x1
          if ty >= y0
            if ty < y1
              ret l * 8 + j + 1
            end
          end
        end
      end
    end
  end
  ret 0
endfn
fn fly_draw_tiles ox:i64 oy:i64 bar:i64 hot:i64
  n = lay_count()
  for i 0 n
    l = lay_at(i)
    tx = fly_tx(i, ox, bar)
    ty = fly_ty(i, oy, bar)
    m = lay_zones(l)
    for j 0 m
      z = lay_zone(l, j)
      x0 = tx + FLYT * (z & 15) / 12
      x1 = tx + FLYT * ((z >> 4) & 15) / 12
      y0 = ty + FLYH * ((z >> 8) & 15) / 2
      y1 = ty + FLYH * ((z >> 12) & 15) / 2
      col = th_ink()
      a = 40
      if l * 8 + j + 1 == hot
        col = th_acc()
        a = 256
      end
      rrect(x0 + 2, y0 + 2, x1 - x0 - 4, y1 - y0 - 4, pk(5, col, a))
    end
  end
endfn
fn bar_w -> i64
  ret lay_count() * (FLYT + 10) + 14
endfn
fn bar_x -> i64
  ret (gget(G_W) - bar_w()) / 2
endfn
; 1 while the bar of layouts shows: a window is being dragged near the top of the screen, around the middle
fn bar_on x:i64 y:i64 -> i64
  d = gget(G_DRAG)
  if d == 0
    ret 0
  end
  if gget(G_DKIND) != 1
    ret 0
  end
  if pn_is(wget(d, W_APP)) != 0
    ret 0
  end
  bx = bar_x()
  if x < bx - 60
    ret 0
  end
  if x > bx + bar_w() + 60
    ret 0
  end
  if y > toph() + FLYH + 60
    ret 0
  end
  ret 1
endfn
fn bar_draw
  if bar_on(gget(G_MX), gget(G_MY)) == 0
    ret
  end
  x = bar_x()
  desk_panel(x, toph() + 4, bar_w(), FLYH + 24, 236)
  fly_draw_tiles(x, toph() + 4, 1, fly_at(gget(G_MX) - x, gget(G_MY) - toph() - 4, 1))
endfn
; the maximise button of window id is at the right of its title bar, or in the top bar when the window fills the screen
fn fly_open id:i64 bx:i64 by:i64 keys:i64
  if id == 0
    ret
  end
  if pn_is(wget(id, W_APP)) != 0
    ret
  end
  ov_close()
  ov_set(0, OV_FLY)
  ov_set(1, id)
  ov_set(4, clamp(bx - fly_w() / 2, 8, gget(G_W) - fly_w() - 8))
  ov_set(5, clamp(by, 8, gget(G_H) - fly_h() - taskband()))
  ov_set(9, keys)
  ov_set(3, 0)
  ov_set(2, 0)
endfn
fn fly_key_open id:i64
  if wget(id, W_MODE) == M_MAX
    fly_open(id, gget(G_W) / 2, toph() + 4, 1)
    ret
  end
  fly_open(id, wget(id, W_X) + wget(id, W_W) - 69, wget(id, W_Y) + 40, 1)
endfn
fn fly_draw
  x = ov(4)
  y = ov(5)
  desk_panel(x, y, fly_w(), fly_h(), 240)
  hot = fly_at(gget(G_MX) - x, gget(G_MY) - y, 0)
  if ov(9) != 0
    ; with the keys: first the number of a layout, then of a zone in it
    pick = ov(2)
    if pick == 0
      hot = 0
    end
    fly_draw_tiles(x, y, 0, hot)
    n = lay_count()
    for i 0 n
      tx = fly_tx(i, x, 0)
      ty = fly_ty(i, y, 0)
      if pick == 0
        v = dnum(F_SMALL, tx + 6, ty + 4, i + 1, th_ink())
      end
      if pick == i + 1
        l = lay_at(i)
        m = lay_zones(l)
        for j 0 m
          z = lay_zone(l, j)
          v = dnum(F_SMALL, tx + FLYT * (z & 15) / 12 + 8, ty + FLYH * ((z >> 8) & 15) / 2 + 6, j + 1, th_acc())
        end
      end
    end
    ret
  end
  fly_draw_tiles(x, y, 0, hot)
endfn
fn fly_key c:i64
  if c == 27
    ov_close()
    ret
  end
  k = c - 49
  if k < 0
    ret
  end
  pick = ov(2)
  if pick == 0
    if k < lay_count()
      ov_set(2, k + 1)
    end
    ret
  end
  l = lay_at(pick - 1)
  if k < lay_zones(l)
    id = ov(1)
    ov_close()
    snap_to(id, l, k)
  end
endfn
; a press with the flyout up: a zone snaps, anything else puts the flyout away. 1 when the press was the flyout's
fn fly_down x:i64 y:i64 -> i64
  dx = x - ov(4)
  dy = y - ov(5)
  if dx >= 0
    if dx < fly_w()
      if dy >= 0
        if dy < fly_h()
          h = fly_at(dx, dy, 0)
          if h != 0
            id = ov(1)
            ov_close()
            snap_to(id, (h - 1) / 8, (h - 1) % 8)
          end
          ret 1
        end
      end
    end
  end
  ov_close()
  ret 0
endfn
; hovering over a maximise button opens the flyout; moving away closes it
fn fly_hover x:i64 y:i64
  o = ov(0)
  if o == OV_FLY
    if ov(9) != 0
      ret
    end
    dx = x - ov(4)
    dy = y - ov(5)
    keep = 0
    if dx >= 0 - 12
      if dx < fly_w() + 12
        if dy >= 0 - 52
          if dy < fly_h() + 12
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
  t = max_button_at(x, y)
  if t == 0
    ; below nothing: the taskbar's previews wait in the same place (shell/switch.p)
    if ov(8) > 0
      ov_set(8, 0)
    end
    ret
  end
  if ov(8) != t
    ov_set(8, t)
    ov_set(7, mo_clock())
  end
endfn
; the window whose maximise button is under the pointer, 0 for none
fn max_button_at x:i64 y:i64 -> i64
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  if gget(G_START) + gget(G_MENU) + gget(G_DRAG) != 0
    ret 0
  end
  k = ux_key(x, y)
  if k == UX_WMAX
    ret gget(G_FOCUS)
  end
  h = wm_hit(x, y)
  if (h & 255) != H_MAX
    ret 0
  end
  id = h >> 8
  if pn_is(wget(id, W_APP)) != 0
    ret 0
  end
  ret id
endfn
fn fly_tick
  if ov(0) != OV_NONE
    ret
  end
  ; the Tablet places its apps itself
  if tab_on() != 0
    ret
  end
  t = ov(8)
  if t <= 0
    ret
  end
  if mo_clock() - ov(7) < 400
    ret
  end
  if max_button_at(gget(G_MX), gget(G_MY)) != t
    ov_set(8, 0)
    ret
  end
  if wget(t, W_MODE) == M_MAX
    fly_open(t, gget(G_MX), toph() + 2, 0)
  else
    fly_open(t, wget(t, W_X) + wt_mid(t, WT_MAX), wget(t, W_Y) + 40, 0)
  end
  ov_set(8, 0)
endfn

; ---------------------------------------------------------------- resizing: every edge and corner
const E_L 1
const E_R 2
const E_T 4
const E_B 8
fn rsz k:i64 -> i64
  s = static RSZ
  ret s.u64[k]
endfn
fn rsz_set k:i64 v:i64
  s = static RSZ
  s.u64[k] = v
endfn
; the edges of the drag: every window of the group on that line moves with it
fn rsz_start id:i64 mask:i64
  lx = wget(id, W_X)
  if (mask & E_R) != 0
    lx += wget(id, W_W)
  end
  ly = wget(id, W_Y)
  if (mask & E_B) != 0
    ly += wget(id, W_H)
  end
  rsz_set(0, lx)
  rsz_set(1, ly)
  rsz_set(2, mask)
  rsz_set(3, gget(G_MX))
  rsz_set(4, gget(G_MY))
  g = 0
  if wm_zone_of(id) != 0
    grp_form(id)
    g = grp_of(id)
  end
  for i 1 WMAXW
    f = 0
    if i == id
      f = mask
    else
      if g != 0
        if grp_of(i) == g
          if win_here(i) != 0
            x0 = wget(i, W_X)
            x1 = x0 + wget(i, W_W)
            y0 = wget(i, W_Y)
            y1 = y0 + wget(i, W_H)
            if (mask & (E_L | E_R)) != 0
              if iabs(x0 - lx) < 3
                f = f | E_L
              end
              if iabs(x1 - lx) < 3
                f = f | E_R
              end
            end
            if (mask & (E_T | E_B)) != 0
              if iabs(y0 - ly) < 3
                f = f | E_T
              end
              if iabs(y1 - ly) < 3
                f = f | E_B
              end
            end
          end
        end
      end
    end
    rsz_set(5 + i, f)
    ; each move is worked out from where the window was when the drag began
    t = static RSR
    t.u64[i * 4] = wget(i, W_X)
    t.u64[i * 4 + 1] = wget(i, W_Y)
    t.u64[i * 4 + 2] = wget(i, W_W)
    t.u64[i * 4 + 3] = wget(i, W_H)
  end
endfn
fn rsz_move x:i64 y:i64
  t = static RSR
  nx = rsz(0) + x - rsz(3)
  ny = rsz(1) + y - rsz(4)
  ; no window gets smaller than it may be, and none leaves the work area
  lox = 0
  hix = gget(G_W)
  loy = wa_y()
  hiy = wa_y() + wa_h()
  for i 1 WMAXW
    f = rsz(5 + i)
    if f != 0
      if (f & E_R) != 0
        lox = imax(lox, t.u64[i * 4] + MINW)
      end
      if (f & E_L) != 0
        hix = imin(hix, t.u64[i * 4] + t.u64[i * 4 + 2] - MINW)
      end
      if (f & E_B) != 0
        loy = imax(loy, t.u64[i * 4 + 1] + MINH)
      end
      if (f & E_T) != 0
        hiy = imin(hiy, t.u64[i * 4 + 1] + t.u64[i * 4 + 3] - MINH)
      end
    end
  end
  nx = imax(lox, imin(nx, hix))
  ny = imax(loy, imin(ny, hiy))
  for i 1 WMAXW
    f = rsz(5 + i)
    if f != 0
      wx = t.u64[i * 4]
      wy = t.u64[i * 4 + 1]
      ww = t.u64[i * 4 + 2]
      wh = t.u64[i * 4 + 3]
      if (f & E_L) != 0
        ww = wx + ww - nx
        wx = nx
      end
      if (f & E_R) != 0
        ww = nx - wx
      end
      if (f & E_T) != 0
        wh = wy + wh - ny
        wy = ny
      end
      if (f & E_B) != 0
        wh = ny - wy
      end
      if (f & (E_T | E_B)) == 0
        ; what is in it may need more height at this width
        wh = imax(wh, lt_tall(i))
      end
      wset(i, W_X, wx)
      wset(i, W_Y, wy)
      wm_configure(i, ww, wh)
    end
  end
endfn
; let go: a top or bottom edge taken to the edge of the screen makes the window as tall as the screen
fn rsz_end id:i64 y:i64
  mask = rsz(2)
  if wget(id, W_MODE) != M_NORMAL
    ret
  end
  tall = 0
  if (mask & E_T) != 0
    if y <= wa_y()
      tall = 1
    end
  end
  if (mask & E_B) != 0
    if y >= wa_y() + wa_h()
      tall = 1
    end
  end
  if tall != 0
    wm_set_mode(id, M_TALL)
  end
endfn
fn rsz_cursor mask:i64 -> i64
  if mask == E_L
    ret CU_EW
  end
  if mask == E_R
    ret CU_EW
  end
  if mask == E_T
    ret CU_NS
  end
  if mask == E_B
    ret CU_NS
  end
  if mask == (E_L | E_T)
    ret CU_NWSE
  end
  if mask == (E_R | E_B)
    ret CU_NWSE
  end
  ret CU_NESW
endfn
; which edges the point dx dy from the corner of a window w by h is on (0 none). Six pixels outside count too
fn edge_at dx:i64 dy:i64 w:i64 h:i64 -> i64
  if dx < 0 - 6
    ret 0
  end
  if dy < 0 - 6
    ret 0
  end
  if dx >= w + 6
    ret 0
  end
  if dy >= h + 6
    ret 0
  end
  m = 0
  if dx < 5
    m = E_L
  end
  if dx >= w - 5
    m = E_R
  end
  if dy < 4
    m = m | E_T
  end
  if dy >= h - 5
    m = m | E_B
  end
  ; the corners reach further along the edge. Not down from the top right one: the close button is there
  if (m & (E_T | E_B)) != 0
    if dx < 16
      m = m | E_L
    end
    if dx >= w - 16
      if (m & E_B) != 0
        m = m | E_R
      else
        if dx >= w - 9
          m = m | E_R
        end
      end
    end
  end
  if (m & (E_L | E_R)) != 0
    if dy >= h - 16
      m = m | E_B
    end
    if dy < 16
      if (m & E_L) != 0
        m = m | E_T
      end
    end
  end
  ret m
endfn
; the pointer shapes over the edges of window id, drawn at x y w h
fn rsz_cursors x:i64 y:i64 w:i64 h:i64
  cur_area(x - 6, y + 12, 11, h - 24, CU_EW)
  cur_area(x + w - 5, y + 44, 11, h - 56, CU_EW)
  cur_area(x + 12, y - 6, w - 24, 10, CU_NS)
  cur_area(x + 12, y + h - 5, w - 24, 11, CU_NS)
  cur_area(x - 6, y - 6, 18, 18, CU_NWSE)
  cur_area(x + w - 16, y + h - 16, 22, 22, CU_NWSE)
  cur_area(x + w - 9, y - 6, 15, 10, CU_NESW)
  cur_area(x - 6, y + h - 12, 18, 18, CU_NESW)
endfn

; ---------------------------------------------------------------- shake a title bar: the other windows go away, shake again to get them back
static SHKW 64
fn shake_start x:i64
  s = static SHKW
  s.u64[0] = x
  s.u64[1] = 0
  s.u64[2] = 0
  s.u64[3] = mo_clock()
endfn
fn shake_move id:i64 x:i64
  if ov(11) == 0
    ret
  end
  s = static SHKW
  d = x - s.u64[0]
  if iabs(d) < 40
    ret
  end
  dir = 1
  if d < 0
    dir = 2
  end
  s.u64[0] = x
  if dir == s.u64[1]
    ret
  end
  s.u64[1] = dir
  now = mo_clock()
  if now - s.u64[3] > 700
    s.u64[2] = 0
    s.u64[3] = now
  end
  s.u64[2] = s.u64[2] + 1
  if s.u64[2] >= 4
    s.u64[2] = 0
    wm_others(id)
  end
endfn
