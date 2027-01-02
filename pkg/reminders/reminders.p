; pkg/reminders: Reminders. Things to do, in lists of your own, each with a day and a time if it has one, a priority, and a way to
; come round again (every day, week, month or year). Today, Scheduled, All and Done look across the lists.
; Type and press Enter to add. A click on the circle ticks one off; one that comes round again moves to its next day instead.
; While the window is open it says, with the system's sound, when something is due.
; Kept in Documents/Reminders.txt a moment after every change, a line each:
;     done|day|time|again|priority|list|what          0|2026-12-31|09:00|w|2|Home|Water the plants
; and one line "lists|Reminders|Home|Work" that keeps the lists in order, so the Editor can read and change it too.
const RMD_VIEW 0      ; 0 Today, 1 Scheduled, 2 All, 3 Done, 4 and on: a list
const RMD_SEL 1       ; the chosen reminder + 1
const RMD_TOP 2
const RMD_FN 3        ; the field: its length and caret
const RMD_FC 4
const RMD_MODE 5      ; what the field is for: 0 a new reminder, 1 the words of the chosen one, 2 the name of a new list
const RMD_MSG 6
const RMD_MSGT 7
const RMD_RANG 8      ; the minute that was last looked at for what is due
const RMD_DUE 9       ; the reminder that is due now + 1
const RMD_VIS 10      ; rows that show, set by rmd_draw
const RMD_MAX 200
const RMD_TCAP 78
const RMD_NL 12
; what is kept for each reminder
const RMD_I_DONE 0
const RMD_I_DAY 1     ; days since 1970, -1 none
const RMD_I_TIME 2    ; minutes since midnight, -1 none
const RMD_I_REP 3     ; 0 once, 1 every day, 2 week, 3 month, 4 year
const RMD_I_PRI 4     ; 0 to 3
const RMD_I_LIST 5
const RMD_I_LEN 6
; RMD_G: 0 how many reminders, 1 how many lists, 2 the file as it was read, 3 ticks until it is kept (0 kept); 16.. the length of each list's name
static RMD_G 256
static RMD_M 11200    ; 7 numbers each
static RMD_T 16000    ; 80 bytes of words each
static RMD_L 288      ; 24 bytes of name for each list
static RMD_B 24576    ; the file
static RMD_F 1536     ; the field: 96 bytes a window
static RMD_X 1608     ; the reminders the view shows, in order
static RMD_S 128      ; a label being put together
static RMD_P 64       ; where the parts of a line start

fn rmd_g k:i64 -> i64
  t = static RMD_G
  ret t.u64[k]
endfn
fn rmd_gset k:i64 v:i64
  t = static RMD_G
  t.u64[k] = v
endfn
fn rmd_i i:i64 k:i64 -> i64
  t = static RMD_M
  ret t.u64[i * 7 + k]
endfn
fn rmd_iset i:i64 k:i64 v:i64
  t = static RMD_M
  t.u64[i * 7 + k] = v
endfn
fn rmd_say win:i64 k:i64
  as_set(win, RMD_MSG, k)
  as_set(win, RMD_MSGT, 100)
endfn
fn rmd_touch
  rmd_gset(3, 12)
endfn
; today; a day in January 2026 when the date is not known, so that Today and Tomorrow still mean something
fn rmd_today -> i64
  d = evd_today()
  if d == 0
    d = 20454
  end
  ret d
endfn

; ---------------------------------------------------------------- lists
; the list called b[p..p+m): its number; made when it is new and there is room, else the first list
fn rmd_list b:buf p:i64 m:i64 -> i64
  l = static RMD_L
  m = imin(m, 20)
  if m == 0
    ret 0
  end
  s = slice b p m
  nl = rmd_g(1)
  for k 0 nl
    at = k * 24
    n = rmd_g(16 + k)
    t = slice l at n
    if uw_eq(s, m, t, n) != 0
      ret k
    end
  end
  if nl >= RMD_NL
    ret 0
  end
  for i 0 m
    l[nl * 24 + i] = s[i]
  end
  rmd_gset(16 + nl, m)
  rmd_gset(1, nl + 1)
  ret nl
endfn

