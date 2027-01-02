; glass.p: the NeOS material. A panel is a slab of thick glass over whatever is already in the frame:
;   * the backdrop is taken at quarter resolution, blurred, tinted and scaled back up (soft frosted body);
;   * the outer GL_BAND px are a lens: the backdrop is bent towards the middle, red, green and blue by
;     different amounts, so edges split light into colour the way real glass does;
;   * the edge catches a highlight, and a second one follows the pointer.
; Compact P-Type (lowered by `p op`). Uses fx.p (sdf, cover, mix, blur_h, blur_v) and wm.p (gget).
; material tint alpha blur passes rad (ui.p) sets the tint, its opacity 0..255 and the corner radius.
const GL_M 24
static GLS 8294400
static GLB 2457600
static GLT 2457600
static GLL 4096
; GLA: how dark a shadow is in each column beside the corner's middle, for the row at hand
static GLA 4096
static GLV 128
; blurred backdrops kept between frames: 8 slots of 8 cells (x, y, w, h, frame made) and their small images.
; While the water moves, a backdrop is blurred again every third frame, or at once when the panel moves or changes
; size. With still water every frame is blurred afresh, so a settled screen is exact.
static GLC 512
static GLCB 4587520
static GLF 16
const GL_SLOT 143360

fn gl_frame live:i64
  f = static GLF
  f.u64[0] = f.u64[0] + 1
  f.u64[1] = live
endfn

; the slot holding this panel, or the oldest one
fn gl_slot x:i64 y:i64 w:i64 h:i64 -> i64
  c = static GLC
  best = 0
  age = c.u64[4]
  for k 0 8
    at = k * 8
    if c.u64[at] == x
      if c.u64[at + 1] == y
        if c.u64[at + 2] == w
          if c.u64[at + 3] == h
            ret k
          end
        end
      end
    end
    if c.u64[at + 4] < age
      age = c.u64[at + 4]
      best = k
    end
  end
  ret best
endfn
; GLV cells: 0 origin x (sx), 1 origin y, 2 small width, 3 small height, 4 panel x, 5 panel y, 6 w, 7 h, 8 rad,
; 9 bezel depth

fn gv k:i64 -> i64
  g = static GLV
  ret g.u64[k]
endfn

fn gv_set k:i64 v:i64
  g = static GLV
  g.u64[k] = v
endfn

