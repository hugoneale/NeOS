; shell/snipmark.p: drawing on a screenshot (shell/snip.p). Compact P-Type (lowered by `p op`).
;
; What is drawn is a list, in the picture's own pixels: undo takes the last one off the list and nothing is lost until Copy. The picture
; with the list on it (SCG_R) is drawn with the desktop's own shapes into the frame, at its own size, and copied out of it again; then the
; frame shows it as large as it fits. Cover is a solid box in those pixels: nothing of what lay under it is in the copy.
const UX_MKT 3610           ; + tool
const UX_MKC 3620           ; + colour
const UX_MKU 3625           ; undo, 3626 redo, 3627 copy, 3628 close
const MKU_PEN 0
const MKU_LIGHT 1
const MKU_ARROW 2
const MKU_BOX 3
const MKU_TEXT 4
const MKU_NUM 5
const MKU_COVER 6
const MKU_CROP 7
const MKU_TOOLS 8
; cells of MKS
const MKU_TOOL 0
const MKU_COL 1
const MKU_N 2                ; how many of the list are on the picture
const MKU_ALL 3              ; how many there are: those behind MKU_N can be done again
const MKU_NEW 4              ; 1 it is to be drawn again
const MKU_HELD 5             ; 1 the last one is being drawn
const MKU_TYPE 6             ; 1 words are being typed into the last one
const MKU_SER 7              ; which picture the list is for
const MKU_CX 8               ; the part of the picture that is left by Crop
const MKU_CY 9
const MKU_CW 10
const MKU_CH 11
const MKU_VX 12              ; where that is on the screen
const MKU_VY 13
const MKU_VW 14
const MKU_VH 15
static MKS 256
; the list, 8 words each: 0 kind, 1 colour, 2 and 3 its corners x << 16 | y, 4 its first point in MKP, 5 how many points, or the
; length of its words in MKT, or its number
const MKU_MAX 128
static MKM 8192
const MKU_PMAX 16384
static MKP 65536
const MKU_TCAP 96
static MKT 12288
fn mku k:i64 -> i64
  s = static MKS
  ret s.u64[k]
endfn
fn mku_set k:i64 v:i64
  s = static MKS
  s.u64[k] = v
endfn
fn mkm i:i64 k:i64 -> i64
  m = static MKM
  ret m.u64[i * 8 + k]
endfn
fn mkm_set i:i64 k:i64 v:i64
  m = static MKM
  m.u64[i * 8 + k] = v
endfn
fn mku_colour i:i64 -> i64
  if i == 1
    ret 0xe4ae47
  end
  if i == 2
    ret 0x1b6b47
  end
  if i == 3
    ret 0x1d5c9e
  end
  if i == 4
    ret 0x300f12
  end
  ret 0xc43d4e
endfn
; the thin edge that keeps a colour apart from any picture
fn mku_rim c:i64 -> i64
  if c == 0xe4ae47
    ret 0x300f12
  end
  ret 0xffffff
endfn

fn mku_clear
  mku_set(MKU_N, 0)
  mku_set(MKU_ALL, 0)
  mku_set(MKU_HELD, 0)
  mku_set(MKU_TYPE, 0)
endfn
; the screen was stopped behind it: it is made darker once
fn mku_open
  a = static SNA
  n = gget(G_W) * gget(G_H) / 2
  tint = scg_tint() >> 1
  tint = tint | (tint << 32)
  for i 0 n
    a.u64[i] = ((a.u64[i] >> 1) & 0x007f7f7f007f7f7f) + tint
  end
  if mku(MKU_SER) != pins(5)
    mku_clear()
    mku_set(MKU_SER, pins(5))
  end
  mku_set(MKU_NEW, 1)
  scgs_set(SCG_MODE, 2)
  scg_hands_off()
