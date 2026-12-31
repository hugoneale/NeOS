; shell/smart.p: what Start understands of the line typed into it. Compact P-Type (lowered by `p op`); it draws nothing.
; shell/find.p asks it, at every key, for four things:
;   people    iq_people, iq_who    contacts by name, company, email or any part of a number (Documents/Contacts.vcf)
;   meaning   iq_mean, iq_hit      apps and pages of Settings by what they are for ("add up numbers"), from a table worked out when
;                                  NeOS was built (tools/gensmart.py, P_SMART in the asset pack)
;   an action iq_act, iq_do        "i want a timer for 5 minutes": read by plain rules, shown in words first, done by Enter, and
;                                  taken back by iq_undo
;   asking    iq_asks              1 when it is a question or a job for VEGA and the agents
; No model reads the line and nothing here leaves the computer. A guess by meaning only ever offers something to open: what changes
; anything comes from the rules alone (docs/RULES.md, rule 6 and 8), and happens when the person presses Enter or clicks.
; Actions write the files their apps keep (pkg/clock, pkg/reminders, apps/calendar.p); shell/due.p rings what falls due.

; the words of the line, eight numbers each: 0 hash 1 where it starts 2 its length 3 its class (IC_, tools/gensmart.py) 4 its value
; 5 the number it is, or -1 6 the first sign before it that is no space 7 1 once a rule has used it
static IQT 2304
const IQ_MOST 32
; IQ: 0 how many words 1 the action (IA_) 2 3 4 5 what goes with it 6 asks 7 done: 1 yes 2 no room 3 taken back 4 too many alarms
; 8 hash of the line it was done for 9 what undo puts back: 1 a file 2 a setting 10 which 11 as it was 12 as it is since
; 13 the first word that says something 14 how many such words 15 a word of calling 16 the contacts' file as read 17 how many contacts
; 18 how many found 19 where the text of IQS ends 20 the words a number took 21 time of day said: 1 morning 2 later 22 the length of IQX
; 23 how many found by meaning 24 25 26 where the parts of the table start 27 a timer runs already 28 hash of the line as it was read
static IQ 256
static IQX 128
static IQS 256
static IQF 32768
static IQO 32768
; contacts: 128 bytes each: 48 name, 32 number, 48 email; the lengths in IQCL; the company is only searched (IQCO, 32 each)
static IQC 19200
static IQCO 4800
static IQCL 4800
static IQP 64
static IQM 2048
static IQH 64
const IQ_PEOPLE 150
const IA_TIMER 1
const IA_ALARM 2
const IA_REMIND 3
const IA_EVENT 4
const IA_SWITCH 5
const IA_VOL 6
const IA_BRIGHT 7
const IA_POWER 8
const IA_SUM 9
const IA_JOB 10
const IA_STOP 11
const IQ_CLOCK_APP 32
const IQ_PEOPLE_APP 35

fn iq k:i64 -> i64
  t = static IQ
  ret t.u64[k]
endfn
fn iq_set k:i64 v:i64
  t = static IQ
  t.u64[k] = v
endfn
fn iq_t i:i64 f:i64 -> i64
  if i < 0
    ret 0 - 1
  end
  if i >= iq(0)
    ret 0 - 1
  end
  t = static IQT
  ret t.u64[i * 8 + f]
endfn
; 1 when word i is of class c (and has value v, unless v is -1)
fn iq_is i:i64 c:i64 v:i64 -> i64
  if iq_t(i, 3) != c
    ret 0
  end
  if v >= 0
    if iq_t(i, 4) != v
      ret 0
    end
  end
  ret 1
endfn
; the first word of class c, value v (-1 any), or -1
fn iq_find c:i64 v:i64 -> i64
  n = iq(0)
  for i 0 n
    if iq_is(i, c, v) != 0
      ret i
    end
  end
  ret 0 - 1
endfn
fn iq_has c:i64 v:i64 -> i64
  if iq_find(c, v) >= 0
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- the table
fn iq_u2 p:i64 -> i64
  a = static ASSETS
  ret a[P_SMART + p] | (a[P_SMART + p + 1] << 8)
endfn
fn iq_open
  if iq(24) != 0
    ret
  end
  a = static ASSETS
  p = 8 + iq_u2(0) * 2
  iq_set(24, p)
  n = iq_u2(2)
  for i 0 n
    k = a[P_SMART + p + 3]
    p += 4 + k + (k + 1) / 2
  end
  iq_set(25, p)
endfn
; class << 16 | value of the word with hash h, or 0
fn iq_class h:i64 -> i64
  a = static ASSETS
  p = P_SMART + iq(25)
  n = iq_u2(4)
  for i 0 n
    if a[p] == h & 255
      if (a[p + 1] | (a[p + 2] << 8)) == h >> 8
        ret (a[p + 3] << 16) | a[p + 4] | (a[p + 5] << 8)
      end
    end
    p += 6
  end
  ret 0
endfn

; a letter or digit, small; 0 for anything else
fn iq_low c:i64 -> i64
  c = dr_low(c)
  if c >= 97
    if c <= 122
      ret c
    end
  end
  if c >= 48
    if c <= 57
      ret c
    end
  end
  ret 0
endfn
fn iq_dig c:i64 -> i64
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  ret 0
endfn
; tools/gensmart.py, h24
fn iq_step h:i64 c:i64 -> i64
  ret (h * 33 + c) & 0xffffff
endfn
; the line as a number, to know whether it has changed
fn iq_sum32 -> i64
  q = static QB
  n = gget(G_QLEN)
  h = 5381
  for i 0 n
    h = (h * 33 + q[i]) & 0xffffffffffff
  end
  ret h * 128 + n
endfn

; the line into words. Digits and letters part ways ("5pm", "10min"); an apostrophe belongs to its word and does not count
fn iq_words
  q = static QB
  t = static IQT
  ql = gget(G_QLEN)
  n = 0
  i = 0
  sep = 0
  while i < ql
    c = iq_low(q[i])
    if c == 0
      if q[i] != 32
        if sep == 0
          sep = q[i]
        end
      end
      i += 1
    else
      if n >= IQ_MOST
        break
      end
      a = i
      h = 5381
      num = 0 - 1
      if iq_dig(c) != 0
        num = 0
        while i < ql
          if iq_dig(q[i]) == 0
            break
          end
          if num < 100000000000
            num = num * 10 + q[i] - 48
          end
          h = iq_step(h, q[i])
          i += 1
        end
      else
        while i < ql
          c = iq_low(q[i])
          if q[i] != 39
            if c == 0
              break
            end
            if iq_dig(c) != 0
              break
            end
            h = iq_step(h, c)
          end
          i += 1
        end
      end
      o = n * 8
      t.u64[o] = h
      t.u64[o + 1] = a
      t.u64[o + 2] = i - a
      v = 0
      if num < 0
        v = iq_class(h)
      end
      t.u64[o + 3] = v >> 16
      t.u64[o + 4] = v & 65535
      t.u64[o + 5] = num
      t.u64[o + 6] = sep
      t.u64[o + 7] = 0
      sep = 0
      n += 1
    end
  end
  iq_set(0, n)
endfn

; words a to b - 1 have done their part, and with them the small words that lead up to them ("on", "at", "in the")
fn iq_use a:i64 b:i64
  t = static IQT
  for i a b
    if i < iq(0)
      t.u64[i * 8 + 7] = 1
    end
  end
  while a > 0
    a -= 1
    k = 0
    if iq_is(a, IC_ONOFF, 1) != 0
      k = 1
    end
    if iq_is(a, IC_FILL, 2) != 0
      k = 1
    end
    if iq_is(a, IC_LINK, 0 - 1) != 0
      k = 1
    end
    if iq_is(a, IC_AT, 0 - 1) != 0
      k = 1
    end
    if iq_is(a, IC_IN, 0 - 1) != 0
      k = 1
    end
    if iq_is(a, IC_EVERY, 0) != 0
      k = 1
    end
    if iq_is(a, IC_AND, 0 - 1) != 0
      if iq_t(a - 1, 7) == 1
        k = 1
      end
    end
    if k == 0
      break
    end
    t.u64[a * 8 + 7] = 1
  end
endfn

