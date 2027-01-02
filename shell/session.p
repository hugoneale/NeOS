; shell/session.p (compact P-Type): what comes back after something was closed (docs/TABS.md, "What comes back"). The desktop keeps, of every
; window, where it stood, its tabs with their order, groups and pins, and what was in each of them as bytes that only its app can read.
;   - while a window is used, its app is asked now and then for what is in the tab that changed (ts_send 10, apps/tabs.p), so that a
;     machine that goes off without a word loses a few seconds at most
;   - a window that closes leaves its record behind: the app opened again takes it. At the next start the windows that were open come back
;   - a tab that comes back sleeps until it is shown: only then does its app get what was in it
; shell/sesskeep.p puts all of it on the sealed drive and reads it back (the whole system only). Everything here is pure.
; S_PERSIST, the person's choice: 0 always, 1 only after a restart, 2 never
const SEP_ALL 0
const SEP_START 1
const SEP_OFF 2
; what was in the tabs: pieces that never change once they are here, one behind the other. 640 of 4 words: 0 bytes (0 none), 1 where,
; 2 what they add up to, 3 1: it is on the drive
const SEB_N 640
static SEB 20480
const SE_POOL 6291456
static SEP 6291456
; while pieces are looked for: which are wanted
static SEK 640
; per window and slot 4 words: 0 the piece that has what is in it, + 1; 1 when it was last touched, 2 when first since it was kept (mo_real + 1, 0:
; nothing new); 3 1: it sleeps, its app has not got it yet
static SEL 16384
; per window 4 words: 0 1 it waits to close until its tabs are kept, 2 it may close; 1 until when it waits; 2 1: it has just taken what an earlier one
; left; 3 1: its program stopped, and what came back may be why
static SEW 512
; records of windows: 32 of 1440 words: 0 free 0, open 1, closed 2, 3 to come back after the start; 1 the app; 2 the window; 3 to 6 its place;
; 7 its mode, 8 minimised, 9 how far in front, 10 its desktop; 11 when it closed; 12 how many tabs; 13 the place of the one in front; from 32 the
; eight groups as in TSG; from 160 per tab 40 words: 0 its piece + 1, from 8 its record as in TST
const SER_N 32
const SER_W 1440
static SER 368640
; 0 a count of closings; 1 a record that is asked for, + 1; 2 1: several tabs close as one; 3 the sum of what was kept last; 4 1: something
; changed that the drive has not; 5 1: windows wait to come back; 6 when the next of them may open; 7 what S_PERSIST was; 8 when the
; windows were looked at last; 9 1: all of it is to be kept now, the machine goes off; 10 see se_again; 11 the number of what is closed in one go
; 12 1: an app opens to show a file; 13 1: the drive takes all this (shell/sesskeep.p), 0: there is none, or it is full
static SEV 128

fn sev k:i64 -> i64
  t = static SEV
  ret t.u64[k]
endfn
fn sev_set k:i64 v:i64
  t = static SEV
  t.u64[k] = v
endfn
fn sel w:i64 s:i64 k:i64 -> i64
  t = static SEL
  ret t.u64[(w * 32 + s) * 4 + k]
endfn
fn sel_set w:i64 s:i64 k:i64 v:i64
  t = static SEL
  t.u64[(w * 32 + s) * 4 + k] = v
endfn
fn sew w:i64 k:i64 -> i64
  t = static SEW
  ret t.u64[w * 4 + k]
endfn
fn sew_set w:i64 k:i64 v:i64
  t = static SEW
  t.u64[w * 4 + k] = v
endfn
fn ser r:i64 k:i64 -> i64
  t = static SER
  ret t.u64[r * SER_W + k]
endfn
fn ser_set r:i64 k:i64 v:i64
  t = static SER
  t.u64[r * SER_W + k] = v
endfn
fn seb i:i64 k:i64 -> i64
  t = static SEB
  ret t.u64[i * 4 + k]
endfn
fn seb_set i:i64 k:i64 v:i64
  t = static SEB
  t.u64[i * 4 + k] = v
endfn
fn se_mode -> i64
  m = ss_get(S_PERSIST)
  if m u> SEP_OFF
    ret SEP_ALL
  end
  ret m
