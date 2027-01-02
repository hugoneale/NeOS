; pkg/backup: the Backup app. Every name here starts with bku_ or BKU_ (tools/genapps.py checks it). Compact P-Type.
; The app shows what the desktop says about the drives and its one job (shell/backupd.p, calls bkd_), and asks for what the
; user chose. It never sees a sector or a key. A drive is erased by two calls, bkd_arm when the question with the drive's maker
; and size is on the screen and bkd_make when the user pressed the button under it: the desktop refuses the second without the
; first, after three minutes, or when the drive was away in between.
; Cells of the window (as_get, as_set):
const BKU_DRV 0       ; the drive this window is about + 1, 0 none
const BKU_GEN 1       ; how often it had come: another number is another drive, or the same after it was away
const BKU_SCR 2       ; 0 what the drive is decides; 1 the password for a new drive, 2 the question before erasing, 3 the files of
                      ; a backup, 4 the question about files that differ, 5 what putting back came to
const BKU_FLD 3       ; the field that takes the keys: 1, 2
const BKU_L1 4
const BKU_L2 5
const BKU_MSG 6       ; the line that says how something ended (BKU_M1 on), 0 none
const BKU_FIN 7       ; jobs that had ended when this window last looked
const BKU_SEL 8
const BKU_TOP 9
const BKU_PAR 10      ; the folder shown: its entry + 1, 0 the top
const BKU_DEEP 11
const BKU_CNT 12      ; rows in BKU_ROWS
const BKU_BASE 13     ; the first of them is that row of the folder
const BKU_PEND 14     ; what the running job is for: 1 comparing before putting back, 2 putting back
const BKU_PSEL 15     ; what is put back: an entry + 1, 0 everything
const BKU_TRIED 16    ; the coming of the drive for which opening with the kept key was asked
const BKU_AGEN 17     ; what bkd_arm answered
const BKU_VIS 18
const BKU_MSGN 19     ; a number that goes with the line
const BKU_BAD 20      ; what is wrong with the typed password: 1 short, 2 not the same
const BKU_WHEN 21     ; the stamp of the backup that is shown
const BKU_ROWMAX 84
static BKU_P1 64
static BKU_P2 64
static BKU_ROWS 4032
static BKU_T 128
static BKU_NM 64
static BKU_STK 256    ; the folders above the one shown: entry + 1 each
static BKU_NAMES 1280  ; and the names of the folders down to the one shown, 40 bytes each: the length, then the name

fn bku_wipe win:i64
  a = static BKU_P1
  b = static BKU_P2
  for q 0 8
    a.u64[q] = 0
    b.u64[q] = 0
  end
  as_set(win, BKU_L1, 0)
  as_set(win, BKU_L2, 0)
  as_set(win, BKU_FLD, 1)
  as_set(win, BKU_BAD, 0)
endfn

fn bku_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  bku_wipe(win)
  as_set(win, BKU_FIN, bkd_get(4))
  bku_sync(win)
endfn

; ---------------------------------------------------------------- words and numbers
; bytes as "812 B", "3.4 MB", "29.8 GB" into BKU_T: the length
fn bku_size v:i64 -> i64
  b = static BKU_T
  u = 0
  f = 0
  while v >= 1024
    f = (v % 1024) * 10 / 1024
    v = v / 1024
    u += 1
  end
  n = uw_itoa(b, 0, v)
  if u > 0
    if v < 100
      b[n] = 46
      b[n + 1] = 48 + f
      n += 2
    end
  end
  b[n] = 32
  n += 1
  if u == 0
    b[n] = 66
    ret n + 1
  end
  c = 75
  if u == 2
    c = 77
  end
  if u == 3
    c = 71
  end
  if u >= 4
    c = 84
  end
  b[n] = c
  b[n + 1] = 66
  ret n + 2
endfn
fn bku_dsize f:i64 x:i64 y:i64 v:i64 col:i64 -> i64
  b = static BKU_T
  n = bku_size(v)
  s = slice b 0 n
  ret dt(f, x, y, s, col)
endfn
fn bku_two b:buf n:i64 v:i64 -> i64
  b[n] = 48 + v / 10 % 10
  b[n + 1] = 48 + v % 10
  ret n + 2
endfn
; a stamp (year, month, day, hour, minute, second as one decimal number) as "2026-12-31  09:11" into BKU_T: the length
fn bku_when v:i64 -> i64
  b = static BKU_T
  d = v / 1000000
  t = v % 1000000
  n = uw_itoa(b, 0, d / 10000)
  b[n] = 45
  n = bku_two(b, n + 1, d / 100 % 100)
  b[n] = 45
  n = bku_two(b, n + 1, d % 100)
  b[n] = 32
  b[n + 1] = 32
  n = bku_two(b, n + 2, t / 10000)
  b[n] = 58
  n = bku_two(b, n + 1, t / 100 % 100)
  ret n
endfn
fn bku_dwhen f:i64 x:i64 y:i64 v:i64 col:i64 -> i64
  b = static BKU_T
  n = bku_when(v)
  s = slice b 0 n
  ret dt(f, x, y, s, col)
endfn
fn bku_say x:i64 y:i64 v:i64 k:i64 col:i64 -> i64
  w = dnum(F_SMALL, x, y, v, col)
  ret w + dk(F_SMALL, x + w, y, k, col)
