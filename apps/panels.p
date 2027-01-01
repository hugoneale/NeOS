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
  pn_pin(id, x + w - 161, y)
endfn
; round cx
fn pn_pin id:i64 cx:i64 y:i64
  bx = cx - 14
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
; how wide the line is in font f
fn pb_w f:i64 -> i64
  l = static PNL
  b = static PNB
  n = l.u64[0]
  s = slice b 0 n
  ret tbuf_w(f, s)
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
  if sel >= 0
    if sel < n
      glide(x, y, sel * tw, 2)
      rrect(x + sel * tw + 2, y + 2, tw - 4, 30, pk(7, th_ink(), 40))
      rrect(x + sel * tw + 3, y + 3, tw - 6, 28, pk(6, th_card(), 250))
    end
  end
  for i 0 n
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
; One panel for everything about agents and VEGA (docs/DESIGN.md, section 13a). HV_PAGE says what it shows:
;   0 home     the switch that stops every agent, a question that waits, the agents, what they did, and the line to VEGA
;   1 one      the conversation with VEGA or one agent (CH_WHO): its job, what it may do, its own switch, the chat
;   2 record   everything the agents did, newest first, from the ledger
; Asking for VEGA anywhere (dock, Start, search) opens this panel on VEGA's conversation: wm_open hands A_VEGA to hive_show.
const HV_PAGE 9
; what a ledger entry says happened (the LV_ numbers of ai/agent.p, which the simulator does not carry)
const HLV_DENY 4
const HLV_REFUSED 7
const HLV_OK 8
const HLV_FAULT 9
const HLV_STOPPED 12

fn hive_state i:i64 -> i64
  if agx_have() == 0
    ret AT_HV_ABSENT
  end
  if agx_paused(i) != 0
    ret AT_HV_STOPPED
  end
  if agx_pending() == agx_id(i)
    ret AT_AG_ASKING
  end
  ; awake with nothing to do is resting too: working is only said while it works something out
  if agx_thinking() == i + 1
    ret AT_HV_WORKING
  end
  ret AT_HV_RESTING
endfn

; how many agents are held, and how many work
fn hive_held -> i64
  held = 0
  for i 0 agx_count()
    if agx_paused(i) != 0
      held += 1
    end
  end
  ret held
endfn
fn hive_busy -> i64
  n = 0
  for i 0 agx_count()
    if hive_state(i) == AT_HV_WORKING
      n += 1
    end
  end
  ret n
endfn

; what the top bar says beside the word Hive: 0 nothing, 1 working, 2 needs you, 3 stopped
fn hive_word -> i64
  if agx_have() == 0
    ret 0
  end
  if agx_pending() != 0
    ret 2
  end
  if hive_held() == agx_count()
    ret 3
  end
  if hive_busy() != 0
    ret 1
  end
  ret 0
endfn

; the conversation of window id is with who from now on: the latest one there is, or a new one with the first words
fn hive_with id:i64 who:i64
  as_set(id, CH_WHO, who)
  as_set(id, CH_F, 0)
  for i 0 ch_count()
    g = ch_file(i)
    if ch_who(g) == who
      as_set(id, CH_F, g)
    end
  end
endfn

; open the panel on page p; who is the partner of page 1 (0 VEGA, 1.. an agent)
fn hive_show p:i64 who:i64 -> i64
  id = wm_find(A_HIVE)
  if id == 0
    id = wm_open(A_HIVE)
  else
    if wget(id, W_MIN) != 0
      wm_restore(id)
    else
      wm_raise(id)
    end
  end
  if id == 0
    ret 0
  end
  as_set(id, HV_PAGE, p)
  if p == 1
    hive_with(id, who)
  end
  ; the panel as a program of its own keeps its page itself and is told (prog/hive.p)
  ua_show(id, p | (who << 4))
  ret id
endfn

; VEGA has no window of its own any more: asking for it opens the Hive on VEGA's conversation. 0 for every other app
fn pn_instead a:i64 -> i64
  if a != A_VEGA
    ret 0
  end
  ret hive_show(1, 0)
endfn

