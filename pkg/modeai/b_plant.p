; the plant of a project: a trunk, a branch for each folder in it, drawn pixel by pixel into a picture of the window's own (apps/pic.p), so
; that a frame costs one copy; the leaves and names lie over it (c_view.p). Measures are those of the drawing: a place of 1038 x 710 whose
; top left is 372, 170. sc is the scale, 1024 for one to one.
const MDA_OX 372
const MDA_OY 170
const MDA_TW 1038
const MDA_TH 710
const MDA_LMAX 14     ; leaves a branch shows
static MDA_Q 1024     ; how deep inside a round shape a pixel lies, by the square of its distance
static MDA_D 64       ; 0 where the picture starts in the sheet, 1 its width, 2 its height, 3 scale, 4 and 5 where the plant's place starts in it

fn mda_sqrt v:i64 -> i64
  if v < 2
    ret v
  end
  r = v
  b = 1
  while b * b < v
    b = b * 2
  end
  r = b
  for k 0 6
    r = (r + v / r) / 2
  end
  while r * r > v
    r -= 1
  end
  ret r
endfn

fn mda_dark -> i64
  if ss_get(S_DARK) != 0
    ret 1
  end
  ret 0
endfn
fn mda_two l:i64 d:i64 -> i64
  if mda_dark() != 0
    ret lc_tint(d)
  end
  ret lc_tint(l)
endfn
fn mda_bg -> i64
  ret mda_two(0xf5e3e1, 0x14090d)
endfn
fn mda_cd -> i64
  ret mda_two(0xfff7f6, 0x26151a)
endfn
fn mda_eg -> i64
  ret mda_two(0xe6cccd, 0x4a353b)
endfn

fn mda_4 a:i64 b:i64 c:i64 d:i64 -> i64
  ret a << 48 | b << 32 | c << 16 | d
endfn
; curve s, 0 to 7 the branches and 8 the trunk: with k 0 its first two points, with 1 the last two
fn mda_cv s:i64 k:i64 -> i64
  if k == 0
    if s == 0
      ret mda_4(886, 640, 760, 600)
    end
    if s == 1
      ret mda_4(884, 560, 985, 540)
    end
    if s == 2
      ret mda_4(881, 450, 886, 370)
    end
    if s == 3
      ret mda_4(881, 455, 868, 380)
    end
    if s == 4
      ret mda_4(888, 700, 1000, 672)
    end
    if s == 5
      ret mda_4(890, 744, 770, 752)
    end
    if s == 6
      ret mda_4(884, 545, 800, 510)
    end
    if s == 7
      ret mda_4(884, 505, 950, 470)
    end
    ret mda_4(892, 856, 886, 740)
  end
  if s == 0
    ret mda_4(590, 540, 520, 345)
  end
  if s == 1
    ret mda_4(1190, 480, 1265, 318)
  end
  if s == 2
    ret mda_4(985, 340, 1010, 238)
  end
  if s == 3
    ret mda_4(770, 350, 748, 262)
  end
  if s == 4
    ret mda_4(1180, 672, 1310, 560)
  end
  if s == 5
    ret mda_4(610, 745, 520, 650)
  end
  if s == 6
    ret mda_4(660, 440, 632, 292)
  end
  if s == 7
    ret mda_4(1110, 410, 1138, 276)
  end
  ret mda_4(890, 600, 881, 452)
endfn
; the curve branch i takes: left and right in turn, so that few branches look right too
fn mda_slot i:i64 -> i64
  if i == 2
    ret 3
  end
  if i == 3
    ret 2
  end
  ret i
endfn
; the colour of curve s: its light and, with k 1, its dark side
fn mda_hue s:i64 k:i64 -> i64
  if s == 0
    ret mda_pair(0xf28a9c, 0xb9384f, k)
  end
  if s == 1
    ret mda_pair(0x7db4f5, 0x2f66b0, k)
  end
  if s == 2
    ret mda_pair(0xf4c065, 0x94600b, k)
  end
  if s == 3
    ret mda_pair(0x74d3a8, 0x23805a, k)
  end
  if s == 4
    ret mda_pair(0xf3d9d2, 0x8d5a50, k)
  end
  if s == 5
    ret mda_pair(0xb5a2a8, 0x63545a, k)
  end
  if s == 6
    ret mda_pair(0xb9a5f5, 0x6546b8, k)
  end
  if s == 7
    ret mda_pair(0x7fd6dc, 0x1f7f86, k)
  end
  ret mda_pair(0xe88a97, 0x8d3a4a, k)
endfn
fn mda_pair l:i64 d:i64 k:i64 -> i64
  if k != 0
    ret d
  end
  ret l
