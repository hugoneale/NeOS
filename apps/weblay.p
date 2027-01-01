; apps/weblay.p: where everything on a page goes. The third part of the page engine (after apps/webdom.p and apps/webcss.p).
; The page is laid out for one width and is as high as it needs to be. Two things come out of it:
;   every element that is a box (a paragraph, a list, a table, a cell ...) gets its place in its node (N_X, N_Y, N_W, N_H, NF_BOX)
;   WFR   what stands in the lines: runs of text, pictures and form fields, list marks; 8 words each (FR_ below)
; A box holds lines and other boxes in the order of the page; a box met in the middle of a line ends the line. Tables size
; their columns by what stands in them (the narrowest and the widest each could be), a flex row is laid out like one table row.
; How boxes stand among each other, with floats, flex, grids and positions, is in apps/webbox.p.
; Left out, and said so in docs/BROWSER.md: cells over more than one row, vertical alignment in cells, columns of text.
const WMAXF 60000
static WFR 3840000
; how wide each font draws each byte, in quarters of a pixel, + 1 (0: not asked yet)
static WADV 8192
static WTMP 8
; the columns of the tables being laid out, one inside another: for each column its narrowest, its widest, its width
static WCOLS 16384
const WCOLS_MAX 2048
const FR_KIND 0
const FR_X 1
const FR_Y 2
const FR_W 3
const FR_H 4
const FR_NODE 5
const FR_OFF 6
const FR_LEN 7
const FK_TEXT 1
const FK_BOX 2
const FK_MARK 3
const NF_BOX 1
const NF_TT 2
; more words of WG: the heights of what is being put on the line, the narrowest a measured element can be, the columns in use
const G_MUP 36
const G_MASC 37
const G_MDN 38
const G_MFH 39
const G_MMIN 40
const G_COLSP 41
const G_FORCE 42
const G_BH 43
const G_BOFF 44
const G_BLEN 45
const G_TXBASE 46

fn fr k:i64 f:i64 -> i64
  t = static WFR
  ret t.u64[k * 8 + f]
endfn

fn fr_set k:i64 f:i64 v:i64
  t = static WFR
  t.u64[k * 8 + f] = v
endfn

fn wmax a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn

fn wmin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn

; ---------------------------------------------------------------- fonts
fn wf_asc f:i64 -> i64
  if f == F_SMALL
    ret F_SMALL_ASC
  end
  if f == F_TINY
    ret F_TINY_ASC
  end
  if f == F_BTN
    ret F_BTN_ASC
  end
  if f == F_ROWT
    ret F_ROWT_ASC
  end
  if f == F_SUB
    ret F_SUB_ASC
  end
  if f == F_H2
    ret F_H2_ASC
  end
  if f == F_H1
    ret F_H1_ASC
  end
  if f == F_MONO
    ret F_MONO_ASC
  end
  if f == F_MONO2
    ret F_MONO2_ASC
  end
  ret F_BODY_ASC
endfn

fn wf_lh f:i64 -> i64
  if f == F_SMALL
    ret F_SMALL_LH
  end
  if f == F_TINY
    ret F_TINY_LH
  end
  if f == F_BTN
    ret F_BTN_LH
  end
  if f == F_ROWT
    ret F_ROWT_LH
  end
  if f == F_SUB
    ret F_SUB_LH
  end
  if f == F_H2
    ret F_H2_LH
  end
  if f == F_H1
    ret F_H1_LH
  end
  if f == F_MONO
    ret F_MONO_LH
  end
  if f == F_MONO2
    ret F_MONO2_LH
  end
  ret F_BODY_LH
endfn

; how far byte c moves the pen in font f, in quarters of a pixel: asked of the desktop once, four of it at a time
fn wf_adv f:i64 c:i64 -> i64
  a = static WADV
  k = (f & 15) * 256 + (c & 255)
  v = a.u16[k]
  if v != 0
    ret v - 1
  end
  t = static WTMP
  for i 0 4
    t[i] = c
  end
  s = slice t 0 4
  v = dtw(f, s)
  if v > 4000
    v = 4000
  end
  a.u16[k] = v + 1
  ret v
endfn

; the width of n bytes of WTX in font f, in quarters of a pixel
fn wf_w4 f:i64 off:i64 n:i64 -> i64
  t = static WTX
  w = 0
  for i 0 n
    w += wf_adv(f, t[off + i])
  end
  ret w
endfn

; a style's length against the width it is a share of: auto counts as nothing
fn wl_res v:i64 base:i64 -> i64
  if v == WL_AUTO
    ret 0
  end
  if v >= WL_CALC
    ret wl_calc(v, base)
  end
  if v >= WL_PCT
    ret (v - WL_PCT) * base / 100000
  end
  ret v
endfn

; the height of a line of element sn's text
fn wl_lh sn:i64 -> i64
  nat = wf_lh(st(sn, S_FONT))
  lh = st(sn, S_LH)
  if lh == 0
    ret nat
  end
  if lh < 0
    lh = (0 - lh) * st(sn, S_FS) / 1000
  end
  ; the desktop's fonts are a little larger than their names say: a line never gets so tight that its letters touch
  low = nat * 9 / 10
  if lh < low
    lh = low
  end
  if lh > 400
    lh = 400
  end
  ret lh
endfn

