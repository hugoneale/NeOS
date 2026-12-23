; lava.p: the background of the Lava plasma theme: an infinity knot and a ribbon of clear glass, with lava moving inside.
; shell/fluid.p works out how the lava flows. What the glass does to light is worked out by following rays through it
; (gpu/logo.py). With a 3D card that happens here, as fine as the screen, and the lava is lit on the card for every picture.
; Without one, assets/knot.bin (tools/bake_knot.py) brings the same glass at half the size, made by the same rays, and the
; way every fourth pixel looks through the lava; lv_draw lights the same lava along those ways.
; Compact P-Type (lowered by `p op`). Angles: 65536 is one turn. Places and strengths: 4096 is 1.
const LV_W 960
const LV_H 540
const LV_PX 518400
const LV_B 7
static LVK 6220800
static LVS 8294400
static LVL 518400
static LVF 131072
static LVT 9216
static LVB 256
static LVC 64
; LVK: the glass, unpacked: light in front, light behind (960 x 540), then two ways of two pictures each (480 x 270).
; LVS: backdrop and glass without lava, ready made; top byte: how much of the pixel is glass (3 bits) and the share of its
; light that comes from in front of the lava (5 bits).
; LVL: the lava now, 480 x 270, top byte: how much it hides. LVF: the lava between its last two steps, 32 bits a cell:
; thickness (16384 is full), warmth on top. LVT: tables. LVB: bubbles (x, y, radius). LVC: 0 unpacked, 1 LVS ready

; where part k of assets/knot.bin starts in ASSETS
fn lv_part k:i64 -> i64
  a = static ASSETS
  ret A_KNOT + a.u32[A_KNOT / 4 + k]
endfn

; sine of an angle, -4096..4096, smooth between the steps of fx_sin
fn lv_sin a:i64 -> i64
  k = (a >> 6) & 1023
  f = a & 63
  ret (fx_sin(k) * (64 - f) + fx_sin(k + 1) * f) / 64
endfn

; the lava at time ms: how far its newest step is blended in (of 256)
fn lv_flow ms:i64 -> i64
  f = static FLC
  if f.u64[0] == 0
    a = static ASSETS
    fl_start(a, lv_part(1), lv_part(8))
    f.u64[2] = ms
    f.u64[4] = ms
    f.u64[6] = ms
  end
  ret fl_run(ms)
endfn

; where the bubbles are at time t (ms)
fn lv_move t:i64
  c = static LVB
  t = t + 40000
  for i 0 LV_B
    b = i * 4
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

; ---------------------------------------------------------------- without a GPU
; runs of pixels from byte s of ASSETS into word o of LVK, w x h
fn lv_runs s:i64 o:i64 w:i64 h:i64
  a = static ASSETS
  d = static LVK
  for y 0 h
    x = 0
    while x < w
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
    o = o + w
  end
endfn

; 65536 / 2^(x / 4096)
fn lv_fade x:i64 -> i64
  if x >= 65536
    ret 0
  end
  f = x & 4095
  ; 1 - .6931 f + .2402 f f - .0555 f f f + ..., for f below 1
  r = 4096 - f * (2839 - f * (984 - f * (227 - f * 32 / 4096) / 4096) / 4096) / 4096
  ret (r << 4) >> (x >> 12)
endfn

