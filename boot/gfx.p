; ---------------------------------------------------------------- NeoGlass drawing kit for NeoBoot (1920x1080)
; Anti-aliased text from the asset pack's glyph atlases (Inter, JetBrains Mono), premultiplied image blits,
; cards, gradient pills and the facet-pattern background. Shapes reuse lib/fx.p (dP): fx_rect, fx_fill, fx_shadow.
const BGC 0xfdf6f6
const INK 0x300f12
const CHERRY 0xc8102e
const DEEP 0x9f0b24
const TINT 0xfbe9ec
const HAIR 0xebd5da
const MUTED 0x7d5c62
const WHITE 0xffffff

; ---- text
; draw one glyph with its top-left from the font table; returns the advance in quarter pixels
; the size being drawn: SW x SH, or the smaller screen the desktop was set to (rows are gw pixels long)
static GDIM 16

fn gfx_size w:i64 h:i64
  d = static GDIM
  st64 d 0 w
  st64 d 1 h
endfn

fn gfx_w -> i64
  d = static GDIM
  v = ld64 d 0
  if eq v 0
    v = SW
  end
  ret v
endfn

fn gfx_h -> i64
  d = static GDIM
  v = ld64 d 1
  if eq v 0
    v = SH
  end
  ret v
endfn

; a font holds GLYPH_N letters (tools/mkassets.py). A byte past them, from a file that is no plain text, is drawn as "?":
; its place in the table would hold another table's bytes, and a size and place read from there can be anywhere in memory
const GLYPH_N 144
fn glyph_ok code:i64 -> i64
  if uge code GLYPH_N
    ret 63
  end
  ret code
endfn

fn glyph fnt:i64 code:i64 x:i64 y:i64 col:i64 -> i64
  gw = call gfx_w
  gh = call gfx_h
  fb = static FB
  a = static ASSETS
  r = call glyph_ok code
  r = mul r 16
  r = add r fnt
  q = shr r 2
  off = ld32 a q
  q = shr r 1
  q = add q 2
  w = ld16 a q
  q = add q 1
  h = ld16 a q
  q = add q 1
  bx = ld16 a q
  bx = shl bx 48
  bx = sar bx 48
  q = add q 1
  by = ld16 a q
  by = shl by 48
  by = sar by 48
  q = add q 1
  adv = ld16 a q
  x0 = add x bx
  y0 = add y by
  gpu = call gq_on
  if ne gpu 0
    wh = shl w 16
    wh = or wh h
    call gq_glyph off x0 y0 wh col
    ret adv
  end
  for j 0 h
    yy = add y0 j
    if ult yy gh
      row = mul yy gw
      src = mul j w
      src = add src off
      for i 0 w
        k = add src i
        c = ld8 a k
        if ne c 0
          xx = add x0 i
          if ult xx gw
            p = add row xx
            d = ld32 fb p
            c2 = shr c 7
            c = add c c2
            d = call mix d col c
            st32 fb p d
          end
        end
      end
    end
  end
  ret adv
endfn

fn glyph_adv fnt:i64 code:i64 -> i64
  a = static ASSETS
  r = call glyph_ok code
  r = mul r 16
  r = add r fnt
  q = shr r 1
  q = add q 6
  adv = ld16 a q
  ret adv
endfn

; draw bytes of s at x (left) and baseline y; returns the width in pixels
fn tbuf fnt:i64 x:i64 y:i64 s:buf col:i64 -> i64
  n = len s
  x4 = shl x 2
  for i 0 n
    c = ld8 s i
    xx = shr x4 2
    adv = call glyph fnt c xx y col
    x4 = add x4 adv
  end
  w = shr x4 2
  w = sub w x
  ret w
endfn

fn tbuf_w fnt:i64 s:buf -> i64
  n = len s
  x4 = 0
  for i 0 n
    c = ld8 s i
    adv = call glyph_adv fnt c
    x4 = add x4 adv
  end
  w = shr x4 2
  ret w
endfn

