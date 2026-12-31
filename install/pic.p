; pic.p: what the installer looks like: the lava, the card of dark glass with the steps, and the light sheet, all from shell/welcome.p.
; It only draws. install/screen.p puts it on the screen and says what the mouse did, install/main.p asks the questions.
; Compact P-Type (lowered by `p op`).
; IPS words: 0 the picture is on, 1 which screen, 2 step of the work, 3 text of the note + 1, 4 letters typed, 5 they are hidden,
; 6 how far the work is, 0 to 1000, 7 the disk + 1, 8 number of disks, 9 draw it again
const IP_ON 0
const IP_SCR 1
const IP_STEP 2
const IP_NOTE 3
const IP_LEN 4
const IP_HID 5
const IP_PCT 6
const IP_DEV 7
const IP_NDEV 8
const IP_DIRTY 9
; 10: 1 the chosen disk holds NeOS and can be repaired with the files kept, 2 that is what is being done
const IP_KEEP 10
; 11: where NeOS goes, 0 the whole disk, 1 beside what is there, 2 a NeOS beside something is put back; 12 the number of choices on
; the screen that asks, 13 the text that says why a free space is not among them + 1
const IP_MODE 11
const IP_NOPT 12
const IP_WHY 13
const IP_ROWS 4
; a row of the lists has a number of its own: UX_OPT + 3 is Back
const IP_ROW 80
static IPS 128
; what is typed (never a password, only its length)
static IPB 64
; the disks: kind << 48 | sectors
static IPD 256
static IPN 64
; the choices of where NeOS goes: kind << 48 | sectors. Kinds: 1 a free space, 2 repair, 3 the whole disk
static IPO 64
fn ip_opt i:i64 v:i64
  s = static IPO
  s.u64[i & 7] = v
endfn

fn ip_get k:i64 -> i64
  s = static IPS
  ret s.u64[k]
endfn
fn ip_set k:i64 v:i64
  s = static IPS
  s.u64[k] = v
endfn
fn ip_disk i:i64 v:i64
  s = static IPD
  s.u64[i & 31] = v
endfn

; the number typed so far, 0 when there is none
fn ip_num -> i64
  b = static IPB
  n = imin(ip_get(IP_LEN), 4)
  v = 0
  for i 0 n
    d = b[i] - 48
    if d >= 0
      if d < 10
        v = v * 10 + d
      end
    end
  end
  ret v
endfn

; the row that is chosen, from 1; 0 for none
fn ip_row -> i64
  v = ip_num()
  if ip_get(IP_SCR) == 5
    if v == 0
      v = 1
    end
  end
  ret v
endfn
fn ip_rows -> i64
  s = ip_get(IP_SCR)
  if s == 1
    ret ip_get(IP_NDEV)
  end
  if s == 5
    ret 3
  end
  if s == 12
    ret ip_get(IP_NOPT)
  end
  ret 0
endfn
fn ip_fits i:i64 -> i64
  s = static IPD
  if (s.u64[i & 31] & 0xffffffffffff) >= 131072
    ret 1
  end
  ret 0
endfn

; what a press on control k types: a key, 256 + row, or 0
fn ip_press k:i64 -> i64
  if k == UX_OK
    ret 13
  end
  if k == WS_BACK
    ret 27
  end
  i = k - IP_ROW
  if i < 0
    i = k - UX_OPT
  end
  if i >= 0
    if i < IP_ROWS
      ret 256 + i
    end
  end
  ret 0
endfn

fn ip_btn x:i64 y:i64 w:i64 k:i64 hot:i64
  ws_btn(UX_OK, x, y, w, k, hot)
endfn

