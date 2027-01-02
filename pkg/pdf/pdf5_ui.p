; pkg/pdf: the window. Tools, the page, the bar at its right, what lies over it (choosing a file, typing a name to sign with).
static PDF_NM 96
static PDF_OL 4096
static PDF_LS 16384
static PDF_B 512
static PDF_Q 96
; the places on this page where what is looked for stands: from, to (in the page's letters)
static PDF_MT 3200
; shapes already drawn into the window's sheet: zoom << 32 | where + 1, one for each thing of the page
static PDF_PC 208000
static PDF_RR 8192
static PDF_CR 1024
bytes PDF_P_HOME "/home/neo"
bytes PDF_P_DOCS "Documents"
bytes PDF_P_SERIF "serif"
bytes PDF_P_MONO "mono"
const PDF_MODE 64
const PDF_NOPEN 65
const PDF_OSEL 66
const PDF_OTOP 67
const PDF_READY 68
const PDF_CUR 69
const PDF_Z 70
const PDF_SY 71
const PDF_SXO 72
const PDF_INO 73
const PDF_NAMEN 74
const PDF_MSG 75
const PDF_QN 76
const PDF_FOCUS 77
const PDF_NMATCH 78
const PDF_MI 79
const PDF_VW 80
const PDF_VH 81
const PDF_GOTON 82
const PDF_LOADED 83
const PDF_BUD 84
const PDF_SHTOP 85
const PDF_FITW 86
const PDF_VX 87
const PDF_VY 88
const PDF_PGOK 89
const PDF_OX 90
const PDF_OY 91
const PDF_TGX 92
const PDF_TGY 93
const PDF_TGF 94
const PDF_TGS 95
const PDF_TGC 96
const PDF_TGN 97
const PDF_LCOL 98
const PDF_LX0 100
const PDF_TSUM 104

; ---------------------------------------------------------------- files
; 1 when file i is called something.pdf
fn pdf_fkind i:i64 -> i64
  b = static PDF_B
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  t = slice b 128 96
  n = vfs_name(i, t)
  if n < 5
    ret 0
  end
  if b[128 + n - 4] != 46
    ret 0
  end
  if tt_low(b[128 + n - 3]) != 112
    ret 0
  end
  if tt_low(b[128 + n - 2]) != 100
    ret 0
  end
  if tt_low(b[128 + n - 1]) != 102
    ret 0
  end
  ret 1
endfn

; ---------------------------------------------------------------- files
; the folder new documents go to: /home/neo/Documents
fn pdf_docs -> i64
  b = static PDF_B
  n = PDF_P_HOME.len
  for i 0 n
    b[i] = PDF_P_HOME(i)
  end
  s = slice b 0 n
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  n = PDF_P_DOCS.len
  for i 0 n
    b[i] = PDF_P_DOCS(i)
  end
  s = slice b 0 n
  d = vfs_find(home, s)
  if d == 0
    d = vfs_make(home, s, VKIND_DIR)
  end
  ret d
endfn

fn pdf_scan d:i64
  l = static PDF_LS
  o = static PDF_OL
  n = imin(vfs_list(d, l), 2000)
  k = pdf_g(PDF_NOPEN)
  for i 0 n
    f = l.u64[i]
    if pdf_fkind(f) != 0
      if k < 200
        o.u64[k] = f
        k += 1
      end
    end
  end
  pdf_s(PDF_NOPEN, k)
endfn

; every document in the home folder and the folders in it
fn pdf_find_docs
  l = static PDF_LS
  o = static PDF_OL
  pdf_s(PDF_NOPEN, 0)
  d = pdf_docs()
  if d == 0
    ret
  end
  home = vfs_parent(d)
  pdf_scan(d)
  pdf_scan(home)
  n = imin(vfs_list(home, l), 2000)
  m = 0
  for i 0 n
    f = l.u64[i]
    if vfs_kind(f) == VKIND_DIR
      if f != d
        if m < 24
          o.u64[220 + m] = f
          m += 1
        end
      end
    end
  end
  for i 0 m
    pdf_scan(o.u64[220 + i])
  end
  pdf_s(PDF_OTOP, 0)
  pdf_s(PDF_OSEL, 0)
endfn

; ---------------------------------------------------------------- what lies over the pages
fn pdf_card x:i64 y:i64 w:i64 h:i64
  rrect(x, y + 3, w, h, pk(14, 0x30121a, 60))
  rrect(x, y, w, h, pk(14, th_card(), 256))
  hit(99, x, y, w, h)
endfn

fn pdf_over_open x:i64 y:i64 w:i64 h:i64
  b = static PDF_B
  o = static PDF_OL
  cw2 = imin(w - 80, 720)
  cx = x + (w - cw2) / 2
  cy = y + 150
  ch = h - 200
  pdf_card(cx, cy, cw2, ch)
  dk(F_ROWT, cx + 24, cy + 20, AT_PDF_OPENT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_PDF_OPENH, th_muted())
  n = pdf_g(PDF_NOPEN)
  if n == 0
    dk(F_BODY, cx + 24, cy + 100, AT_PDF_NONE, th_muted())
  end
  rows = (ch - 150) / 40
  top = pdf_g(PDF_OTOP)
  sel = pdf_g(PDF_OSEL)
  for r 0 rows
    i = top + r
    if i < n
      ry = cy + 86 + r * 40
      on = 0
      if i == sel
        on = 1
      end
      row_bg(cx + 12, ry, cw2 - 24, 38, on)
      f = o.u64[i]
      file_icon(cx + 22, ry + 7, IC_FILE)
      t = slice b 0 96
      m = vfs_name(f, t)
      t = slice b 0 m
      dtf(F_BODY, cx + 58, ry + 8, t, fit(cw2 - 330, th_ink()))
      t = slice b 96 96
      m = vfs_path(vfs_parent(f), t)
      t = slice b 96 m
      dtf(F_SMALL, cx + cw2 - 250, ry + 10, t, fit(226, th_muted()))
      hit(200 + r, cx + 12, ry, cw2 - 24, 38)
    end
  end
  btn(60, cx + cw2 - 120, cy + ch - 52, 96, AT_PDF_CANCEL)
endfn


; ---------------------------------------------------------------- opening a file, showing a page
fn pdf_pxp v:i64 -> i64
  ret (v * pdf_g(PDF_Z) / 100) >> 16
endfn

; v 65536ths of a point in pixels at the zoom in force
fn pdf_px v:i64 -> i64
  if v < 0
    ret 0 - pdf_pxp(0 - v)
  end
  ret pdf_pxp(v)
endfn

; a * b / c for c > 0 and a, b of either sign
fn pdf_muldiv a:i64 b:i64 c:i64 -> i64
  neg = 0
  if a < 0
    a = 0 - a
    neg = 1 - neg
  end
  if b < 0
    b = 0 - b
    neg = 1 - neg
  end
  v = a * b / c
  if neg != 0
    ret 0 - v
  end
  ret v
endfn

; how far down the page can be moved
fn pdf_max_sy -> i64
  ret imax(pdf_px(pdf_g(PDF_PH)) + 24 - pdf_g(PDF_VH), 0)
endfn

; how far a page wider than the window can be moved sideways
fn pdf_max_sx -> i64
  ret imax(pdf_px(pdf_g(PDF_PX)) + 24 - pdf_g(PDF_VW), 0)
endfn

; the zoom at which the page is as wide as the window
fn pdf_fit_now
  if pdf_g(PDF_FITW) == 0
    ret
  end
  pw = pdf_g(PDF_PX) >> 16
  if pw <= 0
    ret
  end
  z = (pdf_g(PDF_VW) - 28) * 100 / pw
  pdf_s(PDF_Z, clamp(z, 25, 160))
endfn

; every place on this page where what is looked for stands
fn pdf_find_scan
  tx = static PDF_TX
  q = static PDF_Q
  mt = static PDF_MT
  qn = pdf_g(PDF_QN)
  nt = pdf_g(PDF_NT)
  k = 0
  sum = 0
  for i 0 nt
    sum += tx[i]
  end
  pdf_s(PDF_TSUM, sum)
  if qn > 0
    lim = nt - qn + 1
    i = 0
    while i < lim
      ok = 1
      for j 0 qn
        a = tx[i + j]
        b = q[j]
        if a < 128
          a = tt_low(a)
        end
        if b < 128
          b = tt_low(b)
        end
        if a != b
          ok = 0
          break
        end
      end
      if ok != 0
        if k < 200
          mt.u64[k * 2] = i
          mt.u64[k * 2 + 1] = i + qn
          k += 1
        end
        i += qn
      else
        i += 1
      end
    end
  end
  pdf_s(PDF_NMATCH, k)
  pdf_s(PDF_MI, 0)
endfn

fn pdf_show_page i:i64
  n = pdf_g(PDF_NPAGES)
  if n == 0
    ret
  end
  i = clamp(i, 0, n - 1)
  pdf_s(PDF_CUR, i)
  pdf_s(PDF_PGOK, pdf_page_read(i))
  pdf_s(PDF_SY, 0)
  pdf_s(PDF_SHTOP, 1 << 40)
  pdf_s(PDF_GOTON, 0)
  pdf_fit_now()
  pdf_find_scan()
  if pdf_g(PDF_PGOK) == 0
    pdf_s(PDF_MSG, AT_PDF_M_PARTLY)
  end
endfn

fn pdf_load ino:i64
  f = static PDF_F
  b = static PDF_NM
  wm = static PDF_WM
  um = static PDF_UM
  pdf_s(PDF_MODE, 0)
  pdf_s(PDF_FOCUS, 0)
  n = afs_size(ino)
  if n > 4000000
    pdf_s(PDF_MSG, AT_PDF_M_BIG)
    ret
  end
  if afs_read(ino, 0, f, n) != n
    pdf_s(PDF_MSG, AT_PDF_M_BAD)
    ret
  end
  pdf_s(PDF_LOADED, 0)
  pdf_s(PDF_SIGN, 0)
  pdf_s(PDF_FLEN, n)
  pdf_s(PDF_NFONT, 0)
  pdf_s(PDF_NPAGES, 0)
  pdf_s(PDF_ND, 0)
  pdf_s(PDF_NT, 0)
  for i 0 65536
    wm.u64[i] = 0
    um.u64[i] = 0
  end
  if pdf_tables() == 0
    pdf_s(PDF_MSG, AT_PDF_M_BAD)
    ret
  end
  if pdf_g(PDF_ENC) != 0
    pdf_s(PDF_MSG, AT_PDF_M_LOCK)
    ret
  end
  if pdf_pages() == 0
    pdf_s(PDF_MSG, AT_PDF_M_NOPAGE)
    ret
  end
  t = slice b 0 90
  m = vfs_name(ino, t)
  pdf_s(PDF_NAMEN, m)
  pdf_s(PDF_INO, ino)
  pdf_s(PDF_MSG, 0)
  pdf_s(PDF_LOADED, 1)
  pdf_s(PDF_FITW, 1)
  pdf_show_page(0)
endfn

; bring the match in turn into view
fn pdf_find_show
  d = static PDF_DL
  mt = static PDF_MT
  if pdf_g(PDF_NMATCH) == 0
    ret
  end
  at = mt.u64[pdf_g(PDF_MI) * 2]
  n = pdf_g(PDF_ND)
  for i 0 n
    o = i * 5
    if d.u64[o] & 255 == 1
      a = d.u64[o + 3]
      s = a & 0xffffffff
      if s + (a >> 32) > at
        y = pdf_px(d.u64[o + 2])
        pdf_s(PDF_SY, clamp(y - pdf_g(PDF_VH) / 3, 0, pdf_max_sy()))
        ret
      end
    end
  end
endfn

; the next place: further down this page, or on the first page after it that has one
fn pdf_find_next
  if pdf_g(PDF_QN) == 0
    ret
  end
  if pdf_g(PDF_LOADED) == 0
    ret
  end
  if pdf_g(PDF_MI) + 1 < pdf_g(PDF_NMATCH)
    pdf_s(PDF_MI, pdf_g(PDF_MI) + 1)
    pdf_find_show()
    ret
  end
  np = pdf_g(PDF_NPAGES)
  cur = pdf_g(PDF_CUR)
  lim = imin(np, 400)
  found = 0
  for k 1 lim
    pdf_show_page((cur + k) % np)
    if pdf_g(PDF_NMATCH) > 0
      found = 1
      break
    end
  end
  if found == 0
    pdf_show_page(cur)
    if pdf_g(PDF_NMATCH) == 0
      pdf_s(PDF_MSG, AT_PDF_M_NOTFOUND)
      ret
    end
  end
  pdf_s(PDF_MSG, 0)
  pdf_find_show()
endfn

; ---------------------------------------------------------------- drawing the page
; a box, as far as it lies in the part of the window that shows the page
fn pdf_d_box x:i64 y:i64 w:i64 h:i64 p:i64
  vx = pdf_g(PDF_VX)
  vy = pdf_g(PDF_VY)
  x1 = imin(x + w, vx + pdf_g(PDF_VW))
  y1 = imin(y + h, vy + pdf_g(PDF_VH))
  x = imax(x, vx)
  y = imax(y, vy)
  if x1 <= x
    ret
  end
  if y1 <= y
    ret
  end
  bud = pdf_g(PDF_BUD)
  if bud < 5
    ret
  end
  pdf_s(PDF_BUD, bud - 5)
  rrect(x, y, x1 - x, y1 - y, p)
endfn

; the words gathered for one run go to the screen
fn pdf_t_flush
  rr = static PDF_RR
  k = pdf_g(PDF_TGN)
  if k == 0
    ret
  end
  tt_flush()
  k4 = k * 4
  r = slice rr 0 k4
  sheet_run(pdf_g(PDF_TGX), pdf_g(PDF_TGY), pdf_g(PDF_TGC), r)
  pdf_s(PDF_BUD, pdf_g(PDF_BUD) - 6 - k / 2)
  pdf_s(PDF_TGN, 0)
  pdf_s(PDF_LCOL, 0 - 1)
endfn

; how much the letters of word i are moved together or apart so that it is as wide as the file says: in 1024ths
fn pdf_word_fit i:i64 fu:i64 spx:i64 -> i64
  d = static PDF_DL
  tx = static PDF_TX
  o = i * 5
  a = d.u64[o + 3]
  so = a & 0xffffffff
  n = a >> 32
  wd = d.u64[o] >> 32
  if wd == 0
    ret 1024
  end
  s = slice tx so n
  nat = tt_width64(fu, spx, s)
  if nat <= 0
    ret 1024
  end
  ret clamp(wd * pdf_g(PDF_Z) / 1600 * 1024 / nat, 800, 1280)
endfn

; word i of the page
fn pdf_d_word i:i64
  d = static PDF_DL
  tx = static PDF_TX
  rr = static PDF_RR
  o = i * 5
  kc = d.u64[o]
  a = d.u64[o + 3]
  b = d.u64[o + 4]
  so = a & 0xffffffff
  n = imin(a >> 32, 400)
  fu = b >> 32
  spx = clamp(pdf_px((b & 0xffffffff) + 32768), 4, 200)
  bx = pdf_g(PDF_OX) + pdf_px(d.u64[o + 1])
  by = pdf_g(PDF_OY) + pdf_px(d.u64[o + 2])
  vy = pdf_g(PDF_VY)
  if by < vy - 4
    ret
  end
  if by - spx > vy + pdf_g(PDF_VH)
    ret
  end
  if pdf_g(PDF_BUD) < 60
    ret
  end
  col = (kc >> 8) & 0xffffff
  if tt_plain() != 0
    s = slice tx so n
    tt_text(fu, spx, (clamp(bx, 0, 65535) << 16) | clamp(by, 0, 65535), s, col)
    pdf_s(PDF_BUD, pdf_g(PDF_BUD) - 8 - n / 8)
    ret
  end
  k = pdf_g(PDF_TGN)
  if k != 0
    same = 1
    if by != pdf_g(PDF_TGY)
      same = 0
    end
    if fu != pdf_g(PDF_TGF)
      same = 0
    end
    if spx != pdf_g(PDF_TGS)
      same = 0
    end
    if col != pdf_g(PDF_TGC)
      same = 0
    end
    if bx < pdf_g(PDF_TGX)
      same = 0
    end
    if k + n > 1800
      same = 0
    end
    if same == 0
      pdf_t_flush()
      k = 0
    end
  end
  if k == 0
    pdf_s(PDF_TGX, bx)
    pdf_s(PDF_TGY, by)
    pdf_s(PDF_TGF, fu)
    pdf_s(PDF_TGS, spx)
    pdf_s(PDF_TGC, col)
  end
  r = pdf_word_fit(i, fu, spx)
  pen = (bx - pdf_g(PDF_TGX)) * 64
  for j 0 n
    c = tx[so + j]
    at = tt_glyph(fu, spx, c)
    p = (pen + 32) >> 6
    if at >= 0
      if p < 32768
        rr.u32[k] = (at >> 3) | (p << 17)
        k += 1
      end
    end
    pen += (tt_adv(fu, spx, c) * r) >> 10
  end
  pdf_s(PDF_TGN, k)
endfn

; bring the line in cells PDF_LX0 on (x0, y0, x1, y1) into the box x 0 to w, y 0 to h. 0 when nothing of it is inside
fn pdf_clip_line w:i64 h:i64 -> i64
  x = static PDF_X
  for round 0 2
    for e 0 2
      ; e: which end is brought in; the other end is f
      a = PDF_LX0 + e * 2
      b = PDF_LX0 + 2 - e * 2
      ax = x.u64[a]
      ay = x.u64[a + 1]
      bx = x.u64[b]
      by = x.u64[b + 1]
      if ax < 0
        if bx <= 0
          ret 0
        end
        ay = ay + pdf_muldiv(0 - ax, by - ay, bx - ax)
        ax = 0
      end
      if ax > w
        if bx >= w
          ret 0
        end
        ay = ay + pdf_muldiv(ax - w, by - ay, ax - bx)
        ax = w
      end
      if ay < 0
        if by <= 0
          ret 0
        end
        ax = ax + pdf_muldiv(0 - ay, bx - ax, by - ay)
        ay = 0
      end
      if ay > h
        if by >= h
          ret 0
        end
        ax = ax + pdf_muldiv(ay - h, bx - ax, ay - by)
        ay = h
      end
      x.u64[a] = ax
      x.u64[a + 1] = ay
    end
  end
  ret 1
endfn

; line i of the page
fn pdf_d_line i:i64
  d = static PDF_DL
  o = i * 5
  kc = d.u64[o]
  col = (kc >> 8) & 0xffffff
  ox = pdf_g(PDF_OX)
  oy = pdf_g(PDF_OY)
  x0 = ox + pdf_px(d.u64[o + 1])
  y0 = oy + pdf_px(d.u64[o + 2])
  x1 = ox + pdf_px(d.u64[o + 3])
  y1 = oy + pdf_px(d.u64[o + 4])
  t = imax(pdf_px(kc >> 32), 1)
  if y0 == y1
    pdf_d_box(imin(x0, x1), y0 - t / 2, imax(x0, x1) - imin(x0, x1) + 1, t, pk(0, col, 256))
    ret
  end
  if x0 == x1
    pdf_d_box(x0 - t / 2, imin(y0, y1), t, imax(y0, y1) - imin(y0, y1) + 1, pk(0, col, 256))
    ret
  end
  vx = pdf_g(PDF_VX)
  vy = pdf_g(PDF_VY)
  pdf_s(PDF_LX0, x0 - vx)
  pdf_s(PDF_LX0 + 1, y0 - vy)
  pdf_s(PDF_LX0 + 2, x1 - vx)
  pdf_s(PDF_LX0 + 3, y1 - vy)
  if pdf_clip_line(pdf_g(PDF_VW) - 1, pdf_g(PDF_VH) - 1) == 0
    ret
  end
  bud = pdf_g(PDF_BUD)
  if bud < 10
    ret
  end
  if pdf_g(PDF_LCOL) != col
    ic_at(vx, vy, 24, col)
    pdf_s(PDF_LCOL, col)
    bud -= 5
  end
  ; in pieces: the desktop's lines are made for icons and lose their evenness when they are long
  ax = pdf_g(PDF_LX0)
  ay = pdf_g(PDF_LX0 + 1)
  dx = pdf_g(PDF_LX0 + 2) - ax
  dy = pdf_g(PDF_LX0 + 3) - ay
  m = imax(pdf_abs(dx), pdf_abs(dy)) / 100 + 1
  if bud < m * 5 + 5
    m = 1
  end
  for j 0 m
    ic_l(ax + pdf_muldiv(dx, j, m), ay + pdf_muldiv(dy, j, m), ax + pdf_muldiv(dx, j + 1, m), ay + pdf_muldiv(dy, j + 1, m))
  end
  pdf_s(PDF_BUD, bud - m * 5)
endfn

; a filled shape, row by row. first, m: its corners; cr: colour | rule << 24
fn pdf_d_rows first:i64 m:i64 cr:i64 sy0:i64 sy1:i64
  pp = static PDF_PP
  c = static PDF_CR
  ox = pdf_g(PDF_OX)
  oy = pdf_g(PDF_OY)
  z = pdf_g(PDF_Z)
  rule = cr >> 24
  ink = pk(0, cr & 0xffffff, 256)
  r0 = imax(imax(sy0, pdf_g(PDF_VY)), oy)
  r1 = imin(sy1, pdf_g(PDF_VY) + pdf_g(PDF_VH))
  e = first + m
  for r r0 r1
    if pdf_g(PDF_BUD) < 10
      break
    end
    yy = ((r - oy) * 65536 + 32768) * 100 / z
    n = 0
    start = first
    for j first e
      if pp.u64[j * 3] == 1
        start = j
      end
      k = j + 1
      if k >= e
        k = start
      else
        if pp.u64[k * 3] == 1
          k = start
        end
      end
      ya = pp.u64[j * 3 + 2]
      yb = pp.u64[k * 3 + 2]
      dir = 0
      if ya <= yy
        if yy < yb
          dir = 2
        end
      end
      if yb <= yy
        if yy < ya
          dir = 1
        end
      end
      if dir != 0
        xa = pp.u64[j * 3 + 1]
        xb = pp.u64[k * 3 + 1]
        xx = 0
        if dir == 2
          xx = xa + pdf_muldiv(yy - ya, xb - xa, yb - ya)
        else
          xx = xb + pdf_muldiv(yy - yb, xa - xb, ya - yb)
        end
        if n < 120
          c.u64[n] = ((xx + (1 << 40)) << 2) | dir
          n += 1
        end
      end
    end
    ; in order from the left
    for a 1 n
      v = c.u64[a]
      b = a
      while b > 0
        if c.u64[b - 1] <= v
          break
        end
        c.u64[b] = c.u64[b - 1]
        b -= 1
      end
      c.u64[b] = v
    end
    wind = 0
    xs = 0
    for a 0 n
      v = c.u64[a]
      xx = (v >> 2) - (1 << 40)
      was = wind
      if rule == 2
        wind = 1 - wind
      else
        if v & 3 == 2
          wind += 1
        else
          wind -= 1
        end
      end
      if was == 0
        xs = xx
      end
      if wind == 0
        pa = ox + pdf_px(xs)
        pb = ox + pdf_px(xx)
        pdf_d_box(pa, r, imax(pb - pa, 1), 1, ink)
      end
    end
  end
endfn

; shape i as a picture in the window's sheet, made when it is not there at this zoom. Returns where it is, or -1 when it
; is too large for that
fn pdf_shape_pic i:i64 first:i64 m:i64 -> i64
  pp = static PDF_PP
  pc = static PDF_PC
  px = static TTPX
  py = static TTPY
  pf = static TTPF
  pe = static TTPE
  d = static PDF_DL
  o = static TTO
  z = pdf_g(PDF_Z)
  have = pc.u64[i]
  if (have >> 32) == z
    if have & 0xffffffff != 0
      ret (have & 0xffffffff) - 1
    end
  end
  x0 = sar(d.u64[i * 5 + 3], 32)
  y0 = sar(d.u64[i * 5 + 3] << 32, 32)
  ; what is left of a whole pixel at the corner the picture hangs from, in 16ths
  fx = ((pdf_muldiv(x0, z, 100)) >> 12) & 15
  fy = ((pdf_muldiv(y0, z, 100)) >> 12) & 15
  nc = 0
  for j 0 m
    q = (first + j) * 3
    if pp.u64[q] == 1
      if j > 0
        if nc < 500
          pe.u64[nc] = j - 1
          nc += 1
        end
      end
    end
    px.u64[j] = (((pp.u64[q + 1] - x0) * z * 16 / 100) >> 16) + fx
    py.u64[j] = 0 - ((((pp.u64[q + 2] - y0) * z * 16 / 100) >> 16) + fy)
    pf[j] = 1
  end
  if nc >= 500
    ret 0 - 1
  end
  pe.u64[nc] = m - 1
  nc += 1
  tt_xs(TT_X_NP, m)
  tt_xs(TT_X_NC, nc)
  o.u64[0] = 0
  if tt_fit(16, 1, 0) == 0
    ret 0 - 1
  end
  tt_trace()
  tt_sum(0)
  o.u16[0] = tt_x(TT_X_W)
  o.u16[1] = tt_x(TT_X_H)
  o.u16[2] = tt_x(TT_X_BX) & 0xffff
  o.u16[3] = tt_x(TT_X_BY) & 0xffff
  at = tt_store(8 + tt_x(TT_X_W) * tt_x(TT_X_H))
  if at < 0
    ret 0 - 1
  end
  pc.u64[i] = (z << 32) | (at + 1)
  ret at
endfn

; shape i of the page
fn pdf_d_shape i:i64
  d = static PDF_DL
  rr = static PDF_RR
  o = i * 5
  kc = d.u64[o]
  first = d.u64[o + 1] & 0xffffffff
  m = d.u64[o + 1] >> 32
  x0 = sar(d.u64[o + 3], 32)
  y0 = sar(d.u64[o + 3] << 32, 32)
  sx0 = pdf_g(PDF_OX) + pdf_px(x0)
  sy0 = pdf_g(PDF_OY) + pdf_px(y0)
  sw = pdf_px(sar(d.u64[o + 4], 32)) + 3
  sh = pdf_px(sar(d.u64[o + 4] << 32, 32)) + 3
  vx = pdf_g(PDF_VX)
  vy = pdf_g(PDF_VY)
  if sy0 > vy + pdf_g(PDF_VH)
    ret
  end
  if sy0 + sh < vy
    ret
  end
  if sx0 > vx + pdf_g(PDF_VW)
    ret
  end
  if sx0 + sw < vx
    ret
  end
  col = (kc >> 8) & 0xffffff
  rule = (kc >> 32) & 3
  small = 0
  if rule == 1
    if m <= 2900
      if sw < 316
        if sw * sh < 100000
          if tt_plain() == 0
            small = 1
          end
        end
      end
    end
  end
  if small != 0
    at = pdf_shape_pic(i, first, m)
    if at >= 0
      if pdf_g(PDF_BUD) >= 8
        rr.u32[0] = at >> 3
        tt_flush()
        r = slice rr 0 4
        sheet_run(sx0, sy0, col, r)
        pdf_s(PDF_BUD, pdf_g(PDF_BUD) - 6)
      end
      ret
    end
  end
  pdf_d_rows(first, m, col | (rule << 24), sy0, sy0 + sh)
endfn

; the marks on what was found: the one in turn stronger than the others
fn pdf_d_marks
  d = static PDF_DL
  tx = static PDF_TX
  mt = static PDF_MT
  nm = pdf_g(PDF_NMATCH)
  if nm == 0
    ret
  end
  n = pdf_g(PDF_ND)
  mi = 0
  ox = pdf_g(PDF_OX)
  oy = pdf_g(PDF_OY)
  cur = pdf_g(PDF_MI)
  vy = pdf_g(PDF_VY)
  vh = pdf_g(PDF_VH)
  for i 0 n
    o = i * 5
    if d.u64[o] & 255 == 1
      a = d.u64[o + 3]
      so = a & 0xffffffff
      se = so + (a >> 32)
      ; matches that end before this word are done with
      while mi < nm
        if mt.u64[mi * 2 + 1] > so
          break
        end
        mi += 1
      end
      if mi >= nm
        break
      end
      k = mi
      while k < nm
        ms = mt.u64[k * 2]
        if ms >= se
          break
        end
        me = mt.u64[k * 2 + 1]
        b = d.u64[o + 4]
        fu = b >> 32
        spx = clamp(pdf_px((b & 0xffffffff) + 32768), 4, 200)
        by = oy + pdf_px(d.u64[o + 2])
        if by > vy - 4
          if by - spx < vy + vh
            r = pdf_word_fit(i, fu, spx)
            c0 = imax(ms, so) - so
            c1 = imin(me, se) - so
            s = slice tx so c0
            xa = (tt_width64(fu, spx, s) * r) >> 16
            s = slice tx so c1
            xb = (tt_width64(fu, spx, s) * r) >> 16
            bx = ox + pdf_px(d.u64[o + 1])
            al = 90
            if k == cur
              al = 150
            end
            pdf_d_box(bx + xa - 1, by - spx + spx / 8, xb - xa + 2, spx + spx / 8, pk(2, 0xffc400, al))
          end
        end
        k += 1
      end
    end
  end
endfn

; the page, in the part of the window from (x, y), w wide and h high
fn pdf_d_page x:i64 y:i64 w:i64 h:i64
  d = static PDF_DL
  pc = static PDF_PC
  sn = static PDF_SN
  pdf_s(PDF_VX, x)
  pdf_s(PDF_VY, y)
  pdf_s(PDF_VW, w)
  pdf_s(PDF_VH, h)
  pdf_fit_now()
  pw = pdf_px(pdf_g(PDF_PX))
  ph = pdf_px(pdf_g(PDF_PH))
  pdf_s(PDF_SY, clamp(pdf_g(PDF_SY), 0, pdf_max_sy()))
  pdf_s(PDF_SXO, clamp(pdf_g(PDF_SXO), 0, pdf_max_sx()))
  ox = x + imax((w - pw) / 2, 12) - pdf_g(PDF_SXO)
  oy = y + 12 - pdf_g(PDF_SY)
  pdf_s(PDF_OX, ox)
  pdf_s(PDF_OY, oy)
  pdf_s(PDF_BUD, 7300)
  pdf_s(PDF_TGN, 0)
  pdf_s(PDF_LCOL, 0 - 1)
  n = pdf_g(PDF_ND)
  ; a sheet begun again has lost the shapes that were in it
  if tt_x(TT_X_TOP) < pdf_g(PDF_SHTOP)
    for i 0 n
      pc.u64[i] = 0
    end
  end
  pdf_d_box(ox + 2, oy + 3, pw, ph, pk(0, 0x30121a, 50))
  pdf_d_box(ox, oy, pw, ph, pk(0, 0xffffff, 256))
  sheet_clip(x, y, w, h)
  for i 0 n
    o = i * 5
    kc = d.u64[o]
    k = kc & 255
    if k == 1
      pdf_d_word(i)
    else
      pdf_t_flush()
      if k == 2
        bx = ox + pdf_px(d.u64[o + 1])
        by = oy + pdf_px(d.u64[o + 2])
        bw = imax(ox + pdf_px(d.u64[o + 1] + d.u64[o + 3]) - bx, 1)
        bh = imax(oy + pdf_px(d.u64[o + 2] + d.u64[o + 4]) - by, 1)
        pdf_d_box(bx, by, bw, bh, pk(0, (kc >> 8) & 0xffffff, 256))
      end
      if k == 3
        pdf_d_line(i)
      end
      if k == 4
        bx = ox + pdf_px(d.u64[o + 1])
        by = oy + pdf_px(d.u64[o + 2])
        bw = pdf_px(d.u64[o + 3])
        bh = pdf_px(d.u64[o + 4])
        pdf_d_box(bx, by, bw, bh, pk(0, 0xd9dce3, 256))
        pdf_d_box(bx + 1, by + 1, bw - 2, bh - 2, pk(0, 0xeef0f4, 256))
        if bw > 80
          if bh > 30
            if by + bh / 2 > y + 10
              if by + bh / 2 < y + h - 10
                dk(F_SMALL, bx + bw / 2 - dkw(F_SMALL, AT_PDF_PICTURE) / 2, by + bh / 2 - 8, AT_PDF_PICTURE, 0x7a8090)
                pdf_s(PDF_BUD, pdf_g(PDF_BUD) - 8)
              end
            end
          end
        end
      end
      if k == 5
        pdf_d_shape(i)
      end
    end
  end
  pdf_t_flush()
  pdf_d_marks()
  ; the name being placed
  if pdf_g(PDF_SIGN) == 2
    if pdf_g(PDF_SGP) == pdf_g(PDF_CUR)
      sx = ox + pdf_px(pdf_g(PDF_SGX))
      sy = oy + pdf_px(pdf_g(PDF_SGY))
      if sy > y + 10
        if sy < y + h
          m = pdf_g(PDF_SNN)
          s = slice sn 0 m
          tt_text(pdf_g(PDF_SGF), clamp(pdf_px(PDF_SGSIZE << 16), 6, 200), (clamp(sx, 0, 65535) << 16) | sy, s, 0x17246b)
        end
      end
    end
  end
  sheet_clip(0, 0, 0, 0)
  pdf_s(PDF_SHTOP, tt_x(TT_X_TOP))
endfn

; ---------------------------------------------------------------- the rest of the window
; where everything is (apps/frame.p): the tools, 1 the page, 2 the foot; 3 the search among the tools
fn pdf_tree
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 0)
  i = fm_tools()
  el_pad(i, 4, 2, 1)
  i = fm_word_tool(10, 80, 1 << 16 | AT_PDF_OPEN, 0)
  fm_gap(1)
  i = fm_word_tool(11, 66, 85 << 16 | AT_PDF_BACK, 0)
  i = fm_word_tool(12, 66, 86 << 16 | AT_PDF_NEXT, 0)
  fm_gap(2)
  i = fm_tool(13, 40, 58 << 16)
  el(i, EC_RANK, 4)
  i = fm_tool(14, 40, 83 << 16)
  el(i, EC_RANK, 4)
  i = fm_word_tool(15, 96, 59 << 16 | AT_PDF_FIT, pdf_g(PDF_FITW))
  el(i, EC_RANK, 5)
  fm_gap(3)
  i = fm_part(3, 130, 230, 36)
  el(i, EC_GROW, 1)
  el(i, EC_MAXW, 300)
  el(i, EC_RANK, 3)
  i = fm_word_tool(17, 64, 19 << 16 | AT_PDF_FIND, 0)
  el(i, EC_RANK, 6)
  fm_gap(4)
  i = fm_word_tool(18, 70, 28 << 16 | AT_PDF_SIGN, imin(pdf_g(PDF_SIGN), 1))
  if pdf_g(PDF_SIGN) == 2
    i = fm_word_tool(19, 170, 34 << 16 | AT_PDF_SAVESIGN, 1)
  end
  el_close()
  i = fm_part(1, 200, 600, 60)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = fm_part(2, 200, 600, 30)
  el(i, EC_GROW, 1)
  el_close()
