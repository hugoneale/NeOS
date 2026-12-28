; apps/habits.p: what NeOS notices about how it is used, and its guess at what comes next. Off until its user says
; "notice my habits" to VEGA; "stop noticing" stops it, "forget habits" starts again from nothing, "habits" shows what it has.
; What is noticed: which app is opened after which, and in which quarter of the day. App names, times of day and counts.
; No keys, no words, no file names, nothing of what is in a window.
; The loop, at every app that is opened (hb_seen, called by wm_open): the guess made after the last one is checked against this
; one and the score is kept; the counts learn this one; a new guess is made. The guess is the app opened most often after this
; one; if this one was never followed by anything, the app opened most at this time of day; then the most used. Next to it
; goes the simplest guess there is, "the most used app", so the score says whether the loop is better than that.
; Everything is in /home/neo/Engram/habits.txt, written again after every app and read again before: the file is what is known.
; A line deleted there is a habit forgotten. Counts past 999 are halved along their row, so that old habits fade.
;   guesses 30 right 14 mostused 11
;   after 3 Terminal > 1 Files : 5          (0: after signing in)
;   time 1 morning > 3 Terminal : 6
const HB_NA 24
const HB_T 600
const HB_SC 700
; counts: [prev * 24 + app] for prev 0..24, then from HB_T [quarter * 24 + app], then from HB_SC guesses, right, most-used right
static HBC 6400
; kept while NeOS runs: 0 the app opened last  1 the guess for the next  2 the simple guess  3 a guess is waiting
static HBR 64
static HBV 4864
static HBN 64

; the quarter of the day: 0 night (to 6), 1 morning, 2 afternoon, 3 evening; 4 when there is no clock
fn hb_block -> i64
  v = gget(G_HM)
  if v == 0
    ret 4
  end
  h = (v - 1) / 100
  if h > 23
    ret 4
  end
  ret h / 6
endfn

fn hb_file make:i64 -> i64
  d = eg_dir(make)
  if d == 0
    ret 0
  end
  b = static ATB
  n = atext(AT_HB_FILE)
  s = slice b 0 n
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

; the file into the counts. 0 there is no file (nothing is noticed), 1 noticing, 2 the file says !off
fn hb_load -> i64
  h = static HBC
  for i 0 800
    h.u64[i] = 0
  end
  f = hb_file(0)
  if f == 0
    ret 0
  end
  t = static EGT
  n = afs_read(f, 0, t, 8000)
  r = 1
  p = 0
  while p < n
    kind = t[p]
    if kind == 33
      r = 2
    end
    ; the numbers on the line, three at most
    a = 0
    b = 0
    c = 0
    k = 0
    in = 0
    v = 0
    while p < n
      ch = t[p]
      d = 0
      if ch >= 48
        if ch <= 57
          d = 1
        end
      end
      if d != 0
        if v < 100000
          v = v * 10 + ch - 48
        end
        in = 1
      else
        if in != 0
          if k == 0
            a = v
          end
          if k == 1
            b = v
          end
          if k == 2
            c = v
          end
          k += 1
          v = 0
          in = 0
        end
      end
      p += 1
      if ch == 10
        break
      end
    end
    if in != 0
      if k == 2
        c = v
      end
      k += 1
    end
    if k == 3
      if c > 999
        c = 999
      end
      if kind == 103
        h.u64[HB_SC] = a
        h.u64[HB_SC + 1] = b
        h.u64[HB_SC + 2] = c
      end
      if b < HB_NA
        if kind == 97
          if a <= HB_NA
            if b > 0
              h.u64[a * HB_NA + b] = c
            end
          end
        end
        if kind == 116
          if a < 4
            if b > 0
              h.u64[HB_T + a * HB_NA + b] = c
            end
          end
        end
      end
    end
  end
  ret r
endfn

; string k into o at p; the place after it
fn hb_k o:buf p:i64 k:i64 -> i64
  b = static ATB
  n = atext(k)
  for i 0 n
    o[p + i] = b[i]
  end
  ret p + n
endfn

; " Terminal" into o at p: the name of app a ("signing in" for 0)
fn hb_nm o:buf p:i64 a:i64 -> i64
  o[p] = 32
  p += 1
  if a == 0
    ret hb_k(o, p, AT_HB_SIGNIN)
  end
  nm = static HBN
  n = app_name(a, nm)
  for i 0 n
    o[p + i] = nm[i]
  end
  ret p + n
endfn