fn ip_steps x:i64 y:i64 st:i64
  brand(x + 24, y + 26, 1)
  ws_t(F_SUB, x + 92, y + 33, T_NEOS, on_wall(0xffffff))
  kp = ip_get(IP_KEEP)
  for i 0 6
    ry = y + 104 + i * 50
    nm = T_IP_S0 + i
    sk = 0
    if ip_get(IP_MODE) == 1
      if i == 2
        nm = T_IP_SCONF
      end
    end
    if kp == 2
      if i == 2
        nm = T_IP_SREP
      end
      if i == 3
        sk = 1
      end
      if i == 4
        sk = 1
      end
    end
    if sk != 0
      rrect(x + 24, ry + 9, 24, 24, pk(12, 0xffffff, 24))
      rrect(x + 30, ry + 20, 12, 2, pk(1, 0xffffff, 120))
      ws_t(F_BODY, x + 62, ry + 11, nm, 0xa08a8e)
    else
    if i == st
      rrect(x + 14, ry, WS_SIDE - 28, 42, pk(10, on_wall(0xffffff), 40))
      rrect(x + 24, ry + 9, 24, 24, pk(12, 0xffffff, 256))
      z = dnum(F_SMALL, x + 32, ry + 11, i + 1, 0x7a1022)
      ws_t(F_BTN, x + 62, ry + 11, nm, on_wall(0xffffff))
    else
      if i < st
        rrect(x + 24, ry + 9, 24, 24, pk(12, 0xf0c3c9, 256))
        ic(52, x + 28, ry + 13, 16, 0x5a0f1c)
      else
        rrect(x + 24, ry + 9, 24, 24, pk(12, on_wall(0xffffff), 44))
        z = dnum(F_SMALL, x + 32, ry + 11, i + 1, on_wall(0xffffff))
      end
      ws_t(F_BODY, x + 62, ry + 11, nm, on_wall(0xf0dfe2))
    end
    end
  end
  ws_t(F_TINY, x + 24, y + WS_H - 40, T_IP_FOOT, on_wall(0xf0dfe2))
endfn

; "Disk 1, SATA disk, 128 GiB" from x; returns where it ends
fn ip_name i:i64 x:i64 y:i64 col:i64 -> i64
  s = static IPD
  v = s.u64[i & 31]
  mib = (v & 0xffffffffffff) >> 11
  f = fasc(F_BTN)
  x = x + utx(F_BTN, f, x, y, T_IP_DISK, col) + 6
  x = x + dnum(F_BTN, x, y, i + 1, col) + 18
  kk = clamp(v >> 48, 1, 4)
  if (v >> 48) == 7
    kk = 5
  end
  x = x + utx(F_BTN, f, x, y, T_IP_K1 - 1 + kk, col) + 18
  if mib >= 4096
    x = x + dnum(F_BTN, x, y, mib >> 10, col) + 6
    x = x + utx(F_BTN, f, x, y, T_IP_GIB, col)
  else
    x = x + dnum(F_BTN, x, y, mib, col) + 6
    x = x + utx(F_BTN, f, x, y, T_IP_MIB, col)
  end
  ret x
endfn

; a warning on its own tint, so that it is read before the button
fn ip_warn x:i64 y:i64 w:i64 k:i64
  if th_dark() != 0
    rrect(x, y, w, 44, pk(10, 0x4a1220, 256))
    ws_t(F_BODY, x + 48, y + 12, k, 0xffd9de)
    ic(25, x + 14, y + 12, 20, 0xffb3bd)
  else
    rrect(x, y, w, 44, pk(10, 0xfbe0e4, 256))
    ws_t(F_BODY, x + 48, y + 12, k, 0x7a1022)
    ic(25, x + 14, y + 12, 20, 0xb00f28)
  end
endfn

; the field with what is typed, or the hint k
fn ip_field x:i64 y:i64 w:i64 g:i64 k:i64
  ws_field(x, y, w, g)
  n = ip_get(IP_LEN)
  if n == 0
    ws_caret(x + 50, y)
    ws_t(F_BODY, x + 58, y + 16, k, th_muted())
    ret
  end
  if ip_get(IP_HID) != 0
    n = imin(n, (w - 80) / 18)
    for i 0 n
      rrect(x + 50 + i * 18, y + 21, 10, 10, pk(5, th_ink(), 256))
    end
    ws_caret(x + 52 + n * 18, y)
    ret
  end
  b = static IPB
  s = slice b 0 n
  z = dt(F_ROWT, x + 50, y + 13, s, th_ink())
  ws_caret(x + 54 + dtw(F_ROWT, s), y)
endfn

; a dimmed cover over something that cannot be used now
fn ip_dim x:i64 y:i64 w:i64 h:i64
  if th_dark() != 0
    rrect(x, y, w, h, pk(12, 0x21131a, 150))
  else
    rrect(x, y, w, h, pk(12, 0xfffdfd, 130))
  end
  ux_hit(UX_BLOCK, x, y, w, h)