; the round picture of agent i (-1: VEGA), 46 px, in a ring of its colour
fn hive_face i:i64 x:i64 y:i64 hu:i64
  c = 0xffffff
  if ss_get(S_DARK) != 0
    c = lc_tint(0x3a3634)
  end
  rrect(x, y, 46, 46, pk(23, c, 256))
  rrect(x + 2, y + 2, 42, 42, pk(21, hue_deep(hu), 50))
  if i < 0
    icon(app_glyph(A_VEGA), x + 10, y + 10, 26, PU_VIOLET)
  else
    agent_sprite(i, agent_mood(i), x - 1, y - 2)
  end
endfn

fn hive_hue i:i64 -> i64
  if i < 0
    ret PU_VIOLET
  end
  hu = PU_BLUE + i
  if hu > PU_ROSE
    hu = PU_SLATE
  end
  ret hu
endfn

; the name of agent i goes into the line being put together
fn pb_agent i:i64
  n = text(T_AG0 + i)
  tb = static TXT
  for q 0 n
    pb_c(tb[q])
  end
endfn

; one agent as a row: picture, name, its job, and in a word what it does now. The whole row opens its page
fn hive_row i:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  st = hive_state(i)
  hu = hive_hue(i)
  lifted(x, y, w, h, 12)
  if st == AT_HV_WORKING
    rrect(x + 1, y + 1, w - 2, h - 2, pk(11, hue_pale(PU_VIOLET), 256))
  end
  hit(41 + i, x, y, w, h)
  cur_area(x, y, w, h, CU_HAND)
  hive_face(i, x + 8, y + (h - 46) / 2, hu)
  r = utx(F_BTN, F_BTN_ASC, x + 66, y + h / 2 - 21, T_AG0 + i, ink)
  ; the word at the right, then the job in the room that is left
  sw = dkw(F_SMALL, st)
  col = mut
  if st == AT_HV_WORKING
    col = hue_deep(PU_VIOLET)
  end
  if st == AT_AG_ASKING
    col = th_acc_text()
  end
  dk(F_SMALL, x + w - 34 - sw, y + h / 2 - 10, st, col)
  dk(F_SMALL, x + w - 22, y + h / 2 - 10, AT_PN_CHR, mut)
  n = text(T_AGD0 + i)
  tb = static TXT
  s = slice tb 0 n
  dtf(F_SMALL, x + 66, y + h / 2 + 2, s, fit(w - 66 - 48 - sw, mut))
  ; nobody knows how long the work takes, so the bar travels while there is some
  if st == AT_HV_WORKING
    bw = w - 24
    t = tick_real() * 5 % (bw - 90)
    rrect(x + 12 + t, y + h - 5, 90, 3, pk(1, pu_bar(PU_VIOLET), 256))
  end
  if st == AT_HV_STOPPED
    rrect(x + 1, y + 1, w - 2, h - 2, pk(11, th_field(), 110))
  end
endfn

; one line of the record, entry k of the ledger: who, and what in plain words. 0 when the entry is not worth a line
fn hive_led_line k:i64 x:i64 y:i64 w:i64 -> i64
  v = agx_led(k, 4)
  tool = agx_led(k, 3)
  ag = agx_led(k, 2)
  who = 0 - 1
  pb_new()
  if v == HLV_STOPPED
    if agx_led(k, 5) != 0
      pb_k(AT_HV_L_STOP)
    else
      pb_k(AT_HV_L_GO)
    end
  else
    if tool < 1
      ret 0
    end
    if tool > 20
      ret 0
    end
    who = ag - 2
    if v == HLV_OK
      pb_k(AT_HV_D1 + tool - 1)
    else
      if v == HLV_FAULT
        pb_k(AT_HV_L_FAIL)
      else
        if v == HLV_REFUSED
          who = 0 - 1
          pb_k(AT_HV_L_NO)
          pb_agent(ag - 2)
          pb_c(32)
          pb_k(AT_HV_L_NO2)
        else
          if v == HLV_DENY
            pb_k(AT_HV_L_DENY)
          else
            ret 0
          end
        end
      end
      pb_k(AT_HV_W1 + tool - 1)
    end
  end
  pb_c(46)
  if y < 0
    ret 1
  end
  if who < 0
    dk(F_SMALL, x, y, AT_HV_YOU, th_ink())
  else
    if who < 5
      n = text(T_AG0 + who)
      tb = static TXT
      s = slice tb 0 n
      dtf(F_SMALL, x, y, s, fit(96, th_ink()))
    end
  end
  pb_at(F_SMALL, x + 104, y, fit(w - 104, th_muted()))
  ret 1
