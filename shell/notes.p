; shell/notes.p: what the Notification Centre holds. "Needs you" is what waits for an answer now and is worked out each time (note_kind);
; everything else is a message that has arrived (MSGS), kept until it is cleared, over a restart too (shell/notekeep.p). Who sends one is its
; source: an app, or one of the agents; for each source the person chooses whether it pops up (NSRC). The list is shell/notelist.p, the
; cards that pop up and Focus are shell/notepop.p.
; A source of 1000 and more is kept free for websites, which will bring a name of their own: their words are shown and can do nothing.
; Compact P-Type.
const UX_NOTE 310
const UX_MCLR 362
const UX_MYES 363
const UX_MNO 364
const UX_FULL 330
; the kept messages, newest first: MSG_N rows of 40 words. 0 icon | purpose << 8 | app << 16 (what a press opens), 1 when (as G_HM), 2 the
; day (as G_DAY), 3 its number, 4 5 how long its two lines are, 6 seen, 7 its source, 8 flags (NMF_), 9 the project that was open, 10 how
; long the name of its file is; the first line from byte 80 (96), the second from byte 176 (80), the file's name from byte 256 (64)
const MSG_N 48
const MSG_R 40
const NM_TCAP 96
const NM_LCAP 80
const NM_FCAP 64
static MSGS 15360
const NMF_HELD 1        ; it came while Focus held it back
const NMF_QUIET 2       ; it is said elsewhere already: no card
const NMF_PERSON 4      ; from somebody who comes through Focus
; 0 how many there are, 1 the number of the last one, 2 when an agent last did a step (real ms, 0: nothing to say), 3 which agent, 4 the state of
; pairing, 5 something is to be saved, 6 not before this tick, 7 the sources are there, 8 to 12 how many steps each agent had done,
; 13 flags of the next message, 14 its source + 1
static MSGC 128
; the sources: NSRC_N rows of 4 words: 0 source + 1, 1 how it arrives (0 pops up, 1 in the list alone, 2 not at all), 2 without a sound,
; 3 its words may stand on the sign-in screen
const NSRC_N 32
static NSRC 1024
const NS_AGENT 300      ; + the agent
const NS_SYS 400        ; NeOS itself
const NS_SHOT 401       ; screenshots
; the two lines of the next message
static NMT 96
static NML 80
static NMX 64

; what the person chose for all of them, in a cell of the settings (S_NOTIF): bit 1 no sounds, bit 2 on the sign-in screen, 3 and 4 how long a
; card stays, bit 7 films and games do not turn Focus on
fn nsrc_opt k:i64 -> i64
  ret (ss_get(S_NOTIF) >> k) & 1
endfn
fn nsrc_opt_set k:i64 v:i64
  ss_put(S_NOTIF, (ss_get(S_NOTIF) & ~(1 << k)) | (v << k))
endfn

fn msgc k:i64 -> i64
  c = static MSGC
  ret c.u64[k]
endfn
fn msgc_set k:i64 v:i64
  c = static MSGC
  c.u64[k] = v
endfn
fn msg i:i64 k:i64 -> i64
  m = static MSGS
  ret m.u64[i * MSG_R + k]
endfn
fn msg_count -> i64
  ret msgc(0)
endfn
; something changed that is kept on the drive
fn msg_dirty
  msgc_set(5, 1)
endfn

; how many nobody has seen yet
fn msg_new -> i64
  n = 0
  q = msg_count()
  for i 0 q
    if msg(i, 6) == 0
      n += 1
    end
  end
  ret n
endfn

; ---------------------------------------------------------------- the sources
fn nsrc_row src:i64 -> i64
  t = static NSRC
  for r 0 NSRC_N
    if t.u64[r * 4] == src + 1
      ret r
    end
  end
  ret 0 - 1
endfn
fn nsrc r:i64 k:i64 -> i64
  if r < 0
    ret 0
  end
  t = static NSRC
  ret t.u64[r * 4 + k]
endfn
; the row of a source, made when it is not there; -1 when all are taken
fn nsrc_add src:i64 -> i64
  r = nsrc_row(src)
  if r >= 0
    ret r
  end
  t = static NSRC
  for q 0 NSRC_N
    if t.u64[q * 4] == 0
      t.u64[q * 4] = src + 1
      for k 1 4
        t.u64[q * 4 + k] = 0
      end
      ret q
    end
  end
  ret 0 - 1
