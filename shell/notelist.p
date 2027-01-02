; shell/notelist.p: the list of the Notification Centre, behind the bell, under Quick settings, over the modes and on the Tablet. Compact P-Type.
; What it holds is put into lines first (nl_build), then Lattice places those there is room for, from line NLC 1 on, which the wheel and the
; keys move. Pages in the same sheet: Focus, one source, all sources. What the messages are is shell/notes.p.
const LS_NOTES 206
const UX_NL 2800        ; line i: what it is about; + 64 its cross or its first button, + 128 its second button
const UX_NLQ 3800       ; the controls that are there once: 0 Focus, 1 settings, 2 back, 3 older ones, 4 pause, 5 stop, 6 and 7 the tabs of a project;
                        ; 10 to 12 how quiet, 13 until, 14 films and games, 15 people; 20 to 22 how one arrives, 23 sound, 24 words, 25 all
const UX_NLP 3840       ; people 0 to 7
const UX_NLS 3850       ; source r
const NL_N 64
const NL_W 440
; the lines: kind, which one, height | room above << 16, key. Kinds: 1 a heading, 2 needs an answer, 3 a reminder or alarm, 4 a file job, 5 an agent at
; work, 6 a message alone, 7 the head of an open stack, 8 a message in it, 9 a stack, 10 nothing new
static NLT 2048
; 0 how many, 1 the first one shown, 2 the source whose stack is open + 1, 3 the older ones are open, 4 the page (0 list, 1 Focus, 2 a source,
; 3 all sources), 5 the source of page 2, 6 the day part of the open stack, 7 how many were shown, 8 everything instead of this project,
; 9 the chosen line (a controller, the keys), 10 how many older ones, 11 1 on a dark sheet over a game or a film, 12 the page before, 13 taller for a finger,
; 14 which half: 0 all, 1 what needs somebody and happens now, 2 the messages, 15 the line being drawn is the chosen one, white on a dark sheet
static NLC 128
fn nlc k:i64 -> i64
  c = static NLC
  ret c.u64[k]
endfn
fn nlc_set k:i64 v:i64
  c = static NLC
  c.u64[k] = v
endfn
fn nl i:i64 k:i64 -> i64
  t = static NLT
  ret t.u64[i * 4 + k]
endfn
fn nl_page p:i64 src:i64
  nlc_set(12, nlc(4))
  nlc_set(4, p)
  nlc_set(5, src)
  nlc_set(1, 0)
  nlc_set(9, 0)
endfn

; ---------------------------------------------------------------- colours: the theme's, or white on dark over a game and a film
fn nl_ink -> i64
  if nlc(15) != 0
    ret 0x1a0c10
  end
  if nlc(11) != 0
    ret 0xffffff
  end
  ret th_ink()
endfn
fn nl_mut -> i64
  if nlc(15) != 0
    ret 0x5a3a42
  end
  if nlc(11) != 0
    ret 0xd9c3c9
  end
  ret th_muted()
endfn
fn nl_rule x:i64 y:i64 w:i64
  if nlc(11) != 0
    rrect(x, y, w, 1, pk(0, 0xffffff, 40))
    ret
  end
  rrect(x, y, w, 1, pk(0, th_line(), 256))
