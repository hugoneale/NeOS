; soda.p: the soda in the glass of the Soda Fluid background. It part fills the tube and runs round it as a stream with a free
; surface: deep and slow in one place, shallow and quick in another, with waves that travel along it.
; For each of the two tubes (0 the knot, 1 the ribbon) a closed channel of 512 cells holds
;   depth   how full the tube is there, 0..1
;   flow    how much crosses to the next cell in a step
; and each step is the shallow water equations in the form with local inertia (Bates, Horritt and Fewtrell 2010):
;   flow <- (flow + depth (weight (surface here - surface there) + slope + push)) / (1 + friction |flow| / depth^2)
;   depth <- depth - what leaves + what enters, so the amount of soda is the same to the last bit
; A tube that is nearly full pushes back harder (a narrow slot on top, as in pipe flow), so no cell overfills.
; Along the tube the weight is taken much weaker than across it: at its true strength the soda would lie still in the two
; lowest bends. The surface in each cut of the tube is level, as weight has it (the table of tools/bake_knot.py).
; Whole numbers only: 65536 is one. Compact P-Type (lowered by `p op`).
const SD_N 512
const SD_MS 48
; depth and flow of the 1024 cells; SDT: for each cell the slope along (4096 is 1) and which way is up in its cut (two bytes);
; SDW: the flow while it is worked out. SDC cells: 0 started, 1 steps done
static SDH 8192
static SDQ 8192
static SDT 16384
static SDW 4096
static SDC 64
; The strip (tube 1) has a real surface: its soda is 512 x 32 columns that stand upright in every cut, side by side across the
; strip, and the shallow water equations run both along the strip and across it. So the soda sloshes from side to side, waves run
; in both directions. SDD depth of each column (65536 is the radius of the cut; column j of cut i
; at j * 512 + i), SDU what crosses to the next cut, SDV to the next column, SDX the same while it is worked out.
; SDJ, 2 cells a column: where its floor lies under the middle of the cut, and how much it holds. SDM: how strongly weight
; levels the soda across in each cut (of 256): the more upright the strip stands there, the narrower and quicker
const SD_NX 32
static SDD 131072
static SDU 131072
static SDV 131072
static SDX 131072
static SDJ 512
static SDM 4096

fn sd_start
  c = static SDC
  if c.u64[0] != 0
    ret
  end
  c.u64[0] = 1
  a = static ASSETS
  h = static SDH
  q = static SDQ
  t = static SDT
  p1 = lv_part(1) / 2
  p8 = lv_part(8) / 2
  for i 0 1024
    h.u64[i] = 36045 + (hash(i, 7) & 2047)
    q.u64[i] = 0
    t.u64[i * 2] = fl_i16(a, p1 + i * 4)
    uv = clamp(fl_i16(a, p8 + i * 2) * 127 / 4096 + 128, 1, 255)
    uw = clamp(fl_i16(a, p8 + i * 2 + 1) * 127 / 4096 + 128, 1, 255)
    t.u64[i * 2 + 1] = uv | (uw << 8)
  end
  jt = static SDJ
  m = static SDM
  dd = static SDD
  qu = static SDU
  qv = static SDV
  for j 0 SD_NX
    x = j * 4096 + 2048 - 65536
    r = isqrt(4294967296 - x * x)
    jt.u64[j * 2] = 0 - r
    jt.u64[j * 2 + 1] = r * 2
    for i 0 SD_N
      d = 6554 + r + (hash(i, j) & 1023)
      dd.u64[j * 512 + i] = clamp(d, 0, r * 2)
      qu.u64[j * 512 + i] = 0
      qv.u64[j * 512 + i] = 0
    end
  end
  for i 0 SD_N
    e = t.u64[(SD_N + i) * 2 + 1]
    ca = (e & 255) - 128
    cb = (e >> 8 & 255) - 128
    m.u64[i] = 26 + 230 * ca * ca / (ca * ca + cb * cb * 573 / 100 + 1)
  end
  ; let it find its run before it is seen
  for n 0 1200
    sd_step(0)
    sd_wide()
  end
