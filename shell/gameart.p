; gameart.p: the pictures of the games that come with NeOS, drawn from shapes at any size (NeoGames, pkg/modegames). Compact P-Type.
;   art g x y w << 16 | h  how
; A card of two colours that run from the top left to the bottom right, two pale discs cut off by its edge, and the game's sign with a
; soft shadow. Nothing is kept: a row of a card is a few runs of pixels, which costs about what copying a picture would.
;   g    0 Solitaire 1 Spider 2 FreeCell 3 Hearts 4 Chess 5 Minesweeper 6 Mahjong 7 Lantern; 16 no game: the page behind them
;   how  bits 0 to 7 the radius of the corners, 8 to 11: 0 a card that carries its name below the sign, 1 a wide card, dark below
;        so that white words can stand on it, sign at the right, 2 the page of a game, dark at the left, 3 no sign, 4 the page by day, 5 a small
;        card without a name
; GAR: 0 1 where the card starts, 2 3 its size, 4 5 the middle of the shape, 6 7 its turn (cos, sin of 4096), 8 colour, 9 strength,
; 10 pixels for 200 units of the sign, 11 12 how far the shape is moved (its shadow), 16.. colours of the row
static GAR 256

fn gar_mx a:i64 b:i64 k:i64 -> i64
  i = 256 - k
  p = (((a & 0xff00ff) * i + (b & 0xff00ff) * k) >> 8) & 0xff00ff
  q = (((a & 0xff00) * i + (b & 0xff00) * k) >> 8) & 0xff00
  ret p | q
endfn

; the colours of game g: k 0 at the top left, 1 at the bottom right, 2 the dark one under its name
fn gar_col g:i64 k:i64 -> i64
  a = 0xfed2cc
  b = 0xf58a88
  c = 0x8e2f3c
  if g == 1
    a = 0xd6d0fd
    b = 0x8f86df
    c = 0x3d3390
  end
  if g == 2
    a = 0xffe3c0
    b = 0xf6a758
    c = 0x9a5510
  end
  if g == 3
    a = 0xfdcbda
    b = 0xec6589
    c = 0x8f1f48
  end
  if g == 4
    a = 0xc9ece2
    b = 0x55b698
    c = 0x12604a
  end
  if g == 5
    a = 0xcae3fd
    b = 0x5c9be0
    c = 0x1c4c8e
  end
  if g == 6
    a = 0xdef2c6
    b = 0x8ccc66
    c = 0x3a6a1c
  end
  if g == 7
    a = 0x54408c
    b = 0x1b1538
    c = 0x0c0920
  end
  if g == 16
    a = 0x1e0e14
    b = 0x0c070a
    c = 0x0c070a
  end
  if k == 1
    ret b
  end
  if k == 2
    ret c
  end
  ret a
endfn

; a run of row y from xa up to xb. The colour is a straight line along the row: GAR 16 to 18 at the card's left edge, 19 to 21 its step
fn gar_run y:i64 xa:i64 xb:i64
  s = static GAR
  W = gget(G_W)
  fb = static FB
  a = imax(xa, 0)
  b = imin(xb, W)
  if a >= b
    ret
  end
  n = a - s.u64[0]
  r = s.u64[16] + n * s.u64[19]
  g = s.u64[17] + n * s.u64[20]
  u = s.u64[18] + n * s.u64[21]
  dr = s.u64[19]
  dg = s.u64[20]
  du = s.u64[21]
  o = y * W
  a = a + o
  b = b + o
  ; eight pixels at a time have one colour: along a row it changes by less than that
  if (a & 1) != 0
    fb.u32[a] = (r & 0xff0000) | ((g >> 8) & 0xff00) | ((u >> 16) & 255)
    a += 1
  end
  n = (b - a) / 8
  i = a / 2
  for k 0 n
    c = (r & 0xff0000) | ((g >> 8) & 0xff00) | ((u >> 16) & 255)
    c = c | (c << 32)
    fb.u64[i] = c
    fb.u64[i + 1] = c
    fb.u64[i + 2] = c
    fb.u64[i + 3] = c
    i += 4
    r += dr * 8
    g += dg * 8
    u += du * 8
  end
  a += n * 8
  for k a b
    fb.u32[k] = (r & 0xff0000) | ((g >> 8) & 0xff00) | ((u >> 16) & 255)
  end
endfn