; ---------------------------------------------------------------- the file
; one line of the file, b[p..e)
fn rmd_line p:i64 e:i64
  b = static RMD_B
  f = static RMD_P
  ; where its parts start: the seventh runs to the end, whatever it holds
  nf = 1
  f.u64[0] = p
  q = p
  while q < e
    if b[q] == 124
      if nf < 7
        f.u64[nf] = q + 1
        nf += 1
      end
    end
    q += 1
  end
  a = static ATB
  n = atext(AT_RMD_LISTS)
  t = slice a 0 n
  m = imin(f.u64[1] - 1 - p, e - p)
  if nf == 1
    m = e - p
  end
  s = slice b p m
  if uw_eq(s, m, t, n) != 0
    ; the lists, in their order
    q = p + m + 1
    while q < e
      k = q
      while k < e
        if b[k] == 124
          break
        end
        k += 1
      end
      r = rmd_list(b, q, k - q)
      q = k + 1
    end
    ret
  end
  if nf < 7
    ret
  end
  i = rmd_g(0)
  if i >= RMD_MAX
    ret
  end
  rmd_gset(0, i + 1)
  done = 0
  if b[p] == 49
    done = 1
  end
  rmd_iset(i, RMD_I_DONE, done)
  rmd_iset(i, RMD_I_DAY, evd_unstamp(b, f.u64[2] - 1, f.u64[1]))
  tm = 0 - 1
  q = f.u64[2]
  if f.u64[3] - q == 6
    if b[q + 2] == 58
      tm = (b[q] - 48) * 600 + (b[q + 1] - 48) * 60 + (b[q + 3] - 48) * 10 + b[q + 4] - 48
      if tm < 0
        tm = 0 - 1
      end
      if tm >= 1440
        tm = 0 - 1
      end
    end
  end
  rmd_iset(i, RMD_I_TIME, tm)
  c = b[f.u64[3]]
  rep = 0
  if c == 100
    rep = 1
  end
  if c == 119
    rep = 2
  end
  if c == 109
    rep = 3
  end
  if c == 121
    rep = 4
  end
  rmd_iset(i, RMD_I_REP, rep)
  rmd_iset(i, RMD_I_PRI, clamp(b[f.u64[4]] - 48, 0, 3))
  q = f.u64[5]
  rmd_iset(i, RMD_I_LIST, rmd_list(b, q, f.u64[6] - 1 - q))
  q = f.u64[6]
  m = imin(e - q, RMD_TCAP)
  x = static RMD_T
  for k 0 m
    x[i * 80 + k] = b[q + k]
  end
  rmd_iset(i, RMD_I_LEN, m)
endfn

fn rmd_parse n:i64
  b = static RMD_B
  rmd_gset(0, 0)
  ; the first list is always there, under the name the system gives it
  a = static ATB
  l = static RMD_L
  m = atext(AT_RMD_L0)
  for i 0 m
    l[i] = a[i]
  end
  rmd_gset(16, m)
  rmd_gset(1, 1)
  p = 0
  while p < n
    e = evd_eol(b, n, p)
    if e > p
      if b[p] != 35
        rmd_line(p, e)
      end
    end
    p = e + 1
  end
endfn

fn rmd_read
  ino = evd_path(AT_RMD_PATH)
  b = static RMD_B
  n = evd_load(ino, b, 24576)
  rmd_parse(n)
  rmd_gset(2, evd_ver(ino))
  rmd_gset(3, 0)
endfn

; app string k at place n of the file; returns the place after it
fn rmd_puts n:i64 k:i64 -> i64
  b = static RMD_B
  a = static ATB
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn

; the name of list k at place n of buffer b; returns the place after it
fn rmd_putl b:buf n:i64 k:i64 -> i64
  l = static RMD_L
  m = rmd_g(16 + k)
  for i 0 m
    b[n + i] = l[k * 24 + i]
  end
  ret n + m
endfn

fn rmd_pack -> i64
  b = static RMD_B
  x = static RMD_T
  n = rmd_puts(0, AT_RMD_HEAD)
  b[n] = 10
  n = rmd_puts(n + 1, AT_RMD_LISTS)
  nl = rmd_g(1)
  for k 0 nl
    b[n] = 124
    n = rmd_putl(b, n + 1, k)
  end
  b[n] = 10
  n += 1
  cnt = rmd_g(0)
  for i 0 cnt
    b[n] = 48 + rmd_i(i, RMD_I_DONE)
    b[n + 1] = 124
    n += 2
    d = rmd_i(i, RMD_I_DAY)
    if d >= 0
      evd_stamp(b, n, d)
      n += 10
    else
      b[n] = 45
      n += 1
    end
    b[n] = 124
    n += 1
    tm = rmd_i(i, RMD_I_TIME)
    if tm >= 0
      b[n] = 48 + tm / 600
      b[n + 1] = 48 + tm / 60 % 10
      b[n + 2] = 58
      b[n + 3] = 48 + tm % 60 / 10
      b[n + 4] = 48 + tm % 10
      n += 5
    else
      b[n] = 45
      n += 1
    end
    b[n] = 124
    ; - d w m y
    b[n + 1] = (0x796d77642d >> (rmd_i(i, RMD_I_REP) * 8)) & 255
    b[n + 2] = 124
    b[n + 3] = 48 + rmd_i(i, RMD_I_PRI)
    b[n + 4] = 124
    n = rmd_putl(b, n + 5, rmd_i(i, RMD_I_LIST))
    b[n] = 124
    n += 1
    m = rmd_i(i, RMD_I_LEN)
    for k 0 m
      b[n + k] = x[i * 80 + k]
    end
    n += m
    b[n] = 10
    n += 1
  end
  ret n
