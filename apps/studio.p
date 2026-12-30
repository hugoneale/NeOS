; apps/studio.p: P-Type Studio inside NeOS, the same five screens as `p studio` in P-Type: Map, Changes, Functions, Scoreboard, History.
; What it shows comes from P-Type's own `p studio facts` (tools/genstudio.py, apps/studio.txt explains the lines). It only shows: a change
; is made and proved in P-Type, and only a merge puts it in.
; Left and right change the screen, up and down move in it, Enter takes the next function.
const ST_TAB 0
const ST_PART 1
const ST_FN 2
const ST_LINE 3     ; the chosen source line in Functions, 0 none
const ST_HIST 4
const ST_HTOP 5
const ST_N 5
static STUB 32768   ; the text
static STUZ 16384   ; the same, packed
static STUN 8
static STUX 8192    ; where every line of the text starts
static STUR 1600    ; the source line of row i in the columns after the first: 100 rows each
static STUC 1024    ; for each kind (its letter): the first line, how many

; ---------------------------------------------------------------- the facts
; STUZ, m bytes, unpacked into STUB (tools/genstudio.py says how it is packed); returns the length
fn st_unpack m:i64 -> i64
  z = static STUZ
  b = static STUB
  i = 0
  n = 0
  while i < m
    t = z[i]
    i += 1
    if t < 128
      t += 1
      for j 0 t
        b[n + j] = z[i + j]
      end
      i += t
      n += t
    else
      back = z[i] + z[i + 1] * 256
      i += 2
      t -= 124
      for j 0 t
        b[n] = b[n - back]
        n += 1
      end
    end
  end
  ret n
endfn
fn st_load
  c = static STUN
  if c.u64[0] != 0
    ret
  end
  b = static STUB
  x = static STUX
  k = static STUC
  n = st_unpack(studio_data())
  c.u64[0] = n
  ln = 0
  i = 0
  while i < n
    if ln >= 1024
      break
    end
    x.u64[ln] = i
    h = b[i] & 63
    if k.u64[h * 2 + 1] == 0
      k.u64[h * 2] = ln
    end
    k.u64[h * 2 + 1] = k.u64[h * 2 + 1] + 1
    while i < n
      if b[i] == 10
        break
      end
      i += 1
    end
    i += 1
    ln += 1
  end
endfn

; lines of a kind, and the i-th of those (kinds that stand together: V F P G S K H T X)
fn st_n kind:i64 -> i64
  k = static STUC
  ret k.u64[(kind & 63) * 2 + 1]
endfn
fn st_rec kind:i64 i:i64 -> i64
  k = static STUC
  ret k.u64[(kind & 63) * 2] + i
endfn
; the kind of a line, 0 after the last
fn st_kind ln:i64 -> i64
  if ln >= 1024
    ret 0
  end
  x = static STUX
  c = static STUN
  b = static STUB
  o = x.u64[ln]
  if ln > 0
    if o == 0
      ret 0
    end
  end
  if o >= c.u64[0]
    ret 0
  end
  ret b[o]
endfn

; field f of a line: offset << 16 | length. The last field runs to the end of the line
fn st_f ln:i64 f:i64 -> i64
  x = static STUX
  b = static STUB
  i = x.u64[ln]
  while f > 0
    if i >= 32760
      ret 0
    end
    if b[i] == 10
      ret 0
    end
    if b[i] == 124
      f -= 1
    end
    i += 1
  end
  o = i
  while i < 32760
    if b[i] == 10
      break
    end
    if b[i] == 124
      break
    end
    i += 1
  end
  ret o << 16 | (i - o)
endfn
fn st_num ln:i64 f:i64 -> i64
  b = static STUB
  p = st_f(ln, f)
  v = 0
  to_ = p & 65535
  for i 0 to_
    v = v * 10 + b[(p >> 16) + i] - 48
  end
  ret v
endfn
fn st_hex ln:i64 f:i64 -> i64
  b = static STUB
  p = st_f(ln, f)
  v = 0
  to_ = p & 65535
  for i 0 to_
    c = b[(p >> 16) + i]
    d = c - 48
    if c >= 65
      d = (c & 15) + 9
    end
    v = v * 16 + d
  end
  ret v
endfn
; the first letter of a field
fn st_ch ln:i64 f:i64 -> i64
  b = static STUB
  p = st_f(ln, f)
  if p & 65535 == 0
    ret 0
  end
  ret b[p >> 16]