; the same with a white veil of strength k over it
fn gar_pale y:i64 xa:i64 xb:i64 k:i64
  s = static GAR
  t = slice s 128 48
  r = t.u64[0]
  g = t.u64[1]
  u = t.u64[2]
  p = t.u64[3]
  q = t.u64[4]
  v = t.u64[5]
  t.u64[0] = r + ((0xff0000 - r) * k / 256)
  t.u64[1] = g + ((0xff0000 - g) * k / 256)
  t.u64[2] = u + ((0xff0000 - u) * k / 256)
  t.u64[3] = p - (p * k / 256)
  t.u64[4] = q - (q * k / 256)
  t.u64[5] = v - (v * k / 256)
  gar_run(y, xa, xb)
  t.u64[0] = r
  t.u64[1] = g
  t.u64[2] = u
  t.u64[3] = p
  t.u64[4] = q
  t.u64[5] = v
endfn

; the card itself. k of its two colours is put into how: 0 its own, 1 and 2 darker to the left
fn gar_card g:i64 how:i64 rad:i64
  s = static GAR
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  x = s.u64[0]
  y = s.u64[1]
  w = s.u64[2]
  h = s.u64[3]
  a = gar_col(g, 0)
  b = gar_col(g, 1)
  c = gar_col(g, 2)
  if how == 2
    b = gar_mx(c, b, 150)
    a = gar_mx(0x0e080c, c, 40)
    c = 0x0a0508
  end
  if how == 1
    c = 0x0c0714
  end
  if how == 4
    a = 0xfbeae7
    b = 0xefd3d0
    c = b
  end
  ; the step of a colour along the row and down the rows, the whole way is w + h
  all = w + h
  m = imin(w, h)
  r1 = m * 9 / 25
  cx1 = x + w * 21 / 25
  cy1 = y + h * 3 / 25
  cx2 = x + w * 2 / 25
  cy2 = y + h
  veil = 34
  ; how dark it gets at the bottom
  most = 180
  if how >= 2
    veil = 14
    most = 90
  end
  if how == 5
    veil = 34
    most = 0
  end
  if g == 16
    r1 = m * 3 / 5
    veil = 10
    most = 0
  end
  if how == 4
    veil = 70
    most = 0
  end
  s.u64[22] = cx1
  s.u64[23] = cy1
  s.u64[24] = cx2
  s.u64[25] = cy2
  s.u64[26] = r1 * r1
  y0 = imax(y, 0)
  y1 = imin(y + h, H)
  for py y0 y1
    dy = py - y
    k = 0
    ; darker towards the bottom, where the words are: slowly at first
    lo = h * 9 / 20
    if dy > lo
      k = (dy - lo) * 256 / (h - lo)
      k = k * (512 - k) / 512 * k / 256
      if how == 1
        k = k * 7 / 4
      end
      k = imin(k * most / 128, 240)
    end
    ; the ends of the row, 16 bits below the point, and a little more or less from row to row: no steps show in a dark place
    for i 0 3
      sh = 16 - i * 8
      p = (a >> sh) & 255
      q = ((b >> sh) & 255) - p
      r = p * 65536 + q * 65536 / all * (dy + w)
      p = p * 65536 + q * 65536 / all * dy
      if k > 0
        e = ((c >> sh) & 255) * 65536
        p = p + (e - p) / 256 * k
        r = r + (e - r) / 256 * k
      end
      s.u64[19 + i] = (r - p) / w
      s.u64[16 + i] = clamp(p + ((dy * 5 + i * 3) & 7) * 8192, 0, 0xff0000)
    end
    ; how far the round corners take the row in
    in = 0
    e = rad - dy
    if dy > h - 1 - rad
      e = rad - (h - 1 - dy)
    end
    if e > 0
      in = rad
    end
    ; the chords of the two discs
    d1 = py - cy1
    hw = 0
    if d1 * d1 < r1 * r1
      hw = isqrt(r1 * r1 - d1 * d1)
    end
    p1 = clamp(cx1 - hw, x + in, x + w - in)
    p2 = clamp(cx1 + hw, x + in, x + w - in)
    d1 = py - cy2
    hw = 0
    if d1 * d1 < r1 * r1
      hw = isqrt(r1 * r1 - d1 * d1)
    end
    q1 = clamp(cx2 - hw, x + in, p1)
    q2 = clamp(cx2 + hw, x + in, p1)
    gar_run(py, x + in, q1)
    gar_pale(py, q1, q2, veil)
    gar_run(py, q2, p1)
    gar_pale(py, p1, p2, veil)
    gar_run(py, p2, x + w - in)
    ; the corners: as much of each pixel as lies inside the circle
    if in != 0
      ey = e * 16 - 8
      for i 0 rad
        ex = (rad - i) * 16 - 8
        cv = clamp(rad * 16 + 8 - isqrt(ex * ex + ey * ey), 0, 16) * 16
        if cv > 0
          gar_edge(x + i, py, cv, veil)
          gar_edge(x + w - 1 - i, py, cv, veil)
        end
      end
    end
  end