; the tables, the glass, and backdrop with glass at 1920 x 1080: once
fn lv_still
  c = static LVC
  if c.u64[0] != 0
    ret
  end
  c.u64[0] = 1
  lv_runs(lv_part(2), 0, LV_W, LV_H)
  lv_runs(lv_part(3), LV_PX, LV_W, LV_H)
  for k 0 4
    lv_runs(lv_part(4 + k), LV_PX * 2 + k * 129600, 480, 270)
  end
  t = static LVT
  ; how thick the lava must be to be met at v across, w deep (0..63 for -1..1): a drop is round in the depth too
  for v 0 64
    for w 0 64
      a = v * 2 - 63
      b = w * 2 - 63
      d = imax(4096 - a * a * 3277 / 3969, 614)
      t.u16[v * 64 + w] = imin(6554 + b * b * 6881 / 3969 * 4096 / d, 65535)
    end
  end
  ; what is left of 255 after a way of k: 32 is the length in which light falls to a half
  for k 0 512
    t.u16[4096 + k] = lv_fade(k * 128) * 255 >> 16
  end
  g = static LVK
  s = static LVS
  for y 0 1080
    ey = ((y * 2 - 1079) * 3809 / 1080 + 82) * 973 / 1024
    y0 = imax(y - 1, 0) >> 1
    y1 = imin(y0 + 1, LV_H - 1)
    fy = 64 + (y & 1) * 128
    for x 0 1920
      ; the backdrop, as wall in gpu/logo.py: a soft light behind the knot
      ex = ((x * 2 - 1919) * 3809 / 1080 - 205) * 635 / 1024
      v = lv_fade((ex * ex + ey * ey) / 4096 * 9454 >> 12)
      n = hash(x, y) & 255
      r = (6854 + 20563 * v / 65536 + n) >> 8
      gg = (1958 + 4243 * v / 65536 + n) >> 8
      bb = (4308 + 3852 * v / 65536 + n) >> 8
      x0 = imax(x - 1, 0) >> 1
      x1 = imin(x0 + 1, LV_W - 1)
      fx = 64 + (x & 1) * 128
      p = g.u32[y0 * LV_W + x0]
      q = g.u32[y0 * LV_W + x1]
      u = g.u32[y1 * LV_W + x0]
      w = g.u32[y1 * LV_W + x1]
      o = 0
      if (p | q | u | w) != 0
        lv_glass(x0 | (x1 << 16) | (y0 << 32), y1, fx, fy, r << 16 | gg << 8 | bb)
        r = c.u64[2]
        gg = c.u64[3]
        bb = c.u64[4]
        o = c.u64[5]
      end
      s.u32[y * 1920 + x] = o << 24 | imin(r, 255) << 16 | imin(gg, 255) << 8 | imin(bb, 255)
    end
  end
endfn
; the glass between four pixels of its picture, over the backdrop col: red, green, blue and the share from in front into LVC 2..5
fn lv_glass xy:i64 y1:i64 fx:i64 fy:i64 col:i64
  c = static LVC
  g = static LVK
  x0 = xy & 0xffff
  x1 = (xy >> 16) & 0xffff
  y0 = xy >> 32
  f = 0
  t = 0
  for k 0 3
    h = 16 - k * 8
    a = 0
    for l 0 2
      o = l * LV_PX
      p = g.u32[o + y0 * LV_W + x0]
      q = g.u32[o + y0 * LV_W + x1]
      u = g.u32[o + y1 * LV_W + x0]
      w = g.u32[o + y1 * LV_W + x1]
      if l != 0
        ; beside the glass the light behind is the backdrop
        if p == 0
          p = col
        end
        if q == 0
          q = col
        end
        if u == 0
          u = col
        end
        if w == 0
          w = col
        end
      end
      v = lv_mid(p >> h & 255, q >> h & 255, u >> h & 255, w >> h & 255, fx, fy)
      a = a + v
      if l == 0
        f = f + v
      end
    end
    t = t + a
    c.u64[2 + k] = a
  end
  ; how much of this pixel is glass: beside it there is no lava, whatever the coarser ways say
  a = 0
  if (g.u32[y0 * LV_W + x0] | g.u32[LV_PX + y0 * LV_W + x0]) != 0
    a = fx * fy
  end
  if (g.u32[y0 * LV_W + x1] | g.u32[LV_PX + y0 * LV_W + x1]) != 0
    a = a + (256 - fx) * fy
  end
  if (g.u32[y1 * LV_W + x0] | g.u32[LV_PX + y1 * LV_W + x0]) != 0
    a = a + fx * (256 - fy)
  end
  if (g.u32[y1 * LV_W + x1] | g.u32[LV_PX + y1 * LV_W + x1]) != 0
    a = a + (256 - fx) * (256 - fy)
  end
  c.u64[5] = (a * 7 + 32768 >> 16) << 5 | imin(f * 32 / imax(t, 1), 31)
endfn
fn lv_mid a:i64 b:i64 c:i64 d:i64 fx:i64 fy:i64 -> i64
  t = a * fx + b * (256 - fx)
  u = c * fx + d * (256 - fx)
  ret (t * fy + u * (256 - fy)) >> 16
endfn


; the lava between its last two steps: x of 256 of the newest
fn lv_cells x:i64
  v = static FLV
  f = static LVF
  c = static FLC
  b = c.u64[3] * 32768
  a = 32768 - b
  z = 256 - x
  for i 0 32768
    p = v.u32[a + i]
    q = v.u32[b + i]
    h = ((p & 255) * z + (q & 255) * x) >> 8
    d = ((p >> 8 & 0xffff) * z + (q >> 8 & 0xffff) * x) >> 8
    f.u32[i] = h << 16 | imin(d, 65535)
  end
