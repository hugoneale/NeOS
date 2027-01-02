; shell/notes.p: the messages behind the bell. "Needs you" is what waits for an answer now; "Earlier" is what finished while the user
; was busy with something else. They show under Quick settings while that panel stands at a side, and alone when the bell is pressed.
; Compact P-Type.
const UX_NOTE 310
const UX_MSG 350
const UX_MCLR 362
const UX_MYES 363
const UX_MNO 364
const UX_FULL 330
; the kept messages, newest first, in memory only: MSG_N rows of 24 words. 0 icon | purpose << 8 | app << 16 (what a press opens),
; 1 when (as G_HM), 2 the words after the name, 3 the second line, 4 5 lengths of the name and of the place, 6 seen;
; the name from byte 64, the place from byte 128
const MSG_N 12
const MSG_R 24
static MSGS 2304
; 0 how many there are, 2 when an agent last did a step (real ms, 0: nothing to say), 3 which agent, 4 the state of pairing,
; 8 to 12 how many steps each agent had done
static MSGC 128

fn msg_count -> i64
  c = static MSGC
  ret c.u64[0]
endfn

; how many nobody has seen yet
fn msg_new -> i64
  m = static MSGS
  n = 0
  q = msg_count()
  for i 0 q
    if m.u64[i * MSG_R + 6] == 0
      n += 1
    end
  end
  ret n
endfn

; one more message: look = icon | purpose << 8 | app << 16; ks = k | k2 << 16: the name and then text k; under it text k2 and the place. The same thing
; again only takes the newer time
fn msg_put look:i64 ks:i64 nm:buf to:buf
  k = ks & 65535
  m = static MSGS
  c = static MSGC
  n = c.u64[0]
  nl = imin(len(nm), 63)
  tl = imin(len(to), 63)
  same = 0
  if n > 0
    if m.u64[0] == look
      if m.u64[2] == k
        if m.u64[4] == nl
          same = 1
          for i 0 nl
            if m[64 + i] != nm[i]
              same = 0
            end
          end
        end
      end
    end
  end
  if same == 0
    n = imin(n + 1, MSG_N)
    c.u64[0] = n
    i = n * MSG_R - 1
    while i >= MSG_R
      m.u64[i] = m.u64[i - MSG_R]
      i -= 1
    end
  end
  m.u64[0] = look
  m.u64[1] = gget(G_HM)
  m.u64[2] = k
  m.u64[3] = ks >> 16
  m.u64[4] = nl
  m.u64[5] = tl
  m.u64[6] = 0
  for i 0 nl
    m[64 + i] = nm[i]
  end
  for i 0 tl
    m[128 + i] = to[i]
  end
endfn

; a file job is over (apps/fileop.p): said when it failed, or took long enough for the user to have turned to something else
static MSNA 64
static MSNB 64
fn msg_files ok:i64
  if ok != 0
    if fo_get(FO_TEND) - fo_get(FO_T0) < 2000
      ret
    end
  end
  kind = fo_get(FO_KIND)
  k = AT_NM_COPY + kind - 1
  k2 = AT_NM_TO
  a = static FOO
  n = fo_get(FO_OLDN)
  t = static MSNB
  tn = vfs_name(fo_get(FO_TO), t)
  if fo_get(FO_TO) == files_path(AT_P_HOME)
    ; the user's own folder has the account's name; everywhere else it is called Home
    tn = atext(AT_FILES_HOME)
    a2 = static ATB
    for i 0 tn
      t[i] = a2[i]
    end
  end
  if kind == FOK_BIN
    k2 = AT_NM_INBIN
    tn = 0
  end
  if kind >= FOK_DEL
    k2 = 0
    tn = 0
  end
  if fo_get(FO_SORT) != 0
    k2 = AT_NM_SORTED
    tn = 0
  end
  if fo_get(FO_ROOTS) > 1
    ; several at once: how many
    n = uw_utoa(a, 0, fo_get(FO_ROOTS))
    a2 = static ATB
    fl = atext(AT_NM_FILES)
    for i 0 fl
      a[n + i] = a2[i]
    end
    n += fl
  end
  if kind == FOK_EMPTY
    n = 0
  end
  if ok == 0
    k = AT_NM_COPYF + kind - 1
    k2 = fo_outcome()
    tn = 0
  end
  nm = slice a 0 n
  to = slice t 0 tn
  g = 1
  if kind == FOK_BIN
    g = 31
  end
  if kind >= FOK_DEL
    g = 31
  end
  msg_put(g | (PU_AMBER << 8) | (A_FILES << 16), k | (k2 << 16), nm, to)
