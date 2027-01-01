; apps/picx.p: GIF and WebP pictures, for the programs that show pictures from the web, on top of apps/pic.p. Whole numbers only; every read
; is bounded by the file and all work memory is AMEM, so a damaged or hostile file ends in an error.
;   GIF   every size and palette, interlaced files, transparency; of a moving picture the first frame
;   WebP  with and without loss, transparency, and the first frame of a moving one
; picx_load base size: as pic_load, for every kind of picture. The colour a transparent picture lies on is PIXG[7] ^ 0xffffff
static PXS 1024
const X_POS 0
const X_END 1
const X_BB 2
const X_BN 3
const X_TOP 4
const X_ERR 5
; the picture being unpacked: its size, where its pixels are, the groups of codes and which pixel uses which
const X_W 6
const X_H 7
const X_OUT 8
const X_DIR 9
const X_MB 10
const X_MW 11
const X_MI 12
const X_CB 13
const X_ROOM 14
; where a frame lies on its canvas
const X_OX 15
const X_OY 16
; steps to undo, four words each: which, its number, its picture, the width before it
const X_TN 17
const X_T 20

fn xg k:i64 -> i64
  s = static PXS
  ret s.u64[k]
endfn

fn xs k:i64 v:i64
  s = static PXS
  s.u64[k] = v
endfn

fn xb p:i64 -> i64
  if p >= xg(X_END)
    ret 0
  end
  d = static VD
  ret d[p]
endfn

fn xle p:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v = v | (xb(p + i) << (i * 8))
  end
  ret v
endfn

; n bytes of the work memory, -1 when it is full
fn x_room n:i64 -> i64
  a = static AMEM
  p = xg(X_TOP)
  if n > len(a) - p - 8
    xs(X_ERR, 1)
    ret -1
  end
  xs(X_TOP, (p + n + 7) & 0xfffffffffffffff8)
  ret p
endfn

; ---------------------------------------------------------------- without loss
; at least 25 more bits in X_BB
fn xl_fill
  s = static PXS
  d = static VD
  bb = s.u64[X_BB]
  bn = s.u64[X_BN]
  p = s.u64[X_POS]
  e = s.u64[X_END]
  while bn < 40
    if p < e
      bb = bb | (d[p] << bn)
    end
    p += 1
    bn += 8
  end
  if p > e + 16
    s.u64[X_ERR] = 1
  end
  s.u64[X_BB] = bb
  s.u64[X_BN] = bn
  s.u64[X_POS] = p
endfn

fn xl_bits n:i64 -> i64
  s = static PXS
  if s.u64[X_BN] < n
    xl_fill()
  end
  v = s.u64[X_BB]
  s.u64[X_BB] = v >> n
  s.u64[X_BN] = s.u64[X_BN] - n
  ret v & ((1 << n) - 1)
endfn

; a code: 128 short entries (symbol << 4 | bits, 15: longer), how many codes each length has, the symbols in order
fn xl_sym c:i64 -> i64
  s = static PXS
  a = static AMEM
  if s.u64[X_BN] < 15
    xl_fill()
  end
  v = s.u64[X_BB]
  f = a.u16[c + (v & 127)]
  n = f & 15
  if n != 15
    s.u64[X_BB] = v >> n
    s.u64[X_BN] = s.u64[X_BN] - n
    ret f >> 4
  end
  code = 0
  first = 0
  at = 0
  for l 1 16
    code = code | (v & 1)
    v = v >> 1
    k = a.u16[c + 128 + l]
    if code - k < first
      s.u64[X_BB] = v
      s.u64[X_BN] = s.u64[X_BN] - l
      ret a.u16[c + 144 + at + code - first]
    end
    at += k
    first = (first + k) << 1
    code = code << 1
  end
  s.u64[X_ERR] = 1
  ret 0
endfn

static PXL 2400
static PXO 128
; the code for the n lengths in PXL: its place in AMEM (in 16-bit words), -1 when they are no code
fn xl_build n:i64 -> i64
  l = static PXL
  a = static AMEM
  o = static PXO
  used = 0
  one = 0
  for i 0 n
    if l[i] != 0
      used += 1
      one = i
    end
  end
  c = x_room(288 + used * 2)
  if c < 0
    ret -1
  end
  c = c >> 1
  if used == 0
    xs(X_ERR, 1)
    ret -1
  end
  if used == 1
    for i 0 128
      a.u16[c + i] = one << 4
    end
    ret c
  end
  for i 0 16
    a.u16[c + 128 + i] = 0
  end
  for i 0 n
    k = c + 128 + l[i]
    if l[i] != 0
      a.u16[k] = a.u16[k] + 1
    end
  end
  left = 1
  at = 0
  code = 0
  for i 1 16
    k = a.u16[c + 128 + i]
    left = left * 2 - k
    if left < 0
      break
    end
    o.u16[i] = at
    o.u16[i + 16] = code
    at += k
    code = (code + k) << 1
  end
  if left != 0
    xs(X_ERR, 1)
    ret -1
  end
  for i 0 128
    a.u16[c + i] = 15
  end
  for i 0 n
    k = l[i]
    if k != 0
      a.u16[c + 144 + o.u16[k]] = i
      o.u16[k] = o.u16[k] + 1
      v = o.u16[k + 16]
      o.u16[k + 16] = v + 1
      if k <= 7
        r = 0
        for j 0 k
          r = r | (((v >> j) & 1) << (k - 1 - j))
        end
        while r < 128
          a.u16[c + r] = (i << 4) | k
          r += 1 << k
        end
      end
    end
  end
  ret c
endfn

; read the lengths of a code over n symbols, and build it
fn xl_code n:i64 -> i64
  l = static PXL
  for i 0 n
    l[i] = 0
  end
  if xl_bits(1) != 0
    two = xl_bits(1)
    k = 0
    if xl_bits(1) == 0
      k = xl_bits(1)
    else
      k = xl_bits(8)
    end
    l[k] = 1
    if two != 0
      k = xl_bits(8)
      l[k] = 1
    end
    ret xl_build(n)
  end
  for i 0 19
    l[i] = 0
  end
  m = xl_bits(4) + 4
  for i 0 m
    ; 17 18 0 1 2 3 4 5 16 6 7 ... 15
    k = i - 3
    if i < 8
      k = i - 2
    end
    if i < 2
      k = i + 17
    end
    if i == 8
      k = 16
    end
    l[k] = xl_bits(3)
  end
  keep = xg(X_TOP)
  c = xl_build(19)
  if c < 0
    ret -1
  end
  more = n
  if xl_bits(1) != 0
    k = xl_bits(3) * 2 + 2
    more = xl_bits(k) + 2
    if more > n
      xs(X_ERR, 1)
      ret -1
    end
  end
  for i 0 n
    l[i] = 0
  end
  i = 0
  prev = 8
  while i < n
    if more == 0
      break
    end
    more -= 1
    k = xl_sym(c)
    if k < 16
      l[i] = k
      i += 1
      if k != 0
        prev = k
      end
    else
      v = 0
      if k == 16
        v = prev
        m = xl_bits(2) + 3
      end
      if k == 17
        m = xl_bits(3) + 3
      end
      if k == 18
        m = xl_bits(7) + 11
      end
      if i + m > n
        xs(X_ERR, 1)
        ret -1
      end
      for j 0 m
        l[i + j] = v
      end
      i += m
    end
  end
  xs(X_TOP, keep)
  if xg(X_ERR) != 0
    ret -1
  end
  ret xl_build(n)