; ---------------------------------------------------------------- numbers, lengths of time, times, days
; the number that starts at word i, in digits or words ("twenty five"), or -1; IQ 20: how many words it takes
fn iq_num i:i64 -> i64
  iq_set(20, 1)
  v = iq_t(i, 5)
  if v >= 0
    ret v
  end
  if iq_is(i, IC_NUM, 0 - 1) == 0
    ret 0 - 1
  end
  v = iq_t(i, 4)
  if v >= 20
    if iq_is(i + 1, IC_NUM, 0 - 1) != 0
      w = iq_t(i + 1, 4)
      if w > 0
        if w < 10
          iq_set(20, 2)
          ret v + w
        end
      end
    end
  end
  ret v
endfn
; past an "a" or "an" or "of" at word i
fn iq_past_a i:i64 -> i64
  if iq_is(i, IC_FILL, 6) != 0
    i += 1
  end
  if iq_is(i, IC_FILL, 1) != 0
    i += 1
  end
  ret i
endfn
; "and a half" at word i: the word after it, or 0
fn iq_half i:i64 -> i64
  if iq_is(i, IC_AND, 0 - 1) == 0
    ret 0
  end
  i = iq_past_a(i + 1)
  if iq_is(i, IC_HALF, 0 - 1) == 0
    ret 0
  end
  ret i + 1
endfn
; all lengths of time in the line added up, in seconds: "1 hour 30 minutes", "an hour and a half", "2.5 hours", "half an hour"
fn iq_dur -> i64
  n = iq(0)
  sum = 0
  i = 0
  while i < n
    v = iq_num(i)
    j = i + iq(20)
    if v > 1000000
      ret 0
    end
    ; in quarters of an hour's worth: v is kept in hundredths
    v = v * 100
    if v < 0
      j = i
      if iq_is(i, IC_FILL, 1) != 0
        v = 100
        j = i + 1
      end
      if iq_is(i, IC_HALF, 0 - 1) != 0
        v = 50
        j = iq_past_a(i + 1)
      end
      if iq_is(i, IC_QUART, 0 - 1) != 0
        v = 25
        j = iq_past_a(i + 1)
      end
    else
      if iq_t(j, 5) >= 0
        if iq_t(j, 6) == 46
          if iq_t(j, 2) == 1
            v += iq_t(j, 5) * 10
            j += 1
          else
            if iq_t(j, 2) == 2
              v += iq_t(j, 5)
              j += 1
            end
          end
        end
      end
      k = iq_half(j)
      if k != 0
        v += 50
        j = k
      end
    end
    took = 0
    if v > 0
      if iq_is(j, IC_UNIT, 0 - 1) != 0
        k = iq_half(j + 1)
        u = iq_t(j, 4)
        j += 1
        if k != 0
          v += 50
          j = k
        end
        sum += v * u / 100
        iq_use(i, j)
        i = j
        took = 1
      end
    end
    if took == 0
      i += 1
    end
  end
  ret sum
endfn

; does the line speak of the morning (1) or of later in the day (2)? Those words are used up
fn iq_part
  iq_set(21, 0)
  n = iq(0)
  for i 0 n
    v = 0
    if iq_is(i, IC_PERIOD, 7) != 0
      v = 1
    end
    if iq_is(i, IC_PERIOD, 8) != 0
      v = 2
    end
    if iq_is(i, IC_PERIOD, 9) != 0
      v = 2
    end
    if iq_is(i, IC_DAY, 2) != 0
      v = 2
    end
    if v != 0
      iq_set(21, v)
      if iq_is(i, IC_PERIOD, 0 - 1) != 0
        iq_use(i, i + 1)
      end
    end
  end
endfn
; hour h as it is meant: ap 1 am 2 pm 0 not said; early: a bare hour is a morning hour (an alarm)
fn iq_hour h:i64 ap:i64 early:i64 lead0:i64 -> i64
  if ap == 0
    ap = iq(21)
  end
  if ap == 1
    if h == 12
      ret 0
    end
    ret h
  end
  if ap == 2
    if h < 12
      ret h + 12
    end
    ret h
  end
  if early == 0
    if lead0 == 0
      if h >= 1
        if h <= 6
          ret h + 12
        end
      end
    end
  end
  ret h
endfn
; the time of day in the line, in minutes, or -1: "at 5", "7:30", "7.30am", "half past seven", "ten to six", "noon". loose: a bare
; number will do; early as in iq_hour
fn iq_time loose:i64 early:i64 -> i64
  n = iq(0)
  for i 0 n
    if iq_t(i, 7) == 0
      if iq_is(i, IC_NOON, 0 - 1) != 0
        iq_use(i, i + 1)
        ret iq_t(i, 4)
      end
      at = iq_is(i, IC_AT, 0 - 1)
      j = i + at
      m = 0 - 1
      k = j
      if iq_is(j, IC_HALF, 0 - 1) != 0
        m = 30
        k = j + 1
      end
      if iq_is(j, IC_QUART, 0 - 1) != 0
        m = 15
        k = j + 1
      end
      v = 0 - 1
      if m < 0
        v = iq_num(j)
        k = j + iq(20)
        if v >= 0
          if v < 60
            m = v
          end
        end
      end
      ; so many minutes past or to an hour
      if m >= 0
        s = 0
        if iq_is(k, IC_PAST, 0 - 1) != 0
          s = 1
        end
        if iq_is(k, IC_FILL, 3) != 0
          s = 2
        end
        if s != 0
          h = iq_num(k + 1)
          e = k + 1 + iq(20)
          if h >= 1
            if h <= 12
              if iq_is(e, IC_AMPM, 0 - 1) != 0
                h = iq_hour(h, iq_t(e, 4), early, 0)
                e += 1
              else
                h = iq_hour(h, 0, early, 0)
              end
              iq_use(i, e)
              if s == 1
                ret h * 60 + m
              end
              ret (h * 60 + 1440 - m) % 1440
            end
          end
        end
      end
      if v >= 0
        if v < 24
          good = at | loose
          m = 0
          if iq_t(k, 5) >= 0
            if iq_t(k, 2) == 2
              c = iq_t(k, 6)
              if c == 58
                good = 1
              end
              if c == 46
                c = 58
              end
              if c == 58
                m = iq_t(k, 5)
                k += 1
              end
            end
          end
          ap = 0
          if iq_is(k, IC_AMPM, 0 - 1) != 0
            ap = iq_t(k, 4)
            good = 1
            k += 1
          end
          ; "at 5 minutes": a length, not a time; "at 5%": neither
          if iq_is(k, IC_UNIT, 0 - 1) != 0
            good = 0
          end
          if m > 59
            good = 0
          end
          if good != 0
            z = 0
            if iq_t(j, 2) == 2
              if v < 10
                z = 1
              end
            end
            iq_use(i, k)
            ret iq_hour(v, ap, early, z) * 60 + m
          end
        end
      end
    end
  end
  ret 0 - 1
endfn

fn iq_today -> i64
  ret imax(gget(G_DAY) - 1, 0)
endfn
; the time now in minutes; 9:41 on a machine without a clock, as everywhere
fn iq_now -> i64
  v = gget(G_HM)
  if v == 0
    ret 581
  end
  ret (v - 1) / 100 * 60 + (v - 1) % 100
endfn
; the next day with this number in this month (mo 0: in any), from today on; -1 when there is none
fn iq_date d:i64 mo:i64 -> i64
  if d < 1
    ret 0 - 1
  end
  if d > 31
    ret 0 - 1
  end
  t = iq_today()
  for i 0 1500
    v = cal_to_ymd(t + i)
    if v % 100 == d
      if mo == 0
        ret t + i
      end
      if v / 100 % 100 == mo
        ret t + i
      end
    end
  end
  ret 0 - 1