endfn

; a paired device wrote (apps/link.p)
fn msg_device r:i64
  t = static MSNA
  n = dv_name(r, t)
  nm = slice t 0 n
  no = slice t 0 0
  msg_put(46 | (PU_BLUE << 8) | (A_HIVE << 16), AT_NM_WROTE | (AT_NM_INHIVE << 16), nm, no)
endfn

; once a tick: what the agents and the pairing have come to
fn notes_tick
  c = static MSGC
  t = static MSNA
  no = slice t 0 0
  now = mo_real()
  q = agx_count()
  for i 0 q
    d = agx_done(i)
    if d != c.u64[8 + i]
      c.u64[8 + i] = d
      c.u64[2] = now
      c.u64[3] = i
    end
  end
  if pn_shown(A_HIVE) != 0
    ; whoever has the Hive open sees it there
    c.u64[2] = 0
  end
  if c.u64[2] != 0
    if agx_thinking() + agx_pending() != 0
      c.u64[2] = now
    end
    if now - c.u64[2] > 2000
      c.u64[2] = 0
      n = text(T_AG0 + c.u64[3])
      b = static TXT
      nm = slice b 0 n
      msg_put(43 | (PU_VIOLET << 8) | (A_HIVE << 16), AT_NM_DONE | (AT_NM_INHIVE << 16), nm, no)
    end
  end
  st = dv_state()
  if st != c.u64[4]
    c.u64[4] = st
    if st == DV_PAIRED
      if pn_shown(A_DEV) == 0
        msg_put(46 | (PU_BLUE << 8) | (A_DEV << 16), AT_NM_PAIR | (AT_NM_PAIRS << 16), no, no)
      end
    end
  end
endfn

; what needs the person now, in the order in which it is urgent: 0 when there is no i-th thing. Nothing of this is stored: a line
; goes when its cause is gone. Kind 8 is a reminder, an alarm or a timer that is due while its app is closed (shell/due.p): its
; words are shown on the desktop alone, never before somebody is signed in. Kind 9 is a screenshot that was just saved, or could
; not be (shell/shot.p)
const NOTE_N 10
fn note_kind k:i64 -> i64
  if k == 8
    if gget(G_STAGE) == ST_DESK
      if due_count() != 0
        ret 1
      end
    end
    ret 0
  end
  if k == 0
    if agx_pending() != 0
      ret 1
    end
    if bridge_state() == 1
      ret 1
    end
  end
  if k == 1
    if dv_state() == DV_COMPARE
      ret 1
    end
  end
  if k == 2
    if dv_offer() != 0
      ret 1
    end
  end
  ; something did not get onto the drive (SYS_SAVE, shell/persist.p): because it is full (3), or for another reason (4)
  sv = sys_get(SYS_SAVE)
  if k == 3
    if sv & 4 != 0
      ret 1
    end
  end
  if k == 4
    if sv != 0
      if sv & 4 == 0
        ret 1
      end
    end
  end
  ; a start that was asked to put the files back from the snapshot says what came of it, until the note is clicked
  if k == 7
    if sys_get(SYS_SNAPBACK) != 0
      ret 1
    end
  end
  if sys_get(SYS_OK) != 0
    if k == 5
      ; said already, and more to the point, by "The drive is full"
      if sv & 4 == 0
        if sys_get(SYS_DISK) > 0
          if sys_get(SYS_DISKFREE) * 20 < sys_get(SYS_DISK)
            ret 1
          end
        end
      end
    end
    if k == 6
      if sys_get(SYS_RAMUSED) * 10 > sys_get(SYS_RAM) * 9
        ret 1
      end
    end
  end
  ; a screenshot was just saved, or could not be (shell/shot.p)
  if k == 9
    if shot_note() != 0
      ret 1
    end
  end
  ret 0
