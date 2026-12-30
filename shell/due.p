; shell/due.p: what is due while its app is closed. Reminders and the Clock are programs, and a program hears nothing once its
; window is closed, so the desktop looks for them: when the minute changes it reads Documents/Reminders.txt and Documents/Clock.txt
; (the formats are in pkg/reminders and pkg/clock), and what falls due in that minute sounds the system's chime and stands in
; the bell until it is pressed, which opens the app. An alarm chimes again every ten seconds for five minutes or until then;
; a reminder chimes once. While the app's own window is open it says so itself, and this keeps out of it.
; It only reads. A file that is missing, longer than DUE_CAP or not in the form it expects is passed over.
; While nobody is signed in the chime still sounds; the words are shown only on the desktop (note_kind in shell/desk.p).
; A timer lives in the Clock's window alone and is not kept in a file, so it cannot sound once the Clock is closed.
const SYS_DUE 50
const DUE_MAX 8
const DUE_SLOT 96
const DUE_CAP 32768
const DUE_APP_CLOCK 32
const DUE_APP_REM 34
; DUE_G: 0 how many are waiting, 1 the minute last looked at (day * 1440 + minute, + 1), 2 the tick of the last look
static DUE_G 24
; a slot: byte 0 kind (1 reminder, 2 alarm), 1 length of the words, 2 chimes left, 8.. the words
static DUE_Q 768
static DUE_B 32768

fn due_count -> i64
  g = static DUE_G
  ret g.u64[0]
endfn

; the kind of the first one waiting (0 none), and its words into dst; returns the length
fn due_first_kind -> i64
  if due_count() == 0
    ret 0
  end
  q = static DUE_Q
  ret q[0]
endfn
fn due_first dst:buf -> i64
  if due_count() == 0
    ret 0
  end
  q = static DUE_Q
  n = imin(q[1], len(dst))
  for i 0 n
    dst[i] = q[8 + i]
  end
  ret n
endfn

; the first one has been seen: the others move up
fn due_dismiss
  g = static DUE_G
  q = static DUE_Q
  n = g.u64[0]
  if n == 0
    ret
  end
  last = n * DUE_SLOT
  for k DUE_SLOT last
    q[k - DUE_SLOT] = q[k]
  end
  g.u64[0] = n - 1
  sys_set(SYS_DUE, n - 1)
endfn

; the first one's app comes to the front, and it leaves the bell
fn due_open
  k = due_first_kind()
  if k == 0
    ret
  end
  due_dismiss()
  a = DUE_APP_REM
  if k == 2
    a = DUE_APP_CLOCK
  end
  id = wm_find(a)
  if id == 0
    id = wm_open(a)
  else
    wm_restore(id)
  end
endfn

; b[p..e) joins those waiting, and the chime sounds; when all the places are taken the oldest leaves
fn due_add kind:i64 b:buf p:i64 e:i64
  g = static DUE_G
  q = static DUE_Q
  if g.u64[0] >= DUE_MAX
    due_dismiss()
  end
  n = g.u64[0]
  at = n * DUE_SLOT
  m = imin(imax(e - p, 0), 80)
  q[at] = kind
  q[at + 1] = m
  q[at + 2] = 0
  if kind == 2
    q[at + 2] = 30
  end
  for i 0 m
    c = b[p + i]
    ; nothing but plain letters reaches the bell
    if c < 32
      c = 32
    end
    if c > 126
      c = 63
    end
    q[at + 8 + i] = c
  end
  g.u64[0] = n + 1
  sys_set(SYS_DUE, n + 1)
  sys_set(SYS_SNDGO, 1)
endfn

; two digits at b[p], or -1
fn due_2 b:buf p:i64 -> i64
  a = b[p] - 48
  c = b[p + 1] - 48
  if a < 0
    ret 0 - 1
  end
  if a > 9
    ret 0 - 1
  end
  if c < 0
    ret 0 - 1
  end
  if c > 9
    ret 0 - 1
  end
  ret a * 10 + c
endfn

; "09:30" at b[p] as minutes of the day, or -1
fn due_hm b:buf p:i64 -> i64
  if b[p + 2] != 58
    ret 0 - 1
  end
  h = due_2(b, p)
  m = due_2(b, p + 3)
  if h < 0
    ret 0 - 1
  end
  if m < 0
    ret 0 - 1
  end
  if h > 23
    ret 0 - 1
  end
  if m > 59
    ret 0 - 1
  end
  ret h * 60 + m
endfn