; take the backdrop around the panel at quarter size into GLRAW, then a blurred copy into GLB
fn gl_take fb:buf
  x = gv(4)
  y = gv(5)
  w = gv(6)
  h = gv(7)
  W = gget(G_W)
  H = gget(G_H)
  ox = x - GL_M
  oy = y - GL_M
  sw = (w + 2 * GL_M) / 4 + 2
  sh = (h + 2 * GL_M) / 4 + 2
  ; only what the clip needs, and six small pixels more to each side, as far as the blur reaches
  i0 = clamp((clx(x) - ox) / 4 - 6, 0, sw - 2)
  i1 = clamp((clx(x + w) - ox) / 4 + 9, i0 + 2, sw)
  j0 = clamp((cly(y) - oy) / 4 - 6, 0, sh - 2)
  j1 = clamp((cly(y + h) - oy) / 4 + 9, j0 + 2, sh)
  ox += i0 * 4
  oy += j0 * 4
  sw = i1 - i0
  sh = j1 - j0
  gv_set(0, ox)
  gv_set(1, oy)
  gv_set(2, sw)
  gv_set(3, sh)
  n = sw * sh * 4
  cells = sw * sh
  k = gl_slot(x, y, w, h)
  at = k * 8
  gc = static GLC
  gf = static GLF
  keep = static GLCB
  base = k * (GL_SLOT / 4)
  ; painted tile by tile (shell/part.p) a piece of glass is painted only when something behind it changed: no use for an old one
  tiles = rps(14) | rps(2)
  if tiles != 0
    cells = GL_SLOT
  end
  if cells <= GL_SLOT / 4
    if gc.u64[at] == x
      if gc.u64[at + 1] == y
        if gc.u64[at + 2] == w
          if gc.u64[at + 3] == h
            age = gf.u64[0] - gc.u64[at + 4]
            if gf.u64[1] == 0
              age = 3
            end
            if age < 3
              out = static GLB
              for i 0 cells
                out.u32[i] = keep.u32[base + i]
              end
              ret
            end
          end
        end
      end
    end
  end
  b = static GLB
  t = static GLT
  b = slice b 0 n
  t = slice t 0 n
  wm = W - 2
  hm = H - 2
  for j 0 sh
    py = oy + j * 4 + 1
    py = clamp(py, 0, hm)
    r0 = py * W
    r1 = r0 + W
    d = j * sw
    for i 0 sw
      px = ox + i * 4 + 1
      px = clamp(px, 0, wm)
      a = fb.u32[r0 + px]
      c = fb.u32[r1 + px + 1]
      v = ((a & 0xfefefe) >> 1) + ((c & 0xfefefe) >> 1)
      b.u32[d + i] = v
    end
  end
  fxset(FX_BLUR, 3)
  blur_h(b, t, sw)
  blur_v(t, b, sw)
  blur_h(b, t, sw)
  blur_v(t, b, sw)
  ; liquid glass makes what is behind it a little richer
  total = sw * sh
  for i 0 total
    c = b.u32[i]
    r = c >> 16
    g = (c >> 8) & 255
    bl = c & 255
    l = (r + g + g + bl) >> 2
    r = clamp(l + (r - l) * 5 / 4, 0, 255)
    g = clamp(l + (g - l) * 5 / 4, 0, 255)
    bl = clamp(l + (bl - l) * 5 / 4, 0, 255)
    b.u32[i] = (r << 16) | (g << 8) | bl
  end
  if cells <= GL_SLOT / 4
    for i 0 cells
      keep.u32[base + i] = b.u32[i]
    end
    gc.u64[at] = x
    gc.u64[at + 1] = y
    gc.u64[at + 2] = w
    gc.u64[at + 3] = h
    gc.u64[at + 4] = gf.u64[0]
  end
endfn

; keep the sharp frame where the lens will look: a band round the edge (rows y0..y1, columns x0..x1)
fn gl_keep fb:buf x0:i64 y0:i64 x1:i64 y1:i64
  W = gget(G_W)
  H = gget(G_H)
  keep = static GLS
  ; and no more than the clip's edge bends in
  a0 = clamp(imax(x0, clx(0) - 8), 0, W)
  a1 = clamp(imin(x1, clx(W) + 8), 0, W)
  b0 = clamp(imax(y0, cly(0) - 8), 0, H)
  b1 = clamp(imin(y1, cly(H) + 8), 0, H)
  for py b0 b1
    row = py * W
    for px a0 a1
      keep.u32[row + px] = fb.u32[row + px]
    end
  end
endfn

; the sharp frame as it was before this panel
fn gl_raw px:i64 py:i64 -> i64
  keep = static GLS
  W = gget(G_W)
  u = clamp(px, 0, W - 1)
  v = clamp(py, 0, gget(G_H) - 1)
  ret keep.u32[v * W + u]
endfn

