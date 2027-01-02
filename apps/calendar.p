; apps/calendar.p: Calendar. A month at a time, with today marked and what is planned on the chosen day at the right.
; The plans are lines of Documents/Calendar.txt, "2026-12-23 what", so they can be read and changed in the Editor too.
; Arrows move the chosen day, typing writes a new event, Enter adds it.
; An event can come round again: "2026-12-23+w what" is every week from that day on (+d every day, +m every month on that
; day of the month, +y every year). Taking one of those away takes all its days away. Under the chosen day stands what is
; coming up in the eight weeks after it. With Remind me on, the event is also written into Documents/Reminders.txt, in the
; list Calendar, where the Reminders app says when it is due (a time is read from words that start like "09:30 ").
const L_DAY 0       ; the chosen day, in days since 1970
const L_LEN 1       ; bytes typed in the field
const L_TOP 2
const L_MSG 3
const L_REP 4       ; how the next event comes round: 0 once, 1 every day, 2 week, 3 month, 4 year
const L_REM 5       ; 1 = the next event goes into Reminders too
const L_ROW 16      ; where the events in the list start in the file, eight of them
const CAL_CAP 8000
static CLB 8192
static CLN 16
static CLE 12288    ; the events: where each line starts, its day, how it comes round
static CLF 1024     ; 64 bytes of field for each window
static CLT 128

; ---------------------------------------------------------------- dates
; days since 1 January 1970 of year v / 10000, month v / 100 % 100, day v % 100
fn cal_from_ymd v:i64 -> i64
  y = v / 10000
  m = v / 100 % 100
  d = v % 100
  if m <= 2
    y -= 1
    m += 12
  end
  ret 365 * y + y / 4 - y / 100 + y / 400 + (153 * (m - 3) + 2) / 5 + d - 1 - 719468
endfn
; and back: year * 10000 + month * 100 + day
fn cal_to_ymd days:i64 -> i64
  z = days + 719468
  era = z / 146097
  doe = z - era * 146097
  yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  y = yoe + era * 400
  doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  mp = (5 * doy + 2) / 153
  d = doy - (153 * mp + 2) / 5 + 1
  m = mp + 3
  if m > 12
    m -= 12
    y += 1
  end
  ret y * 10000 + m * 100 + d
endfn
; 0 Monday to 6 Sunday
fn cal_weekday days:i64 -> i64
  ret (days + 3) % 7
endfn
fn cal_first days:i64 -> i64
  ret days - cal_to_ymd(days) % 100 + 1
endfn
; the same day n months on (1 or -1), or the last of that month
fn cal_month days:i64 n:i64 -> i64
  dom = cal_to_ymd(days) % 100
  f = cal_first(days)
  if n > 0
    f = cal_first(f + 31)
  else
    f = cal_first(f - 1)
  end
  last = cal_first(f + 31) - 1
  ret imin(f + dom - 1, last)
endfn
; today, or 0
fn cal_today -> i64
  v = gget(G_DAY)
  if v > 0
    ret v - 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- the file
fn cal_n -> i64
  c = static CLN
  ret c.u64[0]
endfn
fn cal_read
  c = static CLN
  b = static CLB
  c.u64[0] = 0
  ino = files_path(AT_P_CAL)
  if ino != 0
    n = imin(afs_size(ino), CAL_CAP)
    if n > 0
      s = slice b 0 n
      c.u64[0] = afs_read(ino, 0, s, n)
    end
  end
  cal_index()
endfn

; every line that starts with a date, into CLE
fn cal_index
  b = static CLB
  x = static CLE
  c = static CLN
  n = cal_n()
  p = 0
  k = 0
  while p + 11 <= n
    if k >= 512
      break
    end
    v = 0
    good = 1
    for j 0 10
      ch = b[p + j]
      dash = 0
      if j == 4
        dash = 1
      end
      if j == 7
        dash = 1
      end
      if dash != 0
        if ch != 45
          good = 0
        end
      else
        if ch < 48
          good = 0
        end
        if ch > 57
          good = 0
        end
        v = v * 10 + ch - 48
      end
    end
    if good != 0
      r = 0
      if b[p + 10] == 43
        ch = b[p + 11]
        if ch == 100
          r = 1
        end
        if ch == 119
          r = 2
        end
        if ch == 109
          r = 3
        end
        if ch == 121
          r = 4
        end
      end
      x.u64[k * 3] = p
      x.u64[k * 3 + 1] = cal_from_ymd(v)
      x.u64[k * 3 + 2] = r
      k += 1
    end
    p = cal_eol(p) + 1
  end
  c.u64[1] = k
