; gpu/draw.p: the desktop's drawing, written down for a graphics processor.
; While GQ_ON is set, the drawing functions of the shell (flat, glyph, img, glass, glass_shadow, ic_seg, ux_ring, the wallpapers,
; the fades) do not touch FB. Each one notes a quad here instead: 16 whole numbers that the shaders in gpu/shaders.py read.
; gpu/exec.p turns the finished list into passes and hands them to the driver (gpu/virgl.p or gpu/svga.p).
; Nothing in this file needs the hardware capability, so the shell and the apps stay without it.
; RULE: code that writes pixels straight into FB is invisible in GPU mode. Draw through the functions above (tests/test_gpu.py checks).
; Compact P-Type (lowered by `p op`).
const GQ_MAX 16384
static GQI 1048576
static GQC 65536
static GQU 65536
static GQS 256
; GQS cells: 0 on, 1 quads, 2 commands, 3 uploads, 4 first quad not yet in a command, 5 glyph shelf x, 6 y, 7 height, 8 image shelf x,
; 9 y, 10 height, 11 atlas full, 12 frame before kept, 13 water steps to run, 14 drops waiting, 15 quads left out,
; 16 the guesses for the glass were sent, 17 which small pictures were sent (a bit each), 19 0 until the sheet of pictures hears that the card has started anew, 20 share of the new frame,
; 21 brightness red green blue (0..256, 9 bits each), 22 atlas entries, 23 a GPU is in use (0 = the processor draws), 24 its kind,
; 25 how far the lava's newest step is blended in (of 256), 26 how often pictures in the atlases were thrown away
; a command is 8 cells in GQC: kind and seven numbers
const GC_DRAW 1
const GC_GLASS 2
const GC_SNAP 3
const GC_LAMP 4
const GC_STONE 5
const GC_KEEP 6
; quad kinds, as in gpu/shaders.py
const GK_FILL 1
const GK_SHADOW 2
const GK_GLYPH 3
const GK_IMAGE 4
const GK_STROKE 5
const GK_RING 6
const GK_SNAP 7
const GK_STONE 8
const GK_PICTURE 9
const GK_BUBBLE 10
const GK_HALO 11
const GK_GRAD 12
const GK_SPARK 13
const GK_THUMB 14
; textures (gpu/exec.p makes them)
const GT_SCENE 0
const GT_COPY 1
const GT_SNAP 2
const GT_OLD 3
const GT_OUT 4
const GT_QA 5
const GT_QB 6
const GT_PAINT 7
const GT_W0 8
const GT_W1 9
const GT_GLYPH 10
const GT_IMAGE 11
const GT_PIC 12
const GT_THUMB 13
; the lamp: first guesses for the glass, the lava's last two steps, the lava drawn finer, and what is kept of the glass:
; its light in front and behind, and two ways through the lava with two pictures each
const GT_GUESS 14
const GT_FL0 15
const GT_FL1 16
const GT_FLOW 17
const GT_LIGHT 18
const GT_WAY 20
; the lamp before it sways
const GT_LAMP 24
; the strip as the processor lights it (shell/lava.p, LVM): the card only shows it
const GT_STRIP 25
const GT_N 26
; where glyphs and images went in their atlas: open addressing, asset offset + 1 << 32 | x << 16 | y
const GA_N 4096
static GQA 32768
static GQD 1024

fn gq_on -> i64
  s = static GQS
  ret s.u64[0]
endfn

fn gq_get k:i64 -> i64
  s = static GQS
  ret s.u64[k]
endfn

fn gq_set k:i64 v:i64
  s = static GQS
  s.u64[k] = v
endfn

; forget the atlases: every glyph and image is sent again when it is next drawn
fn gq_forget
  a = static GQA
  for i 0 GA_N
    a.u64[i] = 0
  end
  for k 5 12
    gq_set(k, 0)
  end
  gq_set(22, 0)
  gq_set(26, gq_get(26) + 1)
endfn

