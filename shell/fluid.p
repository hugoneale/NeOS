; fluid.p: the lava in the glass, as a flow that is worked out and not drawn. Each of the two tubes is a closed channel
; of 512 cells along and 32 across, holding two liquids that do not mix:
;   heat      warms the lava at the lowest places and cools it at the highest; hot lava is lighter than the clear liquid
;   weight    pulls along the tube as the glass really lies (the pull table of tools/bake_knot.py)
;   surface   tension rounds the lava off and joins drops that touch (Cahn-Hilliard, which keeps the amount exactly)
;   flow      slow and thick: weight and tension against the friction of the glass and of the liquid itself. The flow is
;             kept as a stream function, so that nothing is squeezed: what enters a cell also leaves it
; Whole numbers only. 65536 is one (one cell and one step for speeds). Compact P-Type (lowered by `p op`).
; how strong the weight is (128 is 1), the tension (128 is 1), how fast the lava runs down its tension (65536 is 1, .04 the most
; that stays steady) and how fast the heat goes in (4096 is 1)
const FL_G 144
const FL_ST 900
const FL_MO 1500
const FL_KH 30
const FL_KD 256
const FL_PU 20000
const FL_NU 512
const FL_S 34
; a field is 512 rows of 34 numbers of 8 bytes: cells 1..32, and 0 and 33 as the wall
const FL_F 17408
; the fields of a tube: lava, warmth, tension, stream, its goal, turning force (raw, smoothed once and twice), flow along and across
const FL_P 0
const FL_T 17408
const FL_M 34816
const FL_Y 52224
const FL_Q 69632
const FL_W 87040
const FL_A 104448
const FL_B 121856
const FL_X 139264
const FL_Z 156672
const FL_TUBE 174080
static FLU 2785280
; for each row of the two tubes: pull along, pull across, heat, height (16 bits each, 4096 is one)
static FLG 8192
; steps done so far, for each tube
static FLN 16
; the lamp is never the same for long: the current along the tube swells and fades over FL_TP steps, and the warm places grow
; hotter and cooler in turn, a wave that wanders along the tube in FL_TH steps
const FL_TP 1700
const FL_TH 1100

; a round wave: x goes round once in 65536; -4096 to 4096
fn fl_wave x:i64 -> i64
  x = x & 65535
  h = x & 32767
  y = h * (32768 - h) >> 16
  if x > 32767
    ret 0 - y
  end
  ret y
endfn

fn fl_i16 b:buf i:i64 -> i64
  ret sar(b.u16[i] << 48, 48)
endfn

; the walls take the value beside them (k 1) or nothing (k 0)
fn fl_walls o:i64 k:i64
  f = static FLU
  for i 0 FL_NU
    f.u64[o] = f.u64[o + 1] * k
    f.u64[o + 33] = f.u64[o + 32] * k
    o = o + FL_S
  end
endfn

; the tension at each cell: what the two liquids would gain by parting, less the bend of the surface between them
fn fl_tension o:i64
  f = static FLU
  for i 0 FL_NU
    c = o + i * FL_S
    n = o + ((i + 1) & 511) * FL_S
    p = o + ((i - 1) & 511) * FL_S
    ; lava does not cling to glass: the wall counts as clear liquid
    b = 0
    a = f.u64[c + 1]
    for j 1 33
      e = f.u64[c + j + 1]
      if j == 32
        e = 0
      end
      x = clamp(a, -32768, 98304)
      l = f.u64[n + j] + f.u64[p + j] + b + e - a * 4
      f.u64[c + FL_M + j] = sar(sar(x * (x - 65536), 16) * (x * 2 - 65536), 16) - sar(l * 3, 2)
      b = a
      a = e
    end
  end
endfn