endfn
; the windows of app a come back after a restart: 0 no, 1 yes. Not the panels, the shells of the modes, games, Getting Started, a file job
; that is over, and a stranger's program, which is never started by itself
fn se_app a:i64 -> i64
  if a < 1
    ret 0
  end
  if a == A_MOVE
    ret 0
  end
  if a == A_BOX
    ret 0
  end
  if a == A_CHECK
    ret 0
  end
  if app_has(a) == 0
    ret 0
  end
  if pn_is(a) != 0
    ret 0
  end
  if mds_of(a) != 0
    ret 0
  end
  ; Music and Video are in the games' group, and say what they keep
  if app_group(a) == 4
    ret se_keeps(a)
  end
  ret 1
endfn

; ---------------------------------------------------------------- the pieces
; those that nothing speaks of any more go. One that is on the drive keeps its number until its file is gone (shell/sesskeep.p)
fn se_sweep
  m = static SEK
  for i 0 SEB_N
    m[i] = 0
  end
  for w 1 WMAXW
    for s 0 TSN
      k = sel(w, s, 0)
      if k != 0
        m[k - 1] = 1
      end
    end
  end
  for r 0 SER_N
    if ser(r, 0) >= 2
      n = ser(r, 12)
      for p 0 n
        k = ser(r, 160 + p * 40)
        if k != 0
          m[k - 1] = 1
        end
      end
    end
  end
  c = static TSC
  for i 0 TC_N
    if c.u64[i * TC_W] != 0
      k = c.u64[i * TC_W + 1]
      if k != 0
        m[k - 1] = 1
      end
    end
  end
  for i 0 SEB_N
    if m[i] == 0
      seb_set(i, 0, 0)
    end
  end
endfn
; the pieces move to the front, in the order they lie there; where the free room begins
fn se_pack -> i64
  b = static SEP
  d = 0
  from = 0
  loop
    best = 0 - 1
    bo = 1 << 40
    for i 0 SEB_N
      if seb(i, 0) != 0
        o = seb(i, 1)
        if o >= from
          if o < bo
            bo = o
            best = i
          end
        end
      end
    end
    if best < 0
      break
    end
    n = (seb(best, 0) + 7) / 8
    if bo != d
      f = bo / 8
      g = d / 8
      for k 0 n
        b.u64[g + k] = b.u64[f + k]
      end
      seb_set(best, 1, d)
    end
    from = bo + 8
    d += n * 8
  end
  ret d
endfn
fn se_end -> i64
  e = 0
  for i 0 SEB_N
    if seb(i, 0) != 0
      e = imax(e, seb(i, 1) + (seb(i, 0) + 7) / 8 * 8)
    end
  end
  ret e
endfn
; what was closed longest ago is given up; 0 when there is nothing of that kind
fn se_oldest -> i64
  c = static TSC
  best = 0
  at = 1 << 60
  for i 0 TC_N
    if c.u64[i * TC_W] != 0
      if c.u64[i * TC_W + 2] < at
        at = c.u64[i * TC_W + 2]
        best = i + 1
      end
    end
  end
  for r 0 SER_N
    if ser(r, 0) == 2
      if ser(r, 11) < at
        at = ser(r, 11)
        best = 1000 + r
      end
    end
  end
  if best == 0
    ret 0
  end
  if best >= 1000
    ser_set(best - 1000, 0, 0)
  else
    c.u64[(best - 1) * TC_W] = 0
  end
  se_sweep()
  ret 1
endfn
; room for a piece of n bytes: its number + 1, or 0. Its bytes are for the caller to fill in (SEP, from seb 1 on)
fn se_make n:i64 -> i64
  if n u> SE_POOL / 8
    ret 0
  end
  if n == 0
    ret 0
  end
  se_sweep()
  loop
    i = 0 - 1
    for k 0 SEB_N
      if seb(k, 0) + seb(k, 3) == 0
        i = k
        break
      end
    end
    if i >= 0
      e = se_end()
      if e + n + 8 > SE_POOL
        e = se_pack()
      end
      if e + n + 8 <= SE_POOL
        seb_set(i, 0, n)
        seb_set(i, 1, e)
        seb_set(i, 3, 0)
        b = static SEP
        b.u64[(e + n - 1) / 8] = 0
        ret i + 1
      end
    end
    if se_oldest() == 0
      ret 0
    end
  end
  ret 0
