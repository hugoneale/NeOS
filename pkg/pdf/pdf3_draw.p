; pkg/pdf: what a page shows. The page's instructions are read once into a list of things to draw: words (each at the place the
; file gives it, in the face that stands in for its font), filled boxes, lines, and boxes where pictures are. Places are in
; 65536ths of a point, y down from the top of the page.
static PDF_DL 1048576
const PDF_DMAX 26000
static PDF_TX 262144
const PDF_TMAX 262000
; the graphics state: 0-5 the matrix, 6 fill colour, 7 line colour, 8 line width, 9 font, 10 size; and the stack of saved ones
static PDF_GS 128
static PDF_GK 8192
; the text state: 0-5 the text matrix, 6-11 the line's matrix, 12 leading, 13 letter spacing, 14 word spacing, 15 stretch
static PDF_TS_ 256
; operands: numbers, and the pieces of an array (kind, value)
static PDF_OP 512
static PDF_AE 32768
; the path: kind (1 move, 2 line, 3 box, 4 close), x, y, and for a box its far corner
static PDF_PA 262144
; the corners of filled shapes: kind (1 where an outline starts, 2 a corner), x, y
static PDF_PP 393216
const PDF_PPMAX 16000
const PDF_ND 24
const PDF_NT 25
const PDF_NOP 26
const PDF_NAE 27
const PDF_NPA 28
const PDF_GD 29
const PDF_PH 30
const PDF_RUNX 31
const PDF_RUNY 32
const PDF_RUNO 33
const PDF_RUNS 34
const PDF_LSTR 35
const PDF_LSTRN 36
const PDF_LNAME 37
const PDF_PX 38
const PDF_PY 39
const PDF_FORMS 40
const PDF_NIMG 41
const PDF_NPP 43
const PDF_SUBX 44
const PDF_SUBY 45

fn pdf_gs k:i64 -> i64
  g = static PDF_GS
  ret g.u64[k]
endfn

fn pdf_gss k:i64 v:i64
  g = static PDF_GS
  g.u64[k] = v
endfn

fn pdf_ts k:i64 -> i64
  t = static PDF_TS_
  ret t.u64[k]
endfn

fn pdf_tss k:i64 v:i64
  t = static PDF_TS_
  t.u64[k] = v
endfn

fn pdf_op i:i64 -> i64
  o = static PDF_OP
  ret o.u64[i]
endfn

fn pdf_m a:i64 b:i64 -> i64
  ret sar(a * b, 16)
endfn

; one thing more to draw
fn pdf_emit kc:i64 x:i64 y:i64 a:i64 b:i64
  d = static PDF_DL
  n = pdf_g(PDF_ND)
  if n >= PDF_DMAX
    ret
  end
  o = n * 5
  d.u64[o] = kc
  d.u64[o + 1] = x
  d.u64[o + 2] = y
  d.u64[o + 3] = a
  d.u64[o + 4] = b
  pdf_s(PDF_ND, n + 1)
endfn

; the point (x, y) through the matrix: its x, or with which = 1 its y counted down from the top of the page
fn pdf_pt x:i64 y:i64 which:i64 -> i64
  if which == 0
    ret pdf_m(x, pdf_gs(0)) + pdf_m(y, pdf_gs(2)) + pdf_gs(4)
  end
  ret pdf_g(PDF_PH) - (pdf_m(x, pdf_gs(1)) + pdf_m(y, pdf_gs(3)) + pdf_gs(5))
endfn

; how much the matrix enlarges: the length of what it makes of one step up
fn pdf_scale -> i64
  c = pdf_gs(2)
  d = pdf_gs(3)
  ret pdf_isqrt(pdf_m(c, c) + pdf_m(d, d))
endfn

; the root of a number in 65536ths
fn pdf_isqrt v:i64 -> i64
  if v <= 0
    ret 0
  end
  n = v << 16
  x = n
  y = (x + 1) / 2
  while y < x
    x = y
    y = (x + n / x) / 2
  end
  ret x
endfn