endfn
; the day the line names, or -1
fn iq_day -> i64
  n = iq(0)
  today = iq_today()
  for i 0 n
    if iq_is(i, IC_DAY, 0 - 1) != 0
      v = iq_t(i, 4)
      a = i
      if v == 2
        v = 0
      end
      if v == 1
        if iq_is(i - 1, IC_PAST, 0 - 1) != 0
          if iq_is(i - 2, IC_PERIOD, 1) != 0
            v = 2
            a = i - 2
          end
        end
      end
      iq_use(a, i + 1)
      ret today + v
    end
    if iq_is(i, IC_WDAY, 0 - 1) != 0
      v = iq_t(i, 4)
      good = 1
      ; mon, wed, sat and sun are words of their own: only after "on", "every" or "next"
      if v >= 8
        good = iq_is(i - 1, IC_ONOFF, 1) | iq_is(i - 1, IC_EVERY, 0) | iq_is(i - 1, IC_LINK, 0 - 1)
      end
      if good != 0
        d = ((v & 7) + 7 - cal_weekday(today)) % 7
        if d == 0
          if iq_is(i - 1, IC_EVERY, 0) == 0
            d = 7
          end
        end
        iq_use(i, i + 1)
        ret today + d
      end
    end
    if iq_is(i, IC_IN, 0) != 0
      v = iq_num(i + 1)
      j = i + 1 + iq(20)
      if iq_is(i + 1, IC_FILL, 1) != 0
        v = 1
        j = i + 2
      end
      if v >= 0
        if v < 1000
          p = 0
          if iq_is(j, IC_PERIOD, 1) != 0
            p = 1
          end
          if iq_is(j, IC_PERIOD, 2) != 0
            p = 7
          end
          if p != 0
            iq_use(i, j + 1)
            ret today + v * p
          end
        end
      end
    end
    if iq_is(i, IC_LINK, 0 - 1) != 0
      if iq_is(i + 1, IC_PERIOD, 2) != 0
        iq_use(i, i + 2)
        ret today + 7
      end
    end
    ; "5 january", "5th of january", "january 5", "5/1", "the 5th"
    mo = 0
    d = iq_t(i, 5)
    if d >= 0
      j = i + 1
      o = iq_is(j, IC_ORD, 0 - 1)
      j += o
      if iq_is(j, IC_FILL, 6) != 0
        if iq_is(j + 1, IC_MONTH, 0 - 1) != 0
          j += 1
        end
      end
      if iq_is(j, IC_MONTH, 0 - 1) != 0
        mo = iq_t(j, 4)
        j += 1
      else
        if iq_t(j, 6) == 47
          mo = iq_t(j, 5)
          j += 1
        end
      end
      if mo + o > 0
        r = iq_date(d, imax(mo, 0))
        if r >= 0
          iq_use(i, j)
          ret r
        end
      end
    end
    if iq_is(i, IC_MONTH, 0 - 1) != 0
      d = iq_t(i + 1, 5)
      r = iq_date(d, iq_t(i, 4))
      if r >= 0
        iq_use(i, i + 2 + iq_is(i + 2, IC_ORD, 0 - 1))
        ret r
      end
    end
  end
  ret 0 - 1
endfn
; how it comes round: 0 once, 1 every day, 2 week, 3 month, 4 year, 5 on weekdays, 6 at weekends
fn iq_rep -> i64
  n = iq(0)
  for i 0 n
    if iq_is(i, IC_EVERY, 0 - 1) != 0
      v = iq_t(i, 4)
      if v != 0
        iq_use(i, i + 1)
        ret v
      end
      if iq_is(i + 1, IC_WDAY, 0 - 1) != 0
        ret 2
      end
      if iq_is(i + 1, IC_PERIOD, 0 - 1) != 0
        v = iq_t(i + 1, 4)
        iq_use(i, i + 2)
        if v >= 7
          ret 1
        end
        ret v
      end
    end
    if iq_is(i, IC_PERIOD, 0 - 1) != 0
      v = iq_t(i, 4)
      if v == 5
        iq_use(i, i + 1)
        ret v
      end
      if v == 6
        iq_use(i, i + 1)
        ret v
      end
    end
  end
  ret 0
endfn

; what is left of the line once the times are taken out, as it was typed, into IQX from its first word on; how long it is
fn iq_rest from:i64 -> i64
  q = static QB
  x = static IQX
  n = iq(0)
  m = 0
  lead = 1
  for i from n
    ok = 1
    if iq_t(i, 7) != 0
      ok = 0
    end
    if lead * ok != 0
      ; "me to", "about", "that"
      if iq_is(i, IC_FILL, 3) | iq_is(i, IC_FILL, 5) | iq_is(i, IC_FILL, 6) | iq_is(i, IC_FILL, 4) != 0
        ok = 0
      end
    end
    if ok != 0
      lead = 0
      a = iq_t(i, 1)
      l = iq_t(i, 2)
      if m > 0
        ; the sign that stood between them stays; words that were apart stay apart
        if a > 0
          if q[a - 1] == 32
            x[m] = 32
            m += 1
          else
            if iq_t(i - 1, 7) == 0
              if iq_low(q[a - 1]) == 0
                x[m] = q[a - 1]
                m += 1
              end
            else
              x[m] = 32
              m += 1
            end
          end
        end
      end
      if m + l > 76
        break
      end
      for j 0 l
        x[m + j] = q[a + j]
      end
      m += l
    end
  end
  if m > 0
    if x[0] >= 97
      if x[0] <= 122
        x[0] = x[0] - 32
      end
    end
  end
  iq_set(22, m)
  ret m
endfn

; ---------------------------------------------------------------- the actions
fn iq_is_act k:i64 a:i64 b:i64 c:i64 d:i64
  iq_set(1, k)
  iq_set(2, a)
  iq_set(3, b)
  iq_set(4, c)
  iq_set(5, d)
endfn
; a time without a day: today while it is still to come, else tomorrow
fn iq_next tm:i64 -> i64
  if tm > iq_now()
    ret iq_today()
  end
  ret iq_today() + 1
endfn

fn iq_a_timer -> i64
  t = iq_has(IC_TIMER, 0 - 1)
  if t == 0
    if iq_has(IC_WAKE, 0 - 1) * iq_has(IC_IN, 0 - 1) == 0
      ret 0
    end
  end
  if t != 0
    if iq_has(IC_TURN, 2) | iq_has(IC_TURN, 4) != 0
      if iq(0) <= 5
        iq_is_act(IA_STOP, 0, 0, 0, 0)
        ret iq(27)
      end
    end
  end
  s = iq_dur()
  if s == 0
    if t == 0
      ret 0
    end
    ; "timer 5": minutes
    n = iq(0)
    for i 0 n
      v = iq_num(i)
      if v > 0
        if v < 6000
          s = v * 60
          if iq_t(i + iq(20), 6) == 58
            ; "timer 1:30"
            v2 = iq_t(i + iq(20), 5)
            if v2 >= 0
              s += imin(v2, 59)
            end
          end
          break
        end
      end
    end
  end
  if s <= 0
    ret 0
  end
  if s >= 360000
    ret 0
  end
  iq_is_act(IA_TIMER, s, 0, 0, 0)
  ret 1
endfn

; an alarm, or a reminder where the Clock has no such alarm (another day than the next, every week)
fn iq_a_alarm -> i64
  w = iq_has(IC_WAKE, 0 - 1)
  if w == 0
    if iq_has(IC_ALARM, 0 - 1) == 0
      ret 0
    end
  end
  iq_part()
  rep = iq_rep()
  day = iq_day()
  tm = iq_time(1, 1)
  if tm < 0
    ret 0
  end
  nx = iq_next(tm)
  rem = 0
  if day < 0
    day = nx
  else
    if day != nx
      rem = 1
    end
  end
  if rep >= 2
    if rep <= 4
      rem = 1
    end
  end
  if rem != 0
    if rep >= 5
      ret 0
    end
    x = static IQX
    a = static ATB
    m = atext(AT_IQ_ALARMW)
    for i 0 m
      x[i] = a[i]
    end
    iq_set(22, m)
    iq_is_act(IA_REMIND, day, tm, rep, 0)
    ret 1
  end
  iq_is_act(IA_ALARM, day, tm, rep, 0)
  ret 1
endfn

fn iq_a_remind -> i64
  r = iq_find(IC_REMIND, 0 - 1)
  if r < 0
    ret 0
  end
  if iq_t(r, 4) == 1
    ; "remember to buy milk", "don't forget the milk"; "I remember a song" is neither
    if r > 1
      ret 0
    end
    if r == 1
      if iq_is(0, IC_DONT, 0 - 1) == 0
        ret 0
      end
    end
  end
  for i 0 r
    k = iq_t(i, 3)
    if k != IC_FILL
      if k != IC_DONT
        ret 0
      end
    end
  end
  iq_part()
  rep = iq_rep()
  if rep >= 5
    ret 0
  end
  day = 0 - 1
  tm = 0 - 1
  if iq_has(IC_IN, 0 - 1) != 0
    s = iq_dur()
    if s > 0
      tm = iq_today() * 1440 + iq_now() + (s + 59) / 60
      day = tm / 1440
      tm = tm % 1440
    end
  end
  if tm < 0
    day = iq_day()
    tm = iq_time(0, 0)
    if tm < 0
      if iq(21) == 2
        if iq_has(IC_DAY, 2) != 0
          tm = 1200
        end
      end
    end
    if day < 0
      if tm >= 0
        day = iq_next(tm)
      else
        if rep != 0
          day = iq_today()
        end
      end
    end
  end
  if iq_rest(r + 1) == 0
    ret 0
  end
  iq_is_act(IA_REMIND, day, tm, rep, 0)
  ret 1
