; pkg/clock: Clock. Four pages: the time here and in other cities, alarms, a timer, and a stopwatch that keeps its last six laps.
; Alarms and the timer ring with the system's sound while the Clock is open: a program that is not running cannot ring.
; Your city, the other cities and the alarms are kept in Documents/Clock.txt, a line each:
;     home|London        city|Tokyo        alarm|07:30|1|w|Wake up      (on 1 or 0; o once, d every day, w weekdays, e weekends)
; An alarm for once that is on carries its day: alarm|07:30|1|o2026-12-31|Wake up. A timer that runs is a line too:
; timer|123456|2026-12-31|07:30, the tick it ends at and the minute that falls in. With both, the desktop can ring what is due
; while the Clock is closed (shell/due.p, which only reads), and the Clock, opened again, takes up the timer where it is and
; switches off the once-only alarm whose day has passed.
; The time in another city is yours moved by the difference of the two cities, summer time on either side counted in by the
; rules of the European Union, North America, south-east Australia and New Zealand; the system's own clock is taken as it is.
; Every name here starts with clk_ (functions) or CLK_ (constants, statics, strings): tools/genapps.py checks it.
; State lives in the window's cells (as_get, as_set: 128 for each window).
const CLK_RUN 0      ; 1 while the stopwatch runs
const CLK_T0 1       ; the tick it was last started at
const CLK_ACC 2      ; ticks counted before that (30 a second)
const CLK_NLAP 3
const CLK_LAP 4      ; 4 to 9: the laps, newest first
const CLK_LAPS 6
const CLK_TAB 12     ; 0 world clock, 1 alarms, 2 timer, 3 stopwatch
const CLK_SEL 13     ; the chosen alarm + 1
const CLK_LC 14      ; the caret in its label
const CLK_PICK 15    ; choosing a city: 1 one to add, 2 your own
const CLK_TSET 16    ; the timer: seconds it is set to
const CLK_TST 17     ; 0 waiting, 1 running, 2 paused
const CLK_TEND 18    ; running: the tick it ends at. Paused: the ticks that are left
const CLK_RING 19    ; what rings: an alarm + 1, or 100 for the timer
const CLK_RINGT 20   ; ticks it has rung
const CLK_MIN 21     ; the minute alarms were last looked at
const CLK_SNZ 22     ; the minute a put-off alarm rings again, and which one + 1
const CLK_SNZA 23
const CLK_MSG 24
const CLK_MSGT 25
const CLK_TW 26      ; the end of the timer as the file has it, 0 when it has none
const CLK_NA 8
const CLK_NC 6
const CLK_CITIES 32
; CLK_G: 0 your city, 1 how many others, 2 to 7 the others, 8 how many alarms, 9 the file as it was read, 10 ticks until it is kept
static CLK_G 128
static CLK_A 256     ; for each alarm: minutes since midnight, on, when (0 once, 1 every day, 2 weekdays, 3 weekends), the length of its label
static CLK_L 256     ; the labels: 32 bytes each
static CLK_Z 256     ; for each city: (minutes ahead of Greenwich + 720) * 16 + its summer time rule
static CLK_F 2048    ; the file
static CLK_P 64
static CLK_B 96

fn clk_g k:i64 -> i64
  t = static CLK_G
  ret t.u64[k]
endfn
fn clk_gset k:i64 v:i64
  t = static CLK_G
  t.u64[k] = v
endfn
fn clk_a i:i64 k:i64 -> i64
  t = static CLK_A
  ret t.u64[i * 4 + k]
endfn
fn clk_aset i:i64 k:i64 v:i64
  t = static CLK_A
  t.u64[i * 4 + k] = v
endfn
fn clk_say win:i64 k:i64
  as_set(win, CLK_MSG, k)
  as_set(win, CLK_MSGT, 100)
endfn
fn clk_touch
  clk_gset(10, 12)
endfn

; ---------------------------------------------------------------- cities
; hours ahead of Greenwich in winter, times 60, and the rule for summer time: 0 none, 1 European Union, 2 North America,
; 3 south-east Australia, 4 New Zealand. In the order of the names (AT_CLK_C0 on)
fn clk_zone i:i64 m:i64 rule:i64
  z = static CLK_Z
  z.u64[i] = (m + 720) * 16 + rule
endfn
fn clk_zones
  clk_zone(0, 0 - 600, 0)
  clk_zone(1, 0 - 480, 2)
  clk_zone(2, 0 - 420, 2)
  clk_zone(3, 0 - 360, 0)
  clk_zone(4, 0 - 360, 2)
  clk_zone(5, 0 - 300, 2)
  clk_zone(6, 0 - 300, 2)
  clk_zone(7, 0 - 180, 0)
  clk_zone(8, 0 - 180, 0)
  clk_zone(9, 0, 0)
  clk_zone(10, 0, 1)
  clk_zone(11, 60, 1)
  clk_zone(12, 60, 1)
  clk_zone(13, 60, 1)
  clk_zone(14, 60, 0)
  clk_zone(15, 120, 0)
  clk_zone(16, 120, 1)
  clk_zone(17, 180, 0)
  clk_zone(18, 180, 0)
  clk_zone(19, 180, 0)
  clk_zone(20, 240, 0)
  clk_zone(21, 300, 0)
  clk_zone(22, 330, 0)
  clk_zone(23, 420, 0)
  clk_zone(24, 480, 0)
  clk_zone(25, 480, 0)
  clk_zone(26, 480, 0)
  clk_zone(27, 480, 0)
  clk_zone(28, 540, 0)
  clk_zone(29, 540, 0)
  clk_zone(30, 600, 3)
  clk_zone(31, 720, 4)
endfn