; one pixel of the rim or a corner: d is the signed distance in 1/16 px (negative inside)
fn gl_rim fb:buf px:i64 py:i64 d:i64 body:i64
  cov = cover(d)
  if cov <= 0
    ret
  end
  p = py * gget(G_W) + px
  depth = (0 - d) / 16
  B = gv(9)
  c = body
  if depth < B
    x = gv(4)
    y = gv(5)
    w = gv(6)
    h = gv(7)
    r = gv(8)
    ; outward normal, length 256
    nx = 0
    ny = 0
    if px < x + r
      nx = px - x - r
    end
    if px >= x + w - r
      nx = px - x - w + r
    end
    if py < y + r
      ny = py - y - r
    end
    if py >= y + h - r
      ny = py - y - h + r
    end
    edge = 0
    if nx == 0
      if ny == 0
        edge = 1
      end
    end
    if edge == 1
      if px - x < B
        nx = 0 - 1
      end
      if x + w - px <= B
        nx = 1
      end
      if py - y < B
        ny = 0 - 1
      end
      if y + h - py <= B
        ny = 1
      end
    end
    len = isqrt(nx * nx + ny * ny) + 1
    nx = nx * 256 / len
    ny = ny * 256 / len
    ; a rounded bezel: its slope, and so the bend, is steep at the very edge and gone B px in
    t = depth * 256 / B
    rise = isqrt(512 * t - t * t)
    off = (256 - t) * B / (rise + 24)
    if off > B
      off = B
    end
    off = off * off / B
    ; each colour bends by its own amount: that is the fringe of colour along the edge
    kr = off * 14 / 16
    kb = off * 18 / 16
    cr = gl_raw(px - nx * kr / 256, py - ny * kr / 256)
    cg = gl_raw(px - nx * off / 256, py - ny * off / 256)
    cb = gl_raw(px - nx * kb / 256, py - ny * kb / 256)
    lens = (cr & 0xff0000) | (cg & 0x00ff00) | (cb & 0x0000ff)
    lens = mix(lens, fxget(FX_TINT), fxget(FX_ALPHA) / 3)
    fade = 256 - t
    c = mix(body, lens, clamp(fade * 3 / 2, 0, 256))
    if depth < 2
      ; light from the upper left catches the near edge and, more softly, the far one
      facing = (0 - nx - ny) * 181 / 256
      k = 40 + iabs(facing) * 100 / 256
      if facing < 0
        k = 40 + iabs(facing) * 60 / 256
      end
      ; the highlight that follows the pointer
      dx = px - gget(G_MX)
      dy = py - gget(G_MY)
      q = dx * dx + dy * dy
      if q < 40000
        k += (40000 - q) * 150 / 40000
      end
      ; dark glass in a dark room: the edge is a thin gleam, not a white line
      if ss_get(S_DARK) != 0
        k = k * 112 / 256
      end
      c = mix(c, 0xffffff, clamp(k, 0, 230))
    end
  end
  if cov >= 256
    fb.u32[p] = c
  else
    fb.u32[p] = mix(fb.u32[p], c, cov)
  end
endfn

; the same tint rules as below, noted for the GPU
fn glass_gpu x:i64 y:i64 w:i64 h:i64 B:i64
  th = ss_get(S_THEME)
  fx_rect(x, y, w, h, gv(8))
  tint = fxget(FX_TINT)
  al = imax(fxget(FX_ALPHA), th_data(th, 2))
  if th == TH_CLEAN
    if ss_get(S_DARK) != 0
      tint = lk_or(LK_GLASS, th_data(th, 4))
    end
  end
  if ss_get(S_CONTRAST) != 0
    al = 250
  end
  if w > gget(G_W)
    ; the whole screen out of focus (the sign-in screen): no panel of the look, as it was asked for
    tint = fxget(FX_TINT)
    al = fxget(FX_ALPHA)
  end
  gq_glass(tint, al, B)
endfn

