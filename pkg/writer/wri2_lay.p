; pkg/writer: from the document to lines on pages, and back from a place on the page to a letter.
; A line is 8 cells in WRI_L: where it starts in the text, where the next one starts, its page, how far down that page its top is,
; how far its letters rise above the line they stand on, its height, how far right of the page's edge it begins, and how much
; wider each space is drawn (64ths of a pixel, for lines set to both edges) | 1 << 32 for a paragraph's first line | its number << 40
const WRI_LMAX 3000
static WRI_L 192000
const WRI_L_START 0
const WRI_L_END 1
const WRI_L_PAGE 2
const WRI_L_Y 3
const WRI_L_ASC 4
const WRI_L_H 5
const WRI_L_X 6
const WRI_L_GAP 7

fn wri_l ln:i64 k:i64 -> i64
  l = static WRI_L
  ret l.u64[ln * 8 + k]
endfn

; how far letter c in look a moves the pen when the pen is at w (64ths): a tab goes to the next stop, half an inch apart
fn wri_adv a:i64 c:i64 w:i64 -> i64
  if c == 9
    tab = 48 * wri_g(WRI_ZOOM) * 64 / 100
    ret tab - w % tab
  end
  if c == 10
    ret 0
  end
  if c == WRI_PIC
    ret wri_pic_w(a) * 64
  end
  ret tt_adv(wri_use(a), wri_px(a), c)
endfn

; where the line that starts at ls ends when avail 64ths are free; pe is the line end that closes the paragraph.
; Leaves the line's width, its spaces and whether it is the paragraph's last in WRI_LW, WRI_LSP, WRI_LLAST
fn wri_break ls:i64 pe:i64 avail:i64 -> i64
  t = static WRI_T
  a = static WRI_A
  w = 0
  j = ls
  sp = 0 - 1
  wsp = 0
  nsp = 0
  nat = 0
  while j < pe
    c = t[j]
    adv = wri_adv(a.u32[j], c, w)
    if w + adv > avail
      if j > ls
        wri_s(WRI_LLAST, 0)
        if sp >= ls
          wri_s(WRI_LW, wsp)
          wri_s(WRI_LSP, nat)
          ret sp + 1
        end
        wri_s(WRI_LW, w)
        wri_s(WRI_LSP, nsp)
        ret j
      end
    end
    if c == 32
      sp = j
      wsp = w
      nat = nsp
      nsp += 1
    end
    w += adv
    j += 1
  end
  wri_s(WRI_LW, w)
  wri_s(WRI_LSP, nsp)
  wri_s(WRI_LLAST, 1)
  ret pe + 1
endfn

; how far the letters from ls to lz rise and fall: into WRI_LASC and WRI_LDESC
fn wri_tall ls:i64 lz:i64
  a = static WRI_A
  asc = 0
  desc = 0
  last = 0 - 1
  for j ls lz
    v = a.u32[j] & 0xffff
    if wri_ch(j) == WRI_PIC
      asc = imax(asc, wri_pic_h(a.u32[j]) + 4)
      v = last
    end
    if v != last
      last = v
      u = wri_use(v)
      p = wri_px(v)
      asc = imax(asc, tt_asc(u, p))
      desc = imax(desc, tt_desc(u, p))
    end
  end
  wri_s(WRI_LASC, asc)
  wri_s(WRI_LDESC, desc)
endfn

; the size of the paper and its margins in pixels at the zoom of now
fn wri_paper
  z = wri_g(WRI_ZOOM)
  w = 794
  h = 1123
  if wri_g(WRI_PAPER) == 1
    w = 816
    h = 1056
  end
  wri_s(WRI_PW, w * z / 100)
  wri_s(WRI_PH, h * z / 100)
  wri_s(WRI_MARG, 96 * z / 100)
endfn

; one line into the table. xg = how far right it begins << 32 | the widening of its spaces; fn = first << 32 | number << 40
fn wri_line_put n:i64 se:i64 py:i64 ah:i64 xg:i64 fnum:i64
  l = static WRI_L
  o = n * 8
  l.u64[o] = se >> 32
  l.u64[o + 1] = se & 0xffffffff
  l.u64[o + 2] = py >> 32
  l.u64[o + 3] = py & 0xffffffff
  l.u64[o + 4] = ah >> 32
  l.u64[o + 5] = ah & 0xffffffff
  l.u64[o + 6] = xg >> 32
  l.u64[o + 7] = (xg & 0xffffffff) | fnum
endfn

