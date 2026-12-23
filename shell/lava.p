; lava.p: the background of the Lava plasma theme: an infinity knot and a ribbon of clear glass, with lava moving inside.
; shell/fluid.p works out how the lava flows. What the glass does to light is worked out by following rays through it
; (gpu/logo.py). With a 3D card that happens here, as fine as the screen, and the lava is lit on the card for every picture.
; Without one, assets/knot.bin (tools/bake_knot.py) brings the same glass, made by the same rays, for 1920 x 1080 and the way
; every second pixel looks through the lava, each way. lv_draw lights the same lava along those ways, a quarter of them for
; each picture in turn: the lava moves far less than a pixel meanwhile.
; Compact P-Type (lowered by `p op`). Angles: 65536 is one turn. Places and strengths: 4096 is 1.
const LV_W 960
const LV_H 540
const LV_PX 518400
const LV_B 7
static LVK 8294400
static LVS 8294400
static LVR 2073600
static LVL 2073600
static LVI 2073600
static LVX 8640
static LVF 131072
static LVT 9728
static LVB 256
static LVC 256
; LVK: two ways through the lava of two pictures each (960 x 540). LVS: backdrop and glass without lava, ready made; top byte:
; how much of the pixel is glass (3 bits) and the share of its light that comes from in front of the lava (5 bits).
; LVR: the lava as last lit, 960 x 540, top byte: how much green and blue it takes. LVL: the same, mixed with its neighbours where a way breaks off.
; LVI: numbers of the pixels with lava, in four lots. LVX: first and last of them in each row. LVF: the lava between its last two
; steps, 32 bits a cell: thickness (16384 is full), warmth on top. LVT: tables. LVB: bubbles (x, y, radius).
; LVC cells: 0 everything is ready, 1 the lot to light next, 2 the clock at the last picture, 3 is 4 once a picture with a stopped clock is complete, 4..8 where the lots start,
; 9 place in the packed numbers (half bytes), 10 place in the glass runs, 11 pixels left of this one, 12 its value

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
; the next half byte of a packed picture
fn lv_half -> i64
  a = static ASSETS
  c = static LVC
  p = c.u64[9]
  c.u64[9] = p + 1
  ret a[p >> 1] >> ((p & 1) << 2) & 15
endfn
; the number that starts with the half byte n
fn lv_num n:i64 -> i64
  if n > 11
    if n != 15
      n = (n - 12) * 16 + 11 + lv_half()
    else
      n = 0
      for i 0 4
        n = n << 4 | lv_half()
      end
    end
  end
  ret (n >> 1) ^ (0 - (n & 1))
endfn

; part k of assets/knot.bin, w x h, into words of d. how: values of a pixel, 0 three of 8 bits, 1 one of 16 and two of 8, 2 four of 8
fn lv_unpack k:i64 d:buf wh:i64 how:i64
  a = static ASSETS
  c = static LVC
  s = lv_part(k)
  w = wh >> 16
  c.u64[9] = (s + a.u32[s / 4 + 1]) * 2
  c.u64[10] = (s + a.u32[s / 4 + 2]) / 4
  c.u64[11] = 0
  c.u64[12] = 0
  s = (s + 16) / 2
  o = 0
  last = w * (wh & 0xffff)
  while o < last
    x = 0
    p = 0
    while x < w
      n = a.u16[s]
      m = n + a.u16[s + 1]
      s = s + 2
      for i 0 n
        d.u32[o + x + i] = 0
      end
      if n != 0
        p = 0
      end
      for i n m
        u = 0
        if o != 0
          u = d.u32[o + x + i - w]
        end
        p = lv_pixel(p, u, how)
        d.u32[o + x + i] = p
      end
      x = x + m
    end
    o = o + w
  end