; " 3 Terminal": the number and the name
fn hb_app o:buf p:i64 a:i64 -> i64
  o[p] = 32
  p = uw_utoa(o, p + 1, a)
  ret hb_nm(o, p, a)
endfn

; the counts into the file; off = 1 keeps the line that says nothing is noticed for now
fn hb_save off:i64
  f = hb_file(1)
  if f == 0
    ret
  end
  h = static HBC
  o = static EGO
  p = hb_k(o, 0, AT_HB_HEAD)
  if off != 0
    p = hb_k(o, p, AT_HB_OFFLINE)
  end
  p = hb_k(o, p, AT_HB_L_G)
  p = uw_utoa(o, p, h.u64[HB_SC])
  p = hb_k(o, p, AT_HB_L_R)
  p = uw_utoa(o, p, h.u64[HB_SC + 1])
  p = hb_k(o, p, AT_HB_L_M)
  p = uw_utoa(o, p, h.u64[HB_SC + 2])
  o[p] = 10
  p += 1
  for i 0 696
    c = h.u64[i]
    a = i % HB_NA
    if c != 0
      if p < 7500
        if i < HB_T
          p = hb_k(o, p, AT_HB_L_AFTER)
          p = hb_app(o, p, i / HB_NA)
        else
          q = (i - HB_T) / HB_NA
          p = hb_k(o, p, AT_HB_L_TIME)
          o[p] = 32
          p = uw_utoa(o, p + 1, q)
          o[p] = 32
          p = hb_k(o, p + 1, AT_HB_Q0 + q)
        end
        o[p] = 32
        o[p + 1] = 62
        p = hb_app(o, p + 2, a)
        o[p] = 32
        o[p + 1] = 58
        o[p + 2] = 32
        p = uw_utoa(o, p + 3, c)
        o[p] = 10
        p += 1
      end
    end
  end
  afs_put(f, o, p)
endfn

; the app with the highest count in the 24 cells from base on, or 0 when they are all 0
fn hb_top base:i64 -> i64
  h = static HBC
  best = 0
  at = 0
  for a 1 HB_NA
    if h.u64[base + a] > best
      best = h.u64[base + a]
      at = a
    end
  end
  ret at
endfn

; the most used app: every count of "after", added up for each app
fn hb_most -> i64
  h = static HBC
  best = 0
  at = 0
  for a 1 HB_NA
    s = 0
    for q 0 25
      s += h.u64[q * HB_NA + a]
    end
    if s > best
      best = s
      at = a
    end
  end
  ret at
endfn

; the guess for what is opened after app prev, from the counts as they are
fn hb_guess prev:i64 -> i64
  g = hb_top(prev * HB_NA)
  if g == 0
    q = hb_block()
    if q < 4
      g = hb_top(HB_T + q * HB_NA)
    end
  end
  if g == 0
    g = hb_most()
  end
  ret g
endfn

; one more in cell i; a row that reaches 999 is halved
fn hb_inc i:i64
  h = static HBC
  h.u64[i] = h.u64[i] + 1
  if h.u64[i] >= 999
    base = i - i % HB_NA
    for a 0 HB_NA
      h.u64[base + a] = h.u64[base + a] / 2
    end
  end
endfn

; app was opened: check the guess, learn, guess again. Nothing happens unless noticing is on
fn hb_seen app:i64
  if app < 1
    ret
  end
  if app >= HB_NA
    ret
  end
  r = static HBR
  if hb_load() != 1
    ; a guess made before noticing stopped is not checked against what is opened after it starts again
    r.u64[3] = 0
    r.u64[0] = 0
    ret
  end
  h = static HBC
  if r.u64[3] != 0
    if r.u64[1] != 0
      h.u64[HB_SC] = h.u64[HB_SC] + 1
      if r.u64[1] == app
        h.u64[HB_SC + 1] = h.u64[HB_SC + 1] + 1
      end
      if r.u64[2] == app
        h.u64[HB_SC + 2] = h.u64[HB_SC + 2] + 1
      end
      if h.u64[HB_SC] >= 99999
        for i 0 3
          h.u64[HB_SC + i] = h.u64[HB_SC + i] / 2
        end
      end
    end
  end
  prev = r.u64[0]
  if prev > HB_NA
    prev = 0
  end
  hb_inc(prev * HB_NA + app)
  q = hb_block()
  if q < 4
    hb_inc(HB_T + q * HB_NA + app)
  end
  r.u64[0] = app
  r.u64[1] = hb_guess(app)
  r.u64[2] = hb_most()
  r.u64[3] = 1
  hb_save(0)