endfn

; "dentist on tuesday at 3": it names a day, and a time or a word like appointment
fn iq_a_event -> i64
  if iq(0) > 16
    ret 0
  end
  k = iq_t(0, 3)
  if k == IC_OPEN
    ret 0
  end
  if k == IC_CALL
    ret 0
  end
  iq_part()
  rep = iq_rep()
  if rep >= 5
    ret 0
  end
  day = iq_day()
  if day < 0
    ret 0
  end
  tm = iq_time(0, 0)
  if tm < 0
    if iq_has(IC_EVENT, 0 - 1) == 0
      ret 0
    end
  end
  if iq_rest(0) < 2
    ret 0
  end
  iq_is_act(IA_EVENT, day, tm, rep, 0)
  ret 1
endfn

fn iq_a_switch -> i64
  n = iq(0)
  if n > 7
    ret 0
  end
  on = 0 - 1
  if iq_has(IC_ONOFF, 1) != 0
    on = 1
  end
  if iq_has(IC_TURN, 1) != 0
    on = 1
  end
  if iq_has(IC_ONOFF, 0) != 0
    on = 0
  end
  if iq_has(IC_TURN, 2) != 0
    on = 0
  end
  i = iq_find(IC_SWITCH, 0 - 1)
  s = 0 - 1
  if i >= 0
    s = iq_t(i, 4)
  end
  w = 0 - 1
  if s == 0
    w = 0
  end
  if s == 1
    ; "turn on light mode"
    if iq_has(IC_MODE, 0) != 0
      w = 0
      on = 1 - on
    end
  end
  if iq_has(IC_PERIOD, 9) | iq_has(IC_SWITCH, 2) != 0
    if iq_has(IC_SWITCH, 1) | iq_has(IC_SWITCH, 2) != 0
      w = 2
      if iq_has(IC_ONOFF, 0 - 1) == 0
        if iq_has(IC_TURN, 0 - 1) == 0
          on = 0 - 1
        end
      end
    end
  end
  if s == 3
    w = 3
    on = 1 - on
    ; "less animation", "more animation"
    if iq_has(IC_MODE, 1) != 0
      on = 1
    end
    if iq_has(IC_UPDOWN, 1) != 0
      on = 0
    end
  end
  if s == 4
    w = 4
  end
  v = iq_has(IC_VOL, 0 - 1)
  if s == 5
    w = 6
    if on < 0
      on = 1
    end
  end
  if s == 6
    w = 6
    on = 0
  end
  if s < 0
    if v != 0
      w = 6
      on = 1 - on
    end
  end
  if w < 0
    ret 0
  end
  if on < 0
    ret 0
  end
  if on > 1
    ret 0
  end
  iq_is_act(IA_SWITCH, w, on, 0, 0)
  ret 1
endfn

; louder, quieter, brighter, or to a number
fn iq_a_level -> i64
  n = iq(0)
  if n > 7
    ret 0
  end
  k = 0
  c = S_VOL
  d = 0
  if iq_has(IC_VOL, 0 - 1) != 0
    k = IA_VOL
  end
  if iq_has(IC_LOUD, 1) != 0
    k = IA_VOL
    d = 1
  end
  if iq_has(IC_LOUD, 2) != 0
    if d == 1
      ; "louder or quieter" says what a thing does
      ret 0
    end
    k = IA_VOL
    d = 2
  end
  if iq_has(IC_BRIGHT, 0 - 1) != 0
    k = IA_BRIGHT
    c = S_BRIGHT
    d = iq_t(iq_find(IC_BRIGHT, 0 - 1), 4)
  end
  if iq_has(IC_UPDOWN, 0 - 1) != 0
    d = iq_t(iq_find(IC_UPDOWN, 0 - 1), 4)
    if d == 3
      d = 2
    end
  end
  if iq_has(IC_FILL, 7) != 0
    d = 1
  end
  if k == 0
    ; "turn it up"
    if iq_is(0, IC_TURN, 3) * d == 0
      ret 0
    end
    if n != 3
      ret 0
    end
    k = IA_VOL
  end
  v = 0 - 1
  for i 0 n
    if v < 0
      v = iq_num(i)
    end
  end
  if v < 0
    if d == 0
      ret 0
    end
    v = ss_get(c)
    if d == 1
      v += 15
    else
      v -= 15
    end
  end
  low = 0
  if k == IA_BRIGHT
    low = 10
  end
  iq_is_act(k, clamp(v, low, 100), 0, 0, 0)
  ret 1
endfn

fn iq_a_power -> i64
  if iq(0) > 5
    ret 0
  end
  i = iq_find(IC_POWER, 0 - 1)
  m = iq_has(IC_THING, 0 - 1)
  w = 0 - 1
  if i >= 0
    w = iq_t(i, 4)
    if w == 4
      w = 0 - 1
      if iq_has(IC_UPDOWN, 2) != 0
        w = 2
      end
    end
    if w == 5
      w = 0 - 1
      if iq_has(IC_ONOFF, 0) != 0
        w = 2
      end
    end
    if w == 1
      if iq(0) > 1
        if m == 0
          w = 0 - 1
        end
      end
    end
    ; "sleep sounds", "lock screen picture": only by itself, or said of the computer
    if iq(0) - iq_has(IC_FILL, 2) - m - iq_has(IC_FILL, 0) - iq_has(IC_UPDOWN, 2) - iq_has(IC_ONOFF, 0) - iq_has(IC_FILL, 3) > 1
      w = 0 - 1
    end
  else
    if m != 0
      if iq_has(IC_ONOFF, 0) * iq_has(IC_TURN, 3) != 0
        w = 2
      end
    end
  end
  if w < 0
    ret 0
  end
  iq_is_act(IA_POWER, w, 0, 0, 0)
  ret 1
endfn

; ---------------------------------------------------------------- sums: numbers in ten-thousandths, * and / before + and -
; a times b, or -1 << 62 when it does not fit
fn iq_mul a:i64 b:i64 -> i64
  neg = 0
  if a < 0
    a = 0 - a
    neg = 1
  end
  if b < 0
    b = 0 - b
    neg = 1 - neg
  end
  if a % 10000 != 0
    t = a
    a = b
    b = t
  end
  whole = 0
  if a % 10000 == 0
    a = a / 10000
    whole = 1
  end
  if a != 0
    if b > 4000000000000000000 / a
      ret 0 - 4611686018427387904
    end
  end
  r = a * b
  if whole == 0
    r = (r + 5000) / 10000
  end
  if neg != 0
    ret 0 - r
  end
  ret r
endfn
fn iq_div a:i64 b:i64 -> i64
  neg = 0
  if a < 0
    a = 0 - a
    neg = 1
  end
  if b <= 0
    ret 0 - 4611686018427387904
  end
  if a > 400000000000000
    ret 0 - 4611686018427387904
  end
  r = (a * 10000 + b / 2) / b
  if neg != 0
    ret 0 - r
  end
  ret r
endfn
; the sign that joins word i to what stands before it: 1 + 2 - 3 * 4 / 5 "% of", 0 none
fn iq_op i:i64 -> i64
  if iq_is(i, IC_OP, 0 - 1) != 0
    ret iq_t(i, 4)
  end
  c = iq_t(i, 6)
  if c == 43
    ret 1
  end
  if c == 45
    ret 2
  end
  if c == 42
    ret 3
  end
  if c == 47
    ret 4
  end
  if c == 37
    ret 5
  end
  ret 0