endfn

; where a row goes round a corner: cv of 256 of the card's pixel over what was there
fn gar_edge px:i64 py:i64 cv:i64 veil:i64
  s = static GAR
  W = gget(G_W)
  if px < 0
    ret
  end
  if px >= W
    ret
  end
  fb = static FB
  o = py * W + px
  bg = fb.u32[o]
  dx = px - s.u64[22]
  dy = py - s.u64[23]
  ex = px - s.u64[24]
  ey = py - s.u64[25]
  d = imin(dx * dx + dy * dy, ex * ex + ey * ey)
  if d < s.u64[26]
    gar_pale(py, px, px + 1, veil)
  else
    gar_run(py, px, px + 1)
  end
  fb.u32[o] = gar_mx(bg, fb.u32[o], cv)
endfn

; ---------------------------------------------------------------- shapes
; how far u, v (1/16 pixel, from its middle) lies outside a shape; negative inside
;   0 a box of half sizes a b with round corners r   1 a disc of radius a   2 a heart   3 a spade   4 a diamond a wide, b high
;   5 a ring of radius a, b thick   6 a slope: half as wide as a at the top and as r at the foot, b half high
fn gar_sd what:i64 u:i64 v:i64 a:i64 b:i64 r:i64 -> i64
  if what == 1
    ret isqrt(u * u + v * v) - a
  end
  if what == 5
    ret iabs(isqrt(u * u + v * v) - a) - b / 2
  end
  if u < 0
    u = 0 - u
  end
  if what == 2
    v = v + a / 8
    e = (u + iabs(v) - a) * 181 / 256
    p = u - a / 2
    q = v + a / 2
    ret imin(e, isqrt(p * p + q * q) - (a * 181 >> 8))
  end
  if what == 3
    ; a heart upside down, and a foot
    v = v + a / 5
    e = (u + iabs(v) - a) * 181 / 256
    p = u - a / 2
    q = v - a / 2
    e = imin(e, isqrt(p * p + q * q) - (a * 181 >> 8))
    t = v - a / 2
    if t > 0
      e = imin(e, imax(u - a / 14 - t * t / a / 3, v - a * 3 / 2))
    end
    ret e
  end
  if what == 4
    ret (u * b + iabs(v) * a - a * b) / isqrt(a * a + b * b)
  end
  if what == 6
    w = a + (r - a) * (v + b) / (b * 2)
    ret imax(u - w, iabs(v) - b)
  end
  p = u - a + r
  q = iabs(v) - b + r
  if p <= 0
    ret imax(p, q) - r
  end
  if q <= 0
    ret p - r
  end
  ret isqrt(p * p + q * q) - r
endfn

; a shape of the sign, its middle at u, v of 200 units; ab = a << 16 | b << 8 | r in those units
fn gar_shape what:i64 u:i64 v:i64 ab:i64
  s = static GAR
  fb = static FB
  W = gget(G_W)
  z = s.u64[10]
  cx = s.u64[4] * 16 + (u + s.u64[11]) * z * 16 / 200
  cy = s.u64[5] * 16 + (v + s.u64[12]) * z * 16 / 200
  a = (ab >> 16) * z * 16 / 200
  b = ((ab >> 8) & 255) * z * 16 / 200
  r = (ab & 255) * z * 16 / 200
  rr = a
  if what == 0
    rr = isqrt(a * a + b * b)
  end
  if what == 2
    rr = a * 3 / 2
  end
  if what == 3
    rr = a * 3 / 2
  end
  if what == 4
    rr = imax(a, b)
  end
  if what == 6
    rr = isqrt(imax(a, r) * imax(a, r) + b * b)
  end
  if what == 5
    rr = a + b
  end
  rr = rr / 16 + 2
  x0 = imax(cx / 16 - rr, imax(s.u64[0], 0))
  x1 = imin(cx / 16 + rr, imin(s.u64[0] + s.u64[2], W))
  y0 = imax(cy / 16 - rr, imax(s.u64[1], 0))
  y1 = imin(cy / 16 + rr, imin(s.u64[1] + s.u64[3], gget(G_H)))
  co = s.u64[6]
  si = s.u64[7]
  col = s.u64[8]
  k = s.u64[9]
  for py y0 y1
    dx = x0 * 16 + 8 - cx
    dy = py * 16 + 8 - cy
    p = dx * co + dy * si
    q = dy * co - dx * si
    o = py * W
    px = x0
    while px < x1
      e = gar_sd(what, p / 4096, q / 4096, a, b, r)
      ; far from the edge, inside or out, the next pixels are like this one: as many as three quarters of the way to the edge
      n = 1
      if e > 24
        n = e * 3 / 64
      end
      if e < 0 - 24
        n = (0 - e) * 3 / 64
      end
      n = clamp(n, 1, x1 - px)
      if e < 8
        cv = imin(8 - e, 16) * k / 16
        if cv == 256
          for i 0 n
            fb.u32[o + px + i] = col
          end
        else
          for i 0 n
            fb.u32[o + px + i] = gar_mx(fb.u32[o + px + i], col, cv)
          end
        end
      end
      px += n
      p += co * 16 * n
      q -= si * 16 * n
    end
  end