; start noting a frame
fn gq_begin
  if gq_get(11) != 0
    gq_forget()
  end
  gq_set(1, 0)
  gq_set(2, 0)
  gq_set(3, 0)
  gq_set(4, 0)
  gq_set(12, 0)
  gq_set(15, 0)
  gq_set(20, 256)
  gq_set(21, 0x4020100)
  gq_set(0, 1)
endfn

fn gq_end
  gq_flush()
  gq_set(0, 0)
endfn

; a new command; returns its first cell (the last slot is reused when a frame has too many)
fn gq_cmd kind:i64 -> i64
  c = static GQC
  n = gq_get(2)
  if n > 1020
    n = 1020
    gq_set(15, gq_get(15) + 1)
  end
  gq_set(2, n + 1)
  c.u64[n * 8] = kind
  ret n * 8
endfn

; the quads noted since the last command become one draw
fn gq_flush
  a = gq_get(4)
  b = gq_get(1)
  if a == b
    ret
  end
  k = gq_cmd(GC_DRAW)
  c = static GQC
  c.u64[k + 1] = a
  c.u64[k + 2] = b - a
  gq_set(4, b)
endfn

; a new quad (the last 1000 places are for the passes of gpu/exec.p) over x y w h; returns the index of its first number, the other twelve are zero
fn gq_quad x:i64 y:i64 w:i64 h:i64 kind:i64 -> i64
  q = static GQI
  n = gq_get(1)
  top = GQ_MAX - 1
  if gq_on() != 0
    top = GQ_MAX - 1000
  end
  if n >= top
    n = top
    gq_set(15, gq_get(15) + 1)
  else
    gq_set(1, n + 1)
  end
  k = n * 16
  q.u32[k] = x
  q.u32[k + 1] = y
  q.u32[k + 2] = w
  q.u32[k + 3] = h
  q.u32[k + 4] = kind
  for i 5 16
    q.u32[k + i] = 0
  end
  ret k
endfn

fn gq_put k:i64 v:i64
  q = static GQI
  q.u32[k] = v
endfn

; the current fx_rect as the quad's shape
fn gq_shape k:i64
  q = static GQI
  q.u32[k + 8] = fxget(FX_RX)
  q.u32[k + 9] = fxget(FX_RY)
  q.u32[k + 10] = fxget(FX_RW)
  q.u32[k + 11] = fxget(FX_RH)
  q.u32[k + 12] = fxget(FX_RR)
endfn

; ---------------------------------------------------------------- one function per drawing function
; fx_fill: the current fx_rect in colour col, opacity a (0..256)
fn gq_fill col:i64 a:i64
  k = gq_quad(fxget(FX_RX), fxget(FX_RY), fxget(FX_RW), fxget(FX_RH), GK_FILL)
  gq_shape(k)
  gq_put(k + 5, a)
  gq_put(k + 13, col)
endfn

; glass_shadow: soft shadow of the current fx_rect
fn gq_shadow dy:i64 s:i64 a:i64
  x = fxget(FX_RX) - s
  y = fxget(FX_RY) - s + dy
  k = gq_quad(x, y, fxget(FX_RW) + 2 * s, fxget(FX_RH) + 2 * s, GK_SHADOW)
  gq_shape(k)
  gq_put(k + 5, a)
  gq_put(k + 6, 1)
  gq_put(k + 14, dy)
  gq_put(k + 15, s)
endfn

; ic_seg: ends in 1/16 px, packed as there; box is x << 48 | y << 32 | w << 16 | h
fn gq_stroke p:i64 q:i64 wc:i64 box:i64
  k = gq_quad(box >> 48, (box >> 32) & 0xffff, (box >> 16) & 0xffff, box & 0xffff, GK_STROKE)
  gq_put(k + 5, 256)
  gq_put(k + 8, p >> 16)
  gq_put(k + 9, p & 0xffff)
  gq_put(k + 10, q >> 16)
  gq_put(k + 11, q & 0xffff)
  gq_put(k + 13, wc & 0xffffff)
  gq_put(k + 14, wc >> 32)
endfn