endfn
fn pdf_tools win:i64
  fm_draw(A_PDF, win)
  i = fm_at(3)
  if fm_w(i) != 0
    q = static PDF_Q
    n = pdf_g(PDF_QN)
    s = slice q 0 n
    sfield(fm_x(i), fm_y(i), fm_w(i), s, sel_flag(pdf_g(PDF_FOCUS), 1))
    hit(16, fm_x(i), fm_y(i), fm_w(i), 36)
  end
endfn

; typing the name to sign with
fn pdf_over_sign x:i64 y:i64 w:i64 h:i64
  b = static PDF_SN
  cx = x + (w - 520) / 2
  cy = y + 190
  pdf_card(cx, cy, 520, 210)
  dk(F_ROWT, cx + 24, cy + 20, AT_PDF_SIGNT, th_ink())
  dk(F_SMALL, cx + 24, cy + 54, AT_PDF_SIGNH, th_muted())
  n = pdf_g(PDF_SNN)
  s = slice b 0 n
  tfield(cx + 24, cy + 90, 472, s, 1)
  hit(61, cx + 24, cy + 90, 472, 36)
  btn(63, cx + 296, cy + 150, 96, AT_PDF_CANCEL)
  hot_set(1)
  btn(62, cx + 400, cy + 150, 96, AT_PDF_PLACE)