; ---------------------------------------------------------------- words
; the word being gathered ends: into the list
fn pdf_run_end
  o = pdf_g(PDF_RUNO)
  n = pdf_g(PDF_NT) - o
  if n <= 0
    ret
  end
  t = static PDF_TX
  f = pdf_gs(9)
  size = pdf_g(PDF_RUNS)
  if size > 0x7fffffff
    size = 0x7fffffff
  end
  ; how wide the file takes the word to be, in 1024ths of a point (0: not known, as for text that does not run level)
  wd = sar(pdf_pt(pdf_ts(4), pdf_ts(5), 0) - pdf_g(PDF_RUNX), 6)
  wd = clamp(wd, 0, 0xffffff)
  pdf_emit(1 | (pdf_gs(6) << 8) | (wd << 32), pdf_g(PDF_RUNX), pdf_g(PDF_RUNY), o | (n << 32), size | (pdf_ft(f, 2) << 32))
  ; a space between this word and the next, for searching
  if pdf_g(PDF_NT) < PDF_TMAX
    t[pdf_g(PDF_NT)] = 32
    pdf_s(PDF_NT, pdf_g(PDF_NT) + 1)
  end
  pdf_s(PDF_RUNO, pdf_g(PDF_NT))
endfn

; move the text place tx (65536ths, in text space) along the line
fn pdf_advance tx:i64
  pdf_tss(4, pdf_ts(4) + pdf_m(tx, pdf_ts(0)))
  pdf_tss(5, pdf_ts(5) + pdf_m(tx, pdf_ts(1)))
endfn

; show the n bytes at o of the pool of strings
fn pdf_show o:i64 n:i64
  st = static PDF_STR
  t = static PDF_TX
  f = pdf_gs(9)
  size = pdf_gs(10)
  two = pdf_ft(f, 1)
  i = 0
  while i < n
    c = st[o + i]
    i += 1
    if two != 0
      if i < n
        c = (c << 8) | st[o + i]
        i += 1
      end
    end
    v = pdf_letter(f, c)
    w = pdf_cwidth(f, c)
    tx = (w * size) / 1000 + pdf_ts(13)
    isspace = 0
    if v == 32
      isspace = 1
    end
    if v == 0
      isspace = 1
    end
    if c == 32
      if two == 0
        tx += pdf_ts(14)
      end
    end
    tx = tx * pdf_ts(15) / 100
    if isspace != 0
      pdf_run_end()
    else
      if pdf_g(PDF_NT) == pdf_g(PDF_RUNO)
        ; a word starts here: where the text matrix and the page's matrix put it, and how large they make it
        ex = pdf_ts(4)
        ey = pdf_ts(5)
        pdf_s(PDF_RUNX, pdf_pt(ex, ey, 0))
        pdf_s(PDF_RUNY, pdf_pt(ex, ey, 1))
        c2 = pdf_ts(2)
        d2 = pdf_ts(3)
        up = pdf_isqrt(pdf_m(c2, c2) + pdf_m(d2, d2))
        pdf_s(PDF_RUNS, pdf_m(pdf_m(size, up), pdf_scale()))
      end
      while v != 0
        if pdf_g(PDF_NT) < PDF_TMAX
          t[pdf_g(PDF_NT)] = v & 255
          pdf_s(PDF_NT, pdf_g(PDF_NT) + 1)
        end
        v = v >> 8
      end
    end
    pdf_advance(tx)
  end
endfn

; the text matrix and the line's become a b c d e f
fn pdf_tm_set a:i64 b:i64 c:i64 d:i64 ef:i64
  for k 0 2
    o = k * 6
    pdf_tss(o, a)
    pdf_tss(o + 1, b)
    pdf_tss(o + 2, c)
    pdf_tss(o + 3, d)
  end
endfn

; a new line: the line's matrix moved by (x, y), and the text matrix set to it
fn pdf_newline x:i64 y:i64
  pdf_run_end()
  e = pdf_m(x, pdf_ts(6)) + pdf_m(y, pdf_ts(8)) + pdf_ts(10)
  f = pdf_m(x, pdf_ts(7)) + pdf_m(y, pdf_ts(9)) + pdf_ts(11)
  pdf_tss(10, e)
  pdf_tss(11, f)
  for k 0 6
    pdf_tss(k, pdf_ts(6 + k))
  end
endfn

; ---------------------------------------------------------------- paths
fn pdf_path kind:i64 x:i64 y:i64 x2:i64 y2:i64
  p = static PDF_PA
  n = pdf_g(PDF_NPA)
  if n >= 6400
    ret
  end
  o = n * 5
  p.u64[o] = kind
  p.u64[o + 1] = x
  p.u64[o + 2] = y
  p.u64[o + 3] = x2
  p.u64[o + 4] = y2
  pdf_s(PDF_NPA, n + 1)
  if kind != 2
    if kind != 4
      pdf_s(PDF_SUBX, x)
      pdf_s(PDF_SUBY, y)
    end
  end
endfn