endfn
fn se_sum b:buf at:i64 n:i64 -> i64
  h = 0xcbf29ce484222325 ^ n
  m = n / 8
  k = at / 8
  for i 0 m
    h = (h ^ b.u64[k + i]) * 0x100000001b3
    h = h ^ h >> 29
  end
  i = m * 8
  while i < n
    h = (h ^ b[at + i]) * 0x100000001b3
    i += 1
  end
  ret h
endfn
; the n bytes of transfer t become a piece: its number + 1. is: a piece that may hold the same
fn se_store t:i64 n:i64 is:i64 -> i64
  x = static TXB
  a = txf(t, 4)
  h = se_sum(x, a, n)
  if is != 0
    if seb(is - 1, 0) == n
      if seb(is - 1, 2) == h
        ret is
      end
    end
  end
  i = se_make(n)
  if i == 0
    ret 0
  end
  seb_set(i - 1, 2, h)
  b = static SEP
  d = seb(i - 1, 1)
  for k 0 n
    b[d + k] = x[a + k]
  end
  sev_set(4, 1)
  ret i
endfn

; ---------------------------------------------------------------- what is in a tab now
; slot s of w is another tab from now on, or none
fn se_slot w:i64 s:i64
  for k 0 4
    sel_set(w, s, k, 0)
  end
endfn
fn se_mark w:i64 s:i64
  now = mo_real() + 1
  sel_set(w, s, 1, now)
  if sel(w, s, 2) == 0
    sel_set(w, s, 2, now)
  end
endfn
; a key, a click or files came into window w
fn se_touch w:i64
  if w u>= WMAXW
    ret
  end
  s = 0
  if tw(w, TW_ON) != 0
    s = tw(w, TW_ACT)
  end
  if s >= 0
    se_mark(w, s)
  end
endfn
; 1 when something in w can be asked for: its program runs, or it has none
fn se_awake w:i64 -> i64
  st = ua_get(w, UA_ST)
  if st == US_RUN
    ret 1
  end
  if st == US_NONE
    ret 1
  end
  ret 0
endfn
; a tab of w whose app is to say what is in it
fn se_wants w:i64 s:i64 -> i64
  if sel(w, s, 2) == 0
    ret 0
  end
  if sel(w, s, 3) != 0
    ret 0
  end
  if tw(w, TW_ON) == 0
    if s != 0
      ret 0
    end
    ret se_keeps(wget(w, W_APP))
  end
  if tt(w, s, TT_USED) == 0
    ret 0
  end
  if tt(w, s, TT_FLAG) & TF_PRIV != 0
    ret 0
  end
  if tt(w, s, TT_FROM) != 0
    ret 0
  end
  if ts_coming(w, s) >= 0
    ret 0
  end
  ret 1
endfn
; is an answer of w still on its way
fn se_asked w:i64 -> i64
  for t 0 TX_N
    if txf(t, 0) == 1
      if txf(t, 3) == w
        if txf(t, 6) == TXK_KEEP
          ret 1
        end
      end
    end
  end
  ret 0
endfn
; a transfer for what is in slot s, which is not new any more; -1 when there is none free
fn se_open w:i64 s:i64 -> i64
  t = tx_new(w, 0, 0)
  if t < 0
    ret t
  end
  tx_set(t, 6, TXK_KEEP)
  tx_set(t, 7, s + 1)
  sel_set(w, s, 1, 0)
  sel_set(w, s, 2, 0)
  ret t
endfn
fn se_ask w:i64 s:i64
  t = se_open(w, s)
  if t >= 0
    ts_send(w, 10, s, t)
  end
endfn
; a program that is about to end by itself hands over slot s first (apps/tabs.p tabs_bye): the transfer, or -1 when nothing is wanted
fn se_last w:i64 s:i64 -> i64
  if s u>= TSN
    ret 0 - 1
  end
  if se_mode() == SEP_OFF
    ret 0 - 1
  end
  if wget(w, W_USED) == 0
    ret 0 - 1
  end
  if se_wants(w, s) == 0
    ret 0 - 1
  end
  ret se_open(w, s)
