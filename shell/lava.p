; lava.p: the background of the Lava plasma theme, a slow lava lamp: a glass infinity knot and a glass ribbon with lava
; moving inside, small bubbles around them. The glass is traced ahead of time (tools/bake_knot.py, assets/knot.bin); the
; file also says, for every pixel, where in the tube the eye looks and how much lava lies in the way, so that only the
; lava has to be worked out live. With a GPU that is gpu/shaders.py lava and lamp at half size; lv_draw here is the
; same picture on the processor at a quarter of the size.
; Compact P-Type (lowered by `p op`). Angles: 65536 is one turn. Places and strengths: 4096 is 1.
const LV_W 960
const LV_H 540
const LV_PX 518400
const LV_N 8
const LV_B 7
static LVK 6220800
static LVS 8294400
static LVL 518400
static LVC 1024
; LVK: glass, near and far picture, unpacked. LVS: backdrop and glass, ready made. LVL: the lava now, 480 x 270.
; LVC cells: 0 unpacked, 1 LVS ready (+ wash), 2..4 clocks, 8.. blobs (cosine, sine, place across, size), 48.. bubbles (x, y, radius)

; sine of an angle, -4096..4096, smooth between the steps of fx_sin
fn lv_sin a:i64 -> i64
  k = (a >> 6) & 1023
  f = a & 63
  ret (fx_sin(k) * (64 - f) + fx_sin(k + 1) * f) / 64
endfn

fn lv_unpack
  c = static LVC
  if c.u64[0] != 0
    ret
  end
  c.u64[0] = 1
  a = static ASSETS
  d = static LVK
  s = A_KNOT + 16
  o = 0
  rows = LV_H * 3
  for y 0 rows
    x = 0
    while x < LV_W
      gap = a.u16[s / 2]
      n = a.u16[s / 2 + 1]
      s = s + 4
      for i 0 gap
        d.u32[o + x + i] = 0
      end
      x = x + gap
      for i 0 n
        k = s + i * 4
        d.u32[o + x + i] = a.u16[k / 2] | (a.u16[k / 2 + 1] << 16)
      end
      x = x + n
      s = s + n * 4
    end
    o = o + LV_W
  end
endfn

; where everything is at time t (ms)
fn lv_move t:i64
  c = static LVC
  t = t + 40000
  c.u64[2] = t * 11 / 10 & 0xffff
  c.u64[3] = t * 7 / 10 & 0xffff
  c.u64[4] = t * 16 / 10 & 0xffff
  for i 0 LV_N
    v = t * (50 + 13 * (i * 5 & 7)) / 100
    if i % 3 == 0
      v = 0 - v
    end
    p = v + i * 8192 + lv_sin(t * 11 / 10 + i * 20861) * 5215 / 4096
    b = 8 + i * 4
    c.u64[b] = lv_sin(p + 16384)
    c.u64[b + 1] = lv_sin(p)
    c.u64[b + 2] = lv_sin(t * 17 / 10 + i * 17732) * 55 / 100
    c.u64[b + 3] = 4096 + lv_sin(t * 13 / 10 + i * 23990) * 45 / 100
  end
  for i 0 LV_B
    b = 48 + i * 4
    x = 1716
    y = 384
    r = 33
    if i == 1
      x = 1630
      y = 690
      r = 28
    end
    if i == 2
      x = 1280
      y = 420
      r = 11
    end
    if i == 3
      x = 232
      y = 780
      r = 12
    end
    if i == 4
      x = 1776
      y = 560
      r = 7
    end
    if i == 5
      x = 420
      y = 300
      r = 9
    end
    if i == 6
      x = 1100
      y = 900
      r = 15
    end
    ; in quarters of a pixel, so that slow bubbles do not jump
    c.u64[b] = x * 4 + lv_sin(t * (5 + i) / 10 + i * 9000) * 64 / 4096
    c.u64[b + 1] = y * 4 + lv_sin(t * (4 + i) / 10 + i * 14000) * 150 / 4096
    c.u64[b + 2] = r
  end
endfn

; share of LV_PALE the picture is washed out with, in 256ths. The panels are frosted enough for dark text, so the lava keeps its colour in light mode too
const LV_PALE 0xf8e8e6
fn lv_wash -> i64
  ret 0
endfn