endfn
fn iq_a_sum -> i64
  n = iq(0)
  i = 0
  ; "what is", "how much is"
  while i < n
    if iq_t(i, 3) != IC_ASKW
      if iq_is(i, IC_FILL, 0 - 1) == 0
        break
      end
    end
    i += 1
  end
  bad = 0 - 4611686018427387904
  acc = 0
  cur = 0
  sg = 1
  op = 0
  cnt = 0
  while i < n
    v = iq_num(i)
    if v < 0
      ret 0
    end
    if v > 100000000000
      ret 0
    end
    big = 0
    if v >= 1000
      big = 1
    end
    i += iq(20)
    v = v * 10000
    if iq_t(i, 5) >= 0
      if iq_t(i, 6) == 46
        l = iq_t(i, 2)
        if l > 4
          ret 0
        end
        f = iq_t(i, 5)
        while l < 4
          f = f * 10
          l += 1
        end
        v += f
        i += 1
      end
    end
    if cnt == 0
      cur = v
    end
    if op == 1
      acc += sg * cur
      sg = 1
      cur = v
    end
    if op == 2
      acc += sg * cur
      sg = 0 - 1
      cur = v
    end
    if op == 3
      cur = iq_mul(cur, v)
    end
    if op == 4
      cur = iq_div(cur, v)
    end
    if op == 5
      cur = iq_div(iq_mul(cur, v), 1000000)
    end
    if cur == bad
      ret 0
    end
    cnt += 1
    if i >= n
      break
    end
    op = iq_op(i)
    if op == 0
      ret 0
    end
    ; 555-1234 is a telephone number
    if op == 2
      q = static QB
      if iq_t(i, 6) == 45
        if q[iq_t(i, 1) - 2] != 32
          if iq_t(i, 5) >= 1000
            ret 0
          end
          if big != 0
            ret 0
          end
        end
      end
    end
    if iq_is(i, IC_OP, 0 - 1) != 0
      i += 1
    end
    ; "divided by", "15% of"
    if iq_is(i, IC_AT, 0 - 1) != 0
      i += 1
    end
    if iq_is(i, IC_FILL, 6) != 0
      i += 1
    end
    if i >= n
      ret 0
    end
  end
  if cnt < 2
    ret 0
  end
  iq_is_act(IA_SUM, acc + sg * cur, 0, 0, 0)
  ret 1
endfn

; ---------------------------------------------------------------- reading the line
; put the words back for the next rule
fn iq_fresh
  t = static IQT
  n = iq(0)
  for i 0 n
    t.u64[i * 8 + 7] = 0
  end
endfn
fn iq_act_find
  iq_is_act(0, 0, 0, 0, 0)
  if iq(0) == 0
    ret
  end
  if iq_a_sum() != 0
    ret
  end
  ; the first word that is not politeness: a question is never an action
  i = 0
  while iq_is(i, IC_FILL, 0 - 1) != 0
    i += 1
  end
  q = static QB
  if iq_is(i, IC_ASKW, 0 - 1) | iq_is(i, IC_AI, 0 - 1) != 0
    ret
  end
  if q[gget(G_QLEN) - 1] == 63
    ret
  end
  for k 0 7
    iq_fresh()
    r = 0
    if k == 0
      r = iq_a_timer()
    end
    if k == 1
      r = iq_a_remind()
    end
    if k == 2
      r = iq_a_alarm()
    end
    if k == 3
      r = iq_a_level()
    end
    if k == 4
      r = iq_a_switch()
    end
    if k == 5
      r = iq_a_power()
    end
    if k == 6
      r = iq_a_event()
    end
    if r != 0
      ret
    end
  end
  iq_is_act(0, 0, 0, 0, 0)
endfn
; is it for VEGA or the agents? 2: surely, 1: it begins with where or which, so a place that fits goes first
fn iq_ask_find
  iq_set(6, 0)
  n = iq(0)
  if n < 2
    ret
  end
  i = 0
  while iq_is(i, IC_FILL, 0 - 1) != 0
    i += 1
  end
  q = static QB
  if q[gget(G_QLEN) - 1] == 63
    iq_set(6, 2)
  end
  if iq_is(i, IC_AI, 0 - 1) != 0
    if i + 1 < n
      iq_set(6, 2)
    end
  end
  if iq_is(i, IC_ASKW, 0) != 0
    iq_set(6, 2)
  end
  if iq_is(i, IC_ASKW, 1) != 0
    if n - i >= 3
      iq_set(6, 2)
    end
  end
  if iq_is(i, IC_ASKW, 2) != 0
    iq_set(6, 1)
  end
endfn
; a job the agents' own rules know by its words: they are asked only when the line is no action and says who or what to look at
fn iq_job_first -> i64
  i = 0
  while iq_is(i, IC_FILL, 0 - 1) != 0
    i += 1
  end
  ret iq_is(i, IC_JOB, 0 - 1)
endfn
fn iq_job_find
  if iq(1) != 0
    ret
  end
  if iq(0) < 3
    ret
  end
  if iq_job_first() == 0
    if iq(6) != 2
      ret
    end
  end
  q = static QB
  n = gget(G_QLEN)
  s = slice q 0 n
  c = agc_guess(s)
  if c > 0
    iq_is_act(IA_JOB, c - 1, 0, 0, 0)
  end
endfn

; the line has changed: read it. find.p calls this first
fn iq_read
  iq_open()
  h = iq_sum32()
  if h == iq(28)
    if iq(7) != 0
      ret
    end
  end
  iq_set(28, h)
  iq_set(7, 0)
  iq_words()
  n = iq(0)
  ; the words that say something: not politeness, not "open", "find", "number of"
  first = n
  many = 0
  iq_set(15, 0)
  for i 0 n
    k = iq_t(i, 3)
    if k == IC_CALL
      iq_set(15, 1)
    end
    if iq_plain(i) != 0
      many += 1
      if first == n
        first = i
      end
    end
  end
  iq_set(13, first)
  iq_set(14, many)
  iq_set(27, iq_timer_runs())
  iq_act_find()
  iq_ask_find()
  iq_people_find()
  iq_mean()
  iq_job_find()
endfn
fn iq_plain i:i64 -> i64
  k = iq_t(i, 3)
  if k == IC_FILL
    ret 0
  end
  if k == IC_OPEN
    ret 0
  end
  if k == IC_CALL
    ret 0
  end
  if k == IC_ASKW
    ret 0
  end
  ret 1
endfn
fn iq_act -> i64
  ret iq(1)
endfn
fn iq_asks -> i64
  ret iq(6)
endfn
fn iq_done -> i64
  ret iq(7)
endfn

; ---------------------------------------------------------------- names: every word that says something stands in s ("open my tax letter")
fn iq_at s:buf at:i64 i:i64 -> i64
  q = static QB
  a = iq_t(i, 1)
  l = iq_t(i, 2)
  k = 0
  n = len(s)
  for j 0 l
    c = q[a + j]
    if c == 39
      ; "anna's"
      ret 1
    end
    if at + j >= n
      ret 0
    end
    if dr_low(c) != dr_low(s[at + j])
      ; "annas number"
      if j > 2
        if j == l - 1
          if dr_low(c) == 115
            ret iq(15)
          end
        end
      end
      ret 0
    end
  end
  ret 1
endfn
; does word i start a word of s
fn iq_starts s:buf i:i64 -> i64
  n = len(s)
  for at 0 n
    ok = 1
    if at > 0
      if iq_low(s[at - 1]) != 0
        ok = 0
      end
    end
    if ok != 0
      if iq_at(s, at, i) != 0
        ret 1
      end
    end
  end
  ret 0
endfn
; s has every word that says something; only when there is something to leave out or to put in another order, since the line as it
; stands is looked for already (dr_has)
fn iq_name s:buf -> i64
  n = iq(0)
  m = iq(14)
  if m == 0
    ret 0
  end
  if n < 2
    ret 0
  end
  for i 0 n
    if iq_plain(i) != 0
      if iq_starts(s, i) == 0
        ret 0
      end
    end
  end
  ret 1
endfn
; one letter wrong, missing, too many or two swapped, in a word of five letters or more: "calculater", "calender"
fn iq_near s:buf i:i64 -> i64
  q = static QB
  a = iq_t(i, 1)
  l = iq_t(i, 2)
  n = len(s)
  if l < 5
    ret 0
  end
  if n > l + 1
    ret 0
  end
  if l > n + 1
    ret 0
  end
  p = 0
  while p < imin(l, n)
    if dr_low(q[a + p]) != dr_low(s[p])
      break
    end
    p += 1
  end
  if p == 0
    ret 0
  end
  e = 0
  while e < imin(l, n) - p
    if dr_low(q[a + l - 1 - e]) != dr_low(s[n - 1 - e])
      break
    end
    e += 1
  end
  if imax(l, n) - p - e <= 1
    ret 1
  end
  if l == n
    if l - p - e == 2
      if dr_low(q[a + p]) == dr_low(s[p + 1])
        if dr_low(q[a + p + 1]) == dr_low(s[p])
          ret 1
        end
      end
    end
  end
  ret 0