endfn
; notes, tasks to do, tasks done, files
fn mda_kindcol k:i64 -> i64
  if k == 1
    ret 0x6fd0a3
  end
  if k == 2
    ret 0xf2b84b
  end
  if k == 3
    ret 0xffffff
  end
  ret 0x6fa8f0
endfn

; the point t / 1024 along curve s, in sixteenths: x << 32 | y
fn mda_at s:i64 t:i64 -> i64
  a = mda_cv(s, 0)
  b = mda_cv(s, 1)
  u = 1024 - t
  k0 = u * u * u
  k1 = 3 * u * u * t
  k2 = 3 * u * t * t
  k3 = t * t * t
  x = (a >> 48) * k0 + (a >> 16 & 65535) * k1 + (b >> 48) * k2 + (b >> 16 & 65535) * k3
  y = (a >> 32 & 65535) * k0 + (a & 65535) * k1 + (b >> 32 & 65535) * k2 + (b & 65535) * k3
  ret (x >> 26) << 32 | y >> 26
endfn

; ---------------------------------------------------------------- painting
; round off a disc of radius r at cx, cy (sixteenths of a pixel): the byte over each pixel's colour keeps how deep in a shape it lies
fn mda_disc cx:i64 cy:i64 r:i64
  g = static MDA_D
  im = static VIMG
  q = static MDA_Q
  inv = (1 << 30) / (r * r)
  x0 = clamp((cx - r) / 16, 0, g.u64[1])
  x1 = clamp((cx + r) / 16 + 1, 0, g.u64[1])
  y0 = clamp((cy - r) / 16, 0, g.u64[2])
  y1 = clamp((cy + r) / 16 + 1, 0, g.u64[2])
  at = g.u64[0]
  for y y0 y1
    dy = y * 16 + 8 - cy
    dy = dy * dy
    row = at + y * PIX_W
    for x x0 x1
      dx = x * 16 + 8 - cx
      k = (dx * dx + dy) * inv >> 20
      if k < 1024
        v = q[k]
        p = im.u32[row + x]
        if p >> 24 < v
          im.u32[row + x] = (p & 0xffffff) | (v << 24)
        end
      end
    end
  end
endfn

; colour what the discs left in the box (x0 << 48 | y0 << 32 | x1 << 16 | y1): ld = light side << 24 | dark side; r the radius it has.
; A thick one gets a thin edge and a dark line around its tube
fn mda_ink box:i64 ld:i64 r:i64
  g = static MDA_D
  im = static VIMG
  li = ld >> 24
  da = ld & 0xffffff
  a = imax(4080 / r, 1)
  o1 = 0
  o2 = 0
  if r >= 80
    o1 = 2 * a
    o2 = 4 * a
  end
  ol = mda_two(0xffffff, 0x6b5a5f)
  dk = mda_two(0x5a3038, 0x23151b)
  x0 = box >> 48
  x1 = imin(box >> 16 & 65535, g.u64[1])
  y1 = imin(box & 65535, g.u64[2])
  y = box >> 32 & 65535
  while y < y1
    row = g.u64[0] + y * PIX_W
    for x x0 x1
      p = im.u32[row + x]
      v = p >> 24
      if v != 0
        p = p & 0xffffff
        if o2 != 0
          p = mix(p, ol, imin(v * 256 / a, 256))
          if v > o1
            p = mix(p, dk, imin((v - o1) * 256 / a, 256))
          end
        end
        if v > o2
          k = clamp((v - o2) * 620 / (256 - o2) - 130, 0, 256)
          p = mix(p, mix(da, li, k), imin((v - o2) * 256 / a, 256))
        end
        im.u32[row + x] = p
      end
    end
    y += 1
  end
endfn

; a place of the drawing in the picture, in sixteenths: k 0 across, 1 down
fn mda_px v:i64 k:i64 -> i64
  g = static MDA_D
  ret (v - (MDA_OX - k * (MDA_OX - MDA_OY)) * 16) * g.u64[3] / 1024 + g.u64[4 + k] * 16
endfn

; curve s as a tube, r0 wide at its start and r1 at its end (sixteenths of the drawing)
fn mda_tube s:i64 r0:i64 r1:i64
  g = static MDA_D
  sc = g.u64[3]
  n = clamp(sc * 560 / 2560, 30, 700)
  lx = 65000
  ly = 65000
  hx = 0
  hy = 0
  for i 0 n
    t = i * 1024 / (n - 1)
    p = mda_at(s, t)
    x = mda_px(p >> 32, 0)
    y = mda_px(p & 0xffffffff, 1)
    r = imax((r0 + (r1 - r0) * t / 1024) * sc / 1024, 20)
    mda_disc(x, y, r)
    lx = imin(lx, (x - r) / 16)
    ly = imin(ly, (y - r) / 16)
    hx = imax(hx, (x + r) / 16 + 2)
    hy = imax(hy, (y + r) / 16 + 2)
  end
  rm = imax((r0 + r1) * sc / 2048, 20)
  lx = imax(lx, 0)
  ly = imax(ly, 0)
  mda_ink(mda_4(lx, ly, hx, hy), mda_hue(s, 0) << 24 | mda_hue(s, 1), rm)