endfn

; ---------------------------------------------------------------- drawing the facts
; a field cut to a width (fit)
fn st_t f:i64 x:i64 y:i64 p:i64 wc:i64 -> i64
  b = static STUB
  so_ = p >> 16
  sl_ = p & 65535
  s = slice b so_ sl_
  ret dtf(f, x, y, s, wc)
endfn
fn st_w f:i64 p:i64 -> i64
  b = static STUB
  so_ = p >> 16
  sl_ = p & 65535
  s = slice b so_ sl_
  ret tbuf_w(f, s)
endfn
; a field over several lines, broken between words; returns the y below it
fn st_wrap f:i64 x:i64 y:i64 p:i64 wc:i64 -> i64
  b = static STUB
  o = p >> 16
  e = o + (p & 65535)
  w = wc >> 24
  h = 20
  if f == F_BODY
    h = 24
  end
  while o < e
    ; as many whole words as fit, at least one
    end_ = o
    q = o
    while q < e
      q += 1
      while q < e
        if b[q] == 32
          break
        end
        q += 1
      end
      sl_ = q - o
      s = slice b o sl_
      if end_ > o
        if tbuf_w(f, s) > w
          break
        end
      end
      end_ = q
    end
    sl_ = end_ - o
    t = slice b o sl_
    dtf(f, x, y, t, wc)
    y += h
    o = end_ + 1
  end
  ret y
endfn
; thousandths as "1.49"
static STT 64
fn st_x f:i64 rx:i64 y:i64 v:i64 col:i64
  b = static STT
  n = uw_qtoa(b, 0, (v + 5) / 10, 2)
  b[n] = 120
  sl_ = n + 1
  s = slice b 0 sl_
  dsr(f, rx, y, s, col)
endfn
; tenths of a millisecond as "202 ms", right edge at rx
fn st_ms rx:i64 y:i64 v:i64 col:i64
  w = dkw(F_SMALL, AT_SD_MS)
  dk(F_SMALL, rx - w, y, AT_SD_MS, col)
  b = static STT
  n = uw_itoa(b, 0, (v + 5) / 10)
  s = slice b 0 n
  dsr(F_SMALL, rx - w, y, s, col)
endfn
; a number with a word after it
fn st_nk f:i64 x:i64 y:i64 v:i64 k:i64 col:i64 -> i64
  a = dnum(f, x, y, v, col)
  ret a + dk(f, x + a, y, k, col)
endfn
fn st_card x:i64 y:i64 w:i64 h:i64
  edged(x, y, w, h, 12)
endfn
; a pastel chip with a word; returns its width
fn st_chip x:i64 y:i64 k:i64 p:i64 -> i64
  w = dkw(F_TINY, k) + 18
  rrect(x, y, w, 22, pk(11, pu_tint(p), 256))
  dk(F_TINY, x + 9, y + 3, k, pu_ink(p))
  ret w
endfn

; ---------------------------------------------------------------- Map
; a part: id = its number + 1, at x y, wh = w << 16 | h
fn st_node win:i64 i:i64 x:i64 y:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  r = st_rec(80, i)
  on = 0
  if as_get(win, ST_PART) == i
    on = 1
  end
  if on != 0
    rrect(x - 2, y - 2, w + 4, h + 4, pk(14, th_soft(), 256))
  end
  lifted(x, y, w, h, 12)
  st_t(F_BTN, x + 14, y + 12, st_f(r, 2), fit(w - 28, th_ink()))
  n = st_num(r, 4)
  if n > 0
    st_nk(F_TINY, x + 14, y + 36, n, AT_SD_LINES, th_muted())
  end
  if st_num(r, 5) != 0
    st_chip(x + 14, y + h - 30, AT_SD_PROT, PU_AMBER)
  end
  hit(20 + i, x, y, w, h)
endfn
fn st_arrow x:i64 y:i64 w:i64
  c = th_muted()
  rrect(x + 3, y, w - 8, 2, pk(1, c, 256))
  ic_at(x + w - 12, y - 7, 16, c)
  ic_l(6, 5, 14, 12)
  ic_l(14, 12, 6, 19)
endfn

