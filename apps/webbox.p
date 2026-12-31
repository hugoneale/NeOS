; apps/webbox.p: boxes and how they stand among each other: blocks one under another with margins that meet, boxes at the side that
; lines run round (float), boxes in a line (inline-block), rows and columns that share their room (flex), grids, and boxes that are
; moved or taken out of the page (position). apps/weblay.p has the lines, the lists and the tables; the two call each other.
; A box whose place is not known yet is laid out at (0, 0) and then moved with everything in it (lay_shift): what it brought is one
; run of pieces in WFR and one run of rows in WAB, so moving is walking those and its elements.
; WLB: the state of the layout, words L_
static WLB 512
const L_FLN 0
const L_FLB 1
const L_CBH 2
const L_FH 3
const L_LPC 4
const L_LBX 5
const L_LBW 6
const L_ABN 7
const L_ITN 8
const L_STK 9
const L_SKIPM 10
const L_NOMT 11
const L_OMB 12
const L_TMB 13
const L_AGAIN 14
const L_LYN 15
const L_BX0 16
const L_BX1 17
const L_BNEXT 18
const L_ML 19
const L_IMN 20
const L_TKN 21
const L_SY 22
const L_CLN 23
const L_NAT 24
; floats that lines have to run round: side (1 left, 2 right), x0, x1, y0, y1
const WFLT_N 2000
static WFLT 80000
; boxes taken out of the page, laid out when the rest stands: element, where it would have stood
const WAB_N 4000
static WAB 96000
; a line put aside while a box inside it is laid out: 16 words for each
const WLSTK_N 600
static WLSTK 76800
; the parts of rows and grids that are being laid out, one inside another: 16 words each (IT_)
const WIT_N 12000
static WIT 1536000
const IT_N 0
const IT_BASE 1
const IT_MIN 2
const IT_MAX 3
const IT_W 4
const IT_H 5
const IT_FR 6
const IT_AR 7
const IT_ML 8
const IT_MR 9
const IT_MT 10
const IT_MB 11
const IT_LINE 12
const IT_DONE 13
; in a grid: first column | how many << 16, first row | how many << 16
const IT_C 14
const IT_R 15
; columns and rows of grids: 8 words each (TK_)
const WTK_N 4000
static WTK 256000
const TK_LO 0
const TK_HI 1
const TK_BASE 2
const TK_MAX 3
const TK_POS 4
const TK_FIT 5
; which places of the grid being filled are taken
const OCC_ROWS 1000
static WOCC 64000
; what is painted in which order: element (0 the page), its pieces first | end << 32, z, last element in it | 1 << 32 when it stays
; put while the page moves
const WLYR_N 1000
static WLYR 32000
; WCLP: for each element the row of WCLR its content is cut to (0: not cut); WCLR: x0, y0, x1, y1
static WCLP 192000
const WCLR_N 4000
static WCLR 128000
const FK_SET 4

fn lb k:i64 -> i64
  t = static WLB
  ret t.u64[k]
endfn

fn lb_set k:i64 v:i64
  t = static WLB
  t.u64[k] = v
endfn

fn it k:i64 f:i64 -> i64
  t = static WIT
  ret t.u64[k * 16 + f]
endfn

fn it_set k:i64 f:i64 v:i64
  t = static WIT
  t.u64[k * 16 + f] = v
endfn

fn tk k:i64 f:i64 -> i64
  t = static WTK
  ret t.u64[k * 8 + f]
endfn

fn tk_set k:i64 f:i64 v:i64
  t = static WTK
  t.u64[k * 8 + f] = v
endfn

; the line that is being filled, put aside and taken up again
fn li_push
  s = static WLSTK
  d = lb(L_STK)
  if d < WLSTK_N
    b = d * 16
    s.u64[b] = wg(G_LX0)
    s.u64[b + 1] = wg(G_LY)
    s.u64[b + 2] = wg(G_LW)
    s.u64[b + 3] = wg(G_LAL)
    s.u64[b + 4] = wg(G_LX4)
    s.u64[b + 5] = wg(G_LS)
    s.u64[b + 6] = wg(G_LSP)
    s.u64[b + 7] = wg(G_PMB)
    s.u64[b + 8] = wg(G_LNW)
    s.u64[b + 9] = lb(L_LPC)
    s.u64[b + 10] = lb(L_LBX)
    s.u64[b + 11] = lb(L_LBW)
    s.u64[b + 12] = lb(L_SKIPM)
  end
  lb_set(L_STK, d + 1)
endfn

fn li_pop
  s = static WLSTK
  d = lb(L_STK) - 1
  lb_set(L_STK, d)
  if d < WLSTK_N
    b = d * 16
    wg_set(G_LX0, s.u64[b])
    wg_set(G_LY, s.u64[b + 1])
    wg_set(G_LW, s.u64[b + 2])
    wg_set(G_LAL, s.u64[b + 3])
    wg_set(G_LX4, s.u64[b + 4])
    wg_set(G_LS, s.u64[b + 5])
    wg_set(G_LSP, s.u64[b + 6])
    wg_set(G_PMB, s.u64[b + 7])
    wg_set(G_LNW, s.u64[b + 8])
    lb_set(L_LPC, s.u64[b + 9])
    lb_set(L_LBX, s.u64[b + 10])
    lb_set(L_LBW, s.u64[b + 11])
    lb_set(L_SKIPM, s.u64[b + 12])
  end
endfn

; box n with everything in it, the pieces fr0 | end << 32 and the boxes taken out ar (the same way), moved by (dx, dy)
fn lay_shift n:i64 fr0:i64 ar:i64 dx:i64 dy:i64
  if dx | dy == 0
    ret
  end
  a = fr0 & 0xffffffff
  e = fr0 >> 32
  t = static WFR
  while a < e
    t.u64[a * 8 + FR_X] = t.u64[a * 8 + FR_X] + dx
    t.u64[a * 8 + FR_Y] = t.u64[a * 8 + FR_Y] + dy
    a += 1
  end
  b = static WAB
  a = ar & 0xffffffff
  e = ar >> 32
  while a < e
    b.u64[a * 3 + 1] = b.u64[a * 3 + 1] + dx
    b.u64[a * 3 + 2] = b.u64[a * 3 + 2] + dy
    a += 1
  end
  if n == 0
    ret
  end
  c = n
  loop
    if nd(c, N_FL) & NF_BOX != 0
      nd_set(c, N_X, nd(c, N_X) + dx)
      nd_set(c, N_Y, nd(c, N_Y) + dy)
    end
    k = nd(c, N_FIRST)
    if k == 0
      while c != n
        k = nd(c, N_NEXT)
        if k != 0
          break
        end
        c = nd(c, N_PAR)
      end
      if c == n
        break
      end
    end
    c = k
  end
endfn

; two margins that meet
fn mg_meet a:i64 b:i64 -> i64
  if a >= 0
    if b >= 0
      ret wmax(a, b)
    end
  else
    if b < 0
      ret wmin(a, b)
    end
  end
  ret a + b
endfn

; whether a box is taken out of the page
fn bx_out n:i64 -> i64
  p = st(n, S_POS)
  if p == 2
    ret 1
  end
  if p == 3
    ret 1
  end
  ret 0
endfn

; whether box n keeps its floats and its margins to itself
fn bx_own n:i64 -> i64
  d = st(n, S_DISP)
  plain = 0
  if d == D_BLOCK
    plain = 1
  end
  if d == D_LI
    plain = 1
  end
  if plain == 0
    ret 1
  end
  if st(n, S_OVER) != 0
    ret 1
  end
  if st(n, S_FLOAT) != 0
    ret 1
  end
  ret bx_out(n)
endfn

; whether the margin of what stands first in n goes through n's own upper edge
fn bx_open n:i64 -> i64
  if bx_own(n) != 0
    ret 0
  end
  if li_replaced(nd(n, N_TAG)) != 0
    ret 0
  end
  if st(n, S_BT) != 0
    ret 0
  end
  if st(n, S_PT) != 0
    ret 0
  end
  ret 1
endfn

fn tx_blank n:i64 -> i64
  t = static WTX
  a = nd(n, N_A)
  m = nd(n, N_B)
  for i 0 m
    c = t[a + i]
    if c != 32
      if c != 10
        ret 0
      end
    end
  end
  ret 1
endfn

; the margin over n, with those of the boxes that stand first in it
fn bx_mt n:i64 -> i64
  m = wl_res(st(n, S_MT), 0)
  loop
    if bx_open(n) == 0
      break
    end
    c = nd(n, N_FIRST)
    next = 0
    while c != 0
      if nd(c, N_KIND) == NK_TEXT
        if tx_blank(c) == 0
          break
        end
      else
        d = st(c, S_DISP)
        skip = 0
        if d == D_NONE
          skip = 1
        end
        if bx_out(c) != 0
          skip = 1
        end
        if st(c, S_FLOAT) != 0
          skip = 1
        end
        if skip == 0
          if d_block(d) != 0
            next = c
          end
          break
        end
      end
      c = nd(c, N_NEXT)
    end
    if next == 0
      break
    end
    n = next
    m = mg_meet(m, wl_res(st(n, S_MT), 0))
  end
  ret m
endfn

; ---------------------------------------------------------------- floats
; the room between the floats from y down a line's height, inside [x0, x0 + w): L_BX0, L_BX1; L_BNEXT: where the next one ends
fn fl_band y:i64 x0:i64 w:i64
  t = static WFLT
  l = x0
  r = x0 + w
  next = 0
  a = lb(L_FLB)
  e = lb(L_FLN)
  while a < e
    k = a * 5
    y1 = t.u64[k + 4]
    if y1 > y
      if t.u64[k + 3] < y + 12
        if t.u64[k] == 1
          l = wmax(l, t.u64[k + 2])
        else
          r = wmin(r, t.u64[k + 1])
        end
        if next == 0
          next = y1
        end
        next = wmin(next, y1)
      end
    end
    a += 1
  end
  lb_set(L_BX0, l)
  lb_set(L_BX1, r)
  lb_set(L_BNEXT, next)
endfn

; where the floats on these sides (1 left, 2 right, 3 both) end, y at least
fn fl_bottom sides:i64 y:i64 -> i64
  t = static WFLT
  a = lb(L_FLB)
  e = lb(L_FLN)
  while a < e
    if t.u64[a * 5] & sides != 0
      y = wmax(y, t.u64[a * 5 + 4])
    end
    a += 1
  end
  ret y
endfn