endfn
; one pixel, p to its left and u above it. The first picture also has how much is glass, on top
fn lv_pixel p:i64 u:i64 how:i64 -> i64
  c = static LVC
  a = static ASSETS
  if how == 0
    p = p & 0xffffff
    u = u & 0xffffff
  end
  n = lv_half()
  still = 0
  if n == 11
    still = 1
  end
  r = 0
  at = 0
  k = 0
  while at < 32
    m = 255
    b = 8
    if how == 1
      if k == 0
        m = 65535
        b = 16
      end
    end
    v = p >> at & m
    e = u >> at & m
    if p == 0
      v = e
    else
      if u != 0
        v = (v + e) >> 1
      end
    end
    if still == 0
      if k != 0
        n = lv_half()
      end
      v = (v + lv_num(n)) & m
    end
    r = r | v << at
    at = at + b
    k = k + 1
    if how == 0
      if k == 3
        break
      end
    end
  end
  if how == 0
    if c.u64[11] == 0
      n = a.u32[c.u64[10]]
      c.u64[10] = c.u64[10] + 1
      c.u64[11] = n >> 8
      c.u64[12] = n & 7
    end
    c.u64[11] = c.u64[11] - 1
    r = r | c.u64[12] << 24
  end
  ret r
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

; the tables, the ways, and backdrop with glass at 1920 x 1080: once
fn lv_still
  c = static LVC
  if c.u64[0] != 0
    ret
  end
  c.u64[0] = 1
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
  ; lava holds back green and blue more than five times as strongly as red: of 255, how much red is lost where h of them is
  k = 0
  for h 0 256
    while 255 - t.u16[4096 + k] < h
      if k == 511
        break
      end
      k = k + 1
    end
    t.u16[4608 + h] = 255 - t.u16[4096 + k * 5 / 27]
  end
  g = static LVK
  s = static LVS
  lv_unpack(2, s, (1920 << 16) | 1080, 0)
  lv_unpack(3, g, (1920 << 16) | 1080, 0)
  for y 0 1080
    ey = ((y * 2 - 1079) * 3809 / 1080 + 82) * 973 / 1024
    for x 0 1920
      k = y * 1920 + x
      a = s.u32[k]
      b = g.u32[k] & 0xffffff
      if b != 0
        o = (a >> 16 & 255) + (a >> 8 & 255) + (a & 255)
        m = (b >> 16) + (b >> 8 & 255) + (b & 255) + o
        s.u32[k] = lv_add(a & 0xffffff, b) | (a >> 24) << 29 | imin(o * 32 / m, 31) << 24
      else
        ; the backdrop, as wall in gpu/logo.py: a soft light behind the knot
        ex = ((x * 2 - 1919) * 3809 / 1080 - 205) * 635 / 1024
        v = lv_fade((ex * ex + ey * ey) / 4096 * 9454 >> 12)
        n = hash(x, y) & 255
        s.u32[k] = (6854 + 20563 * v / 65536 + n) >> 8 << 16 | (1958 + 4243 * v / 65536 + n) >> 8 << 8 | (4308 + 3852 * v / 65536 + n) >> 8
      end
    end
  end
  for k 0 4
    lv_way(k)
  end
  lv_lots()
endfn
; one picture of the ways, k * 960 * 540 words into LVK
fn lv_way k:i64
  g = static LVK
  n = LV_PX * 4
  o = k * n
  d = slice g o n
  lv_unpack(4 + k, d, (LV_W << 16) | LV_H, 1 + (k & 1))
endfn

; does the look of pixel i break off towards pixel k? On layer o of the ways
fn lv_break o:i64 i:i64 k:i64 -> i64
  g = static LVK
  a = g.u32[o + i]
  b = g.u32[o + k]
  if iabs((a >> 16 & 255) - (b >> 16 & 255)) > 25
    ret 1
  end
  if iabs((a >> 24) - (b >> 24)) > 25
    ret 1
  end
  a = g.u32[o + LV_PX + i]
  b = g.u32[o + LV_PX + k]
  if iabs((a >> 24) - (b >> 24)) > 33
    ret 1
  end
  if iabs((a >> 8 & 255) - (b >> 8 & 255)) > 32
    ret 1
  end
  if iabs((a >> 16 & 255) - (b >> 16 & 255)) > 32
    ret 1
  end
  ret 0