endfn

; the app NeOS expects next, for whoever wants to suggest it; 0 when it has no guess or is not noticing
fn hb_next -> i64
  if hb_load() != 1
    ret 0
  end
  r = static HBR
  ret hb_guess(r.u64[0])
endfn

; forget the habits: the counts and the score. Noticing stays as it was
fn hb_wipe
  s = hb_load()
  if s == 0
    ret
  end
  h = static HBC
  for i 0 800
    h.u64[i] = 0
  end
  r = static HBR
  r.u64[3] = 0
  hb_save(s - 1)
endfn

; s said to VEGA in conversation f. 1 when it was about habits: done and answered. Called before the memory reads it
fn hb_say f:i64 s:buf -> i64
  l = static EGL
  o = static EGR
  h = static HBC
  n = len(s)
  if n > 60
    ret 0
  end
  while n > 0
    c = s[n - 1]
    k = 0
    if c <= 32
      k = 1
    end
    if c == 46
      k = 1
    end
    if c == 63
      k = 1
    end
    if k == 0
      break
    end
    n -= 1
  end
  if n == 0
    ret 0
  end
  for i 0 n
    l[i] = eg_low(s[i])
  end
  k = 0
  if eg_is(n, AT_HB_C_ON) != 0
    k = 1
  end
  if eg_is(n, AT_HB_C_ON2) != 0
    k = 1
  end
  if k != 0
    hb_load()
    hb_save(0)
    p = hb_k(o, 0, AT_HB_R_ON)
    eg_reply(f, p)
    ret 1
  end
  if eg_is(n, AT_HB_C_OFF) != 0
    p = hb_k(o, 0, AT_HB_R_NOFILE)
    if hb_load() != 0
      hb_save(1)
      p = hb_k(o, 0, AT_HB_R_OFF)
    end
    eg_reply(f, p)
    ret 1
  end
  k = 0
  if eg_is(n, AT_HB_C_WIPE) != 0
    k = 1
  end
  if eg_is(n, AT_HB_C_WIPE2) != 0
    k = 1
  end
  if k != 0
    hb_wipe()
    p = hb_k(o, 0, AT_HB_R_WIPED)
    eg_reply(f, p)
    ret 1
  end
  k = 0
  if eg_is(n, AT_HB_C_SHOW) != 0
    k = 1
  end
  if eg_is(n, AT_HB_C_SHOW2) != 0
    k = 1
  end
  if k == 0
    ret 0
  end
  st = hb_load()
  if st == 0
    p = hb_k(o, 0, AT_HB_R_NOFILE)
    eg_reply(f, p)
    ret 1
  end
  p = 0
  if st == 2
    p = hb_k(o, p, AT_HB_R_PAUSED)
    o[p] = 10
    p += 1
  end
  ; the score, and what the simplest guess would have scored
  p = hb_k(o, p, AT_HB_R_SC1)
  p = uw_utoa(o, p, h.u64[HB_SC + 1])
  p = hb_k(o, p, AT_HB_R_SC2)
  p = uw_utoa(o, p, h.u64[HB_SC])
  p = hb_k(o, p, AT_HB_R_SC3)
  p = uw_utoa(o, p, h.u64[HB_SC + 2])
  o[p] = 46
  p += 1
  ; the habits it is surest of: the six highest counts of "after"
  v = static HBV
  for i 0 600
    v.u64[i] = h.u64[i]
  end
  for j 0 6
    best = 0
    at = 0
    for i 0 600
      if v.u64[i] > best
        best = v.u64[i]
        at = i
      end
    end
    if best >= 2
      v.u64[at] = 0
      o[p] = 10
      p = hb_k(o, p + 1, AT_HB_R_AFTER)
      p = hb_nm(o, p, at / HB_NA)
      p = hb_k(o, p, AT_HB_R_OPEN)
      p = hb_nm(o, p, at % HB_NA)
      o[p] = 32
      o[p + 1] = 40
      p = uw_utoa(o, p + 2, best)
      p = hb_k(o, p, AT_HB_R_TIMES)
    end
  end
  r = static HBR
  g = hb_guess(r.u64[0])
  if g != 0
    o[p] = 10
    p = hb_k(o, p + 1, AT_HB_R_GUESS)
    nm = static HBN
    m = app_name(g, nm)
    for i 0 m
      o[p + i] = nm[i]
    end
    p += m
  end
  eg_reply(f, p)
  ret 1
endfn