endfn
fn note_count -> i64
  n = 0
  for k 0 NOTE_N
    n += note_kind(k)
  end
  ret n
endfn
; the lines under a note's first: what it means for the person and what to do. 0 when the first line says it all
fn note_more k:i64 -> i64
  if k == 3
    ret 2
  end
  if k == 4
    ret 1
  end
  if k == 8
    ret 1
  end
  if k == 7
    ret 1
  end
  ret 0
endfn
fn note_h k:i64 -> i64
  if k == 0
    ; the question itself, with its two answers (hive_ask in apps/panels.p)
    ret 134
  end
  ret 48 + note_more(k) * 18
endfn
fn note_open k:i64
  gset(G_MENU, 0)
  if k == 8
    due_open()
    ret
  end
  if k == 9
    shot_show()
    ret
  end
  if k == 3
    ; where the drive's room is, and what takes it
    id = wm_find(A_DISK)
    if id == 0
      id = wm_open(A_DISK)
    else
      wm_restore(id)
    end
    ret
  end
  if k == 7
    sys_set(SYS_SNAPBACK, 0)
    ret
  end
  if k == 0
    if agx_pending() == 0
      ; a message for the online AI service waits for Allow: it is read in the Task Manager, which turns to it by itself
      id = wm_find(A_TASK)
      if id == 0
        id = wm_open(A_TASK)
      else
        wm_restore(id)
      end
      ret
    end
  end
  a = A_RES
  if k == 0
    a = A_HIVE
  end
  if k == 1
    a = A_DEV
  end
  if k == 2
    a = A_DEV
  end
  if pn_shown(a) == 0
    pn_toggle(a)
  end
endfn
static DUE_T 96

; ---------------------------------------------------------------- the list
const NOTE_ROW 56
fn notes_need_h -> i64
  h = 0
  for k 0 NOTE_N
    if note_kind(k) != 0
      h += note_h(k) + 8
    end
  end
  ret h
endfn

; how tall the list is with everything in it
fn notes_h -> i64
  h = notes_need_h()
  if h != 0
    h += 36
  end
  n = msg_count()
  if n != 0
    h += 40 + n * NOTE_ROW
  end
  if h == 0
    h = 78
  end
  ret h + 20
endfn

fn note_draw k:i64 x:i64 y:i64 w:i64
  if k == 0
    r = hive_ask(x, y, w, (UX_MNO << 16) | UX_MYES)
    ret
  end
  hu = PU_BLUE
  if k > 2
    hu = PU_ROSE
  end
  if k > 4
    hu = PU_AMBER
  end
  if k == 7
    hu = PU_BLUE
  end
  ch = note_h(k)
  pn_card(x, y, w, ch, hu)
  if k == 8
    ; the reminder's own words, then whose it is and how many more wait
    db = static DUE_T
    dn = due_first(db)
    ds = slice db 0 dn
    dtf(F_SMALL, x + 14, y + 15, ds, fit(w - 40, th_ink()))
    da = dk(F_SMALL, x + 14, y + 33, AT_DUE_R + due_first_kind() - 1, th_muted())
    if due_count() > 1
      da += dk(F_SMALL, x + 14 + da, y + 33, AT_DUE_MORE, th_muted())
      dnum(F_SMALL, x + 14 + da, y + 33, due_count() - 1, th_muted())
    end
  else
    t = AT_NT_0 + k
    if k == 7
      if sys_get(SYS_SNAPBACK) < 0
        t = AT_NT_7N
      end
      dk(F_SMALL, x + 14, y + 33, AT_NT_7H, th_muted())
    end
    if k == 9
      t = shot_text()
    end
    dk(F_SMALL, x + 14, y + 15, t, th_ink())
  end
  if k == 3
    t = AT_NT_3F
    if sys_get(SYS_SAVE) & 2 != 0
      t = AT_NT_3S
    end
    dk(F_SMALL, x + 14, y + 33, t, th_muted())
    t = AT_NT_3H
    if sys_get(SYS_SAVEHELD) != 0
      t = AT_NT_3P
    end
    dk(F_SMALL, x + 14, y + 51, t, th_muted())
  end
  if k == 4
    dk(F_SMALL, x + 14, y + 33, AT_NT_4H, th_muted())
  end
  ux_hit(UX_NOTE + k, x, y, w, ch)
  cur_area(x, y, w, ch, CU_HAND)
