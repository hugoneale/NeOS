; lava.p: the background of the Lava plasma theme: an infinity knot and a ribbon of clear glass, with lava moving inside.
; shell/fluid.p works out how the lava flows. What the glass does to light is worked out by following rays through it
; (gpu/logo.py). With a 3D card that happens here, as fine as the screen, and the lava is lit on the card for every picture.
; Without one, assets/knot.bin (tools/bake_knot.py) brings the same glass, made by the same rays, for 1920 x 1080 and the way
; every second pixel looks through the lava, each way. lv_draw lights the same lava along those ways, half of them for
; each picture in turn: the lava moves about a pixel meanwhile.
; Compact P-Type (lowered by `p op`). Angles: 65536 is one turn. Places and strengths: 4096 is 1.
const LV_W 960
const LV_H 540
const LV_PX 518400
const LV_B 7
; the soda's edge is this soft (16384 is the room's radius): the ways of the baked glass are a little rough there
const LV_SOFT 700
; and the bright line where the surface meets the glass is this wide
const LV_RIM 520
static LVK 8294400
static LVS 8294400
; LVN: the glass with air in it (1920 x 1080), shown where no soda lies behind the glass
static LVN 8294400
static LVR 2073600
static LVL 2073600
static LVI 2073600
static LVX 8640
static LVF 131072
static LVT 9728
static LVB 256
static LVC 256
; LVM: the finished picture before it moves, and a row to spare. LVE: how far each column of the screen moves, and how free it is.
; LVG: first and last place in each row that the moving glass can reach. LVU: shares of two pixels for each 1/256 between them
static LVM 8302080
; LVD: the same in the colours of the moment (apps/alive.p), for a card: LVM stays as it was lit
static LVD 8294400
static LVE 30720
static LVG 8640
static LVU 512
; LVK: two ways through the lava of two pictures each (960 x 540). LVS: backdrop and glass without lava, ready made; top byte:
; how much of the pixel is glass (3 bits) and the share of its light that comes from in front of the lava (5 bits).
; LVR: the lava as last lit, 960 x 540, top byte: how much green and blue it takes. LVL: the same, mixed with its neighbours where a way breaks off.
; LVI: numbers of the pixels with lava, in four lots. LVX: first and last of them in each row. LVF: the lava between its last two
; steps, 32 bits a cell: thickness (16384 is full), warmth on top. LVT: tables. LVB: bubbles (x, y, radius).
; LVC cells: 0 everything is ready, 1 the lot to light next, 2 the clock at the last picture, 3 is 4 once a picture with a stopped clock is complete, 4..8 where the lots start,
; 9 place in the packed numbers (half bytes), 10 place in the glass runs, 11 pixels left of this one, 12 its value,
; 13 whether the next picture lights (1) or lays over (0)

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
  ret sd_run(ms)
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
; the room at night (1) or by day (0): the pictures of the glass are taken out again when it changes
fn lv_night n:i64
  c = static LVC
  if c.u64[15] != n
    ; also on a slow machine, where the clock of the wallpaper stands still and no picture would be due
    sc_fresh()
  end
  c.u64[15] = n