endfn
fn nsrc_set src:i64 k:i64 v:i64
  r = nsrc_add(src)
  if r < 0
    ret
  end
  t = static NSRC
  t.u64[r * 4 + k] = v
  msg_dirty()
endfn
; what NeOS brings that can send one is there from the start, so that it can be chosen before the first message
fn nsrc_start
  if msgc(7) != 0
    ret
  end
  msgc_set(7, 1)
  r = nsrc_add(A_FILES)
  r = nsrc_add(NS_SHOT)
  r = nsrc_add(DUE_APP_REM)
  for i 0 5
    r = nsrc_add(NS_AGENT + i)
  end
  r = nsrc_add(A_DEV)
  r = nsrc_add(NS_SYS)
endfn
fn nsrc_agent src:i64 -> i64
  i = src - NS_AGENT
  if i u< 5
    ret i
  end
  ret 0 - 1
endfn
; a source's name into dst; its length
fn nsrc_name src:i64 dst:buf -> i64
  i = nsrc_agent(src)
  if i >= 0
    b = static TXT
    n = imin(text(T_AG0 + i), 40)
    for k 0 n
      dst[k] = b[k]
    end
    ret n
  end
  k = 0
  if src == NS_SYS
    k = AT_NC_SYS
  end
  if src == NS_SHOT
    k = AT_NC_SHOTS
  end
  if k != 0
    a = static ATB
    n = atext(k)
    for j 0 n
      dst[j] = a[j]
    end
    ret n
  end
  ret app_name(src, dst)
endfn
fn nsrc_look src:i64 -> i64
  if src == NS_SYS
    ret 48 | (PU_AMBER << 8)
  end
  if src == NS_SHOT
    ret app_glyph(A_IMG) | (app_purpose(A_IMG) << 8)
  end
  if nsrc_agent(src) >= 0
    ret 43 | (PU_VIOLET << 8)
  end
  ret app_glyph(src) | (app_purpose(src) << 8)
endfn
; the picture of a source, 36 across: an agent shows its face
fn nsrc_icon src:i64 look:i64 x:i64 y:i64
  i = nsrc_agent(src)
  if i >= 0
    agent_sprite(i, imax(agent_mood(i), 1), x - 6, y - 6)
    ret
  end
  icon(look & 255, x - 3, y - 3, 42, (look >> 8) & 255)
endfn

; ---------------------------------------------------------------- one more message
fn nm_same i:i64 tl:i64 ll:i64 -> i64
  if msg(i, 4) != tl
    ret 0
  end
  if msg(i, 5) != ll
    ret 0
  end
  m = static MSGS
  t = static NMT
  l = static NML
  p = i * MSG_R * 8
  for j 0 tl
    if m[p + 80 + j] != t[j]
      ret 0
    end
  end
  for j 0 ll
    if m[p + 176 + j] != l[j]
      ret 0
    end
  end
  ret 1
endfn
fn msg_gone i:i64
  n = msg_count()
  if i u>= n
    ret
  end
  m = static MSGS
  e = (n - 1) * MSG_R
  a = i * MSG_R
  for j a e
    m.u64[j] = m.u64[j + MSG_R]
  end
  msgc_set(0, n - 1)
  msg_dirty()
endfn
; message with number no, or -1
fn msg_find no:i64 -> i64
  n = msg_count()
  for i 0 n
    if msg(i, 3) == no
      ret i
    end
  end
  ret 0 - 1