; what is chosen, at the right
fn st_part win:i64 x:i64 y:i64 w:i64 h:i64
  i = as_get(win, ST_PART)
  r = st_rec(80, i)
  st_card(x, y, w, h)
  ix = x + 18
  iw = w - 36
  st_t(F_ROWT, ix, y + 14, st_f(r, 2), fit(iw, th_ink()))
  yy = st_wrap(F_SMALL, ix, y + 48, st_f(r, 3), fit(iw, th_muted())) + 10
  if st_num(r, 4) == 0
    ret
  end
  a = st_nk(F_SMALL, ix, yy, st_num(r, 6), AT_SD_FNS, th_ink())
  st_nk(F_SMALL, ix + a, yy, st_num(r, 4), AT_SD_LINES, th_ink())
  yy += 24
  if i == 6
    st_nk(F_SMALL, ix, yy, st_num(st_rec(86, 0), 4), AT_SD_BUILT, th_ink())
    yy += 24
  end
  if st_num(r, 5) != 0
    dk(F_SMALL, ix, yy, AT_SD_PROT_D, th_ink())
    yy += 24
  end
  yy += 10
  sep(ix, yy, iw)
  yy += 10
  dk(F_SMALL, ix, yy, AT_SD_BIG, th_muted())
  yy += 26
  most = 0
  to_ = st_n(71)
  for g 0 to_
    q = st_rec(71, g)
    if st_num(q, 1) == i
      n = st_num(q, 3)
      most = imax(most, n)
      if yy + 34 < y + h
        st_t(F_SMALL, ix, yy, st_f(q, 2), fit(iw - 50, th_ink()))
        b = static STT
        m = uw_itoa(b, 0, n)
        s = slice b 0 m
        dsr(F_SMALL, x + w - 18, yy, s, th_muted())
        bar(ix, yy + 22, iw, n * 100 / most, pu_bar(PU_GREEN))
        yy += 40
      end
    end
  end
endfn

fn st_map win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  fw = 132
  dw = 250
  gap = 26
  nw = (w - fw - dw - gap * 5) / 4
  ; the family
  st_card(x, y, fw, 26 + st_n(70) * 23 + 20)
  dk(F_BTN, x + 14, y + 10, AT_SD_FAMILY, ink)
  to_ = st_n(70)
  for i 0 to_
    r = st_rec(70, i)
    yy = y + 38 + i * 23
    rrect(x + 14, yy + 6, 9, 9, pk(4, st_hex(r, 3), 256))
    a = st_t(F_SMALL, x + 31, yy, st_f(r, 1), fit(30, ink))
    st_t(F_SMALL, x + 60, yy, st_f(r, 2), fit(fw - 66, mut))
  end
  ; the reference compiler: three steps, then three kinds of processor
  cx = x + fw + gap
  dk(F_SMALL, cx, y, AT_SD_REF, mut)
  ty = y + 28
  my = ty + 88
  for i 0 3
    st_node(win, i, cx + i * (nw + gap), my, nw << 16 | 92)
    st_arrow(cx + i * (nw + gap) - gap, my + 45, gap)
    st_node(win, 3 + i, cx + 3 * (nw + gap), ty + i * 92, nw << 16 | 76)
  end
  ; one line that leads to all three
  sx = cx + 3 * (nw + gap) - gap
  rrect(sx + 8, ty + 37, 2, 186, pk(1, mut, 256))
  st_arrow(sx + 6, ty + 37, gap - 6)
  st_arrow(sx, ty + 129, gap)
  st_arrow(sx + 6, ty + 221, gap - 6)
  ; the compiler written in P-Type
  by = ty + 296
  dk(F_SMALL, cx, by, AT_SD_SELF, mut)
  st_node(win, 6, cx, by + 28, (nw * 3 + gap * 2) << 16 | 76)
  st_arrow(cx - gap, by + 65, gap)
  st_arrow(sx, by + 65, gap)
  st_node(win, 7, cx + 3 * (nw + gap), by + 28, nw << 16 | 76)
  dk(F_SMALL, cx, by + 118, AT_SD_SAME, mut)
  st_part(win, x + w - dw, y, dw, h)
endfn

