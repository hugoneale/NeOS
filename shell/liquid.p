; liquid.p: the NeOS wallpaper, a still of coloured water. A soft field of colour (a "studio" reflected by the
; surface) is looked up per pixel, bent by the water: a slow swell, rings spreading from a hanging droplet, and a
; real wave simulation that the pointer drags and drops into. The bend is worked out on a grid 8 px wide and 4 px
; tall (rings look flattened, as water seen at a low angle does) and the colour is fetched at full height.
; Compact P-Type (lowered by `p op`). Uses fx.p (fx_sin, mix, isqrt, hash).
const LQ_W 241
const LQ_H 271
const LQ_N 65311
const LQ_BIAS 1048576
const EN_W 512
const EN_H 1280
const EN_TOP 100
const DR_X 1210
const DR_Y 620
const DR_R 46
static LQA 261244
static LQB 261244
static LQU 261244
static LQV 261244
static LQR 261244
static LQL 2048
static LQE 2621440
static LQS 64
; LQS cells: 0 which buffer is current, 1 ready, 2 last wake x, 3 last wake y, 4 steps taken, 5 last clock,
; 6 theme the colour field was painted for (1 light, 2 dark), 7 calm: stone and satin settle faster than open water

fn lq_init
  s = static LQS
  if s.u64[1] != 0
    ret
  end
  s.u64[1] = 1
  a = static LQA
  b = static LQB
  for i 0 LQ_N
    a.u32[i] = LQ_BIAS
    b.u32[i] = LQ_BIAS
  end
  ; distance of every node from the droplet, with height counted double
  r = static LQR
  for y 0 LQ_H
    dy = (y * 4 - DR_Y - 40) * 2
    for x 0 LQ_W
      dx = x * 8 - DR_X
      r.u32[y * LQ_W + x] = isqrt(dx * dx + dy * dy)
    end
  end
endfn

; ---------------------------------------------------------------- the colour field
; the background gradient, top to bottom
fn en_key v:i64 -> i64
  c = 0x4a1270
  if v >= 120
    c = mix(0x4a1270, 0xd2147a, (v - 120) * 256 / 180)
  end
  if v >= 300
    c = mix(0xd2147a, 0xf23c66, (v - 300) * 256 / 220)
  end
  if v >= 520
    c = mix(0xf23c66, 0x8c1656, (v - 520) * 256 / 150)
  end
  if v >= 670
    c = mix(0x8c1656, 0xe23064, (v - 670) * 256 / 130)
  end
  if v >= 800
    c = mix(0xe23064, 0x5a0e44, (v - 800) * 256 / 200)
  end
  if v >= 1000
    c = mix(0x5a0e44, 0x0b0a26, (v - 1000) * 256 / 180)
  end
  if v >= 1180
    c = 0x0b0a26
  end
  ret c
endfn

; a soft ellipse of colour: at = u << 16 | v (centre), rad = ru << 16 | rv
fn en_blob at:i64 rad:i64 col:i64
  e = static LQE
  cu = at >> 16
  cv = at & 0xffff
  ru = rad >> 16
  rv = rad & 0xffff
  v0 = clamp(cv - rv, 0, EN_H)
  v1 = clamp(cv + rv, 0, EN_H)
  for v v0 v1
    dv = (v - cv) * 256 / rv
    row = v * EN_W
    n = ru * 2
    for k 0 n
      du = (k - ru) * 256 / ru
      d = du * du + dv * dv
      if d < 65536
        w = (65536 - d) >> 8
        w = w * w >> 8
        i = row + ((cu - ru + k) & 511)
        e.u32[i] = mix(e.u32[i], col, w)
      end
    end
  end
endfn

; thin light and dark lines lying on the water, strongest around the waterline
fn en_streaks
  e = static LQE
  for v 380 1180
    zone = 256 - iabs(v - 760) * 256 / 400
    row = v * EN_W
    for u 0 EN_W
      a = fx_sin(v * 41 + fx_sin(u * 2) / 20 + fx_sin(u * 3 + v) / 200)
      b = fx_sin(v * 67 + fx_sin(u * 4 + 300) / 24)
      s = (a + b) / 32
      c = e.u32[row + u]
      if s > 150
        c = mix(c, 0xfff0e8, (s - 150) * zone / 360)
      end
      if s < 0 - 110
        c = mix(c, 0x12041c, (0 - 110 - s) * zone / 520)
      end
      e.u32[row + u] = c
    end
  end