endfn
; what the drive calls itself and how large it is, "Kingston DataTraveler, 29.8 GB", from x on: the width
fn bku_dname win:i64 f:i64 x:i64 y:i64 col:i64 -> i64
  nm = static BKU_NM
  i = as_get(win, BKU_DRV) - 1
  o = slice nm 0 40
  n = bkd_dname(i, o)
  q = x
  if n > 0
    s = slice nm 0 n
    q += dt(f, q, y, s, col)
  else
    q += dk(f, q, y, AT_BKU_DRIVE, col)
  end
  q += dk(f, q, y, AT_BKU_COMMA, col) + 6
  q += bku_dsize(f, q, y, bkd_drive(i, 1) * 512, col)
  ret q - x
endfn
; the same, in the middle of [x, x + w): drawn once out of sight for its width
fn bku_dname_c win:i64 f:i64 x:i64 w:i64 y:i64
  tw = bku_dname(win, f, x, 0 - 200, 0)
  col = th_ink()
  tw = bku_dname(win, f, x + (w - tw) / 2, y, col)
endfn

; ---------------------------------------------------------------- what is so
fn bku_rows win:i64 base:i64
  r = static BKU_ROWS
  n = bkd_list(as_get(win, BKU_PAR), base, r)
  as_set(win, BKU_BASE, base)
  as_set(win, BKU_CNT, n)
endfn
fn bku_folder win:i64 par:i64
  as_set(win, BKU_PAR, par)
  as_set(win, BKU_SEL, 0)
  as_set(win, BKU_TOP, 0)
  bku_rows(win, 0)
endfn
; how many rows the folder has as far as is known
fn bku_count win:i64 -> i64
  ret as_get(win, BKU_BASE) + as_get(win, BKU_CNT)
endfn
; word k of row r of the folder (0 entry, 1 kind, 2 length of the name, 3 bytes), or 0 when it is not held
fn bku_row win:i64 r:i64 k:i64 -> i64
  t = static BKU_ROWS
  j = r - as_get(win, BKU_BASE)
  if j < 0
    ret 0
  end
  if j >= as_get(win, BKU_CNT)
    ret 0
  end
  b = j * 48
  if k == 0
    ret t.u32[b / 4]
  end
  if k == 1
    ret t[b + 4]
  end
  if k == 2
    ret t[b + 5]
  end
  ret t.u64[b / 8 + 1]
endfn

fn bku_none win:i64
  as_set(win, BKU_DRV, 0)
  as_set(win, BKU_SCR, 0)
  as_set(win, BKU_PEND, 0)
  bku_wipe(win)
endfn

; a job has ended: what that means here
fn bku_ended win:i64
  last = bkd_get(2)
  res = bkd_get(3)
  pend = as_get(win, BKU_PEND)
  as_set(win, BKU_PEND, 0)
  if last == 1
    ret
  end
  if res != 0
    as_set(win, BKU_MSG, res)
    if last == 6
      if res == 6
        as_set(win, BKU_MSG, 17)
      end
    end
    if as_get(win, BKU_SCR) > 3
      as_set(win, BKU_SCR, 3)
    end
    ret
  end
  as_set(win, BKU_MSG, 0)
  if last == 2
    as_set(win, BKU_MSG, 13)
  end
  if last == 4
    as_set(win, BKU_MSG, 11)
    k = bkd_get(13)
    if k > 0
      as_set(win, BKU_MSG, 12)
      as_set(win, BKU_MSGN, k)
    end
  end
  if last == 7
    as_set(win, BKU_MSG, 11)
  end
  if last == 5
    as_set(win, BKU_SCR, 3)
    as_set(win, BKU_DEEP, 0)
    bku_folder(win, 0)
  end
  if last == 6
    if pend == 1
      if bkd_get(18) > 0
        as_set(win, BKU_FLD, 1)
        as_set(win, BKU_SCR, 4)
      else
        bku_put(win, 1)
      end
    else
      as_set(win, BKU_SCR, 5)
    end
  end
endfn

; ask for a job, and say so when it cannot be had
fn bku_asked win:i64 r:i64
  if r == 0
    as_set(win, BKU_MSG, 0)
    ret
  end
  as_set(win, BKU_PEND, 0)
  if r == 1
    as_set(win, BKU_MSG, 15)
  end
  if r == 2
    as_set(win, BKU_MSG, 16)
  end
  if r == 3
    as_set(win, BKU_MSG, 3)
  end
  if r == 4
    as_set(win, BKU_MSG, 14)
  end
endfn

; put back what was chosen: mode 0 only compares, 1 leaves files that differ, 2 keeps both, 3 replaces
fn bku_put win:i64 mode:i64
  as_set(win, BKU_PEND, 2)
  if mode == 0
    as_set(win, BKU_PEND, 1)
  end
  as_set(win, BKU_SCR, 3)
  bku_asked(win, bkd_restore(as_get(win, BKU_PSEL), mode))
endfn