; 1 for a kind of element that is a box of its own
fn d_block d:i64 -> i64
  r = 0
  if d == D_BLOCK
    r = 1
  end
  if d == D_LI
    r = 1
  end
  if d == D_TABLE
    r = 1
  end
  if d == D_FLEX
    r = 1
  end
  if d == D_GRID
    r = 1
  end
  if d == D_ROOT
    r = 1
  end
  if d == D_TR
    r = 1
  end
  if d == D_TRG
    r = 1
  end
  ret r
endfn

; ---------------------------------------------------------------- lines
fn li_begin x:i64 y:i64 w:i64 al:i64
  wg_set(G_LX0, x)
  wg_set(G_LY, y)
  wg_set(G_LW, w)
  wg_set(G_LAL, al)
  wg_set(G_LX4, 0)
  wg_set(G_LS, wg(G_FRN))
  wg_set(G_LSP, 0)
  wg_set(G_PMB, 0)
  lb_set(L_LBX, x)
  lb_set(L_LBW, w)
  lb_set(L_LPC, 0)
endfn

; the heights of what comes next on the line: text of element sn
fn li_metrics sn:i64
  f = st(sn, S_FONT)
  nat = wf_lh(f)
  lh = wl_lh(sn)
  asc = wf_asc(f)
  up = asc + (lh - nat) / 2
  if up < 0
    up = 0
  end
  wg_set(G_MASC, asc)
  wg_set(G_MUP, up)
  wg_set(G_MDN, wmax(lh - up, 0))
  wg_set(G_MFH, nat)
endfn

; the line is done: its pieces get their height on the page, and the next line starts under it. An empty line is h high
fn li_flush h:i64
  fs = wg(G_LS)
  fe = wg(G_FRN)
  wg_set(G_LSP, 0)
  if lb(L_LPC) == 0
    if h != 0
      wg_set(G_LY, wg(G_LY) + wg(G_PMB) + h)
      wg_set(G_PMB, 0)
    end
    wg_set(G_LX4, 0)
    ret
  end
  lb_set(L_LPC, 0)
  up = 0
  dn = 0
  k = fs
  while k < fe
    if fr(k, FR_NODE) != 0
      up = wmax(up, fr(k, FR_Y) & 0xffff)
      dn = wmax(dn, fr(k, FR_H) & 0xffff)
    end
    k = li_hop(k)
  end
  used = wg(G_LX4) >> 2
  shift = 0
  al = wg(G_LAL)
  c = al >> 8
  al = al & 255
  if wg(G_STD) != 0
    ; a line is never less high than one of its box's own text would be
    ; (in the measures of a usual font: 0.9 of its size above the line and 0.2 below)
    fs2 = st(c, S_FS)
    if fs2 < 7
      ; the smallest there is here: the page may have said 0, to leave no room for the line
      fs2 = 0
    end
    lh = st(c, S_LH)
    asc = (fs2 * 905 + 500) / 1000
    nat = asc + (fs2 * 212 + 500) / 1000
    if lh == 0
      lh = nat
    end
    if lh < 0
      lh = (0 - lh) * fs2 / 1000
    end
    k = asc + (lh - nat + 8192) / 2 - 4096
    up = wmax(up, k)
    dn = wmax(dn, lh - k)
  end
  if al == 1
    shift = (wg(G_LW) - used) / 2
  end
  if al == 2
    shift = wg(G_LW) - used
  end
  if shift < 0
    shift = 0
  end
  ly = wg(G_LY)
  x0 = wg(G_LX0)
  bw = lb(L_LBW)
  ; the next line starts at the box's edge again: li_fit moves it where floats are in the way
  wg_set(G_DOCW, wmax(wg(G_DOCW), x0 + used))
  wg_set(G_LY, ly + up + dn)
  wg_set(G_LS, fe)
  wg_set(G_LX4, 0)
  wg_set(G_LX0, lb(L_LBX))
  wg_set(G_LW, bw)
  k = fs
  while k < fe
    next = li_hop(k)
    n = fr(k, FR_NODE)
    if n != 0
      asc = fr(k, FR_Y) >> 16
      y = ly + up - asc
      x = fr(k, FR_X) + shift
      fr_set(k, FR_Y, y)
      fr_set(k, FR_H, fr(k, FR_H) >> 16)
      fr_set(k, FR_X, x)
      if fr(k, FR_KIND) == FK_SET
        lay_shift(n, (k + 1) | (next << 32), fr(k, FR_OFF), x + wl_res(st(n, S_ML), bw), y + wl_res(st(n, S_MT), bw))
      end
    end
    k = next
  end
endfn

; a piece at the pen, w4 quarters of a pixel wide, with the heights li_metrics or the caller set
fn li_add kind:i64 node:i64 off:i64 n:i64 w4:i64
  k = wg(G_FRN)
  if k >= WMAXF
    wg_set(G_CUT, 1)
    ret
  end
  if lb(L_LPC) == 0
    ; the first piece of a line: the space the box above asked for comes first
    wg_set(G_LY, wg(G_LY) + wg(G_PMB))
    wg_set(G_PMB, 0)
  end
  x4 = wg(G_LX4)
  fr_set(k, FR_KIND, kind)
  fr_set(k, FR_X, wg(G_LX0) + (x4 >> 2))
  fr_set(k, FR_Y, wg(G_MUP) | (wg(G_MASC) << 16))
  fr_set(k, FR_W, ((x4 + w4) >> 2) - (x4 >> 2))
  fr_set(k, FR_H, wg(G_MDN) | (wg(G_MFH) << 16))
  fr_set(k, FR_NODE, node)
  fr_set(k, FR_OFF, off)
  fr_set(k, FR_LEN, n)
  wg_set(G_FRN, k + 1)
  wg_set(G_LX4, x4 + w4)
  lb_set(L_LPC, lb(L_LPC) + 1)
  lb_set(L_SKIPM, 0)