; ---------------------------------------------------------------- Changes
fn st_change win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  if st_n(67) == 0
    dk(F_BODY, x, y + 10, AT_SD_NOCH, ink)
    ret
  end
  r = st_rec(67, 0)
  rw = 340
  lw = w - rw - 28
  ; idea, try, prove, the decision, merge
  c = st_ch(r, 4)
  at = 1
  if c == 112
    at = 3
  end
  if c == 109
    at = 5
  end
  sw = lw / 5
  for i 0 5
    col = mix(mut, th_card(), 160)
    if i < at
      col = pu_bar(PU_GREEN)
    end
    if i == at
      col = th_soft()
    end
    rrect(x + i * sw, y, sw - 8, 4, pk(2, col, 256))
    tc = mut
    if i == at
      tc = ink
    end
    dk(F_SMALL, x + i * sw, y + 10, AT_SD_S0 + i, tc)
  end
  yy = y + 46
  st_t(F_ROWT, x, yy, st_f(r, 2), fit(lw, ink))
  yy = st_wrap(F_SMALL, x, yy + 34, st_f(r, 6), fit(lw, ink))
  yy = st_wrap(F_SMALL, x, yy + 8, st_f(r, 5), fit(lw, mut))
  yy += 14
  dk(F_BTN, x, yy, AT_SD_SPEED, ink)
  dk(F_SMALL, x, yy + 22, AT_SD_SPEED_D, mut)
  yy += 52
  ; bars from 0 to five times C
  bx = x + 110
  bw = lw - 110 - 150
  to_ = st_n(66)
  for i 0 to_
    ; the B lines stand between the H lines
    q = st_nth(66, i)
    if yy + 30 < y + h
      cc = imax(st_num(q, 3), 1)
      b1 = st_num(q, 4)
      b2 = st_num(q, 5)
      st_t(F_SMALL, x, yy + 2, st_f(q, 1), fit(104, ink))
      rrect(bx, yy + 3, imin(b1 * bw / cc / 5, bw), 7, pk(3, pu_bar(PU_SLATE), 256))
      rrect(bx, yy + 13, imin(b2 * bw / cc / 5, bw), 7, pk(3, pu_bar(PU_GREEN), 256))
      st_ms(x + lw - 70, yy + 2, b1, mut)
      st_ms(x + lw, yy + 2, b2, ink)
      yy += 29
    end
  end
  ; the proof
  px = x + w - rw
  st_card(px, y, rw, h)
  dk(F_ROWT, px + 18, y + 14, AT_SD_PROOF, ink)
  yy = y + 52
  to_ = st_n(72)
  for i 0 to_
    q = st_nth(72, i)
    s = st_ch(q, 2)
    ; passed, failed or not run: a colour and a word
    k = AT_SD_PASS
    p = PU_GREEN
    if s == 102
      k = AT_SD_FAIL
      p = PU_ROSE
    end
    if s == 115
      k = AT_SD_SKIP
      p = PU_SLATE
    end
    cw_ = dkw(F_TINY, k) + 18
    st_t(F_BTN, px + 18, yy, st_f(q, 1), fit(rw - 60 - cw_, ink))
    st_chip(px + rw - 18 - cw_, yy, k, p)
    yy = st_wrap(F_SMALL, px + 18, yy + 23, st_f(q, 3), fit(rw - 36, mut)) + 10
  end
  sep(px + 18, yy, rw - 36)
  dk(F_SMALL, px + 18, yy + 10, AT_SD_MERGE, mut)
  dk(F_SMALL, px + 18, yy + 30, AT_SD_MERGE2, mut)
endfn
; the i-th line of a kind whose lines do not stand together
fn st_nth kind:i64 i:i64 -> i64
  ln = st_rec(kind, 0)
  while i >= 0
    k = st_kind(ln)
    if k == 0
      ret 0
    end
    if k == kind
      if i == 0
        ret ln
      end
      i -= 1
    end
    ln += 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- Functions