endfn
; app a by the words of the line: "open calculator", "calculater"
fn iq_app a:i64 -> i64
  b = static TXT
  n = text(app_tk(a))
  s = slice b 0 n
  if iq_name(s) != 0
    ret 1
  end
  if iq(14) == 1
    ret iq_near(s, iq(13))
  end
  ret 0
endfn

; ---------------------------------------------------------------- people
fn iq_file k:i64 -> i64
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
  ret ino
endfn
; file ino into b; its length, -1 when it is too long
fn iq_load ino:i64 b:buf -> i64
  if ino == 0
    ret 0
  end
  z = afs_size(ino)
  if z > 32000
    ret 0 - 1
  end
  if z <= 0
    ret 0
  end
  s = slice b 0 z
  ret afs_read(ino, 0, s, z)
endfn
; a card's value b[p..e) to d[at..at+cap); returns its length
fn iq_take d:buf at:i64 cap:i64 p:i64 e:i64 -> i64
  b = static IQF
  n = 0
  while p < e
    c = b[p]
    if c == 92
      p += 1
      if p < e
        c = b[p]
      end
    end
    if c >= 32
      if c <= 126
        if n < cap
          d[at + n] = c
          n += 1
        end
      end
    end
    p += 1
  end
  ret n
endfn
; the first letters of the line b[p..) are those of app string k and end at : or ;
fn iq_key p:i64 e:i64 k:i64 -> i64
  b = static IQF
  a = static ATB
  n = atext(k)
  if p + n >= e
    ret 0
  end
  for i 0 n
    if dr_low(b[p + i]) != dr_low(a[i])
      ret 0
    end
  end
  c = b[p + n]
  if c == 58
    ret 1
  end
  if c == 59
    ret 1
  end
  ret 0
endfn
; the contacts, read again when their file has changed. The Contacts app writes them (pkg/contacts); a longer file is read in part
fn iq_book
  ino = iq_file(AT_IQ_VCF)
  key = 1
  if ino != 0
    key = ino * 4294967296 + (vget(ino, V_VER) & 0x7fffffff) + 2
  end
  if key == iq(16)
    ret
  end
  iq_set(16, key)
  iq_set(17, 0)
  if ino == 0
    ret
  end
  b = static IQF
  c = static IQC
  co = static IQCO
  cl = static IQCL
  size = afs_size(ino)
  off = 0
  n = 0
  on = 0
  while off < size
    z = imin(size - off, 32768)
    s = slice b 0 z
    z = afs_read(ino, off, s, z)
    if z <= 0
      break
    end
    p = 0
    last = 0
    while p < z
      e = p
      while e < z
        if b[e] == 10
          break
        end
        e += 1
      end
      if e == z
        if off + z < size
          if p > 0
            break
          end
        end
      end
      last = e + 1
      col = p
      while col < e
        if b[col] == 58
          break
        end
        col += 1
      end
      if iq_key(p, e, AT_IQ_VB) != 0
        if n < IQ_PEOPLE
          on = 1
          for k 0 4
            cl.u64[n * 4 + k] = 0
          end
        end
      end
      if on != 0
        if iq_key(p, e, AT_IQ_VN) != 0
          cl.u64[n * 4] = iq_take(c, n * 128, 47, col + 1, e)
        end
        if iq_key(p, e, AT_IQ_VT) != 0
          if cl.u64[n * 4 + 1] == 0
            cl.u64[n * 4 + 1] = iq_take(c, n * 128 + 48, 31, col + 1, e)
          end
        end
        if iq_key(p, e, AT_IQ_VM) != 0
          if cl.u64[n * 4 + 2] == 0
            cl.u64[n * 4 + 2] = iq_take(c, n * 128 + 80, 47, col + 1, e)
          end
        end
        if iq_key(p, e, AT_IQ_VO) != 0
          cl.u64[n * 4 + 3] = iq_take(co, n * 32, 31, col + 1, e)
        end
        if iq_key(p, e, AT_IQ_VE) != 0
          on = 0
          n += 1
        end
      end
      p = e + 1
    end
    if last == 0
      break
    end
    off += last
  end
  iq_set(17, n)
endfn
; the line is a number: its digits, without the signs and the first 0 or +44, stand in contact i's number
fn iq_dials i:i64 -> i64
  q = static QB
  c = static IQC
  cl = static IQCL
  x = static IQS
  ql = gget(G_QLEN)
  n = 0
  for k 0 ql
    if iq_dig(q[k]) != 0
      if n + q[k] != 48
        x[n] = q[k]
        n += 1
      end
    else
      if iq_low(q[k]) != 0
        ret 0
      end
    end
  end
  if n < 3
    ret 0
  end
  m = 0
  l = cl.u64[i * 4 + 1]
  for k 0 l
    v = c[i * 128 + 48 + k]
    if iq_dig(v) != 0
      x[128 + m] = v
      m += 1
    end
  end
  at = 0
  while at + n <= m
    good = 1
    for k 0 n
      if x[128 + at + k] != x[k]
        good = 0
        break
      end
    end
    if good != 0
      ret 1
    end
    at += 1
  end
  ret 0
endfn
fn iq_known i:i64 -> i64
  if iq_dials(i) != 0
    ret 1
  end
  n = iq(0)
  if iq(14) == 0
    ret 0
  end
  c = static IQC
  co = static IQCO
  cl = static IQCL
  a = i * 128
  l = cl.u64[i * 4]
  nm = slice c a l
  a += 80
  l = cl.u64[i * 4 + 2]
  em = slice c a l
  a = i * 32
  l = cl.u64[i * 4 + 3]
  cm = slice co a l
  for k 0 n
    if iq_plain(k) != 0
      if iq_t(k, 2) < 2
        if n > 1
          ret 0
        end
      end
      if iq_starts(nm, k) == 0
        if iq_starts(em, k) == 0
          if iq_starts(cm, k) == 0
            ret 0
          end
        end
      end
    end
  end
  ret 1
endfn
fn iq_people_find
  iq_set(18, 0)
  iq_book()
  p = static IQP
  n = iq(17)
  m = 0
  for i 0 n
    if iq_known(i) != 0
      if m < 8
        p.u64[m] = i
      end
      m += 1
    end
  end
  iq_set(18, m)
endfn
fn iq_people -> i64
  ret iq(18)
endfn
fn iq_person i:i64 -> i64
  p = static IQP
  ret p.u64[i]
endfn
; contact i into IQS: f 0 the name, 1 the number (the email when there is none, or when that was asked for), 2 the other of the two;
; returns the length
fn iq_who i:i64 f:i64 -> i64
  c = static IQC
  cl = static IQCL
  x = static IQS
  k = f
  if f != 0
    if iq_has(IC_CALL, 1) != 0
      k = 3 - f
    end
    if cl.u64[i * 4 + 1] == 0
      k = 3 - f
      if f == 1
        k = 2
      end
    end
  end
  n = cl.u64[i * 4 + k]
  a = i * 128
  if k != 0
    a += 16 + k * 32
  end
  for j 0 n
    x[j] = c[a + j]
  end
  ret n
endfn

