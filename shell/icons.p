; icons.p: one line-icon family for the whole desktop, drawn from strokes so it is sharp at any size.
; Compact P-Type (lowered by `p op`).
; ---------------------------------------------------------------- one line-icon family, drawn from strokes
static ICI 64
; a stroke between two points (x << 16 | y, in 1/16 px) of width w and colour col: wc = w << 32 | col
fn ic_seg p:i64 q:i64 wc:i64
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  ax = p >> 16
  ay = p & 0xffff
  bx = q >> 16
  by = q & 0xffff
  w = wc >> 32
  col = wc & 0xffffff
  hw = w / 2
  lx = ax
  hx = bx
  if bx < ax
    lx = bx
    hx = ax
  end
  ly = ay
  hy = by
  if by < ay
    ly = by
    hy = ay
  end
  x0 = clamp((lx - hw) / 16 - 1, 0, W)
  x1 = clamp((hx + hw) / 16 + 2, 0, W)
  y0 = clamp((ly - hw) / 16 - 1, 0, H)
  y1 = clamp((hy + hw) / 16 + 2, 0, H)
  if gq_on() != 0
    if x1 > x0
      if y1 > y0
        gq_stroke(p, q, wc, (x0 << 48) | (y0 << 32) | ((x1 - x0) << 16) | (y1 - y0))
      end
    end
    ret
  end
  dx = bx - ax
  dy = by - ay
  l2 = dx * dx + dy * dy + 1
  for py y0 y1
    ry = py * 16 + 8 - ay
    row = py * W
    for px x0 x1
      rx = px * 16 + 8 - ax
      t = clamp((rx * dx + ry * dy) * 256 / l2, 0, 256)
      ex = rx - dx * t / 256
      ey = ry - dy * t / 256
      cv = clamp((hw + 8 - isqrt(ex * ex + ey * ey)) * 16, 0, 256)
      if cv > 0
        fb.u32[row + px] = mix(fb.u32[row + px], col, cv)
      end
    end
  end
endfn
; icon grid: 24 units across, at x, y, s pixels
fn ic_at x:i64 y:i64 s:i64 col:i64
  v = static ICI
  v.u64[0] = x * 16
  v.u64[1] = y * 16
  v.u64[2] = s
  v.u64[3] = col
endfn
fn ic_p u:i64 v:i64 -> i64
  g = static ICI
  s = g.u64[2]
  ret ((g.u64[0] + u * s * 2 / 3) << 16) | (g.u64[1] + v * s * 2 / 3)
endfn
fn ic_w wu:i64 -> i64
  g = static ICI
  s = g.u64[2]
  ret ((wu * s / 15) << 32) | g.u64[3]
endfn
fn ic_l u:i64 v:i64 p:i64 q:i64
  ic_seg(ic_p(u, v), ic_p(p, q), ic_w(18))
endfn
fn ic_dot u:i64 v:i64 d:i64
  ic_seg(ic_p(u, v), ic_p(u, v), ic_w(d * 10))
endfn
fn ic_ring u:i64 v:i64 r:i64
  g = static ICI
  s = g.u64[2]
  lx = u * 1024 + r * 1024
  ly = v * 1024
  for k 1 25
    a = k * 1024 / 24
    nx = u * 1024 + r * fx_sin(a + 256) / 4
    ny = v * 1024 + r * fx_sin(a) / 4
    p = ((g.u64[0] + lx * s / 1536) << 16) | (g.u64[1] + ly * s / 1536)
    q = ((g.u64[0] + nx * s / 1536) << 16) | (g.u64[1] + ny * s / 1536)
    ic_seg(p, q, ic_w(18))
    lx = nx
    ly = ny
  end
endfn
fn ic_box u:i64 v:i64 p:i64 q:i64
  ic_l(u, v, p, v)
  ic_l(p, v, p, q)
  ic_l(p, q, u, q)
  ic_l(u, q, u, v)