endfn

; the newest lines of the record that fit between y and low; returns how many it drew
fn hive_record x:i64 y:i64 w:i64 low:i64 -> i64
  n = agx_ledger()
  drawn = 0
  k = n
  while k > 0
    k -= 1
    if y + 24 > low
      break
    end
    if hive_led_line(k, x, y, w) != 0
      y += 26
      drawn += 1
    end
  end
  ret drawn
endfn

; the question that waits, in plain words, with Allow and Deny. Returns its height
fn hive_question x:i64 y:i64 w:i64 -> i64
  ret hive_ask(x, y, w, (6 << 16) | 5)
endfn
; the same with the ids of its two buttons, no << 16 | yes: the bell's list asks it too (shell/notes.p)
fn hive_ask x:i64 y:i64 w:i64 ids:i64 -> i64
  ink = th_ink()
  ag = agx_pending() - 2
  rrect(x, y + 2, w, 132, pk(14, 0x8c3c46, 40))
  rrect(x, y, w, 132, pk(14, th_acc(), 256))
  rrect(x + 2, y + 2, w - 4, 128, pk(12, th_field(), 256))
  if ag >= 0
    if ag < 5
      hive_face(ag, x + 14, y + 14, hive_hue(ag))
    end
  end
  pb_new()
  pb_agent(ag)
  pb_c(32)
  pb_k(AT_HV_WANTS)
  pb_at(F_BTN, x + 72, y + 14, fit(w - 86, ink))
  pb_new()
  tool = agx_pend_tool()
  if tool >= 1
    if tool <= 20
      pb_k(AT_HV_W1 + tool - 1)
    end
  end
  pb_c(46)
  pb_at(F_SMALL, x + 72, y + 38, fit(w - 86, ink))
  dk(F_TINY, x + 72, y + 60, AT_HV_WAITS, th_muted())
  half = (w - 40) / 2
  btn(ids >> 16, x + 14, y + 84, half, AT_AG_DENY)
  hot_set(1)
  btn(ids & 65535, x + 26 + half, y + 84, half, AT_AG_ALLOW)
  ret 144
endfn

fn hive_home win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + PN_LEAD + 16
  have = agx_have()
  n = 5
  held = hive_held()
  busy = hive_busy()
  off = 0
  if have != 0
    if held == n
      off = 1
    end
  end
  ; in a line: what the agents are doing
  hu = PU_GREEN
  pb_new()
  if have == 0
    hu = PU_AMBER
    pb_k(AT_PN_NOHIVE)
  else
    if off != 0
      hu = PU_AMBER
      pb_k(AT_HV_S_OFF)
    else
      if agx_pending() != 0
        hu = PU_ROSE
        pb_k(AT_HV_S_ASK)
      else
        if busy != 0
          hu = PU_VIOLET
          pb_n(busy)
          pb_k(AT_HV_S_BUSY)
        else
          pb_k(AT_HV_S_REST)
        end
      end
    end
  end
  pn_status(bx, yy, bw, hu)
  tip_page(1)
  ; the one switch: every agent on or off (docs/RULES.md, rule 5). It says in words which way it stands
  if have != 0
    toggle(4, bx + bw - 46, yy, 1 - off)
    dkr(F_SMALL, bx + bw - 56, yy + 4, AT_HV_ON + off, mut)
  end
  yy += 58
  if off != 0
    pn_card(bx, yy, bw, 62, PU_AMBER)
    dk(F_BTN, bx + 14, yy + 9, AT_HV_OFF1, ink)
    dk(F_SMALL, bx + 14, yy + 33, AT_HV_OFF2, ink)
    yy += 72
  end
  ; a question goes first: someone is waiting for it
  if agx_pending() != 0
    yy += hive_question(bx, yy, bw)
  end
  foot = y + h - 74
  dk(F_TINY, bx, yy, AT_HV_AGENTS, mut)
  yy += 24
  ; the agents, and under them what they did: the record gets what is left, at least a heading and two lines
  room = foot - yy - 96
  step = clamp(room / n, 52, 68)
  for i 0 n
    hive_row(i, bx, yy + i * step, bw, step - 8)
  end
  yy += n * step + 8
  if yy + 50 <= foot
    dk(F_TINY, bx, yy, AT_HV_DID, mut)
    if have != 0
      lw = dkw(F_TINY, AT_HV_ALL)
      dk(F_TINY, bx + bw - lw, yy, AT_HV_ALL, th_acc_text())
      hit(7, bx + bw - lw - 8, yy - 8, lw + 16, 34)
      cur_area(bx + bw - lw - 8, yy - 8, lw + 16, 34, CU_HAND)
    end
    yy += 26
    d = 0
    tip_area(1, bx, yy - 26, bw, foot - yy + 20)
    if have != 0
      d = hive_record(bx, yy, bw, foot - 6)
    end
    if d == 0
      dk(F_SMALL, bx, yy, AT_HV_NONE, mut)
    end
  end
  ; the line to VEGA, always at the bottom
  rrect(x + 1, foot, w - 2, 1, pk(0, th_line(), 256))
  chat_line(win, bx, y + h - 58, bw)
