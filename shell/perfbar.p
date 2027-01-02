; shell/perfbar.p: what the performance monitor says outside the Task Manager. Compact P-Type.
; - the processor as a small curve and a number in the top bar, and a strip with four numbers that stays above every window. Both are
;   off until they are switched on in the Task Manager, Options (pfb_show), so a desktop at rest draws nothing for them;
; - while a recording runs (the recorder of the monitor, prf_get 6): a red time in the top bar with what belongs to it under it, a card
;   after 30 minutes that says it is still recording, and one when it stopped by itself after an hour.
const UX_PFB 3600        ; the processor in the top bar
const UX_PFR 3601        ; the recording's time
const UX_PFMARK 3602
const UX_PFSTOP 3603
const UX_PFKEEP 3604
const UX_PFSEE 3605
const UX_PFX 3606        ; takes the strip away
const UX_PFS 3607        ; the strip: pressed it opens the Task Manager, held it moves
const UX_PFSET 3608      ; the curve in the top bar on or off (the strip's other end: 3609)
const PFS_H 56
; 0 the state the recorder was last in, 1 1 once the 30 minutes were said, 2 the card that stands: 1 still recording, 2 stopped by itself,
; 3 where the strip was taken hold of, + 1 (x << 16 | y), 4 1 once it moved, 5 whether the strip was pressed in the last picture, 6 where the red time ends
static PBX 64
fn pbx k:i64 -> i64
  s = static PBX
  ret s.u64[k]
endfn
fn pbx_set k:i64 v:i64
  s = static PBX
  s.u64[k] = v
endfn

; what is shown: bit 0 the curve in the top bar, bit 1 the strip. The strip's place is kept with it, in 4096ths of the room
fn pfb_on b:i64 -> i64
  ret (ss_get(S_PERF) >> b) & 1
endfn
fn pfb_show bits:i64
  ss_put(S_PERF, (ss_get(S_PERF) & 0x7ffffffffffffffc) | (bits & 3))
endfn
; which lines of the System Monitor were taken away, a bit each (res_hid in apps/panels.p)
fn pfb_rows m:i64
  ss_put(S_PERF, (ss_get(S_PERF) & 0xffffffff) | (m & 63) << 32)
endfn

; the seconds recorded so far, as 12:34 in the line
fn pfr_time
  s = rc_get(1)
  tx_open()
  tx_n(s / 60)
  tx_c(':')
  tx_2(s % 60)
endfn

; once a tick (notes_tick): what the recorder has come to
fn pfb_tick
  if pfb_on(0) + pfb_on(1) + rc_state() != 0
    r = pf_load()
  end
  st = rc_state()
  was = pbx(0)
  pbx_set(0, st)
  if st == 1
    if was != 1
      pbx_set(1, 0)
      pbx_set(2, 0)
    end
    if rc_get(1) >= 1800
      if pbx(1) == 0
        pbx_set(1, 1)
        pbx_set(2, 1)
      end
    end
  else
    if pbx(2) == 1
      pbx_set(2, 0)
    end
    if gget(G_MENU) == 11
      gset(G_MENU, 0)
    end
    if st == 2
      if was == 1
        if wm_find(A_TASK) == 0
          pbx_set(2, 2)
        end
      end
    else
      pbx_set(2, 0)
    end
  end
endfn

; ---------------------------------------------------------------- in the top bar
; how wide the place k is, 0 while there is nothing to say: 0 the curve, 1 the recording
fn pfb_wide k:i64 -> i64
  if k == 0
    if pfb_on(0) == 0
      ret 0
    end
    ; the same for 7% and for 100%, so that nothing beside it moves
    ret 118
  end
  if rc_state() != 1
    ret 0
  end
  ; 00:00, so that it does not move with the seconds
  tx_open()
  tx_2(0)
  tx_c(':')
  tx_2(0)
  ret dkw(F_BODY, AT_RC_RUNS) + tx_wide(F_BTN) + 66
endfn
fn pfb_pill x:i64 y:i64 w:i64 on:i64 -> i64
  al = 128
  ink = 0x2a1016
  if on != 0
    al = 220
  end
  if bar_night() != 0
    al = al / 5
    ink = th_ink()
    if bar_own(PT_TOP) >= 0
      ink = 0xffffff
    end
  end
  rrect(x, y, w, 30, pk(15, 0xffffff, al))
  ret ink
endfn
fn pfb_draw x:i64 cy:i64 w:i64
  ; a little room before the next one
  w -= 6
  ink = pfb_pill(x, cy - 15, w, pn_shown(A_RES))
  col = pu_bar(PU_GREEN)
  pf_curve(PC_BUSY, 0)
  graph_pf(x + 12, cy - 9, (42 << 16) | 18, col, graph_top(200))
  tx_open()
  v = pf_now(NW_BUSY)
  if v < 0
    tx_dash()
  else
    tx_n((v + 5) / 10)
    tx_c('%')
  end
  tx_end(F_BTN, x + w - 12, cy - 11, ink)
  ux_hit(UX_PFB, x, cy - 18, w, 36)
endfn
fn pfr_draw x:i64 cy:i64 w:i64
  w -= 6
  on = 0
  if gget(G_MENU) == 11
    on = 1
  end
  ink = pfb_pill(x, cy - 15, w, on)
  rrect(x + 10, cy - 9, 18, 18, pk(9, 0xe0384f, 70))
  rrect(x + 13, cy - 6, 12, 12, pk(6, 0xd0283f, 256))
  dk(F_BODY, x + 36, cy - 12, AT_RC_RUNS, ink)
  pfr_time()
  tx_end(F_BTN, x + w - 12, cy - 11, ink)
  ux_hit(UX_PFR, x, cy - 18, w, 36)
  pbx_set(6, x + w)
endfn

; ---------------------------------------------------------------- under the red time
const PFR_W 450
fn pfr_x -> i64
  x = pbx(6) - PFR_W
  ret clamp(x, DOCKM, imax(gget(G_W) - PFR_W - DOCKM, DOCKM))
endfn
fn pfr_line x:i64 y:i64 w:i64 k:i64
  sep(x, y, w)
  dk(F_SMALL, x, y + 9, k, th_muted())
  tx_end(F_SMALL, x + w, y + 9, th_ink())
endfn
fn pfr_panel
  if rc_state() != 1
    ret
  end
  x = pfr_x()
  y = bar_foot() + 6
  desk_panel(x, y, PFR_W, 262, 240)
  ux_hit(UX_BLOCK, x, y, PFR_W, 262)
  was = cw()
  cw_set(0)
  ink = th_ink()
  mut = th_muted()
  bx = x + 22
  bw = PFR_W - 44
  rrect(bx, y + 22, 18, 18, pk(9, 0xe0384f, 70))
  rrect(bx + 3, y + 25, 12, 12, pk(6, 0xd0283f, 256))
  dk(F_BTN, bx + 28, y + 21, AT_RC_RUNS, ink)
  pfr_time()
  tx_end(F_H2, bx + bw, y + 14, ink)
  ; an hour from end to end, with a mark where the reminder is
  s = rc_get(1)
  rrect(bx, y + 60, bw, 8, pk(4, ink, 30))
  rrect(bx, y + 60, imax(bw * imin(s, 3600) / 3600, 8), 8, pk(4, 0xd0283f, 256))
  rrect(bx + bw / 2 - 1, y + 56, 2, 16, pk(0, ink, 200))
  now = pf_now(NW_SEC)
  tx_open()
  tx_hm(pf_clock(now - s))
  r = tx_at(F_SMALL, bx, y + 74, fit(100, mut))
  dkc(F_SMALL, bx, bw, y + 74, AT_RC_HALF, mut)
  tx_open()
  m = pf_clock(now - s)
  if m >= 0
    m = (m + 60) % 1440
  end
  tx_hm(m)
  tx_k(AT_PFB_STOPS)
  tx_end(F_SMALL, bx + bw, y + 74, mut)
  tx_open()
  tx_n(rc_get(4))
  pfr_line(bx, y + 106, bw, AT_RC_SLOWSO)
  tx_open()
  tx_pc(rc_get(5))
  tx_k(AT_RC_OFPROC)
  tx_mem(rc_get(2) / 1024)
  pfr_line(bx, y + 142, bw, AT_RC_COST)
  half = (bw - 10) * 3 / 5
  btni(UX_PFMARK, bx, y + 198, half, 40 << 16 | AT_RC_MARK)
  btn(UX_PFSTOP, bx + half + 10, y + 198, bw - half - 10, AT_PFB_STOP)
  cw_set(was)
endfn

; ---------------------------------------------------------------- the card of the reminder
fn pfb_card
  c = pbx(2)
  if c == 0
    ret
  end
  w = 440
  x = gget(G_W) - w - DOCKM
  ; beside a panel at the right, not over it
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if win_visible(i) != 0
        if wget(i, W_MODE) == M_DOCKR
          x = wget(i, W_X) - 12 - w
        end
      end
    end
  end
  x = clamp(x, DOCKM, imax(gget(G_W) - w - DOCKM, DOCKM))
  y = bar_foot() + DOCKM
  desk_panel(x, y, w, 196, 244)
  ux_hit(UX_BLOCK, x, y, w, 196)
  was = cw()
  cw_set(0)
  ink = th_ink()
  app_tile(A_TASK, x + 20, y + 18, 24)
  dk(F_SMALL, x + 54, y + 20, AT_PFB_TM, th_muted())
  dk(F_ROWT, x + 20, y + 54, AT_PFB_R1 + (c - 1) * 2, ink)
  tx_open()
  tx_k(AT_PFB_R1S + (c - 1) * 2)
  if c == 1
    m = pf_clock(pf_now(NW_SEC) - rc_get(1))
    if m >= 0
      tx_k(AT_PFB_AT)
      tx_hm((m + 60) % 1440)
    end
    tx_c('.')
  end
  r = tx_wrap(F_SMALL, x + 20, y + 86, fit(w - 40, th_muted()), 20 << 32 | 2)
  half = (w - 50) * 2 / 5
  k = AT_PFB_KEEP
  if c == 2
    k = AT_PFB_LATER
  end
  btn(UX_PFKEEP, x + 20, y + 140, half, k)
  hot_set(1)
  k = AT_RC_STOP
  if c == 2
    k = AT_PFB_SEE
  end
  btn(UX_PFSEE, x + 30 + half, y + 140, w - 50 - half, k)
  cw_set(was)
endfn

; ---------------------------------------------------------------- the strip
fn pfs_w -> i64
  ret imin(776, gget(G_W) - 2 * DOCKM)
endfn
; what is left and right, above and under it: the room it can move in
fn pfs_rx -> i64
  ret imax(gget(G_W) - pfs_w() - 2 * DOCKM, 1)
endfn
fn pfs_ry -> i64
  ret imax(dock_head() - bar_foot() - PFS_H - 2 * DOCKM, 1)
endfn
fn pfs_put x:i64 y:i64
  px = clamp(x - DOCKM, 0, pfs_rx()) * 4095 / pfs_rx()
  py = clamp(y - bar_foot() - DOCKM, 0, pfs_ry()) * 4095 / pfs_ry()
  ss_put(S_PERF, (ss_get(S_PERF) & 0x3f00000003) | 4 | px << 4 | py << 16)
endfn
fn pfs_draw
  if pfb_on(1) == 0
    ret
  end
  v = ss_get(S_PERF)
  x = DOCKM
  y = bar_foot() + DOCKM + pfs_ry()
  if v & 4 != 0
    x = DOCKM + pfs_rx() * ((v >> 4) & 4095) / 4095
    y = bar_foot() + DOCKM + pfs_ry() * ((v >> 16) & 4095) / 4095
  end
  mx = gget(G_MX)
  my = gget(G_MY)
  held = 0
  if gget(G_PRESS) == UX_PFS
    held = 1
  end
  if held != 0
    if pbx(5) == 0
      pbx_set(3, ((mx - x) << 16 | (my - y)) + 1)
      pbx_set(4, 0)
    else
      g = pbx(3) - 1
      nx = mx - (g >> 16)
      ny = my - (g & 65535)
      if pbx(4) == 0
        if iabs(nx - x) + iabs(ny - y) > 6
          pbx_set(4, 1)
        end
      end
      if pbx(4) != 0
        pfs_put(nx, ny)
        x = clamp(nx, DOCKM, DOCKM + pfs_rx())
        y = clamp(ny, bar_foot() + DOCKM, bar_foot() + DOCKM + pfs_ry())
      end
    end
  end
  pbx_set(5, held)
  w = pfs_w()
  desk_panel(x, y, w, PFS_H, 240)
  ux_hit(UX_PFS, x, y, w, PFS_H)
  cur_area(x, y, w, PFS_H, CU_HAND)
  was = cw()
  cw_set(0)
  ic(40, x + 16, y + 19, 18, th_muted())
  ux_hit(UX_PFX, x + 6, y + 8, 38, 40)
  n = (w - 56) / 180
  cw1 = (w - 56) / imax(n, 1)
  for i 0 n
    m = i
    if i >= 2
      m = i + 1
    end
    pfs_one(m, x + 52 + i * cw1, y, cw1)
  end
  cw_set(was)
endfn
fn pfs_one m:i64 x:i64 y:i64 w:i64
  hu = me_hue(m)
  ic(me_ic(m), x, y + 18, 20, pu_ink(hu))
  tx_open()
  me_val(m)
  r = tx_at(F_BTN, x + 30, y + 8, fit(80, th_ink()))
  dk(F_TINY, x + 30, y + 31, AT_TM_M0 + m, th_muted())
  top = 20
  if m == 0
    top = 200
  end
  if m == 1
    top = 1000
  end
  pf_curve(me_curve(m), 0)
  graph_pf(x + 108, y + 14, (imax(w - 122, 0) << 16) | 28, pu_bar(hu), graph_top(top))
endfn

; a press on any of it; 1 when it was one
fn pfb_click id:i64 -> i64
  if id == UX_PFB
    gset(G_MENU, 0)
    pn_toggle(A_RES)
    ret 1
  end
  if id == UX_PFR
    gset(G_START, 0)
    gset(G_MENU, 11)
    ret 1
  end
  if id == UX_PFMARK
    r = prf_do(3, 0)
    rc_fresh()
    gset(G_MENU, 0)
    ret 1
  end
  if id == UX_PFKEEP
    ; of one that has ended: the report waits in the Task Manager until that is opened
    pbx_set(2, 0)
    ret 1
  end
  if id == UX_PFSTOP
    pfr_stop()
    ret 1
  end
  if id == UX_PFSEE
    pfr_stop()
    ret 1
  end
  if id == UX_PFX
    pfb_show(pfb_on(0))
    ret 1
  end
  if id == UX_PFS
    if pbx(4) == 0
      r = launch(A_TASK)
    end
    pbx_set(4, 0)
    ret 1
  end
  ret 0
endfn
; the end of a recording: the Task Manager reads it, saves the report and shows it
fn pfr_stop
  if rc_state() == 1
    r = prf_do(2, 0)
    rc_fresh()
  end
  pbx_set(2, 0)
  gset(G_MENU, 0)
  r = launch(A_TASK)
endfn