endfn
; one more of the list, at x y of the picture; its number, or -1 when the list is full
fn mku_add kind:i64 p:i64 -> i64
  n = mku(MKU_N)
  if n >= MKU_MAX
    ret 0 - 1
  end
  at = 0
  if n > 0
    at = mkm(n - 1, 4)
    if mkm(n - 1, 0) < MKU_ARROW
      at += mkm(n - 1, 5)
    end
  end
  mkm_set(n, 0, kind)
  mkm_set(n, 1, mku_colour(mku(MKU_COL)))
  mkm_set(n, 2, p)
  mkm_set(n, 3, p)
  mkm_set(n, 4, at)
  mkm_set(n, 5, 0)
  mku_set(MKU_N, n + 1)
  mku_set(MKU_ALL, n + 1)
  mku_set(MKU_NEW, 1)
  ret n
endfn
; the words being typed are done; none at all is no mark
fn mku_typed
  if mku(MKU_TYPE) == 0
    ret
  end
  mku_set(MKU_TYPE, 0)
  mku_set(MKU_NEW, 1)
  n = mku(MKU_N)
  if mkm(n - 1, 5) == 0
    mku_set(MKU_N, n - 1)
    mku_set(MKU_ALL, n - 1)
  end
endfn
fn mku_undo
  mku_typed()
  if mku(MKU_N) > 0
    mku_set(MKU_N, mku(MKU_N) - 1)
    mku_set(MKU_NEW, 1)
  end
endfn
fn mku_redo
  mku_typed()
  if mku(MKU_N) < mku(MKU_ALL)
    mku_set(MKU_N, mku(MKU_N) + 1)
    mku_set(MKU_NEW, 1)
  end
endfn

; ---------------------------------------------------------------- the list on the picture, in the frame at its own size
; a point in sixteenths of a pixel for ic_seg
fn mku_p x:i64 y:i64 -> i64
  ret (clamp(x, 0, 65535) << 16) | clamp(y, 0, 65535)
endfn
fn mku_mid p:i64 -> i64
  ret ((p >> 16) * 16 + 8) << 16 | ((p & 65535) * 16 + 8)
endfn
; a line of the list's points: wide in sixteenths
fn mku_line i:i64 wide:i64 col:i64
  p = static MKP
  at = mkm(i, 4)
  n = mkm(i, 5)
  a = mku_mid(p.u32[at])
  if n == 1
    ic_seg(a, a + 65536, (wide << 32) | col)
  end
  for k 1 n
    b = mku_mid(p.u32[at + k])
    ic_seg(a, b, (wide << 32) | col)
    a = b
  end
endfn
; the same with a marker: it darkens the paper and leaves the words, and going over a place twice changes nothing
fn mku_marker i:i64
  fb = static FB
  p = static MKP
  at = mkm(i, 4)
  n = mkm(i, 5)
  W = gget(G_W)
  w = scgs(SCG_CW)
  h = scgs(SCG_CH)
  c = mix(mkm(i, 1), 0xffffff, 110)
  a = p.u32[at]
  for k 0 n
    b = p.u32[at + k]
    ax = a >> 16
    ay = a & 65535
    dx = (b >> 16) - ax
    dy = (b & 65535) - ay
    l2 = dx * dx + dy * dy + 1
    y = imax(imin(ay, ay + dy) - 11, 0)
    y1 = imin(imax(ay, ay + dy) + 12, h)
    x0 = imax(imin(ax, ax + dx) - 11, 0)
    x1 = imin(imax(ax, ax + dx) + 12, w)
    while y < y1
      x = x0
      while x < x1
        t = clamp(((x - ax) * dx + (y - ay) * dy) * 256 / l2, 0, 256)
        ex = (x - ax) * 256 - dx * t
        ey = (y - ay) * 256 - dy * t
        if ex * ex + ey * ey < 7929856
          q = y * W + x
          fb.u32[q] = mku_darker(fb.u32[q], c)
        end
        x += 1
      end
      y += 1
    end
    a = b
  end
endfn
fn mku_darker a:i64 b:i64 -> i64
  ret imin(a & 0xff0000, b & 0xff0000) | imin(a & 0xff00, b & 0xff00) | imin(a & 255, b & 255)
