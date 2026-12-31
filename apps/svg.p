; apps/svg.p: SVG pictures (vector drawings), for the browser. The text of the drawing is VD[SG_BASE .. SG_END), the picture goes into the sheet
; VIMG from pixel 0 on, rows of PIX_W. Whole numbers only: lengths are 16.16, a path's edges 1/256 of a pixel, and a pixel's cover is the exact
; area. Work memory is AMEM: the areas of the shape at hand, then up to four masks for clip-path. Every loop has an end and every index a limit.
;   shown      path, rect, circle, ellipse, line, polyline, polygon, g, a, svg, symbol, use, clipPath, linear and radial gradients, fill, stroke
;              (caps, joins, dashes), opacity, transform, viewBox, style attributes and simple rules of a <style>
;   left out   text, pictures inside, patterns, masks, filters, markers, movement
; svg_size base size: 0 when it is a drawing: its own size in SG_W, SG_H.  svg_draw w h bg: drawn at that size over the colour bg
const SG_BASE 0
const SG_END 1
const SG_W 2
const SG_H 3
; the size it is drawn at, a row of areas, the rows the shape touches
const SG_DW 4
const SG_DH 5
const SG_ST 6
const SG_Y0 7
const SG_Y1 8
; a name and its value, the end of the tag, whether it closes itself
const SG_AH 9
const SG_AA 10
const SG_AZ 11
const SG_TE 12
const SG_SELF 13
; reading numbers: where, the end, whether there was one, its unit
const SG_P 14
const SG_E 15
const SG_OK 16
const SG_UNIT 17
; a path: the point in the drawing, on the screen, where this part began (both), what to do with it (0 fill, 1 stroke), the box around it
const SG_CX 18
const SG_CY 19
const SG_DX 20
const SG_DY 21
const SG_MX 22
const SG_MY 23
const SG_SX 24
const SG_SY 25
const SG_HOW 26
const SG_BX0 27
const SG_BY0 28
const SG_BX1 29
const SG_BY1 30
; the state in force (its first word in SVS)
const SG_S 31
; a stroke: half its width, whether a line went before, that line's direction, the first one's, the dash at hand and what is left of it
const SG_HW 32
const SG_ANY 33
const SG_VX 34
const SG_VY 35
const SG_FX 36
const SG_FY 37
const SG_DI 38
const SG_DL 39
const SG_OX 40
const SG_OY 41
const SG_SCALE 42
; elements so far, names known, style sheets, the mask being made (0 none) and how many are taken
const SG_N 43
const SG_IDS 44
const SG_SHN 45
const SG_CTO 46
const SG_CN 47
; a unit circle on its way to the drawing: middle, radii, its turn
const SG_AX 48
const SG_AY 49
const SG_ARX 50
const SG_ARY 51
const SG_ACO 52
const SG_ASI 53
const SG_AW 54
; paint: 0 a colour, 1 straight, 2 round; the colour; from the screen to the gradient
const SG_PK 55
const SG_PC 56
const SG_G 57
const SG_SPREAD 63
const SG_GX 64
const SG_GY 65
const SG_GA 66
const SG_GB 67
; what the page says about it: the text's colour, fill, stroke (-2: nothing) and width of stroke
const SG_C0 68
const SG_F0 69
const SG_K0 70
const SG_KW0 71
const SG_CLS 72
const SG_USE 73
static SVG 640
; the states, 40 words each: 0-5 the matrix, 6 fill, 7 stroke (-1 none, -2 the text's colour, 1 << 32 | place of a gradient), then as named
static SVS 15360
const SS_N 40
const SS_DEEP 46
const SS_FILL 6
const SS_STROKE 7
const SS_WIDTH 8
const SS_CAP 9
const SS_JOIN 10
const SS_MITER 11
const SS_RULE 12
const SS_CRULE 13
const SS_OP 14
const SS_FOP 15
const SS_SOP 16
const SS_COLOR 17
const SS_SHOW 18
const SS_CLIP 19
const SS_DN 20
const SS_DO 21
const SS_VW 22
const SS_VH 23
const SS_DASH 24
; a small polygon; the names with their places; the gradient's colours, its steps; an element's classes; style sheets
static SVQ 1088
static SVI 32768
static SVL 1024
static SVT 512
static SVK 80
static SVY 64
static SVA 128

fn sg k:i64 -> i64
  s = static SVG
  ret s.u64[k]
endfn

fn ss k:i64 v:i64
  s = static SVG
  s.u64[k] = v
endfn

fn sm a:i64 b:i64 -> i64
  ret sar(a * b, 16)
endfn

fn sv k:i64 -> i64
  s = static SVS
  ret s.u64[sg(SG_S) + k]
endfn

fn sv_set k:i64 v:i64
  s = static SVS
  s.u64[sg(SG_S) + k] = v
endfn

fn sb8 p:i64 -> i64
  if p >= sg(SG_END)
    ret 0
  end
  d = static VD
  ret d[p]
endfn

fn sv_root v:i64 -> i64
  if v <= 0
    ret 0
  end
  r = 0
  b = 1 << 60
  while b > v
    b = b >> 2
  end
  while b != 0
    if v >= r + b
      v -= r + b
      r = (r >> 1) + b
    else
      r = r >> 1
    end
    b = b >> 2
  end
  ret r
endfn

; the sine of an angle in degrees, both 16.16
fn sv_sin d:i64 -> i64
  d = d % 23592960
  if d < 0
    d += 23592960
  end
  sign = 1
  if d >= 11796480
    d -= 11796480
    sign = -1
  end
  if d > 5898240
    d = 11796480 - d
  end
  ; in radians with 24 bits behind the point, then the series
  x = d * 4468043 / 1000000
  xx = sar(x * x, 24)
  t = x
  r = x
  t = 0 - sar(t * xx, 24) / 6
  r += t
  t = 0 - sar(t * xx, 24) / 20
  r += t
  t = 0 - sar(t * xx, 24) / 42
  r += t
  t = 0 - sar(t * xx, 24) / 72
  r += t
  ret sign * sar(r + 128, 8)
endfn

; ---------------------------------------------------------------- reading
fn sv_ws c:i64 -> i64
  if c == 32
    ret 1
  end
  if c == 0
    ret 0
  end
  if c < 14
    ret 1
  end
  ret 0
endfn

fn sv_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; a name as the page engine's numbers for names (tools/genweb.py)
fn sv_h a:i64 z:i64 -> i64
  h = 0xcbf29ce484222325
  for i a z
    h = (h ^ sv_low(sb8(i))) * 0x100000001b3
  end
  ret h
endfn

; exactly, for names given in the drawing
fn sv_hx a:i64 z:i64 -> i64
  h = 0xcbf29ce484222325
  for i a z
    h = (h ^ sb8(i)) * 0x100000001b3
  end
  ret h
endfn

; the next number from SG_P on, blanks and a comma before it passed over
fn sv_num -> i64
  s = static SVG
  d = static VD
  p = s.u64[SG_P]
  e = s.u64[SG_E]
  s.u64[SG_OK] = 0
  while p < e
    c = d[p]
    if c != 44
      if sv_ws(c) == 0
        break
      end
    end
    p += 1
  end
  s.u64[SG_P] = p
  neg = 0
  if p < e
    if d[p] == 45
      neg = 1
      p += 1
    else
      if d[p] == 43
        p += 1
      end
    end
  end
  v = 0
  f = 0
  scale = 1
  any = 0
  while p < e
    c = d[p] - 48
    if c u> 9
      break
    end
    if v < 100000000
      v = v * 10 + c
    end
    any = 1
    p += 1
  end
  if p < e
    if d[p] == 46
      p += 1
      while p < e
        c = d[p] - 48
        if c u> 9
          break
        end
        if scale < 100000000
          f = f * 10 + c
          scale = scale * 10
        end
        any = 1
        p += 1
      end
    end
  end
  if any == 0
    ret 0
  end
  s.u64[SG_OK] = 1
  v = (v << 16) + (f * 65536 + scale / 2) / scale
  if p + 1 < e
    if sv_low(d[p]) == 101
      q = p + 1
      down = 0
      if d[q] == 45
        down = 1
        q += 1
      else
        if d[q] == 43
          q += 1
        end
      end
      c = 10
      if q < e
        c = d[q] - 48
      end
      if c u<= 9
        k = 0
        while q < e
          c = d[q] - 48
          if c u> 9
            break
          end
          k = imin(k * 10 + c, 20)
          q += 1
        end
        p = q
        if down != 0
          ; from the digits again, so that a small number keeps them
          for i 0 k
            v = v / 10
          end
        else
          for i 0 k
            if v < 0x100000000000
              v = v * 10
            end
          end
        end
      end
    end
  end
  s.u64[SG_P] = p
  if neg != 0
    ret 0 - v
  end
  ret v
endfn

; a length in [a, z): in pixels, or that part of ref for a percentage
fn sv_len a:i64 z:i64 ref:i64 -> i64
  ss(SG_P, a)
  ss(SG_E, z)
  v = sv_num()
  p = sg(SG_P)
  if p >= z
    ret v
  end
  c = sv_low(sb8(p))
  c2 = sv_low(sb8(p + 1))
  if c == 37
    ret sm(v, ref) / 100
  end
  if c == 101
    if c2 == 109
      ret v * 16
    end
    ret v * 8
  end
  if c == 114
    ret v * 16
  end
  if c == 112
    if c2 == 116
      ret v * 4 / 3
    end
    if c2 == 99
      ret v * 16
    end
  end
  if c == 109
    ret v * 960 / 254
  end
  if c == 99
    ret v * 9600 / 254
  end
  if c == 105
    ret v * 96
  end
  ret v
endfn

; past the name of the tag at p ('<'); its number, without a prefix like svg:, in SG_AH
fn sv_name p:i64 -> i64
  p += 1
  a = p
  loop
    c = sb8(p)
    if c == 0
      break
    end
    if c == 62
      break
    end
    if c == 47
      break
    end
    if sv_ws(c) != 0
      break
    end
    p += 1
    if c == 58
      a = p
    end
  end
  ss(SG_AH, sv_h(a, p))
  ret p
endfn

; the next name="value" from p on: past it, or 0 at the end of the tag
fn sv_attr p:i64 -> i64
  e = sg(SG_END)
  loop
    c = sb8(p)
    if p >= e
      ss(SG_TE, e)
      ss(SG_SELF, 1)
      ret 0
    end
    if c == 62
      ss(SG_TE, p + 1)
      ss(SG_SELF, 0)
      if sb8(p - 1) == 47
        ss(SG_SELF, 1)
      end
      ret 0
    end
    if c == 47
      p += 1
      cont
    end
    if sv_ws(c) == 0
      break
    end
    p += 1
  end
  a = p
  while p < e
    c = sb8(p)
    if c == 61
      break
    end
    if c == 62
      break
    end
    if sv_ws(c) != 0
      break
    end
    p += 1
    if c == 58
      a = p
    end
  end
  if p == a
    p += 1
  end
  ss(SG_AH, sv_h(a, p))
  while p < e
    if sv_ws(sb8(p)) == 0
      break
    end
    p += 1
  end
  ss(SG_AA, p)
  ss(SG_AZ, p)
  if sb8(p) != 61
    ret p
  end
  p += 1
  while p < e
    if sv_ws(sb8(p)) == 0
      break
    end
    p += 1
  end
  q = sb8(p)
  if q != 34
    if q != 39
      q = 0
    end
  end
  if q != 0
    p += 1
  end
  ss(SG_AA, p)
  while p < e
    c = sb8(p)
    if q != 0
      if c == q
        break
      end
    else
      if c == 62
        break
      end
      if sv_ws(c) != 0
        break
      end
    end
    p += 1
  end
  ss(SG_AZ, p)
  if q != 0
    p += 1
  end
  ret p
endfn

; the value of the attribute called h of the tag whose name ends at p: 1 when it is there
fn sv_find p:i64 h:i64 -> i64
  loop
    p = sv_attr(p)
    if p == 0
      ret 0
    end
    if sg(SG_AH) == h
      if sg(SG_AZ) > sg(SG_AA)
        ret 1
      end
    end
  end
  ret 0
endfn

fn sv_flen p:i64 h:i64 none:i64 ref:i64 -> i64
  if sv_find(p, h) == 0
    ret none
  end
  v = sv_len(sg(SG_AA), sg(SG_AZ), ref)
  if sg(SG_OK) == 0
    ret none
  end
  ret v
endfn

; from p on to the next '<' that begins or ends an element
fn sv_next p:i64 -> i64
  e = sg(SG_END)
  d = static VD
  while p < e
    if d[p] != 60
      p += 1
      cont
    end
    c = sb8(p + 1)
    if c != 33
      if c != 63
        ret p
      end
    end
    ; a comment, or something else that is not drawn
    long = 0
    if sb8(p + 2) == 45
      if sb8(p + 3) == 45
        long = 1
      end
    end
    if sb8(p + 2) == 91
      long = 2
    end
    p += 2
    while p < e
      if d[p] == 62
        if long == 0
          break
        end
        c = 45
        if long == 2
          c = 93
        end
        if d[p - 1] == c
          if d[p - 2] == c
            break
          end
        end
      end
      p += 1
    end
    p += 1
  end
  ret e
endfn

; past the element at p with all that is in it
fn sv_skip p:i64 -> i64
  e = sg(SG_END)
  deep = 0
  loop
    if p >= e
      ret e
    end
    if sb8(p + 1) == 47
      deep -= 1
      while p < e
        if sb8(p) == 62
          break
        end
        p += 1
      end
      p += 1
    else
      p = sv_name(p)
      loop
        p = sv_attr(p)
        if p == 0
          break
        end
      end
      p = sg(SG_TE)
      if sg(SG_SELF) == 0
        deep += 1
      end
    end
    if deep <= 0
      ret p
    end
    p = sv_next(p)
  end
  ret e
endfn

; a colour in [a, z): 0xRRGGBB with how solid it is above it (<< 24, 255 solid); -1 none, -2 the text's colour, -3 not known
fn sv_colour a:i64 z:i64 -> i64
  if sb8(a) == 35
    n = z - a - 1
    v = 0
    for i 0 n
      c = sv_low(sb8(a + 1 + i))
      k = c - 48
      if c >= 97
        k = c - 87
      end
      if k u> 15
        ret -3
      end
      v = v * 16 + k
    end
    al = 255
    if n == 8
      al = v & 255
      v = v >> 8
      n = 6
    end
    if n == 4
      al = (v & 15) * 17
      v = v >> 4
      n = 3
    end
    if n == 3
      v = ((v >> 8) * 17 << 16) | (((v >> 4) & 15) * 17 << 8) | ((v & 15) * 17)
      n = 6
    end
    if n != 6
      ret -3
    end
    ret (al << 24) | v
  end
  p = a
  while p < z
    if sb8(p) == 40
      break
    end
    p += 1
  end
  h = sv_h(a, p)
  if p < z
    kind = 0
    if h == KW_RGB
      kind = 1
    end
    if h == KW_RGBA
      kind = 1
    end
    if kind == 0
      ret -3
    end
    ss(SG_P, p + 1)
    ss(SG_E, z)
    v = 0
    for i 0 3
      k = sv_num()
      if sg(SG_OK) == 0
        ret -3
      end
      if sb8(sg(SG_P)) == 37
        k = k * 255 / 100
        ss(SG_P, sg(SG_P) + 1)
      end
      v = (v << 8) | clamp((k + 32768) >> 16, 0, 255)
    end
    q = sg(SG_P)
    while q < z
      if sb8(q) == 47
        ss(SG_P, q + 1)
        break
      end
      if sv_ws(sb8(q)) == 0
        break
      end
      q += 1
    end
    al = 255
    k = sv_num()
    if sg(SG_OK) != 0
      if sb8(sg(SG_P)) == 37
        k = k / 100
      end
      al = clamp((k * 255 + 32768) >> 16, 0, 255)
    end
    ret (al << 24) | v
  end
  if h == KW_NONE
    ret -1
  end
  if h == KW_TRANSPARENT
    ret -1
  end
  if h == KW_CURRENTCOLOR
    ret -2
  end
  t = static WCOL
  for i 0 WCOL_N
    if t.u64[i * 2] == h
      ret 0xff000000 | t.u64[i * 2 + 1]
    end
  end
  ret -3
endfn

; the place of the element with the name in url(#name) or #name, 0 when there is none
fn sv_ref a:i64 z:i64 -> i64
  while a < z
    if sb8(a) == 35
      break
    end
    a += 1
  end
  if a >= z
    ret 0
  end
  a += 1
  p = a
  while p < z
    c = sb8(p)
    if c == 41
      break
    end
    if c == 34
      break
    end
    if c == 39
      break
    end
    p += 1
  end
  h = sv_hx(a, p)
  t = static SVI
  n = sg(SG_IDS)
  for i 0 n
    if t.u64[i * 2] == h
      ret t.u64[i * 2 + 1]
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- the matrix of the state in force
; m = m x (a b c d e f)
fn sv_mul a:i64 b:i64 c:i64 d:i64 e:i64 f:i64
  s = static SVS
  o = sg(SG_S)
  m0 = s.u64[o]
  m1 = s.u64[o + 1]
  m2 = s.u64[o + 2]
  m3 = s.u64[o + 3]
  s.u64[o + 4] = s.u64[o + 4] + sm(m0, e) + sm(m2, f)
  s.u64[o + 5] = s.u64[o + 5] + sm(m1, e) + sm(m3, f)
  s.u64[o] = sm(m0, a) + sm(m2, b)
  s.u64[o + 1] = sm(m1, a) + sm(m3, b)
  s.u64[o + 2] = sm(m0, c) + sm(m2, d)
  s.u64[o + 3] = sm(m1, c) + sm(m3, d)
endfn

fn sv_transform a:i64 z:i64
  v = static SVA
  p = a
  loop
    while p < z
      c = sv_low(sb8(p))
      if c >= 97
        break
      end
      p += 1
    end
    if p >= z
      ret
    end
    q = p
    while q < z
      if sb8(q) == 40
        break
      end
      q += 1
    end
    c0 = sv_low(sb8(p))
    c1 = sv_low(sb8(p + 1))
    c4 = sv_low(sb8(p + 4))
    c9 = sv_low(sb8(p + 9))
    p5 = sv_low(sb8(p + 5))
    long = q - p
    ss(SG_P, q + 1)
    ss(SG_E, z)
    n = 0
    for i 0 6
      v.u64[i] = 0
    end
    while n < 6
      x = sv_num()
      if sg(SG_OK) == 0
        break
      end
      v.u64[n] = x
      n += 1
      ; px, deg and such
      while sg(SG_P) < z
        c = sv_low(sb8(sg(SG_P)))
        if c < 97
          break
        end
        ss(SG_P, sg(SG_P) + 1)
      end
    end
    p = sg(SG_P)
    while p < z
      if sb8(p) == 41
        break
      end
      p += 1
    end
    p += 1
    one = 65536
    x = v.u64[0]
    y = v.u64[1]
    if n == 0
      cont
    end
    if c0 == 109
      if n == 6
        sv_mul(x, y, v.u64[2], v.u64[3], v.u64[4], v.u64[5])
      end
    end
    if c0 == 116
      if c9 == 121
        y = x
        x = 0
      end
      sv_mul(one, 0, 0, one, x, y)
    end
    if c0 == 114
      si = sv_sin(x)
      co = sv_sin(x + 5898240)
      sv_mul(one, 0, 0, one, y, v.u64[2])
      sv_mul(co, si, 0 - si, co, 0, 0)
      sv_mul(one, 0, 0, one, 0 - y, 0 - v.u64[2])
    end
    if c0 == 115
      if c1 == 99
        if n == 1
          y = x
        end
        if long == 6
          if p5 == 120
            y = one
          end
          if p5 == 121
            x = one
          end
        end
        sv_mul(x, 0, 0, y, 0, 0)
      else
        co = sv_sin(x + 5898240)
        if co == 0
          co = 1
        end
        t = (sv_sin(x) << 16) / co
        if c4 == 120
          sv_mul(one, 0, t, one, 0, 0)
        else
          sv_mul(one, t, 0, one, 0, 0)
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- areas
; an edge from (x0, y0) to (x1, y1), 1/256 of a pixel. The cover of a pixel is the sum of all entries of its row up to it, 131072 the whole
fn sv_edge x0:i64 y0:i64 x1:i64 y1:i64
  if y0 == y1
    ret
  end
  if y0 > y1
    sv_down(x1, y1, x0, y0, -1)
  else
    sv_down(x0, y0, x1, y1, 1)
  end
endfn

fn sv_down x0:i64 y0:i64 x1:i64 y1:i64 dir:i64
  W = sg(SG_DW) << 8
  H = sg(SG_DH) << 8
  if y1 <= 0
    ret
  end
  if y0 >= H
    ret
  end
  if y0 < 0
    x0 += (x1 - x0) * (0 - y0) / (y1 - y0)
    y0 = 0
  end
  if y1 > H
    x1 = x0 + (x1 - x0) * (H - y0) / (y1 - y0)
    y1 = H
  end
  if y0 >= y1
    ret
  end
  if x0 >= W
    if x1 >= W
      ret
    end
  end
  ; the part left of the picture counts for its whole row, the part right of it not at all
  if x0 < 0
    if x1 > 0
      m = y0 + (y1 - y0) * (0 - x0) / (x1 - x0)
      sv_rows(0, y0, 0, m, dir)
      sv_down(0, m, x1, y1, dir)
      ret
    end
    sv_rows(0, y0, 0, y1, dir)
    ret
  end
  if x1 < 0
    m = y0 + (y1 - y0) * x0 / (x0 - x1)
    sv_down(x0, y0, 0, m, dir)
    sv_rows(0, m, 0, y1, dir)
    ret
  end
  if x0 > W
    m = y0 + (y1 - y0) * (x0 - W) / (x0 - x1)
    sv_rows(W, m, x1, y1, dir)
    ret
  end
  if x1 > W
    m = y0 + (y1 - y0) * (W - x0) / (x1 - x0)
    sv_rows(x0, y0, W, m, dir)
    ret
  end
  sv_rows(x0, y0, x1, y1, dir)
endfn

fn sv_rows x0:i64 y0:i64 x1:i64 y1:i64 dir:i64
  if y0 >= y1
    ret
  end
  a = static AMEM
  st = sg(SG_ST)
  if y0 >> 8 < sg(SG_Y0)
    ss(SG_Y0, y0 >> 8)
  end
  if (y1 + 255) >> 8 > sg(SG_Y1)
    ss(SG_Y1, (y1 + 255) >> 8)
  end
  y = y0
  x = x0
  dx = x1 - x0
  dy = y1 - y0
  while y < y1
    r = y >> 8
    ye = (r + 1) << 8
    if ye > y1
      ye = y1
    end
    xe = x0 + dx * (ye - y0) / dy
    d = (ye - y) * dir
    o = r * st
    l = x
    g = xe
    if l > g
      l = xe
      g = x
    end
    i = l >> 8
    if g <= (i + 1) << 8
      f = d * (l + g - (i << 9))
      a.u32[o + i] = a.u32[o + i] + d * 512 - f
      a.u32[o + i + 1] = a.u32[o + i + 1] + f
    else
      c = l
      done = 0
      while c < g
        i = c >> 8
        ce = (i + 1) << 8
        if ce > g
          ce = g
        end
        k = d * (ce - l) / (g - l)
        f = (k - done) * (c + ce - (i << 9))
        a.u32[o + i] = a.u32[o + i] + (k - done) * 512 - f
        a.u32[o + i + 1] = a.u32[o + i + 1] + f
        done = k
        c = ce
      end
    end
    x = xe
    y = ye
  end
endfn

; the colour of the gradient at the pixel (x, y): 0xAARRGGBB
fn sv_shade x:i64 y:i64 -> i64
  s = static SVG
  X = (x << 16) + 32768
  Y = (y << 16) + 32768
  X = X - s.u64[SG_G + 4]
  Y = Y - s.u64[SG_G + 5]
  gx = sar(s.u64[SG_G] * X + s.u64[SG_G + 2] * Y, 28) - s.u64[SG_GX]
  gy = sar(s.u64[SG_G + 1] * X + s.u64[SG_G + 3] * Y, 28) - s.u64[SG_GY]
  t = 0
  if s.u64[SG_PK] == 1
    t = sar(gx * s.u64[SG_GA] + gy * s.u64[SG_GB], 16)
  else
    gx = clamp(sm(gx, s.u64[SG_GA]), -100000000, 100000000)
    gy = clamp(sm(gy, s.u64[SG_GA]), -100000000, 100000000)
    t = sv_root(gx * gx + gy * gy)
  end
  k = s.u64[SG_SPREAD]
  if k == 1
    t = t & 65535
  end
  if k == 2
    t = t & 131071
    if t > 65535
      t = 131071 - t
    end
  end
  l = static SVL
  ret l.u32[clamp(sar(t * 255 + 32768, 16), 0, 255)]
endfn

; the shape whose edges were given is painted, and the areas are nothing again. rule 1: even-odd; op: how solid, 65536 wholly
fn sv_paint rule:i64 op:i64
  a = static AMEM
  im = static VIMG
  w = sg(SG_DW)
  st = sg(SG_ST)
  y1 = imin(sg(SG_Y1), sg(SG_DH))
  y0 = sg(SG_Y0)
  ss(SG_Y0, 1 << 30)
  ss(SG_Y1, 0)
  to = sg(SG_CTO)
  clip = sv(SS_CLIP)
  if to != 0
    clip = 0
  end
  base = st * sg(SG_DH) * 4
  size = w * sg(SG_DH)
  pk = sg(SG_PK)
  c = sg(SG_PC)
  for y y0 y1
    acc = 0
    for x 0 w
      i = y * st + x
      v = a.u32[i]
      if v != 0
        acc += sar(v << 32, 32)
        a.u32[i] = 0
      end
      if acc != 0
        k = acc
        if k < 0
          k = 0 - k
        end
        if rule != 0
          k = k & 262143
          if k > 131072
            k = 262144 - k
          end
        end
        if k > 131072
          k = 131072
        end
        k = (k * 255 + 65536) >> 17
        if clip != 0
          k = k * a[base + (clip - 1) * size + y * w + x] / 255
        end
        if to != 0
          j = base + (to - 1) * size + y * w + x
          if k > a[j]
            a[j] = k
          end
        else
          if pk != 0
            c = sv_shade(x, y)
          end
          k = (k * (c >> 24) * op + 8355840) / 16711680
          if k > 0
            j = y * PIX_W + x
            if k >= 255
              im.u32[j] = c & 0xffffff
            else
              v = im.u32[j]
              n = 255 - k
              r = (((v >> 16) & 255) * n + ((c >> 16) & 255) * k + 127) / 255
              g = (((v >> 8) & 255) * n + ((c >> 8) & 255) * k + 127) / 255
              b = ((v & 255) * n + (c & 255) * k + 127) / 255
              im.u32[j] = (r << 16) | (g << 8) | b
            end
          end
        end
      end
    end
    ; what lies right of the last pixel
    i = y * st + w
    a.u32[i] = 0
    a.u32[i + 1] = 0
  end
endfn

; ---------------------------------------------------------------- strokes
; the polygon of n points in SVQ, its edges in the direction that counts up
fn sv_poly n:i64
  q = static SVQ
  s = 0
  for i 0 n
    j = i + 1
    if j == n
      j = 0
    end
    x0 = sar(q.u64[i * 2] - q.u64[0], 8)
    y0 = sar(q.u64[i * 2 + 1] - q.u64[1], 8)
    x1 = sar(q.u64[j * 2] - q.u64[0], 8)
    y1 = sar(q.u64[j * 2 + 1] - q.u64[1], 8)
    s += x0 * y1 - x1 * y0
  end
  for i 0 n
    j = i + 1
    if j == n
      j = 0
    end
    x0 = sar(q.u64[i * 2] + 128, 8)
    y0 = sar(q.u64[i * 2 + 1] + 128, 8)
    x1 = sar(q.u64[j * 2] + 128, 8)
    y1 = sar(q.u64[j * 2 + 1] + 128, 8)
    if s >= 0
      sv_edge(x0, y0, x1, y1)
    else
      sv_edge(x1, y1, x0, y0)
    end
  end
endfn

; its point i. A stroke is worked out in the drawing's own measure, and only here put on the screen
fn sv_q i:i64 x:i64 y:i64
  q = static SVQ
  q.u64[i * 2] = clamp(sm(sv(0), x) + sm(sv(2), y) + sv(4), -4294967296, 4294967296)
  q.u64[i * 2 + 1] = clamp(sm(sv(1), x) + sm(sv(3), y) + sv(5), -4294967296, 4294967296)
endfn

fn sv_disc x:i64 y:i64
  r = sg(SG_HW)
  n = clamp((sm(r, sg(SG_SCALE)) >> 15) + 10, 10, 32)
  for i 0 n
    a = i * 23592960 / n
    sv_q(i, x + sm(r, sv_sin(a + 5898240)), y + sm(r, sv_sin(a)))
  end
  sv_poly(n)
endfn

; the end of a line at (x, y) that looks the way (vx, vy)
fn sv_cap x:i64 y:i64 vx:i64 vy:i64
  k = sv(SS_CAP)
  if k == 1
    sv_disc(x, y)
  end
  if k == 2
    r = sg(SG_HW)
    ax = sm(vx, r)
    ay = sm(vy, r)
    sv_q(0, x - ay, y + ax)
    sv_q(1, x - ay + ax, y + ax + ay)
    sv_q(2, x + ay + ax, y - ax + ay)
    sv_q(3, x + ay, y - ax)
    sv_poly(4)
  end
endfn

; the corner at (x, y) from the direction (ax, ay) to (bx, by)
fn sv_join x:i64 y:i64 ax:i64 ay:i64 bx:i64 by:i64
  r = sg(SG_HW)
  cr = sm(ax, by) - sm(ay, bx)
  dot = sm(ax, bx) + sm(ay, by)
  if cr == 0
    if dot > 0
      ret
    end
  end
  how = sv(SS_JOIN)
  if how == 1
    if dot < 62000
      sv_disc(x, y)
      ret
    end
  end
  ; the outer side
  if cr > 0
    r = 0 - r
  end
  nx = 0 - sm(ay, r)
  ny = sm(ax, r)
  mx = 0 - sm(by, r)
  my = sm(bx, r)
  n = 3
  sv_q(0, x, y)
  sv_q(1, x + nx, y + ny)
  sv_q(2, x + mx, y + my)
  miter = 0
  if how == 0
    miter = 1
  end
  if dot >= 62000
    miter = 1
  end
  if miter != 0
    ; (length / width)^2 = 2 / (1 + dot)
    lim = sv(SS_MITER)
    if (2 << 32) / imax(65536 + dot, 1) <= imax(sm(lim, lim), 65536)
      k = (1 << 32) / imax(65536 + dot, 1)
      sv_q(2, x + sm(nx + mx, k), y + sm(ny + my, k))
      sv_q(3, x + mx, y + my)
      n = 4
    end
  end
  sv_poly(n)
endfn

; a line of the stroke, from (x0, y0) to (x1, y1) along the unit vector (vx, vy)
fn sv_bar x0:i64 y0:i64 x1:i64 y1:i64 vx:i64 vy:i64
  if sg(SG_ANY) != 0
    sv_join(x0, y0, sg(SG_VX), sg(SG_VY), vx, vy)
  else
    ss(SG_FX, vx)
    ss(SG_FY, vy)
    ss(SG_OX, x0)
    ss(SG_OY, y0)
    ss(SG_ANY, 1)
  end
  r = sg(SG_HW)
  ax = sm(vx, r)
  ay = sm(vy, r)
  sv_q(0, x0 - ay, y0 + ax)
  sv_q(1, x1 - ay, y1 + ax)
  sv_q(2, x1 + ay, y1 - ax)
  sv_q(3, x0 + ay, y0 - ax)
  sv_poly(4)
  ss(SG_VX, vx)
  ss(SG_VY, vy)
endfn

; the line that ends at (x, y) is over: its two ends
fn sv_ends x:i64 y:i64
  if sg(SG_ANY) != 0
    sv_cap(sg(SG_OX), sg(SG_OY), 0 - sg(SG_FX), 0 - sg(SG_FY))
    sv_cap(x, y, sg(SG_VX), sg(SG_VY))
  end
  ss(SG_ANY, 0)
endfn

; where the dashes begin
fn sv_dash0
  n = sv(SS_DN)
  if n == 0
    ret
  end
  off = sv(SS_DO)
  all = 0
  for i 0 n
    all += sv(SS_DASH + i)
  end
  if n & 1 != 0
    all = all * 2
  end
  if sm(all, sg(SG_SCALE)) < 6554
    sv_set(SS_DN, 0)
    ret
  end
  off = off % all
  if off < 0
    off += all
  end
  i = 0
  loop
    d = sv(SS_DASH + i % n)
    if off < d
      ss(SG_DI, i)
      ss(SG_DL, d - off)
      ret
    end
    off -= d
    i += 1
    if i > 32
      ss(SG_DI, 0)
      ss(SG_DL, d)
      ret
    end
  end
endfn

fn sv_stroke_to x:i64 y:i64
  x0 = sg(SG_DX)
  y0 = sg(SG_DY)
  dx = x - x0
  dy = y - y0
  n = 0
  if pic_abs(dx) + pic_abs(dy) < 268435456
    n = sv_root(dx * dx + dy * dy)
  else
    n = sv_root(sar(dx, 6) * sar(dx, 6) + sar(dy, 6) * sar(dy, 6)) << 6
  end
  if n < 16
    ret
  end
  vx = (dx << 16) / n
  vy = (dy << 16) / n
  k = sv(SS_DN)
  if k == 0
    sv_bar(x0, y0, x, y, vx, vy)
    ret
  end
  at = 0
  steps = 0
  while at < n
    d = sg(SG_DL)
    on = 1 - (sg(SG_DI) & 1)
    e = at + d
    turn = 1
    if e > n
      e = n
      turn = 0
    end
    ax = x0 + sm(vx, at)
    ay = y0 + sm(vy, at)
    bx = x0 + sm(vx, e)
    by = y0 + sm(vy, e)
    if on != 0
      if e > at
        sv_bar(ax, ay, bx, by, vx, vy)
      else
        if sv(SS_CAP) == 1
          sv_disc(ax, ay)
        end
      end
    end
    if turn != 0
      if on != 0
        sv_ends(bx, by)
      end
      i = sg(SG_DI) + 1
      if i >= k * 2
        i = 0
      end
      ss(SG_DI, i)
      ss(SG_DL, sv(SS_DASH + i % k))
    else
      ss(SG_DL, d - (e - at))
    end
    at = e
    steps += 1
    if steps > 4000
      ret
    end
  end
endfn

; ---------------------------------------------------------------- paths
; the open part of a path is over
fn sv_over
  if sg(SG_HOW) == 0
    sv_to(sg(SG_SX), sg(SG_SY))
  else
    sv_ends(sg(SG_DX), sg(SG_DY))
  end
endfn

; on to (x, y) on the screen
fn sv_to x:i64 y:i64
  if sg(SG_HOW) == 0
    sv_edge(sar(sg(SG_DX), 8), sar(sg(SG_DY), 8), sar(x, 8), sar(y, 8))
  else
    sv_stroke_to(x, y)
  end
  ss(SG_DX, x)
  ss(SG_DY, y)
endfn

; a point of the drawing on the screen; as it is while a stroke is made
fn sv_sx x:i64 y:i64 -> i64
  if sg(SG_HOW) != 0
    ret clamp(x, -4294967296, 4294967296)
  end
  ret clamp(sm(sv(0), x) + sm(sv(2), y) + sv(4), -4294967296, 4294967296)
endfn

fn sv_sy x:i64 y:i64 -> i64
  if sg(SG_HOW) != 0
    ret clamp(y, -4294967296, 4294967296)
  end
  ret clamp(sm(sv(1), x) + sm(sv(3), y) + sv(5), -4294967296, 4294967296)
endfn

fn sv_box x:i64 y:i64
  if x < sg(SG_BX0)
    ss(SG_BX0, x)
  end
  if x > sg(SG_BX1)
    ss(SG_BX1, x)
  end
  if y < sg(SG_BY0)
    ss(SG_BY0, y)
  end
  if y > sg(SG_BY1)
    ss(SG_BY1, y)
  end
endfn

fn sv_m x:i64 y:i64
  sv_over()
  X = sv_sx(x, y)
  Y = sv_sy(x, y)
  ss(SG_DX, X)
  ss(SG_DY, Y)
  ss(SG_SX, X)
  ss(SG_SY, Y)
  ss(SG_CX, x)
  ss(SG_CY, y)
  ss(SG_MX, x)
  ss(SG_MY, y)
  sv_box(x, y)
  if sg(SG_HOW) != 0
    sv_dash0()
  end
endfn

fn sv_l x:i64 y:i64
  sv_box(x, y)
  sv_to(sv_sx(x, y), sv_sy(x, y))
  ss(SG_CX, x)
  ss(SG_CY, y)
endfn

fn sv_z
  if sg(SG_HOW) == 0
    sv_to(sg(SG_SX), sg(SG_SY))
  else
    sv_to(sg(SG_SX), sg(SG_SY))
    ss(SG_DX, sg(SG_SX))
    ss(SG_DY, sg(SG_SY))
    if sg(SG_ANY) != 0
      if sv(SS_DN) == 0
        sv_join(sg(SG_SX), sg(SG_SY), sg(SG_VX), sg(SG_VY), sg(SG_FX), sg(SG_FY))
        ss(SG_ANY, 0)
      end
    end
  end
  ss(SG_CX, sg(SG_MX))
  ss(SG_CY, sg(SG_MY))
endfn

fn sv_c x1:i64 y1:i64 x2:i64 y2:i64 x3:i64 y3:i64
  sv_box(x1, y1)
  sv_box(x2, y2)
  sv_box(x3, y3)
  ss(SG_CX, x3)
  ss(SG_CY, y3)
  ax = sv_sx(x1, y1)
  ay = sv_sy(x1, y1)
  bx = sv_sx(x2, y2)
  by = sv_sy(x2, y2)
  ex = sv_sx(x3, y3)
  ey = sv_sy(x3, y3)
  x0 = sg(SG_DX)
  y0 = sg(SG_DY)
  far = imax(pic_abs(x0 - ax * 2 + bx) + pic_abs(y0 - ay * 2 + by), pic_abs(ax - bx * 2 + ex) + pic_abs(ay - by * 2 + ey))
  if sg(SG_HOW) != 0
    far = sm(far, sg(SG_SCALE))
  end
  n = imin(sv_root(far >> 12) + 1, 100)
  cx = 3 * (ax - x0)
  cy = 3 * (ay - y0)
  qx = 3 * (bx - ax) - cx
  qy = 3 * (by - ay) - cy
  kx = ex - x0 - cx - qx
  ky = ey - y0 - cy - qy
  for i 1 n
    t = (i << 16) / n
    sv_to(x0 + sm(sm(sm(kx, t) + qx, t) + cx, t), y0 + sm(sm(sm(ky, t) + qy, t) + cy, t))
  end
  sv_to(ex, ey)
endfn

; a piece of the unit circle from (ax, ay) to (bx, by), a quarter at most, the way SG_AW, as a curve in the drawing
fn sv_ux x:i64 y:i64 -> i64
  ret sg(SG_AX) + sm(sg(SG_ACO), sm(sg(SG_ARX), x)) - sm(sg(SG_ASI), sm(sg(SG_ARY), y))
endfn

fn sv_uy x:i64 y:i64 -> i64
  ret sg(SG_AY) + sm(sg(SG_ASI), sm(sg(SG_ARX), x)) + sm(sg(SG_ACO), sm(sg(SG_ARY), y))
endfn

fn sv_bow ax:i64 ay:i64 bx:i64 by:i64
  c = clamp(sm(ax, bx) + sm(ay, by), -65536, 65536)
  h = sv_root((65536 + c) << 15)
  s = sv_root((65536 - c) << 15)
  k = (s << 16) / (65536 + h) * 4 / 3 * sg(SG_AW)
  x1 = ax - sm(ay, k)
  y1 = ay + sm(ax, k)
  x2 = bx + sm(by, k)
  y2 = by - sm(bx, k)
  sv_c(sv_ux(x1, y1), sv_uy(x1, y1), sv_ux(x2, y2), sv_uy(x2, y2), sv_ux(bx, by), sv_uy(bx, by))
endfn

; an arc to (x, y); its radii, turn and two flags are in SVA 0 to 4
fn sv_arc x:i64 y:i64
  v = static SVA
  rx = pic_abs(v.u64[0])
  ry = pic_abs(v.u64[1])
  x0 = sg(SG_CX)
  y0 = sg(SG_CY)
  if rx < 7
    sv_l(x, y)
    ret
  end
  if ry < 7
    sv_l(x, y)
    ret
  end
  co = sv_sin(v.u64[2] + 5898240)
  si = sv_sin(v.u64[2])
  dx = (x0 - x) / 2
  dy = (y0 - y) / 2
  if dx == 0
    if dy == 0
      ret
    end
  end
  u = ((sm(co, dx) + sm(si, dy)) << 16) / rx
  w = ((sm(co, dy) - sm(si, dx)) << 16) / ry
  l = sm(u, u) + sm(w, w)
  k = 0
  if l >= 65536
    k = sv_root(l << 16)
    rx = sm(rx, k)
    ry = sm(ry, k)
    u = (u << 16) / k
    w = (w << 16) / k
    k = 0
  else
    k = sv_root(((1 << 32) / imax(l, 1) - 65536) << 16)
  end
  if v.u64[3] == v.u64[4]
    k = 0 - k
  end
  cu = sm(k, w)
  cw = 0 - sm(k, u)
  ss(SG_ARX, rx)
  ss(SG_ARY, ry)
  ss(SG_ACO, co)
  ss(SG_ASI, si)
  ss(SG_AX, (x0 + x) / 2 + sm(co, sm(cu, rx)) - sm(si, sm(cw, ry)))
  ss(SG_AY, (y0 + y) / 2 + sm(si, sm(cu, rx)) + sm(co, sm(cw, ry)))
  way = v.u64[4] * 2 - 1
  ss(SG_AW, way)
  ax = u - cu
  ay = w - cw
  bx = 0 - u - cu
  by = 0 - w - cw
  for i 0 4
    cr = (sm(ax, by) - sm(ay, bx)) * way
    dot = sm(ax, bx) + sm(ay, by)
    if dot >= 0
      if cr >= 0
        break
      end
    end
    nx = 0 - ay * way
    ny = ax * way
    sv_bow(ax, ay, nx, ny)
    ax = nx
    ay = ny
  end
  sv_bow(ax, ay, bx, by)
  sv_l(x, y)
endfn

fn sv_oval cx:i64 cy:i64 rx:i64 ry:i64
  ss(SG_AX, cx)
  ss(SG_AY, cy)
  ss(SG_ARX, rx)
  ss(SG_ARY, ry)
  ss(SG_ACO, 65536)
  ss(SG_ASI, 0)
  ss(SG_AW, 1)
  one = 65536
  sv_m(cx + rx, cy)
  sv_bow(one, 0, 0, one)
  sv_bow(0, one, 0 - one, 0)
  sv_bow(0 - one, 0, 0, 0 - one)
  sv_bow(0, 0 - one, one, 0)
  sv_z()
endfn

fn sv_rect x:i64 y:i64 w:i64 h:i64 rx:i64 ry:i64
  x1 = x + w
  y1 = y + h
  if rx <= 0
    rx = 0
  end
  if ry <= 0
    rx = 0
  end
  if rx == 0
    sv_m(x, y)
    sv_l(x1, y)
    sv_l(x1, y1)
    sv_l(x, y1)
    sv_z()
    ret
  end
  rx = imin(rx, w / 2)
  ry = imin(ry, h / 2)
  ; how far the curve's points lie from the corner
  kx = rx - sm(rx, 36195)
  ky = ry - sm(ry, 36195)
  sv_m(x + rx, y)
  sv_l(x1 - rx, y)
  sv_c(x1 - kx, y, x1, y + ky, x1, y + ry)
  sv_l(x1, y1 - ry)
  sv_c(x1, y1 - ky, x1 - kx, y1, x1 - rx, y1)
  sv_l(x + rx, y1)
  sv_c(x + kx, y1, x, y1 - ky, x, y1 - ry)
  sv_l(x, y + ry)
  sv_c(x, y + ky, x + kx, y, x + rx, y)
  sv_z()
endfn

; a flag of an arc: one digit, that may stand right before the next number
fn sv_flag -> i64
  p = sg(SG_P)
  e = sg(SG_E)
  while p < e
    c = sb8(p)
    if c != 44
      if sv_ws(c) == 0
        break
      end
    end
    p += 1
  end
  ss(SG_P, p + 1)
  if p < e
    if sb8(p) == 49
      ret 1
    end
    if sb8(p) == 48
      ret 0
    end
  end
  ss(SG_OK, 0)
  ret 0
endfn

; the data of a path in [a, z)
fn sv_path a:i64 z:i64
  v = static SVA
  ss(SG_P, a)
  ss(SG_E, z)
  ; the last curve's second point, and which kind it was: 1 cubic, 2 quadratic
  px = 0
  py = 0
  was = 0
  cmd = 0
  rel = 0
  loop
    p = sg(SG_P)
    while p < z
      c = sb8(p)
      if c != 44
        if sv_ws(c) == 0
          break
        end
      end
      p += 1
    end
    if p >= z
      ret
    end
    c = sb8(p)
    l = sv_low(c)
    if l >= 97
      if l > 122
        ret
      end
      cmd = l
      rel = 0
      if c == l
        rel = 1
      end
      p += 1
      ss(SG_P, p)
      if l == 122
        sv_z()
        was = 0
        cont
      end
    else
      if cmd == 0
        ret
      end
      if cmd == 122
        ret
      end
    end
    ss(SG_P, p)
    n = 2
    if cmd == 104
      n = 1
    end
    if cmd == 118
      n = 1
    end
    if cmd == 99
      n = 6
    end
    if cmd == 115
      n = 4
    end
    if cmd == 113
      n = 4
    end
    if cmd == 97
      n = 7
    end
    cx = sg(SG_CX)
    cy = sg(SG_CY)
    for i 0 n
      if n == 7
        if i == 3
          v.u64[3] = sv_flag()
          v.u64[4] = sv_flag()
          if sg(SG_OK) == 0
            ret
          end
        end
      end
      skip = 0
      if n == 7
        if i == 3
          skip = 1
        end
        if i == 4
          skip = 1
        end
      end
      if skip == 0
        v.u64[i] = sv_num()
        if sg(SG_OK) == 0
          ret
        end
      end
    end
    if rel != 0
      if n == 1
        if cmd == 104
          v.u64[0] = v.u64[0] + cx
        else
          v.u64[0] = v.u64[0] + cy
        end
      else
        i = 0
        if n == 7
          i = 5
        end
        while i < n
          v.u64[i] = v.u64[i] + cx
          v.u64[i + 1] = v.u64[i + 1] + cy
          i += 2
        end
      end
    end
    x = v.u64[0]
    y = v.u64[1]
    kind = 0
    if cmd == 109
      sv_m(x, y)
      cmd = 108
    else
      if cmd == 108
        sv_l(x, y)
      end
    end
    if cmd == 104
      sv_l(x, cy)
    end
    if cmd == 118
      sv_l(cx, x)
    end
    if cmd == 99
      px = v.u64[2]
      py = v.u64[3]
      sv_c(x, y, px, py, v.u64[4], v.u64[5])
      kind = 1
    end
    if cmd == 115
      if was == 1
        px = cx * 2 - px
        py = cy * 2 - py
      else
        px = cx
        py = cy
      end
      sv_c(px, py, x, y, v.u64[2], v.u64[3])
      px = x
      py = y
      kind = 1
    end
    if cmd == 116
      if was == 2
        px = cx * 2 - px
        py = cy * 2 - py
      else
        px = cx
        py = cy
      end
      v.u64[2] = x
      v.u64[3] = y
      kind = 2
    end
    if cmd == 113
      px = x
      py = y
      kind = 2
    end
    if kind == 2
      x = v.u64[2]
      y = v.u64[3]
      sv_c(cx + (px - cx) * 2 / 3, cy + (py - cy) * 2 / 3, x + (px - x) * 2 / 3, y + (py - y) * 2 / 3, x, y)
    end
    if cmd == 97
      sv_arc(v.u64[5], v.u64[6])
    end
    was = kind
  end
endfn

; ---------------------------------------------------------------- how things look
fn sv_trim_end a:i64 z:i64 -> i64
  while z > a
    if sv_ws(sb8(z - 1)) == 0
      break
    end
    z -= 1
  end
  ret z
endfn

fn sv_ink a:i64 z:i64 old:i64 -> i64
  c = sv_low(sb8(a))
  if c == 117
    if sb8(a + 3) == 40
      p = sv_ref(a, z)
      if p == 0
        ret -1
      end
      ret (1 << 32) | p
    end
  end
  if c == 118
    ; var(--name, colour): the colour given for want of the name
    while a < z
      a += 1
      if sb8(a - 1) == 44
        break
      end
    end
    if a >= z
      ret old
    end
    z -= 1
  end
  while a < z
    if sv_ws(sb8(a)) == 0
      break
    end
    a += 1
  end
  v = sv_colour(a, z)
  if v == -3
    ret old
  end
  ret v
endfn

fn sv_part a:i64 z:i64 -> i64
  ss(SG_P, a)
  ss(SG_E, z)
  v = sv_num()
  if sb8(sg(SG_P)) == 37
    v = v / 100
  end
  ret clamp(v, 0, 65536)
endfn

; one property, by its name's number, with the value in [a, z)
fn sv_prop h:i64 a:i64 z:i64
  while a < z
    if sv_ws(sb8(a)) == 0
      break
    end
    a += 1
  end
  for i a z
    if sb8(i) == 33
      z = i
      break
    end
  end
  z = sv_trim_end(a, z)
  if a >= z
    ret
  end
  c = sv_low(sb8(a))
  w = sv_h(a, z)
  if w == KW_INHERIT
    ret
  end
  if h == CP_FILL
    sv_set(SS_FILL, sv_ink(a, z, sv(SS_FILL)))
  end
  if h == CP_STROKE
    sv_set(SS_STROKE, sv_ink(a, z, sv(SS_STROKE)))
  end
  if h == CP_COLOR
    v = sv_ink(a, z, sv(SS_COLOR))
    if v >= 0
      sv_set(SS_COLOR, v)
    end
  end
  if h == CP_STROKE_WIDTH
    v = sv_len(a, z, (sv(SS_VW) + sv(SS_VH)) / 2)
    if sg(SG_OK) != 0
      sv_set(SS_WIDTH, v)
    end
  end
  if h == CP_STROKE_LINECAP
    v = 0
    if c == 114
      v = 1
    end
    if c == 115
      v = 2
    end
    sv_set(SS_CAP, v)
  end
  if h == CP_STROKE_LINEJOIN
    v = 0
    if c == 114
      v = 1
    end
    if c == 98
      v = 2
    end
    sv_set(SS_JOIN, v)
  end
  if h == CP_STROKE_MITERLIMIT
    sv_set(SS_MITER, clamp(sv_len(a, z, 0), 65536, 65536000))
  end
  if h == CP_FILL_RULE
    v = 0
    if c == 101
      v = 1
    end
    sv_set(SS_RULE, v)
  end
  if h == CP_CLIP_RULE
    v = 0
    if c == 101
      v = 1
    end
    sv_set(SS_CRULE, v)
  end
  if h == CP_OPACITY
    sv_set(SS_OP, sm(sv(SS_OP), sv_part(a, z)))
  end
  if h == CP_FILL_OPACITY
    sv_set(SS_FOP, sv_part(a, z))
  end
  if h == CP_STROKE_OPACITY
    sv_set(SS_SOP, sv_part(a, z))
  end
  if h == CP_DISPLAY
    if w == KW_NONE
      sv_set(SS_SHOW, sv(SS_SHOW) | 2)
    end
  end
  if h == CP_VISIBILITY
    v = sv(SS_SHOW) & 2
    if w == KW_HIDDEN
      v = v | 1
    end
    if w == KW_COLLAPSE
      v = v | 1
    end
    sv_set(SS_SHOW, v)
  end
  if h == CP_STROKE_DASHOFFSET
    sv_set(SS_DO, sv_len(a, z, 0))
  end
  if h == CP_STROKE_DASHARRAY
    n = 0
    if w != KW_NONE
      ss(SG_P, a)
      ss(SG_E, z)
      while n < 8
        v = sv_num()
        if sg(SG_OK) == 0
          break
        end
        sv_set(SS_DASH + n, imax(v, 0))
        n += 1
        while sg(SG_P) < z
          if sv_low(sb8(sg(SG_P))) < 97
            break
          end
          ss(SG_P, sg(SG_P) + 1)
        end
      end
    end
    sv_set(SS_DN, n)
  end
  if h == CP_CLIP_PATH
    ss(SG_CLS, 0)
    if c == 117
      ss(SG_CLS, sv_ref(a, z))
    end
  end
  if h == CP_TRANSFORM
    if w != KW_NONE
      sv_transform(a, z)
    end
  end
  if h == CP_STOP_COLOR
    sv_set(SS_COLOR, imax(sv_ink(a, z, 0xff000000), -2))
  end
  if h == CP_STOP_OPACITY
    sv_set(SS_SOP, sv_part(a, z))
  end
endfn

; name: value; ... in [a, z)
fn sv_decls a:i64 z:i64
  p = a
  while p < z
    while p < z
      if sv_ws(sb8(p)) == 0
        break
      end
      p += 1
    end
    q = p
    while q < z
      if sb8(q) == 58
        break
      end
      if sb8(q) == 59
        break
      end
      q += 1
    end
    e = q
    d = 0
    while e < z
      c = sb8(e)
      if c == 40
        d += 1
      end
      if c == 41
        d -= 1
      end
      if c == 59
        if d <= 0
          break
        end
      end
      e += 1
    end
    if q < e
      k = sv_trim_end(p, q)
      sv_prop(sv_h(p, k), q + 1, e)
    end
    p = e + 1
  end
endfn

; the rules of the drawing's own style sheets that name one of the n classes in SVK, the element (tag) or its name (id)
fn sv_rules n:i64 tag:i64 id:i64
  t = static SVY
  cl = static SVK
  shn = sg(SG_SHN)
  for k 0 shn
    p = t.u64[k * 2]
    z = t.u64[k * 2 + 1]
    while p < z
      ; the selectors up to '{', one by one
      hit = 0
      q = p
      while q < z
        c = sb8(q)
        if c == 123
          break
        end
        if c == 44
          q += 1
          cont
        end
        if sv_ws(c) != 0
          q += 1
          cont
        end
        if c == 47
          if sb8(q + 1) == 42
            q += 2
            while q < z
              if sb8(q) == 42
                if sb8(q + 1) == 47
                  break
                end
              end
              q += 1
            end
            q += 2
            cont
          end
        end
        e = q
        while e < z
          c = sb8(e)
          if c == 44
            break
          end
          if c == 123
            break
          end
          e += 1
        end
        r = sv_trim_end(q, e)
        c = sb8(q)
        if c == 46
          h = sv_hx(q + 1, r)
          for i 0 n
            if cl.u64[i] == h
              hit = 1
            end
          end
        end
        if c == 35
          if sv_hx(q + 1, r) == id
            hit = 1
          end
        end
        if c == 42
          hit = 1
        end
        if sv_h(q, r) == tag
          hit = 1
        end
        q = e
      end
      e = q
      d = 0
      while e < z
        c = sb8(e)
        if c == 123
          d += 1
        end
        if c == 125
          d -= 1
          if d <= 0
            break
          end
        end
        e += 1
      end
      if hit != 0
        sv_decls(q + 1, e)
      end
      p = e + 1
    end
  end
endfn

; everything the tag whose name ends at p says about looks
fn sv_looks p:i64 tag:i64
  cl = static SVK
  q = p
  n = 0
  id = 0
  sa = 0
  sz = 0
  loop
    q = sv_attr(q)
    if q == 0
      break
    end
    h = sg(SG_AH)
    a = sg(SG_AA)
    z = sg(SG_AZ)
    if h == HA_CLASS
      while a < z
        while a < z
          if sv_ws(sb8(a)) == 0
            break
          end
          a += 1
        end
        e = a
        while e < z
          if sv_ws(sb8(e)) != 0
            break
          end
          e += 1
        end
        if e > a
          if n < 8
            cl.u64[n] = sv_hx(a, e)
            n += 1
          end
        end
        a = e
      end
    else
      if h == HA_ID
        id = sv_hx(a, z)
      else
        if h == HA_STYLE
          sa = a
          sz = z
        else
          sv_prop(h, a, z)
        end
      end
    end
  end
  te = sg(SG_TE)
  self = sg(SG_SELF)
  if sg(SG_SHN) != 0
    sv_rules(n, tag, id)
  end
  sv_decls(sa, sz)
  ss(SG_TE, te)
  ss(SG_SELF, self)
endfn

; ---------------------------------------------------------------- gradients
; the steps of the gradient at p become the 256 colours of SVL. How many steps
fn sv_stops p:i64 -> i64
  t = static SVT
  p = sv_name(p)
  loop
    p = sv_attr(p)
    if p == 0
      break
    end
  end
  p = sg(SG_TE)
  if sg(SG_SELF) != 0
    ret 0
  end
  n = 0
  s = static SVS
  o = sg(SG_S)
  up = o + SS_N
  last = 0
  loop
    p = sv_next(p)
    if p >= sg(SG_END)
      break
    end
    if sb8(p + 1) == 47
      break
    end
    q = sv_name(p)
    if sg(SG_AH) == TG_STOP
      if n < 32
        off = 0
        if sv_find(q, HA_OFFSET) != 0
          off = sv_part(sg(SG_AA), sg(SG_AZ))
        end
        last = imax(last, off)
        ; its looks, in the state above the one in force
        ink = sv(SS_COLOR)
        for i 0 SS_N
          s.u64[up + i] = s.u64[o + i]
        end
        ss(SG_S, up)
        sv_set(SS_COLOR, 0xff000000)
        sv_set(SS_SOP, 65536)
        sv_looks(q, TG_STOP)
        c = sv(SS_COLOR)
        al = sv(SS_SOP)
        ss(SG_S, o)
        if c == -2
          c = ink
        end
        if c < 0
          c = 0
        end
        al = sm(c >> 24, al)
        t.u64[n * 2] = last
        t.u64[n * 2 + 1] = (al << 24) | (c & 0xffffff)
        n += 1
      end
    end
    p = sv_skip(p)
  end
  if n == 0
    ret 0
  end
  sv_lut(n)
  ret n
endfn

; the 256 colours of SVL from the n steps in SVT: where (16.16), colour
fn sv_lut n:i64
  l = static SVL
  t = static SVT
  j = 0
  for i 0 256
    at = i * 65536 / 255
    while j < n
      if t.u64[j * 2] > at
        break
      end
      j += 1
    end
    if j == 0
      l.u32[i] = t.u64[1]
    else
      if j == n
        l.u32[i] = t.u64[n * 2 - 1]
      else
        a = t.u64[j * 2 - 2]
        k = ((at - a) << 8) / imax(t.u64[j * 2] - a, 1)
        c = t.u64[j * 2 - 1]
        d = t.u64[j * 2 + 1]
        v = 0
        for b 0 4
          x = (c >> (b * 8)) & 255
          y = (d >> (b * 8)) & 255
          v = v | (((x * 256 + (y - x) * k + 128) >> 8) << (b * 8))
        end
        l.u32[i] = v
      end
    end
  end
endfn

; a place of a gradient: attribute h of it, or of the one it is made after. A share of the box when box is 1
fn sv_gnum p:i64 h:i64 none:i64 box:i64 ref:i64 -> i64
  for i 0 4
    if p == 0
      break
    end
    q = sv_name(p)
    if sv_find(q, h) != 0
      if box != 0
        ref = 65536
      end
      ret sv_len(sg(SG_AA), sg(SG_AZ), ref)
    end
    p = sv_gup(q)
  end
  ret none
endfn

fn sv_gup q:i64 -> i64
  if sv_find(q, HA_HREF) == 0
    ret 0
  end
  ret sv_ref(sg(SG_AA), sg(SG_AZ))
endfn

; the gradient at p for the shape in the box SG_BX0..: 1 when there is something to paint
fn sv_gradient p:i64 -> i64
  s = static SVG
  q = sv_name(p)
  round = 0
  if s.u64[SG_AH] == TG_RADIALGRADIENT
    round = 1
  else
    if s.u64[SG_AH] != TG_LINEARGRADIENT
      ret 0
    end
  end
  box = 1
  spread = 0
  ta = 0
  tz = 0
  steps = 0
  at = p
  seen = 0
  for i 0 4
    if at == 0
      break
    end
    if steps == 0
      steps = sv_stops(at)
    end
    q = sv_name(at)
    if seen & 1 == 0
      if sv_find(q, HA_GRADIENTUNITS) != 0
        seen = seen | 1
        if sv_low(sb8(s.u64[SG_AA])) == 117
          box = 0
        end
      end
    end
    if seen & 2 == 0
      if sv_find(q, HA_GRADIENTTRANSFORM) != 0
        seen = seen | 2
        ta = s.u64[SG_AA]
        tz = s.u64[SG_AZ]
      end
    end
    if seen & 4 == 0
      if sv_find(q, HA_SPREADMETHOD) != 0
        seen = seen | 4
        if sv_low(sb8(s.u64[SG_AA] + 2)) == 112
          spread = 1
        end
        if sv_low(sb8(s.u64[SG_AA] + 2)) == 102
          spread = 2
        end
      end
    end
    at = sv_gup(q)
  end
  if steps == 0
    ret 0
  end
  s.u64[SG_SPREAD] = spread
  s.u64[SG_PK] = 1 + round
  ; the whole way from the gradient to the screen, in the state above
  t = static SVS
  o = sg(SG_S)
  up = o + SS_N
  for i 0 SS_N
    t.u64[up + i] = t.u64[o + i]
  end
  s.u64[SG_S] = up
  if box != 0
    bw = s.u64[SG_BX1] - s.u64[SG_BX0]
    bh = s.u64[SG_BY1] - s.u64[SG_BY0]
    if bw <= 0
      s.u64[SG_S] = o
      ret 0
    end
    if bh <= 0
      s.u64[SG_S] = o
      ret 0
    end
    sv_mul(bw, 0, 0, bh, s.u64[SG_BX0], s.u64[SG_BY0])
  end
  sv_transform(ta, tz)
  a = sv(0)
  b = sv(1)
  c = sv(2)
  d = sv(3)
  s.u64[SG_G + 4] = sv(4)
  s.u64[SG_G + 5] = sv(5)
  s.u64[SG_S] = o
  det = sm(a, d) - sm(b, c)
  if det == 0
    ret 0
  end
  s.u64[SG_G] = (d << 28) / det
  s.u64[SG_G + 1] = 0 - (b << 28) / det
  s.u64[SG_G + 2] = 0 - (c << 28) / det
  s.u64[SG_G + 3] = (a << 28) / det
  vw = sv(SS_VW)
  vh = sv(SS_VH)
  one = 65536
  if round != 0
    s.u64[SG_GX] = sv_gnum(p, HA_CX, vw_half(box, vw), box, vw)
    s.u64[SG_GY] = sv_gnum(p, HA_CY, vw_half(box, vh), box, vh)
    r = sv_gnum(p, HA_R, vw_half(box, (vw + vh) / 2), box, (vw + vh) / 2)
    if r <= 0
      ret 0
    end
    s.u64[SG_GA] = (one << 16) / r
    ret 1
  end
  if box == 0
    one = vw
  end
  x1 = sv_gnum(p, HA_X1, 0, box, vw)
  y1 = sv_gnum(p, HA_Y1, 0, box, vh)
  x2 = sv_gnum(p, HA_X2, one, box, vw)
  y2 = sv_gnum(p, HA_Y2, 0, box, vh)
  s.u64[SG_GX] = x1
  s.u64[SG_GY] = y1
  dx = x2 - x1
  dy = y2 - y1
  l = sm(dx, dx) + sm(dy, dy)
  if l == 0
    ; no length: the last colour
    s.u64[SG_GA] = 0
    s.u64[SG_GB] = 0
    s.u64[SG_PK] = 0
    k = static SVL
    s.u64[SG_PC] = k.u32[255]
    ret 1
  end
  s.u64[SG_GA] = (dx << 16) / l
  s.u64[SG_GB] = (dy << 16) / l
  ret 1
endfn

fn vw_half box:i64 v:i64 -> i64
  if box != 0
    ret 32768
  end
  ret v / 2
endfn

; ---------------------------------------------------------------- elements
; the outline of the element called h whose name ends at q, once
fn sv_shape h:i64 q:i64
  vw = sv(SS_VW)
  vh = sv(SS_VH)
  ss(SG_CX, 0)
  ss(SG_CY, 0)
  ss(SG_DX, 0)
  ss(SG_DY, 0)
  ss(SG_SX, 0)
  ss(SG_SY, 0)
  ss(SG_ANY, 0)
  if h == TG_PATH
    if sv_find(q, HA_D) != 0
      sv_path(sg(SG_AA), sg(SG_AZ))
    end
  end
  if h == TG_RECT
    x = sv_flen(q, HA_X, 0, vw)
    y = sv_flen(q, HA_Y, 0, vh)
    w = sv_flen(q, HA_WIDTH, 0, vw)
    g = sv_flen(q, HA_HEIGHT, 0, vh)
    rx = sv_flen(q, HA_RX, -1, vw)
    ry = sv_flen(q, HA_RY, rx, vh)
    if rx < 0
      rx = ry
    end
    if w > 0
      if g > 0
        sv_rect(x, y, w, g, rx, ry)
      end
    end
  end
  if h == TG_CIRCLE
    r = sv_flen(q, HA_R, 0, (vw + vh) / 2)
    if r > 0
      sv_oval(sv_flen(q, HA_CX, 0, vw), sv_flen(q, HA_CY, 0, vh), r, r)
    end
  end
  if h == TG_ELLIPSE
    rx = sv_flen(q, HA_RX, 0, vw)
    ry = sv_flen(q, HA_RY, rx, vh)
    if rx == 0
      rx = ry
    end
    if rx > 0
      if ry > 0
        sv_oval(sv_flen(q, HA_CX, 0, vw), sv_flen(q, HA_CY, 0, vh), rx, ry)
      end
    end
  end
  if h == TG_LINE
    sv_m(sv_flen(q, HA_X1, 0, vw), sv_flen(q, HA_Y1, 0, vh))
    sv_l(sv_flen(q, HA_X2, 0, vw), sv_flen(q, HA_Y2, 0, vh))
  end
  poly = 0
  if h == TG_POLYLINE
    poly = 1
  end
  if h == TG_POLYGON
    poly = 2
  end
  if poly != 0
    if sv_find(q, HA_POINTS) != 0
      ss(SG_P, sg(SG_AA))
      ss(SG_E, sg(SG_AZ))
      n = 0
      loop
        x = sv_num()
        if sg(SG_OK) == 0
          break
        end
        y = sv_num()
        if sg(SG_OK) == 0
          break
        end
        if n == 0
          sv_m(x, y)
        else
          sv_l(x, y)
        end
        n += 1
      end
      if n > 1
        if poly == 2
          sv_z()
        end
      end
    end
  end
  sv_over()
endfn

fn sv_colours k:i64 -> i64
  if k == -1
    ret 0
  end
  ss(SG_PK, 0)
  if k == -2
    ss(SG_PC, sv(SS_COLOR))
    ret 1
  end
  if k >> 32 != 0
    ret sv_gradient(k & 0xffffffff)
  end
  ss(SG_PC, k)
  ret 1
endfn

fn sv_draw h:i64 q:i64
  if sv(SS_SHOW) != 0
    ret
  end
  ss(SG_HOW, 0)
  big = 1 << 40
  ss(SG_BX0, big)
  ss(SG_BY0, big)
  ss(SG_BX1, 0 - big)
  ss(SG_BY1, 0 - big)
  fill = sv(SS_FILL)
  stroke = sv(SS_STROKE)
  if sg(SG_CTO) != 0
    sv_shape(h, q)
    sv_paint(sv(SS_CRULE), 65536)
    ret
  end
  if fill >= -2
    if h != TG_LINE
      if fill != -1
        sv_shape(h, q)
        op = sm(sv(SS_OP), sv(SS_FOP))
        if sv_colours(fill) == 0
          op = 0
        end
        sv_paint(sv(SS_RULE), op)
      end
    end
  end
  if stroke == -1
    ret
  end
  k = sv_root(pic_abs(sv(0) * sv(3) - sv(1) * sv(2)))
  ss(SG_SCALE, k)
  hw = sv(SS_WIDTH) / 2
  if hw < 1
    ret
  end
  ss(SG_HW, hw)
  ss(SG_HOW, 1)
  dn = sv(SS_DN)
  sv_shape(h, q)
  sv_set(SS_DN, dn)
  op = sm(sv(SS_OP), sv(SS_SOP))
  if sv_colours(stroke) == 0
    op = 0
  end
  sv_paint(0, op)
endfn

; a box of w x h at (x, y) looks into the viewBox of the tag whose name ends at q
fn sv_view q:i64 x:i64 y:i64 w:i64 h:i64
  one = 65536
  sv_mul(one, 0, 0, one, x, y)
  sv_set(SS_VW, w)
  sv_set(SS_VH, h)
  if sv_find(q, HA_VIEWBOX) == 0
    ret
  end
  ss(SG_P, sg(SG_AA))
  ss(SG_E, sg(SG_AZ))
  bx = sv_num()
  by = sv_num()
  bw = sv_num()
  bh = sv_num()
  if sg(SG_OK) == 0
    ret
  end
  if bw <= 0
    ret
  end
  if bh <= 0
    ret
  end
  kx = (w << 16) / bw
  ky = (h << 16) / bh
  px = 1
  py = 1
  if sv_find(q, HA_PRESERVEASPECTRATIO) != 0
    a = sg(SG_AA)
    if sv_low(sb8(a)) == 110
      px = -1
    else
      c = sv_low(sb8(a + 3))
      if c == 110
        px = 0
      end
      if c == 120
        px = 2
      end
      if sv_low(sb8(a + 2)) != 105
        px = 2
      end
      c = sv_low(sb8(a + 6))
      if c == 105
        py = 1
        if sv_low(sb8(a + 7)) == 110
          py = 0
        end
      end
      if c == 97
        py = 2
      end
      if sv_low(sb8(a + 2)) == 97
        px = 2
      end
      k = imin(kx, ky)
      if sv_low(sb8(sg(SG_AZ) - 3)) == 105
        k = imax(kx, ky)
      end
      kx = k
      ky = k
    end
  else
    kx = imin(kx, ky)
    ky = kx
  end
  if px >= 0
    sv_mul(one, 0, 0, one, (w - sm(bw, kx)) * px / 2, (h - sm(bh, ky)) * py / 2)
  end
  sv_mul(kx, 0, 0, ky, 0, 0)
  sv_mul(one, 0, 0, one, 0 - bx, 0 - by)
  sv_set(SS_VW, bw)
  sv_set(SS_VH, bh)
endfn

; the mask of the clip-path at p, for the state in force
fn sv_clip p:i64 lv:i64
  q = sv_name(p)
  if sg(SG_AH) != TG_CLIPPATH
    ret
  end
  if sv_find(q, HA_CLIPPATHUNITS) != 0
    if sv_low(sb8(sg(SG_AA))) == 111
      ret
    end
  end
  n = sg(SG_CN)
  w = sg(SG_DW)
  size = w * sg(SG_DH)
  base = sg(SG_ST) * sg(SG_DH) * 4
  a = static AMEM
  if n >= 4
    ret
  end
  if base + (n + 1) * size > len(a)
    ret
  end
  o = base + n * size
  for i 0 size
    a[o + i] = 0
  end
  n += 1
  ss(SG_CN, n)
  ss(SG_CTO, n)
  was = sv(SS_CLIP)
  sv_kids(p, lv)
  ss(SG_CTO, 0)
  if was != 0
    u = base + (was - 1) * size
    for i 0 size
      if a[o + i] != 0
        a[o + i] = a[o + i] * a[u + i] / 255
      end
    end
  end
  sv_set(SS_CLIP, n)
endfn

; what is inside the element at p, each with the state in force as its own to begin with
fn sv_kids p:i64 lv:i64
  s0 = sg(SG_S)
  q = sv_name(p)
  loop
    q = sv_attr(q)
    if q == 0
      break
    end
  end
  p = sg(SG_TE)
  if sg(SG_SELF) != 0
    ret
  end
  loop
    p = sv_next(p)
    if p >= sg(SG_END)
      ret
    end
    if sb8(p + 1) == 47
      ret
    end
    ss(SG_S, s0)
    sv_el(p, lv + 1)
    ss(SG_S, s0)
    p = sv_skip(p)
  end
endfn

; the element at p
fn sv_el p:i64 lv:i64
  n = sg(SG_N) + 1
  ss(SG_N, n)
  if n > 60000
    ret
  end
  if lv >= SS_DEEP
    ret
  end
  s = static SVS
  o = sg(SG_S)
  up = o + SS_N
  for i 0 SS_N
    s.u64[up + i] = s.u64[o + i]
  end
  ss(SG_S, up)
  q = sv_name(p)
  h = sg(SG_AH)
  kind = 0
  if h == TG_G
    kind = 1
  end
  if h == TG_A
    kind = 1
  end
  if h == TG_SWITCH
    kind = 1
  end
  if h == TG_SVG
    kind = 2
  end
  if h == TG_SYMBOL
    if sg(SG_USE) != 0
      kind = 2
    end
  end
  if h == TG_USE
    kind = 3
  end
  if h == TG_PATH
    kind = 4
  end
  if h == TG_RECT
    kind = 4
  end
  if h == TG_CIRCLE
    kind = 4
  end
  if h == TG_ELLIPSE
    kind = 4
  end
  if h == TG_LINE
    kind = 4
  end
  if h == TG_POLYLINE
    kind = 4
  end
  if h == TG_POLYGON
    kind = 4
  end
  if kind == 0
    ret
  end
  asked = sg(SG_USE)
  ss(SG_USE, 0)
  ss(SG_CLS, 0)
  sv_looks(q, h)
  if sv(SS_SHOW) & 2 != 0
    ret
  end
  masks = sg(SG_CN)
  clip = sg(SG_CLS)
  if clip != 0
    if sg(SG_CTO) == 0
      sv_clip(clip, lv)
      ss(SG_S, up)
    end
  end
  if kind == 1
    sv_kids(p, lv)
  end
  if kind == 2
    vw = sv(SS_VW)
    vh = sv(SS_VH)
    x = 0
    y = 0
    if h == TG_SVG
      x = sv_flen(q, HA_X, 0, vw)
      y = sv_flen(q, HA_Y, 0, vh)
    end
    w = sv_flen(q, HA_WIDTH, vw, vw)
    g = sv_flen(q, HA_HEIGHT, vh, vh)
    if asked != 0
      ; the size that <use> asked for
      a = static SVA
      if a.u64[8] > 0
        w = a.u64[8]
      end
      if a.u64[9] > 0
        g = a.u64[9]
      end
    end
    sv_view(q, x, y, w, g)
    sv_kids(p, lv)
  end
  if kind == 3
    vw = sv(SS_VW)
    vh = sv(SS_VH)
    x = sv_flen(q, HA_X, 0, vw)
    y = sv_flen(q, HA_Y, 0, vh)
    a = static SVA
    a.u64[8] = sv_flen(q, HA_WIDTH, 0, vw)
    a.u64[9] = sv_flen(q, HA_HEIGHT, 0, vh)
    at = sv_gup(q)
    if at != 0
      sv_mul(65536, 0, 0, 65536, x, y)
      ss(SG_USE, 1)
      sv_el(at, lv + 1)
      ss(SG_USE, 0)
    end
  end
  if kind == 4
    sv_draw(h, q)
  end
  ss(SG_CN, masks)
endfn

; ---------------------------------------------------------------- a whole drawing
; the names in it, and its style sheets
fn sv_index p:i64
  t = static SVI
  y = static SVY
  e = sg(SG_END)
  n = 0
  sh = 0
  loop
    p = sv_next(p)
    if p >= e
      break
    end
    if sb8(p + 1) == 47
      p += 2
      cont
    end
    q = sv_name(p)
    h = sg(SG_AH)
    loop
      q = sv_attr(q)
      if q == 0
        break
      end
      if sg(SG_AH) == HA_ID
        if n < 2048
          t.u64[n * 2] = sv_hx(sg(SG_AA), sg(SG_AZ))
          t.u64[n * 2 + 1] = p
          n += 1
        end
      end
    end
    p = sg(SG_TE)
    if h == TG_STYLE
      if sg(SG_SELF) == 0
        a = p
        while p < e
          if sb8(p) == 60
            if sb8(p + 1) == 47
              break
            end
          end
          p += 1
        end
        if sh < 4
          y.u64[sh * 2] = a
          y.u64[sh * 2 + 1] = p
          sh += 1
        end
      end
    end
  end
  ss(SG_IDS, n)
  ss(SG_SHN, sh)
endfn

; 0: VD[base .. base + size) is a drawing, and SG_W, SG_H say how large it is by itself (in whole pixels)
fn svg_size base:i64 size:i64 -> i64
  s = static SVG
  for i 0 80
    s.u64[i] = 0
  end
  ss(SG_BASE, base)
  ss(SG_END, base + size)
  ss(SG_F0, -3)
  ss(SG_K0, -3)
  ss(SG_KW0, -1)
  ss(SG_C0, 0xff000000)
  p = base
  if sb8(p) == 0xef
    p += 3
  end
  while p < base + size
    if sv_ws(sb8(p)) == 0
      break
    end
    p += 1
  end
  if sb8(p) != 60
    ret 1
  end
  p = sv_next(p)
  if p >= base + size
    ret 1
  end
  q = sv_name(p)
  if sg(SG_AH) != TG_SVG
    ret 1
  end
  ss(SG_BASE, p)
  bw = 0
  bh = 0
  if sv_find(q, HA_VIEWBOX) != 0
    ss(SG_P, sg(SG_AA))
    ss(SG_E, sg(SG_AZ))
    k = sv_num()
    k = sv_num()
    bw = sv_num()
    bh = sv_num()
  end
  w = 0
  h = 0
  if sv_find(q, HA_WIDTH) != 0
    if sb8(sg(SG_AZ) - 1) != 37
      w = sv_len(sg(SG_AA), sg(SG_AZ), 0)
    end
  end
  if sv_find(q, HA_HEIGHT) != 0
    if sb8(sg(SG_AZ) - 1) != 37
      h = sv_len(sg(SG_AA), sg(SG_AZ), 0)
    end
  end
  one = 65536
  if bw > 0
    if bh > 0
      if w <= 0
        w = 300 * one
        if h > 0
          w = h * bw / bh
        end
      end
      if h <= 0
        h = w * bh / bw
      end
    end
  end
  if w <= 0
    w = 300 * one
  end
  if h <= 0
    h = 150 * one
  end
  ss(SG_W, clamp((w + 32768) >> 16, 1, PIC_MAX))
  ss(SG_H, clamp((h + 32768) >> 16, 1, PIC_MAX))
  ret 0
endfn

; the drawing svg_size has seen, w x h pixels large, over the colour bg. 0 when it is there
fn svg_draw w:i64 h:i64 bg:i64 -> i64
  a = static AMEM
  im = static VIMG
  if w < 1
    ret 1
  end
  if h < 1
    ret 1
  end
  if w > PIX_W
    ret 2
  end
  if h * PIX_W * 4 > len(im)
    ret 2
  end
  st = w + 2
  if st * h * 4 > len(a)
    ret 2
  end
  if pix_room() == 0
    ret 1
  end
  ss(SG_DW, w)
  ss(SG_DH, h)
  ss(SG_ST, st)
  n = st * h
  for i 0 n
    a.u32[i] = 0
  end
  for y 0 h
    for x 0 w
      im.u32[y * PIX_W + x] = bg
    end
  end
  p = sg(SG_BASE)
  sv_index(p)
  s = static SVS
  for i 0 SS_N
    s.u64[i] = 0
  end
  ss(SG_S, 0)
  ss(SG_Y0, 1 << 30)
  ss(SG_Y1, 0)
  one = 65536
  sv_set(0, one)
  sv_set(3, one)
  sv_set(SS_FILL, 0xff000000)
  sv_set(SS_STROKE, -1)
  sv_set(SS_WIDTH, one)
  sv_set(SS_MITER, 4 * one)
  sv_set(SS_OP, one)
  sv_set(SS_FOP, one)
  sv_set(SS_SOP, one)
  sv_set(SS_COLOR, sg(SG_C0))
  sv_set(SS_VW, w << 16)
  sv_set(SS_VH, h << 16)
  q = sv_name(p)
  sv_looks(q, TG_SVG)
  ; what the page says goes before what the drawing says
  if sg(SG_F0) != -3
    sv_set(SS_FILL, sg(SG_F0))
  end
  if sg(SG_K0) != -3
    sv_set(SS_STROKE, sg(SG_K0))
  end
  if sg(SG_KW0) >= 0
    sv_set(SS_WIDTH, sg(SG_KW0))
  end
  if sg(SG_C0) != 0xff000000
    sv_set(SS_COLOR, sg(SG_C0))
  end
  sv_set(SS_SHOW, 0)
  if sg(SG_F0) != -3
    sv_set(SS_OP, one)
  end
  sv_view(q, 0, 0, w << 16, h << 16)
  sv_kids(p, 0)
  ret 0
endfn