endfn
fn lv_still
  c = static LVC
  if c.u64[0] != 0
    if c.u64[14] == c.u64[15]
      ret
    end
    ; another light: all of it once more, also with a stopped clock, and a card gets the new picture
    c.u64[3] = 0
    gq_set(26, 1)
  end
  c.u64[0] = 1
  c.u64[14] = c.u64[15]
  night = c.u64[14]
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
  ; soda holds back green and blue six times as strongly as red: of 255, how much red is lost where h of them is
  k = 0
  for h 0 256
    while 255 - t.u16[4096 + k] < h
      if k == 511
        break
      end
      k = k + 1
    end
    t.u16[4608 + h] = 255 - t.u16[4096 + k * 11 / 68]
  end
  g = static LVK
  s = static LVS
  dry = static LVN
  lv_tint(0xff5a4e, 420)
  if night != 0
    ; the glass as it is path traced in the room at night, lit from behind
    lv_unpack(10, s, (1920 << 16) | 1080, 0)
    lv_unpack(11, g, (1920 << 16) | 1080, 0)
    lv_unpack(12, dry, (1920 << 16) | 1080, 0)
  else
    lv_unpack(2, s, (1920 << 16) | 1080, 0)
    lv_unpack(3, g, (1920 << 16) | 1080, 0)
    lv_unpack(9, dry, (1920 << 16) | 1080, 0)
  end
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
        s.u32[k] = (62016 + 2611 * v / 65536 + n) >> 8 << 16 | (53530 + 8486 * v / 65536 + n) >> 8 << 8 | (52877 + 8486 * v / 65536 + n) >> 8
        if night != 0
          ; the same room at night: the soft light is a dim glow on a dark wall, in the hue of the soda so that both turn together
          s.u32[k] = (3584 + 5632 * v / 65536 + n) >> 8 << 16 | (2560 + 3840 * v / 65536 + n) >> 8 << 8 | (2688 + 4032 * v / 65536 + n) >> 8
        end
      end
    end
  end
  for k 0 4
    lv_way(k)
  end
  lv_lots()
  lv_reach()
  sd_places()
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
    h = q & 0xffff
    ; the level in 16 bits: red the coarse part, the top byte the fine one
    d = (((p >> 16 & 255) << 8 | p >> 24) * z + ((q >> 16 & 255) << 8 | q >> 24) * x) >> 10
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
  ; which way is up: two bytes, each between its two cells
  h = (a >> 16 & 255) * (128 - fx) + (b >> 16 & 255) * fx
  e = (a >> 24) * (128 - fx) + (b >> 24) * fx
  ret (t >> 14) | (h >> 7) << 16 | (e >> 7) << 24
endfn

