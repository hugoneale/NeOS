; prog/box.p: Sealed Box as a program of its own: the window a Windows program runs in. It hosts the program (box/win.p,
; box/win_crt.p), shows what it writes, and stops it when asked. One process for each start, one program for each process.
; What this process may do is what a program that broke out of the guest into its host could do (the two share one address space),
; so it is given as good as nothing: its own window, the one file it was opened for, handed over once by the desktop before the
; program starts, and a folder of its own when the user has allowed that. No other files, no names of them, no clipboard, no account, no other window.
static WBF 8388608
; what the program wrote: the last BXO_N bytes. BXS: 0 bytes in it, 1 state, 2 exit status, 3 asked to stop, 4 tick of the last look
; at the window, 5 length of the file's name, 6 something new to draw, 7 bytes written in all, 8 the sample program runs
static BXO 32768
const BXO_N 32768
; 9 letters in the line being typed, 10 letters waiting for the program, 11 the input was ended, 12 the program waits for a line,
; 13 letters in its arguments, 14 it asks for keys, not lines: each goes in as it is pressed (12 is 2 while it waits for one)
static BXS 128
; what is typed and not sent yet, what was sent and not read yet, and the arguments the program was started with
static BXL 256
static BXI 4096
static BXA 256
static BXNM 256
static BXB 128
static BXEV 32
; states
const BXS_NONE 0
const BXS_READ 1
const BXS_RUN 2
const BXS_DONE 3
const BXS_BIG 4
const BXS_GONE 5

fn bx k:i64 -> i64
  s = static BXS
  ret s.u64[k]
endfn

fn bx_set k:i64 v:i64
  s = static BXS
  s.u64[k] = v
endfn

fn app_init win:i64
endfn

; typing. The line is changed here and goes to the program with Enter; Ctrl+Z on a line of its own says that no more will come
fn app_key win:i64 c:i64 mods:i64
  if bx(1) != BXS_RUN
    ret
  end
  if bx(11) != 0
    ret
  end
  l = static BXL
  q = static BXI
  n = bx(9)
  bx_set(6, 1)
  if bx(14) != 0
    ; one key: an arrow is two letters, as Windows has it
    k = bx(10)
    if k > 4000
      ret
    end
    if c - 200 u< 4
      q[k] = 224
      q[k + 1] = (0x50484d4b >> ((c - 200) * 8)) & 255
      bx_set(10, k + 2)
      bx_set(12, 0)
      ret
    end
    if mods & 4 != 0
      c = c & 31
    end
    if c u< 128
      q[k] = c
      bx_set(10, k + 1)
      bx_set(12, 0)
    end
    ret
  end
  if mods & 4 != 0
    if (c | 32) == 122
      if n == 0
        l[0] = 94
        l[1] = 90
        l[2] = 10
        bx_put(l, 3)
        bx_set(11, 1)
        bx_set(12, 0)
      end
      ret
    end
  end
  if c == 13
    k = bx(10)
    if k + n + 2 > 4096
      ret
    end
    for i 0 n
      q[k + i] = l[i]
    end
    q[k + n] = 13
    q[k + n + 1] = 10
    bx_set(10, k + n + 2)
    l[n] = 10
    bx_put(l, n + 1)
    bx_set(9, 0)
    bx_set(12, 0)
    ret
  end
  bx_set(9, ln_edit(l, n, 250, c))
endfn

; what the program reads of it (box/win_in.p)
fn wh_inn -> i64
  ret bx(10)
endfn

fn wh_in i:i64 -> i64
  q = static BXI
  ret q[i]
endfn

fn wh_indrop n:i64
  q = static BXI
  k = bx(10) - n
  for i 0 k
    q[i] = q[i + n]
  end
  bx_set(10, k)
endfn

fn wh_inend -> i64
  ret bx(11)
endfn

fn wh_inkey w:i64
  bx_set(14, 1)
  if w != 0
    if bx(12) == 0
      bx_set(12, 2)
      bx_set(6, 1)
    end
  end
endfn

fn wh_cls
  bx_set(0, 0)
  bx_set(6, 1)
endfn

fn wh_inask
  bx_set(14, 0)
  if bx(12) == 0
    bx_set(12, 1)
    bx_set(6, 1)
  end
endfn

fn wh_argn -> i64
  ret bx(13)
endfn

fn wh_arg i:i64 -> i64
  a = static BXA
  ret a[i]
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    bx_set(3, 1)
  end
  if hit == 2
    if bx(1) == BXS_NONE
      bx_set(8, 1)
      f = static WBF
      bx_run(win, bx_sample(f))
    end
  end
endfn

; n bytes the program wrote. When the room is full the older half goes
fn wb_out a:i64 n:i64 !hw
  if n == 0
    ret
  end
  w = phys a n
  bx_put(w, n)
endfn

fn bx_put w:buf n:i64
  t = static BXO
  k = bx(0)
  if k + n > BXO_N
    h = BXO_N / 2
    for i h k
      t[i - h] = t[i]
    end
    k -= h
  end
  for i 0 n
    t[k + i] = w[i]
  end
  bx_set(0, k + n)
  bx_set(7, bx(7) + n)
  bx_set(6, 1)
