; shell/notepop.p: the cards that pop up under the bell, and Focus, which holds them back. Compact P-Type.
; A card is a message that has just arrived, something that needs an answer, what came while Focus was on, or the answer to a choice. Three at
; most, the newest on top; an alarm stays until it is answered, the others go by themselves, but not while the pointer is on them.
const LS_POPS 207
const UX_NP 3900        ; card s: UX_NP + s * 8, + 1 its cross, + 2 and + 3 its buttons
const NP_N 3
const NP_W 400
; the cards: kind (1 a message, 2 something that needs an answer, 3 after Focus, 4 a choice was made, 5 a reminder or alarm), which one, since when (real ms), + 1
static NPS 96
; 0 what needed an answer a moment ago (a bit for each note_kind), 1 the last reminder seen, 2 the source a choice was made for, 3 how it was before,
; 4 Focus was on a moment ago, 5 messages and 6 sources for the card after Focus, 7 there is a small picture of the last screenshot, 8 its message,
; 9 the folder of the project that is open, 10 the last message before the screen was locked, 11 it was locked,
; 12 a choice waits for its card, which comes when the list has closed
static NPG 128
fn np k:i64 -> i64
  g = static NPG
  ret g.u64[k]
endfn
fn np_set k:i64 v:i64
  g = static NPG
  g.u64[k] = v
endfn
fn nps s:i64 k:i64 -> i64
  t = static NPS
  ret t.u64[s * 4 + k]
endfn
fn nps_set s:i64 k:i64 v:i64
  t = static NPS
  t.u64[s * 4 + k] = v
endfn

; ---------------------------------------------------------------- Focus
; S_FOCUS in the settings: bits 0 and 1: 0 off, 1 people, 2 silent; from bit 8 the minute it ends (day * 1440 + minute, 0: when it is switched off);
; bit 40: Settings asks for the list of apps (apps/settings.p)
fn nfo_chosen -> i64
  ret ss_get(S_FOCUS) & 3
endfn
fn nfo_until -> i64
  ret (ss_get(S_FOCUS) >> 8) & 0xffffffff
endfn
fn nfo_put m:i64 until:i64
  if m == 0
    until = 0
  end
  ss_put(S_FOCUS, m | (until << 8))
endfn
; a film plays alone, or a game has the screen
fn nfo_shown -> i64
  s = static MDSW
  if gf_win() != 0
    ret 1
  end
  m = mds_cur()
  if m == 1
    if mgh_on() != 0
      ret 1
    end
  end
  if m == 2
    if s.u64[24] != 0
      ret 1
    end
  end
  ret 0
endfn
; how it stands now: what was chosen, or people alone for a film or a game
fn nfo_now -> i64
  m = nfo_chosen()
  if m == 0
    if nsrc_opt(7) == 0
      ret nfo_shown()
    end
  end
  ret m
endfn
; the end of a time: the next hour, two, four, or none
fn nfo_next
  u = nfo_until()
  now = due_minute()
  hour = (now / 60 + 1) * 60
  k = 1
  if u != 0
    k = (u - hour) / 60 + 1
    if k < 1
      k = 1
    else
      k = k * 2
    end
  end
  if k > 8
    nfo_put(nfo_chosen(), 0)
    ret
  end
  nfo_put(nfo_chosen(), hour + (k - 1) * 60)
endfn
; people who come through: paired devices, known by their names as numbers. 0 how many, then the numbers
static NFOP 72
fn nfo_key r:i64 -> i64
  t = static MSNB
  n = dv_name(r, t)
  h = 5381
  for i 0 n
    h = h * 33 + t[i]
  end
  ret h | 1
endfn
fn nfo_lets r:i64 -> i64
  t = static NFOP
  k = nfo_key(r)
  n = imin(t.u64[0], 8)
  for i 0 n
    if t.u64[i + 1] == k
      ret i + 1
    end
  end
  ret 0
endfn
fn nfo_let r:i64
  t = static NFOP
  i = nfo_lets(r)
  n = imin(t.u64[0], 8)
  if i != 0
    t.u64[i] = t.u64[n]
    t.u64[0] = n - 1
  else
    if n < 8
      t.u64[n + 1] = nfo_key(r)
      t.u64[0] = n + 1
    end
  end
  msg_dirty()
endfn

; ---------------------------------------------------------------- what pops up
fn np_open -> i64
  if gget(G_MENU) == 9
    ret 1
  end
  if notes_below() != 0
    ret 1
  end
  ret 0