endfn

; a number written as symbol p and some bits
fn xl_num p:i64 -> i64
  if p < 4
    ret p + 1
  end
  n = (p - 2) >> 1
  ret ((2 + (p & 1)) << n) + xl_bits(n) + 1
endfn

; how many pixels back: the first 120 are places near by
fn xl_back v:i64 w:i64 -> i64
  if v > 120
    ret v - 120
  end
  t = static PXT
  k = t[3399 + v]
  d = (k >> 4) * w + 8 - (k & 15)
  if d < 1
    d = 1
  end
  ret d
endfn

; w x h pixels: the place of the first in AMEM (in 32-bit words), -1 when damaged. top: this is the picture itself
fn xl_image w:i64 h:i64 top:i64 -> i64
  a = static AMEM
  cbits = 0
  if xl_bits(1) != 0
    cbits = xl_bits(4)
    if cbits == 0
      xs(X_ERR, 1)
    end
    if cbits > 11
      xs(X_ERR, 1)
    end
  end
  groups = 1
  mb = 0
  mw = 0
  mi = 0
  if xg(X_ERR) != 0
    ret -1
  end
  if top != 0
    if xl_bits(1) != 0
      mb = xl_bits(3) + 2
      mw = (w + (1 << mb) - 1) >> mb
      mh = (h + (1 << mb) - 1) >> mb
      mi = xl_image(mw, mh, 0)
      if mi < 0
        ret -1
      end
      upto = mw * mh
      for i 0 upto
        k = (a.u32[mi + i] >> 8) & 0xffff
        a.u32[mi + i] = k
        if k >= groups
          groups = k + 1
        end
      end
    end
  end
  dir = x_room(groups * 20)
  if dir < 0
    ret -1
  end
  dir = dir >> 2
  green = 280
  if cbits != 0
    green = 280 + (1 << cbits)
  end
  for g 0 groups
    for k 0 5
      n = 256
      if k == 0
        n = green
      end
      if k == 4
        n = 40
      end
      c = xl_code(n)
      if c < 0
        ret -1
      end
      a.u32[dir + g * 5 + k] = c
    end
  end
  n = w * h
  if top != 0
    n = imax(n, xg(X_ROOM))
  end
  out = x_room(n * 4)
  if out < 0
    ret -1
  end
  out = out >> 2
  xs(X_W, w)
  xs(X_H, h)
  xs(X_MB, mb)
  xs(X_MW, mw)
  xs(X_MI, mi)
  xs(X_CB, cbits)
  xs(X_DIR, dir)
  xs(X_OUT, out)
  ret xl_pixels()
endfn

static PXC 8192
fn xl_pixels -> i64
  a = static AMEM
  m = static PXC
  s = static PXS
  for i 0 2048
    m.u32[i] = 0
  end
  w = s.u64[X_W]
  n = w * s.u64[X_H]
  out = s.u64[X_OUT]
  mb = s.u64[X_MB]
  sh = 32 - s.u64[X_CB]
  dir = s.u64[X_DIR]
  g = dir
  i = 0
  x = 0
  y = 0
  while i < n
    if mb != 0
      g = dir + a.u32[s.u64[X_MI] + (y >> mb) * s.u64[X_MW] + (x >> mb)] * 5
    end
    v = xl_sym(a.u32[g])
    if v < 256
      r = xl_sym(a.u32[g + 1])
      b = xl_sym(a.u32[g + 2])
      k = xl_sym(a.u32[g + 3])
      c = (k << 24) | (r << 16) | (v << 8) | b
      a.u32[out + i] = c
      if sh != 32
        m.u32[((c * 0x1e35a7bd) & 0xffffffff) >> sh] = c
      end
      i += 1
      x += 1
      if x == w
        x = 0
        y += 1
      end
    else
      if v < 280
        k = xl_num(v - 256)
        b = xl_back(xl_num(xl_sym(a.u32[g + 4])), w)
        if b > i
          ret -1
        end
        if k > n - i
          ret -1
        end
        for j 0 k
          c = a.u32[out + i - b]
          a.u32[out + i] = c
          i += 1
          if sh != 32
            m.u32[((c * 0x1e35a7bd) & 0xffffffff) >> sh] = c
          end
        end
        x = i % w
        y = i / w
      else
        c = m.u32[v - 280]
        a.u32[out + i] = c
        i += 1
        x += 1
        if sh != 32
          m.u32[((c * 0x1e35a7bd) & 0xffffffff) >> sh] = c
        end
        if x == w
          x = 0
          y += 1
        end
      end
    end
    if s.u64[X_ERR] != 0
      ret -1
    end
  end
  ret out
endfn

; the four bytes of two pixels added, and their means
fn xp_add a:i64 b:i64 -> i64
  ret (((a & 0xff00ff00) + (b & 0xff00ff00)) & 0xff00ff00) | (((a & 0xff00ff) + (b & 0xff00ff)) & 0xff00ff)
endfn

fn xp_mean a:i64 b:i64 -> i64
  ret (a & b) + (((a ^ b) & 0xfefefefe) >> 1)
endfn

fn xp_far a:i64 b:i64 -> i64
  ret pic_abs((a & 255) - (b & 255)) + pic_abs(((a >> 8) & 255) - ((b >> 8) & 255)) + pic_abs(((a >> 16) & 255) - ((b >> 16) & 255)) + pic_abs((a >> 24) - (b >> 24))
endfn

; what a pixel is expected to be, from the ones left, above, above right and above left
fn xp_guess m:i64 l:i64 t:i64 r:i64 c:i64 -> i64
  if m == 1
    ret l
  end
  if m == 2
    ret t
  end
  if m == 3
    ret r
  end
  if m == 4
    ret c
  end
  if m == 5
    ret xp_mean(xp_mean(l, r), t)
  end
  if m == 6
    ret xp_mean(l, c)
  end
  if m == 7
    ret xp_mean(l, t)
  end
  if m == 8
    ret xp_mean(c, t)
  end
  if m == 9
    ret xp_mean(t, r)
  end
  if m == 10
    ret xp_mean(xp_mean(l, c), xp_mean(t, r))
  end
  if m == 11
    if xp_far(t, c) < xp_far(l, c)
      ret l
    end
    ret t
  end
  if m == 12
    v = 0
    for i 0 4
      k = i * 8
      q = ((l >> k) & 255) + ((t >> k) & 255) - ((c >> k) & 255)
      v = v | (clamp(q, 0, 255) << k)
    end
    ret v
  end
  if m == 13
    d = xp_mean(l, t)
    v = 0
    for i 0 4
      k = i * 8
      e = (d >> k) & 255
      q = e + (e - ((c >> k) & 255)) / 2
      v = v | (clamp(q, 0, 255) << k)
    end
    ret v
  end
  ret 0xff000000
endfn

fn xi_guess p:i64 w:i64 h:i64 b:i64 im:i64
  a = static AMEM
  tw = (w + (1 << b) - 1) >> b
  a.u32[p] = xp_add(a.u32[p], 0xff000000)
  for x 1 w
    a.u32[p + x] = xp_add(a.u32[p + x], a.u32[p + x - 1])
  end
  for y 1 h
    q = p + y * w
    l = xp_add(a.u32[q], a.u32[q - w])
    a.u32[q] = l
    for x 1 w
      m = (a.u32[im + (y >> b) * tw + (x >> b)] >> 8) & 15
      i = q + x
      l = xp_add(a.u32[i], xp_guess(m, l, a.u32[i - w], a.u32[i - w + 1], a.u32[i - w - 1]))
      a.u32[i] = l
    end
  end