endfn
; 1 files 2 browser 3 terminal 4 settings 5 editor 6 VEGA 7 calculator 8 images 9 task manager
; 10 wifi 11 sound 12 brightness 13 bluetooth 14 moon 15 bell off 16 plane 17 focus 18 power 19 search 20 battery 21 lock
fn ic_glyph a:i64
  if a == 1
    ic_l(3, 6, 9, 6)
    ic_l(9, 6, 11, 8)
    ic_l(11, 8, 21, 8)
    ic_l(21, 8, 21, 19)
    ic_l(21, 19, 3, 19)
    ic_l(3, 19, 3, 6)
    ic_l(3, 11, 21, 11)
  end
  if a == 2
    ic_ring(12, 12, 9)
    ic_l(16, 8, 13, 13)
    ic_l(13, 13, 8, 16)
    ic_l(8, 16, 11, 11)
    ic_l(11, 11, 16, 8)
  end
  if a == 3
    ic_l(4, 7, 10, 12)
    ic_l(10, 12, 4, 17)
    ic_l(12, 18, 20, 18)
  end
  if a == 4
    ic_ring(12, 12, 6)
    ic_ring(12, 12, 2)
    ic_l(12, 3, 12, 6)
    ic_l(12, 18, 12, 21)
    ic_l(3, 12, 6, 12)
    ic_l(18, 12, 21, 12)
    ic_l(6, 6, 8, 8)
    ic_l(16, 16, 18, 18)
    ic_l(18, 6, 16, 8)
    ic_l(8, 16, 6, 18)
  end
  if a == 5
    ic_l(5, 3, 15, 3)
    ic_l(15, 3, 19, 7)
    ic_l(19, 7, 19, 21)
    ic_l(19, 21, 5, 21)
    ic_l(5, 21, 5, 3)
    ic_l(8, 9, 14, 9)
    ic_l(8, 13, 16, 13)
    ic_l(8, 17, 13, 17)
  end
  if a == 6
    ic_l(12, 3, 14, 10)
    ic_l(14, 10, 21, 12)
    ic_l(21, 12, 14, 14)
    ic_l(14, 14, 12, 21)
    ic_l(12, 21, 10, 14)
    ic_l(10, 14, 3, 12)
    ic_l(3, 12, 10, 10)
    ic_l(10, 10, 12, 3)
  end
  if a == 7
    ic_box(5, 3, 19, 21)
    ic_l(8, 7, 16, 7)
    for r 0 3
      for c 0 3
        ic_dot(8 + c * 4, 12 + r * 3, 2)
      end
    end
  end
  if a == 8
    ic_box(3, 5, 21, 19)
    ic_ring(8, 9, 1)
    ic_l(4, 18, 10, 12)
    ic_l(10, 12, 14, 16)
    ic_l(14, 16, 17, 13)
    ic_l(17, 13, 21, 17)
  end
  if a == 9
    ic_l(3, 13, 7, 13)
    ic_l(7, 13, 10, 5)
    ic_l(10, 5, 14, 19)
    ic_l(14, 19, 17, 11)
    ic_l(17, 11, 21, 11)
  end
  if a == 10
    ic_dot(12, 18, 3)
    ic_l(8, 14, 12, 12)
    ic_l(12, 12, 16, 14)
    ic_l(5, 11, 9, 8)
    ic_l(9, 8, 12, 7)
    ic_l(12, 7, 15, 8)
    ic_l(15, 8, 19, 11)
  end
  if a == 11
    ic_l(4, 9, 8, 9)
    ic_l(8, 9, 13, 5)
    ic_l(13, 5, 13, 19)
    ic_l(13, 19, 8, 15)
    ic_l(8, 15, 4, 15)
    ic_l(4, 15, 4, 9)
    ic_l(16, 9, 18, 12)
    ic_l(18, 12, 16, 15)
  end
  if a == 12
    ic_ring(12, 12, 4)
    ic_l(12, 3, 12, 5)
    ic_l(12, 19, 12, 21)
    ic_l(3, 12, 5, 12)
    ic_l(19, 12, 21, 12)
    ic_l(6, 6, 7, 7)
    ic_l(17, 17, 18, 18)
    ic_l(18, 6, 17, 7)
    ic_l(7, 17, 6, 18)
  end
  if a == 13
    ic_l(7, 7, 17, 17)
    ic_l(17, 17, 12, 21)
    ic_l(12, 21, 12, 3)
    ic_l(12, 3, 17, 7)
    ic_l(17, 7, 7, 17)
  end
  if a == 14
    ic_l(10, 4, 8, 11)
    ic_l(8, 11, 13, 16)
    ic_l(13, 16, 20, 14)
    ic_l(20, 14, 17, 19)
    ic_l(17, 19, 11, 21)
    ic_l(11, 21, 5, 17)
    ic_l(5, 17, 4, 11)
    ic_l(4, 11, 6, 7)
    ic_l(6, 7, 10, 4)
  end
  if a == 15
    ic_l(7, 16, 7, 10)
    ic_l(7, 10, 12, 5)
    ic_l(12, 5, 17, 10)
    ic_l(17, 10, 17, 16)
    ic_l(5, 16, 19, 16)
    ic_l(11, 20, 13, 20)
  end
  if a == 16
    ic_l(12, 3, 12, 20)
    ic_l(12, 10, 3, 14)
    ic_l(12, 10, 21, 14)
    ic_l(12, 17, 8, 21)
    ic_l(12, 17, 16, 21)
  end
  if a == 17
    ic_ring(12, 12, 8)
    ic_ring(12, 12, 4)
    ic_dot(12, 12, 3)
  end
  if a == 18
    ic_l(12, 3, 12, 12)
    ic_l(8, 5, 5, 9)
    ic_l(5, 9, 5, 15)
    ic_l(5, 15, 9, 20)
    ic_l(9, 20, 15, 20)
    ic_l(15, 20, 19, 15)
    ic_l(19, 15, 19, 9)
    ic_l(19, 9, 16, 5)
  end
  if a == 19
    ic_ring(10, 10, 6)
    ic_l(15, 15, 20, 20)
  end
  if a == 20
    ic_box(3, 8, 19, 16)
    ic_l(21, 11, 21, 13)
    ic_l(6, 11, 6, 13)
    ic_l(9, 11, 9, 13)
    ic_l(12, 11, 12, 13)
  end
  ; 21 lock 22 apps 23 account 24 clock 25 information 26 accessibility 27 display 28 personalisation
  if a == 21
    ic_box(5, 11, 19, 20)
    ic_l(8, 11, 8, 7)
    ic_l(8, 7, 10, 4)
    ic_l(10, 4, 14, 4)
    ic_l(14, 4, 16, 7)
    ic_l(16, 7, 16, 11)
  end
  if a == 22
    ic_box(4, 4, 10, 10)
    ic_box(14, 4, 20, 10)
    ic_box(4, 14, 10, 20)
    ic_box(14, 14, 20, 20)
  end
  if a == 23
    ic_ring(12, 8, 4)
    ic_l(4, 20, 6, 16)
    ic_l(6, 16, 9, 15)
    ic_l(9, 15, 15, 15)
    ic_l(15, 15, 18, 16)
    ic_l(18, 16, 20, 20)
  end
  if a == 24
    ic_ring(12, 12, 9)
    ic_l(12, 7, 12, 12)
    ic_l(12, 12, 16, 14)
  end
  if a == 25
    ic_ring(12, 12, 9)
    ic_l(12, 11, 12, 16)
    ic_dot(12, 8, 2)
  end
  if a == 26
    ic_dot(12, 4, 3)
    ic_l(4, 8, 12, 10)
    ic_l(12, 10, 20, 8)
    ic_l(12, 10, 12, 14)
    ic_l(12, 14, 8, 20)
    ic_l(12, 14, 16, 20)
  end
  if a == 27
    ic_box(3, 4, 21, 16)
    ic_l(12, 16, 12, 20)
    ic_l(8, 20, 16, 20)
  end
  if a == 28
    ic_l(4, 20, 9, 19)
    ic_l(9, 19, 20, 8)
    ic_l(20, 8, 16, 4)
    ic_l(16, 4, 5, 15)
    ic_l(5, 15, 4, 20)
    ic_l(13, 7, 17, 11)
  end
  ; 29 copy 30 paste 31 delete 32 getting started
  if a == 29
    ic_box(4, 8, 15, 21)
    ic_l(9, 8, 9, 3)
    ic_l(9, 3, 20, 3)
    ic_l(20, 3, 20, 16)
    ic_l(20, 16, 15, 16)
  end
  if a == 30
    ic_box(5, 5, 19, 21)
    ic_box(9, 3, 15, 7)
  end
  if a == 31
    ic_l(4, 6, 20, 6)
    ic_l(9, 6, 9, 3)
    ic_l(9, 3, 15, 3)
    ic_l(15, 3, 15, 6)
    ic_l(6, 6, 7, 21)
    ic_l(7, 21, 17, 21)
    ic_l(17, 21, 18, 6)
    ic_l(10, 10, 10, 17)
    ic_l(14, 10, 14, 17)
  end
  if a == 32
    ic_l(6, 3, 6, 21)
    ic_l(6, 4, 18, 4)
    ic_l(18, 4, 15, 9)
    ic_l(15, 9, 18, 14)
    ic_l(18, 14, 6, 14)
  end
  ; 33 home 34 downloads
  if a == 33
    ic_l(3, 12, 12, 4)
    ic_l(12, 4, 21, 12)
    ic_l(6, 10, 6, 20)
    ic_l(6, 20, 18, 20)
    ic_l(18, 20, 18, 10)
    ic_l(12, 20, 12, 15)
  end
  if a == 34
    ic_l(12, 3, 12, 15)
    ic_l(7, 10, 12, 15)
    ic_l(12, 15, 17, 10)
    ic_l(4, 20, 20, 20)
  end
  if a >= 40
    ic_glyph2(a)
  end