; the lines of the paragraph from ps to its line end pe, added at line n with the pen y down page pg: returns the new n.
; Leaves page and y in WRI_NPAGES and WRI_TOTALH; num: the number of a numbered paragraph
fn wri_lay_para ps:i64 pe:i64 n:i64 num:i64 -> i64
  z = wri_g(WRI_ZOOM)
  pa = wri_at(pe)
  ind = ((pa >> 30) & 3) * 36 * z / 100
  if (pa >> 26) & 3 != 0
    ind += 30 * z / 100
  end
  marg = wri_g(WRI_MARG)
  avail = (wri_g(WRI_PW) - marg * 2 - ind) * 64
  sp = (pa >> 28) & 3
  al = (pa >> 24) & 3
  ls = ps
  first = 1
  loop
    lz = wri_break(ls, pe, avail)
    wri_tall(ls, lz)
    asc = wri_g(WRI_LASC)
    h = asc + wri_g(WRI_LDESC)
    if sp == 1
      h = h * 115 / 100
    end
    if sp == 2
      h = h * 3 / 2
    end
    if sp == 3
      h = h * 2
    end
    y = wri_g(WRI_TOTALH)
    pg = wri_g(WRI_NPAGES)
    if y + h > wri_g(WRI_PH) - marg
      if y > marg
        pg += 1
        y = marg
        wri_s(WRI_NPAGES, pg)
      end
    end
    free = avail - wri_g(WRI_LW)
    x = marg + ind
    gap = 0
    if al == 1
      x += free / 128
    end
    if al == 2
      x += free / 64
    end
    if al == 3
      if wri_g(WRI_LLAST) == 0
        if wri_g(WRI_LSP) > 0
          gap = free / wri_g(WRI_LSP)
        end
      end
    end
    if n < WRI_LMAX
      wri_line_put(n, (ls << 32) | lz, (pg << 32) | y, (asc << 32) | h, (x << 32) | gap, (first << 32) | (num << 40))
      n += 1
    end
    wri_s(WRI_TOTALH, y + h)
    first = 0
    ls = lz
    if lz > pe
      break
    end
  end
  ; a little air after every paragraph
  wri_s(WRI_TOTALH, wri_g(WRI_TOTALH) + 7 * z / 100)
  ret n
endfn

; lay the whole document out again if it changed
fn wri_layout
  t = static WRI_T
  if wri_g(WRI_STALE) == 0
    ret
  end
  wri_s(WRI_STALE, 0)
  wri_paper()
  tn = wri_g(WRI_LEN)
  wri_s(WRI_NPAGES, 0)
  wri_s(WRI_TOTALH, wri_g(WRI_MARG))
  n = 0
  ps = 0
  num = 0
  words = 0
  inw = 0
  for i 0 tn
    c = t[i]
    if c > 32
      if inw == 0
        words += 1
      end
      inw = 1
    else
      inw = 0
    end
    if c == 10
      if (wri_at(i) >> 26) & 3 == 2
        num += 1
      else
        num = 0
      end
      n = wri_lay_para(ps, i, n, num)
      ps = i + 1
    end
  end
  wri_s(WRI_NLINES, n)
  wri_s(WRI_NPAGES, wri_g(WRI_NPAGES) + 1)
  wri_s(WRI_WORDS, words)
endfn

; the line that holds place pos
fn wri_line_of pos:i64 -> i64
  lo = 0
  hi = wri_g(WRI_NLINES)
  while lo + 1 < hi
    mid = (lo + hi) / 2
    if wri_l(mid, WRI_L_START) <= pos
      lo = mid
    else
      hi = mid
    end
  end
  ret lo
endfn

; how far right of the page's left edge place pos of line ln is, in pixels
fn wri_xof ln:i64 pos:i64 -> i64
  t = static WRI_T
  a = static WRI_A
  gap = wri_l(ln, WRI_L_GAP) & 0xffffffff
  s = wri_l(ln, WRI_L_START)
  w = 0
  for j s pos
    c = t[j]
    w += wri_adv(a.u32[j], c, w)
    if c == 32
      w += gap
    end
  end
  ret wri_l(ln, WRI_L_X) + ((w + 32) >> 6)
endfn

; the place in line ln nearest to x pixels right of the page's left edge
fn wri_at_x ln:i64 x:i64 -> i64
  t = static WRI_T
  a = static WRI_A
  gap = wri_l(ln, WRI_L_GAP) & 0xffffffff
  s = wri_l(ln, WRI_L_START)
  e = wri_l(ln, WRI_L_END) - 1
  want = (x - wri_l(ln, WRI_L_X)) * 64
  w = 0
  j = s
  while j < e
    c = t[j]
    adv = wri_adv(a.u32[j], c, w)
    if c == 32
      adv += gap
    end
    if w + adv / 2 > want
      break
    end
    w += adv
    j += 1
  end
  ret j
endfn

