; everyday/evd.p: what the small everyday apps share (pkg/stickies, pkg/reminders, pkg/contacts, pkg/dictionary, pkg/clock):
; a file of their own in Documents, a line of text with a caret, text broken into lines of a width, and dates.
; Compact P-Type. Every name starts with evd_ or EVD_. An app names this file in the `uses` line of its app.txt.
static EVDL 2056     ; where each line starts, after evd_wrap: 256 lines and the end
static EVDN 64       ; a name or a path

; ---------------------------------------------------------------- files
; the file or folder an app string names as a path ("/home/neo/Documents/Reminders.txt"), or 0
fn evd_path k:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ret afs_resolve(1, s)
endfn

; the same, made when it is not there: kdir is the path of its folder, kname its name; kind VKIND_FILE or VKIND_DIR. 0: no room
fn evd_make kpath:i64 kdir:i64 kname:i64 kind:i64 -> i64
  ino = evd_path(kpath)
  if ino != 0
    ret ino
  end
  dir = evd_path(kdir)
  if dir == 0
    ret 0
  end
  b = static ATB
  nb = static EVDN
  n = imin(atext(kname), 31)
  for i 0 n
    nb[i] = b[i]
  end
  s = slice nb 0 n
  ret vfs_make(dir, s, kind)
endfn

; what is written in file ino into b, at most cap bytes; returns how many
fn evd_load ino:i64 b:buf cap:i64 -> i64
  if ino == 0
    ret 0
  end
  if vfs_kind(ino) != VKIND_FILE
    ret 0
  end
  n = imin(afs_size(ino), cap)
  if n <= 0
    ret 0
  end
  s = slice b 0 n
  ret afs_read(ino, 0, s, n)
endfn

; b[0..n) becomes the whole of file ino. 0 when there is no room: the file keeps what it held
fn evd_save ino:i64 b:buf n:i64 -> i64
  if ino == 0
    ret 0
  end
  s = slice b 0 n
  ret afs_put(ino, s, n)
endfn

; the number that changes whenever file ino is written, by anybody
fn evd_ver ino:i64 -> i64
  if ino == 0
    ret 0
  end
  ret vget(ino, V_VER) + afs_size(ino) * 65536
endfn

; ---------------------------------------------------------------- bytes
; the end of the line that place p of b[0..n) is in: the place of its line break, or n
fn evd_eol b:buf n:i64 p:i64 -> i64
  while p < n
    if b[p] == 10
      break
    end
    p += 1
  end
  ret p
endfn

; open a gap of d bytes at place p of b[0..n), or with d below 0 take out the -d bytes before p; returns the new n.
; The caller has checked the room
fn evd_shift b:buf n:i64 p:i64 d:i64 -> i64
  if d > 0
    k = n - 1
    while k >= p
      b[k + d] = b[k]
      k -= 1
    end
  end
  if d < 0
    for k p n
      b[k + d] = b[k]
    end
  end
  ret n + d
endfn

fn evd_lower c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; does a[0..n) hold q[0..m) somewhere, whatever the case of the letters? An empty q is in everything
fn evd_has a:buf n:i64 q:buf m:i64 -> i64
  at = 0
  while at + m <= n
    good = 1
    for k 0 m
      if evd_lower(a[at + k]) != evd_lower(q[k])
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