endfn

fn ip_draw
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  scr = ip_get(IP_SCR)
  ink = th_ink()
  mut = th_muted()
  ux_clear()
  tip_screen(10 + scr)
  cur_clear()
  if th_soda() == 0
    veil(0, 0, W, H, 0, 110 << 40 | 150 << 24 | 0x14050a)
  end
  x = ws_x()
  y = (H - WS_H) / 2
  raise(x, y, WS_W, WS_H, 24, 4)
  ws_glass(x, y, WS_W, WS_H, 24, 226)
  st = 5
  if scr < 3
    st = scr
  end
  if scr == 3
    st = 3
  end
  if scr == 4
    st = 3
  end
  if scr == 5
    st = 4
  end
  if scr == 6
    st = 4
  end
  if scr == 8
    st = 6
  end
  if scr == 10
    st = 1
  end
  if scr == 11
    st = 0
  end
  if scr == 12
    st = 1
  end
  ip_steps(x, y, st)
  sx = x + WS_SIDE
  ws_sheet(sx, y + 10, WS_W - WS_SIDE - 10, WS_H - 20, 16)
  cx = sx + 44
  cw = WS_W - WS_SIDE - 10 - 88
  ty = y + 52
  by = y + WS_H - 90
  tt = T_IP_T0 + scr * 2
  td = T_IP_D0 + scr * 2
  md = ip_get(IP_MODE)
  if md == 1
    if scr == 8
      tt = T_IP_TB8
      td = T_IP_DB8
    end
  end
  if ip_get(IP_KEEP) == 2
    if scr == 7
      tt = T_IP_TW
    end
    if scr == 8
      tt = T_IP_TR
      td = T_IP_DR
    end
  end
  if scr == 2
    if ip_get(IP_KEEP) != 0
      tt = T_IP_TK
      td = T_IP_DK
    end
    if md == 1
      tt = T_IP_TB
      td = T_IP_DB
    end
  end
  ws_t(F_H1, cx, ty, tt, ink)
  ws_t(F_BODY, cx, ty + 54, td, mut)
  cy = ty + 104
  kb = T_CONT
  ready = 1
  back = sel_flag(clamp(scr, 1, 6), scr)
  if scr == 12
    back = 1
    ready = ip_where(cx, cy, cw)
  end
  if scr == 0
    kb = T_IP_BGO
    for i 0 3
      ry = cy + i * 80
      raise(cx, ry, cw, 68, 12, 1)
      edged(cx, ry, cw, 68, 12)
      rrect(cx + 16, ry + 14, 40, 40, pk(10, pu_tint(i * 2 + 1), 256))
      g = 18
      if i == 1
        g = 22
      end
      if i == 2
        g = 21
      end
      ic(g, cx + 26, ry + 24, 20, 0x5a0f1c)
      ws_t(F_BTN, cx + 72, ry + 13, T_IP_W0 + i, ink)
      ws_t(F_SMALL, cx + 72, ry + 36, T_IP_WD0 + i, mut)
    end
  end
  if scr == 1
    n = ip_get(IP_NDEV)
    row = ip_row()
    ready = 0
    if row > 0
      if row <= n
        ready = ip_fits(row - 1)
      end
    end
    m = imin(n, IP_ROWS)
    for i 0 m
      ry = cy - 8 + i * 66
      raise(cx, ry, cw, 58, 12, 1)
      on = sel_flag(row, i + 1)
      if on != 0
        rrect(cx - 1, ry - 1, cw + 2, 60, pk(13, th_acc_text(), 256))
        rrect(cx + 1, ry + 1, cw - 2, 56, pk(11, mix(th_field(), th_acc_text(), 20), 256))
      else
        edged(cx, ry, cw, 58, 12)
      end
      ic(50, cx + 18, ry + 17, 24, th_acc_text())
      z = ip_name(i, cx + 60, ry + 9, ink)
      if ip_fits(i) != 0
        ws_t(F_SMALL, cx + 60, ry + 31, T_IP_FITS, mut)
        ux_hit(IP_ROW + i, cx, ry, cw, 58)
      else
        ws_t(F_SMALL, cx + 60, ry + 31, T_IP_SMALL, mut)
        ip_dim(cx, ry, cw, 58)
      end
    end
    if n > IP_ROWS
      ws_t(F_SMALL, cx, by - 24, T_IP_MORE, mut)
    end
  end
  if scr == 2
    kb = T_IP_BER
    raise(cx, cy, cw, 58, 12, 1)
    edged(cx, cy, cw, 58, 12)
    ic(50, cx + 18, cy + 17, 24, th_acc_text())
    z = ip_name(ip_get(IP_DEV) - 1, cx + 60, cy + 19, ink)
    ready = sel_flag(ip_get(IP_LEN), 5)
    wd = T_IP_WORD
    if md == 1
      ws_t(F_BTN, cx, cy + 84, T_IP_TYPEB, ink)
      ready = sel_flag(ip_get(IP_LEN), 7)
      kb = T_IP_BBE
      wd = T_IP_WORDB
    end
    if md == 2
      ws_t(F_BTN, cx, cy + 84, T_IP_TYPER, ink)
      ready = sel_flag(ip_get(IP_LEN), 6)
      kb = T_IP_BREP
      wd = T_IP_WORDR
    end
    if md == 0
    if ip_get(IP_KEEP) != 0
      ws_t(F_BTN, cx, cy + 84, T_IP_KEEP1, ink)
      if ip_get(IP_LEN) == 6
        ready = 1
        kb = T_IP_BREP
      end
    else
      ws_t(F_BTN, cx, cy + 84, T_IP_TYPE, ink)
    end
    end
    ip_field(cx, cy + 116, cw, 31, wd)
  end
  if scr == 3
    ip_field(cx, cy, cw, 21, T_IP_PWH)
    ip_warn(cx, cy + 76, cw, T_IP_LOST)
    ready = sel_flag(clamp(ip_get(IP_LEN), 8, 63), ip_get(IP_LEN))
  end
  if scr == 4
    ip_field(cx, cy, cw, 21, T_IP_PWH)
    ready = sel_flag(clamp(ip_get(IP_LEN), 8, 63), ip_get(IP_LEN))
  end
  if scr == 5
    kb = T_IP_BIN
    row = ip_row()
    if row == 2
      kb = T_CONT
    end
    for i 0 3
      ws_row(i, cx, cy - 8 + i * 80, cw, (T_IP_PD0 + i) << 16 | (T_IP_P0 + i), sel_flag(row, i + 1))
    end
  end
  if scr == 6
    kb = T_IP_BIN
    ip_field(cx, cy, cw, 21, T_IP_NH)
  end
  if scr == 7
    ip_work(cx, cy, cw)
    ret
  end
  if scr == 8
    kb = T_IP_BRE
    rrect(cx, cy + 10, 84, 84, pk(42, 0x1d7a46, 256))
    veil(cx, cy + 10, 84, 84, 42, 60 << 24 | 0x000000)
    ic(52, cx + 22, cy + 32, 40, 0xffffff)
  end
  wrong = sel_flag(clamp(scr, 9, 11), scr)
  if wrong != 0
    ; it went wrong: a sign as large as the one for a good end
    rrect(cx, cy + 10, 84, 84, pk(42, 0xa85a00, 256))
    veil(cx, cy + 10, 84, 84, 42, 60 << 24 | 0x000000)
    rrect(cx + 38, cy + 30, 8, 28, pk(4, 0xffffff, 256))
    rrect(cx + 38, cy + 65, 8, 8, pk(4, 0xffffff, 256))
  end
  if scr == 9
    kb = T_IP_BAG
  end
  if scr == 10
    kb = T_IP_BLO
  end
  nk = ip_get(IP_NOTE)
  if nk != 0
    ip_warn(cx, by - 62, cw, nk - 1)
  end
  if scr == 11
    ret
  end
  bw = 168
  ip_btn(cx + cw - bw, by, bw, kb, 1)
  if ready == 0
    ip_dim(cx + cw - bw - 2, by - 2, bw + 4, 52)
  end
  if back != 0
    ws_btn(WS_BACK, cx, by, 112, T_WS_BACK, 0)
  end