endfn
; which pixels have lava to light: every second one of every second row is a lot. Bit 0 of `deep` says that the way breaks off here
fn lv_lots
  c = static LVC
  g = static LVK
  l = static LVI
  r = static LVX
  n = 0
  for y 0 LV_H
    r.u64[y] = LV_W << 32
  end
  for p 0 4
    c.u64[4 + p] = n
    for y 1 539
      if (y & 1) == p >> 1
        for x 0 LV_W
          i = y * LV_W + x
          if g.u32[LV_PX + i] != 0
            if (x & 1) == (p & 1)
              b = 0
              for o 0 2
                k = o * 2 * LV_PX
                b = b | lv_break(k, i, i - 1) | lv_break(k, i, i + 1) | lv_break(k, i, i - LV_W) | lv_break(k, i, i + LV_W)
              end
              l.u32[n] = i << 1 | b
              n = n + 1
              r.u64[y] = imin(r.u64[y] >> 32, x) << 32 | imax(r.u64[y] & 0xffff, x)
            end
          end
        end
      end
    end
  end
  c.u64[8] = n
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

; the lava on one way: m n as in assets/knot.bin. Colour as it adds to the picture, and on top how much green and blue is lost of what lies behind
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
  ret b << 24 | imin(r, 255) << 16 | imin(g, 255) << 8 | imin(bb, 255)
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

; light lot p of the pixels
fn lv_light_lot p:i64
  c = static LVC
  g = static LVK
  l = static LVI
  r = static LVR
  a = c.u64[4 + p]
  b = c.u64[5 + p]
  for k a b
    i = l.u32[k] >> 1
    v = lv_at(g.u32[i], g.u32[LV_PX + i])
    m = g.u32[LV_PX * 3 + i]
    if m != 0
      ; the second tube, seen through what the first leaves open
      n = lv_at(g.u32[LV_PX * 2 + i], m)
      h = v >> 24
      v = lv_add(v & 0xffffff, lv_dim(n & 0xffffff, h, 32)) | (h + (n >> 24) * (255 - h) / 255) << 24
    end
    r.u32[i] = v
  end
endfn
; from the light of lot p to its picture; the lots around it are to be lit before
fn lv_mix_lot p:i64
  c = static LVC
  l = static LVI
  r = static LVR
  d = static LVL
  a = c.u64[4 + p]
  b = c.u64[5 + p]
  for k a b
    i = l.u32[k]
    b0 = i & 1
    i = i >> 1
    v = r.u32[i]
    if b0 != 0
      ; half of its own light and an eighth of each neighbour's: no stairs
      m = r.u32[i - 1]
      n = r.u32[i + 1]
      h = r.u32[i - LV_W]
      e = r.u32[i + LV_W]
      x = (v & 0xff00ff) * 4 + (m & 0xff00ff) + (n & 0xff00ff) + (h & 0xff00ff) + (e & 0xff00ff)
      y = (v >> 8 & 0xff00ff) * 4 + (m >> 8 & 0xff00ff) + (n >> 8 & 0xff00ff) + (h >> 8 & 0xff00ff) + (e >> 8 & 0xff00ff)
      v = (x >> 3 & 0xff00ff) | (y >> 3 & 0xff00ff) << 8
    end
    d.u32[i] = v
  end
endfn

; between a and b, f quarters of the way, all four parts
fn lv_quart a:i64 b:i64 f:i64 -> i64
  g = 4 - f
  x = ((a & 0xff00ff) * g + (b & 0xff00ff) * f) >> 2 & 0xff00ff
  y = ((a >> 8 & 0xff00ff) * g + (b >> 8 & 0xff00ff) * f) >> 2 & 0xff00ff
  ret x | y << 8
endfn
; colour s behind lava that takes h of 255 from its green and blue; k of 32 of it lies behind
fn lv_dim s:i64 h:i64 k:i64 -> i64
  t = static LVT
  r = 8160 - t.u16[4608 + h] * k
  g = 8160 - h * k
  ret ((s >> 16) * r >> 13) << 16 | ((s >> 8 & 255) * g >> 13) << 8 | (s & 255) * g >> 13