; the force on each cell side, and from it how hard the liquid is turned at each corner
fn fl_force o:i64 g:i64
  f = static FLU
  t = static FLG
  for i 0 FL_NU
    c = o + i * FL_S
    n = o + ((i + 1) & 511) * FL_S
    gu = fl_i16(t, g + i * 4) + fl_i16(t, g + ((i + 1) & 511) * 4)
    gv = fl_i16(t, g + i * 4 + 1)
    for j 1 33
      a = f.u64[c + j]
      r = sar(a * (65536 - f.u64[c + FL_T + j] * 2), 16)
      b = f.u64[n + j]
      s = sar(b * (65536 - f.u64[n + FL_T + j] * 2), 16)
      m = f.u64[c + FL_M + j]
      f.u64[c + FL_X + j] = sar((r + s) * gu * FL_G, 21) + sar((m + f.u64[n + FL_M + j]) * (b - a) * FL_ST, 24)
      if j != 32
        b = f.u64[c + j + 1]
        s = sar(b * (65536 - f.u64[c + FL_T + j + 1] * 2), 16)
        f.u64[c + FL_Z + j] = sar((r + s) * gv * FL_G, 20) + sar((m + f.u64[c + FL_M + j + 1]) * (b - a) * FL_ST, 24)
      end
    end
  end
  for i 0 FL_NU
    c = o + i * FL_S
    n = o + ((i + 1) & 511) * FL_S
    for j 1 32
      f.u64[c + FL_W + j] = f.u64[c + FL_X + j + 1] - f.u64[c + FL_X + j] - f.u64[n + FL_Z + j] + f.u64[c + FL_Z + j]
    end
  end
endfn

; one round of (1 - 5 bend) y = x: friction inside the liquid smooths the force. Every other corner, then the rest
fn fl_smooth x:i64 y:i64
  f = static FLU
  for h 0 2
    for i 0 FL_NU
      c = y + i * FL_S
      n = y + ((i + 1) & 511) * FL_S
      p = y + ((i - 1) & 511) * FL_S
      d = x - y
      j = 1 + ((i + h) & 1)
      while j < 32
        e = f.u64[c + j]
        s = f.u64[n + j] + f.u64[p + j] + f.u64[c + j - 1] + f.u64[c + j + 1]
        f.u64[c + j] = e + sar((f.u64[c + d + j] + s * 5 - e * 21) * 4775, 16)
        j = j + 2
      end
    end
  end
endfn

; one round of bend y = x: the stream function whose turning is x
fn fl_stream x:i64 y:i64
  f = static FLU
  for h 0 2
    for i 0 FL_NU
      c = y + i * FL_S
      n = y + ((i + 1) & 511) * FL_S
      p = y + ((i - 1) & 511) * FL_S
      d = x - y
      j = 1 + ((i + h) & 1)
      while j < 32
        e = f.u64[c + j]
        s = f.u64[n + j] + f.u64[p + j] + f.u64[c + j - 1] + f.u64[c + j + 1]
        f.u64[c + j] = e + sar((s - e * 4 - f.u64[c + d + j]) * 475, 10)
        j = j + 2
      end
    end
  end
endfn

; the stream follows its goal, and the whole loop turns when one side is heavier. Gives the fastest flow
fn fl_flow o:i64 pu:i64 -> i64
  f = static FLU
  m = 0
  for i 0 FL_NU
    c = o + FL_X + i * FL_S
    for j 1 33
      m = m + f.u64[c + j]
    end
  end
  ; a third of the mean force, for each of the 32 cells across
  m = sar(m * 23, 20) + pu
  top = 0
  for i 0 FL_NU
    c = o + FL_Y + i * FL_S
    p = o + FL_Y + ((i - 1) & 511) * FL_S
    for j 0 33
      q = 0
      if j != 0
        if j != 32
          q = f.u64[c + FL_Q - FL_Y + j]
        end
      end
      e = f.u64[c + j]
      e = e + sar(q + m * j - e, 2)
      f.u64[c + j] = e
      if j != 0
        top = imax(top, iabs(e - f.u64[c + j - 1]))
      end
      if i != 0
        top = imax(top, iabs(e - f.u64[p + j]))
      end
    end
  end
  ret top
endfn

; the slope to carry a cell with: none at a top, never past the neighbours (van Leer)
fn fl_slope a:i64 b:i64 -> i64
  if a > 0
    if b > 0
      ret imin(imin(a, b) * 2, (a + b) >> 1)
    end
    ret 0
  end
  if b < 0
    ret imax(imax(a, b) * 2, sar(a + b, 1))
  end
  ret 0
endfn

; what crosses from each row of cells to the next. a: the field, d: share of a step (of 4096), mo: how fast it also runs
; down its own tension
fn fl_along o:i64 a:i64 d:i64 mo:i64
  f = static FLU
  for i 0 FL_NU
    c = a + i * FL_S
    n = a + ((i + 1) & 511) * FL_S
    k = a + ((i - 1) & 511) * FL_S
    l = a + ((i + 2) & 511) * FL_S
    r = o + i * FL_S
    m = o + FL_M + ((i + 1) & 511) * FL_S
    q = f.u64[r + FL_Y]
    for j 1 33
      v = f.u64[r + FL_Y + j]
      e = v
      v = sar((v - q) * d, 12)
      q = e
      x = f.u64[c + j]
      e = f.u64[n + j]
      z = 0
      if v > 0
        z = x + sar(fl_slope(x - f.u64[k + j], e - x) * (65536 - v), 17)
      else
        z = e - sar(fl_slope(e - x, f.u64[l + j] - e) * (65536 + v), 17)
      end
      f.u64[r + FL_X + j] = sar(v * z - (f.u64[m + j] - f.u64[r + FL_M + j]) * mo, 16)
    end
  end