endfn

; the first event from number i on that falls on day d, or -1
fn cal_nexti i:i64 d:i64 -> i64
  x = static CLE
  c = static CLN
  cnt = c.u64[1]
  vd = cal_to_ymd(d)
  for k i cnt
    d0 = x.u64[k * 3 + 1]
    if d == d0
      ret k
    end
    r = x.u64[k * 3 + 2]
    if r != 0
      if d > d0
        if r == 1
          ret k
        end
        if r == 2
          if (d - d0) % 7 == 0
            ret k
          end
        end
        v0 = cal_to_ymd(d0)
        if r == 3
          if vd % 100 == v0 % 100
            ret k
          end
        end
        if r == 4
          if vd % 10000 == v0 % 10000
            ret k
          end
        end
      end
    end
  end
  ret 0 - 1
endfn
; where the line of event k starts, where its words start, and how it comes round
fn cal_at k:i64 -> i64
  x = static CLE
  ret x.u64[k * 3]
endfn
fn cal_text k:i64 -> i64
  x = static CLE
  if x.u64[k * 3 + 2] != 0
    ret x.u64[k * 3] + 13
  end
  ret x.u64[k * 3] + 11
endfn
fn cal_rep k:i64 -> i64
  x = static CLE
  ret x.u64[k * 3 + 2]
endfn
fn cal_write
  ino = files_path(AT_P_CAL)
  if ino == 0
    docs = files_path(AT_P_DOCS)
    t = static ATB
    m = atext(AT_F_CAL)
    s = slice t 0 m
    ino = vfs_make(docs, s, VKIND_FILE)
  end
  if ino == 0
    ret
  end
  b = static CLB
  n = cal_n()
  s2 = slice b 0 n
  vfs_trunc(ino, 0)
  if n > 0
    afs_write(ino, 0, s2, n)
  end
endfn
; the day as "2026-12-23" at place p of buffer b
fn cal_stamp b:buf p:i64 days:i64
  v = cal_to_ymd(days)
  v = v / 10000 * 1000000 + v / 100 % 100 * 1000 + v % 100
  k = 9
  while k >= 0
    if k == 4
      b[p + k] = 45
    else
      if k == 7
        b[p + k] = 45
      else
        b[p + k] = 48 + v % 10
      end
    end
    v = v / 10
    k -= 1
  end
endfn
fn cal_eol p:i64 -> i64
  b = static CLB
  n = cal_n()
  while p < n
    if b[p] == 10
      break
    end
    p += 1
  end
  ret p
endfn

fn cal_add win:i64
  m = as_get(win, L_LEN)
  if m == 0
    ret
  end
  cal_read()
  b = static CLB
  c = static CLN
  f = static CLF
  n = cal_n()
  if n + m + 15 > CAL_CAP
    as_set(win, L_MSG, AT_CAL_FULL)
    ret
  end
  if n > 0
    if b[n - 1] != 10
      b[n] = 10
      n += 1
    end
  end
  cal_stamp(b, n, as_get(win, L_DAY))
  n += 10
  r = as_get(win, L_REP)
  if r != 0
    b[n] = 43
    b[n + 1] = cal_repch(r)
    n += 2
  end
  b[n] = 32
  for k 0 m
    b[n + 1 + k] = f[win * 64 + k]
  end
  b[n + 1 + m] = 10
  c.u64[0] = n + 2 + m
  cal_write()
  as_set(win, L_MSG, 0)
  if as_get(win, L_REM) != 0
    cal_remind(win)
  end
  as_set(win, L_LEN, 0)
endfn

fn cal_repch r:i64 -> i64
  ret (0x796d7764 >> ((r - 1) * 8)) & 255
endfn