; before the first piece of a line, w pixels wide: the line starts where the floats leave room for it
fn li_fit w:i64
  if lb(L_LPC) != 0
    ret
  end
  if lb(L_FLN) == lb(L_FLB)
    ret
  end
  pm = wg(G_PMB)
  y = wg(G_LY) + pm
  for k 0 200
    fl_band(y, lb(L_LBX), lb(L_LBW))
    if lb(L_BNEXT) == 0
      break
    end
    if lb(L_BX1) - lb(L_BX0) >= w
      break
    end
    y = lb(L_BNEXT)
  end
  wg_set(G_LY, y - pm)
  wg_set(G_LX0, lb(L_BX0))
  wg_set(G_LW, wmax(lb(L_BX1) - lb(L_BX0), 1))
endfn

; 1 for a picture and the like: not as wide or high as its place unless the page says so. A field is, in a row, a column or a grid
fn bx_solid n:i64 -> i64
  if li_replaced(nd(n, N_TAG)) == 0
    ret 0
  end
  ret 1 - wv_field(n)
endfn

; how wide box n wants to be when nothing makes it as wide as its place, without its margins
fn bx_fit n:i64 avail:i64 -> i64
  ml = wl_res(st(n, S_ML), avail)
  mr = wl_res(st(n, S_MR), avail)
  edge = st(n, S_BL) + st(n, S_BR) + wl_res(st(n, S_PL), avail) + wl_res(st(n, S_PR), avail)
  if st(n, S_MISC) & SM_BBOX != 0
    edge = 0
  end
  sw = st(n, S_W)
  w = 0
  if sw != WL_AUTO
    w = wl_res(sw, avail) + edge
  else
    if li_replaced(nd(n, N_TAG)) != 0
      ret li_box_size(n, avail)
    end
    mx = it_ms(n)
    w = wmin(wmax(lb(L_IMN), avail - ml - mr), mx)
  end
  v = st(n, S_MAXW)
  if v != WL_AUTO
    w = wmin(w, wl_res(v, avail) + edge)
  end
  v = st(n, S_MINW)
  if v != 0
    w = wmax(w, wl_res(v, avail) + edge)
  end
  ret wmax(w, 0)
endfn

; a box at the side
fn li_float c:i64
  k0 = wg(G_FRN)
  if k0 >= WMAXF
    ret
  end
  fr_set(k0, FR_KIND, FK_SET)
  fr_set(k0, FR_NODE, 0)
  fr_set(k0, FR_W, 0)
  fr_set(k0, FR_H, 0)
  wg_set(G_FRN, k0 + 1)
  a0 = lb(L_ABN)
  bw = lb(L_LBW)
  w = bx_fit(c, bw)
  li_push()
  wg_set(G_FORCE, 1)
  h = lay_block(c, 0, 0, w)
  li_pop()
  fe = wg(G_FRN)
  fr_set(k0, FR_LEN, fe - k0 - 1)
  ml = wl_res(st(c, S_ML), bw)
  mt = wl_res(st(c, S_MT), bw)
  mw = w + ml + wl_res(st(c, S_MR), bw)
  mh = h + mt + wl_res(st(c, S_MB), bw)
  left = 1
  if st(c, S_FLOAT) == 2
    left = 0
  end
  y = wg(G_LY) + wg(G_PMB)
  same = 0
  if lb(L_LPC) != 0
    if (wg(G_LX4) >> 2) + mw <= wg(G_LW)
      same = 1
    else
      y = wg(G_LY) + wg(G_MUP) + wg(G_MDN)
    end
  end
  cl = st(c, S_CLEAR)
  if cl != 0
    y = fl_bottom(cl, y)
  end
  if lb(L_FLN) > lb(L_FLB)
    t9 = static WFLT
    y = wmax(y, t9.u64[lb(L_FLN) * 5 - 2])
  end
  for q 0 200
    fl_band(y, lb(L_LBX), bw)
    if lb(L_BNEXT) == 0
      break
    end
    if lb(L_BX1) - lb(L_BX0) >= mw
      break
    end
    y = lb(L_BNEXT)
  end
  x = lb(L_BX0)
  if left == 0
    x = lb(L_BX1) - mw
  end
  lay_shift(c, (k0 + 1) | (fe << 32), a0 | (lb(L_ABN) << 32), x + ml, y + mt)
  n = lb(L_FLN)
  if n < WFLT_N
    if mh > 0
      t = static WFLT
      t.u64[n * 5] = 2 - left
      t.u64[n * 5 + 1] = x
      t.u64[n * 5 + 2] = x + mw
      t.u64[n * 5 + 3] = y
      t.u64[n * 5 + 4] = y + mh
      lb_set(L_FLN, n + 1)
    end
  end
  if lb(L_LPC) == 0
    wg_set(G_LS, fe)
  else
    if same != 0
      ; the line it was met in makes room
      wg_set(G_LW, wg(G_LW) - mw)
      if left != 0
        wg_set(G_LX0, wg(G_LX0) + mw)
        k = wg(G_LS)
        while k < k0
          fr_set(k, FR_X, fr(k, FR_X) + mw)
          k = li_hop(k)
        end
      end
    end
  end
endfn

; the piece after piece k of a line: a box in the line has its own pieces behind it
fn li_hop k:i64 -> i64
  if fr(k, FR_KIND) == FK_SET
    ret k + 1 + fr(k, FR_LEN)
  end
  ret k + 1
endfn

; a box in the line: laid out by itself, then one piece of the line; li_flush moves it to where it stands
fn li_ib c:i64
  bw = lb(L_LBW)
  w = bx_fit(c, bw)
  ml = wl_res(st(c, S_ML), bw)
  mt = wl_res(st(c, S_MT), bw)
  mb = wl_res(st(c, S_MB), bw)
  mw = w + ml + wl_res(st(c, S_MR), bw)
  li_fit(mw)
  x4 = wg(G_LX4)
  if x4 > 0
    if wg(G_LSP) != 0
      x4 += wf_adv(st(nd(c, N_PAR), S_FONT), 32)
      wg_set(G_LX4, x4)
    end
    if x4 + mw * 4 > wg(G_LW) * 4
      if wg(G_LNW) == 0
        li_flush(0)
        li_fit(mw)
      end
    end
  end
  wg_set(G_LSP, 0)
  k0 = wg(G_FRN)
  if k0 >= WMAXF
    ret
  end
  wg_set(G_MASC, 0)
  li_add(FK_SET, c, lb(L_ABN), 0, mw * 4)
  li_push()
  wg_set(G_FORCE, 1)
  h = lay_block(c, 0, 0, w)
  li_pop()
  fe = wg(G_FRN)
  fr_set(k0, FR_LEN, fe - k0 - 1)
  fr_set(k0, FR_OFF, fr(k0, FR_OFF) | (lb(L_ABN) << 32))
  ; the last line of text in it stands on the line around it
  base = h
  k = fe - 1
  while k > k0
    if fr(k, FR_KIND) == FK_TEXT
      if st(c, S_OVER) == 0
        base = fr(k, FR_Y) + wf_asc(st(nd(fr(k, FR_NODE), N_PAR), S_FONT))
      end
      break
    end
    k -= 1
  end
  up = base + mt
  dn = h - base + mb
  li_across(c, h + mt + mb, up, dn)
  fr_set(k0, FR_Y, (wg(G_MUP) & 0xffff) | (wg(G_MUP) << 16))
  fr_set(k0, FR_H, (wg(G_MDN) & 0xffff) | (h << 16))
endfn

; how much of a piece of element c, h high, lies over (G_MUP) and under (G_MDN) the line its letters stand on
fn li_across c:i64 h:i64 up:i64 dn:i64
  m = st(c, S_MISC)
  if m & SM_MID != 0
    up = h / 2 + st(nd(c, N_PAR), S_FS) / 4
    dn = h - up
  end
  if m & SM_TOP != 0
    li_metrics(nd(c, N_PAR))
    up = wmin(h, wg(G_MASC))
    dn = h - up
  end
  wg_set(G_MUP, wmax(up, 0))
  wg_set(G_MDN, wmax(dn, 0))
endfn

; ---------------------------------------------------------------- blocks
; a picture or a field as a box of its own at (x, y), w wide when force is 1. Returns its height
fn lay_piece n:i64 x:i64 y:i64 w:i64 force:i64 fh:i64 -> i64
  pw = li_box_size(n, w)
  h = wg(G_BH)
  k = wg(G_FRN)
  if k >= WMAXF
    ret 0
  end
  kind = FK_BOX
  if pw == 0
    m = wg(G_BLEN)
    if m == 0
      ret 0
    end
    kind = FK_TEXT
    f = st(n, S_FONT)
    pw = wmin(wf_w4(f, wg(G_BOFF), m) >> 2, w)
    wg_set(G_BLEN, wd_fit(f, wg(G_BOFF), m, w))
    h = wf_lh(f)
  else
    if force != 0
      if st(n, S_H) == WL_AUTO
        if nd(n, N_TAG) == TG_IMG
          h = h * w / pw
        end
      end
      pw = w
    else
      l = st(n, S_ML)
      r = st(n, S_MR)
      if l == WL_AUTO
        if r == WL_AUTO
          x += (w - pw) / 2
        else
          x += w - pw - wl_res(r, w)
        end
      else
        x += wl_res(l, w)
      end
    end
    if fh >= 0
      h = fh
    end
  end
  fr_set(k, FR_KIND, kind)
  fr_set(k, FR_X, x)
  fr_set(k, FR_Y, y)
  fr_set(k, FR_W, pw)
  fr_set(k, FR_H, h)
  fr_set(k, FR_NODE, n)
  fr_set(k, FR_OFF, wg(G_BOFF))
  fr_set(k, FR_LEN, wg(G_BLEN))
  wg_set(G_FRN, k + 1)
  wg_set(G_DOCW, wmax(wg(G_DOCW), x + pw))
  ret h
endfn

; how wide box n is in the width w; L_ML: how far in from the left it stands
fn bx_width n:i64 w:i64 edge:i64 -> i64
  l = st(n, S_ML)
  r = st(n, S_MR)
  ml = wl_res(l, w)
  mr = wl_res(r, w)
  avail = wmax(w - ml - mr, 0)
  bw = avail
  set = 0
  if st(n, S_MISC) & SM_BBOX != 0
    edge = 0
  end
  sw = st(n, S_W)
  if sw != WL_AUTO
    bw = wl_res(sw, w) + edge
    set = 1
  end
  mx = st(n, S_MAXW)
  if mx != WL_AUTO
    m = wl_res(mx, w) + edge
    if bw > m
      bw = m
      set = 1
    end
  end
  mn = st(n, S_MINW)
  if mn != 0
    bw = wmax(bw, wl_res(mn, w) + edge)
  end
  ; a page made for a wider window is not followed off the side of this one
  if bw > avail
    if avail > 0
      bw = avail
    end
  end
  if set != 0
    if bw < avail
      if l == WL_AUTO
        if r == WL_AUTO
          ml += (avail - bw) / 2
        else
          ml += avail - bw
        end
      end
    end
  end
  lb_set(L_ML, ml)
  ret bw