; the n-th Sunday of month m of year y as a day since 1970; n 0: the last one
fn clk_sunday y:i64 m:i64 n:i64 -> i64
  if n == 0
    m += 1
    if m > 12
      m = 1
      y += 1
    end
    l = evd_days(y * 10000 + m * 100 + 1) - 1
    ret l - (evd_weekday(l) + 1) % 7
  end
  f = evd_days(y * 10000 + m * 100 + 1)
  ret f + 6 - evd_weekday(f) + 7 * (n - 1)
endfn

; minutes city i is ahead of Greenwich on day `day` (0: the date is not known, and winter time is taken)
fn clk_ahead i:i64 day:i64 -> i64
  z = static CLK_Z
  v = z.u64[i]
  m = v / 16 - 720
  rule = v % 16
  if day == 0
    ret m
  end
  if rule == 0
    ret m
  end
  y = evd_ymd(day) / 10000
  on = 0
  if rule == 1
    if day >= clk_sunday(y, 3, 0)
      if day < clk_sunday(y, 10, 0)
        on = 1
      end
    end
  end
  if rule == 2
    if day >= clk_sunday(y, 3, 2)
      if day < clk_sunday(y, 11, 1)
        on = 1
      end
    end
  end
  if rule == 3
    on = 1
    if day >= clk_sunday(y, 4, 1)
      if day < clk_sunday(y, 10, 1)
        on = 0
      end
    end
  end
  if rule == 4
    on = 1
    if day >= clk_sunday(y, 4, 1)
      if day < clk_sunday(y, 9, 0)
        on = 0
      end
    end
  end
  ret m + on * 60
endfn

; the city called b[p..p+m), or -1
fn clk_city b:buf p:i64 m:i64 -> i64
  a = static ATB
  s = slice b p m
  for i 0 CLK_CITIES
    n = atext(AT_CLK_C0 + i)
    t = slice a 0 n
    if uw_eq(s, m, t, n) != 0
      ret i
    end
  end
  ret 0 - 1
endfn

; ---------------------------------------------------------------- the file
; is b[p..p+m) app string k?
fn clk_is b:buf p:i64 m:i64 k:i64 -> i64
  a = static ATB
  n = atext(k)
  t = slice a 0 n
  s = slice b p m
  ret uw_eq(s, m, t, n)
endfn

fn clk_line p:i64 e:i64
  b = static CLK_F
  f = static CLK_P
  nf = 1
  f.u64[0] = p
  q = p
  while q < e
    if b[q] == 124
      if nf < 5
        f.u64[nf] = q + 1
        nf += 1
      end
    end
    q += 1
  end
  if nf < 2
    ret
  end
  f.u64[nf] = e + 1
  m = f.u64[1] - 1 - p
  v = f.u64[1]
  vn = f.u64[2] - 1 - v
  if clk_is(b, p, m, AT_CLK_KHOME) != 0
    c = clk_city(b, v, vn)
    if c >= 0
      clk_gset(0, c)
    end
  end
  if clk_is(b, p, m, AT_CLK_KCITY) != 0
    c = clk_city(b, v, vn)
    n = clk_g(1)
    if c >= 0
      if n < CLK_NC
        clk_gset(2 + n, c)
        clk_gset(1, n + 1)
      end
    end
  end
  if clk_is(b, p, m, AT_CLK_KALARM) != 0
    i = clk_g(8)
    if nf == 5
      if i < CLK_NA
        if vn == 5
          tm = (b[v] - 48) * 600 + (b[v + 1] - 48) * 60 + (b[v + 3] - 48) * 10 + b[v + 4] - 48
          clk_aset(i, 0, clamp(tm, 0, 1439))
          on = 0
          if b[f.u64[2]] == 49
            on = 1
          end
          c = b[f.u64[3]]
          ; once, and its day is over: it rang, or was missed, while the Clock was closed
          if c == 111
            if on != 0
              if f.u64[4] - f.u64[3] >= 12
                day = evd_unstamp(b, f.u64[4] - 1, f.u64[3] + 1)
                today = evd_today()
                if day >= 0
                  if today != 0
                    gone = 0
                    if day < today
                      gone = 1
                    end
                    if day == today
                      if tm < evd_now()
                        gone = 1
                      end
                    end
                    if gone != 0
                      on = 0
                      clk_gset(13, 1)
                    end
                  end
                end
              end
            end
          end
          clk_aset(i, 1, on)
          rep = 0
          if c == 100
            rep = 1
          end
          if c == 119
            rep = 2
          end
          if c == 101
            rep = 3
          end
          clk_aset(i, 2, rep)
          q = f.u64[4]
          n = imin(e - q, 24)
          l = static CLK_L
          for k 0 n
            l[i * 32 + k] = b[q + k]
          end
          clk_aset(i, 3, n)
          clk_gset(8, i + 1)
        end
      end
    end
  end
endfn

; timer|end tick|day|time: kept in CLK_G 11 (the tick) and 12 (the minute it falls in, counted from 1970, + 1)
fn clk_tline p:i64 e:i64
  b = static CLK_F
  q = p + 6
  v = 0
  while q < e
    if b[q] == 124
      break
    end
    if b[q] < 48
      ret
    end
    if b[q] > 57
      ret
    end
    if v > 100000000000000
      ret
    end
    v = v * 10 + b[q] - 48
    q += 1
  end
  if q + 17 > e
    ret
  end
  day = evd_unstamp(b, e, q + 1)
  if day < 0
    ret
  end
  if b[q + 14] != 58
    ret
  end
  tm = (b[q + 12] - 48) * 600 + (b[q + 13] - 48) * 60 + (b[q + 15] - 48) * 10 + b[q + 16] - 48
  clk_gset(11, v)
  clk_gset(12, day * 1440 + clamp(tm, 0, 1439) + 1)