; where the path stands now: x, or with which = 1 y
fn pdf_here which:i64 -> i64
  p = static PDF_PA
  n = pdf_g(PDF_NPA)
  if n == 0
    ret 0
  end
  ret p.u64[(n - 1) * 5 + 1 + which]
endfn

; a curve from where the path stands, past (x1, y1) and (x2, y2) to (x3, y3), as ten straight pieces
fn pdf_curve x1:i64 y1:i64 x2:i64 y2:i64 x3:i64 y3:i64
  x0 = pdf_here(0)
  y0 = pdf_here(1)
  for i 1 11
    a = 10 - i
    c0 = a * a * a
    c1 = 3 * a * a * i
    c2 = 3 * a * i * i
    c3 = i * i * i
    x = (c0 * x0 + c1 * x1 + c2 * x2 + c3 * x3) / 1000
    y = (c0 * y0 + c1 * y1 + c2 * y2 + c3 * y3) / 1000
    pdf_path(2, x, y, 0, 0)
  end
endfn

fn pdf_abs v:i64 -> i64
  if v < 0
    ret 0 - v
  end
  ret v
endfn

; a filled box from two corners
fn pdf_box_out x0:i64 y0:i64 x1:i64 y1:i64 col:i64
  if x1 < x0
    t = x0
    x0 = x1
    x1 = t
  end
  if y1 < y0
    t = y0
    y0 = y1
    y1 = t
  end
  pdf_emit(2 | (col << 8), x0, y0, x1 - x0, y1 - y0)
endfn

; one corner more of the shape being filled
fn pdf_corner kind:i64 x:i64 y:i64
  pp = static PDF_PP
  n = pdf_g(PDF_NPP)
  if n >= PDF_PPMAX
    ret
  end
  pp.u64[n * 3] = kind
  pp.u64[n * 3 + 1] = x
  pp.u64[n * 3 + 2] = y
  pdf_s(PDF_NPP, n + 1)
endfn

; the path as a shape to fill: rule 1 a place is inside when the outlines wind round it, 2 when an odd number lie round it
fn pdf_fill rule:i64
  p = static PDF_PA
  pp = static PDF_PP
  n = pdf_g(PDF_NPA)
  first = pdf_g(PDF_NPP)
  for i 0 n
    o = i * 5
    k = p.u64[o]
    if k == 3
      pdf_corner(1, p.u64[o + 1], p.u64[o + 2])
      pdf_corner(2, p.u64[o + 3], p.u64[o + 2])
      pdf_corner(2, p.u64[o + 3], p.u64[o + 4])
      pdf_corner(2, p.u64[o + 1], p.u64[o + 4])
    end
    if k == 1
      pdf_corner(1, p.u64[o + 1], p.u64[o + 2])
    end
    if k == 2
      pdf_corner(2, p.u64[o + 1], p.u64[o + 2])
    end
  end
  m = pdf_g(PDF_NPP) - first
  if m < 3
    pdf_s(PDF_NPP, first)
    ret
  end
  x0 = pp.u64[first * 3 + 1]
  x1 = x0
  y0 = pp.u64[first * 3 + 2]
  y1 = y0
  e = first + m
  for i first e
    x = pp.u64[i * 3 + 1]
    y = pp.u64[i * 3 + 2]
    if x < x0
      x0 = x
    end
    if x > x1
      x1 = x
    end
    if y < y0
      y0 = y
    end
    if y > y1
      y1 = y
    end
  end
  ; the box round it: x, y and width, height, each pair in one number
  pdf_emit(5 | (pdf_gs(6) << 8) | (rule << 32), first | (m << 32), 0, (x0 << 32) | (y0 & 0xffffffff), ((x1 - x0) << 32) | ((y1 - y0) & 0xffffffff))
endfn

; a line of the path, drawn
fn pdf_line a:i64 b:i64 lw:i64
  p = static PDF_PA
  pdf_emit(3 | (pdf_gs(7) << 8) | (lw << 32), p.u64[a * 5 + 1], p.u64[a * 5 + 2], p.u64[b * 5 + 1], p.u64[b * 5 + 2])
endfn