; ---------------------------------------------------------------- a line of text with a caret
; one key for the text in b: nc = length << 16 | caret. Letters go in at the caret, Backspace and Delete take out, the arrows
; move (with Ctrl a word at a time), Ctrl+V pastes what fits of the first line of the clipboard. Returns the new length << 16 | caret
fn evd_edit b:buf nc:i64 cap:i64 c:i64 mods:i64 -> i64
  n = nc >> 16
  cur = imin(nc & 65535, n)
  if mods & 4 != 0
    if c == 118
      cb = static CLIP
      m = clip_len()
      for i 0 m
        ch = cb[i]
        if ch == 10
          break
        end
        if ch >= 32
          if ch <= 126
            if n < cap
              n = evd_shift(b, n, cur, 1)
              b[cur] = ch
              cur += 1
            end
          end
        end
      end
    end
    if c == 200
      while cur > 0
        if b[cur - 1] != 32
          break
        end
        cur -= 1
      end
      while cur > 0
        if b[cur - 1] == 32
          break
        end
        cur -= 1
      end
    end
    if c == 201
      while cur < n
        if b[cur] == 32
          break
        end
        cur += 1
      end
      while cur < n
        if b[cur] != 32
          break
        end
        cur += 1
      end
    end
    ret n << 16 | cur
  end
  if c >= 32
    if c <= 126
      if n < cap
        n = evd_shift(b, n, cur, 1)
        b[cur] = c
        cur += 1
      end
    end
  end
  if c == 8
    if cur > 0
      n = evd_shift(b, n, cur, 0 - 1)
      cur -= 1
    end
  end
  if c == 127
    if cur < n
      n = evd_shift(b, n, cur + 1, 0 - 1)
    end
  end
  if c == 200
    cur = imax(cur - 1, 0)
  end
  if c == 201
    cur = imin(cur + 1, n)
  end
  ret n << 16 | cur
endfn

; a text field that shows the caret where it is: s is the text, cf = caret << 1 | has the keys
fn evd_field x:i64 y:i64 w:i64 s:buf cf:i64
  focus = cf & 1
  field_box(x, y, w, focus)
  n = len(s)
  cur = imin(cf >> 1, n)
  ; when the text is wider than the field, show the part that ends at the caret
  from = 0
  wide = w - 26
  loop
    m = cur - from
    t = slice s from m
    if dtw(F_BODY, t) <= wide
      break
    end
    from += 1
  end
  m = n - from
  t = slice s from m
  tw = dtf(F_BODY, x + 12, y + 8, t, fit(wide, th_ink()))
  if focus != 0
    m = cur - from
    t = slice s from m
    cx = dtw(F_BODY, t)
    if (gget(G_TICK) / 18) % 2 == 0
      rrect(x + 12 + cx, y + 8, 2, 20, pk(1, th_ink(), 256))
    end
  end
endfn

; ---------------------------------------------------------------- text broken into lines
; break s[0..n) into lines no wider than `wide` pixels in font f: at line breaks, and at spaces where it can.
; EVDL gets the start of each line; returns how many (at most 255)
fn evd_wrap s:buf n:i64 f:i64 wide:i64 -> i64
  l = static EVDL
  wide = imax(wide, 40)
  p = 0
  ln = 0
  while ln < 255
    l.u64[ln] = p
    ln += 1
    e = evd_eol(s, n, p)
    e = imin(e, p + 240)
    m = e - p
    t = slice s p m
    if dtw(f, t) > wide
      lo = 1
      hi = m
      while lo < hi
        mid = (lo + hi + 1) / 2
        t = slice s p mid
        if dtw(f, t) <= wide
          lo = mid
        else
          hi = mid - 1
        end
      end
      e = p + lo
      k = e
      while k > p
        if s[k - 1] == 32
          break
        end
        k -= 1
      end
      if k > p
        e = k
      end
      p = e
    else
      if e >= n
        break
      end
      p = e
      if s[e] == 10
        p = e + 1
      end
    end
  end
  l.u64[ln] = n + 1
  ret ln
endfn

; where line i starts, after evd_wrap
fn evd_ls i:i64 -> i64
  l = static EVDL
  ret l.u64[i]
endfn

; where line i ends: before its line break
fn evd_le s:buf n:i64 i:i64 -> i64
  l = static EVDL
  e = l.u64[i + 1]
  if e > n
    ret n
  end
  if e > l.u64[i]
    if s[e - 1] == 10
      e -= 1
    end
  end
  ret e
endfn

; the line place cur is on
fn evd_line cur:i64 lines:i64 -> i64
  l = static EVDL
  r = 0
  for i 0 lines
    if l.u64[i] <= cur
      r = i
    end
  end
  ret r
endfn