endfn
; the answer came: n bytes in transfer t, 0 when there is nothing in the tab
fn se_kept t:i64 n:i64
  w = txf(t, 3)
  s = txf(t, 7) - 1
  if s < 0
    ret
  end
  if sel(w, s, 3) != 0
    ret
  end
  ok = 1
  if tw(w, TW_ON) != 0
    ok = tt(w, s, TT_USED)
    if tt(w, s, TT_FLAG) & TF_PRIV != 0
      n = 0
    end
  end
  if ok == 0
    ret
  end
  sew_set(w, 3, 0)
  if n == 0
    sel_set(w, s, 0, 0)
    ret
  end
  k = se_store(t, n, sel(w, s, 0))
  sel_set(w, s, 0, k)
endfn
; slot s gets what was in it. 0 when there was no room to hand it over: it is tried again
fn se_wake w:i64 s:i64 -> i64
  if sel(w, s, 3) == 0
    ret 1
  end
  i = sel(w, s, 0) - 1
  if i < 0
    sel_set(w, s, 3, 0)
    ret 1
  end
  t = tx_new(0, w, s)
  if t < 0
    ret 0
  end
  n = seb(i, 0)
  if ts_room(0, t, n) == 0
    tx_free(t)
    ret 0
  end
  b = static SEP
  x = static TXB
  a = txf(t, 4)
  o = seb(i, 1)
  for k 0 n
    x[a + k] = b[o + k]
  end
  sel_set(w, s, 3, 0)
  tx_done(t, n)
  ret 1
endfn
; 1 while what comes back is still on its way into w: a file that is to open there waits for that (shell/deskcalls.p)
fn se_busy w:i64 -> i64
  if tw(w, TW_ON) == 0
    ret 0
  end
  if tw(w, TW_WAIT) != 0
    ret 1
  end
  if wget(w, W_APP) != A_EDIT
    ret 0
  end
  for s 0 TSN
    if sel(w, s, 3) != 0
      ret 1
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- records of windows
fn se_rec w:i64 -> i64
  for r 0 SER_N
    if ser(r, 0) == 1
      if ser(r, 2) == w
        ret r
      end
    end
  end
  ret 0 - 1
endfn
fn se_free -> i64
  best = 0 - 1
  at = 1 << 60
  for r 0 SER_N
    if ser(r, 0) == 0
      ret r
    end
    if ser(r, 0) == 2
      if ser(r, 11) < at
        at = ser(r, 11)
        best = r
      end
    end
  end
  ret best