endfn
; a menu or a small sheet of the bar is open where the cards stand: they wait behind it
fn np_hid -> i64
  if mds_cur() != 0
    ret 0
  end
  ret imin(gget(G_MENU), 1)
endfn
fn np_sound
  if nsrc_opt(1) == 0
    sys_set(SYS_SNDGO, 1)
  end
endfn
fn np_drop s:i64
  if s u>= NP_N
    ret
  end
  for i s 2
    for k 0 4
      nps_set(i, k, nps(i + 1, k))
    end
  end
  nps_set(2, 0, 0)
endfn
fn np_away kind:i64 arg:i64
  for s 0 NP_N
    if nps(s, 0) == kind
      if nps(s, 1) == arg
        np_drop(s)
        ret
      end
    end
  end
endfn
fn np_none
  for s 0 NP_N
    nps_set(s, 0, 0)
  end
endfn
; an alarm or a timer stays until somebody answers it
fn np_stays s:i64 -> i64
  if nps(s, 0) == 5
    if due_kind(due_find(nps(s, 1))) >= 2
      ret 1
    end
  end
  ret 0
endfn
fn np_push kind:i64 arg:i64
  np_away(kind, arg)
  if nps(2, 0) != 0
    ; the oldest gives way, an alarm last
    o = 2
    while o > 0
      if np_stays(o) == 0
        break
      end
      o -= 1
    end
    np_drop(o)
  end
  s = 2
  while s > 0
    for k 0 4
      nps_set(s, k, nps(s - 1, k))
    end
    s -= 1
  end
  nps_set(0, 0, kind)
  nps_set(0, 1, arg)
  nps_set(0, 2, mo_real())
endfn
; message number no has arrived (msg_add)
fn np_arrived no:i64
  i = msg_find(no)
  if i < 0
    ret
  end
  r = nsrc_row(msg(i, 7))
  if nsrc(r, 1) != 0
    ret
  end
  f = msg(i, 8)
  if f & NMF_QUIET != 0
    ret
  end
  if gget(G_STAGE) != ST_DESK
    ret
  end
  if np_open() != 0
    ret
  end
  if nfo_now() != 0
    ok = 0
    if nfo_now() == 1
      if f & NMF_PERSON != 0
        ok = 1
      end
    end
    if ok == 0
      m = static MSGS
      m.u64[i * MSG_R + 8] = f | NMF_HELD
      ret
    end
  end
  np_push(1, no)
  if msg(i, 7) != NS_SHOT
    if nsrc(r, 2) == 0
      np_sound()
    end
  end
endfn
fn np_held -> i64
  n = 0
  q = msg_count()
  for i 0 q
    if msg(i, 8) & NMF_HELD != 0
      if msg(i, 6) == 0
        n += 1
      end
    end
  end
  ret n
endfn
fn np_unhold
  m = static MSGS
  q = msg_count()
  for i 0 q
    m.u64[i * MSG_R + 8] = m.u64[i * MSG_R + 8] & ~NMF_HELD
  end
endfn
; Focus has ended: one card for what came meanwhile
fn np_after
  n = np_held()
  if n == 0
    ret
  end
  a = 0
  q = msg_count()
  for i 0 q
    if msg(i, 8) & NMF_HELD != 0
      new = 1
      for j 0 i
        if msg(j, 8) & NMF_HELD != 0
          if msg(j, 7) == msg(i, 7)
            new = 0
          end
        end
      end
      a += new
    end
  end
  np_set(5, n)
  np_set(6, a)
  ; in Media the count in the corner says it
  if mds_cur() != 2
    np_unhold()
    if np_open() == 0
      np_push(3, 0)
    end
  end
endfn
; how long a card stays
fn np_ms -> i64
  k = (ss_get(S_NOTIF) >> 3) & 3
  if k == 1
    ret 10000
  end
  if k == 2
    ret 30000
  end
  ret 6000