; paint the path: fill 1 or 2 fills it (see pdf_fill), stroke = 1 draws its lines
fn pdf_paint fill:i64 stroke:i64
  p = static PDF_PA
  n = pdf_g(PDF_NPA)
  lw = imax(pdf_m(pdf_gs(8), pdf_scale()), 16384)
  if fill != 0
    box = 0
    if n == 1
      if p.u64[0] == 3
        box = 1
      end
    end
    if box != 0
      pdf_box_out(p.u64[1], p.u64[2], p.u64[3], p.u64[4], pdf_gs(6))
    else
      pdf_fill(fill)
    end
  end
  if stroke != 0
    kc = 3 | (pdf_gs(7) << 8) | (lw << 32)
    start = 0
    for i 0 n
      o = i * 5
      k = p.u64[o]
      if k == 3
        x0 = p.u64[o + 1]
        y0 = p.u64[o + 2]
        x1 = p.u64[o + 3]
        y1 = p.u64[o + 4]
        pdf_emit(kc, x0, y0, x1, y0)
        pdf_emit(kc, x1, y0, x1, y1)
        pdf_emit(kc, x1, y1, x0, y1)
        pdf_emit(kc, x0, y1, x0, y0)
      end
      if k == 1
        start = i
      end
      if k == 2
        if i > 0
          if p.u64[o - 5] != 3
            pdf_line(i - 1, i, lw)
          end
        end
      end
      if k == 4
        if i > 0
          if p.u64[o - 5] == 2
            pdf_line(i - 1, start, lw)
          end
        end
      end
    end
  end
  pdf_s(PDF_NPA, 0)
endfn

; ---------------------------------------------------------------- colours
fn pdf_c8 v:i64 -> i64
  ret clamp(sar(v * 255 + 32768, 16), 0, 255)
endfn

; the colour the last n operands give: 1 grey, 3 red green blue, 4 cyan magenta yellow black
fn pdf_colour n:i64 -> i64
  top = pdf_g(PDF_NOP)
  if n > top
    ret 0
  end
  b = top - n
  if n == 1
    g = pdf_c8(pdf_op(b))
    ret (g << 16) | (g << 8) | g
  end
  if n == 3
    ret (pdf_c8(pdf_op(b)) << 16) | (pdf_c8(pdf_op(b + 1)) << 8) | pdf_c8(pdf_op(b + 2))
  end
  if n == 4
    k = 65536 - pdf_op(b + 3)
    r = pdf_m(65536 - pdf_op(b), k)
    g = pdf_m(65536 - pdf_op(b + 1), k)
    bl = pdf_m(65536 - pdf_op(b + 2), k)
    ret (pdf_c8(r) << 16) | (pdf_c8(g) << 8) | pdf_c8(bl)
  end
  ret 0
endfn

; ---------------------------------------------------------------- reading the instructions
; operand i counted from the end (1 = last), 0 when there are not that many
fn pdf_a i:i64 -> i64
  n = pdf_g(PDF_NOP)
  if i > n
    ret 0
  end
  ret pdf_op(n - i)
endfn

; the matrix in the last six operands times the one in force
fn pdf_cm
  a = pdf_a(6)
  b = pdf_a(5)
  c = pdf_a(4)
  d = pdf_a(3)
  e = pdf_a(2)
  f = pdf_a(1)
  pdf_cm6(a, b, c, d, (e << 32) | (f & 0xffffffff))
endfn

fn pdf_cm6 a:i64 b:i64 c:i64 d:i64 ef:i64
  e = sar(ef, 32)
  f = sar(ef << 32, 32)
  m0 = pdf_gs(0)
  m1 = pdf_gs(1)
  m2 = pdf_gs(2)
  m3 = pdf_gs(3)
  pdf_gss(0, pdf_m(a, m0) + pdf_m(b, m2))
  pdf_gss(1, pdf_m(a, m1) + pdf_m(b, m3))
  pdf_gss(2, pdf_m(c, m0) + pdf_m(d, m2))
  pdf_gss(3, pdf_m(c, m1) + pdf_m(d, m3))
  pdf_gss(4, pdf_m(e, m0) + pdf_m(f, m2) + pdf_gs(4))
  pdf_gss(5, pdf_m(e, m1) + pdf_m(f, m3) + pdf_gs(5))
endfn

; save or bring back the graphics state
fn pdf_save
  k = static PDF_GK
  d = pdf_g(PDF_GD)
  if d < 60
    for i 0 12
      k.u64[d * 12 + i] = pdf_gs(i)
    end
  end
  pdf_s(PDF_GD, d + 1)
endfn

fn pdf_restore
  k = static PDF_GK
  d = pdf_g(PDF_GD)
  if d == 0
    ret
  end
  d -= 1
  pdf_s(PDF_GD, d)
  if d < 60
    pdf_run_end()
    for i 0 12
      pdf_gss(i, k.u64[d * 12 + i])
    end
  end
endfn