endfn
; 40 pin 41 pause 42 go on 43 Hive 44 system resources 45 Jepa and kernel 46 devices 47 personalise 48 quick settings 49 memory 50 drive 51 restart 52 tick 53 arrow
; 54 close 55 save 56 undo 57 copy 58 make small 59 make large 75 paste 76 a panel beside the desktop 78 take care 90 cut 91 zip
fn ic_glyph2 a:i64
  if a == 78
    ic_l(12, 4, 3, 20)
    ic_l(12, 4, 21, 20)
    ic_l(3, 20, 21, 20)
    ic_l(12, 10, 12, 14)
    ic_l(12, 17, 12, 17)
  end
  if a == 54
    ic_l(6, 6, 18, 18)
    ic_l(18, 6, 6, 18)
  end
  if a == 55
    ic_l(12, 4, 12, 14)
    ic_l(8, 10, 12, 14)
    ic_l(16, 10, 12, 14)
    ic_l(4, 15, 4, 20)
    ic_l(4, 20, 20, 20)
    ic_l(20, 20, 20, 15)
  end
  if a == 56
    ic_l(9, 5, 4, 10)
    ic_l(4, 10, 9, 15)
    ic_l(4, 10, 15, 10)
    ic_l(15, 10, 19, 13)
    ic_l(19, 13, 19, 16)
    ic_l(19, 16, 16, 19)
  end
  if a == 57
    ic_box(8, 8, 20, 20)
    ic_l(4, 16, 4, 4)
    ic_l(4, 4, 16, 4)
  end
  if a == 58
    ic_l(5, 12, 19, 12)
  end
  if a == 59
    ic_box(5, 5, 19, 19)
  end
  if a == 75
    ic_box(5, 5, 19, 21)
    ic_l(9, 3, 15, 3)
    ic_l(9, 12, 15, 12)
    ic_l(9, 16, 15, 16)
  end
  if a == 76
    ic_box(3, 5, 21, 19)
    ic_l(14, 5, 14, 19)
  end
  if a == 52
    ic_l(5, 13, 10, 18)
    ic_l(10, 18, 19, 7)
  end
  if a == 53
    ic_l(4, 12, 20, 12)
    ic_l(13, 5, 20, 12)
    ic_l(13, 19, 20, 12)
  end
  if a == 40
    ic_l(8, 4, 16, 4)
    ic_l(9, 4, 9, 11)
    ic_l(15, 4, 15, 11)
    ic_l(9, 11, 6, 14)
    ic_l(15, 11, 18, 14)
    ic_l(6, 14, 18, 14)
    ic_l(12, 14, 12, 20)
  end
  if a == 41
    ic_l(9, 5, 9, 19)
    ic_l(15, 5, 15, 19)
  end
  if a == 42
    ic_l(8, 5, 18, 12)
    ic_l(18, 12, 8, 19)
    ic_l(8, 19, 8, 5)
  end
  if a == 43
    ic_box(5, 8, 19, 19)
    ic_l(12, 4, 12, 8)
    ic_dot(12, 4, 2)
    ic_dot(9, 13, 2)
    ic_dot(15, 13, 2)
    ic_l(2, 12, 2, 15)
    ic_l(22, 12, 22, 15)
  end
  if a == 44
    ic_l(3, 13, 7, 13)
    ic_l(7, 13, 10, 5)
    ic_l(10, 5, 14, 19)
    ic_l(14, 19, 17, 13)
    ic_l(17, 13, 21, 13)
  end
  if a == 45
    ic_box(7, 7, 17, 17)
    ic_dot(12, 12, 3)
    ic_l(10, 3, 10, 7)
    ic_l(14, 3, 14, 7)
    ic_l(10, 17, 10, 21)
    ic_l(14, 17, 14, 21)
    ic_l(3, 10, 7, 10)
    ic_l(3, 14, 7, 14)
    ic_l(17, 10, 21, 10)
    ic_l(17, 14, 21, 14)
  end
  if a == 46
    ic_box(3, 5, 16, 14)
    ic_l(6, 18, 12, 18)
    ic_box(15, 9, 21, 20)
  end
  if a == 47
    ic_ring(12, 12, 9)
    ic_dot(8, 10, 2)
    ic_dot(12, 7, 2)
    ic_dot(16, 10, 2)
    ic_l(12, 21, 14, 16)
    ic_l(14, 16, 20, 15)
  end
  if a == 48
    ic_l(4, 7, 20, 7)
    ic_l(4, 17, 20, 17)
    ic_ring(9, 7, 2)
    ic_ring(15, 17, 2)
  end
  if a == 49
    ic_box(3, 7, 21, 16)
    ic_l(7, 10, 7, 13)
    ic_l(12, 10, 12, 13)
    ic_l(17, 10, 17, 13)
    ic_l(6, 16, 6, 19)
    ic_l(12, 16, 12, 19)
    ic_l(18, 16, 18, 19)
  end
  if a == 50
    ic_box(3, 6, 21, 18)
    ic_l(3, 13, 21, 13)
    ic_dot(17, 15, 2)
  end
  if a == 91
    ; a box with a zip down its middle
    ic_box(4, 5, 20, 20)
    ic_l(12, 5, 12, 7)
    ic_l(12, 10, 12, 12)
    ic_box(10, 14, 14, 17)
  end
  if a == 90
    ; scissors
    ic_ring(7, 18, 2)
    ic_ring(17, 18, 2)
    ic_l(8, 16, 17, 4)
    ic_l(16, 16, 7, 4)
  end
  if a == 51
    ic_ring(12, 12, 8)
    ic_l(20, 4, 20, 9)
    ic_l(20, 9, 15, 9)
  end
