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

; painting is cut to the box x0 y0 up to x1 y1; four times 0: to the whole screen (shell/part.p paints a picture tile by tile)
static CLP 32
fn clip x0:i64 y0:i64 x1:i64 y1:i64
  c = static CLP
  st64 c 0 x0
  st64 c 1 y0
  st64 c 2 x1
  st64 c 3 y1
endfn
; a column and a row, moved into what may be painted
fn clx v:i64 -> i64
  c = static CLP
  hi = ld64 c 2
  if eq hi 0
    hi = call gfx_w
  end
  if gt v hi
    v = hi
  end
  lo = ld64 c 0
  if lt v lo
    v = lo
  end
  ret v
endfn
fn cly v:i64 -> i64
  c = static CLP
  hi = ld64 c 3
  if eq hi 0
    hi = call gfx_h
  end
  if gt v hi
    v = hi
  end
  lo = ld64 c 1
  if lt v lo
    v = lo
  end
  ret v
endfn

; a font holds GLYPH_N letters (tools/mkassets.py). A byte past them, from a file that is no plain text, is drawn as "?":
; its place in the table would hold another table's bytes, and a size and place read from there can be anywhere in memory
fn glyph_ok code:i64 -> i64
  if uge code GLYPH_N
    ret 63
  end
  ret code
endfn

; Text is UTF-8, and NeOS's own words also have 16 signs in one byte each, 128 to 143 (apps/gentexts.py), which begin no letter of UTF-8.
; The place of letter number u in a font: 0 to GLYPH_N - 1; GLYPH_EMO + its place on the keyboard for an emoji; GLYPH_NONE for what only
; changes the letter before it (the colour of a hand, a joiner) and takes no room
const GLYPH_EMO 65536
const GLYPH_NONE 131072
fn letter_of u:i64 -> i64
  if ult u 128
    ret u
  end
  k = sub u 0xa0
  if ult k 224
    k = add k 144
    ret k
  end
  a = static ASSETS
  if ult u 0x2b00
    q = shr A_LET 2
    for i 0 LET_N
      p = add q i
      v = ld32 a p
      if eq v u
        k = add i 368
        ret k
      end
    end
  end
  if eq u 0x200d
    ret GLYPH_NONE
  end
  k = sub u 0xfe00
  if ult k 16
    ret GLYPH_NONE
  end
  k = sub u 0x1f3fb
  if ult k 5
    ret GLYPH_NONE
  end
  lo = 0
  hi = EMO_N
  q = shr A_EMO 2
  while lt lo hi
    m = add lo hi
    m = shr m 1
    p = shl m 1
    p = add p q
    v = ld32 a p
    if eq v u
      p = add p 1
      v = ld32 a p
      v = add v GLYPH_EMO
      ret v
    end
    if ult v u
      lo = add m 1
    else
      hi = m
    end
  end
  ret 63
endfn
; the letter at byte i of s: its place in a font | how many bytes it takes << 32
fn letter_at s:buf i:i64 -> i64
  c = ld8 s i
  one = shl 1 32
  if ult c 0xc2
    k = call glyph_ok c
    if uge c 144
      k = 63
    end
    k = or k one
    ret k
  end
  m = 1
  u = and c 31
  if uge c 0xe0
    m = 2
    u = and c 15
  end
  if uge c 0xf0
    m = 3
    u = and c 7
  end
  bad = 63
  bad = or bad one
  if uge c 0xf5
    ret bad
  end
  n = len s
  e = add i m
  if ge e n
    ret bad
  end
  for j 0 m
    p = add i j
    p = add p 1
    d = ld8 s p
    t = and d 0xc0
    if ne t 0x80
      ret bad
    end
    d = and d 63
    u = shl u 6
    u = or u d
  end
  k = call letter_of u
  m = add m 1
  m = shl m 32
  k = or k m
  ret k
endfn

; how large an emoji stands between the letters of this font: 20 or 28 pixels
fn emo_size fnt:i64 -> i64
  a = static ASSETS
  q = add fnt 1152
  q = shr q 1
  q = add q 3
  h = ld16 a q
  if gt h 14
    ret 28
  end
  ret 20