endfn

; one step of tube ob
fn sd_step ob:i64
  c = static SDC
  h = static SDH
  q = static SDQ
  t = static SDT
  w = static SDW
  o = ob * SD_N
  n = c.u64[1]
  c.u64[1] = n + 1
  sw = lv_sin(n * 15)
  for i 0 SD_N
    j = (i + 1) & 511
    hi = h.u64[o + i]
    hj = h.u64[o + j]
    hf = imax(imax(hi, hj), 3277)
    ei = hi + imax(hi - 58982, 0) * 4
    ej = hj + imax(hj - 58982, 0) * 4
    sa = t.u64[(o + i) * 2]
    sb = t.u64[(o + j) * 2]
    s = (sa + sb) / 2
    ; the push that keeps it running swells and fades in two waves that wander round, and every place is jostled a little
    wave = lv_sin(i * 256 + n * 5)
    surge = 10066 + sw * wave / 2778
    jog = (hash(i + ob * 512, n) & 255) - 128
    f8 = (ei - ej) * 5243 / 256 + s * 629 / 256 + surge + jog * 24
    qa = q.u64[o + i]
    qv = qa + hf * f8 / 16777216
    r = iabs(qv) * 65536 / hf
    den = 65536 + r * 524 / hf
    w.u64[i] = qv * 65536 / den
  end
  for i 0 SD_N
    j = (i + 1) & 511
    p = (i + 511) & 511
    wa = w.u64[i]
    wb = w.u64[p]
    wc = w.u64[j]
    ; the stream rubs on itself, and no cell gives more than a quarter of what it holds in one step
    qv = wa + (wb + wc - wa * 2) * 12 / 100
    hi = h.u64[o + i]
    hj = h.u64[o + j]
    if qv > 0
      qv = imin(qv, imax(hi - 2621, 0) / 4)
    else
      qv = 0 - imin(0 - qv, imax(hj - 2621, 0) / 4)
    end
    q.u64[o + i] = qv
  end
  for i 0 SD_N
    p = (i + 511) & 511
    qa = q.u64[o + i]
    qb = q.u64[o + p]
    hi = h.u64[o + i]
    h.u64[o + i] = hi - qa + qb
  end
endfn

; one step of the strip's soda, along and across
; what pushes at cell i is the same in all rows side by side, so it is worked out once: 0 to 511 along the strip, 512 to 1023 across
static SDPU 8192
fn sd_push n:i64
  t = static SDT
  z = static SDPU
  sw = lv_sin(n * 15)
  for i 0 SD_N
    i1 = (i + 1) & 511
    sa = t.u64[(SD_N + i) * 2]
    sb = t.u64[(SD_N + i1) * 2]
    s = (sa + sb) / 2
    wave = lv_sin(i * 256 + n * 5)
    surge = 10066 + sw * wave / 2778
    ; the pump does not push evenly: here and there, for a moment, a little more or less. The soda carries that on as waves
    ja = (hash((i >> 3), n >> 3) & 255) - 128
    jb = (hash(((i >> 3) + 1 & 63), n >> 3) & 255) - 128
    jog = ja + (jb - ja) * (i & 7) / 8
    z.u64[i] = s * 629 / 256 + surge + jog * 1100
    ja = (hash((i >> 3), (n >> 3) + 77) & 255) - 128
    jb = (hash(((i >> 3) + 1 & 63), (n >> 3) + 77) & 255) - 128
    jog = ja + (jb - ja) * (i & 7) / 8
    z.u64[512 + i] = jog * 1000
  end