fn tx fnt:i64 x:i64 y:i64 k:i64 col:i64 -> i64
  b = static NTXT
  n = call ntext k
  s = slice b 0 n
  w = call tbuf fnt x y s col
  ret w
endfn

fn tx_w fnt:i64 k:i64 -> i64
  b = static NTXT
  n = call ntext k
  s = slice b 0 n
  w = call tbuf_w fnt s
  ret w
endfn

fn txc fnt:i64 cx:i64 y:i64 k:i64 col:i64
  w = call tx_w fnt k
  w = shr w 1
  x = sub cx w
  w = call tx fnt x y k col
endfn

fn txr fnt:i64 rx:i64 y:i64 k:i64 col:i64
  w = call tx_w fnt k
  x = sub rx w
  w = call tx fnt x y k col
endfn

; ---- images: premultiplied 0xAARRGGBB, global alpha ga 0..256
fn img ofs:i64 x:i64 y:i64 w:i64 h:i64 ga:i64
  gpu = call gq_on
  if ne gpu 0
    wh = shl w 16
    wh = or wh h
    call gq_image ofs x y wh ga
    ret
  end
  gw = call gfx_w
  gh = call gfx_h
  fb = static FB
  a = static ASSETS
  base = shr ofs 2
  for j 0 h
    yy = add y j
    if ult yy gh
      row = mul yy gw
      src = mul j w
      src = add src base
      for i 0 w
        k = add src i
        s = ld32 a k
        al = shr s 24
        if ne al 0
          xx = add x i
          if ult xx gw
            p = add row xx
            d = ld32 fb p
            d = call blend_pm d s ga
            st32 fb p d
          end
        end
      end
    end
  end
endfn

; dst over-composited by premultiplied src at global alpha ga (0..256)
fn blend_pm d:i64 s:i64 ga:i64 -> i64
  al = shr s 24
  al = mul al ga
  al = shr al 8
  inv = sub 256 al
  r = shr s 16
  r = and r 255
  r = mul r ga
  r = shr r 8
  dr = shr d 16
  dr = and dr 255
  dr = mul dr inv
  dr = shr dr 8
  r = add r dr
  g = shr s 8
  g = and g 255
  g = mul g ga
  g = shr g 8
  dg = shr d 8
  dg = and dg 255
  dg = mul dg inv
  dg = shr dg 8
  g = add g dg
  b = and s 255
  b = mul b ga
  b = shr b 8
  db = and d 255
  db = mul db inv
  db = shr db 8
  b = add b db
  r = call clamp r 0 255
  g = call clamp g 0 255
  b = call clamp b 0 255
  r = shl r 16
  g = shl g 8
  r = or r g
  r = or r b
  ret r
endfn

; ---- shapes
fn rr x:i64 y:i64 w:i64 h:i64 r:i64 ca:i64
  gw = call gfx_w
  gh = call gfx_h
  col = and ca 0xffffff
  a = shr ca 24
  if eq a 255
    a = 256
  end
  call fx_rect x y w h r
  v = static FXV
  rad = ld64 v FX_RR
  x0 = call clamp x 0 gw
  xe = add x w
  x1 = call clamp xe 0 gw
  y0 = call clamp y 0 gh
  ye = add y h
  y1 = call clamp ye 0 gh
  ; straight band: no corner can touch these rows, so every pixel is fully covered
  b0 = add y rad
  b1 = sub ye rad
  ; columns that can hold a corner
  c0 = add x rad
  c1 = sub xe rad
  for py y0 y1
    band = 0
    if ge py b0
      if lt py b1
        band = 1
      end
    end
    if eq band 1
      call span py x0 x1 col a
    else
      ca0 = call clamp c0 x0 x1
      ca1 = call clamp c1 x0 x1
      call span_aa py x0 ca0 col a
      call span py ca0 ca1 col a
      call span_aa py ca1 x1 col a
    end
  end
endfn

; blend col at alpha a (0..256) over one row of pixels [xa, xb)
fn span py:i64 xa:i64 xb:i64 col:i64 a:i64
  gw = call gfx_w
  fb = static FB
  row = mul py gw
  i0 = add row xa
  i1 = add row xb
  if eq a 256
    for i i0 i1
      st32 fb i col
    end
    ret
  end
  for i i0 i1
    p = ld32 fb i
    p = call mix p col a
    st32 fb i p
  end