endfn

fn pdf_mirror win:i64
  as_set(win, 0, pdf_g(PDF_NPAGES))
  as_set(win, 1, pdf_g(PDF_CUR))
  as_set(win, 2, pdf_g(PDF_ND))
  as_set(win, 3, pdf_g(PDF_NT))
  as_set(win, 4, pdf_g(PDF_Z))
  as_set(win, 5, pdf_g(PDF_MODE))
  as_set(win, 6, pdf_g(PDF_NMATCH))
  as_set(win, 7, pdf_g(PDF_MI))
  as_set(win, 8, pdf_g(PDF_SIGN))
  as_set(win, 9, pdf_g(PDF_LOADED))
  as_set(win, 10, pdf_g(PDF_INO))
  as_set(win, 11, pdf_g(PDF_NOPEN))
  as_set(win, 12, pdf_g(PDF_TSUM))
  as_set(win, 13, pdf_g(PDF_NIMG))
  as_set(win, 14, pdf_g(PDF_NFONT))
  as_set(win, 15, pdf_g(PDF_SY))
  as_set(win, 16, pdf_g(PDF_FOCUS))
  as_set(win, 17, pdf_g(PDF_NPP))
  as_set(win, 18, pdf_g(PDF_SXO))
endfn

fn pdf_draw win:i64 x:i64 y:i64 w:i64 h:i64
  nm = static PDF_NM
  tt_frame()
  if pdf_g(PDF_READY) != 1
    dk(F_BODY, x + 24, y + 70, AT_PDF_M_NOFONT, th_ink())
    ret
  end
  pdf_tree()
  fm_solve(A_PDF, x, y + TITLEH, w, h - TITLEH)
  i = fm_at(1)
  vy = fm_y(i) + 4
  vh = imax(fm_h(i) - 4, 40)
  rrect(x, vy, w, vh, pk(0, th_line(), 120))
  mut = th_muted()
  if pdf_g(PDF_LOADED) != 0
    pdf_d_page(x, vy, w - 14, vh)
    hit(5, x, vy, w - 14, vh)
    ; the bar at the right: where in the page the window is
    all = pdf_max_sy() + vh
    th = imax(vh * vh / imax(all, 1), 30)
    ty = vy + (vh - th) * pdf_g(PDF_SY) / imax(pdf_max_sy(), 1)
    track(x + w - 11, vy + 4, 7, vh - 8, 3)
    rrect(x + w - 11, clamp(ty, vy + 4, vy + vh - th), 7, imin(th, vh - 8), pk(3, th_ink(), 90))
    hit(30, x + w - 14, vy, 14, imax(ty - vy, 1))
    hit(31, x + w - 14, ty + th, 14, imax(vy + vh - ty - th, 1))
  else
    dk(F_H2, x + w / 2 - dkw(F_H2, AT_PDF_EMPTYT) / 2, vy + vh / 2 - 60, AT_PDF_EMPTYT, th_ink())
    dk(F_BODY, x + w / 2 - dkw(F_BODY, AT_PDF_EMPTYH) / 2, vy + vh / 2 - 18, AT_PDF_EMPTYH, mut)
    hot_set(1)
    btn(10, x + w / 2 - 60, vy + vh / 2 + 24, 120, AT_PDF_OPEN)
  end
  pdf_tools(win)
  i = fm_at(2)
  ; the foot
  tx = x + 16
  fy = fm_y(i) + 7
  if fm_w(i) == 0
    fy = y + h
  end
  if pdf_g(PDF_LOADED) != 0
    if pdf_g(PDF_GOTON) != 0
      tx += dk(F_SMALL, tx, fy, AT_PDF_GOTO, th_ink()) + 5
      tx += dnum(F_SMALL, tx, fy, pdf_g(PDF_GOTON), th_ink()) + 20
    else
      tx += dk(F_SMALL, tx, fy, AT_PDF_PAGE, mut) + 5
      tx += dnum(F_SMALL, tx, fy, pdf_g(PDF_CUR) + 1, mut) + 5
      tx += dk(F_SMALL, tx, fy, AT_PDF_OF, mut) + 5
      tx += dnum(F_SMALL, tx, fy, pdf_g(PDF_NPAGES), mut) + 20
    end
    tx += dnum(F_SMALL, tx, fy, pdf_g(PDF_Z), mut)
    tx += dk(F_SMALL, tx, fy, AT_PDF_PCT, mut) + 20
    n = pdf_g(PDF_NAMEN)
    s = slice nm 0 n
    tx += dtf(F_SMALL, tx, fy, s, fit(260, mut)) + 20
    if pdf_g(PDF_QN) != 0
      k = pdf_g(PDF_NMATCH)
      if k != 0
        tx += dnum(F_SMALL, tx, fy, pdf_g(PDF_MI) + 1, mut) + 5
        tx += dk(F_SMALL, tx, fy, AT_PDF_OF, mut) + 5
      end
      tx += dnum(F_SMALL, tx, fy, k, mut) + 5
      tx += dk(F_SMALL, tx, fy, AT_PDF_ONPAGE, mut)
    end
  end
  k = pdf_g(PDF_MSG)
  if k != 0
    dkr(F_SMALL, x + w - 16, fy, k, th_ink())
  end
  m = pdf_g(PDF_MODE)
  if m == 1
    pdf_over_open(x, y, w, h)
  end
  if m == 4
    pdf_over_sign(x, y, w, h)
  end