endfn

fn bx_show win:i64
  call env_load
  w = env(1)
  h = env(2)
  pl_new()
  cw_set(win)
  app_draw(win, w, h)
  l = static PL
  m = px(0) << 3
  u = slice l 0 m
  r = syscall 9 u
endfn

; the host looks up between two turns of the program: is there a click, is the window closing, is there something new to show?
; 1 when the program is to end now
fn wb_idle -> i64
  t = syscall 6
  if t - bx(4) < 4
    ret 0
  end
  bx_set(4, t)
  win = cw()
  ev = static BXEV
  loop
    r = syscall 10 ev 0
    if r != 1 break
    k = ev.u64[0]
    if k == 2
      app_key(win, ev.u64[1], ev.u64[2])
    end
    if k == 3
      app_click(win, ev.u64[1], ev.u64[2], ev.u64[3])
    end
    ; closing the window ends the program with it: the process goes, and the guest's memory with it
    if k == 4
      r = syscall 0 0
    end
    if k == 8
      r = syscall 0 0
    end
    if k == 1
      bx_set(6, 1)
    end
  end
  if bx(6) != 0
    bx_show(win)
  end
  ret bx(3)
endfn

; the folder it may have, or 0: the desktop says so with the rest of the state (word 12), and holds this process to it
fn wh_root -> i64
  ret env(12)
endfn

; the date and time the bars show, in seconds since 1970; 0 when NeOS does not know them
fn wh_now -> i64
  d = env(6)
  h = env(5)
  if d == 0
    ret 0
  end
  r = (d - 1) * 86400
  if h != 0
    h -= 1
    r += h / 100 * 3600 + h % 100 * 60
  end
  ret r
endfn

; the program of sz bytes in WBF runs until it ends
fn bx_run win:i64 sz:i64
  s = static WB
  s.u64[WB_FSIZE] = sz
  s.u64[WB_LIMIT] = 0
  bx_set(1, BXS_RUN)
  bx_show(win)
  wf_reset()
  wy_reset()
  wn_reset()
  bx_set(2, wb_run())
  ; what a program had written and not yet closed is kept, however it ended
  r = wf_flush()
  bx_set(1, BXS_DONE)
  d_box_done(wb_get(WB_WHY), bx(2))
endfn

; the file this window was opened for; nothing else can be asked for, and it is handed over only once
fn app_open win:i64 ino:i64
  if bx(1) != BXS_NONE
    ret
  end
  f = static WBF
  nm = static BXNM
  bx_set(5, imin(d_box_name(nm), 200))
  an = static BXA
  bx_set(13, imin(d_box_args(an), 240))
  bx_set(1, BXS_READ)
  bx_show(win)
  sz = d_box_size()
  if sz <= 0
    bx_set(1, BXS_GONE)
    ret
  end
  if sz > len(f)
    bx_set(1, BXS_BIG)
    ret
  end
  got = 0
  while got < sz
    m = imin(sz - got, 4032)
    t = slice f got m
    r = d_box_read(got, t)
    if r != m
      bx_set(1, BXS_GONE)
      ret
    end
    got += m
  end
  bx_run(win, sz)
endfn

; v as 0x and hexadecimal digits into b at n; returns the new length
fn bx_hex b:buf n:i64 v:i64 -> i64
  b[n] = 48
  b[n + 1] = 120
  n += 2
  k = 60
  on = 0
  loop
    d = (v >> k) & 15
    if d != 0
      on = 1
    end
    if k == 0
      on = 1
    end
    if on != 0
      c = 48 + d
      if d > 9
        c = 87 + d
      end
      b[n] = c
      n += 1
    end
    if k == 0 break
    k -= 4
  end
  ret n
endfn

; the line that says how it stands
fn bx_line x:i64 y:i64
  mut = th_muted()
  b = static BXB
  st = bx(1)
  if st != BXS_DONE
    k = AT_BX_S0 + st
    if st == BXS_RUN
      if bx(12) != 0
        k = AT_BX_TYPE
      end
      if bx(12) == 2
        k = AT_BX_KEY
      end
    end
    a = dk(F_SMALL, x, y, k, mut)
    ret
  end
  why = wb_get(WB_WHY)
  if why == WBW_LOAD
    a = dk(F_SMALL, x, y, AT_BX_L0 + (-1 - wb_get(WB_DETAIL)), mut)
    ret
  end
  a = dk(F_SMALL, x, y, AT_BX_W0 + why, mut)
  n = 0
  if why == WBW_EXIT
    n = uw_itoa(b, 0, bx(2))
  end
  if why == WBW_FAULT
    n = bx_hex(b, 0, wb_get(WB_ADDR))
  end
  if why == WBW_MISSING
    ; the function's name, from the guest's memory: read with care, shown as plain letters
    p = wb_get(WB_DETAIL)
    if p != 0
      while n < 60
        c = 0
        if wg_ok(p + n, 1) != 0
          c = wg8(p + n)
        end
        if c < 33 break
        if c > 126 break
        b[n] = c
        n += 1
      end
    end
  end
  if n != 0
    s = slice b 0 n
    a = dt(F_SMALL, x + a, y, s, th_ink())
  end