endfn
; how window w stands now goes into its record: which one, -1 for none
fn se_snap w:i64 -> i64
  a = wget(w, W_APP)
  r = se_rec(w)
  if se_app(a) == 0
    ret 0 - 1
  end
  if r < 0
    r = se_free()
    if r < 0
      ret r
    end
  end
  for k 0 32
    ser_set(r, k, 0)
  end
  ser_set(r, 0, 1)
  ser_set(r, 1, a)
  ser_set(r, 2, w)
  m = wget(w, W_MODE)
  o = W_X
  if m != M_NORMAL
    if wget(w, W_RW) > 100
      o = W_RX
    end
  end
  for k 0 4
    ser_set(r, 3 + k, wget(w, o + k))
  end
  ser_set(r, 7, m)
  ser_set(r, 8, wget(w, W_MIN) & 1)
  ser_set(r, 9, wget(w, W_Z))
  ser_set(r, 10, wm_screen_of(w))
  e = static SER
  if tw(w, TW_ON) == 0
    if sel(w, 0, 0) != 0
      ser_set(r, 12, 1)
      for k 160 200
        ser_set(r, k, 0)
      end
      ser_set(r, 160, sel(w, 0, 0))
    end
    ret r
  end
  g = static TSG
  for k 0 128
    e.u64[r * SER_W + 32 + k] = g.u64[w * 128 + k]
  end
  t = static TST
  n = tw(w, TW_CNT)
  c = 0
  act = 0
  for p 0 n
    s = to(w, p)
    ok = 0
    if sel(w, s, 0) != 0
      if tt(w, s, TT_FLAG) & TF_PRIV == 0
        if tt(w, s, TT_FROM) == 0
          ok = 1
        end
      end
    end
    if s == tw(w, TW_ACT)
      act = imax(c + ok - 1, 0)
    end
    if ok != 0
      d = r * SER_W + 160 + c * 40
      for k 0 8
        e.u64[d + k] = 0
      end
      e.u64[d] = sel(w, s, 0)
      for k 0 32
        e.u64[d + 8 + k] = t.u64[(w * TSN + s) * 32 + k]
      end
      ; only what it is, not how it stands in the row
      for k TT_SEL TT_ICON
        e.u64[d + 8 + k] = 0
      end
      for k TT_TX 32
        e.u64[d + 8 + k] = 0
      end
      e.u64[d + 8 + TT_FLAG] = e.u64[d + 8 + TT_FLAG] & (TF_PIN | TF_DIRTY)
      c += 1
    end
  end
  ser_set(r, 12, c)
  ser_set(r, 13, act)
  ; groups of which no tab is kept
  for i 1 TSG_E
    u = 0
    for p 0 c
      if e.u64[r * SER_W + 160 + p * 40 + 8 + TT_GRP] == i
        u = 1
      end
    end
    ; where its name stood in the row says nothing later
    for k 8 12
      e.u64[r * SER_W + 32 + (i - 1) * 16 + k] = 0
    end
    if u == 0
      for k 0 16
        e.u64[r * SER_W + 32 + (i - 1) * 16 + k] = 0
      end
    end
  end
  ret r
endfn
; window w is closing (apps_closed). What it had stays when the person wants that
fn se_gone w:i64
  if w u>= WMAXW
    ret
  end
  r = se_rec(w)
  keep = 0
  if se_mode() == SEP_ALL
    if se_app(wget(w, W_APP)) != 0
      r = se_snap(w)
      if r >= 0
        keep = ser(r, 12)
      end
    end
  end
  if r >= 0
    if keep != 0
      sev_set(0, sev(0) + 1)
      ser_set(r, 0, 2)
      ser_set(r, 2, 0)
      ser_set(r, 11, sev(0))
    else
      ser_set(r, 0, 0)
    end
    sev_set(4, 1)
  end
  for s 0 TSN
    se_slot(w, s)
  end
  for k 0 4
    sew_set(w, k, 0)
  end
endfn
; the window of app a that was closed last: its record, or -1
fn se_closed a:i64 -> i64
  best = 0 - 1
  at = 0
  for r 0 SER_N
    if ser(r, 0) == 2
      if ser(r, 1) == a
        if ser(r, 11) > at
          at = ser(r, 11)
          best = r
        end
      end
    end
  end
  ret best
endfn
; app a is opened (wm_open): the record its window takes, + 1, or 0. Only the first window of an app takes one: the next is a new one
fn se_pick a:i64 -> i64
  if td(TD_RECV) != 0
    ret 0
  end
  f = sev(1)
  if f != 0
    sev_set(1, 0)
    ret f
  end
  if se_mode() != SEP_ALL
    ret 0
  end
  if se_app(a) == 0
    ret 0
  end
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  if wm_find(a) != 0
    ret 0
  end
  ; it opens to show a file, and has one place for it: what it had before waits
  if sev(12) != 0
    if se_keeps(a) != 0
      ret 0
    end
  end
  ret se_closed(a) + 1
endfn
; its place k (0 x, 1 y, 2 width, 3 height) from record r, on the screen there is now; else is what the window would have without it
fn se_rect r:i64 k:i64 else_:i64 -> i64
  if tab_on() != 0
    ret else_
  end
  w = imin(ser(r, 5), gget(G_W))
  h = imin(ser(r, 6), wa_h())
  if w < 200
    ret else_
  end
  if h < 120
    ret else_
  end
  if k == 0
    ret clamp(ser(r, 3), 0, gget(G_W) - w)
  end
  if k == 1
    ret clamp(ser(r, 4), wa_y(), wa_y() + wa_h() - h)
  end
  if k == 2
    ret w
  end
  ret h