; the lava on one way: m n as in assets/knot.bin. Colour as it adds to the picture, and on top how much green and blue is lost of what lies behind
fn lv_at m:i64 n:i64 -> i64
  t = static LVT
  ob = n >> 31
  u = m & 0xffff
  v = (m >> 16 & 255) * 32 - 4080
  w = m >> 24
  w = w * 16
  ; the soda's surface is level in the cut of the tube, so how deep a place lies under it changes evenly along the short way
  ; through the room: the two ends say how much of the way is soda. f: under the surface by so much (16384 is the room's radius)
  ; the soda's surface: in every cut the columns of soda stand side by side (shell/soda.p), so a place is under the surface by
  ; the height of its column less its own height. Four places along the short way through the room, and straight between them:
  ; f under the surface by so much (16384 is the room's radius)
  wq = (w - 2040) * 2
  v1 = (n >> 8 & 255) * 32 - 4080
  w1 = ((n >> 16 & 255) * 16 - 2040) * 2
  du = ((n & 255) - 127) * 129
  c = lv_look(ob, u, 0)
  ua = (c >> 16 & 255) - 128
  wa = (c >> 24 & 255) - 128
  c = lv_look(ob, (u + du) & 0xffff, 0)
  ub = (c >> 16 & 255) - 128
  wb = (c >> 24 & 255) - 128
  got = 0
  shine = 0
  fa = 0
  sa = 0
  deep = 0
  rim = 0
  for k 0 4
    uu = (u + du * k / 3) & 0xffff
    vv = v + (v1 - v) * k / 3
    ww = wq + (w1 - wq) * k / 3
    uv = ua + (ub - ua) * k / 3
    uw = wa + (wb - wa) * k / 3
    c = lv_look(ob, uu, (vv * uw - ww * uv) / 127)
    f = (c & 0xffff) * 2 - 16384 - (vv * uv + ww * uw) * 4 / 127
    sb = clamp(f + LV_SOFT, 0, LV_SOFT * 2)
    deep = deep + clamp(f, 0, 12000)
    if k == 0
      rim = imax(LV_RIM - iabs(f), 0) * 3
    end
    if k == 3
      rim = rim + imax(LV_RIM - iabs(f), 0)
    end
    if k > 0
      sm = clamp((fa + f) / 2 + LV_SOFT, 0, LV_SOFT * 2)
      got = got + (sa + sm * 4 + sb) * 27307 / (LV_SOFT * 12)
      if fa > 0
        if f <= 0
          shine = shine + imin(imin(fa, 0 - f), 512) * 20 / 512
        end
      else
        if f > 0
          ; the look meets the surface from above: the light of the room lies on it
          shine = shine + imin(imin(f, 0 - fa), 512) * 34 / 512
        end
      end
    end
    sa = sb
    fa = f
  end
  shine = imin(shine, 40)
  if got < 400
    ret 0
  end
  ; how much light is lost over the way, by the soda's colour (lv_tint): h says how long the way is, 255 is opaque
  l = got * (n >> 24 & 127) * 2 / 5
  q = static LVQ
  h = imin(l * 68 / 1064960, 511) / 2
  a = q.u16[h]
  b = q.u16[256 + h]
  e = q.u16[512 + h]
  ; the light soda sends itself, in its own colour, after the roll-off of bright light. The room's light comes in through the
  ; surface, so soda just under it is bright and the depths are darker: 316 of 256 at the top, 190 far below
  own = 316 - deep * 126 / 48000
  ; where the surface meets the glass it climbs a little and catches the light: a fine bright line, the nearer wall the brighter
  shine = shine + rim * 26 / LV_RIM
  cc = static LVC
  if cc.u64[14] != 0
    ; at night the room gives the soda little light to send on; what it shows comes through it from the lamp behind
    own = own * 70 / 256
    shine = shine / 3
  end
  shine = imin(shine, 110)
  r = (q.u16[768] * a * own >> 16) + shine
  g = (q.u16[769] * b * own >> 16) + (shine * (510 - b) * 242 >> 17)
  bb = (q.u16[770] * e * own >> 16) + (shine * (510 - e) * 240 >> 17)
  ret imax(h, 1) << 24 | imin(r, 255) << 16 | imin(g, 255) << 8 | imin(bb, 255)
endfn
; The soda's colour and strength, for any accent and for sound to play on: rgb the colour (the default coral is 0xff6b5d),
; strength how strongly it colours the light (256 as designed). Its brightest part passes soda almost freely, the others are held
; back the more the weaker they are in the colour: that is how a dye works (Beer and Lambert). LVQ: for a way of length h (0..255)
; how much red, green and blue it takes of 255, then the colour of the soda's own light
static LVQ 2048
fn lv_tint rgb:i64 strength:i64
  q = static LVQ
  r = rgb >> 16 & 255
  g = rgb >> 8 & 255
  b = rgb & 255
  top = imax(imax(r, g), imax(b, 1))
  r = r * 255 / top
  g = g * 255 / top
  b = b * 255 / top
  low = 255 - imin(imin(r, g), b)
  low = imax(low, 1)
  for c 0 3
    v = r
    if c == 1
      v = g
    end
    if c == 2
      v = b
    end
    rate = (11 + (255 - v) * 57 / low) * strength / 256
    q.u16[768 + c] = v * 184 / 255
    for h 0 256
      q.u16[c * 256 + h] = 255 - (lv_fade(imin(h * 2 * rate / 68 * 128, 65536)) * 255 >> 16)
    end
  end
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
      v = lv_add(v & 0xffffff, lv_dim(n & 0xffffff, h, 32)) | imin(h + (n >> 24), 255) << 24
    end
    r.u32[i] = v
  end
endfn
; the light of pixel i mixed with the eight around it, k pixels away: 4 of its own, 2 of each beside, 1 of each corner, of 16
fn lv_soft i:i64 k:i64 -> i64
  r = static LVR
  x = 0
  y = 0
  i = clamp(i, LV_W * 2 + 2, LV_PX - LV_W * 2 - 3)
  for dy 0 3
    o = i + (dy - 1) * k * LV_W
    wy = 2 - iabs(dy - 1)
    a = r.u32[o - k]
    b = r.u32[o]
    c = r.u32[o + k]
    x = x + ((a & 0xff00ff) + (b & 0xff00ff) * 2 + (c & 0xff00ff)) * wy
    y = y + ((a >> 8 & 0xff00ff) + (b >> 8 & 0xff00ff) * 2 + (c >> 8 & 0xff00ff)) * wy
  end
  ret (x >> 4 & 0xff00ff) | (y >> 4 & 0xff00ff) << 8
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
    ; a quarter of its own light, an eighth of each neighbour beside it and a sixteenth of each at a corner: no stairs
    v = lv_soft(i, 1)
    if b0 != 0
      ; where the look breaks off the ways are rough: the same again from two pixels away, and half of each
      n = lv_soft(i, 2)
      v = ((v & 0xff00ff) + (n & 0xff00ff) >> 1 & 0xff00ff) | ((v >> 8 & 0xff00ff) + (n >> 8 & 0xff00ff) >> 1 & 0xff00ff) << 8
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
  q = static LVQ
  r = 8160 - q.u16[h] * k
  g = 8160 - q.u16[256 + h] * k
  b = 8160 - q.u16[512 + h] * k
  ret ((s >> 16) * r >> 13) << 16 | ((s >> 8 & 255) * g >> 13) << 8 | (s & 255) * b >> 13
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

; what the moving picture needs: a first copy without lava, and how far the glass reaches in each row. No place moves more than 32 pixels
fn lv_reach
  dry = static LVN
  s = static LVS
  m = static LVM
  g = static LVG
  w = static LVU
  for i 0 256
    w.u16[i] = (i * i * (768 - i * 2) / 65536 + i) / 2
  end
  for y 0 1080
    g.u64[y] = 1920 << 32
  end
  for y 0 1080
    a = 1920
    b = 0
    o = y * 1920
    for x 0 1920
      v = s.u32[o + x]
      m.u32[o + x] = v & 0xffffff
      if v >> 29 != 0
        m.u32[o + x] = dry.u32[o + x] & 0xffffff
      end
      if v >> 24 != 0
        a = imin(a, x)
        b = x
      end
    end
    if a <= b
      a = imax(a - 32, 0)
      b = imin(b + 33, 1920)
      y0 = imax(y - 32, 0)
      y1 = imin(y + 33, 1080)
      for k y0 y1
        g.u64[k] = imin(g.u64[k] >> 32, a) << 32 | imax(g.u64[k] & 0xffff, b)
      end
    end
  end
  for x 0 1920
    m.u32[2073600 + x] = m.u32[2071680 + x]
  end
endfn

; the lamp on the screen. A new picture of it is worked out only when shell/scene.p says one is due; otherwise the last one is laid
; back. The bubbles are small and drift in every frame
fn lv_draw fb:buf ms:i64
  if sc_due(ms) != 0
    lv_paint(fb, ms)
    sc_keep(fb)
  else
    sc_back(fb)
  end
endfn
; lights the soda into the kept picture (LVM); 1 when the picture is another now
fn lv_work ms:i64 -> i64
  c = static LVC
  n = 4
  lay = 1
  old = c.u64[0]
  if c.u64[14] != c.u64[15]
    ; day has become night or the other way round: all the soda is lit again at once, as in the first picture
    old = 0
  end
  if old != 0
    if ms == c.u64[2]
      ; the clock stands still: all of it once more, after that the picture is right as it is
      n = 4 - c.u64[3]
      lay = n
      c.u64[3] = 4
    else
      c.u64[3] = 0
      ; one picture lights half of the lava, the next lays it over the glass; the floating goes on in each. A slow machine
      ; does both each time, so that the lava does not trail behind
      n = c.u64[13] * 2
      lay = 1 - c.u64[13]
      c.u64[13] = lay
      if ms - c.u64[2] > 60
        n = 2
        lay = 1
      end
    end
  end
  lv_still()
  c.u64[2] = ms
  x = lv_flow(ms)
  if n != 0
    lv_cells(x)
  end
  for i 0 n
    lv_light_lot((c.u64[1] + i) & 3)
  end
  for i 0 n
    lv_mix_lot((c.u64[1] + i) & 3)
  end
  c.u64[1] = (c.u64[1] + n) & 3
  if lay != 0
    for y 0 1080
      lv_row(y)
    end
    mm = static LVM
    lv_bubbles(mm, 0)
  end
  ret lay
endfn
; the lava as it stands, over the picture of backdrop and glass
fn lv_paint fb:buf ms:i64
  lv_work(ms)
  lv_sway(fb, ms)
endfn
; the lava in row y of the kept picture; the rest of the row stays as it is
fn lv_row y:i64
  r = static LVX
  ; two rows of ways around this one, and how far between them
  q = imax(y - 1, 0)
  f = (q & 1) * 2 + 1
  q = imin(q >> 1, 538)
  a = imin(r.u64[q] >> 32, r.u64[q + 1] >> 32)
  b = imax(r.u64[q] & 0xffff, r.u64[q + 1] & 0xffff) + 1
  if a >= b
    ret
  end
  a = a - 1
  ; ways a..b: pixels 2a + 1 .. 2b of the painting lie between them
  x0 = clamp(a * 2 + 1, 0, 1920)
  x1 = clamp(b * 2 + 1, x0, 1920)
  lv_span(y * 1920, x0 | (x1 << 16) | (f << 32), q * LV_W)
endfn

; ---------------------------------------------------------------- the glass floats
; Glass and lava hang in a thick liquid: long waves run through them and the whole turns a little, each at its own pace, so that no
; moment comes back. gpu/logo.py (sway) has the same field for a card: SWAY and SWAY_EDGE there are the numbers here.
; the angle of wave k at time ms, 65536 is once round
fn lv_phase k:i64 ms:i64 -> i64
  t = 11300
  if k == 1
    t = 8300
  end
  if k == 2
    t = 13700
  end
  ret (ms * 65536 / t + k * 9000) & 65535
endfn
; and the turn, 1/65536 of a radian
fn lv_turn ms:i64 -> i64
  ret (lv_sin(ms * 65536 / 17900) * 3 + lv_sin(ms * 65536 / 41300) * 2) * 917 / 20480
endfn
; how far a point d pixels from the edge of the screen may move, of 256
fn lv_hold d:i64 -> i64
  d = clamp(d, 0, 240)
  ret d * d * (720 - d * 2) / 54000
endfn
; the picture as it has moved, onto the screen
fn lv_sway fb:buf ms:i64
  m = static LVM
  e = static LVE
  g = static LVG
  W = gget(G_W)
  H = gget(G_H)
  ox = (1920 - W) / 2
  oy = (1080 - H) / 2
  p1 = lv_phase(1, ms)
  p2 = lv_phase(2, ms)
  t = lv_turn(ms)
  for x 0 W
    ; how far this column goes down, in 1/256 of a pixel, and how free it is
    k = x + ox - 960
    h = lv_hold(imin(x, W - 1 - x))
    a = lv_sin(p1 + k * 65536 / 1250) * 13 / 16 + lv_sin(p2 + k * 65536 / 700) * 6 / 16 + t * k / 256
    ; the glass stands still: only the soda moves
    a = 0
    e.u64[x] = a * h
    e.u64[1920 + x] = h
  end
  p1 = lv_phase(0, ms)
  for y 0 H
    k = y + oy - 540
    h = lv_hold(imin(y, H - 1 - y))
    a = (lv_sin(p1 + k * 65536 / 1400) * 9 / 16 - t * k / 256) * h / 256
    a = 0
    o = (y + oy) * 1920 + ox
    d = y * W
    k = g.u64[y + oy]
    x0 = clamp((k >> 32) - ox, 0, W)
    x1 = clamp((k & 0xffff) - ox, x0, W)
    for x 0 x0
      fb.u32[d + x] = m.u32[o + x]
    end
    for x x1 W
      fb.u32[d + x] = m.u32[o + x]
    end
    lv_float(fb, d, o * 256, x0 | (x1 << 16) | (h << 32), a)
  end
endfn
; pixels x0..x1 of a row: each a mix of the four that lie around the place it shows, a little sharper than a straight one
fn lv_float fb:buf d:i64 o:i64 span:i64 a:i64
  m = static LVM
  e = static LVE
  w = static LVU
  x0 = span & 0xffff
  x1 = span >> 16 & 0xffff
  h = span >> 32
  o = o >> 8
  last = 0 - 9
  q = 0
  s = 0
  for x x0 x1
    u = x * 256 + sar(a * e.u64[1920 + x], 8)
    v = sar(e.u64[x] * h, 16)
    k = o + sar(v, 8) * 1920 + (u >> 8)
    v = w.u16[v & 255]
    u = w.u16[u & 255]
    ; red, green and blue apart, with room to add. The right pair is mostly the left pair of the next pixel
    p = q
    r = s
    if k != last + 1
      p = m.u32[k]
      p = (p & 0xff00ff) | (p & 0xff00) << 24
      r = m.u32[k + 1920]
      r = (r & 0xff00ff) | (r & 0xff00) << 24
    end
    q = m.u32[k + 1]
    q = (q & 0xff00ff) | (q & 0xff00) << 24
    s = m.u32[k + 1921]
    s = (s & 0xff00ff) | (s & 0xff00) << 24
    last = k
    z = u * v >> 8
    p = p * (256 - u - v + z) + q * (u - z) + r * (v - z) + s * z + 0x8000800080
    fb.u32[d + x] = (p >> 8 & 0xff00ff) | (p >> 32 & 0xff00)
  end
endfn
fn lv_span o:i64 span:i64 q:i64
  dry = static LVN
  m = static LVM
  s = static LVS
  l = static LVL
  x0 = span & 0xffff
  x1 = span >> 16 & 0xffff
  f = span >> 32
  k = imax(x0 - 1, 0) >> 1
  hi = lv_quart(l.u32[q + k], l.u32[q + LV_W + k], f)
  lo = lv_quart(l.u32[q + k + 1], l.u32[q + LV_W + k + 1], f)
  for x x0 x1
    h = imax(x - 1, 0)
    if h >> 1 != k
      k = h >> 1
      hi = lo
      lo = 0
      if k < 959
        lo = lv_quart(l.u32[q + k + 1], l.u32[q + LV_W + k + 1], f)
      end
    end
    v = s.u32[o + x]
    if v >> 29 != 0
      ; glass: with air in it where the look meets no soda, and the more as soda bends the light the more soda it passes
      wet = 0
      if (hi | lo) != 0
        lit = lv_quart(hi, lo, (h & 1) * 2 + 1)
        wet = imin((lit >> 24) * 18, 256)
        ; towards the very edge of the strip, where a pixel is only partly glass, it is the glass wall: less soda shows there
        cov = v >> 29
        wet = wet * cov * cov / 49
        if wet != 0
          v = lv_over(v, lit)
        end
      end
      v = mix(dry.u32[o + x] & 0xffffff, v & 0xffffff, wet)
    end
    m.u32[o + x] = v & 0xffffff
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

; the bubbles in the soda (shell/soda.p), into the kept picture m before it floats: each a small ball of gas, darker at its rim
; where the look glances off it, with the lamp of the room as a glint
fn lv_bubbles m:buf card:i64
  c = static SDB
  p = static SDP
  g = static LVK
  for j 0 SD_NB
    o = j * 8
    if c.u64[o] != 0
      ob = c.u64[o] - 1
      u = c.u64[o + 1]
      v = c.u64[o + 2]
      rr = c.u64[o + 4]
      i = ob * 512 + (u >> 15 & 511)
      k = ob * 512 + ((u >> 15) + 1 & 511)
      f = u >> 7 & 255
      if p.u64[i * 4 + 2] * p.u64[i * 4 + 2] + p.u64[i * 4 + 3] * p.u64[i * 4 + 3] != 0
        ax = p.u64[i * 4]
        ay = p.u64[i * 4 + 1]
        kx = p.u64[i * 4 + 2]
        ky = p.u64[i * 4 + 3]
        bx = p.u64[k * 4]
        by = p.u64[k * 4 + 1]
        if p.u64[k * 4 + 2] * p.u64[k * 4 + 2] + p.u64[k * 4 + 3] * p.u64[k * 4 + 3] != 0
          if iabs(bx - ax) + iabs(by - ay) < 640
            ax = ax + (bx - ax) * f / 256
            ay = ay + (by - ay) * f / 256
          end
        end
        cx = ax + v * kx / 4096
        cy = ay + v * ky / 4096
        r = clamp(isqrt(kx * kx + ky * ky) * rr / 4096, 20, 240)
        ; in sight only where the look at its middle enters this tube near this place
        hx = clamp(cx / 32, 0, LV_W - 1)
        hy = clamp(cy / 32, 0, LV_H - 1)
        n = g.u32[LV_PX + hy * LV_W + hx]
        mm = g.u32[hy * LV_W + hx]
        du = ((mm & 0xffff) - (u >> 8) + 32768 & 0xffff) - 32768
        if (n >> 24 & 127) != 0
          if n >> 31 == ob
            if iabs(du) < 2600
              if card != 0
                ; a card draws them itself, over the glass: middle in quarters of a pixel of this screen
                gq_bubble(cx / 4 - (1920 - gget(G_W)) * 2, cy / 4 - (1080 - gget(G_H)) * 2, imax((r + 8) / 16, 2))
              else
                lv_bubble(m, cx, cy, r)
              end
            end
          end
        end
      end
    end
  end
endfn
; one bubble: middle and radius, 16 is a pixel
fn lv_bubble m:buf cx:i64 cy:i64 r:i64
  g = static LVK
  ya = clamp((cy - r) / 16 - 1, 0, 1080)
  yb = clamp((cy + r) / 16 + 2, ya, 1080)
  xa = clamp((cx - r) / 16 - 1, 0, 1920)
  xb = clamp((cx + r) / 16 + 2, xa, 1920)
  for y ya yb
    ny = (y * 16 + 8 - cy) * 4096 / r
    for x xa xb
      nx = (x * 16 + 8 - cx) * 4096 / r
      d = (nx * nx + ny * ny) >> 12
      if d < 4096
        ; only on pixels that look into the room
        if (g.u32[LV_PX + (y >> 1) * LV_W + (x >> 1)] >> 24 & 127) != 0
          k = y * 1920 + x
          e = m.u32[k]
          ; a ball of gas in soda, as the light really goes (soda 1.34, gas 1): a look that meets it at the share d of its
          ; radius (squared, 4096 is the rim) passes through while 1.34 times the sine of its angle stays under 1, and comes out
          ; turned away from the middle, the more the nearer the rim: the gas is a lens that spreads the light, so the ball
          ; shows what lies behind it small and upright. Past that share (.557) the look is thrown back whole, as from a
          ; mirror: the outer ring shows the room, bright where it looks up and dark where it looks down into the soda
          q = e
          if d < 2281
            t = d * 4096 / 2281
            t = t * t >> 12
            far = 2867 + (t * t >> 12) * 3
            sx = clamp(x + nx * r / 4096 * far / 65536, 0, 1919)
            sy = clamp(y + ny * r / 4096 * far / 65536, 0, 1079)
            q = m.u32[sy * 1920 + sx]
            ; a little of the light is thrown back at the skin on the way in and out, more towards the ring
            q = mix(q, 0xfff6f3, 20 + (t * 90 >> 12))
          else
            ; the mirror ring: which way the look goes after it, up (4096) or down
            rho = isqrt(d * 4096)
            up = 0 - ny * 4096 / imax(rho, 1)
            turn = isqrt(imax(4096 - d, 0) * 4096)
            up = up * turn / 4096 * 2
            q = mix(e, 0x9a3c38, 150)
            if up > 0
              q = mix(q, 0xffffff, imin(up * 250 / 4096, 250))
            end
          end
          ; the lamp of the room, small and sharp on the skin
          ax = nx + 1434
          ay = ny + 1720
          hl = imax(4096 - (ax * ax + ay * ay) * 40 / 4096, 0) * 255 >> 12
          q = mix(q, 0xffffff, hl)
          edge = imin((4096 - d) / 3, 256)
          m.u32[k] = mix(e, q, edge)
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- with a GPU: rows y0 and below
fn lv_draw_gpu ms:i64 y0:i64
  ; the processor lights the strip, and only when a picture is due (shell/scene.p); the card shows it
  lay = 0
  c = static LVC
  if sc_due(ms) != 0
    lay = lv_work(ms)
    c.u64[17] = 0
  end
  ; another accent, or a sound: the same strip in other colours, with the next picture or, when the clock stands still, at once
  lc_tables()
  if c.u64[16] != lcs(7)
    if c.u64[17] == ms + 1
      lay = 1
    end
    if c.u64[17] == 0
      lay = 1
    end
  end
  c.u64[17] = ms + 1
  sc_mark()
  oy = (1080 - gget(G_H)) / 2
  ox = (1920 - gget(G_W)) / 2
  if gq_get(26) != 0
    ; a card that starts, or starts again, has no picture yet
    lay = 1
    gq_set(26, 0)
  end
  if lay != 0
    lv_still()
    lc_tables()
    c.u64[16] = lcs(7)
    m = static LVM
    d = static LVD
    for i 0 1036800
      d.u64[i] = m.u64[i]
    end
    lc_grade(d, 2073600)
    gq_up(GT_STRIP, (oy * 1920 + ox) * 4, 0, (gget(G_W) << 16) | gget(G_H), 7680)
  end
  y0 = clamp(y0 - oy, 0, gget(G_H))
  gq_lamp(y0, ox, oy)
endfn