fn glass fb:buf x:i64 y:i64 w:i64 h:i64
  cur_area(x, y, w, h, CU_ARROW)
  W = gget(G_W)
  H = gget(G_H)
  r = fxget(FX_RAD)
  if r > h / 2
    r = h / 2
  end
  gv_set(4, x)
  gv_set(5, y)
  gv_set(6, w)
  gv_set(7, h)
  gv_set(8, r)
  th = ss_get(S_THEME)
  if th == TH_MARBLE
    if ss_get(S_CONTRAST) == 0
      if gget(G_STAGE) == ST_DESK
        if gq_on() != 0
          fx_rect(x, y, w, h, r)
          gq_stone()
          ret
        end
        if rp_on() != 0
          fx_rect(x, y, w, h, r)
          k = rp_new(OP_STONE, x, y, x + w, y + h)
          rp_arg(k, 0, x)
          rp_arg(k, 1, y)
          rp_arg(k, 2, w)
          rp_arg(k, 3, h)
          rp_arg(k, 4, r)
          rp_arg(k, 5, rps(9))
          rp_seal(k, 6)
          ret
        end
        fxset(FX_RR, r)
        theme_stone(fb, x, y, w, h)
        fx_rect(x, y, w, h, r)
        ret
      end
    end
  end
  ; flat frosted glass: only the outermost pixels are a rim, bright and thin
  B = 2
  gv_set(9, B)
  if gq_on() != 0
    glass_gpu(x, y, w, h, B)
    ret
  end
  fx_rect(x, y, w, h, r)
  tint = fxget(FX_TINT)
  al = fxget(FX_ALPHA)
  ; Settings > Accessibility > High contrast: nearly solid glass
  al = imax(al, th_data(th, 2))
  if th == TH_CLEAN
    if ss_get(S_DARK) != 0
      tint = lk_or(LK_GLASS, th_data(th, 4))
    end
  end
  if ss_get(S_CONTRAST) != 0
    al = 250
  end
  if w > W
    ; the whole screen out of focus (the sign-in screen): no panel of the look, as it was asked for
    tint = fxget(FX_TINT)
    al = fxget(FX_ALPHA)
  end
  gv_set(10, tint)
  gv_set(11, al)
  if rp_on() != 0
    k = rp_new(OP_GLASS, x, y, x + w, y + h)
    rp_arg(k, 0, x)
    rp_arg(k, 1, y)
    rp_arg(k, 2, w)
    rp_arg(k, 3, h)
    rp_arg(k, 4, r)
    rp_arg(k, 5, B)
    rp_arg(k, 6, tint)
    rp_arg(k, 7, al)
    rp_arg(k, 8, fxget(FX_TINT))
    rp_arg(k, 9, fxget(FX_ALPHA))
    rp_arg(k, 10, ss_get(S_DARK))
    rp_glass(k, 11)
    ret
  end
  glass_under(fb)
  glass_body(fb)
endfn
; what is behind the glass in gv 4 to 11, as far as the clip shows it: sharp for the edge, and blurred
fn glass_under fb:buf
  x = gv(4)
  y = gv(5)
  w = gv(6)
  h = gv(7)
  r = gv(8)
  B = gv(9)
  gl_keep(fb, x - B, y - B, x + w + B, y + B * 2)
  gl_keep(fb, x - B, y + h - B * 2, x + w + B, y + h + B)
  gl_keep(fb, x - B, y + B * 2, x + B * 2, y + h - B * 2)
  gl_keep(fb, x + w - B * 2, y + B * 2, x + w + B, y + h - B * 2)
  ; the rim of a round corner lies up to a third of the radius inside the box, so the corners are kept whole: without this the
  ; rim there bent light from an older frame, which showed as grey flecks on a pale background
  gl_keep(fb, x - B, y - B, x + r, y + r)
  gl_keep(fb, x + w - r, y - B, x + w + B, y + r)
  gl_keep(fb, x - B, y + h - r, x + r, y + h + B)
  gl_keep(fb, x + w - r, y + h - r, x + w + B, y + h + B)
  gl_take(fb)