endfn

; a word of text node `node` in font f: on this line if it fits, else on the next. Words that follow each other in the text
; become one piece
fn li_word node:i64 off:i64 n:i64 w4:i64 f:i64
  li_fit((w4 + 3) >> 2)
  x4 = wg(G_LX4)
  sp4 = 0
  if wg(G_LSP) != 0
    if x4 > 0
      sp4 = wf_adv(f, 32)
    end
  end
  if x4 > 0
    if x4 + sp4 + w4 > wg(G_LW) * 4
      if wg(G_LNW) == 0
        li_flush(0)
        li_fit((w4 + 3) >> 2)
        x4 = 0
        sp4 = 0
      end
    end
  end
  wg_set(G_LSP, 0)
  k = wg(G_FRN) - 1
  if k >= wg(G_LS)
    if fr(k, FR_NODE) == node
      if fr(k, FR_KIND) == FK_TEXT
        gap = 0
        if sp4 != 0
          gap = 1
        end
        if fr(k, FR_OFF) + fr(k, FR_LEN) + gap == off
          x4 = x4 + sp4 + w4
          wg_set(G_LX4, x4)
          fr_set(k, FR_LEN, off + n - fr(k, FR_OFF))
          fr_set(k, FR_W, (x4 >> 2) - (fr(k, FR_X) - wg(G_LX0)))
          ret
        end
      end
    end
  end
  wg_set(G_LX4, x4 + sp4)
  li_add(FK_TEXT, node, off, n, w4)
endfn

; capitals or small letters where the style asks for them: done once, in the text itself
fn li_transform n:i64 tt:i64
  if nd(n, N_FL) & NF_TT != 0
    ret
  end
  nd_set(n, N_FL, nd(n, N_FL) | NF_TT)
  t = static WTX
  off = nd(n, N_A)
  m = nd(n, N_B)
  start = 1
  for i 0 m
    c = t[off + i]
    up = 0
    if tt == 1
      up = 1
    end
    if tt == 3
      up = start
    end
    if up != 0
      if c >= 97
        if c <= 122
          c -= 32
        end
      end
    end
    if tt == 2
      c = w_lower(c)
    end
    t[off + i] = c
    start = 0
    if c == 32
      start = 1
    end
  end
endfn

fn li_text n:i64
  sn = nd(n, N_PAR)
  f = st(sn, S_FONT)
  ws = st(sn, S_WS)
  tt = st(sn, S_TT)
  if tt != 0
    li_transform(n, tt)
  end
  li_metrics(sn)
  nw = 0
  if ws == 2
    nw = 1
  end
  wg_set(G_LNW, nw)
  t = static WTX
  off = nd(n, N_A)
  m = nd(n, N_B)
  if ws == 1
    ; as written: every line of the text is a line
    a = 0
    i = 0
    while i <= m
      brk = 0
      if i == m
        brk = 1
      else
        if t[off + i] == 10
          brk = 1
        end
      end
      if brk != 0
        if i > a
          li_fit(1)
          li_add(FK_TEXT, n, off + a, i - a, wf_w4(f, off + a, i - a))
        end
        if i < m
          li_flush(wg(G_MUP) + wg(G_MDN))
        end
        a = i + 1
      end
      i += 1
    end
    ret
  end
  lim = wg(G_LW) * 4
  i = 0
  while i < m
    c = t[off + i]
    if c == 32
      wg_set(G_LSP, 1)
      i += 1
      cont
    end
    if c == 10
      wg_set(G_LSP, 1)
      i += 1
      cont
    end
    a = i
    w4 = 0
    while i < m
      c = t[off + i]
      if c == 32
        break
      end
      if c == 10
        break
      end
      ad = wf_adv(f, c)
      ; a word longer than a whole line is cut where the line ends
      if w4 + ad > lim
        if i > a
          if nw == 0
            break
          end
        end
      end
      w4 += ad
      i += 1
    end
    li_word(n, off + a, i - a, w4, f)
  end
endfn

