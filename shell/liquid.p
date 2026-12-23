; liquid.p: the water over the still wallpapers (Lava clean, Liquid marble gold): a real wave simulation that the pointer
; drags and drops into, on a grid 8 px wide and 4 px tall. The stone or satin is seen through it.
; Compact P-Type (lowered by `p op`). Uses fx.p (mix, hash).
const LQ_W 241
const LQ_H 271
const LQ_N 65311
const LQ_BIAS 1048576
static LQA 261244
static LQB 261244
static LQS 64
; LQS cells: 0 which buffer is current, 1 ready, 2 last wake x, 3 last wake y, 4 steps taken, 5 last clock,
; 7 calm: how fast it settles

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