endfn

; soften the field (1 2 1 across, then down), so lines bent by the water never break into steps
fn en_soften
  e = static LQE
  for v 0 EN_H
    row = v * EN_W
    last = e.u32[row + 511]
    for u 0 EN_W
      c = e.u32[row + u]
      n = e.u32[row + ((u + 1) & 511)]
      side = ((last & 0xfefefe) >> 1) + ((n & 0xfefefe) >> 1)
      e.u32[row + u] = ((side & 0xfefefe) >> 1) + ((c & 0xfefefe) >> 1)
      last = c
    end
  end
  for u 0 EN_W
    last = e.u32[u]
    for v 0 1279
      i = v * EN_W + u
      c = e.u32[i]
      n = e.u32[i + EN_W]
      side = ((last & 0xfefefe) >> 1) + ((n & 0xfefefe) >> 1)
      e.u32[i] = ((side & 0xfefefe) >> 1) + ((c & 0xfefefe) >> 1)
      last = c
    end
  end
endfn

fn en_paint dark:i64
  e = static LQE
  for v 0 EN_H
    c = en_key(v)
    for u 0 EN_W
      e.u32[v * EN_W + u] = c
    end
  end
  en_blob((120 << 16) | 180, (120 << 16) | 190, 0x2c1a9a)
  en_blob((330 << 16) | 230, (170 << 16) | 170, 0x9c12c4)
  en_blob((70 << 16) | 470, (140 << 16) | 180, 0xff9a10)
  en_blob((40 << 16) | 420, (70 << 16) | 80, 0xffd414)
  en_blob((360 << 16) | 420, (110 << 16) | 100, 0xff1c5c)
  en_blob((60 << 16) | 700, (120 << 16) | 120, 0x1238e0)
  en_blob((16 << 16) | 650, (60 << 16) | 56, 0x10d0e8)
  en_blob((160 << 16) | 820, (90 << 16) | 56, 0x18d690)
  en_blob((420 << 16) | 790, (160 << 16) | 150, 0xff8410)
  en_blob((440 << 16) | 750, (70 << 16) | 60, 0xffdc34)
  en_blob((250 << 16) | 900, (170 << 16) | 90, 0xff5474)
  en_blob((330 << 16) | 660, (90 << 16) | 46, 0x3a50f0)
  en_blob((200 << 16) | 560, (130 << 16) | 70, 0xff6a94)
  en_streaks()
  en_soften()
  en_soften()
  if dark == 0
    total = EN_W * EN_H
    for i 0 total
      e.u32[i] = mix(e.u32[i], 0xffffff, 150)
    end
  else
    ; a few points of light in the dark water at the bottom
    for k 0 260
      h = hash(k, 77)
      u = h & 511
      v = 940 + (hash(k, 13) & 255)
      i = v * EN_W + u
      e.u32[i] = mix(e.u32[i], 0xffd8f0, 60 + (hash(k, 5) & 127))
    end
  end
endfn

fn lq_buf k:i64 -> i64
  s = static LQS
  ret (s.u64[0] + k) & 1
endfn

; a drop at frame position (x, y) with strength amp
fn lq_drop x:i64 y:i64 amp:i64
  lq_init()
  gx = clamp(x / 8, 3, LQ_W - 4)
  gy = clamp(y / 4, 4, LQ_H - 5)
  if gq_get(23) != 0
    gq_drop(gx, gy, amp)
    ret
  end
  a = static LQA
  if lq_buf(0) == 1
    a = static LQB
  end
  c = gy * LQ_W + gx
  ; a round, soft dent: a sharp one breaks the grid into a chequer pattern
  for j 0 7
    for i 0 5
      dx = i - 2
      dy = j - 3
      q = dx * dx * 4 + dy * dy * 2
      if q < 24
        k = c + (j - 3) * LQ_W + i - 2
        a.u32[k] = a.u32[k] - amp * (24 - q) / 72
      end
    end
  end