; ux_ring: the outline of the current fx_rect
fn gq_ring col:i64
  k = gq_quad(fxget(FX_RX) - 1, fxget(FX_RY) - 1, fxget(FX_RW) + 2, fxget(FX_RH) + 2, GK_RING)
  gq_shape(k)
  gq_put(k + 5, 220)
  gq_put(k + 13, col)
endfn

; note an upload: texture, first byte in its memory, bytes per row << 32, then x y w h
fn gq_up t:i64 ofs:i64 xy:i64 wh:i64 stride:i64
  u = static GQU
  n = gq_get(3)
  if n >= 1600
    gq_set(15, gq_get(15) + 1)
    ret
  end
  k = n * 5
  u.u64[k] = t
  u.u64[k + 1] = ofs
  u.u64[k + 2] = xy
  u.u64[k + 3] = wh
  u.u64[k + 4] = stride
  gq_set(3, n + 1)
endfn

; where the picture at asset offset ofs (w x h) sits in atlas t: x << 16 | y. Sent on first use; -1 when it cannot be placed now
fn gq_find t:i64 ofs:i64 w:i64 h:i64 -> i64
  a = static GQA
  key = ofs + 1
  i = (key * 40503 >> 7) & (GA_N - 1)
  loop
    e = a.u64[i]
    if e == 0
      break
    end
    if e >> 32 == key
      ret e & 0xffffffff
    end
    i = (i + 1) & (GA_N - 1)
  end
  ; not there yet: next place on the shelf
  c = 5
  bpp = 1
  if t == GT_IMAGE
    c = 8
    bpp = 4
  end
  if w > 2048
    ret 0 - 1
  end
  x = gq_get(c)
  y = gq_get(c + 1)
  sh = gq_get(c + 2)
  if x + w > 2048
    x = 0
    y = y + sh
    sh = 0
  end
  full = 0
  if y + h > 2048
    full = 1
  end
  if gq_get(22) > GA_N * 3 / 4
    full = 1
  end
  if gq_get(3) >= 1590
    full = 1
  end
  if full != 0
    gq_set(11, 1)
    ret 0 - 1
  end
  gq_set(c, x + w)
  gq_set(c + 1, y)
  gq_set(c + 2, imax(sh, h))
  a.u64[i] = (key << 32) | (x << 16) | y
  gq_set(22, gq_get(22) + 1)
  gq_up(t, ofs, (x << 16) | y, (w << 16) | h, w * bpp)
  ret (x << 16) | y
endfn

; a picture from an atlas: xy and wh packed x << 16 | y (x and y may be negative, so they are biased by 4096)
fn gq_sprite t:i64 ofs:i64 xy:i64 wh:i64 col:i64 a:i64
  w = wh >> 16
  h = wh & 0xffff
  if w * h == 0
    ret
  end
  at = gq_find(t, ofs, w, h)
  if at < 0
    ret
  end
  x = (xy >> 16) - 4096
  y = (xy & 0xffff) - 4096
  kind = GK_GLYPH
  if t == GT_IMAGE
    kind = GK_IMAGE
  end
  k = gq_quad(x, y, w, h, kind)
  gq_put(k + 5, a)
  gq_put(k + 8, at >> 16)
  gq_put(k + 9, at & 0xffff)
  gq_put(k + 10, x)
  gq_put(k + 11, y)
  gq_put(k + 13, col)
endfn

fn gq_glyph ofs:i64 x:i64 y:i64 wh:i64 col:i64
  gq_sprite(GT_GLYPH, ofs, ((x + 4096) << 16) | (y + 4096), wh, col, 256)
endfn

fn gq_image ofs:i64 x:i64 y:i64 wh:i64 ga:i64
  gq_sprite(GT_IMAGE, ofs, ((x + 4096) << 16) | (y + 4096), wh, 0, ga)
endfn

