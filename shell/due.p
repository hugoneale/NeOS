; shell/due.p: what is due while its app is closed. Reminders and the Clock are programs, and a program hears nothing once its
; window is closed, so the desktop looks for them: when the minute changes it reads Documents/Reminders.txt and Documents/Clock.txt
; (the formats are in pkg/reminders and pkg/clock), and what falls due in that minute sounds the system's chime and stands in
; the bell until it is pressed, which opens the app. An alarm chimes again every ten seconds for five minutes or until then;
; a reminder chimes once. While the app's own window is open it says so itself, and this keeps out of it.
; "Done" on the card of a reminder ticks it off in its file, or moves one that comes back to its next day; "Later" brings it back in ten
; minutes (DUE_L). While the app's window is open the file is the app's alone. A file that is missing, longer than DUE_CAP or not in the form it expects is passed over.
; While nobody is signed in the chime still sounds; the words are shown only on the desktop (note_kind in shell/notes.p).
; An alarm for once carries its day (alarm|07:30|1|o2026-12-31|label), so it rings on that day alone. A timer that runs is a
; line of the Clock's file, timer|end tick|day|time: it rings when the ticks reach its end or the clock passes its minute,
; whichever comes first, and one whose minute was long past when the line was first seen (left from before a restart) does not.
const SYS_DUE 50
const DUE_MAX 8
const DUE_SLOT 96
const DUE_CAP 32768
const DUE_APP_CLOCK 32
const DUE_APP_REM 34
; DUE_G: 0 how many are waiting, 1 the minute last looked at (day * 1440 + minute, + 1), 2 the tick alarms last chimed again,
; 3 the tick the timer's line was last looked for, 4 the Clock's file as it was then (inode * 2^32 + version + 1), 5 the tick
; the timer ends at (0 none), 6 the minute its end falls in (counted from 1970), 7 1 when it has rung or is not to ring
; 8 how many there have been
static DUE_G 128
; a slot: byte 0 kind (1 reminder, 2 alarm, 3 timer), 1 length of the words, 2 chimes left, 8.. the words, 88.. its number
static DUE_Q 768
static DUE_B 32768

fn due_count -> i64
  g = static DUE_G
  ret g.u64[0]
endfn

; the kind of the i-th one waiting (0 none), its number, which it keeps, and its words into dst; returns the length
fn due_kind i:i64 -> i64
  if i u>= due_count()
    ret 0
  end
  q = static DUE_Q
  ret q[i * DUE_SLOT]
endfn
fn due_no i:i64 -> i64
  q = static DUE_Q
  ret q.u64[i * DUE_SLOT / 8 + 11]
endfn
fn due_find no:i64 -> i64
  n = due_count()
  for i 0 n
    if due_no(i) == no
      ret i
    end
  end
  ret 0 - 1
endfn
fn due_words i:i64 dst:buf -> i64
  if due_kind(i) == 0
    ret 0
  end
  q = static DUE_Q
  at = i * DUE_SLOT
  n = imin(q[at + 1], len(dst))
  for k 0 n
    dst[k] = q[at + 8 + k]
  end
  ret n
endfn

; the i-th one has been seen: the others move up
fn due_drop i:i64
  g = static DUE_G
  q = static DUE_Q
  n = g.u64[0]
  if i u>= n
    ret
  end
  last = n * DUE_SLOT
  k = (i + 1) * DUE_SLOT
  while k < last
    q[k - DUE_SLOT] = q[k]
    k += 1
  end
  g.u64[0] = n - 1
  sys_set(SYS_DUE, n - 1)
endfn
fn due_app kind:i64 -> i64
  if kind >= 2
    ret DUE_APP_CLOCK
  end
  ret DUE_APP_REM
endfn

; its app comes to the front, and it leaves the bell
fn due_open i:i64
  k = due_kind(i)
  if k == 0
    ret
  end
  due_drop(i)
  a = due_app(k)
  id = wm_find(a)
  if id == 0
    id = wm_open(a)
  else
    wm_restore(id)
  end
endfn

; ---------------------------------------------------------------- later
; what comes back: slots as in DUE_Q, the minute it comes back at (day * 1440 + minute) from byte 88. It is kept with the messages (shell/notes.p)
static DUE_L 768
const DUE_WAIT 10
fn due_minute -> i64
  hm = gget(G_HM)
  now = 581
  if hm != 0
    now = (hm - 1) / 100 * 60 + (hm - 1) % 100
  end
  ret imax(gget(G_DAY) - 1, 0) * 1440 + now