endfn
; once a tick, whatever shows
fn np_tick
  if gget(G_STAGE) != ST_DESK
    np_none()
    np_set(0, 0)
    if np(11) == 0
      np_set(11, 1)
      np_set(10, msgc(1))
    end
    ret
  end
  np_set(11, 0)
  v = ss_get(S_FOCUS)
  if (v >> 40) & 1 != 0
    ss_put(S_FOCUS, v & ~(1 << 40))
    nl_page(3, 0)
    gset(G_MENU, 9)
  end
  u = nfo_until()
  if u != 0
    if due_minute() >= u
      nfo_put(0, 0)
    end
  end
  f = nfo_now()
  if f == 0
    if np(4) != 0
      np_after()
    end
  end
  np_set(4, f)
  ; what needs an answer since a moment ago: the agents, pairing, a look, a drive that fails
  was = np(0)
  now = 0
  for k 0 5
    if note_kind(k) != 0
      now = now | (1 << k)
      if (was >> k) & 1 == 0
        ok = 1
        if f != 0
          if k < 3
            ok = 0
          end
        end
        if np_open() != 0
          ok = 0
        end
        if k == 0
          if pn_shown(A_HIVE) != 0
            ok = 0
          end
        end
        if ok != 0
          np_push(2, k)
          np_sound()
        end
      end
    else
      if (was >> k) & 1 != 0
        np_away(2, k)
      end
    end
  end
  np_set(0, now)
  if np(12) != 0
    if np_open() == 0
      np_set(12, 0)
      np_push(4, 0)
    end
  end
  n = due_count()
  if n > 0
    no = due_no(n - 1)
    if no != np(1)
      for i 0 n
        if due_no(i) > np(1)
          ok = 1
          if due_kind(i) == 1
            if f != 0
              ok = 0
            end
            if nsrc(nsrc_row(DUE_APP_REM), 1) != 0
              ok = 0
            end
          end
          if np_open() != 0
            ok = 0
          end
          if ok != 0
            np_push(5, due_no(i))
          end
        end
      end
      np_set(1, no)
    end
  end
  ; those whose time is up, or whose cause is gone
  t = mo_real()
  s = NP_N
  while s > 0
    s -= 1
    k = nps(s, 0)
    if k != 0
      go = 0
      if np_hid() != 0
        nps_set(s, 2, t)
      end
      if t - nps(s, 2) > np_ms()
        if np_stays(s) == 0
          go = 1
        end
      end
      if k == 1
        if msg_find(nps(s, 1)) < 0
          go = 1
        end
      end
      if k == 5
        if due_find(nps(s, 1)) < 0
          go = 1
        end
      end
      if np_open() != 0
        go = 1
      end
      if go != 0
        np_drop(s)
      end
    end
  end
endfn

; ---------------------------------------------------------------- a small picture of the last screenshot, taken from the frame as it is kept
static NPT 12672        ; 72 x 44
fn np_thumb
  fb = static FB
  t = static NPT
  W = gget(G_W)
  H = gget(G_H)
  for y 0 44
    sy = (y * 2 + 1) * H / 88
    for x 0 72
      sx = (x * 2 + 1) * W / 144
      ; four places, so that lines do not fall through
      a = fb.u32[(sy - 3) * W + sx - 3]
      b = fb.u32[(sy - 3) * W + sx + 3]
      c = fb.u32[(sy + 3) * W + sx - 3]
      d = fb.u32[(sy + 3) * W + sx + 3]
      rb = ((a & 0xff00ff) + (b & 0xff00ff) + (c & 0xff00ff) + (d & 0xff00ff)) >> 2
      g = ((a & 0xff00) + (b & 0xff00) + (c & 0xff00) + (d & 0xff00)) >> 2
      t.u32[y * 72 + x] = (rb & 0xff00ff) | (g & 0xff00)
    end
  end
  np_set(7, 1)
  np_set(8, msgc(1) + 1)
endfn
fn np_picture x:i64 y:i64
  fb = static FB
  t = static NPT
  W = gget(G_W)
  H = gget(G_H)
  if x < 0
    ret
  end
  if x + 72 > W
    ret
  end
  if y + 44 > H
    ret
  end
  for j 0 44
    for i 0 72
      fb.u32[(y + j) * W + x + i] = t.u32[j * 72 + i] | 0xff000000
    end
  end
endfn

; ---------------------------------------------------------------- drawn
fn np_h kind:i64 arg:i64 -> i64
  if kind == 4
    ret 112
  end
  if kind == 5
    ret 120
  end
  if kind == 2
    ret 120
  end
  ret 76
endfn
fn np_btn id:i64 x:i64 y:i64 w:i64 k:i64
  if nlc(11) != 0
    nl_btn(id, x, y, w, k)
    ret
  end
  hot_set(k >> 16)
  btn(id, x, y, w, k & 0xffff)