endfn

; the pointer moved to (x, y): leave a wake every 20 px or so
fn lq_wake x:i64 y:i64
  s = static LQS
  dx = x - s.u64[2]
  dy = y - s.u64[3]
  if dx * dx + dy * dy < 400
    ret
  end
  s.u64[2] = x
  s.u64[3] = y
  lq_drop(x, y, 140)
endfn

; one step of the wave equation: cur holds the surface, old the one before and receives the next
fn lq_wave cur:buf old:buf
  s = static LQS
  damp = 32
  if s.u64[7] != 0
    damp = 12
  end
  for y 1 270
    r = y * LQ_W
    for x 1 240
      i = r + x
      n = cur.u32[i - 1] + cur.u32[i + 1] + cur.u32[i - LQ_W] + cur.u32[i + LQ_W]
      v = (n - 4 * LQ_BIAS) / 2 - (old.u32[i] - LQ_BIAS)
      v = v - v / damp
      ; what is left of an old ripple comes to rest instead of turning into grain
      if v < 4
        if v > 0 - 4
          v = 0
        end
      end
      old.u32[i] = v + LQ_BIAS
    end
  end
endfn

fn lq_step
  a = static LQA
  b = static LQB
  if lq_buf(0) == 0
    lq_wave(a, b)
  else
    lq_wave(b, a)
  end
  s = static LQS
  s.u64[0] = lq_buf(1)
  s.u64[4] = s.u64[4] + 1
endfn

; how far the water bends the look-up at every node: across in LQU (1/16 of a colour-field step), down in LQV (px)
fn lq_bend t:i64
  w = static LQA
  if lq_buf(0) == 1
    w = static LQB
  end
  bu = static LQU
  bv = static LQV
  rr = static LQR
  t1 = t / 9
  t2 = t / 14
  t3 = t / 5
  for y 0 LQ_H
    py = y * 4
    ; waves are small far away (top) and larger near the viewer
    amp = 4 + py / 40
    phase = py * 9 - t1
    if py > 620
      phase = py * 6 - t1 + 1860
    end
    up = 0 - LQ_W
    dn = LQ_W
    if y == 0
      up = 0
    end
    if y == 270
      dn = 0
    end
    for x 0 LQ_W
      i = y * LQ_W + x
      wx = fx_sin(x * 9 + py / 2 + t2) / 40
      dv = fx_sin(phase + wx) * amp / 4096
      dv += fx_sin(py * 4 + x * 7 - wx + t2) * amp / 6000
      du = fx_sin(py * 5 + x * 5 + t1) * amp / 2600
      ; rings spreading from the droplet, fading with distance
      r = rr.u32[i]
      if r < 620
        g = 620 - r
        dv += fx_sin(r * 14 - t3) * g * g / 60000000
      end
      ; ripples from the pointer
      l = i - 1
      q = i + 1
      if x == 0
        l = i
      end
      if x == 240
        q = i
      end
      dv += (w.u32[i + dn] - w.u32[i + up]) / 4
      du += (w.u32[q] - w.u32[l]) / 2
      bu.u32[i] = du + LQ_BIAS
      bv.u32[i] = dv + LQ_BIAS
    end
  end
endfn