endfn
fn sd_wide
  c = static SDC
  d = static SDD
  u = static SDU
  v = static SDV
  x = static SDX
  jt = static SDJ
  m = static SDM
  n = c.u64[1]
  c.u64[1] = n + 1
  sd_push(n)
  z = static SDPU
  for j 0 SD_NX
    o = j * 512
    cap = jt.u64[j * 2 + 1] * 9 / 10
    for i 0 SD_N
      i1 = (i + 1) & 511
      di = d.u64[o + i]
      dj = d.u64[o + i1]
      hf = imax(di, dj)
      qv = 0
      if hf > 1300
        ei = di + imax(di - cap, 0) * 4
        ej = dj + imax(dj - cap, 0) * 4
        f8 = (ei - ej) * 10484 / 256 + z.u64[i]
        qa = u.u64[o + i]
        qv = qa + hf * f8 / 16777216
        r = iabs(qv) * 65536 / hf
        den = 65536 + r * 1048 / hf
        qv = qv * 65536 / den
      end
      x.u64[o + i] = qv
    end
    for i 0 SD_N
      i1 = (i + 1) & 511
      p = (i + 511) & 511
      wa = x.u64[o + i]
      wb = x.u64[o + p]
      wc = x.u64[o + i1]
      qv = wa + (wb + wc - wa * 2) * 12 / 100
      if qv > 0
        qv = imin(qv, d.u64[o + i] / 6)
      else
        qv = 0 - imin(0 - qv, d.u64[o + i1] / 6)
      end
      u.u64[o + i] = qv
    end
  end
  ; across: the surface of one column against the next, each on its own floor
  last = SD_NX - 1
  for j 0 last
    o = j * 512
    o1 = o + 512
    fa = jt.u64[j * 2]
    fb = jt.u64[j * 2 + 2]
    ca = jt.u64[j * 2 + 1] * 9 / 10
    cb = jt.u64[j * 2 + 3] * 9 / 10
    fm = imax(fa, fb)
    for i 0 SD_N
      da = d.u64[o + i]
      db = d.u64[o1 + i]
      ea = fa + da + imax(da - ca, 0) * 4
      eb = fb + db + imax(db - cb, 0) * 4
      hf = imax(fa + da, fb + db) - fm
      qv = 0
      if hf > 1300
        f8 = (ea - eb) * m.u64[i] * 24 / 256 + z.u64[512 + i]
        qa = v.u64[o + i]
        qv = qa + hf * f8 / 16777216
        r = iabs(qv) * 65536 / hf
        den = 65536 + r * 1048 / hf
        qv = qv * 65536 / den
        if qv > 0
          qv = imin(qv, da / 6)
        else
          qv = 0 - imin(0 - qv, db / 6)
        end
      end
      v.u64[o + i] = qv
    end
  end
  for j 0 SD_NX
    o = j * 512
    for i 0 SD_N
      p = (i + 511) & 511
      dn = d.u64[o + i] - u.u64[o + i] + u.u64[o + p]
      if j < last
        dn = dn - v.u64[o + i]
      end
      if j > 0
        dn = dn + v.u64[o - 512 + i]
      end
      d.u64[o + i] = dn
    end
  end
endfn

; how high the strip's soda stands at cell i where a place v w of the cut lies (all in 4096 to the glass), uv uw which way is up
fn sd_lev i:i64 v:i64 w:i64 uv:i64 uw:i64 -> i64
  d = static SDD
  jt = static SDJ
  xh = (v * uw - w * uv) / 127
  j = clamp((xh + 4096) / 256, 0, 31)
  ret (jt.u64[j * 2] + d.u64[j * 512 + i]) / 16
endfn


; the soda as picture k for the lamp: blue and green which way is up in the cut of the tube (across and deep), red how full it is
; (255 is full). The same in all 32 rows of a tube
fn sd_show k:i64
  jt = static SDJ
  dd = static SDD
  h = static SDH
  t = static SDT
  v = static FLV
  for ob 0 2
    for i 0 SD_N
      hi = h.u64[ob * SD_N + i]
      u = t.u64[(ob * SD_N + i) * 2 + 1]
      e = u | clamp(hi * 255 >> 16, 0, 255) << 16 | 255 << 24
      b = k * 32768 + ob * 16384 + i
      for r 0 32
        if ob == 1
          ; the strip: every row is one column, its surface in 16 bits (red the coarse part, the top byte the fine one)
          lev = clamp((jt.u64[r * 2] + dd.u64[r * 512 + i] + 65536) / 2, 0, 65535)
          e = u | (lev >> 8) << 16 | (lev & 255) << 24
        end
        v.u32[b + r * 512] = e
      end
    end
  end