; ---------------------------------------------------------------- meaning
fn iq_mean
  iq_set(23, 0)
  a = static ASSETS
  m = static IQM
  h = static IQH
  q = static QB
  nt = iq_u2(0)
  nw = iq_u2(2)
  for i 0 nt
    m.u64[i] = 0
  end
  n = iq(0)
  for i 0 n
    ; the word without its ending (stem in tools/gensmart.py)
    at = iq_t(i, 1)
    l = iq_t(i, 2)
    w = 5381
    c0 = 0
    c1 = 0
    c2 = 0
    cnt = 0
    for j 0 l
      c = q[at + j]
      if c != 39
        cnt += 1
        c2 = c1
        c1 = c0
        c0 = dr_low(c)
      end
    end
    keep = cnt
    y = 0
    if c0 == 115
      if cnt > 3
        if c1 != 115
          keep = cnt - 1
        end
      end
      if cnt > 4
        if c1 == 101
          if c2 == 105
            keep = cnt - 3
            y = 1
          end
        end
      end
    end
    cnt = 0
    for j 0 l
      c = q[at + j]
      if c != 39
        if cnt < keep
          w = iq_step(w, dr_low(c))
        end
        cnt += 1
      end
    end
    if y != 0
      w = iq_step(w, 121)
    end
    if iq_t(i, 5) < 0
      p = P_SMART + iq(24)
      lo = w & 255
      hi = w >> 8
      for z 0 nw
        k = a[p + 3]
        if a[p] == lo
          if (a[p + 1] | (a[p + 2] << 8)) == hi
            for j 0 k
              t = a[p + 4 + j]
              v = a[p + 4 + k + j / 2]
              if j % 2 != 0
                v = v >> 4
              end
              m.u64[t] = m.u64[t] + (v & 15)
            end
            break
          end
        end
        p += 4 + k + (k + 1) / 2
      end
    end
  end
  ; the best four, those at least half as near as the best
  best = 0
  r = 0
  while r < 4
    b = 0 - 1
    v = 0
    for i 0 nt
      if m.u64[i] > v
        v = m.u64[i]
        b = i
      end
    end
    if b < 0
      break
    end
    if best == 0
      best = v
    end
    if v < IQ_FLOOR
      break
    end
    if v * 2 < best
      break
    end
    m.u64[b] = 0
    k = a[P_SMART + 8 + b * 2 + 1]
    id = a[P_SMART + 8 + b * 2]
    ok = 1
    if k == 0
      ok = 0
    end
    if k == 1
      ok = app_has(id)
    end
    if ok != 0
      h.u64[r] = k | (id << 8)
      r += 1
    end
  end
  iq_set(23, r)
endfn
const IQ_FLOOR 6
fn iq_hits -> i64
  ret iq(23)
endfn
; found by meaning, best first: 1 an app or 2 a page of Settings, and << 8 which (the same numbers as DS_APP and DS_SET)
fn iq_hit i:i64 -> i64
  h = static IQH
  ret h.u64[i]
endfn

; ---------------------------------------------------------------- the action in words, into IQS
fn iq_c c:i64
  x = static IQS
  n = iq(19)
  if n < 250
    x[n] = c
    iq_set(19, n + 1)
  end
endfn
fn iq_k k:i64
  a = static ATB
  n = atext(k)
  for i 0 n
    iq_c(a[i])
  end
endfn
fn iq_v v:i64
  t = static IQM
  n = uw_itoa(t, 0, v)
  for i 0 n
    iq_c(t[i])
  end
endfn
fn iq_hm tm:i64
  iq_c(48 + tm / 600)
  iq_c(48 + tm / 60 % 10)
  iq_c(58)
  iq_c(48 + tm % 60 / 10)
  iq_c(48 + tm % 10)
endfn
fn iq_unit v:i64 k:i64
  if v == 0
    ret
  end
  if iq(19) > 0
    x = static IQS
    if x[iq(19) - 1] != 32
      iq_c(32)
    end
  end
  iq_v(v)
  iq_c(32)
  iq_k(k)
  if v != 1
    iq_c(115)
  end
endfn
fn iq_dayw d:i64
  v = d - iq_today()
  if v == 0
    iq_k(AT_IQ_TODAY)
    ret
  end
  if v == 1
    iq_k(AT_IQ_TOMORROW)
    ret
  end
  iq_k(AT_DAY0 + cal_weekday(d))
  iq_c(32)
  y = cal_to_ymd(d)
  iq_v(y % 100)
  iq_c(32)
  iq_k(AT_MON1 + y / 100 % 100 - 1)
  if y / 10000 != cal_to_ymd(iq_today()) / 10000
    iq_c(32)
    iq_v(y / 10000)
  end
endfn
fn iq_when d:i64 tm:i64 rep:i64
  if d < 0
    iq_k(AT_IQ_NODAY)
    ret
  end
  iq_dayw(d)
  if tm >= 0
    iq_k(AT_IQ_ATW)
    iq_hm(tm)
  end
  if rep != 0
    iq_k(AT_IQ_R1 + rep - 1)
  end
endfn
fn iq_number v:i64
  if v < 0
    iq_c(45)
    v = 0 - v
  end
  iq_v(v / 10000)
  f = v % 10000
  if f != 0
    iq_c(46)
    d = 1000
    while f > 0
      iq_c(48 + f / d)
      f = f % d
      d = d / 10
    end
  end
endfn
fn iq_title
  x = static IQX
  n = iq(22)
  for i 0 n
    iq_c(x[i])
  end
endfn
; f 0 what will be done, 1 the line under it; the length
fn iq_say f:i64 -> i64
  iq_set(19, 0)
  k = iq(1)
  a = iq(2)
  b = iq(3)
  c = iq(4)
  if f == 0
    if k == IA_TIMER
      iq_k(AT_IQ_TIMER)
      iq_unit(a / 3600, AT_IQ_HOUR)
      iq_unit(a / 60 % 60, AT_IQ_MIN)
      iq_unit(a % 60, AT_IQ_SEC)
    end
    if k == IA_ALARM
      iq_k(AT_IQ_ALARM)
      iq_hm(b)
    end
    if k == IA_REMIND
      iq_k(AT_IQ_REMIND)
      iq_title()
    end
    if k == IA_EVENT
      iq_k(AT_IQ_EVENT)
      iq_title()
    end
    if k == IA_SWITCH
      iq_k(AT_IQ_OFF + b)
      iq_k(dsw_get(a, 0))
    end
    if k == IA_VOL
      iq_k(AT_IQ_VOL)
      iq_v(a)
    end
    if k == IA_BRIGHT
      iq_k(AT_IQ_BRIGHT)
      iq_v(a)
    end
    if k == IA_POWER
      iq_k(AT_IQ_P0 + a)
    end
    if k == IA_SUM
      iq_number(a)
    end
    if k == IA_STOP
      iq_k(AT_IQ_STOP)
    end
    if k == IA_JOB
      t = static IQS
      iq_set(19, imin(agc_title(a, t), 200))
    end
    ret iq(19)
  end
  if k == IA_TIMER
    iq_k(AT_IQ_RINGS)
    iq_hm((iq_now() + (a + 59) / 60) % 1440)
    if iq(27) != 0
      iq_k(AT_IQ_INSTEAD)
    end
  end
  if k == IA_ALARM
    iq_when(a, 0 - 1, c)
  end
  if k == IA_REMIND
    iq_when(a, b, c)
  end
  if k == IA_EVENT
    iq_when(a, b, c)
  end
  if k == IA_SWITCH
    iq_k(dsw_get(a, 1))
  end
  if k == IA_VOL
    iq_k(AT_IQ_NOWIS)
    iq_v(ss_get(S_VOL))
  end
  if k == IA_BRIGHT
    iq_k(AT_IQ_NOWIS)
    iq_v(ss_get(S_BRIGHT))
  end
  if k == IA_POWER
    iq_k(AT_IQ_P0D + a)
  end
  if k == IA_SUM
    iq_k(AT_IQ_COPY)
  end
  if k == IA_JOB
    iq_k(AT_IQ_JOBD)
  end
  if k == IA_STOP
    iq_k(AT_IQ_T_CLOCK)
  end
  ret iq(19)
endfn
; the app an action belongs to, for its picture; 0 when it is a setting
fn iq_act_app -> i64
  k = iq(1)
  if k == IA_TIMER
    ret IQ_CLOCK_APP
  end
  if k == IA_ALARM
    ret IQ_CLOCK_APP
  end
  if k == IA_STOP
    ret IQ_CLOCK_APP
  end
  if k == IA_REMIND
    ret DUE_APP_REM
  end
  if k == IA_EVENT
    ret A_CAL
  end
  if k == IA_SUM
    ret A_CALC
  end
  if k == IA_JOB
    ret A_HIVE
  end
  ret 0
endfn
; what happened, in words: f 0 the title, 1 the line under it
fn iq_said f:i64 -> i64
  d = iq(7)
  if f != 0
    if d == 1
      n = iq_say(0)
      if iq(9) == 0
        ret n
      end
      if iq(1) == IA_SUM
        ret n
      end
      if iq(1) == IA_TIMER
        ret iq_say(1)
      end
      ret n
    end
    iq_set(19, 0)
    ret 0
  end
  iq_set(19, 0)
  if d == 1
    k = iq(1)
    w = AT_IQ_DONE
    if k == IA_TIMER
      w = AT_IQ_DTIMER
    end
    if k == IA_SUM
      w = AT_IQ_DCOPY
    end
    iq_k(w)
  end
  if d == 2
    iq_k(AT_IQ_NOROOM)
  end
  if d == 3
    iq_k(AT_IQ_BACK)
  end
  if d == 4
    iq_k(AT_IQ_FULL)
  end
  ret iq(19)