; ---------------------------------------------------------------- without a GPU
; the backdrop and the glass, 1920 x 1080, once
fn lv_still
  c = static LVC
  wash = lv_wash()
  if c.u64[1] == wash + 1
    ret
  end
  c.u64[1] = wash + 1
  g = static LVK
  s = static LVS
  for y 0 1080
    ey = (y * 2 - 1058) * 46 / 64
    y0 = imax(y - 1, 0) >> 1
    y1 = imin(y0 + 1, LV_H - 1)
    fy = 192 - (y & 1) * 128
    for x 0 1920
      ex = (x * 2 - 1996) * 39 / 64
      ; 1 / (1 + 2.2 r r) squared
      v = 268435456 / (4096 + (ex * ex + ey * ey) / 115)
      v = v * v >> 20
      n = hash(x, y) & 255
      r = (0x1f00 + (0x7c - 0x1f) * v / 16 + n) >> 8
      gg = (0x0a00 + (0x1f - 0x0a) * v / 16 + n) >> 8
      bb = (0x1400 + (0x27 - 0x14) * v / 16 + n) >> 8
      x0 = imax(x - 1, 0) >> 1
      x1 = imin(x0 + 1, LV_W - 1)
      fx = 192 - (x & 1) * 128
      p = g.u32[y0 * LV_W + x0]
      q = g.u32[y0 * LV_W + x1]
      u = g.u32[y1 * LV_W + x0]
      w = g.u32[y1 * LV_W + x1]
      if (p | q | u | w) != 0
        a = lv_mid(p >> 24, q >> 24, u >> 24, w >> 24, fx, fy)
        r = r * (255 - a) / 255 + lv_mid(p >> 16 & 255, q >> 16 & 255, u >> 16 & 255, w >> 16 & 255, fx, fy)
        gg = gg * (255 - a) / 255 + lv_mid(p >> 8 & 255, q >> 8 & 255, u >> 8 & 255, w >> 8 & 255, fx, fy)
        bb = bb * (255 - a) / 255 + lv_mid(p & 255, q & 255, u & 255, w & 255, fx, fy)
      end
      s.u32[y * 1920 + x] = mix(imin(r, 255) << 16 | imin(gg, 255) << 8 | imin(bb, 255), LV_PALE, wash)
    end
  end
endfn
fn lv_mid a:i64 b:i64 c:i64 d:i64 fx:i64 fy:i64 -> i64
  t = a * fx + b * (256 - fx)
  u = c * fx + d * (256 - fx)
  ret (t * fy + u * (256 - fy)) >> 16
endfn

; one layer of lava at a pixel of the map: colour times strength, strength on top (0..255)
fn lv_at m:i64 -> i64
  c = static LVC
  v = ((m >> 16 & 255) * 2 - 255) * 16
  u = m & 0xffff
  tx = c.u64[2]
  ty = c.u64[3]
  u = u + lv_sin(v * 8 + tx) * 1669 / 4096 + lv_sin(u * 5 - ty) * 522 / 4096
  v = v + lv_sin(u * 3 + ty) * 22 / 100 + lv_sin(u * 7 - tx) * 8 / 100
  x = lv_sin(u + 16384)
  y = lv_sin(u)
  f = 0
  for k 0 LV_N
    b = 8 + k * 4
    d = v - c.u64[b + 2]
    w = 36864 - (x * c.u64[b] + y * c.u64[b + 1]) * 9 / 4096 + d * d * 7 / 40960
    w = 4096 - w * c.u64[b + 3] / 4096
    if w > 0
      f = f + w * w / 4096
    end
  end
  th = lv_sin(u * 4 + v * 23 + c.u64[4]) / 2 + 2048
  th = th * th / 4096
  bd = clamp((f - 655) * 16 / 5, 0, 4096)
  bd = bd * bd / 4096 * (12288 - bd * 2) / 4096
  h = clamp((f - 1720) * 3 / 2, 0, 4096)
  col = mix(0x8c0f16, 0xe8361f, (bd * 3 + th) >> 6)
  col = mix(col, 0xff8a4a, h * h / 4096 * 217 >> 12)
  a = imin((m >> 24) * 3 / 2, 255)
  a = a * (410 + bd * 3195 / 4096 + th * (410 + bd * 246 / 4096) / 4096) >> 12
  a = imin(a, 240)
  ret mix(0, col, a) | a << 24
endfn