endfn
; and from each cell to the one beside it
fn fl_across o:i64 a:i64 d:i64 mo:i64
  f = static FLU
  for i 0 FL_NU
    c = a + i * FL_S
    r = o + i * FL_S
    y = o + FL_Y + ((i - 1) & 511) * FL_S
    x = f.u64[c + 1]
    t = f.u64[r + FL_M + 1]
    s = 0
    for j 1 32
      v = sar((f.u64[y + j] - f.u64[r + FL_Y + j]) * d, 12)
      e = f.u64[c + j + 1]
      w = fl_slope(e - x, f.u64[c + j + 2] - e)
      z = 0
      if v > 0
        z = x + sar(s * (65536 - v), 17)
      else
        z = e - sar(w * (65536 + v), 17)
      end
      q = f.u64[r + FL_M + j + 1]
      f.u64[r + FL_Z + j] = sar(v * z - (q - t) * mo, 16)
      t = q
      s = w
      x = e
    end
    f.u64[r + FL_Z + 32] = 0
  end
endfn
; carry a field with the flow: what leaves one cell is what enters the next, to the last bit
fn fl_carry o:i64 a:i64 d:i64 mo:i64
  f = static FLU
  a = a + o
  fl_walls(a, 1)
  fl_along(o, a, d, mo)
  fl_across(o, a, d, mo)
  for i 0 FL_NU
    c = i * FL_S
    p = ((i - 1) & 511) * FL_S + o + FL_X
    n = a + c
    c = c + o
    b = 0
    for j 1 33
      e = f.u64[c + FL_Z + j]
      f.u64[n + j] = f.u64[n + j] - f.u64[c + FL_X + j] + f.u64[p + j] - e + b
      b = e
    end
  end
endfn

; warmth spreads, comes in at the bottom and leaves at the top
fn fl_heat o:i64 g:i64 d:i64 w0:i64
  f = static FLU
  t = static FLG
  fl_walls(o, 1)
  for i 0 FL_NU
    c = o + i * FL_S
    n = o + ((i + 1) & 511) * FL_S
    h = fl_i16(t, g + i * 4 + 2)
    w = 0
    if h > 0
      w = 65536
    end
    ; .03 a step at full heat
    h = iabs(h) * d * FL_KH >> 24
    h = h * (5120 + fl_wave(i * 384 - w0)) >> 12
    b = f.u64[c]
    e = f.u64[c + 1]
    for j 1 33
      a = e
      e = f.u64[c + j + 1]
      l = b + e + f.u64[n + j] * 2 - a * 4
      b = a
      f.u64[c + j] = a + sar(l * d * FL_KD, 24) + sar((w - a) * h, 12)
    end
  end
endfn

; one step of one tube (0 the knot, 1 the ribbon)
fn fl_step ob:i64
  o = ob * FL_TUBE
  g = ob * 2048
  fl_tension(o)
  fl_force(o, g)
  for k 0 2
    fl_smooth(o + FL_W, o + FL_A)
  end
  for k 0 2
    fl_smooth(o + FL_A, o + FL_B)
  end
  for k 0 6
    fl_stream(o + FL_B, o + FL_Q)
  end
  q = static FLN
  s = q.u64[ob]
  q.u64[ob] = s + 1
  v = fl_flow(o, FL_PU + (FL_PU * fl_wave(s * 65536 / FL_TP + ob * 20000) / 8192))
  ; never further than .4 of a cell in a step
  d = 4096
  if v > 26214
    d = 107374182 / v
  end
  fl_carry(o, FL_P, d, FL_MO * d >> 12)
  fl_carry(o, FL_T, d, 0)
  fl_heat(o + FL_T, g, d, s * 65536 / FL_TH)
endfn