endfn

; the same with antialiased coverage from the current shape (corner columns)
fn span_aa py:i64 xa:i64 xb:i64 col:i64 a:i64
  gw = call gfx_w
  fb = static FB
  row = mul py gw
  for px xa xb
    d = call sdf px py
    cv = call cover d
    if gt cv 0
      k = mul cv a
      k = shr k 8
      i = add row px
      p = ld32 fb i
      p = call mix p col k
      st32 fb i p
    end
  end
endfn

; glass card: drop shadow, hairline edge, frosted white body, top gloss line
fn ncard x:i64 y:i64 w:i64 h:i64 r:i64
  fb = static FB
  call fx_rect x y w h r
  call soft_shadow 24 64 22 0x5a1020
  call soft_shadow 2 8 20 0x5a1020
  call rr x y w h r 0xffe3c9cf
  x1 = add x 1
  y1 = add y 1
  w1 = sub w 2
  h1 = sub h 2
  r1 = sub r 1
  call rr x1 y1 w1 h1 r1 0xf0ffffff
  gx = add x r
  gw = mul r 2
  gw = sub w gw
  call rr gx y1 gw 1 0 0xffffffff
endfn

; plain hairline row card (unselected list item)
fn row_card x:i64 y:i64 w:i64 h:i64 r:i64
  call rr x y w h r 0xffeedde1
  x1 = add x 1
  y1 = add y 1
  w1 = sub w 2
  h1 = sub h 2
  r1 = sub r 1
  call rr x1 y1 w1 h1 r1 0xd8ffffff
endfn

; soft coloured glow under the current shape
fn glow x:i64 y:i64 w:i64 h:i64 r:i64 col:i64
  call fx_rect x y w h r
  call soft_shadow 10 26 48 col
endfn

; smooth shadow of the current fx_rect shape: offset dy, spread s px, strength a (0..256), tinted toward col
fn soft_shadow dy:i64 s:i64 a:i64 col:i64
  gw = call gfx_w
  gh = call gfx_h
  fb = static FB
  v = static FXV
  t = ld64 v FX_RX
  x0 = sub t s
  x0 = call clamp x0 0 gw
  u = ld64 v FX_RW
  x1 = add t u
  x1 = add x1 s
  x1 = call clamp x1 0 gw
  t = ld64 v FX_RY
  y0 = sub t s
  y0 = add y0 dy
  y0 = call clamp y0 0 gh
  u = ld64 v FX_RH
  y1 = add t u
  y1 = add y1 s
  y1 = add y1 dy
  y1 = call clamp y1 0 gh
  s16 = mul s 16
  ; the band under the shape's own interior is hidden by the shape: skip it
  rx = ld64 v FX_RX
  ry = ld64 v FX_RY
  rw = ld64 v FX_RW
  rh = ld64 v FX_RH
  rad = ld64 v FX_RR
  ix0 = add rx rad
  ix1 = add rx rw
  ix1 = sub ix1 rad
  iy0 = add ry rad
  iy0 = add iy0 dy
  iy1 = add ry rh
  iy1 = sub iy1 rad
  for y y0 y1
    row = mul y gw
    sy = sub y dy
    inner = 0
    if ge y iy0
      if lt y iy1
        inner = 1
      end
    end
    x = x0
    loop
      if ge x x1
        break
      end
      if eq inner 1
        if ge x ix0
          if lt x ix1
            x = ix1
          end
        end
      end
      if ge x x1
        break
      end
      d = call sdf x sy
      if lt d s16
        k = s16
        if gt d 0
          k = sub s16 d
        end
        k = mul k 256
        k = div k s16
        ; smoothstep falloff: k*k*(3-2k)
        k2 = mul k k
        k2 = shr k2 8
        k3 = mul k 2
        k3 = sub 768 k3
        k = mul k2 k3
        k = shr k 8
        k = mul k a
        k = shr k 8
        i = add row x
        p = ld32 fb i
        p = call mix p col k
        st32 fb i p
      end
      x = add x 1
    end
  end