endfn
fn np_card s:i64 x:i64 y:i64 w:i64 h:i64
  kind = nps(s, 0)
  arg = nps(s, 1)
  id = UX_NP + s * 8
  ink = nl_ink()
  mut = nl_mut()
  if nlc(11) != 0
    fb = static FB
    sty(17, 0x000000, 90)
    flat(fb, x - 1, y + 2, w + 2, h + 2)
    sty(16, 0x2c141b, 252)
    flat(fb, x, y, w, h)
  else
    desk_panel(x, y, w, h, 246)
  end
  ux_hit(id, x, y, w, h)
  cur_area(x, y, w, h, CU_HAND)
  over = ux_over(x, y, w, h)
  if over != 0
    nps_set(s, 2, mo_real())
  end
  right = x + w - 16
  tx = x + 64
  if kind == 1
    i = msg_find(arg)
    if i < 0
      ret
    end
    pic = 0
    if np(7) != 0
      if np(8) == arg
        pic = 1 - gq_on()
      end
    end
    if pic != 0
      np_picture(x + 16, y + 16)
      tx = x + 102
    else
      nsrc_icon(msg(i, 7), msg(i, 0), x + 16, y + 20)
    end
    bw = dkw(F_BTN, AT_NC_OPEN) + 32
    np_btn(id + 2, right - bw, y + 20, bw, AT_NC_OPEN)
    right = right - bw - 12
    nl_words(0, 6, i)
    r = pb_at(F_BTN, tx, y + 16, fit(right - tx, ink))
    nl_words(1, 6, i)
    r = pb_at(F_SMALL, tx, y + 39, fit(right - tx, mut))
  end
  if kind == 2
    nl_icon(2, arg, x + 16, y + 16)
    nl_words(0, 2, arg)
    r = pb_at(F_BTN, tx, y + 14, fit(right - tx - 28, ink))
    nl_words(1, 2, arg)
    r = pb_at(F_SMALL, tx, y + 37, fit(right - tx, mut))
    np_btn(id + 2, x + 16, y + 68, w - 32, AT_NC_SHOW)
  end
  if kind == 3
    ic(14, x + 24, y + 28, 20, ink)
    bw = dkw(F_BTN, AT_NC_SHOWALL) + 32
    np_btn(id + 2, right - bw, y + 20, bw, AT_NC_SHOWALL)
    right = right - bw - 12
    dk(F_BTN, tx, y + 16, AT_NC_WHILE, ink)
    pb_new()
    pb_n(np(5))
    pb_k(AT_NC_MSG1 + imin(np(5) - 1, 1))
    pb_n(np(6))
    pb_k(AT_NC_APP1 + imin(np(6) - 1, 1))
    r = pb_at(F_SMALL, tx, y + 39, fit(right - tx, mut))
  end
  if kind == 4
    src = np(2)
    nsrc_icon(src, nsrc_look(src), x + 16, y + 16)
    lv = nsrc(nsrc_row(src), 1)
    nl_source(src)
    pb_k(AT_NC_IS0 + lv)
    r = pb_at(F_BTN, tx, y + 14, fit(right - tx - 28, ink))
    dk(F_SMALL, tx, y + 37, AT_NC_ISH0 + lv, mut)
    bw = dkw(F_BTN, AT_CX_UNDO) + 32
    np_btn(id + 2, tx, y + 64, bw, AT_CX_UNDO)
  end
  if kind == 5
    i = due_find(arg)
    if i < 0
      ret
    end
    nl_icon(3, i, x + 16, y + 16)
    nl_words(0, 3, i)
    r = pb_at(F_BTN, tx, y + 14, fit(right - tx - 28, ink))
    nl_words(1, 3, i)
    r = pb_at(F_SMALL, tx, y + 37, fit(right - tx, mut))
    k = due_kind(i)
    half = (w - 44) / 2
    if k == 3
      np_btn(id + 2, x + 16, y + 68, w - 32, AT_NC_STOP)
    else
      np_btn(id + 2, x + 16, y + 68, half, AT_NC_DONE + k - 1 | (1 << 16))
      np_btn(id + 3, x + 28 + half, y + 68, half, AT_NC_LATER)
    end
  end
  if over != 0
    if kind != 1
      if kind != 3
        ic(54, x + w - 34, y + 14, 18, mut)
        ux_hit(id + 1, x + w - 41, y + 7, 32, 32)
      end
    end
  end