; fetch the colour field through the bend, every pixel row, two pixels at a time across
fn lq_blit fb:buf drift:i64
  bu = static LQU
  bv = static LQV
  e = static LQE
  ln = static LQL
  for cy 0 270
    a = cy * LQ_W
    for yy 0 4
      y = cy * 4 + yy
      f = yy * 64
      ; this row's bend at each node, in 1/256
      for x 0 LQ_W
        du = bu.u32[a + x] * (256 - f) + bu.u32[a + LQ_W + x] * f
        dv = bv.u32[a + x] * (256 - f) + bv.u32[a + LQ_W + x] * f
        ln.u32[x] = du / 256
        ln.u32[x + 256] = dv / 256
      end
      o = y * 960
      top = (y + EN_TOP) * 4
      for x 0 240
        u = ln.u32[x]
        su = ln.u32[x + 1] - u
        v = ln.u32[x + 256]
        sv = ln.u32[x + 257] - v
        u = (u - LQ_BIAS) * 4 + drift + x * 2 * 64
        v = (v - LQ_BIAS) * 4 + top
        su = su * 4 + 128
        sv = sv * 4
        j = o + x * 4
        for k 0 4
          ev = clamp(v >> 2, 0, EN_H - 2)
          m = ev * EN_W + ((u >> 6) & 511)
          c = e.u32[m]
          if (v & 2) != 0
            c = ((c & 0xfefefe) >> 1) + ((e.u32[m + EN_W] & 0xfefefe) >> 1)
          end
          fb.u64[j + k] = c | (c << 32)
          u += su / 4
          v += sv / 4
        end
      end
    end
  end
endfn

; the hanging droplet: a dark bead that carries the colours upside down, and its image in the water
fn lq_droplet fb:buf t:i64 cy:i64 alpha:i64
  e = static LQE
  W = 1920
  R = DR_R
  Hh = 1080
  for row 0 92
    dy = row - R
    py = cy + dy
    ny = dy * 256 / R
    for col 0 92
      dx = col - R
      nx = dx * 256 / R
      d2 = nx * nx + ny * ny
      inside = 0
      if d2 < 66000
        if py >= 0
          if py < Hh
            inside = 1
          end
        end
      end
      if inside == 1
        nz = isqrt(iabs(65536 - d2))
        ; the bead turns the scene upside down and squeezes it
        u = (DR_X / 4 + 512 - nx * 150 / (nz + 90)) & 511
        v = clamp(720 - ny * 380 / (nz + 120), 0, EN_H - 1)
        c = e.u32[v * EN_W + u]
        c = mix(c, 0x050008, clamp(nz - 40, 0, 190))
        ; bright rim and two highlights
        rim = 256 - nz
        if rim > 170
          c = mix(c, 0xffe4f4, (rim - 170) * 2)
        end
        hx = nx + 100
        hy = ny + 120
        q = hx * hx + hy * hy
        if q < 2600
          c = mix(c, 0xffffff, clamp((2600 - q) / 6, 0, 256))
        end
        hx = nx - 90
        hy = ny - 130
        q = hx * hx + hy * hy
        if q < 1400
          c = mix(c, 0xffd8a0, (1400 - q) / 8)
        end
        cov = clamp((66000 - d2) / 8, 0, 256)
        p = py * W + DR_X + dx
        fb.u32[p] = mix(fb.u32[p], c, cov * alpha >> 8)
      end
    end
  end
endfn

; draw the liquid: ms is the motion clock (0 keeps it still), dark picks the theme
fn lq_draw fb:buf ms:i64 dark:i64
  lq_init()
  s = static LQS
  if s.u64[6] != dark + 1
    s.u64[6] = dark + 1
    en_paint(dark)
  end
  lq_run(ms)
  lq_bend(ms)
  lq_blit(fb, fx_sin(ms / 40) / 8 + 1024)
  bob = fx_sin(ms / 3) * 7 / 4096
  lq_droplet(fb, ms, DR_Y + bob, 256)
  lq_droplet(fb, ms, DR_Y + 96 - bob, 70)
endfn

; the same for the GPU, on the painting's rows from y0 down
fn lq_draw_gpu ms:i64 dark:i64 y0:i64
  lq_init()
  s = static LQS
  if s.u64[6] != dark + 1
    s.u64[6] = dark + 1
    en_paint(dark)
    gq_up(GT_ENV, 0, 0, (EN_W << 16) | EN_H, EN_W * 4)
  end
  lq_run(ms)
  oy = (1080 - gget(G_H)) / 2
  ox = (1920 - gget(G_W)) / 2
  y0 = clamp(y0 - oy, 0, gget(G_H))
  gq_water(ms, fx_sin(ms / 40) / 8 + 1024, fx_sin(ms / 3) * 7 / 4096, y0, ox, oy)