endfn
; window w takes the tabs of record r. They sleep, all but the one in front
fn se_tabs w:i64 r:i64
  n = ser(r, 12)
  e = static SER
  if n == 0
    ret
  end
  if tw(w, TW_ON) == 0
    sel_set(w, 0, 0, ser(r, 160))
    sel_set(w, 0, 3, 1)
    ok = se_wake(w, 0)
    ret
  end
  while tw(w, TW_CNT) > 0
    ts_drop(w, to(w, 0))
  end
  act = clamp(ser(r, 13), 0, n - 1)
  t = static TST
  for p 0 n
    s = p
    if p == act
      s = 0
    end
    if p < act
      s = p + 1
    end
    ts_put(w, s, p)
    d = r * SER_W + 160 + p * 40
    for k TT_FLAG TT_TX
      t.u64[(w * TSN + s) * 32 + k] = e.u64[d + 8 + k]
    end
    sel_set(w, s, 0, e.u64[d])
    sel_set(w, s, 1, 0)
    sel_set(w, s, 2, 0)
    sel_set(w, s, 3, 1)
  end
  g = static TSG
  for k 0 128
    g.u64[w * 128 + k] = e.u64[r * SER_W + 32 + k]
  end
  tw_set(w, TW_ACT, 0)
  tw_set(w, TW_LAID, 0)
  sew_set(w, 2, 1)
  ok = se_wake(w, 0)
  ; the Editor looks through all its tabs when a file is opened, so it gets them at once (the rest in se_tick)
  if ua_get(w, UA_ST) == US_NONE
    if wget(w, W_APP) == A_EDIT
      for s 1 n
        ok = se_wake(w, s)
      end
    end
  end
endfn
; window w, just opened, takes record r: its tabs, and how it stood
fn se_take w:i64 r:i64
  se_tabs(w, r)
  m = ser(r, 7)
  mi = ser(r, 8)
  sc = ser(r, 10)
  st = ser(r, 0)
  ser_set(r, 0, 1)
  ser_set(r, 2, w)
  sev_set(4, 1)
  if tab_on() != 0
    ret
  end
  if m >= M_MAX
    if m <= M_BR
      wm_keep_rect(w)
      wm_set_mode(w, m)
    end
  end
  ; a window the person has just asked for comes to where they are; those after a start go back to their desktops
  if st == 3
    if sc u< 8
      if sc != wm_screen_now()
        wm_screen_put(w, sc)
        wset(w, W_MIN, 2)
      end
    end
    if mi != 0
      wset(w, W_MIN, 1)
    end
    if gget(G_FOCUS) == w
      if wget(w, W_MIN) != 0
        gset(G_FOCUS, wm_top_visible())
      end
    end
  end
endfn
; the window that was closed last comes back as a window of its own
fn se_reopen r:i64
  sev_set(1, r + 1)
  w = wm_open(ser(r, 1))
  sev_set(1, 0)
endfn
; a file, a folder or an address is to open in app a, whose window w has only just come back: that is for a tab of its own
fn se_aside w:i64
  if w u>= WMAXW
    ret
  end
  if sew(w, 2) != 0
    if tw(w, TW_ON) != 0
      if wget(w, W_APP) != A_EDIT
        s = ts_add(w, tw(w, TW_CNT), 0)
      end
    end
  end
  sew_set(w, 2, 0)
endfn
; the program of window w stopped and is opened again. What was in its tabs comes back once; when it stops again before it has
; answered, that may have been the reason, and it begins afresh
fn se_again w:i64
  a = wget(w, W_APP)
  was = sew(w, 3)
  r = 0 - 1
  if se_mode() != SEP_OFF
    if se_app(a) != 0
      r = se_snap(w)
    end
  end
  for s 0 TSN
    se_slot(w, s)
  end
  sev_set(10, 0)
  if r >= 0
    if was == 0
      if ser(r, 12) != 0
        ser_set(r, 0, 3)
        sev_set(10, r + 1)
      end
    else
      ; it waits with the closed ones: Ctrl+Shift+T
      if ser(r, 12) != 0
        sev_set(0, sev(0) + 1)
        ser_set(r, 0, 2)
        ser_set(r, 2, 0)
        ser_set(r, 11, sev(0))
      end
    end
  end