; ---------------------------------------------------------------- the lava over time
; what is shown: for the last two steps a picture of 512 x 64 cells, the knot above the ribbon. Blue green red bytes: red and
; green are the high and low byte of the thickness (16384 is full), blue is the warmth
static FLV 262144
; cells: 0 started, 1 part of the step to do next (0 none), 2 when the next step is due, 3 which picture is the newest,
; 4 when it was shown, 5 ms between it and the one before, 6 the clock at the last call, 7 pictures the 3D card has not got yet (bit 0, 1)
static FLC 64
; ms from step to step. A step is 1.5 ms for each tube on a processor of 2020, and never two of them in one picture unless
; pictures come slowly; so a slow machine shows slower lava, not a slower desktop
const FL_MS 50

; make picture k from the lava of tube ob: smoothed a little, so that its edge is round and not made of cells
fn fl_show ob:i64 k:i64
  f = static FLU
  o = ob * FL_TUBE
  x = o + FL_X
  z = o + FL_Z
  for i 0 FL_F
    f.u64[x + i] = f.u64[o + i]
  end
  for r 0 4
    for i 0 FL_NU
      c = x + i * FL_S
      n = x + ((i + 1) & 511) * FL_S
      p = x + ((i - 1) & 511) * FL_S
      e = z + i * FL_S
      for j 1 33
        f.u64[e + j] = f.u64[p + j] + f.u64[c + j] * 2 + f.u64[n + j]
      end
    end
    fl_walls(z, 1)
    for i 0 FL_NU
      c = x + i * FL_S
      e = z + i * FL_S
      a = f.u64[e]
      b = f.u64[e + 1]
      for j 1 33
        n = f.u64[e + j + 1]
        f.u64[c + j] = sar(a + b * 2 + n + 8, 4)
        a = b
        b = n
      end
    end
  end
  v = static FLV
  k = k * 32768 + ob * 16384
  for i 0 FL_NU
    c = i * FL_S + 1
    e = o + FL_T + c
    c = c + x
    for j 0 32
      t = clamp(sar(f.u64[c + j], 2), 0, 65535)
      v.u32[k + j * 512 + i] = t << 8 | clamp(sar(f.u64[e + j], 8), 0, 255) | 0xff000000
    end
  end
endfn

; begin: b holds the pull table at byte pull, and at byte start a moment of a lamp that has been on for a while:
; lava and warmth of each tube, 16 bits a cell, 16384 is one
fn fl_start b:buf pull:i64 start:i64
  g = static FLG
  f = static FLU
  for i 0 1024
    g.u64[i] = b.u64[pull / 8 + i]
  end
  k = len(f) / 8
  for i 0 k
    f.u64[i] = 0
  end
  k = start / 2
  for t 0 4
    o = (t >> 1) * FL_TUBE + (t & 1) * FL_F
    for i 0 FL_NU
      for j 1 33
        f.u64[o + j] = fl_i16(b, k) << 2
        k = k + 1
      end
      o = o + FL_S
    end
  end
  for t 0 4
    fl_show(t & 1, t >> 1)
  end
  c = static FLC
  for i 0 8
    c.u64[i] = 0
  end
  n = static FLN
  n.u64[0] = 0
  n.u64[1] = 0
  c.u64[0] = 1
  c.u64[5] = FL_MS
  c.u64[7] = 3
endfn

; bring the lava to the time ms, a part of a step at a time. Gives how far the newest picture has to be blended in (of 256)
fn fl_run ms:i64 -> i64
  c = static FLC
  n = 1
  if ms - c.u64[6] > 25
    n = 3
  end
  if ms == c.u64[6]
    ; no time has passed: nothing moves
    n = 0
  end
  if ms < c.u64[6]
    ; the clock was set back
    c.u64[2] = ms
    c.u64[4] = ms - FL_MS
  end
  c.u64[6] = ms
  for i 0 n
    s = c.u64[1]
    if s == 0
      if ms >= c.u64[2]
        s = 1
        d = c.u64[2] + FL_MS
        if d <= ms
          d = ms + FL_MS
        end
        c.u64[2] = d
      end
    end
    if s == 3
      k = c.u64[3] ^ 1
      fl_show(0, k)
      fl_show(1, k)
      c.u64[3] = k
      c.u64[5] = clamp(ms - c.u64[4], FL_MS, 1000)
      c.u64[4] = ms
      c.u64[7] = c.u64[7] | (1 << k)
      c.u64[1] = 0
    else
      if s != 0
        fl_step(s - 1)
        c.u64[1] = s + 1
      end
    end
  end
  ret clamp((ms - c.u64[4]) * 256 / c.u64[5], 0, 256)
endfn