endfn

; a height from the style in pixels of the content, when it is known: v against the box around (cbh, -1 when that is not known)
fn bx_h v:i64 cbh:i64 off:i64 -> i64
  if v == WL_AUTO
    ret -1
  end
  if v >= WL_PCT
    if cbh < 0
      ret -1
    end
  end
  ret wmax(wl_res(v, cbh) - off, 0)
endfn

; box n in the width w from (x, y): its own place, then everything inside it. Returns its height without its margins.
; G_FORCE 1: the box is exactly w wide, its margins are seen to; L_FH: exactly this high (-1: as high as it gets)
fn lay_block n:i64 x:i64 y:i64 w:i64 -> i64
  force = wg(G_FORCE)
  wg_set(G_FORCE, 0)
  fh = lb(L_FH)
  lb_set(L_FH, -1)
  nomt = lb(L_NOMT)
  lb_set(L_NOMT, 0)
  lb_set(L_OMB, 0)
  if li_replaced(nd(n, N_TAG)) != 0
    ret lay_piece(n, x, y, w, force, fh)
  end
  fr0 = wg(G_FRN)
  a0 = lb(L_ABN)
  own = bx_own(n) | force
  fbase = lb(L_FLB)
  if own != 0
    lb_set(L_FLB, lb(L_FLN))
  end
  d = st(n, S_DISP)
  h = 0
  if d == D_TABLE
    ml = 0
    mr = 0
    if force == 0
      ml = wmax(wl_res(st(n, S_ML), w), 0)
      mr = wmax(wl_res(st(n, S_MR), w), 0)
    end
    h = lay_table(n, x + ml, y, wmax(w - ml - mr, 1))
  else
    h = lay_inside(n, x, y, w, force | (nomt << 1) | (own << 2), fh)
  end
  if own != 0
    lb_set(L_FLN, lb(L_FLB))
    lb_set(L_FLB, fbase)
  end
  bx_move(n, fr0, a0, w)
  ret h
endfn

fn lay_inside n:i64 x:i64 y:i64 w:i64 how:i64 fh:i64 -> i64
  force = how & 1
  own = how >> 2
  bl = st(n, S_BL)
  pl = wl_res(st(n, S_PL), w)
  edge = bl + st(n, S_BR) + pl + wl_res(st(n, S_PR), w)
  bw = w
  if force == 0
    bw = bx_width(n, w, edge)
    x += lb(L_ML)
  end
  nd_set(n, N_X, x)
  nd_set(n, N_Y, y)
  nd_set(n, N_W, bw)
  nd_set(n, N_FL, nd(n, N_FL) | NF_BOX)
  top = st(n, S_BT) + wl_res(st(n, S_PT), w)
  bot = st(n, S_BB) + wl_res(st(n, S_PB), w)
  edv = top + bot
  off = 0
  if st(n, S_MISC) & SM_BBOX != 0
    off = edv
  end
  cbh = lb(L_CBH)
  exact = st(n, S_OVER)
  hgt = bx_h(st(n, S_H), cbh, off)
  if hgt < 0
    if st(n, S_ASPECT) > 0
      hgt = wmax(bw * 1000 / st(n, S_ASPECT) - edv, 0)
    end
  end
  if fh >= 0
    hgt = wmax(fh - edv, 0)
    exact = 1
  end
  mn = bx_h(st(n, S_MINH), cbh, off)
  mx = bx_h(st(n, S_MAXH), cbh, off)
  if mx >= 0
    if hgt > mx
      hgt = mx
    end
  end
  if hgt >= 0
    hgt = wmax(hgt, mn)
  end
  if hgt == 0
    exact = 1
  end
  if n != 1
    lb_set(L_CBH, hgt)
  end
  lb_set(L_TMB, 0)
  cw = wmax(bw - edge, 1)
  d = st(n, S_DISP)
  kept = hgt
  inner = 0
  if hgt < 0
    ; a row that is at least so high shares that out, too
    if mn > 0
      kept = 0 - mn - 1
    end
  end
  if d == D_FLEX
    inner = lay_flex(n, x + bl + pl, y + top, cw, kept)
  else
    if d == D_IFLEX
      inner = lay_flex(n, x + bl + pl, y + top, cw, kept)
    else
      if d == D_GRID
        inner = lay_grid(n, x + bl + pl, y + top, cw, kept)
      else
        if d == D_IGRID
          inner = lay_grid(n, x + bl + pl, y + top, cw, kept)
        else
          lb_set(L_SKIPM, (how >> 1) & 1)
          inner = lay_flow(n, x + bl + pl, y + top, cw)
          ; the margin under what stands last goes through the lower edge when nothing is in its way
          if own | bot != 0
            inner += wmax(lb(L_TMB), 0)
          else
            if hgt >= 0
              inner += wmax(lb(L_TMB), 0)
            else
              lb_set(L_OMB, lb(L_TMB))
            end
          end
          if own != 0
            inner = wmax(inner, fl_bottom(3, y + top) - y - top)
          else
            if st(n, S_MISC) & SM_CFIX != 0
              inner = wmax(inner, fl_bottom(3, y + top) - y - top)
            end
          end
        end
      end
    end
  end
  lb_set(L_CBH, cbh)
  if d == D_LI
    lay_marker(n, x + bl + pl, y + top)
  end
  nat = inner
  if hgt >= 0
    if exact != 0
      inner = hgt
    else
      inner = wmax(inner, hgt)
    end
  end
  if mx >= 0
    if inner > mx
      if exact != 0
        inner = mx
      end
    end
  end
  inner = wmax(inner, mn)
  h = inner + edv
  nd_set(n, N_H, h)
  if nd(n, N_TAG) == TG_BUTTON
    if inner > nat
      ; the words of a button stand in its middle
      lb_set(L_NAT, (inner - nat) / 2)
      bx_middle(n)
    end
  end
  wg_set(G_DOCW, wmax(wg(G_DOCW), x + bw))
  ret h
endfn

; what stands in n goes down by L_NAT
fn bx_middle n:i64
  dy = lb(L_NAT)
  k = wg(G_FRN) - 1
  while k >= 0
    a = fr(k, FR_NODE)
    while a > n
      a = nd(a, N_PAR)
    end
    if a != n
      break
    end
    fr_set(k, FR_Y, fr(k, FR_Y) + dy)
    k -= 1
  end
  c = nd(n, N_FIRST)
  while c != 0
    if nd(c, N_KIND) == NK_EL
      lay_shift(c, 0, 0, 0, dy)
    end
    c = nd(c, N_NEXT)
  end
endfn

; a box that is moved from where it stands: position: relative, transform: translate
fn bx_move n:i64 fr0:i64 a0:i64 w:i64
  dx = 0
  dy = 0
  if st(n, S_POS) == 1
    v = st(n, S_LEFT)
    if v != WL_AUTO
      dx = wl_res(v, w)
    else
      dx = 0 - wl_res(st(n, S_RIGHT), w)
    end
    cbh = wmax(lb(L_CBH), 0)
    v = st(n, S_TOP)
    if v != WL_AUTO
      dy = wl_res(v, cbh)
    else
      dy = 0 - wl_res(st(n, S_BOTTOM), cbh)
    end
  end
  dx += bx_tr(st(n, S_TRX), nd(n, N_W))
  dy += bx_tr(st(n, S_TRY), nd(n, N_H))
  if dx | dy != 0
    lay_shift(n, fr0 | (wg(G_FRN) << 32), a0 | (lb(L_ABN) << 32), dx, dy)
  end
endfn

fn bx_tr v:i64 size:i64 -> i64
  if v & 1 == 0
    ret sar(v, 1)
  end
  m = sar(v, 1) * size
  if m < 0
    ret 0 - (0 - m) / 100000
  end
  ret m / 100000
endfn

; a box in the middle of what is being laid out: the line ends, the box is laid out under it, a new line starts under the box
fn li_block c:i64
  li_flush(0)
  cl = st(c, S_CLEAR)
  x0 = lb(L_LBX)
  lw = lb(L_LBW)
  ly = wg(G_LY)
  gap = 0
  if lb(L_SKIPM) == 0
    gap = mg_meet(wg(G_PMB), bx_mt(c))
  end
  y = ly + gap
  if cl != 0
    y = fl_bottom(cl, y)
  end
  own = bx_own(c)
  x = x0
  w = lw
  if lb(L_FLN) != lb(L_FLB)
    if own != 0
      ; it does not run round the floats: it stands beside them, or under them when there is too little room
      need = 80
      if st(c, S_W) != WL_AUTO
        need = bx_fit(c, lw)
      end
      need = wmin(need, lw)
      for q 0 200
        fl_band(y, x0, lw)
        if lb(L_BNEXT) == 0
          break
        end
        if lb(L_BX1) - lb(L_BX0) >= need
          break
        end
        y = lb(L_BNEXT)
      end
      x = lb(L_BX0)
      w = lb(L_BX1) - x
    end
  end
  li_push()
  lb_set(L_NOMT, bx_open(c))
  h = lay_block(c, x, y, w)
  omb = lb(L_OMB)
  li_pop()
  lb_set(L_SKIPM, 0)
  mb = mg_meet(wl_res(st(c, S_MB), 0), omb)
  if own == 0
    if h == 0
      ; an empty box: the margins over and under it meet, too
      mb = mg_meet(gap, mb)
      y = ly
    end
  end
  wg_set(G_LY, y + h)
  wg_set(G_LX4, 0)
  wg_set(G_LSP, 0)
  wg_set(G_LS, wg(G_FRN))
  lb_set(L_LPC, 0)
  wg_set(G_PMB, mb)
endfn

; ---------------------------------------------------------------- rows and columns
; the widest a part c (an element or a piece of text) would be, without its margins; L_IMN the narrowest
fn it_ms c:i64 -> i64
  if nd(c, N_KIND) == NK_TEXT
    r = ms_text(c)
    lb_set(L_IMN, wg(G_MMIN))
    ret r
  end
  r = ms_el(c)
  m = wmax(wl_res(st(c, S_ML), 0), 0) + wmax(wl_res(st(c, S_MR), 0), 0)
  lb_set(L_IMN, wmax(wg(G_MMIN) - m, 0))
  ret wmax(r - m, 0)
endfn