endfn

fn rmd_write win:i64
  rmd_gset(3, 0)
  ino = evd_make(AT_RMD_PATH, AT_RMD_DIR, AT_RMD_FILE, VKIND_FILE)
  n = rmd_pack()
  b = static RMD_B
  if evd_save(ino, b, n) == 0
    rmd_say(win, AT_RMD_NOROOM)
    ret
  end
  rmd_gset(2, evd_ver(ino))
endfn

; ---------------------------------------------------------------- what a view shows
fn rmd_in view:i64 i:i64 -> i64
  done = rmd_i(i, RMD_I_DONE)
  d = rmd_i(i, RMD_I_DAY)
  if view >= 4
    if rmd_i(i, RMD_I_LIST) == view - 4
      ret 1
    end
    ret 0
  end
  if view == 3
    ret done
  end
  if done != 0
    ret 0
  end
  if view == 2
    ret 1
  end
  if d < 0
    ret 0
  end
  if view == 0
    if d > rmd_today()
      ret 0
    end
  end
  ret 1
endfn

; how many a view counts: what is still to do in it (in Done: what is done)
fn rmd_count view:i64 -> i64
  c = 0
  cnt = rmd_g(0)
  for i 0 cnt
    if rmd_in(view, i) != 0
      if view == 3
        c += 1
      else
        if rmd_i(i, RMD_I_DONE) == 0
          c += 1
        end
      end
    end
  end
  ret c
endfn

; the reminders of a view into RMD_X: what is still to do first, then by day and time (those without a day last), then the more
; pressing first; returns how many. rmd_at gives one
fn rmd_build view:i64 -> i64
  x = static RMD_X
  n = 0
  cnt = rmd_g(0)
  for i 0 cnt
    if rmd_in(view, i) != 0
      d = rmd_i(i, RMD_I_DAY)
      if d < 0
        d = 0xfffff
      end
      tm = rmd_i(i, RMD_I_TIME)
      if tm < 0
        tm = 1440
      end
      key = (((rmd_i(i, RMD_I_DONE) << 20 | d) << 11 | tm) << 2 | (3 - rmd_i(i, RMD_I_PRI))) << 8 | i
      j = n
      while j > 0
        if x.u64[j - 1] <= key
          break
        end
        x.u64[j] = x.u64[j - 1]
        j -= 1
      end
      x.u64[j] = key
      n += 1
    end
  end
  ret n
endfn
fn rmd_at j:i64 -> i64
  x = static RMD_X
  ret x.u64[j] & 255
endfn

; 1 when it should have been done by now
fn rmd_late i:i64 -> i64
  if rmd_i(i, RMD_I_DONE) != 0
    ret 0
  end
  d = rmd_i(i, RMD_I_DAY)
  if d < 0
    ret 0
  end
  t = rmd_today()
  if d < t
    ret 1
  end
  if d == t
    tm = rmd_i(i, RMD_I_TIME)
    if tm >= 0
      if tm < evd_now()
        ret 1
      end
    end
  end
  ret 0
endfn

; app string k at place n of RMD_S; returns the place after it
fn rmd_lab n:i64 k:i64 -> i64
  s = static RMD_S
  a = static ATB
  m = atext(k)
  for i 0 m
    s[n + i] = a[i]
  end
  ret n + m
endfn

; day d in words into RMD_S from place n: "Today", "Tomorrow", "31 Dec", "31 Dec 2027"; returns the place after it
fn rmd_dayw n:i64 d:i64 -> i64
  s = static RMD_S
  t = rmd_today()
  if d == t
    ret rmd_lab(n, AT_RMD_TODAY)
  end
  if d == t + 1
    ret rmd_lab(n, AT_RMD_TOMORROW)
  end
  if d == t - 1
    ret rmd_lab(n, AT_RMD_YESTERDAY)
  end
  v = evd_ymd(d)
  n = uw_itoa(s, n, v % 100)
  s[n] = 32
  n = rmd_lab(n + 1, AT_RMD_MO1 + v / 100 % 100 - 1)
  if v / 10000 != evd_ymd(t) / 10000
    s[n] = 32
    n = uw_itoa(s, n + 1, v / 10000)
  end
  ret n
endfn