endfn

fn xp_s8 v:i64 -> i64
  v = v & 255
  if v > 127
    ret v - 256
  end
  ret v
endfn

fn xi_cross p:i64 w:i64 h:i64 b:i64 im:i64
  a = static AMEM
  tw = (w + (1 << b) - 1) >> b
  for y 0 h
    for x 0 w
      m = a.u32[im + (y >> b) * tw + (x >> b)]
      c = a.u32[p + y * w + x]
      g = xp_s8(c >> 8)
      r = ((c >> 16) + sar(xp_s8(m) * g, 5)) & 255
      u = (c + sar(xp_s8(m >> 8) * g, 5) + sar(xp_s8(m >> 16) * xp_s8(r), 5)) & 255
      a.u32[p + y * w + x] = (c & 0xff00ff00) | (r << 16) | u
    end
  end
endfn

; numbers of a palette of n, several to a pixel for small ones, become its colours: from the last to the first, in place
fn xi_pal p:i64 w:i64 h:i64 b:i64 im:i64
  a = static AMEM
  n = xg(X_T + 3 + xg(X_TN) * 4)
  pw = (w + (1 << b) - 1) >> b
  bits = 8 >> b
  mask = (1 << bits) - 1
  y = h
  while y > 0
    y -= 1
    x = w
    while x > 0
      x -= 1
      v = (a.u32[p + y * pw + (x >> b)] >> 8) & 255
      v = (v >> ((x & ((1 << b) - 1)) * bits)) & mask
      c = 0
      if v < n
        c = a.u32[im + v]
      end
      a.u32[p + y * w + x] = c
    end
  end
endfn

; the pixels of a stream of w x h from X_POS on: as xl_image
fn xl_stream w:i64 h:i64 -> i64
  a = static AMEM
  s = static PXS
  s.u64[X_BB] = 0
  s.u64[X_BN] = 0
  s.u64[X_TN] = 0
  s.u64[X_ROOM] = w * h
  cw = w
  tn = 0
  seen = 0
  while xl_bits(1) != 0
    k = xl_bits(2)
    if (seen >> k) & 1 != 0
      ret -1
    end
    seen = seen | (1 << k)
    b = 0
    im = 0
    old = cw
    if k < 2
      b = xl_bits(3) + 2
      im = xl_image((cw + (1 << b) - 1) >> b, (h + (1 << b) - 1) >> b, 0)
    end
    if k == 3
      n = xl_bits(8) + 1
      im = xl_image(n, 1, 0)
      if im >= 0
        for i 1 n
          a.u32[im + i] = xp_add(a.u32[im + i], a.u32[im + i - 1])
        end
      end
      if n <= 16
        b = 1
      end
      if n <= 4
        b = 2
      end
      if n <= 2
        b = 3
      end
      cw = (cw + (1 << b) - 1) >> b
      old = n
    end
    if im < 0
      ret -1
    end
    o = X_T + tn * 4
    s.u64[o] = k
    s.u64[o + 1] = b
    s.u64[o + 2] = im
    s.u64[o + 3] = old
    tn += 1
  end
  p = xl_image(cw, h, 1)
  if p < 0
    ret -1
  end
  while tn > 0
    tn -= 1
    s.u64[X_TN] = tn
    o = X_T + tn * 4
    k = s.u64[o]
    b = s.u64[o + 1]
    im = s.u64[o + 2]
    if k == 0
      xi_guess(p, cw, h, b, im)
    end
    if k == 1
      xi_cross(p, cw, h, b, im)
    end
    if k == 2
      upto = cw * h
      for i 0 upto
        c = a.u32[p + i]
        g = (c >> 8) & 255
        a.u32[p + i] = xp_add(c, (g << 16) | g)
      end
    end
    if k == 3
      cw = w
      xi_pal(p, w, h, b, im)
    end
  end
  ret p
endfn

; the canvas starts as what the picture lies on; a frame that covers it all needs none of this
fn xc_begin cw:i64 ch:i64 w:i64 h:i64 -> i64
  rc = pic_begin(cw, ch)
  if rc != 0
    ret rc
  end
  if w >= cw
    if h >= ch
      ret 0
    end
  end
  bg = png_over(0, 0)
  x0 = xg(X_OX)
  y0 = xg(X_OY)
  for y 0 ch
    for x 0 cw
      in_ = 0
      if x >= x0
        if x < x0 + w
          if y >= y0
            if y < y0 + h
              in_ = 1
            end
          end
        end
      end
      if in_ == 0
        pic_put(x, y, bg)
      end
    end
  end
  ret 0
endfn

; one pixel of the frame
fn xc_put x:i64 y:i64 c:i64 a:i64
  x += xg(X_OX)
  y += xg(X_OY)
  if x < pic_get(PC_W)
    if y < pic_get(PC_H)
      pic_put(x, y, png_over(c & 0xffffff, a))
    end
  end
endfn

; ---------------------------------------------------------------- with loss: VP8, one key frame
; readers of the coded bits, 8 words each: 0 the bits in hand, 1 how many of them are more than eight, 2 the range, 3 next byte, 4 end.
; Reader 0 is the frame's head, 1 to 8 are its parts
static VBR 576
fn vb_open k:i64 p:i64 e:i64
  r = static VBR
  k = k * 8
  r.u64[k] = xb(p)
  r.u64[k + 1] = 0
  r.u64[k + 2] = 255
  r.u64[k + 3] = p + 1
  r.u64[k + 4] = imin(e, xg(X_END))
endfn

fn vp_b k:i64 prob:i64 -> i64
  r = static VBR
  v = r.u64[k]
  n = r.u64[k + 1]
  if n < 8
    d = static VD
    p = r.u64[k + 3]
    e = r.u64[k + 4]
    while n < 40
      v = v << 8
      if p < e
        v = v | d[p]
      end
      p += 1
      n += 8
    end
    r.u64[k + 3] = p
  end
  g = r.u64[k + 2]
  sp = 1 + (((g - 1) * prob) >> 8)
  bit = 0
  if v >= sp << n
    v -= sp << n
    g -= sp
    bit = 1
  else
    g = sp
  end
  while g < 128
    g = g << 1
    n -= 1
  end
  r.u64[k] = v
  r.u64[k + 1] = n
  r.u64[k + 2] = g
  ret bit
endfn

; n plain bits of the head; with a sign; behind a flag (0 when it is off)
fn vh n:i64 -> i64
  v = 0
  for i 0 n
    v = v * 2 + vp_b(0, 128)
  end
  ret v
endfn

fn vh_s n:i64 -> i64
  if vh(1) == 0
    ret 0
  end
  v = vh(n)
  if vh(1) != 0
    ret 0 - v
  end
  ret v
endfn

static VPS 1024
; the picture: blocks of 16 across and down, planes in AMEM, the marks of each block's edges, transparency (-1 none)
const V_MW 0
const V_MH 1
const V_YO 2
const V_UO 3
const V_VO 4
const V_MO 5
const V_AO 6
const V_W 7
const V_H 8
; the head
const V_SEG 9
const V_MAP 10
const V_ABS 11
const V_SIMPLE 12
const V_LEVEL 13
const V_SHARP 14
const V_LFD 15
const V_LFR 16
const V_LFM 17
const V_PARTS 18
const V_SKIP 19
const V_SKIPP 20
; 4 words each: a segment's step and its edges' level, three probabilities; then 6 steps for each of the four segments
const V_SQ 24
const V_SL 28
const V_SP 32
const V_Q 36
; the block at hand
const V_CK 64
const V_ANY 65
const V_I4 66
const V_UVM 67
const V_LNZ 68
const V_LM 77
; the probabilities now, the marks and modes above, the coefficients and modes of a block, its edge
static VPP 1056
static VPN 9216
static VPM 4096
static VPC 3200
static VPB 16
; (L3 L3 L2 L1 L0 X A B C D E F G H H)
static VPE 16