; the size of a picture, a form field or another thing that is one piece: its width; G_BH its height, G_BOFF and G_BLEN
; the words written in it. 0 wide: nothing is shown for it
fn li_box_size n:i64 lw:i64 -> i64
  tag = nd(n, N_TAG)
  w = -1
  h = -1
  v = st(n, S_W)
  if v != WL_AUTO
    w = wl_res(v, lw)
  end
  h = bx_h(st(n, S_H), lb(L_CBH), 0)
  wg_set(G_BOFF, 0)
  wg_set(G_BLEN, 0)
  ; what a length says and what a field is as it comes: with or without the edge around it
  ew = 0
  eh = 0
  if wv_field(n) != 0
    ew = wv_edge(n, lw, 0)
    eh = wv_edge(n, lw, 1)
    v = wv_size(n)
    if w < 0
      w = (v >> 32) + ew
    else
      if st(n, S_MISC) & SM_BBOX == 0
        w += ew
      else
        w = wmax(w, ew)
      end
    end
    if h < 0
      h = (v & 0xffffffff) + eh
    else
      if st(n, S_MISC) & SM_BBOX == 0
        h += eh
      else
        h = wmax(h, eh)
      end
    end
    if st(n, S_MISC) & SM_BBOX != 0
      ew = 0
      eh = 0
    end
  end
  if tag == TG_IMG
    k = na_find(n, HA_ALT)
    if k >= 0
      wg_set(G_BOFF, na_off(k))
      wg_set(G_BLEN, na_len(k))
    end
    ; a picture that has arrived: its own size, or the size the page gives it, the other side following in proportion
    r = wi_find(n)
    if r >= 0
      known = 0
      if wi_get(r, 1) == 1
        known = 1
      end
      if wi_get(r, 1) == 2
        known = 1
      end
      pw = ws_zoom(wi_get(r, 3))
      ph = ws_zoom(wi_get(r, 4))
      if pw * ph == 0
        known = 0
      end
      if known != 0
        wg_set(G_BLEN, 0)
        if w < 0
          if h < 0
            w = pw
            h = ph
          else
            w = wmax(pw * h / ph, 1)
          end
        else
          if h < 0
            h = wmax(ph * w / pw, 1)
          end
        end
      end
    end
  end
  film = 0
  if tag == TG_VIDEO
    film = 1
  end
  if tag == TG_AUDIO
    film = 1
  end
  if film != 0
    vb = wd_media_size(n)
    pw = ws_zoom(vb >> 32)
    ph = ws_zoom(vb & 0xffffffff)
    if w < 0
      if h < 0
        w = pw
      else
        w = wmax(pw * h / ph, 1)
      end
      if tag == TG_AUDIO
        w = pw
      end
    end
    if h < 0
      h = ph
      if tag == TG_VIDEO
        h = wmax(ph * w / pw, 1)
        if st(n, S_ASPECT) > 0
          h = w * 1000 / st(n, S_ASPECT)
        end
      end
    end
  end
  if tag == TG_SVG
    vb = sw_box(n)
    if vb != 0
      bw = vb >> 32
      bh = vb & 0xffffffff
      if w < 0
        if h < 0
          w = lw
          if w <= 0
            w = 300
          end
          h = w * bh / bw
        else
          w = h * bw / bh
        end
      else
        if h < 0
          h = w * bh / bw
        end
      end
    else
      if w < 0
        w = 300
      end
      if h < 0
        h = 150
      end
    end
  end
  if w < 0
    if h < 0
      ret 0
    end
    w = h
    if st(n, S_ASPECT) > 0
      w = h * st(n, S_ASPECT) / 1000
    end
  end
  if h < 0
    h = w
    if st(n, S_ASPECT) > 0
      h = w * 1000 / st(n, S_ASPECT)
    end
  end
  v = st(n, S_MAXW)
  if v != WL_AUTO
    v = wl_res(v, lw) + ew
    if w > v
      if tag == TG_IMG
        h = h * v / w
      end
      w = v
    end
  end
  v = st(n, S_MINW)
  if v != 0
    if v != WL_AUTO
      w = wmax(w, wl_res(v, lw) + ew)
    end
  end
  v = bx_h(st(n, S_MAXH), lb(L_CBH), 0)
  if v >= 0
    v += eh
    if h > v
      if tag == TG_IMG
        w = w * v / h
      end
      h = v
    end
  end
  v = bx_h(st(n, S_MINH), lb(L_CBH), 0)
  if v > 0
    h = wmax(h, v + eh)
  end
  if w > lw
    if lw > 0
      if wv_field(n) == 0
        h = h * lw / w
      end
      w = lw
    end
  end
  if h > 4000
    h = 4000
  end
  wg_set(G_BH, wmax(h, 1))
  ret wmax(w, 1)
endfn

fn li_box n:i64
  w = li_box_size(n, wg(G_LW))
  if w == 0
    ; a picture of unknown size: the words that say what it shows stand for it
    m = wg(G_BLEN)
    if m != 0
      li_metrics(n)
      wg_set(G_LNW, 0)
      f = st(n, S_FONT)
      li_word(n, wg(G_BOFF), m, wf_w4(f, wg(G_BOFF), m), f)
    end
    ret
  end
  h = wg(G_BH)
  bw = lb(L_LBW)
  ml = wl_res(st(n, S_ML), bw)
  mt = wl_res(st(n, S_MT), bw)
  mb = wl_res(st(n, S_MB), bw)
  w += ml + wl_res(st(n, S_MR), bw)
  li_fit(w)
  x4 = wg(G_LX4)
  if x4 > 0
    if wg(G_LSP) != 0
      x4 += wf_adv(st(n, S_FONT), 32)
      wg_set(G_LX4, x4)
    end
    if x4 + w * 4 > wg(G_LW) * 4
      if wg(G_LNW) == 0
        li_flush(0)
        li_fit(w)
      end
    end
  end
  wg_set(G_LSP, 0)
  k = wg(G_FRN)
  dn = 0
  if wv_field(n) != 0
    ; the words of a field stand on the line of the words beside it; a tick box ends on it
    if wv_tickable(n) == 0
      f = st(n, S_FONT)
      eh = st(n, S_BB) + wl_res(st(n, S_PB), bw)
      dn = eh + wf_lh(f) - wf_asc(f)
      if nd(n, N_TAG) == TG_INPUT
        dn = eh + (h - wv_edge(n, bw, 1) - wf_lh(f)) / 2 + wf_lh(f) - wf_asc(f)
      end
    end
  end
  li_across(n, h + mt + mb, h + mt - dn, mb + dn)
  wg_set(G_MASC, wg(G_MUP) - mt)
  wg_set(G_MFH, h)
  li_add(FK_BOX, n, wg(G_BOFF), wg(G_BLEN), w * 4)
  if wg(G_FRN) > k
    fr_set(k, FR_X, fr(k, FR_X) + ml)
    fr_set(k, FR_W, w - ml - wl_res(st(n, S_MR), bw))
  end