; where line ln's top is on the screen, and the left edge of its page
fn wri_line_sy ln:i64 -> i64
  ret wri_g(WRI_VY) + 16 + wri_l(ln, WRI_L_PAGE) * (wri_g(WRI_PH) + 16) + wri_l(ln, WRI_L_Y) - wri_g(WRI_SCROLL)
endfn

fn wri_page_x -> i64
  ret wri_g(WRI_VX) + imax((wri_g(WRI_VW) - wri_g(WRI_PW)) / 2, 8)
endfn

; the line at screen height y: the nearest one on the page that is there
fn wri_line_at y:i64 -> i64
  n = wri_g(WRI_NLINES)
  best = 0
  for ln 0 n
    if wri_line_sy(ln) <= y
      best = ln
    else
      break
    end
  end
  ret best
endfn

; scroll so that the caret's line is in view
fn wri_show
  wri_layout()
  ln = wri_line_of(wri_g(WRI_CUR))
  top = 16 + wri_l(ln, WRI_L_PAGE) * (wri_g(WRI_PH) + 16) + wri_l(ln, WRI_L_Y)
  h = wri_l(ln, WRI_L_H)
  sc = wri_g(WRI_SCROLL)
  vh = wri_g(WRI_VH)
  if top - 24 < sc
    sc = imax(top - 24, 0)
  end
  if top + h + 24 > sc + vh
    sc = top + h + 24 - vh
  end
  wri_s(WRI_SCROLL, sc)
endfn

fn wri_scroll_max -> i64
  ret imax(16 + wri_g(WRI_NPAGES) * (wri_g(WRI_PH) + 16) - wri_g(WRI_VH), 0)
endfn

; ---------------------------------------------------------------- drawing
; a box, cut to the part of the window where the pages show
fn wri_box x:i64 y:i64 w:i64 h:i64 p:i64
  x0 = imax(x, wri_g(WRI_VX))
  y0 = imax(y, wri_g(WRI_VY))
  x1 = imin(x + w, wri_g(WRI_VX) + wri_g(WRI_VW))
  y1 = imin(y + h, wri_g(WRI_VY) + wri_g(WRI_VH))
  if x1 > x0
    if y1 > y0
      rrect(x0, y0, x1 - x0, y1 - y0, p)
    end
  end
endfn

; the letters from rs to re, all in one look, with the pen at w 64ths right of x0, standing on the line by
fn wri_run rs:i64 re:i64 w:i64 xb:i64
  t = static WRI_T
  if re <= rs
    ret
  end
  a = wri_at(rs)
  u = wri_use(a)
  p = wri_px(a)
  x = (xb >> 32) + ((w + 32) >> 6)
  by = xb & 0xffffffff
  col = WRI_PAL((a >> 16) & 15)
  n = re - rs
  s = slice t rs n
  tw = tt_text(u, p, (x << 16) | by, s, col)
  th = imax(p / 14, 1)
  if a & WRI_U != 0
    wri_box(x, by + th + 1, tw, th, pk(0, col, 256))
  end
  if a & WRI_S != 0
    wri_box(x, by - p * 3 / 10, tw, th, pk(0, col, 256))
  end
endfn

; 1 when place j is chosen
fn wri_has j:i64 -> i64
  r = wri_sel()
  if j < r >> 32
    ret 0
  end
  if j >= r & 0xffffffff
    ret 0
  end
  ret 1
endfn

; the picture drawn at x y of the screen: its place in the text, or -1
fn wri_pic_hit x:i64 y:i64 -> i64
  ln = wri_line_at(y)
  s = wri_l(ln, WRI_L_START)
  e = wri_l(ln, WRI_L_END)
  px = wri_page_x()
  by = wri_line_sy(ln) + wri_l(ln, WRI_L_ASC)
  for j s e
    if wri_ch(j) == WRI_PIC
      a = wri_at(j)
      if x - px - wri_xof(ln, j) u< wri_pic_w(a)
        if by - 1 - y u< wri_pic_h(a)
          ret j
        end
      end
    end
  end
  ret 0 - 1
endfn