endfn

; thickness and warmth (<< 16) of tube ob at u along (65536 is the whole tube) and v across (4096 is the glass), between the cells
fn lv_look ob:i64 u:i64 v:i64 -> i64
  f = static LVF
  u = u - 64
  v = clamp(v * 16 + 63488, 0, 126975)
  x0 = (u >> 7) & 511
  x1 = (x0 + 1) & 511
  fx = u & 127
  o = ob * 16384 + (v >> 12) * 512
  fy = v >> 5 & 127
  n = o + 512
  a = f.u32[o + x0]
  b = f.u32[o + x1]
  c = f.u32[n + x0]
  d = f.u32[n + x1]
  t = ((a & 0xffff) * (128 - fx) + (b & 0xffff) * fx) * (128 - fy) + ((c & 0xffff) * (128 - fx) + (d & 0xffff) * fx) * fy
  h = (a >> 16) * (128 - fx) + (b >> 16) * fx
  ret (t >> 14) | (h >> 7) << 16
endfn

; the lava on one way: m n as in assets/knot.bin. Colour as it adds to the picture, and on top what is hidden of the rest
fn lv_at m:i64 n:i64 -> i64
  t = static LVT
  ob = n >> 31
  u = m & 0xffff
  v = (m >> 16 & 255) * 32 - 4080
  w = m >> 24
  dv = ((n >> 8 & 255) * 32 - 4080 - v) / 5
  dw = ((n >> 16 & 255) - w) * 16 / 5
  du = ((n & 255) - 127) * 129 / 5
  w = w * 16
  u = u + du / 2
  v = v + dv / 2
  w = w + dw / 2
  got = 0
  heat = 0
  hit = 0 - 1
  for k 0 5
    c = lv_look(ob, u & 0xffff, v)
    e = clamp((v + 4096) >> 7, 0, 63) * 64 + clamp(w >> 6, 0, 63)
    d = clamp(((c & 0xffff) - t.u16[e]) * 7 + 8192, 0, 16384)
    got = got + d
    heat = heat + (c >> 16) * d
    if d > 8192
      if hit < 0
        hit = (u & 0xffff) << 32 | (v + 8192) << 16 | w
      end
    end
    u = u + du
    v = v + dv
    w = w + dw
  end
  if got < 800
    ret 0
  end
  heat = clamp((heat / got - 26) * 256 / 216, 0, 256)
  heat = heat * heat * (768 - heat * 2) >> 16
  ; how much light is lost over the way: red slowly, green and blue at once. A length of 300 is 1
  l = got * (n >> 24 & 127) / 5
  a = 255 - t.u16[4096 + imin(l * 5 / 106496, 511)]
  b = 255 - t.u16[4096 + imin(l * 27 / 106496, 511)]
  lit = 256
  shine = 0
  if hit >= 0
    lit = lv_light(ob, hit)
    shine = lit >> 16
    lit = lit & 0xffff
  end
  r = (200 + 133 * heat / 256) * lit >> 8
  g = (10 + 44 * heat / 256) * lit >> 8
  bb = (11 + 11 * heat / 256) * lit >> 8
  shine = shine * b >> 8
  r = (r * a >> 8) + shine
  g = (g * b >> 8) + (shine * 159 >> 8)
  bb = (bb * b >> 8) + (shine * 133 >> 8)
  ; bright light rolls off
  if r > 178
    k = 65536 / (256 + (r - 178) * 3 / 4)
    r = r * k >> 8
    g = g * k >> 8
    bb = bb * k >> 8
  end
  ret (a + b * 3) >> 2 << 24 | imin(r, 255) << 16 | imin(g, 255) << 8 | imin(bb, 255)