endfn
; emoji i as a picture of z by z pixels like the others of the pack: where. The pack holds 16 colours and half a byte a pixel
; EMOS: the place in the room behind the pack + 1, for each emoji in both sizes; EMOSN how many places are taken
static EMOS 8192
static EMOSN 8
fn emo_pic i:i64 z:i64 -> i64
  a = static ASSETS
  m = static EMOS
  c = static EMOSN
  k = shl i 1
  src = mul i 264
  src = add src A_EMO20
  if eq z 28
    k = add k 1
    src = mul i 456
    src = add src A_EMO28
  end
  v = ld16 m k
  if ne v 0
    v = sub v 1
    v = mul v 3136
    v = add v A_EMOC
    ret v
  end
  n = ld64 c 0
  if ge n EMO_SLOTS
    ; all taken: begin again. A graphics card forgets the pictures it was sent with the next frame
    for j 0 1024
      st64 m j 0
    end
    n = 0
    call gq_set 11 1
    j = call gq_get 26
    j = add j 1
    call gq_set 26 j
  end
  st64 c 0 n
  v = add n 1
  st64 c 0 v
  st16 m k v
  at = mul n 3136
  at = add at A_EMOC
  d = shr at 2
  pal = shr src 2
  px = add src 64
  e = mul z z
  e = shr e 1
  for j 0 e
    p = add px j
    b = ld8 a p
    o = and b 15
    o = add o pal
    w = ld32 a o
    st32 a d w
    d = add d 1
    o = shr b 4
    o = add o pal
    w = ld32 a o
    st32 a d w
    d = add d 1
  end
  ret at
endfn
; an emoji takes its own width and a little air; between letters that are all of one width, that of two of them
fn emo_adv fnt:i64 -> i64
  if eq fnt F_MONO
    w = call glyph_adv fnt 48
    w = shl w 1
    ret w
  end
  mono = 0
  if eq fnt F_MONO2
    mono = 1
  end
  if eq fnt F_TERM13
    mono = 1
  end
  if eq fnt F_TERM22
    mono = 1
  end
  if eq fnt F_TERM18
    mono = 1
  end
  if ne mono 0
    w = call glyph_adv fnt 48
    w = shl w 1
    ret w
  end
  z = call emo_size fnt
  z = add z 2
  z = shl z 2
  ret z
endfn
; what stands at place g, its baseline at y; returns the advance in quarter pixels
fn letter fnt:i64 g:i64 x:i64 y:i64 col:i64 -> i64
  if ult g GLYPH_EMO
    adv = call glyph fnt g x y col
    ret adv
  end
  if uge g GLYPH_NONE
    ret 0
  end
  i = sub g GLYPH_EMO
  z = call emo_size fnt
  p = call emo_pic i z
  adv = call emo_adv fnt
  ; in the middle of its room, and of the height of a capital letter
  a = static ASSETS
  q = add fnt 1152
  q = shr q 1
  q = add q 3
  h = ld16 a q
  h = add h z
  h = add h 1
  h = shr h 1
  y = sub y h
  w = shr adv 2
  w = sub w z
  w = sar w 1
  x = add x w
  call img p x y z z 256
  ret adv
endfn
fn letter_adv fnt:i64 g:i64 -> i64
  if ult g GLYPH_EMO
    adv = call glyph_adv fnt g
    ret adv
  end
  if uge g GLYPH_NONE
    ret 0
  end
  adv = call emo_adv fnt
  ret adv
endfn

fn glyph fnt:i64 code:i64 x:i64 y:i64 col:i64 -> i64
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
  wh = shl w 16
  wh = or wh h
  gpu = call gq_on
  if ne gpu 0
    call gq_glyph off x0 y0 wh col
    ret adv
  end
  note = call rp_on
  if ne note 0
    x1 = add x0 w
    y1 = add y0 h
    k = call rp_new OP_GLYPH x0 y0 x1 y1
    call rp_arg k 0 off
    x0 = shl x0 32
    y0 = and y0 0xffffffff
    x0 = or x0 y0
    call rp_arg k 1 x0
    call rp_arg k 2 wh
    call rp_arg k 3 col
    call rp_seal k 4
    ret adv
  end
  call glyph_cpu off x0 y0 wh col
  ret adv