endfn

; ---------------------------------------------------------------- moving about
fn pdf_zoom z:i64
  pdf_s(PDF_FITW, 0)
  old = pdf_g(PDF_Z)
  z = clamp(z, 25, 400)
  pdf_s(PDF_Z, z)
  pdf_s(PDF_SY, clamp(pdf_g(PDF_SY) * z / imax(old, 1), 0, pdf_max_sy()))
endfn

; down (dir 1) or up (dir -1) by `by` pixels; at the end of the page on to the next, at its top back to the one before
fn pdf_move dir:i64 by:i64
  sy = pdf_g(PDF_SY)
  cur = pdf_g(PDF_CUR)
  if dir > 0
    if sy >= pdf_max_sy()
      if cur + 1 < pdf_g(PDF_NPAGES)
        pdf_show_page(cur + 1)
      end
      ret
    end
    pdf_s(PDF_SY, imin(sy + by, pdf_max_sy()))
    ret
  end
  if sy == 0
    if cur > 0
      pdf_show_page(cur - 1)
      pdf_s(PDF_SY, pdf_max_sy())
    end
    ret
  end
  pdf_s(PDF_SY, imax(sy - by, 0))
endfn

; save the file with the name on it under "... -signed.pdf" beside it, and show that
fn pdf_sign_save
  f = static PDF_F
  b = static PDF_NM
  ino = pdf_g(PDF_INO)
  if ino == 0
    ret
  end
  e = pdf_sign_write()
  if e == 0
    pdf_s(PDF_MSG, AT_PDF_M_CANT)
    ret
  end
  ; the name: without .pdf, and without an earlier -signed
  n = pdf_g(PDF_NAMEN)
  if n > 4
    n -= 4
  end
  if n > 7
    if b[n - 7] == 45
      if b[n - 6] == 115
        if b[n - 1] == 100
          n -= 7
        end
      end
    end
  end
  n = imin(n, 70)
  o = PDF_W_SIGNED & 65535
  m = PDF_W_SIGNED >> 16
  for i 0 m
    b[n + i] = PDF_WL(o + i)
  end
  n += m
  dir = vfs_parent(ino)
  s = slice b 0 n
  to = vfs_find(dir, s)
  if to == 0
    to = vfs_make(dir, s, VKIND_FILE)
  end
  if to == 0
    pdf_s(PDF_MSG, AT_PDF_M_FULL)
    ret
  end
  if afs_put(to, f, e) == 0
    pdf_s(PDF_MSG, AT_PDF_M_FULL)
    ret
  end
  cur = pdf_g(PDF_CUR)
  sy = pdf_g(PDF_SY)
  fitw = pdf_g(PDF_FITW)
  z = pdf_g(PDF_Z)
  pdf_load(to)
  if pdf_g(PDF_LOADED) != 0
    pdf_s(PDF_FITW, fitw)
    pdf_s(PDF_Z, z)
    pdf_show_page(cur)
    pdf_s(PDF_SY, sy)
    pdf_s(PDF_MSG, AT_PDF_M_SAVED)
  end
