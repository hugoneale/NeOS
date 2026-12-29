; apps/alive.p: living colour (docs/LOOK.md, "Living colour").
; One accent colours the whole system: the room, the soda, the greys of every card and the writing take its hue, so any colour
; can be the colour of NeOS. Light and dark are two lights on the same room. And the colours follow the sound NeOS plays: while
; something sounds they grow stronger and fuller, and ebb again, never in a flash.
;   lc_tick      once a picture: the sound level (SYS_SNDLVL, from the kernel's mixer) to a smooth amount
;   lc_amt       that amount, 0..256; 0 in silence, with "Reduce motion", or when `pulse` is 0
;   lc_tint c    a colour of the Soda palette as it is under the accent in use (the same colour under the theme's own accent)
;   lc_acc       the accent as it is now: at rest what was chosen, fuller with sound, always readable under white writing
;   lc_grade     the wallpaper as it stands in the frame, turned to the accent, darkened for dark mode, fuller with sound
; Whole numbers only. Compact P-Type (lowered by `p op`).
; LCS cells: 0 level, followed quickly (x 256), 1 followed slowly (x 256), 2 the clock at the last step, 3 the amount now,
; 4 the accent the turn was worked out for (+ 1), 5 the turn of the hue in degrees, 6 how much of the chroma stays (256: all),
; 7 what the tables were made for, 8 the tables change something, 9 they darken, 10 the turn as the wallpaper needs it,
; 11 12 the hue of an accent of its own and which accent that was, 13 accent, light and theme at the last picture
static LCS 128
; colours already turned: 256 pairs of colour + 1 and what it became
static LCC 4096
; the accent for each of 33 amounts: accent + 1 and what it became
static LCA 528
; the wallpaper's tables: for red, green and blue 256 words that each hold what the value adds to the new red, green and blue;
; then how much light a pixel keeps in the dark, by how colourful it is and by how bright its weakest part is
static LCT 6144
static LCD 4096
const LC_BIAS 262144
; where no wish is kept: how strongly the colours follow the sound, of 100
const LC_PULSE 60

fn lcs k:i64 -> i64
  s = static LCS
  ret s.u64[k]
endfn

; the accent a theme comes with: under it nothing is turned
fn lc_home -> i64
  t = ss_get(S_THEME)
  if gget(G_STAGE) != ST_DESK
    t = 3
  end
  ret th_acc_n(th_data(t, 1))
endfn

; ---------------------------------------------------------------- the sound
fn lc_pulse -> i64
  if ss_get(S_REDUCE) != 0
    ret 0
  end
  ret lk_or(LK_PULSE, LC_PULSE)
endfn

fn lc_tick
  s = static LCS
  now = mo_clock()
  dt = now - s.u64[2]
  if dt == 0
    ret
  end
  s.u64[2] = now
  ; a picture that took long counts as 400 ms, so a slow machine follows the sound as well, in fewer steps
  n = 1
  if dt > 0
    n = clamp(dt / 8, 1, 50)
  end
  t = clamp(sys_get(SYS_SNDLVL), 0, 256) * lc_pulse() * 256 / 100
  e = s.u64[0]
  m = s.u64[1]
  for i 0 n
    ; steps of 8 ms: up in about an eighth of a second, down in about four tenths, and a slow swell under both
    if t > e
      e += (t - e + 15) / 16
    else
      e -= (e - t + 47) / 48
    end
    if e > m
      m += (e - m + 159) / 160
    else
      m -= (m - e + 159) / 160
    end
  end
  s.u64[0] = e
  s.u64[1] = m
  ; the last few steps are left out, so that silence is rest
  s.u64[3] = clamp((((e + m / 2) >> 8) - 4) * 256 / 252, 0, 256)
endfn

fn lc_amt -> i64
  s = static LCS
  ret s.u64[3]
endfn

; 1 once each time the accent, the light or the theme is another than at the last picture: the frame fades across (shell/ui.p)
fn lc_changed -> i64
  s = static LCS
  k = (th_acc0() | (ss_get(S_DARK) << 24) | (ss_get(S_THEME) << 25)) + 1
  was = s.u64[13]
  s.u64[13] = k
  if was == 0
    ret 0
  end
  if was == k
    ret 0
  end
  ret 1
endfn

; ---------------------------------------------------------------- the accent in every colour
; how far the accent in use stands from the theme's own: the turn of the hue and the share of the chroma
fn lc_sync
  s = static LCS
  a = th_acc0()
  h = lc_home()
  k = (a | (h << 24) | (imin(ss_get(S_DARK), 1) << 48)) + 1
  if s.u64[4] == k
    ret
  end
  s.u64[4] = k
  c = static LCC
  for i 0 512
    c.u64[i] = 0
  end
  s.u64[5] = 0
  s.u64[6] = 256
  s.u64[10] = 0
  if a == h
    ret
  end
  gn_lch(h)
  h0 = gns(2)
  c0 = imax(gns(1), 1)
  gn_lch(a)
  s.u64[5] = (gns(2) - h0 + 360) % 360
  s.u64[14] = gns(2)
  s.u64[6] = clamp(gns(1) * 256 / c0, 24, 400)
  if gns(1) < 12
    ; a grey accent has no hue of its own to turn to
    s.u64[5] = 0
  end
  s.u64[10] = lc_find()
endfn

; colours already turned are kept: key is the colour (+ 1, and bit 24 for writing)
fn lc_seen k:i64 -> i64
  t = static LCC
  i = hash(k & 4095, k >> 12) & 255
  for n 0 8
    j = ((i + n) & 255) * 2
    if t.u64[j] == k
      ret t.u64[j + 1]
    end
    if t.u64[j] == 0
      ret 0 - 1
    end
  end
  ret 0 - 1
endfn
fn lc_keep k:i64 v:i64
  t = static LCC
  i = hash(k & 4095, k >> 12) & 255
  for n 0 8
    j = ((i + n) & 255) * 2
    if t.u64[j] == 0
      t.u64[j] = k
      t.u64[j + 1] = v
      ret
    end
  end
  t.u64[i * 2] = k
  t.u64[i * 2 + 1] = v
endfn

fn lc_tint c:i64 -> i64
  lc_sync()
  s = static LCS
  if s.u64[5] == 0
    if s.u64[6] == 256
      ret c
    end
  end
  v = lc_seen(c + 1)
  if v >= 0
    ret v
  end
  gn_lch(c)
  hue = (gns(2) + s.u64[5]) % 360
  if ss_get(S_DARK) != 0
    if s.u64[5] != 0
      if gns(1) < 60
        ; dark glass and its lines are nearly grey and lie a little beside the theme's accent. Turned along they would lie as far
        ; beside the new one, and a blue desktop would have green glass: here they take the accent's own hue
        hue = s.u64[14]
      end
    end
  end
  v = gn_fit(gns(0), gns(1) * s.u64[6] / 256, hue)
  lc_keep(c + 1, v)
  ret v
endfn

; the same for writing that has to be read on bg: moved lighter or darker until it has 4.5 to 1 again
fn lc_ink c:i64 bg:i64 -> i64
  lc_sync()
  s = static LCS
  if s.u64[5] == 0
    if s.u64[6] == 256
      ret c
    end
  end
  v = lc_seen(c + 0x1000001)
  if v >= 0
    ret v
  end
  v = lc_tint(c)
  b = lc_tint(bg)
  if lk_contrast(v, b) < 45
    gn_lch(v)
    l = gns(0)
    ch = gns(1)
    h = gns(2)
    step = 0 - 8
    if lk_lum(b) < 2000
      step = 8
    end
    l = gn_read(l, ch, h, b, 45, step)
    v = gn_fit(l, ch, h)
  end
  lc_keep(c + 0x1000001, v)
  ret v
endfn

; the accent now
fn lc_acc -> i64
  a = th_acc0()
  e = lc_amt() >> 3
  if e == 0
    ret a
  end
  t = static LCA
  if t.u64[e * 2] == a + 1
    ret t.u64[e * 2 + 1]
  end
  gn_lch(a)
  h = gns(2)
  ch = gns(1) + gns(1) * e * 50 / 3200
  l = gns(0) + e
  l = gn_read(l, ch, h, 0xffffff, 46, 0 - 6)
  v = gn_fit(l, ch, h)
  if lk_contrast(0xffffff, v) < lk_contrast(0xffffff, a)
    if lk_contrast(0xffffff, v) < 45
      v = a
    end
  end
  t.u64[e * 2] = a + 1
  t.u64[e * 2 + 1] = v
  ret v
endfn

; ---------------------------------------------------------------- the wallpaper
; one entry of the matrix that turns the colours by d degrees around grey: keeps sat of 256 of the chroma and gain of 256 of the light
fn lc_m i:i64 d:i64 sat:i64 gain:i64 -> i64
  a = 1225
  b = 2871
  c = 691
  if i == 1
    a = 2404
    b = 0 - 2404
    c = 1351
  end
  if i == 2
    a = 467
    b = 0 - 467
    c = 0 - 2042
  end
  if i == 3
    b = 0 - 1225
    c = 0 - 1343
  end
  if i == 4
    a = 2404
    b = 1692
    c = 142
  end
  if i == 5
    a = 467
    b = 0 - 467
    c = 1202
  end
  if i == 6
    b = 0 - 1225
    c = 5106
  end
  if i == 7
    a = 2404
    b = 0 - 2404
    c = 0 - 4273
  end
  if i == 8
    a = 467
    b = 3629
    c = 0 - 832
  end
  ; 4096 is 1
  ret (a * gain + (b * gn_cos(d) + c * gn_sin(d)) / 4096 * sat) / 256
endfn

; colour c through that matrix
fn lc_turned c:i64 d:i64 -> i64
  r = (c >> 16) & 255
  g = (c >> 8) & 255
  b = c & 255
  x = clamp((lc_m(0, d, 256, 256) * r + lc_m(1, d, 256, 256) * g + lc_m(2, d, 256, 256) * b) / 4096, 0, 255)
  y = clamp((lc_m(3, d, 256, 256) * r + lc_m(4, d, 256, 256) * g + lc_m(5, d, 256, 256) * b) / 4096, 0, 255)
  z = clamp((lc_m(6, d, 256, 256) * r + lc_m(7, d, 256, 256) * g + lc_m(8, d, 256, 256) * b) / 4096, 0, 255)
  ret (x << 16) | (y << 8) | z
endfn

fn lc_hue_gap a:i64 b:i64 -> i64
  d = (a - b + 720) % 360
  if d > 180
    d = 360 - d
  end
  ret d
endfn

; the matrix turns in its own measure: the angle that brings the soda's red to the hue the accent asks for
fn lc_find -> i64
  s = static LCS
  if s.u64[5] == 0
    ret 0
  end
  gn_lch(0xf06e69)
  want = (gns(2) + s.u64[5]) % 360
  best = 0
  gap = 1000
  for i 0 60
    gn_lch(lc_turned(0xf06e69, i * 6))
    g = lc_hue_gap(gns(2), want)
    if g < gap
      gap = g
      best = i * 6
    end
  end
  b0 = best
  for i 0 11
    d = (b0 + i - 5 + 360) % 360
    gn_lch(lc_turned(0xf06e69, d))
    g = lc_hue_gap(gns(2), want)
    if g < gap
      gap = g
      best = d
    end
  end
  ret best
endfn

; which wallpaper stands behind the desktop: 0 one that keeps its own colours (stone, a grown look), 1 the lava, 2 the soda room
fn lc_wall -> i64
  t = ss_get(S_THEME)
  if gget(G_STAGE) != ST_DESK
    ret 2
  end
  if lk_or(LK_SCENE, 0) == 1
    ret 0
  end
  if t == 2
    ret 0
  end
  if t == 0
    ret 1
  end
  ret 2
endfn

; the tables for the wallpaper as it is wanted now
fn lc_tables
  lc_sync()
  s = static LCS
  w = lc_wall()
  am = lc_amt() >> 2
  d = 0
  sat = 256
  dk = 0
  if w != 0
    d = s.u64[10]
    sat = s.u64[6]
  end
  if w == 2
    dk = ss_get(S_DARK)
  end
  k = 1 + am + (d << 8) + (sat << 20) + (dk << 32) + (w << 34)
  if s.u64[7] == k
    ret
  end
  s.u64[7] = k
  ; the strip of glass is lit for the night where it is lit (shell/lava.p, lv_night): nothing is darkened here
  s.u64[9] = 0
  on = 1
  if am == 0
    if d == 0
      if sat == 256
        on = 0
      end
    end
  end
  s.u64[8] = on
  if on == 0
    ret
  end
  ; with sound the colour is fuller, up to nine tenths as much again, and a dark room glows a little
  gain = 256
  if dk != 0
    sat = sat + sat * am * 40 / 6400
    gain = 256 + am * 26 / 64
  else
    sat = sat + sat * am * 90 / 6400
  end
  t = static LCT
  for ch 0 3
    m0 = lc_m(ch, d, sat, gain)
    m1 = lc_m(3 + ch, d, sat, gain)
    m2 = lc_m(6 + ch, d, sat, gain)
    for v 0 256
      t.u64[ch * 256 + v] = ((m0 * v / 64 + LC_BIAS) << 42) | ((m1 * v / 64 + LC_BIAS) << 21) | (m2 * v / 64 + LC_BIAS)
    end
  end
  if dk != 0
    f = static LCD
    for v 0 256
      f.u64[v] = 26 + 230 * clamp(v - 20, 0, 110) / 110
      x = clamp(v - 240, 0, 15)
      f.u64[256 + v] = x * x * 256 / 225
    end
  end
endfn

; n pixels of the wallpaper in fb
fn lc_grade fb:buf n:i64
  lc_tables()
  s = static LCS
  if s.u64[8] == 0
    ret
  end
  t = static LCT
  o = LC_BIAS * 3
  if s.u64[9] != 0
    f = static LCD
    for i 0 n
      c = fb.u32[i]
      r = (c >> 16) & 255
      g = (c >> 8) & 255
      b = c & 255
      mx = r
      mn = r
      if g > mx
        mx = g
      end
      if b > mx
        mx = b
      end
      if g < mn
        mn = g
      end
      if b < mn
        mn = b
      end
      k = f.u64[mx - mn]
      q = f.u64[256 + mn]
      if q > k
        k = q
      end
      q = 256 - k
      r = (r * k + 10 * q) >> 8
      g = (g * k + 5 * q) >> 8
      b = (b * k + 9 * q) >> 8
      v = t.u64[r] + t.u64[256 + g] + t.u64[512 + b]
      r = (v >> 42) - o
      g = ((v >> 21) & 0x1fffff) - o
      b = (v & 0x1fffff) - o
      if r < 0
        r = 0
      end
      if g < 0
        g = 0
      end
      if b < 0
        b = 0
      end
      r = r >> 6
      g = g >> 6
      b = b >> 6
      if r > 255
        r = 255
      end
      if g > 255
        g = 255
      end
      if b > 255
        b = 255
      end
      fb.u32[i] = (c & 0xff000000) | (r << 16) | (g << 8) | b
    end
    ret
  end
  for i 0 n
    c = fb.u32[i]
    v = t.u64[(c >> 16) & 255] + t.u64[256 + ((c >> 8) & 255)] + t.u64[512 + (c & 255)]
    r = (v >> 42) - o
    g = ((v >> 21) & 0x1fffff) - o
    b = (v & 0x1fffff) - o
    if r < 0
      r = 0
    end
    if g < 0
      g = 0
    end
    if b < 0
      b = 0
    end
    r = r >> 6
    g = g >> 6
    b = b >> 6
    if r > 255
      r = 255
    end
    if g > 255
      g = 255
    end
    if b > 255
      b = 255
    end
    fb.u32[i] = (c & 0xff000000) | (r << 16) | (g << 8) | b
  end
endfn

; ---------------------------------------------------------------- choosing by hand (Settings)
; the accent of hue h: as strong as the screen shows, and dark enough for white writing
fn lc_hue_col h:i64 -> i64
  l = gn_read(620, 190, h, 0xffffff, 46, 0 - 6)
  ret gn_fit(l, 190, h)
endfn
; one value of the look, kept at once: what Settings changes needs no trial
fn lc_put k:i64 v:i64
  lk_begin()
  if lk_put(k, v) != 0
    if lk_go() == 0
      z = lk_keep()
    end
  end
endfn
fn lc_pick h:i64
  lc_put(LK_ACCENT, lc_hue_col(clamp(h, 0, 359)))
endfn
; the hue of the accent in use when it is one of its own, else -1 (one of the ten by number)
fn lc_hue -> i64
  a = lk(LK_ACCENT)
  if a < 0
    ret 0 - 1
  end
  s = static LCS
  if s.u64[12] != a + 1
    s.u64[12] = a + 1
    gn_lch(a)
    s.u64[11] = gns(2)
  end
  ret s.u64[11]
endfn
; the colours of the strip to choose from: 60 steps round the circle
static LCH 480
fn lc_strip i:i64 -> i64
  t = static LCH
  if t.u64[0] == 0
    for k 0 60
      t.u64[k] = gn_fit(660, 170, k * 6)
    end
  end
  ret t.u64[i]
endfn
