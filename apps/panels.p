; apps/panels.p: the panels. A panel is a window that can dock to a side of the screen (M_DOCKR, M_DOCKL in shell/wm.p), so it
; slides in from the edge, can be pulled out into a window, put back, and stay on top. Each one is drawn at whatever size it has.
; Colour says what a thing is for: violet agents, blue network, green health and system, orange work, pink personal. Never alone:
; there is always a word or an icon beside it. Nothing here shows a number that nothing measured.
; where a panel's own content starts, from its top
const PN_LEAD 36
; per window
const PN_TAB 0
const PN_FILT 1
const PN_TOP 2
const CH_ILEN 5
; what is being typed in a panel, 256 bytes a window
static CHI 4096
const PN_SEL 7
const PN_SURE 8

; the same for a panel with nothing small under its title: docked, the title is large and needs air below it
fn pn_lead win:i64 -> i64
  if wm_docked(win) != 0
    ret PN_LEAD + 20
  end
  ret PN_LEAD
endfn

; ---------------------------------------------------------------- which apps are panels, and where each one lives
fn pn_is a:i64 -> i64
  if a == A_VEGA
    ret 1
  end
  if a >= A_HIVE
    if a <= A_CTL
      ret 1
    end
  end
  ret 0
endfn

; the settings cell that remembers how panel a was left: 0 never moved, else its mode + 1
fn pn_cell a:i64 -> i64
  if a == A_VEGA
    ret S_PANEL
  end
  ret S_PANEL + 1 + a - A_HIVE
endfn

; the side panel a docks to
fn pn_side a:i64 -> i64
  v = ss_get(pn_cell(a)) - 1
  if v >= M_DOCKR
    ret v
  end
  if lk_or(LK_PANEL_SIDE, 0) != 0
    ret M_DOCKL
  end
  ret M_DOCKR
endfn

; how panel a opens: a side, or M_NORMAL when it was left as a window
fn pn_mode a:i64 -> i64
  if ss_get(pn_cell(a)) == M_NORMAL + 1
    ret M_NORMAL
  end
  ret pn_side(a)
endfn

fn pn_width a:i64 -> i64
  ret imin(lk_or(LK_PANEL_WIDTH, 468), gget(G_W) - 2 * DOCKM)
endfn

fn pn_keep id:i64 mode:i64
  a = wget(id, W_APP)
  if pn_is(a) != 0
    ss_put(pn_cell(a), mode + 1)
  end
endfn

; 1 while panel a is on screen
fn pn_shown a:i64 -> i64
  id = wm_find(a)
  if id == 0
    ret 0
  end
  if wget(id, W_MIN) == 0
    ret 1
  end
  ret 0
endfn

; open panel a, or put it away when it is already in front
fn pn_toggle a:i64
  gset(G_START, 0)
  gset(G_MENU, 0)
  id = wm_find(a)
  if id == 0
    id = wm_open(a)
    ret
  end
  if wget(id, W_MIN) == 0
    wm_minimise(id)
  else
    wm_restore(id)
  end
endfn

; the pin of the title bar (stay on top). The square beside it docks and undocks, where other windows have maximise
fn pn_btns id:i64 x:i64 y:i64 w:i64
  if pn_is(wget(id, W_APP)) == 0
    ret
  end
  bx = x + w - 23 - 138 - 14
  col = th_ink()
  if wm_ontop(id) != 0
    rrect(bx, y + 8, 28, 28, pk(8, th_acc(), 256))
    col = 0xffffff
  else
    rrect(bx, y + 8, 28, 28, pk(8, col, 26))
  end
  ic(40, bx + 5, y + 13, 18, col)
endfn

; ---------------------------------------------------------------- colour with a meaning
; the strong form, for icons and lines; the pale form, for a card: text on it is ink or muted (apps/sdk.p, purpose colours)
fn hue_deep h:i64 -> i64
  ret pu_ink(h)
endfn
fn hue_pale h:i64 -> i64
  ret pu_tint(h)
endfn

fn pn_card x:i64 y:i64 w:i64 h:i64 hu:i64
  rrect(x, y, w, h, pk(12, hue_pale(hu), 256))
endfn

fn pn_bar x:i64 y:i64 w:i64 v:i64 hu:i64
  rrect(x, y, w, 6, pk(3, th_ink(), 28))
  p = clamp(v, 0, 100)
  if p > 0
    rrect(x, y, imax(w * p / 100, 6), 6, pk(3, pu_bar(hu), 256))
  end
endfn

; ---------------------------------------------------------------- a line of text put together from words and numbers
static PNB 256
static PNL 8
static PNS 480
fn pb_new
  l = static PNL
  l.u64[0] = 0
endfn
fn pb_c c:i64
  l = static PNL
  b = static PNB
  n = l.u64[0]
  if n < 250
    b[n] = c
    l.u64[0] = n + 1
  end
endfn
fn pb_k k:i64
  n = atext(k)
  a = static ATB
  for i 0 n
    pb_c(a[i])
  end
endfn
fn pb_n v:i64
  l = static PNL
  b = static PNB
  n = l.u64[0]
  if n < 220
    l.u64[0] = uw_itoa(b, n, v)
  end
endfn
; v is in tenths
fn pb_d v:i64
  pb_n(v / 10)
  pb_c(46)
  pb_c(48 + v % 10)
endfn
; bytes a second in the unit that fits
fn pb_rate v:i64
  if v < 1024
    pb_n(v)
    pb_k(AT_PN_BS)
    ret
  end
  if v < 1048576
    pb_n(v / 1024)
    pb_k(AT_PN_KBS)
    ret
  end
  pb_d(v / 104858)
  pb_k(AT_PN_MBS)
endfn
; MiB as MB or GB
fn pb_mib v:i64
  if v < 1024
    pb_n(v)
    pb_k(AT_PN_MB)
    ret
  end
  pb_d(v * 10 / 1024)
  pb_k(AT_PN_GB)
endfn
; draws it cut to the width packed in wc (fit); returns the width
fn pb_at f:i64 x:i64 y:i64 wc:i64 -> i64
  l = static PNL
  b = static PNB
  n = l.u64[0]
  s = slice b 0 n
  ret dtf(f, x, y, s, wc)
endfn
fn pb_right f:i64 rx:i64 y:i64 col:i64
  l = static PNL
  b = static PNB
  n = l.u64[0]
  s = slice b 0 n
  dsr(f, rx, y, s, col)
endfn

; ---------------------------------------------------------------- pieces
; the word for the network, AT_PN_N0 + this. Without an address of its own the computer can still be connected: to a paired one
fn pn_net -> i64
  net = clamp(gget(G_NET), 0, 3)
  if net == 1
    for r 0 8
      if dv_get(r, 0) != 0
        if dv_get(r, DV_ONLINE) != 0
          net = 2
        end
      end
    end
  end
  ret net
endfn

; n tabs from string k0 on, regions id0.. ; nw = n << 32 | width
fn pn_tabs id0:i64 x:i64 y:i64 nw:i64 k0:i64 sel:i64
  n = nw >> 32
  w = nw & 0xffffffff
  rrect(x, y, w, 34, pk(8, th_ink(), 22))
  tw = w / n
  for i 0 n
    if i == sel
      rrect(x + i * tw + 2, y + 2, tw - 4, 30, pk(7, th_ink(), 40))
      rrect(x + i * tw + 3, y + 3, tw - 6, 28, pk(6, th_card(), 250))
    end
    dkc(F_SMALL, x + i * tw, tw, y + 8, k0 + i, th_ink())
    hit(id0 + i, x + i * tw, y, tw, 34)
  end
endfn

; the line under a panel's title: what pb_ holds in a pale capsule with a dot, and the rule below the header
fn pn_status x:i64 y:i64 w:i64 hu:i64
  l = static PNL
  b = static PNB
  n = l.u64[0]
  s = slice b 0 n
  tw = imin(dtw(F_SMALL, s), w - 40)
  rrect(x, y, tw + 36, 26, pk(13, hue_pale(hu), 230))
  rrect(x + 11, y + 9, 8, 8, pk(4, pu_bar(hu), 256))
  dtf(F_SMALL, x + 26, y + 4, s, fit(w - 40, th_ink()))
  rrect(x - 20, y + 44, w + 40, 1, pk(0, th_line(), 256))
endfn

; a small coloured label; returns its width
fn pn_chip x:i64 y:i64 k:i64 hu:i64 -> i64
  w = dkw(F_TINY, k) + 18
  rrect(x, y, w, 22, pk(8, hue_pale(hu), 256))
  rrect(x, y, w, 22, pk(8, hue_deep(hu), 34))
  dk(F_TINY, x + 9, y + 3, k, th_ink())
  ret w
endfn

; a curve of sys_hist, all of it, scaled to mx (0: to its own highest reading)
fn pn_curve x:i64 y:i64 wh:i64 k:i64 mx:i64 hu:i64
  v = static PNS
  top = mx
  for i 0 60
    v.u64[i] = sys_hist(k, i)
    if mx == 0
      top = imax(top, v.u64[i])
    end
  end
  w = wh >> 16
  h = wh & 65535
  col = pu_bar(hu)
  top = imax(top, 1)
  spark(x, y, (w << 40) | (h << 24) | col, v, (60 << 40) | top)
endfn

; the same as a plain line in colour col, for the bars
fn pn_line x:i64 y:i64 wh:i64 k:i64 col:i64
  v = static PNS
  for i 0 60
    v.u64[i] = sys_hist(k, i)
  end
  spark(x, y, ((wh >> 16) << 40) | ((wh & 65535) << 24) | col, v, (60 << 40) | 100)