endfn

; 1 for an element that is one piece on a line
fn li_replaced tag:i64 -> i64
  r = 0
  if tag == TG_PROGRESS
    r = 1
  end
  if tag == TG_METER
    r = 1
  end
  if tag == TG_IMG
    r = 1
  end
  if tag == TG_INPUT
    r = 1
  end
  if tag == TG_SELECT
    r = 1
  end
  if tag == TG_TEXTAREA
    r = 1
  end
  if tag == TG_SVG
    r = 1
  end
  if tag == TG_IFRAME
    r = 1
  end
  if tag == TG_CANVAS
    r = 1
  end
  if tag == TG_VIDEO
    r = 1
  end
  if tag == TG_AUDIO
    r = 1
  end
  if tag == TG_OBJECT
    r = 1
  end
  if tag == TG_EMBED
    r = 1
  end
  ret r
endfn


; whatever n is, on the line or under it
fn li_node n:i64
  if nd(n, N_KIND) == NK_TEXT
    li_text(n)
    ret
  end
  d = st(n, S_DISP)
  if d == D_NONE
    ret
  end
  if bx_out(n) != 0
    ab_add(n, wg(G_LX0) + (wg(G_LX4) >> 2), wg(G_LY) + wg(G_PMB))
    ret
  end
  if st(n, S_FLOAT) != 0
    li_float(n)
    ret
  end
  tag = nd(n, N_TAG)
  if tag == TG_BR
    li_metrics(nd(n, N_PAR))
    li_flush(wg(G_MUP) + wg(G_MDN))
    if st(n, S_CLEAR) != 0
      wg_set(G_LY, fl_bottom(st(n, S_CLEAR), wg(G_LY)))
    end
    ret
  end
  blk = d_block(d)
  if li_replaced(tag) != 0
    if blk == 0
      li_box(n)
      ret
    end
  end
  if d == D_TD
    blk = 1
  end
  if blk != 0
    li_block(n)
    ret
  end
  if d == D_IBLOCK
    d = D_IFLEX
  end
  if d == D_IGRID
    d = D_IFLEX
  end
  if d == D_IFLEX
    li_ib(n)
    ret
  end
  side = wl_res(st(n, S_ML), 0) + st(n, S_BL) + wl_res(st(n, S_PL), wg(G_LW))
  if side > 0
    wg_set(G_LX4, wg(G_LX4) + side * 4)
  end
  c = nd(n, N_FIRST)
  while c != 0
    li_node(c)
    c = nd(c, N_NEXT)
  end
  side = wl_res(st(n, S_MR), 0) + st(n, S_BR) + wl_res(st(n, S_PR), wg(G_LW))
  if side > 0
    wg_set(G_LX4, wg(G_LX4) + side * 4)
  end
endfn

; everything inside box n, in the width cw from (cx, cy). Returns its height
fn lay_flow n:i64 cx:i64 cy:i64 cw:i64 -> i64
  li_begin(cx, cy, cw, st(n, S_ALIGN) | (n << 8))
  c = nd(n, N_FIRST)
  while c != 0
    li_node(c)
    c = nd(c, N_NEXT)
  end
  li_flush(0)
  h = wg(G_LY) - cy
  lb_set(L_TMB, wg(G_PMB))
  wg_set(G_PMB, 0)
  ret wmax(h, 0)
endfn

; a number as text at the end of WTX, followed by a full stop. Returns where it starts
fn lay_ordinal v:i64 -> i64
  off = wg(G_TXN)
  d = 1
  while d * 10 <= v
    d = d * 10
  end
  while d > 0
    wt_put(48 + (v / d) % 10)
    d = d / 10
  end
  wt_put(46)
  ret off
endfn

; the mark in front of a list's item: a number or a dot, left of the item's first line
fn lay_marker n:i64 cx:i64 cy:i64
  lst = st(n, S_LST)
  if lst == 0
    ret
  end
  k = wg(G_FRN)
  if k >= WMAXF
    ret
  end
  f = st(n, S_FONT)
  off = wg(G_TXN)
  if lst == 4
    v = 1
    p = nd(n, N_PAR)
    s = na_num(p, HA_START)
    if s >= 0
      v = s
    end
    q = nd_prev_el(n)
    while q != 0
      if st(q, S_DISP) == D_LI
        v += 1
      end
      q = nd_prev_el(q)
    end
    s = na_num(n, HA_VALUE)
    if s >= 0
      v = s
    end
    off = lay_ordinal(v)
  else
    c = 128
    if lst == 2
      c = 136
    end
    if lst == 3
      c = 137
    end
    wt_put(c)
  end
  m = wg(G_TXN) - off
  w = wf_w4(f, off, m) >> 2
  nat = wf_lh(f)
  fr_set(k, FR_KIND, FK_MARK)
  fr_set(k, FR_X, cx - w - 7)
  fr_set(k, FR_Y, cy + (wl_lh(n) - nat) / 2)
  fr_set(k, FR_W, w)
  fr_set(k, FR_H, nat)
  fr_set(k, FR_NODE, n)
  fr_set(k, FR_OFF, off)
  fr_set(k, FR_LEN, m)
  wg_set(G_FRN, k + 1)