endfn

fn clk_read
  ino = evd_path(AT_CLK_PATH)
  b = static CLK_F
  n = evd_load(ino, b, 2048)
  ; London until the file says otherwise
  clk_gset(0, 10)
  clk_gset(1, 0)
  clk_gset(8, 0)
  clk_gset(11, 0)
  clk_gset(12, 0)
  clk_gset(13, 0)
  p = 0
  while p < n
    e = evd_eol(b, n, p)
    if e > p
      clk_line(p, e)
      if e - p > 6
        if clk_is(b, p, 5, AT_CLK_KTIMER) != 0
          clk_tline(p, e)
        end
      end
    end
    p = e + 1
  end
  clk_gset(9, evd_ver(ino))
  clk_gset(10, 0)
  ; an alarm was switched off as it was read: the file is told
  if clk_g(13) != 0
    clk_gset(13, 0)
    clk_touch()
  end
endfn

; app string k at place n of the file; returns the place after it
fn clk_puts n:i64 k:i64 -> i64
  b = static CLK_F
  a = static ATB
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn

fn clk_write win:i64
  clk_gset(10, 0)
  b = static CLK_F
  l = static CLK_L
  n = clk_puts(0, AT_CLK_KHOME)
  b[n] = 124
  n = clk_puts(n + 1, AT_CLK_C0 + clk_g(0))
  b[n] = 10
  n += 1
  nc = clk_g(1)
  for i 0 nc
    n = clk_puts(n, AT_CLK_KCITY)
    b[n] = 124
    n = clk_puts(n + 1, AT_CLK_C0 + clk_g(2 + i))
    b[n] = 10
    n += 1
  end
  na = clk_g(8)
  for i 0 na
    n = clk_puts(n, AT_CLK_KALARM)
    tm = clk_a(i, 0)
    b[n] = 124
    b[n + 1] = 48 + tm / 600
    b[n + 2] = 48 + tm / 60 % 10
    b[n + 3] = 58
    b[n + 4] = 48 + tm % 60 / 10
    b[n + 5] = 48 + tm % 10
    b[n + 6] = 124
    b[n + 7] = 48 + clk_a(i, 1)
    b[n + 8] = 124
    ; o d w e
    b[n + 9] = (0x6577646f >> (clk_a(i, 2) * 8)) & 255
    n += 10
    ; once and on: the day it is meant for, which is today while its time is still to come
    if clk_a(i, 2) == 0
      if clk_a(i, 1) != 0
        day = evd_today()
        if day != 0
          if tm <= evd_now()
            day += 1
          end
          evd_stamp(b, n, day)
          n += 10
        end
      end
    end
    b[n] = 124
    n += 1
    m = clk_a(i, 3)
    for k 0 m
      b[n + k] = l[i * 32 + k]
    end
    n += m
    b[n] = 10
    n += 1
  end
  ; a timer that runs: the tick it ends at, and the minute of the clock that falls in
  if as_get(win, CLK_TST) == 1
    te = as_get(win, CLK_TEND)
    n = clk_puts(n, AT_CLK_KTIMER)
    b[n] = 124
    t = slice b 0 2048
    n = uw_utoa(t, n + 1, te)
    b[n] = 124
    ab = evd_today() * 1440 + evd_now() + (imax(te - gget(G_TICK), 0) + 1799) / 1800
    evd_stamp(b, n + 1, ab / 1440)
    n += 11
    b[n] = 124
    tm = ab % 1440
    b[n + 1] = 48 + tm / 600
    b[n + 2] = 48 + tm / 60 % 10
    b[n + 3] = 58
    b[n + 4] = 48 + tm % 60 / 10
    b[n + 5] = 48 + tm % 10
    b[n + 6] = 10
    n += 7
  end
  ino = evd_make(AT_CLK_PATH, AT_CLK_DIR, AT_CLK_FILE, VKIND_FILE)
  if evd_save(ino, b, n) == 0
    clk_say(win, AT_CLK_NOROOM)
    ret
  end
  clk_gset(9, evd_ver(ino))
endfn

fn clk_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  as_set(win, CLK_TSET, 300)
  clk_zones()
  clk_read()
  ; a timer was running when the Clock was closed: it goes on if its end is still to come, by the ticks and by the clock
  te = clk_g(11)
  if te != 0
    now = gget(G_TICK)
    left = clk_g(12) - 1 - evd_today() * 1440 - evd_now()
    good = 0
    if te > now
      if left >= 0
        if te - now <= (left + 2) * 1800
          good = 1
        end
      end
    end
    if good != 0
      as_set(win, CLK_TST, 1)
      as_set(win, CLK_TEND, te)
      as_set(win, CLK_TW, te)
      as_set(win, CLK_TAB, 2)
    else
      clk_touch()
    end
  end
endfn

fn clk_leave win:i64
  if clk_g(10) != 0
    clk_write(win)
  end
endfn

; ticks the stopwatch has counted
fn clk_ticks win:i64 -> i64
  t = as_get(win, CLK_ACC)
  if as_get(win, CLK_RUN) != 0
    t += gget(G_TICK) - as_get(win, CLK_T0)
  end
  ret t
endfn

; t ticks as "02:34.5" into CLK_B; returns the length
fn clk_fmt t:i64 -> i64
  b = static CLK_B
  s = t / 30
  m = s / 60
  n = 0
  if m < 10
    b[0] = 48
    n = 1
  end
  n = uw_itoa(b, n, m)
  b[n] = 58
  b[n + 1] = 48 + s % 60 / 10
  b[n + 2] = 48 + s % 10
  b[n + 3] = 46
  b[n + 4] = 48 + t % 30 / 3
  ret n + 5