endfn

fn lq_calm on:i64
  s = static LQS
  s.u64[7] = on
endfn

; let the water move: the same waves ripple all three themes
fn lq_run ms:i64
  lq_init()
  s = static LQS
  if ms != 0
    ; waves run on the clock, not on the frame rate (one step per 33 ms, at most 3 a frame)
    n = (ms - s.u64[5]) / 33
    if n > 3
      n = 3
    end
    if n > 0
      s.u64[5] = ms
      if gq_on() != 0
        gq_set(13, gq_get(13) + n)
        s.u64[4] = s.u64[4] + n
      else
        for k 0 n
          lq_step()
        end
      end
      ; now and then a drop of its own
      st = s.u64[4]
      if st % 150 < n
        lq_drop(120 + hash(st, 3) % 1680, 500 + hash(st, 9) % 500, 300)
      end
    end
  end
endfn

; the still stone and satin of the other two themes, seen through the same moving water: each pixel is fetched from
; where the slope of the surface bends it, lit on one side of a ripple and shaded on the other. Flat water costs a copy.
; n is how many pixels of fb the painting covers.
static LQX 2048
static LQY 2048
fn lq_ripple fb:buf n:i64
  w = static LQA
  if lq_buf(0) == 1
    w = static LQB
  end
  tx = static THW
  W = 1920
  H = n / W
  sx = static LQX
  sy = static LQY
  for py 0 H
    ny = imin(py / 4, LQ_H - 3)
    f = (py & 3) * 64
    a = imax(ny, 1) * LQ_W
    still = 1
    for x 1 240
      i = a + x
      gx0 = w.u32[i + 1] - w.u32[i - 1]
      gy0 = w.u32[i + LQ_W] - w.u32[i - LQ_W]
      gx1 = w.u32[i + LQ_W + 1] - w.u32[i + LQ_W - 1]
      gy1 = w.u32[i + LQ_W + LQ_W] - w.u32[i]
      dx = (gx0 * (256 - f) + gx1 * f) / 512
      dy = (gy0 * (256 - f) + gy1 * f) / 512
      if dx == 1
        dx = 0
      end
      if dx == 0 - 1
        dx = 0
      end
      if dy == 1
        dy = 0
      end
      if dy == 0 - 1
        dy = 0
      end
      sx.u32[x] = clamp(dx, 0 - 48, 48) + 64
      sy.u32[x] = clamp(dy, 0 - 48, 48) + 64
      if dx != 0
        still = 0
      end
      if dy != 0
        still = 0
      end
    end
    sx.u32[0] = 64
    sy.u32[0] = 64
    sx.u32[240] = 64
    sy.u32[240] = 64
    row = py * W
    if still == 1
      for x 0 W
        fb.u32[row + x] = tx.u32[row + x]
      end
    else
      for c 0 240
        u0 = sx.u32[c]
        du = sx.u32[c + 1] - u0
        v0 = sy.u32[c]
        dv = sy.u32[c + 1] - v0
        for k 0 8
          px = c * 8 + k
          ox = u0 + du * k / 8 - 64
          oy = v0 + dv * k / 8 - 64
          qx = clamp(px + (ox + 128) / 2 - 64, 0, W - 2)
          qy = clamp(py + (oy + 128) / 2 - 64, 0, H - 2)
          at = qy * W + qx
          col = tx.u32[at]
          ; half a pixel of shift is the average of its two neighbours, so ripples stay smooth
          if (ox & 1) != 0
            col = ((col & 0xfefefe) >> 1) + ((tx.u32[at + 1] & 0xfefefe) >> 1)
          end
          if (oy & 1) != 0
            col = ((col & 0xfefefe) >> 1) + ((tx.u32[at + W] & 0xfefefe) >> 1)
          end
          lit = (ox + oy) * 9 / 2
          if lit > 0
            col = mix(col, 0xffffff, imin(lit, 110))
          end
          if lit < 0
            col = mix(col, 0x1a0d08, imin(0 - lit, 80))
          end
          fb.u32[row + px] = col
        end
      end
    end
  end
endfn