; the event in the field, as a line at the end of Documents/Reminders.txt: 0|day|time|again|0|Calendar|what
fn cal_remind win:i64
  f = static CLF
  t = static CLT
  a = static ATB
  m = as_get(win, L_LEN)
  at = win * 64
  ino = files_path(AT_CAL_RPATH)
  if ino == 0
    docs = files_path(AT_P_DOCS)
    k = atext(AT_CAL_RFILE)
    s = slice a 0 k
    ino = vfs_make(docs, s, VKIND_FILE)
  end
  if ino == 0
    ret
  end
  n = 0
  sz = afs_size(ino)
  if sz > 0
    one = slice t 0 1
    k = afs_read(ino, sz - 1, one, 1)
    if t[0] != 10
      n = 1
    end
  end
  t[0] = 10
  t[n] = 48
  t[n + 1] = 124
  cal_stamp(t, n + 2, as_get(win, L_DAY))
  n += 12
  t[n] = 124
  n += 1
  ; a time, when the words start with one
  if m >= 5
    if f[at + 2] == 58
      good = 1
      for k 0 5
        if k != 2
          if f[at + k] < 48
            good = 0
          end
          if f[at + k] > 57
            good = 0
          end
        end
      end
      if good != 0
        for k 0 5
          t[n + k] = f[at + k]
        end
        n += 5
      end
    end
  end
  t[n] = 124
  r = as_get(win, L_REP)
  t[n + 1] = 45
  if r != 0
    t[n + 1] = cal_repch(r)
  end
  t[n + 2] = 124
  t[n + 3] = 48
  t[n + 4] = 124
  n += 5
  k = atext(AT_CAL_RLIST)
  for i 0 k
    t[n + i] = a[i]
  end
  n += k
  t[n] = 124
  n += 1
  for i 0 m
    t[n + i] = f[at + i]
  end
  n += m
  t[n] = 10
  n += 1
  s2 = slice t 0 n
  k = afs_write(ino, sz, s2, n)
  as_set(win, L_MSG, AT_CAL_REMSET)
endfn

fn cal_remove p:i64
  b = static CLB
  c = static CLN
  n = cal_n()
  if p >= n
    ret
  end
  e = imin(cal_eol(p) + 1, n)
  for k e n
    b[p + k - e] = b[k]
  end
  c.u64[0] = n - (e - p)
  cal_write()
endfn

; ---------------------------------------------------------------- the window
fn cal_init win:i64
  d = cal_today()
  if d == 0
    d = 20454
  end
  as_set(win, L_DAY, d)
endfn

fn cal_go win:i64 d:i64
  if d >= 0
    as_set(win, L_DAY, d)
  end
endfn

fn cal_click win:i64 hit:i64
  d = as_get(win, L_DAY)
  if hit == 1
    cal_go(win, cal_month(d, 0 - 1))
  end
  if hit == 2
    if cal_today() != 0
      cal_go(win, cal_today())
    end
  end
  if hit == 3
    cal_go(win, cal_month(d, 1))
  end
  if hit == 4
    cal_add(win)
  end
  if hit == 5
    as_set(win, L_REM, 1 - as_get(win, L_REM))
  end
  if hit >= 70
    if hit < 75
      as_set(win, L_REP, hit - 70)
    end
  end
  if hit >= 10
    if hit < 60
      f = cal_first(d)
      cal_go(win, f - cal_weekday(f) + hit - 10)
    end
  end
  if hit >= 60
    if hit < 68
      cal_remove(as_get(win, L_ROW + hit - 60))
    end
  end
endfn

fn cal_key win:i64 c:i64 mods:i64
  d = as_get(win, L_DAY)
  ; while something is typed, left and right go through it
  if as_get(win, L_LEN) != 0
    if c >= 200
      if c <= 201
        cal_type(win, c)
        ret
      end
    end
  end
  if c == 200
    cal_go(win, d - 1)
    ret
  end
  if c == 201
    cal_go(win, d + 1)
    ret
  end
  if c == 202
    cal_go(win, d - 7)
    ret
  end
  if c == 203
    cal_go(win, d + 7)
    ret
  end
  if c == 13
    cal_add(win)
    ret
  end
  if c == 27
    as_set(win, L_LEN, 0)
    ret
  end
  if mods & 2 == 0
    cal_type(win, c)
  end
endfn
fn cal_type win:i64 c:i64
  b = static CLF
  at = win * 64
  s = slice b at 64
  as_set(win, L_LEN, ln_edit(s, as_get(win, L_LEN), 60, c))
endfn