endfn

fn clk_toggle win:i64
  if as_get(win, CLK_RUN) != 0
    as_set(win, CLK_ACC, clk_ticks(win))
    as_set(win, CLK_RUN, 0)
  else
    as_set(win, CLK_T0, gget(G_TICK))
    as_set(win, CLK_RUN, 1)
  end
endfn

; while it runs: note a lap. While it stands: back to zero
fn clk_second win:i64
  if as_get(win, CLK_RUN) == 0
    for k 0 12
      as_set(win, k, 0)
    end
    ret
  end
  for i 1 CLK_LAPS
    k = CLK_LAP + CLK_LAPS - i
    as_set(win, k, as_get(win, k - 1))
  end
  as_set(win, CLK_LAP, clk_ticks(win))
  as_set(win, CLK_NLAP, as_get(win, CLK_NLAP) + 1)
endfn

; ---------------------------------------------------------------- ringing, alarms, the timer
fn clk_ring win:i64 what:i64
  as_set(win, CLK_RING, what)
  as_set(win, CLK_RINGT, 0)
  sys_set(SYS_SNDGO, 1)
endfn

; does an alarm set for `rep` ring on day `day` (0: the date is not known, so it does)
fn clk_rings rep:i64 day:i64 -> i64
  if rep < 2
    ret 1
  end
  if day == 0
    ret 1
  end
  wd = evd_weekday(day)
  if rep == 2
    if wd < 5
      ret 1
    end
    ret 0
  end
  if wd >= 5
    ret 1
  end
  ret 0
endfn

; ticks the timer has left
fn clk_tleft win:i64 -> i64
  st = as_get(win, CLK_TST)
  if st == 0
    ret as_get(win, CLK_TSET) * 30
  end
  if st == 1
    ret imax(as_get(win, CLK_TEND) - gget(G_TICK), 0)
  end
  ret as_get(win, CLK_TEND)
endfn

; start the timer, pause it, or let it go on
fn clk_tgo win:i64
  st = as_get(win, CLK_TST)
  now = gget(G_TICK)
  if st == 0
    if as_get(win, CLK_TSET) > 0
      as_set(win, CLK_TEND, now + as_get(win, CLK_TSET) * 30)
      as_set(win, CLK_TST, 1)
    end
  end
  if st == 1
    as_set(win, CLK_TEND, imax(as_get(win, CLK_TEND) - now, 0))
    as_set(win, CLK_TST, 2)
  end
  if st == 2
    as_set(win, CLK_TEND, now + as_get(win, CLK_TEND))
    as_set(win, CLK_TST, 1)
  end
endfn

; set the timer to s seconds: it waits to be started
fn clk_tset win:i64 s:i64
  as_set(win, CLK_TSET, clamp(s, 0, 359999))
  as_set(win, CLK_TST, 0)
endfn

; put off what rings for five minutes
fn clk_snooze win:i64
  what = as_get(win, CLK_RING)
  as_set(win, CLK_RING, 0)
  if what == 100
    as_set(win, CLK_TEND, gget(G_TICK) + 9000)
    as_set(win, CLK_TST, 1)
    ret
  end
  as_set(win, CLK_SNZ, as_get(win, CLK_MIN) + 5)
  as_set(win, CLK_SNZA, what)
endfn

fn clk_tick win:i64
  t = as_get(win, CLK_MSGT)
  if t > 0
    as_set(win, CLK_MSGT, t - 1)
  end
  d = clk_g(10)
  if d == 1
    clk_write(win)
  end
  if d > 1
    clk_gset(10, d - 1)
  end
  if d == 0
    if evd_ver(evd_path(AT_CLK_PATH)) != clk_g(9)
      clk_read()
      as_set(win, CLK_SEL, 0)
      ; the search in Start writes a timer into the file, or takes it out (shell/smart.p): this one follows
      te = clk_g(11)
      if te != as_get(win, CLK_TW)
        as_set(win, CLK_TW, te)
        if te > gget(G_TICK)
          as_set(win, CLK_TST, 1)
          as_set(win, CLK_TEND, te)
        else
          if as_get(win, CLK_TST) == 1
            as_set(win, CLK_TST, 0)
          end
        end
      end
    end
  end
  if as_get(win, CLK_TST) == 1
    if gget(G_TICK) >= as_get(win, CLK_TEND)
      as_set(win, CLK_TST, 0)
      clk_ring(win, 100)
    end
  end
  ; the file follows the timer: its end while it runs, nothing once it is paused, set back or done
  want = 0
  if as_get(win, CLK_TST) == 1
    want = as_get(win, CLK_TEND)
  end
  if want != as_get(win, CLK_TW)
    as_set(win, CLK_TW, want)
    clk_touch()
    d = clk_g(10)
  end
  ; a new minute: which alarms are set for it?
  day = evd_today()
  now = evd_now()
  key = day * 1440 + now + 1
  if key != as_get(win, CLK_MIN)
    as_set(win, CLK_MIN, key)
    na = clk_g(8)
    for i 0 na
      if clk_a(i, 1) != 0
        if clk_a(i, 0) == now
          if clk_rings(clk_a(i, 2), day) != 0
            clk_ring(win, i + 1)
            if clk_a(i, 2) == 0
              clk_aset(i, 1, 0)
              clk_touch()
            end
          end
        end
      end
    end
    if as_get(win, CLK_SNZ) == key
      as_set(win, CLK_SNZ, 0)
      clk_ring(win, as_get(win, CLK_SNZA))
    end
  end
  ; it rings for a minute, with the sound again every two and a half seconds
  if as_get(win, CLK_RING) != 0
    r = as_get(win, CLK_RINGT) + 1
    as_set(win, CLK_RINGT, r)
    if r % 75 == 0
      sys_set(SYS_SNDGO, 1)
    end
    if r > 1800
      as_set(win, CLK_RING, 0)
    end
  end