; glass over what is drawn so far. depth: bezel depth
fn gq_glass tint:i64 alpha:i64 depth:i64
  gq_flush()
  k = gq_quad(fxget(FX_RX), fxget(FX_RY), fxget(FX_RW), fxget(FX_RH), GC_GLASS)
  gq_shape(k)
  gq_put(k + 5, depth)
  gq_put(k + 6, alpha)
  gq_put(k + 13, tint)
  gq_put(k + 14, gget(G_MX))
  gq_put(k + 15, gget(G_MY))
  gq_set(4, gq_get(1))
  c = static GQC
  m = gq_cmd(GC_GLASS)
  c.u64[m + 1] = k / 16
endfn

; theme_stone
fn gq_stone
  k = gq_quad(fxget(FX_RX), fxget(FX_RY), fxget(FX_RW), fxget(FX_RH), GK_STONE)
  gq_shape(k)
endfn

; snap_rect and blend_rect: keep a rectangle, later lay it over at opacity 256 - al
fn gq_snap x:i64 y:i64 w:i64 h:i64
  gq_flush()
  c = static GQC
  m = gq_cmd(GC_SNAP)
  c.u64[m + 1] = x
  c.u64[m + 2] = y
  c.u64[m + 3] = w
  c.u64[m + 4] = h
endfn
fn gq_blend x:i64 y:i64 w:i64 h:i64 al:i64
  k = gq_quad(x, y, w, h, GK_SNAP)
  gq_put(k + 5, 256 - al)
endfn

; a piece of the sheet of pictures (apps/pic.p): pixel src (x << 16 | y) of the sheet lies at ox oy, z zoom in percent; box as in
; gq_stroke. lim: 0 every pixel a square, else smooth, and the picture has so many pixels from src on (w << 16 | h). What changed in the
; sheet is sent by who draws (pix_paint in apps/viewer.p)
fn gq_pix ox:i64 oy:i64 z:i64 box:i64 src:i64 lim:i64
  k = gq_quad(box >> 48, (box >> 32) & 0xffff, (box >> 16) & 0xffff, box & 0xffff, GK_PICTURE)
  gq_put(k + 6, src >> 16)
  gq_put(k + 7, src & 0xffff)
  gq_put(k + 8, ox)
  gq_put(k + 9, oy)
  gq_put(k + 10, z)
  gq_put(k + 11, lim >> 16)
  gq_put(k + 12, lim & 0xffff)
endfn

; small picture i of the app drawer (shell/desk.p THB, 116 x 104 each) in the current fx_rect
fn gq_thumb i:i64
  if ((gq_get(17) >> i) & 1) == 0
    gq_set(17, gq_get(17) | (1 << i))
    gq_up(GT_THUMB, i * 104 * 4320, i * 104, (116 << 16) | 104, 4320)
  end
  k = gq_quad(fxget(FX_RX), fxget(FX_RY), fxget(FX_RW), fxget(FX_RH), GK_THUMB)
  gq_shape(k)
  gq_put(k + 6, i * 104)
endfn
; a small picture of a window from the same texture at cx cy, shrunk k / 1024 pixels of it to one, in the current fx_rect
fn gq_winthumb cx:i64 cy:i64 k:i64
  q = gq_quad(fxget(FX_RX), fxget(FX_RY), fxget(FX_RW), fxget(FX_RH), GK_THUMB)
  gq_shape(q)
  gq_put(q + 6, cy)
  gq_put(q + 7, cx)
  gq_put(q + 14, k)
endfn
; picture i has changed: send it again when it is next drawn
fn gq_thumb_new i:i64
  gq_set(17, gq_get(17) & (15 - (1 << i)))
endfn

; ---------------------------------------------------------------- wallpaper
; a drop into the water, kept until the next step
fn gq_drop gx:i64 gy:i64 amp:i64
  d = static GQD
  n = gq_get(14)
  if n >= 32
    ret
  end
  d.u64[n * 3] = gx
  d.u64[n * 3 + 1] = gy
  d.u64[n * 3 + 2] = amp
  gq_set(14, n + 1)
endfn