endfn

; a round dot of one colour (the leaves of a small plant)
fn mda_dot x:i64 y:i64 r:i64 col:i64
  mda_disc(x, y, r)
  mda_ink(mda_4(imax((x - r) / 16, 0), imax((y - r) / 16, 0), (x + r) / 16 + 2, (y + r) / 16 + 2), col << 24 | col, r)
endfn

; the ground it stands on
fn mda_ground
  g = static MDA_D
  im = static VIMG
  cx = mda_px(892 * 16, 0) / 16
  cy = mda_px(860 * 16, 1) / 16
  rx = imax(150 * g.u64[3] / 1024, 2)
  ry = imax(17 * g.u64[3] / 1024, 2)
  col = mda_two(0xdcb4b4, 0x4a1220)
  x0 = clamp(cx - rx, 0, g.u64[1])
  x1 = clamp(cx + rx, 0, g.u64[1])
  y0 = clamp(cy - ry, 0, g.u64[2])
  y1 = clamp(cy + ry, 0, g.u64[2])
  for y y0 y1
    e = (y - cy) * (y - cy) * 1024 / (ry * ry)
    row = g.u64[0] + y * PIX_W
    for x x0 x1
      k = 1024 - e - (x - cx) * (x - cx) * 1024 / (rx * rx)
      if k > 0
        im.u32[row + x] = mix(im.u32[row + x], col, imin(k, 256))
      end
    end
  end
endfn

; the plant into picture sl at scale sc on the colour bg: the branches whose bits are set in on
fn mda_tree sl:i64 sc:i64 bg:i64 on:i64
  q = static MDA_Q
  for k 0 1024
    q[k] = 255 - mda_sqrt(k * 65025 / 1024)
  end
  g = static MDA_D
  w = pix_w(sl)
  h = pix_h(sl)
  g.u64[0] = pix_at(sl)
  g.u64[1] = w
  g.u64[2] = h
  g.u64[3] = sc
  g.u64[4] = (w - MDA_TW * sc / 1024) / 2
  g.u64[5] = (h - MDA_TH * sc / 1024) / 2
  im = static VIMG
  for y 0 h
    row = g.u64[0] + y * PIX_W
    for x 0 w
      im.u32[row + x] = bg
    end
  end
  mda_ground()
  nb = mda_g(1)
  for i 0 nb
    if on >> i & 1 != 0
      mda_tube(mda_slot(i), 232, 150)
    end
  end
  mda_tube(8, 380, 240)
endfn

; ---------------------------------------------------------------- where the leaves are
; leaf i of the plant in sixteenths of the drawing, x << 32 | y, or 0 when its branch has more than show; with k 1 the place on its branch
fn mda_spot i:i64 k:i64 -> i64
  b = mda_i(i, 3)
  o = mda_i(i, 6) >> 16
  if b == MDA_NB
    ; files in the folder itself lie on the ground beside the trunk
    if o >= MDA_LMAX
      ret 0
    end
    d = (74 + o / 2 * 38) * 16
    x = 892 * 16 + d
    if o & 1 != 0
      x = 892 * 16 - d
    end
    ret x << 32 | 852 * 16
  end
  if o >= MDA_LMAX
    ret 0
  end
  n = mda_b(b, 1) + mda_b(b, 2) + mda_b(b, 3) + mda_b(b, 4)
  n = imin(n, MDA_LMAX)
  tt = 220 + (o * 2 + 1) * 760 / (n * 2)
  s = mda_slot(b)
  p = mda_at(s, tt)
  if k == 1
    ret p
  end
  u = mda_at(s, tt - 24)
  v = mda_at(s, tt + 24)
  dx = (v >> 32) - (u >> 32)
  dy = (v & 0xffffffff) - (u & 0xffffffff)
  l = imax(mda_sqrt(dx * dx + dy * dy), 1)
  if o & 1 != 0
    l = 0 - l
  end
  ; 36 away from the middle of the branch
  ret ((p >> 32) + dy * 576 / l) << 32 | ((p & 0xffffffff) - dx * 576 / l)
endfn