endfn

; the line that says why there are no numbers
fn pn_none x:i64 y:i64 w:i64 k:i64
  rrect(x, y, w, 44, pk(8, th_ink(), 14))
  dk(F_SMALL, x + 14, y + 13, k, th_muted())
endfn

; ---------------------------------------------------------------- Hive
fn hive_state i:i64 -> i64
  if agx_paused(i) != 0
    ret AT_PN_PAUSED
  end
  s = agx_state(i)
  if s == 2
    ret AT_AG_AWAKE
  end
  if s == 4
    ret AT_PN_ASKS
  end
  ret AT_AG_ASLEEP
endfn

; the round picture of agent i (-1: VEGA), 46 px, in a ring of its colour
fn hive_face i:i64 x:i64 y:i64 hu:i64
  rrect(x, y, 46, 46, pk(23, 0xffffff, 256))
  rrect(x + 2, y + 2, 42, 42, pk(21, hue_deep(hu), 50))
  if i < 0
    icon(app_glyph(A_VEGA), x + 10, y + 10, 26, PU_VIOLET)
  else
    agent_sprite(i, agent_mood(i), x - 1, y - 2)
  end
endfn

; one card: picture, name, where it runs, what it is for and does, a bar. i -1 is VEGA
fn hive_card i:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  have = agx_have()
  hu = PU_VIOLET
  if i >= 0
    hu = PU_BLUE + i
    if hu > PU_ROSE
      hu = PU_SLATE
    end
  end
  rrect(x, y, w, h, pk(12, 0xffffff, 150))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(11, hue_pale(hu), 256))
  hit(41 + i, x, y, w, h)
  ; a short panel shows every agent all the same: name and job stand beside the picture and the bar goes
  tight = 0
  fy = y + 10
  ny = y + 21
  cy = y + 18
  if h < 98
    tight = 1
    fy = y + (h - 46) / 2
    ny = y + h / 2 - 22
    cy = ny - 3
  end
  hive_face(i, x + 14, fy, hu)
  k = T_AG0 + i
  if i < 0
    k = T_APP0 + A_VEGA
  end
  r = utx(F_ROWT, F_ROWT_ASC, x + 74, ny, k, ink)
  cw_ = dkw(F_SMALL, AT_PN_LOCALC) + 24
  cx = x + w - cw_ - 12
  rrect(cx, cy, cw_, 28, pk(14, hue_deep(hu), 90))
  rrect(cx + 1, cy + 1, cw_ - 2, 26, pk(13, hue_pale(hu), 256))
  rrect(cx + 1, cy + 1, cw_ - 2, 26, pk(13, hue_deep(hu), 24))
  dkc(F_SMALL, cx, cw_, cy + 5, AT_PN_LOCALC, hue_deep(hu))
  ; what it is for, and what it does now
  work = 0
  pb_new()
  if i < 0
    pb_k(AT_PN_VJOB)
    if vega_present() != 0
      pb_k(AT_PN_VREADY)
    else
      pb_k(AT_PN_VSHORT)
    end
    if ch_busy() != 0
      work = 1
    end
  else
    n = text(T_AGD0 + i)
    tb = static TXT
    for q 0 n
      pb_c(tb[q])
    end
    pb_c(32)
    pb_c(132)
    pb_c(32)
    if have == 0
      pb_k(AT_AG_ASLEEP)
    else
      pb_k(hive_state(i))
      if agx_state(i) == 2
        work = 1
      end
    end
  end
  if tight != 0
    pb_at(F_SMALL, x + 74, y + h / 2 + 4, fit(w - 86, ink))
  else
    pb_at(F_BODY, x + 14, y + 62, fit(w - 28, ink))
  end
  ; nobody knows how long the work takes, so the bar travels while there is some and is empty when there is none
  if tight == 0
    by = y + h - 18
    bw = w - 28
    rrect(x + 14, by, bw, 7, pk(3, ink, 30))
    if work != 0
      t = gget(G_TICK) * 5 % (bw - 90)
      rrect(x + 14 + t, by, 90, 7, pk(3, pu_bar(hu), 256))
    end
  end
  if i >= 0
    if have != 0
      ; run it now; pause it or let it go on
      px = cx - 42
      rrect(px, cy - 2, 34, 32, pk(8, th_card(), 170))
      if agx_paused(i) != 0
        ic(42, px + 8, cy + 5, 18, ink)
      else
        ic(41, px + 8, cy + 5, 18, ink)
      end
      hit(30 + i, px, cy - 2, 34, 32)
      px -= 66
      rrect(px, cy - 2, 60, 32, pk(8, th_card(), 170))
      dkc(F_SMALL, px, 60, cy + 5, AT_AG_RUN, ink)
      hit(20 + i, px, cy - 2, 60, 32)
      if agx_paused(i) != 0
        ux_off(px, cy - 2, 60, 32, T_W_PAUSED)
      end
    end
  end
endfn

fn hive_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  bx = x + 20
  bw = w - 40
  yy = y + PN_LEAD + 16
  have = agx_have()
  n = 5
  held = 0
  if have != 0
    for i 0 n
      if agx_paused(i) != 0
        held += 1
      end
    end
  end
  hu = PU_GREEN
  pb_new()
  if have == 0
    hu = PU_AMBER
    pb_k(AT_PN_NOHIVE)
  else
    pb_k(AT_PN_ORCH)
    pb_n(n + 1 - held)
    pb_k(AT_PN_ORCH2)
  end
  pn_status(bx, yy, bw, hu)
  ; the whole Hive on or off
  if have != 0
    on = 1
    if held == n
      on = 0
    end
    toggle(4, bx + bw - 46, yy, on)
  end
  yy += 58
  ; a question goes first: someone is waiting for it
  if agx_pending() != 0
    pn_card(bx, yy, bw, 92, PU_ROSE)
    dk(F_SMALL, bx + 14, yy + 12, AT_AG_ASKING, ink)
    hot_set(1)
    btn(5, bx + 14, yy + 44, (bw - 40) / 2, AT_AG_ALLOW)
    btn(6, bx + 26 + (bw - 40) / 2, yy + 44, (bw - 40) / 2, AT_AG_DENY)
    yy += 104
  end
  foot = y + h - 66
  room = foot - 24 - yy
  step = clamp(room / (n + 1), 58, 124)
  cards = n + 1
  for i 0 cards
    ry = yy + i * step
    ch = step - 10
    if step < 108
      ch = step - 6
    end
    if ry + ch <= foot - 4
      hive_card(i - 1, bx, ry, bw, ch)
    end
  end
  ; the ledger, when there is one
  if have != 0
    pb_new()
    pb_n(agx_ledger())
    pb_k(AT_PN_LEDGER)
    k = AT_AG_CHAIN_OK
    if agx_verify() != 0
      k = AT_AG_CHAIN_BAD
    end
    pb_k(k)
    pb_at(F_TINY, bx, foot - 21, fit(bw, th_muted()))
  end
  rrect(x + 1, foot, w - 2, 1, pk(0, th_line(), 256))
  half = (bw - 12) / 2
  btn(2, bx, foot + 14, half, AT_PN_MANAGE)
  k = AT_PN_PAUSEALL
  if held == n
    k = AT_PN_GOALL
  end
  btn(3, bx + half + 12, foot + 14, half, k)
  if have == 0
    ux_off(bx + half + 12, foot + 14, half, 36, T_HIVE_ABSENT)
  end
endfn

fn hive_click win:i64 id:i64
  if id == 2
    launch(A_TASK)
    t = wm_find(A_TASK)
    if t != 0
      as_set(t, K_TAB, 2)
    end
  end
  if id >= 40
    if id < 46
      ; a card opens the conversation with whom it shows
      launch(A_VEGA)
      t = wm_find(A_VEGA)
      if t != 0
        if id - 40 < ch_whos()
          chat_click(t, id - 30)
        end
      end
    end
  end
  if id == 4
    id = 3
  end
  if id == 3
    held = 0
    for i 0 5
      if agx_paused(i) != 0
        held += 1
      end
    end
    on = 1
    if held == 5
      on = 0
    end
    agx_pause_all(on)
  end
  if id == 5
    agx_approve(1)
  end
  if id == 6
    agx_approve(0)
  end
  if id >= 20
    if id < 25
      agx_ask_default(id - 20)
    end
    if id >= 30
      i = id - 30
      if i < 5
        agx_pause(i, 1 - imin(agx_paused(i), 1))
      end
    end
  end
endfn

; ---------------------------------------------------------------- System resources
; 1 on a computer with one processor core: the word before the plural in apps/strings.txt
fn one_cpu -> i64
  if sys_get(SYS_CPUS) == 1
    ret 1
  end
  ret 0
endfn