endfn

; ---------------------------------------------------------------- the mouse
fn pdf_click win:i64 hit:i64 x:i64 y:i64
  pdf_click2(hit, x, y)
  pdf_mirror(win)
endfn

fn pdf_click2 hit:i64 x:i64 y:i64
  o = static PDF_OL
  if pdf_g(PDF_READY) != 1
    ret
  end
  mode = pdf_g(PDF_MODE)
  if hit == 99
    ret
  end
  if mode == 1
    if hit >= 200
      if hit < 300
        i = pdf_g(PDF_OTOP) + hit - 200
        if i < pdf_g(PDF_NOPEN)
          pdf_load(o.u64[i])
        end
        ret
      end
    end
    pdf_s(PDF_MODE, 0)
    ret
  end
  if mode == 4
    if hit == 61
      ret
    end
    if hit == 62
      pdf_place()
      ret
    end
    pdf_s(PDF_MODE, 0)
    ret
  end
  pdf_s(PDF_MSG, 0)
  pdf_s(PDF_GOTON, 0)
  if hit == 16
    pdf_s(PDF_FOCUS, 1)
    ret
  end
  pdf_s(PDF_FOCUS, 0)
  if hit == 10
    pdf_find_docs()
    pdf_s(PDF_MODE, 1)
    ret
  end
  if pdf_g(PDF_LOADED) == 0
    ret
  end
  cur = pdf_g(PDF_CUR)
  if hit == 11
    pdf_show_page(cur - 1)
  end
  if hit == 12
    pdf_show_page(cur + 1)
  end
  if hit == 13
    pdf_zoom(pdf_g(PDF_Z) * 4 / 5)
  end
  if hit == 14
    pdf_zoom(pdf_g(PDF_Z) * 5 / 4)
  end
  if hit == 15
    pdf_s(PDF_FITW, 1)
    pdf_fit_now()
  end
  if hit == 17
    pdf_find_next()
  end
  if hit == 18
    if pdf_g(PDF_SIGN) != 0
      pdf_s(PDF_SIGN, 0)
    else
      pdf_s(PDF_MODE, 4)
    end
  end
  if hit == 19
    if pdf_g(PDF_SIGN) == 2
      pdf_sign_save()
    end
  end
  if hit == 30
    pdf_move(0 - 1, pdf_g(PDF_VH) * 4 / 5)
  end
  if hit == 31
    pdf_move(1, pdf_g(PDF_VH) * 4 / 5)
  end
  if hit == 5
    if pdf_g(PDF_SIGN) != 0
      z = pdf_g(PDF_Z)
      px = (x - pdf_g(PDF_OX)) * 6553600 / z
      py = (y - pdf_g(PDF_OY)) * 6553600 / z
      if px >= 0
        if py >= 0
          if px < pdf_g(PDF_PX)
            if py < pdf_g(PDF_PH)
              pdf_s(PDF_SGX, px)
              pdf_s(PDF_SGY, py)
              pdf_s(PDF_SGP, cur)
              pdf_s(PDF_SIGN, 2)
              pdf_s(PDF_MSG, AT_PDF_M_PLACED)
            end
          end
        end
      end
    end
  end