endfn
; the i-th one is put off; the oldest gives way when eight are put off
fn due_later i:i64
  kind = due_kind(i)
  if kind == 0
    ret
  end
  q = static DUE_Q
  l = static DUE_L
  to = 0
  low = 1 << 60
  for k 0 DUE_MAX
    t = l.u64[k * 12 + 11]
    if l[k * DUE_SLOT] == 0
      t = 0
    end
    if t < low
      low = t
      to = k
    end
  end
  for k 0 11
    l.u64[to * 12 + k] = q.u64[i * 12 + k]
  end
  l.u64[to * 12 + 11] = due_minute() + DUE_WAIT
  due_drop(i)
  msg_dirty()
endfn
fn due_back
  l = static DUE_L
  now = due_minute()
  for k 0 DUE_MAX
    if l[k * DUE_SLOT] != 0
      if l.u64[k * 12 + 11] <= now
        kind = l[k * DUE_SLOT]
        n = imin(l[k * DUE_SLOT + 1], 80)
        due_add(kind, l, k * DUE_SLOT + 8, k * DUE_SLOT + 8 + n)
        l[k * DUE_SLOT] = 0
        msg_dirty()
      end
    end
  end
endfn

; ---------------------------------------------------------------- done
; the day after day d (since 1970) that a reminder coming back every day, week, month or year (r: d w m y) falls on next
fn due_next d:i64 r:i64 -> i64
  if r == 100
    ret d + 1
  end
  if r == 119
    ret d + 7
  end
  v = due_ymd(d)
  y = v >> 16
  m = (v >> 8) & 255
  dd = v & 255
  if r == 121
    y += 1
  else
    m += 1
    if m > 12
      m = 1
      y += 1
    end
  end
  ; the 31st of a shorter month is its last day
  while dd > 28
    if due_ymd(due_of(y, m, dd)) == (y << 16 | m << 8 | dd)
      break
    end
    dd -= 1
  end
  ret due_of(y, m, dd)
endfn
fn due_of y:i64 m:i64 d:i64 -> i64
  if m <= 2
    y -= 1
    m += 12
  end
  ret 365 * y + y / 4 - y / 100 + y / 400 + (153 * (m - 3) + 2) / 5 + d - 1 - 719468
endfn
; day d as year << 16 | month << 8 | day
fn due_ymd d:i64 -> i64
  z = d + 719468
  era = z / 146097
  doe = z - era * 146097
  yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  mp = (5 * doy + 2) / 153
  day = doy - (153 * mp + 2) / 5 + 1
  m = mp + 3
  y = yoe + era * 400
  if m > 12
    m -= 12
    y += 1
  end
  ret y << 16 | m << 8 | day
endfn
fn due_put2 b:buf p:i64 v:i64
  b[p] = 48 + v / 10 % 10
  b[p + 1] = 48 + v % 10
endfn
; the i-th one is done. A reminder is ticked off in Reminders.txt: the first line that is not done, has no later day and the same words
fn due_done i:i64
  kind = due_kind(i)
  if kind == 0
    ret
  end
  if kind == 1
    if wm_find(DUE_APP_REM) != 0
      due_open(i)
      ret
    end
    due_tick_off(i)
  end
  due_drop(i)
endfn
static DUE_W 96
fn due_tick_off i:i64
  w = static DUE_W
  m = due_words(i, w)
  n = due_read(AT_DUE_RPATH)
  b = static DUE_B
  today = due_minute() / 1440
  p = 0
  while p < n
    e = p
    while e < n
      if b[e] == 10
        break
      end
      e += 1
    end
    hit = 0
    d = 0
    if e - p >= 20
      if b[p] == 48
        d = due_day(b, p + 2)
        q = due_part(b, p, e, 6)
        if d >= 0
          if d <= today
            if q >= 0
              if e - q >= m
                hit = 1
                ; words longer than a card holds are known by their beginning
                if e - q > m
                  if m < 77
                    hit = 0
                  end
                end
                for k 0 m
                  c = b[q + k]
                  if c < 32
                    c = 32
                  end
                  if c == 127
                    c = 63
                  end
                  if c != w[k]
                    hit = 0
                  end
                end
              end
            end
          end
        end
      end
    end
    if hit != 0
      r = b[p + 19]
      if r == 45
        b[p] = 49
      else
        for k 0 4000
          d = due_next(d, r)
          if d > today
            break
          end
        end
        v = due_ymd(d)
        due_put2(b, p + 2, (v >> 16) / 100)
        due_put2(b, p + 4, (v >> 16) % 100)
        due_put2(b, p + 7, (v >> 8) & 255)
        due_put2(b, p + 10, v & 255)
      end
      a = static ATB
      z = atext(AT_DUE_RPATH)
      s = slice a 0 z
      t = slice b 0 n
      r = afs_write(afs_resolve(1, s), 0, t, n)
      ret
    end
    p = e + 1
  end