fn vg k:i64 -> i64
  s = static VPS
  ret s.u64[k]
endfn

fn vs k:i64 v:i64
  s = static VPS
  s.u64[k] = v
endfn

; the frame's head at p, len n: 0 when it is one this knows
fn vp_head p:i64 n:i64 -> i64
  if n < 10
    ret 1
  end
  t = xle(p, 3)
  if t & 1 != 0
    ret 1
  end
  size = t >> 5
  if xle(p + 3, 3) != 0x2a019d
    ret 1
  end
  w = xle(p + 6, 2) & 0x3fff
  h = xle(p + 8, 2) & 0x3fff
  if w * h == 0
    ret 1
  end
  e = p + n
  if size > n - 10
    ret 1
  end
  vs(V_W, w)
  vs(V_H, h)
  mw = (w + 15) >> 4
  mh = (h + 15) >> 4
  vs(V_MW, mw)
  vs(V_MH, mh)
  k = x_room(mw * mh * 388)
  if k < 0
    ret 2
  end
  vs(V_YO, k)
  vs(V_UO, k + mw * mh * 256)
  vs(V_VO, k + mw * mh * 320)
  vs(V_MO, (k + mw * mh * 384) >> 2)
  vb_open(0, p + 10, p + 10 + size)
  k = vh(2)
  vs(V_SEG, vh(1))
  vs(V_MAP, 0)
  vs(V_ABS, 0)
  for i 0 4
    vs(V_SQ + i, 0)
    vs(V_SL + i, 0)
    vs(V_SP + i, 255)
  end
  if vg(V_SEG) != 0
    vs(V_MAP, vh(1))
    if vh(1) != 0
      vs(V_ABS, vh(1))
      for i 0 4
        vs(V_SQ + i, vh_s(7))
      end
      for i 0 4
        vs(V_SL + i, vh_s(6))
      end
    end
    if vg(V_MAP) != 0
      for i 0 3
        if vh(1) != 0
          vs(V_SP + i, vh(8))
        end
      end
    end
  end
  vs(V_SIMPLE, vh(1))
  vs(V_LEVEL, vh(6))
  vs(V_SHARP, vh(3))
  vs(V_LFR, 0)
  vs(V_LFM, 0)
  vs(V_LFD, vh(1))
  if vg(V_LFD) != 0
    if vh(1) != 0
      for i 0 8
        k = vh_s(6)
        if i == 0
          vs(V_LFR, k)
        end
        if i == 4
          vs(V_LFM, k)
        end
      end
    end
  end
  parts = 1 << vh(2)
  vs(V_PARTS, parts)
  at = p + 10 + size
  q = at + (parts - 1) * 3
  for i 0 parts
    k = xle(at + i * 3, 3)
    z = q + k
    if i == parts - 1
      z = e
    end
    if z > e
      z = e
    end
    vb_open(i + 1, imin(q, e), z)
    q = z
  end
  vp_steps()
  k = vh(1)
  tb = static PXT
  pp = static VPP
  for i 0 1056
    pp[i] = tb[i]
    if vp_b(0, tb[1056 + i]) != 0
      pp[i] = vh(8)
    end
  end
  vs(V_SKIP, vh(1))
  vs(V_SKIPP, 0)
  if vg(V_SKIP) != 0
    vs(V_SKIPP, vh(8))
  end
  ret 0
endfn

; the steps between values for each segment: flat and other parts of brightness, of the blocks' flat parts, of colour
fn vp_steps
  t = static PXT
  base = vh(7)
  d0 = vh_s(4)
  d1 = vh_s(4)
  d2 = vh_s(4)
  d3 = vh_s(4)
  d4 = vh_s(4)
  for i 0 4
    q = base
    if vg(V_SEG) != 0
      q = vg(V_SQ + i)
      if vg(V_ABS) == 0
        q += base
      end
    end
    o = V_Q + i * 6
    vs(o, t[3016 + clamp(q + d0, 0, 127)])
    vs(o + 1, t.u16[1572 + clamp(q, 0, 127)])
    vs(o + 2, t[3016 + clamp(q + d1, 0, 127)] * 2)
    vs(o + 3, imax(t.u16[1572 + clamp(q + d2, 0, 127)] * 155 / 100, 8))
    vs(o + 4, t[3016 + clamp(q + d3, 0, 117)])
    vs(o + 5, t.u16[1572 + clamp(q + d4, 0, 127)])
  end
endfn

; a value larger than one, at probabilities p
fn vp_large k:i64 p:i64 -> i64
  t = static VPP
  if vp_b(k, t[p + 3]) == 0
    if vp_b(k, t[p + 4]) == 0
      ret 2
    end
    ret 3 + vp_b(k, t[p + 5])
  end
  if vp_b(k, t[p + 6]) == 0
    if vp_b(k, t[p + 7]) == 0
      ret 5 + vp_b(k, 159)
    end
    v = 7 + 2 * vp_b(k, 165)
    ret v + vp_b(k, 145)
  end
  a = vp_b(k, t[p + 8])
  c = a * 2 + vp_b(k, t[p + 9 + a])
  ; the probabilities of the extra bits, the first in the lowest byte
  w = 0x8c94ad
  hi = 0
  n = 3
  if c == 1
    w = 0x878c9bb0
    n = 4
  end
  if c == 2
    w = 0x82868d9db4
    n = 5
  end
  if c == 3
    w = 0x99b1c4e6f3fefe
    hi = 0x8182858c
    n = 11
  end
  v = 0
  for i 0 n
    if i == 7
      w = hi
    end
    v = v * 2 + vp_b(k, w & 255)
    w = w >> 8
  end
  ret v + 3 + (8 << c)
endfn

; the coefficients of one 4 x 4 block at o of VPC, kind ty, from the first'th on: how far they go
fn vp_coef ty:i64 ctx:i64 n:i64 q:i64 o:i64 -> i64
  k = vg(V_CK)
  t = static VPP
  c = static VPC
  s = static VPS
  ty = ty * 264
  band = 0x7666666665463210
  p = ty + ((band >> (n * 4)) & 15) * 33 + ctx * 11
  while n < 16
    if vp_b(k, t[p]) == 0
      ret n
    end
    while vp_b(k, t[p + 1]) == 0
      n += 1
      if n == 16
        ret 16
      end
      p = ty + ((band >> (n * 4)) & 15) * 33
    end
    v = 1
    if vp_b(k, t[p + 2]) == 0
      ctx = 1
    else
      v = vp_large(k, p)
      ctx = 2
    end
    if vp_b(k, 128) != 0
      v = 0 - v
    end
    d = q
    if n > 0
      d = q + 1
    end
    c.u64[o + ((0xfeb7adc963258410 >> (n * 4)) & 15)] = v * s.u64[d]
    n += 1
    if n < 16
      p = ty + ((band >> (n * 4)) & 15) * 33 + ctx * 11
    end
  end
  ret 16
endfn