endfn
; an arrow with a light bend, from the first corner to the second
fn mku_arrow i:i64 grow:i64 col:i64
  a = mkm(i, 2)
  b = mkm(i, 3)
  ax = (a >> 16) * 16 + 8
  ay = (a & 65535) * 16 + 8
  bx = (b >> 16) * 16 + 8
  by = (b & 65535) * 16 + 8
  dx = bx - ax
  dy = by - ay
  ; what bends it
  mx = (ax + bx) / 2 + dy / 8
  my = (ay + by) / 2 - dx / 8
  long = imax(isqrt(dx * dx + dy * dy), 16)
  wc = ((clamp(long / 28, 64, 112) + grow) << 32) | col
  last = mku_p(ax, ay)
  for k 1 17
    u = 16 - k
    x = (u * u * ax + 2 * u * k * mx + k * k * bx) / 256
    y = (u * u * ay + 2 * u * k * my + k * k * by) / 256
    p = mku_p(x, y)
    ic_seg(last, p, wc)
    last = p
  end
  ; its head
  hx = mx - bx
  hy = my - by
  hl = imax(isqrt(hx * hx + hy * hy), 1)
  r = clamp(long / 4, 200, 480)
  for k 0 2
    s = k * 2 - 1
    x = bx + (hx * 225 - s * hy * 122) / 256 * r / hl
    y = by + (hy * 225 + s * hx * 122) / 256 * r / hl
    ic_seg(last, mku_p(x, y), wc)
  end
endfn
; the corners of mark i: 0 x 1 y 2 w 3 h
fn mku_rect i:i64 k:i64 -> i64
  a = mkm(i, 2)
  b = mkm(i, 3)
  if k & 1 == 0
    a = a >> 16
    b = b >> 16
  else
    a = a & 65535
    b = b & 65535
  end
  if k < 2
    ret imin(a, b)
  end
  ret imax(a, b) - imin(a, b) + 1
endfn
; a frame with round corners, its line in the middle of the edge
fn mku_frame i:i64 wide:i64 col:i64
  x0 = mku_rect(i, 0) * 16
  y0 = mku_rect(i, 1) * 16
  x1 = x0 + mku_rect(i, 2) * 16
  y1 = y0 + mku_rect(i, 3) * 16
  r = imin(160, imin(x1 - x0, y1 - y0) / 2)
  wc = (wide << 32) | col
  ic_seg(mku_p(x0 + r, y0), mku_p(x1 - r, y0), wc)
  ic_seg(mku_p(x0 + r, y1), mku_p(x1 - r, y1), wc)
  ic_seg(mku_p(x0, y0 + r), mku_p(x0, y1 - r), wc)
  ic_seg(mku_p(x1, y0 + r), mku_p(x1, y1 - r), wc)
  scg_arc(x0 + r, y0 + r, r, 0, wc)
  scg_arc(x1 - r, y0 + r, r, 1, wc)
  scg_arc(x0 + r, y1 - r, r, 2, wc)
  scg_arc(x1 - r, y1 - r, r, 3, wc)
endfn
fn mku_words i:i64 s:buf col:i64
  x = mkm(i, 2) >> 16
  y = imax((mkm(i, 2) & 65535) - 19, 2)
  rim = mku_rim(col)
  for k 0 9
    dx = k % 3 - 1
    dy = k / 3 - 1
    r = dt(F_H2, x + dx * 2, y + dy * 2, s, rim)
  end
  r = dt(F_H2, x, y, s, col)
  if mku(MKU_TYPE) != 0
    if i + 1 == mku(MKU_N)
      w = dtw(F_H2, s)
      rrect(x + w + 2, y + 2, 4, 34, pk(1, rim, 256))
      rrect(x + w + 3, y + 3, 2, 32, pk(0, col, 256))
    end
  end