endfn

; the name is typed: now a click on the page places it
fn pdf_place
  if pdf_g(PDF_SNN) == 0
    pdf_s(PDF_MSG, AT_PDF_M_NAME)
    ret
  end
  pdf_s(PDF_MODE, 0)
  pdf_s(PDF_SIGN, 1)
  pdf_s(PDF_SGF, tt_pick(pdf_g(PDF_FAM + 1), 2))
  pdf_s(PDF_MSG, AT_PDF_M_CLICK)
endfn

; ---------------------------------------------------------------- the keys
; a key for a one-line field of at most max letters: text in b, its length in cell k
fn pdf_field b:buf k:i64 c:i64 max:i64
  pdf_s(k, ln_edit(b, pdf_g(k), max, c))
endfn

fn pdf_key_over mode:i64 c:i64
  o = static PDF_OL
  sn = static PDF_SN
  if c == 27
    pdf_s(PDF_MODE, 0)
    ret
  end
  if mode == 1
    n = pdf_g(PDF_NOPEN)
    sel = pdf_g(PDF_OSEL)
    if c == 202
      sel = imax(sel - 1, 0)
    end
    if c == 203
      sel = imin(sel + 1, imax(n - 1, 0))
    end
    pdf_s(PDF_OSEL, sel)
    top = pdf_g(PDF_OTOP)
    if sel < top
      top = sel
    end
    if sel > top + 9
      top = sel - 9
    end
    pdf_s(PDF_OTOP, top)
    if c == 13
      if sel < n
        pdf_load(o.u64[sel])
      end
    end
  end
  if mode == 4
    if c == 13
      pdf_place()
      ret
    end
    pdf_s(PDF_MSG, 0)
    pdf_field(sn, PDF_SNN, c, 60)
  end