; when reminder i is due, in words, into RMD_S; returns the length, 0 when it has no day and no time
fn rmd_when i:i64 -> i64
  s = static RMD_S
  n = 0
  d = rmd_i(i, RMD_I_DAY)
  if d >= 0
    n = rmd_dayw(0, d)
  end
  tm = rmd_i(i, RMD_I_TIME)
  if tm >= 0
    if n > 0
      s[n] = 32
      n += 1
    end
    n = evd_hm(s, n, tm)
  end
  ret n
endfn

; ---------------------------------------------------------------- changes
fn rmd_remove win:i64 i:i64
  cnt = rmd_g(0)
  if i < 0
    ret
  end
  if i >= cnt
    ret
  end
  m = static RMD_M
  x = static RMD_T
  last = cnt - 1
  for k i last
    for j 0 7
      m.u64[k * 7 + j] = m.u64[k * 7 + 7 + j]
    end
    for j 0 80
      x[k * 80 + j] = x[k * 80 + 80 + j]
    end
  end
  rmd_gset(0, cnt - 1)
  as_set(win, RMD_SEL, 0)
  as_set(win, RMD_DUE, 0)
  if as_get(win, RMD_MODE) == 1
    as_set(win, RMD_MODE, 0)
    as_set(win, RMD_FN, 0)
  end
  rmd_touch()
endfn

; tick it off, or back on. One that comes round again moves to its next day after today instead
fn rmd_done win:i64 i:i64
  if i < 0
    ret
  end
  rep = rmd_i(i, RMD_I_REP)
  if rmd_i(i, RMD_I_DONE) != 0
    rmd_iset(i, RMD_I_DONE, 0)
    rmd_touch()
    ret
  end
  if rep == 0
    rmd_iset(i, RMD_I_DONE, 1)
    rmd_touch()
    ret
  end
  t = rmd_today()
  d = rmd_i(i, RMD_I_DAY)
  if d < 0
    d = t
  end
  for k 0 4000
    if rep == 1
      d += 1
    end
    if rep == 2
      d += 7
    end
    if rep == 3
      d = evd_months(d, 1)
    end
    if rep == 4
      d = evd_months(d, 12)
    end
    if d > t
      break
    end
  end
  rmd_iset(i, RMD_I_DAY, d)
  rmd_touch()
endfn

; Enter in the field
fn rmd_enter win:i64
  f = static RMD_F
  x = static RMD_T
  at = win * 96
  n = as_get(win, RMD_FN)
  mode = as_get(win, RMD_MODE)
  view = as_get(win, RMD_VIEW)
  if n == 0
    if mode != 0
      as_set(win, RMD_MODE, 0)
    else
      rmd_say(win, AT_RMD_TYPE)
    end
    ret
  end
  if mode == 2
    nl = rmd_g(1)
    k = rmd_list(f, at, n)
    if k == 0
      if nl >= RMD_NL
        rmd_say(win, AT_RMD_LFULL)
        ret
      end
    end
    as_set(win, RMD_VIEW, 4 + k)
    as_set(win, RMD_SEL, 0)
    as_set(win, RMD_TOP, 0)
    as_set(win, RMD_MODE, 0)
    as_set(win, RMD_FN, 0)
    as_set(win, RMD_FC, 0)
    rmd_touch()
    ret
  end
  i = as_get(win, RMD_SEL) - 1
  if mode == 0
    i = rmd_g(0)
    if i >= RMD_MAX
      rmd_say(win, AT_RMD_FULL)
      ret
    end
    rmd_gset(0, i + 1)
    for k 0 7
      rmd_iset(i, k, 0)
    end
    rmd_iset(i, RMD_I_DAY, 0 - 1)
    rmd_iset(i, RMD_I_TIME, 0 - 1)
    if view < 2
      rmd_iset(i, RMD_I_DAY, rmd_today())
    end
    if view >= 4
      rmd_iset(i, RMD_I_LIST, view - 4)
    end
    if view == 3
      as_set(win, RMD_VIEW, 2)
    end
    as_set(win, RMD_SEL, i + 1)
  end
  if i < 0
    ret
  end
  n = imin(n, RMD_TCAP)
  for k 0 n
    x[i * 80 + k] = f[at + k]
  end
  rmd_iset(i, RMD_I_LEN, n)
  as_set(win, RMD_MODE, 0)
  as_set(win, RMD_FN, 0)
  as_set(win, RMD_FC, 0)
  rmd_touch()
endfn

; the words of the chosen reminder into the field, to change them
fn rmd_edit win:i64
  i = as_get(win, RMD_SEL) - 1
  if i < 0
    rmd_say(win, AT_RMD_PICK)
    ret
  end
  f = static RMD_F
  x = static RMD_T
  n = rmd_i(i, RMD_I_LEN)
  for k 0 n
    f[win * 96 + k] = x[i * 80 + k]
  end
  as_set(win, RMD_FN, n)
  as_set(win, RMD_FC, n)
  as_set(win, RMD_MODE, 1)