endfn
fn mku_mark i:i64
  kind = mkm(i, 0)
  c = mkm(i, 1)
  rim = mku_rim(c)
  if kind == MKU_PEN
    mku_line(i, 128, rim)
    mku_line(i, 80, c)
  end
  if kind == MKU_LIGHT
    mku_marker(i)
  end
  if kind == MKU_ARROW
    mku_arrow(i, 56, rim)
    mku_arrow(i, 0, c)
  end
  if kind == MKU_BOX
    mku_frame(i, 120, rim)
    mku_frame(i, 72, c)
  end
  if kind == MKU_TEXT
    t = static MKT
    at = i * MKU_TCAP
    n = mkm(i, 5)
    s = slice t at n
    mku_words(i, s, c)
  end
  if kind == MKU_NUM
    x = mkm(i, 2) >> 16
    y = mkm(i, 2) & 65535
    rrect(x - 19, y - 19, 38, 38, pk(19, rim, 256))
    rrect(x - 16, y - 16, 32, 32, pk(16, c, 256))
    b = static SCGB
    m = uw_utoa(b, 0, mkm(i, 5))
    s = slice b 0 m
    dsc(F_BTN, x - 16, y - 11, s, fit(32, rim))
  end
  if kind == MKU_COVER
    rrect(mku_rect(i, 0), mku_rect(i, 1), mku_rect(i, 2), mku_rect(i, 3), pk(0, c, 256))
  end
endfn
; SCG_R: the picture with the first MKU_N of the list on it. The frame is the paper; what it held is drawn anew afterwards
fn mku_render
  fb = static FB
  a = static SNA
  W = gget(G_W)
  w = scgs(SCG_CW)
  h = scgs(SCG_CH)
  for j 0 h
    for i 0 w
      fb.u32[j * W + i] = a.u32[SCG_C + j * w + i]
    end
  end
  n = mku(MKU_N)
  for i 0 n
    mku_mark(i)
  end
  if mku(MKU_HELD) != 0
    if mkm(n - 1, 0) == MKU_CROP
      x = mku_rect(n - 1, 0)
      y = mku_rect(n - 1, 1)
      x1 = x + mku_rect(n - 1, 2)
      y1 = y + mku_rect(n - 1, 3)
      k = pk(0, 0x260810, 140)
      scg_fill(0, 0, w, y, k)
      scg_fill(0, y1, w, h - y1, k)
      scg_fill(0, y, x, y1 - y, k)
      scg_fill(x1, y, w - x1, y1 - y, k)
      scg_line(x, y, x1 - x, y1 - y, 2 << 8, 0xffffff)
    end
  end
  for j 0 h
    for i 0 w
      a.u32[SCG_R + j * w + i] = fb.u32[j * W + i]
    end
  end
endfn
; the part that is left of it, and where that stands on the screen
fn mku_layout
  mku_set(MKU_CX, 0)
  mku_set(MKU_CY, 0)
  mku_set(MKU_CW, scgs(SCG_CW))
  mku_set(MKU_CH, scgs(SCG_CH))
  n = mku(MKU_N) - mku(MKU_HELD)
  for i 0 n
    if mkm(i, 0) == MKU_CROP
      mku_set(MKU_CX, mku_rect(i, 0))
      mku_set(MKU_CY, mku_rect(i, 1))
      mku_set(MKU_CW, mku_rect(i, 2))
      mku_set(MKU_CH, mku_rect(i, 3))
    end
  end
  W = gget(G_W)
  H = gget(G_H)
  d = scd_fit(mku(MKU_CW), mku(MKU_CH), W - 120, H - 190)
  w = d >> 16
  h = d & 65535
  mku_set(MKU_VW, w)
  mku_set(MKU_VH, h)
  mku_set(MKU_VX, (W - w) / 2)
  mku_set(MKU_VY, 60 + (H - 190 - h) / 2)