endfn

; everything the agents did
fn hive_all win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + pn_lead(win) + 14
  btn(8, bx, yy, 40, AT_PN_CHL)
  dk(F_BTN, bx + 54, yy + 8, AT_HV_ALLT, ink)
  yy += 52
  foot = y + h - 44
  tip_area(1, bx, yy, bw, foot - yy)
  d = hive_record(bx, yy, bw, foot - 8)
  if d == 0
    dk(F_SMALL, bx, yy, AT_HV_NONE, mut)
  end
  ; the record cannot be changed without it showing: say so in plain words
  rrect(x + 1, foot, w - 2, 1, pk(0, th_line(), 256))
  pb_new()
  pb_n(agx_ledger())
  bad = agx_verify()
  if bad == 0
    pb_k(AT_HV_REC_OK)
  else
    pb_k(AT_HV_REC_BAD)
    pb_n(bad)
    pb_c(46)
  end
  pb_at(F_TINY, bx, foot + 14, fit(bw, mut))
endfn

; the head of a conversation: back to all agents, who this is and what for, and for an agent its own switch and its job
; as one button. Returns where the conversation starts
fn hive_head win:i64 bx:i64 yy:i64 bw:i64 -> i64
  ink = th_ink()
  mut = th_muted()
  who = as_get(win, CH_WHO)
  f = as_get(win, CH_F)
  if f != 0
    who = ch_who(f)
  end
  i = who - 1
  btn(8, bx, yy + 5, 40, AT_PN_CHL)
  hive_face(i, bx + 52, yy, hive_hue(i))
  if i < 0
    r = utx(F_ROWT, F_ROWT_ASC, bx + 110, yy - 4, T_APP0 + A_VEGA, ink)
    dk(F_SMALL, bx + 110, yy + 26, AT_HV_VJOB, mut)
    ret yy + 60
  end
  r = utx(F_ROWT, F_ROWT_ASC, bx + 110, yy - 4, T_AG0 + i, ink)
  n = text(T_AGD0 + i)
  tb = static TXT
  s = slice tb 0 n
  dtf(F_SMALL, bx + 110, yy + 26, s, fit(bw - 170, mut))
  if agx_have() == 0
    ret yy + 60
  end
  toggle(9, bx + bw - 46, yy + 10, 1 - imin(agx_paused(i), 1))
  yy += 60
  hot_set(1)
  btn(60, bx, yy, bw, AT_HV_DO0 + i)
  if agx_paused(i) != 0
    ux_off(bx, yy, bw, 36, T_W_PAUSED)
  else
    if ch_busy() != 0
      ux_off(bx, yy, bw, 36, T_W_BUSY)
    end
  end
  ret yy + 48
endfn