endfn

fn msg_draw i:i64 x:i64 y:i64 w:i64
  m = static MSGS
  o = i * MSG_R
  p = o * 8
  look = m.u64[o]
  icon(look & 255, x + 6, y + 13, 30, (look >> 8) & 255)
  tb = static TBC
  n = hm_str(m.u64[o + 1])
  s = slice tb 0 n
  tw = dtw(F_SMALL, s)
  dt(F_SMALL, x + w - tw - 6, y + 9, s, th_muted())
  if pm_now() != 0
    dk(F_BODY, x + 50, y + 7, AT_PM_MSG, th_ink())
    dk(F_SMALL, x + 50, y + 30, AT_PM_MSGH, th_muted())
    ux_hit(UX_MSG + i, x, y, w, NOTE_ROW)
    cur_area(x, y, w, NOTE_ROW, CU_HAND)
    m.u64[o + 6] = 1
    ret
  end
  pb_new()
  q = m.u64[o + 4]
  for j 0 q
    pb_c(m[p + 64 + j])
  end
  pb_k(m.u64[o + 2])
  r = pb_at(F_BODY, x + 50, y + 7, fit(w - 66 - tw, th_ink()))
  if m.u64[o + 3] != 0
    pb_new()
    pb_k(m.u64[o + 3])
    q = m.u64[o + 5]
    for j 0 q
      pb_c(m[p + 128 + j])
    end
    r = pb_at(F_SMALL, x + 50, y + 30, fit(w - 60, th_muted()))
  end
  ux_hit(UX_MSG + i, x, y, w, NOTE_ROW)
  cur_area(x, y, w, NOTE_ROW, CU_HAND)
  m.u64[o + 6] = 1
endfn

; the list at x, y, w wide and at most room high. The earlier ones that do not fit are left out, the oldest first
fn notes_list x:i64 y:i64 w:i64 room:i64
  pmw = pm_cover(pm_kind(PK_MSG))
  notes_paint(x, y, w, room)
  pmw = pm_cover(pmw)
endfn
fn notes_paint x:i64 y:i64 w:i64 room:i64
  h = notes_h()
  while h > room
    h -= NOTE_ROW
  end
  desk_panel(x, y, w, h, 240)
  ux_hit(UX_BLOCK, x, y, w, h)
  was = cw()
  cw_set(0)
  ix = x + 20
  iw = w - 40
  yy = y + 14
  low = y + h - 6
  need = note_count()
  n = msg_count()
  if need != 0
    dk(F_BTN, ix, yy, AT_NT_TITLE, th_ink())
    dnum(F_SMALL, ix + iw - 10, yy + 1, need, th_muted())
    yy += 32
    for k 0 NOTE_N
      if note_kind(k) != 0
        if yy + note_h(k) <= low
          note_draw(k, ix, yy, iw)
        end
        yy += note_h(k) + 8
      end
    end
    yy += 4
  end
  if n != 0
    if yy + 36 + NOTE_ROW <= low
      dk(F_BTN, ix, yy + 2, AT_NM_EARLY, th_ink())
      cwd = dkw(F_SMALL, AT_NM_CLEAR) + 24
      dkc(F_SMALL, ix + iw - cwd + 12, cwd, yy + 3, AT_NM_CLEAR, th_muted())
      ux_hit(UX_MCLR, ix + iw - cwd + 12, yy - 4, cwd, 32)
      cur_area(ix + iw - cwd + 12, yy - 4, cwd, 32, CU_HAND)
      yy += 32
      for i 0 n
        if yy + NOTE_ROW <= low
          msg_draw(i, ix - 6, yy, iw + 12)
        end
        yy += NOTE_ROW
      end
    end
  end
  if need + n == 0
    dk(F_BTN, ix, yy, AT_NM_NONE, th_ink())
    dk(F_SMALL, ix, yy + 28, AT_NT_NONE, th_muted())
  end
  cw_set(was)