endfn
; ... and once its row of tabs is new
fn se_again2 w:i64
  r = sev(10) - 1
  sev_set(10, 0)
  if r < 0
    ret
  end
  sew_set(w, 3, 1)
  se_tabs(w, r)
  ser_set(r, 0, 1)
  ser_set(r, 2, w)
endfn

; ---------------------------------------------------------------- closing: what is in the window is kept first
; 1: window w stays a moment longer, se_tick closes it
fn se_hold w:i64 -> i64
  if se_mode() != SEP_ALL
    ret 0
  end
  if sew(w, 0) == 2
    ret 0
  end
  if se_app(wget(w, W_APP)) == 0
    ret 0
  end
  if se_awake(w) == 0
    ret 0
  end
  if sew(w, 0) == 0
    for s 0 TSN
      if se_wants(w, s) != 0
        se_ask(w, s)
      end
    end
    sew_set(w, 0, 1)
    sew_set(w, 1, mo_real() + 800)
  end
  if se_asked(w) != 0
    if mo_real() < sew(w, 1)
      ret 1
    end
  end
  sew_set(w, 0, 2)
  ret 0
endfn
; its program ended: there is nobody to ask any more
fn se_quiet w:i64
  for s 0 TSN
    sel_set(w, s, 1, 0)
    sel_set(w, s, 2, 0)
  end
endfn
; the machine is about to go off: everything that changed is asked for at once
fn se_flush
  sev_set(9, 1)