endfn

; take list k away: what was in it goes to the first list
fn rmd_unlist win:i64 k:i64
  if k < 1
    rmd_say(win, AT_RMD_OWN)
    ret
  end
  nl = rmd_g(1)
  if k >= nl
    ret
  end
  cnt = rmd_g(0)
  for i 0 cnt
    l = rmd_i(i, RMD_I_LIST)
    if l == k
      rmd_iset(i, RMD_I_LIST, 0)
    end
    if l > k
      rmd_iset(i, RMD_I_LIST, l - 1)
    end
  end
  t = static RMD_L
  last = nl - 1
  for j k last
    for q 0 24
      t[j * 24 + q] = t[j * 24 + 24 + q]
    end
    rmd_gset(16 + j, rmd_g(17 + j))
  end
  rmd_gset(1, nl - 1)
  as_set(win, RMD_VIEW, 4)
  as_set(win, RMD_SEL, 0)
  rmd_touch()
endfn

; ---------------------------------------------------------------- the window
fn rmd_init win:i64
  for k 0 16
    as_set(win, k, 0)
  end
  rmd_read()
  if rmd_count(0) == 0
    as_set(win, RMD_VIEW, 2)
  end
endfn

fn rmd_leave win:i64
  if rmd_g(3) != 0
    rmd_write(win)
  end
endfn

fn rmd_unsaved win:i64 -> i64
  if rmd_g(3) != 0
    ret 1
  end
  ret 0
endfn

fn rmd_tick win:i64
  t = as_get(win, RMD_MSGT)
  if t > 0
    as_set(win, RMD_MSGT, t - 1)
  end
  d = rmd_g(3)
  if d == 1
    rmd_write(win)
  end
  if d > 1
    rmd_gset(3, d - 1)
  end
  if d == 0
    if evd_ver(evd_path(AT_RMD_PATH)) != rmd_g(2)
      rmd_read()
      as_set(win, RMD_SEL, 0)
      as_set(win, RMD_DUE, 0)
      if as_get(win, RMD_VIEW) >= 4 + rmd_g(1)
        as_set(win, RMD_VIEW, 2)
      end
    end
  end
  ; a new minute: is something due in it?
  day = rmd_today()
  now = evd_now()
  key = day * 1440 + now + 1
  if key != as_get(win, RMD_RANG)
    as_set(win, RMD_RANG, key)
    cnt = rmd_g(0)
    for i 0 cnt
      if rmd_i(i, RMD_I_DONE) == 0
        if rmd_i(i, RMD_I_DAY) == day
          if rmd_i(i, RMD_I_TIME) == now
            as_set(win, RMD_DUE, i + 1)
            sys_set(SYS_SNDGO, 1)
          end
        end
      end
    end
  end
endfn

; the chosen reminder moves up (d -1) or down (1) the list that shows
fn rmd_step win:i64 d:i64
  n = rmd_build(as_get(win, RMD_VIEW))
  if n == 0
    ret
  end
  sel = as_get(win, RMD_SEL) - 1
  at = 0 - 1
  for j 0 n
    if rmd_at(j) == sel
      at = j
    end
  end
  if at < 0
    at = 0
    if d < 0
      at = n - 1
    end
  else
    at = clamp(at + d, 0, n - 1)
  end
  as_set(win, RMD_SEL, rmd_at(at) + 1)
endfn

fn rmd_key win:i64 c:i64 mods:i64
  sel = as_get(win, RMD_SEL) - 1
  n = as_get(win, RMD_FN)
  if mods & 4 != 0
    if c == 100
      rmd_done(win, sel)
      ret
    end
    if c == 101
      rmd_edit(win)
      ret
    end
  end
  if c == 13
    rmd_enter(win)
    ret
  end
  if c == 27
    if n == 0
      if as_get(win, RMD_MODE) == 0
        as_set(win, RMD_SEL, 0)
      end
    end
    as_set(win, RMD_FN, 0)
    as_set(win, RMD_FC, 0)
    as_set(win, RMD_MODE, 0)
    ret
  end
  if c == 202
    rmd_step(win, 0 - 1)
    ret
  end
  if c == 203
    rmd_step(win, 1)
    ret
  end
  if c == 127
    if n == 0
      rmd_remove(win, sel)
      ret
    end
  end
  f = static RMD_F
  at = win * 96
  s = slice f at 96
  cap = RMD_TCAP
  if as_get(win, RMD_MODE) == 2
    cap = 20
    ; a bar parts the fields of a line in the file
    if c == 124
      ret
    end
  end
  r = evd_edit(s, n << 16 | as_get(win, RMD_FC), cap, c, mods)
  as_set(win, RMD_FN, r >> 16)
  as_set(win, RMD_FC, r & 65535)