; part k laid out at (0, 0), w wide and h high (-1: as high as it gets); its pieces are noted, its height is returned
fn it_lay k:i64 w:i64 h:i64 -> i64
  c = it(k, IT_N)
  old = it(k, IT_FR)
  if old != 0
    ; laid out before with another size: what it brought then is not shown
    a = old & 0xffffffff
    e = old >> 32
    while a < e
      fr_set(a, FR_KIND, 0)
      fr_set(a, FR_W, 0)
      fr_set(a, FR_H, 0)
      a += 1
    end
    b = static WAB
    a = it(k, IT_AR) & 0xffffffff
    e = it(k, IT_AR) >> 32
    while a < e
      b.u64[a * 3] = 0
      a += 1
    end
  end
  f0 = wg(G_FRN)
  a0 = lb(L_ABN)
  r = 0
  li_push()
  if nd(c, N_KIND) == NK_TEXT
    li_begin(0, 0, w, st(nd(c, N_PAR), S_ALIGN))
    li_text(c)
    li_flush(0)
    r = wg(G_LY)
  else
    wg_set(G_FORCE, 1)
    lb_set(L_FH, h)
    r = lay_block(c, 0, 0, w)
  end
  li_pop()
  it_set(k, IT_FR, f0 | (wg(G_FRN) << 32))
  it_set(k, IT_AR, a0 | (lb(L_ABN) << 32))
  it_set(k, IT_W, w)
  it_set(k, IT_H, r)
  ret r
endfn

fn it_move k:i64 x:i64 y:i64
  c = it(k, IT_N)
  if nd(c, N_KIND) == NK_TEXT
    c = 0
  end
  lay_shift(c, it(k, IT_FR), it(k, IT_AR), x, y)
endfn

; part k becomes h high. What is inside is laid out again only where its own places depend on the height
fn it_high k:i64 h:i64
  if h == it(k, IT_H)
    ret
  end
  c = it(k, IT_N)
  if nd(c, N_KIND) == NK_TEXT
    ret
  end
  again = 0
  d = st(c, S_DISP)
  if d == D_FLEX
    again = 1
  end
  if d == D_GRID
    again = 1
  end
  if nd(c, N_TAG) == TG_BUTTON
    again = 1
  end
  q = nd(c, N_FIRST)
  while q != 0
    if nd(q, N_KIND) == NK_EL
      v = st(q, S_H)
      if v >= WL_PCT
        if v != WL_AUTO
          again = 1
        end
      end
    end
    q = nd(q, N_NEXT)
  end
  if li_replaced(nd(c, N_TAG)) != 0
    a = it(k, IT_FR) & 0xffffffff
    if a < wg(G_FRN)
      fr_set(a, FR_H, h)
    end
    it_set(k, IT_H, h)
    ret
  end
  if again != 0
    if lb(L_AGAIN) < 4000
      lb_set(L_AGAIN, lb(L_AGAIN) + 1)
      r = it_lay(k, it(k, IT_W), h)
      ret
    end
  end
  nd_set(c, N_H, h)
  it_set(k, IT_H, h)
endfn

; the parts of n, in the turn their style gives them, from row `from` of WIT. Returns how many
fn it_all n:i64 from:i64 cw:i64 -> i64
  k = from
  sorted = 1
  last = 0
  c = nd(n, N_FIRST)
  while c != 0
    take = 1
    if nd(c, N_KIND) == NK_TEXT
      take = 1 - tx_blank(c)
    else
      if st(c, S_DISP) == D_NONE
        take = 0
      else
        if bx_out(c) != 0
          ab_add(c, wg(G_LX0), wg(G_LY))
          take = 0
        end
      end
      if nd(c, N_TAG) == TG_BR
        take = 0
      end
    end
    if take != 0
      if k >= WIT_N
        break
      end
      for q 0 16
        it_set(k, q, 0)
      end
      it_set(k, IT_N, c)
      if nd(c, N_KIND) == NK_EL
        o = st(c, S_ORDER)
        if o < last
          sorted = 0
        end
        last = o
        it_set(k, IT_ML, wl_res(st(c, S_ML), cw))
        it_set(k, IT_MR, wl_res(st(c, S_MR), cw))
        it_set(k, IT_MT, wl_res(st(c, S_MT), cw))
        it_set(k, IT_MB, wl_res(st(c, S_MB), cw))
      else
        if last > 0
          sorted = 0
        end
      end
      k += 1
    end
    c = nd(c, N_NEXT)
  end
  lb_set(L_ITN, k)
  if sorted == 0
    ; a few parts change places: one after another is moved back to where it belongs
    i = from + 1
    while i < k
      j = i
      while j > from
        if it_turn(j - 1) <= it_turn(j)
          break
        end
        for q 0 16
          v = it(j, q)
          it_set(j, q, it(j - 1, q))
          it_set(j - 1, q, v)
        end
        j -= 1
      end
      i += 1
    end
  end
  ret k - from
endfn

fn it_turn k:i64 -> i64
  c = it(k, IT_N)
  if nd(c, N_KIND) == NK_TEXT
    ret 0
  end
  ret st(c, S_ORDER)
endfn

; how part k stands across the row or in its place: its own wish, else the row's
fn it_across k:i64 all:i64 own:i64 -> i64
  c = it(k, IT_N)
  a = 0
  if nd(c, N_KIND) == NK_EL
    a = st(c, own)
  end
  if a == 0
    a = all
  end
  if a == 0
    a = A_STRETCH
  end
  ret a
endfn

; sizes along the row for the parts a..e, whose hoped-for sizes with margins and gaps come to `used`, in `room`
fn fx_share a:i64 e:i64 room:i64 used:i64
  free = room - used
  grow = 0
  if free > 0
    grow = 1
  end
  for k a e
    it_set(k, IT_DONE, 0)
  end
  for round 0 12
    ; what is left, counted anew, and among how many it goes
    total = 0
    left = room
    for k a e
      if it(k, IT_DONE) != 0
        left -= it(k, IT_W)
      else
        left -= it(k, IT_BASE)
        c = it(k, IT_N)
        if nd(c, N_KIND) == NK_EL
          if grow != 0
            total += st(c, S_GROW)
          else
            total += st(c, S_SHRINK) * it(k, IT_BASE)
          end
        else
          if grow == 0
            total += 1000 * it(k, IT_BASE)
          end
        end
      end
      left = left - it(k, IT_ML) - it(k, IT_MR) - it(k, IT_LINE)
    end
    if total == 0
      left = 0
    end
    if grow != 0
      if total < 1000
        ; less than a whole share is asked for: only that much is given
        left = left * total / 1000
      end
      left = wmax(left, 0)
    else
      left = wmin(left, 0)
    end
    over = 0
    given = 0
    sofar = 0
    for k a e
      if it(k, IT_DONE) == 0
        c = it(k, IT_N)
        f = 0
        if nd(c, N_KIND) == NK_EL
          f = st(c, S_SHRINK)
          if grow != 0
            f = st(c, S_GROW)
          end
        else
          if grow == 0
            f = 1000
          end
        end
        if grow == 0
          f = f * it(k, IT_BASE)
        end
        w = it(k, IT_BASE)
        if total > 0
          ; shares are counted from the start, so that no pixel is lost
          sofar += f
          upto = left * sofar / total
          w += upto - given
          given = upto
        end
        v = wmax(wmin(w, it(k, IT_MAX)), it(k, IT_MIN))
        it_set(k, IT_W, v)
        over += v - w
      end
    end
    if over == 0
      break
    end
    ; those held at their least or most stay there, the others share again
    done = 0
    for k a e
      if it(k, IT_DONE) == 0
        v = it(k, IT_W)
        hold = 0
        if over > 0
          if v == it(k, IT_MIN)
            hold = 1
          end
        else
          if v == it(k, IT_MAX)
            hold = 1
          end
        end
        if hold != 0
          it_set(k, IT_DONE, 1)
        else
          done = 1
        end
      end
    end
    if done == 0
      break
    end
  end
endfn

; the first gap and the gap between, in 64ths of a pixel, for n things with `free` pixels left, placed as j says: first | between << 32
fn fx_place j:i64 free:i64 n:i64 -> i64
  first = 0
  gap = 0
  free = free * 64
  if j == A_CENTER
    first = free / 2
  end
  if j == A_END
    first = free
  end
  if free > 0
    if j == A_BETWEEN
      if n > 1
        gap = free / (n - 1)
      end
    end
    if j == A_AROUND
      gap = free / n
      first = gap / 2
    end
    if j == A_EVENLY
      gap = free / (n + 1)
      first = gap
    end
  end
  if first < 0
    ; what does not fit goes over the end, not over the start, where it could not be reached
    first = 0
  end
  ret first | (gap << 32)
endfn

; the parts of n in rows (or one column) from (cx, cy), cw wide; ch: how high the inside is, -1 when that follows from what is in
; it, -(m + 1) when it is at least m. Returns how high it got
fn lay_flex n:i64 cx:i64 cy:i64 cw:i64 ch:i64 -> i64
  wg_set(G_LX0, cx)
  wg_set(G_LY, cy)
  from = lb(L_ITN)
  cnt = it_all(n, from, cw)
  if cnt == 0
    lb_set(L_ITN, from)
    ret 0
  end
  least = 0
  if ch < -1
    least = 0 - ch - 1
    ch = -1
  end
  if st(n, S_MISC) & SM_COLUMN != 0
    r = fx_column(n, cx, cy, cw, ch, least)
    lb_set(L_ITN, from)
    ret r
  end
  end1 = from + cnt
  gap = wl_res(st(n, S_GAPC), cw)
  gapr = wl_res(st(n, S_GAPR), wmax(ch, 0))
  for k from end1
    fx_base(k, cw)
  end
  wrap = st(n, S_MISC) & SM_WRAP
  ; how high the lines are is known only when all are laid out: first all of them, then their places
  a = from
  y = 0
  lines = 0
  while a < end1
    used = 0
    e = a
    while e < end1
      u = wmax(wmin(it(e, IT_BASE), it(e, IT_MAX)), it(e, IT_MIN)) + it(e, IT_ML) + it(e, IT_MR)
      g = 0
      if e > a
        g = gap
      end
      if wrap != 0
        if e > a
          if used + g + u > cw
            break
          end
        end
      end
      it_set(e, IT_LINE, g)
      used += g + u
      e += 1
    end
    fx_share(a, e, cw, used)
    lh = 0
    for k a e
      lh = wmax(lh, it_lay(k, it(k, IT_W), -1) + it(k, IT_MT) + it(k, IT_MB))
    end
    lines += 1
    for k a e
      it_set(k, IT_DONE, a | (e << 32))
      it_set(k, IT_C, y)
      it_set(k, IT_R, lh)
    end
    y += lh + gapr
    a = e
  end
  y -= gapr
  high = y
  if ch >= 0
    high = ch
  else
    high = wmax(high, least)
  end
  free = high - y
  acc = st(n, S_AC)
  firstl = 0
  gapl = 0
  extra = 0
  if lines == 1
    if free != 0
      extra = free
    end
  else
    if free > 0
      if acc == 0
        acc = A_STRETCH
      end
      if acc == A_STRETCH
        extra = free / lines
        gapl = 0
      else
        p = fx_place(acc, free, lines)
        firstl = p & 0xffffffff
        gapl = p >> 32
      end
    end
  end
  a = from
  ln = 0
  while a < end1
    e = it(a, IT_DONE) >> 32
    top = cy + it(a, IT_C) + ((firstl + ln * gapl + 32) >> 6) + ln * extra
    fx_row(n, a | (e << 32), cx, cw, top, it(a, IT_R) + extra)
    ln += 1
    a = e
  end
  lb_set(L_ITN, from)
  ret wmax(high, y)