endfn
fn nl_card x:i64 y:i64 w:i64 h:i64
  if nlc(11) != 0
    rrect(x, y, w, h, pk(12, 0xffffff, 22))
    ret
  end
  rrect(x, y, w, h, pk(12, th_line(), 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(11, th_field(), 256))
endfn
fn nl_bh -> i64
  if nlc(13) != 0
    ret 52
  end
  ret 36
endfn
; a button, as tall as the hand that presses it; s = text | 1 << 16 in the accent | 2 << 16 without a box
fn nl_btn id:i64 x:i64 y:i64 w:i64 s:i64
  h = nl_bh()
  k = s & 0xffff
  ink = nl_ink()
  how = s >> 16
  if how == 1
    rrect(x, y + 1, w, h, pk(8, 0x30121a, 40))
    rrect(x, y, w, h, pk(8, th_acc(), 256))
    ink = 0xffffff
  end
  if how == 0
    if nlc(11) != 0
      rrect(x, y, w, h, pk(8, nl_ink(), 40))
    else
      lifted(x, y, w, h, 8)
    end
  end
  dkc(F_BTN, x, w, y + (h - 20) / 2, k, ink)
  ux_hit(id, x, y, w, h)
endfn
fn nl_bw k:i64 -> i64
  ret dkw(F_BTN, k) + 30
endfn
; a cross or another picture alone, 32 across
fn nl_ib id:i64 x:i64 y:i64 g:i64
  ic(g, x + 7, y + 7, 18, nl_mut())
  ux_hit(id, x, y, 32, 32)
endfn

; ---------------------------------------------------------------- words
; the name of a source into the line being put together
static NLN 64
fn nl_source src:i64
  pb_new()
  t = static NLN
  n = nsrc_name(src, t)
  for i 0 n
    pb_c(t[i])
  end
endfn
; what the running job does: "Copying Films", "To Home"
fn nl_job part:i64
  kind = fo_get(FO_KIND)
  pb_new()
  t = static MSNB
  if part == 0
    pb_k(AT_NC_JOB + kind - 1)
    if kind == FOK_EMPTY
      ret
    end
    pb_c(32)
    if fo_get(FO_ROOTS) > 1
      pb_n(fo_get(FO_ROOTS))
      pb_k(AT_NM_FILES)
      ret
    end
    a = static FOO
    n = fo_get(FO_OLDN)
    for i 0 n
      pb_c(a[i])
    end
    ret
  end
  if kind < FOK_BIN
    if fo_get(FO_TO) == files_path(AT_P_HOME)
      pb_k(AT_NM_TO)
      pb_k(AT_FILES_HOME)
    else
      n = vfs_name(fo_get(FO_TO), t)
      if fo_get(FO_TO) == 1
        n = 0
        pb_k(AT_NM_TO)
        pb_k(AT_FILES_DRIVE)
      end
      if n > 0
        pb_k(AT_NM_TO)
      end
      for i 0 n
        pb_c(t[i])
      end
    end
    pb_c(44)
    pb_c(32)
  end
  if fo_get(FO_TOTB) != 0
    ; how much of it is where it is to be: half of the bar is the copy here, half the drive
    z = static FSZ
    n = fsize(fo_get(FO_TOTB) * fop_pct() / 100, z)
    for i 0 n
      pb_c(z[i])
    end
    pb_k(AT_NC_OF)
    n = fsize(fo_get(FO_TOTB), z)
    for i 0 n
      pb_c(z[i])
    end
  else
    pb_n(fo_get(FO_DONEN))
    pb_k(AT_NC_OF)
    pb_n(fo_get(FO_N))
  end
endfn
; how long it will still take, from how long it has taken
fn nl_left
  pb_new()
  if fo_get(FO_HOLD) != 0
    pb_k(AT_NC_PAUSED)
    ret
  end
  p = fop_pct()
  t = mo_real() - fo_get(FO_T0)
  if p < 3
    ret
  end
  if t < 2000
    ret
  end
  s = t * (100 - p) / p / 1000
  if s < 60
    pb_n(imax(s, 1))
    pb_k(AT_NC_SEC)
  else
    pb_n((s + 30) / 60)
    pb_k(AT_NC_MIN)
  end
endfn
; the first (part 0) or second line of what a line is about, put together in PNB (pb_at draws it)
fn nl_words part:i64 kind:i64 arg:i64
  pb_new()
  if kind == 2
    if arg == 0
      if agx_pending() != 0
        if part == 0
          pb_agent(agx_pending() - 2)
          pb_k(AT_NC_ASKS)
        else
          t = agx_pend_tool()
          if t >= 1
            if t <= 20
              pb_k(AT_HV_W1 + t - 1)
            end
          end
        end
        ret
      end
    end
    if part == 0
      k = AT_NT_0 + arg
      if arg == 7
        if sys_get(SYS_SNAPBACK) < 0
          k = AT_NT_7N
        end
      end
      pb_k(k)
      ret
    end
    k = AT_NC_H0 + arg
    sv = sys_get(SYS_SAVE)
    if arg == 3
      k = AT_NT_3F
      if sv & 2 != 0
        k = AT_NT_3S
      end
      if part == 2
        k = AT_NT_3H
        if sys_get(SYS_SAVEHELD) != 0
          k = AT_NT_3P
        end
      end
    end
    pb_k(k)
    ret
  end
  if kind == 3
    if part == 0
      d = static MSNB
      n = due_words(arg, d)
      for i 0 n
        pb_c(d[i])
      end
    else
      pb_k(AT_DUE_R + due_kind(arg) - 1)
    end
    ret
  end
  if kind == 4
    nl_job(part)
    ret
  end
  if kind == 5
    if part == 0
      pb_agent(arg)
      pb_k(AT_NC_WORKS)
    else
      pb_k(AT_NC_WORKH)
    end
    ret
  end
  if arg u>= msg_count()
    ret
  end
  m = static MSGS
  p = arg * MSG_R * 8
  if part == 0
    n = imin(msg(arg, 4), NM_TCAP)
    for i 0 n
      pb_c(m[p + 80 + i])
    end
  else
    n = imin(msg(arg, 5), NM_LCAP)
    for i 0 n
      pb_c(m[p + 176 + i])
    end
  end
endfn
fn nl_icon kind:i64 arg:i64 x:i64 y:i64
  g = 15
  p = PU_BLUE
  if kind == 2
    if arg == 0
      a = agx_pending() - 2
      if a u< 5
        agent_sprite(a, 1, x - 6, y - 6)
        ret
      end
      g = 43
      p = PU_VIOLET
    end
    if arg == 1
      g = 46
    end
    if arg == 2
      g = 47
    end
    if arg u>= 3
      g = 50
      p = PU_ROSE
    end
    if arg u>= 5
      p = PU_AMBER
    end
    if arg == 6
      g = 45
    end
    if arg == 7
      g = 51
      p = PU_BLUE
    end
  end
  if kind == 3
    a = due_app(due_kind(arg))
    g = app_glyph(a)
    p = app_purpose(a)
  end
  if kind == 4
    g = 1
    p = PU_AMBER
    if fo_get(FO_KIND) >= FOK_BIN
      if fo_get(FO_KIND) != FOK_BACK
        g = 31
      end
    end
  end
  if kind == 5
    agent_sprite(arg, 2, x - 6, y - 6)
    ret
  end
  if kind >= 6
    nsrc_icon(msg(arg, 7), msg(arg, 0), x, y)
    ret
  end
  icon(g, x - 3, y - 3, 42, p)
endfn

; ---------------------------------------------------------------- the lines
; 0 today, 1 before
fn nl_part i:i64 -> i64
  d = msg(i, 2)
  t = gget(G_DAY)
  if d == 0
    ret 0
  end
  if t == 0
    ret 0
  end
  if d < t
    ret 1
  end
  ret 0
endfn
; message i belongs to what is shown: in the mode Project that can be the project alone
fn nl_has i:i64 -> i64
  if mds_cur() != 3
    ret 1
  end
  if nlc(8) != 0
    ret 1
  end
  p = np_project()
  if p == 0
    ret 1
  end
  if msg(i, 9) == p
    ret 1
  end
  ret 0
endfn
fn nl_count what:i64 -> i64
  ; 0 of this project, 1 all of them, 2 the older ones, 3 of these not from yesterday
  n = 0
  q = msg_count()
  for i 0 q
    ok = 1
    if what != 1
      ok = nl_has(i)
    end
    if what >= 2
      if nl_part(i) == 0
        ok = 0
      end
    end
    if what == 3
      if msg(i, 2) + 1 == gget(G_DAY)
        ok = 0
      end
    end
    n += ok
  end
  ret n
endfn
fn nl_put kind:i64 arg:i64 h:i64 key:i64
  n = nlc(0)
  if n >= NL_N
    ret
  end
  t = static NLT
  t.u64[n * 4] = kind
  t.u64[n * 4 + 1] = arg
  t.u64[n * 4 + 2] = h
  t.u64[n * 4 + 3] = key
  nlc_set(0, n + 1)
endfn
fn nl_head k:i64
  nl_put(1, k, 28 | (16 << 16), 16 + k)
endfn
; the messages of a day part: one line for a source with one, a stack for one with several, which opens where it stands
fn nl_msgs part:i64
  q = msg_count()
  last = 0
  for i 0 q
    ok = nl_has(i)
    if nl_part(i) != part
      ok = 0
    end
    src = msg(i, 7)
    more = 0
    if ok != 0
      for j 0 q
        if msg(j, 7) == src
          if nl_part(j) == part
            if nl_has(j) != 0
              if j < i
                ok = 0
              end
              more += 1
            end
          end
        end
      end
    end
    if ok != 0
      big = nlc(13) * 12
      if more == 1
        g = 12 << 16
        if last == 6
          if big == 0
            g = 0
          end
        end
        nl_put(6, i, 72 + big | g, 65536 + msg(i, 3))
        last = 6
      else
        mine = 0
        if nlc(2) == src + 1
          if nlc(6) == part
            mine = 1
          end
        end
        if mine == 0
          nl_put(9, i | (more << 16), 80 + big | (12 << 16), 65536 + msg(i, 3))
          last = 9
        else
          nl_put(7, i, 48 | (12 << 16), 32 + part)
          for j 0 q
            if msg(j, 7) == src
              if nl_part(j) == part
                if nl_has(j) != 0
                  nl_put(8, j, 64 + big, 65536 + msg(j, 3))
                end
              end
            end
          end
          last = 8
        end
      end
    end
  end
endfn
fn nl_build
  nlc_set(0, 0)
  nlc_set(10, nl_count(2))
  half = nlc(14)
  big = nlc(13)
  if half != 2
    if note_count() != 0
      nl_head(AT_NT_TITLE)
      for k 0 NOTE_N
        if note_kind(k) != 0
          if k == 8
            q = due_count()
            for i 0 q
              nl_put(3, i, 68 + big * 16 | (12 << 16), 64 + due_no(i))
            end
          else
            h = 68
            if k == 0
              h = 116 + big * 16
            end
            if k == 3
              h = 88
            end
            nl_put(2, k, h | (12 << 16), 40 + k)
          end
        end
      end
    end
    busy = fop_busy() + agx_thinking()
    if busy != 0
      nl_head(AT_NC_NOW)
      if fop_busy() != 0
        nl_put(4, 0, 88 | (12 << 16), 50)
      end
      q = agx_count()
      for i 0 q
        if agx_thinking() == i + 1
          nl_put(5, i, 68 | (12 << 16), 52 + i)
        end
      end
    end
  end
  if half != 1
    q = msg_count()
    here = 0
    for i 0 q
      here += nl_has(i)
    end
    if here > nlc(10)
      nl_head(AT_NC_TODAY)
      nl_msgs(0)
    end
    if nlc(3) != 0
      if nlc(10) != 0
        nl_head(nl_old())
        nl_msgs(1)
      end
    end
    if nlc(0) == 0
      if nlc(10) == 0
        nl_put(10, 0, 72 | (16 << 16), 15)
      end
    end
  end
endfn
fn nl_old -> i64
  if nl_count(3) != 0
    ret AT_NM_EARLY
  end
  ret AT_NC_YEST
endfn
; the room line i takes, its gap with it
fn nl_h i:i64 -> i64
  h = nl(i, 2)
  ret (h & 0xffff) + (h >> 16)
endfn
fn nl_all -> i64
  h = 0
  n = nlc(0)
  for i 0 n
    h += nl_h(i)
  end
  ret h
endfn
; the first line stays where everything after it just fits
fn nl_bound room:i64
  i = nlc(0)
  h = 0
  while i > 0
    h += nl_h(i - 1)
    if h > room
      break
    end
    i -= 1
  end
  nlc_set(1, clamp(nlc(1), 0, i))
endfn

; ---------------------------------------------------------------- one line, drawn
fn nl_can kind:i64 -> i64
  ; lines that are pressed as a whole
  if kind == 1
    ret 0
  end
  if kind == 10
    ret 0
  end
  if kind == 7
    ret 0
  end
  ret 1
endfn
fn nl_time i:i64
  pb_new()
  tb = static TBC
  n = hm_str(msg(i, 1))
  for j 0 n
    pb_c(tb[j])
  end
endfn
fn nl_line i:i64 x:i64 y:i64 w:i64 h:i64
  kind = nl(i, 0)
  arg = nl(i, 1)
  ink = nl_ink()
  mut = nl_mut()
  id = UX_NL + i
  on = 0
  if nlc(11) != 0
    if nlc(9) == i
      if nl_can(kind) != 0
        on = 1
      end
    end
  end
  if on != 0
    ; the line the controller is on
    rrect(x - 4, y - 4, w + 8, h + 8, pk(16, th_acc(), 256))
    rrect(x - 1, y - 1, w + 2, h + 2, pk(13, 0xffffff, 256))
    nlc_set(15, 1)
    ink = nl_ink()
    mut = nl_mut()
  end
  if kind == 1
    dk(F_BTN, x, y + 4, arg, ink)
    if arg == AT_NT_TITLE
      dnum(F_SMALL, x + w - 12, y + 5, imin(note_count() - imin(due_count(), 1) + due_count(), 9), mut)
    end
    ret
  end
  if kind == 10
    nl_card(x, y, w, h)
    icon(131, x + 16, y + 20, 32, PU_GREEN)
    dk(F_BTN, x + 64, y + 15, AT_NM_NONE, ink)
    dk(F_SMALL, x + 64, y + 38, AT_NT_NONE, mut)
    ret
  end
  if nl_can(kind) != 0
    ux_hit(id, x, y, w, h)
    cur_area(x, y, w, h, CU_HAND)
  end
  tx = x + 64
  right = x + w - 16
  bh = nl_bh()
  if kind == 2
    if on == 0
      if arg == 0
        rrect(x, y, w, h, pk(12, hue_pale(PU_VIOLET), 256))
        if nlc(11) != 0
          ink = th_ink()
          mut = ink
        end
      else
        nl_card(x, y, w, h)
      end
    end
    nl_icon(2, arg, x + 16, y + 16)
    nl_words(0, 2, arg)
    r = pb_at(F_BTN, tx, y + 14, fit(right - tx, ink))
    nl_words(1, 2, arg)
    if arg == 0
      mut = ink
    end
    r = pb_at(F_SMALL, tx, y + 36, fit(right - tx, mut))
    if arg == 3
      nl_words(2, 2, arg)
      r = pb_at(F_SMALL, tx, y + 56, fit(right - tx, mut))
    end
    if arg == 0
      if agx_pending() != 0
        bw = (w - 56) / 3
        nl_btn(UX_MYES, x + 16, y + 66, bw, AT_AG_ALLOW | (1 << 16))
        nl_btn(UX_MNO, x + 28 + bw, y + 66, bw, AT_AG_DENY)
        nl_btn(UX_NOTE, x + 40 + bw * 2, y + 66, bw, AT_NC_SHOW | (2 << 16))
      else
        nl_btn(UX_NOTE, x + 16, y + 66, w - 32, AT_NC_SHOW)
      end
    end
    if arg != 0
      ux_hit(UX_NOTE + arg, x, y, w, h)
    end
    ret
  end
  if kind == 3
    if on == 0
      nl_card(x, y, w, h)
    end
    nl_icon(3, arg, x + 16, y + (h - 36) / 2)
    by = y + (h - bh) / 2
    k = due_kind(arg)
    if k != 3
      bw = nl_bw(AT_NC_LATER) - 8
      right = right - bw
      nl_btn(id + 128, right + 4, by, bw, AT_NC_LATER | (2 << 16))
      right -= 4
    end
    bw = nl_bw(AT_NC_DONE + imin(k - 1, 1))
    right = right - bw
    nl_btn(id + 64, right, by, bw, AT_NC_DONE + imin(k - 1, 1))
    right -= 12
    ty = y + (h - 42) / 2
    nl_words(0, 3, arg)
    r = pb_at(F_BTN, tx, ty, fit(right - tx, ink))
    nl_words(1, 3, arg)
    r = pb_at(F_SMALL, tx, ty + 23, fit(right - tx, mut))
    ret
  end
  if kind == 4
    if on == 0
      nl_card(x, y, w, h)
    end
    nl_icon(4, 0, x + 16, y + 26)
    right = x + w - 8
    if fop_can_stop() != 0
      right -= 32
      nl_ib(UX_NLQ + 5, right, y + 28, 54)
      if fo_get(FO_STATE) == FOS_WORK
        right -= 32
        g = 41
        if fo_get(FO_HOLD) != 0
          g = 42
        end
        nl_ib(UX_NLQ + 4, right, y + 28, g)
      end
    end
    right -= 8
    nl_left()
    tw = pb_w(F_SMALL)
    r = pb_at(F_SMALL, right - tw, y + 14, fit(200, mut))
    nl_words(0, 4, 0)
    r = pb_at(F_BTN, tx, y + 13, fit(right - tw - tx - 12, ink))
    bw = right - tx
    rrect(tx, y + 41, bw, 6, pk(3, ink, 40))
    v = fop_pct()
    if v > 0
      rrect(tx, y + 41, imax(bw * v / 100, 6), 6, pk(3, th_far(), 256))
    end
    nl_words(1, 4, 0)
    r = pb_at(F_SMALL, tx, y + 55, fit(bw, mut))
    ret
  end
  if kind == 5
    if on == 0
      nl_card(x, y, w, h)
    end
    nl_icon(5, arg, x + 16, y + 16)
    nl_words(0, 5, arg)
    r = pb_at(F_BTN, tx, y + 13, fit(right - tx, ink))
    nl_words(1, 5, arg)
    r = pb_at(F_SMALL, tx, y + 36, fit(right - tx, mut))
    ret
  end
  if kind == 7
    src = msg(arg, 7)
    nsrc_icon(src, nsrc_look(src), x + 12, y + 8)
    nl_source(src)
    r = pb_at(F_BTN, x + 60, y + 15, fit(w - 200, ink))
    ux_hit(id + 64, x + w - 40, y + 8, 32, 32)
    ic(54, x + w - 33, y + 15, 18, mut)
    bw = nl_bw(AT_NC_FOLD)
    dkc(F_BTN, x + w - 44 - bw, bw, y + 15, AT_NC_FOLD, ink)
    ux_hit(id, x + w - 44 - bw, y + 8, bw, 32)
    ret
  end
  ; a message
  more = 0
  if kind == 9
    more = arg >> 16
    arg = arg & 0xffff
  end
  m = static MSGS
  m.u64[arg * MSG_R + 6] = 1
  hh = h
  if kind == 9
    hh = h - 8
  end
  ty = y + (hh - 42) / 2
  sw = nl_swipe(id, x, y, w, hh)
  x += sw
  tx += sw
  right += sw
  nl_icon(6, arg, x + 16, y + (hh - 36) / 2)
  over = ux_over(x, y, w, h)
  if nlc(13) != 0
    over = 0
  end
  if nlc(11) != 0
    over = 0
  end
  if over != 0
    nl_ib(id + 64, x + w - 40, y + (hh - 32) / 2, 54)
    right = x + w - 48
  else
    nl_time(arg)
    tw = pb_w(F_SMALL)
    r = pb_at(F_SMALL, right - tw, ty + 1, fit(120, mut))
    right = right - tw - 12
  end
  nl_words(0, 6, arg)
  if more > 1
    ; how many more stand behind it
    cw_ = nl_morew(more - 1)
    nl_words(0, 6, arg)
    n = pb_w(F_BTN)
    r = pb_at(F_BTN, tx, ty, fit(imin(n, right - tx - cw_ - 8), ink))
    cx = tx + r + 8
    pb_new()
    pb_n(more - 1)
    pb_k(AT_NC_MORE)
    if nlc(11) != 0
      rrect(cx, ty, cw_, 20, pk(10, ink, 40))
    else
      rrect(cx, ty, cw_, 20, pk(10, mix(th_field(), th_acc(), 40), 256))
    end
    r = pb_at(F_TINY, cx + 8, ty + 2, fit(cw_, ink))
  else
    r = pb_at(F_BTN, tx, ty, fit(right - tx, ink))
  end
  nl_words(1, 6, arg)
  r = pb_at(F_SMALL, tx, ty + 23, fit(x + w - 16 - tx, mut))
endfn
fn nl_morew n:i64 -> i64
  pb_new()
  pb_n(n)
  pb_k(AT_NC_MORE)
  ret pb_w(F_TINY) + 16
endfn
; on the Tablet a message is pushed aside: how far it is pushed now
fn nl_swipe id:i64 x:i64 y:i64 w:i64 h:i64 -> i64
  if nlc(13) == 0
    ret 0
  end
  if gget(G_BTN) == 0
    ret 0
  end
  if gget(G_PRESS) != id
    ret 0
  end
  d = gget(G_MX) - gget(G_PX)
  if d > 0 - 10
    if d < 10
      ret 0
    end
  end
  rrect(x, y, w, h, pk(12, hue_pale(PU_ROSE), 256))
  cw_ = dkw(F_BTN, AT_NM_CLEAR)
  if d < 0
    dk(F_BTN, x + w - 24 - cw_, y + (h - 20) / 2, AT_NM_CLEAR, hue_deep(PU_ROSE))
  else
    dk(F_BTN, x + 24, y + (h - 20) / 2, AT_NM_CLEAR, hue_deep(PU_ROSE))
  end
  nl_card(x + d, y, w, h)
  ret d
endfn
; the button came up over the Tablet's list: a message pushed far enough is cleared
fn nl_up x:i64 -> i64
  if nlc(13) == 0
    ret 0
  end
  if gget(G_MENU) != 9
    ret 0
  end
  i = gget(G_PRESS) - UX_NL
  if i u>= nlc(0)
    ret 0
  end
  d = x - gget(G_PX)
  if d > 0 - 24
    if d < 24
      ret 0
    end
  end
  if d > 0 - 140
    if d < 140
      ret 1
    end
  end
  nl_clear(i)
  ret 1
endfn

; the lines there is room for, at x, y; room high
fn nl_draw x:i64 y:i64 w:i64 room:i64
  nl_build()
  nl_bound(room)
  n = nlc(0)
  top = nlc(1)
  el_begin(0, 32)
  c = el_open(EK_COL, 1)
  el_pad(c, 0, 0, 0)
  h = 0
  i = top
  while i < n
    need = nl_h(i)
    if nl(i, 0) == 1
      ; a heading does not stand alone at the foot
      if i + 1 < n
        need += nl_h(i + 1)
      end
    end
    if h + need > room
      break
    end
    h += nl_h(i)
    e = el_box(nl(i, 3), 88, w, nl_h(i))
    el(e, EC_TAG, i)
    el(e, EC_GROW, 1)
    i += 1
  end
  el_close()
  nlc_set(7, i - top)
  lt_solve(LS_NOTES + imin(nlc(14), 1) * 2, x, y, w, room)
  m = el_count()
  ; the cards that several messages share, then what is on them
  j = 1
  while j < m
    k = nl(el_get(j, EC_TAG), 0)
    if k >= 6
      if k <= 9
        y0 = el_get(j, EC_Y)
        if k == 9
          gp = nl(el_get(j, EC_TAG), 2) >> 16
          ch = el_get(j, EC_H) - gp
          if nlc(11) == 0
            rrect(x + 10, y0 + gp + 14, w - 20, ch - 14, pk(12, th_line(), 200))
            rrect(x + 11, y0 + gp + 14, w - 22, ch - 15, pk(11, th_field(), 200))
          end
          nl_card(x, y0 + gp, w, ch - 8)
        else
          gp = nl(el_get(j, EC_TAG), 2) >> 16
          q = j + 1
          while q < m
            if nl(el_get(q, EC_TAG), 2) >> 16 != 0
              break
            end
            q += 1
          end
          y1 = el_get(q - 1, EC_Y) + el_get(q - 1, EC_H)
          nl_card(x, y0 + gp, w, y1 - y0 - gp)
          p = j + 1
          while p < q
            nl_rule(x + 16, el_get(p, EC_Y), w - 32)
            p += 1
          end
          j = q - 1
        end
      end
    end
    j += 1
  end
  j = 1
  while j < m
    i = el_get(j, EC_TAG)
    gp = nl(i, 2) >> 16
    ; what has just come is there at once; what moves, moves
    if lt_a(j) != 0
      nl_line(i, x, el_get(j, EC_Y) + gp, w, el_get(j, EC_H) - gp)
      nlc_set(15, 0)
    end
    j += 1
  end
  if nlc(7) < n
    ; where in the list this is
    sh = imax(room * nlc(7) / n, 24)
    sy = y + (room - sh) * top / imax(n - nlc(7), 1)
    rrect(x + w + 8, sy, 4, sh, pk(2, nl_mut(), 130))
  end
endfn

; ---------------------------------------------------------------- the pages
fn nl_radio id:i64 x:i64 y:i64 w:i64 ks:i64
  ; ks = first line | second << 16 | chosen << 32
  on = ks >> 32
  if on != 0
    if nlc(11) != 0
      rrect(x, y, w, 60, pk(10, 0xffffff, 40))
    else
      rrect(x, y, w, 60, pk(10, mix(th_field(), th_acc(), 44), 256))
    end
  end
  bg = th_field()
  if nlc(11) != 0
    bg = 0x2c141b
  end
  if on != 0
    rrect(x + 12, y + 20, 20, 20, pk(10, th_acc(), 256))
    rrect(x + 18, y + 26, 8, 8, pk(4, 0xffffff, 256))
  else
    rrect(x + 12, y + 20, 20, 20, pk(10, nl_mut(), 256))
    rrect(x + 14, y + 22, 16, 16, pk(8, bg, 256))
  end
  dk(F_BTN, x + 46, y + 9, ks & 0xffff, nl_ink())
  dk(F_SMALL, x + 46, y + 32, (ks >> 16) & 0xffff, nl_mut())
  ux_hit(id, x, y, w, 60)
endfn
fn nl_switch id:i64 x:i64 y:i64 w:i64 ks:i64
  ; ks = text | picture << 16 | on << 32
  ic((ks >> 16) & 0xffff, x + 12, y + 11, 20, nl_ink())
  dk(F_BTN, x + 46, y + 11, ks & 0xffff, nl_ink())
  toggle(id, x + w - 58, y + 8, ks >> 32)
endfn
fn nl_go id:i64 x:i64 y:i64 w:i64 ks:i64
  ; ks = text | picture << 16
  ic((ks >> 16) & 0xffff, x + 12, y + 11, 20, nl_ink())
  dk(F_BTN, x + 46, y + 11, ks & 0xffff, nl_ink())
  ic(86, x + w - 32, y + 13, 16, nl_mut())
  ux_hit(id, x, y, w, 42)
endfn
fn nl_rows -> i64
  n = 0
  for r 0 NSRC_N
    if nsrc(r, 0) != 0
      n += 1
    end
  end
  ret n
endfn
; how tall page p is under its head
fn nl_page_h p:i64 -> i64
  if p == 1
    ret 3 * 64 + 12 + 3 * 42 + 12
  end
  if p == 2
    ret 3 * 64 + 12 + 3 * 42 + 12
  end
  ret nl_rows() * 52 + 12
endfn
fn nl_focus x:i64 y:i64 w:i64
  m = nfo_chosen()
  for i 0 3
    on = 0
    if m == i
      on = 1
    end
    nl_radio(UX_NLQ + 10 + i, x, y, w, AT_NC_F0 + i | (AT_NC_FH0 + i << 16) | (on << 32))
    y += 64
  end
  nl_rule(x, y + 4, w)
  y += 12
  ; until when
  ink = nl_ink()
  ic(24, x + 12, y + 11, 20, ink)
  dk(F_BTN, x + 46, y + 11, AT_NC_UNTIL, ink)
  pb_new()
  if nfo_until() == 0
    pb_k(AT_NC_MYSELF)
  else
    u = nfo_until() % 1440
    tb = static TBC
    n = hm_str(u / 60 * 100 + u % 60 + 1)
    for j 0 n
      pb_c(tb[j])
    end
  end
  tw = pb_w(F_BTN)
  bw = tw + 48
  bx = x + w - bw - 12
  if nlc(11) != 0
    rrect(bx, y + 4, bw, 34, pk(8, 0xffffff, 40))
  else
    lifted(bx, y + 4, bw, 34, 8)
  end
  r = pb_at(F_BTN, bx + 14, y + 11, fit(tw + 2, ink))
  ic(147, bx + bw - 28, y + 13, 16, ink)
  ux_hit(UX_NLQ + 13, bx, y + 4, bw, 34)
  if m == 0
    ux_off(bx, y + 4, bw, 34, 512 + AT_NC_WUNTIL)
  end
  y += 42
  ; who comes through
  ic(23, x + 12, y + 11, 20, ink)
  dk(F_BTN, x + 46, y + 11, AT_NC_LET, ink)
  q = dv_count()
  if q == 0
    bw = nl_bw(AT_NC_PAIR)
    nl_small(UX_NLQ + 15, x + w - bw - 12, y + 4, bw, AT_NC_PAIR)
  else
    bx = x + w - 12
    i = imin(q, 6)
    while i > 0
      i -= 1
      r = dv_at(i)
      bx -= 34
      nl_face(r, bx, y + 4)
      if nfo_lets(r) == 0
        rrect(bx, y + 4, 34, 34, pk(17, th_field(), 150))
      else
        rrect(bx + 22, y + 24, 14, 14, pk(7, th_acc(), 256))
        ic(52, bx + 23, y + 25, 12, 0xffffff)
      end
      ux_hit(UX_NLP + i, bx, y + 4, 34, 34)
      bx -= 8
    end
  end
  y += 42
  nl_switch(UX_NLQ + 14, x, y, w, AT_NC_AUTO | (126 << 16) | ((1 - nsrc_opt(7)) << 32))
endfn
fn nl_small id:i64 x:i64 y:i64 w:i64 k:i64
  if nlc(11) != 0
    rrect(x, y, w, 34, pk(8, 0xffffff, 40))
  else
    lifted(x, y, w, 34, 8)
  end
  dkc(F_BTN, x, w, y + 7, k, nl_ink())
  ux_hit(id, x, y, w, 34)
endfn
; a person's first letter on a disc
fn nl_face r:i64 x:i64 y:i64
  t = static MSNB
  n = dv_name(r, t)
  p = PU_VIOLET + r % 5
  rrect(x, y, 34, 34, pk(17, hue_deep(p), 256))
  if n == 0
    ret
  end
  if t[0] >= 97
    if t[0] <= 122
      t[0] = t[0] - 32
    end
  end
  s = slice t 0 1
  dt(F_BTN, x + 17 - dtw(F_BTN, s) / 2, y + 7, s, th_field())
endfn
fn nl_one x:i64 y:i64 w:i64
  src = nlc(5)
  r = nsrc_row(src)
  lv = nsrc(r, 1)
  for i 0 3
    on = 0
    if lv == i
      on = 1
    end
    nl_radio(UX_NLQ + 20 + i, x, y, w, AT_NC_L0 + i | (AT_NC_LH0 + i << 16) | (on << 32))
    y += 64
  end
  nl_rule(x, y + 4, w)
  y += 12
  nl_switch(UX_NLQ + 23, x, y, w, AT_NC_SOUND | (11 << 16) | ((1 - nsrc(r, 2)) << 32))
  if lv != 0
    ux_off(x + w - 62, y + 5, 54, 34, 512 + AT_NC_WPOP)
  end
  y += 42
  nl_switch(UX_NLQ + 24, x, y, w, AT_NC_HIDE | (21 << 16) | ((1 - nsrc(r, 3)) << 32))
  if nsrc_opt(2) == 0
    ux_off(x + w - 62, y + 5, 54, 34, 512 + AT_NC_WLOCK)
  end
  y += 42
  nl_go(UX_NLQ + 25, x, y, w, AT_NC_ALLS | (4 << 16))
endfn
fn nl_every x:i64 y:i64 w:i64 room:i64
  i = 0
  skip = clamp(nlc(1), 0, imax(nl_rows() - room / 52, 0))
  nlc_set(1, skip)
  for r 0 NSRC_N
    if nsrc(r, 0) != 0
      if i >= skip
        if (i - skip + 1) * 52 <= room
          yy = y + (i - skip) * 52
          src = nsrc(r, 0) - 1
          nsrc_icon(src, nsrc_look(src), x + 8, yy + 8)
          nl_source(src)
          z = pb_at(F_BTN, x + 58, yy + 16, fit(w - 190, nl_ink()))
          dkr(F_SMALL, x + w - 36, yy + 17, AT_NC_L0 + nsrc(r, 1), nl_mut())
          ic(86, x + w - 28, yy + 18, 16, nl_mut())
          ux_hit(UX_NLS + r, x, yy, w, 50)
        end
      end
      i += 1
    end
  end
endfn

; ---------------------------------------------------------------- the sheet
fn nl_foot -> i64
  if nlc(4) != 0
    ret 0
  end
  if msg_count() == 0
    ret 0
  end
  ret 44
endfn
; the tabs of the mode Project: this project, and everything
fn nl_tabs -> i64
  if nlc(4) != 0
    ret 0
  end
  if np_project() == 0
    ret 0
  end
  ret 48
endfn
; how tall the sheet is with everything in it
fn notes_h -> i64
  if nlc(4) != 0
    ret 68 + nl_page_h(nlc(4))
  end
  nl_build()
  ret 68 + nl_tabs() + nl_all() + imax(nl_foot(), 12)
endfn
fn nl_title x:i64 y:i64 w:i64
  ink = nl_ink()
  p = nlc(4)
  if p == 0
    dk(F_ROWT, x, y + 5, AT_NC_TITLE, ink)
    gx = x + w - 36
    nl_gear(gx, y)
    m = nfo_now()
    k = AT_NC_FOCUS
    if m != 0
      k = AT_NC_F0 + m
    end
    bw = dkw(F_BTN, k) + 72
    bx = gx - 8 - bw
    bg = ink
    if m != 0
      rrect(bx, y, bw, 36, pk(8, th_acc(), 256))
      bg = 0xffffff
    else
      if nlc(11) != 0
        rrect(bx, y, bw, 36, pk(8, 0xffffff, 40))
      else
        lifted(bx, y, bw, 36, 8)
      end
    end
    ic(14, bx + 14, y + 9, 18, bg)
    dk(F_BTN, bx + 40, y + 8, k, bg)
    ic(147, bx + bw - 26, y + 11, 14, bg)
    ux_hit(UX_NLQ, bx, y, bw, 36)
    ret
  end
  nl_ib(UX_NLQ + 2, x - 6, y + 2, 85)
  tx = x + 34
  if p == 2
    src = nlc(5)
    nsrc_icon(src, nsrc_look(src), tx, y)
    tx += 44
    nl_source(src)
    r = pb_at(F_ROWT, tx, y + 5, fit(x + w - tx, ink))
    ret
  end
  k = AT_NC_FOCUS
  if p == 3
    k = AT_NC_ALLH
  end
  dk(F_ROWT, tx, y + 5, k, ink)
endfn
fn nl_gear x:i64 y:i64
  if nlc(11) != 0
    rrect(x, y, 36, 36, pk(8, 0xffffff, 40))
  else
    lifted(x, y, 36, 36, 8)
  end
  ic(4, x + 9, y + 9, 18, nl_ink())
  ux_hit(UX_NLQ + 1, x, y, 36, 36)
endfn
; the two tabs; x, y their left upper corner
fn nl_tab x:i64 y:i64 w:i64
  t = static MSNB
  n = vfs_name(np(9), t)
  s = slice t 0 n
  w1 = imin(dtw(F_BTN, s), 180) + 52
  w2 = dkw(F_BTN, AT_NC_EVERY) + 52
  track(x, y, w1 + w2 + 8, 36, 18)
  on = nlc(8)
  px = x + 4
  pw = w1
  if on != 0
    px += w1
    pw = w2
  end
  pill(px, y + 3, pw, 30, 15)
  ink = nl_ink()
  dtf(F_BTN, x + 18, y + 8, s, fit(180, ink))
  dnum(F_SMALL, x + w1 - 20, y + 9, nl_count(0) * (1 - on) + nl_mine() * on, nl_mut())
  dk(F_BTN, x + 4 + w1 + 14, y + 8, AT_NC_EVERY, ink)
  dnum(F_SMALL, x + 4 + w1 + w2 - 24, y + 9, msg_count(), nl_mut())
  ux_hit(UX_NLQ + 6, x + 4, y + 2, w1, 32)
  ux_hit(UX_NLQ + 7, x + 4 + w1, y + 2, w2, 32)
endfn
fn nl_mine -> i64
  n = 0
  p = np_project()
  q = msg_count()
  for i 0 q
    if msg(i, 9) == p
      n += 1
    end
  end
  ret n
endfn
fn nl_last x:i64 y:i64 w:i64
  mut = nl_mut()
  n = nlc(10)
  if n != 0
    k = nl_old()
    pb_new()
    pb_k(k)
    pb_c(44)
    pb_c(32)
    pb_n(n)
    tw = pb_w(F_BTN)
    r = pb_at(F_BTN, x + 4, y + 8, fit(tw + 2, mut))
    g = 86
    if nlc(3) != 0
      g = 147
    end
    ic(g, x + tw + 12, y + 11, 14, mut)
    ux_hit(UX_NLQ + 3, x - 6, y + 2, tw + 40, 32)
  end
  tw = dkw(F_BTN, AT_NC_CLEARALL)
  dk(F_BTN, x + w - tw - 4, y + 8, AT_NC_CLEARALL, nl_ink())
  ux_hit(UX_MCLR, x + w - tw - 14, y + 2, tw + 24, 32)
endfn
; the sheet at x, y, w wide and at most room high
fn notes_list x:i64 y:i64 w:i64 room:i64
  nlc_set(13, 0)
  nlc_set(14, 0)
  was = cw()
  cw_set(0)
  h = notes_h()
  ; a list that is too long is as tall as the lines that fit
  if h > room
    h = room
  end
  if nlc(11) != 0
    h = room
    fb = static FB
    sty(28, 0x000000, 90)
    flat(fb, x - 2, y + 3, w + 4, h + 4)
    sty(26, 0x2c141b, 252)
    flat(fb, x, y, w, h)
  else
    desk_panel(x, y, w, h, 246)
  end
  ux_hit(UX_BLOCK, x, y, w, h)
  ix = x + 20
  iw = w - 40
  nl_title(ix, y + 16, iw)
  yy = y + 56
  low = y + h
  p = nlc(4)
  if p == 0
    if nl_tabs() != 0
      nl_tab(ix, yy + 8, iw)
      yy += 48
    end
    fh = imax(nl_foot(), 12)
    if nlc(11) != 0
      fh = 104
    end
    nl_draw(ix, yy, iw, low - fh - yy)
    if nlc(11) != 0
      nl_gamefoot(ix, low - 100, iw)
    else
      if nl_foot() != 0
        nl_last(ix, low - 44, iw)
      end
    end
  end
  if p == 1
    nl_focus(ix - 8, yy + 8, iw + 16)
  end
  if p == 2
    nl_one(ix - 8, yy + 8, iw + 16)
  end
  if p == 3
    nl_every(ix - 8, yy + 8, iw + 16, low - yy - 16)
  end
  cw_set(was)
endfn
; over a game or a film: whether cards may come while it runs, and what the buttons of a controller do here
fn nl_gamefoot x:i64 y:i64 w:i64
  nl_rule(x, y, w)
  ic(14, x + 4, y + 18, 20, nl_mut())
  dk(F_BTN, x + 40, y + 8, AT_NC_AUTO, 0xffffff)
  dk(F_SMALL, x + 40, y + 30, AT_NC_AUTOH, nl_mut())
  toggle(UX_NLQ + 14, x + w - 46, y + 16, 1 - nsrc_opt(7))
  s = static MDSW
  if s.u64[21] != 0
    nl_padkey(x, y + 60, 88, AT_NM_CLEAR)
    nl_padkey(x + 110, y + 60, 66, AT_NC_BACK)
  else
    ; no controller: the keys
    q = nl_keycap(x, y + 60, AT_NC_KDEL, AT_NM_CLEAR)
    q = nl_keycap(q + 20, y + 60, AT_NC_KESC, AT_NC_BACK)
  end
endfn
; a key and what it does; where the next one may stand
fn nl_keycap x:i64 y:i64 c:i64 k:i64 -> i64
  w = dkw(F_SMALL, c) + 24
  rrect(x, y, w, 28, pk(14, 0xffffff, 256))
  rrect(x + 2, y + 2, w - 4, 24, pk(12, 0x2c141b, 256))
  dkc(F_SMALL, x, w, y + 5, c, 0xffffff)
  dk(F_BTN, x + w + 10, y + 4, k, 0xffffff)
  ret x + w + 10 + dkw(F_BTN, k)
endfn
fn nl_padkey x:i64 y:i64 c:i64 k:i64
  rrect(x, y, 28, 28, pk(14, 0xffffff, 256))
  rrect(x + 2, y + 2, 24, 24, pk(12, 0x2c141b, 256))
  b = static NLN
  b[0] = c
  s = slice b 0 1
  dt(F_BTN, x + 14 - dtw(F_BTN, s) / 2, y + 4, s, 0xffffff)
  dk(F_BTN, x + 38, y + 4, k, 0xffffff)
endfn

; the window of Quick settings when it stands at a side with room for a list under it, else 0
fn notes_below -> i64
  if mds_cur() != 0
    ret 0
  end
  id = wm_find(A_CTL)
  if id == 0
    ret 0
  end
  if wget(id, W_MIN) != 0
    ret 0
  end
  if wm_docked(id) == 0
    ret 0
  end
  if notes_room(id) < 180
    ret 0
  end
  ret id
endfn
fn notes_room id:i64 -> i64
  ret wa_y() + wa_h() - DOCKM - (wget(id, W_Y) + wget(id, W_H) + 12)
endfn

; drawn with the panel it stands under (draw_window), so what covers the one covers the other
fn notes_under id:i64 x:i64 y:i64 w:i64
  if gget(G_MENU) == 9
    ret
  end
  if notes_below() != id
    ret
  end
  nlc_set(11, 0)
  sty_on(0, 0, OF_MENU)
  notes_list(x, y, w, notes_room(id))
  sty_off()
endfn

; where w across stands at the right, or beside a panel that stands there
fn nl_side w:i64 -> i64
  x = gget(G_W) - DOCKM - w
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if win_visible(i) != 0
        if wget(i, W_MODE) == M_DOCKR
          x = wget(i, W_X) - 12 - w
        end
      end
    end
  end
  ret imax(x, DOCKM)
endfn
; the bell
fn desk_notes
  if gget(G_MENU) != 9
    ret
  end
  W = gget(G_W)
  H = gget(G_H)
  nlc_set(11, 0)
  m = mds_cur()
  if m != 0
    if m == 3
      sty_on(0, 0, OF_MENU)
      notes_list(W - 12 - 476, 72, 476, H - 84 - 72)
      sty_off()
      ret
    end
    nlc_set(11, 1)
    if m == 1
      sty_on(0, 0, OF_MENU)
      notes_list(24, 84, 480, H - 84 - 28)
      sty_off()
    else
      sty_on(0, 0, OF_MENU)
      notes_list(W - 24 - 480, 84, 480, H - 84 - 28)
      sty_off()
    end
    ret
  end
  if tab_on() != 0
    nl_tablet()
    ret
  end
  w = imin(NL_W, W - 2 * DOCKM)
  x = nl_side(w)
  sty_on(0, 0, OF_MENU)
  notes_list(x, bar_foot() + DOCKM, w, dock_head() - bar_foot() - 2 * DOCKM)
  sty_off()
endfn

; the Tablet: the whole screen, the time, and two halves side by side
fn nl_tablet
  was = cw()
  cw_set(0)
  W = gget(G_W)
  H = gget(G_H)
  y0 = bar_foot() + DOCKM
  h = dock_head() - y0 - DOCKM
  x = DOCKM
  w = W - 2 * DOCKM
  desk_panel(x, y0, w, h, 250)
  ux_hit(UX_BLOCK, x, y0, w, h)
  px = W / 10
  pw = W - 2 * px
  ink = th_ink()
  nlc_set(13, 1)
  ty = y0 + 28
  n = clock_str()
  t = static TBC
  s = slice t 0 n
  z = dt(F_TITLE, px, ty, s, ink)
  b = static CLD
  n = bar_day()
  s = slice b 0 n
  dt(F_ROWT, px + z + 24, ty + 52, s, th_muted())
  gap = 32
  cw_ = (pw - gap) / 2
  rx = px + cw_ + gap
  ; the buttons stand at the right
  nlc_set(14, 0)
  p = nlc(4)
  top = ty + 116
  low = y0 + h - 20
  if p != 0
    nl_title(rx, ty + 40, cw_)
    if p == 1
      nl_focus(rx - 8, top, cw_ + 16)
    end
    if p == 2
      nl_one(rx - 8, top, cw_ + 16)
    end
    if p == 3
      nl_every(rx - 8, top, cw_ + 16, low - top)
    end
    nlc_set(13, 1)
  else
    nl_title(rx, ty + 40, cw_)
  end
  ; what needs somebody and happens now at the left; its lines have numbers of their own, so it is drawn first and the messages last
  if p == 0
    nlc_set(14, 0)
    nl_build()
    nl_split(px, rx, top, cw_, low)
    if nl_foot() != 0
      nl_last(rx, low - 40, cw_)
    end
  end
  cw_set(was)
endfn
; one list in two halves: the lines up to the first heading of messages at the left, the rest at the right. Both keep the numbers of their lines
fn nl_split px:i64 rx:i64 top:i64 w:i64 low:i64
  n = nlc(0)
  cut = n
  for i 0 n
    if cut == n
      if nl(i, 0) == 1
        if nl(i, 1) != AT_NT_TITLE
          if nl(i, 1) != AT_NC_NOW
            cut = i
          end
        end
      end
      if nl(i, 0) == 10
        cut = i
      end
    end
  end
  nl_col(px, top, w, low - top, 0, cut)
  if cut == 0
    nl_card(px, top + 16, w, 72)
    icon(131, px + 16, top + 36, 32, PU_GREEN)
    dk(F_BTN, px + 64, top + 31, AT_NC_NEEDNO, th_ink())
    dk(F_SMALL, px + 64, top + 54, AT_NC_NEEDNOH, th_muted())
  end
  nl_col(rx, top, w, low - 48 - top, cut, n)
endfn
fn nl_col x:i64 y:i64 w:i64 room:i64 a:i64 b:i64
  yy = y
  i = a
  if a != 0
    i = clamp(a + nlc(1), a, imax(b - 1, a))
    ; no further than where the rest just fits
    q = b
    h = 0
    while q > a
      h += nl_h(q - 1)
      if h > room
        break
      end
      q -= 1
    end
    i = imin(i, q)
    nlc_set(1, i - a)
  end
  while i < b
    hh = nl_h(i)
    if yy + hh > y + room
      break
    end
    gp = nl(i, 2) >> 16
    k = nl(i, 0)
    if k >= 6
      if k < 10
        nl_card(x, yy + gp, w, hh - gp)
      end
    end
    nl_line(i, x, yy + gp, w, hh - gp)
    yy += hh
    if gp == 0
      yy += 8
    end
    i += 1
  end
endfn

; ---------------------------------------------------------------- presses and keys
; the message of line i goes, or its whole stack
fn nl_clear i:i64
  kind = nl(i, 0)
  arg = nl(i, 1)
  if kind == 9
    arg = arg & 0xffff
    msg_clear_src(msg(arg, 7), nl_part(arg))
    ret
  end
  if kind == 7
    nlc_set(2, 0)
    msg_clear_src(msg(arg, 7), nl_part(arg))
    ret
  end
  if kind == 6
    msg_gone(arg)
  end
  if kind == 8
    msg_gone(arg)
  end
  if kind == 3
    due_drop(arg)
  end
endfn
fn nl_open i:i64
  kind = nl(i, 0)
  arg = nl(i, 1)
  if kind == 2
    np_leave_mode()
    note_open(arg)
  end
  if kind == 3
    np_leave_mode()
    due_open(arg)
  end
  if kind == 4
    if fo_get(FO_WIN) != 0
      np_leave_mode()
      wm_restore(fo_get(FO_WIN))
    end
  end
  if kind == 5
    np_leave_mode()
    if pn_shown(A_HIVE) == 0
      pn_toggle(A_HIVE)
    end
  end
  if kind == 6
    msg_open(arg)
  end
  if kind == 8
    msg_open(arg)
  end
endfn
; 1: done and the list goes, 2: it stays, 0: not one of these
fn nl_press id:i64 -> i64
  i = id - UX_NL
  if i u< 192
    b = i / 64
    i = i % 64
    if i >= nlc(0)
      ret 2
    end
    kind = nl(i, 0)
    arg = nl(i, 1)
    if b == 0
      if kind == 9
        src = msg(arg & 0xffff, 7)
        nlc_set(2, src + 1)
        nlc_set(6, nl_part(arg & 0xffff))
        ret 2
      end
      if kind == 7
        nlc_set(2, 0)
        ret 2
      end
      nl_open(i)
      ret 1
    end
    if kind == 3
      if b == 1
        due_done(arg)
      else
        due_later(arg)
      end
      ret 2
    end
    nl_clear(i)
    ret 2
  end
  r = id - UX_NLS
  if r u< NSRC_N
    nl_page(2, nsrc(r, 0) - 1)
    nlc_set(12, 3)
    ret 2
  end
  i = id - UX_NLP
  if i u< 8
    nfo_let(dv_at(i))
    ret 2
  end
  q = id - UX_NLQ
  if q u>= 40
    ret 0
  end
  if q == 0
    nl_page(1, 0)
  end
  if q == 1
    nl_page(3, 0)
  end
  if q == 2
    p = nlc(12)
    if nlc(4) != 2
      p = 0
    end
    nl_page(p, 0)
    nlc_set(12, 0)
  end
  if q == 3
    nlc_set(3, 1 - nlc(3))
    if nlc(3) == 0
      nlc_set(1, 0)
    end
  end
  if q == 4
    fop_hold()
  end
  if q == 5
    fop_cancel()
  end
  if q == 6
    nlc_set(8, 0)
  end
  if q == 7
    nlc_set(8, 1)
  end
  if q - 10 u< 3
    u = nfo_until()
    nfo_put(q - 10, u)
  end
  if q == 13
    nfo_next()
  end
  if q == 14
    nsrc_opt_set(7, 1 - nsrc_opt(7))
  end
  if q == 15
    np_leave_mode()
    if pn_shown(A_DEV) == 0
      pn_toggle(A_DEV)
    end
    ret 1
  end
  src = nlc(5)
  row = nsrc_row(src)
  if q - 20 u< 3
    np_chosen(src, q - 20)
    if q != 20
      ; what stands as a card now is said
      np_none()
    end
  end
  if q == 23
    nsrc_set(src, 2, 1 - nsrc(row, 2))
  end
  if q == 24
    nsrc_set(src, 3, 1 - nsrc(row, 3))
  end
  if q == 25
    nl_page(3, 0)
  end
  ret 2
endfn
; a press on the list, a card that popped up, or the card over the dock; 0 when it was none of them, 2 when the list stays open
fn notes_click id:i64 -> i64
  if id == UX_FULL
    f = static FULL
    f.u64[0] = 0
    ret 1
  end
  k = id - UX_NOTE
  if k u< NOTE_N
    np_leave_mode()
    note_open(k)
    ret 1
  end
  if id == UX_MYES
    r = agx_approve(1)
    ret 2
  end
  if id == UX_MNO
    r = agx_approve(0)
    ret 2
  end
  if id == UX_MCLR
    msg_clear()
    ret 2
  end
  if id == UX_BLOCK
    ret 2
  end
  if np_press(id) != 0
    ret 1
  end
  ret nl_press(id)
endfn

; 1 when key is a part of the list that stands under Quick settings, or of a card that popped up
fn notes_at key:i64 -> i64
  if key - UX_NP u< NP_N*8
    ret 1
  end
  if notes_below() == 0
    ret 0
  end
  if key == UX_BLOCK
    ret 1
  end
  if key - UX_NL u< 300
    ret 1
  end
  if key - UX_NOTE u< NOTE_N
    ret 1
  end
  if key - UX_MCLR u< 3
    ret 1
  end
  ret 0
endfn

; the right button on a message or a card: how its source may arrive; 1 when it was one
fn nl_right x:i64 y:i64 -> i64
  key = ux_key(x, y)
  src = 0 - 1
  i = key - UX_NL
  if i u< 192
    i = i % 64
    if i < nlc(0)
      kind = nl(i, 0)
      arg = nl(i, 1) & 0xffff
      if kind >= 6
        if kind < 10
          src = msg(arg, 7)
        end
      end
      if kind == 3
        if due_kind(arg) == 1
          src = DUE_APP_REM
        end
      end
      if kind == 5
        src = NS_AGENT + arg
      end
    end
  end
  q = key - UX_NP
  if q u< NP_N*8
    s = q / 8
    if nps(s, 0) == 1
      i = msg_find(nps(s, 1))
      if i >= 0
        src = msg(i, 7)
      end
    end
  end
  if src < 0
    ret 0
  end
  nl_page(0, 0)
  nl_page(2, src)
  if notes_below() == 0
    gset(G_MENU, 9)
  end
  ret 1
endfn
fn nl_wheel n:i64 -> i64
  ok = 0
  if gget(G_MENU) == 9
    ok = 1
  else
    if notes_below() != 0
      k = ux_key(gget(G_MX), gget(G_MY))
      if k != 0
        ok = notes_at(k)
      end
    end
  end
  if ok == 0
    ret 0
  end
  nlc_set(1, imax(nlc(1) - n, 0))
  ret 1
endfn
; Super+N opens the list everywhere
fn nl_toggle
  if gget(G_MENU) == 9
    gset(G_MENU, 0)
    ret
  end
  gset(G_START, 0)
  ov_close()
  nl_page(0, 0)
  gset(G_MENU, 9)
  nl_build()
  nl_step(0)
endfn
; the chosen line goes d further, past the headings
fn nl_step d:i64
  n = nlc(0)
  i = nlc(9) + d
  go = d
  if go == 0
    go = 1
  end
  while i u< n
    if nl_can(nl(i, 0)) != 0
      nlc_set(9, i)
      ; it is brought into sight
      if i < nlc(1) + 1
        nlc_set(1, imax(i - 1, 0))
      end
      if i >= nlc(1) + nlc(7)
        if nlc(7) != 0
          nlc_set(1, i - nlc(7) + 1)
        end
      end
      ret
    end
    i += go
  end
endfn
; a key while the list is open; 1 when it was used
fn nl_key c:i64 mods:i64 -> i64
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  if c == 110
    if mods & 15 == 1
      if mds_open() == 0
        nl_toggle()
        ret 1
      end
    end
  end
  if gget(G_MENU) != 9
    ret 0
  end
  if c == 27
    if nlc(4) != 0
      r = nl_press(UX_NLQ + 2)
    else
      gset(G_MENU, 0)
    end
    ret 1
  end
  m = mds_cur()
  if m == 0
    if c == 202
      nlc_set(1, imax(nlc(1) - 1, 0))
      ret 1
    end
    if c == 203
      nlc_set(1, nlc(1) + 1)
      ret 1
    end
    ret 0
  end
  if c == K_SUPER
    gset(G_MENU, 0)
    ret 1
  end
  if c == 9
    if mods & 8 != 0
      ux_prev()
    else
      ux_next()
    end
    ret 1
  end
  if gget(G_KF) != 0
    if c == 13
      ret ux_enter()
    end
    if c == 10
      ret ux_enter()
    end
  end
  if c == 202
    nl_step(0 - 1)
  end
  if c == 203
    nl_step(1)
  end
  i = nlc(9)
  if nlc(4) == 0
    if i < nlc(0)
      if c == 10
        c = 13
      end
      if c == 13
        if nl_press(UX_NL + i) == 1
          gset(G_MENU, 0)
        end
      end
      if c == K_PADX
        c = 204
      end
      if c == 127
        c = 204
      end
      if c == 120
        c = 204
      end
      if c == 204
        nl_clear(i)
        nl_build()
        if nlc(9) >= nlc(0)
          nl_step(0 - 1)
        end
      end
    end
  end
  ret 1
endfn