endfn
fn ic a:i64 x:i64 y:i64 s:i64 col:i64
  ic_at(x, y, s, col)
  ic_glyph(a)
endfn

; ---------------------------------------------------------------- filled icons in their own colours, for app tiles, titles and lists
; Grid: 96 units across. Built only from ic_seg and flat, so the processor and the graphics card draw the same shape.
fn fi_p u:i64 v:i64 -> i64
  g = static ICI
  s = g.u64[2]
  ret ((g.u64[0] + u * s / 6) << 16) | (g.u64[1] + v * s / 6)
endfn
; the pen: width in grid units, colour
fn fi_pen w:i64 col:i64
  g = static ICI
  g.u64[3] = col
  g.u64[4] = w * g.u64[2] / 6
endfn
fn fi_l u:i64 v:i64 p:i64 q:i64
  g = static ICI
  ic_seg(fi_p(u, v), fi_p(p, q), (g.u64[4] << 32) | g.u64[3])
endfn
fn fi_dot u:i64 v:i64
  fi_l(u, v, u, v)
endfn
; a filled box with rounded corners, on whole pixels so its edges are crisp
fn fi_box u:i64 v:i64 p:i64 q:i64 r:i64
  fb = static FB
  g = static ICI
  s = g.u64[2]
  x0 = (g.u64[0] + u * s / 6 + 8) / 16
  y0 = (g.u64[1] + v * s / 6 + 8) / 16
  x1 = (g.u64[0] + p * s / 6 + 8) / 16
  y1 = (g.u64[1] + q * s / 6 + 8) / 16
  sty((r * s + 48) / 96, g.u64[3], 256)
  flat(fb, x0, y0, imax(x1 - x0, 1), imax(y1 - y0, 1))
endfn
; a filled triangle with softly rounded corners: a, b, c are u << 8 | v
fn fi_tri a:i64 b:i64 c:i64
  ax = a >> 8
  ay = a & 255
  bx = b >> 8
  by = b & 255
  cx = c >> 8
  cy = c & 255
  mx = (ax + bx + cx) / 3
  my = (ay + by + cy) / 3
  for k 0 4
    n = 4 - k
    ux = mx + (ax - mx) * n / 4
    uy = my + (ay - my) * n / 4
    vx = mx + (bx - mx) * n / 4
    vy = my + (by - my) * n / 4
    wx = mx + (cx - mx) * n / 4
    wy = my + (cy - my) * n / 4
    fi_l(ux, uy, vx, vy)
    fi_l(vx, vy, wx, wy)
    fi_l(wx, wy, ux, uy)
  end
  fi_dot(mx, my)
endfn
; part of an ellipse: r = rx << 8 | ry, a = first << 16 | last, 1024 to a turn, 0 at the right, going down
fn fi_arc u:i64 v:i64 r:i64 a:i64
  rx = r >> 8
  ry = r & 255
  a0 = a >> 16
  a1 = a & 65535
  n = imax((a1 - a0) / 43, 1)
  g = static ICI
  s = g.u64[2]
  wc = (g.u64[4] << 32) | g.u64[3]
  last = 0
  top = n + 1
  for k 0 top
    t = a0 + (a1 - a0) * k / n
    px = g.u64[0] + (u * 4096 + rx * fx_sin(t + 256)) * s / 24576
    py = g.u64[1] + (v * 4096 + ry * fx_sin(t)) * s / 24576
    now = (px << 16) | py
    if k > 0
      ic_seg(last, now, wc)
    end
    last = now
  end