; the lava lamp (shell/lava.p) on screen rows y0 and below, painting offset ox oy
fn gq_lamp y0:i64 ox:i64 oy:i64
  gq_flush()
  f = static FLC
  if gq_get(16) == 0
    gq_set(16, 1)
    gq_up(GT_GUESS, lv_part(0), 0, (768 << 16) | 36, 768)
    f.u64[7] = 3
    ; a card that starts, or starts again, has no picture of the lamp to keep
    gq_set(26, 1)
  end
  for i 0 2
    if (f.u64[7] >> i & 1) != 0
      gq_up(GT_FL0 + i, i * 131072, 0, (512 << 16) | 64, 2048)
    end
  end
  f.u64[7] = 0
  k = gq_quad(0, y0, gget(G_W), gget(G_H) - y0, GC_LAMP)
  gq_put(k + 14, ox)
  gq_put(k + 15, oy)
  gq_set(4, gq_get(1))
  c = static GQC
  m = gq_cmd(GC_LAMP)
  c.u64[m + 1] = k / 16
endfn
; shell/draw2.p: halo and grad on the current fx_rect, spark in the box x y w h
fn gq_halo s:i64 col:i64 a:i64
  k = gq_quad(fxget(FX_RX) - s, fxget(FX_RY) - s, fxget(FX_RW) + 2 * s, fxget(FX_RH) + 2 * s, GK_HALO)
  gq_shape(k)
  gq_put(k + 5, a)
  gq_put(k + 6, s)
  gq_put(k + 13, col)
endfn
fn gq_grad c1:i64 c2:i64 a:i64
  k = gq_quad(fxget(FX_RX), fxget(FX_RY), fxget(FX_RW), fxget(FX_RH), GK_GRAD)
  gq_shape(k)
  gq_put(k + 5, a)
  gq_put(k + 6, c2 >> 16)
  gq_put(k + 7, (c2 >> 8) & 255)
  gq_put(k + 13, c1)
  gq_put(k + 14, c2 & 255)
endfn
; one quad for each piece of the line between two values
fn gq_spark x:i64 y:i64 whc:i64 v:buf64 nm:i64
  w = whc >> 40
  h = (whc >> 24) & 65535
  n = nm >> 40
  mx = imax(nm & 0xffffffffff, 1)
  m = n - 1
  for i 0 m
    e0 = (i * (w - 1) + m - 1) / m
    e1 = ((i + 1) * (w - 1) + m - 1) / m
    if i == m - 1
      e1 = w
    end
    if e1 > e0
      a = imin(v.u64[i], mx) * 256
      b = imin(v.u64[i + 1], mx) * 256
      k = gq_quad(x + e0, y, e1 - e0, h, GK_SPARK)
      gq_put(k + 5, (h - 2) * 16 - a * (h - 4) / mx / 16)
      gq_put(k + 6, (h - 2) * 16 - b * (h - 4) / mx / 16)
      gq_put(k + 7, i)
      gq_put(k + 8, x)
      gq_put(k + 9, y)
      gq_put(k + 10, w)
      gq_put(k + 11, h)
      gq_put(k + 12, m)
      gq_put(k + 13, whc & 0xffffff)
    end
  end
endfn

; a glass bubble: centre in quarters of a pixel, radius in pixels
fn gq_bubble x:i64 y:i64 r:i64
  k = gq_quad(x / 4 - r - 2, y / 4 - r - 2, r * 2 + 4, r * 2 + 4, GK_BUBBLE)
  gq_put(k + 8, x)
  gq_put(k + 9, y)
  gq_put(k + 10, r)
endfn

; the painted wallpaper on the rows above y1; live: seen through moving water
fn gq_paint live:i64 y1:i64 ox:i64 oy:i64
  gq_flush()
  k = gq_quad(0, 0, gget(G_W), y1, GC_STONE)
  gq_put(k + 5, live)
  gq_put(k + 14, ox)
  gq_put(k + 15, oy)
  gq_set(4, gq_get(1))
  c = static GQC
  m = gq_cmd(GC_STONE)
  c.u64[m + 1] = k / 16
endfn