endfn

; the last lines of what it wrote, as many as fit; each cut to the width
fn bx_text x:i64 y:i64 w:i64 h:i64
  t = static BXO
  n = bx(0)
  lh = F_MONO_LH
  rows = (h - 24) / lh
  one = static BXB
  one[0] = 48
  o1 = slice one 0 1
  cols = clamp((w - 32) / imax(dtw(F_MONO, o1), 1), 8, 120)
  ; back from the end: a line is at most cols letters
  e = n
  if e > 0
    if t[e - 1] == 10
      e -= 1
    end
  end
  at = e
  r = 0
  while r < rows
    c = 0
    while at > 0
      if t[at - 1] == 10 break
      at -= 1
      c += 1
    end
    r += imax((c + cols - 1) / cols, 1)
    if at == 0 break
    if r < rows
      at -= 1
    end
  end
  ty = y + 12
  bot = y + h - lh
  skip = imax(r - rows, 0)
  ln = static BXB
  while at < e
    k = 0
    while k < cols
      if at + k >= e break
      c = t[at + k]
      if c == 10 break
      if c < 32
        c = 32
      end
      if c > 126
        c = 63
      end
      ln[k] = c
      k += 1
    end
    if skip > 0
      skip -= 1
    else
      if ty <= bot
        if k != 0
          s = slice ln 0 k
          a = dt(F_MONO, x + 16, ty, s, th_ink())
        end
        ty += lh
      end
    end
    at += k
    if at < e
      if t[at] == 10
        at += 1
      end
    end
  end
endfn

fn app_draw win:i64 w:i64 h:i64
  appcard(0, 0, w, h)
  ink = th_ink()
  mut = th_muted()
  bx0 = 24
  yy = TITLEH + 18
  tile(21, bx0, yy, 44, PU_AMBER)
  n = bx(5)
  if n > 0
    nm = static BXNM
    n = imin(n, 48)
    s = slice nm 0 n
    a = dt(F_ROWT, bx0 + 58, yy, s, ink)
  else
    k = AT_BX_TITLE
    if bx(8) != 0
      k = AT_BX_SNAME
    end
    a = dk(F_ROWT, bx0 + 58, yy, k, ink)
  end
  bx_line(bx0 + 58, yy + 26)
  st = bx(1)
  if st == BXS_NONE
    a = dk(F_BODY, bx0, yy + 76, AT_BX_TRY, ink)
    btn(2, bx0, yy + 108, 240, AT_BX_SAMPLE)
    ret
  end
  btn(1, w - 24 - 120, yy + 4, 120, AT_BX_STOP)
  if st != BXS_RUN
    ux_off(w - 24 - 120, yy + 4, 120, 36, T_W_BOXDONE)
  end
  top = yy + 64
  ch = h - top - 52
  tries = wn_get(0)
  if tries != 0
    ; where it wanted to go, above the line that says what it has
    ch -= 24
    ic(60, bx0, h - 61, 18, pu_ink(PU_AMBER))
    a = 26 + dk(F_SMALL, bx0 + 26, h - 60, AT_BX_NET, ink)
    wa = static WNA
    n = wn_get(1)
    s = slice wa 0 n
    a += dt(F_SMALL, bx0 + a, h - 60, s, ink)
    if tries > 1
      a += dk(F_SMALL, bx0 + a, h - 60, AT_BX_NETN, mut)
      a += dnum(F_SMALL, bx0 + a, h - 60, tries, mut)
      a = dk(F_SMALL, bx0 + a, h - 60, AT_BX_NETT, mut)
    end
  end
  edged(bx0, top, w - 48, ch, 10)
  tip_area(1, bx0, top, w - 48, ch)
  ; the line being typed stands behind what the program wrote, with a mark where the next letter goes
  k0 = bx(0)
  k7 = bx(7)
  tl = bx(9)
  if st == BXS_RUN
    if tl + bx(12) != 0
      li = static BXL
      li[tl] = 95
      if k0 + tl + 1 <= BXO_N
        bx_put(li, tl + 1)
      end
    end
  end
  if bx(7) == 0
    if st == BXS_DONE
      a = dk(F_BODY, bx0 + 16, top + 14, AT_BX_QUIET, mut)
    end
  else
    bx_text(bx0, top, w - 48, ch)
  end
  bx_set(0, k0)
  bx_set(7, k7)
  bx_set(6, 0)
  k = AT_BX_SEALED
  if wf_asked(1) != 0
    k = AT_BX_ASKED
  end
  r = wh_root()
  if r != 0
    k = AT_BX_FOLDER
  end
  a = dk(F_SMALL, bx0, h - 36, k, mut)
  if r != 0
    b = static BXB
    n = vfs_name(r, b)
    s = slice b 0 n
    a = dt(F_SMALL, bx0 + a, h - 36, s, mut)
  end
endfn