; one column of a function: its lines of one kind; pt = the field of the text, top = the first line shown
fn st_col win:i64 xw:i64 y:i64 h:i64 ln:i64 kp:i64
  kind = kp >> 8
  pt = kp & 255
  x = xw >> 16
  w = xw & 65535
  ink = th_ink()
  sel = as_get(win, ST_LINE)
  ; count, and find the first line of the chosen source line
  n = 0
  first = 0 - 1
  q = ln
  while st_kind(q) == kind
    if sel != 0
      if st_num(q, 1) == sel
        if first < 0
          first = n
        end
      end
    end
    n += 1
    q += 1
  end
  vis = (h - 52) / 20
  top = 0
  if n > vis
    if first > 3
      top = imin(first - 3, n - vis)
    end
  end
  st_card(x, y, w, h)
  t = AT_SD_WRITTEN
  if kind == 73
    t = AT_SD_OPT
  end
  if kind == 77
    t = AT_SD_MACH
  end
  a = dk(F_BTN, x + 14, y + 11, t, ink) + 10
  if n > vis
    b = static STT
    m = uw_itoa(b, 0, imax(n - vis, 0))
    s = slice b 0 m
    mw = dkw(F_TINY, AT_SD_MORE)
    dk(F_TINY, x + w - 14 - mw, y + 14, AT_SD_MORE, th_muted())
    dsr(F_TINY, x + w - 14 - mw, y + 14, s, th_muted())
  end
  yy = y + 42
  to_ = imin(n, top + vis)
  for i top to_
    q = ln + i
    sl = st_num(q, 1)
    if sl != 0
      if sl == sel
        rrect(x + 6, yy, w - 12, 20, pk(4, pu_tint(PU_GREEN), 256))
      end
      rrect(x + 1, yy + 2, 3, 16, pk(1, pu_bar(sl % 5), 256))
      ; every row has a number of its own, or Tab would go round in the lines two columns share
      id = 200 + sl
      if kind != 87
        id = 600 + (kind & 4) * 25 + (i - top) % 100
        rows = static STUR
        rows.u64[id - 600] = sl
      end
      hit(id, x + 4, yy, w - 8, 20)
    end
    c = ink
    dead = 0
    if kind == 77
      dead = st_num(q, 3)
    end
    if dead != 0
      c = pu_ink(PU_ROSE)
    end
    if sl != 0
      if sl == sel
        c = pu_ink(PU_GREEN)
      end
    end
    tw = st_t(F_MONO, x + 14, yy, st_f(q, pt), fit(w - 22, c))
    if dead != 0
      rrect(x + 14, yy + 10, tw, 1, pk(0, c, 256))
    end
    yy += 20
  end
endfn
fn st_skip ln:i64 kind:i64 -> i64
  while st_kind(ln) == kind
    ln += 1
  end
  ret ln
endfn

fn st_fns win:i64 x:i64 y:i64 w:i64 h:i64
  f = as_get(win, ST_FN)
  lw = 116
  to_ = st_n(78)
  for i 0 to_
    q = st_nth(78, i)
    on = 0
    if i == f
      on = 1
    end
    row_bg(x, y + i * 36, lw, 34, on)
    st_t(F_BODY, x + 12, y + i * 36 + 7, st_f(q, 2), fit(lw - 20, th_ink()))
    hit(40 + i, x, y + i * 36, lw, 34)
  end
  r = st_nth(78, f)
  cy = y + 28
  a = st_nk(F_SMALL, x + lw + 14, y, st_num(r, 3), AT_SD_BYTES, th_ink())
  d = st_num(r, 4)
  if d > 0
    a += 6
    a += st_nk(F_SMALL, x + lw + 14 + a, y, d, AT_SD_DEAD, th_ink())
  end
  dk(F_SMALL, x + lw + 30 + a, y, AT_SD_PICK, th_muted())
  cw_ = (w - lw - 14 - 20) / 3
  cx = x + lw + 14
  ln = r + 1
  st_col(win, cx << 16 | cw_, cy, h - 28, ln, 87 << 8 | 2)
  ln = st_skip(ln, 87)
  st_col(win, (cx + cw_ + 10) << 16 | cw_, cy, h - 28, ln, 73 << 8 | 2)
  ln = st_skip(ln, 73)
  st_col(win, (cx + (cw_ + 10) * 2) << 16 | cw_, cy, h - 28, ln, 77 << 8 | 4)
endfn