; a picture's place: the unit square through the matrix
fn pdf_picture
  x0 = pdf_pt(0, 0, 0)
  y0 = pdf_pt(0, 0, 1)
  x1 = pdf_pt(65536, 65536, 0)
  y1 = pdf_pt(65536, 65536, 1)
  if x1 < x0
    t = x0
    x0 = x1
    x1 = t
  end
  if y1 < y0
    t = y0
    y0 = y1
    y1 = t
  end
  pdf_emit(4, x0, y0, x1 - x0, y1 - y0)
  pdf_s(PDF_NIMG, pdf_g(PDF_NIMG) + 1)
endfn

; the text operators. 1 when op was one
fn pdf_text_op op:i64 res:i64 -> i64
  ae = static PDF_AE
  if op == PDF_K_BT
    pdf_tm_set(65536, 0, 0, 65536, 0)
    for k 0 2
      pdf_tss(k * 6 + 4, 0)
      pdf_tss(k * 6 + 5, 0)
    end
    ret 1
  end
  if op == PDF_K_ET
    pdf_run_end()
    ret 1
  end
  if op == PDF_K_T_F
    pdf_run_end()
    fd = pdf_dget(pdf_dget(res, PDF_N_FONT), pdf_g(PDF_LNAME))
    if fd != 0
      key = pdf_refnum(fd)
      cur = pdf_res(fd)
      if key == 0
        key = cur
      end
      pdf_gss(9, pdf_font(cur, key))
    end
    pdf_gss(10, pdf_a(1))
    ret 1
  end
  if op == PDF_K_T_D
    pdf_newline(pdf_a(2), pdf_a(1))
    ret 1
  end
  if op == PDF_K_TD
    pdf_tss(12, 0 - pdf_a(1))
    pdf_newline(pdf_a(2), pdf_a(1))
    ret 1
  end
  if op == PDF_K_T_M
    pdf_run_end()
    pdf_tm_set(pdf_a(6), pdf_a(5), pdf_a(4), pdf_a(3), 0)
    for k 0 2
      pdf_tss(k * 6 + 4, pdf_a(2))
      pdf_tss(k * 6 + 5, pdf_a(1))
    end
    ret 1
  end
  if op == PDF_K_TSTAR
    pdf_newline(0, 0 - pdf_ts(12))
    ret 1
  end
  if op == PDF_K_TL
    pdf_tss(12, pdf_a(1))
    ret 1
  end
  if op == PDF_K_T_C
    pdf_tss(13, pdf_a(1))
    ret 1
  end
  if op == PDF_K_T_W
    pdf_tss(14, pdf_a(1))
    ret 1
  end
  if op == PDF_K_T_Z
    pdf_tss(15, sar(pdf_a(1), 16))
    ret 1
  end
  if op == PDF_K_T_J
    pdf_show(pdf_g(PDF_LSTR), pdf_g(PDF_LSTRN))
    pdf_run_end()
    ret 1
  end
  if op == PDF_K_QUOTE
    pdf_newline(0, 0 - pdf_ts(12))
    pdf_show(pdf_g(PDF_LSTR), pdf_g(PDF_LSTRN))
    pdf_run_end()
    ret 1
  end
  if op == PDF_K_DQUOTE
    pdf_tss(14, pdf_a(2))
    pdf_tss(13, pdf_a(1))
    pdf_newline(0, 0 - pdf_ts(12))
    pdf_show(pdf_g(PDF_LSTR), pdf_g(PDF_LSTRN))
    pdf_run_end()
    ret 1
  end
  if op == PDF_K_TJ
    n = pdf_g(PDF_NAE)
    for i 0 n
      v = ae.u64[i * 2 + 1]
      if ae.u64[i * 2] == 1
        ; a number between the pieces moves the pen back by that many 1000ths of the size; a large one is a space
        adj = 0 - pdf_m(v, pdf_gs(10)) / 1000 * pdf_ts(15) / 100
        if v < 0 - (180 << 16)
          pdf_run_end()
        end
        pdf_advance(adj)
      else
        pdf_show(v & 0xffffffff, v >> 32)
      end
    end
    pdf_run_end()
    ret 1
  end
  ret 0
endfn

; c: the curve in the last six operands
fn pdf_curve6
  o = static PDF_OP
  for k 0 3
    x = pdf_a(6 - k * 2)
    y = pdf_a(5 - k * 2)
    o.u64[48 + k * 2] = pdf_pt(x, y, 0)
    o.u64[49 + k * 2] = pdf_pt(x, y, 1)
  end
  pdf_curve(o.u64[48], o.u64[49], o.u64[50], o.u64[51], o.u64[52], o.u64[53])