; the flat parts of the 16 blocks, from the 25th block
fn vp_flat
  c = static VPC
  for i 384 388
    a0 = c.u64[i] + c.u64[i + 12]
    a1 = c.u64[i + 4] + c.u64[i + 8]
    a2 = c.u64[i + 4] - c.u64[i + 8]
    a3 = c.u64[i] - c.u64[i + 12]
    c.u64[i] = a0 + a1
    c.u64[i + 8] = a0 - a1
    c.u64[i + 4] = a3 + a2
    c.u64[i + 12] = a3 - a2
  end
  for i 0 4
    j = 384 + i * 4
    d = c.u64[j] + 3
    a0 = d + c.u64[j + 3]
    a1 = c.u64[j + 1] + c.u64[j + 2]
    a2 = c.u64[j + 1] - c.u64[j + 2]
    a3 = d - c.u64[j + 3]
    o = i * 64
    c.u64[o] = sar(a0 + a1, 3)
    c.u64[o + 16] = sar(a3 + a2, 3)
    c.u64[o + 32] = sar(a0 - a1, 3)
    c.u64[o + 48] = sar(a3 - a2, 3)
  end
endfn

; block o of VPC added to the 4 x 4 pixels at d
fn vp_add o:i64 d:i64 st:i64
  c = static VPC
  a = static AMEM
  some = 0
  for i 1 16
    some = some | c.u64[o + i]
  end
  if some == 0
    v = sar(c.u64[o] + 4, 3)
    if v != 0
      for y 0 4
        for x 0 4
          i = d + y * st + x
          a[i] = clamp(a[i] + v, 0, 255)
        end
      end
    end
    ret
  end
  upto = o + 4
  for i o upto
    x = c.u64[i] + c.u64[i + 8]
    y = c.u64[i] - c.u64[i + 8]
    p = c.u64[i + 4]
    q = c.u64[i + 12]
    e = sar(p * 35468, 16) - sar(q * 20091, 16) - q
    f = sar(p * 20091, 16) + p + sar(q * 35468, 16)
    c.u64[i] = x + f
    c.u64[i + 4] = y + e
    c.u64[i + 8] = y - e
    c.u64[i + 12] = x - f
  end
  for r 0 4
    i = o + r * 4
    x = c.u64[i] + 4 + c.u64[i + 2]
    y = c.u64[i] + 4 - c.u64[i + 2]
    p = c.u64[i + 1]
    q = c.u64[i + 3]
    e = sar(p * 35468, 16) - sar(q * 20091, 16) - q
    f = sar(p * 20091, 16) + p + sar(q * 35468, 16)
    j = d + r * st
    a[j] = clamp(a[j] + sar(x + f, 3), 0, 255)
    a[j + 1] = clamp(a[j + 1] + sar(y + e, 3), 0, 255)
    a[j + 2] = clamp(a[j + 2] + sar(y - e, 3), 0, 255)
    a[j + 3] = clamp(a[j + 3] + sar(x - f, 3), 0, 255)
  end
endfn

; a square of n pixels at d, guessed from its edges: 0 their mean, 1 left + above - corner, 2 from above, 3 from the left
fn vp_square d:i64 st:i64 n:i64 m:i64 at:i64
  a = static AMEM
  x0 = at & 1
  y0 = at >> 1
  if m == 0
    v = 0
    k = 0
    if y0 != 0
      for i 0 n
        v += a[d - st + i]
      end
      k += n
    end
    if x0 != 0
      for i 0 n
        v += a[d + i * st - 1]
      end
      k += n
    end
    if k == 0
      v = 128
    else
      v = (v + (k >> 1)) / k
    end
    for y 0 n
      for x 0 n
        a[d + y * st + x] = v
      end
    end
    ret
  end
  c = 127
  if y0 != 0
    c = 129
    if x0 != 0
      c = a[d - st - 1]
    end
  end
  for y 0 n
    l = 129
    if x0 != 0
      l = a[d + y * st - 1]
    end
    for x 0 n
      t = 127
      if y0 != 0
        t = a[d - st + x]
      end
      v = l
      if m == 1
        v = clamp(l + t - c, 0, 255)
      end
      if m == 2
        v = t
      end
      a[d + y * st + x] = v
    end
  end
endfn

; the edge of the 4 x 4 block b of the block of 16 at d into VPE: L3 L3 L2 L1 L0 X A .. H H
fn vp_edge d:i64 st:i64 b:i64 at:i64
  a = static AMEM
  e = static VPE
  bx = b & 3
  by = b >> 2
  p = d + by * 4 * st + bx * 4
  left = (at & 1) | bx
  up = ((at >> 1) & 1) | by
  for i 0 4
    v = 129
    if left != 0
      v = a[p + i * st - 1]
    end
    e[4 - i] = v
  end
  e[0] = e[1]
  v = 127
  if up != 0
    v = 129
    if left != 0
      v = a[p - st - 1]
    end
  end
  e[5] = v
  for i 0 4
    v = 127
    if up != 0
      v = a[p - st + i]
    end
    e[6 + i] = v
  end
  ; above to the right: in the last column always the row above the whole block
  q = p - st
  if bx == 3
    q = d - st + 12
    up = (at >> 1) & 1
  end
  for i 4 8
    v = 127
    if up != 0
      v = a[q + i]
      if bx == 3
        if at & 4 != 0
          v = a[q + 3]
        end
      end
    end
    e[6 + i] = v
  end
  e[14] = e[13]
endfn

fn vp_four d:i64 st:i64 m:i64
  a = static AMEM
  e = static VPE
  if m == 0
    v = 4
    for i 0 4
      v += e[1 + i] + e[6 + i]
    end
    v = v >> 3
    for y 0 4
      for x 0 4
        a[d + y * st + x] = v
      end
    end
    ret
  end
  if m == 1
    for y 0 4
      for x 0 4
        a[d + y * st + x] = clamp(e[4 - y] + e[6 + x] - e[5], 0, 255)
      end
    end
    ret
  end
  t = static PXT
  o = 3520 + (m - 2) * 16
  for y 0 4
    for x 0 4
      k = t[o + y * 4 + x]
      v = 0
      if k > 15
        k = k & 15
        v = (e[k] + e[k + 1] + 1) >> 1
      else
        v = (e[k - 1] + e[k] * 2 + e[k + 1] + 2) >> 2
      end
      a[d + y * st + x] = v
    end
  end
endfn

; the mode of a 4 x 4 block, whose neighbours above and left have modes t and l
fn vp_mode t:i64 l:i64 -> i64
  tb = static PXT
  p = 2112 + t * 90 + l * 9
  if vp_b(0, tb[p]) == 0
    ret 0
  end
  if vp_b(0, tb[p + 1]) == 0
    ret 1
  end
  if vp_b(0, tb[p + 2]) == 0
    ret 2
  end
  if vp_b(0, tb[p + 3]) == 0
    if vp_b(0, tb[p + 4]) == 0
      ret 3
    end
    ret 4 + vp_b(0, tb[p + 5])
  end
  if vp_b(0, tb[p + 6]) == 0
    ret 6
  end
  if vp_b(0, tb[p + 7]) == 0
    ret 7
  end
  ret 8 + vp_b(0, tb[p + 8])
endfn