endfn
; a four-pointed spark with hollow sides, r units from its middle to a point
fn fi_spark u:i64 v:i64 r:i64 col:i64
  g = static ICI
  s = g.u64[2]
  cx = g.u64[0] + u * s / 6
  cy = g.u64[1] + v * s / 6
  for k 0 7
    ; half width and reach of each layer, in 1/100 of r: the curve x^0.62 + y^0.62 = 1
    h = 3
    e = 86
    if k == 1
      h = 6
      e = 71
    end
    if k == 2
      h = 10
      e = 60
    end
    if k == 3
      h = 15
      e = 48
    end
    if k == 4
      h = 20
      e = 38
    end
    if k == 5
      h = 26
      e = 28
    end
    if k == 6
      h = 32
      e = 18
    end
    wc = ((r * h * s / 300) << 32) | col
    d = r * e * s / 600
    ic_seg(((cx - d) << 16) | cy, ((cx + d) << 16) | cy, wc)
    ic_seg((cx << 16) | (cy - d), (cx << 16) | (cy + d), wc)
  end
endfn
; 1 to 9 as in ic; 18 21 27 31 32 33 34 44 45 46 47 48 50 51 as in ic;
; 60 store 61 media 62 notes 63 calendar 64 music 65 weather 66 disk 67 mixer 68 mail 70 document 71 text file 72 laptop 73 Hive 74 the lines of the Notes tile
; 100 Solitaire 101 Spider 102 FreeCell 103 Hearts 104 Chess 105 Minesweeper 106 Mahjong 107 Games (icf_games)
; draws g in its own colours and returns 1, or returns 0 when it only exists as a line icon. pale = the colour behind it
fn icf a:i64 x:i64 y:i64 s:i64 pale:i64 -> i64
  ic_at(x, y, s, 0)
  if a >= 100
    ret icf_games(a, pale)
  end
  if a >= 60
    ret icf_more(a, pale)
  end
  if a >= 44
    ret icf_sys(a, pale)
  end
  if a >= 10
    ret icf_place(a, pale)
  end
  if a == 1
    fi_pen(1, 0xd98b45)
    fi_box(8, 17, 44, 40, 6)
    fi_box(8, 25, 88, 50, 7)
    fi_pen(1, 0xf8c593)
    fi_box(8, 32, 88, 60, 7)
    fi_pen(1, 0xf2b07a)
    fi_box(8, 34, 88, 80, 7)
  end
  if a == 2
    fi_pen(5, 0x2f6fd0)
    fi_arc(48, 48, (36 << 8) | 36, 1024)
    fi_arc(48, 48, (16 << 8) | 36, 1024)
    fi_l(12, 48, 84, 48)
    fi_l(48, 12, 48, 84)
    fi_l(19, 30, 77, 30)
    fi_l(19, 66, 77, 66)
  end
  if a == 3
    fi_pen(8, 0x3a9268)
    fi_l(20, 26, 42, 46)
    fi_l(42, 46, 20, 66)
    fi_l(50, 70, 80, 70)
  end
  if a == 4
    fi_pen(15, 0x5a6677)
    for k 0 8
      c = fx_sin(k * 128 + 256)
      d = fx_sin(k * 128)
      fi_l(48 + 27 * c / 4096, 48 + 27 * d / 4096, 48 + 33 * c / 4096, 48 + 33 * d / 4096)
    end
    fi_pen(17, 0x5a6677)
    fi_arc(48, 48, (22 << 8) | 22, 1024)
  end
  if a == 5
    fi_pen(5, 0xe3a75c)
    fi_l(12, 26, 54, 26)
    fi_l(12, 42, 44, 42)
    fi_l(12, 58, 34, 58)
    fi_l(12, 74, 26, 74)
    fi_pen(16, 0xdb8c36)
    fi_l(72, 28, 48, 60)
    fi_pen(16, 0xc27426)
    fi_l(78, 20, 80, 18)
    fi_pen(9, 0xf1c78f)
    fi_l(45, 65, 40, 72)
    fi_pen(6, 0x7d4a17)
    fi_dot(37, 76)
  end
  if a == 6
    fi_spark(43, 53, 39, 0x8752b8)
    fi_spark(78, 20, 14, 0x9a68c6)
  end
  if a == 7
    fi_pen(1, 0x4b877d)
    fi_box(20, 8, 76, 88, 9)
    fi_pen(1, pale)
    fi_box(28, 16, 68, 34, 4)
    for r 0 3
      for c 0 3
        fi_box(28 + c * 15, 42 + r * 14, 38 + c * 15, 51 + r * 14, 3)
      end
    end
  end
  if a == 8
    fi_pen(1, 0xc9555c)
    fi_box(8, 14, 88, 82, 8)
    fi_pen(1, pale)
    fi_box(15, 21, 81, 75, 3)
    fi_pen(13, 0xc9555c)
    fi_dot(32, 36)
    fi_pen(5, 0xc9555c)
    fi_tri((19 << 8) | 73, (40 << 8) | 49, (62 << 8) | 73)
    fi_tri((44 << 8) | 73, (62 << 8) | 55, (77 << 8) | 73)
  end
  if a == 9
    fi_pen(6, 0x3a9268)
    for r 0 3
      v = 24 + r * 25
      fi_l(10, v, 17, v + 7)
      fi_l(17, v + 7, 30, v - 7)
      fi_l(44, v, 86, v)
    end
  end
  ret 1
