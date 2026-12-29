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
; in both directions and a burst bubble leaves a ring. SDD depth of each column (65536 is the radius of the cut; column j of cut i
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
fn sd_wide
  c = static SDC
  t = static SDT
  d = static SDD
  u = static SDU
  v = static SDV
  x = static SDX
  jt = static SDJ
  m = static SDM
  n = c.u64[1]
  c.u64[1] = n + 1
  sw = lv_sin(n * 15)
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
        sa = t.u64[(SD_N + i) * 2]
        sb = t.u64[(SD_N + i1) * 2]
        s = (sa + sb) / 2
        wave = lv_sin(i * 256 + n * 5)
        surge = 10066 + sw * wave / 2778
        ; the pump does not push evenly: here and there, for a moment, a little more or less. The soda carries that on as waves
        ja = (hash((i >> 3), n >> 3) & 255) - 128
        jb = (hash(((i >> 3) + 1 & 63), n >> 3) & 255) - 128
        jog = ja + (jb - ja) * (i & 7) / 8
        f8 = (ei - ej) * 10484 / 256 + s * 629 / 256 + surge + jog * 1100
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
        ja = (hash((i >> 3), (n >> 3) + 77) & 255) - 128
        jb = (hash(((i >> 3) + 1 & 63), (n >> 3) + 77) & 255) - 128
        jog = ja + (jb - ja) * (i & 7) / 8
        f8 = (ea - eb) * m.u64[i] * 24 / 256 + jog * 1000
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

; a burst bubble at cell i, column j, lets the soda fall in where it was: a hollow, and the same amount in a ring round it
fn sd_ring i:i64 j:i64 a:i64
  d = static SDD
  if j < 1
    ret
  end
  if j > 30
    ret
  end
  p = j * 512 + i
  l = j * 512 + ((i + 511) & 511)
  r = j * 512 + ((i + 1) & 511)
  a = imin(a, d.u64[p] / 2) / 4 * 4
  d.u64[p] = d.u64[p] - a
  d.u64[l] = d.u64[l] + a / 4
  d.u64[r] = d.u64[r] + a / 4
  d.u64[p - 512] = d.u64[p - 512] + a / 4
  d.u64[p + 512] = d.u64[p + 512] + a / 4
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
      sd_bubbles()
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

; ---------------------------------------------------------------- bubbles
; Gas comes out of soda at fixed places on the glass, as in a real glass: each place sends a string of bubbles. A bubble rises to
; the surface in the cut of the tube and along the tube where it climbs, is carried by the stream, wavers from side to side as it
; rises, joins a bubble it touches (the volumes add), rests under the surface for a moment and bursts.
; SDB, 8 cells a bubble: 0 the tube + 1 (0: none), 1 place along (65536 the whole tube, << 8), 2 3 place in the cut (4096 is the
; glass of the room), 4 radius (the same measure), 5 angle of its wavering, 6 steps under the surface, 7 spare
; SDS, 2 cells a place: when it sends next (in steps), and where it is (tube << 16 | cell)
const SD_NB 96
const SD_NS 22
static SDB 6144
static SDS 512

; the soda at cell i of tube ob: how high its surface lies in the cut (-4096..4096), and which way is up (two bytes << 16)
fn sd_at ob:i64 i:i64 -> i64
  h = static SDH
  t = static SDT
  hi = h.u64[ob * SD_N + i]
  ret (clamp(hi / 8, 0, 8192) + 4096) | t.u64[(ob * SD_N + i) * 2 + 1] << 16
endfn

fn sd_bubbles
  dd = static SDD
  fu = static SDU
  c = static SDC
  b = static SDB
  s = static SDS
  h = static SDH
  q = static SDQ
  t = static SDT
  n = c.u64[1]
  if c.u64[2] == 0
    c.u64[2] = 1
    for k 0 SD_NS
      ob = 0
      m5 = k - k / 5 * 5
      if m5 == 4
        ob = 1
      end
      s.u64[k * 2] = hash(k, 3) & 63
      s.u64[k * 2 + 1] = ob << 16 | (hash(k, 11) & 511)
    end
  end
  ; the places send
  for k 0 SD_NS
    if n >= s.u64[k * 2]
      s.u64[k * 2] = n + 4 + (hash(k, n) & 15)
      ob = s.u64[k * 2 + 1] >> 16
      i = s.u64[k * 2 + 1] & 511
      e = sd_at(ob, i)
      lev = (e & 0xffff) - 8192
      if ob == 1
        lev = sd_lev(i, 0, 0, 0, 127)
      end
      if lev > 0 - 2400
        for j 0 SD_NB
          if b.u64[j * 8] == 0
            uv = (e >> 16 & 255) - 128
            uw = (e >> 24 & 255) - 128
            r = hash(n, k)
            r = 170 + (r & 255) * (r >> 8 & 255) / 105
            b.u64[j * 8] = ob + 1
            b.u64[j * 8 + 1] = (i * 128 + 64) << 8
            b.u64[j * 8 + 2] = 0 - uv * 28
            b.u64[j * 8 + 3] = 0 - uw * 28
            b.u64[j * 8 + 4] = r
            b.u64[j * 8 + 5] = hash(j, n) & 65535
            b.u64[j * 8 + 6] = 0
            break
          end
        end
      end
    end
  end
  for j 0 SD_NB
    o = j * 8
    if b.u64[o] != 0
      ob = b.u64[o] - 1
      u = b.u64[o + 1]
      v = b.u64[o + 2]
      w = b.u64[o + 3]
      r = b.u64[o + 4]
      i = (u >> 15) & 511
      e = sd_at(ob, i)
      lev = (e & 0xffff) - 8192
      uv = (e >> 16 & 255) - 128
      uw = (e >> 24 & 255) - 128
      ; along the tube: with the stream, and up the slope
      hi = imax(h.u64[ob * SD_N + i], 3277)
      qa = q.u64[ob * SD_N + i]
      col = clamp(((v * uw - w * uv) / 127 + 4096) / 256, 0, 31)
      if ob == 1
        ; the strip: the soda of the column it is in
        lev = sd_lev(i, v, w, uv, uw)
        hi = imax(dd.u64[col * 512 + i], 3277)
        qa = fu.u64[col * 512 + i]
      end
      sl = t.u64[(ob * SD_N + i) * 2]
      rise = 15 + r / 16
      u = u + qa * 32768 / hi - sl * rise / 3
      b.u64[o + 1] = u & 0xffffff
      ; in the cut: up, wavering across
      a = (b.u64[o + 5] + 1500 + r * 2) & 65535
      b.u64[o + 5] = a
      wav = lv_sin(a) * (10 + r / 24) / 4096
      v = v + (uv * rise - uw * wav) / 127
      w = w + (uw * rise + uv * wav) / 127
      ; the glass holds it
      d = isqrt(v * v + w * w)
      m = 4096 - r
      if d > m
        v = v * m / d
        w = w * m / d
      end
      ; the surface holds it for a moment, and then it bursts
      top = (v * uv + w * uw) / 127 + r / 2
      if top >= lev
        v = v - uv * (top - lev) / 127
        w = w - uw * (top - lev) / 127
        b.u64[o + 6] = b.u64[o + 6] + 1
        if b.u64[o + 6] > 6 + r / 40
          b.u64[o] = 0
          if ob == 1
            sd_ring(i, col, r * 20)
          end
        end
        if lev < 0 - 3600
          b.u64[o] = 0
        end
      end
      b.u64[o + 2] = v
      b.u64[o + 3] = w
    end
  end
  ; two that touch become one
  for j 0 SD_NB
    o = j * 8
    if b.u64[o] != 0
      k0 = j + 1
      for k k0 SD_NB
        p = k * 8
        if b.u64[p] == b.u64[o]
          ua = b.u64[o + 1]
          ub = b.u64[p + 1]
          du = ((ua - ub + 0x800000) & 0xffffff) - 0x800000
          du = du / 64
          va = b.u64[o + 2]
          vb = b.u64[p + 2]
          wa = b.u64[o + 3]
          wb = b.u64[p + 3]
          ra = b.u64[o + 4]
          rb = b.u64[p + 4]
          dv = va - vb
          dw = wa - wb
          lim = ra + rb
          if iabs(du) < lim
            if du * du + dv * dv + dw * dw < lim * lim
              big = imax(ra, rb)
              sml = imin(ra, rb)
              b.u64[o + 4] = imin(big + sml * sml / big * sml / big / 3, 1100)
              if rb > ra
                b.u64[o + 1] = ub
                b.u64[o + 2] = vb
                b.u64[o + 3] = wb
              end
              b.u64[p] = 0
            end
          end
        end
      end
    end
  end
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