; one row of the overview: k 0 processor, 1 memory, 2 network, 3 drive. Returns its height
fn res_row x:i64 y:i64 w:i64 k:i64 -> i64
  ink = th_ink()
  mut = th_muted()
  tx = x + 34
  gx = x + w - 108
  if k == 0
    ic(45, x, y + 4, 24, hue_deep(PU_GREEN))
    pb_new()
    pb_k(AT_PN_CPUC)
    pb_n(sys_get(SYS_LOAD))
    pb_c(37)
    pb_at(F_BODY, tx, y + 2, fit(w - 150, ink))
    pb_new()
    if sys_get(SYS_MHZ) > 0
      pb_d(sys_get(SYS_MHZ) / 100)
      pb_k(AT_PN_GHZ)
      pb_k(AT_PN_DOT)
    end
    pb_n(sys_get(SYS_CPUS))
    pb_k(AT_PN_CORES - one_cpu())
    pb_at(F_TINY, tx, y + 24, fit(w - 150, mut))
    pn_curve(gx, y, (108 << 16) | 40, 0, 100, PU_GREEN)
    ret 56
  end
  if k == 1
    ram = imax(sys_get(SYS_RAM), 1)
    pc_ = sys_get(SYS_RAMUSED) * 100 / ram
    ic(49, x, y + 3, 24, hue_deep(PU_VIOLET))
    pb_new()
    pb_k(AT_PN_MEMC)
    pb_n(pc_)
    pb_k(AT_PN_PCTP)
    pb_mib(sys_get(SYS_RAMUSED))
    pb_k(AT_PN_SLASH)
    pb_mib(sys_get(SYS_RAM))
    pb_c(41)
    pb_at(F_BODY, tx, y + 2, fit(w - 150, ink))
    pn_bar(tx, y + 27, w - 170, pc_, PU_VIOLET)
    pn_curve(gx, y + 4, (108 << 16) | 32, 1, 100, PU_VIOLET)
    ret 54
  end
  if k == 2
    ic(10, x, y - 2, 26, hue_deep(PU_BLUE))
    pb_new()
    pb_k(AT_PN_NETC)
    pb_rate(sys_get(SYS_RXB))
    pb_k(AT_PN_NETU)
    pb_rate(sys_get(SYS_TXB))
    pb_at(F_BODY, tx, y + 2, fit(w - 150, ink))
    pn_curve(gx, y - 4, (108 << 16) | 32, 2, 0, PU_BLUE)
    ret 40
  end
  ic(50, x, y + 3, 24, hue_deep(PU_AMBER))
  tot = sys_get(SYS_DISK)
  pb_new()
  if tot > 0
    pc_ = (tot - sys_get(SYS_DISKFREE)) * 100 / tot
    pb_k(AT_PN_DISKC)
    pb_n(pc_)
    pb_k(AT_PN_PFULL)
    pn_bar(gx, y + 11, 108, pc_, PU_AMBER)
  else
    pb_k(AT_PN_NODRIVE)
  end
  pb_at(F_BODY, tx, y + 2, fit(w - 150, ink))
  pb_new()
  pb_k(AT_PN_RDC)
  pb_rate(sys_get(SYS_RDB))
  pb_k(AT_PN_DOT)
  pb_k(AT_PN_WRC)
  pb_rate(sys_get(SYS_WRB))
  pb_at(F_TINY, tx, y + 24, fit(w - 150, mut))
  ret 56
endfn

; a name on the left, what pb_ holds on the right
fn res_fact x:i64 y:i64 w:i64 k:i64
  dk(F_SMALL, x, y, k, th_muted())
  pb_right(F_SMALL, x + w, y, th_ink())
endfn

; one subject in full: a large curve and its facts
fn res_full x:i64 y:i64 w:i64 k:i64
  hu = PU_AMBER
  mx = 100
  c = k - 1
  if k == 2
    hu = PU_VIOLET
  end
  if k == 3
    hu = PU_BLUE
    mx = 0
  end
  if k == 4
    hu = PU_GREEN
    mx = 0
    c = 4
  end
  pn_card(x, y, w, 140, hu)
  dk(F_TINY, x + 14, y + 10, AT_PN_MINUTE, th_muted())
  pn_curve(x + 12, y + 34, ((w - 24) << 16) | 96, c, mx, hu)
  fy = y + 156
  pb_new()
  if k == 1
    pb_n(sys_get(SYS_LOAD))
    pb_k(AT_PN_PCT)
    res_fact(x, fy, w, AT_PN_NOW)
    pb_new()
    pb_n(sys_get(SYS_CPUS))
    res_fact(x, fy + 28, w, AT_PN_CPUS)
    if sys_get(SYS_MHZ) > 0
      pb_new()
      pb_n(sys_get(SYS_MHZ))
      pb_k(AT_PN_MHZ)
      res_fact(x, fy + 56, w, AT_PN_CLOCK)
    end
  end
  if k == 2
    pb_mib(sys_get(SYS_RAMUSED))
    res_fact(x, fy, w, AT_PN_USED)
    pb_new()
    pb_mib(sys_get(SYS_RAM) - sys_get(SYS_RAMUSED))
    res_fact(x, fy + 28, w, AT_PN_FREE)
    pb_new()
    pb_mib(sys_get(SYS_RAM))
    res_fact(x, fy + 56, w, AT_PN_ALL)
  end
  if k == 3
    pb_rate(sys_get(SYS_RXB))
    res_fact(x, fy, w, AT_PN_RECV)
    pb_new()
    pb_rate(sys_get(SYS_TXB))
    res_fact(x, fy + 28, w, AT_PN_SENT)
    pb_new()
    kk = AT_PN_NOLINK
    if sys_get(SYS_LINK) != 0
      kk = AT_PN_LINK
    end
    pb_k(kk)
    res_fact(x, fy + 56, w, AT_PN_CABLE)
  end
  if k == 4
    pb_rate(sys_get(SYS_RDB))
    res_fact(x, fy, w, AT_PN_READ)
    pb_new()
    pb_rate(sys_get(SYS_WRB))
    res_fact(x, fy + 28, w, AT_PN_WRITE)
    pb_new()
    if sys_get(SYS_DISK) > 0
      pb_mib(sys_get(SYS_DISKFREE) / 1024)
    else
      pb_k(AT_PN_NODRIVE)
    end
    res_fact(x, fy + 56, w, AT_PN_FREE)
  end
endfn