endfn

; a press on one of the controls under the list, for reminder i
fn rmd_ctl win:i64 hit:i64 i:i64
  d = rmd_i(i, RMD_I_DAY)
  tm = rmd_i(i, RMD_I_TIME)
  if hit == 20
    if d < 0
      d = rmd_today() + 1
    end
    rmd_iset(i, RMD_I_DAY, imax(d - 1, 0))
  end
  if hit == 21
    if d < 0
      d = rmd_today() - 1
    end
    rmd_iset(i, RMD_I_DAY, d + 1)
  end
  if hit == 22
    rmd_iset(i, RMD_I_DAY, rmd_today())
  end
  if hit == 23
    rmd_iset(i, RMD_I_DAY, 0 - 1)
  end
  if hit == 24
    if tm < 0
      tm = 555
    end
    rmd_iset(i, RMD_I_TIME, (tm + 1425) % 1440)
  end
  if hit == 25
    if tm < 0
      tm = 525
    end
    rmd_iset(i, RMD_I_TIME, (tm + 15) % 1440)
  end
  if hit == 26
    if tm < 0
      rmd_iset(i, RMD_I_TIME, 540)
    else
      rmd_iset(i, RMD_I_TIME, 0 - 1)
    end
  end
  if hit == 27
    rmd_iset(i, RMD_I_REP, (rmd_i(i, RMD_I_REP) + 1) % 5)
  end
  if hit == 28
    rmd_iset(i, RMD_I_PRI, (rmd_i(i, RMD_I_PRI) + 1) % 4)
  end
  if hit == 29
    rmd_iset(i, RMD_I_LIST, (rmd_i(i, RMD_I_LIST) + 1) % rmd_g(1))
  end
  rmd_touch()
endfn

fn rmd_click win:i64 hit:i64 x:i64 y:i64
  sel = as_get(win, RMD_SEL) - 1
  if hit == 1
    rmd_enter(win)
  end
  if hit == 2
    as_set(win, RMD_DUE, 0)
  end
  if hit >= 20
    if hit < 30
      if sel >= 0
        rmd_ctl(win, hit, sel)
      end
    end
  end
  if hit == 30
    rmd_edit(win)
  end
  if hit == 31
    rmd_remove(win, sel)
  end
  if hit >= 40
    if hit < 60
      as_set(win, RMD_VIEW, hit - 40)
      as_set(win, RMD_SEL, 0)
      as_set(win, RMD_TOP, 0)
      if as_get(win, RMD_MODE) != 0
        as_set(win, RMD_MODE, 0)
        as_set(win, RMD_FN, 0)
        as_set(win, RMD_FC, 0)
      end
    end
  end
  if hit == 60
    as_set(win, RMD_MODE, 2)
    as_set(win, RMD_FN, 0)
    as_set(win, RMD_FC, 0)
  end
  if hit == 61
    rmd_unlist(win, as_get(win, RMD_VIEW) - 4)
  end
  if hit >= 100
    n = rmd_build(as_get(win, RMD_VIEW))
    j = as_get(win, RMD_TOP) + (hit - 100) % 100
    if j < n
      i = rmd_at(j)
      as_set(win, RMD_SEL, i + 1)
      if hit < 200
        rmd_done(win, i)
      end
    end
  end
endfn

; a number with its right edge at rx
fn rmd_numr rx:i64 y:i64 v:i64 col:i64
  s = static RMD_S
  n = uw_itoa(s, 0, v)
  t = slice s 0 n
  dsr(F_SMALL, rx, y, t, col)
endfn