endfn

; b[p..e) joins those waiting, and the chime sounds; when all the places are taken the oldest leaves
fn due_add kind:i64 b:buf p:i64 e:i64
  g = static DUE_G
  q = static DUE_Q
  if kind == 1
    ; switched off by the person (shell/notes.p)
    if nsrc(nsrc_row(DUE_APP_REM), 1) == 2
      ret
    end
  end
  if g.u64[0] >= DUE_MAX
    due_drop(0)
  end
  n = g.u64[0]
  at = n * DUE_SLOT
  m = imax(e - p, 0)
  if m > 80
    m = u8_whole(b, e, p, p + 80) - p
  end
  q[at] = kind
  q[at + 1] = m
  q[at + 2] = 0
  if kind >= 2
    q[at + 2] = 30
  end
  for i 0 m
    c = b[p + i]
    ; nothing but letters reaches the bell
    if c < 32
      c = 32
    end
    if c == 127
      c = 63
    end
    q[at + 8 + i] = c
  end
  g.u64[8] = g.u64[8] + 1
  q.u64[at / 8 + 11] = g.u64[8]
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
                ; once, with its day: on that day alone
                if r == 111
                  if p + 25 <= e
                    if b[p + 15] != 124
                      dd = due_day(b, p + 15)
                      if dd >= 0
                        if dd != today
                          ok = 0
                        end
                      end
                    end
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

; about once a second: has the Clock's file changed? Then its timer line is read again (DUE_G 5 to 7)
fn due_timer_look today:i64 now:i64
  g = static DUE_G
  a = static ATB
  n = atext(AT_DUE_CPATH)
  s = slice a 0 n
  ino = afs_resolve(1, s)
  key = 0
  if ino != 0
    key = ino * 4294967296 + vget(ino, V_VER) + 1
  end
  if key == g.u64[4]
    ret
  end
  g.u64[4] = key
  g.u64[5] = 0
  g.u64[7] = 0
  n = due_read(AT_DUE_CPATH)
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
    ; "timer|", the tick, the day, the time
    if e - p >= 24
      if b[p] == 116
        if b[p + 5] == 124
          q = p + 6
          v = 0
          good = 1
          while q < e
            c = b[q]
            if c == 124
              break
            end
            if c < 48
              good = 0
            end
            if c > 57
              good = 0
            end
            if q - p > 22
              good = 0
            end
            if good == 0
              break
            end
            v = v * 10 + c - 48
            q += 1
          end
          if q + 17 > e
            good = 0
          end
          if good != 0
            dd = due_day(b, q + 1)
            tm = due_hm(b, q + 12)
            if dd >= 0
              if tm >= 0
                if v > 0
                  g.u64[5] = v
                  g.u64[6] = dd * 1440 + tm
                  ; left from before a restart, or from a clock that has since been set
                  if today * 1440 + now > g.u64[6] + 1
                    g.u64[7] = 1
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
; machine that counts few ticks misses nothing; nearly always it returns after comparing a few numbers
fn due_tick
  g = static DUE_G
  q = static DUE_Q
  ; an alarm or a timer that still waits chimes again, about every ten seconds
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
      if q[at] >= 2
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
  ; a machine without a clock still counts ticks, and the Clock writes 9:41 on day 0 there (evd_today, evd_now)
  today = imax(d - 1, 0)
  now = 581
  if hm != 0
    now = (hm - 1) / 100 * 60 + (hm - 1) % 100
  end
  ; the timer: its line about once a second, its end at every tick
  far = 1
  if t >= g.u64[3]
    if t - g.u64[3] < 30
      far = 0
    end
  end
  if far != 0
    g.u64[3] = t
    due_back()
    due_timer_look(today, now)
  end
  if g.u64[5] != 0
    if g.u64[7] == 0
      done = 0
      ; the real clock, as the Clock itself counts: the desktop's rounds are fewer on a slow machine and more on a fast one
      if tick_real() >= g.u64[5]
        done = 1
      end
      if today * 1440 + now > g.u64[6]
        done = 1
      end
      if done != 0
        g.u64[7] = 1
        if wm_find(DUE_APP_CLOCK) == 0
          a = static ATB
          m = atext(AT_DUE_TDONE)
          due_add(3, a, 0, m)
        end
      end
    end
  end
  ; reminders and alarms go by the clock alone
  if d == 0
    ret
  end
  if hm == 0
    ret
  end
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