endfn
; the glass itself, in the clip
fn glass_body fb:buf
  W = gget(G_W)
  x = gv(4)
  y = gv(5)
  w = gv(6)
  h = gv(7)
  r = gv(8)
  B = gv(9)
  tint = gv(10)
  al = gv(11)
  b = static GLB
  ln = static GLL
  sw = gv(2)
  oy = gv(1)
  ox = gv(0)
  y0 = cly(y)
  y1 = cly(y + h)
  x0 = clx(x)
  x1 = clx(x + w)
  if x1 <= x0
    ret
  end
  i0 = (x0 - ox) / 4
  i1 = imin((x1 - ox) / 4 + 2, sw)
  edge = r
  if edge < B
    edge = B
  end
  for py y0 y1
    ; one tinted line of the blurred image, between the two nearest small rows
    v = py - oy
    a = v / 4 * sw
    fv = (v & 3) * 64
    for i i0 i1
      c = mix(b.u32[a + i], b.u32[a + sw + i], fv)
      ln.u32[i] = mix(c, tint, al)
    end
    row = py * W
    full = 0
    if py < y + edge
      full = 1
    end
    if py >= y + h - edge
      full = 1
    end
    lo = x + B
    hi = x + w - B
    if full == 1
      lo = x1
      hi = x1
    end
    lo = clamp(lo, x0, x1)
    hi = clamp(hi, lo, x1)
    ; between the corners the rim is B pixels high: below it the body shows as it is
    in0 = x1
    in1 = x1
    if full == 1
      if py > y + B
        if py < y + h - B - 1
          in0 = clamp(x + r, x0, x1)
          in1 = clamp(x + w - r, in0, x1)
        end
      end
      for px in0 in1
        u = px - ox
        fb.u32[row + px] = mix(ln.u32[u / 4], ln.u32[u / 4 + 1], (u & 3) * 64)
      end
    end
    e = imin(lo, in0)
    for px x0 e
      u = px - ox
      c = mix(ln.u32[u / 4], ln.u32[u / 4 + 1], (u & 3) * 64)
      d = sdf(px, py)
      gl_rim(fb, px, py, d, c)
    end
    if in1 < lo
      for px in1 lo
        u = px - ox
        c = mix(ln.u32[u / 4], ln.u32[u / 4 + 1], (u & 3) * 64)
        d = sdf(px, py)
        gl_rim(fb, px, py, d, c)
      end
    end
    ; the body: a straight copy, two-tap between small pixels. Four pixels lie between two small ones
    b4 = lo + ((ox - lo) & 3)
    e4 = b4
    if b4 < hi
      e4 = b4 + (hi - b4) / 4 * 4
      i = (b4 - ox) >> 2
      a = ln.u32[i]
      q = row + b4
      n4 = (e4 - b4) / 4
      for k 0 n4
        i += 1
        c = ln.u32[i]
        m = ((a & 0xfefefe) >> 1) + ((c & 0xfefefe) >> 1)
        t = (m & 0xfefefe) >> 1
        fb.u32[q] = a
        fb.u32[q + 1] = t + ((a & 0xfefefe) >> 1)
        fb.u32[q + 2] = m
        fb.u32[q + 3] = t + ((c & 0xfefefe) >> 1)
        a = c
        q += 4
      end
    end
    px = lo
    while px < hi
      if px == b4
        px = e4
        if px >= hi
          break
        end
      end
      u = px - ox
      i = u >> 2
      a = ln.u32[i]
      c = ln.u32[i + 1]
      m = ((a & 0xfefefe) >> 1) + ((c & 0xfefefe) >> 1)
      f = u & 3
      if f == 0
        m = a
      end
      if f == 1
        m = ((m & 0xfefefe) >> 1) + ((a & 0xfefefe) >> 1)
      end
      if f == 3
        m = ((m & 0xfefefe) >> 1) + ((c & 0xfefefe) >> 1)
      end
      fb.u32[row + px] = m
      px += 1
    end
    for px hi x1
      u = px - ox
      c = mix(ln.u32[u / 4], ln.u32[u / 4 + 1], (u & 3) * 64)
      d = sdf(px, py)
      gl_rim(fb, px, py, d, c)
    end
  end
endfn

; how dark (0..256) a shadow of spread s and darkness a is, d sixteenths of a pixel outside the panel
fn sh_dark d:i64 s:i64 a:i64 -> i64
  s16 = s * 16
  if d >= s16
    ret 0
  end
  k = imin(s16 - d, s16) * 256 / s16
  ret (k * k >> 8) * a >> 8
endfn
; a pixel k parts of 256 darker
fn sh_on c:i64 k:i64 -> i64
  k = 256 - k
  ret ((c & 0xff00ff) * k >> 8 & 0xff00ff) | ((c & 0xff00) * k >> 8 & 0xff00)
endfn
; n pixels from pixel p on, k parts of 256 darker
fn gl_dim fb:buf p:i64 n:i64 k:i64
  if k == 0
    ret
  end
  e = p + n
  if (p & 1) != 0
    if n > 0
      fb.u32[p] = sh_on(fb.u32[p], k)
      p += 1
    end
  end
  k2 = 256 - k
  while p + 1 < e
    c = fb.u64[p >> 1]
    fb.u64[p >> 1] = ((c & 0x00ff00ff00ff00ff) * k2 >> 8 & 0x00ff00ff00ff00ff) | ((c >> 8 & 0x000000ff000000ff) * k2 & 0x0000ff000000ff00)
    p += 2
  end
  if p < e
    fb.u32[p] = sh_on(fb.u32[p], k)
  end
endfn