endfn
; the sheet with the picture on the dark screen, all of it by the processor
fn mku_base
  fb = static FB
  a = static SNA
  W = gget(G_W)
  n = W * gget(G_H) / 2
  for i 0 n
    fb.u64[i] = a.u64[i]
  end
  x = mku(MKU_VX)
  y = mku(MKU_VY)
  w = mku(MKU_VW)
  h = mku(MKU_VH)
  pw = imax(w + 24, 380)
  px = (W - pw) / 2
  raise(px, y - 50, pw, h + 62, 16, 5)
  rrect(px, y - 50, pw, h + 62, pk(16, th_card(), 256))
  r = dk(F_BTN, px + 20, y - 37, AT_SN_TITLE, th_ink())
  b = static SCGB
  n = scg_size(b, 0, mku(MKU_CW), mku(MKU_CH))
  s = slice b 0 n
  dsr(F_SMALL, px + pw - 56, y - 36, s, th_muted())
  rrect(x - 1, y - 1, w + 2, h + 2, pk(0, th_edge(), 256))
  if pm_hides(scgs(SCG_CMARK)) != 0
    ; taken before privacy mode was on: it is not shown to draw on either
    pm_blank(x, y, w, h, 0)
    ret
  end
  st = scgs(SCG_CW)
  at = SCG_R + mku(MKU_CY) * st + mku(MKU_CX)
  if w == mku(MKU_CW)
    for j 0 h
      o = (y + j) * W + x
      q = at + j * st
      for i 0 w
        fb.u32[o + i] = a.u32[q + i]
      end
    end
  else
    scg_scale(fb, y * W + x, (W << 32) | (w << 16) | h, at, (st << 32) | (mku(MKU_CW) << 16) | mku(MKU_CH))
  end
endfn
fn mku_draw
  g = gq_get(0)
  gq_set(0, 0)
  if mku(MKU_NEW) != 0
    mku_set(MKU_NEW, 0)
    mku_layout()
    mku_render()
    scgs_set(SCG_UP, 0)
  end
  if g == 0
    mku_base()
  else
    if scgs(SCG_UP) == 0
      mku_base()
    end
  end
  gq_set(0, g)
  if g != 0
    f = static FB
    scg_back_up(f)
    gq_paint(0, gget(G_H), 0, 0)
  end
  x = mku(MKU_VX)
  y = mku(MKU_VY)
  w = mku(MKU_VW)
  cur_area(x, y, w, mku(MKU_VH), CU_NONE)
  pw = imax(w + 24, 380)
  cx = (gget(G_W) + pw) / 2 - 28
  rrect(cx - 12, y - 38, 24, 24, pk(12, 0xb0596a, 256))
  ic(54, cx - 6, y - 32, 12, 0xffffff)
  ux_hit(UX_MKU + 3, cx - 18, y - 44, 36, 36)
  mku_bar()
  mx = gget(G_MX)
  my = gget(G_MY)
  if ux_at(mx, my) == 0
    if mx - x u< w
      if my - y u< mku(MKU_VH)
        scg_cross()
      end
    end
  end
endfn
fn mku_entry i:i64 -> i64
  g = 182
  if i == 1
    g = 178
  end
  if i > 1
    g = 173 + i
  end
  if i == MKU_NUM
    g = 179
  end
  if i == MKU_COVER
    g = 180
  end
  if i == MKU_CROP
    g = 181
  end
  ret g << 16 | (AT_MK_PEN + i)
endfn
fn mku_total small:i64 -> i64
  w = 20 + 17 + 5 * 32 + 17 + 80 + 8 + scg_wide(57 << 16 | AT_MK_COPY, 0)
  for i 0 MKU_TOOLS
    w += scg_wide(mku_entry(i), small) + 2
  end
  ret w