endfn

; the operators that build and paint paths. 1 when op was one
fn pdf_path_op op:i64 -> i64
  if op == PDF_K_L_M
    x = pdf_a(2)
    y = pdf_a(1)
    pdf_path(1, pdf_pt(x, y, 0), pdf_pt(x, y, 1), 0, 0)
    ret 1
  end
  if op == PDF_K_L_L
    x = pdf_a(2)
    y = pdf_a(1)
    pdf_path(2, pdf_pt(x, y, 0), pdf_pt(x, y, 1), 0, 0)
    ret 1
  end
  if op == PDF_K_L_C
    pdf_curve6()
    ret 1
  end
  if op == PDF_K_L_V
    x = pdf_a(2)
    y = pdf_a(1)
    pdf_curve(pdf_here(0), pdf_here(1), pdf_pt(pdf_a(4), pdf_a(3), 0), pdf_pt(pdf_a(4), pdf_a(3), 1), pdf_pt(x, y, 0), pdf_pt(x, y, 1))
    ret 1
  end
  if op == PDF_K_L_Y
    x = pdf_a(2)
    y = pdf_a(1)
    ex = pdf_pt(x, y, 0)
    ey = pdf_pt(x, y, 1)
    pdf_curve(pdf_pt(pdf_a(4), pdf_a(3), 0), pdf_pt(pdf_a(4), pdf_a(3), 1), ex, ey, ex, ey)
    ret 1
  end
  if op == PDF_K_L_H
    pdf_path(4, pdf_g(PDF_SUBX), pdf_g(PDF_SUBY), 0, 0)
    ret 1
  end
  if op == PDF_K_L_RE
    x = pdf_a(4)
    y = pdf_a(3)
    x2 = x + pdf_a(2)
    y2 = y + pdf_a(1)
    if pdf_gs(1) == 0
      if pdf_gs(2) == 0
        pdf_path(3, pdf_pt(x, y, 0), pdf_pt(x, y, 1), pdf_pt(x2, y2, 0), pdf_pt(x2, y2, 1))
        ret 1
      end
    end
    ; turned or slanted: its four corners
    pdf_path(1, pdf_pt(x, y, 0), pdf_pt(x, y, 1), 0, 0)
    pdf_path(2, pdf_pt(x2, y, 0), pdf_pt(x2, y, 1), 0, 0)
    pdf_path(2, pdf_pt(x2, y2, 0), pdf_pt(x2, y2, 1), 0, 0)
    pdf_path(2, pdf_pt(x, y2, 0), pdf_pt(x, y2, 1), 0, 0)
    pdf_path(4, pdf_pt(x, y, 0), pdf_pt(x, y, 1), 0, 0)
    ret 1
  end
  fill = 0
  stroke = 0
  hit = 0
  if op == PDF_K_L_F
    fill = 1
  end
  if op == PDF_K_F
    fill = 1
  end
  if op == PDF_K_L_FSTAR
    fill = 2
  end
  if op == PDF_K_S
    stroke = 1
  end
  if op == PDF_K_L_S
    stroke = 1
  end
  if op == PDF_K_B
    fill = 1
    stroke = 1
  end
  if op == PDF_K_BSTAR
    fill = 2
    stroke = 1
  end
  if op == PDF_K_L_B
    fill = 1
    stroke = 1
  end
  if op == PDF_K_L_BSTAR
    fill = 2
    stroke = 1
  end
  if op == PDF_K_L_N
    hit = 1
  end
  if fill + stroke + hit != 0
    if op == PDF_K_L_S
      pdf_path(4, pdf_g(PDF_SUBX), pdf_g(PDF_SUBY), 0, 0)
    end
    if op == PDF_K_L_B
      pdf_path(4, pdf_g(PDF_SUBX), pdf_g(PDF_SUBY), 0, 0)
    end
    if op == PDF_K_L_BSTAR
      pdf_path(4, pdf_g(PDF_SUBX), pdf_g(PDF_SUBY), 0, 0)
    end
    pdf_paint(fill, stroke)
    ret 1
  end
  ret 0
endfn