fn bku_sync win:i64
  drv = as_get(win, BKU_DRV)
  if drv != 0
    gone = 0
    if bkd_drive(drv - 1, 0) == 0
      gone = 1
    end
    if bkd_drive(drv - 1, 2) != as_get(win, BKU_GEN)
      gone = 1
    end
    if gone != 0
      bku_none(win)
      as_set(win, BKU_MSG, 14)
      drv = 0
    end
  end
  if drv == 0
    for i 0 8
      if drv == 0
        if bkd_drive(i, 0) != 0
          drv = i + 1
          as_set(win, BKU_DRV, drv)
          as_set(win, BKU_GEN, bkd_drive(i, 2))
          as_set(win, BKU_MSG, 0)
        end
      end
    end
  end
  fin = bkd_get(4)
  if fin != as_get(win, BKU_FIN)
    as_set(win, BKU_FIN, fin)
    bku_ended(win)
  end
  if drv == 0
    ret
  end
  if bkd_get(0) != 0
    ret
  end
  kind = bkd_drive(drv - 1, 0)
  if kind != 3
    if as_get(win, BKU_SCR) >= 3
      as_set(win, BKU_SCR, 0)
    end
  end
  if kind == 3
    if as_get(win, BKU_SCR) < 3
      as_set(win, BKU_SCR, 0)
    end
    if bkd_drive(drv - 1, 3) == 0
      ; a drive of this computer is opened with the key that is kept, once for each time it comes
      if as_get(win, BKU_SCR) != 0
        as_set(win, BKU_SCR, 0)
      end
      if as_get(win, BKU_TRIED) != as_get(win, BKU_GEN)
        as_set(win, BKU_TRIED, as_get(win, BKU_GEN))
        r = bkd_open(drv - 1)
      end
    end
  end
endfn

fn bku_tick win:i64
  bku_sync(win)
endfn

; ---------------------------------------------------------------- pictures
; a picture, what is so, what to do
fn bku_empty x:i64 y:i64 w:i64 h:i64 k:i64
  cy = y + h / 2 - 90
  app_tile(A_BACKUP, x + w / 2 - 36, cy - 16, 72)
  dkc(F_H2, x, w, cy + 72, AT_BKU_E0 + k * 2, th_ink())
  dkc(F_SMALL, x, w, cy + 116, AT_BKU_E0 + k * 2 + 1, th_muted())
endfn

fn bku_msg win:i64 x:i64 y:i64
  m = as_get(win, BKU_MSG)
  if m == 0
    ret
  end
  col = th_ink()
  q = x + dk(F_SMALL, x, y, AT_BKU_M1 + m - 1, col)
  if m == 12
    q += dnum(F_SMALL, q + 6, y, as_get(win, BKU_MSGN), col)
  end
endfn

; the job that runs
fn bku_draw_job win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  kind = bkd_get(1)
  cx = x + 60
  cw2 = w - 120
  cy = y + h / 2 - 90
  k = AT_BKU_J2 + kind - 2
  if kind == 7
    k = AT_BKU_J4
  end
  if kind == 6
    if as_get(win, BKU_PEND) == 1
      k = AT_BKU_J7
    end
  end
  tw = dk(F_H2, cx, cy, k, ink)
  tw = bku_dname(win, F_SMALL, cx, cy + 44, mut)
  tot = bkd_get(7)
  dn = bkd_get(6)
  pct = 0
  if tot > 0
    pct = dn * 100 / tot
  end
  if pct > 100
    pct = 100
  end
  bar(cx, cy + 80, cw2, pct, th_far())
  ft = bkd_get(9)
  if ft > 0
    q = cx + dnum(F_SMALL, cx, cy + 98, bkd_get(8), mut)
    q += dk(F_SMALL, q, cy + 98, AT_BKU_OF, mut) + 5
    q += bku_say(q, cy + 98, ft, AT_BKU_FILES, mut)
  end
  stop = 0
  if kind == 4
    stop = 1
  end
  if kind == 6
    stop = 1
  end
  if kind == 7
    stop = 1
  end
  if stop != 0
    btn(3, cx + cw2 - 110, cy + 130, 110, AT_BKU_STOP)
  end
endfn

; a drive that is no backup drive: what Backup would do with it
fn bku_draw_offer win:i64 x:i64 y:i64 w:i64 h:i64
  cy = y + h / 2 - 150
  mut = th_muted()
  app_tile(A_BACKUP, x + w / 2 - 36, cy - 16, 72)
  dkc(F_H2, x, w, cy + 72, AT_BKU_OFFER, th_ink())
  bku_dname_c(win, F_BODY, x, w, cy + 112)
  dkc(F_SMALL, x, w, cy + 156, AT_BKU_OFFER1, mut)
  dkc(F_SMALL, x, w, cy + 180, AT_BKU_OFFER2, mut)
  dkc(F_SMALL, x, w, cy + 204, AT_BKU_OFFER3, mut)
  hot_set(1)
  btn(1, x + w / 2 - 70, cy + 248, 140, AT_BKU_SETUP)
  bku_msg(win, x + 24, y + h - 40)
endfn

fn bku_dots n:i64 -> i64
  b = static BKU_T
  for q 0 n
    b[q] = 137
  end
  ret n
endfn