; does task i belong under filter f (0 all, 1 yours, 2 the system's), and does its name hold what is typed in the search field?
fn res_in i:i64 f:i64 win:i64 -> i64
  k = tk_get(i, TK_KIND)
  sysk = 0
  if k == TKK_SYS
    sysk = 1
  end
  if f == 1
    if sysk == 1
      ret 0
    end
  end
  if f == 2
    if sysk == 0
      ret 0
    end
  end
  ql = as_get(win, CH_ILEN)
  if ql == 0
    ret 1
  end
  t = static CHI
  o = win * 256
  nb = static TMN
  n = tk_name(i, nb)
  at = 0
  while at + ql <= n
    good = 1
    for q 0 ql
      if dr_low(nb[at + q]) != dr_low(t[o + q])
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

; a task: picture, name, what it uses. Pressing the row brings up its End button
fn res_task i:i64 x:i64 y:i64 w:i64 sel:i64
  ink = th_ink()
  kind = tk_get(i, TK_KIND)
  if sel == i + 1
    rrect(x - 8, y, w + 16, 34, pk(8, ink, 20))
  end
  if kind == TKK_AGENT
    rrect(x, y + 6, 22, 22, pk(11, pu_bar(tk_get(i, TK_REF)), 256))
  else
    if kind == TKK_SYS
      rrect(x, y + 6, 22, 22, pk(6, pu_bar(PU_SLATE), 256))
      ic(44, x + 4, y + 10, 14, 0xffffff)
    else
      app_tile(tk_get(i, TK_REF), x, y + 6, 22)
    end
  end
  nb = static TMN
  nl = tk_name(i, nb)
  sn = slice nb 0 nl
  dtf(F_BODY, x + 34, y + 7, sn, fit(w - 222, ink))
  hit(100 + i, x - 8, y, w + 16, 34)
  if sel == i + 1
    if tk_get(i, TK_END) != 0
      rrect(x + w - 66, y + 1, 66, 32, pk(8, hue_deep(PU_ROSE), 256))
      dkc(F_SMALL, x + w - 66, 66, y + 8, AT_PN_END, 0xffffff)
      hit(200 + i, x + w - 66, y + 1, 66, 32)
      ret
    end
  end
  pb_new()
  if sys_get(SYS_OK) != 0
    if kind != TKK_AGENT
      pb_d(tk_get(i, TK_CPU))
      pb_k(AT_PN_PCTCPU)
    end
  end
  if tk_get(i, TK_KIB) > 0
    kib = tk_get(i, TK_KIB)
    if kib < 1024
      pb_n(kib)
      pb_k(AT_PN_KB)
    else
      pb_d(kib * 10 / 1024)
      pb_k(AT_PN_MB)
    end
    pb_k(AT_PN_DOT)
  end
  pb_k(AT_PN_ST0 + clamp(tk_get(i, TK_STATE), 0, 3))
  pb_right(F_SMALL, x + w, y + 8, th_muted())
endfn

fn res_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + PN_LEAD + 16
  tab = as_get(win, PN_TAB)
  ok = sys_get(SYS_OK)
  hu = PU_GREEN
  k = AT_PN_HEALTHY
  if ok == 0
    hu = PU_AMBER
    k = AT_PN_UNMEASURED
  else
    if sys_get(SYS_LOAD) >= 90
      hu = PU_AMBER
      k = AT_PN_BUSY
    end
    if sys_get(SYS_RAMUSED) * 100 / imax(sys_get(SYS_RAM), 1) >= 90
      hu = PU_AMBER
      k = AT_PN_FULL
    end
  end
  pb_new()
  pb_k(k)
  if ok != 0
    pb_k(AT_PN_DOT)
    pb_n(sys_get(SYS_CPUS))
    pb_k(AT_PN_ACTIVE - one_cpu())
    pb_mib(sys_get(SYS_RAMUSED))
    pb_k(AT_PN_SLASH)
    pb_mib(sys_get(SYS_RAM))
  end
  pn_status(bx, yy, bw, hu)
  yy += 58
  pn_tabs(10, bx, yy, (5 << 32) | bw, AT_PN_T0, tab)
  yy += 50
  if ok == 0
    pn_none(bx, yy, bw, AT_PN_NOMEASURE)
    yy += 60
  else
    if tab == 0
      for i 0 4
        yy += res_row(bx, yy, bw, i)
      end
      if sys_get(SYS_TEMP) > 0
        ic_at(bx, yy, 24, hue_deep(PU_ROSE))
        ic_l(12, 4, 12, 14)
        ic_ring(12, 17, 3)
        pb_new()
        pb_k(AT_PN_TEMPC)
        pb_n(sys_get(SYS_TEMP))
        pb_k(AT_PN_DEGC)
        pb_at(F_BODY, bx + 34, yy + 2, fit(w - 150, ink))
        yy += 36
      end
      if sys_get(SYS_BATST) & 16 != 0
        ; the battery: its charge, and how long it lasts or takes when the battery says
        ic_at(bx, yy, 24, hue_deep(PU_GREEN))
        ic_l(5, 8, 19, 8)
        ic_l(19, 8, 19, 18)
        ic_l(19, 18, 5, 18)
        ic_l(5, 18, 5, 8)
        ic_l(21, 11, 21, 15)
        pb_new()
        pb_k(AT_PN_BATT)
        if sys_get(SYS_BATT) >= 0
          pb_n(sys_get(SYS_BATT))
          pb_k(AT_PN_BATPCT)
        end
        if sys_get(SYS_BATMIN) >= 0
          if sys_get(SYS_BATST) & 2 != 0
            pb_k(AT_PN_BATCHG)
          else
            pb_k(AT_PN_BATDIS)
          end
          pb_n(sys_get(SYS_BATMIN))
        else
          if sys_get(SYS_BATST) & 8 != 0
            pb_k(AT_PN_BATAC)
          end
        end
        pb_at(F_BODY, bx + 34, yy + 2, fit(w - 150, ink))
        yy += 36
      end
    else
      res_full(bx, yy, bw, tab)
      yy += 250
    end
  end
  rrect(bx, yy + 2, bw, 1, pk(0, th_line(), 256))
  yy += 18
  ; what runs
  foot = y + h - 66
  n = tk_count()
  dk(F_BTN, bx, yy, AT_PN_TASKS, ink)
  yy += 32
  f = as_get(win, PN_FILT)
  pn_tabs(20, bx, yy, (3 << 32) | 210, AT_PN_F0, f)
  t = static CHI
  il = as_get(win, CH_ILEN)
  o = win * 256
  s = slice t o il
  foc = 0
  if gget(G_FOCUS) == win
    foc = 1
  end
  fx = bx + bw - 180
  rrect(fx, yy, 180, 34, pk(8, ink, 40))
  rrect(fx + 1, yy + 1, 178, 32, pk(7, th_card(), 250))
  ic(19, fx + 10, yy + 9, 16, mut)
  dtf(F_SMALL, fx + 34, yy + 8, s, fit(136, ink))
  if il > 0
    if foc != 0
      rrect(fx + 36 + imin(dtw(F_SMALL, s), 136), yy + 8, 1, 18, pk(0, ink, 256))
    end
  else
    dk(F_SMALL, fx + 34, yy + 8, AT_PN_FINDT, mut)
  end
  hit(1, fx, yy, 180, 34)
  yy += 42
  room = imax((foot - 4 - yy) / 36, 1)
  cnt = 0
  for i 0 n
    if res_in(i, f, win) != 0
      cnt += 1
    end
  end
  if cnt == 0
    dk(F_SMALL, bx, yy + 6, AT_DR_NONE, mut)
  end
  top = clamp(as_get(win, PN_TOP), 0, imax(cnt - room, 0))
  as_set(win, PN_TOP, top)
  j = 0
  for i 0 n
    if res_in(i, f, win) != 0
      if j >= top
        if j < top + room
          res_task(i, bx, yy + (j - top) * 36, bw, as_get(win, PN_SEL))
        end
      end
      j += 1
    end
  end
  rrect(x + 1, foot, w - 2, 1, pk(0, th_line(), 256))
  fw = bw
  if cnt > room
    ; more than fits: page through
    fw = bw - 100
    btn(3, bx + bw - 92, foot + 14, 42, AT_PN_PREV)
    btn(4, bx + bw - 42, foot + 14, 42, AT_PN_NEXT)
  end
  ; the longer word gets the wider button
  half = (fw - 12) / 2 + 12
  btn(2, bx, foot + 14, half, AT_PN_OPENTM)
  k = AT_PN_QUITALL
  if as_get(win, PN_SURE) != 0
    k = AT_PN_QUITSURE
  end
  btn(5, bx + half + 12, foot + 14, fw - half - 12, k)
endfn

fn res_key win:i64 c:i64
  t = static CHI
  n = as_get(win, CH_ILEN)
  if c == 8
    as_set(win, CH_ILEN, imax(n - 1, 0))
  end
  if c == 27
    as_set(win, CH_ILEN, 0)
  end
  if c >= 32
    if c < 127
      if n < 24
        t[win * 256 + n] = c
        as_set(win, CH_ILEN, n + 1)
      end
    end
  end
  as_set(win, PN_SEL, 0)
  as_set(win, PN_TOP, 0)
endfn

fn res_click win:i64 id:i64
  if id != 5
    as_set(win, PN_SURE, 0)
  end
  if id == 2
    launch(A_TASK)
  end
  if id == 3
    as_set(win, PN_TOP, imax(as_get(win, PN_TOP) - 1, 0))
  end
  if id == 4
    as_set(win, PN_TOP, as_get(win, PN_TOP) + 1)
  end
  if id == 5
    if as_get(win, PN_SURE) == 0
      as_set(win, PN_SURE, 1)
    else
      as_set(win, PN_SURE, 0)
      ; the user's own, the last first, and not this panel. An Editor with unsaved work stays open and asks
      i = tk_count() - 1
      while i >= 0
        if tk_get(i, TK_END) != 0
          if tk_get(i, TK_WIN) != win
            r = tk_end(i)
          end
        end
        i -= 1
      end
    end
  end
  if id >= 10
    if id < 15
      as_set(win, PN_TAB, id - 10)
    end
    if id >= 20
      if id < 23
        as_set(win, PN_FILT, id - 20)
        as_set(win, PN_TOP, 0)
        as_set(win, PN_SEL, 0)
      end
    end
    if id >= 100
      if id < 100 + TK_MAX
        if as_get(win, PN_SEL) == id - 99
          as_set(win, PN_SEL, 0)
        else
          as_set(win, PN_SEL, id - 99)
        end
      end
      if id >= 200
        if id < 200 + TK_MAX
          r = tk_end(id - 200)
          as_set(win, PN_SEL, 0)
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- Jepa and kernel
fn jepa_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + pn_lead(win) + 14
  dk(F_BTN, bx, yy, AT_PN_RFX, ink)
  dk(F_TINY, bx, yy + 24, AT_PN_RFX_D, mut)
  yy += 54
  pn_card(bx, yy, bw, 74, PU_VIOLET)
  dk(F_TINY, bx + 14, yy + 10, AT_PN_SEES, mut)
  dk(F_ROWT, bx + 14, yy + 34, AT_PN_W0 + clamp(rfx_get(0), 0, 2), ink)
  if rfx_get(1) != 0
    r = pn_chip(bx + bw - 130, yy + 26, AT_PN_ODD, PU_AMBER)
  else
    r = pn_chip(bx + bw - 130, yy + 26, AT_PN_USUAL, PU_GREEN)
  end
  yy += 86
  ; how far the last forecast was off: the measure of how well it knows this computer
  pn_card(bx, yy, bw, 66, PU_BLUE)
  dk(F_SMALL, bx + 14, yy + 12, AT_PN_OFF, ink)
  e = rfx_get(2) * 1000 / 65536
  pb_new()
  pb_d(e)
  pb_k(AT_PN_PCT)
  pb_right(F_SMALL, bx + bw - 14, yy + 12, ink)
  pn_bar(bx + 14, yy + 44, bw - 28, e / 10, PU_BLUE)
  yy += 80
  dk(F_BTN, bx, yy, AT_PN_WANTS, ink)
  yy += 30
  pb_new()
  pb_n(rfx_get(3))
  pb_k(AT_PN_MS)
  res_fact(bx, yy, bw, AT_PN_SLICE)
  pb_new()
  pb_n(rfx_get(4))
  k = AT_PN_PAGES
  if rfx_get(4) == 1
    k = AT_PN_PAGE1
  end
  pb_k(k)
  res_fact(bx, yy + 28, bw, AT_PN_AHEAD)
  pb_new()
  pb_k(AT_PN_S0 + clamp(rfx_get(5), 0, 2))
  res_fact(bx, yy + 56, bw, AT_PN_SPEED)
  yy += 88
  dk(F_TINY, bx, yy, AT_PN_ONLYSAYS, mut)
  yy += 38
  sep(bx, yy, bw)
  yy += 16
  dk(F_BTN, bx, yy, AT_PN_KERNEL, ink)
  yy += 32
  if sys_get(SYS_OK) == 0
    pn_none(bx, yy, bw, AT_PN_NOMEASURE)
    ret
  end
  pb_new()
  pb_n(sys_get(SYS_CPUS))
  res_fact(bx, yy, bw, AT_PN_CPUS)
  pb_new()
  pb_d(sys_get(SYS_TDESK))
  pb_k(AT_PN_PCT)
  res_fact(bx, yy + 28, bw, AT_PN_KDESK)
  pb_new()
  pb_d(sys_get(SYS_TNET))
  pb_k(AT_PN_PCT)
  res_fact(bx, yy + 56, bw, AT_PN_KNET)
  pb_new()
  pb_d(sys_get(SYS_TUSB))
  pb_k(AT_PN_PCT)
  res_fact(bx, yy + 84, bw, AT_PN_KUSB)
  if agx_have() != 0
    pb_new()
    pb_n(agx_ledger())
    res_fact(bx, yy + 112, bw, AT_AG_LEDGER)
    pb_new()
    k = AT_AG_CHAIN_OK
    if agx_verify() != 0
      k = AT_AG_CHAIN_BAD
    end
    pb_k(k)
    res_fact(bx, yy + 140, bw, AT_PN_CHAIN)
  end
endfn

; ---------------------------------------------------------------- Devices
; ---------------------------------------------------------------- Personalise: the designer kit
fn pers_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + pn_lead(win) + 14
  ; on a short panel everything stands closer, so that nothing ends up under the two buttons
  sm = 0
  sh = 60
  col = 2
  if h < 724
    sm = 1
    sh = 36
    col = 3
  end
  if sm == 0
    dk(F_BTN, bx, yy, AT_PN_THEME, ink)
    yy += 30
  end
  cwid = (bw - 24) / 3
  cur = ss_get(S_THEME)
  for i 0 3
    px = bx + i * (cwid + 12)
    if cur == i
      rrect(px - 3, yy - 3, cwid + 6, sh + 6, pk(14, th_acc(), 256))
    end
    c1 = 0x1a1013
    c2 = 0xe8602a
    if i == 1
      c1 = 0x5a1220
      c2 = 0xff4e2e
    end
    if i == 2
      c1 = 0xf6f3ee
      c2 = 0xd9b45a
    end
    grad(px, yy, cwid, sh, (12 << 16) | 256, (c2 << 24) | c1)
    tw = utw(F_TINY, T_SK0 + i)
    r = utx(F_TINY, F_TINY_ASC, px + (cwid - tw) / 2, yy + sh + 6, T_SK0 + i, ink)
    hit(10 + i, px, yy, cwid, sh)
  end
  yy += sh + 38 - sm * 6
  sel = 1 - ss_get(S_DARK)
  if ss_get(S_AUTO) != 0
    sel = 2
  end
  pn_tabs(20, bx, yy, (3 << 32) | bw, AT_PN_M0, sel)
  if cur == 2
    ux_off(bx, yy, bw / 3, 34, T_W_MARBLE)
  end
  yy += 52 - sm * 8
  dk(F_BTN, bx, yy + 4, AT_ST_ACCENT, ink)
  for i 0 6
    sw = bx + bw - 6 * 44 + i * 44
    if ss_get(S_ACC) == i
      rrect(sw - 3, yy - 1, 34, 34, pk(17, ink, 60))
    end
    rrect(sw, yy + 2, 28, 28, pk(14, accent_col(i), 256))
    hit(30 + i, sw - 3, yy - 1, 34, 34)
  end
  yy += 52 - sm * 8
  dk(F_BTN, bx, yy, AT_PN_CORNER, ink)
  v = lk_or(LK_CORNER, 8)
  dnum(F_SMALL, bx + bw - 24, yy + 2, v, mut)
  slider(40, bx + 150, yy, bw - 200, v * 100 / 24)
  yy += 40 - sm * 7
  dk(F_BTN, bx, yy, AT_PN_SOLID, ink)
  v = lk_or(LK_CARD_OPACITY, 240)
  v = (v - 120) * 100 / 136
  dnum(F_SMALL, bx + bw - 34, yy + 2, clamp(v, 0, 100), mut)
  slider(41, bx + 150, yy, bw - 200, clamp(v, 0, 100))
  yy += 40 - sm * 7
  dk(F_BTN, bx, yy, AT_PN_PWIDTH, ink)
  v = lk_or(LK_PANEL_WIDTH, 468)
  dnum(F_SMALL, bx + bw - 34, yy + 2, v, mut)
  slider(42, bx + 150, yy, bw - 200, (v - 420) * 100 / 200)
  yy += 46 - sm * 9
  dk(F_BTN, bx, yy + 8, AT_PN_PSIDE, ink)
  pn_tabs(24, bx + bw - 220, yy, (2 << 32) | 220, AT_PN_SR, imin(lk_or(LK_PANEL_SIDE, 0), 1))
  yy += 54 - sm * 12
  sep(bx, yy, bw)
  yy += 14 - sm * 5
  dk(F_BTN, bx, yy, AT_PN_LOOKS, ink)
  yy += 28 - sm * 4
  half = (bw - 12) / 2
  cwid = (bw - (col - 1) * 12) / col
  for i 0 LK_LOOKS
    btn(50 + i, bx + (i % col) * (cwid + 12), yy + (i / col) * 44, cwid, AT_LK_NM0 + i * 2)
  end
  btn(60, bx, y + h - 54, half, AT_PN_UNDO)
  if lk_can_undo() == 0
    ux_off(bx, y + h - 54, half, 36, T_W_UNDO)
  end
  btn(61, bx + half + 12, y + h - 54, half, AT_PN_ALLSET)
endfn

; try one number: it goes back by itself unless it is kept (apps/look.p)
fn pers_try k:i64 v:i64
  lk_begin()
  r = lk_put(k, v)
  if r != 0
    r = lk_go()
  end
endfn

; the arrows on a slider: one step of d
fn pers_nudge id:i64 d:i64 -> i64
  if id == 40
    pers_try(LK_CORNER, clamp(lk_or(LK_CORNER, 8) + d / 5, 0, 24))
    ret 1
  end
  if id == 41
    pers_try(LK_CARD_OPACITY, clamp(lk_or(LK_CARD_OPACITY, 240) + d, 120, 256))
    ret 1
  end
  if id == 42
    pers_try(LK_PANEL_WIDTH, clamp(lk_or(LK_PANEL_WIDTH, 468) + d * 2, 420, 620))
    ret 1
  end
  ret 0
endfn

fn pers_click win:i64 id:i64 x:i64
  px = wget(win, W_X) + 20 + 150
  bw = wget(win, W_W) - 40
  v = slider_val(px, bw - 200, x)
  if id >= 10
    if id < 13
      theme_set(id - 10)
    end
  end
  if id == 20
    ss_put(S_AUTO, 0)
    ss_put(S_DARK, 1)
  end
  if id == 21
    ss_put(S_AUTO, 0)
    ss_put(S_DARK, 0)
  end
  if id == 22
    ss_put(S_AUTO, 1)
    mode_follow()
  end
  if id == 24
    pers_try(LK_PANEL_SIDE, 0)
  end
  if id == 25
    pers_try(LK_PANEL_SIDE, 1)
  end
  if id >= 30
    if id < 36
      ss_put(S_ACC, id - 30)
    end
  end
  if id == 40
    pers_try(LK_CORNER, v * 24 / 100)
  end
  if id == 41
    pers_try(LK_CARD_OPACITY, 120 + v * 136 / 100)
  end
  if id == 42
    pers_try(LK_PANEL_WIDTH, 420 + v * 2)
  end
  if id >= 50
    if id < 50 + LK_LOOKS
      lk_named(id - 50)
      r = lk_go()
    end
  end
  if id == 60
    r = lk_undo()
  end
  if id == 61
    settings_open(1)
  end
endfn

; ---------------------------------------------------------------- Quick settings
fn ctl_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + pn_lead(win) + 14
  tw = (bw - 24) / 3
  for i 0 6
    on = 0
    icon = 12
    hu = PU_AMBER
    if i == 0
      on = ss_get(S_NIGHT)
      icon = 14
    end
    if i == 1
      on = ss_get(S_REDUCE)
      icon = 17
      hu = PU_BLUE
    end
    if i == 2
      on = ss_get(S_CONTRAST)
      icon = 26
      hu = PU_GREEN
    end
    if i == 3
      on = 1 - ss_get(S_DARK)
    end
    if i == 4
      on = 1 - imin(pref_get(P_NOLAVA), 1)
      icon = 28
      hu = PU_ROSE
    end
    if i == 5
      on = ss_get(S_CLOCK24)
      icon = 24
      hu = PU_VIOLET
    end
    px = bx + (i % 3) * (tw + 12)
    py = yy + (i / 3) * 82
    if on != 0
      pn_card(px, py, tw, 72, hu)
      rrect(px + tw - 22, py + 12, 8, 8, pk(4, hue_deep(hu), 256))
    else
      lifted(px, py, tw, 72, 12)
    end
    ic(icon, px + 12, py + 12, 20, hue_deep(hu))
    r = t_small(px + 12, py + 44, T_C0 + i, ink)
    hit(10 + i, px, py, tw, 72)
    if i == 3
      if ss_get(S_THEME) == 2
        ux_off(px, py, tw, 72, T_W_MARBLE)
      end
    end
  end
  yy += 180
  ic(12, bx, yy + 2, 22, ink)
  slider(20, bx + 40, yy, bw - 90, ss_get(S_BRIGHT))
  dnum(F_SMALL, bx + bw - 34, yy + 2, ss_get(S_BRIGHT), mut)
  yy += 48
  ; the ways out to the rest: one line each
  for i 0 4
    py = yy + i * 50
    lifted(bx, py, bw, 42, 10)
    icon = 10
    hu = PU_BLUE
    if i == 1
      icon = 46
    end
    if i == 2
      icon = 47
      hu = PU_ROSE
    end
    if i == 3
      icon = 4
      hu = PU_GREEN
    end
    ic(icon, bx + 14, py + 11, 20, hue_deep(hu))
    dk(F_SMALL, bx + 48, py + 12, AT_PN_Q0 + i, ink)
    if i == 0
      net = pn_net()
      dkr(F_TINY, bx + bw - 14, py + 13, AT_PN_N0 + net, mut)
    end
    hit(30 + i, bx, py, bw, 42)
    cur_area(bx, py, bw, 42, CU_HAND)
  end
endfn

fn ctl_click win:i64 id:i64 x:i64
  a = id - 10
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
  if id == 20
    v = slider_val(wget(win, W_X) + 60, wget(win, W_W) - 130, x)
    ss_put(S_BRIGHT, imax(v, 20))
  end
  if id == 30
    settings_open(2)
  end
  if id == 31
    launch(A_DEV)
  end
  if id == 32
    launch(A_PERS)
  end
  if id == 33
    launch(A_SET)
  end
endfn

; ---------------------------------------------------------------- VEGA and the agents: conversations
; The list on top holds the saved conversations (apps/chat.p); the text is the file, read afresh for every frame. A line that starts
; with "> " is the user's, "< " an answer, two blanks go on with the one before.
const CH_F 3
const CH_WHO 4
const CH_CNT 6
static CHTX 8192
static CHM 64

fn chat_init win:i64
  n = ch_count()
  if n > 0
    as_set(win, CH_F, ch_file(n - 1))
  end
endfn

; draws one message wrapped to w, or only measures it when y is below 0; returns its height
fn chat_wrap x:i64 y:i64 w:i64 a:i64 e:i64 col:i64 -> i64
  b = static CHTX
  h = 0
  while a < e
    ; the longest run that fits, cut at a blank
    n = 0
    sp = 0
    while a + n < e
      c = b[a + n]
      if c == 10
        break
      end
      if c == 32
        sp = n
      end
      m = n + 1
      s = slice b a m
      if dtw(F_BODY, s) > w
        if sp > 0
          n = sp
        end
        break
      end
      n += 1
    end
    if n == 0
      if b[a] != 10
        n = 1
      end
    end
    if y >= 0
      if n > 0
        s = slice b a n
        dt(F_BODY, x, y + h, s, col)
      end
    end
    h += 24
    a += n
    if a < e
      if b[a] == 10
        ; the two blanks that mark the next line as part of this message
        a += 3
      else
        if b[a] == 32
          a += 1
        end
      end
    end
  end
  ret h
endfn

; where the message that starts at a ends
fn chat_end a:i64 n:i64 -> i64
  b = static CHTX
  i = a
  while i < n
    if b[i] == 10
      if i + 1 >= n
        ret i
      end
      if b[i + 1] != 32
        ret i
      end
    end
    i += 1
  end
  ret n
endfn

; the messages of the conversation in CHTX, n bytes: the newest ends at low, and nothing is drawn above yy
fn chat_msgs bx:i64 yy:i64 bw:i64 low:i64 n:i64
  ink = th_ink()
  mut = th_muted()
  b = static CHTX
  ; from the last message up, as long as there is room
  e = n
  while e > 0
    a = e - 1
    while a > 0
      if b[a - 1] == 10
        if b[a] != 32
          break
        end
      end
      a -= 1
    end
    me = 0
    if b[a] == 62
      me = 1
    end
    stop = chat_end(a, n)
    from = a + 2
    mw = bw - 80
    th = chat_wrap(0, 0 - 1, mw, from, stop, ink)
    if low - th - 18 < yy
      ; an answer longer than the panel: its end is what is new, so say that there is more
      dk(F_TINY, bx, yy, AT_PN_CHMORE, mut)
      break
    end
    top = low - th - 16
    if me != 0
      rrect(bx + 56, top, bw - 56, th + 14, pk(12, pu_tint(PU_VIOLET), 256))
      v = chat_wrap(bx + 68, top + 8, mw, from, stop, ink)
    else
      rrect(bx, top, bw - 56, th + 14, pk(12, ink, 14))
      v = chat_wrap(bx + 12, top + 8, mw, from, stop, ink)
    end
    low = top - 8
    e = a
  end
endfn

; the line that is being written, and Send
fn chat_line win:i64 bx:i64 iy:i64 bw:i64
  mut = th_muted()
  ; what is being written
  t = static CHI
  il = as_get(win, CH_ILEN)
  o = win * 256
  s = slice t o il
  foc = 0
  if gget(G_FOCUS) == win
    foc = 1
  end
  ; a long line shows its end
  cut = 0
  while cut < il
    m = il - cut
    p = o + cut
    s = slice t p m
    if dtw(F_BODY, s) <= bw - 124
      break
    end
    cut += 1
  end
  tfield(bx, iy, bw - 92, s, foc)
  ids = 0
  if wget(win, W_APP) == A_DEV
    ids = 30
  end
  hit(ids + 1, bx, iy, bw - 92, 36)
  hot_set(1)
  btn(ids + 2, bx + bw - 82, iy, 82, AT_PN_SEND)
  if il == 0
    k = AT_PN_VTRY
    if wget(win, W_APP) == A_DEV
      k = AT_PN_DVTRY
    end
    dk(F_SMALL, bx + 20, iy + 9, k, mut)
    ux_off(bx + bw - 82, iy, 82, 36, T_W_EMPTY)
  end
endfn

; nothing said yet: who is here, what they are for, and for VEGA three things that work in every build. A press puts the words in the line
fn chat_empty win:i64 bx:i64 yy:i64 bw:i64 low:i64
  ink = th_ink()
  mut = th_muted()
  who = as_get(win, CH_WHO)
  k = AT_PN_CHHELLO
  if who > 0
    k = AT_PN_CHHELLO2
  end
  cy = yy + imax((low - yy - 330) / 2, 0)
  hu = PU_VIOLET
  if who > 0
    hu = imin(who, PU_SLATE)
  end
  rrect(bx + bw / 2 - 40, cy, 80, 80, pk(40, hue_pale(hu), 256))
  if who == 0
    ic(6, bx + bw / 2 - 20, cy + 20, 40, hue_deep(hu))
  else
    agent_sprite(who - 1, 1, bx + bw / 2 - 24, cy + 16)
  end
  dkc(F_BODY, bx, bw, cy + 98, k, ink)
  if who > 0
    ret
  end
  if vega_present() == 0
    dkc(F_SMALL, bx, bw, cy + 126, AT_PN_VNONE, mut)
  end
  for i 0 3
    by = cy + 166 + i * 50
    lifted(bx + 20, by, bw - 40, 42, 10)
    ic(6, bx + 34, by + 12, 18, hue_deep(PU_VIOLET))
    dk(F_SMALL, bx + 64, by + 12, AT_PN_VSAY0 + i, ink)
    hit(40 + i, bx + 20, by, bw - 40, 42)
    cur_area(bx + 20, by, bw - 40, 42, CU_HAND)
  end
endfn

fn chat_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + pn_lead(win) + 14
  f = as_get(win, CH_F)
  if f != 0
    if vfs_kind(f) != VKIND_FILE
      f = 0
      as_set(win, CH_F, 0)
    end
  end
  ; with whom: VEGA and each agent. The one that is chosen gets the next new conversation
  who = as_get(win, CH_WHO)
  if f != 0
    who = ch_who(f)
  end
  nb = static CHM
  nw = ch_whos()
  if nw > 1
    track(bx, yy, bw, 36, 9)
    ; each as wide as its name asks for, with the same room around it
    room = bw
    for i 0 nw
      nl = ch_who_name(i, nb)
      s = slice nb 0 nl
      room -= dtw(F_TINY, s)
    end
    tx = bx
    for i 0 nw
      nl = ch_who_name(i, nb)
      s = slice nb 0 nl
      tw = bw / nw
      if room >= nw * 6
        tw = dtw(F_TINY, s) + room / nw
      end
      if i == who
        rrect(tx + 2, yy + 2, tw - 4, 32, pk(7, th_card(), 250))
      end
      lw = imin(dtw(F_TINY, s), tw - 4)
      dtf(F_TINY, tx + (tw - lw) / 2, yy + 11, s, fit(tw - 4, ink))
      hit(10 + i, tx, yy + 1, tw, 34)
      tx += tw
    end
    yy += 46
  end
  ; the conversations with this one: earlier, later, new
  mine = 0
  at = 0
  for i 0 ch_count()
    g = ch_file(i)
    if ch_who(g) == who
      mine += 1
      if g == f
        at = mine
      end
    end
  end
  pb_new()
  if at > 0
    pb_n(at)
    pb_k(AT_PN_CHOF)
    pb_n(mine)
  else
    pb_k(AT_PN_CHNEW)
  end
  pb_at(F_SMALL, bx, yy + 9, fit(150, mut))
  btn(3, bx + bw - 210, yy, 40, AT_PN_CHL)
  if at <= 1
    ux_off(bx + bw - 210, yy, 40, 36, T_W_CHFIRST)
  end
  btn(4, bx + bw - 164, yy, 40, AT_PN_CHR)
  last = 0
  if at == mine
    last = 1
  end
  if at == 0
    last = 1
  end
  if last != 0
    ux_off(bx + bw - 164, yy, 40, 36, T_W_CHLAST)
  end
  btn(5, bx + bw - 116, yy, 116, AT_PN_CHADD)
  if f == 0
    ux_off(bx + bw - 116, yy, 116, 36, T_W_CHNEW)
  end
  yy += 48
  iy = y + h - 58
  if agx_pending() != 0
    if who > 0
      pn_card(bx, iy - 58, bw, 48, PU_ROSE)
      dk(F_SMALL, bx + 14, iy - 43, AT_PN_ASKS, ink)
      hot_set(1)
      btn(6, bx + bw - 204, iy - 52, 92, AT_AG_ALLOW)
      btn(7, bx + bw - 104, iy - 52, 92, AT_AG_DENY)
      iy -= 60
    end
  end
  ; the messages, the newest at the bottom
  b = static CHTX
  n = 0
  if f != 0
    n = afs_read(f, 0, b, 8192)
  end
  low = iy - 12
  if ch_busy() == f
    if f != 0
      ; three dots while the model writes
      for i 0 3
        al = 60
        if gget(G_TICK) / 8 % 3 == i
          al = 200
        end
        rrect(bx + 6 + i * 14, low - 18, 8, 8, pk(4, ink, al))
      end
      low -= 34
    end
  end
  chat_msgs(bx, yy, bw, low, n)
  if n == 0
    chat_empty(win, bx, yy, bw, low)
  end
  chat_line(win, bx, y + h - 58, bw)
endfn

fn chat_send win:i64
  n = as_get(win, CH_ILEN)
  if n == 0
    ret
  end
  f = as_get(win, CH_F)
  if f == 0
    f = ch_new(as_get(win, CH_WHO))
    if f == 0
      ret
    end
    as_set(win, CH_F, f)
  end
  t = static CHI
  o = win * 256
  s = slice t o n
  if ch_send(f, s) != 3
    as_set(win, CH_ILEN, 0)
  end
endfn

fn chat_key win:i64 c:i64
  if c == 13
    if wget(win, W_APP) == A_DEV
      dev_send(win)
    else
      chat_send(win)
    end
    ret
  end
  t = static CHI
  o = win * 256
  n = as_get(win, CH_ILEN)
  if c == 8
    if n > 0
      as_set(win, CH_ILEN, n - 1)
    end
    ret
  end
  if c >= 32
    if c < 127
      if n < 200
        t[o + n] = c
        as_set(win, CH_ILEN, n + 1)
      end
    end
  end
endfn

; the conversation d places from the one that is open, with the same partner
fn chat_step win:i64 d:i64
  f = as_get(win, CH_F)
  if f == 0
    ret
  end
  who = ch_who(f)
  prev = 0
  hit_ = 0
  for i 0 ch_count()
    g = ch_file(i)
    if ch_who(g) == who
      if hit_ == 1
        if d > 0
          as_set(win, CH_F, g)
        end
        hit_ = 2
      end
      if g == f
        hit_ = 1
        if d < 0
          if prev != 0
            as_set(win, CH_F, prev)
          end
        end
      end
      prev = g
    end
  end
endfn

fn chat_click win:i64 id:i64
  if id >= 40
    if id < 43
      n = atext(AT_PN_VSAY0 + id - 40)
      a = static ATB
      t = static CHI
      for i 0 n
        t[win * 256 + i] = a[i]
      end
      as_set(win, CH_ILEN, n)
      ret
    end
  end
  if id == 2
    chat_send(win)
  end
  if id == 3
    chat_step(win, 0 - 1)
  end
  if id == 4
    chat_step(win, 1)
  end
  if id == 5
    f = as_get(win, CH_F)
    if f != 0
      as_set(win, CH_WHO, ch_who(f))
    end
    as_set(win, CH_F, 0)
  end
  if id == 6
    agx_approve(1)
  end
  if id == 7
    agx_approve(0)
  end
  if id >= 10
    w = id - 10
    if w < ch_whos()
      ; its latest conversation, or an empty one
      as_set(win, CH_WHO, w)
      as_set(win, CH_F, 0)
      for i 0 ch_count()
        g = ch_file(i)
        if ch_who(g) == w
          as_set(win, CH_F, g)
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- the dispatcher's one door to all panels
; ---------------------------------------------------------------- Devices: other computers that run NeOS (apps/link.p)
const DEV_SEL 4
const DEV_SURE 6
static DVN 128

fn dev_state x:i64 y:i64 w:i64 -> i64
  ink = th_ink()
  mut = th_muted()
  st = dv_state()
  nb = static DVN
  if st == DV_COMPARE
    pn_card(x, y, w, 208, PU_AMBER)
    dkc(F_BTN, x, w, y + 14, AT_PN_DVC1, ink)
    ; always six digits, with zeros in front
    v = dv_code()
    d = 100000
    pb_new()
    for i 0 6
      pb_c(48 + v / d % 10)
      d = d / 10
      if i == 2
        pb_c(32)
      end
    end
    ls = static PNL
    b = static PNB
    n = ls.u64[0]
    s = slice b 0 n
    dw = dtw(F_TITLE, s)
    dt(F_TITLE, x + (w - dw) / 2, y + 36, s, ink)
    dkc(F_TINY, x, w, y + 126, AT_PN_DVC2, mut)
    half = (w - 44) / 2
    btn(6, x + 16, y + 156, half, AT_PN_DVNO)
    btn(5, x + 28 + half, y + 156, half, AT_PN_DVYES)
    ret 220
  end
  if st == DV_IDLE
    half = (w - 12) / 2
    btn(1, x, y, half, AT_PN_DVSHOW)
    btn(3, x + half + 12, y, half, AT_PN_DVLOOK)
    if dv_ready() == 0
      ux_off(x, y, half, 36, T_W_PAIR)
      ux_off(x + half + 12, y, half, 36, T_W_PAIR)
    end
    dk(F_TINY, x, y + 46, AT_PN_DVHOW, fit(w, mut))
    ret 72
  end
  k = AT_PN_DVS1
  hu = PU_BLUE
  if st == DV_LOOKING
    k = AT_PN_DVS2
  end
  if st == DV_WAITING
    k = AT_PN_DVS4
  end
  if st == DV_PAIRED
    k = AT_PN_DVS5
    hu = PU_GREEN
  end
  if st == DV_FAILED
    k = AT_PN_DVS6
    hu = PU_ROSE
  end
  pn_card(x, y, w, 60, hu)
  dk(F_BTN, x + 14, y + 10, k, fit(w - 120, ink))
  if st == DV_FAILED
    w5 = clamp(dv_why(), 1, 5)
    dk(F_TINY, x + 14, y + 36, AT_DV_W1 + w5 - 1, fit(w - 120, mut))
  else
    if st != DV_PAIRED
      pb_new()
      pb_n(dv_left())
      pb_k(AT_PN_DVSEC)
      pb_at(F_TINY, x + 14, y + 36, fit(w - 120, mut))
    end
  end
  ke = AT_PN_DVSTOP
  if st >= DV_PAIRED
    ke = AT_PN_DVOK
  end
  btn(4, x + w - 100, y + 12, 88, ke)
  yy = y + 70
  if st == DV_LOOKING
    nf = dv_found()
    for i 0 nf
      lifted(x, yy, w, 48, 10)
      ic(46, x + 14, yy + 14, 20, hue_deep(PU_BLUE))
      n = dv_found_name(i, nb)
      s = slice nb 0 n
      dtf(F_BODY, x + 46, yy + 14, s, fit(w - 160, ink))
      btn(10 + i, x + w - 100, yy + 6, 88, AT_PN_DVPAIR)
      yy += 54
    end
    if nf == 0
      dk(F_SMALL, x, yy + 2, AT_PN_DVNONE, mut)
      yy += 28
    end
  end
  ret yy - y + 4
endfn

; how paired device r is: load and memory, or that it does not answer
fn dev_how r:i64
  pb_new()
  if dv_get(r, DV_ONLINE) == 0
    pb_k(AT_DV_AWAY)
    ret
  end
  pb_k(AT_PN_DVLOAD)
  pb_n(dv_get(r, DV_LOAD))
  pb_k(AT_DV_MEM)
  pb_mib(dv_get(r, DV_RAMUSED))
  pb_k(AT_PN_CHOF)
  pb_mib(dv_get(r, DV_RAM))
endfn

; one paired device: what was said, the look, what it may do here
fn dev_one win:i64 r:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  nb = static DVN
  btn(30, x, y, 40, AT_PN_CHL)
  n = dv_name(r, nb)
  s = slice nb 0 n
  dtf(F_BTN, x + 54, y + 1, s, fit(w - 60, ink))
  dev_how(r)
  pb_at(F_TINY, x + 54, y + 23, fit(w - 60, mut))
  yy = y + 48
  lifted(x, yy, w, 44, 10)
  dk(F_SMALL, x + 14, yy + 13, AT_PN_DVMAY, ink)
  toggle(34, x + w - 60, yy + 9, dv_get(r, DV_ALLOWED))
  yy += 54
  ; the folder Shared and the settings, and how far the two devices are with it
  sh = dv_get(r, DV_SHARED)
  ch = 44
  if sh != 0
    ch = 62
  end
  lifted(x, yy, w, ch, 10)
  dk(F_SMALL, x + 14, yy + 13, AT_PN_DVSHARE, ink)
  toggle(36, x + w - 60, yy + 9, sh)
  if sh != 0
    pb_new()
    pb_k(AT_PN_DVSH1 + clamp(dv_share_state(r), 1, 3) - 1)
    pb_k(AT_PN_SEP)
    pb_n(dv_shared(1))
    pb_k(AT_PN_DVSHF)
    hu = mut
    if dv_shared(4) != 0
      pb_new()
      pb_k(AT_PN_DVSHBAD)
      hu = ink
    end
    pb_at(F_TINY, x + 14, yy + 38, fit(w - 80, hu))
  end
  yy += ch + 10
  half = (w - 12) / 2
  k = AT_PN_DVGIVE
  if as_get(win, DEV_SURE) == 2
    k = AT_PN_DVGIVEN
  end
  btn(33, x, yy, half, k)
  if dv_get(r, DV_ONLINE) == 0
    ux_off(x, yy, half, 36, T_W_AWAY)
  end
  k = AT_PN_DVFORGET
  if as_get(win, DEV_SURE) == 1
    k = AT_PN_DVSURE
  end
  btn(35, x + half + 12, yy, half, k)
  yy += 46
  k = AT_PN_DVREVOKE
  if as_get(win, DEV_SURE) == 3
    k = AT_PN_DVRSURE
  end
  btn(37, x, yy, w, k)
  yy += 48
  iy = y + h - 36
  f = dv_file(r, 0)
  n = 0
  if f != 0
    b = static CHTX
    n = afs_read(f, 0, b, 8192)
  end
  chat_msgs(x, yy, w, iy - 12, n)
  if n == 0
    dk(F_SMALL, x, yy + 8, AT_PN_DVHELLO, fit(w, mut))
  end
  chat_line(win, x, iy, w)
  if dv_get(r, DV_ONLINE) == 0
    ux_off(x + w - 82, iy, 82, 36, T_W_AWAY)
  end
endfn

fn dev_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  nb = static DVN
  bx = x + 20
  bw = w - 40
  yy = y + pn_lead(win) + 14
  low = y + h - 22
  if dv_offer() != 0
    ; the other device's look, on offer
    pn_card(bx, yy, bw, 106, PU_VIOLET)
    n = dv_name(dv_offer() - 1, nb)
    s = slice nb 0 n
    dtf(F_BTN, bx + 14, yy + 10, s, fit(bw - 28, ink))
    dk(F_TINY, bx + 14, yy + 34, AT_PN_DVOFFER, fit(bw - 28, mut))
    btn(8, bx + bw - 236, yy + 58, 112, AT_PN_DVNOLOOK)
    btn(7, bx + bw - 114, yy + 58, 100, AT_PN_DVTRYLOOK)
    yy += 118
  end
  if dv_state() == DV_COMPARE
    yy += dev_state(bx, yy, bw)
  end
  sel = as_get(win, DEV_SEL)
  if sel != 0
    if dv_get(sel - 1, 0) == 0
      as_set(win, DEV_SEL, 0)
      sel = 0
    end
  end
  if sel != 0
    dev_one(win, sel - 1, bx, yy, bw, low - yy)
    ret
  end
  pn_card(bx, yy, bw, 108, PU_BLUE)
  ic(27, bx + 16, yy + 18, 32, hue_deep(PU_BLUE))
  n = 0
  if dv_ready() != 0
    n = dv_me(nb)
  end
  if n > 0
    s = slice nb 0 n
    dtf(F_BTN, bx + 64, yy + 14, s, fit(bw - 80, ink))
  else
    dk(F_BTN, bx + 64, yy + 14, AT_PN_THIS, ink)
  end
  net = pn_net()
  dk(F_SMALL, bx + 64, yy + 38, AT_PN_N0 + net, mut)
  pb_new()
  pb_n(gget(G_W))
  pb_k(AT_PN_BY)
  pb_n(gget(G_H))
  if sys_get(SYS_OK) != 0
    pb_k(AT_PN_SEP)
    pb_mib(sys_get(SYS_RAM))
    pb_k(AT_PN_MEMORY)
  end
  pb_at(F_TINY, bx + 64, yy + 64, fit(bw - 80, mut))
  yy += 124
  dk(F_BTN, bx, yy, AT_PN_OTHERS, ink)
  yy += 32
  nd = dv_count()
  for i 0 nd
    r = dv_at(i)
    lifted(bx, yy, bw, 60, 12)
    hit(20 + r, bx, yy, bw, 60)
    hu = mut
    if dv_get(r, DV_ONLINE) != 0
      hu = hue_deep(PU_GREEN)
    end
    ic(46, bx + 14, yy + 18, 24, hu)
    n = dv_name(r, nb)
    s = slice nb 0 n
    dtf(F_BTN, bx + 54, yy + 9, s, fit(bw - 90, ink))
    dev_how(r)
    pb_at(F_TINY, bx + 54, yy + 34, fit(bw - 90, mut))
    dk(F_BTN, bx + bw - 24, yy + 18, AT_PN_CHR, mut)
    yy += 66
  end
  if nd == 0
    lifted(bx, yy, bw, 132, 12)
    ic(46, bx + bw / 2 - 16, yy + 18, 32, mut)
    dkc(F_SMALL, bx, bw, yy + 60, AT_PN_NODEV, ink)
    dkc(F_TINY, bx, bw, yy + 86, AT_PN_NODEV2, mut)
    yy += 138
  end
  yy += 10
  if dv_state() != DV_COMPARE
    yy += dev_state(bx, yy, bw)
  end
  btn(2, bx, low - 36, bw, AT_PN_NETSET)
endfn

fn dev_click win:i64 id:i64
  sel = as_get(win, DEV_SEL)
  r = sel - 1
  if id != 35
    if id != 37
      as_set(win, DEV_SURE, 0)
    end
  end
  v = 0
  if id == 1
    v = dv_show()
  end
  if id == 2
    settings_open(2)
  end
  if id == 3
    v = dv_look()
  end
  if id == 4
    v = dv_stop()
  end
  if id == 5
    v = dv_answer(1)
  end
  if id == 6
    v = dv_answer(0)
  end
  if id == 7
    v = dv_take(1)
  end
  if id == 8
    v = dv_take(0)
  end
  if id >= 10
    if id < 18
      v = dv_pair(id - 10)
    end
  end
  if id >= 20
    if id < 28
      as_set(win, DEV_SEL, id - 19)
      as_set(win, CH_ILEN, 0)
    end
  end
  if id == 30
    as_set(win, DEV_SEL, 0)
  end
  if sel == 0
    ret
  end
  if id == 32
    dev_send(win)
  end
  if id == 33
    if dv_send_look(r) != 0
      as_set(win, DEV_SURE, 2)
    end
  end
  if id == 34
    v = dv_allow(r, 1 - dv_get(r, DV_ALLOWED))
  end
  if id == 35
    if as_get(win, DEV_SURE) != 1
      as_set(win, DEV_SURE, 1)
    else
      v = dv_forget(r)
      as_set(win, DEV_SURE, 0)
      as_set(win, DEV_SEL, 0)
    end
  end
  if id == 36
    v = dv_share(r, 1 - dv_get(r, DV_SHARED))
  end
  if id == 37
    if as_get(win, DEV_SURE) != 3
      as_set(win, DEV_SURE, 3)
    else
      v = dv_revoke(r)
      as_set(win, DEV_SURE, 0)
      as_set(win, DEV_SEL, 0)
    end
  end
endfn

fn dev_send win:i64
  n = as_get(win, CH_ILEN)
  r = as_get(win, DEV_SEL) - 1
  if n == 0
    ret
  end
  if r < 0
    ret
  end
  t = static CHI
  o = win * 256
  s = slice t o n
  if dv_send(r, s) != 0
    as_set(win, CH_ILEN, 0)
  end
endfn

; the other device waits two minutes at most: the panel comes up by itself when it needs an answer
static DVW 16
fn dev_watch
  m = static DVW
  need = 0
  if dv_state() == DV_COMPARE
    need = 1
  end
  if dv_offer() != 0
    need += 2
  end
  if need == m.u64[0]
    ret
  end
  up = 0
  if need > m.u64[0]
    up = 1
  end
  m.u64[0] = need
  if up == 0
    ret
  end
  if gget(G_STAGE) != ST_DESK
    m.u64[0] = 0
    ret
  end
  ; it comes up beside the work: keys go on to the window they were going to, so nothing typed there answers it
  f = gget(G_FOCUS)
  id = wm_find(A_DEV)
  if id == 0
    pn_toggle(A_DEV)
  else
    if wget(id, W_MIN) != 0
      wm_restore(id)
    else
      wm_raise(id)
    end
  end
  if f != 0
    if wget(f, W_MIN) == 0
      gset(G_FOCUS, f)
    end
  end
endfn

fn pn_draw win:i64 x:i64 y:i64 w:i64 h:i64 a:i64
  if wm_docked(win) == 0
    appcard(x, y, w, h)
  end
  if a == A_HIVE
    hive_draw(win, x, y, w, h)
  end
  if a == A_RES
    res_draw(win, x, y, w, h)
  end
  if a == A_JEPA
    jepa_draw(win, x, y, w, h)
  end
  if a == A_DEV
    dev_draw(win, x, y, w, h)
  end
  if a == A_PERS
    pers_draw(win, x, y, w, h)
  end
  if a == A_CTL
    ctl_draw(win, x, y, w, h)
  end
  if a == A_VEGA
    chat_draw(win, x, y, w, h)
  end
endfn

fn pn_click win:i64 id:i64 x:i64
  a = wget(win, W_APP)
  if a == A_HIVE
    hive_click(win, id)
  end
  if a == A_RES
    res_click(win, id)
  end
  if a == A_DEV
    dev_click(win, id)
  end
  if a == A_PERS
    pers_click(win, id, x)
  end
  if a == A_CTL
    ctl_click(win, id, x)
  end
  if a == A_VEGA
    chat_click(win, id)
  end
endfn