endfn

; the size part k would like to have along a row in cw, its least and its most
fn fx_base k:i64 cw:i64
  c = it(k, IT_N)
  el = 0
  own = WL_AUTO
  if nd(c, N_KIND) == NK_EL
    if li_replaced(nd(c, N_TAG)) == 0
      el = 1
      own = st(c, S_W)
      st_set(c, S_W, WL_AUTO)
    end
  end
  mx = it_ms(c)
  mn = lb(L_IMN)
  if el != 0
    st_set(c, S_W, own)
  end
  if nd(c, N_KIND) == NK_TEXT
    it_set(k, IT_BASE, mx)
    it_set(k, IT_MIN, mn)
    it_set(k, IT_MAX, 1000000)
    ret
  end
  edge = st(c, S_BL) + st(c, S_BR) + wl_res(st(c, S_PL), cw) + wl_res(st(c, S_PR), cw)
  add = edge
  if st(c, S_MISC) & SM_BBOX != 0
    add = 0
  end
  b = mx
  sw = st(c, S_W)
  if sw != WL_AUTO
    b = wl_res(sw, cw) + add
    mn = wmin(mn, b)
  end
  ba = st(c, S_BASIS)
  if ba != WL_AUTO
    b = wl_res(ba, cw) + add
  end
  b = wmax(b, edge)
  if st(c, S_OVER) != 0
    mn = edge
  end
  v = st(c, S_MAXW)
  top = 1000000
  if v != WL_AUTO
    top = wl_res(v, cw) + add
    mn = wmin(mn, top)
  end
  v = st(c, S_MINW)
  if v != 0
    mn = wl_res(v, cw) + add
  end
  ; nothing is pushed off the side of the window by a part that will not get narrower
  mn = wmin(mn, wmax(cw, 1))
  it_set(k, IT_BASE, b)
  it_set(k, IT_MIN, mn)
  it_set(k, IT_MAX, top)
endfn

; whether a margin of part k is to take up what is left: 1 the first side, 2 the second
fn it_auto k:i64 s1:i64 s2:i64 -> i64
  c = it(k, IT_N)
  r = 0
  if nd(c, N_KIND) == NK_EL
    if st(c, s1) == WL_AUTO
      r = 1
    end
    if st(c, s2) == WL_AUTO
      r = r | 2
    end
  end
  ret r
endfn

; one row: the parts a | e << 32 get their places from cx, top; the row is lh high
fn fx_row n:i64 ae:i64 cx:i64 cw:i64 top:i64 lh:i64
  a = ae & 0xffffffff
  e = ae >> 32
  used = 0
  autos = 0
  for k a e
    used += it(k, IT_W) + it(k, IT_ML) + it(k, IT_MR) + it(k, IT_LINE)
    m = it_auto(k, S_ML, S_MR)
    autos += (m & 1) + (m >> 1)
  end
  free = cw - used
  first = 0
  gap = 0
  share = 0
  if autos != 0
    share = wmax(free, 0) / autos
  else
    p = fx_place(st(n, S_JUST), free, e - a)
    first = p & 0xffffffff
    gap = p >> 32
  end
  back = st(n, S_MISC) & SM_BACK
  all = st(n, S_AI)
  x = 0
  s64 = first
  for k a e
    m = it_auto(k, S_ML, S_MR)
    x += it(k, IT_LINE) + it(k, IT_ML) + (m & 1) * share
    w = it(k, IT_W)
    mt = it(k, IT_MT)
    mb = it(k, IT_MB)
    al = it_across(k, all, S_AS)
    v = it_auto(k, S_MT, S_MB)
    c = it(k, IT_N)
    room = lh - mt - mb
    if v == 0
      if al == A_STRETCH
        if nd(c, N_KIND) == NK_EL
          if st(c, S_H) == WL_AUTO
            hh = wmax(room, 0)
            u = st(c, S_MAXH)
            if u < WL_PCT
              hh = wmin(hh, u)
            end
            it_high(k, hh)
          end
        end
      end
    end
    rest = room - it(k, IT_H)
    dy = 0
    if al == A_CENTER
      dy = rest / 2
    end
    if al == A_END
      dy = rest
    end
    if v == 1
      dy = rest
    end
    if v == 3
      dy = rest / 2
    end
    if v == 2
      dy = 0
    end
    px = x + ((s64 + 32) >> 6)
    if back != 0
      px = cw - px - w
    end
    it_move(k, cx + px, top + mt + dy)
    x += w + it(k, IT_MR) + (m >> 1) * share
    s64 += gap
  end
endfn

; the parts of n one under another
fn fx_column n:i64 cx:i64 cy:i64 cw:i64 ch:i64 least:i64 -> i64
  e = lb(L_ITN)
  cnt = 0
  a = e
  while a > 0
    c = it(a - 1, IT_N)
    if nd(c, N_PAR) != n
      break
    end
    a -= 1
  end
  cnt = e - a
  gap = wl_res(st(n, S_GAPR), wmax(ch, 0))
  all = st(n, S_AI)
  used = 0
  for k a e
    c = it(k, IT_N)
    al = it_across(k, all, S_AS)
    m = it_auto(k, S_ML, S_MR)
    room = wmax(cw - it(k, IT_ML) - it(k, IT_MR), 1)
    w = room
    if nd(c, N_KIND) == NK_TEXT
      if al != A_STRETCH
        w = wmin(it_ms(c), room)
      end
    else
      fit = m
      if al != A_STRETCH
        fit = 1
      end
      if st(c, S_W) != WL_AUTO
        fit = 1
      end
      if bx_solid(c) != 0
        fit = 1
      end
      if fit != 0
        w = wmin(bx_fit(c, cw), wmax(room, 1))
      else
        u = st(c, S_MAXW)
        if u != WL_AUTO
          w = wmin(w, bx_fit2(c, u, cw))
        end
      end
    end
    ; the hoped-for height: said, or what it comes to
    h = -1
    g = 0
    if k > a
      g = gap
    end
    it_set(k, IT_LINE, g)
    if nd(c, N_KIND) == NK_EL
      u = st(c, S_BASIS)
      if u != WL_AUTO
        if ch >= 0
          h = wl_res(u, ch)
        else
          if u < WL_PCT
            if u > 0
              h = u
            end
          end
        end
      end
    end
    nat = it_lay(k, w, -1)
    if h < 0
      h = nat
    end
    it_set(k, IT_BASE, h)
    ; along the column the margins over and under count: fx_share reads them where a row has left and right
    it_set(k, IT_C, it(k, IT_ML))
    it_set(k, IT_R, it(k, IT_MR))
    it_set(k, IT_ML, it(k, IT_MT))
    it_set(k, IT_MR, it(k, IT_MB))
    mn = nat
    mx = 1000000
    if nd(c, N_KIND) == NK_EL
      if st(c, S_OVER) != 0
        mn = 0
      end
      if li_replaced(nd(c, N_TAG)) != 0
        mn = 0
      end
      u = bx_h(st(c, S_MINH), ch, 0)
      if u > 0
        mn = u
      end
      u = bx_h(st(c, S_MAXH), ch, 0)
      if u >= 0
        mx = u
      end
    end
    it_set(k, IT_MIN, wmin(mn, mx))
    it_set(k, IT_MAX, mx)
    it_set(k, IT_DONE, w)
    used += wmax(wmin(h, mx), it(k, IT_MIN)) + it(k, IT_ML) + it(k, IT_MR) + g
  end
  high = used
  if ch >= 0
    high = ch
  else
    high = wmax(high, least)
  end
  for k a e
    it_set(k, IT_W, it(k, IT_DONE) | (it(k, IT_H) << 32))
  end
  fx_col2(n, a | (e << 32), high, used)
  ; places
  free = high
  autos = 0
  for k a e
    free = free - it(k, IT_H) - it(k, IT_ML) - it(k, IT_MR) - it(k, IT_LINE)
    m = it_auto(k, S_MT, S_MB)
    autos += (m & 1) + (m >> 1)
  end
  share = 0
  y = 0
  s64 = 0
  gap2 = 0
  if autos != 0
    share = wmax(free, 0) / autos
  else
    p = fx_place(st(n, S_JUST), free, cnt)
    s64 = p & 0xffffffff
    gap2 = p >> 32
  end
  back = st(n, S_MISC) & SM_BACK
  for k a e
    m = it_auto(k, S_MT, S_MB)
    y += it(k, IT_LINE) + it(k, IT_ML) + (m & 1) * share
    h = it(k, IT_H)
    al = it_across(k, all, S_AS)
    ml = it(k, IT_C)
    rest = cw - ml - it(k, IT_R) - it(k, IT_W)
    dx = 0
    if al == A_CENTER
      dx = rest / 2
    end
    if al == A_END
      dx = rest
    end
    v = it_auto(k, S_ML, S_MR)
    if v == 1
      dx = rest
    end
    if v == 2
      dx = 0
    end
    if v == 3
      dx = rest / 2
    end
    py = y + ((s64 + 32) >> 6)
    if back != 0
      py = high - py - h
    end
    it_move(k, cx + ml + wmax(dx, 0), cy + py)
    y += h + it(k, IT_MR) + (m >> 1) * share
    s64 += gap2
  end
  ret wmax(high, used)
endfn

; a largest width u of element c in cw, its edges counted in
fn bx_fit2 c:i64 u:i64 cw:i64 -> i64
  add = 0
  if st(c, S_MISC) & SM_BBOX == 0
    add = st(c, S_BL) + st(c, S_BR) + wl_res(st(c, S_PL), cw) + wl_res(st(c, S_PR), cw)
  end
  ret wl_res(u, cw) + add
endfn

; the heights along a column: shared out like widths in a row, then given to the parts
fn fx_col2 n:i64 ae:i64 high:i64 used:i64
  a = ae & 0xffffffff
  e = ae >> 32
  ; fx_share works on IT_W and IT_DONE: the widths wait in IT_AR's place on the stack of rows
  keep = lb(L_ITN)
  if keep + (e - a) > WIT_N
    for k a e
      it_set(k, IT_W, it(k, IT_W) & 0xffffffff)
    end
    ret
  end
  for k a e
    it_set(keep + k - a, IT_W, it(k, IT_W) & 0xffffffff)
  end
  lb_set(L_ITN, keep + e - a)
  fx_share(a, e, high, used)
  for k a e
    h = it(k, IT_W)
    it_set(k, IT_W, it(keep + k - a, IT_W))
    it_high(k, h)
  end
  lb_set(L_ITN, keep)
