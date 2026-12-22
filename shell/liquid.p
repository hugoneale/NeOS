; liquid.p: the NeOS wallpaper, a sheet of liquid seen from above. A slow swell moves through it, the pointer
; drags a wake across it and a click drops into it: a real wave simulation on an 8 px grid, so ripples travel,
; cross and fade. Slopes of the surface pick up thin-film colour the way light does on water over a dark floor.
; Compact P-Type (lowered by `p op`). Uses fx.p (fx_sin, mix).
const LQ_W 241
const LQ_H 136
const LQ_N 32776
const LQ_BIAS 1048576
static LQA 131104
static LQB 131104
static LQH 131104
static LQC 131104
static LQL 1024
static LQP 1024
static LQS 64
; LQS cells: 0 which buffer is current, 1 ready, 2 last wake x, 3 last wake y, 4 steps taken, 5 last clock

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
endfn

; the spectral colours: three waves a third of a turn apart (needs fx_init's sine table, so built at first draw)
fn lq_palette
  s = static LQS
  if s.u64[6] != 0
    ret
  end
  s.u64[6] = 1
  p = static LQP
  for i 0 256
    r = (4096 + fx_sin(i * 4)) * 255 / 8192
    g = (4096 + fx_sin(i * 4 + 683)) * 255 / 8192
    bl = (4096 + fx_sin(i * 4 + 341)) * 255 / 8192
    p.u32[i] = (r << 16) | (g << 8) | bl
  end
endfn

fn lq_buf k:i64 -> i64
  s = static LQS
  ret (s.u64[0] + k) & 1
endfn

; a drop at frame position (x, y) with strength amp
fn lq_drop x:i64 y:i64 amp:i64
  lq_init()
  gx = clamp(x / 8, 2, LQ_W - 3)
  gy = clamp(y / 8, 2, LQ_H - 3)
  a = static LQA
  if lq_buf(0) == 1
    a = static LQB
  end
  c = gy * LQ_W + gx
  a.u32[c] = a.u32[c] - amp
  h = amp / 2
  a.u32[c - 1] = a.u32[c - 1] - h
  a.u32[c + 1] = a.u32[c + 1] - h
  a.u32[c - LQ_W] = a.u32[c - LQ_W] - h
  a.u32[c + LQ_W] = a.u32[c + LQ_W] - h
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
  lq_drop(x, y, 180)
endfn

; one step of the wave equation: cur holds the surface, old the one before and receives the next
fn lq_wave cur:buf old:buf
  for y 1 135
    r = y * LQ_W
    for x 1 240
      i = r + x
      n = cur.u32[i - 1] + cur.u32[i + 1] + cur.u32[i - LQ_W] + cur.u32[i + LQ_W]
      v = (n - 4 * LQ_BIAS) / 2 - (old.u32[i] - LQ_BIAS)
      v = v - v / 28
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

; surface height at every node: a domain-warped swell plus the ripples
fn lq_surface t:i64
  hb = static LQH
  w = static LQA
  if lq_buf(0) == 1
    w = static LQB
  end
  t1 = t / 24
  t2 = t / 37
  t3 = t / 53
  for y 0 LQ_H
    wy = fx_sin(y * 13 + t2) / 40
    for x 0 LQ_W
      i = y * LQ_W + x
      wx = fx_sin(x * 9 - t3) / 36
      v = fx_sin(x * 11 + wy + t1) / 3
      v += fx_sin(y * 17 + wx - t2) / 4
      v += fx_sin((x + y) * 6 + wx + wy + t3) / 2
      v += w.u32[i] - LQ_BIAS
      hb.u32[i] = v + LQ_BIAS
    end
  end
endfn

; colour of every node from the slope of the surface
fn lq_shade dark:i64
  hb = static LQH
  cb = static LQC
  p = static LQP
  for y 0 LQ_H
    up = 0 - LQ_W
    dn = LQ_W
    if y == 0
      up = 0
    end
    if y == 135
      dn = 0
    end
    for x 0 LQ_W
      i = y * LQ_W + x
      l = i - 1
      r = i + 1
      if x == 0
        l = i
      end
      if x == 240
        r = i
      end
      h = hb.u32[i] - LQ_BIAS
      gx = hb.u32[r] - hb.u32[l]
      gy = hb.u32[i + dn] - hb.u32[i + up]
      ; how steep the surface faces the light from the upper left
      face = 0 - gx - gy
      steep = gx * gx + gy * gy
      glow = (steep - 9000) / 220
      if glow < 0
        glow = 0
      end
      if glow > 256
        glow = 256
      end
      tone = clamp(128 + h / 16, 0, 256)
      c = 0
      base = 0
      film = p.u32[((h / 9) + gx / 2 - gy / 3) & 255]
      if dark != 0
        base = mix(0x08020a, 0x2c0713, tone)
        c = mix(base, film, glow * glow / 256 * glow / 330)
      else
        base = mix(0xfdf7f8, 0xf2ccd4, tone)
        c = mix(base, film, glow / 3)
      end
      if face > 120
        k = (face - 120) * (face - 120) / 260
        c = mix(c, 0xffffff, clamp(k, 0, 150))
      end
      cb.u32[i] = c
    end
  end
endfn

; scale the node colours up to the frame, two pixels at a time
fn lq_blit fb:buf
  cb = static LQC
  ln = static LQL
  for cy 0 135
    a = cy * LQ_W
    for yy 0 8
      f = yy * 32
      for x 0 LQ_W
        ln.u32[x] = mix(cb.u32[a + x], cb.u32[a + LQ_W + x], f)
      end
      o = (cy * 8 + yy) * 960
      for x 0 240
        c0 = ln.u32[x]
        c1 = ln.u32[x + 1]
        mid = ((c0 & 0xfefefe) >> 1) + ((c1 & 0xfefefe) >> 1)
        q0 = ((c0 & 0xfefefe) >> 1) + ((mid & 0xfefefe) >> 1)
        q1 = ((c1 & 0xfefefe) >> 1) + ((mid & 0xfefefe) >> 1)
        j = o + x * 4
        fb.u64[j] = c0 | (c0 << 32)
        fb.u64[j + 1] = q0 | (q0 << 32)
        fb.u64[j + 2] = mid | (mid << 32)
        fb.u64[j + 3] = q1 | (q1 << 32)
      end
    end
  end
endfn

; draw the liquid: ms is the motion clock (0 keeps it still), dark picks the theme
fn lq_draw fb:buf ms:i64 dark:i64
  lq_init()
  lq_palette()
  s = static LQS
  if ms != 0
    ; waves run on the clock, not on the frame rate (one step per 33 ms, at most 3 a frame)
    n = (ms - s.u64[5]) / 33
    if n > 3
      n = 3
    end
    if n > 0
      s.u64[5] = ms
      for k 0 n
        lq_step()
      end
      ; now and then a drop of its own
      st = s.u64[4]
      if st % 90 < n
        h = st * 2654435761
        lq_drop(120 + (h & 0x7ffff) % 1680, 80 + ((h >> 20) & 0x7ffff) % 920, 500)
      end
    end
  end
  lq_surface(ms)
  lq_shade(dark)
  lq_blit(fb)
endfn