endfn

fn clk_newalarm win:i64
  i = clk_g(8)
  if i >= CLK_NA
    clk_say(win, AT_CLK_AFULL)
    ret
  end
  clk_aset(i, 0, 420)
  clk_aset(i, 1, 1)
  clk_aset(i, 2, 1)
  clk_aset(i, 3, 0)
  clk_gset(8, i + 1)
  as_set(win, CLK_SEL, i + 1)
  as_set(win, CLK_LC, 0)
  clk_touch()
endfn

fn clk_delalarm win:i64 i:i64
  n = clk_g(8)
  if i < 0
    ret
  end
  if i >= n
    ret
  end
  a = static CLK_A
  l = static CLK_L
  last = n - 1
  for k i last
    for j 0 4
      a.u64[k * 4 + j] = a.u64[k * 4 + 4 + j]
    end
    for j 0 32
      l[k * 32 + j] = l[k * 32 + 32 + j]
    end
  end
  clk_gset(8, n - 1)
  as_set(win, CLK_SEL, 0)
  as_set(win, CLK_SNZ, 0)
  clk_touch()
endfn

; Space or Enter starts and stops, L notes a lap, R sets it back
fn clk_swkey win:i64 c:i64
  if c == 32
    clk_toggle(win)
  end
  if c == 13
    clk_toggle(win)
  end
  if c == 108
    if as_get(win, CLK_RUN) != 0
      clk_second(win)
    end
  end
  if c == 114
    if as_get(win, CLK_RUN) == 0
      clk_second(win)
    end
  end
endfn

fn clk_key win:i64 c:i64 mods:i64
  tab = as_get(win, CLK_TAB)
  if as_get(win, CLK_RING) != 0
    as_set(win, CLK_RING, 0)
    ret
  end
  if c == 9
    as_set(win, CLK_TAB, (tab + 1) % 4)
    as_set(win, CLK_PICK, 0)
    ret
  end
  if tab == 0
    if c == 27
      as_set(win, CLK_PICK, 0)
      ret
    end
    ; the stopwatch's keys work from the first page too, and show it
    if c == 32
      as_set(win, CLK_TAB, 3)
    end
    if c == 13
      as_set(win, CLK_TAB, 3)
    end
    clk_swkey(win, c)
  end
  if tab == 3
    clk_swkey(win, c)
  end
  if tab == 2
    if c == 32
      clk_tgo(win)
    end
    if c == 13
      clk_tgo(win)
    end
    if c == 114
      as_set(win, CLK_TST, 0)
    end
  end
  if tab == 1
    na = clk_g(8)
    i = as_get(win, CLK_SEL) - 1
    if c == 202
      as_set(win, CLK_SEL, imax(i, 1))
      ret
    end
    if c == 203
      as_set(win, CLK_SEL, imin(i + 2, na))
      ret
    end
    if c == 27
      as_set(win, CLK_SEL, 0)
      ret
    end
    if c == 124
      ret
    end
    if i >= 0
      l = static CLK_L
      at = i * 32
      s = slice l at 32
      n = clk_a(i, 3)
      r = evd_edit(s, n << 16 | as_get(win, CLK_LC), 24, c, mods)
      as_set(win, CLK_LC, r & 65535)
      if r >> 16 != n
        clk_touch()
      end
      clk_aset(i, 3, r >> 16)
      if c >= 32
        clk_touch()
      end
    end
  end
endfn

; a press on the page of alarms
fn clk_aclick win:i64 hit:i64
  i = as_get(win, CLK_SEL) - 1
  if hit == 70
    clk_newalarm(win)
    ret
  end
  if hit >= 80
    if hit < 88
      k = hit - 80
      clk_aset(k, 1, 1 - clk_a(k, 1))
      clk_touch()
    end
    if hit >= 90
      if hit < 98
        as_set(win, CLK_SEL, hit - 89)
        as_set(win, CLK_LC, clk_a(hit - 90, 3))
      end
    end
    ret
  end
  if i < 0
    ret
  end
  tm = clk_a(i, 0)
  if hit == 71
    tm += 1380
  end
  if hit == 72
    tm += 60
  end
  if hit == 73
    tm = tm / 60 * 60 + (tm % 60 + 55) % 60
  end
  if hit == 74
    tm = tm / 60 * 60 + (tm % 60 + 5) % 60
  end
  if hit == 75
    tm = tm / 60 * 60 + (tm % 60 + 59) % 60
  end
  if hit == 76
    tm = tm / 60 * 60 + (tm % 60 + 1) % 60
  end
  if hit == 77
    clk_aset(i, 2, (clk_a(i, 2) + 1) % 4)
  end
  if hit == 78
    clk_delalarm(win, i)
    ret
  end
  ; an alarm that is changed is meant to ring
  clk_aset(i, 0, tm % 1440)
  clk_aset(i, 1, 1)
  clk_touch()
endfn