endfn

; where NeOS goes on a disk that holds something: a row for each choice. Returns 1 when one is chosen
fn ip_where cx:i64 cy:i64 cw:i64 -> i64
  o = static IPO
  ink = th_ink()
  mut = th_muted()
  n = imin(ip_get(IP_NOPT), IP_ROWS)
  row = ip_row()
  f = fasc(F_BTN)
  for i 0 n
    ry = cy - 8 + i * 66
    v = o.u64[i]
    k = v >> 48
    raise(cx, ry, cw, 58, 12, 1)
    if sel_flag(row, i + 1) != 0
      rrect(cx - 1, ry - 1, cw + 2, 60, pk(13, th_acc_text(), 256))
      rrect(cx + 1, ry + 1, cw - 2, 56, pk(11, mix(th_field(), th_acc_text(), 20), 256))
    else
      edged(cx, ry, cw, 58, 12)
    end
    g = 50
    if k == 2
      g = 22
    end
    ic(g, cx + 18, ry + 17, 24, th_acc_text())
    x = cx + 60
    x = x + utx(F_BTN, f, x, ry + 9, T_IP_OF + (k - 1) * 2, ink) + 14
    if k == 1
      mib = (v & 0xffffffffffff) >> 11
      if mib >= 4096
        x = x + dnum(F_BTN, x, ry + 9, mib >> 10, ink) + 6
        x = x + utx(F_BTN, f, x, ry + 9, T_IP_GIB, ink)
      else
        x = x + dnum(F_BTN, x, ry + 9, mib, ink) + 6
        x = x + utx(F_BTN, f, x, ry + 9, T_IP_MIB, ink)
      end
    end
    ws_t(F_SMALL, cx + 60, ry + 31, T_IP_OFD + (k - 1) * 2, mut)
    ux_hit(IP_ROW + i, cx, ry, cw, 58)
  end
  w = ip_get(IP_WHY)
  if w != 0
    if ip_get(IP_NOTE) == 0
      ws_t(F_SMALL, cx, cy + n * 66 + 4, w - 1, mut)
    end
  end
  if row > 0
    if row <= n
      ret 1
    end
  end
  ret 0