endfn

; ---------------------------------------------------------------- how wide a thing wants to be
; text node c on one line: how wide its last line is; G_MMIN its longest word; L_NAT its first line, L_TMB 1 when it has line ends
; of its own that count
fn ms_text c:i64 -> i64
  n = nd(c, N_PAR)
  f = st(n, S_FONT)
  ws = st(n, S_WS)
  t = static WTX
  off = nd(c, N_A)
  m = nd(c, N_B)
  w4 = 0
  word = 0
  mn = 0
  first = 0
  most = 0
  ends = 0
  for i 0 m
    b = t[off + i]
    brk = 0
    if b == 10
      if ws == 1
        brk = 1
      end
      b = 32
    end
    if brk != 0
      if ends == 0
        first = (w4 + 3) >> 2
      end
      most = wmax(most, (w4 + 3) >> 2)
      ends = 1
      w4 = 0
      word = 0
    else
      a = wf_adv(f, b)
      w4 += a
      word += a
      if b == 32
        word = 0
      end
      mn = wmax(mn, (word + 3) >> 2)
    end
  end
  r = (w4 + 3) >> 2
  if ends == 0
    first = r
  end
  most = wmax(most, r)
  if ws != 0
    mn = most
  end
  wg_set(G_MMIN, mn)
  lb_set(L_NAT, wmax(first, most * ends))
  lb_set(L_TMB, ends)
  ret r
endfn

; the widest element n could be (everything on one line); G_MMIN the narrowest (its longest word)
fn ms_el n:i64 -> i64
  d = st(n, S_DISP)
  if d == D_NONE
    wg_set(G_MMIN, 0)
    ret 0
  end
  tag = nd(n, N_TAG)
  extra = st(n, S_BL) + st(n, S_BR) + wl_res(st(n, S_PL), 0) + wl_res(st(n, S_PR), 0)
  extra += wmax(wl_res(st(n, S_ML), 0), 0) + wmax(wl_res(st(n, S_MR), 0), 0)
  if li_replaced(tag) != 0
    ; a share of a width that is not known yet: as wide as it is by itself, and it can be made narrow
    sw = st(n, S_W)
    pct = 0
    if sw >= WL_PCT
      if sw != WL_AUTO
        pct = 1
        st_set(n, S_W, WL_AUTO)
      end
    end
    w = li_box_size(n, 100000)
    st_set(n, S_W, sw)
    if w == 0
      w = wf_w4(st(n, S_FONT), wg(G_BOFF), wg(G_BLEN)) >> 2
    end
    w += wmax(wl_res(st(n, S_ML), 0), 0) + wmax(wl_res(st(n, S_MR), 0), 0)
    wg_set(G_MMIN, w)
    if pct != 0
      wg_set(G_MMIN, 0)
    end
    ret w
  end
  row = 0
  if d == D_FLEX
    row = 1
  end
  if d == D_IFLEX
    row = 1
  end
  if row != 0
    if st(n, S_MISC) & SM_COLUMN != 0
      row = 0
    end
  end
  grid = 0
  if d == D_GRID
    grid = 1
  end
  if d == D_IGRID
    grid = 1
  end
  sw = st(n, S_W)
  if sw < WL_PCT
    if d != D_INLINE
      sw = wmax(sw, 0)
      if st(n, S_MISC) & SM_BBOX == 0
        sw += extra
      end
      wg_set(G_MMIN, sw)
      ret sw
    end
  end
  run = 0
  mx = 0
  mn = 0
  cnt = 0
  c = nd(n, N_FIRST)
  while c != 0
    q = c
    c = nd(c, N_NEXT)
    part = row | grid
    cm = 0
    cn = 0
    if nd(q, N_KIND) == NK_TEXT
      if part != 0
        if tx_blank(q) != 0
          cont
        end
      end
      cm = ms_text(q)
      cn = wg(G_MMIN)
      if part == 0
        ; its own line ends count; the last line goes on
        mx = wmax(mx, run + lb(L_NAT))
        if lb(L_TMB) != 0
          run = 0
        end
        run += cm
        mn = wmax(mn, cn)
        cont
      end
    else
      cd = st(q, S_DISP)
      if nd(q, N_TAG) == TG_BR
        mx = wmax(mx, run)
        run = 0
        cont
      end
      if cd == D_NONE
        cont
      end
      if bx_out(q) != 0
        cont
      end
      cm = ms_el(q)
      cn = wg(G_MMIN)
      if part == 0
        mn = wmax(mn, cn)
        blk = d_block(cd)
        if st(q, S_FLOAT) != 0
          blk = 0
        end
        if blk != 0
          mx = wmax(mx, run)
          run = 0
          mx = wmax(mx, cm)
        else
          run += cm
        end
        cont
      end
    end
    ; parts of a row stand side by side; those of a grid are taken as equally wide
    cnt += 1
    if row != 0
      run += cm
      if st(n, S_MISC) & SM_WRAP != 0
        mn = wmax(mn, cn)
      else
        mn += cn
      end
    else
      mx = wmax(mx, cm)
      mn = wmax(mn, cn)
    end
  end
  if cnt > 0
    gap = wl_res(st(n, S_GAPC), 0)
    if row != 0
      run += gap * (cnt - 1)
      if st(n, S_MISC) & SM_WRAP == 0
        mn += gap * (cnt - 1)
      end
    else
      k = wmin(st(n, S_GTC) & 0xffff, cnt)
      if k > 1
        mx = mx * k + gap * (k - 1)
        mn = mn * k + gap * (k - 1)
      end
    end
  end
  mx = wmax(mx, run)
  mm = st(n, S_MINW)
  if mm < WL_PCT
    mn = wmax(mn, mm)
    mx = wmax(mx, mm)
  end
  mm = st(n, S_MAXW)
  if mm < WL_PCT
    if st(n, S_MISC) & SM_BBOX != 0
      mm -= extra
    end
    mm = wmax(mm, 0)
    mn = wmin(mn, mm)
    mx = wmin(mx, mm)
  end
  if st(n, S_OVER) != 0
    if d != D_INLINE
      mn = 0
    end
  end
  wg_set(G_MMIN, mn + extra)
  ret wmax(mx, mn) + extra