; a press on the first page: your city and the others
fn clk_wclick win:i64 hit:i64
  nc = clk_g(1)
  if hit == 50
    as_set(win, CLK_PICK, 2)
  end
  if hit == 51
    if nc >= CLK_NC
      clk_say(win, AT_CLK_CFULL)
    else
      as_set(win, CLK_PICK, 1)
    end
  end
  if hit == 52
    as_set(win, CLK_PICK, 0)
  end
  if hit >= 60
    if hit < 60 + nc
      last = nc - 1
      from = hit - 60
      for k from last
        clk_gset(2 + k, clk_g(3 + k))
      end
      clk_gset(1, nc - 1)
      clk_touch()
    end
  end
  if hit >= 100
    if hit < 100 + CLK_CITIES
      if as_get(win, CLK_PICK) == 2
        clk_gset(0, hit - 100)
      else
        if nc < CLK_NC
          clk_gset(2 + nc, hit - 100)
          clk_gset(1, nc + 1)
        end
      end
      as_set(win, CLK_PICK, 0)
      clk_touch()
    end
  end
endfn

fn clk_click win:i64 hit:i64 x:i64 y:i64
  tab = as_get(win, CLK_TAB)
  if hit == 1
    clk_toggle(win)
  end
  if hit == 2
    clk_second(win)
  end
  if hit == 3
    as_set(win, CLK_RING, 0)
  end
  if hit == 4
    clk_snooze(win)
  end
  if hit >= 40
    if hit < 44
      as_set(win, CLK_TAB, hit - 40)
      as_set(win, CLK_PICK, 0)
    end
  end
  if tab == 0
    if hit >= 50
      clk_wclick(win, hit)
    end
  end
  if tab == 1
    if hit >= 70
      if hit < 100
        clk_aclick(win, hit)
      end
    end
  end
  if tab == 2
    s = as_get(win, CLK_TSET)
    if hit == 110
      clk_tset(win, s - 60)
    end
    if hit == 111
      clk_tset(win, s + 60)
    end
    if hit == 112
      clk_tset(win, s - 10)
    end
    if hit == 113
      clk_tset(win, s + 10)
    end
    if hit == 114
      clk_tset(win, 60)
    end
    if hit == 115
      clk_tset(win, 300)
    end
    if hit == 116
      clk_tset(win, 600)
    end
    if hit == 117
      clk_tset(win, 1800)
    end
    if hit == 118
      clk_tgo(win)
    end
    if hit == 119
      as_set(win, CLK_TST, 0)
    end
  end
endfn

; ---------------------------------------------------------------- drawing
; t ticks as "4:59" or "1:04:59" into CLK_B, counted up to the whole second; returns the length
fn clk_hms t:i64 -> i64
  b = static CLK_B
  s = (t + 29) / 30
  n = 0
  if s >= 3600
    n = uw_itoa(b, 0, s / 3600)
    b[n] = 58
    b[n + 1] = 48 + s / 600 % 6
    n += 2
  else
    if s >= 600
      b[0] = 48 + s / 600
      n = 1
    end
  end
  b[n] = 48 + s / 60 % 10
  b[n + 1] = 58
  b[n + 2] = 48 + s % 60 / 10
  b[n + 3] = 48 + s % 10
  ret n + 4
endfn

; app string k at place n of CLK_B; returns the place after it
fn clk_lab n:i64 k:i64 -> i64
  b = static CLK_B
  a = static ATB
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn

; one other city, row at (x, y), w wide: its name, how far it is from you, its time
fn clk_cityrow c:i64 x:i64 y:i64 w:i64
  b = static CLK_B
  ink = th_ink()
  mut = th_muted()
  day = evd_today()
  d = clk_ahead(c, day) - clk_ahead(clk_g(0), day)
  t = evd_now() + d
  a = dk(F_BODY, x, y + 10, AT_CLK_C0 + c, ink)
  ; "9 h ahead, tomorrow"
  n = 0
  if d == 0
    n = clk_lab(0, AT_CLK_SAME)
  else
    v = d
    if v < 0
      v = 0 - v
    end
    n = uw_itoa(b, 0, v / 60)
    if v % 60 != 0
      b[n] = 58
      b[n + 1] = 48 + v % 60 / 10
      b[n + 2] = 48 + v % 10
      n += 3
    end
    b[n] = 32
    if d > 0
      n = clk_lab(n + 1, AT_CLK_AHEAD)
    else
      n = clk_lab(n + 1, AT_CLK_BEHIND)
    end
  end
  if t >= 1440
    b[n] = 44
    b[n + 1] = 32
    n = clk_lab(n + 2, AT_CLK_TOMORROW)
  end
  if t < 0
    b[n] = 44
    b[n + 1] = 32
    n = clk_lab(n + 2, AT_CLK_YESTERDAY)
  end
  s = slice b 0 n
  wd = dt(F_SMALL, x + 170, y + 12, s, mut)
  n = evd_hm(b, 0, (t + 2880) % 1440)
  s = slice b 0 n
  dsr(F_ROWT, x + w - 44, y + 7, s, ink)
endfn