; the lava as it stands, over the picture of backdrop and glass
fn lv_draw fb:buf ms:i64
  lv_unpack()
  lv_still()
  lv_move(ms)
  g = static LVK
  l = static LVL
  s = static LVS
  wash = lv_wash()
  dim = 90 - wash * 72 / 160
  W = gget(G_W)
  H = gget(G_H)
  oy = (1080 - H) / 2
  ox = (1920 - W) / 2
  for y 0 270
    for x 0 480
      k = LV_PX + (y * 2) * LV_W + x * 2
      m = g.u32[k]
      if m == 0
        l.u32[y * 480 + x] = 0
      else
        c = lv_at(m)
        n = g.u32[k + LV_PX]
        if (n >> 24) > 4
          ; the far glass, seen through what the near one leaves open
          n = lv_at(n)
          a = c >> 24
          c = (c & 0xffffff) + mix(0, n & 0xffffff, 255 - a)
          c = c | ((a + (n >> 24) * (255 - a) / 255) << 24)
        end
        l.u32[y * 480 + x] = c
      end
    end
  end
  for y 0 H
    sy = y + oy
    o = sy * 1920 + ox
    for x 0 W
      fb.u32[y * W + x] = s.u32[o + x]
    end
    a0 = imin((sy >> 2), 269) * 480
    a1 = imin(a0 + 480, 129120)
    fy = (sy & 3) * 64
    for cx 0 479
      p = l.u32[a0 + cx]
      q = l.u32[a0 + cx + 1]
      u = l.u32[a1 + cx]
      w = l.u32[a1 + cx + 1]
      if (p | q | u | w) != 0
        hi = mix(p, u, fy) | lv_top(p, u, fy) << 24
        lo = mix(q, w, fy) | lv_top(q, w, fy) << 24
        for i 0 4
          x = cx * 4 + i - ox
          if x >= 0
            if x < W
              v = mix(hi, lo, i * 64)
              a = lv_top(hi, lo, i * 64)
              e = y * W + x
              fb.u32[e] = lv_add(mix(fb.u32[e], 0, a * dim >> 8), mix(v, 0, wash))
            end
          end
        end
      end
    end
  end
  lv_bubbles(fb)
endfn
fn lv_top p:i64 q:i64 f:i64 -> i64
  ret ((p >> 24) * (256 - f) + (q >> 24) * f) >> 8
endfn
; two colours added, no part above 255
fn lv_add a:i64 b:i64 -> i64
  rb = (a & 0xff00ff) + (b & 0xff00ff)
  g = (a & 0xff00) + (b & 0xff00)
  t = (rb & 0x1000100) >> 8
  rb = (rb | t * 255) & 0xff00ff
  if g > 0xff00
    g = 0xff00
  end
  ret rb | g
endfn

fn lv_bubbles fb:buf
  c = static LVC
  W = gget(G_W)
  H = gget(G_H)
  oy = (1080 - H) / 2
  ox = (1920 - W) / 2
  for i 0 LV_B
    r = c.u64[50 + i * 4]
    cx = c.u64[48 + i * 4] - ox * 4
    cy = c.u64[49 + i * 4] - oy * 4
    ; a bubble may lie outside a small screen: both ends stay on it, and in order
    ya = clamp(cy / 4 - r - 1, 0, H)
    yb = clamp(cy / 4 + r + 2, ya, H)
    xa = clamp(cx / 4 - r - 1, 0, W)
    xb = clamp(cx / 4 + r + 2, xa, W)
    for y ya yb
      ny = (y * 4 + 2 - cy) * 1024 / r
      for x xa xb
        nx = (x * 4 + 2 - cx) * 1024 / r
        d = (nx * nx + ny * ny) >> 12
        if d < 4096
          rim = d * d / 4096 * d / 4096 * 141 >> 12
          ax = nx + 1434
          ay = ny + 1720
          hl = imax(4096 - (ax * ax + ay * ay) * 14 / 4096, 0) * 230 >> 12
          ax = nx - 1229
          ay = ny - 1843
          lo = imax(4096 - (ax * ax + ay * ay) * 4 / 4096, 0) * 100 >> 12
          k = y * W + x
          e = mix(fb.u32[k], 0xff9e99, rim)
          e = mix(e, 0xe6402c, lo)
          fb.u32[k] = mix(e, 0xffffff, hl)
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- with a GPU: rows y0 and below
fn lv_draw_gpu ms:i64 y0:i64
  lv_unpack()
  lv_move(ms)
  c = static LVC
  oy = (1080 - gget(G_H)) / 2
  ox = (1920 - gget(G_W)) / 2
  y0 = clamp(y0 - oy, 0, gget(G_H))
  gq_lamp(y0, ox, oy)
  for i 0 LV_B
    b = 48 + i * 4
    gq_bubble(c.u64[b] - ox * 4, c.u64[b + 1] - oy * 4, c.u64[b + 2])
  end
endfn