endfn

; the soda at time ms: steps it when a picture is due, and says how far the newest picture is blended in (of 256)
fn sd_run ms:i64 -> i64
  c = static FLC
  if c.u64[0] == 0
    c.u64[0] = 1
    sd_start()
    sd_show(0)
    sd_show(1)
    c.u64[2] = ms
    c.u64[4] = ms
    c.u64[5] = SD_MS
    c.u64[6] = ms
    c.u64[7] = 3
  end
  if ms < c.u64[6]
    ; the clock was set back
    c.u64[2] = ms
    c.u64[4] = ms - SD_MS
  end
  if ms != c.u64[6]
    if ms >= c.u64[2]
      sd_step(0)
      sd_wide()
      k = c.u64[3] ^ 1
      sd_show(k)
      c.u64[3] = k
      c.u64[5] = clamp(ms - c.u64[4], SD_MS, 1000)
      c.u64[4] = ms
      c.u64[7] = c.u64[7] | (1 << k)
      d = c.u64[2] + SD_MS
      if d <= ms
        d = ms + SD_MS
      end
      c.u64[2] = d
    end
  end
  c.u64[6] = ms
  ret clamp((ms - c.u64[4]) * 256 / c.u64[5], 0, 256)
endfn

; ---------------------------------------------------------------- where a place in the tube shows on the screen
; The ways the lamp keeps (assets/knot.bin) say for every second pixel where its look enters the room of the soda. From them, for
; each cell along a tube: the pixel that shows its middle line, and how far a step across the tube moves on the screen. So a bubble
; is drawn where the bent light really shows it. SDP, 4 cells for each of 1024 cells: x y of the middle (16 is a pixel), x y of one
; whole radius across; all 0: not in sight. SDA: the sums they are made from
static SDP 32768
static SDA 57344
fn sd_places
  g = static LVK
  a = static SDA
  p = static SDP
  for i 0 7168
    a.u64[i] = 0
  end
  for y 0 LV_H
    for x 0 LV_W
      i = y * LV_W + x
      n = g.u32[LV_PX + i]
      if (n >> 24 & 127) != 0
        m = g.u32[i]
        o = ((n >> 31) * 512 + ((m & 0xffff) >> 7)) * 7
        v = (m >> 16 & 255) * 32 - 4080
        px = x * 2 + 1
        py = y * 2 + 1
        a.u64[o] = a.u64[o] + 1
        a.u64[o + 1] = a.u64[o + 1] + px
        a.u64[o + 2] = a.u64[o + 2] + py
        a.u64[o + 3] = a.u64[o + 3] + v
        a.u64[o + 4] = a.u64[o + 4] + px * v
        a.u64[o + 5] = a.u64[o + 5] + py * v
        a.u64[o + 6] = a.u64[o + 6] + v * v
      end
    end
  end
  for k 0 1024
    o = k * 7
    cnt = a.u64[o]
    for j 0 4
      p.u64[k * 4 + j] = 0
    end
    if cnt >= 12
      sx = a.u64[o + 1]
      sy = a.u64[o + 2]
      sv = a.u64[o + 3]
      sxv = a.u64[o + 4]
      syv = a.u64[o + 5]
      svv = a.u64[o + 6]
      vm = sv / cnt
      var = svv - sv * vm
      if var > cnt * 400000
        kx = (sxv - sx * vm) * 65536 / var
        ky = (syv - sy * vm) * 65536 / var
        p.u64[k * 4] = sx * 16 / cnt - vm * kx / 4096
        p.u64[k * 4 + 1] = sy * 16 / cnt - vm * ky / 4096
        p.u64[k * 4 + 2] = kx
        p.u64[k * 4 + 3] = ky
      end
    end
  end
endfn