; colours and the rest of the graphics state. 1 when op was one
fn pdf_state_op op:i64 -> i64
  n = pdf_g(PDF_NOP)
  if op == PDF_K_L_G
    pdf_gss(6, pdf_colour(1))
    ret 1
  end
  if op == PDF_K_G
    pdf_gss(7, pdf_colour(1))
    ret 1
  end
  if op == PDF_K_L_RG
    pdf_gss(6, pdf_colour(3))
    ret 1
  end
  if op == PDF_K_RG
    pdf_gss(7, pdf_colour(3))
    ret 1
  end
  if op == PDF_K_L_K
    pdf_gss(6, pdf_colour(4))
    ret 1
  end
  if op == PDF_K_K
    pdf_gss(7, pdf_colour(4))
    ret 1
  end
  lower = 0
  if op == PDF_K_L_SC
    lower = 1
  end
  if op == PDF_K_L_SCN
    lower = 1
  end
  if lower != 0
    if n == 2
      n = 1
    end
    if n >= 1
      if n <= 4
        pdf_gss(6, pdf_colour(n))
      end
    end
    ret 1
  end
  upper = 0
  if op == PDF_K_SC
    upper = 1
  end
  if op == PDF_K_SCN
    upper = 1
  end
  if upper != 0
    if n == 2
      n = 1
    end
    if n >= 1
      if n <= 4
        pdf_gss(7, pdf_colour(n))
      end
    end
    ret 1
  end
  if op == PDF_K_L_W
    pdf_gss(8, pdf_a(1))
    ret 1
  end
  if op == PDF_K_L_Q
    pdf_save()
    ret 1
  end
  if op == PDF_K_Q
    pdf_restore()
    ret 1
  end
  if op == PDF_K_L_CM
    pdf_run_end()
    pdf_cm()
    ret 1
  end
  ret 0
endfn

; a picture written into the instructions themselves: skip to behind its end
fn pdf_inline
  cur = pdf_g(PDF_LC)
  ; first to ID, then to an EI with space before and behind
  loop
    c = pdf_b(cur)
    if c < 0
      break
    end
    if c == 73
      if pdf_b(cur + 1) == 68
        cur += 2
        break
      end
    end
    cur += 1
  end
  loop
    c = pdf_b(cur)
    if c < 0
      break
    end
    if c == 69
      if pdf_b(cur + 1) == 73
        if pdf_space(pdf_b(cur - 1)) != 0
          if pdf_delim(pdf_b(cur + 2)) != 0
            cur += 2
            break
          end
        end
      end
    end
    cur += 1
  end
  pdf_s(PDF_LC, cur)
  pdf_picture()
endfn

; Do: a picture, or a form, which is a piece of page with its own instructions
fn pdf_do res:i64
  xo = pdf_dget(pdf_dget(res, PDF_N_XOBJECT), pdf_g(PDF_LNAME))
  cur = pdf_res(xo)
  if cur == 0
    ret
  end
  if pdf_name(pdf_dget(cur, PDF_N_SUBTYPE)) != PDF_N_FORM
    pdf_picture()
    ret
  end
  if pdf_g(PDF_FORMS) >= 6
    ret
  end
  top = pdf_g(PDF_LASTX)
  e = pdf_stream(cur, top)
  if e < 0
    ret
  end
  pdf_s(PDF_FORMS, pdf_g(PDF_FORMS) + 1)
  pdf_save()
  mx = pdf_res(pdf_dget(cur, PDF_N_MATRIX))
  if mx != 0
    back = pdf_g(PDF_LC)
    pdf_s(PDF_LC, mx)
    if pdf_tok() == 6
      o = static PDF_OP
      for k 0 6
        v = 0
        if pdf_tok() == 1
          v = pdf_g(PDF_TV)
        end
        o.u64[40 + k] = v
      end
      pdf_cm6(o.u64[40], o.u64[41], o.u64[42], o.u64[43], (o.u64[44] << 32) | (o.u64[45] & 0xffffffff))
    end
    pdf_s(PDF_LC, back)
  end
  fres = pdf_res(pdf_dget(cur, PDF_N_RESOURCES))
  if fres == 0
    fres = res
  end
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LASTX, e)
  pdf_run((2 << 40) | top, fres)
  pdf_s(PDF_LASTX, top)
  pdf_s(PDF_LC, back)
  pdf_restore()
  pdf_s(PDF_FORMS, pdf_g(PDF_FORMS) - 1)
endfn