; the first page: from (x, y), w wide, h high
fn clk_world win:i64 x:i64 y:i64 w:i64 h:i64
  b = static CLK_B
  ink = th_ink()
  mut = th_muted()
  pick = as_get(win, CLK_PICK)
  if pick != 0
    k = AT_CLK_PICKCITY
    if pick == 2
      k = AT_CLK_PICKHOME
    end
    dk(F_ROWT, x, y + 2, k, ink)
    btn(52, x + w - 100, y, 100, AT_CLK_CANCEL)
    cols = clamp(w / 120, 2, 4)
    bw = (w + 10) / cols - 10
    for i 0 CLK_CITIES
      if pick == 2
        if i == clk_g(0)
          hot_set(1)
        end
      end
      btn(100 + i, x + i % cols * (bw + 10), y + 50 + i / cols * 42, bw, AT_CLK_C0 + i)
    end
    ret
  end
  n = evd_hm(b, 0, evd_now())
  s = slice b 0 n
  ; large where it fits beside where you are
  wd = 0
  if tbuf_w(F_TITLE, s) + 166 > w
    wd = dt(F_H1, x, y + 30, s, ink)
  else
    wd = dt(F_TITLE, x, y, s, ink)
  end
  day = evd_today()
  if day != 0
    v = evd_ymd(day)
    a = dk(F_BODY, x, y + 104, AT_DAY0 + evd_weekday(day), mut)
    a += 6
    a += dnum(F_BODY, x + a, y + 104, v % 100, mut) + 6
    a += dk(F_BODY, x + a, y + 104, AT_MON1 + v / 100 % 100 - 1, mut) + 6
    a += dnum(F_BODY, x + a, y + 104, v / 10000, mut)
  end
  dkr(F_SMALL, x + w, y + 22, AT_CLK_HOME, mut)
  hw = imin(150, w - wd - 16)
  btn(50, x + w - hw, y + 46, hw, AT_CLK_C0 + clk_g(0))
  sep(x, y + 138, w)
  nc = clk_g(1)
  for i 0 nc
    ry = y + 148 + i * 46
    clk_cityrow(clk_g(2 + i), x, ry, w)
    ic(54, x + w - 26, ry + 12, 18, mut)
    hit(60 + i, x + w - 34, ry + 4, 34, 34)
    rrect(x, ry + 44, w, 1, pk(0, th_line(), 256))
  end
  if nc == 0
    fm_word(F_BODY, x, y + 160, AT_CLK_NOCITY, fit(w, mut))
  end
  btni(51, x, y + h - 40, 150, 28 << 16 | AT_CLK_ADDCITY)
  if as_get(win, CLK_MSGT) > 0
    dkr(F_SMALL, x + w, y + h - 30, as_get(win, CLK_MSG), th_acc_text())
  end
endfn

; a small button that says c (a sign) and perhaps a digit: v 0 for none
fn clk_step id:i64 x:i64 y:i64 w:i64 cv:i64
  b = static CLK_B
  b[80] = cv & 255
  n = 1
  if cv >> 8 != 0
    b[81] = 48 + (cv >> 8)
    n = 2
  end
  s = slice b 80 n
  btns(id, x, y, w, s)
endfn

; two digits in a box
fn clk_two x:i64 y:i64 w:i64 v:i64
  b = static CLK_B
  b[84] = 48 + v / 10
  b[85] = 48 + v % 10
  s = slice b 84 2
  edged(x, y, w, 36, 8)
  dsc(F_BTN, x, y + 8, s, fit(w, th_ink()))
endfn

; the page of alarms
fn clk_alarms win:i64 x:i64 y:i64 w:i64 h:i64
  b = static CLK_B
  l = static CLK_L
  ink = th_ink()
  mut = th_muted()
  na = clk_g(8)
  sel = as_get(win, CLK_SEL) - 1
  ay = y + h - 180
  vis = imax((ay - y) / 50, 1)
  tp = 0
  if sel >= 0
    tp = uw_scroll_to(0, sel, vis, na)
  end
  for r 0 vis
    i = tp + r
    if i < na
      ry = y + r * 50
      on = 0
      if i == sel
        on = 1
      end
      row_bg(x, ry, w, 46, on)
      n = evd_hm(b, 0, clk_a(i, 0))
      s = slice b 0 n
      col = ink
      if clk_a(i, 1) == 0
        col = mut
      end
      wd = dt(F_ROWT, x + 14, ry + 9, s, col)
      m = clk_a(i, 3)
      at = i * 32
      s = slice l at m
      if m > 0
        dtf(F_BODY, x + 150, ry + 3, s, fit(w - 240, col))
        dk(F_SMALL, x + 150, ry + 25, AT_CLK_R0 + clk_a(i, 2), mut)
      else
        dk(F_BODY, x + 150, ry + 12, AT_CLK_R0 + clk_a(i, 2), mut)
      end
      hit(90 + i, x, ry, w - 70, 46)
      toggle(80 + i, x + w - 58, ry + 10, clk_a(i, 1))
    end
  end
  if na == 0
    dk(F_BODY, x, y + 12, AT_CLK_NOALARM, mut)
  end
  sep(x, ay, w)
  if sel >= 0
    tm = clk_a(sel, 0)
    cy = ay + 14
    clk_step(71, x, cy, 36, 45)
    clk_two(x + 42, cy, 52, tm / 60)
    clk_step(72, x + 100, cy, 36, 43)
    clk_step(73, x + 160, cy, 44, 5 << 8 | 45)
    clk_step(75, x + 208, cy, 36, 45)
    clk_two(x + 250, cy, 52, tm % 60)
    clk_step(76, x + 308, cy, 36, 43)
    clk_step(74, x + 350, cy, 44, 5 << 8 | 43)
    btn(77, x + 414, cy, 130, AT_CLK_R0 + clk_a(sel, 2))
    m = clk_a(sel, 3)
    at = sel * 32
    s = slice l at m
    evd_field(x, cy + 46, w - 112, s, as_get(win, CLK_LC) << 1 | 1)
    if m == 0
      dk(F_SMALL, x + 20, cy + 55, AT_CLK_LABEL, mut)
    end
    btni(78, x + w - 102, cy + 46, 102, 31 << 16 | AT_CLK_DEL)
  end
  btni(70, x, y + h - 40, 150, 28 << 16 | AT_CLK_NEWALARM)
  k = AT_CLK_OPEN
  col = mut
  if as_get(win, CLK_MSGT) > 0
    k = as_get(win, CLK_MSG)
    col = th_acc_text()
  end
  dkr(F_SMALL, x + w, y + h - 30, k, col)
endfn