endfn

fn pdf_key win:i64 c:i64 mods:i64
  pdf_key2(c, mods)
  pdf_mirror(win)
endfn

fn pdf_key2 c:i64 mods:i64
  q = static PDF_Q
  if pdf_g(PDF_READY) != 1
    ret
  end
  mode = pdf_g(PDF_MODE)
  if mode != 0
    pdf_key_over(mode, c)
    ret
  end
  pdf_s(PDF_MSG, 0)
  if pdf_g(PDF_FOCUS) == 1
    if ln_takes(c) != 0
      n = pdf_g(PDF_QN)
      pdf_field(q, PDF_QN, c, 60)
      if (pdf_g(PDF_QN) - n) | either(c, 8, 127) | (mods & 4 ^ 4) != 0
        pdf_find_scan()
        pdf_find_show()
      end
      ret
    end
  end
  if mods & 4 != 0
    if c < 128
      c = tt_low(c)
    end
    if c == 111
      pdf_find_docs()
      pdf_s(PDF_MODE, 1)
    end
    if c == 102
      pdf_s(PDF_FOCUS, 1)
    end
    ret
  end
  if pdf_g(PDF_FOCUS) == 1
    if c == 27
      pdf_s(PDF_FOCUS, 0)
      ret
    end
    if c == 13
      pdf_find_next()
      ret
    end
    if c == 9
      pdf_s(PDF_FOCUS, 0)
      ret
    end
    ret
  end
  if pdf_g(PDF_LOADED) == 0
    ret
  end
  cur = pdf_g(PDF_CUR)
  if c >= 48
    if c <= 57
      pdf_s(PDF_GOTON, imin(pdf_g(PDF_GOTON) * 10 + c - 48, 99999))
      ret
    end
  end
  if c == 13
    g = pdf_g(PDF_GOTON)
    if g != 0
      pdf_show_page(g - 1)
    end
    ret
  end
  pdf_s(PDF_GOTON, 0)
  if c == 27
    pdf_s(PDF_SIGN, 0)
  end
  if c == 203
    pdf_move(1, 80)
  end
  if c == 202
    pdf_move(0 - 1, 80)
  end
  if c == 32
    pdf_move(1, pdf_g(PDF_VH) * 4 / 5)
  end
  if c == 8
    pdf_move(0 - 1, pdf_g(PDF_VH) * 4 / 5)
  end
  ; left and right: a page wider than the window moves, any other gives way to its neighbour
  wide = pdf_max_sx()
  if c == 201
    if wide > 0
      pdf_s(PDF_SXO, imin(pdf_g(PDF_SXO) + 80, wide))
    else
      pdf_show_page(cur + 1)
    end
  end
  if c == 200
    if wide > 0
      pdf_s(PDF_SXO, imax(pdf_g(PDF_SXO) - 80, 0))
    else
      pdf_show_page(cur - 1)
    end
  end
  if c == 208
    pdf_show_page(0)
  end
  if c == 43
    pdf_zoom(pdf_g(PDF_Z) * 5 / 4)
  end
  if c == 61
    pdf_zoom(pdf_g(PDF_Z) * 5 / 4)
  end
  if c == 45
    pdf_zoom(pdf_g(PDF_Z) * 4 / 5)
  end
  if c == 119
    pdf_s(PDF_FITW, 1)
    pdf_fit_now()
  end