; the place in line i nearest to px pixels from its start, in font f
fn evd_near s:buf n:i64 i:i64 f:i64 px:i64 -> i64
  p = evd_ls(i)
  e = evd_le(s, n, i)
  k = p
  while k < e
    m = k - p
    t = slice s p m
    a = dtw(f, t)
    m += 1
    t = slice s p m
    if (a + dtw(f, t)) / 2 >= px
      break
    end
    k += 1
  end
  ret k
endfn

; ---------------------------------------------------------------- dates
; days since 1 January 1970 of year v / 10000, month v / 100 % 100, day v % 100
fn evd_days v:i64 -> i64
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
fn evd_ymd days:i64 -> i64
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
fn evd_weekday days:i64 -> i64
  ret (days + 3) % 7
endfn

; the same day of the month n months on, or the last day of that month when it is shorter
fn evd_months days:i64 n:i64 -> i64
  v = evd_ymd(days)
  y = v / 10000
  m = v / 100 % 100 - 1 + n
  d = v % 100
  y += m / 12
  m = m % 12
  if m < 0
    m += 12
    y -= 1
  end
  first = evd_days(y * 10000 + (m + 1) * 100 + 1)
  m += 1
  if m > 11
    m = 0
    y += 1
  end
  next = evd_days(y * 10000 + (m + 1) * 100 + 1)
  ret imin(first + d - 1, next - 1)
endfn

; today in days since 1970, or 0 when the date is not known (the simulator)
fn evd_today -> i64
  v = gget(G_DAY)
  if v > 0
    ret v - 1
  end
  ret 0
endfn

; the time of day in minutes since midnight; 9:41 when there is no clock (the simulator)
fn evd_now -> i64
  v = gget(G_HM)
  if v == 0
    v = 942
  end
  v -= 1
  ret v / 100 * 60 + v % 100
endfn

; days as "2026-12-23" at place p of b: 10 bytes
fn evd_stamp b:buf p:i64 days:i64
  v = evd_ymd(days)
  v = v / 10000 * 1000000 + v / 100 % 100 * 1000 + v % 100
  k = 9
  while k >= 0
    b[p + k] = 48 + v % 10
    if k == 4
      b[p + k] = 45
    end
    if k == 7
      b[p + k] = 45
    end
    v = v / 10
    k -= 1
  end
endfn

; the day written as "2026-12-23" at place p of b[0..n), or -1 when that is not a date
fn evd_unstamp b:buf n:i64 p:i64 -> i64
  if p + 10 > n
    ret 0 - 1
  end
  v = 0
  for k 0 10
    c = b[p + k]
    if k == 4
      if c != 45
        ret 0 - 1
      end
    else
      if k == 7
        if c != 45
          ret 0 - 1
        end
      else
        if c < 48
          ret 0 - 1
        end
        if c > 57
          ret 0 - 1
        end
        v = v * 10 + c - 48
      end
    end
  end
  if v % 100 < 1
    ret 0 - 1
  end
  if v % 100 > 31
    ret 0 - 1
  end
  if v / 100 % 100 < 1
    ret 0 - 1
  end
  if v / 100 % 100 > 12
    ret 0 - 1
  end
  ret evd_days(v)
endfn

; minutes since midnight as "09:05" (or "9:05 AM" when the clock in Settings is not the 24-hour one) at place p of b; returns the place after it
fn evd_hm b:buf p:i64 mins:i64 -> i64
  h = mins / 60 % 24
  m = mins % 60
  c24 = ss_get(S_CLOCK24)
  pm = 0
  if c24 == 0
    if h >= 12
      pm = 1
    end
    h = h % 12
    if h == 0
      h = 12
    end
  end
  if h >= 10
    b[p] = 48 + h / 10
    p += 1
  else
    if c24 != 0
      b[p] = 48
      p += 1
    end
  end
  b[p] = 48 + h % 10
  b[p + 1] = 58
  b[p + 2] = 48 + m / 10
  b[p + 3] = 48 + m % 10
  p += 4
  if c24 == 0
    b[p] = 32
    b[p + 1] = 65 + pm * 15
    b[p + 2] = 77
    p += 3
  end
  ret p
endfn