endfn

; ---------------------------------------------------------------- tables
fn col k:i64 -> i64
  c = static WCOLS
  ret c.u64[k]
endfn

fn col_set k:i64 v:i64
  c = static WCOLS
  c.u64[k] = v
endfn

; the row after `cur` of table t (0: its first), through the groups of rows; 0 when there is none
fn tb_next_row t:i64 cur:i64 -> i64
  ; cells that stand in the table itself are one row: the table's own
  if cur == t
    ret 0
  end
  if cur == 0
    q = tb_next_cell(t, 0)
    if q != 0
      if st(q, S_DISP) == D_TD
        ret t
      end
    end
  end
  c = 0
  p = t
  if cur == 0
    c = nd(t, N_FIRST)
  else
    c = nd(cur, N_NEXT)
    p = nd(cur, N_PAR)
  end
  loop
    if c == 0
      if p == t
        ret 0
      end
      c = nd(p, N_NEXT)
      p = t
      cont
    end
    if nd(c, N_KIND) == NK_EL
      d = st(c, S_DISP)
      if d == D_TR
        ret c
      end
      if d == D_TRG
        if p == t
          p = c
          c = nd(c, N_FIRST)
          cont
        end
      end
    end
    c = nd(c, N_NEXT)
  end
  ret 0
endfn

; the cell after `cur` in row r (0: the first)
fn tb_next_cell r:i64 cur:i64 -> i64
  c = 0
  if cur == 0
    c = nd(r, N_FIRST)
  else
    c = nd(cur, N_NEXT)
  end
  while c != 0
    if nd(c, N_KIND) == NK_EL
      if st(c, S_DISP) != D_NONE
        ret c
      end
    end
    c = nd(c, N_NEXT)
  end
  ret 0
endfn

fn tb_span c:i64 -> i64
  s = na_num(c, HA_COLSPAN)
  if s < 1
    s = 1
  end
  if s > 64
    s = 64
  end
  ret s
endfn

; the widths of nc columns at `base` (narrowest, widest, width for each) for `inner` pixels; fill 1 uses all of it
fn tb_widths base:i64 nc:i64 inner:i64 fill:i64 -> i64
  smin = 0
  smax = 0
  for k 0 nc
    smin += col(base + k * 3)
    smax += col(base + k * 3 + 1)
  end
  total = 0
  for k 0 nc
    mn = col(base + k * 3)
    mx = col(base + k * 3 + 1)
    w = mx
    if smax > inner
      w = mn
      if smin < inner
        if smax > smin
          w = mn + (inner - smin) * (mx - mn) / (smax - smin)
        end
      end
    else
      if fill != 0
        if smax > 0
          w = mx + (inner - smax) * mx / smax
        else
          w = inner / nc
        end
      end
    end
    col_set(base + k * 3 + 2, w)
    total += w
  end
  ret total
endfn

; a cell's own wish for its width, into its column
fn tb_measure c:i64 base:i64 k:i64 inner:i64
  mx = ms_el(c)
  mn = wg(G_MMIN)
  sw = st(c, S_W)
  if sw != WL_AUTO
    if sw >= WL_PCT
      v = wl_res(sw, inner)
      mx = wmax(mn, v)
    end
  end
  if mx < mn
    mx = mn
  end
  col_set(base + k * 3, wmax(col(base + k * 3), mn))
  col_set(base + k * 3 + 1, wmax(col(base + k * 3 + 1), mx))
endfn