; ---------------------------------------------------------------- the window, on Lattice (apps/frame.p)
; 1 the name of the month, 2 its days, 3 the chosen day, 4 what is planned on it, 5 the field for a new one, 6 how often, 7 the reminder
fn cal_tree w:i64 h:i64
  ; in a narrow window the chosen day stands under the month and not beside it
  under = 0
  if w < 720
    if h >= 596
      under = 1
    end
  end
  kind = EK_ROW
  if under != 0
    kind = EK_COL
  end
  fm_begin()
  r = el_open(kind, 255)
  el_pad(r, 0, 0, 0)
  i = el_open(EK_COL, 8)
  el_pad(i, 5, 3, 3)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = fm_tools()
  i = fm_part(1, 120, 220, 36)
  el(i, EC_GROW, 1)
  i = fm_tool(1, 40, 85 << 16)
  i = fm_tool(2, 80, AT_CAL_TODAY)
  el(i, EC_RANK, 6)
  i = fm_tool(3, 40, 86 << 16)
  el_close()
  i = fm_part(2, 224, 500, 150)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
  i = el_open(EK_COL, 9)
  el_pad(i, 5, 3, 2)
  if under == 0
    el(i, EC_MW, 340)
    el(i, EC_MAXW, 340)
  else
    el(i, EC_GROW, 1)
  end
  i = fm_part(3, 150, 300, 56)
  el(i, EC_GROW, 1)
  i = fm_part(4, 150, 300, 56)
  el(i, EC_GROW, 1)
  if under == 0
    el(i, EC_GROWY, 1)
  else
    el(i, EC_IH, clamp(h * 5 / 12, 290, 384) - 270)
  end
  i = fm_part(5, 150, 300, 36)
  el(i, EC_GROW, 1)
  i = fm_part(6, 200, 300, 36)
  el(i, EC_GROW, 1)
  i = fm_part(7, 150, 300, 34)
  el(i, EC_GROW, 1)
  i = fm_tool(4, 200, AT_CAL_ADD)
  el(i, EC_GROW, 1)
  el_close()
  el_close()
endfn
fn cal_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  cal_read()
  day = as_get(win, L_DAY)
  ymd = cal_to_ymd(day)
  mon = ymd / 100 % 100
  cal_tree(w, h - TITLEH)
  fm_solve(A_CAL, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_CAL, win)
  if cal_today() == 0
    fm_off(2, T_W_NODATE)
  end
  i = fm_at(1)
  if fm_w(i) != 0
    a = dk(F_ROWT, fm_x(i), fm_y(i) + 6, AT_MON1 + mon - 1, ink)
    if a + 62 < fm_w(i)
      dnum(F_ROWT, fm_x(i) + a + 8, fm_y(i) + 6, ymd / 10000, mut)
    end
  end
  i = fm_at(2)
  if fm_w(i) != 0
    cal_days(fm_x(i), fm_y(i), fm_w(i), fm_h(i), day)
  end
  ; the line between the month and the day
  i = fm_at(9)
  if fm_w(i) != 0
    if fm_x(i) > x + 40
      rrect(fm_x(i), fm_y(i), 1, fm_h(i), pk(0, th_line(), 256))
    else
      sep(x, fm_y(i), w)
    end
  end
  i = fm_at(3)
  if fm_w(i) != 0
    px = fm_x(i)
    top = fm_y(i)
    dk(F_SMALL, px, top, AT_DAY0 + cal_weekday(day), mut)
    a = dnum(F_ROWT, px, top + 22, ymd % 100, ink)
    dk(F_ROWT, px + a + 8, top + 22, AT_MON1 + mon - 1, ink)
    sep(px, top + 55, fm_w(i))
  end
  i = fm_at(4)
  if fm_w(i) != 0
    low = fm_h(i)
    if as_get(win, L_MSG) != 0
      low -= 24
      fm_word(F_SMALL, fm_x(i), fm_y(i) + low + 2, as_get(win, L_MSG), fit(fm_w(i), th_acc_text()))
    end
    cal_plans(win, fm_x(i), fm_y(i), fm_w(i), low)
  end
  ; a new one
  fl = as_get(win, L_LEN)
  i = fm_at(5)
  if fm_w(i) != 0
    px = fm_x(i)
    fy = fm_y(i)
    fb = static CLF
    at = win * 64
    fs = slice fb at fl
    tfield(px, fy, fm_w(i), fs, 1)
    if fl == 0
      fm_word(F_SMALL, px + 20, fy + 9, AT_CAL_NEW, fit(fm_w(i) - 30, mut))
    end
  end
  i = fm_at(6)
  if fm_w(i) != 0
    segs(70, fm_x(i), fm_y(i), 5 << 32 | (fm_w(i) / 5), AT_CAL_R0 << 8 | as_get(win, L_REP))
  end
  i = fm_at(7)
  if fm_w(i) != 0
    px = fm_x(i)
    fy = fm_y(i)
    toggle(5, px, fy + 4, as_get(win, L_REM))
    fm_word(F_BODY, px + 58, fy + 5, AT_CAL_REMIND, fit(fm_w(i) - 58, ink))
    hit(5, px, fy, fm_w(i), 34)
  end
  if fl == 0
    fm_off(4, T_W_NOEVENT)
  end