endfn

; ---------------------------------------------------------------- grids
; a track's length v in pixels for element n, whose inside is cw; -1 for one that follows from what is in it, -2 for a share
fn gd_len n:i64 v:i64 cw:i64 -> i64
  u = v & 15
  if u == LU_AUTO
    ret -1
  end
  if u == LU_FR
    ret -2
  end
  x = ws_len(v, st(n, S_FS), 1)
  if x >= WL_PCT
    if cw < 0
      ret -1
    end
    ret wmax(wl_res(x, cw), 0)
  end
  ret wmax(x, 0)
endfn

fn gd_put k:i64 lo:i64 hi:i64
  if k < WTK_N
    for q 0 8
      tk_set(k, q, 0)
    end
    tk_set(k, TK_LO, lo)
    tk_set(k, TK_HI, hi)
  end
endfn

; the template tp of grid n as tracks from row `from`; how many
fn gd_tracks n:i64 tp:i64 from:i64 cw:i64 gap:i64 -> i64
  cnt = tp & 0xffff
  at = tp >> 16
  t = static WGT
  ; what the tracks that do not repeat take, and what one round of those that do takes
  fixed = 0
  round = 0
  g = 0
  for i 0 cnt
    lo = gd_len(n, t.u64[(at + i) * 4], cw)
    hi = gd_len(n, t.u64[(at + i) * 4 + 1], cw)
    v = wmax(lo, 0)
    if hi >= 0
      v = wmax(v, hi)
    end
    if t.u64[(at + i) * 4 + 2] != 0
      round += v + gap
      g += 1
    else
      fixed += v + gap
    end
  end
  times = 1
  if g != 0
    if round > 0
      if cw > 0
        times = wmax((cw + gap - fixed) / round, 1)
      end
    end
  end
  k = from
  i = 0
  while i < cnt
    rep = t.u64[(at + i) * 4 + 2]
    if rep == 0
      gd_put(k, t.u64[(at + i) * 4], t.u64[(at + i) * 4 + 1])
      k += 1
      i += 1
      cont
    end
    for y 0 times
      for q 0 g
        if k - from < 64
          gd_put(k, t.u64[(at + i + q) * 4], t.u64[(at + i + q) * 4 + 1])
          tk_set(k, TK_FIT, rep - 1)
          k += 1
        end
      end
    end
    i += g
  end
  ret wmin(k - from, 1000)
endfn

; a line pair in one word for n lines + 1: first place | how many << 16; the first is 0xffff when it is not said
fn gd_span v:i64 n:i64 -> i64
  s = v & 0xffff
  e = v >> 16
  first = 0xffff
  many = 1
  if s >= 4000
    many = s - 4000
  end
  if e >= 4000
    many = e - 4000
  end
  a = 0
  b = 0
  if s > 0
    if s < 4000
      a = s - 1000
      if a < 0
        a = n + 2 + a
      end
    end
  end
  if e > 0
    if e < 4000
      b = e - 1000
      if b < 0
        b = n + 2 + b
      end
    end
  end
  if a > 0
    first = a - 1
    if b > 0
      if b > a
        many = b - a
      end
      if b < a
        first = b - 1
        many = a - b
      end
    end
  else
    if b > 0
      first = wmax(b - 1 - many, 0)
    end
  end
  ret first | (wmin(wmax(many, 1), 1000) << 16)
endfn

; whether places c.. (cs wide) and r.. (rs high) are free, then taken
fn gd_free c:i64 cs:i64 r:i64 rs:i64 -> i64
  o = static WOCC
  if r + rs > OCC_ROWS
    ret 1
  end
  for y 0 rs
    for x 0 cs
      if o[(r + y) * 64 + c + x] != 0
        ret 0
      end
    end
  end
  ret 1
endfn

fn gd_take c:i64 cs:i64 r:i64 rs:i64
  o = static WOCC
  if r + rs > OCC_ROWS
    ret
  end
  for y 0 rs
    for x 0 cs
      o[(r + y) * 64 + c + x] = 1
    end
  end
endfn

; the place a name has in the grid's areas: into part k. 1 when there is such a name
fn gd_area n:i64 k:i64 h:i64 -> i64
  at = st(n, S_GTA)
  if at == 0
    ret 0
  end
  at -= 1
  t = static WGA
  rows = t.u64[at]
  cols = t.u64[at + 1]
  c0 = 1000
  c1 = 0
  r0 = 1000
  r1 = 0
  for y 0 rows
    for x 0 cols
      if t.u64[at + 2 + y * cols + x] == h
        c0 = wmin(c0, x)
        c1 = wmax(c1, x + 1)
        r0 = wmin(r0, y)
        r1 = wmax(r1, y + 1)
      end
    end
  end
  if c1 == 0
    ret 0
  end
  it_set(k, IT_C, c0 | ((c1 - c0) << 16))
  it_set(k, IT_R, r0 | ((r1 - r0) << 16))
  ret 1
endfn

; where each part a..e of grid n goes, in nc columns; returns how many rows and columns there are: rows | columns << 32
fn gd_places n:i64 a:i64 e:i64 nc:i64 nr:i64 -> i64
  o = static WOCC
  for i 0 8000
    o.u64[i] = 0
  end
  rows = nr
  flow = st(n, S_MISC) & SM_GCOLS
  ; what is said first
  for k a e
    c = it(k, IT_N)
    cv = 0xffff | (1 << 16)
    rv = cv
    if nd(c, N_KIND) == NK_EL
      cv = gd_span(st(c, S_GCOL), nc)
      rv = gd_span(st(c, S_GLINE), nr)
    end
    it_set(k, IT_C, cv)
    it_set(k, IT_R, rv)
    if nd(c, N_KIND) == NK_EL
      if st(c, S_GAREA) != 0
        x = gd_area(n, k, st(c, S_GAREA))
        cv = it(k, IT_C)
        rv = it(k, IT_R)
      end
    end
    c0 = cv & 0xffff
    if c0 != 0xffff
      nc = wmin(wmax(nc, c0 + (cv >> 16)), 64)
    end
  end
  for k a e
    cv = it(k, IT_C)
    rv = it(k, IT_R)
    c0 = cv & 0xffff
    cs = wmin(cv >> 16, wmax(nc, 1))
    if c0 != 0xffff
      c0 = wmin(c0, 63)
      cs = wmin(cs, 64 - c0)
    end
    it_set(k, IT_C, c0 | (cs << 16))
    if c0 != 0xffff
      if rv & 0xffff != 0xffff
        gd_take(c0, cs, rv & 0xffff, rv >> 16)
        rows = wmax(rows, (rv & 0xffff) + (rv >> 16))
      end
    end
  end
  cr = 0
  cc = 0
  q = a
  while q < e
    k = q
    q += 1
    cv = it(k, IT_C)
    rv = it(k, IT_R)
    c0 = cv & 0xffff
    cs = cv >> 16
    r0 = rv & 0xffff
    rs = rv >> 16
    if c0 != 0xffff
      if r0 != 0xffff
        cont
      end
      ; the column is said: the next row where it is free
      r = cr
      if c0 < cc
        r = cr + 1
      end
      while gd_free(c0, cs, r, rs) == 0
        r += 1
      end
      cr = r
      cc = c0
      gd_take(c0, cs, r, rs)
      it_set(k, IT_R, r | (rs << 16))
      rows = wmax(rows, r + rs)
      cont
    end
    if r0 != 0xffff
      c = 0
      while c + cs < nc
        if gd_free(c, cs, r0, rs) != 0
          break
        end
        c += 1
      end
      gd_take(c, cs, r0, rs)
      it_set(k, IT_C, c | (cs << 16))
      rows = wmax(rows, r0 + rs)
      cont
    end
    if flow != 0
      ; down the rows there are, then the next column
      deep = wmax(nr, 1)
      while gd_free(cc, cs, cr, rs) == 0
        cr += 1
        if cr + rs > deep
          cr = 0
          cc += 1
          if cc > 62
            break
          end
        end
      end
      cc = wmin(cc, 64 - cs)
      nc = wmax(nc, cc + cs)
    else
      loop
        if cc + cs > nc
          cc = 0
          cr += 1
        end
        if gd_free(cc, cs, cr, rs) != 0
          break
        end
        cc += 1
      end
    end
    gd_take(cc, cs, cr, rs)
    it_set(k, IT_C, cc | (cs << 16))
    it_set(k, IT_R, cr | (rs << 16))
    rows = wmax(rows, cr + rs)
  end
  ret wmin(rows, OCC_ROWS) | (nc << 32)
endfn