; "2026-12-31" at b[p] as days since 1970, or -1
fn due_day b:buf p:i64 -> i64
  if b[p + 4] != 45
    ret 0 - 1
  end
  if b[p + 7] != 45
    ret 0 - 1
  end
  y1 = due_2(b, p)
  y2 = due_2(b, p + 2)
  m = due_2(b, p + 5)
  d = due_2(b, p + 8)
  if y1 < 0
    ret 0 - 1
  end
  if y2 < 0
    ret 0 - 1
  end
  if m < 1
    ret 0 - 1
  end
  if d < 1
    ret 0 - 1
  end
  y = y1 * 100 + y2
  if m <= 2
    y -= 1
    m += 12
  end
  ret 365 * y + y / 4 - y / 100 + y / 400 + (153 * (m - 3) + 2) / 5 + d - 1 - 719468
endfn

; the file named by app string k into DUE_B; its length, 0 when it is not there or too long
fn due_read k:i64 -> i64
  a = static ATB
  n = atext(k)
  s = slice a 0 n
  ino = afs_resolve(1, s)
  if ino == 0
    ret 0
  end
  if vfs_kind(ino) != VKIND_FILE
    ret 0
  end
  sz = afs_size(ino)
  if sz <= 0
    ret 0
  end
  if sz > DUE_CAP
    ret 0
  end
  b = static DUE_B
  t = slice b 0 sz
  ret afs_read(ino, 0, t, sz)
endfn

; where the part after the k-th | of the line b[p..e) starts, or -1
fn due_part b:buf p:i64 e:i64 k:i64 -> i64
  q = p
  while q < e
    if k == 0
      ret q
    end
    if b[q] == 124
      k -= 1
    end
    q += 1
  end
  if k == 0
    ret q
  end
  ret 0 - 1
endfn

; done|day|time|again|priority|list|what: due when it is not done, its day is today and its time is this minute
fn due_reminders today:i64 now:i64
  n = due_read(AT_DUE_RPATH)
  b = static DUE_B
  p = 0
  while p < n
    e = p
    while e < n
      if b[e] == 10
        break
      end
      e += 1
    end
    if e - p >= 20
      if b[p] == 48
        if b[p + 1] == 124
          if b[p + 12] == 124
            if b[p + 18] == 124
              if due_day(b, p + 2) == today
                if due_hm(b, p + 13) == now
                  w = due_part(b, p, e, 6)
                  if w >= 0
                    due_add(1, b, w, e)
                  end
                end
              end
            end
          end
        end
      end
    end
    p = e + 1
  end
endfn

; alarm|07:30|1|w|label: on, at this minute, and on a day it is set for (o once, d every day, w weekdays, e weekends)
fn due_alarms today:i64 now:i64
  n = due_read(AT_DUE_CPATH)
  b = static DUE_B
  wd = (today + 3) % 7
  p = 0
  while p < n
    e = p
    while e < n
      if b[e] == 10
        break
      end
      e += 1
    end
    if e - p >= 15
      ; "alarm|" then the time, the switch and the days
      if b[p] == 97
        if b[p + 5] == 124
          if b[p + 11] == 124
            if b[p + 12] == 49
              if due_hm(b, p + 6) == now
                r = b[p + 14]
                ok = 1
                if r == 119
                  if wd > 4
                    ok = 0
                  end
                end
                if r == 101
                  if wd < 5
                    ok = 0
                  end
                end
                if ok != 0
                  w = due_part(b, p, e, 4)
                  if w < 0
                    w = e
                  end
                  if w >= e
                    ; an alarm without a label says its time
                    due_add(2, b, p + 6, p + 11)
                  else
                    due_add(2, b, w, e)
                  end
                end
              end
            end
          end
        end
      end
    end
    p = e + 1
  end
endfn

; from the desktop's tick, up to 30 times a second: it looks at the two files when the minute of the clock changes, so a slow
; machine that counts few ticks misses nothing; nearly always it returns after comparing two numbers
fn due_tick
  g = static DUE_G
  q = static DUE_Q
  ; an alarm that still waits chimes again, about every ten seconds
  t = gget(G_TICK)
  far = 1
  if t >= g.u64[2]
    if t - g.u64[2] < 300
      far = 0
    end
  end
  if far != 0
    g.u64[2] = t
    n = g.u64[0]
    again = 0
    for i 0 n
      at = i * DUE_SLOT
      if q[at] == 2
        if q[at + 2] > 0
          q[at + 2] = q[at + 2] - 1
          again = 1
        end
      end
    end
    if again != 0
      sys_set(SYS_SNDGO, 1)
    end
  end
  d = gget(G_DAY)
  hm = gget(G_HM)
  if d == 0
    ret
  end
  if hm == 0
    ret
  end
  today = d - 1
  now = (hm - 1) / 100 * 60 + (hm - 1) % 100
  stamp = today * 1440 + now + 1
  if g.u64[1] == stamp
    ret
  end
  g.u64[1] = stamp
  ; an app that is open says it itself
  if wm_find(DUE_APP_REM) == 0
    due_reminders(today, now)
  end
  if wm_find(DUE_APP_CLOCK) == 0
    due_alarms(today, now)
  end
endfn