endfn
; the month of day in gw by gh: its weekdays, and the days with what is planned on them
fn cal_days gx:i64 gy:i64 gw:i64 gh:i64 day:i64
  ink = th_ink()
  mut = th_muted()
  today = cal_today()
  ymd = cal_to_ymd(day)
  g1 = static CLT
  hy = gy + 2
  cwid = gw / 7
  for i 0 7
    ; over the numbers, which stand at the left of their days
    if cwid >= 40
      dkc(F_SMALL, gx + i * cwid + 7, 28, hy, AT_DY0 + i, mut)
    else
      ; no room for three letters: the first one
      wb = static ATB
      n = atext(AT_DY0 + i)
      ws = slice wb 0 1
      dsc(F_SMALL, gx + i * cwid + 7, hy, ws, fit(28, mut))
    end
  end
  sep(gx, hy + 26, cwid * 7)
  f = cal_first(day)
  s0 = f - cal_weekday(f)
  cy0 = hy + 34
  ch = (gy + gh - cy0) / 6
  for i 0 42
    d = s0 + i
    cx = gx + i % 7 * cwid
    cy = cy0 + i / 7 * ch
    v = cal_to_ymd(d)
    here = 0
    if v / 100 == ymd / 100
      here = 1
    end
    if d == day
      if ch >= 44
        edged(cx + 2, cy + 2, cwid - 4, ch - 4, 9)
      else
        row_bg(cx + 2, cy + 5, cwid - 4, 32, 1)
      end
    end
    dcol = ink
    if here == 0
      dcol = mix(mut, th_card(), 40)
    end
    nx = cx + 10
    if d == today
      if today != 0
        rrect(cx + 7, cy + 7, 28, 28, pk(14, th_acc(), 256))
        dcol = 0xffffff
      end
    end
    n = uw_itoa(g1, 0, v % 100)
    ns = slice g1 0 n
    dsc(F_BODY, cx + 7, cy + 11, ns, fit(28, dcol))
    ; what is planned, one line, and how much more
    k = cal_nexti(0, d)
    cnt = 0
    while k >= 0
      e = cal_eol(cal_at(k))
      if cnt == 0
        if ch >= 62
          b = static CLB
          q = cal_text(k)
          m = imax(e - q, 0)
          es = slice b q m
          rrect(cx + 7, cy + ch - 28, cwid - 14, 20, pk(6, pu_tint(PU_ROSE), 256))
          dtf(F_TINY, cx + 12, cy + ch - 25, es, fit(cwid - 24, pu_ink(PU_ROSE)))
        end
      else
        if cnt < 4
          rrect(cx + cwid - 14 - cnt * 8, cy + 18, 5, 5, pk(2, pu_bar(PU_ROSE), 256))
        end
      end
      cnt += 1
      k = cal_nexti(k + 1, d)
    end
    hit(10 + i, cx, cy, cwid, ch)
  end