endfn
fn icf_place a:i64 pale:i64 -> i64
  if a == 18
    fi_pen(9, 0xd0545f)
    fi_arc(48, 52, (32 << 8) | 32, (850 << 16) | 1710)
    fi_l(48, 12, 48, 44)
    ret 1
  end
  if a == 21
    fi_pen(9, 0xd98f3e)
    fi_l(32, 46, 32, 30)
    fi_arc(48, 30, (16 << 8) | 16, (512 << 16) | 1024)
    fi_l(64, 30, 64, 46)
    fi_pen(1, 0xd98f3e)
    fi_box(20, 42, 76, 86, 9)
    fi_pen(9, pale)
    fi_l(48, 60, 48, 68)
    ret 1
  end
  if a == 27
    fi_pen(1, 0x7fafe4)
    fi_box(8, 18, 88, 60, 6)
    fi_pen(1, 0x5f97d8)
    fi_box(8, 21, 88, 78, 6)
    ret 1
  end
  if a == 31
    fi_pen(1, 0xc06f7c)
    fi_box(34, 8, 62, 22, 5)
    fi_box(12, 17, 84, 28, 4)
    fi_box(20, 32, 76, 90, 8)
    fi_pen(5, pale)
    fi_l(36, 44, 36, 78)
    fi_l(48, 44, 48, 78)
    fi_l(60, 44, 60, 78)
    ret 1
  end
  if a == 32
    fi_pen(11, 0xf0a544)
    fi_l(28, 68, 18, 78)
    fi_pen(5, 0xc9424f)
    fi_tri((44 << 8) | 38, (22 << 8) | 50, (34 << 8) | 60)
    fi_tri((60 << 8) | 54, (36 << 8) | 62, (46 << 8) | 76)
    fi_pen(24, 0x8d99a8)
    fi_l(64, 32, 40, 58)
    fi_pen(18, 0xeef1f5)
    fi_l(64, 32, 40, 58)
    fi_pen(17, 0xc9424f)
    fi_l(71, 25, 76, 19)
    fi_pen(12, 0x3f73b8)
    fi_dot(57, 40)
    ret 1
  end
  if a == 33
    fi_pen(7, 0xeb9f68)
    fi_tri((48 << 8) | 12, (87 << 8) | 48, (9 << 8) | 48)
    fi_pen(1, 0xeb9f68)
    fi_box(66, 14, 76, 36, 2)
    fi_box(20, 44, 76, 86, 5)
    fi_pen(1, pale)
    fi_box(40, 60, 56, 86, 3)
    ret 1
  end
  if a == 34
    fi_pen(8, 0x45ad82)
    fi_l(48, 12, 48, 64)
    fi_l(26, 44, 48, 65)
    fi_l(48, 65, 70, 44)
    fi_l(16, 84, 80, 84)
    ret 1
  end
  ret 0
endfn
fn icf_sys a:i64 pale:i64 -> i64
  if a == 44
    fi_pen(7, 0x3a9268)
    fi_l(8, 50, 28, 50)
    fi_l(28, 50, 40, 18)
    fi_l(40, 18, 56, 80)
    fi_l(56, 80, 66, 50)
    fi_l(66, 50, 88, 50)
    ret 1
  end
  if a == 45
    fi_pen(6, 0x3a9268)
    for k 0 3
      c = 34 + k * 14
      fi_l(c, 12, c, 84)
      fi_l(12, c, 84, c)
    end
    fi_pen(1, 0x3a9268)
    fi_box(22, 22, 74, 74, 8)
    fi_pen(1, pale)
    fi_box(35, 35, 61, 61, 5)
    ret 1
  end
  if a == 46
    fi_pen(1, 0x3a78d0)
    fi_box(6, 14, 74, 62, 7)
    fi_box(26, 60, 50, 78, 2)
    fi_box(16, 74, 54, 81, 3)
    fi_pen(1, pale)
    fi_box(13, 21, 67, 55, 3)
    fi_box(54, 32, 94, 90, 9)
    fi_pen(1, 0x5f97d8)
    fi_box(59, 37, 90, 86, 7)
    fi_pen(1, pale)
    fi_box(65, 44, 84, 74, 3)
    ret 1
  end
  if a == 47
    fi_pen(72, 0xcd5a66)
    fi_dot(48, 48)
    fi_pen(17, pale)
    fi_dot(64, 66)
    fi_pen(12, 0xfbd38d)
    fi_dot(28, 46)
    fi_pen(12, 0xb9e4cc)
    fi_dot(42, 28)
    fi_pen(12, 0xbedcf7)
    fi_dot(64, 32)
    ret 1
  end
  if a == 48
    fi_pen(6, 0x8592a2)
    fi_l(12, 30, 84, 30)
    fi_l(12, 66, 84, 66)
    fi_pen(20, 0x5a6677)
    fi_dot(34, 30)
    fi_dot(62, 66)
    ret 1
  end
  if a == 50
    fi_pen(1, 0x9ca8b5)
    fi_box(18, 12, 78, 66, 7)
    fi_pen(1, 0x616e7d)
    fi_box(10, 54, 86, 84, 7)
    fi_pen(7, 0x8fe0b6)
    fi_dot(72, 69)
    ret 1
  end
  if a == 51
    fi_pen(9, 0x3a9268)
    fi_arc(48, 50, (32 << 8) | 32, (60 << 16) | 890)
    fi_pen(5, 0x3a9268)
    fi_tri((82 << 8) | 14, (82 << 8) | 40, (58 << 8) | 38)
    ret 1
  end
  ret 0