; one block of 16 x 16: its head, its coefficients, its pixels
fn vp_block mx:i64 my:i64
  s = static VPS
  b = static VPB
  tm = static VPM
  seg = 0
  if s.u64[V_MAP] != 0
    if vp_b(0, s.u64[V_SP]) == 0
      seg = vp_b(0, s.u64[V_SP + 1])
    else
      seg = 2 + vp_b(0, s.u64[V_SP + 2])
    end
  end
  skip = 0
  if s.u64[V_SKIP] != 0
    skip = vp_b(0, s.u64[V_SKIPP])
  end
  ym = 0
  i4 = 1
  if vp_b(0, 145) != 0
    i4 = 0
    if vp_b(0, 156) != 0
      ym = 3
      if vp_b(0, 128) != 0
        ym = 1
      end
    else
      if vp_b(0, 163) != 0
        ym = 2
      end
    end
    for i 0 4
      tm[mx * 4 + i] = ym
      s.u64[V_LM + i] = ym
    end
  else
    for y 0 4
      l = s.u64[V_LM + y]
      for x 0 4
        l = vp_mode(tm[mx * 4 + x], l)
        tm[mx * 4 + x] = l
        b[y * 4 + x] = l
      end
      s.u64[V_LM + y] = l
    end
  end
  um = 0
  if vp_b(0, 142) != 0
    um = 2
    if vp_b(0, 114) != 0
      um = 3
      if vp_b(0, 183) != 0
        um = 1
      end
    end
  end
  s.u64[V_UVM] = um
  s.u64[V_I4] = i4
  c = static VPC
  for i 0 400
    c.u64[i] = 0
  end
  any = 0
  if skip == 0
    any = vp_rest(mx, V_Q + seg * 6)
  else
    tn = static VPN
    for i 0 8
      tn[mx * 9 + i] = 0
      s.u64[V_LNZ + i] = 0
    end
    if i4 == 0
      tn[mx * 9 + 8] = 0
      s.u64[V_LNZ + 8] = 0
    end
  end
  vp_edges(mx, my, seg, any)
  vp_paint(mx, my, ym)
endfn

; all coefficients of a block: 1 when there are any
fn vp_rest mx:i64 q:i64 -> i64
  s = static VPS
  t = static VPN
  c = static VPC
  t0 = mx * 9
  ty = 3
  n = 0
  any = 0
  if s.u64[V_I4] == 0
    k = vp_coef(1, t[t0 + 8] + s.u64[V_LNZ + 8], 0, q + 2, 384)
    if k > 0
      k = 1
    end
    t[t0 + 8] = k
    s.u64[V_LNZ + 8] = k
    vp_flat()
    ty = 0
    n = 1
  end
  for y 0 4
    for x 0 4
      o = y * 64 + x * 16
      k = vp_coef(ty, t[t0 + x] + s.u64[V_LNZ + y], n, q, o)
      if k > 1
        any = 1
      end
      if c.u64[o] != 0
        any = 1
      end
      nz = 0
      if k > n
        nz = 1
      end
      t[t0 + x] = nz
      s.u64[V_LNZ + y] = nz
    end
  end
  for i 0 8
    x = i & 1
    y = (i >> 1) & 1
    g = 4 + (i >> 2) * 2
    k = vp_coef(2, t[t0 + g + x] + s.u64[V_LNZ + g + y], 0, q + 4, 256 + i * 16)
    if k > 0
      any = 1
      k = 1
    end
    t[t0 + g + x] = k
    s.u64[V_LNZ + g + y] = k
  end
  ret any
endfn

; how strongly the edges of this block are smoothed, kept for later: limit | inner << 8 | how sharp << 16 | also inside << 24
fn vp_edges mx:i64 my:i64 seg:i64 any:i64
  a = static AMEM
  l = vg(V_LEVEL)
  if vg(V_SEG) != 0
    l = vg(V_SL + seg)
    if vg(V_ABS) == 0
      l += vg(V_LEVEL)
    end
  end
  if vg(V_LFD) != 0
    l += vg(V_LFR)
    if vg(V_I4) != 0
      l += vg(V_LFM)
    end
  end
  l = clamp(l, 0, 63)
  v = 0
  if l > 0
    i = l
    k = vg(V_SHARP)
    if k > 0
      i = i >> 1
      if k > 4
        i = i >> 1
      end
      i = imin(i, 9 - k)
    end
    i = imax(i, 1)
    g = 0
    if l >= 15
      g = 1
    end
    if l >= 40
      g = 2
    end
    v = (l * 2 + i) | (i << 8) | (g << 16) | ((any | vg(V_I4)) << 24)
  end
  a.u32[vg(V_MO) + my * vg(V_MW) + mx] = v
endfn

fn vp_paint mx:i64 my:i64 ym:i64
  b = static VPB
  mw = vg(V_MW)
  st = mw * 16
  at = 0
  if mx > 0
    at = 1
  end
  if my > 0
    at = at | 2
  end
  if mx == mw - 1
    at = at | 4
  end
  d = vg(V_YO) + my * 16 * st + mx * 16
  if vg(V_I4) != 0
    for i 0 16
      vp_edge(d, st, i, at)
      p = d + (i >> 2) * 4 * st + (i & 3) * 4
      vp_four(p, st, b[i])
      vp_add(i * 16, p, st)
    end
  else
    vp_square(d, st, 16, ym, at & 3)
    for i 0 16
      vp_add(i * 16, d + (i >> 2) * 4 * st + (i & 3) * 4, st)
    end
  end
  st = mw * 8
  for k 0 2
    d = vg(V_UO + k) + my * 8 * st + mx * 8
    vp_square(d, st, 8, vg(V_UVM), at & 3)
    for i 0 4
      vp_add(256 + k * 64 + i * 16, d + (i >> 1) * 4 * st + (i & 1) * 4, st)
    end
  end
endfn

; ---- the edges between blocks, smoothed
fn vf_c v:i64 -> i64
  ret clamp(v, -128, 127)
endfn

; the pixels p1 p0 | q0 q1 around i, s apart: moved two ways
fn vf_two i:i64 s:i64
  a = static AMEM
  p = a[i - s]
  q = a[i]
  v = 3 * (q - p) + vf_c(a[i - s - s] - a[i + s])
  a[i] = clamp(q - clamp(sar(v + 4, 3), -16, 15), 0, 255)
  a[i - s] = clamp(p + clamp(sar(v + 3, 3), -16, 15), 0, 255)
endfn

fn vf_four i:i64 s:i64
  a = static AMEM
  p = a[i - s]
  q = a[i]
  v = 3 * (q - p)
  a1 = clamp(sar(v + 4, 3), -16, 15)
  a2 = clamp(sar(v + 3, 3), -16, 15)
  a3 = sar(a1 + 1, 1)
  a[i - s - s] = clamp(a[i - s - s] + a3, 0, 255)
  a[i - s] = clamp(p + a2, 0, 255)
  a[i] = clamp(q - a1, 0, 255)
  a[i + s] = clamp(a[i + s] - a3, 0, 255)
endfn

fn vf_six i:i64 s:i64
  a = static AMEM
  p1 = a[i - s - s]
  p = a[i - s]
  q = a[i]
  q1 = a[i + s]
  v = vf_c(3 * (q - p) + vf_c(p1 - q1))
  for k 1 4
    d = sar(v * 9 * (4 - k) + 63, 7)
    j = i - s * k
    a[j] = clamp(a[j] + d, 0, 255)
    j = i + s * (k - 1)
    a[j] = clamp(a[j] - d, 0, 255)
  end
endfn