; nothing said to this agent yet: what it may do, in three lines
fn hive_may i:i64 bx:i64 yy:i64 bw:i64
  ink = th_ink()
  mut = th_muted()
  dk(F_TINY, bx, yy, AT_HV_MAY, mut)
  yy += 24
  lifted(bx, yy, bw, 176, 12)
  tip_area(2, bx, yy - 24, bw, 200)
  for k 0 3
    ly = yy + 12 + k * 54
    hu = PU_GREEN
    if k == 1
      hu = PU_AMBER
    end
    if k == 2
      hu = PU_ROSE
    end
    rrect(bx + 14, ly + 6, 8, 8, pk(4, pu_bar(hu), 256))
    dk(F_SMALL, bx + 32, ly, AT_HV_MAY0 + k, ink)
    key = AT_HV_NEVER
    if k == 0
      key = AT_HV_OWN0 + i
    end
    if k == 1
      key = AT_HV_ASKF0 + i
    end
    b = static ATB
    n = atext(key)
    s = slice b 0 n
    dtf(F_SMALL, bx + 32, ly + 22, s, fit(bw - 46, mut))
  end
endfn

fn hive_draw win:i64 x:i64 y:i64 w:i64 h:i64
  p = as_get(win, HV_PAGE)
  if p == 1
    chat_draw(win, x, y, w, h)
    ret
  end
  if p == 2
    hive_all(win, x, y, w, h)
    ret
  end
  hive_home(win, x, y, w, h)
endfn

fn hive_click win:i64 id:i64
  p = as_get(win, HV_PAGE)
  if id == 8
    as_set(win, HV_PAGE, 0)
    as_set(win, CH_ILEN, 0)
    ret
  end
  if p == 2
    ret
  end
  if p == 1
    who = as_get(win, CH_WHO)
    f = as_get(win, CH_F)
    if f != 0
      who = ch_who(f)
    end
    if id == 9
      if who > 0
        agx_pause(who - 1, 1 - imin(agx_paused(who - 1), 1))
      end
      ret
    end
    if id == 60
      ; the agent's job in words goes into its conversation, so what it finds is read there
      if who > 0
        n = atext(AT_HV_Q0 + who - 1)
        a = static ATB
        t = static CHI
        for i 0 n
          t[win * 256 + i] = a[i]
        end
        as_set(win, CH_ILEN, n)
        chat_send(win)
      end
      ret
    end
    chat_click(win, id)
    ret
  end
  ; home
  if id == 2
    ; what is written goes to VEGA, and its conversation opens
    if as_get(win, CH_ILEN) != 0
      as_set(win, HV_PAGE, 1)
      hive_with(win, 0)
      chat_send(win)
    end
    ret
  end
  if id == 7
    as_set(win, HV_PAGE, 2)
    ret
  end
  if id >= 41
    if id < 46
      r = hive_show(1, id - 40)
    end
    ret
  end
  if id == 4
    on = 1
    if hive_held() == agx_count()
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
endfn

fn hive_key win:i64 c:i64
  p = as_get(win, HV_PAGE)
  if p == 2
    ret
  end
  if p == 0
    if c == 13
      hive_click(win, 2)
      ret
    end
  end
  chat_key(win, c)
endfn

; ---------------------------------------------------------------- System resources
; 1 on a computer with one processor core: the word before the plural in apps/strings.txt
fn one_cpu -> i64
  if sys_get(SYS_CPUS) == 1
    ret 1
  end
  ret 0
endfn

; "1 of 8": the desktop's kernel runs on the first processor only, the others wait to be started (kernel/smp.p)
fn pb_used
  pb_n(1)
  if sys_get(SYS_CPUS) > 1
    pb_k(AT_PN_OF)
    pb_n(sys_get(SYS_CPUS))
  end
endfn