endfn
; backdrop and glass s with the lava v in it
fn lv_over s:i64 v:i64 -> i64
  n = s >> 29
  s = s & 0x1fffffff
  k = 32 - (s >> 24)
  s = s & 0xffffff
  if n == 7
    ret lv_add(lv_dim(s, v >> 24, k), v & 0xffffff)
  end
  ; beside the glass there is no lava
  n = n * 73 >> 1
  ret lv_add(lv_dim(s, v >> 24, k * n >> 8), mix(0, v & 0xffffff, n))
endfn

; the lava as it stands, over the picture of backdrop and glass
fn lv_draw fb:buf ms:i64
  c = static LVC
  n = 4
  if c.u64[0] != 0
    if ms == c.u64[2]
      ; the clock stands still: all of it once more, after that the picture is right as it is
      n = 4 - c.u64[3]
      c.u64[3] = 4
    else
      c.u64[3] = 0
      ; a slow machine lights more of it each time, so that it does not trail behind
      n = 1
      if ms - c.u64[2] > 50
        n = 2
      end
    end
  end
  lv_still()
  c.u64[2] = ms
  if n != 0
    lv_cells(lv_flow(ms))
  end
  lv_move(ms)
  for i 0 n
    lv_light_lot((c.u64[1] + i) & 3)
  end
  for i 0 n
    lv_mix_lot((c.u64[1] + i) & 3)
  end
  c.u64[1] = (c.u64[1] + n) & 3
  H = gget(G_H)
  oy = (1080 - H) / 2
  for y 0 H
    lv_row(fb, y, y + oy)
  end
  lv_bubbles(fb)
endfn
; row y of the screen, row sy of the painting
fn lv_row fb:buf y:i64 sy:i64
  s = static LVS
  l = static LVL
  r = static LVX
  W = gget(G_W)
  ox = (1920 - W) / 2
  o = sy * 1920 + ox
  e = y * W
  ; two rows of ways around this one, and how far between them
  q = imax(sy - 1, 0)
  f = (q & 1) * 2 + 1
  q = imin(q >> 1, 538)
  a = imin(r.u64[q] >> 32, r.u64[q + 1] >> 32)
  b = imax(r.u64[q] & 0xffff, r.u64[q + 1] & 0xffff) + 1
  if a >= b
    for x 0 W
      fb.u32[e + x] = s.u32[o + x] & 0xffffff
    end
    ret
  end
  q = q * LV_W
  a = a - 1
  ; ways a..b: pixels 2a + 1 .. 2b of the painting lie between them
  x0 = clamp(a * 2 + 1 - ox, 0, W)
  x1 = clamp(b * 2 + 1 - ox, x0, W)
  for x 0 x0
    fb.u32[e + x] = s.u32[o + x] & 0xffffff
  end
  for x x1 W
    fb.u32[e + x] = s.u32[o + x] & 0xffffff
  end
  lv_span(fb, e, o, x0 | (x1 << 16) | (f << 32), q)
endfn
fn lv_span fb:buf e:i64 o:i64 span:i64 q:i64
  s = static LVS
  l = static LVL
  x0 = span & 0xffff
  x1 = span >> 16 & 0xffff
  f = span >> 32
  ox = o % 1920
  k = imax(x0 + ox - 1, 0) >> 1
  hi = lv_quart(l.u32[q + k], l.u32[q + LV_W + k], f)
  lo = lv_quart(l.u32[q + k + 1], l.u32[q + LV_W + k + 1], f)
  for x x0 x1
    h = imax(x + ox - 1, 0)
    if h >> 1 != k
      k = h >> 1
      hi = lo
      lo = 0
      if k < 959
        lo = lv_quart(l.u32[q + k + 1], l.u32[q + LV_W + k + 1], f)
      end
    end
    v = s.u32[o + x]
    if (hi | lo) != 0
      if v >> 29 != 0
        v = lv_over(v, lv_quart(hi, lo, (h & 1) * 2 + 1))
      end
    end
    fb.u32[e + x] = v & 0xffffff
  end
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