endfn

; the work: how far it is, and its eight steps
fn ip_work cx:i64 cy:i64 cw:i64
  ink = th_ink()
  mut = th_muted()
  p = clamp(ip_get(IP_PCT), 0, 1000)
  st = ip_get(IP_STEP)
  z = dnum(F_BTN, cx, cy - 6, p / 10, ink)
  b = static IPN
  b[0] = 37
  s = slice b 0 1
  z = dt(F_BTN, cx + z + 3, cy - 6, s, ink)
  rrect(cx, cy + 22, cw, 12, pk(6, th_outline(), 110))
  w = imax(cw * p / 1000, 12)
  rrect(cx, cy + 22, w, 12, pk(6, th_acc(), 256))
  veil(cx, cy + 22, w, 12, 6, 70 << 40 | 0xffffff)
  for i 0 8
    ry = cy + 58 + i * 36
    ; putting NeOS back leaves out the steps that would touch the files: 1 clear, 6 seal, 8 partition table
    sk = 0
    if ip_get(IP_KEEP) == 2
      if i == 0
        sk = 1
      end
      if i == 5
        sk = 1
      end
      if i == 7
        sk = 1
      end
    end
    if sk != 0
      rrect(cx, ry + 10, 22, 2, pk(1, th_outline(), 256))
      ws_t(F_BODY, cx + 36, ry + 1, T_IP_X1 + i, mut)
    else
      if i + 1 < st
        rrect(cx, ry, 22, 22, pk(11, 0x1d7a46, 256))
        ic(52, cx + 3, ry + 3, 16, 0xffffff)
        ws_t(F_BODY, cx + 36, ry + 1, T_IP_X1 + i, ink)
      else
        if i + 1 == st
          rrect(cx, ry, 22, 22, pk(11, th_acc_text(), 256))
          rrect(cx + 7, ry + 7, 8, 8, pk(4, th_field(), 256))
          ws_t(F_BTN, cx + 36, ry + 1, T_IP_X1 + i, ink)
        else
          rrect(cx, ry, 22, 22, pk(11, th_outline(), 256))
          rrect(cx + 2, ry + 2, 18, 18, pk(9, th_field(), 256))
          ws_t(F_BODY, cx + 36, ry + 1, T_IP_X1 + i, mut)
        end
      end
    end
  end
endfn