; the timer's page
fn clk_timer win:i64 x:i64 y:i64 w:i64 h:i64
  b = static CLK_B
  ink = th_ink()
  st = as_get(win, CLK_TST)
  left = clk_tleft(win)
  n = clk_hms(left)
  s = slice b 0 n
  dsc(F_TITLE, x, y, s, fit(w, ink))
  full = imax(as_get(win, CLK_TSET) * 30, 1)
  if st != 0
    bar(x + 40, y + 118, w - 80, clamp((full - left) * 100 / full, 0, 100), th_far())
  end
  bx = x + (w - 550) / 2
  for i 0 8
    btn(110 + i, bx + i % 4 * 140, y + 150 + i / 4 * 46, 130, AT_CLK_TB0 + i)
  end
  k = AT_CLK_START
  if st == 1
    k = AT_CLK_PAUSE
  end
  if st == 2
    k = AT_CLK_GOON
  end
  hot_set(1)
  btn(118, x + w / 2 - 155, y + 262, 150, k)
  btn(119, x + w / 2 + 5, y + 262, 150, AT_CLK_RESET)
  dkc(F_SMALL, x, w, y + h - 54, AT_CLK_TKEYS, th_muted())
  dkc(F_SMALL, x, w, y + h - 30, AT_CLK_OPEN, th_muted())
endfn

; the stopwatch's page
fn clk_watch win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  b = static CLK_B
  n = clk_fmt(clk_ticks(win))
  s = slice b 0 n
  wd = dt(F_TITLE, x, y, s, ink)
  k = AT_CLK_START
  k2 = AT_CLK_RESET
  if as_get(win, CLK_RUN) != 0
    k = AT_CLK_STOP
    k2 = AT_CLK_LAP
  end
  hot_set(1)
  btn(1, x, y + 124, 130, k)
  btn(2, x + 140, y + 124, 130, k2)
  dk(F_SMALL, x, y + h - 30, AT_CLK_KEYS, mut)
  ; the laps, newest first, each with its number
  nl = as_get(win, CLK_NLAP)
  if nl != 0
    dk(F_SMALL, x, y + 184, AT_CLK_LAPS, mut)
    sep(x, y + 208, w)
  end
  for i 0 CLK_LAPS
    if i < nl
      ly = y + 218 + i * 30
      nw = dnum(F_BODY, x + 4, ly, nl - i, mut)
      n = clk_fmt(as_get(win, CLK_LAP + i))
      s = slice b 0 n
      wd = dt(F_BODY, x + 60, ly, s, ink)
    end
  end
endfn

fn clk_draw win:i64 x:i64 y:i64 w:i64 h:i64
  tip_page(as_get(win, CLK_TAB) + 1)
  appcard(x, y, w, h)
  l = static CLK_L
  tab = as_get(win, CLK_TAB)
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 6, 3, 5)
  i = fm_part(1, 200, 600, 36)      ; the pages, or what rings
  el(i, EC_GROW, 1)
  i = fm_part(2, 200, 600, 100)     ; the page
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
  fm_solve(A_CLOCK, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_CLOCK, win)
  i = fm_at(1)
  px = fm_x(i)
  pw = imax(fm_w(i), 60)
  top = fm_y(i)
  ring = as_get(win, CLK_RING)
  if ring != 0
    ; what rings stands where the pages are chosen, until it is stopped or put off
    rrect(px, top, pw, 36, pk(8, pu_tint(PU_ROSE), 256))
    ic(24, px + 10, top + 9, 18, pu_ink(PU_ROSE))
    if ring == 100
      dk(F_BODY, px + 36, top + 7, AT_CLK_TIMEUP, th_ink())
    else
      a = dk(F_BODY, px + 36, top + 7, AT_CLK_ALARM, th_ink())
      m = clk_a(ring - 1, 3)
      at = (ring - 1) * 32
      s = slice l at m
      dtf(F_BODY, px + 46 + a, top + 7, s, fit(pw - a - 300, th_ink()))
    end
    btn(4, px + pw - 236, top, 140, AT_CLK_SNOOZE)
    hot_set(1)
    btn(3, px + pw - 90, top, 90, AT_CLK_STOP)
  else
    if fm_w(i) != 0
      segs(40, px, top, 4 << 32 | (pw / 4), AT_CLK_T0 << 8 | tab)
    end
  end
  i = fm_at(2)
  px = fm_x(i)
  pw = fm_w(i)
  cy = fm_y(i)
  ch = fm_h(i)
  if pw == 0
    ret
  end
  if tab == 0
    clk_world(win, px, cy, pw, ch)
  end
  if tab == 1
    clk_alarms(win, px, cy, pw, ch)
  end
  if tab == 2
    clk_timer(win, px, cy, pw, ch)
  end
  if tab == 3
    clk_watch(win, px, cy, pw, ch)
  end
endfn

; what is there again when it is opened the next time (apps/keep.p): the page, the stopwatch, stopped where it was, and its laps. Alarms and a
; timer that runs are in the Clock's own file
fn clk_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  t = kp_in(as_get(win, CLK_TAB), 0, 3)
  a = as_get(win, CLK_ACC)
  if as_get(win, CLK_RUN) != 0
    a += gget(G_TICK) - as_get(win, CLK_T0)
  end
  a = kp_in(a, 0, 1 << 40)
  kp_cell(win, CLK_NLAP, 0, 1000000)
  kp_cells(win, CLK_LAP, CLK_LAPS)
  if kp_back() != 0
    as_set(win, CLK_ACC, a)
  end
  v = kp_in(as_get(win, CLK_TSET), 1, 360000)
  if kp_back() != 0
    if as_get(win, CLK_TST) == 0
      as_set(win, CLK_TSET, v)
      as_set(win, CLK_TAB, t)
    end
  end
endfn