endfn
; in a game a card is one line in the corner
fn np_small s:i64 x:i64 y:i64 w:i64
  fb = static FB
  kind = nps(s, 0)
  arg = nps(s, 1)
  sty(26, 0x000000, 90)
  flat(fb, x - 1, y + 2, w + 2, 54)
  sty(26, 0x2c141b, 250)
  flat(fb, x, y, w, 52)
  ux_hit(UX_NP + s * 8, x, y, w, 52)
  nk = 2
  i = arg
  if kind == 1
    nk = 6
    i = msg_find(arg)
  end
  if kind == 5
    nk = 3
    i = due_find(arg)
  end
  if kind == 3
    ic(15, x + 18, y + 16, 20, 0xffffff)
    dk(F_BTN, x + 58, y + 16, AT_NC_WHILE, 0xffffff)
    ret
  end
  if kind == 4
    ic(15, x + 18, y + 16, 20, 0xffffff)
    dk(F_BTN, x + 58, y + 16, AT_NC_KEPT, 0xffffff)
    ret
  end
  if i < 0
    ret
  end
  nl_icon(nk, i, x + 12, y + 8)
  nl_words(0, nk, i)
  r = pb_at(F_BTN, x + 58, y + 16, fit(w - 78, 0xffffff))
endfn
fn np_draw
  was = cw()
  cw_set(0)
  np_cards()
  cw_set(was)
endfn
fn np_cards
  W = gget(G_W)
  m = mds_cur()
  w = NP_W
  x = W - DOCKM - w
  y = bar_foot() + DOCKM
  if m == 0
    x = nl_side(w)
  else
    y = 76
  end
  if m == 1
    w = 340
    x = W - 24 - w
    y = 84
  end
  ; dark, as the shell round them
  nlc_set(11, 0)
  nlc_set(13, 0)
  if m == 2
    nlc_set(11, 1)
    y = 108
  end
  if np_hid() != 0
    ret
  end
  el_begin(0, 32)
  c = el_open(EK_COL, 1)
  el_pad(c, 0, 0, 3)
  for s 0 NP_N
    k = nps(s, 0)
    if k != 0
      h = np_h(k, nps(s, 1))
      if m == 1
        h = 52
      end
      e = el_box(16 + k * 1048576 + (nps(s, 1) & 0xfffff), 88, w, h)
      el(e, EC_TAG, s)
      el(e, EC_GROW, 1)
    end
  end
  el_close()
  lt_solve(LS_POPS, x, y, w, 600)
  n = el_count()
  i = 1
  while i < n
    a = lt_a(i)
    if a != 0
      s = el_get(i, EC_TAG)
      ey = el_get(i, EC_Y)
      eh = el_get(i, EC_H)
      dx = 0
      if a < 256
        dx = (256 - a) * 40 / 256
      end
      ani_fade(x - 20, ey - 20, w + 40 + DOCKM, eh + 50, a)
      if m == 1
        np_small(s, x + dx, ey, w)
      else
        np_card(s, x + dx, ey, w, eh)
      end
      ani_fade_end()
    end
    i += 1
  end
  nlc_set(11, 0)
endfn

; a press on card s, part p; 1 when it was one
fn np_press id:i64 -> i64
  q = id - UX_NP
  if q u>= NP_N*8
    ret 0
  end
  s = q / 8
  p = q % 8
  kind = nps(s, 0)
  arg = nps(s, 1)
  if kind == 0
    ret 1
  end
  np_drop(s)
  if p == 1
    ret 1
  end
  if kind == 1
    msg_open(msg_find(arg))
  end
  if kind == 2
    if arg == 0
      ; a question is read before it is answered
      nl_page(0, 0)
      gset(G_MENU, 9)
    else
      np_leave_mode()
      note_open(arg)
    end
  end
  if kind == 3
    nl_page(0, 0)
    gset(G_MENU, 9)
  end
  if kind == 4
    if p == 2
      nsrc_set(np(2), 1, np(3))
    end
  end
  if kind == 5
    i = due_find(arg)
    if p == 0
      np_leave_mode()
      due_open(i)
    end
    if p == 2
      due_done(i)
    end
    if p == 3
      due_later(i)
    end
  end
  ret 1
endfn
; how source src arrives was changed; the card says it and takes it back
fn np_chosen src:i64 v:i64
  was = nsrc(nsrc_row(src), 1)
  if was == v
    ret
  end
  nsrc_set(src, 1, v)
  np_set(2, src)
  np_set(3, was)
  np_set(12, 1)