endfn

; ---------------------------------------------------------------- the window's life
fn pdf_init win:i64
  x = static PDF_X
  b = static PDF_B
  for i 0 512
    x.u64[i] = 0
  end
  tt_load_all()
  if tt_families() == 0
    ret
  end
  s = slice b 0 0
  pdf_s(PDF_FAM, tt_fam_like(s))
  for i 0 5
    b[i] = PDF_P_SERIF(i)
  end
  s = slice b 0 5
  pdf_s(PDF_FAM + 1, tt_fam_like(s))
  for i 0 4
    b[i] = PDF_P_MONO(i)
  end
  s = slice b 0 4
  pdf_s(PDF_FAM + 2, tt_fam_like(s))
  pdf_s(PDF_Z, 100)
  pdf_s(PDF_FITW, 1)
  pdf_s(PDF_VW, 1026)
  pdf_s(PDF_VH, 650)
  pdf_s(PDF_READY, 1)
  pdf_mirror(win)
endfn

fn pdf_open win:i64 ino:i64
  if pdf_g(PDF_READY) != 1
    ret
  end
  if vfs_kind(ino) == VKIND_FILE
    pdf_load(ino)
  end
  pdf_mirror(win)
endfn

; what is there again when it is opened the next time (apps/keep.p): the file, the page and how it stood
fn pdf_kept win:i64
  if pdf_g(PDF_READY) != 1
    kp_none()
    ret
  end
  if kp_ver(1) == 0
    ret
  end
  f = 0
  if pdf_g(PDF_LOADED) == 1
    f = pdf_g(PDF_INO)
  end
  ino = kp_file(f)
  p = kp_word(pdf_g(PDF_CUR))
  z = kp_in(pdf_g(PDF_Z), 10, 1600)
  w = kp_in(pdf_g(PDF_FITW), 0, 1)
  y = kp_word(pdf_g(PDF_SY))
  if kp_back() == 0
    if ino == 0
      kp_none()
    end
    ret
  end
  if ino == 0
    ret
  end
  pdf_load(ino)
  if pdf_g(PDF_LOADED) == 1
    pdf_s(PDF_Z, z)
    pdf_s(PDF_FITW, w)
    pdf_show_page(p)
    pdf_s(PDF_SY, clamp(y, 0, pdf_max_sy()))
  end
  pdf_mirror(win)
endfn