endfn
; the lines in NMT and NML (and a file's name in NMX) become the newest message of source src. The same words from the same source as the newest
; one only take the newer time. lens = first line | second << 16 | file << 32. Returns its number, 0 when the source is switched off
fn msg_add look:i64 src:i64 lens:i64 -> i64
  nsrc_start()
  flags = msgc(13)
  msgc_set(13, 0)
  r = nsrc_add(src)
  if nsrc(r, 1) == 2
    ret 0
  end
  tl = imin(lens & 0xffff, NM_TCAP)
  ll = imin((lens >> 16) & 0xffff, NM_LCAP)
  fl = imin(lens >> 32, NM_FCAP)
  m = static MSGS
  n = msg_count()
  same = 0
  if n > 0
    if msg(0, 7) == src
      same = nm_same(0, tl, ll)
    end
  end
  if same == 0
    n = imin(n + 1, MSG_N)
    msgc_set(0, n)
    i = n * MSG_R - 1
    while i >= MSG_R
      m.u64[i] = m.u64[i - MSG_R]
      i -= 1
    end
  end
  no = msgc(1) + 1
  msgc_set(1, no)
  m.u64[0] = look
  m.u64[1] = gget(G_HM)
  m.u64[2] = gget(G_DAY)
  m.u64[3] = no
  m.u64[4] = tl
  m.u64[5] = ll
  m.u64[6] = 0
  m.u64[7] = src
  m.u64[8] = flags
  m.u64[9] = np_project()
  m.u64[10] = fl
  t = static NMT
  for i 0 tl
    m[80 + i] = t[i]
  end
  l = static NML
  for i 0 ll
    m[176 + i] = l[i]
  end
  f = static NMX
  for i 0 fl
    m[256 + i] = f[i]
  end
  msg_dirty()
  np_arrived(no)
  ret no
endfn
; text k behind the n letters that stand in NMT (b 0) or NML (b 1); how many there are then
fn nm_say b:i64 n:i64 k:i64 -> i64
  a = static ATB
  m = atext(k)
  t = static NMT
  l = static NML
  for i 0 m
    if b == 0
      if n < NM_TCAP
        t[n] = a[i]
        n += 1
      end
    else
      if n < NM_LCAP
        l[n] = a[i]
        n += 1
      end
    end
  end
  ret n
endfn
; the next message is from source src and not from the app that it opens
fn msg_from src:i64
  msgc_set(14, src + 1)
endfn
; the usual kind: look = icon | purpose << 8 | app << 16; ks = k | k2 << 16: the name and then text k; under it text k2 and the place
fn msg_put look:i64 ks:i64 nm:buf to:buf
  src = look >> 16
  if msgc(14) != 0
    src = msgc(14) - 1
  end
  msgc_set(14, 0)
  t = static NMT
  n = imin(len(nm), NM_TCAP)
  for i 0 n
    t[i] = nm[i]
  end
  n = nm_say(0, n, ks & 65535)
  l = static NML
  q = 0
  if ks >> 16 != 0
    q = nm_say(1, 0, ks >> 16)
  end
  e = len(to)
  for i 0 e
    if q < NM_LCAP
      l[q] = to[i]
      q += 1
    end
  end
  r = msg_add(look, src, n | (q << 16))
endfn
; a screenshot was kept as file name, or (k 2) could not be (shell/shot.p)
fn msg_shot k:i64 name:buf
  f = static NMX
  n = imin(len(name), NM_FCAP)
  if k != 1
    n = 0
  end
  for i 0 n
    f[i] = name[i]
  end
  t = nm_say(0, 0, AT_NT_SHOT + k - 1)
  q = 0
  if k == 1
    ; which one it is, so that several stand one under the other
    l = static NML
    q = n
    for i 0 n
      l[i] = name[i]
    end
  end
  r = msg_add(app_glyph(A_IMG) | (app_purpose(A_IMG) << 8) | (A_IMG << 16), NS_SHOT, t | (q << 16) | (n << 32))
endfn
; message i was pressed: what it is about opens, and it has done its work
fn msg_open i:i64
  if i u>= msg_count()
    ret
  end
  m = static MSGS
  app = (msg(i, 0) >> 16) & 0xffff
  n = msg(i, 10)
  f = 0
  if n != 0
    if msg(i, 7) == NS_SHOT
      dir = shot_dir()
      at = i * MSG_R * 8 + 256
      s = slice m at n
      f = vfs_find(dir, s)
    end
  end
  msg_gone(i)
  np_leave_mode()
  if f != 0
    app_open_file(app, f)
    ret
  end
  r = launch(app)
endfn
; all of a source's messages go, those of day part `part` alone (shell/notelist.p)
fn msg_clear_src src:i64 part:i64
  i = msg_count()
  while i > 0
    i -= 1
    if msg(i, 7) == src
      if nl_part(i) == part
        msg_gone(i)
      end
    end
  end
endfn
fn msg_clear
  msgc_set(0, 0)
  msg_dirty()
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
  msg_from(A_DEV)
  if nfo_lets(r) != 0
    msgc_set(13, NMF_PERSON)
  end
  msg_put(46 | (PU_BLUE << 8) | (A_HIVE << 16), AT_NM_WROTE | (AT_NM_INHIVE << 16), nm, no)
endfn

; once a tick: what the agents and the pairing have come to
fn notes_tick
  nsrc_start()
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
      msg_from(NS_AGENT + c.u64[3])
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
  np_tick()
endfn

; what needs the person now, in the order in which it is urgent: 0 when there is no i-th thing. Nothing of this is stored: a line
; goes when its cause is gone. Kind 8 is a reminder, an alarm or a timer that is due while its app is closed (shell/due.p): its
; words are shown on the desktop alone, never before somebody is signed in
const NOTE_N 9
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
  ret 0
endfn
fn note_count -> i64
  n = 0
  for k 0 NOTE_N
    n += note_kind(k)
  end
  ret n
endfn
fn note_open k:i64
  gset(G_MENU, 0)
  if k == 8
    due_open(0)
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
  ; the card above the dock says it already
  msgc_set(13, NMF_QUIET)
  msg_from(NS_SYS)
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


; ---------------------------------------------------------------- as it is kept on the drive (shell/notekeep.p)
; a mark, how many messages, the number of the last one, the people let through (9 words), the sources, the reminders put off, then the messages
static NKB 17280
const NK_MARK 0x31594649544f4e   ; "NOTIFY1"
const NK_HEAD 1888               ; 12 words, NSRC, DUE_L
fn nk_pack -> i64
  b = static NKB
  p = static NFOP
  s = static NSRC
  l = static DUE_L
  m = static MSGS
  n = msg_count()
  b.u64[0] = NK_MARK
  b.u64[1] = n
  b.u64[2] = msgc(1)
  for i 0 9
    b.u64[3 + i] = p.u64[i]
  end
  for i 0 128
    b.u64[12 + i] = s.u64[i]
  end
  for i 0 96
    b.u64[140 + i] = l.u64[i]
  end
  e = n * MSG_R
  for i 0 e
    b.u64[236 + i] = m.u64[i]
  end
  ret NK_HEAD + e * 8
endfn
; n bytes in NKB become the messages again; 0 when they are not what nk_pack writes, and then nothing has changed
fn nk_unpack n:i64 -> i64
  b = static NKB
  if n < NK_HEAD
    ret 0
  end
  if b.u64[0] != NK_MARK
    ret 0
  end
  q = b.u64[1]
  if q u> MSG_N
    ret 0
  end
  if n != NK_HEAD + q * MSG_R * 8
    ret 0
  end
  m = static MSGS
  e = q * MSG_R
  for i 0 e
    m.u64[i] = b.u64[236 + i]
  end
  for i 0 q
    ; lengths are never believed
    o = i * MSG_R
    m.u64[o + 4] = clamp(m.u64[o + 4], 0, NM_TCAP)
    m.u64[o + 5] = clamp(m.u64[o + 5], 0, NM_LCAP)
    m.u64[o + 10] = clamp(m.u64[o + 10], 0, NM_FCAP)
    m.u64[o] = m.u64[o] & 0xffffffff
  end
  p = static NFOP
  for i 0 9
    p.u64[i] = b.u64[3 + i]
  end
  p.u64[0] = clamp(p.u64[0], 0, 8)
  s = static NSRC
  for i 0 128
    s.u64[i] = b.u64[12 + i]
  end
  for i 0 NSRC_N
    s.u64[i * 4 + 1] = clamp(s.u64[i * 4 + 1], 0, 2)
    s.u64[i * 4 + 2] = s.u64[i * 4 + 2] & 1
    s.u64[i * 4 + 3] = s.u64[i * 4 + 3] & 1
  end
  l = static DUE_L
  for i 0 96
    l.u64[i] = b.u64[140 + i]
  end
  msgc_set(0, q)
  msgc_set(1, b.u64[2])
  msgc_set(7, 0)
  ret 1
endfn
; nothing is left of it in memory: another person signs in, or a test
fn nk_forget
  m = static MSGS
  e = MSG_N * MSG_R
  for i 0 e
    m.u64[i] = 0
  end
  s = static NSRC
  for i 0 128
    s.u64[i] = 0
  end
  l = static DUE_L
  for i 0 96
    l.u64[i] = 0
  end
  p = static NFOP
  p.u64[0] = 0
  msgc_set(0, 0)
  msgc_set(7, 0)
endfn