; ---------------------------------------------------------------- Scoreboard
fn st_score win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  n = st_n(83)
  r = st_rec(83, n - 1)
  b = static STT
  a = dk(F_ROWT, x, y, AT_SD_TAKES, ink)
  m = uw_qtoa(b, 0, (st_num(r, 4) + 5) / 10, 2)
  s = slice b 0 m
  a += dt(F_ROWT, x + a, y, s, ink)
  dk(F_ROWT, x + a, y, AT_SD_TAKES2, ink)
  dk(F_SMALL, x, y + 32, AT_SD_AVG, mut)
  ; every version: two columns, from 0 to 3 times C
  cy = y + 66
  ch = 190
  st_card(x, cy, w, ch + 16)
  dk(F_BTN, x + 18, cy + 10, AT_SD_VERS, ink)
  rrect(x + w - 346, cy + 16, 10, 10, pk(3, pu_bar(PU_SLATE), 256))
  dk(F_SMALL, x + w - 330, cy + 11, AT_SD_LREF, mut)
  rrect(x + w - 170, cy + 16, 10, 10, pk(3, pu_bar(PU_GREEN), 256))
  dk(F_SMALL, x + w - 154, cy + 11, AT_SD_LPC, mut)
  base = cy + ch - 26
  tall = ch - 84
  ; the line where C is
  ly = base - tall / 3
  st = (w - 90) / n
  for i 0 n
    q = st_rec(83, i)
    vx = x + 60 + i * st
    v1 = st_num(q, 3)
    v2 = st_num(q, 4)
    h1 = imin(v1 * tall / 3000, tall)
    h2 = imin(v2 * tall / 3000, tall)
    rrect(vx, base - h1, 30, h1, pk(4, pu_bar(PU_SLATE), 256))
    rrect(vx + 34, base - h2, 30, h2, pk(4, pu_bar(PU_GREEN), 256))
    st_x(F_TINY, vx + 30, base - h1 - 18, v1, mut)
    st_x(F_TINY, vx + 72, base - h2 - 18, v2, ink)
    ; month and day of the date
    p = st_f(q, 1)
    st_t(F_TINY, vx, base + 6, (p >> 16) + 5 << 16 | 5, fit(60, mut))
  end
  rrect(x + 18, ly, w - 36, 1, pk(0, ink, 120))
  dk(F_TINY, x + 18, ly - 18, AT_SD_C, ink)
  ; each program
  ty = cy + ch + 34
  c1 = x + 210
  bx = x + 330
  bw = w - 330 - 70
  dk(F_TINY, x, ty, AT_SD_PROG, mut)
  dkr(F_TINY, c1, ty, AT_SD_C, mut)
  dkr(F_TINY, c1 + 90, ty, AT_SD_PC, mut)
  dk(F_TINY, bx, ty, AT_SD_AGAINST, mut)
  sep(x, ty + 20, w)
  rh = imin((y + h - ty - 24) / st_n(75), 34)
  to_ = st_n(75)
  for i 0 to_
    q = st_rec(75, i)
    yy = ty + 26 + i * rh
    cc = imax(st_num(q, 2), 1)
    v1 = st_num(q, 3)
    v2 = st_num(q, 4)
    st_t(F_SMALL, x, yy, st_f(q, 1), fit(130, ink))
    st_ms(c1, yy, cc, mut)
    st_ms(c1 + 90, yy, v2, ink)
    rrect(bx, yy + 1, imin(v1 * bw / cc / 3, bw), 7, pk(3, pu_bar(PU_SLATE), 256))
    rrect(bx, yy + 11, imin(v2 * bw / cc / 3, bw), 7, pk(3, pu_bar(PU_GREEN), 256))
    st_x(F_SMALL, x + w, yy, v2 * 1000 / cc, ink)
  end
endfn

; ---------------------------------------------------------------- History
fn st_hist win:i64 x:i64 y:i64 w:i64 h:i64
  n = st_n(88)
  sel = as_get(win, ST_HIST)
  dw = 330
  lw = w - dw - 20
  vis = h / 34
  top = uw_scroll_to(as_get(win, ST_HTOP), sel, vis, n)
  as_set(win, ST_HTOP, top)
  to_ = imin(n, top + vis)
  for i top to_
    q = st_rec(88, i)
    yy = y + (i - top) * 34
    on = 0
    if i == sel
      on = 1
    end
    row_bg(x, yy, lw, 32, on)
    k = AT_SD_KEPT
    p = PU_GREEN
    if st_num(q, 1) == 0
      k = AT_SD_NOTKEPT
      p = PU_SLATE
    end
    st_t(F_SMALL, x + 12, yy + 6, st_f(q, 2), fit(lw - 110, th_ink()))
    st_chip(x + lw - 8 - dkw(F_TINY, k) - 18, yy + 5, k, p)
    hit(60 + i, x, yy, lw, 32)
  end
  q = st_rec(88, sel)
  px = x + w - dw
  st_card(px, y, dw, h)
  yy = st_wrap(F_BODY, px + 18, y + 16, st_f(q, 2), fit(dw - 36, th_ink()))
  st_t(F_SMALL, px + 18, yy + 2, st_f(q, 4), fit(dw - 36, th_muted()))
  yy += 36
  sep(px + 18, yy, dw - 36)
  st_wrap(F_SMALL, px + 18, yy + 14, st_f(q, 3), fit(dw - 36, th_ink()))
  dk(F_SMALL, px + 18, y + h - 54, AT_SD_HIST, th_muted())
  dk(F_SMALL, px + 18, y + h - 34, AT_SD_HIST2, th_muted())