endfn

; cherry gradient pill (the selected card and primary buttons)
fn pill_grad x:i64 y:i64 w:i64 h:i64 r:i64
  gw = call gfx_w
  fb = static FB
  call fx_rect x y w h r
  x1 = add x w
  y1 = add y h
  for py y y1
    t = sub py y
    t = mul t 256
    t = div t h
    t2 = 0
    c = 0
    if gt t 128
      t2 = sub t 128
      t2 = mul t2 2
      c = call mix 0xc8102e 0xa90a25 t2
    else
      t2 = mul t 2
      c = call mix 0xe03552 0xc8102e t2
    end
    row = mul py gw
    for px x x1
      d = call sdf px py
      cv = call cover d
      if gt cv 0
        i = add row px
        p = ld32 fb i
        p = call mix p c cv
        st32 fb i p
      end
    end
  end
endfn

; tint pixels toward col in a soft disc (corner blushes)
fn blush cx:i64 cy:i64 r:i64 col:i64 a:i64
  gw = call gfx_w
  gh = call gfx_h
  fb = static FB
  x0 = sub cx r
  x0 = call clamp x0 0 gw
  x1 = add cx r
  x1 = call clamp x1 0 gw
  y0 = sub cy r
  y0 = call clamp y0 0 gh
  y1 = add cy r
  y1 = call clamp y1 0 gh
  rr2 = mul r r
  for y y0 y1
    dy = sub y cy
    dy = mul dy dy
    row = mul y gw
    for x x0 x1
      dx = sub x cx
      dx = mul dx dx
      dx = add dx dy
      if lt dx rr2
        k = sub rr2 dx
        k = mul k 256
        k = div k rr2
        k = mul k k
        k = shr k 8
        k = mul k a
        k = shr k 8
        i = add row x
        p = ld32 fb i
        p = call mix p col k
        st32 fb i p
      end
    end
  end
endfn

; warm white field with the facet pattern: 60 degree cherry hairlines, a node dot every third crossing
fn facet_bg
  gw = call gfx_w
  gh = call gfx_h
  fb = static FB
  stp = 34816
  for y 0 gh
    row = mul y gw
    ya = mul y 512
    for x 0 gw
      xa = mul x 887
      u = sub xa ya
      u = add u 0x40000000
      v = add xa ya
      d1 = urem u stp
      e1 = sub stp d1
      if lt e1 d1
        d1 = e1
      end
      d2 = urem v stp
      e2 = sub stp d2
      if lt e2 d2
        d2 = e2
      end
      m = d1
      if lt d2 m
        m = d2
      end
      c = BGC
      if lt m 1024
        k = sub 1024 m
        k = shr k 6
        c = call mix c CHERRY k
      end
      i = add row x
      st32 fb i c
    end
  end
endfn

; thin progress bar: track and cherry fill
fn pbar x:i64 y:i64 w:i64 h:i64 pct:i64
  r = shr h 1
  call rr x y w h r 0xfff3dde2
  f = mul w pct
  f = div f 100
  if gt f h
    call rr x y f h r 0xffc8102e
  end
endfn

; little "agent chip": frosted disc with a coloured ring and a monogram glyph
fn chip cx:i64 cy:i64 ring:i64 code:i64 dim:i64
  fb = static FB
  r = 22
  x = sub cx r
  y = sub cy r
  d = mul r 2
  call fx_rect x y d d r
  call fx_shadow fb 4 10 30
  ca = or ring 0xff000000
  call rr x y d d r ca
  x1 = add x 3
  y1 = add y 3
  d1 = sub d 6
  r1 = sub r 3
  call rr x1 y1 d1 d1 r1 0xfffdf6f6
  col = ring
  if eq dim 1
    col = call mix ring 0xfdf6f6 150
  end
  w = call glyph_adv F_BTN code
  w = shr w 3
  gx = sub cx w
  gy = add cy 7
  w = call glyph F_BTN code gx gy col
endfn