endfn
; the person had all of this forgotten (the Browser's history of an app, a = -1 for every app)
fn se_forget a:i64
  c = static TSC
  for i 0 TC_N
    if c.u64[i * TC_W] != 0
      ok = 0
      if a < 0
        ok = 1
      end
      if c.u64[i * TC_W] == a + 1
        ok = 1
      end
      if ok != 0
        c.u64[i * TC_W] = 0
      end
    end
  end
  for r 0 SER_N
    if ser(r, 0) >= 2
      ok = 0
      if a < 0
        ok = 1
      end
      if ser(r, 1) == a
        ok = 1
      end
      if ok != 0
        ser_set(r, 0, 0)
      end
    end
  end
  se_sweep()
  sev_set(4, 1)
endfn
fn se_forget_w w:i64
  se_forget(wget(w, W_APP))
endfn

; 1 when app a has no tabs but hands over what it shows, the same way, as if that stood in slot 0 (apps/keep.p)
fn se_keeps a:i64 -> i64
  if a == A_CALC
    ret 1
  end
  if a == A_NOTE
    ret 1
  end
  if a == A_CAL
    ret 1
  end
  if a == A_IMG
    ret 1
  end
  ret pkg_keeps(a)
endfn
; 1 when what is not saved in w is there again after a restart, so that nobody has to be asked before one
fn se_safe w:i64 -> i64
  if sev(13) == 0
    ret 0
  end
  if se_mode() == SEP_OFF
    ret 0
  end
  if tw(w, TW_ON) != 0
    for s 0 TSN
      if tt(w, s, TT_USED) != 0
        if tt(w, s, TT_FLAG) & TF_DIRTY != 0
          if sel(w, s, 0) == 0
            ret 0
          end
        end
      end
    end
    ret 1
  end
  a = wget(w, W_APP)
  ok = 0
  if a == A_WRITER
    ok = 1
  end
  if a == A_SHEETS
    ok = 1
  end
  if a == A_SLIDES
    ok = 1
  end
  if a == A_PAINT
    ok = 1
  end
  if sel(w, 0, 0) == 0
    ok = 0
  end
  ret ok
endfn
; the records as they are after a start: what was open is to come back (shell/sesskeep.p)
fn se_start
  for r 0 SER_N
    if ser(r, 0) == 1
      ser_set(r, 0, 3)
      ser_set(r, 2, 0)
    end
  end
  for w 0 WMAXW
    for s 0 TSN
      se_slot(w, s)
    end
    for k 0 4
      sew_set(w, k, 0)
    end
  end
  sev_set(1, 0)
  sev_set(5, 1)
  sev_set(6, 0)
  sev_set(7, se_mode())
  sev_set(9, 0)
endfn
; the simulator's own: every window is gone at once. cut 0: what is in them was kept first, as when the machine is shut down
fn se_cut cut:i64
  if cut == 0
    sev_set(9, 1)
    for i 0 40
      se_tick()
    end
  end
  for w 1 WMAXW
    if wget(w, W_USED) != 0
      sev_set(8, 0)
      r = 0 - 1
      if wm_dying(w) == 0
        if se_mode() != SEP_OFF
          r = se_snap(w)
        end
      end
      ts_closed(w)
      tabs_left(w)
      wset(w, W_USED, 0)
    end
  end
  se_start()
endfn

; ---------------------------------------------------------------- the shell's tick
; after a start, once the person is in: the windows come back one after the other, those at the back first
fn se_come
  now = mo_real()
  if now < sev(6)
    ret
  end
  best = 0 - 1
  z = 1 << 60
  for r 0 SER_N
    if ser(r, 0) == 3
      if ser(r, 9) < z
        z = ser(r, 9)
        best = r
      end
    end
  end
  if best < 0
    sev_set(5, 0)
    ret
  end
  sev_set(6, now + 120)
  w = 0
  if app_has(ser(best, 1)) != 0
    sev_set(1, best + 1)
    w = wm_open(ser(best, 1))
    sev_set(1, 0)
  end
  if w == 0
    ser_set(best, 0, 0)
  end
endfn
fn se_tick
  m = se_mode()
  if m != sev(7)
    sev_set(7, m)
    if m == SEP_OFF
      ; nothing of it stays
      for r 0 SER_N
        ser_set(r, 0, 0)
      end
      for w 1 WMAXW
        for s 0 TSN
          if sel(w, s, 3) == 0
            sel_set(w, s, 0, 0)
          end
        end
      end
    end
    if m == SEP_START
      for r 0 SER_N
        if ser(r, 0) == 2
          ser_set(r, 0, 0)
        end
      end
    end
    if m != SEP_OFF
      for w 1 WMAXW
        if wget(w, W_USED) != 0
          for s 0 TSN
            se_mark(w, s)
          end
        end
      end
    end
    se_sweep()
    sev_set(4, 1)
  end
  for w 1 WMAXW
    if sew(w, 0) == 1
      if se_hold(w) == 0
        wm_close(w)
      end
    end
  end
  if gget(G_STAGE) != ST_DESK
    if sev(9) == 0
      ret
    end
  end
  if sev(5) != 0
    se_come()
  end
  now = mo_real() + 1
  for w 1 WMAXW
    if wget(w, W_USED) != 0
      ; the tab in front could not be handed over at once, or the Editor's others: one a round
      if sel(w, imax(tw(w, TW_ACT), 0), 3) != 0
        ok = se_wake(w, imax(tw(w, TW_ACT), 0))
      else
        if wget(w, W_APP) == A_EDIT
          for s 0 TSN
            if sel(w, s, 3) != 0
              ok = se_wake(w, s)
              break
            end
          end
        end
      end
      if m != SEP_OFF
        if se_awake(w) != 0
          if se_app(wget(w, W_APP)) != 0
            if se_asked(w) == 0
              for s 0 TSN
                if se_wants(w, s) != 0
                  go = sev(9)
                  if now - sel(w, s, 1) > 2500
                    go = 1
                  end
                  if now - sel(w, s, 2) > 12000
                    go = 1
                  end
                  if go != 0
                    se_ask(w, s)
                    break
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  if m == SEP_OFF
    ret
  end
  if now - sev(8) < 1000
    if sev(9) == 0
      ret
    end
  end
  sev_set(8, now)
  h = 1
  for w 1 WMAXW
    if wget(w, W_USED) != 0
      if wm_dying(w) == 0
        r = se_snap(w)
        if r >= 0
          e = static SER
          a = r * SER_W
          n = a + 160 + ser(r, 12) * 40
          for k a n
            h = (h ^ e.u64[k]) * 0x100000001b3
            h = h ^ h >> 31
          end
        end
      end
    end
  end
  if h != sev(3)
    sev_set(3, h)
    sev_set(4, 1)
  end
endfn