endfn
; the strengths at off in the pack, wh = width << 16 | height, in colour col
fn glyph_cpu off:i64 x0:i64 y0:i64 wh:i64 col:i64
  gw = call gfx_w
  fb = static FB
  a = static ASSETS
  w = shr wh 16
  h = and wh 65535
  r0 = call cly y0
  t = add y0 h
  r1 = call cly t
  c0 = call clx x0
  t = add x0 w
  c1 = call clx t
  n = sub c1 c0
  if le n 0
    ret
  end
  for y r0 r1
    row = mul y gw
    row = add row c0
    src = sub y y0
    src = mul src w
    src = add src off
    src = add src c0
    src = sub src x0
    for i 0 n
      k = add src i
      c = ld8 a k
      if ne c 0
        p = add row i
        d = ld32 fb p
        c2 = shr c 7
        c = add c c2
        d = call mix d col c
        st32 fb p d
      end
    end
  end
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
  i = 0
  while lt i n
    r = call letter_at s i
    g = and r 0xffffffff
    r = shr r 32
    i = add i r
    xx = shr x4 2
    adv = call letter fnt g xx y col
    x4 = add x4 adv
  end
  w = shr x4 2
  w = sub w x
  ret w
endfn

fn tbuf_w fnt:i64 s:buf -> i64
  n = len s
  x4 = 0
  i = 0
  while lt i n
    r = call letter_at s i
    g = and r 0xffffffff
    r = shr r 32
    i = add i r
    adv = call letter_adv fnt g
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
  wh = shl w 16
  wh = or wh h
  gpu = call gq_on
  if ne gpu 0
    call gq_image ofs x y wh ga
    ret
  end
  note = call rp_on
  if ne note 0
    x1 = add x w
    y1 = add y h
    k = call rp_new OP_IMG x y x1 y1
    call rp_arg k 0 ofs
    x = shl x 32
    y = and y 0xffffffff
    x = or x y
    call rp_arg k 1 x
    call rp_arg k 2 wh
    call rp_arg k 3 ga
    ; an emoji's place may hold another one by now
    n = 0
    if ge ofs A_EMOC
      n = call gq_get 26
    end
    call rp_arg k 4 n
    call rp_seal k 5
    ret
  end
  call img_cpu ofs x y w h ga
endfn
fn img_cpu ofs:i64 x:i64 y:i64 w:i64 h:i64 ga:i64
  gw = call gfx_w
  fb = static FB
  a = static ASSETS
  base = shr ofs 2
  r0 = call cly y
  t = add y h
  r1 = call cly t
  c0 = call clx x
  t = add x w
  c1 = call clx t
  n = sub c1 c0
  if le n 0
    ret
  end
  for yy r0 r1
    row = mul yy gw
    row = add row c0
    src = sub yy y
    src = mul src w
    src = add src base
    src = add src c0
    src = sub src x
    for i 0 n
      k = add src i
      s = ld32 a k
      al = shr s 24
      if ne al 0
        p = add row i
        d = ld32 fb p
        d = call blend_pm d s ga
        st32 fb p d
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
; lib/fx.p's fx_fill, cut to the clip: the current shape in colour col at opacity a (0..256)
fn fill_cpu fb:buf col:i64 a:i64
  v = static FXV
  W = ld64 v FX_W
  rx = ld64 v FX_RX
  x0 = call clx rx
  rw = ld64 v FX_RW
  t = add rx rw
  x1 = call clx t
  rr = ld64 v FX_RR
  t = sub t rr
  lo = add rx rr
  lo = call clamp lo x0 x1
  hi = call clamp t lo x1
  ry = ld64 v FX_RY
  rh = ld64 v FX_RH
  y0 = call cly ry
  n = add ry rh
  y1 = call cly n
  ca = shl a 24
  col = and col 0xffffff
  ca = or ca col
  for y y0 y1
    i = mul y W
    n = sub y ry
    t = sub n rh
    t = add t rr
    n = sub rr n
    n = sub n 1
    if gt t n
      n = t
    end
    if lt n 0
      i = add i x0
      t = sub x1 x0
      call fx_blend fb i t col a
    else
      t = shl lo 16
      t = or t x0
      call fx_arc fb y n t ca
      t = shl x1 16
      t = or t hi
      call fx_arc fb y n t ca
      i = add i lo
      t = mul n 16
      t = add t 8
      n = mul rr 16
      t = sub t n
      n = call cover t
      n = mul n a
      n = shr n 8
      t = sub hi lo
      call fx_blend fb i t col n
    end
  end
endfn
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