; the password for a new drive, twice
fn bku_draw_pw win:i64 x:i64 y:i64 w:i64 h:i64
  b = static BKU_T
  ink = th_ink()
  mut = th_muted()
  fw = 360
  fx = x + (w - fw) / 2
  cy = y + h / 2 - 170
  dkc(F_H2, x, w, cy, AT_BKU_PWT, ink)
  bku_dname_c(win, F_SMALL, x, w, cy + 42)
  f = as_get(win, BKU_FLD)
  dk(F_SMALL, fx, cy + 84, AT_BKU_PW1, mut)
  n = bku_dots(as_get(win, BKU_L1))
  s = slice b 0 n
  on = 0
  if f == 1
    on = 1
  end
  tfield(fx, cy + 106, fw, s, on)
  hit(20, fx, cy + 106, fw, 36)
  dk(F_SMALL, fx, cy + 156, AT_BKU_PW2, mut)
  n = bku_dots(as_get(win, BKU_L2))
  s = slice b 0 n
  on = 0
  if f == 2
    on = 1
  end
  tfield(fx, cy + 178, fw, s, on)
  hit(21, fx, cy + 178, fw, 36)
  bad = as_get(win, BKU_BAD)
  if bad != 0
    dk(F_SMALL, fx, cy + 224, AT_BKU_BAD1 + bad - 1, ink)
  end
  dkc(F_SMALL, x, w, cy + 256, AT_BKU_PWH1, mut)
  dkc(F_SMALL, x, w, cy + 280, AT_BKU_PWH2, mut)
  btn(2, fx + fw - 236, cy + 322, 110, AT_BKU_CANCEL)
  hot_set(1)
  btn(1, fx + fw - 118, cy + 322, 118, AT_BKU_NEXT)
endfn

; the question before a drive is erased: which drive, by its maker and size, and what is lost
fn bku_draw_ask win:i64 x:i64 y:i64 w:i64 h:i64
  cy = y + h / 2 - 140
  mut = th_muted()
  app_tile(A_BACKUP, x + w / 2 - 36, cy - 16, 72)
  dkc(F_H2, x, w, cy + 72, AT_BKU_ASK, th_ink())
  bku_dname_c(win, F_BODY, x, w, cy + 116)
  dkc(F_SMALL, x, w, cy + 160, AT_BKU_ASK1, mut)
  dkc(F_SMALL, x, w, cy + 184, AT_BKU_ASK2, mut)
  ; the keyboard starts on Cancel: Tab goes to the other button, Enter presses the one that is marked
  f = as_get(win, BKU_FLD)
  if f != 2
    hot_set(1)
  end
  btn(2, x + w / 2 - 170, cy + 232, 120, AT_BKU_CANCEL)
  if f == 2
    hot_set(1)
  end
  btn(6, x + w / 2 - 38, cy + 232, 208, AT_BKU_ERASE)
endfn

; a backup drive this computer has no key of
fn bku_draw_lock win:i64 x:i64 y:i64 w:i64 h:i64
  b = static BKU_T
  fw = 360
  fx = x + (w - fw) / 2
  cy = y + h / 2 - 150
  tile(21, x + w / 2 - 36, cy - 16, 72, PU_TEAL)
  dkc(F_H2, x, w, cy + 72, AT_BKU_LOCK, th_ink())
  bku_dname_c(win, F_SMALL, x, w, cy + 112)
  dkc(F_SMALL, x, w, cy + 140, AT_BKU_LOCK1, th_muted())
  n = bku_dots(as_get(win, BKU_L1))
  s = slice b 0 n
  tfield(fx, cy + 180, fw - 110, s, 1)
  hot_set(1)
  btn(7, fx + fw - 100, cy + 180, 100, AT_BKU_OPEN)
  bku_msg(win, fx, cy + 232)
endfn