endfn

; the pen: colour and strength. While the shadow is laid (GAR 27) every shape has the shadow's own
fn gar_ink col:i64 k:i64
  s = static GAR
  if s.u64[27] != 0
    ret
  end
  s.u64[8] = col
  s.u64[9] = k
endfn
; turned by d degrees, -20 to 20
fn gar_turn d:i64
  s = static GAR
  s.u64[6] = 4096 - d * d * 5 / 8
  s.u64[7] = d * 143 / 2
endfn
; 1 while the shadow is laid: what lies on a card throws none
fn gar_sh -> i64
  s = static GAR
  ret s.u64[27]
endfn

; a playing card, its middle at u, v, turned by d, with a sign: 2 a heart, 3 a spade, 4 a diamond
fn gar_play u:i64 v:i64 d:i64 what:i64 col:i64
  gar_turn(d)
  gar_ink(0xfffaf8, 256)
  gar_shape(0, u, v, (47 << 16) | (66 << 8) | 10)
  if gar_sh() == 0
    gar_ink(col, 256)
    ab = 23 << 16
    if what == 4
      ab = (24 << 16) | (32 << 8)
    end
    gar_shape(what, u - 5, v, ab)
  end
  gar_turn(0)
endfn

; a mahjong tile with three marks
fn gar_tile u:i64 d:i64 first:i64
  gar_turn(d)
  gar_ink(0x2b9468, 256)
  gar_shape(0, u + 1, 8, (42 << 16) | (62 << 8) | 10)
  gar_ink(0xfffaf8, 256)
  gar_shape(0, u, 0, (42 << 16) | (62 << 8) | 10)
  if gar_sh() == 0
    gar_ink(0xe23c50, 256)
    gar_shape(1, u + first, 0 - 34, 12 << 16)
    gar_ink(0x2b9468, 256)
    gar_shape(5, u + first / 4, 2, (10 << 16) | (8 << 8))
    gar_ink(0x2d74d0, 256)
    gar_shape(5, u - first / 2, 36, (10 << 16) | (8 << 8))
  end
  gar_turn(0)
endfn