endfn

; ---------------------------------------------------------------- over a mode (shell/mode.p): the same cards, the same list
; an app opens on the desktop
fn np_leave_mode
  if mds_cur() != 0
    mds_go(0)
  end
  gset(G_MENU, 0)
endfn
const UX_NPBELL 3930
fn np_over
  m = mds_cur()
  if m == 0
    ret
  end
  s = static MDSW
  fb = static FB
  W = gget(G_W)
  n = note_count()
  q = n + msg_new()
  if gget(G_MENU) == 9
    desk_notes()
    ret
  end
  if m == 2
    ; Media: what waits is a count, and it is not there while the film plays
    if s.u64[24] == 0
      if q != 0
        pb_new()
        pb_n(q)
        pb_k(AT_NC_WAIT)
        w = pb_w(F_BTN) + 58
        x = W - 24 - w
        ; under the time
        sty(17, 0x10060a, 110)
        flat(fb, x, 58, w, 34)
        ic(15, x + 16, 65, 20, 0xffffff)
        r = pb_at(F_BTN, x + 42, 65, fit(w, 0xffffff))
        ux_hit(UX_NPBELL, x, 56, w, 38)
      end
    end
  end
  if m == 3
    x = W - 396
    ink = th_ink()
    ic(15, x + 8, 24, 20, ink)
    ux_hit(UX_NPBELL, x, 16, 36, 36)
    if n != 0
      rrect(x + 19, 13, 17, 17, pk(8, th_acc(), 256))
      pb_new()
      pb_n(imin(n, 9))
      r = pb_at(F_TINY, x + 28 - pb_w(F_TINY) / 2, 13, fit(20, 0xffffff))
    else
      if msg_new() != 0
        rrect(x + 22, 17, 8, 8, pk(4, ink, 256))
      end
    end
  end
  np_draw()
endfn
; a press while a mode is in front; 1 when it was ours
fn np_click key:i64 -> i64
  if mds_cur() == 0
    ret 0
  end
  if mds_open() != 0
    ret 0
  end
  id = key
  if key >> 12 != 0
    id = 0
  end
  if gget(G_MENU) == 9
    gset(G_MENU, 0)
    r = 0
    if id != 0
      r = notes_click(id)
    end
    if r == 2
      gset(G_MENU, 9)
    end
    ret 1
  end
  if id == UX_NPBELL
    nl_page(0, 0)
    gset(G_MENU, 9)
    ret 1
  end
  ret np_press(id)
endfn

; ---------------------------------------------------------------- on the sign-in screen
; what has come since the screen was locked, where the person allows it: who it is from, and its words only where they are not to be hidden
fn np_lock
  if nsrc_opt(2) == 0
    ret
  end
  if np(11) == 0
    ret
  end
  n = 0
  y = DOCKM + 16
  w = imin(NP_W, gget(G_W) - 40)
  x = gget(G_W) - w - 20
  q = msg_count()
  for i 0 q
    if n < 3
      if msg(i, 3) > np(10)
        src = msg(i, 7)
        r = nsrc_row(src)
        if nsrc(r, 1) != 2
          desk_panel(x, y, w, 76, 246)
          nsrc_icon(src, msg(i, 0), x + 16, y + 20)
          if nsrc(r, 3) != 0
            nl_words(0, 6, i)
            z = pb_at(F_BTN, x + 64, y + 16, fit(w - 80, th_ink()))
            nl_words(1, 6, i)
            z = pb_at(F_SMALL, x + 64, y + 39, fit(w - 80, th_muted()))
          else
            nl_source(src)
            z = pb_at(F_BTN, x + 64, y + 16, fit(w - 80, th_ink()))
            dk(F_SMALL, x + 64, y + 39, AT_NC_HIDDEN, th_muted())
          end
          y += 88
          n += 1
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- the project that is open in the mode Project, as it says itself (mds_bare)
fn np_project -> i64
  if mds_cur() != 3
    ret 0
  end
  ret np_named(np(9))
endfn
; a folder by its name, as a number: file numbers are handed out anew at every start
fn np_named d:i64 -> i64
  if d <= 1
    ret 0
  end
  if d u>= VMAXINO
    ret 0
  end
  t = static MSNB
  n = vfs_name(d, t)
  h = 5381
  for i 0 n
    h = h * 33 + t[i]
  end
  ret h | 1
endfn