endfn
fn mku_bar
  W = gget(G_W)
  small = 0
  w = mku_total(0)
  if w > W - 40
    small = 1
    w = mku_total(1)
  end
  x = (W - w) / 2
  y = gget(G_H) - 78
  scg_panel(x, y, w, 62)
  x += 10
  y += 13
  for i 0 MKU_TOOLS
    k = mku_entry(i)
    bw = scg_wide(k, small)
    on = 0
    if i == mku(MKU_TOOL)
      on = 1
    end
    scg_button(UX_MKT + i, x, y, bw, k, on)
    x += bw + 2
  end
  scg_part(x, y)
  x += 17
  for i 0 5
    c = mku_colour(i)
    if i == mku(MKU_COL)
      rrect(x + 2, y + 4, 28, 28, pk(14, th_ink(), 256))
      rrect(x + 4, y + 6, 24, 24, pk(12, th_card(), 256))
      rrect(x + 6, y + 8, 20, 20, pk(10, c, 256))
    else
      rrect(x + 5, y + 7, 22, 22, pk(11, th_edge(), 256))
      rrect(x + 6, y + 8, 20, 20, pk(10, c, 256))
    end
    ux_hit(UX_MKC + i, x, y + 2, 32, 32)
    x += 32
  end
  scg_part(x, y)
  x += 17
  on = 0
  if mku(MKU_N) == 0
    on = 2
  end
  scg_button(UX_MKU, x, y, 44, 56 << 16, on)
  on = 0
  if mku(MKU_N) == mku(MKU_ALL)
    on = 2
  end
  scg_button(UX_MKU + 1, x + 40, y, 44, 183 << 16, on)
  x += 88
  bw = scg_wide(57 << 16 | AT_MK_COPY, 0)
  rrect(x, y, bw, 36, pk(10, th_acc(), 256))
  ic(57, x + 11, y + 9, 18, 0xffffff)
  r = dk(F_BTN, x + 37, y + 7, AT_MK_COPY, 0xffffff)
  ux_hit(UX_MKU + 2, x, y, bw, 36)
endfn

; ---------------------------------------------------------------- what a person does
; the pointer in the picture's own pixels
fn mku_at x:i64 y:i64 -> i64
  px = mku(MKU_CX) + clamp((x - mku(MKU_VX)) * mku(MKU_CW) / mku(MKU_VW), 0, mku(MKU_CW) - 1)
  py = mku(MKU_CY) + clamp((y - mku(MKU_VY)) * mku(MKU_CH) / mku(MKU_VH), 0, mku(MKU_CH) - 1)
  ret (px << 16) | py
endfn
fn mku_point i:i64 p:i64
  t = static MKP
  n = mkm(i, 5)
  at = mkm(i, 4) + n
  if n > 0
    if t.u32[at - 1] == p
      ret
    end
  end
  if at < MKU_PMAX
    t.u32[at] = p
    mkm_set(i, 5, n + 1)
    mku_set(MKU_NEW, 1)
  end
endfn
fn mku_begin x:i64 y:i64
  mku_typed()
  tool = mku(MKU_TOOL)
  p = mku_at(x, y)
  if tool < MKU_ARROW
    ; no room for more points: nothing is drawn
    n = mku(MKU_N)
    if n > 0
      if mkm(n - 1, 4) + mkm(n - 1, 5) >= MKU_PMAX
        ret
      end
    end
  end
  num = 1
  n = mku(MKU_N)
  for i 0 n
    if mkm(i, 0) == MKU_NUM
      num = mkm(i, 5) + 1
    end
  end
  i = mku_add(tool, p)
  if i < 0
    ret
  end
  if tool == MKU_TEXT
    mku_set(MKU_TYPE, 1)
    ret
  end
  if tool == MKU_NUM
    mkm_set(i, 5, num)
    ret
  end
  mku_set(MKU_HELD, 1)
  if tool < MKU_ARROW
    mku_point(i, p)
  end
endfn
fn mku_drop_last
  n = mku(MKU_N) - 1
  mku_set(MKU_HELD, 0)
  mku_set(MKU_N, n)
  mku_set(MKU_ALL, n)
  mku_set(MKU_NEW, 1)
endfn
fn mku_event kind:i64 x:i64 y:i64
  n = mku(MKU_N)
  if kind == 1
    if mku(MKU_HELD) != 0
      p = mku_at(x, y)
      if mkm(n - 1, 0) < MKU_ARROW
        mku_point(n - 1, p)
      end
      mkm_set(n - 1, 3, p)
      mku_set(MKU_NEW, 1)
    end
    ret
  end
  if kind == 2
    k = ux_at(x, y)
    gset(G_PRESS, k)
    gset(G_BTN, 1)
    gset(G_KF, 0)
    if k == 0
      if x - mku(MKU_VX) + 8 u< mku(MKU_VW) + 16
        if y - mku(MKU_VY) + 8 u< mku(MKU_VH) + 16
          mku_begin(x, y)
          ret
        end
      end
      mku_typed()
    end
    ret
  end
  if kind == 3
    gset(G_BTN, 0)
    k = gget(G_PRESS)
    gset(G_PRESS, 0)
    if mku(MKU_HELD) != 0
      mku_set(MKU_HELD, 0)
      mku_set(MKU_NEW, 1)
      if mkm(n - 1, 0) >= MKU_ARROW
        if scg_far(mkm(n - 1, 2), mkm(n - 1, 3)) < 6
          ; a press alone draws none of these
          mku_drop_last()
        end
      end
      ret
    end
    if k != 0
      if k == ux_at(x, y)
        mku_press(k)
      end
    end
  end