; n places along an edge from i on, st apart; the pixels across it are s apart. m: the block's mark; how: 0 between blocks, 1 inside, 2 plain
fn vf_edge i:i64 st:i64 s:i64 n:i64 m:i64 how:i64
  a = static AMEM
  lim = (m & 255) * 2 + 1
  in_ = (m >> 8) & 255
  hev = (m >> 16) & 255
  for k 0 n
    p1 = a[i - s - s]
    p = a[i - s]
    q = a[i]
    q1 = a[i + s]
    if 4 * pic_abs(p - q) + pic_abs(p1 - q1) <= lim
      if how == 2
        vf_two(i, s)
      else
        x = imax(pic_abs(p1 - p), pic_abs(q1 - q))
        y = imax(pic_abs(a[i - s * 3] - p1), pic_abs(a[i + s * 2] - q1))
        z = imax(pic_abs(a[i - s * 4] - a[i - s * 3]), pic_abs(a[i + s * 3] - a[i + s * 2]))
        if imax(x, imax(y, z)) <= in_
          if x > hev
            vf_two(i, s)
          else
            if how == 0
              vf_six(i, s)
            else
              vf_four(i, s)
            end
          end
        end
      end
    end
    i += st
  end
endfn

fn vf_all
  a = static AMEM
  mw = vg(V_MW)
  mh = vg(V_MH)
  sy = mw * 16
  sc = mw * 8
  plain = vg(V_SIMPLE)
  for my 0 mh
    for mx 0 mw
      m = a.u32[vg(V_MO) + my * mw + mx]
      if m != 0
        y = vg(V_YO) + my * 16 * sy + mx * 16
        u = my * 8 * sc + mx * 8
        out = plain * 2
        in_ = imax(plain * 2, 1)
        inside = m >> 24
        if mx > 0
          vf_edge(y, sy, 1, 16, m + 4, out)
          if plain == 0
            vf_edge(vg(V_UO) + u, sc, 1, 8, m + 4, 0)
            vf_edge(vg(V_VO) + u, sc, 1, 8, m + 4, 0)
          end
        end
        if inside != 0
          for k 1 4
            vf_edge(y + k * 4, sy, 1, 16, m, in_)
          end
          if plain == 0
            vf_edge(vg(V_UO) + u + 4, sc, 1, 8, m, 1)
            vf_edge(vg(V_VO) + u + 4, sc, 1, 8, m, 1)
          end
        end
        if my > 0
          vf_edge(y, 1, sy, 16, m + 4, out)
          if plain == 0
            vf_edge(vg(V_UO) + u, 1, sc, 8, m + 4, 0)
            vf_edge(vg(V_VO) + u, 1, sc, 8, m + 4, 0)
          end
        end
        if inside != 0
          for k 1 4
            vf_edge(y + k * 4 * sy, 1, sy, 16, m, in_)
          end
          if plain == 0
            vf_edge(vg(V_UO) + u + 4 * sc, 1, sc, 8, m, 1)
            vf_edge(vg(V_VO) + u + 4 * sc, 1, sc, 8, m, 1)
          end
        end
      end
    end
  end
endfn

; colour plane o at pixel (x, y): the mean of the four nearest of its values, by their distance
fn vp_soft o:i64 x:i64 y:i64 -> i64
  a = static AMEM
  st = vg(V_MW) * 8
  cw = (vg(V_W) + 1) >> 1
  ch = (vg(V_H) + 1) >> 1
  x0 = x >> 1
  y0 = y >> 1
  x1 = x0 - 1
  if x & 1 != 0
    x1 = x0 + 1
  end
  y1 = y0 - 1
  if y & 1 != 0
    y1 = y0 + 1
  end
  x1 = clamp(x1, 0, cw - 1)
  y1 = clamp(y1, 0, ch - 1)
  ret (a[o + y0 * st + x0] * 9 + (a[o + y0 * st + x1] + a[o + y1 * st + x0]) * 3 + a[o + y1 * st + x1] + 8) >> 4
endfn

fn vp_load p:i64 n:i64 cw:i64 ch:i64 -> i64
  rc = vp_head(p, n)
  if rc != 0
    ret rc
  end
  mw = vg(V_MW)
  mh = vg(V_MH)
  tn = static VPN
  tm = static VPM
  if mw > 1024
    ret 2
  end
  for i 0 9216
    tn[i] = 0
  end
  for i 0 4096
    tm[i] = 0
  end
  for my 0 mh
    vs(V_CK, ((my & (vg(V_PARTS) - 1)) + 1) * 8)
    for i 0 9
      vs(V_LNZ + i, 0)
    end
    for i 0 4
      vs(V_LM + i, 0)
    end
    for mx 0 mw
      vp_block(mx, my)
    end
  end
  vf_all()
  w = vg(V_W)
  h = vg(V_H)
  if cw == 0
    cw = w
    ch = h
  end
  rc = xc_begin(cw, ch, w, h)
  if rc != 0
    ret rc
  end
  a = static AMEM
  yo = vg(V_YO)
  ao = vg(V_AO)
  uo = vg(V_UO)
  vo = vg(V_VO)
  for y 0 h
    for x 0 w
      l = (a[yo + y * mw * 16 + x] * 19077) >> 8
      u = vp_soft(uo, x, y)
      v = vp_soft(vo, x, y)
      r = clamp(sar(l + ((v * 26149) >> 8) - 14234, 6), 0, 255)
      g = clamp(sar(l - ((u * 6419) >> 8) - ((v * 13320) >> 8) + 8708, 6), 0, 255)
      b = clamp(sar(l + ((u * 33050) >> 8) - 17685, 6), 0, 255)
      k = 255
      if ao >= 0
        k = a[ao + y * w + x]
      end
      xc_put(x, y, (r << 16) | (g << 8) | b, k)
    end
  end
  ret 0
endfn

; how see-through each pixel of a VP8 picture is, n bytes at p: into V_AO
fn vp_alpha p:i64 n:i64 w:i64 h:i64 -> i64
  a = static AMEM
  how = xb(p)
  o = x_room(w * h)
  if o < 0
    ret 2
  end
  vs(V_AO, o)
  end_ = xg(X_END)
  if how & 3 == 1
    keep = xg(X_TOP)
    xs(X_POS, p + 1)
    xs(X_END, p + n)
    q = xl_stream(w, h)
    xs(X_END, end_)
    if q < 0
      ret 1
    end
    upto = w * h
    for i 0 upto
      a[o + i] = (a.u32[q + i] >> 8) & 255
    end
    xs(X_TOP, keep)
  else
    if how & 3 != 0
      ret 1
    end
    if n - 1 < w * h
      ret 1
    end
    upto = w * h
    for i 0 upto
      a[o + i] = xb(p + 1 + i)
    end
  end
  f = (how >> 2) & 3
  if f == 0
    ret 0
  end
  for y 0 h
    for x 0 w
      i = o + y * w + x
      l = 0
      u = 0
      if x > 0
        l = a[i - 1]
      end
      if y > 0
        u = a[i - w]
      end
      g = l
      if f == 2
        g = u
      end
      if f == 3
        if x > 0
          if y > 0
            g = clamp(l + u - a[i - w - 1], 0, 255)
          end
        end
      end
      if y == 0
        g = l
      end
      if x == 0
        g = u
      end
      a[i] = a[i] + g
    end
  end
  ret 0
endfn

