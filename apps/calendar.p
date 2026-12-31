; apps/calendar.p: Calendar. A month at a time, with today marked and what is planned on the chosen day at the right.
; The plans are lines of Documents/Calendar.txt, "2026-12-23 what", so they can be read and changed in the Editor too.
; Arrows move the chosen day, typing writes a new event, Enter adds it.
const L_DAY 0       ; the chosen day, in days since 1970
const L_LEN 1       ; bytes typed in the field
const L_TOP 2
const L_MSG 3
const L_ROW 16      ; where the events in the list start in the file, eight of them
const CAL_CAP 8000
static CLB 8192
static CLN 8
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
; the first line at or after place p that belongs to the day stamped in CLT, or -1
fn cal_next p:i64 -> i64
  b = static CLB
  t = static CLT
  n = cal_n()
  while p + 11 <= n
    good = 1
    for k 0 10
      if b[p + k] != t[k]
        good = 0
        break
      end
    end
    if good != 0
      ret p
    end
    p = cal_eol(p) + 1
  end
  ret 0 - 1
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
  if n + m + 13 > CAL_CAP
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
  b[n + 10] = 32
  for k 0 m
    b[n + 11 + k] = f[win * 64 + k]
  end
  b[n + 11 + m] = 10
  c.u64[0] = n + 12 + m
  cal_write()
  as_set(win, L_LEN, 0)
  as_set(win, L_MSG, 0)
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
  if mods & 6 == 0
    b = static CLF
    at = win * 64
    s = slice b at 64
    as_set(win, L_LEN, uw_edit(s, as_get(win, L_LEN), 60, c))
  end
endfn

fn cal_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  cal_read()
  day = as_get(win, L_DAY)
  today = cal_today()
  ymd = cal_to_ymd(day)
  mon = ymd / 100 % 100
  side = 290
  gx = x + 24
  gw = w - side - 48
  top = y + TITLEH + 14
  a = dk(F_ROWT, gx, top + 6, AT_MON1 + mon - 1, ink)
  dnum(F_ROWT, gx + a + 8, top + 6, ymd / 10000, mut)
  g1 = static CLT
  bx = gx + gw - 172
  btn_box(bx, top, 40, 36, 0)
  cal_chevron(bx + 11, top + 9, 0, ink)
  hit(1, bx, top, 40, 36)
  btn(2, bx + 46, top, 80, AT_CAL_TODAY)
  if today == 0
    ux_off(bx + 46, top, 80, 36, T_W_NODATE)
  end
  btn_box(bx + 132, top, 40, 36, 0)
  cal_chevron(bx + 143, top + 9, 1, ink)
  hit(3, bx + 132, top, 40, 36)
  ; the month
  hy = top + 52
  cwid = gw / 7
  for i 0 7
    dkc(F_SMALL, gx + i * cwid, cwid, hy, AT_DY0 + i, mut)
  end
  sep(gx, hy + 26, cwid * 7)
  f = cal_first(day)
  s0 = f - cal_weekday(f)
  cy0 = hy + 34
  ch = (y + h - 20 - cy0) / 6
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
      edged(cx + 2, cy + 2, cwid - 4, ch - 4, 9)
    end
    dcol = ink
    if here == 0
      dcol = mix(mut, th_card(), 90)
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
    dsc(F_BODY, cx + 7, cy + 9, ns, fit(28, dcol))
    ; what is planned, one line, and how much more
    cal_stamp(g1, 0, d)
    p = cal_next(0)
    cnt = 0
    while p >= 0
      e = cal_eol(p)
      if cnt == 0
        if ch >= 62
          b = static CLB
          q = p + 11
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
      p = cal_next(e + 1)
    end
    hit(10 + i, cx, cy, cwid, ch)
  end
  ; the chosen day
  sx = x + w - side
  rrect(sx, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
  px = sx + 20
  pw = side - 40
  dk(F_SMALL, px, top, AT_DAY0 + cal_weekday(day), mut)
  a = dnum(F_ROWT, px, top + 22, ymd % 100, ink)
  dk(F_ROWT, px + a + 8, top + 22, AT_MON1 + mon - 1, ink)
  sep(px, top + 60, pw)
  cal_stamp(g1, 0, day)
  p = cal_next(0)
  ry = top + 72
  low = y + h - 116
  r = 0
  while p >= 0
    e = cal_eol(p)
    if r < 8
      if ry + 40 <= low
        b2 = static CLB
        q2 = p + 11
        m2 = imax(e - q2, 0)
        rs = slice b2 q2 m2
        rrect(px, ry, pw, 40, pk(8, pu_tint(PU_ROSE), 256))
        rrect(px + 8, ry + 10, 3, 20, pk(1, pu_bar(PU_ROSE), 256))
        dtf(F_BODY, px + 20, ry + 10, rs, fit(pw - 62, ink))
        ic(31, px + pw - 29, ry + 11, 18, pu_ink(PU_ROSE))
        hit(60 + r, px + pw - 38, ry + 2, 36, 36)
        as_set(win, L_ROW + r, p)
        ry += 48
        r += 1
      end
    end
    p = cal_next(e + 1)
  end
  if r == 0
    dk(F_BODY, px, ry + 6, AT_CAL_NONE, mut)
  end
  ; a new one
  fy = y + h - 98
  sep(px, fy - 12, pw)
  fb = static CLF
  at = win * 64
  fl = as_get(win, L_LEN)
  fs = slice fb at fl
  tfield(px, fy, pw, fs, 1)
  if fl == 0
    dk(F_SMALL, px + 20, fy + 9, AT_CAL_NEW, mut)
  end
  btn(4, px, fy + 44, pw, AT_CAL_ADD)
  if fl == 0
    ux_off(px, fy + 44, pw, 36, T_W_NOEVENT)
  end
  if as_get(win, L_MSG) != 0
    dk(F_SMALL, px, fy - 36, as_get(win, L_MSG), th_acc_text())
  end
endfn

fn cal_chevron x:i64 y:i64 right:i64 col:i64
  ic_at(x, y, 18, col)
  if right != 0
    ic_l(9, 5, 16, 12)
    ic_l(16, 12, 9, 19)
  else
    ic_l(15, 5, 8, 12)
    ic_l(8, 12, 15, 19)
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