; n pixels from pixel p on, each mixed with colour col at opacity a (0..256), two at a time and to the bit as mix does it
fn gl_tint fb:buf p:i64 n:i64 col:i64 a:i64
  if n <= 0
    ret
  end
  e = p + n
  if (p & 1) != 0
    fb.u32[p] = mix(fb.u32[p], col, a)
    p += 1
  end
  na = 256 - a
  rb = col & 0xff00ff
  rb = (rb | rb << 32) * a
  g = col >> 8 & 255
  g = (g | g << 32) * a
  while p + 1 < e
    c = fb.u64[p >> 1]
    q = ((c & 0x00ff00ff00ff00ff) * na + rb) >> 8
    c = (c >> 8 & 0x000000ff000000ff) * na + g
    fb.u64[p >> 1] = (q & 0x00ff00ff00ff00ff) | (c & 0x0000ff000000ff00)
    p += 2
  end
  if p < e
    fb.u32[p] = mix(fb.u32[p], col, a)
  end
endfn

; soft shadow around the current fx_rect: offset dy, spread s, darkness a (0..256). Only what shows outside the
; panel is painted, so it costs the area of a frame, not of the whole panel.
fn glass_shadow fb:buf dy:i64 s:i64 a:i64
  ; in the pale room shadows are soft: a dark one would look like dirt on the pink
  if th_soda() != 0
    a = a * 2 / 5
  end
  if gq_on() != 0
    gq_shadow(dy, s, a)
    ret
  end
  if rp_on() != 0
    x = fxget(FX_RX)
    y = fxget(FX_RY)
    k = rp_new(OP_SHADOW, x - s, y - s + dy, x + fxget(FX_RW) + s, y + fxget(FX_RH) + s + dy)
    rp_box(k, 0)
    rp_arg(k, 5, dy)
    rp_arg(k, 6, s)
    rp_arg(k, 7, a)
    rp_seal(k, 8)
    ret
  end
  shadow_cpu(fb, dy, s, a)
endfn
fn shadow_cpu fb:buf dy:i64 s:i64 a:i64
  W = gget(G_W)
  H = gget(G_H)
  rx = fxget(FX_RX)
  ry = fxget(FX_RY)
  rw = fxget(FX_RW)
  rh = fxget(FX_RH)
  rr = fxget(FX_RR)
  x0 = clx(rx - s)
  x1 = clx(rx + rw + s)
  y0 = cly(ry - s + dy)
  y1 = cly(ry + rh + s + dy)
  ; a row that lies n pixels beyond the middle of the corners (or beside the straight sides, n below 0) is as dark m pixels beyond it
  ; on the left as on the right, and the same all the way between: worked out once for all rows with the same n
  t = static GLA
  was = 0 - 9
  flat = 0
  cl = rx + rr - 1
  cr = rx + rw - rr
  zl = clamp(cl + 1, x0, x1)
  zr = clamp(cr, zl, x1)
  for py y0 y1
    row = py * W
    sy = py - dy
    n = imax(imax(ry + rr - 1 - sy, sy - ry - rh + rr), 0 - 1)
    if n != was
      was = n
      e = rr + s
      for m 0 e
        t.u16[m] = sh_dark(sdf(cl - m, sy), s, a)
      end
      flat = sh_dark(sdf(cl + 1, sy), s, a)
    end
    lo = x1
    hi = x1
    if py >= ry + rr
      if py < ry + rh - rr
        lo = clamp(rx + 1, x0, x1)
        hi = clamp(rx + rw - 1, lo, x1)
      end
    end
    ; what shows of the row is x0..lo and hi..x1: each in up to three parts, left corner, between, right corner
    for seg 0 2
      a0 = x0
      a1 = lo
      if seg == 1
        a0 = hi
        a1 = x1
      end
      px = a0
      e = imin(a1, zl)
      while px < e
        fb.u32[row + px] = sh_on(fb.u32[row + px], t.u16[cl - px])
        px += 1
      end
      e = imin(a1, zr)
      if px < e
        gl_dim(fb, row + px, e - px, flat)
        px = e
      end
      while px < a1
        fb.u32[row + px] = sh_on(fb.u32[row + px], t.u16[px - cr])
        px += 1
      end
    end
  end
endfn
