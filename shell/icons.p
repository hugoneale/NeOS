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
; 40 pin 41 pause 42 go on 43 Hive 44 system resources 45 Jepa and kernel 46 devices 47 personalise 48 quick settings 49 memory 50 drive 51 restart
fn ic_glyph2 a:i64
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