; the views and the lists at the left: 216 wide
fn rmd_side win:i64 x:i64 y:i64 sw:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  l = static RMD_L
  view = as_get(win, RMD_VIEW)
  top = y + TITLEH + 12
  nl = rmd_g(1)
  rows = 4 + nl
  ry = top
  for r 0 rows
    if r == 4
      sep(x + 16, ry + 5, sw - 33)
      ry += 12
    end
    on = 0
    if r == view
      on = 1
    end
    row_bg(x + 16, ry, sw - 33, 34, on)
    if r < 4
      ; a clock, an arrow, the grid, a tick
      ic((0x34163518 >> (r * 8)) & 255, x + 24, ry + 8, 18, pu_ink(PU_ROSE))
      dk(F_BODY, x + 52, ry + 6, AT_RMD_V0 + r, ink)
    else
      rrect(x + 28, ry + 12, 10, 10, pk(5, pu_bar((r - 4) % 8), 256))
      k = r - 4
      at = k * 24
      m = rmd_g(16 + k)
      t = slice l at m
      dtf(F_BODY, x + 52, ry + 6, t, fit(sw - 109, ink))
    end
    c = rmd_count(r)
    if c > 0
      rmd_numr(x + sw - 27, ry + 8, c, mut)
    end
    hit(40 + r, x + 16, ry, sw - 33, 34)
    ry += 36
  end
  btni(60, x + 16, y + h - 52, sw - 33, 28 << 16 | AT_RMD_NEWLIST)
  rrect(x + sw - 1, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
endfn

; row j of the list: reminder i at (x, y), w wide
fn rmd_row win:i64 i:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  tx = static RMD_T
  s = static RMD_S
  done = rmd_i(i, RMD_I_DONE)
  on = 0
  if as_get(win, RMD_SEL) == i + 1
    on = 1
  end
  row_bg(x, y, w, 40, on)
  ; the circle
  col = pu_bar(PU_ROSE)
  rrect(x + 10, y + 9, 22, 22, pk(11, col, 256))
  if done != 0
    ic(52, x + 13, y + 12, 16, 0xffffff)
  else
    rrect(x + 12, y + 11, 18, 18, pk(9, th_card(), 256))
  end
  ; when, at the right
  rx = x + w - 12
  pri = rmd_i(i, RMD_I_PRI)
  n = rmd_when(i)
  if rmd_i(i, RMD_I_REP) != 0
    ic(51, rx - 16, y + 12, 16, mut)
    rx -= 22
  end
  ww = 0
  if n > 0
    t = slice s 0 n
    wc = mut
    if rmd_late(i) != 0
      wc = th_acc_text()
    end
    ww = dtw(F_SMALL, t)
    dsr(F_SMALL, rx, y + 10, t, wc)
    rx -= ww + 10
  end
  ; how pressing: one to three marks before the words
  wx = x + 44
  for k 0 pri
    rrect(wx, y + 11, 4, 13, pk(2, th_acc(), 256))
    rrect(wx, y + 26, 4, 4, pk(2, th_acc(), 256))
    wx += 7
  end
  if pri > 0
    wx += 5
  end
  m = rmd_i(i, RMD_I_LEN)
  at = i * 80
  t = slice tx at m
  wc = ink
  if done != 0
    wc = mut
  end
  ww = dtf(F_BODY, wx, y + 9, t, fit(rx - wx - 8, wc))
  if done != 0
    rrect(wx, y + 20, imin(ww, rx - wx - 8), 1, pk(0, mut, 256))
  end
endfn

; the controls for the chosen reminder, two rows from (x, y)
fn rmd_ctls win:i64 i:i64 x:i64 y:i64
  s = static RMD_S
  mut = th_muted()
  ; the day
  s[120] = 45
  s[121] = 43
  mi = slice s 120 1
  pl = slice s 121 1
  btns(20, x, y, 36, mi)
  d = rmd_i(i, RMD_I_DAY)
  n = rmd_lab(0, AT_RMD_NODAY)
  if d >= 0
    n = rmd_dayw(0, d)
  end
  t = slice s 0 n
  edged(x + 44, y, 150, 36, 8)
  wc = th_ink()
  if d < 0
    wc = mut
  end
  dsc(F_BTN, x + 44, y + 8, t, fit(150, wc))
  btns(21, x + 202, y, 36, pl)
  btn(22, x + 246, y, 80, AT_RMD_TODAY)
  btn(23, x + 334, y, 90, AT_RMD_CLEAR)
  ; the time: a press on it sets nine o'clock, or takes it away
  btns(24, x + 444, y, 36, mi)
  tm = rmd_i(i, RMD_I_TIME)
  n = rmd_lab(0, AT_RMD_NOTIME)
  if tm >= 0
    n = evd_hm(s, 0, tm)
  end
  t = slice s 0 n
  btns(26, x + 488, y, 104, t)
  btns(25, x + 600, y, 36, pl)
  y += 44
  btn(27, x, y, 150, AT_RMD_R0 + rmd_i(i, RMD_I_REP))
  btn(28, x + 158, y, 130, AT_RMD_P0 + rmd_i(i, RMD_I_PRI))
  n = rmd_putl(s, 0, rmd_i(i, RMD_I_LIST))
  t = slice s 0 n
  btns(29, x + 296, y, 150, t)
  btni(30, x + 454, y, 80, 5 << 16 | AT_RMD_EDIT)
  btni(31, x + 542, y, 94, 31 << 16 | AT_RMD_DEL)
endfn

; the field, the title and the list: from x, w wide
fn rmd_main win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  f = static RMD_F
  l = static RMD_L
  tx = static RMD_T
  view = as_get(win, RMD_VIEW)
  mode = as_get(win, RMD_MODE)
  top = y + TITLEH + 12
  fl = as_get(win, RMD_FN)
  at = win * 96
  fs = slice f at fl
  evd_field(x, top, w - 98, fs, as_get(win, RMD_FC) << 1 | 1)
  if fl == 0
    k = AT_RMD_NEW
    if mode == 2
      k = AT_RMD_LISTNAME
    end
    fm_word(F_SMALL, x + 20, top + 9, k, fit(imax(w - 126, 0), mut))
  end
  k = AT_RMD_ADD
  if mode == 1
    k = AT_RMD_SAVE
  end
  hot_set(1)
  btn(1, x + w - 90, top, 90, k)
  ; the title, or what is due now
  ty = top + 50
  due = as_get(win, RMD_DUE) - 1
  if due >= 0
    rrect(x, ty - 2, w, 36, pk(8, pu_tint(PU_ROSE), 256))
    a = dk(F_BODY, x + 12, ty + 5, AT_RMD_DUE, pu_ink(PU_ROSE))
    m = rmd_i(due, RMD_I_LEN)
    at = due * 80
    t = slice tx at m
    dtf(F_BODY, x + 22 + a, ty + 5, t, fit(w - a - 110, ink))
    btn(2, x + w - 70, ty - 2, 70, AT_RMD_OK)
  else
    if view < 4
      a = dk(F_ROWT, x, ty, AT_RMD_V0 + view, ink)
    else
      k = view - 4
      at = k * 24
      m = rmd_g(16 + k)
      t = slice l at m
      a = dt(F_ROWT, x, ty, t, ink)
      if k > 0
        btn(61, x + w - 130, ty - 4, 130, AT_RMD_DELLIST)
      end
    end
    if as_get(win, RMD_MSGT) > 0
      rx = x + w
      if view > 4
        rx -= 140
      end
      dkr(F_SMALL, rx, ty + 6, as_get(win, RMD_MSG), th_acc_text())
    end
  end
  sep(x, ty + 38, w)
  ; the list
  ly = ty + 46
  low = y + h - 110
  vis = imax((low - ly) / 42, 1)
  as_set(win, RMD_VIS, vis)
  n = rmd_build(view)
  sel = as_get(win, RMD_SEL) - 1
  sj = 0 - 1
  for j 0 n
    if rmd_at(j) == sel
      sj = j
    end
  end
  tp = as_get(win, RMD_TOP)
  if sj >= 0
    tp = uw_scroll_to(tp, sj, vis, n)
  end
  tp = clamp(tp, 0, imax(n - vis, 0))
  as_set(win, RMD_TOP, tp)
  for r 0 vis
    j = tp + r
    if j < n
      ry = ly + r * 42
      rmd_row(win, rmd_at(j), x, ry, w)
      hit(200 + r, x, ry, w, 40)
      hit(100 + r, x + 4, ry + 3, 34, 34)
    end
  end
  if n == 0
    dk(F_BODY, x, ly + 10, AT_RMD_NONE, mut)
  end
  if n > vis
    ; how far down the list shows
    bh = imax((low - ly) * vis / n, 24)
    rrect(x + w + 6, ly + (low - ly - bh) * tp / imax(n - vis, 1), 4, bh, pk(2, mut, 120))
  end
  sep(x, low + 4, w)
  if sj >= 0
    rmd_ctls(win, sel, x, low + 16)
  else
    fm_word(F_SMALL, x, low + 20, AT_RMD_KEYS, fit(w, mut))
  end
endfn

fn rmd_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ; a reminder that is gone (the file changed) is not chosen any more
  if as_get(win, RMD_SEL) > rmd_g(0)
    as_set(win, RMD_SEL, 0)
  end
  if as_get(win, RMD_DUE) > rmd_g(0)
    as_set(win, RMD_DUE, 0)
  end
  fm_beside(A_REMINDERS << 16 | 217, win, x, y, w, h)
  i = fm_at(1)
  if fm_w(i) != 0
    rmd_side(win, fm_x(i), y, fm_w(i), h)
  end
  i = fm_at(2)
  if fm_w(i) != 0
    rmd_main(win, fm_x(i) + 19, y, fm_w(i) - 43, h)
  end
endfn

; what is there again when it is opened the next time (apps/keep.p): the view, and a reminder that is being typed
fn rmd_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  kp_cell(win, RMD_VIEW, 0, 3 + RMD_NL)
  b = static RMD_F
  at = win * 96
  s = slice b at 96
  v = as_get(win, RMD_FN)
  if as_get(win, RMD_MODE) != 0
    v = 0
  end
  n = kp_bytes(s, v)
  if kp_back() != 0
    as_set(win, RMD_FN, n)
    as_set(win, RMD_FC, n)
    if as_get(win, RMD_VIEW) >= 4 + rmd_g(1)
      as_set(win, RMD_VIEW, 2)
    end
  end
endfn