; the tracks t0..t0+nt share `room` (-1: as large as they get); gap between them; j how what is left is placed. Their places are set;
; returns what they take
fn gd_size n:i64 t0:i64 nt:i64 room:i64 gap:i64 j:i64 -> i64
  te = t0 + nt
  sum = 0
  most = 0
  shares = 0
  autos = 0
  for k t0 te
    b = tk(k, TK_BASE)
    sum += b
    if tk(k, TK_HI) & 15 == LU_FR
      shares += sar(tk(k, TK_HI), 4)
    else
      if tk(k, TK_HI) & 15 == LU_AUTO
        autos += 1
      end
      most += wmax(tk(k, TK_MAX) - b, 0)
    end
  end
  gaps = gap * wmax(nt - 1, 0)
  if room < 0
    ; nothing to share: every one as large as it would like, shares by the one that needs most
    unit = 0
    for k t0 te
      if tk(k, TK_HI) & 15 == LU_FR
        f = wmax(sar(tk(k, TK_HI), 4), 1)
        unit = wmax(unit, tk(k, TK_MAX) * 1000 / f)
      end
    end
    for k t0 te
      if tk(k, TK_HI) & 15 == LU_FR
        tk_set(k, TK_BASE, wmax(tk(k, TK_BASE), unit * sar(tk(k, TK_HI), 4) / 1000))
      else
        tk_set(k, TK_BASE, wmax(tk(k, TK_BASE), tk(k, TK_MAX)))
      end
    end
  else
    free = room - gaps - sum
    if free > 0
      if most > 0
        ; first up to what is in them
        give = wmin(free, most)
        for k t0 te
          if tk(k, TK_HI) & 15 != LU_FR
            b = tk(k, TK_BASE)
            d = wmax(tk(k, TK_MAX) - b, 0)
            tk_set(k, TK_BASE, b + give * d / most)
          end
        end
        free -= give
      end
    end
    if shares > 0
      ; a share is never less than what is in it: those with more take that, the rest share again
      left = room - gaps
      for k t0 te
        tk_set(k, 6, 0)
        if tk(k, TK_HI) & 15 != LU_FR
          left -= tk(k, TK_BASE)
        end
      end
      tot = shares
      for round 0 20
        again = 0
        for k t0 te
          if tk(k, TK_HI) & 15 == LU_FR
            if tk(k, 6) == 0
              f = sar(tk(k, TK_HI), 4)
              w = 0
              if tot > 0
                w = wmax(left, 0) * f / wmax(tot, 1000)
              end
              if w < tk(k, TK_BASE)
                tk_set(k, 6, 1)
                left -= tk(k, TK_BASE)
                tot -= f
                again = 1
              end
            end
          end
        end
        if again == 0
          break
        end
      end
      given = 0
      sofar = 0
      for k t0 te
        if tk(k, TK_HI) & 15 == LU_FR
          if tk(k, 6) == 0
            sofar += sar(tk(k, TK_HI), 4)
            upto = wmax(left, 0) * sofar / wmax(tot, 1000)
            tk_set(k, TK_BASE, upto - given)
            given = upto
          end
        end
      end
      free = 0
    end
    if free > 0
      if autos > 0
        stretch = 0
        if j == 0
          stretch = 1
        end
        if j == A_STRETCH
          stretch = 1
        end
        if stretch != 0
          i = 0
          for k t0 te
            if tk(k, TK_HI) & 15 == LU_AUTO
              i += 1
              tk_set(k, TK_BASE, tk(k, TK_BASE) + free * i / autos - free * (i - 1) / autos)
            end
          end
        end
      end
    end
  end
  sum = 0
  for k t0 te
    sum += tk(k, TK_BASE)
  end
  first = 0
  g2 = 0
  if room >= 0
    p = fx_place(j, room - gaps - sum, wmax(nt, 1))
    first = p & 0xffffffff
    g2 = p >> 32
  end
  x = 0
  for k t0 te
    tk_set(k, TK_POS, x + ((first + 32) >> 6))
    x += tk(k, TK_BASE) + gap
    first += g2
  end
  ret sum + gaps
endfn

; what part of `need` tracks t0 + first.. (many) do not have yet goes to those that can grow; word f of the tracks
fn gd_need t0:i64 v:i64 need:i64 gap:i64 f:i64
  first = v & 0xffff
  many = v >> 16
  sum = gap * (many - 1)
  can = 0
  for q 0 many
    k = t0 + first + q
    sum += tk(k, f)
    if tk(k, 7) == 0
      can += 1
    end
  end
  if need <= sum
    ret
  end
  if can == 0
    ret
  end
  i = 0
  d = need - sum
  for q 0 many
    k = t0 + first + q
    if tk(k, 7) == 0
      i += 1
      tk_set(k, f, tk(k, f) + d * i / can - d * (i - 1) / can)
    end
  end
endfn

; the tracks' own sizes: word 7 is 1 for one that does not follow from what is in it
fn gd_begin n:i64 t0:i64 nt:i64 cw:i64
  te = t0 + nt
  for k t0 te
    lo = gd_len(n, tk(k, TK_LO), cw)
    hi = gd_len(n, tk(k, TK_HI), cw)
    tk_set(k, TK_BASE, wmax(lo, 0))
    tk_set(k, TK_MAX, wmax(wmax(hi, lo), 0))
    held = 0
    if lo >= 0
      held = 1
    end
    tk_set(k, 7, held)
  end
endfn

fn lay_grid n:i64 cx:i64 cy:i64 cw:i64 ch:i64 -> i64
  wg_set(G_LX0, cx)
  wg_set(G_LY, cy)
  a = lb(L_ITN)
  cnt = it_all(n, a, cw)
  if cnt == 0
    lb_set(L_ITN, a)
    ret 0
  end
  e = a + cnt
  least = 0
  if ch < -1
    least = 0 - ch - 1
    ch = -1
  end
  t0 = lb(L_TKN)
  if t0 + 64 + OCC_ROWS > WTK_N
    ; too many grids one inside another
    r = 0
    for k a e
      h = it_lay(k, cw, -1)
      it_move(k, cx, cy + r)
      r += h
    end
    lb_set(L_ITN, a)
    ret r
  end
  gapc = wl_res(st(n, S_GAPC), cw)
  gapr = wl_res(st(n, S_GAPR), wmax(ch, 0))
  nc = wmin(gd_tracks(n, st(n, S_GTC), t0, cw, gapc), 64)
  nr = st(n, S_GTR) & 0xffff
  at = st(n, S_GTA)
  said = nc
  if at != 0
    g = static WGA
    nr = wmax(nr, g.u64[at - 1])
    nc = wmax(nc, wmin(g.u64[at], 64))
  end
  if nc == 0
    if st(n, S_MISC) & SM_GCOLS == 0
      nc = 1
    end
  end
  p = gd_places(n, a, e, nc, nr)
  nr2 = p & 0xffffffff
  nc = wmax(p >> 32, 1)
  for k said nc
    gd_put(t0 + k, LU_AUTO, LU_AUTO)
  end
  lb_set(L_TKN, t0 + nc)
  gd_begin(n, t0, nc, cw)
  ; how wide the parts would like their columns: those in one column first
  for wide 0 2
    for k a e
      v = it(k, IT_C)
      many = 0
      if v >> 16 > 1
        many = 1
      end
      if many == wide
        mx = it_ms(it(k, IT_N))
        mn = lb(L_IMN)
        m = it(k, IT_ML) + it(k, IT_MR)
        c = it(k, IT_N)
        if nd(c, N_KIND) == NK_EL
          if st(c, S_OVER) != 0
            mn = 0
          end
        end
        gd_need(t0, v, wmin(mn + m, cw), gapc, TK_BASE)
        gd_need(t0, v, mx + m, gapc, TK_MAX)
      end
    end
  end
  nc = gd_empty(t0, nc, a, e)
  x = gd_size(n, t0, nc, cw, gapc, st(n, S_JUST))
  ; the rows
  r0 = t0 + nc
  k = gd_tracks(n, st(n, S_GTR), r0, ch, gapr)
  ar = st(n, S_GAR)
  while k < nr2
    if ar == WL_AUTO
      gd_put(r0 + k, LU_AUTO, LU_AUTO)
    else
      gd_put(r0 + k, (wl_res(ar, wmax(ch, 0)) * 100000 / wmax(ws_zoom(100), 1)) * 16 + LU_PX, LU_AUTO)
    end
    k += 1
  end
  nr2 = k
  lb_set(L_TKN, r0 + nr2)
  gd_begin(n, r0, nr2, ch)
  for tall 0 2
    for k a e
      v = it(k, IT_R)
      many = 0
      if v >> 16 > 1
        many = 1
      end
      if many == tall
        h = gd_part(n, k, t0, gapc)
        h += it(k, IT_MT) + it(k, IT_MB)
        gd_need(r0, v, h, gapr, TK_BASE)
        gd_need(r0, v, h, gapr, TK_MAX)
      end
    end
  end
  room = ch
  y = gd_size(n, r0, nr2, room, gapr, st(n, S_AC))
  if room < 0
    if y < least
      gd_begin2(r0, nr2)
      y = gd_size(n, r0, nr2, least, gapr, st(n, S_AC))
      y = least
    end
  end
  for k a e
    gd_set(n, k, t0, r0, cx, cy)
  end
  lb_set(L_ITN, a)
  lb_set(L_TKN, t0)
  if ch >= 0
    ret wmax(ch, y)
  end
  ret y
endfn

; sizes found once are the least of a second sharing out
fn gd_begin2 t0:i64 nt:i64
  te = t0 + nt
  for k t0 te
    tk_set(k, TK_MAX, tk(k, TK_BASE))
  end
endfn

; columns made as often as there is room, but with nothing in them: gone from the end, when the page asks for that (auto-fit).
; How many stay
fn gd_empty t0:i64 nc:i64 a:i64 e:i64 -> i64
  last = 1
  for k a e
    v = it(k, IT_C)
    last = wmax(last, (v & 0xffff) + (v >> 16))
  end
  while nc > last
    if tk(t0 + nc - 1, TK_FIT) != 1
      break
    end
    nc -= 1
  end
  ret nc
endfn

; how much room tracks v (first | many << 16) have together
fn gd_room t0:i64 v:i64 -> i64
  a = t0 + (v & 0xffff)
  z = a + (v >> 16) - 1
  ret tk(z, TK_POS) + tk(z, TK_BASE) - tk(a, TK_POS)
endfn

; part k laid out as wide as its columns let it, or as it wants; its height
fn gd_part n:i64 k:i64 t0:i64 gap:i64 -> i64
  room = gd_room(t0, it(k, IT_C))
  c = it(k, IT_N)
  al = it_across(k, st(n, S_JI), S_JS)
  w = wmax(room - it(k, IT_ML) - it(k, IT_MR), 1)
  fit = 0
  if al != A_STRETCH
    fit = 1
  end
  if it_auto(k, S_ML, S_MR) != 0
    fit = 1
  end
  if nd(c, N_KIND) == NK_TEXT
    if fit != 0
      w = wmin(it_ms(c), w)
    end
    ret it_lay(k, w, -1)
  end
  if st(c, S_W) != WL_AUTO
    fit = 1
  end
  if bx_solid(c) != 0
    fit = 1
  end
  if fit != 0
    w = wmin(bx_fit(c, room), wmax(w, 1))
  else
    u = st(c, S_MAXW)
    if u != WL_AUTO
      w = wmin(w, bx_fit2(c, u, room))
    end
  end
  ret it_lay(k, w, -1)
endfn

; part k goes to its place in the grid
fn gd_set n:i64 k:i64 t0:i64 r0:i64 cx:i64 cy:i64
  cv = it(k, IT_C)
  rv = it(k, IT_R)
  x = cx + tk(t0 + (cv & 0xffff), TK_POS)
  y = cy + tk(r0 + (rv & 0xffff), TK_POS)
  room = gd_room(r0, rv) - it(k, IT_MT) - it(k, IT_MB)
  c = it(k, IT_N)
  al = it_across(k, st(n, S_AI), S_AS)
  v = it_auto(k, S_MT, S_MB)
  if al == A_STRETCH
    if v == 0
      if nd(c, N_KIND) == NK_EL
        if st(c, S_H) == WL_AUTO
          if bx_solid(c) == 0
            it_high(k, wmax(room, 0))
          end
        end
      end
    end
  end
  dy = gd_at(al, v, room - it(k, IT_H))
  al = it_across(k, st(n, S_JI), S_JS)
  v = it_auto(k, S_ML, S_MR)
  dx = gd_at(al, v, gd_room(t0, cv) - it(k, IT_ML) - it(k, IT_MR) - it(k, IT_W))
  it_move(k, x + it(k, IT_ML) + dx, y + it(k, IT_MT) + dy)