endfn
fn icf_more a:i64 pale:i64 -> i64
  if a == 60
    fi_pen(7, 0x8c6a66)
    fi_l(34, 32, 34, 24)
    fi_arc(48, 24, (14 << 8) | 14, (512 << 16) | 1024)
    fi_l(62, 24, 62, 32)
    fi_pen(1, 0xcd5760)
    fi_box(14, 30, 82, 88, 9)
    fi_pen(8, pale)
    fi_l(34, 54, 48, 66)
    fi_l(48, 66, 62, 54)
    ret 1
  end
  if a == 61
    fi_pen(6, 0xc9555c)
    fi_tri((32 << 8) | 20, (78 << 8) | 48, (32 << 8) | 76)
    ret 1
  end
  if a == 62
    fi_pen(1, 0xf0a65c)
    fi_box(12, 8, 84, 44, 12)
    fi_pen(1, 0xfde3b6)
    fi_box(12, 26, 84, 88, 10)
    fi_pen(5, 0xdca058)
    fi_l(26, 44, 70, 44)
    fi_l(26, 58, 70, 58)
    fi_l(26, 72, 56, 72)
    ret 1
  end
  if a == 75
    ; Program Check: a window with a tick in it
    fi_pen(1, 0x2f8f8a)
    fi_box(10, 14, 86, 82, 10)
    fi_pen(1, 0x1f6f6b)
    fi_box(10, 14, 86, 30, 10)
    fi_pen(9, pale)
    fi_l(32, 56, 44, 68)
    fi_l(44, 68, 66, 44)
    ret 1
  end
  if a == 74
    fi_pen(4, 0xe2ad69)
    fi_l(14, 42, 82, 42)
    fi_l(14, 60, 82, 60)
    fi_l(14, 78, 62, 78)
    ret 1
  end
  if a == 63
    fi_pen(1, 0xc04f5b)
    fi_box(12, 18, 84, 86, 9)
    fi_pen(8, 0xc04f5b)
    fi_l(30, 12, 30, 22)
    fi_l(66, 12, 66, 22)
    fi_pen(1, pale)
    fi_box(19, 36, 77, 79, 4)
    fi_pen(8, 0xc04f5b)
    for r 0 3
      for c 0 4
        fi_dot(28 + c * 13, 45 + r * 12)
      end
    end
    ret 1
  end
  if a == 64
    fi_pen(8, 0x8752b8)
    fi_l(36, 72, 36, 24)
    fi_l(76, 62, 76, 16)
    fi_pen(13, 0x8752b8)
    fi_l(38, 26, 74, 18)
    fi_pen(23, 0x8752b8)
    fi_l(26, 74, 29, 73)
    fi_l(66, 64, 69, 63)
    ret 1
  end
  if a == 65
    fi_pen(38, 0xf6bf4b)
    fi_dot(66, 34)
    fi_pen(30, 0x5a8bd8)
    fi_l(28, 64, 74, 64)
    fi_pen(40, 0x6a99e0)
    fi_dot(46, 50)
    fi_pen(26, 0x5a8bd8)
    fi_l(32, 66, 70, 66)
    ret 1
  end
  if a == 66
    fi_pen(1, 0x5a6878)
    fi_box(16, 8, 80, 88, 9)
    fi_pen(50, 0xe3e9f0)
    fi_dot(48, 40)
    fi_pen(12, 0x8c99a8)
    fi_dot(48, 40)
    fi_pen(8, 0x3f4a57)
    fi_l(66, 74, 54, 50)
    fi_pen(6, 0xe3e9f0)
    fi_dot(28, 76)
    ret 1
  end
  if a == 67
    fi_pen(5, 0x8752b8)
    fi_l(20, 12, 20, 84)
    fi_l(48, 12, 48, 84)
    fi_l(76, 12, 76, 84)
    fi_pen(18, 0x8752b8)
    fi_dot(20, 60)
    fi_dot(48, 32)
    fi_dot(76, 56)
    ret 1
  end
  if a == 68
    fi_pen(1, 0x4b8bd6)
    fi_box(8, 18, 88, 78, 6)
    fi_pen(5, pale)
    fi_l(10, 22, 48, 54)
    fi_l(48, 54, 86, 22)
    fi_l(12, 74, 36, 46)
    fi_l(84, 74, 60, 46)
    ret 1
  end
  if a == 70
    fi_page(0x8fb4e2, 0x8fb4e2, 0x5b86c4)
    ret 1
  end
  if a == 71
    fi_page(0xb9b2b5, 0xffffff, 0xd4cfd1)
    fi_pen(3, 0xb0a9ac)
    for k 0 4
      fi_l(30, 42 + k * 11, 66, 42 + k * 11)
    end
    ret 1
  end
  if a == 72
    fi_pen(1, 0x6b7887)
    fi_box(14, 18, 82, 66, 6)
    fi_pen(1, 0x93a1b0)
    fi_box(18, 22, 78, 62, 3)
    fi_pen(1, 0x55616f)
    fi_box(4, 66, 92, 78, 5)
    ret 1
  end
  if a == 77
    ; P-Type Studio: one block that leads to two
    fi_pen(7, 0x3a9268)
    fi_l(34, 48, 50, 48)
    fi_l(50, 24, 50, 72)
    fi_l(50, 24, 64, 24)
    fi_l(50, 72, 64, 72)
    fi_pen(1, 0x3a9268)
    fi_box(8, 32, 40, 64, 8)
    fi_pen(1, 0x57b88a)
    fi_box(60, 10, 88, 38, 8)
    fi_box(60, 58, 88, 86, 8)
    ret 1
  end
  if a == 73
    fi_pen(5, 0xcb5663)
    fi_arc(48, 48, (13 << 8) | 13, 1024)
    lx = 48
    ly = 12
    for k 1 7
      nx = 48 + 36 * fx_sin(k * 1024 / 6) / 4096
      ny = 48 - 36 * fx_sin(k * 1024 / 6 + 256) / 4096
      fi_pen(5, 0xcb5663)
      fi_l(lx, ly, nx, ny)
      fi_pen(14, 0xcb5663)
      fi_dot(nx, ny)
      lx = nx
      ly = ny
    end
    ret 1
  end
  if a == 80
    ; a USB stick: the metal plug with its two holes, and the body
    fi_pen(1, 0xa9b4bf)
    fi_box(32, 8, 64, 36, 4)
    fi_pen(1, 0x5d6975)
    fi_box(39, 16, 45, 24, 1)
    fi_box(51, 16, 57, 24, 1)
    fi_pen(1, 0x6b7887)
    fi_box(22, 32, 74, 90, 9)
    fi_pen(1, 0x93a1b0)
    fi_box(28, 38, 68, 84, 5)
    fi_pen(4, 0x5dbf8a)
    fi_l(42, 76, 54, 76)
    ret 1
  end
  ret 0