; the open drive: how full it is, back up now, and its backups, the newest first
; where everything is (apps/frame.p): 1 the drive, the button with 2 by itself or not, 3 what there is to say, 4 the backups, 5 the keys
fn bku_tree
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 3)
  i = el_open(EK_COL, 6)
  el_pad(i, 6, 3, 4)
  el(i, EC_GROW, 1)
  i = fm_part(1, 180, 600, 48)
  el(i, EC_GROW, 1)
  i = fm_tools()
  hot_set(1)
  i = fm_tool(4, 150, AT_BKU_NOW)
  i = fm_part(2, 66, 400, 36)
  el(i, EC_GROW, 1)
  el_close()
  i = fm_part(3, 180, 600, 22)
  el(i, EC_GROW, 1)
  el_close()
  i = fm_part(4, 180, 600, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = el_open(EK_COL, 7)
  el_pad(i, 6, 3, 0)
  el(i, EC_GROW, 1)
  i = fm_part(5, 180, 600, 20)
  el(i, EC_GROW, 1)
  el_close()
  el_close()
endfn
fn bku_draw_main win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  bku_tree()
  fm_solve(A_BACKUP, x, y, w, h)
  fm_draw(A_BACKUP, win)
  i = fm_at(1)
  mx = fm_x(i)
  mw = fm_w(i)
  top = fm_y(i) + 2
  if mw == 0
    ret
  end
  icon(66, mx, top, 40, PU_TEAL)
  tw = bku_dname(win, F_BODY, mx + 54, top - 2, ink)
  free = bkd_get(11)
  size = bkd_get(12)
  q = mx + 54
  q += bku_dsize(F_SMALL, q, top + 24, free, mut)
  q += dk(F_SMALL, q, top + 24, AT_BKU_FREE, mut) + 5
  q += bku_dsize(F_SMALL, q, top + 24, size, mut)
  pct = 0
  if size > 0
    pct = (size - free) * 100 / size
  end
  ; how full it is, where there is room for it
  if mw > 560
    bar(mx + mw - 220, top + 16, 220, pct, th_far())
  end
  i = fm_at(2)
  if fm_w(i) != 0
    toggle(5, fm_x(i) + 8, fm_y(i) + 5, bkd_get(21))
    fm_word(F_SMALL, fm_x(i) + 66, fm_y(i) + 9, AT_BKU_AUTO, fit(fm_w(i) - 66, ink))
  end
  i = fm_at(3)
  bku_msg(win, fm_x(i), fm_y(i))
  i = fm_at(4)
  if fm_w(i) == 0
    ret
  end
  hy = fm_y(i)
  sep(x + 1, hy, w - 2)
  dk(F_SMALL, mx, hy + 8, AT_BKU_LIST, mut)
  sep(x + 1, hy + 35, w - 2)
  ly = hy + 36
  n = bkd_get(10)
  if n == 0
    dk(F_SMALL, mx, ly + 14, AT_BKU_NONE, mut)
    ret
  end
  fy = fm_y(i) + fm_h(i)
  vis = imax((fy - ly) / 40, 1)
  if vis > 8
    vis = 8
  end
  as_set(win, BKU_VIS, vis)
  sel = as_get(win, BKU_SEL)
  if sel >= n
    sel = n - 1
    as_set(win, BKU_SEL, sel)
  end
  tp = uw_scroll_to(as_get(win, BKU_TOP), sel, vis, n)
  as_set(win, BKU_TOP, tp)
  for i 0 vis
    r = tp + i
    if r < n
      j = n - 1 - r
      rw = ly + i * 40
      if r == sel
        rrect(x + 1, rw, w - 2, 40, pk(0, ink, 30))
      end
      hit(100 + i, mx - 8, rw, mw + 16, 40)
      icon(63, mx, rw + 8, 24, PU_TEAL)
      tw = bku_dwhen(F_BODY, mx + 36, rw + 9, bkd_snap(j, 1), ink)
      ; what there is no room for is not said
      if mw >= 360
        tw = bku_say(mx + 260, rw + 11, bkd_snap(j, 2), AT_BKU_FILES, mut)
      end
      if mw >= 490
        tw = bku_dsize(F_SMALL, mx + 400, rw + 11, bkd_snap(j, 3), mut)
      end
      if mw >= 660
        q = mx + 520
        q += bku_dsize(F_SMALL, q, rw + 11, bkd_snap(j, 4), mut)
        q += dk(F_SMALL, q, rw + 11, AT_BKU_ADDED, mut)
      end
    end
  end
  i = fm_at(5)
  if fm_w(i) != 0
    fm_word(F_SMALL, fm_x(i), fm_y(i), AT_BKU_HINT, fit(fm_w(i), mut))
  end
endfn

; the files of a backup
fn bku_draw_files win:i64 x:i64 y:i64 w:i64 h:i64
  t = static BKU_ROWS
  ink = th_ink()
  mut = th_muted()
  mx = x + 24
  mw = w - 48
  top = y + 12
  btn(8, mx, top, 80, AT_BKU_UP)
  right = mx + mw - 190
  btn(10, right, top, 190, AT_BKU_PUTALL)
  right -= 118
  hot_set(1)
  btn(9, right, top, 110, AT_BKU_PUT)
  cnt = bku_count(win)
  if cnt == 0
    ux_off(right, top, 110, 36, T_W_NOBACK)
  end
  field_box(mx + 88, top, right - mx - 96, 0)
  icon(63, mx + 96, top + 8, 20, PU_TEAL)
  q = mx + 124
  q += bku_dwhen(F_BODY, q, top + 8, as_get(win, BKU_WHEN), ink)
  nm = static BKU_NAMES
  deep = as_get(win, BKU_DEEP)
  from = imax(deep - 2, 0)
  for d from deep
    if q < right - 80
      q += dk(F_BODY, q, top + 8, AT_BKU_SLASH, mut) + 8
      n = nm.u64[d * 5]
      so = d * 40 + 8
      s = slice nm so n
      q += dtf(F_BODY, q, top + 8, s, fit(imax(right - 20 - q, 10), ink))
    end
  end
  hy = top + 48
  sep(x + 1, hy, w - 2)
  dk(F_SMALL, mx + 36, hy + 8, AT_FILES_NAME, mut)
  dkr(F_SMALL, mx + mw - 12, hy + 8, AT_FILES_SIZE, mut)
  sep(x + 1, hy + 35, w - 2)
  ly = hy + 36
  fy = y + h - 44
  vis = imax((fy - ly) / 40, 1)
  as_set(win, BKU_VIS, vis)
  sel = as_get(win, BKU_SEL)
  tp = uw_scroll_to(as_get(win, BKU_TOP), sel, vis, cnt)
  as_set(win, BKU_TOP, tp)
  if cnt == 0
    dk(F_BODY, mx + 36, ly + 12, AT_BKU_EMPTY, mut)
  end
  for i 0 vis
    r = tp + i
    if r < cnt
      rw = ly + i * 40
      if r == sel
        rrect(x + 1, rw, w - 2, 40, pk(0, ink, 30))
      end
      hit(100 + i, mx - 8, rw, mw + 16, 40)
      kd = bku_row(win, r, 1)
      if kd == 2
        icon(1, mx, rw + 8, 24, PU_AMBER)
      else
        icon(71, mx, rw + 8, 24, PU_SLATE)
      end
      n = bku_row(win, r, 2)
      j = r - as_get(win, BKU_BASE)
      if j >= 0
        if j < as_get(win, BKU_CNT)
          so = j * 48 + 16
          s = slice t so n
          tw = dtf(F_BODY, mx + 36, rw + 9, s, fit(mw - 200, ink))
        end
      end
      if kd == 1
        b = static BKU_T
        n = bku_size(bku_row(win, r, 3))
        s = slice b 0 n
        dsr(F_SMALL, mx + mw - 12, rw + 10, s, mut)
      end
    end
  end
  if as_get(win, BKU_MSG) != 0
    bku_msg(win, mx, y + h - 32)
  else
    dk(F_SMALL, mx, y + h - 32, AT_BKU_BHINT, mut)
  end
endfn

; files of the user's that are not as in the backup: what is to be done with them
fn bku_draw_q win:i64 x:i64 y:i64 w:i64 h:i64
  cy = y + h / 2 - 120
  mut = th_muted()
  app_tile(A_BACKUP, x + w / 2 - 36, cy - 16, 72)
  dkc(F_H2, x, w, cy + 72, AT_BKU_Q, th_ink())
  tw = dnum(F_SMALL, x, 0 - 200, bkd_get(18), mut) + dkw(F_SMALL, AT_BKU_Q1) + 6
  q = x + (w - tw) / 2
  q += dk(F_SMALL, q, cy + 116, AT_BKU_Q1, mut) + 6
  q += dnum(F_SMALL, q, cy + 116, bkd_get(18), mut)
  dkc(F_SMALL, x, w, cy + 140, AT_BKU_Q2, mut)
  bx = x + w / 2 - 200
  f = as_get(win, BKU_FLD)
  if f <= 1
    hot_set(1)
  end
  btn(11, bx, cy + 188, 124, AT_BKU_QBOTH)
  if f == 2
    hot_set(1)
  end
  btn(12, bx + 136, cy + 188, 134, AT_BKU_QREPL)
  if f == 3
    hot_set(1)
  end
  btn(13, bx + 282, cy + 188, 118, AT_BKU_QLEAVE)
endfn

; what putting back came to
fn bku_draw_res win:i64 x:i64 y:i64 w:i64 h:i64
  cy = y + h / 2 - 130
  ink = th_ink()
  lx = x + w / 2 - 150
  app_tile(A_BACKUP, x + w / 2 - 36, cy - 16, 72)
  dkc(F_H2, x, w, cy + 72, AT_BKU_RES, ink)
  ly = cy + 120
  for k 0 4
    v = bkd_get(16 + k)
    show = 0
    if v > 0
      show = 1
    end
    if k == 0
      show = 1
    end
    if show != 0
      tw = dk(F_SMALL, lx, ly, AT_BKU_RES1 + k, ink)
      tw = dnum(F_SMALL, lx + tw + 6, ly, v, ink)
      ly += 24
    end
  end
  hot_set(1)
  btn(14, x + w / 2 - 50, ly + 20, 100, AT_BKU_OK)
endfn

fn bku_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  y0 = y + TITLEH
  h0 = h - TITLEH
  drv = as_get(win, BKU_DRV)
  if bkd_get(0) != 0
    if bkd_get(1) != 1
      if drv != 0
        bku_draw_job(win, x, y0, w, h0)
        ret
      end
    end
  end
  if drv == 0
    bku_empty(x, y0, w, h0, 0)
    why = 0
    for i 0 8
      if why == 0
        why = bkd_drive(i, 4)
      end
    end
    if why != 0
      dkc(F_SMALL, x, w, y + h - 40, AT_BKU_R1 + why - 1, th_ink())
    else
      bku_msg(win, x + 24, y + h - 40)
    end
    ret
  end
  kind = bkd_drive(drv - 1, 0)
  scr = as_get(win, BKU_SCR)
  if kind <= 1
    bku_empty(x, y0, w, h0, 1)
    ret
  end
  if kind == 5
    bku_empty(x, y0, w, h0, 2)
    ret
  end
  if kind == 2
    if scr == 1
      bku_draw_pw(win, x, y0, w, h0)
      ret
    end
    if scr == 2
      bku_draw_ask(win, x, y0, w, h0)
      ret
    end
    bku_draw_offer(win, x, y0, w, h0)
    ret
  end
  if kind == 4
    bku_draw_lock(win, x, y0, w, h0)
    ret
  end
  if bkd_drive(drv - 1, 3) == 0
    bku_empty(x, y0, w, h0, 3)
    if as_get(win, BKU_MSG) != 0
      bku_msg(win, x + 24, y + h - 84)
      btn(15, x + 24, y + h - 56, 120, AT_BKU_AGAIN)
    end
    ret
  end
  if scr == 3
    bku_draw_files(win, x, y0, w, h0)
    ret
  end
  if scr == 4
    bku_draw_q(win, x, y0, w, h0)
    ret
  end
  if scr == 5
    bku_draw_res(win, x, y0, w, h0)
    ret
  end
  bku_draw_main(win, x, y0, w, h0)
endfn

; ---------------------------------------------------------------- what the user does
; the password form is done: on to the question
fn bku_next win:i64
  a = static BKU_P1
  b = static BKU_P2
  n = as_get(win, BKU_L1)
  if n < bkd_get(23)
    as_set(win, BKU_BAD, 1)
    ret
  end
  same = 1
  if n != as_get(win, BKU_L2)
    same = 0
  end
  for q 0 n
    if a[q] != b[q]
      same = 0
    end
  end
  if same == 0
    as_set(win, BKU_BAD, 2)
    ret
  end
  g = bkd_arm(as_get(win, BKU_DRV) - 1)
  if g == 0
    bku_wipe(win)
    as_set(win, BKU_SCR, 0)
    as_set(win, BKU_MSG, 14)
    ret
  end
  as_set(win, BKU_AGEN, g)
  as_set(win, BKU_FLD, 1)
  as_set(win, BKU_SCR, 2)
endfn

; the user pressed the button under the question: the drive is erased
fn bku_erase win:i64
  a = static BKU_P1
  n = as_get(win, BKU_L1)
  s = slice a 0 n
  r = 3
  if bkd_pass(s) != 0
    r = bkd_make(as_get(win, BKU_DRV) - 1, as_get(win, BKU_AGEN))
  end
  bku_wipe(win)
  as_set(win, BKU_SCR, 0)
  bku_asked(win, r)
endfn

fn bku_unlock win:i64
  a = static BKU_P1
  n = as_get(win, BKU_L1)
  if n == 0
    ret
  end
  s = slice a 0 n
  r = 3
  if bkd_pass(s) != 0
    r = bkd_open(as_get(win, BKU_DRV) - 1)
  end
  bku_wipe(win)
  bku_asked(win, r)
endfn

; a backup is chosen: its files are read
fn bku_look win:i64
  n = bkd_get(10)
  sel = as_get(win, BKU_SEL)
  if sel >= n
    ret
  end
  j = n - 1 - sel
  as_set(win, BKU_WHEN, bkd_snap(j, 1))
  bku_asked(win, bkd_view(j))
endfn

; into the folder that is chosen
fn bku_into win:i64
  st = static BKU_STK
  sel = as_get(win, BKU_SEL)
  if sel >= bku_count(win)
    ret
  end
  if bku_row(win, sel, 1) != 2
    ret
  end
  d = as_get(win, BKU_DEEP)
  if d >= 32
    ret
  end
  st.u64[d] = as_get(win, BKU_PAR)
  nm = static BKU_NAMES
  rows = static BKU_ROWS
  n = bku_row(win, sel, 2)
  j = sel - as_get(win, BKU_BASE)
  nm.u64[d * 5] = n
  for q 0 n
    nm[d * 40 + 8 + q] = rows[j * 48 + 16 + q]
  end
  as_set(win, BKU_DEEP, d + 1)
  bku_folder(win, bku_row(win, sel, 0) + 1)
endfn

; out of it; from the top, back to the backups
fn bku_out win:i64
  st = static BKU_STK
  d = as_get(win, BKU_DEEP)
  as_set(win, BKU_MSG, 0)
  if d == 0
    as_set(win, BKU_SCR, 0)
    as_set(win, BKU_SEL, 0)
    as_set(win, BKU_TOP, 0)
    ret
  end
  as_set(win, BKU_DEEP, d - 1)
  bku_folder(win, st.u64[d - 1])
endfn

; the row that is chosen is held in BKU_ROWS, whatever the list was moved to
fn bku_hold win:i64
  sel = as_get(win, BKU_SEL)
  base = as_get(win, BKU_BASE)
  ok = 1
  if sel < base
    ok = 0
  end
  if sel >= base + as_get(win, BKU_CNT)
    ok = 0
  end
  if ok == 0
    bku_rows(win, imax(sel - 40, 0))
  end
endfn

fn bku_click win:i64 hit:i64 x:i64 y:i64
  ; a press on the window where nothing is to press
  if hit >= 300
    ret
  end
  scr = as_get(win, BKU_SCR)
  if hit == 3
    bkd_stop()
    ret
  end
  if bkd_get(0) != 0
    if bkd_get(1) != 1
      ret
    end
  end
  drv = as_get(win, BKU_DRV)
  if drv == 0
    ret
  end
  kind = bkd_drive(drv - 1, 0)
  if kind == 2
    if hit == 1
      if scr == 0
        bku_wipe(win)
        as_set(win, BKU_MSG, 0)
        as_set(win, BKU_SCR, 1)
        ret
      end
      if scr == 1
        bku_next(win)
      end
    end
    if hit == 2
      bku_wipe(win)
      as_set(win, BKU_SCR, 0)
    end
    if hit == 20
      as_set(win, BKU_FLD, 1)
    end
    if hit == 21
      as_set(win, BKU_FLD, 2)
    end
    if hit == 6
      if scr == 2
        bku_erase(win)
      end
    end
    ret
  end
  if kind == 4
    if hit == 7
      bku_unlock(win)
    end
    ret
  end
  if kind != 3
    ret
  end
  if hit == 15
    as_set(win, BKU_MSG, 0)
    bku_asked(win, bkd_open(drv - 1))
    ret
  end
  if scr == 0
    if hit == 4
      bku_asked(win, bkd_backup())
    end
    if hit == 5
      bkd_auto(1 - bkd_get(21))
    end
    if hit >= 100
      r = as_get(win, BKU_TOP) + hit - 100
      if r < bkd_get(10)
        as_set(win, BKU_SEL, r)
        bku_look(win)
      end
    end
    ret
  end
  if scr == 3
    if hit == 8
      bku_out(win)
    end
    if hit == 9
      sel = as_get(win, BKU_SEL)
      if sel < bku_count(win)
        as_set(win, BKU_PSEL, bku_row(win, sel, 0) + 1)
        bku_put(win, 0)
      end
    end
    if hit == 10
      as_set(win, BKU_PSEL, 0)
      bku_put(win, 0)
    end
    if hit >= 100
      r = as_get(win, BKU_TOP) + hit - 100
      if r < bku_count(win)
        if r == as_get(win, BKU_SEL)
          bku_into(win)
        else
          as_set(win, BKU_SEL, r)
          bku_hold(win)
        end
      end
    end
    ret
  end
  if scr == 4
    if hit == 11
      bku_put(win, 2)
    end
    if hit == 12
      bku_put(win, 3)
    end
    if hit == 13
      bku_put(win, 1)
    end
    ret
  end
  if scr == 5
    if hit == 14
      as_set(win, BKU_SCR, 3)
    end
  end
endfn

fn bku_key win:i64 c:i64 mods:i64
  a = static BKU_P1
  b = static BKU_P2
  scr = as_get(win, BKU_SCR)
  if bkd_get(0) != 0
    if bkd_get(1) != 1
      if c == 27
        bkd_stop()
      end
      ret
    end
  end
  drv = as_get(win, BKU_DRV)
  if drv == 0
    ret
  end
  kind = bkd_drive(drv - 1, 0)
  if kind == 2
    if scr == 1
      if c == 27
        bku_wipe(win)
        as_set(win, BKU_SCR, 0)
        ret
      end
      f = as_get(win, BKU_FLD)
      if c == 9
        as_set(win, BKU_FLD, 3 - f)
        ret
      end
      if c == 13
        if f == 1
          as_set(win, BKU_FLD, 2)
        else
          bku_next(win)
        end
        ret
      end
      as_set(win, BKU_BAD, 0)
      if f == 1
        as_set(win, BKU_L1, ln_secret(a, as_get(win, BKU_L1), 63, c))
      else
        as_set(win, BKU_L2, ln_secret(b, as_get(win, BKU_L2), 63, c))
      end
      ret
    end
    if scr == 2
      ; Enter presses the button that is marked, and that is Cancel until Tab was pressed
      f = as_get(win, BKU_FLD)
      if c == 9
        as_set(win, BKU_FLD, 3 - f)
      end
      stop = 0
      if c == 27
        stop = 1
      end
      if c == 13
        if f == 2
          bku_erase(win)
        else
          stop = 1
        end
      end
      if stop != 0
        bku_wipe(win)
        as_set(win, BKU_SCR, 0)
      end
      ret
    end
    if c == 13
      bku_wipe(win)
      as_set(win, BKU_MSG, 0)
      as_set(win, BKU_SCR, 1)
    end
    ret
  end
  if kind == 4
    if c == 13
      bku_unlock(win)
      ret
    end
    as_set(win, BKU_L1, ln_secret(a, as_get(win, BKU_L1), 63, c))
    ret
  end
  if kind != 3
    ret
  end
  if c == 13
    if bkd_drive(drv - 1, 3) == 0
      as_set(win, BKU_MSG, 0)
      bku_asked(win, bkd_open(drv - 1))
      ret
    end
  end
  if scr == 0
    n = bkd_get(10)
    if c == 13
      bku_look(win)
      ret
    end
    if mods == 4
      ; Ctrl+B: back up now
      if c == 98
        bku_asked(win, bkd_backup())
      end
      ret
    end
    as_set(win, BKU_SEL, uw_list_key(as_get(win, BKU_SEL), n, c))
    ret
  end
  if scr == 4
    f = as_get(win, BKU_FLD)
    if c == 9
      as_set(win, BKU_FLD, f % 3 + 1)
    end
    if c == 13
      mode = 2
      if f == 2
        mode = 3
      end
      if f == 3
        mode = 1
      end
      bku_put(win, mode)
    end
    if c == 27
      as_set(win, BKU_SCR, 3)
    end
    ret
  end
  if scr == 3
    if c == 13
      bku_into(win)
      ret
    end
    if mods == 4
      ; Ctrl+P: put back what is chosen. Ctrl+A: everything
      if c == 112
        sel = as_get(win, BKU_SEL)
        if sel < bku_count(win)
          as_set(win, BKU_PSEL, bku_row(win, sel, 0) + 1)
          bku_put(win, 0)
        end
      end
      if c == 97
        as_set(win, BKU_PSEL, 0)
        bku_put(win, 0)
      end
      ret
    end
    back = 0
    if c == 27
      back = 1
    end
    if c == 8
      back = 1
    end
    if back != 0
      bku_out(win)
      ret
    end
    cnt = bku_count(win)
    sel = as_get(win, BKU_SEL)
    if c == UW_DOWN
      if sel == cnt - 1
        if as_get(win, BKU_CNT) == BKU_ROWMAX
          ; the folder goes on behind what is held
          bku_rows(win, sel - 40)
          cnt = bku_count(win)
        end
      end
    end
    as_set(win, BKU_SEL, uw_list_key(sel, cnt, c))
    bku_hold(win)
    ret
  end
  if scr == 5
    if c == 13
      as_set(win, BKU_SCR, 3)
    end
  end
endfn