endfn
fn mku_press k:i64
  if k - UX_MKT u< MKU_TOOLS
    mku_typed()
    mku_set(MKU_TOOL, k - UX_MKT)
  end
  if k - UX_MKC u< 5
    mku_set(MKU_COL, k - UX_MKC)
    if mku(MKU_TYPE) != 0
      mkm_set(mku(MKU_N) - 1, 1, mku_colour(k - UX_MKC))
      mku_set(MKU_NEW, 1)
    end
  end
  if k == UX_MKU
    mku_undo()
  end
  if k == UX_MKU + 1
    mku_redo()
  end
  if k == UX_MKU + 2
    mku_done()
  end
  if k == UX_MKU + 3
    mku_close()
  end
endfn
; away without a copy. What was drawn is kept for the same picture, and the card offers it again
fn mku_close
  mku_typed()
  scg_leave()
  scd_show()
endfn
; the picture with all that is on it is a new one of the Paste History; the first one stays there
fn mku_done
  mku_typed()
  ; a card is not asked: the frame is drawn by the processor
  g = gq_get(0)
  gq_set(0, 0)
  mku_layout()
  mku_render()
  gq_set(0, g)
  a = static SNA
  w = mku(MKU_CW)
  h = mku(MKU_CH)
  st = scgs(SCG_CW)
  at = SCG_R + mku(MKU_CY) * st + mku(MKU_CX)
  for j 0 h
    for i 0 w
      a.u32[SCG_C + j * w + i] = a.u32[at + j * st + i]
    end
  end
  scgs_set(SCG_CW, w)
  scgs_set(SCG_CH, h)
  mku_clear()
  scg_leave()
  scg_kept()
endfn
fn mku_key c:i64 mods:i64
  n = mku(MKU_N)
  typing = mku(MKU_TYPE)
  if mku(MKU_HELD) != 0
    if c == 27
      mku_drop_last()
    end
    ret
  end
  if c == 27
    if typing != 0
      mku_typed()
      ret
    end
    mku_close()
    ret
  end
  if either(c, 9, 217) != 0
    mku_typed()
    if mods & 8 != 0
      ux_prev()
    else
      ux_next()
    end
    ret
  end
  if mods & 4 != 0
    k = c | 32
    if k == 'z'
      if mods & 8 != 0
        mku_redo()
      else
        mku_undo()
      end
    end
    if k == 'y'
      mku_redo()
    end
    if k == 'c'
      mku_done()
    end
    ret
  end
  if typing != 0
    t = static MKT
    at = (n - 1) * MKU_TCAP
    m = mkm(n - 1, 5)
    if either(c, 10, 13) != 0
      mku_typed()
      ret
    end
    if c == 8
      while m > 0
        m -= 1
        if t[at + m] & 0xc0 != 0x80
          break
        end
      end
    else
      u = 0
      if c - 32 u< 95
        u = c
      end
      if c & LN_CHAR != 0
        u = c ^ LN_CHAR
      end
      if u == 0
        ret
      end
      if m + 4 > MKU_TCAP
        ret
      end
      b = static SCGB
      k = u8_put(b, u)
      for i 0 k
        t[at + m + i] = b[i]
      end
      m += k
    end
    mkm_set(n - 1, 5, m)
    mku_set(MKU_NEW, 1)
    ret
  end
  if either(c, 10, 13) != 0
    k = gget(G_KF)
    if k != 0
      mku_press(k)
    else
      mku_done()
    end
    ret
  end
  if c == 127
    mku_undo()
  end
endfn