; line ln with its page's left edge at px and its own top at sy
fn wri_draw_line ln:i64 px:i64 sy:i64
  t = static WRI_T
  a = static WRI_A
  gap = wri_l(ln, WRI_L_GAP) & 0xffffffff
  s = wri_l(ln, WRI_L_START)
  e = wri_l(ln, WRI_L_END)
  xb = ((px + wri_l(ln, WRI_L_X)) << 32) | (sy + wri_l(ln, WRI_L_ASC))
  rs = s
  rw = 0
  w = 0
  for j s e
    c = t[j]
    v = a.u32[j] & WRI_CHAR
    cut = 0
    if j > rs
      if v != a.u32[rs] & WRI_CHAR
        cut = 1
      end
    end
    if c <= 10
      cut = 2
    end
    if c == 32
      if gap != 0
        cut = 2
      end
    end
    if cut != 0
      wri_run(rs, j, rw, xb)
      if c == WRI_PIC
        pcx = (xb >> 32) + ((w + 32) >> 6)
        pcy = (xb & 0xffffffff) - wri_pic_h(v)
        wri_pic_draw(v, pcx, pcy)
        if wri_has(j) != 0
          wri_box(pcx, pcy, wri_pic_w(v), wri_pic_h(v), pk(0, th_acc(), 70))
        end
      end
      rs = j
      rw = w
      ; a tab, a line end and a widened space are not drawn: the next run starts behind them
      if cut == 2
        rs = j + 1
      end
    end
    w += wri_adv(a.u32[j], c, w)
    if c == 32
      w += gap
    end
    if cut == 2
      rw = w
    end
  end
  wri_run(rs, e, rw, xb)
endfn

; the bullet or the number in front of a paragraph's first line
fn wri_mark ln:i64 px:i64 sy:i64
  b = static WRI_Q
  g = wri_l(ln, WRI_L_GAP)
  if (g >> 32) & 1 == 0
    ret
  end
  e = wri_l(ln, WRI_L_END)
  ; the paragraph's line end may be lines further down
  pa = wri_para(wri_l(ln, WRI_L_START))
  kind = (pa >> 26) & 3
  if kind == 0
    ret
  end
  a = wri_lk(wri_l(ln, WRI_L_START))
  u = wri_use(a & 0xfff)
  p = wri_px(a)
  n = 1
  b[0] = 0x95
  if kind == 2
    n = uw_itoa(b, 0, g >> 40)
    b[n] = 46
    n += 1
  end
  s = slice b 0 n
  x = px + wri_l(ln, WRI_L_X) - 8 * wri_g(WRI_ZOOM) / 100 - tt_width(u, p, s)
  tt_text(u, p, (x << 16) | (sy + wri_l(ln, WRI_L_ASC)), s, WRI_PAL((a >> 16) & 15))
endfn

; the pages, the lines in view, what is chosen and the caret
fn wri_draw_doc focus:i64
  wri_s(WRI_PSEEN, wri_g(WRI_PSEEN) + 1)
  vy = wri_g(WRI_VY)
  vh = wri_g(WRI_VH)
  px = wri_page_x()
  pw = wri_g(WRI_PW)
  ph = wri_g(WRI_PH)
  np = wri_g(WRI_NPAGES)
  for p 0 np
    py = vy + 16 + p * (ph + 16) - wri_g(WRI_SCROLL)
    if py < vy + vh
      if py + ph > vy
        wri_box(px + 1, py + 2, pw, ph, pk(0, 0x30121a, 40))
        wri_box(px, py, pw, ph, pk(0, 0xffffff, 256))
      end
    end
  end
  sheet_clip(wri_g(WRI_VX), vy, wri_g(WRI_VW), vh)
  r = wri_sel()
  lo = r >> 32
  hi = r & 0xffffffff
  cur = wri_g(WRI_CUR)
  n = wri_g(WRI_NLINES)
  for ln 0 n
    sy = wri_line_sy(ln)
    h = wri_l(ln, WRI_L_H)
    if sy < vy + vh
      if sy + h > vy
        s = wri_l(ln, WRI_L_START)
        e = wri_l(ln, WRI_L_END)
        if hi > lo
          a = imax(lo, s)
          b = imin(hi, e)
          if b > a
            xa = wri_xof(ln, a)
            xz = wri_xof(ln, b)
            if b == e
              xz += 6
            end
            wri_box(px + xa, sy, xz - xa, h, pk(0, th_acc(), 70))
          end
        end
        wri_mark(ln, px, sy)
        wri_draw_line(ln, px, sy)
        q = wri_g(WRI_OVERP) - 1
        if q >= s
          if q < e
            ; where what is carried would go
            if wri_g(WRI_BELOW) != 0
              wri_box(px + wri_g(WRI_MARG), sy + h + 6, wri_g(WRI_PW) - wri_g(WRI_MARG) * 2, 3, pk(1, th_acc(), 256))
            else
              wri_box(px + wri_xof(ln, q) - 1, sy - 2, 3, h + 4, pk(1, th_acc(), 256))
            end
          end
        end
        if focus != 0
          if hi == lo
            if cur >= s
              if cur < e
                wri_box(px + wri_xof(ln, cur), sy, 2, h, pk(0, 0x1a1a1a, 256))
              end
            end
          end
        end
      end
    end
  end
  sheet_clip(0, 0, 0, 0)
endfn