endfn
; the light on the skin of the lava at hit (256 is 1), and its glint on top
fn lv_light ob:i64 hit:i64 -> i64
  t = static LVT
  u = hit >> 32
  v = (hit >> 16 & 0xffff) - 8192
  w = hit & 0xffff
  gx = (lv_look(ob, (u + 229) & 0xffff, v) & 0xffff) - (lv_look(ob, (u - 229) & 0xffff, v) & 0xffff)
  e = clamp(w >> 6, 0, 63)
  gy = (lv_look(ob, u, v + 225) & 0xffff) - (lv_look(ob, u, v - 225) & 0xffff)
  gy = gy - t.u16[clamp((v + 4321) >> 7, 0, 63) * 64 + e] + t.u16[clamp((v + 3871) >> 7, 0, 63) * 64 + e]
  x = 0 - gx * 26 / 256
  y = 0 - gy * 26 / 256
  z = iabs(w - 2040) / 8 + 51
  l = isqrt(x * x + y * y + z * z) + 1
  d = (x * 64 + y * 141 + z * 154) / l
  lit = clamp(d, 0, 256) * 205 / 256 + 128
  h = imax((x * 64 + y * 140 + z * 204) / l, 0)
  h = imin(h, 256)
  for i 0 5
    h = h * h >> 8
  end
  o = 256 - imin(z * 256 / l, 256)
  ret (h * 141 + (o * o * o >> 16) * 23 >> 8) << 16 | lit
endfn

; the lava as it stands, over the picture of backdrop and glass
fn lv_draw fb:buf ms:i64
  lv_still()
  lv_cells(lv_flow(ms))
  lv_move(ms)
  g = static LVK
  l = static LVL
  s = static LVS
  W = gget(G_W)
  H = gget(G_H)
  oy = (1080 - H) / 2
  ox = (1920 - W) / 2
  o = LV_PX * 2
  for i 0 129600
    c = 0
    m = g.u32[o + 129600 + i]
    if m != 0
      c = lv_at(g.u32[o + i], m)
      m = g.u32[o + 388800 + i]
      if m != 0
        ; the second tube, seen through what the first leaves open
        n = lv_at(g.u32[o + 259200 + i], m)
        a = c >> 24
        c = lv_add(c & 0xffffff, mix(n & 0xffffff, 0, a * 257 >> 8)) | (a + (n >> 24) * (255 - a) / 255) << 24
      end
    end
    l.u32[i] = c
  end
  for y 0 H
    sy = y + oy
    o = sy * 1920 + ox
    for x 0 W
      fb.u32[y * W + x] = s.u32[o + x] & 0xffffff
    end
    ; the ways go through the middle of every four pixels
    q = imax(sy * 2 - 3, 0)
    a0 = imin(q >> 3, 268) * 480
    a1 = a0 + 480
    fy = (q & 7) * 32
    for cx 0 479
      p = l.u32[a0 + cx]
      q = l.u32[a0 + cx + 1]
      u = l.u32[a1 + cx]
      w = l.u32[a1 + cx + 1]
      if (p | q | u | w) != 0
        hi = mix(p, u, fy) | lv_top(p, u, fy) << 24
        lo = mix(q, w, fy) | lv_top(q, w, fy) << 24
        lv_four(fb, cx * 4 + 2 - ox, y, hi, lo)
        if cx == 0
          lv_four(fb, 0 - 2 - ox, y, hi, hi)
        end
        if cx == 478
          lv_four(fb, 1918 - ox, y, lo, lo)
        end
      end
    end
  end
  lv_bubbles(fb)
endfn
; four pixels from x on: the lava from hi to lo over what is there. The light from in front of the lava stays
fn lv_four fb:buf x:i64 y:i64 hi:i64 lo:i64
  s = static LVS
  W = gget(G_W)
  o = (y + (1080 - gget(G_H)) / 2) * 1920 + (1920 - W) / 2
  for i 0 4
    if x u< W
      k = s.u32[o + x] >> 24
      n = (k >> 5) * 37
      if n != 0
        f = i * 64 + 32
        e = y * W + x
        fb.u32[e] = lv_add(mix(fb.u32[e], 0, lv_top(hi, lo, f) * (32 - (k & 31)) * n >> 13), mix(0, mix(hi, lo, f), n))
      end
    end
    x = x + 1
  end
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
  c = static LVB
  W = gget(G_W)
  H = gget(G_H)
  oy = (1080 - H) / 2
  ox = (1920 - W) / 2
  for i 0 LV_B
    r = c.u64[2 + i * 4]
    cx = c.u64[i * 4] - ox * 4
    cy = c.u64[1 + i * 4] - oy * 4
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
  gq_set(25, lv_flow(ms))
  lv_move(ms)
  c = static LVB
  oy = (1080 - gget(G_H)) / 2
  ox = (1920 - gget(G_W)) / 2
  y0 = clamp(y0 - oy, 0, gget(G_H))
  gq_lamp(y0, ox, oy)
  for i 0 LV_B
    b = i * 4
    gq_bubble(c.u64[b] - ox * 4, c.u64[b + 1] - oy * 4, c.u64[b + 2])
  end
endfn