endfn

; the window of Quick settings when it stands at a side with room for a list under it, else 0
fn notes_below -> i64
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
  if notes_room(id) < imin(notes_h(), 180)
    ret 0
  end
  ret id
endfn
fn notes_room id:i64 -> i64
  ret wa_y() + wa_h() - DOCKM - (wget(id, W_Y) + wget(id, W_H) + 12)
endfn

; drawn with the panel it stands under (draw_window), so what covers the one covers the other
fn notes_under id:i64 x:i64 y:i64 w:i64
  if notes_below() != id
    ret
  end
  if gget(G_MENU) == 9
    ret
  end
  notes_list(x, y, w, notes_room(id))
endfn

; the bell: at the right, or beside a panel that stands there
; ---------------------------------------------------------------- no more windows fit
; app a was asked for and all WMAXW - 1 places are taken: said at once above the dock for six seconds, and kept behind the bell.
; FULL: 0 when it was said (real ms, 0 not showing), 1 the app. The window that shows a copy opens by itself and says nothing
static FULL 16
fn full_say a:i64
  if a == A_MOVE
    ret
  end
  f = static FULL
  f.u64[0] = imax(mo_real(), 1)
  f.u64[1] = a
  t = static MSNA
  n = imin(app_name(a, t), 63)
  nm = slice t 0 n
  no = slice t 0 0
  msg_put(48 | (PU_AMBER << 8) | (a << 16), AT_NM_FULL | (AT_NM_FULLH << 16), nm, no)
endfn
fn full_draw
  f = static FULL
  if f.u64[0] == 0
    ret
  end
  if mo_real() - f.u64[0] > 6000
    f.u64[0] = 0
    ret
  end
  t = static MSNA
  n = imin(app_name(f.u64[1], t), 63)
  w = imin(460, gget(G_W) - 24)
  x = (gget(G_W) - w) / 2
  y = toph() + wa_h() - 80
  desk_panel(x, y, w, 68, 240)
  pb_new()
  for i 0 n
    pb_c(t[i])
  end
  pb_k(AT_NM_FULL)
  r = pb_at(F_BODY, x + 20, y + 11, fit(w - 40, th_ink()))
  dk(F_SMALL, x + 20, y + 38, AT_NM_FULLH, fit(w - 40, th_muted()))
  ux_hit(UX_FULL, x, y, w, 68)
endfn

fn desk_notes
  if gget(G_MENU) != 9
    ret
  end
  W = gget(G_W)
  w = imin(440, W - 2 * DOCKM)
  x = W - DOCKM - w
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if win_visible(i) != 0
        if wget(i, W_MODE) == M_DOCKR
          x = wget(i, W_X) - 12 - w
        end
      end
    end
  end
  notes_list(imax(x, DOCKM), bar_foot() + DOCKM, w, dock_head() - bar_foot() - 2 * DOCKM)
endfn

; a press on the list; 1 when it was one
fn notes_click id:i64 -> i64
  if id == UX_FULL
    f = static FULL
    f.u64[0] = 0
    ret 1
  end
  k = id - UX_NOTE
  if k >= 0
    if k < NOTE_N
      note_open(k)
      ret 1
    end
  end
  if id == UX_MYES
    r = agx_approve(1)
    ret 1
  end
  if id == UX_MNO
    r = agx_approve(0)
    ret 1
  end
  if id == UX_MCLR
    c = static MSGC
    c.u64[0] = 0
    ret 1
  end
  k = id - UX_MSG
  if k >= 0
    if k < msg_count()
      m = static MSGS
      gset(G_MENU, 0)
      launch(m.u64[k * MSG_R] >> 16)
      ret 1
    end
  end
  if id == UX_BLOCK
    ret 1
  end
  ret 0
endfn

; 1 when key is a part of the list that stands under Quick settings
fn notes_at key:i64 -> i64
  if notes_below() == 0
    ret 0
  end
  if key == UX_BLOCK
    ret 1
  end
  if key >= UX_NOTE
    if key < UX_NOTE + NOTE_N
      ret 1
    end
  end
  if key >= UX_MSG
    if key <= UX_MNO
      ret 1
    end
  end
  ret 0
endfn