; one row of the overview: k 0 processor, 1 memory, 2 network, 3 drive. Returns its height
fn res_row x:i64 y:i64 w:i64 k:i64 -> i64
  ink = th_ink()
  mut = th_muted()
  tx = x + 34
  gx = x + w - 108
  tip_area(k + 2, x, y - 6, w, 48)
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
    pb_used()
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
; (its own words, for whoever rests on it: ~@AT_... in tips/panels.txt)
fn res_fact x:i64 y:i64 w:i64 k:i64
  tip_area(k % 400, x, y - 4, w, 28)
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
  tip_area(1, x, y, w, 140)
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
  hit(100 + i, x - 8, y, w + 16, 34)
  if sel == i + 1
    if tk_get(i, TK_END) != 0
      dtf(F_BODY, x + 34, y + 7, sn, fit(w - 112, ink))
      rrect(x + w - 66, y + 1, 66, 32, pk(8, hue_deep(PU_ROSE), 256))
      dkc(F_SMALL, x + w - 66, 66, y + 8, AT_PN_END, 0xffffff)
      hit(200 + i, x + w - 66, y + 1, 66, 32)
      ret
    end
  end
  pb_new()
  if sys_get(SYS_OK) != 0
    if kind != TKK_AGENT
      if tk_get(i, TK_CPU) >= 0
        pb_d(tk_get(i, TK_CPU))
        pb_k(AT_PN_PCTCPU)
      end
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
  ; the name gets what the numbers leave: a program's numbers are longer than a window's, and a long name ran into them
  dtf(F_BODY, x + 34, y + 7, sn, fit(imax(w - 46 - pb_w(F_SMALL), 60), ink))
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
    pb_used()
    pb_k(AT_PN_ACTIVE - one_cpu())
    pb_mib(sys_get(SYS_RAMUSED))
    pb_k(AT_PN_SLASH)
    pb_mib(sys_get(SYS_RAM))
  end
  pn_status(bx, yy, bw, hu)
  tip_area(6, bx, yy, bw, 46)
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
  if c == 27
    n = 0
  end
  o = win * 256
  s = slice t o 256
  as_set(win, CH_ILEN, ln_edit(s, n, 24, c))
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

; ---------------------------------------------------------------- Jepa Kernel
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
  tip_area(1, bx, yy, bw, 74)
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
  tip_area(2, bx, yy, bw, 66)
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
  ; three to choose from: Lava clean, Marble gold, Soda Fluid. 1 was Lava plasma, whose lamp now holds the soda
  for slot 0 3
    i = slot
    if slot > 0
      i = slot + 1
    end
    px = bx + slot * (cwid + 12)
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
    if i == 3
      c1 = 0xf8e6e5
      c2 = 0xf08078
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
  if cur >= 2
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
  ; where the three sliders lie, for the click: as a program the panel does not know where on the screen its window is
  as_set(win, 100, bx + 150)
  as_set(win, 101, bw - 200)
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

; look i of the ones with a name, tried at once: 0 when it is on (apps/look.p, lk_go)
fn pers_named i:i64 -> i64
  if i < 0
    ret 1
  end
  if i >= LK_LOOKS
    ret 1
  end
  lk_named(i)
  ret lk_go()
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
  v = slider_val(as_get(win, 100), as_get(win, 101), x)
  if id >= 10
    if id < 14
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
      r = pers_named(id - 50)
    end
  end
  if id == 60
    r = lk_undo()
  end
  if id == 61
    settings_open(SC_LOOK)
  end
endfn

; ---------------------------------------------------------------- Quick settings
; From the top: the network and the agents in words, the two sliders, four switches, how the computer is doing, and the ways out.
; CTL_H is how tall it all is with its title: docked, the panel ends there and the messages stand below it (shell/notes.p)
const CTL_H 458

; one of the two cards on top: icon on a disc in its purpose colour, name, state. The whole card opens its page
fn ctl_card id:i64 x:i64 y:i64 w:i64 look:i64
  hu = look >> 8
  lifted(x, y, w, 64, 12)
  rrect(x + 12, y + 12, 40, 40, pk(20, hue_pale(hu), 256))
  ic(look & 255, x + 22, y + 22, 20, hue_deep(hu))
  hit(id, x, y, w, 64)
  cur_area(x, y, w, 64, CU_HAND)
endfn