; table n in the width `avail` from (x, y). Returns its height
fn lay_table n:i64 x:i64 y:i64 avail:i64 -> i64
  sp = st(n, S_SPACE)
  if sp < 0
    sp = 2
  end
  if st(n, S_MISC) & SM_COLLAPSE != 0
    sp = 0
  end
  bl = st(n, S_BL) + wl_res(st(n, S_PL), avail)
  br = st(n, S_BR) + wl_res(st(n, S_PR), avail)
  bt = st(n, S_BT) + wl_res(st(n, S_PT), avail)
  bb = st(n, S_BB) + wl_res(st(n, S_PB), avail)
  ; how many columns
  nc = 0
  r = tb_next_row(n, 0)
  while r != 0
    k = 0
    c = tb_next_cell(r, 0)
    while c != 0
      k += tb_span(c)
      c = tb_next_cell(r, c)
    end
    nc = wmax(nc, k)
    r = tb_next_row(n, r)
  end
  if nc > 64
    nc = 64
  end
  base = wg(G_COLSP)
  if base + nc * 3 > WCOLS_MAX
    nc = 0
  end
  tw = -1
  sw = st(n, S_W)
  if sw != WL_AUTO
    tw = wmin(wl_res(sw, avail), avail)
  end
  room = avail
  if tw >= 0
    room = tw
  end
  inner = wmax(room - bl - br - sp * (nc + 1), 1)
  total = 0
  if nc != 0
    wg_set(G_COLSP, base + nc * 3)
    nc3 = nc * 3
    for k 0 nc3
      col_set(base + k, 0)
    end
    r = tb_next_row(n, 0)
    while r != 0
      k = 0
      c = tb_next_cell(r, 0)
      while c != 0
        s = tb_span(c)
        if s == 1
          if k < nc
            tb_measure(c, base, k, inner)
          end
        end
        k += s
        c = tb_next_cell(r, c)
      end
      r = tb_next_row(n, r)
    end
    fill = 0
    if tw >= 0
      fill = 1
    end
    total = tb_widths(base, nc, inner, fill)
  end
  w = total + bl + br + sp * (nc + 1)
  nx = x
  if w < avail
    centre = 0
    if st(n, S_ML) == WL_AUTO
      if st(n, S_MR) == WL_AUTO
        centre = 1
      end
    end
    if na_word(n, HA_ALIGN) == KW_CENTER
      centre = 1
    end
    ; a table inside <center>, or inside a box whose lines are centred the old way
    if st(nd(n, N_PAR), S_ALIGN) == 1
      if nd(nd(n, N_PAR), N_TAG) == TG_CENTER
        centre = 1
      end
    end
    if centre != 0
      nx = x + (avail - w) / 2
    end
  end
  nd_set(n, N_X, nx)
  nd_set(n, N_Y, y)
  nd_set(n, N_W, w)
  nd_set(n, N_FL, nd(n, N_FL) | NF_BOX)
  ry = y + bt
  ; a caption stands above the rows
  c = nd(n, N_FIRST)
  while c != 0
    if nd(c, N_TAG) == TG_CAPTION
      if st(c, S_DISP) != D_NONE
        ry += lay_block(c, nx, ry, w)
      end
    end
    c = nd(c, N_NEXT)
  end
  ry += sp
  r = tb_next_row(n, 0)
  while r != 0
    k = 0
    cx = nx + bl + sp
    rh = 0
    c = tb_next_cell(r, 0)
    while c != 0
      s = tb_span(c)
      cw = 0
      for q 0 s
        if k + q < nc
          cw += col(base + (k + q) * 3 + 2)
          if q != 0
            cw += sp
          end
        end
      end
      if cw > 0
        wg_set(G_FORCE, 1)
        h = lay_block(c, cx, ry, cw)
        rh = wmax(rh, h)
        cx += cw + sp
      end
      k += s
      c = tb_next_cell(r, c)
    end
    rh = wmax(rh, bx_h(st(r, S_H), -1, 0))
    c = tb_next_cell(r, 0)
    while c != 0
      if nd(c, N_FL) & NF_BOX != 0
        nd_set(c, N_H, rh)
      end
      c = tb_next_cell(r, c)
    end
    if r != n
      nd_set(r, N_X, nx + bl + sp)
      nd_set(r, N_Y, ry)
      nd_set(r, N_W, wmax(w - bl - br - sp * 2, 0))
      nd_set(r, N_H, rh)
      nd_set(r, N_FL, nd(r, N_FL) | NF_BOX)
    end
    ry += rh + sp
    r = tb_next_row(n, r)
  end
  wg_set(G_COLSP, base)
  h = wmax(ry - y + bb, bx_h(st(n, S_H), lb(L_CBH), 0))
  nd_set(n, N_H, h)
  wg_set(G_DOCW, wmax(wg(G_DOCW), nx + w))
  ret h
endfn


; ---------------------------------------------------------------- boxes

; the whole page for a window vw wide and vh high: styles, then places. The page's height is in G_DOCH
fn web_layout vw:i64 vh:i64
  if vw < 120
    vw = 120
  end
  ; the marks of numbered lists are written behind the page's text: the same place every time
  if wg(G_TXBASE) == 0
    wg_set(G_TXBASE, wg(G_TXN) + 1)
  end
  wg_set(G_TXN, wg(G_TXBASE) - 1)
  ws_all(vw, vh)
  wg_set(G_FRN, 0)
  wg_set(G_DOCW, 0)
  wg_set(G_COLSP, 0)
  wg_set(G_FORCE, 0)
  nn = wg(G_NN)
  for n 1 nn
    nd_set(n, N_FL, nd(n, N_FL) & NF_TT)
  end
  lb_begin(vh)
  wg_set(G_FORCE, 1)
  h = lay_block(1, 0, 0, vw)
  ab_all(vw, vh)
  ; what is taken out of the page can still make it longer
  ln = lb(L_LYN)
  for k 1 ln
    if ly(k, 3) >> 32 == 0
      n = ly(k, 0)
      if st(n, S_FL) & SF_HIDDEN == 0
        if nd(n, N_X) + nd(n, N_W) > 0
          h = wmax(h, wmin(nd(n, N_Y) + nd(n, N_H), h + 20000))
        end
      end
    end
  end
  wg_set(G_DOCH, h)
endfn