endfn

; ---------------------------------------------------------------- the window
fn st_draw win:i64 x:i64 y:i64 w:i64 h:i64
  st_load()
  appcard(x, y, w, h)
  bx = x + 24
  bw = w - 48
  yy = y + TITLEH + 14
  tab = as_get(win, ST_TAB)
  segs(10, bx, yy, ST_N << 32 | 108, AT_SD_T0 << 8 | tab)
  v = st_rec(86, 0)
  p = st_f(v, 2)
  rx = bx + bw - st_w(F_SMALL, p)
  st_t(F_SMALL, rx, yy + 9, p, fit(90, th_muted()))
  p = st_f(v, 1)
  rx -= st_w(F_SMALL, p) + 10
  st_t(F_SMALL, rx, yy + 9, p, fit(90, th_muted()))
  dkr(F_SMALL, rx, yy + 9, AT_SD_PT, th_muted())
  yy += 52
  hh = y + h - 20 - yy
  if tab == 0
    st_map(win, bx, yy, bw, hh)
  end
  if tab == 1
    st_change(win, bx, yy, bw, hh)
  end
  if tab == 2
    st_fns(win, bx, yy, bw, hh)
  end
  if tab == 3
    st_score(win, bx, yy, bw, hh)
  end
  if tab == 4
    st_hist(win, bx, yy, bw, hh)
  end
endfn

fn st_click win:i64 id:i64
  if id >= 10
    if id < 10 + ST_N
      as_set(win, ST_TAB, id - 10)
    end
  end
  if id >= 20
    if id < 28
      as_set(win, ST_PART, id - 20)
    end
  end
  if id >= 40
    if id < 60
      as_set(win, ST_FN, id - 40)
      as_set(win, ST_LINE, 0)
    end
  end
  if id >= 60
    if id < 200
      as_set(win, ST_HIST, id - 60)
    end
  end
  if id >= 200
    ; pressed again: nothing is chosen
    v = id - 200
    if id >= 600
      rows = static STUR
      v = rows.u64[imin(id - 600, 199)]
    end
    if as_get(win, ST_LINE) == v
      v = 0
    end
    as_set(win, ST_LINE, v)
  end
endfn

fn st_key win:i64 c:i64 mods:i64
  st_load()
  tab = as_get(win, ST_TAB)
  if c == 200
    as_set(win, ST_TAB, (tab + ST_N - 1) % ST_N)
  end
  if c == 201
    as_set(win, ST_TAB, (tab + 1) % ST_N)
  end
  d = 0
  if c == 202
    d = 0 - 1
  end
  if c == 203
    d = 1
  end
  if tab == 2
    if c == 13
      as_set(win, ST_FN, (as_get(win, ST_FN) + 1) % st_n(78))
      as_set(win, ST_LINE, 0)
    end
  end
  if d == 0
    ret
  end
  if tab == 0
    as_set(win, ST_PART, clamp(as_get(win, ST_PART) + d, 0, st_n(80) - 1))
  end
  if tab == 2
    ; the lines of this function, as they are numbered in its file
    ln = st_nth(78, as_get(win, ST_FN)) + 1
    lo = st_num(ln, 1)
    hi = st_num(st_skip(ln, 87) - 1, 1)
    v = as_get(win, ST_LINE)
    if v == 0
      v = lo
    else
      v = clamp(v + d, lo, hi)
    end
    as_set(win, ST_LINE, v)
  end
  if tab == 4
    as_set(win, ST_HIST, clamp(as_get(win, ST_HIST) + d, 0, st_n(88) - 1))
  end
endfn