endfn
; what is planned on the chosen day, and below it what is coming up in the eight weeks after
fn cal_plans win:i64 px:i64 y:i64 pw:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  day = as_get(win, L_DAY)
  k = cal_nexti(0, day)
  ry = y
  low = y + h
  r = 0
  b2 = static CLB
  while k >= 0
    e = cal_eol(cal_at(k))
    if r < 8
      if ry + 40 <= low
        q2 = cal_text(k)
        m2 = imax(e - q2, 0)
        rs = slice b2 q2 m2
        rrect(px, ry, pw, 40, pk(8, pu_tint(PU_ROSE), 256))
        rrect(px + 8, ry + 10, 3, 20, pk(1, pu_bar(PU_ROSE), 256))
        rp = cal_rep(k)
        if rp != 0
          dtf(F_BODY, px + 20, ry + 2, rs, fit(pw - 62, ink))
          dk(F_TINY, px + 20, ry + 24, AT_CAL_E1 + rp - 1, pu_ink(PU_ROSE))
        else
          dtf(F_BODY, px + 20, ry + 10, rs, fit(pw - 62, ink))
        end
        ic(31, px + pw - 29, ry + 11, 18, pu_ink(PU_ROSE))
        hit(60 + r, px + pw - 38, ry + 2, 36, 36)
        as_set(win, L_ROW + r, cal_at(k))
        ry += 48
        r += 1
      end
    end
    k = cal_nexti(k + 1, day)
  end
  if r == 0
    dk(F_BODY, px, ry + 6, AT_CAL_NONE, mut)
    ry += 40
  end
  ; what is coming up in the eight weeks after the chosen day
  if ry + 58 <= low
    shown = 0
    for dd 1 57
      d2 = day + dd
      k = cal_nexti(0, d2)
      while k >= 0
        if ry + 58 <= low
          if shown == 0
            dk(F_SMALL, px, ry + 8, AT_CAL_SOON, mut)
            ry += 30
          end
          shown += 1
          ; "23 Jan": the day, and the first three letters of its month
          v2 = cal_to_ymd(d2)
          a = dnum(F_SMALL, px, ry + 3, v2 % 100, mut)
          mb = static ATB
          mn = imin(atext(AT_MON1 + v2 / 100 % 100 - 1), 3)
          ms = slice mb 0 mn
          dt(F_SMALL, px + a + 5, ry + 3, ms, mut)
          q2 = cal_text(k)
          m2 = imax(cal_eol(cal_at(k)) - q2, 0)
          rs = slice b2 q2 m2
          dtf(F_SMALL, px + 64, ry + 3, rs, fit(pw - 64, ink))
          ry += 24
        end
        k = cal_nexti(k + 1, d2)
      end
    end
  end
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn cal_bar win:i64 m:i64
  ctx_new()
  if m == 2
    ctx_put(AT_CX_PASTE, 75, CT_PASTE << 32, ctx_noclip())
  end
  if m == 3
    ctx_hit(AT_CX_TODAY, 24, 2, ctx_if(cal_today(), T_W_NODATE))
    ctx_hit(AT_CX_PREVM, 0, 1, 0)
    ctx_hit(AT_CX_NEXTM, 0, 3, 0)
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show): on a day, which it chooses, on an entry of the day, or elsewhere
fn cal_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    cal_bar(win, ctx_bar(hit))
    ret
  end
  if hit >= 10
    if hit < 60
      cal_click(win, hit)
    end
  end
  ctx_new()
  if hit >= 60
    if hit < 68
      ctx_hit(AT_CX_DELEV, 31, hit, 0)
      ctx_sep()
    end
  end
  ctx_put(AT_CX_PASTE, 75, CT_PASTE << 32, ctx_noclip())
  ctx_sep()
  ctx_hit(AT_CX_TODAY, 24, 2, ctx_if(cal_today(), T_W_NODATE))
  ctx_hit(AT_CX_PREVM, 0, 1, 0)
  ctx_hit(AT_CX_NEXTM, 0, 3, 0)
  ctx_show(win)
endfn

; what is there again when it is opened the next time (apps/keep.p): the day, unless it was today, and an event that is being typed
fn cal_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  d = as_get(win, L_DAY)
  v = d
  if d == cal_today()
    v = 0 - 1
  end
  v = kp_in(v, 0 - 1, 1000000)
  if kp_back() != 0
    if v >= 0
      as_set(win, L_DAY, v)
    end
  end
  b = static CLF
  at = win * 64
  s = slice b at 64
  as_set(win, L_LEN, kp_bytes(s, as_get(win, L_LEN)))
  kp_cell(win, L_REP, 0, 4)
  kp_cell(win, L_REM, 0, 1)
endfn
