; ground.p: writing that can be read on glass, whatever is behind it. What is behind a sheet of glass is never one colour, so Lattice keeps the
; darkest and the lightest it can be, one channel at a time, and lays every sheet over both. Brightness only grows with each channel, so what
; reads on both ends reads on everything between: the contrast is worked out before anything is drawn, not hoped for (docs/LATTICE.md).
; The ratio is WCAG 2's, times 100; 450 for writing, 300 for the parts of a control. Compact P-Type (lowered by `p op`).
static GDG 16            ; the ground: its darkest, its lightest
; how bright each value of a channel is, 0 to 65535: the curve of sRGB
static GDL hex 0000140028003c005000630077008b009f00b300c700db00f10008012001390154016f018c01ab01ca01eb010e02320257027d02a502ce02f902250353038203b303e50318044d048404bc04f60432056f05ad05ed052f067306b806fe0647079107dd072a087a08ca081d097209c809200a790ad50a320b910bf20b550cba0c200d880df20d5e0ecc0e3c0fae0f211097100e11881103128012001381130414891410159a152516b2164117d3176618fb1893192c1ac81a661b061ca71c4c1df21d9a1e441ff11fa02050210422b92270232a24e524a32564262627eb27b1287b29462a142be32bb62c8a2d612e3a2f1530f230d231b43299338034693555364237333825391a3a123b0b3c073d063e073f0a4010411842234330443f45514665477c489549b14acf4bf04c134e394f61508c51b952e9531b5550568757c158fe593d5b7e5cc25d095f52609e61ed623e649165e86640689c69fa6a5b6cbe6d246f8d70f8716673d7744a76c0773979b47a327cb37d377fbd804682d1835f85f08684881b8ab48b508def8e90903592dc9386953297e298949a499c019ebb9f79a139a3fca4c2a68ba856aa25acf6adcaafa1b17bb357b537b719b9ffbae7bcd2bec0c0b1c2a5c49cc695c892ca91cc94ce99d0a1d2add4bbd6ccd8e0daf7dc11df2ee14ee371e597e7c0e9eceb1bee4df082f2baf4f5f633f974fbb8fdffff

fn gnd_set lo:i64 hi:i64
  g = static GDG
  g.u64[0] = lo
  g.u64[1] = hi
endfn
fn gnd_lo -> i64
  g = static GDG
  ret g.u64[0]
endfn
fn gnd_hi -> i64
  g = static GDG
  ret g.u64[1]
endfn
; the ground also holds colour c: for measuring a picture place by place
fn gnd_add c:i64
  lo = gnd_lo()
  hi = gnd_hi()
  a = 0
  b = 0
  s = 16
  while s >= 0
    v = (c >> s) & 255
    x = (lo >> s) & 255
    if v < x
      x = v
    end
    y = (hi >> s) & 255
    if v > y
      y = v
    end
    a |= x << s
    b |= y << s
    s -= 8
  end
  gnd_set(a, b)
endfn
; colour c behind a sheet of tint, a of 256; up: rounded up
fn gnd_mix c:i64 tint:i64 a:i64 up:i64 -> i64
  out = 0
  s = 16
  while s >= 0
    v = (((c >> s) & 255) * (256 - a) + ((tint >> s) & 255) * a + up * 255) >> 8
    out |= v << s
    s -= 8
  end
  ret out
endfn
fn gnd_layer tint:i64 a:i64
  gnd_set(gnd_mix(gnd_lo(), tint, a, 0), gnd_mix(gnd_hi(), tint, a, 1))
endfn
; 0 to 655350000
fn gnd_lum c:i64 -> i64
  t = static GDL
  ret t.u16[(c >> 16) & 255] * 2126 + t.u16[(c >> 8) & 255] * 7152 + t.u16[c & 255] * 722
endfn
; how well ink reads on c, times 100
fn gnd_on ink:i64 c:i64 -> i64
  a = gnd_lum(ink) + 32767500
  b = gnd_lum(c) + 32767500
  if a < b
    ret b * 100 / a
  end
  ret a * 100 / b
endfn
; how well ink reads where the ground is worst for it
fn gnd_ratio ink:i64 -> i64
  a = gnd_lum(ink)
  if a >= gnd_lum(gnd_lo())
    if a <= gnd_lum(gnd_hi())
      ret 100
    end
    ret gnd_on(ink, gnd_hi())
  end
  ret gnd_on(ink, gnd_lo())
endfn
; what a sheet of tint has to be at least (of 256), so that ink reads on it at want: as clear as it can be and no clearer. 257: even solid it does not
fn gnd_need tint:i64 ink:i64 want:i64 -> i64
  lo = gnd_lo()
  hi = gnd_hi()
  a = 0
  b = 257
  while a < b
    m = (a + b) / 2
    gnd_set(lo, hi)
    gnd_layer(tint, m)
    if gnd_ratio(ink) >= want
      b = m
    else
      a = m + 1
    end
    if m == 256
      if a > m
        break
      end
    end
  end
  gnd_set(lo, hi)
  ret a
endfn
; ink as it has to be to read on the ground at want: itself when it does, or moved towards black or white no further than needed
fn gnd_ink ink:i64 want:i64 -> i64
  if gnd_ratio(ink) >= want
    ret ink
  end
  to = 0
  if gnd_ratio(0xffffff) > gnd_ratio(0)
    to = 0xffffff
  end
  for k 1 17
    c = gnd_mix(ink, to, k * 16, 0)
    if gnd_ratio(c) >= want
      ret c
    end
  end
  ret to
endfn

; the ground is what stands in the picture now at x, y, w wide and h high (side by side << 32 | the first): each place of 32 pixels as the
; blur will see it, which is its middle colour and not its brightest dot
fn gnd_under fb:buf row:i64 x:i64 y:i64 wh:i64
  w = wh >> 32
  h = wh & 0xffffffff
  note = rp_on()
  key = 0
  at = (x << 48) ^ (y << 32) ^ w ^ (h << 16)
  if note != 0
    ; what stands there has not been painted yet: it was measured before, or it is painted now
    key = rp_sum(x, y, w, h)
    if rp_known(key, at) != 0
      ret
    end
    rp_show(x, y, w, h)
  end
  gnd_set(0xffffff, 0)
  cy = 0
  while cy < h
    cx = 0
    while cx < w
      r = 0
      g = 0
      b = 0
      n = 0
      dy = 4
      while dy < 32
        if cy + dy < h
          p = (y + cy + dy) * row + x + cx
          dx = 4
          while dx < 32
            if cx + dx < w
              c = fb.u32[p + dx]
              r += (c >> 16) & 255
              g += (c >> 8) & 255
              b += c & 255
              n += 1
            end
            dx += 8
          end
        end
        dy += 8
      end
      if n > 0
        gnd_add((r / n) << 16 | (g / n) << 8 | (b / n))
      end
      cx += 32
    end
    cy += 32
  end
  if note != 0
    rp_learn(key, at)
  end
endfn