endfn

; ---------------------------------------------------------------- doing it
; the Clock's file has a line that starts with "timer|" which has not run out
fn iq_timer_runs -> i64
  g = static DUE_G
  if g.u64[5] == 0
    ret 0
  end
  if g.u64[7] != 0
    ret 0
  end
  if tick_real() >= g.u64[5]
    ret 0
  end
  ret 1
endfn
; for the Clock's tile: the tick_real the running timer ends at (30 a second), 0 when none runs
fn iq_timer_end -> i64
  if iq_timer_runs() == 0
    ret 0
  end
  g = static DUE_G
  ret g.u64[5]
endfn

; line x[0..m) becomes the last line of the file named by the app strings k (its path) and nm (its name in Documents). cut: lines that
; start with "timer|" go. What it held is kept for undo. 0: no room
fn iq_write k:i64 nm:i64 x:buf m:i64 cut:i64 -> i64
  a = static ATB
  b = static IQF
  o = static IQO
  ino = iq_file(k)
  if ino == 0
    docs = files_path(AT_P_DOCS)
    if docs == 0
      ret 0
    end
    n = atext(nm)
    s = slice a 0 n
    ino = vfs_make(docs, s, VKIND_FILE)
    if ino == 0
      ret 0
    end
  end
  z = iq_load(ino, o)
  if z < 0
    ret 0
  end
  n = 0
  p = 0
  while p < z
    e = p
    while e < z
      if o[e] == 10
        break
      end
      e += 1
    end
    keep = 1
    if cut != 0
      if e - p > 5
        if o[p] == 116
          if o[p + 5] == 124
            keep = 0
          end
        end
      end
    end
    if keep != 0
      if e > p
        for i p e
          b[n] = o[i]
          n += 1
        end
        b[n] = 10
        n += 1
      end
    end
    p = e + 1
  end
  if m > 0
    for i 0 m
      b[n + i] = x[i]
    end
    n += m
    b[n] = 10
    n += 1
  end
  s = slice b 0 n
  if n == 0
    vfs_trunc(ino, 0)
  else
    if afs_put(ino, s, n) == 0
      ret 0
    end
  end
  iq_set(9, 1)
  iq_set(10, ino)
  iq_set(11, z)
  iq_set(12, vget(ino, V_VER))
  ret 1
endfn
; IQS up to IQ 19 goes as that line, through a copy: the words are written there again while the file is made
static IQL 256
fn iq_put k:i64 nm:i64 cut:i64
  x = static IQS
  l = static IQL
  m = iq(19)
  for i 0 m
    l[i] = x[i]
  end
  r = iq_write(k, nm, l, m, cut)
  iq_set(7, 2 - r)
endfn
fn iq_stamp d:i64
  y = cal_to_ymd(d)
  iq_v(y / 10000)
  iq_c(45)
  iq_c(48 + y / 1000 % 10)
  iq_c(48 + y / 100 % 10)
  iq_c(45)
  iq_c(48 + y % 100 / 10)
  iq_c(48 + y % 10)
endfn
fn iq_alarms -> i64
  b = static IQF
  z = iq_load(iq_file(AT_DUE_CPATH), b)
  n = 0
  for p 0 z
    if b[p] == 124
      if p >= 5
        if b[p - 5] == 97
          if b[p - 1] == 109
            n += 1
          end
        end
      end
    end
  end
  ret n
endfn
fn iq_setto k:i64 v:i64
  iq_set(9, 2)
  iq_set(10, k)
  iq_set(11, ss_get(k))
  ss_put(k, v)
  iq_set(12, ss_get(k))
  iq_set(7, 1)
endfn
; an open Clock, Reminders or Calendar sees its file change by itself
fn iq_do
  k = iq(1)
  a = iq(2)
  b = iq(3)
  c = iq(4)
  if iq(7) != 0
    ; it is done: Enter once more only closes Start
    gset(G_START, 0)
    gset(G_QLEN, 0)
    ret
  end
  iq_set(9, 0)
  iq_set(19, 0)
  if k == IA_TIMER
    iq_k(AT_IQ_TLINE)
    ; the Clock, a program of its own, counts by the real clock and not by the desktop's rounds
    iq_v(tick_real() + a * 30)
    iq_c(124)
    m = iq_today() * 1440 + iq_now() + (a + 59) / 60
    iq_stamp(m / 1440)
    iq_c(124)
    iq_hm(m % 1440)
    iq_put(AT_DUE_CPATH, AT_IQ_CFILE, 1)
  end
  if k == IA_STOP
    iq_put(AT_DUE_CPATH, AT_IQ_CFILE, 1)
  end
  if k == IA_ALARM
    if iq_alarms() >= 8
      iq_set(7, 4)
      ret
    end
    iq_k(AT_IQ_ALINE)
    iq_hm(b)
    iq_c(124)
    iq_c(49)
    iq_c(124)
    if c == 0
      iq_c(111)
      if gget(G_DAY) != 0
        iq_stamp(a)
      end
    end
    if c == 1
      iq_c(100)
    end
    if c == 5
      iq_c(119)
    end
    if c == 6
      iq_c(101)
    end
    iq_c(124)
    iq_put(AT_DUE_CPATH, AT_IQ_CFILE, 0)
  end
  if k == IA_REMIND
    iq_c(48)
    iq_c(124)
    if a >= 0
      iq_stamp(a)
    else
      iq_c(45)
    end
    iq_c(124)
    if b >= 0
      iq_hm(b)
    else
      iq_c(45)
    end
    iq_c(124)
    if c == 0
      iq_c(45)
    else
      iq_c((0x796d7764 >> ((c - 1) * 8)) & 255)
    end
    iq_k(AT_IQ_RLINE)
    iq_title()
    iq_put(AT_DUE_RPATH, AT_CAL_RFILE, 0)
  end
  if k == IA_EVENT
    iq_stamp(a)
    if c != 0
      iq_c(43)
      iq_c((0x796d7764 >> ((c - 1) * 8)) & 255)
    end
    iq_c(32)
    if b >= 0
      iq_hm(b)
      iq_c(32)
    end
    iq_title()
    iq_put(AT_P_CAL, AT_IQ_CALF, 0)
  end
  if k == IA_SWITCH
    v = dsw_get(a, 2)
    old = ss_get(v)
    if old != b
      dsw_flip(a)
    end
    iq_set(9, 3)
    iq_set(10, a)
    iq_set(11, old)
    iq_set(7, 1)
  end
  if k == IA_VOL
    iq_setto(S_VOL, a)
    if a > 0
      ss_put(S_MUTE, 0)
    end
  end
  if k == IA_BRIGHT
    iq_setto(S_BRIGHT, a)
  end
  if k == IA_SUM
    n = iq_say(0)
    x = static IQS
    s = slice x 0 n
    clip_set(s)
    iq_set(7, 1)
  end
  if k == IA_POWER
    gset(G_QLEN, 0)
    power_do(a)
  end
  if k == IA_JOB
    q = static QB
    n = gget(G_QLEN)
    s = slice q 0 n
    r = agc_ask(s)
    launch(A_HIVE)
  end
endfn
; can what was done be taken back?
fn iq_can_undo -> i64
  if iq(7) != 1
    ret 0
  end
  if iq(9) == 0
    ret 0
  end
  ret 1
endfn
fn iq_undo
  if iq_can_undo() == 0
    ret
  end
  w = iq(9)
  k = iq(10)
  if w == 1
    ; nobody has written the file since, or their change would go too
    if vget(k, V_VER) != iq(12)
      ret
    end
    n = iq(11)
    if n == 0
      vfs_trunc(k, 0)
    else
      o = static IQO
      s = slice o 0 n
      if afs_put(k, s, n) == 0
        ret
      end
    end
  end
  if w == 2
    ss_put(k, iq(11))
  end
  if w == 3
    if ss_get(dsw_get(k, 2)) != iq(11)
      dsw_flip(k)
    end
  end
  iq_set(7, 3)
endfn
