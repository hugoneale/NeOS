; tiles.p: live tiles. A tile is a piece of an app that says what is true now and can be used where it stands: tick a line, pause the
; music, throw a switch. The same tile is drawn in Start, on the desktop, beside a search result and on the lock screen, small, medium,
; wide or large (docs/DESIGN.md, section 2). What a tile says comes from the system's own cells or from the user's files, never from
; anywhere else, and one with nothing to say does not move. Compact P-Type (lowered by `p op`).
;
; Where they are is text the user can read and change, Interface/tiles.txt: a line each, start or desk, what it is, its size, its
; column and its row. On the desktop the columns count from the right edge, so that a tile stays where it is seen on any screen.
const TL_S 0
const TL_M 1
const TL_W 2
const TL_L 3
const TK_CAL 1
const TK_MUS 2
const TK_PHO 3
const TK_HIVE 4
const TK_NOTE 5
const TK_CLK 6
const TK_SYS 7
const TK_DISK 8
const TK_SNAP 9
const TK_BATT 10
const TK_REM 11
const TK_SW 12
const TK_N 12
; from here on a tile is only the way to an app: TK_APP + its number
const TK_APP 64
const TL_MAX 48
const TL_COLS 10
; the apps in folders whose tiles these are (pkg/*/app.txt)
const TA_CLK 32
const TA_REM 34
const TA_BAK 39
const TA_MUS 72
const TA_PHO 85
; controls: UX_TL + 8 times which tile + which part of it, part 0 the tile itself. After the tiles that stand somewhere come the one
; beside a search result and the three of the lock screen; a tile that is only shown (the tray) has the number -1
const UX_TL 2300
const TL_IPANE 48
const TL_ILOCK 49
const UX_TLX 2720
const UX_TLSZ 2770
const UX_TLGRIP 2774
const UX_TLDONE 2775
const UX_TLADD 2780
const UX_TLPREV 2790
const UX_TLNEXT 2791
; the tiles: 5 words each: where (1 Start, 2 the desktop), what, size, column, row. TLCN: 0 how many, 1 1 once they were read,
; 2 being changed: 0 nothing, 1 Start's, 2 the desktop's, 3 the chosen one + 1, 4 the one in the hand + 1, 5 6 where in it it is
; held, 7 the page of the tray, 8 1 when it has really moved, 9 the tick the facts were last looked at, 10 the number of the tile
; being drawn, 11 1 while the lock screen is drawn, 12 the width of the grip's drag, 13 the file as it was read or written
static TLTAB 1920
static TLCN 128
static TLB 4096

fn tln k:i64 -> i64
  t = static TLCN
  ret t.u64[k]
endfn
fn tln_set k:i64 v:i64
  t = static TLCN
  t.u64[k] = v
endfn
fn tl i:i64 k:i64 -> i64
  t = static TLTAB
  ret t.u64[i * 5 + k]
endfn
fn tl_put i:i64 k:i64 v:i64
  t = static TLTAB
  t.u64[i * 5 + k] = v
endfn
fn tl_edit -> i64
  ret tln(2)
endfn
; how many cells a size takes, across and down
fn tl_cw s:i64 -> i64
  if s == TL_S
    ret 1
  end
  if s == TL_M
    ret 2
  end
  ret 4
endfn
fn tl_ch s:i64 -> i64
  if s == TL_S
    ret 1
  end
  if s == TL_L
    ret 4
  end
  ret 2
endfn

; ---------------------------------------------------------------- where they are
fn tl_new where:i64 what:i64 size:i64 col:i64 row:i64
  n = tln(0)
  if n >= TL_MAX
    ret
  end
  tl_put(n, 0, where)
  tl_put(n, 1, what)
  tl_put(n, 2, size)
  tl_put(n, 3, col)
  tl_put(n, 4, row)
  tln_set(0, n + 1)
endfn
fn tl_first
  tln_set(0, 0)
  tl_new(1, TK_CAL, TL_W, 0, 0)
  tl_new(1, TK_MUS, TL_W, 4, 0)
  tl_new(1, TK_PHO, TL_M, 8, 0)
  tl_new(1, TK_HIVE, TL_W, 0, 2)
  tl_new(1, TK_NOTE, TL_M, 4, 2)
  tl_new(1, TK_CLK, TL_M, 6, 2)
  tl_new(1, TK_SYS, TL_S, 8, 2)
  tl_new(1, TK_DISK, TL_S, 9, 2)
  tl_new(1, TK_SNAP, TL_S, 8, 3)
  tl_new(1, TK_BATT, TL_S, 9, 3)
  tl_new(2, TK_CAL, TL_L, 4, 0)
  tl_new(2, TK_HIVE, TL_W, 0, 0)
  tl_new(2, TK_PHO, TL_M, 2, 2)
  tl_new(2, TK_SYS, TL_M, 0, 2)
  tl_new(2, TK_MUS, TL_W, 4, 4)
  tl_new(2, TK_NOTE, TL_M, 2, 4)
  tl_new(2, TK_CLK, TL_M, 0, 4)
endfn

; the file, made when it is not there and make is 1; the folder is the one the look is kept in (lk_file in apps/look.p)
bytes TL_NAME "tiles.txt"
bytes TL_WHERE "start desk "
fn tl_file make:i64 -> i64
  f = lk_file(make)
  if f == 0
    ret 0
  end
  d = vfs_parent(f)
  b = static TLB
  for i 0 9
    b[i] = TL_NAME(i)
  end
  s = slice b 0 9
  r = vfs_find(d, s)
  if r == 0
    if make != 0
      r = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret r
endfn
; a number and a blank (or the end of the line) at b[p]
fn tl_num b:buf p:i64 v:i64 c:i64 -> i64
  p = uw_utoa(b, p, v)
  b[p] = c
  ret p + 1
endfn
fn tl_save
  f = tl_file(1)
  if f == 0
    ret
  end
  b = static TLB
  p = 0
  for i 0 tln(0)
    o = 6 * (tl(i, 0) - 1)
    for k 0 8
      c = TL_WHERE(o + k % 6)
      b[p] = c
      p += 1
      if c == 32
        break
      end
    end
    p = tl_num(b, p, tl(i, 1), 32)
    p = tl_num(b, p, tl(i, 2), 32)
    p = tl_num(b, p, tl(i, 3), 32)
    p = tl_num(b, p, tl(i, 4), 10)
  end
  vfs_trunc(f, 0)
  if p > 0
    s = slice b 0 p
    z = afs_write(f, 0, s, p)
  end
  tln_set(13, tl_stamp(f))
endfn
; which file it is and how often it was written: a number that changes with it
fn tl_stamp f:i64 -> i64
  if f == 0
    ret 0
  end
  ret (f << 32) | ((vget(f, V_VER) + 1) & 0xffffffff)
endfn
fn tl_load
  f = tl_file(0)
  tln_set(1, 1)
  tln_set(13, tl_stamp(f))
  if f == 0
    tl_first()
    ret
  end
  b = static TLB
  s = slice b 0 4096
  n = afs_read(f, 0, s, 4096)
  tln_set(0, 0)
  tln_set(3, 0)
  p = 0
  while p < n
    ; "start" or "desk", then four numbers. A line that is not like that is passed over
    w = 0
    if b[p] == 115
      w = 1
    end
    if b[p] == 100
      w = 2
    end
    a0 = 0 - 1
    a1 = 0 - 1
    a2 = 0 - 1
    a3 = 0 - 1
    v = 0 - 1
    k = 0
    while p <= n
      c = 10
      if p < n
        c = b[p]
      end
      p += 1
      d = c - 48
      if d >= 0
        if d <= 9
          v = imin(imax(v, 0) * 10 + d, 9999)
        end
      else
        if v >= 0
          if k == 0
            a0 = v
          end
          if k == 1
            a1 = v
          end
          if k == 2
            a2 = v
          end
          if k == 3
            a3 = v
          end
          k += 1
          v = 0 - 1
        end
        if c == 10
          break
        end
      end
    end
    if w != 0
      if a3 >= 0
        tl_check(w, a0, a1, a2, a3)
      end
    end
  end
endfn
; a line of the file becomes a tile when it is one
fn tl_check w:i64 what:i64 size:i64 col:i64 row:i64
  if tl_is(what) == 0
    ret
  end
  if size > TL_L
    ret
  end
  most = TL_COLS
  if w == 2
    most = 40
  end
  if col + tl_cw(size) > most
    ret
  end
  if row > 40
    ret
  end
  for i 0 tln(0)
    if tl(i, 0) == w
      if tl_over(i, col, row, size) != 0
        ret
      end
    end
  end
  tl_new(w, what, size, col, row)
endfn
fn tl_is what:i64 -> i64
  if what < 1
    ret 0
  end
  if what <= TK_N
    ret 1
  end
  a = what - TK_APP
  if a < 1
    ret 0
  end
  if a >= NAPPS
    ret 0
  end
  ret app_has(a)
endfn

; 1 when tile i and a tile of that size at col row lie over one another
fn tl_over i:i64 col:i64 row:i64 size:i64 -> i64
  s = tl(i, 2)
  if tl(i, 3) >= col + tl_cw(size)
    ret 0
  end
  if col >= tl(i, 3) + tl_cw(s)
    ret 0
  end
  if tl(i, 4) >= row + tl_ch(size)
    ret 0
  end
  if row >= tl(i, 4) + tl_ch(s)
    ret 0
  end
  ret 1
endfn
; 1 when nothing but tile i stands there
fn tl_free w:i64 i:i64 col:i64 row:i64 size:i64 -> i64
  for j 0 tln(0)
    if j != i
      if tl(j, 0) == w
        if tl_over(j, col, row, size) != 0
          ret 0
        end
      end
    end
  end
  ret 1
endfn
fn tl_most w:i64 k:i64 -> i64
  if w == 1
    if k == 0
      ret TL_COLS
    end
    ret 6
  end
  ret td_grid(k)
endfn
; the first place where tile i fits, column << 8 | row, or -1. On the desktop it is looked for from the right
fn tl_place w:i64 i:i64 size:i64 -> i64
  most = tl_most(w, 1) - tl_ch(size) + 1
  for row 0 most
    upto = tl_most(w, 0) - tl_cw(size) + 1
    for col 0 upto
      if tl_free(w, i, col, row, size) != 0
        ret (col << 8) | row
      end
    end
  end
  ret 0 - 1
endfn
; tile i goes to col row; those it lands on move to the first place that is free. 0 when they do not all find one: then nothing moves
static TLU 1920
fn tl_move i:i64 col:i64 row:i64 size:i64 -> i64
  w = tl(i, 0)
  col = clamp(col, 0, tl_most(w, 0) - tl_cw(size))
  row = clamp(row, 0, tl_most(w, 1) - tl_ch(size))
  if col < 0
    ret 0
  end
  if row < 0
    ret 0
  end
  u = static TLU
  t = static TLTAB
  for k 0 240
    u.u64[k] = t.u64[k]
  end
  c0 = tl(i, 3)
  r0 = tl(i, 4)
  tl_put(i, 2, size)
  tl_put(i, 3, col)
  tl_put(i, 4, row)
  for j 0 tln(0)
    if j != i
      if tl(j, 0) == w
        if tl_over(j, col, row, size) != 0
          ; the place the first one left is the best there is for one of the same size
          at = 0 - 1
          if tl(j, 2) == size
            if tl_free(w, j, c0, r0, size) != 0
              at = (c0 << 8) | r0
            end
          end
          if at < 0
            at = tl_place(w, j, tl(j, 2))
          end
          if at < 0
            for k 0 240
              t.u64[k] = u.u64[k]
            end
            ret 0
          end
          tl_put(j, 3, at >> 8)
          tl_put(j, 4, at & 255)
        end
      end
    end
  end
  tl_save()
  ret 1
endfn
fn tl_remove i:i64
  n = tln(0)
  upto = n - 1
  for j i upto
    for k 0 5
      tl_put(j, k, tl(j + 1, k))
    end
  end
  tln_set(0, n - 1)
  tln_set(3, 0)
  tl_save()
endfn
; one more, as large as fits; 0 when there is no room
fn tl_add w:i64 what:i64 -> i64
  if tln(0) >= TL_MAX
    ret 0
  end
  size = TL_M
  if what >= TK_APP
    size = TL_S
  end
  i = tln(0)
  while size >= 0
    at = tl_place(w, i, size)
    if at >= 0
      tl_new(w, what, size, at >> 8, at & 255)
      tln_set(3, i + 1)
      tl_save()
      ret 1
    end
    size -= 1
  end
  ret 0
endfn
; the rows Start's tiles take; four at least, so that it does not jump while they are changed
fn tl_rows -> i64
  r = 1
  if tl_edit() == 1
    r = 4
  end
  for i 0 tln(0)
    if tl(i, 0) == 1
      r = imax(r, tl(i, 4) + tl_ch(tl(i, 2)))
    end
  end
  ret r
endfn

; the tile an app has, or 0
fn tl_of a:i64 -> i64
  if a == A_CAL
    ret TK_CAL
  end
  if a == TA_MUS
    ret TK_MUS
  end
  if a == TA_PHO
    ret TK_PHO
  end
  if a == A_HIVE
    ret TK_HIVE
  end
  if a == A_NOTE
    ret TK_NOTE
  end
  if a == TA_CLK
    ret TK_CLK
  end
  if a == A_RES
    ret TK_SYS
  end
  if a == A_DISK
    ret TK_DISK
  end
  if a == TA_BAK
    ret TK_SNAP
  end
  if a == TA_REM
    ret TK_REM
  end
  ret 0
endfn
; and the app of a tile
fn tl_app what:i64 -> i64
  if what >= TK_APP
    ret what - TK_APP
  end
  a = A_CAL
  if what == TK_MUS
    a = TA_MUS
  end
  if what == TK_PHO
    a = TA_PHO
  end
  if what == TK_HIVE
    a = A_HIVE
  end
  if what == TK_NOTE
    a = A_NOTE
  end
  if what == TK_CLK
    a = TA_CLK
  end
  if what == TK_SYS
    a = A_RES
  end
  if what == TK_DISK
    a = A_DISK
  end
  if what == TK_SNAP
    a = TA_BAK
  end
  if what == TK_REM
    a = TA_REM
  end
  if what == TK_SW
    a = A_CTL
  end
  if what == TK_BATT
    a = A_SET
  end
  ret a
endfn

; ---------------------------------------------------------------- the facts
; what is next, from Calendar.txt and Reminders.txt: at most 6, the soonest first. TLE, 4 words each: the day * 2048 + the minute
; (0 none, + 1), 0 from Calendar or 1 from Reminders, how many letters, where the line starts in its file; TLX the letters, 64 each.
; TLE word 40 how many, 41 how many are today's, 42 the reminders still to do, 43 44 what the two files were when they were read,
; 45 the minute, 46 the notes' file and 47 its stamp, 48 its length, 49 the picture shown and 50 1 when there is one, 51 the tick it
; came, 52 how many pictures there are, 53 the one before its turn, 54 the stamp of what is in TLRB, 55 when the pictures were last
; counted
static TLE 512
static TLX 512
; the reminders to do: 3 words each: where its line starts, 1 when it comes round again, how many letters; the letters in TLY
static TLRB 192
static TLY 512
; the newest note
static TLO 1024
fn tle k:i64 -> i64
  e = static TLE
  ret e.u64[k]
endfn
fn tle_set k:i64 v:i64
  e = static TLE
  e.u64[k] = v
endfn
fn tl_plain c:i64 -> i64
  if c < 32
    ret 32
  end
  ret c
endfn
; one more thing to come at key, its words b[p..e)
fn tl_next key:i64 kind:i64 p:i64 e:i64 at:i64
  cb = static CLB
  db = static DUE_B
  x = static TLX
  n = tle(40)
  i = imin(n, 6)
  while i > 0
    if tle((i - 1) * 4) <= key
      break
    end
    if i < 6
      for k 0 4
        tle_set(i * 4 + k, tle((i - 1) * 4 + k))
      end
      for k 0 8
        x.u64[i * 8 + k] = x.u64[(i - 1) * 8 + k]
      end
    end
    i -= 1
  end
  if i >= 6
    ret
  end
  m = clamp(e - p, 0, 60)
  for k 0 m
    c = cb[p + k]
    if kind == 1
      c = db[p + k]
    end
    x[i * 64 + k] = tl_plain(c)
  end
  tle_set(i * 4, key)
  tle_set(i * 4 + 1, kind)
  tle_set(i * 4 + 2, m)
  tle_set(i * 4 + 3, at)
  tle_set(40, imin(n + 1, 6))
endfn
; the minute of the day + 1, or 0 when the host has no clock
fn tl_clock -> i64
  h = gget(G_HM)
  if h == 0
    ret 0
  end
  h -= 1
  ret h / 100 * 60 + h % 100 + 1
endfn
fn tl_agenda
  tle_set(40, 0)
  tle_set(41, 0)
  tle_set(42, 0)
  r = static TLRB
  y = static TLY
  day = cal_today()
  now = tl_clock()
  if day == 0
    ret
  end
  cal_read()
  b = static CLB
  upto = day + 7
  for d day upto
    k = cal_nexti(0, d)
    while k >= 0
      p = cal_text(k)
      e = cal_eol(p)
      t = 0 - 1
      if p + 5 <= e
        t = due_hm(b, p)
      end
      if t >= 0
        p += 5
        while p < e
          if b[p] != 32
            break
          end
          p += 1
        end
      end
      past = 0
      if d == day
        tle_set(41, tle(41) + 1)
        if t >= 0
          if t + 30 < now
            past = 1
          end
        end
      end
      if past == 0
        tl_next(d * 2048 + t + 1, 0, p, e, cal_at(k))
      end
      k = cal_nexti(k + 1, d)
    end
  end
  ; done|day|time|again|priority|list|what
  n = due_read(AT_DUE_RPATH)
  b = static DUE_B
  p = 0
  todo = 0
  while p < n
    e = p
    while e < n
      if b[e] == 10
        break
      end
      e += 1
    end
    w = due_part(b, p, e, 6)
    if w > 0
      if b[p] == 48
        if todo < 8
          r.u64[todo * 3] = p
          g = due_part(b, p, e, 3)
          r.u64[todo * 3 + 1] = 0
          if g > 0
            if b[g] != 48
              if b[g] != 124
                r.u64[todo * 3 + 1] = 1
              end
            end
          end
          m = clamp(e - w, 0, 60)
          r.u64[todo * 3 + 2] = m
          for k 0 m
            y[todo * 64 + k] = tl_plain(b[w + k])
          end
        end
        todo += 1
        q = due_part(b, p, e, 1)
        d = 0 - 1
        if q > 0
          if q + 10 <= e
            d = tl_ymd(b, q)
          end
        end
        q = due_part(b, p, e, 2)
        t = 0 - 1
        if q > 0
          if q + 5 <= e
            t = due_hm(b, q)
          end
        end
        if d >= day
          if d < day + 7
            if d == day
              tle_set(41, tle(41) + 1)
            end
            tl_next(d * 2048 + t + 1, 1, w, e, p)
          end
        end
      end
    end
    p = e + 1
  end
  tle_set(42, todo)
endfn
; "2026-12-31" at b[p] as a day, or -1
fn tl_ymd b:buf p:i64 -> i64
  v = 0
  for j 0 10
    c = b[p + j]
    if c >= 48
      if c <= 57
        v = v * 10 + c - 48
      end
    end
  end
  if v < 19700101
    ret 0 - 1
  end
  ret cal_from_ymd(v)
endfn
; the newest note and what is in it
fn tl_note
  root = files_path(AT_P_NOTES)
  best = 0
  if root != 0
    for i 2 VMAXINO
      if vfs_kind(i) == VKIND_FILE
        if vfs_is_under(i, root) != 0
          if best == 0
            best = i
          else
            if vfs_time(i) > vfs_time(best)
              best = i
            end
          end
        end
      end
    end
  end
  if tl_stamp(best) == tle(47)
    if best == tle(46)
      ret
    end
  end
  tle_set(46, best)
  tle_set(47, tl_stamp(best))
  tle_set(48, 0)
  if best != 0
    o = static TLO
    s = slice o 0 1024
    tle_set(48, imax(afs_read(best, 0, s, 1024), 0))
  end
endfn
; once a second, and at once after something was changed here
fn tl_look
  t = tick_real()
  last = tln(9)
  if last != 0
    if t - last < 30
      if t >= last
        ret
      end
    end
  end
  tln_set(9, imax(t, 1))
  f = tl_file(0)
  if tln(1) == 0
    tl_load()
  else
    if tl_edit() == 0
      if tl_stamp(f) != tln(13)
        tl_load()
      end
    end
  end
  c = tl_stamp(files_path(AT_P_CAL))
  b = static ATB
  n = atext(AT_DUE_RPATH)
  s = slice b 0 n
  r = tl_stamp(afs_resolve(1, s))
  key = gget(G_DAY) * 4096 + gget(G_HM)
  same = 1
  if c != tle(43)
    same = 0
  end
  if r != tle(44)
    same = 0
  end
  if key != tle(45)
    same = 0
  end
  if same == 0
    tle_set(43, c)
    tle_set(44, r)
    tle_set(45, key)
    tl_agenda()
  end
  tl_note()
endfn

; which of n things is shown now: the next every five seconds, never for whoever wants less motion. Each kind of tile turns at its
; own moment, so that two never turn at once
fn tl_turn n:i64 off:i64 -> i64
  if n < 2
    ret 0
  end
  if ss_get(S_REDUCE) != 0
    ret 0
  end
  ret (tick_real() + off * 37) / 150 % n
endfn

; ---------------------------------------------------------------- what an app says about itself
; an app says what its tile is to show (Music: what plays): by window, 1 playing or 2 paused, the second it is at, how many there are,
; and up to 100 letters, the title and after a line feed who it is by. It is the only one who knows; when its window closes it is
; forgotten. A program says it through the desktop (prog/desk.txt)
static TSAY 2048
fn tile_say win:i64 st:i64 pos:i64 all:i64 s:buf
  if win < 1
    ret
  end
  if win >= WMAXW
    ret
  end
  t = static TSAY
  o = win * 128
  n = imin(len(s), 100)
  t[o] = st & 3
  t[o + 1] = n
  t.u32[win * 32 + 1] = clamp(pos, 0, 359999)
  t.u32[win * 32 + 2] = clamp(all, 0, 359999)
  t.u32[win * 32 + 3] = wget(win, W_APP)
  for i 0 n
    t[o + 16 + i] = s[i]
  end
endfn
; the window that plays, or 0
fn tl_player -> i64
  id = wm_find(TA_MUS)
  if id == 0
    ret 0
  end
  t = static TSAY
  if t.u32[id * 32 + 3] != TA_MUS
    ret 0
  end
  if t[id * 128] == 0
    ret 0
  end
  ret id
endfn

; ---------------------------------------------------------------- drawing: small things
; the room for a part of the tile being drawn to be pressed. On the lock screen and in the tray nothing is
fn tl_hit part:i64 x:i64 y:i64 w:i64 h:i64
  i = tln(10)
  if i < 0
    ret
  end
  ux_hit(UX_TL + i * 8 + part, x, y, w, h)
endfn
; the sheet a tile is: colour at the top and at the bottom
fn tl_card x:i64 y:i64 w:i64 h:i64 top:i64 low:i64
  r = 16
  if ss_get(S_CONTRAST) != 0
    rrect(x - 1, y - 1, w + 2, h + 2, pk(r + 1, th_outline(), 256))
  else
    ; only its lower edge is seen, so only that is drawn
    rrect(x - 1, y + h - 37, w + 2, 40, pk(r + 1, 0x30121a, 14))
    rrect(x, y + h - 36, w, 38, pk(r, 0x30121a, 26))
  end
  rrect(x, y, w, h, pk(r, top, 256))
  if low != top
    veil(x, y, w, h, r, 256 << 24 | low)
  end
  ; a line of light where the edge catches it
  if ss_get(S_DARK) == 0
    rrect(x + r, y, w - 2 * r, 1, pk(0, 0xffffff, 150))
  else
    rrect(x + r, y, w - 2 * r, 1, pk(0, 0xffffff, 30))
  end
endfn
fn tl_paper x:i64 y:i64 w:i64 h:i64
  c = th_card()
  ; in the dark a sheet is lighter than what it lies on
  if ss_get(S_DARK) != 0
    c = mix(c, 0xffffff, 20)
  end
  tl_card(x, y, w, h, c, c)
endfn
fn tl_tinted x:i64 y:i64 w:i64 h:i64 p:i64
  c = pu_tint(p)
  if ss_get(S_DARK) != 0
    tl_card(x, y, w, h, mix(c, 0xffffff, 14), c)
  else
    tl_card(x, y, w, h, mix(c, 0xffffff, 60), mix(c, pu_bar(p), 24))
  end
endfn
; letters k of the desktop's own, cut to w
fn tl_k f:i64 x:i64 y:i64 k:i64 wc:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  r = dtfk(f, x, y, s, wc)
endfn
; part of a circle, r px, the stroke w sixteenths of a px wide: from the top, q of 1024 round
fn tl_arc cx:i64 cy:i64 r:i64 q:i64 wc:i64
  if q <= 0
    ret
  end
  n = imax(q * 40 / 1024, 2)
  px = cx * 16
  py = (cy - r) * 16
  upto = n + 1
  for i 1 upto
    a = q * i / n
    nx = cx * 16 + r * fx_sin(a) / 256
    ny = cy * 16 - r * fx_sin(a + 256) / 256
    ic_seg((px << 16) | py, (nx << 16) | ny, wc)
    px = nx
    py = ny
  end
endfn
; a ring filled to v percent with the number in it, or a picture when g is not 0
fn tl_ring cx:i64 cy:i64 r:i64 v:i64 p:i64 g:i64
  t = imax(r / 5, 4) * 16
  tl_arc(cx, cy, r, 1024, t << 32 | mix(th_card(), th_ink(), 34))
  col = pu_ink(p)
  if v >= 0
    tl_arc(cx, cy, r, imin(v, 100) * 1024 / 100, t << 32 | col)
  end
  if g != 0
    ic(g, cx - 10, cy - 10, 20, col)
    ret
  end
  f = F_SMALL
  if r > 40
    f = F_H2
  end
  b = static NB2
  n = uw_utoa(b, 0, imax(v, 0))
  s = slice b 0 n
  dt(f, cx - dtw(f, s) / 2, cy - fasc(f) * 9 / 16 - 1, s, th_ink())
endfn
; the minute t of a day as the bar writes the time; returns the width
fn tl_time f:i64 x:i64 y:i64 t:i64 col:i64 -> i64
  b = static NB2
  h = t / 60
  m = t % 60
  pm = h / 12
  day = ss_get(S_CLOCK24)
  if day == 0
    h = h % 12
    if h == 0
      h = 12
    end
  end
  n = uw_utoa(b, 0, h)
  b[n] = 58
  b[n + 1] = 48 + m / 10
  b[n + 2] = 48 + m % 10
  n += 3
  if day == 0
    b[n] = 32
    b[n + 1] = 65 + 15 * pm
    b[n + 2] = 77
    n += 3
  end
  s = slice b 0 n
  ret dt(f, x, y, s, col)
endfn
; seconds as 3:07
fn tl_secs f:i64 x:i64 y:i64 t:i64 col:i64 -> i64
  b = static NB2
  n = uw_utoa(b, 0, t / 60)
  b[n] = 58
  b[n + 1] = 48 + t % 60 / 10
  b[n + 2] = 48 + t % 60 % 10
  n += 3
  s = slice b 0 n
  ret dt(f, x, y, s, col)
endfn
; when thing i is: its time, or the day when it has none or is not today's; then how long until it
fn tl_when f:i64 x:i64 y:i64 i:i64 col:i64
  key = tle(i * 4)
  d = key / 2048
  t = key % 2048
  day = cal_today()
  n = 0
  if d != day
    if d == day + 1
      n = dk(f, x, y, AT_TL_TOMORROW, col)
    else
      n = dk(f, x, y, AT_DAY0 + cal_weekday(d), col)
    end
    if t != 0
      n += dtw_comma(f, x + n, y, col)
    end
  end
  if t != 0
    n += tl_time(f, x + n, y, t - 1, col)
  end
  if d == day
    if t == 0
      n += dk(f, x + n, y, AT_TL_TODAY, col)
    else
      left = t - tl_clock()
      if left > 0
        n += dtw_comma(f, x + n, y, col)
        n += dk(f, x + n, y, AT_TL_IN, col)
        if left < 60
          n += dnum(f, x + n, y, left, col)
          n += dk(f, x + n, y, AT_TL_MIN, col)
        else
          n += dnum(f, x + n, y, (left + 30) / 60, col)
          n += dk(f, x + n, y, AT_TL_HOUR, col)
        end
      end
    end
  end
endfn
fn dtw_comma f:i64 x:i64 y:i64 col:i64 -> i64
  b = static NB2
  b[0] = 44
  b[1] = 32
  s = slice b 0 2
  ret dt(f, x, y, s, col)
endfn
; thing i with its bar, w wide
fn tl_event i:i64 x:i64 y:i64 w:i64
  p = PU_ROSE
  if tle(i * 4 + 1) == 1
    p = PU_AMBER
  end
  rrect(x, y + 2, 4, 36, pk(2, pu_ink(p), 256))
  b = static TLX
  o = i * 64
  n = tle(i * 4 + 2)
  s = slice b o n
  dtf(F_BTN, x + 14, y, s, fit(w - 14, th_ink()))
  tl_when(F_SMALL, x + 14, y + 21, i, th_muted())
endfn

; ---------------------------------------------------------------- the calendar
fn tl_daynum f:i64 cx:i64 y:i64 col:i64
  b = static NB2
  d = cal_today()
  n = uw_utoa(b, 0, cal_to_ymd(d) % 100)
  s = slice b 0 n
  dt(f, cx - dtw(f, s) / 2, y, s, col)
endfn
; "3 things today", or that there is nothing
fn tl_today x:i64 y:i64 w:i64 col:i64
  n = tle(41)
  if n == 0
    tl_k(F_SMALL, x, y, AT_TL_FREE, fit(w, col))
    ret
  end
  a = dnum(F_SMALL, x, y, n, col)
  k = AT_TL_THINGS
  if n == 1
    k = AT_TL_THING
  end
  tl_k(F_SMALL, x + a, y, k, fit(w - a, col))
endfn
fn tl_cal size:i64 x:i64 y:i64 w:i64 h:i64
  acc = th_acc()
  day = cal_today()
  wd = AT_DAY0 + cal_weekday(day)
  mo = AT_MON1 + cal_to_ymd(day) / 100 % 100 - 1
  ink = th_ink()
  mut = th_muted()
  if size == TL_S
    tl_card(x, y, w, h, acc, mix(acc, 0, 30))
    b = static ATB
    n = atext(wd)
    s = slice b 0 3
    dsc(F_TINY, x, y + 10, s, fit(w, 0xffffff))
    tl_daynum(F_H2, x + w / 2, y + 28, 0xffffff)
    ret
  end
  n = tle(40)
  if size == TL_L
    tl_paper(x, y, w, h)
    tl_month(x + 18, y + 14, w - 36, mo)
    rrect(x + 18, y + 222, w - 36, 1, pk(0, th_line(), 256))
    if n == 0
      tl_k(F_BODY, x + 18, y + 236, AT_TL_NONE, fit(w - 36, mut))
      ret
    end
    room = imin((h - 232) / 44, 2)
    upto = imin(n, room)
    for i 0 upto
      tl_event(i, x + 18, y + 232 + i * 44, w - 36)
    end
    ret
  end
  tl_paper(x, y, w, h)
  if size == TL_M
    ; the head has the sheet's corners at the top only
    rrect(x, y, w, 62, pk(16, acc, 256))
    rrect(x, y + 40, w, 22, pk(0, acc, 256))
    tl_daynum(F_H1, x + 38, y + 10, 0xffffff)
    tl_k(F_SMALL, x + 70, y + 12, wd, fit(w - 74, 0xffffff))
    tl_k(F_SMALL, x + 70, y + 31, mo, fit(w - 74, 0xffffff))
    if n == 0
      tl_k(F_SMALL, x + 16, y + 76, AT_TL_NONE, fit(w - 24, mut))
      ret
    end
    i = tl_turn(imin(n, 3), 1)
    b = static TLX
    o = i * 64
    m = tle(i * 4 + 2)
    s = slice b o m
    dtf(F_BTN, x + 16, y + 76, s, fit(w - 28, ink))
    if tln(12) == 0
      tl_when(F_SMALL, x + 16, y + 99, i, mut)
    end
    ret
  end
  sw = w * 38 / 100
  rrect(x, y, sw, h, pk(16, acc, 256))
  rrect(x + sw - 20, y, 20, h, pk(0, acc, 256))
  tl_k(F_SMALL, x + 16, y + 14, wd, fit(sw - 20, 0xffffff))
  b = static NB2
  m = uw_utoa(b, 0, cal_to_ymd(day) % 100)
  s = slice b 0 m
  dt(F_WORD, x + 14, y + 36, s, 0xffffff)
  tl_today(x + 16, y + h - 34, sw - 18, 0xffffff)
  rx = x + sw + 16
  rw = w - sw - 28
  if tln(11) != 0
    y += h / 2 - 72
    ; before anybody is in, only that there is something and when
    if n == 0
      tl_k(F_BTN, rx, y + 62, AT_TL_NONE, fit(rw, ink))
      ret
    end
    t = tle(0) % 2048
    if tle(0) / 2048 == day
      if t != 0
        a = dk(F_BTN, rx, y + 30, AT_TL_NEXTAT, ink)
        a = tl_time(F_BTN, rx + a, y + 30, t - 1, ink)
      else
        tl_k(F_BTN, rx, y + 30, AT_TL_SOMETHING, fit(rw, ink))
      end
    else
      tl_when(F_BTN, rx, y + 30, 0, ink)
    end
    ic(21, rx, y + 65, 18, mut)
    tl_k(F_SMALL, rx + 26, y + 64, AT_TL_NAMES, fit(rw - 26, mut))
    ret
  end
  if n == 0
    tl_k(F_BODY, rx, y + h / 2 - 12, AT_TL_NONE, fit(rw, mut))
    ret
  end
  room = imin(n, 3)
  top = y + (h - room * 46) / 2 + 3
  for i 0 room
    tl_event(i, rx, top + i * 46, rw)
  end
endfn
; the month with today marked
fn tl_month x:i64 y:i64 w:i64 mo:i64
  ink = th_ink()
  mut = th_muted()
  tl_k(F_ROWT, x, y, mo, fit(w, ink))
  day = cal_today()
  first = cal_first(day)
  m = cal_to_ymd(day) / 100
  cw = w / 7
  for i 0 7
    b = static ATB
    n = atext(AT_DAY0 + i)
    s = slice b 0 1
    was = pm_raw(1)
    dsc(F_TINY, x + i * cw, y + 34, s, fit(cw, mut))
    was = pm_raw(was)
  end
  col = cal_weekday(first)
  row = 0
  nb = static NB2
  upto = first + 31
  for d first upto
    v = cal_to_ymd(d)
    if v / 100 == m
      cx = x + col * cw
      cy = y + 56 + row * 25
      c = ink
      if d == day
        rrect(cx + cw / 2 - 13, cy - 3, 26, 26, pk(13, th_acc(), 256))
        c = 0xffffff
      end
      n = uw_utoa(nb, 0, v % 100)
      s = slice nb 0 n
      dsc(F_SMALL, cx, cy + 1, s, fit(cw, c))
      col += 1
      if col == 7
        col = 0
        row += 1
      end
    end
  end
endfn

; ---------------------------------------------------------------- music
; three bars that move with what is heard
fn tl_bars x:i64 y:i64 on:i64 col:i64
  t = tick_real()
  lv = sys_get(SYS_SNDLVL)
  if ss_get(S_REDUCE) != 0
    lv = 0
  end
  for i 0 3
    h = 8 + i % 2 * 6
    if on != 0
      if lv > 0
        h = 5 + (fx_sin(t * (47 + i * 12) + i * 300) + 4096) * lv / 256 * 15 / 8192
      end
    else
      h = 4
    end
    rrect(x + i * 7, y + 20 - h, 4, h, pk(2, col, 256))
  end
endfn
fn tl_skip x:i64 y:i64 d:i64 part:i64
  ic_at(x, y, 24, 0xffffff)
  if d > 0
    ic_l(7, 6, 7, 18)
    ic_l(7, 6, 15, 12)
    ic_l(15, 12, 7, 18)
    ic_l(18, 6, 18, 18)
  else
    ic_l(17, 6, 17, 18)
    ic_l(17, 6, 9, 12)
    ic_l(9, 12, 17, 18)
    ic_l(6, 6, 6, 18)
  end
  tl_hit(part, x - 6, y - 6, 36, 36)
endfn
fn tl_play x:i64 y:i64 on:i64 part:i64
  rrect(x, y, 42, 42, pk(21, 0xffffff, 256))
  if on == 1
    rrect(x + 15, y + 13, 4, 16, pk(2, 0x2a0a12, 256))
    rrect(x + 23, y + 13, 4, 16, pk(2, 0x2a0a12, 256))
  else
    ic_at(x + 9, y + 9, 24, 0x2a0a12)
    for i 0 6
      ic_l(9, 6 + i, 17 - i / 3, 12)
      ic_l(9, 18 - i, 17 - i / 3, 12)
    end
  end
  tl_hit(part, x, y, 42, 42)
endfn
; where a picture of the record would be: the glass of the room, still, and a note on it
fn tl_cover x:i64 y:i64 w:i64 h:i64 s:i64
  c = th_acc()
  rrect(x, y, w, h, pk(16, mix(c, 0x14060a, 120), 256))
  veil(x, y, w, h, 16, 150 << 40 | mix(c, 0xffffff, 90))
  tile_plain(64, x + (w - s) / 2, y + (h - s) / 2, s, 0xffffff)
endfn
fn tile_plain g:i64 x:i64 y:i64 s:i64 col:i64
  ; a note: two heads, two stems and the beam between them
  ic_at(x, y, s, col)
  ic_dot(7, 18, 5)
  ic_dot(17, 16, 5)
  ic_l(9, 18, 9, 6)
  ic_l(19, 16, 19, 4)
  ic_l(9, 6, 19, 4)
endfn
fn tl_mus size:i64 x:i64 y:i64 w:i64 h:i64
  dark = lc_tint(0x3a0f1a)
  low = lc_tint(0x25070f)
  if ss_get(S_DARK) != 0
    dark = lc_tint(0x2b2826)
    low = lc_tint(0x1d1b1a)
  end
  id = tl_player()
  t = static TSAY
  o = id * 128
  on = 0
  pos = 0
  all = 0
  n = 0
  if id != 0
    on = t[o]
    n = t[o + 1]
    pos = t.u32[id * 32 + 1]
    all = t.u32[id * 32 + 2]
  end
  tl_card(x, y, w, h, dark, low)
  if size == TL_S
    if on == 1
      tl_bars(x + w / 2 - 9, y + h / 2 - 12, 1, 0xffffff)
    else
      tile_plain(64, x + w / 2 - 14, y + h / 2 - 14, 28, 0xffffff)
    end
    ret
  end
  ; the title, and after the line feed who it is by
  m = n
  for i 0 n
    if t[o + 16 + n - 1 - i] == 10
      m = n - 1 - i
    end
  end
  p = o + 16
  title = slice t p m
  p2 = p + imin(m + 1, n)
  m2 = n - imin(m + 1, n)
  by = slice t p2 m2
  tx = x + 16
  tw = w - 32
  ty = y + 14
  if size == TL_W
    cw = w * 40 / 100
    tl_cover(x, y, cw, h, 60)
    rrect(x + cw - 18, y, 18, h, pk(0, dark, 256))
    veil(x + cw - 18, y, 18, h, 0, 256 << 24 | low)
    tx = x + cw - 4
    tw = w - cw - 10
  end
  if size == TL_L
    tl_cover(x, y, w, h - 150, 96)
    rrect(x, y + h - 168, w, 18, pk(0, lc_tint(0x2e0b14), 256))
    rrect(x, y + h - 150, w, 134, pk(0, lc_tint(0x2e0b14), 256))
    ty = y + h - 146
  end
  if size == TL_M
    ty = y + 16
  end
  if id == 0
    tl_k(F_BTN, tx, ty, AT_TL_SILENT, fit(tw, 0xffffff))
    tl_k(F_SMALL, tx, ty + 24, AT_TL_SILENT2, fit(tw, lc_tint(0xe6c3ca)))
  else
    dtf(F_BTN, tx, ty, title, fit(tw, 0xffffff))
    dtf(F_SMALL, tx, ty + 24, by, fit(tw, lc_tint(0xe6c3ca)))
  end
  by1 = y + h - 56
  if size == TL_M
    tl_play(x + w - 56, by1, on, 1)
    if id != 0
      tl_bars(x + 16, by1 + 11, on & 1, 0xffffff)
    end
    ret
  end
  ; how far it is
  if all > 0
    rrect(tx, by1 - 14, tw, 4, pk(2, 0xffffff, 70))
    rrect(tx, by1 - 14, imax(tw * imin(pos, all) / all, 4), 4, pk(2, 0xffffff, 256))
  end
  mid = tx
  if size == TL_L
    mid = x + w / 2 - 60
  end
  tl_skip(mid, by1 + 9, 0 - 1, 2)
  tl_play(mid + 40, by1, on, 1)
  tl_skip(mid + 98, by1 + 9, 1, 3)
  if id != 0
    tl_bars(x + w - 36, by1 + 10, on & 1, 0xffffff)
  end
endfn

; ---------------------------------------------------------------- pictures
; The picture that is shown, worked out once when it comes and kept on the sheet of small pictures (THB in find.p) from row 1024 on: a
; square of 340 for the large tile and the wide one, of 164 and of 80 for the smaller
const TP_Y 1024
fn tl_part src:i64 k:i64 at:i64 s:i64
  ; the middle square of the picture in PACC, src = its width << 16 | its height, k its side; to column at, s across
  q = static PACC
  b = static THB
  ow = src >> 16
  oh = src & 0xffff
  x0 = (ow - k) / 2
  y0 = (oh - k) / 3
  for y 0 s
    ya = y * k / s
    yb = imax((y + 1) * k / s, ya + 1)
    for x 0 s
      xa = x * k / s
      xb = imax((x + 1) * k / s, xa + 1)
      r = 0
      g = 0
      u = 0
      c = 0
      for yy ya yb
        for xx xa xb
          i = ((y0 + yy) * ow + x0 + xx) * 2
          v = q.u64[i]
          z = q.u64[i + 1]
          r += v & 0xffffffff
          g += v >> 32
          u += z & 0xffffffff
          c += z >> 32
        end
      end
      c = imax(c, 1)
      b.u32[(TP_Y + y) * 1080 + at + x] = ((r / c) << 16) | ((g / c) << 8) | (u / c)
    end
  end
  tln_set(14, 1)
endfn
; 1 when file i is a picture that can be worked out without making anybody wait
fn tl_ispic i:i64 dir:i64 bin:i64 -> i64
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  if file_kind(i) != 2
    ret 0
  end
  if vfs_is_under(i, dir) == 0
    ret 0
  end
  if bin != 0
    if vfs_is_under(i, bin) != 0
      ret 0
    end
  end
  z = afs_size(i)
  if z < 1000
    ret 0
  end
  if z > 4194304
    ret 0
  end
  ret 1
endfn
; the next picture every half minute, only while a tile shows one
fn tl_photo
  t = tick_real()
  cur = tle(49)
  if cur != 0
    if tl_stamp(cur) == tle(53)
      if t - tle(51) < 900
        ret
      end
      if ss_get(S_REDUCE) != 0
        ret
      end
    end
  else
    if tle(55) != 0
      if t - tle(55) < 60
        ret
      end
    end
  end
  tle_set(55, imax(t, 1))
  dir = files_path(AT_P_PICS)
  bin = files_path(AT_P_BIN)
  if dir == 0
    ret
  end
  ; the one after the one that shows, else the first
  first = 0
  nxt = 0
  n = 0
  for i 2 VMAXINO
    if tl_ispic(i, dir, bin) != 0
      n += 1
      if first == 0
        first = i
      end
      if i > cur
        if nxt == 0
          nxt = i
        end
      end
    end
  end
  tle_set(52, n)
  if nxt == 0
    nxt = first
  end
  tle_set(51, t)
  if nxt == cur
    if tl_stamp(cur) == tle(53)
      ret
    end
  end
  tle_set(49, nxt)
  tle_set(50, 0)
  tle_set(53, tl_stamp(nxt))
  if nxt == 0
    ret
  end
  if pic_open(nxt) != 0
    ret
  end
  ow = pic_get(PC_OW)
  oh = pic_get(PC_OH)
  if imin(ow, oh) < 16
    ret
  end
  k = imin(ow, oh)
  src = (ow << 16) | oh
  tl_part(src, k, 0, 340)
  tl_part(src, k, 344, 164)
  tl_part(src, k, 512, 80)
  tle_set(50, 1)
endfn
; what is on the sheet at cx cy, sw x sh, into the rounded box x y w h
fn tl_blit src:i64 swh:i64 x:i64 y:i64 w:i64 h:i64
  cx = src >> 16
  cy = src & 0xffff
  sw = swh >> 16
  sh = swh & 0xffff
  fx_rect(x, y, w, h, 16)
  if gq_on() != 0
    if tln(14) != 0
      tln_set(14, 0)
      gq_up(GT_THUMB, TP_Y * 4320, TP_Y, (592 << 16) | 340, 4320)
    end
    gq_winthumb(cx, cy, sw * 1024 / w)
    ret
  end
  fb = static FB
  b = static THB
  W = gget(G_W)
  H = gget(G_H)
  y0 = imax(0 - y, 0)
  x0 = imax(0 - x, 0)
  y1 = imin(h, H - y)
  x1 = imin(w, W - x)
  for py y0 y1
    row = (cy + py * sh / h) * 1080 + cx
    o = (y + py) * W + x
    for px x0 x1
      cv = cover(sdf(x + px, y + py))
      if cv > 0
        fb.u32[o + px] = mix(fb.u32[o + px], b.u32[row + px * sw / w], imin(cv, 256))
      end
    end
  end
endfn
fn tl_pho size:i64 x:i64 y:i64 w:i64 h:i64
  if pm_now() != 0
    tl_paper(x, y, w, h)
    rrect(x, y, w, h, pk(16, mix(th_card(), th_ink(), 26), 256))
    s = 20 + 6 * imin(size, 1)
    ic(IC_EYEOFF, x + (w - s) / 2, y + h / 2 - s / 2 - 10 * imin(size, 1), s, th_ink())
    if size != TL_S
      dkc(F_SMALL, x, w, y + h / 2 + 14, AT_PM_COVERED, th_ink())
    end
    ret
  end
  tl_photo()
  if tle(50) == 0
    tl_tinted(x, y, w, h, PU_ROSE)
    s = 80
    app_tile(TA_PHO, x + (w - s) / 2, y + (h - s) / 2 - 12 * imin(size, 1), s)
    if size != TL_S
      tl_k(F_SMALL, x + 14, y + h - 32, AT_TL_NOPICS, fit(w - 24, th_ink()))
    end
    ret
  end
  if size == TL_S
    tl_blit((512 << 16) | TP_Y, (80 << 16) | 80, x, y, w, h)
    ret
  end
  if size == TL_M
    tl_blit((344 << 16) | TP_Y, (164 << 16) | 164, x, y, w, h)
  end
  if size == TL_L
    tl_blit(TP_Y, (340 << 16) | 340, x, y, w, h)
  end
  if size == TL_W
    tl_blit(TP_Y + 60, (340 << 16) | (340 * h / w), x, y, w, h)
  end
  ; its name on a shade, so that it can be read on any picture
  veil(x, y + h - 70, w, 70, 15, 210 << 24 | 0x14060a)
  t = static FTMP
  m = vfs_name(tle(49), t)
  e = m
  for i 1 m
    if t[i] == 46
      e = i
    end
  end
  s = slice t 0 e
  dtf(F_BTN, x + 14, y + h - 32, s, fit(w - 28, 0xffffff))
endfn

; ---------------------------------------------------------------- the Hive
; the agent to show: the one that waits, the one that works, else each in turn
fn tl_agent -> i64
  a = agx_pending() - 2
  if a >= 0
    if a < 5
      ret a
    end
  end
  a = agx_thinking() - 1
  if a >= 0
    if a < 5
      ret a
    end
  end
  ret tl_turn(5, 2)
endfn
fn tl_hive size:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  tl_tinted(x, y, w, h, PU_VIOLET)
  a = tl_agent()
  word = hive_word()
  busy = hive_busy()
  if size == TL_S
    if busy == 0
      if word != 2
        ic(35, x + w / 2 - 16, y + h / 2 - 16, 32, pu_ink(PU_VIOLET))
        ret
      end
    end
    agent_sprite(a, agent_mood(a), x + (w - AG_SIZE) / 2, y + (h - AG_SIZE) / 2)
    if word == 2
      rrect(x + w - 22, y + 8, 12, 12, pk(6, th_acc(), 256))
    end
    ret
  end
  ; what they do, in words
  st = AT_HV_S_REST
  if agx_have() == 0
    st = AT_TL_ASLEEP
  end
  if word == 3
    st = AT_HV_S_OFF
  end
  if size == TL_L
    tl_k(F_ROWT, x + 18, y + 14, AT_TL_K1 + TK_HIVE - 1, fit(w - 36, ink))
    for i 0 5
      yy = y + 50 + i * 47
      agent_sprite(i, agent_mood(i), x + 16, yy)
      ws_t(F_BTN, x + 78, yy + 4, T_WS_A0 + i, ink)
      k = hive_state(i)
      if agx_have() == 0
        k = AT_TL_ASLEEP1
      end
      tl_k(F_SMALL, x + 78, yy + 25, k, fit(w - 90, mut))
    end
    if word == 2
      tl_ask(x + 12, y + h - 46, w - 24, a)
    end
    ret
  end
  if size == TL_M
    agent_sprite(a, agent_mood(a), x + (w - AG_SIZE) / 2, y + 22)
    ty = y + 84
    if tln(11) == 0
      if busy == 0
        if word == 0
          utc(F_BTN, F_BTN_ASC, x + w / 2, ty, T_WS_A0 + a, ink)
          k = AT_HV_RESTING
          if agx_have() == 0
            k = AT_TL_ASLEEP1
          end
          dkc(F_SMALL, x, w, ty + 22, k, mut)
          ret
        end
      end
    end
    tl_count(x, ty, w, busy, word)
    ret
  end
  tx = x + 84
  tw = w - 96
  if tln(11) != 0
    y += h / 2 - 44
    agent_sprite(a, agent_mood(a), x + 20, y + 20)
    ; how many, and no word of what about
    if busy + word == 0
      tl_k(F_BTN, tx, y + 34, st, fit(tw, ink))
    else
      n = dnum(F_BTN, tx, y + 24, busy, ink)
      tl_k(F_BTN, tx + n, y + 24, AT_HV_S_BUSY, fit(tw - n, ink))
      if word == 2
        tl_k(F_SMALL, tx, y + 48, AT_TL_WAITS1, fit(tw, mut))
      end
    end
    ret
  end
  agent_sprite(a, agent_mood(a), x + 20, y + 20)
  ws_t(F_ROWT, tx, y + 20, T_WS_A0 + a, ink)
  k = hive_state(a)
  if agx_have() == 0
    k = AT_TL_ASLEEP1
  end
  tl_k(F_SMALL, tx, y + 48, k, fit(tw, mut))
  if word == 2
    tl_ask(x + 12, y + h - 58, w - 24, a)
    ret
  end
  ; the others beside each other, small
  tl_k(F_SMALL, x + 20, y + h - 36, st, fit(w - 40, mut))
endfn
; "2 working" and who waits, centred
fn tl_count x:i64 y:i64 w:i64 busy:i64 word:i64
  if busy != 0
    b = static NB2
    n = uw_utoa(b, 0, busy)
    s = slice b 0 n
    a = dtw(F_BTN, s)
    k = dkw(F_BTN, AT_HV_S_BUSY)
    dt(F_BTN, x + (w - a - k) / 2, y, s, th_ink())
    dk(F_BTN, x + (w - a - k) / 2 + a, y, AT_HV_S_BUSY, th_ink())
  else
    dkc(F_BTN, x, w, y, AT_HV_RESTING, th_ink())
  end
  if word == 2
    dkc(F_SMALL, x, w, y + 22, AT_TL_WAITS1, pu_ink(PU_VIOLET))
  end
  if word == 3
    dkc(F_SMALL, x, w, y + 22, AT_HV_STOPPED, pu_ink(PU_VIOLET))
  end
endfn
; an agent waits: who, and the way to its question. It is answered where what it wants is written out, not here
fn tl_ask x:i64 y:i64 w:i64 a:i64
  rrect(x, y, w, 46, pk(12, th_card(), 256))
  ws_t(F_BTN, x + 14, y + 13, T_WS_A0 + a, th_ink())
  n = utw(F_BTN, T_WS_A0 + a)
  bw = dkw(F_BTN, AT_TL_ANSWER) + 28
  tl_k(F_BTN, x + 14 + n, y + 13, AT_TL_ASKS, fit(w - bw - n - 30, th_ink()))
  rrect(x + w - bw - 6, y + 6, bw, 34, pk(8, th_acc(), 256))
  dkc(F_BTN, x + w - bw - 6, bw, y + 13, AT_TL_ANSWER, 0xffffff)
  tl_hit(1, x + w - bw - 6, y + 6, bw, 34)
endfn

; ---------------------------------------------------------------- notes and reminders: lines with a box to tick
fn tl_box x:i64 y:i64 on:i64 p:i64
  c = pu_ink(p)
  rrect(x, y, 18, 18, pk(5, c, 256))
  if on != 0
    c2 = 0xffffff
    if ss_get(S_DARK) != 0
      c2 = pu_tint(p)
    end
    ic(52, x + 1, y + 1, 16, c2)
  else
    rrect(x + 2, y + 2, 14, 14, pk(3, pu_tint(p), 256))
  end
endfn
fn tl_notes size:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  tl_tinted(x, y, w, h, PU_YELLOW)
  ino = tle(46)
  if size == TL_S
    app_tile(A_NOTE, x + (w - 44) / 2, y + (h - 44) / 2, 44)
    ret
  end
  if ino == 0
    app_tile(A_NOTE, x + 14, y + 14, 36)
    tl_k(F_SMALL, x + 16, y + 62, AT_TL_NONOTE, fit(w - 24, ink))
    ret
  end
  t = static FTMP
  m = vfs_name(ino, t)
  e = m
  for i 1 m
    if t[i] == 46
      e = i
    end
  end
  s = slice t 0 e
  dtf(F_BTN, x + 14, y + 12, s, fit(w - 26, ink))
  o = static TLO
  n = tle(48)
  p = 0
  row = 0
  most = (h - 50) / 27
  while p < n
    q = p
    while q < n
      if o[q] == 10
        break
      end
      q += 1
    end
    ; the first line is often the name again
    skip = 0
    if q == p
      skip = 1
    end
    if row == 0
      if p == 0
        if q - p >= e
          skip = 1
          for i 0 e
            if o[i] != t[i]
              skip = 0
            end
          end
        end
      end
    end
    if skip == 0
      if row >= most
        break
      end
      yy = y + 42 + row * 27
      box = 0
      if q - p >= 4
        if o[p] == 91
          if o[p + 2] == 93
            box = 1
            if o[p + 1] == 120
              box = 2
            end
          end
        end
      end
      if box != 0
        tl_box(x + 14, yy, box - 1, PU_YELLOW)
        a = p + 4
        l = imax(q - a, 0)
        s = slice o a l
        c = ink
        if box == 2
          c = mix(ink, pu_tint(PU_YELLOW), 90)
        end
        ww = dtf(F_SMALL, x + 42, yy, s, fit(w - 54, c))
        if box == 2
          rrect(x + 42, yy + 10, ww, 1, pk(0, c, 256))
        end
        if row < 7
          tl_hit(1 + row, x + 8, yy - 4, w - 16, 26)
        end
      else
        l = q - p
        s = slice o p l
        dtf(F_SMALL, x + 14, yy, s, fit(w - 26, ink))
      end
      row += 1
    end
    p = q + 1
  end
endfn
; the box of row r of the note: what is written at its place in the file
fn tl_tick r:i64
  ino = tle(46)
  if ino == 0
    ret
  end
  ; while Notes is open it holds the text itself, and what is written behind its back would be lost: then it is ticked there
  if wm_find(A_NOTE) != 0
    launch(A_NOTE)
    ret
  end
  o = static TLO
  n = tle(48)
  t = static FTMP
  m = vfs_name(ino, t)
  e = m
  for i 1 m
    if t[i] == 46
      e = i
    end
  end
  p = 0
  row = 0
  while p < n
    q = p
    while q < n
      if o[q] == 10
        break
      end
      q += 1
    end
    skip = 0
    if q == p
      skip = 1
    end
    if p == 0
      if q >= e
        skip = 1
        for i 0 e
          if o[i] != t[i]
            skip = 0
          end
        end
      end
    end
    if skip == 0
      if row == r
        c = 120
        if o[p + 1] == 120
          c = 32
        end
        o[p + 1] = c
        at = p + 1
        s = slice o at 1
        z = afs_write(ino, at, s, 1)
        tln_set(9, 0)
        ret
      end
      row += 1
    end
    p = q + 1
  end
endfn
fn tl_rem size:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  n = tle(42)
  tl_tinted(x, y, w, h, PU_AMBER)
  if size == TL_S
    tl_ring(x + w / 2, y + h / 2, w * 3 / 10, 0, PU_AMBER, 52)
    if n != 0
      rrect(x + w - 27, y + 6, 20, 20, pk(10, th_acc(), 256))
      b = static NB2
      m = uw_utoa(b, 0, imin(n, 99))
      s = slice b 0 m
      dsc(F_TINY, x + w - 27, y + 8, s, fit(20, 0xffffff))
    end
    ret
  end
  tl_k(F_BTN, x + 14, y + 12, AT_TL_K1 + TK_REM - 1, fit(w - 26, ink))
  if n == 0
    tl_k(F_SMALL, x + 14, y + 44, AT_TL_DONE, fit(w - 24, ink))
    ret
  end
  r = static TLRB
  t = static TLY
  most = imin((h - 50) / 27, 7)
  upto = imin(imin(n, 8), most)
  for i 0 upto
    yy = y + 42 + i * 27
    tl_box(x + 14, yy, 0, PU_AMBER)
    o = i * 64
    m = r.u64[i * 3 + 2]
    s = slice t o m
    dtf(F_SMALL, x + 42, yy, s, fit(w - 54, ink))
    tl_hit(1 + i, x + 8, yy - 4, w - 16, 26)
  end
endfn
; reminder i is done. One that comes round again moves to its next day, which its app knows how to do: then it opens
fn tl_done i:i64
  r = static TLRB
  id = wm_find(TA_REM)
  if id + r.u64[i * 3 + 1] != 0
    launch(TA_REM)
    ret
  end
  b = static ATB
  n = atext(AT_DUE_RPATH)
  s = slice b 0 n
  ino = afs_resolve(1, s)
  if ino == 0
    ret
  end
  b[0] = 49
  s = slice b 0 1
  z = afs_write(ino, r.u64[i * 3], s, 1)
  tle_set(44, 0)
  tln_set(9, 0)
endfn

; ---------------------------------------------------------------- the clock
fn tl_hand cx:i64 cy:i64 a:i64 r:i64 r0:i64 wc:i64
  sx = fx_sin(a)
  sy = fx_sin(a + 256)
  p = ((cx * 16 - r0 * sx / 256) << 16) | (cy * 16 + r0 * sy / 256)
  q = ((cx * 16 + r * sx / 256) << 16) | (cy * 16 - r * sy / 256)
  ic_seg(p, q, wc)
endfn
fn tl_face cx:i64 cy:i64 r:i64
  ink = th_ink()
  if ss_get(S_DARK) != 0
    rrect(cx - r, cy - r, 2 * r, 2 * r, pk(r, lc_tint(0x211f1d), 256))
  else
    rrect(cx - r, cy - r, 2 * r, 2 * r, pk(r, 0xffffff, 256))
  end
  for i 0 12
    w = r * 16 / 24
    r0 = r * 84 / 100
    if i % 3 == 0
      w = r * 16 / 15
      r0 = r * 80 / 100
    end
    if r < 40
      if i % 3 != 0
        w = 0
      end
    end
    if w != 0
      tl_hand(cx, cy, i * 1024 / 12, r * 90 / 100, 0 - r0, w << 32 | ink)
    end
  end
  m = tl_clock()
  if m == 0
    m = 582
  end
  m -= 1
  ; the seconds by the clock's own count, from when the minute was seen to turn
  s = tl_sec(m)
  tl_hand(cx, cy, (m % 720) * 1024 / 720, r * 48 / 100, r / 12, (r * 16 / 11) << 32 | ink)
  tl_hand(cx, cy, (m % 60) * 1024 / 60 + s * 17 / 60, r * 72 / 100, r / 12, (r * 16 / 15) << 32 | ink)
  if r >= 40
    if ss_get(S_REDUCE) == 0
      tl_hand(cx, cy, s * 1024 / 60, r * 78 / 100, r / 6, (r * 16 / 32) << 32 | th_acc())
    end
  end
  d = imax(r / 14, 2)
  rrect(cx - d, cy - d, 2 * d, 2 * d, pk(d, th_acc(), 256))
endfn
static TLS 16
fn tl_sec m:i64 -> i64
  t = static TLS
  now = mo_real()
  if t.u64[0] != m + 1
    t.u64[0] = m + 1
    t.u64[1] = now
  end
  ret clamp((now - t.u64[1]) / 1000, 0, 59)
endfn
fn tl_clk size:i64 x:i64 y:i64 w:i64 h:i64
  if ss_get(S_DARK) != 0
    c = lc_tint(0x3a3230)
    tl_card(x, y, w, h, mix(c, 0xffffff, 14), c)
  else
    ; its paper follows the look (apps/alive.p)
    c = pu_tint(PU_ROSE)
    tl_card(x, y, w, h, lc_tint(mix(c, 0xffffff, 60)), lc_tint(mix(c, pu_bar(PU_ROSE), 24)))
  end
  r = h * 41 / 100
  if size == TL_L
    r = 118
    tl_face(x + w / 2, y + 138, r)
  else
    if size == TL_W
      tl_face(x + h / 2, y + h / 2, r)
    else
      tl_face(x + w / 2, y + h / 2, r)
      ret
    end
  end
  n = clock_text()
  b = static CLK
  s = slice b 0 n
  day = cal_today()
  ty = y + h / 2 - 40
  tx = x + h + 4
  if size == TL_L
    ty = y + h - 62
    dt(F_H2, x + 20, ty, s, th_ink())
    tl_k(F_SMALL, x + w / 2 + 10, ty + 4, AT_DAY0 + cal_weekday(day), fit(w / 2 - 20, th_ink()))
    tx = x + w / 2 + 10
    ty -= 18
  else
    dt(F_H1, tx, ty, s, th_ink())
    tl_k(F_SMALL, tx, ty + 46, AT_DAY0 + cal_weekday(day), fit(w - h - 12, th_ink()))
    ty += 26
  end
  v = cal_to_ymd(day)
  a = dnum(F_SMALL, tx, ty + 42, v % 100, th_muted()) + 5
  tl_k(F_SMALL, tx + a, ty + 42, AT_MON1 + v / 100 % 100 - 1, fit(w - h, th_muted()))
endfn

; ---------------------------------------------------------------- the machine
; MiB as 2.1, KiB when k is 1
fn tl_gb f:i64 x:i64 y:i64 v:i64 col:i64 -> i64
  b = static NB2
  t = (v * 10 + 512) / 1024
  n = uw_utoa(b, 0, t / 10)
  if t < 1000
    b[n] = 46
    b[n + 1] = 48 + t % 10
    n += 2
  end
  s = slice b 0 n
  ret dt(f, x, y, s, col)
endfn
static TLH 480
fn tl_curve k:i64 x:i64 y:i64 w:i64 h:i64 col:i64
  v = static TLH
  for i 0 60
    v.u64[i] = sys_hist(k, i)
  end
  spark(x, y, w << 40 | h << 24 | col, v, 60 << 40 | 100)
endfn
fn tl_sys size:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  tl_tinted(x, y, w, h, PU_GREEN)
  ok = sys_get(SYS_OK)
  cpu = clamp(sys_get(SYS_LOAD), 0, 100)
  if size == TL_S
    if ok == 0
      app_tile(A_RES, x + (w - 44) / 2, y + (h - 44) / 2, 44)
      ret
    end
    tl_ring(x + w / 2, y + h / 2, w * 3 / 10, cpu, PU_GREEN, 0)
    ret
  end
  if ok == 0
    app_tile(A_RES, x + 16, y + 16, 44)
    tl_k(F_SMALL, x + 16, y + 74, AT_TL_NOFACT, fit(w - 28, mut))
    ret
  end
  k = AT_TL_WELL
  if cpu > 85
    k = AT_TL_BUSY
  end
  if sys_get(SYS_RAMUSED) * 10 > sys_get(SYS_RAM) * 9
    k = AT_TL_FULLRAM
  end
  tl_k(F_SMALL, x + 16, y + 14, k, fit(w - 28, ink))
  n = dnum(F_H1, x + 16, y + 34, cpu, ink)
  b = static NB2
  b[0] = 37
  s = slice b 0 1
  dt(F_BODY, x + 20 + n, y + 54, s, ink)
  a = tl_gb(F_SMALL, x + 16, y + 82, sys_get(SYS_RAMUSED), mut)
  a += dk(F_SMALL, x + 16 + a, y + 82, AT_TL_OF, mut)
  a += tl_gb(F_SMALL, x + 16 + a, y + 82, sys_get(SYS_RAM), mut)
  tl_k(F_SMALL, x + 16 + a, y + 82, AT_TL_GBUSE, fit(w - 24 - a, mut))
  if size == TL_L
    tl_k(F_SMALL, x + 16, y + 118, AT_TL_CPU, fit(w - 32, mut))
    tl_curve(0, x + 16, y + 140, w - 32, 70, pu_ink(PU_GREEN))
    tl_k(F_SMALL, x + 16, y + 224, AT_TL_MEM, fit(w - 32, mut))
    tl_curve(1, x + 16, y + 246, w - 32, 70, pu_ink(PU_BLUE))
    ret
  end
  tl_curve(0, x + 8, y + h - 50, w - 16, 42, pu_ink(PU_GREEN))
endfn
fn tl_disk size:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  tl_paper(x, y, w, h)
  all = sys_get(SYS_DISK)
  free = sys_get(SYS_DISKFREE)
  used = 0 - 1
  if all > 0
    used = clamp((all - free) * 100 / all, 0, 100)
  end
  p = PU_BLUE
  if used > 90
    p = PU_ROSE
  end
  if size == TL_S
    tl_ring(x + w / 2, y + h / 2, w * 3 / 10, used, p, 50)
    ret
  end
  if used < 0
    app_tile(A_DISK, x + 16, y + 16, 44)
    tl_k(F_SMALL, x + 16, y + 74, AT_TL_NODISK, fit(w - 28, mut))
    ret
  end
  if size == TL_M
    tl_ring(x + w / 2, y + 62, 40, used, p, 50)
    b = 0
    tl_gbfree(x + 14, y + 122, w - 28, free)
    ret
  end
  r = 48
  cy = y + h / 2
  cx = x + 76
  if size == TL_L
    r = 90
    cx = x + w / 2
    cy = y + 124
  end
  tl_ring(cx, cy, r, used, p, 0)
  if size == TL_L
    tl_gbfree(x + 20, y + 240, w - 40, free)
    tl_k(F_SMALL, x + 20, y + 268, AT_TL_K1 + TK_DISK - 1, fit(w - 40, mut))
    ret
  end
  tl_k(F_BTN, x + 146, y + 48, AT_TL_K1 + TK_DISK - 1, fit(w - 156, ink))
  tl_gbfree(x + 146, y + 74, w - 156, free)
endfn
; "12.4 GB free", or "31 MB free" on a small drive; free in KiB
fn tl_gbfree x:i64 y:i64 w:i64 free:i64
  if free < 1048576
    n = dnum(F_SMALL, x, y, free / 1024, th_ink())
    tl_k(F_SMALL, x + n, y, AT_TL_MBFREE, fit(w - n, th_ink()))
    ret
  end
  n = tl_gb(F_SMALL, x, y, free / 1024, th_ink())
  tl_k(F_SMALL, x + n, y, AT_TL_GBFREE, fit(w - n, th_ink()))
endfn
; the snapshot of the home folder: when it was taken (year month day hour minute second)
fn tl_snap size:i64 x:i64 y:i64 w:i64 h:i64
  at = sys_get(SYS_SNAPAT)
  tl_tinted(x, y, w, h, PU_TEAL)
  s = 44
  if size != TL_S
    s = 52
  end
  px = x + (w - s) / 2
  py = y + (h - s) / 2
  if size != TL_S
    px = x + 16
    py = y + 16
  end
  app_tile(TA_BAK, px, py, s)
  if at != 0
    rrect(px + s - 14, py - 4, 20, 20, pk(10, pu_ink(PU_GREEN), 256))
    c = 0xffffff
    if ss_get(S_DARK) != 0
      c = 0x10251a
    end
    ic(52, px + s - 12, py - 2, 16, c)
  end
  if size == TL_S
    ret
  end
  yy = y + h - 66
  if at == 0
    tl_k(F_BTN, x + 16, yy, AT_TL_NOSNAP, fit(w - 28, th_ink()))
    tl_k(F_SMALL, x + 16, yy + 23, AT_TL_NOSNAP2, fit(w - 28, th_muted()))
    ret
  end
  tl_k(F_BTN, x + 16, yy, AT_TL_SNAP, fit(w - 28, th_ink()))
  d = cal_from_ymd(at / 1000000)
  n = 0
  if d == cal_today()
    n = dk(F_SMALL, x + 16, yy + 23, AT_TL_TODAY, th_muted())
  else
    n = dk(F_SMALL, x + 16, yy + 23, AT_DAY0 + cal_weekday(d), th_muted())
  end
  n += dtw_comma(F_SMALL, x + 16 + n, yy + 23, th_muted())
  hm = at / 100 % 10000
  n = tl_time(F_SMALL, x + 16 + n, yy + 23, hm / 100 * 60 + hm % 100, th_muted())
endfn
fn tl_batt size:i64 x:i64 y:i64 w:i64 h:i64
  v = sys_get(SYS_BATT)
  st = sys_get(SYS_BATST)
  tl_paper(x, y, w, h)
  has = 1
  if st & 16 == 0
    has = 0
  end
  if sys_get(SYS_OK) == 0
    has = 0
  end
  if v < 0
    has = 0
  end
  p = PU_GREEN
  g = 0
  if v < 20
    p = PU_ROSE
  end
  if st & 2 != 0
    g = 39
    p = PU_GREEN
  end
  if has == 0
    ; a computer without a battery runs from the wall
    v = 0 - 1
    g = 39
    p = PU_SLATE
  end
  if size == TL_S
    tl_ring(x + w / 2, y + h / 2, w * 3 / 10, v, p, g)
    ret
  end
  r = imin(h * 23 / 100, 80)
  tl_ring(x + 20 + r, y + 16 + r, r, v, p, g)
  yy = y + h - 48
  if has == 0
    tl_k(F_SMALL, x + 18, yy + 11, AT_TL_MAINS, fit(w - 28, th_ink()))
    ret
  end
  n = dnum(F_BTN, x + 18, yy, v, th_ink())
  tl_k(F_BTN, x + 18 + n, yy, AT_TL_PCT, fit(w - 28 - n, th_ink()))
  m = sys_get(SYS_BATMIN)
  if m > 0
    n = tl_span(x + 18, yy + 22, m)
    k = AT_TL_LEFT
    if g != 0
      k = AT_TL_TOFULL
    end
    tl_k(F_SMALL, x + 18 + n, yy + 22, k, fit(w - 24 - n, th_muted()))
  end
endfn
; 2 h 05
fn tl_span x:i64 y:i64 m:i64 -> i64
  n = 0
  if m >= 60
    n = dnum(F_SMALL, x, y, m / 60, th_muted())
    n += dk(F_SMALL, x + n, y, AT_TL_HOUR, th_muted()) + 4
  end
  if m % 60 != 0
    n += dnum(F_SMALL, x + n, y, m % 60, th_muted())
    n += dk(F_SMALL, x + n, y, AT_TL_MIN, th_muted())
  end
  ret n
endfn
; the switches of the search (dsw_get in find.p): the first four in two rows, all of them when it is large
fn tl_sw size:i64 x:i64 y:i64 w:i64 h:i64
  tl_paper(x, y, w, h)
  if size == TL_S
    ic(48, x + w / 2 - 16, y + h / 2 - 16, 32, pu_ink(PU_BLUE))
    ret
  end
  if size == TL_M
    s = 56
    gx = (w - 2 * s) / 3
    gy = (h - 2 * s) / 3
    for i 0 4
      k = i
      if i == 3
        k = 6
      end
      on = ss_get(dsw_get(k, 2))
      px = x + gx + i % 2 * (s + gx)
      py = y + gy + i / 2 * (s + gy)
      tl_knob(k, px, py, s, on)
      tl_hit(1 + k, px, py, s, s)
    end
    ret
  end
  rows = imin((h - 16) / 44, DSW_N)
  for i 0 rows
    yy = y + 10 + i * 44
    ic(dsw_get(i, 4), x + 16, yy + 10, 22, pu_ink(PU_BLUE))
    tl_k(F_BODY, x + 50, yy + 9, dsw_get(i, 0), fit(w - 120, th_ink()))
    ds_switch(x + w - 62, yy + 8, ss_get(dsw_get(i, 2)))
    tl_hit(1 + i, x + 8, yy, w - 16, 42)
  end
endfn
fn tl_knob k:i64 x:i64 y:i64 s:i64 on:i64
  c = th_ink()
  if on != 0
    rrect(x, y, s, s, pk(16, th_acc(), 256))
    c = 0xffffff
  else
    rrect(x, y, s, s, pk(16, th_ink(), 20))
  end
  ic(dsw_get(k, 4), x + s / 2 - 12, y + s / 2 - 12, 24, c)
endfn

; ---------------------------------------------------------------- one tile
; what in the size it has, number i (UX_TL), at x y and w wide. How high it is follows from its size
fn tl_high size:i64 w:i64 -> i64
  if size == TL_W
    ret (w - 12) / 2
  end
  ret w
endfn
fn tl_tile what:i64 size:i64 i:i64 x:i64 y:i64 w:i64
  k = 0
  if what == TK_CAL
    k = PK_OWN
  end
  if what == TK_REM
    k = PK_OWN
  end
  if what == TK_NOTE
    k = PK_OWN
  end
  if what == TK_PHO
    k = PK_FILE
  end
  if what == TK_SNAP
    k = PK_FILE
  end
  if what == TK_HIVE
    k = PK_WEB
  end
  if k != 0
    k = pm_kind(k)
  end
  was = pm_cover(k)
  tl_paint(what, size, i, x, y, w)
  was = pm_cover(was)
endfn
fn tl_paint what:i64 size:i64 i:i64 x:i64 y:i64 w:i64
  tl_look()
  h = tl_high(size, w)
  tln_set(10, i)
  if tln(11) == 0
    tl_hit(0, x, y, w, h)
  end
  if what >= TK_APP
    a = what - TK_APP
    tl_paper(x, y, w, h)
    s = 44
    if size != TL_S
      s = 80
    end
    d = 0
    if size != TL_S
      d = 12
    end
    app_tile(a, x + (w - s) / 2, y + (h - s) / 2 - d, s)
    if d != 0
      utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + h - 30, app_short(a), th_ink())
    end
  end
  if what == TK_CAL
    tl_cal(size, x, y, w, h)
  end
  if what == TK_MUS
    tl_mus(size, x, y, w, h)
  end
  if what == TK_PHO
    tl_pho(size, x, y, w, h)
  end
  if what == TK_HIVE
    tl_hive(size, x, y, w, h)
  end
  if what == TK_NOTE
    tl_notes(size, x, y, w, h)
  end
  if what == TK_REM
    tl_rem(size, x, y, w, h)
  end
  if what == TK_CLK
    tl_clk(size, x, y, w, h)
  end
  if what == TK_SYS
    tl_sys(size, x, y, w, h)
  end
  if what == TK_DISK
    tl_disk(size, x, y, w, h)
  end
  if what == TK_SNAP
    tl_snap(size, x, y, w, h)
  end
  if what == TK_BATT
    tl_batt(size, x, y, w, h)
  end
  if what == TK_SW
    tl_sw(size, x, y, w, h)
  end
  ; a small tile has no words of its own: its name shows when it is pointed at
  if size == TL_S
    if i >= 0
      if what <= TK_N
        ux_hint(x, y, w, h, 512 + AT_TL_K1 + what - 1)
      end
    end
  end
endfn
; part p of a tile that shows what was pressed
fn tl_press what:i64 p:i64
  if what == TK_MUS
    id = tl_player()
    if p != 0
      if id != 0
        c = 32
        if p == 2
          c = 112
        end
        if p == 3
          c = 110
        end
        apps_key(id, c, 0)
        ret
      end
    end
  end
  if p != 0
    if what == TK_NOTE
      tl_tick(p - 1)
      ret
    end
    if what == TK_REM
      tl_done(p - 1)
      ret
    end
    if what == TK_SW
      dsw_flip(p - 1)
      ret
    end
  end
  if what == TK_PHO
    if tle(50) != 0
      dr_open_file(tle(49))
      ret
    end
  end
  if what == TK_NOTE
    if tle(46) != 0
      gset(G_START, 0)
      app_open_file(A_NOTE, tle(46))
      ret
    end
  end
  a = tl_app(what)
  if what == TK_BATT
    settings_open(SP_POWER)
    gset(G_START, 0)
    ret
  end
  if app_has(a) != 0
    launch(a)
  end
endfn

; ---------------------------------------------------------------- the grids
; Start's: the left edge of column 0 and the upper edge of row 0 are x + tl_left and y + 60
fn tl_left -> i64
  ret (st_wide() - TL_COLS * st_cell() - (TL_COLS - 1) * 12) / 2
endfn
; the desktop's: k 0 how many columns, 1 how many rows. Below 1100 wide there is room for four at most
fn td_grid k:i64 -> i64
  if k == 0
    ret clamp((gget(G_W) - 120) / 88, 4, 40)
  end
  ret clamp((gget(G_H) - toph() - taskband() - 40) / 88, 2, 40)
endfn
const TD_C 76
; where tile i is drawn: k 0 x, 1 y, 2 w
fn tl_at i:i64 k:i64 -> i64
  s = tl(i, 2)
  c = TD_C
  if tl(i, 0) == 1
    c = st_cell()
    if k == 0
      ret (gget(G_W) - st_wide()) / 2 + tl_left() + tl(i, 3) * (c + 12)
    end
    if k == 1
      top = dock_y() - st_body()
      ret top + 60 + tl(i, 4) * (c + 12)
    end
  else
    if k == 0
      ret gget(G_W) - 60 - (tl(i, 3) + tl_cw(s)) * 88 + 12
    end
    if k == 1
      ret tl_top() + 24 + tl(i, 4) * 88
    end
  end
  n = tl_cw(s)
  ret n * c + (n - 1) * 12
endfn
; tile i where it stands, or in the hand; while they are changed it can only be taken, sized or removed
fn tl_one i:i64
  x = tl_at(i, 0)
  y = tl_at(i, 1)
  w = tl_at(i, 2)
  s = tl(i, 2)
  h = tl_high(s, w)
  e = tl_edit()
  if e != tl(i, 0)
    tl_tile(tl(i, 1), s, i, x, y, w)
    ret
  end
  held = 0
  if tln(4) == i + 1
    if tln(8) != 0
      held = 1
      x = gget(G_MX) - tln(5)
      y = gget(G_MY) - tln(6)
      raise(x, y, w, h, 16, 5)
    end
  end
  tl_tile(tl(i, 1), s, 0 - 1, x, y, w)
  ux_hit(UX_TL + i * 8, x, y, w, h)
  if tln(3) == i + 1
    tl_ringbox(x, y, w, h)
  end
  if held != 0
    ret
  end
  ; the way out, at its corner
  rrect(x + w - 26, y + 6, 20, 20, pk(10, 0x240a10, 256))
  ic(54, x + w - 22, y + 10, 12, 0xffffff)
  ux_hit(UX_TLX + i, x + w - 32, y, 32, 32)
  if tln(3) == i + 1
    rrect(x + w - 18, y + h - 18, 26, 26, pk(13, th_acc(), 256))
    ic_at(x + w - 15, y + h - 15, 20, 0xffffff)
    ic_l(7, 7, 16, 16)
    ic_l(16, 16, 16, 9)
    ic_l(16, 16, 9, 16)
    ux_hit(UX_TLGRIP, x + w - 21, y + h - 21, 32, 32)
  end
endfn
; the chosen tile: a line in the accent around it
fn tl_ringbox x:i64 y:i64 w:i64 h:i64
  c = th_acc()
  wc = 32 << 32 | c
  a = (x - 3) * 16
  b = (y - 3) * 16
  d = (x + w + 3) * 16
  e = (y + h + 3) * 16
  r = 17 * 16
  rrect(x + 14, y - 4, w - 28, 2, pk(0, c, 256))
  rrect(x + 14, y + h + 2, w - 28, 2, pk(0, c, 256))
  rrect(x - 4, y + 14, 2, h - 28, pk(0, c, 256))
  rrect(x + w + 2, y + 14, 2, h - 28, pk(0, c, 256))
  for q 0 4
    cx = d - r
    cy = b + r
    if q == 1
      cy = e - r
    end
    if q == 2
      cx = a + r
      cy = e - r
    end
    if q == 3
      cx = a + r
    end
    px = cx + r * fx_sin(q * 256) / 4096
    py = cy - r * fx_sin(q * 256 + 256) / 4096
    for i 1 7
      t = q * 256 + i * 256 / 6
      nx = cx + r * fx_sin(t) / 4096
      ny = cy - r * fx_sin(t + 256) / 4096
      ic_seg((px << 16) | py, (nx << 16) | ny, wc)
      px = nx
      py = ny
    end
  end
endfn
; an empty cell while the tiles are changed: its corners
fn tl_hole x:i64 y:i64 s:i64
  c = th_ink()
  rrect(x, y, s, s, pk(16, c, 9))
endfn

; the four sizes, beside each other from x; the chosen tile's is marked. Those that do not fit anywhere are left out by tl_move
fn tl_sizesw -> i64
  w = 6
  for k 0 4
    w += dkw(F_SMALL, AT_TL_S0 + k) + 24
  end
  ret w
endfn
fn tl_sizes x:i64 y:i64 -> i64
  i = tln(3) - 1
  if i < 0
    ret 0
  end
  w = tl_sizesw() - 6
  track(x, y, w + 6, 36, 9)
  cx = x + 3
  for k 0 4
    cw = dkw(F_SMALL, AT_TL_S0 + k) + 24
    if tl(i, 2) == k
      pill(cx, y + 3, cw, 30, 7)
    end
    dkc(F_SMALL, cx, cw, y + 9, AT_TL_S0 + k, th_ink())
    ux_hit(UX_TLSZ + k, cx, y, cw, 36)
    cx += cw
  end
  ret w + 6
endfn

; Start's tiles, and while they are changed what there is to change them with
fn tl_start x:i64 y:i64 w:i64 h:i64
  tl_look()
  e = tl_edit()
  if e == 1
    c = st_cell()
    for i 0 40
      tl_hole(x + tl_left() + i % 10 * (c + 12), y + 60 + i / 10 * (c + 12), c)
    end
    a = tl_sizes(x + 24, y + 14)
    if a == 0
      dk(F_BODY, x + 24, y + 21, AT_TL_HOW, th_muted())
    end
    bw = dkw(F_BTN, AT_TL_DONEB) + 40
    rrect(x + w - 24 - bw, y + 14, bw, 36, pk(8, th_acc(), 256))
    dkc(F_BTN, x + w - 24 - bw, bw, y + 22, AT_TL_DONEB, 0xffffff)
    ux_hit(UX_TLDONE, x + w - 24 - bw, y + 14, bw, 36)
  end
  held = 0
  for i 0 tln(0)
    if tl(i, 0) == 1
      fits = 1
      if e == 0
        ; a low sheet shows the rows it has room for
        if tl_at(i, 1) + tl_high(tl(i, 2), tl_at(i, 2)) > y + h - 54
          fits = 0
        end
      end
      if tln(4) == i + 1
        held = i + 1
      else
        if fits != 0
          tl_one(i)
        end
      end
    end
  end
  if e == 1
    tl_chips(x, y + h - 50, w)
  end
  if held != 0
    tl_one(held - 1)
  end
endfn

; ---------------------------------------------------------------- what can be added
; the k-th tile that can be added where they are being changed and whose name has what is typed in it, or 0. First those that show
; something, then the apps
fn tl_offer k:i64 -> i64
  e = tl_edit()
  z = static DRZN
  o = static DRZ
  upto = TK_N + z.u64[0]
  for v 0 upto
    what = v + 1
    if v >= TK_N
      a = o.u64[v - TK_N]
      what = TK_APP + a
      if tl_of(a) != 0
        what = 0
      end
    end
    if what != 0
      for i 0 tln(0)
        if tl(i, 0) == e
          if tl(i, 1) == what
            what = 0
            break
          end
        end
      end
    end
    if what != 0
      if gget(G_QLEN) != 0
        if tl_named(what) == 0
          what = 0
        end
      end
    end
    if what != 0
      if k == 0
        ret what
      end
      k -= 1
    end
  end
  ret 0
endfn
fn tl_named what:i64 -> i64
  if what <= TK_N
    ret ds_key_has(AT_TL_K1 + what - 1)
  end
  t = static TXT
  n = text(app_short(what - TK_APP))
  s = slice t 0 n
  ret dr_has(s)
endfn
; its name in what is left of w at x; its width
fn tl_name f:i64 x:i64 y:i64 what:i64 wc:i64 -> i64
  if what <= TK_N
    b = static ATB
    n = atext(AT_TL_K1 + what - 1)
    s = slice b 0 n
    ret dtfk(f, x, y, s, wc)
  end
  t = static TXT
  n = text(app_short(what - TK_APP))
  s = slice t 0 n
  ret dtfk(f, x, y, s, wc)
endfn
fn tl_namew what:i64 -> i64
  if what <= TK_N
    ret dkw(F_SMALL, AT_TL_K1 + what - 1)
  end
  ret utw(F_SMALL, app_short(what - TK_APP))
endfn
fn tl_tray_n -> i64
  if tl_edit() == 2
    ret 5
  end
  ret 4
endfn
fn tl_arrows x:i64 y:i64 more:i64
  ic(85, x + 6, y + 8, 20, th_ink())
  ic(86, x + 42, y + 8, 20, th_ink())
  if tln(7) > 0
    ux_hit(UX_TLPREV, x, y, 34, 36)
  end
  if more != 0
    ux_hit(UX_TLNEXT, x + 36, y, 34, 36)
  end
endfn
fn tl_chips x:i64 y:i64 w:i64
  cx = x + 24 + dk(F_SMALL, x + 24, y + 9, AT_TL_ADD, th_muted()) + 12
  rx = x + w - 24 - 72
  p = tln(7) * 4
  for i 0 4
    what = tl_offer(p + i)
    if what == 0
      break
    end
    cw = imin(tl_namew(what), 130) + 52
    if cx + cw > rx
      break
    end
    edged(cx, y, cw, 36, 18)
    app_tile(tl_app(what), cx + 10, y + 6, 24)
    z = tl_name(F_SMALL, cx + 42, y + 9, what, fit(cw - 50, th_ink()))
    ux_hit(UX_TLADD + i, cx, y, cw, 36)
    cx += cw + 8
  end
  tl_arrows(rx, y, tl_offer(p + 4))
endfn
; while the desktop's tiles are changed Start is only this: the tiles there are, as they look
fn tl_tray x:i64 y:i64 w:i64
  n = dk(F_ROWT, x + 24, y + 16, AT_TL_ADD, th_ink())
  dk(F_SMALL, x + 36 + n, y + 22, AT_TL_ADD2, th_muted())
  bw = dkw(F_BTN, AT_TL_DONEB) + 40
  rx = x + w - 24 - bw
  rrect(rx, y + 14, bw, 36, pk(8, th_acc(), 256))
  dkc(F_BTN, rx, bw, y + 22, AT_TL_DONEB, 0xffffff)
  ux_hit(UX_TLDONE, rx, y + 14, bw, 36)
  p = tln(7) * 5
  tl_arrows(rx - 84, y + 14, tl_offer(p + 5))
  s = imin((w - 48 - 48) / 5, 152)
  for i 0 5
    what = tl_offer(p + i)
    if what == 0
      if i == 0
        dk(F_BODY, x + 24, y + 120, AT_TL_NOMORE, th_muted())
      end
      break
    end
    cx = x + 24 + i * ((w - 48 - s) / 4)
    tl_tile(what, TL_M, 0 - 1, cx, y + 62, s)
    ux_hit(UX_TLADD + i, cx, y + 62, s, s)
    nw = imin(tl_namew(what), s)
    z = tl_name(F_SMALL, cx + (s - nw) / 2, y + 70 + s, what, fit(s, th_ink()))
  end
endfn
fn tl_tray_add i:i64
  what = tl_offer(tln(7) * tl_tray_n() + i)
  if what == 0
    ret
  end
  if tl_add(tl_edit(), what) != 0
    gset(G_QLEN, 0)
    if tl_offer(tln(7) * tl_tray_n()) == 0
      tln_set(7, 0)
    end
  end
endfn
; begin and end: 0 done, 1 Start's tiles, 2 the desktop's
fn tl_edit_set e:i64
  tln_set(2, e)
  tln_set(3, 0)
  tln_set(4, 0)
  tln_set(7, 0)
  gset(G_QLEN, 0)
  if e != 0
    gset(G_DVIEW, 0)
    if gget(G_START) == 0
      gset(G_START, 1)
      gset(G_DSTALE, 1)
    end
    dr_sort()
  end
endfn

; ---------------------------------------------------------------- the desktop's, between the background and the windows
; 1 when a window that hides everything under it covers the box: then the tile rests
fn tl_covered x:i64 y:i64 w:i64 h:i64 -> i64
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if win_alpha(i) >= 255
        if win_here(i) != 0
          if mo_px(mo.win_x + i) <= x
            if mo_px(mo.win_y + i) <= y
              if mo_px(mo.win_x + i) + mo_px(mo.win_w + i) >= x + w
                if mo_px(mo.win_y + i) + mo_px(mo.win_h + i) >= y + h
                  ret 1
                end
              end
            end
          end
        end
      end
    end
  end
  ret 0
endfn
fn tl_desk
  tl_look()
  if ss_get(S_NOTILES) != 0
    if tl_edit() != 2
      ret
    end
  end
  e = tl_edit()
  cols = td_grid(0)
  rows = td_grid(1)
  if e == 2
    right = gget(G_W) - 60
    upto = cols * rows
    for i 0 upto
      tl_hole(right - (i % cols + 1) * 88 + 12, tl_top() + 24 + i / cols * 88, TD_C)
    end
  end
  held = 0
  mark = ux_mark()
  for i 0 tln(0)
    if tl(i, 0) == 2
      s = tl(i, 2)
      ok = 1
      ; what does not fit on this screen waits for a larger one
      if tl(i, 3) + tl_cw(s) > cols
        ok = 0
      end
      if tl(i, 4) + tl_ch(s) > rows
        ok = 0
      end
      if tln(4) == i + 1
        held = i + 1
        ok = 0
      end
      if ok != 0
        w = tl_at(i, 2)
        if tl_covered(tl_at(i, 0), tl_at(i, 1), w, tl_high(s, w)) == 0
          tl_one(i)
        end
      end
    end
  end
  ; what lies under a window takes no press
  if e != 2
    if wm_hit(gget(G_MX), gget(G_MY)) >> 8 != 0
      ux_forget(mark)
    end
  end
  if e == 2
    i = tln(3) - 1
    if i >= 0
      if tln(8) == 0
        x = tl_at(i, 0)
        y = tl_at(i, 1) - 52
        if y < toph() + 4
          y = tl_at(i, 1) + tl_high(tl(i, 2), tl_at(i, 2)) + 12
        end
        w = tl_sizesw() + 8
        x = imin(x, gget(G_W) - 24 - w)
        desk_panel(x, y, w, 44, 250)
        ux_hit(UX_BLOCK, x, y, w, 44)
        a = tl_sizes(x + 4, y + 4)
      end
    end
  end
  if held != 0
    tl_one(held - 1)
  end
endfn

; ---------------------------------------------------------------- presses
; the button went down on control key: a tile that is being changed is taken in the hand. 1 when it was one
fn tl_down key:i64 x:i64 y:i64 -> i64
  if tl_edit() == 0
    ret 0
  end
  tln_set(8, 0)
  if key == UX_TLGRIP
    i = tln(3) - 1
    if i >= 0
      tln_set(12, i + 1)
      ret 1
    end
  end
  a = key - UX_TL
  if a < 0
    ret 0
  end
  if a >= TL_MAX * 8
    ret 0
  end
  i = a / 8
  if i >= tln(0)
    ret 0
  end
  tln_set(3, i + 1)
  tln_set(4, i + 1)
  tln_set(5, x - tl_at(i, 0))
  tln_set(6, y - tl_at(i, 1))
  ret 1
endfn
; the pointer moved with the button down; 1 when a tile goes with it
fn tl_drag x:i64 y:i64 -> i64
  if tln(12) != 0
    i = tln(12) - 1
    ; the size whose corner is nearest to the pointer
    c = TD_C
    if tl(i, 0) == 1
      c = st_cell()
    end
    dw = (x - tl_at(i, 0) + (c + 12) / 2) / (c + 12)
    dh = (y - tl_at(i, 1) + (c + 12) / 2) / (c + 12)
    s = TL_S
    if dw >= 2
      s = TL_M
      if dw >= 3
        s = TL_W
        if dh >= 3
          s = TL_L
        end
      end
    end
    if s != tl(i, 2)
      z = tl_size(i, s)
    end
    ret 1
  end
  if tln(4) == 0
    ret 0
  end
  if tln(8) == 0
    dx = iabs(x - gget(G_PX))
    dy = iabs(y - gget(G_PY))
    if dx + dy < 8
      ret 1
    end
    tln_set(8, 1)
  end
  ret 1
endfn
; tile i in another size, its upper left corner where it is
fn tl_size i:i64 s:i64 -> i64
  col = tl(i, 3)
  if tl(i, 0) == 2
    ; the columns count from the right
    col = imax(col + tl_cw(tl(i, 2)) - tl_cw(s), 0)
  end
  ret tl_move(i, col, tl(i, 4), s)
endfn
; let go; 1 when it was a tile
fn tl_drop x:i64 y:i64 -> i64
  if tln(12) != 0
    tln_set(12, 0)
    ret 1
  end
  i = tln(4) - 1
  if i < 0
    ret 0
  end
  tln_set(4, 0)
  if tln(8) == 0
    ret 1
  end
  tln_set(8, 0)
  s = tl(i, 2)
  px = x - tln(5)
  py = y - tln(6)
  col = 0
  row = 0
  if tl(i, 0) == 1
    p = st_cell() + 12
    col = px - (gget(G_W) - st_wide()) / 2 - tl_left() + p / 2
    row = py - (dock_y() - st_body() + 60) + p / 2
    col = imax(col, 0) / p
    row = imax(row, 0) / p
  else
    p = 88
    col = gget(G_W) - 60 + 12 - px - tl_cw(s) * 88 + p / 2
    row = py - tl_top() - 24 + p / 2
    col = imax(col, 0) / p
    row = imax(row, 0) / p
  end
  z = tl_move(i, col, row, s)
  ret 1
endfn
; an arrow key moves the chosen tile, Delete removes it, 1 to 4 give it a size; 1 when it was one of these
fn tl_key c:i64 -> i64
  if tl_edit() == 0
    ret 0
  end
  if c == 27
    if gget(G_QLEN) != 0
      gset(G_QLEN, 0)
      ret 1
    end
    e = tl_edit()
    tl_edit_set(0)
    if e == 2
      gset(G_START, 0)
    end
    ret 1
  end
  i = tln(3) - 1
  if i < 0
    ret 0
  end
  if c == 127
    tl_remove(i)
    ret 1
  end
  if c >= 49
    if c <= 52
      z = tl_size(i, c - 49)
      ret 1
    end
  end
  dx = 0
  dy = 0
  if c == 200
    dx = 0 - 1
  end
  if c == 201
    dx = 1
  end
  if c == 202
    dy = 0 - 1
  end
  if c == 203
    dy = 1
  end
  if iabs(dx) + iabs(dy) == 0
    ret 0
  end
  if tl(i, 0) == 2
    dx = 0 - dx
  end
  z = tl_move(i, imax(tl(i, 3) + dx, 0), imax(tl(i, 4) + dy, 0), tl(i, 2))
  ret 1
endfn
; a press on control id at x y; 1 when it was one of these
fn tl_click id:i64 x:i64 y:i64 -> i64
  a = id - UX_TL
  if a >= 0
    if a < 416
      i = a / 8
      p = a % 8
      if i == TL_IPANE
        v = ds_at(gget(G_DSEL))
        tl_press(tl_of((v >> 8) & 0xffffff), p)
        ret 1
      end
      if i >= TL_ILOCK
        ret 1
      end
      if i >= tln(0)
        ret 1
      end
      if tl_edit() != 0
        tln_set(3, i + 1)
        ret 1
      end
      if tl(i, 0) == 2
        ; a window lies over it
        if wm_hit(x, y) >> 8 != 0
          ret 0
        end
        if gget(G_START) != 0
          ret 0
        end
      end
      tl_press(tl(i, 1), p)
      ret 1
    end
  end
  a = id - UX_TLX
  if a >= 0
    if a < tln(0)
      if tl_edit() != 0
        tl_remove(a)
      end
      ret 1
    end
  end
  a = id - UX_TLSZ
  if a >= 0
    if a < 4
      if tln(3) != 0
        z = tl_size(tln(3) - 1, a)
      end
      ret 1
    end
  end
  if id == UX_TLDONE
    e = tl_edit()
    tl_edit_set(0)
    if e == 2
      gset(G_START, 0)
    end
    ret 1
  end
  a = id - UX_TLADD
  if a >= 0
    if a < 5
      tl_tray_add(a)
      ret 1
    end
  end
  if id == UX_TLPREV
    tln_set(7, imax(tln(7) - 1, 0))
    ret 1
  end
  if id == UX_TLNEXT
    tln_set(7, tln(7) + 1)
    ret 1
  end
  ret 0
endfn

; where the desktop's tiles begin: under the top bar, and they travel there when it changes
fn tl_top -> i64
  ret ani(AK_ONE | 34, toph(), 260)
endfn