fn ctl_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bx = x + 20
  bw = w - 40
  yy = y + pn_lead(win) + 8
  tw = (bw - 12) / 2
  ctl_card(30, bx, yy, tw, 10 | (PU_BLUE << 8))
  dk(F_BODY, bx + 64, yy + 12, AT_PN_Q0, ink)
  pb_new()
  pb_k(AT_PN_N0 + pn_net())
  ; it stands alone here, so it begins with a capital
  pbb = static PNB
  pbb[0] = pbb[0] & 0xdf
  r = pb_at(F_TINY, bx + 64, yy + 36, fit(tw - 72, mut))
  x2 = bx + tw + 12
  ctl_card(31, x2, yy, tw, 43 | (PU_VIOLET << 8))
  dk(F_BODY, x2 + 64, yy + 12, AT_PN_AGENTS, ink)
  pb_new()
  if agx_have() == 0
    pb_k(AT_HV_ABSENT)
  else
    if agx_pending() != 0
      pb_k(AT_AG_ASKING)
    else
      if hive_held() == agx_count()
        pb_k(AT_HV_STOPPED)
      else
        busy = hive_busy()
        if busy != 0
          pb_n(busy)
          pb_k(AT_HV_S_BUSY)
        else
          pb_k(AT_HV_RESTING)
        end
      end
    end
  end
  r = pb_at(F_TINY, x2 + 64, yy + 36, fit(tw - 72, mut))
  yy += 76
  ; the two sliders. Where they lie, for the click: as a program the panel does not know where on the screen its window is
  lifted(bx, yy, bw, 96, 12)
  as_set(win, 100, bx + 50)
  as_set(win, 101, bw - 110)
  ic(11, bx + 14, yy + 15, 22, ink)
  slider(21, bx + 50, yy + 13, bw - 110, ss_get(S_VOL))
  dnum(F_SMALL, bx + bw - 42, yy + 15, ss_get(S_VOL), mut)
  if sys_get(SYS_SND) == 0
    ux_off(bx + 8, yy + 6, bw - 16, 36, T_W_AUDIO)
  end
  ic(12, bx + 14, yy + 59, 22, ink)
  slider(20, bx + 50, yy + 57, bw - 110, ss_get(S_BRIGHT))
  dnum(F_SMALL, bx + bw - 42, yy + 59, ss_get(S_BRIGHT), mut)
  yy += 108
  ; four switches
  tw = (bw - 36) / 4
  for i 0 4
    on = ss_get(S_DARK)
    icon = 14
    hu = PU_VIOLET
    id = 13
    if i == 1
      on = ss_get(S_NIGHT)
      icon = 12
      hu = PU_AMBER
      id = 10
    end
    if i == 2
      on = ss_get(S_REDUCE)
      icon = 17
      hu = PU_BLUE
      id = 11
    end
    if i == 3
      on = ss_get(S_CONTRAST)
      icon = 26
      hu = PU_GREEN
      id = 12
    end
    px = bx + i * (tw + 12)
    if on != 0
      pn_card(px, yy, tw, 68, hu)
      rrect(px + tw - 18, yy + 10, 8, 8, pk(4, hue_deep(hu), 256))
    else
      lifted(px, yy, tw, 68, 12)
    end
    ic(icon, px + tw / 2 - 11, yy + 11, 22, hue_deep(hu))
    dkc(F_TINY, px, tw, yy + 42, AT_PN_DARK + i, ink)
    hit(id, px, yy, tw, 68)
    if i == 0
      if ss_get(S_THEME) == 2
        ux_off(px, yy, tw, 68, T_W_MARBLE)
      end
    end
  end
  yy += 80
  ; how the computer is doing: a word, the two numbers it comes from, and the last minute of the processor. Opens System Monitor
  lifted(bx, yy, bw, 60, 12)
  cpu = clamp(sys_get(SYS_LOAD), 0, 100)
  ram = sys_get(SYS_RAM)
  rp = 0
  if ram > 0
    rp = sys_get(SYS_RAMUSED) * 100 / ram
  end
  k = AT_PN_WELL
  hu = PU_GREEN
  if imax(cpu, rp) >= 90
    k = AT_PN_HARD
    hu = PU_AMBER
  end
  if sys_get(SYS_OK) == 0
    k = AT_PN_THIS
  end
  ic(44, bx + 14, yy + 19, 22, hue_deep(hu))
  dk(F_BODY, bx + 50, yy + 9, k, ink)
  pb_new()
  if sys_get(SYS_OK) == 0
    pb_k(AT_PN_NOMEASURE)
  else
    pb_k(AT_PN_PCPU)
    pb_n(cpu)
    pb_k(AT_PN_PMEM)
    pb_n(rp)
    pb_c(32)
    pb_c(37)
  end
  r = pb_at(F_TINY, bx + 50, yy + 33, fit(bw - 170, mut))
  if sys_get(SYS_OK) != 0
    pn_line(bx + bw - 108, yy + 14, (94 << 16) | 32, 0, hue_deep(hu))
  end
  hit(34, bx, yy, bw, 60)
  cur_area(bx, yy, bw, 60, CU_HAND)
  yy += 72
  tw = (bw - 24) / 3
  btni(33, bx, yy, tw, 4 << 16 | AT_PN_QSET)
  btni(35, bx + tw + 12, yy, tw, 21 << 16 | AT_PN_QLOCK)
  btni(36, bx + 2 * (tw + 12), yy, tw, 18 << 16 | AT_PN_QPOW)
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
  if id == 20
    v = slider_val(as_get(win, 100), as_get(win, 101), x)
    ss_put(S_BRIGHT, imax(v, 20))
  end
  if id == 21
    ss_put(S_VOL, slider_val(as_get(win, 100), as_get(win, 101), x))
  end
  if id == 30
    settings_open(SC_NETWORK)
  end
  if id == 31
    launch(A_HIVE)
  end
  if id == 33
    launch(A_SET)
  end
  if id == 34
    launch(A_RES)
  end
  if id == 35
    leave_ask(0)
  end
  if id == 36
    leave_ask(1)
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
      m = u8_on(b, e, a + n) - a
      s = slice b a m
      if dtw(F_BODY, s) > w
        if sp > 0
          n = sp
        end
        break
      end
      n = m
    end
    if n == 0
      if b[a] != 10
        n = u8_on(b, e, a) - a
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
    else
      if as_get(win, HV_PAGE) == 0
        k = AT_HV_ASK
      else
        if as_get(win, CH_WHO) > 0
          k = AT_HV_ASKA
        end
      end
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
    hive_may(who - 1, bx, yy + 6, bw)
    ret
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
    if ch_is(f) == 0
      f = 0
      as_set(win, CH_F, 0)
    end
  end
  ; with whom: VEGA and each agent. The one that is chosen gets the next new conversation
  who = as_get(win, CH_WHO)
  if f != 0
    who = ch_who(f)
  end
  yy = hive_head(win, bx, yy, bw)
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
  if mine > 0
    tip_page(2)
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
    btn(12, bx + bw - 116, yy, 116, AT_PN_CHADD)
    if f == 0
      ux_off(bx + bw - 116, yy, 116, 36, T_W_CHNEW)
    end
    yy += 48
  end
  iy = y + h - 58
  if agx_pending() != 0
    if who > 0
      v = hive_question(bx, iy - 150, bw)
      iy -= 152
    end
  end
  ; the messages, the newest at the bottom
  b = static CHTX
  n = 0
  if f != 0
    n = ch_text(f, b)
  end
  low = iy - 12
  if ch_busy() == f
    if f != 0
      ; three dots while the model writes
      for i 0 3
        al = 60
        if tick_real() / 8 % 3 == i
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
  s = slice t o 256
  as_set(win, CH_ILEN, ln_edit(s, n, 200, c))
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
  if id == 12
    f = as_get(win, CH_F)
    if f != 0
      as_set(win, CH_WHO, ch_who(f))
    end
    as_set(win, CH_F, 0)
  end
  if id == 5
    agx_approve(1)
  end
  if id == 6
    agx_approve(0)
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

; what was said with device r, into b: how many bytes (the panel's own program gets the end of it from the desktop)
fn dev_talk r:i64 b:buf -> i64
  f = dv_file(r, 0)
  if f == 0
    ret 0
  end
  ret afs_read(f, 0, b, 8192)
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
  b = static CHTX
  n = dev_talk(r, b)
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
  tip_area(1, bx, yy, bw, 110)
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
    settings_open(SC_NETWORK)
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
endfn