; carry out the instructions from cur to the end of the stream, with the fonts and pictures of res
fn pdf_run cur:i64 res:i64
  o = static PDF_OP
  ae = static PDF_AE
  pdf_s(PDF_LC, cur)
  pdf_s(PDF_NOP, 0)
  pdf_s(PDF_NAE, 0)
  pdf_s(PDF_SP, 0)
  inarr = 0
  loop
    t = pdf_tok()
    if t == 0
      break
    end
    if t == 1
      if inarr != 0
        n = pdf_g(PDF_NAE)
        if n < 2000
          ae.u64[n * 2] = 1
          ae.u64[n * 2 + 1] = pdf_g(PDF_TV)
          pdf_s(PDF_NAE, n + 1)
        end
      else
        n = pdf_g(PDF_NOP)
        if n >= 32
          ; more numbers than any operator takes: the oldest are of no use
          for k 0 31
            o.u64[k] = o.u64[k + 1]
          end
          n = 31
        end
        o.u64[n] = pdf_g(PDF_TV)
        pdf_s(PDF_NOP, n + 1)
      end
    end
    if t == 2
      pdf_s(PDF_LNAME, pdf_g(PDF_TV))
    end
    if t == 3
      if inarr != 0
        n = pdf_g(PDF_NAE)
        if n < 2000
          ae.u64[n * 2] = 3
          ae.u64[n * 2 + 1] = pdf_g(PDF_TS) | (pdf_g(PDF_TL) << 32)
          pdf_s(PDF_NAE, n + 1)
        end
      else
        pdf_s(PDF_LSTR, pdf_g(PDF_TS))
        pdf_s(PDF_LSTRN, pdf_g(PDF_TL))
      end
    end
    if t == 4
      pdf_skipv(4)
    end
    if t == 6
      inarr = 1
      pdf_s(PDF_NAE, 0)
    end
    if t == 7
      inarr = 0
    end
    if t == 8
      op = pdf_g(PDF_TV)
      done = pdf_text_op(op, res)
      if done == 0
        done = pdf_path_op(op)
      end
      if done == 0
        done = pdf_state_op(op)
      end
      if done == 0
        if op == PDF_K_D_O
          pdf_do(res)
        end
        if op == PDF_K_BI
          pdf_inline()
        end
      end
      pdf_s(PDF_NOP, 0)
      pdf_s(PDF_NAE, 0)
      pdf_s(PDF_SP, 0)
      inarr = 0
    end
  end
  pdf_run_end()
endfn

; read page i into the list of things to draw. 0 when its instructions cannot be read
fn pdf_page_read i:i64 -> i64
  pdf_s(PDF_ND, 0)
  pdf_s(PDF_NT, 0)
  pdf_s(PDF_RUNO, 0)
  pdf_s(PDF_NPA, 0)
  pdf_s(PDF_NPP, 0)
  pdf_s(PDF_GD, 0)
  pdf_s(PDF_FORMS, 0)
  pdf_s(PDF_NIMG, 0)
  pdf_s(PDF_LASTX, 0)
  x0 = pdf_box(i, 0)
  y0 = pdf_box(i, 1)
  pw = pdf_box(i, 2) - x0
  ph = pdf_box(i, 3) - y0
  if pw <= 0
    pw = 612 << 16
  end
  if ph <= 0
    ph = 792 << 16
  end
  pdf_s(PDF_PX, pw)
  pdf_s(PDF_PH, ph)
  for k 0 12
    pdf_gss(k, 0)
  end
  pdf_gss(0, 65536)
  pdf_gss(3, 65536)
  pdf_gss(4, 0 - x0)
  pdf_gss(5, 0 - y0)
  pdf_gss(8, 65536)
  for k 0 16
    pdf_tss(k, 0)
  end
  pdf_tss(15, 100)
  pdf_tm_set(65536, 0, 0, 65536, 0)
  ; the instructions: one stream, or several that count as one
  page = pdf_pg(i, 0)
  ct = pdf_dget(page, PDF_N_CONTENTS)
  if ct == 0
    ret 1
  end
  top = 0
  first = pdf_res(ct)
  back = pdf_g(PDF_LC)
  pdf_s(PDF_LC, first)
  ok = 1
  if pdf_tok() == 6
    loop
      if pdf_tok2() != 9
        break
      end
      here = pdf_g(PDF_LC)
      e = pdf_stream(pdf_obj(pdf_g(PDF_TV)), top)
      pdf_s(PDF_LC, here)
      if e < 0
        ok = 0
        break
      end
      ; a space between two streams, so that the last word of one and the first of the next stay two
      s = static PDF_S
      if e < PDF_SMAX
        s[e] = 32
        e += 1
      end
      top = e
    end
  else
    e = pdf_stream(first, 0)
    if e < 0
      ok = 0
    else
      top = e
    end
  end
  pdf_s(PDF_LC, back)
  if ok == 0
    if top == 0
      ret 0
    end
  end
  pdf_s(PDF_LASTX, top)
  pdf_run(2 << 40, pdf_pg(i, 1))
  ret 1
endfn