endfn

fn gd_at al:i64 v:i64 rest:i64 -> i64
  if v == 1
    ret rest
  end
  if v == 2
    ret 0
  end
  if v == 3
    ret rest / 2
  end
  if al == A_CENTER
    ret rest / 2
  end
  if al == A_END
    ret rest
  end
  ret 0
endfn

; ---------------------------------------------------------------- boxes taken out of the page
; box n would have stood at (x, y); it is laid out when everything else has its place
fn ab_add n:i64 x:i64 y:i64
  k = lb(L_ABN)
  if k >= WAB_N
    ret
  end
  t = static WAB
  t.u64[k * 3] = n
  t.u64[k * 3 + 1] = x
  t.u64[k * 3 + 2] = y
  lb_set(L_ABN, k + 1)
endfn

; the box that box n is placed in: the nearest one around it that has a position of its own; 0 the page
fn ab_around n:i64 -> i64
  if st(n, S_POS) == 3
    ret 0
  end
  p = nd(n, N_PAR)
  while p > 1
    k = 0
    if st(p, S_POS) != 0
      k = 1
    end
    if st(p, S_TRX) | st(p, S_TRY) != 0
      k = 1
    end
    if k != 0
      if nd(p, N_FL) & NF_BOX != 0
        ret p
      end
    end
    p = nd(p, N_PAR)
  end
  ret 0
endfn

; one of them: k its row
fn ab_lay k:i64 vw:i64 vh:i64
  t = static WAB
  n = t.u64[k * 3]
  sx = t.u64[k * 3 + 1]
  sy = t.u64[k * 3 + 2]
  p = ab_around(n)
  px = 0
  py = 0
  pw = vw
  ph = vh
  if p != 0
    px = nd(p, N_X) + st(p, S_BL)
    py = nd(p, N_Y) + st(p, S_BT)
    pw = nd(p, N_W) - st(p, S_BL) - st(p, S_BR)
    ph = nd(p, N_H) - st(p, S_BT) - st(p, S_BB)
  end
  l = st(n, S_LEFT)
  r = st(n, S_RIGHT)
  ml = wl_res(st(n, S_ML), pw)
  mr = wl_res(st(n, S_MR), pw)
  lv = wl_res(l, pw)
  rv = wl_res(r, pw)
  room = pw - lv - rv - ml - mr
  both = 0
  if l != WL_AUTO
    if r != WL_AUTO
      both = 1
    end
  end
  w = wmax(room, 0)
  own = 1
  if both != 0
    if st(n, S_W) == WL_AUTO
      if li_replaced(nd(n, N_TAG)) == 0
        own = 0
        v = st(n, S_MAXW)
        if v != WL_AUTO
          w = wmin(w, bx_fit2(n, v, pw))
        end
      end
    end
  end
  if own != 0
    v = st(n, S_W)
    if v != WL_AUTO
      w = bx_fit(n, pw)
    else
      w = bx_fit(n, wmax(room, 0) + ml + mr)
    end
  end
  x = sx + ml
  if l != WL_AUTO
    x = px + lv + ml
    if both != 0
      if st(n, S_ML) == WL_AUTO
        if st(n, S_MR) == WL_AUTO
          x += (room - w) / 2
        else
          x += room - w
        end
      end
    end
  else
    if r != WL_AUTO
      x = px + pw - rv - mr - w
    end
  end
  tp = st(n, S_TOP)
  bo = st(n, S_BOTTOM)
  mt = wl_res(st(n, S_MT), pw)
  mb = wl_res(st(n, S_MB), pw)
  tv = wl_res(tp, ph)
  bv = wl_res(bo, ph)
  fh = -1
  tall = 0
  if tp != WL_AUTO
    if bo != WL_AUTO
      tall = 1
      if st(n, S_H) == WL_AUTO
        if li_replaced(nd(n, N_TAG)) == 0
          fh = wmax(ph - tv - bv - mt - mb, 0)
        end
      end
    end
  end
  f0 = wg(G_FRN)
  a0 = lb(L_ABN)
  wg_set(G_FORCE, 1)
  lb_set(L_FH, fh)
  lb_set(L_CBH, ph)
  h = lay_block(n, 0, 0, w)
  y = sy + mt
  if tp != WL_AUTO
    y = py + tv + mt
    if tall != 0
      if st(n, S_MT) == WL_AUTO
        rest = ph - tv - bv - mb - h
        if st(n, S_MB) == WL_AUTO
          y += rest / 2
        else
          y += rest
        end
      end
    end
  else
    if bo != WL_AUTO
      y = py + ph - bv - mb - h
    end
  end
  fr1 = f0 | (wg(G_FRN) << 32)
  lay_shift(n, fr1, a0 | (lb(L_ABN) << 32), x, y)
  ly_add(n, fr1, p)
endfn

; ---------------------------------------------------------------- what lies over what
fn ly k:i64 f:i64 -> i64
  t = static WLYR
  ret t.u64[k * 4 + f]
endfn

fn ly_set k:i64 f:i64 v:i64
  t = static WLYR
  t.u64[k * 4 + f] = v
endfn

; the last element inside n
fn nd_last n:i64 -> i64
  e = n
  c = n
  loop
    k = nd(c, N_FIRST)
    if k == 0
      while c != n
        k = nd(c, N_NEXT)
        if k != 0
          break
        end
        c = nd(c, N_PAR)
      end
      if c == n
        break
      end
    end
    c = k
    e = wmax(e, c)
  end
  ret e
endfn

; box n, taken out of the page and standing in box p, with its pieces: painted after the page, those with more z later
fn ly_add n:i64 fr1:i64 p:i64
  k = lb(L_LYN)
  if k >= WLYR_N
    ret
  end
  z = st(n, S_Z)
  if z == Z_AUTO
    z = 0
  end
  fixed = 0
  if st(n, S_POS) == 3
    fixed = 1
  end
  ; inside another such box it goes with that one
  q = nd(n, N_PAR)
  in = 0
  while q > 1
    v = nd(q, N_FL) >> 8
    if v != 0
      in = v
      break
    end
    q = nd(q, N_PAR)
  end
  if in != 0
    if st(n, S_POS) != 3
      if p >= ly(in, 0)
        if ly(in, 3) >> 32 != 0
          fixed = 1
        end
        z = wmax(z, 0) + ly(in, 2)
      end
    end
  end
  nd_set(n, N_FL, nd(n, N_FL) & 0xff | (k << 8))
  ly_set(k, 0, n)
  ly_set(k, 1, fr1)
  ly_set(k, 2, z)
  ly_set(k, 3, nd_last(n) | (fixed << 32))
  lb_set(L_LYN, k + 1)
endfn

; every element learns which layer it is in, and what its content is cut to
fn ly_all
  cp = static WCLP
  cr = static WCLR
  nn = wg(G_NN)
  cn = 1
  cp.u64[1] = 0
  for n 2 nn
    p = nd(n, N_PAR)
    lay = nd(n, N_FL) >> 8
    q = p
    if lay == 0
      lay = nd(p, N_FL) >> 8
      nd_set(n, N_FL, nd(n, N_FL) & 0xff | (lay << 8))
      q = p
    else
      q = ab_around(n)
      if q == 0
        q = 1
      end
    end
    ; the cut of what is around it, and of that itself
    c = cp.u64[q]
    if nd(q, N_KIND) == NK_EL
      if q > 1
        if st(q, S_OVER) != 0
          if nd(q, N_FL) & NF_BOX != 0
            ; one row for each element that cuts: noted in the element's own word 1 << 7 the first time
            c = ly_cut(q, c, cn)
            if c == cn
              cn += 1
            end
          end
        end
      end
    end
    cp.u64[n] = c
  end
endfn

; the row that holds what box q cuts its content to, inside row c; a new one at cn unless q has one already
fn ly_cut q:i64 c:i64 cn:i64 -> i64
  cr = static WCLR
  tag = nd(q, N_TAG)
  if tag == TG_HTML
    ret c
  end
  if tag == TG_BODY
    ret c
  end
  if cn >= WCLR_N
    ret c
  end
  x0 = nd(q, N_X) + st(q, S_BL)
  y0 = nd(q, N_Y) + st(q, S_BT)
  x1 = nd(q, N_X) + nd(q, N_W) - st(q, S_BR)
  y1 = nd(q, N_Y) + nd(q, N_H) - st(q, S_BB)
  if c != 0
    x0 = wmax(x0, cr.u64[c * 4])
    y0 = wmax(y0, cr.u64[c * 4 + 1])
    x1 = wmin(x1, cr.u64[c * 4 + 2])
    y1 = wmin(y1, cr.u64[c * 4 + 3])
  end
  l = cn - 1
  if l > 0
    if cr.u64[l * 4] == x0
      if cr.u64[l * 4 + 1] == y0
        if cr.u64[l * 4 + 2] == x1
          if cr.u64[l * 4 + 3] == y1
            ret l
          end
        end
      end
    end
  end
  cr.u64[cn * 4] = x0
  cr.u64[cn * 4 + 1] = y0
  cr.u64[cn * 4 + 2] = x1
  cr.u64[cn * 4 + 3] = y1
  ret cn
endfn

; the layers in the order they are painted: a small sort by z that keeps the page's order. Layer numbers are in the elements, so
; the order goes into word 3 of row k (bits 40 up): the layer painted as the k-th
fn ly_sort
  n = lb(L_LYN)
  o = static WLYO
  for k 0 n
    o.u64[k] = k
  end
  i = 1
  while i < n
    j = i
    while j > 0
      a = o.u64[j - 1]
      b = o.u64[j]
      if ly(a, 2) <= ly(b, 2)
        break
      end
      o.u64[j - 1] = b
      o.u64[j] = a
      j -= 1
    end
    i += 1
  end
endfn
static WLYO 8000

; everything on the page that is taken out of it, and the layers
fn ab_all vw:i64 vh:i64
  ly_set(0, 0, 0)
  ly_set(0, 1, wg(G_FRN) << 32)
  ly_set(0, 2, 0)
  ly_set(0, 3, wg(G_NN) - 1)
  lb_set(L_LYN, 1)
  t = static WAB
  k = 0
  while k < lb(L_ABN)
    if t.u64[k * 3] != 0
      ab_lay(k, vw, vh)
    end
    k += 1
  end
  ly_all()
  ly_sort()
endfn

fn lb_begin vh:i64
  for k 0 32
    lb_set(k, 0)
  end
  lb_set(L_FH, -1)
  lb_set(L_CBH, vh)
  lb_set(L_TKN, 0)
endfn