; the pieces of a WebP file from p to e; cw x ch the canvas, 0 when the file does not say
fn webp_chunks p:i64 e:i64 cw:i64 ch:i64 -> i64
  fw = cw
  fh = ch
  while p + 8 <= e
    t = xle(p, 4)
    n = xle(p + 4, 4)
    p += 8
    if n > e - p
      n = e - p
    end
    if t == 0x58385056
      ; VP8X: the canvas
      cw = xle(p + 4, 3) + 1
      ch = xle(p + 7, 3) + 1
      fw = cw
      fh = ch
    end
    if t == 0x464d4e41
      ; ANMF: the first frame, with pieces of its own
      xs(X_OX, xle(p, 3) * 2)
      xs(X_OY, xle(p + 3, 3) * 2)
      fw = xle(p + 6, 3) + 1
      fh = xle(p + 9, 3) + 1
      e = p + n
      p += 16
      n = 0
    end
    if t == 0x48504c41
      if fw * fh == 0
        ret 1
      end
      if fw > PIC_MAX
        ret 2
      end
      if fh > PIC_MAX
        ret 2
      end
      rc = vp_alpha(p, n, fw, fh)
      if rc != 0
        ret rc
      end
    end
    if t == 0x20385056
      if vg(V_AO) >= 0
        if xle(p + 6, 2) & 0x3fff != fw
          ret 1
        end
        if xle(p + 8, 2) & 0x3fff != fh
          ret 1
        end
      end
      ret vp_load(p, n, cw, ch)
    end
    if t == 0x4c385056
      ret xl_load(p, n, cw, ch)
    end
    p += (n + 1) & 0xfffffffffffffffe
  end
  ret 1
endfn

fn xl_load p:i64 n:i64 cw:i64 ch:i64 -> i64
  if xb(p) != 0x2f
    ret 1
  end
  v = xle(p + 1, 4)
  w = (v & 0x3fff) + 1
  h = ((v >> 14) & 0x3fff) + 1
  solid = 1 - ((v >> 28) & 1)
  if v >> 29 != 0
    ret 1
  end
  if cw == 0
    cw = w
    ch = h
  end
  xs(X_POS, p + 5)
  xs(X_END, p + n)
  q = xl_stream(w, h)
  if q < 0
    ret 1
  end
  rc = xc_begin(cw, ch, w, h)
  if rc != 0
    ret rc
  end
  a = static AMEM
  for y 0 h
    for x 0 w
      c = a.u32[q + y * w + x]
      k = c >> 24
      if solid != 0
        k = 255
      end
      xc_put(x, y, c, k)
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- GIF
; the codes: what each adds (u8 at 8192) after which other (u16)
static GLZ 12288
static GST 4096

fn gif_load base:i64 e:i64 -> i64
  s = static PXS
  cw = xle(base + 6, 2)
  ch = xle(base + 8, 2)
  f = xb(base + 10)
  p = base + 13
  pal = 0
  pn = 0
  if f & 128 != 0
    pal = p
    pn = 2 << (f & 7)
    p += pn * 3
  end
  clear = -1
  loop
    if p >= e
      ret 1
    end
    c = xb(p)
    p += 1
    if c == 0x2c
      break
    end
    if c != 0x21
      ret 1
    end
    if xb(p) == 0xf9
      if xb(p + 2) & 1 != 0
        clear = xb(p + 5)
      end
    end
    p += 1
    while p < e
      n = xb(p)
      p += n + 1
      if n == 0
        break
      end
    end
  end
  s.u64[X_OX] = xle(p, 2)
  s.u64[X_OY] = xle(p + 2, 2)
  w = xle(p + 4, 2)
  h = xle(p + 6, 2)
  f = xb(p + 8)
  p += 9
  if f & 128 != 0
    pal = p
    pn = 2 << (f & 7)
    p += pn * 3
  end
  if w * h == 0
    ret 1
  end
  ; a canvas smaller than its first frame grows, as everywhere
  if cw < w
    cw = w
  end
  if ch < h
    ch = h
  end
  o = x_room(w * h)
  if o < 0
    ret 2
  end
  rc = gif_codes(p, o, w * h)
  if rc != 0
    ret rc
  end
  rc = xc_begin(cw, ch, w, h)
  if rc != 0
    ret rc
  end
  a = static AMEM
  y = 0
  step = 1
  if f & 64 != 0
    step = 8
  end
  from = 0
  for r 0 h
    for x 0 w
      k = a[o + r * w + x]
      v = 255
      if k == clear
        v = 0
      end
      if k >= pn
        k = 0
      end
      q = pal + k * 3
      xc_put(x, y, (xb(q) << 16) | (xb(q + 1) << 8) | xb(q + 2), v)
    end
    y += step
    while y >= h
      if step == 1
        break
      end
      if from == 0
        from = 4
      else
        step = step / 2
        from = step / 2
      end
      y = from
    end
  end
  ret 0
endfn

; the numbers of n pixels from the blocks at p, unpacked to AMEM[o]. What is missing at the end stays as the first colour
fn gif_codes p:i64 o:i64 n:i64 -> i64
  a = static AMEM
  t = static GLZ
  st = static GST
  upto = o + n
  for i o upto
    a[i] = 0
  end
  low = xb(p)
  p += 1
  if low < 1
    ret 1
  end
  if low > 8
    ret 1
  end
  cl = 1 << low
  for i 0 cl
    t[8192 + i] = i
  end
  size = low + 1
  next = cl + 2
  prev = -1
  bb = 0
  bn = 0
  left = 0
  w = 0
  while w < n
    while bn < size
      if left == 0
        left = xb(p)
        p += 1
        if left == 0
          ret 0
        end
      end
      bb = bb | (xb(p) << bn)
      bn += 8
      p += 1
      left -= 1
    end
    c = bb & ((1 << size) - 1)
    bb = bb >> size
    bn -= size
    if c == cl
      size = low + 1
      next = cl + 2
      prev = -1
    else
      if c == cl + 1
        ret 0
      end
      k = c
      m = 0
      if c >= next
        if c > next
          ret 1
        end
        if prev < 0
          ret 1
        end
        ; the code being made right now: the last one and its own first pixel again
        k = prev
        m = 1
      end
      while k >= cl
        st[m] = t[8192 + k]
        m += 1
        k = t.u16[k]
      end
      st[m] = k
      m += 1
      if c >= next
        st[0] = k
      end
      while m > 0
        m -= 1
        if w < n
          a[o + w] = st[m]
          w += 1
        end
      end
      if prev >= 0
        if next < 4096
          t.u16[next] = prev
          t[8192 + next] = k
          next += 1
          if next == 1 << size
            if size < 12
              size += 1
            end
          end
        end
      end
      prev = c
    end
  end
  ret 0
endfn

; ----------------------------------------------------------------
fn picx_decode base:i64 size:i64 -> i64
  s = static PXS
  for i 0 64
    s.u64[i] = 0
  end
  xs(X_END, base + size)
  e = base + size
  a = xle(base, 4)
  if a == 0x38464947
    if size < 14
      ret 1
    end
    for i 0 64
      pic_set(i, 0)
    end
    pic_set(PC_TURN, 1)
    ret gif_load(base, e)
  end
  if a == 0x46464952
    if xle(base + 8, 4) == 0x50424557
      for i 0 64
        pic_set(i, 0)
      end
      pic_set(PC_TURN, 1)
      picx_tab()
      vs(V_AO, -1)
      ret webp_chunks(base + 12, e, 0, 0)
    end
  end
  ret pic_decode(base, size)
endfn

fn picx_load base:i64 size:i64 -> i64
  rc = picx_decode(base, size)
  if rc == 0
    pic_end()
  end
  ret rc
endfn