fn gar_sign g:i64
  if g == 0
    gar_play(0 - 44, 5, 0 - 14, 3, 0x3a2530)
    gar_play(44, 0 - 5, 11, 2, 0xe23c50)
  end
  if g == 1
    for i 0 4
      gar_play(i * 27 - 42, 4 - (i - 1) * (2 - i) * 3, i * 9 - 14, 3, 0x2b2350)
    end
  end
  if g == 2
    gar_play(0 - 40, 7, 0 - 9, 3, 0x3a2530)
    gar_play(38, 0 - 4, 8, 4, 0xe23c50)
  end
  if g == 3
    gar_ink(0xfffaf8, 256)
    gar_shape(2, 0, 2, 74 << 16)
  end
  if g == 4
    gar_ink(0xfffaf8, 256)
    for i 0 3
      gar_shape(0, i * 38 - 38, 0 - 72, (12 << 16) | (16 << 8) | 2)
    end
    gar_shape(0, 0, 0 - 50, (50 << 16) | (13 << 8) | 2)
    gar_shape(6, 0, 0 - 30, (50 << 16) | (9 << 8) | 33)
    gar_shape(0, 0, 12, (33 << 16) | (36 << 8) | 1)
    gar_shape(6, 0, 55, (33 << 16) | (10 << 8) | 56)
    gar_shape(0, 0, 74, (56 << 16) | (11 << 8) | 3)
  end
  if g == 5
    gar_ink(0x22304e, 256)
    for i 0 4
      gar_turn45(i)
      gar_shape(0, 0, 0, (80 << 16) | (8 << 8) | 7)
    end
    gar_turn(0)
    gar_shape(1, 0, 0, 52 << 16)
    if gar_sh() == 0
      gar_ink(0xe8eefa, 256)
      gar_shape(1, 0 - 18, 0 - 20, 11 << 16)
    end
  end
  if g == 6
    gar_tile(0 - 42, 0 - 8, 0 - 12)
    gar_tile(42, 8, 12)
  end
  if g == 7
    if gar_sh() == 0
      ; its light
      for i 0 5
        gar_ink(0xffb347, 26)
        gar_shape(1, 0, 6, (62 + i * 9) << 16)
      end
    end
    gar_ink(0xf3e6d8, 256)
    gar_shape(5, 0, 0 - 70, (20 << 16) | (7 << 8))
    gar_shape(6, 0, 0 - 50, (20 << 16) | (9 << 8) | 42)
    gar_shape(0, 0, 66, (46 << 16) | (9 << 8) | 4)
    gar_ink(0xffc65c, 256)
    gar_shape(0, 0, 8, (37 << 16) | (50 << 8) | 8)
    if gar_sh() == 0
      gar_ink(0xfff3cf, 256)
      gar_shape(4, 0, 12, (16 << 16) | (32 << 8))
      gar_ink(0x7a4a2c, 256)
      gar_shape(0, 0 - 37, 8, (3 << 16) | (50 << 8) | 2)
      gar_shape(0, 37, 8, (3 << 16) | (50 << 8) | 2)
    end
  end
endfn

; turned by an eighth of a whole turn, i times
fn gar_turn45 i:i64
  s = static GAR
  s.u64[6] = 4096
  s.u64[7] = 0
  if i == 1
    s.u64[6] = 2896
    s.u64[7] = 2896
  end
  if i == 2
    s.u64[6] = 0
    s.u64[7] = 4096
  end
  if i == 3
    s.u64[6] = 0 - 2896
    s.u64[7] = 2896
  end
endfn

fn art g:i64 x:i64 y:i64 wh:i64 how:i64
  w = wh >> 16
  h = wh & 65535
  if w < 16
    ret
  end
  if h < 16
    ret
  end
  k = (how >> 8) & 7
  rad = imin(how & 255, imin(w, h) / 2)
  ; where the sign stands, and how large it is
  cx = x + w / 2
  cy = y + h * 42 / 100
  z = imin(w * 60 / 100, h * 62 / 100)
  if k == 1
    cx = x + w * 72 / 100
    cy = y + h * 44 / 100
    z = h * 62 / 100
  end
  if k == 5
    cy = y + h / 2
    z = h * 84 / 100
  end
  if k == 2
    cx = x + w * 74 / 100
    cy = y + h * 46 / 100
    z = h * 56 / 100
  end
  if gq_on() != 0
    ; the graphics card draws it from what it has: a plain run of the two colours, and the game's icon
    c = gar_col(g, 2)
    if k == 2
      grad(x, y, w, h, (rad << 16) | 256, (gar_mx(c, gar_col(g, 1), 150) << 24) | 0x0e080c)
    else
      grad(x, y, w, h, (rad << 16) | 256, (gar_col(g, 1) << 24) | gar_col(g, 0))
    end
    if g < 8
      if k != 3
        icon(100 + g + g / 7, cx - z / 2, cy - z / 2, z, PU_ROSE)
      end
    end
    ret
  end
  if rp_on() != 0
    k = rp_new(OP_ART, x, y, x + w, y + h)
    rp_arg(k, 0, g)
    rp_arg(k, 1, x)
    rp_arg(k, 2, y)
    rp_arg(k, 3, wh)
    rp_arg(k, 4, how)
    rp_seal(k, 5)
    ret
  end
  s = static GAR
  s.u64[0] = x
  s.u64[1] = y
  s.u64[2] = w
  s.u64[3] = h
  gar_card(g, k, rad)
  if g > 7
    ret
  end
  if k == 3
    ret
  end
  s.u64[4] = cx
  s.u64[5] = cy
  s.u64[10] = z
  gar_turn(0)
  ; the shadow first, a little lower and to the right
  s.u64[8] = gar_mx(gar_col(g, 2), 0x000000, 60)
  s.u64[9] = 88
  s.u64[11] = 5
  s.u64[12] = 7
  s.u64[27] = 1
  gar_sign(g)
  s.u64[27] = 0
  s.u64[11] = 0
  s.u64[12] = 0
  gar_sign(g)
endfn