endfn
; a sheet with its top right corner folded: edge, sheet and fold colours
fn fi_page edge:i64 sheet:i64 fold:i64
  fi_pen(1, edge)
  fi_box(18, 6, 58, 40, 6)
  fi_box(18, 28, 78, 90, 6)
  fi_pen(3, edge)
  fi_tri((56 << 8) | 8, (76 << 8) | 29, (56 << 8) | 32)
  if edge != sheet
    fi_pen(1, sheet)
    fi_box(21, 9, 56, 40, 4)
    fi_box(21, 31, 75, 87, 4)
  end
  fi_pen(3, fold)
  fi_tri((57 << 8) | 11, (74 << 8) | 28, (57 << 8) | 28)
endfn

; ---------------------------------------------------------------- the games (pkg/solitaire ... pkg/games), 100 to 107
; a playing card with its edge: corners u0 v0 to u1 v1
fn fi_card u0:i64 v0:i64 u1:i64 v1:i64
  fi_pen(1, 0xb9848c)
  fi_box(u0, v0, u1, v1, 7)
  fi_pen(1, 0xfffdfd)
  fi_box(u0 + 3, v0 + 3, u1 - 3, v1 - 3, 5)
endfn
; a heart r units wide around u v
fn fi_heart u:i64 v:i64 r:i64 col:i64
  fi_pen(r * 5 / 9, col)
  fi_dot(u - r / 4, v - r / 5)
  fi_dot(u + r / 4, v - r / 5)
  fi_pen(r / 6, col)
  fi_tri(((u - r * 4 / 9) << 8) | v, ((u + r * 4 / 9) << 8) | v, (u << 8) | (v + r / 2))
endfn
; a spade, the same size
fn fi_spade u:i64 v:i64 r:i64 col:i64
  fi_pen(r * 5 / 9, col)
  fi_dot(u - r / 4, v + r / 8)
  fi_dot(u + r / 4, v + r / 8)
  fi_pen(r / 6, col)
  fi_tri(((u - r * 4 / 9) << 8) | (v + r / 12), ((u + r * 4 / 9) << 8) | (v + r / 12), (u << 8) | (v - r / 2))
  fi_pen(r / 5, col)
  fi_l(u, v + r / 6, u, v + r / 2)
endfn
fn icf_games a:i64 pale:i64 -> i64
  if a == 100
    fi_card(14, 12, 58, 72)
    fi_card(36, 26, 82, 88)
    fi_heart(59, 56, 30, 0xc8283c)
    ret 1
  end
  if a == 101
    fi_card(20, 8, 76, 60)
    fi_card(20, 20, 76, 72)
    fi_card(20, 32, 76, 88)
    fi_spade(48, 60, 30, 0x3a2a30)
    ret 1
  end
  if a == 102
    fi_pen(1, 0xc79aa0)
    fi_box(10, 12, 42, 56, 6)
    fi_pen(1, pale)
    fi_box(14, 16, 38, 52, 4)
    fi_card(34, 26, 84, 88)
    fi_pen(4, 0xc8283c)
    fi_tri((59 << 8) | 42, (72 << 8) | 57, (46 << 8) | 57)
    fi_tri((59 << 8) | 72, (72 << 8) | 57, (46 << 8) | 57)
    ret 1
  end
  if a == 103
    fi_heart(48, 44, 76, 0xc8283c)
    ret 1
  end
  if a == 104
    fi_pen(1, 0x5d4a52)
    fi_box(24, 12, 36, 28, 2)
    fi_box(42, 12, 54, 28, 2)
    fi_box(60, 12, 72, 28, 2)
    fi_box(24, 22, 72, 38, 3)
    fi_box(32, 34, 64, 72, 2)
    fi_pen(1, 0x3f3138)
    fi_box(20, 70, 76, 86, 6)
    ret 1
  end
  if a == 105
    fi_pen(7, 0x4a3a42)
    fi_l(48, 10, 48, 88)
    fi_l(9, 49, 87, 49)
    fi_l(21, 22, 75, 76)
    fi_l(75, 22, 21, 76)
    fi_pen(52, 0x4a3a42)
    fi_dot(48, 49)
    fi_pen(12, 0xe9d8dc)
    fi_dot(38, 39)
    ret 1
  end
  if a == 106
    fi_pen(1, 0xb9966a)
    fi_box(26, 14, 80, 90, 8)
    fi_pen(1, 0xa88a64)
    fi_box(18, 8, 72, 82, 8)
    fi_pen(1, 0xfff8ea)
    fi_box(21, 11, 69, 79, 6)
    fi_pen(18, 0xc8283c)
    fi_dot(45, 32)
    fi_pen(7, 0x2f8a58)
    fi_l(34, 54, 56, 54)
    fi_l(34, 66, 56, 66)
    ret 1
  end
  if a == 107
    fi_pen(1, 0xcd5760)
    fi_box(8, 28, 88, 72, 22)
    fi_pen(7, pale)
    fi_l(22, 50, 42, 50)
    fi_l(32, 40, 32, 60)
    fi_pen(10, pale)
    fi_dot(62, 56)
    fi_dot(74, 44)
    ret 1
  end
  ret 0
endfn
