; part.p: redraw only what changed. See docs/DEPTH.md, "Only what changed".
;
; A picture of the desktop is some thousands of small drawings, one over the other. Drawn by the processor, they are written down here
; first and painted after: each drawing function notes what it was asked (rp_new ... rp_seal) and returns. The screen is cut into tiles
; of 32 pixels, and every tile keeps a number made from all drawings that touch it, in order. When the number is the one of the last
; picture, the tile already shows what it should, and nothing is painted there. The picture comes out the same to the bit as when all
; of it is painted; tests/test_part.py compares the two.
;
; Two things need care:
;   * Glass shows what is around a tile too, 31 pixels to every side. Its number is made from the tiles round it, and before it is
;     painted they have to hold what lies under the glass. They are painted again up to there, and get their finished pixels back at
;     the end. So each drawing has a level: the set of tiles it is painted in, which grows from the top of the pile to the bottom.
;   * A few drawings cannot be cut (RP_WHOLE). They are painted whole, and what they spoil beside the tiles is put back as well.
; A change to what a picture is made of has to be in its number: the slot's serial, the count of sheets thrown away (gq_get 26), RPST 9.
; RULE: like with a card, code that writes pixels into FB while the desktop is drawn has to do it in a function that notes itself here.
; Compact P-Type (lowered by `p op`).

const RP_MANY 16384
const RP_T 2040          ; tiles: 34 rows of 60
const RP_ROWS 34
const RP_COLS 60
const RP_LV 24
const RP_RN 8192         ; rectangles of all levels
; a drawing: 0 kind | level << 8, 1 tiles c0 | c1 << 8 | r0 << 16 | r1 << 24 (c1, r1 not included), 2 the same in pixels x0 << 48 | y0 << 32 |
; x1 << 16 | y1, 3 .. 15 what it was asked
static RPO 2097280
static RPH 16320         ; the number of each tile in this picture
static RPP 16320         ; in the last one
static RPW 16320         ; the wallpaper's pictures, counted by tile
static RPK 16320         ; the numbers when a piece was kept for a fade (snap_rect)
static RPL 6800          ; the levels: 25 sets, a word a row
static RPX 272           ; tiles painted whole by a drawing that cannot be cut
static RPV 272           ; tiles whose pixels are not those of the last picture
static RPNW 272           ; tiles painted that the screen has not had yet
static RPZ 272           ; the set at hand
static RPQ 65536         ; the rectangles, x0 << 48 | y0 << 32 | x1 << 16 | y1
static RPQA 208          ; where each level's begin
static RPD 65536         ; the values of line charts
static RPGD 256           ; what rooms were measured (ground.p): number, place, darkest, lightest; 8 of them
static RPSV 8294400       ; the finished pixels of tiles painted again only for the glass beside them
static RPST 256
static RPU 256            ; for each window (0: the desktop itself) how much was painted for it: pixels, glass and shadows counted four times
; RPST: 0 noting, 1 how many, 2 off for good, 3 all is to be painted, 4 words in RPD, 5 tiles painted last, 6 pictures, 7 tiles painted in
; all, 8 where the kept wallpaper came from, 9 how often the theme's own painting or the small pictures changed, 10 how often a frame was
; kept (motion.p), 11 next place in RPGD, 12 pictures with nothing to paint, 13 size of the screen, 14 painting from the list, 15 what was painted since the
; screen last had it is in RPNW, 16 the window that is being noted

const OP_WALL 1
const OP_GRADE 2
const OP_GLYPH 3
const OP_IMG 4
const OP_FILL 5
const OP_SHADOW 6
const OP_GLASS 7
const OP_STONE 8
const OP_SEG 9
const OP_RING 10
const OP_SNAP 11
const OP_BLEND 12
const OP_FADE 13
const OP_POST 14
const OP_SPARK 15
const OP_HALO 16
const OP_GRAD 17
const OP_TINT 18
const OP_SHEET 19
const RP_WHOLE 32
const OP_THUMB 32
const OP_ART 33
const OP_WIN 34
const OP_TILE 35
const OP_PIX 36

fn rp_on -> i64
  s = static RPST
  ret s.u64[0]
endfn
fn rps k:i64 -> i64
  s = static RPST
  ret s.u64[k]
endfn
fn rps_set k:i64 v:i64
  s = static RPST
  s.u64[k] = v
endfn
; the frame holds something else than the last picture of the desktop: all of it is painted next time
fn rp_spoil
  rps_set(3, 1)
  rps_set(15, 0)
endfn
; what the theme painted for itself, or a small picture, is another now
fn rp_other
  rps_set(9, rps(9) + 1)
endfn

; h and v are not of the same rank: two tiles side by side often have the same number, and equal ones must not cancel each other
fn rp_mix h:i64 v:i64 -> i64
  h = (h + 0x5851F42D4C957F2D ^ v) * 0x9E3779B97F4A7C15
  ret h ^ (h >> 29)
endfn

; begin a picture: everything drawn from here to rp_end is noted
fn rp_begin
  s = static RPST
  s.u64[0] = 0
  if s.u64[2] != 0
    rp_spoil()
    ret
  end
  if gq_on() != 0
    rp_spoil()
    ret
  end
  wh = (gget(G_W) << 16) | gget(G_H)
  if wh != s.u64[13]
    s.u64[13] = wh
    s.u64[3] = 1
    s.u64[8] = 0
  end
  s.u64[1] = 0
  s.u64[4] = 0
  h = static RPH
  k = static RPK
  for i 0 RP_T
    h.u64[i] = 0x1234567
    k.u64[i] = 0
  end
  s.u64[0] = 1
endfn
; this picture is not for the list after all (a game fills the screen): nothing may be noted yet
fn rp_stop
  s = static RPST
  if s.u64[0] != 0
    s.u64[0] = 0
    rp_spoil()
  end
endfn

; a new drawing in the box x0 y0 up to x1 y1: where its words begin. Outside the screen it gets the last place, which nobody paints
fn rp_new kind:i64 x0:i64 y0:i64 x1:i64 y1:i64 -> i64
  s = static RPST
  o = static RPO
  x0 = imax(x0, 0)
  y0 = imax(y0, 0)
  x1 = imin(x1, gget(G_W))
  y1 = imin(y1, gget(G_H))
  if x1 <= x0
    ret RP_MANY * 16
  end
  if y1 <= y0
    ret RP_MANY * 16
  end
  n = s.u64[1]
  if n >= RP_MANY
    ; too many: what there is is painted now, all of it, and the rest goes on top as another list
    rp_paint(1)
    s.u64[0] = 1
    n = 0
    s.u64[4] = 0
    s.u64[3] = 1
  end
  s.u64[1] = n + 1
  k = n * 16
  o.u64[k] = kind
  o.u64[k + 1] = (x0 >> 5) | ((x1 + 31 >> 5) << 8) | ((y0 >> 5) << 16) | ((y1 + 31 >> 5) << 24)
  o.u64[k + 2] = (x0 << 48) | (y0 << 32) | (x1 << 16) | y1
  ; the last word, which no drawing uses: whose it is. It is not in the number
  o.u64[k + 15] = s.u64[16]
  ret k
endfn
fn rp_arg k:i64 i:i64 v:i64
  o = static RPO
  o.u64[k + 3 + i] = v
endfn
fn rp_get k:i64 i:i64 -> i64
  o = static RPO
  ret o.u64[k + 3 + i]
endfn
; the same for the box fx_rect set: five words
fn rp_box k:i64 i:i64
  o = static RPO
  q = k + 3 + i
  o.u64[q] = fxget(FX_RX)
  o.u64[q + 1] = fxget(FX_RY)
  o.u64[q + 2] = fxget(FX_RW)
  o.u64[q + 3] = fxget(FX_RH)
  o.u64[q + 4] = fxget(FX_RR)
endfn
fn rp_unbox k:i64 i:i64
  o = static RPO
  q = k + 3 + i
  fxset(FX_RX, o.u64[q])
  fxset(FX_RY, o.u64[q + 1])
  fxset(FX_RW, o.u64[q + 2])
  fxset(FX_RH, o.u64[q + 3])
  fxset(FX_RR, o.u64[q + 4])
endfn
; the number of a drawing of n words
fn rp_hash k:i64 n:i64 -> i64
  o = static RPO
  h = rp_mix(o.u64[k], o.u64[k + 2])
  for i 0 n
    h = rp_mix(h, o.u64[k + 3 + i])
  end
  ret h
endfn
; done: n words were set. Every tile it touches hears of it
fn rp_seal k:i64 n:i64
  if k >= RP_MANY * 16
    ret
  end
  rp_tell(k, rp_hash(k, n))
endfn
fn rp_tell k:i64 h:i64
  o = static RPO
  t = static RPH
  b = o.u64[k + 1]
  c0 = b & 255
  c1 = (b >> 8) & 255
  r1 = b >> 24
  r = (b >> 16) & 255
  while r < r1
    for i c0 c1
      q = r * RP_COLS + i
      v = (t.u64[q] ^ h) * 0x9E3779B97F4A7C15
      t.u64[q] = v ^ (v >> 29)
    end
    r += 1
  end
endfn

; ---------------------------------------------------------------- the drawings whose tiles need more than their own number
; the wallpaper: how often the kept one changed in each tile
fn rp_wall
  if rp_on() == 0
    ret
  end
  k = rp_new(OP_WALL, 0, 0, gget(G_W), gget(G_H))
  rp_seal(k, 0)
  t = static RPH
  w = static RPW
  for i 0 RP_T
    t.u64[i] = rp_mix(t.u64[i], w.u64[i])
  end
endfn
; glass: a tile shows the tiles round it; and its edge shines where the pointer is near
fn rp_glass k:i64 n:i64
  if k >= RP_MANY * 16
    ret
  end
  o = static RPO
  t = static RPH
  p = static RPP
  h = rp_hash(k, n)
  b = o.u64[k + 1]
  c0 = b & 255
  c1 = (b >> 8) & 255
  r0 = (b >> 16) & 255
  r1 = b >> 24
  ; the numbers as they are under the glass, first across, then down
  a = static RPQ
  w0 = imax(c0 - 1, 0)
  w1 = imin(c1 + 1, RP_COLS)
  q0 = imax(r0 - 1, 0)
  q1 = imin(r1 + 1, RP_ROWS)
  for r q0 q1
    for i c0 c1
      q = r * RP_COLS + i
      v = t.u64[q]
      if i > w0
        v = rp_mix(v, t.u64[q - 1])
      end
      if i + 1 < w1
        v = rp_mix(v + 1, t.u64[q + 1])
      end
      a.u64[q] = v
    end
  end
  for r r0 r1
    for i c0 c1
      q = r * RP_COLS + i
      v = rp_mix(a.u64[q], h)
      if r > q0
        v = rp_mix(v, a.u64[q - RP_COLS])
      end
      if r + 1 < q1
        v = rp_mix(v + 1, a.u64[q + RP_COLS])
      end
      if rp_shine(k, i * 32, r * 32) != 0
        v = rp_mix(v, (gget(G_MX) << 16) ^ gget(G_MY))
      end
      t.u64[q] = v
    end
  end
endfn
; 1 when the edge of glass k in the tile at x y may shine from the pointer, which reaches 200 pixels (gl_rim)
fn rp_shine k:i64 x:i64 y:i64 -> i64
  mx = gget(G_MX)
  my = gget(G_MY)
  dx = imax(imax(x - mx, mx - x - 31), 0)
  dy = imax(imax(y - my, my - y - 31), 0)
  if dx * dx + dy * dy >= 40000
    ret 0
  end
  ; the tile lies wholly inside, away from the edge and the corners
  a = rp_get(k, 0)
  b = rp_get(k, 1)
  w = rp_get(k, 2)
  h = rp_get(k, 3)
  r = rp_get(k, 4)
  e = 3
  if x >= a + e
    if x + 32 <= a + w - e
      if y >= b + e
        if y + 32 <= b + h - e
          if x >= a + r
            if x + 32 <= a + w - r
              ret 0
            end
          end
          if y >= b + r
            if y + 32 <= b + h - r
              ret 0
            end
          end
        end
      end
    end
  end
  ret 1
endfn
; a piece of the picture is kept: what stood there goes into the number of what is laid back later
fn rp_snap x:i64 y:i64 w:i64 h:i64
  k = rp_new(OP_SNAP, x & -2, y, x + w + 1 & -2, y + h)
  if k >= RP_MANY * 16
    ret
  end
  o = static RPO
  t = static RPH
  s = static RPK
  n = rp_hash(k, 0)
  b = o.u64[k + 1]
  c0 = b & 255
  c1 = (b >> 8) & 255
  r0 = (b >> 16) & 255
  r1 = b >> 24
  for r r0 r1
    for i c0 c1
      q = r * RP_COLS + i
      s.u64[q] = rp_mix(rp_mix(s.u64[q], t.u64[q]), n)
    end
  end
endfn
fn rp_blend x:i64 y:i64 w:i64 h:i64 al:i64
  k = rp_new(OP_BLEND, x & -2, y, x + w + 1 & -2, y + h)
  if k >= RP_MANY * 16
    ret
  end
  rp_arg(k, 0, al)
  o = static RPO
  t = static RPH
  s = static RPK
  n = rp_hash(k, 1)
  b = o.u64[k + 1]
  c0 = b & 255
  c1 = (b >> 8) & 255
  r0 = (b >> 16) & 255
  r1 = b >> 24
  for r r0 r1
    for i c0 c1
      q = r * RP_COLS + i
      t.u64[q] = rp_mix(rp_mix(t.u64[q], s.u64[q]), n)
    end
  end
endfn
; the values of a line chart go with it
fn rp_values k:i64 i:i64 v:buf64 n:i64
  d = static RPD
  at = rps(4)
  if at + n > 8192
    at = 0
  end
  h = 0
  for j 0 n
    d.u64[at + j] = v.u64[j]
    h = rp_mix(h, v.u64[j])
  end
  rps_set(4, at + n)
  rp_arg(k, i, h)
  rp_arg(k, i + 1, at)
endfn

; ---------------------------------------------------------------- the kept wallpaper (SCENEW, scene.p)
; m pixels of src from a on into the kept wallpaper at b: 0 when they were there already
fn rp_cell src:buf a:i64 b:i64 m:i64 -> i64
  d = static SCENEW
  dif = 0
  if ((a | b | m) & 1) == 0
    e = a >> 1
    f = b >> 1
    m = m >> 1
    for j 0 m
      v = src.u64[e + j]
      dif |= v ^ d.u64[f + j]
      d.u64[f + j] = v
    end
  else
    for j 0 m
      v = src.u32[a + j]
      dif |= v ^ d.u32[b + j]
      d.u32[b + j] = v
    end
  end
  ret dif
endfn
; take the picture src, its rows st pixels long and its first pixel at o, as the wallpaper of rows y0 up to y1, and count the tiles that
; changed. An odd first pixel is fine: two are read at once only when both are even
fn rp_take src:buf st:i64 o:i64 y0:i64 y1:i64
  rp_take_at(src, st, o, y0 << 32 | y1, 0)
endfn
; the same where the lamp is only (lamp 1, on a screen of the painting's own size): nothing else moves in its picture (sc_mask, scene.p)
fn rp_take_at src:buf st:i64 o:i64 ys:i64 lamp:i64
  z = static SCENE
  y0 = ys >> 32
  y1 = ys & 0xffffffff
  c = static RPW
  W = gget(G_W)
  nc = W + 31 >> 5
  for y y0 y1
    a = o + y * st
    b = y * W
    q = (y >> 5) * RP_COLS
    see = -1
    if lamp != 0
      see = z.u64[SN_MASK + y / SN_CH]
    end
    for i 0 nc
      if (see >> i & 1) != 0
        if rp_cell(src, a + i * 32, b + i * 32, imin(32, W - i * 32)) != 0
          c.u64[q + i] = c.u64[q + i] + 1
        end
      end
    end
  end
endfn
; where the kept wallpaper comes from: 1 when it is not from there yet
fn rp_from who:i64 -> i64
  if rps(8) == who
    ret 0
  end
  rps_set(8, who)
  ret 1
endfn

; ---------------------------------------------------------------- painting
; the tiles of drawing k in row r that are in set l, as bits
fn rp_bits b:i64 m:i64 -> i64
  ret m & (((1 << ((b >> 8) & 255)) - 1) ^ ((1 << (b & 255)) - 1))
endfn
fn rp_hits b:i64 l:i64 -> i64
  s = static RPL
  r = (b >> 16) & 255
  e = b >> 24
  while r < e
    if rp_bits(b, s.u64[l * RP_ROWS + r]) != 0
      ret 1
    end
    r += 1
  end
  ret 0
endfn
; from the last drawing to the first: which tiles each is painted in. The set of level 0 is there. How many levels, or 0: too many
fn rp_levels n:i64 -> i64
  o = static RPO
  s = static RPL
  x = static RPX
  for r 0 RP_ROWS
    x.u64[r] = 0
  end
  all = (1 << (gget(G_W) + 31 >> 5)) - 1
  nr = gget(G_H) + 31 >> 5
  l = 0
  i = n
  while i > 0
    i -= 1
    k = i * 16
    kind = o.u64[k] & 255
    o.u64[k] = kind | (l << 8)
    b = o.u64[k + 1]
    if kind >= RP_WHOLE
      if rp_hits(b, l) != 0
        r = (b >> 16) & 255
        e = b >> 24
        while r < e
          x.u64[r] = x.u64[r] | rp_bits(b, all)
          r += 1
        end
      end
    end
    if kind == OP_GLASS
      if rp_hits(b, l) != 0
        ; the tiles round those it is painted in
        at = l * RP_ROWS
        to = at + RP_ROWS
        if l + 1 > RP_LV
          ret 0
        end
        for r 0 RP_ROWS
          s.u64[to + r] = s.u64[at + r]
        end
        r0 = (b >> 16) & 255
        r1 = b >> 24
        for r r0 r1
          m = rp_bits(b, s.u64[at + r])
          if m != 0
            m = (m | (m << 1) | (m >> 1)) & all
            s.u64[to + r] = s.u64[to + r] | m
            if r > 0
              s.u64[to + r - 1] = s.u64[to + r - 1] | m
            end
            if r + 1 < nr
              s.u64[to + r + 1] = s.u64[to + r + 1] | m
            end
          end
        end
        new = 0
        for r 0 RP_ROWS
          new |= s.u64[to + r] ^ s.u64[at + r]
        end
        if new != 0
          l += 1
        end
      end
    end
  end
  ret l + 1
endfn
; the set of level l as rectangles, from place q on: where the next begins
fn rp_rects l:i64 q:i64 -> i64
  s = static RPL
  a = static RPQ
  W = gget(G_W)
  H = gget(G_H)
  q0 = q
  for r 0 RP_ROWS
    m = s.u64[l * RP_ROWS + r]
    c = 0
    while m != 0
      while (m & 1) == 0
        m = m >> 1
        c += 1
      end
      c0 = c
      while (m & 1) != 0
        m = m >> 1
        c += 1
      end
      x0 = c0 * 32
      x1 = imin(c * 32, W)
      y0 = r * 32
      y1 = imin(y0 + 32, H)
      ; longer by a row, when one as wide ends here
      got = 0
      j = q
      e = imax(q0, q - 64)
      while j > e
        j -= 1
        v = a.u64[j]
        if (v & 0xffff) == y0
          if (v >> 48) == x0
            if ((v >> 16) & 0xffff) == x1
              a.u64[j] = v - y0 + y1
              got = 1
              j = e
            end
          end
        end
      end
      if got == 0
        if q < RP_RN
          a.u64[q] = (x0 << 48) | (y0 << 32) | (x1 << 16) | y1
          q += 1
        end
      end
    end
  end
  ret q
endfn
; the tiles of the lowest level and of the whole drawings, without those of level 0, to one side (back 0) or back again
fn rp_side fb:buf n:i64 back:i64
  s = static RPL
  x = static RPX
  d = static RPSV
  W = gget(G_W)
  H = gget(G_H)
  at = (n - 1) * RP_ROWS
  for r 0 RP_ROWS
    m = (s.u64[at + r] | x.u64[r]) & (s.u64[r] ^ -1)
    c = 0
    while m != 0
      if (m & 1) != 0
        y0 = r * 32
        y1 = imin(y0 + 32, H)
        x0 = c * 32
        n4 = imin(32, W - x0)
        for y y0 y1
          p = y * W + x0
          if back == 0
            for i 0 n4
              d.u32[p + i] = fb.u32[p + i]
            end
          else
            for i 0 n4
              fb.u32[p + i] = d.u32[p + i]
            end
          end
        end
      end
      m = m >> 1
      c += 1
    end
  end
endfn

; paint the tiles in RPL's level 0 from the list as it is now
fn rp_run
  s = static RPST
  n = s.u64[1]
  lv = rp_levels(n)
  if lv == 0
    rp_full()
    lv = rp_levels(n)
  end
  q = 0
  a = static RPQA
  for l 0 lv
    a.u64[l] = q
    q = rp_rects(l, q)
  end
  a.u64[lv] = q
  if q >= RP_RN
    rp_full()
    lv = rp_levels(n)
    a.u64[1] = rp_rects(0, 0)
  end
  ; the shape and the pen are the shell's: it may still need them
  v = static FXV
  z = static RPZ
  for i 0 32
    z.u64[i] = v.u64[i]
  end
  s.u64[0] = 0
  s.u64[14] = 1
  fb = static FB
  rp_side(fb, lv, 0)
  for i 0 n
    rp_lay(i * 16)
  end
  clip(0, 0, 0, 0)
  rp_side(fb, lv, 1)
  v = static FXV
  z = static RPZ
  for i 0 32
    v.u64[i] = z.u64[i]
  end
  s.u64[14] = 0
endfn
fn rp_full
  s = static RPL
  all = (1 << (gget(G_W) + 31 >> 5)) - 1
  nr = gget(G_H) + 31 >> 5
  for r 0 RP_ROWS
    m = all
    if r >= nr
      m = 0
    end
    s.u64[r] = m
  end
endfn

; paint drawing k in each rectangle of its level
fn rp_lay k:i64
  o = static RPO
  a = static RPQA
  p = static RPQ
  kind = o.u64[k] & 255
  l = o.u64[k] >> 8
  b = o.u64[k + 1]
  if rp_hits(b, l) == 0
    ret
  end
  v = o.u64[k + 2]
  x0 = v >> 48
  y0 = (v >> 32) & 0xffff
  x1 = (v >> 16) & 0xffff
  y1 = v & 0xffff
  if kind >= RP_WHOLE
    clip(0, 0, 0, 0)
    rp_whole(k, kind)
    rp_paid(k, (x1 - x0) * (y1 - y0))
    ret
  end
  if kind == OP_GLASS
    ; first what is behind all of it
    c0 = x1
    d0 = y1
    c1 = 0
    d1 = 0
    q = a.u64[l]
    e = a.u64[l + 1]
    while q < e
      w = p.u64[q]
      h = (w >> 32) & 0xffff
      if h < y1
        if (w & 0xffff) > y0
          if (w >> 48) < x1
            if ((w >> 16) & 0xffff) > x0
              c0 = imin(c0, w >> 48)
              c1 = imax(c1, (w >> 16) & 0xffff)
              d0 = imin(d0, h)
              d1 = imax(d1, w & 0xffff)
            end
          end
        end
      end
      q += 1
    end
    clip(imax(c0, x0), imax(d0, y0), imin(c1, x1), imin(d1, y1))
    rp_unglass(k)
  end
  q = a.u64[l]
  e = a.u64[l + 1]
  px = 0
  while q < e
    w = p.u64[q]
    u0 = imax(w >> 48, x0)
    u1 = imin((w >> 16) & 0xffff, x1)
    if u0 < u1
      t0 = imax((w >> 32) & 0xffff, y0)
      t1 = imin(w & 0xffff, y1)
      if t0 < t1
        clip(u0, t0, u1, t1)
        rp_cut(k, kind)
        px += (u1 - u0) * (t1 - t0)
      end
    end
    q += 1
  end
  if kind == OP_GLASS
    px = px * 4
  end
  if kind == OP_SHADOW
    px = px * 4
  end
  rp_paid(k, px)
endfn
fn rp_paid k:i64 px:i64
  o = static RPO
  u = static RPU
  w = o.u64[k + 15] & 31
  u.u64[w] = u.u64[w] + px
endfn
; what was painted for window w since the start
fn rp_work w:i64 -> i64
  u = static RPU
  ret u.u64[w & 31]
endfn
fn rp_unglass k:i64
  fb = static FB
  for i 0 5
    gv_set(4 + i, rp_get(k, i))
  end
  gv_set(9, rp_get(k, 5))
  gv_set(10, rp_get(k, 6))
  gv_set(11, rp_get(k, 7))
  fxset(FX_TINT, rp_get(k, 8))
  fxset(FX_ALPHA, rp_get(k, 9))
  fx_rect(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), rp_get(k, 3), rp_get(k, 4))
  glass_under(fb)
endfn
fn rp_cut k:i64 kind:i64
  fb = static FB
  if kind == OP_GLYPH
    v = rp_get(k, 1)
    glyph_cpu(rp_get(k, 0), sar(v, 32), sar(v << 32, 32), rp_get(k, 2), rp_get(k, 3))
    ret
  end
  if kind == OP_FILL
    rp_unbox(k, 0)
    fill_cpu(fb, rp_get(k, 5), rp_get(k, 6))
    ret
  end
  if kind == OP_WALL
    sc_lay(fb)
    ret
  end
  if kind == OP_GLASS
    glass_body(fb)
    ret
  end
  if kind == OP_IMG
    v = rp_get(k, 1)
    img_cpu(rp_get(k, 0), sar(v, 32), sar(v << 32, 32), rp_get(k, 2) >> 16, rp_get(k, 2) & 0xffff, rp_get(k, 3))
    ret
  end
  if kind == OP_SHADOW
    rp_unbox(k, 0)
    shadow_cpu(fb, rp_get(k, 5), rp_get(k, 6), rp_get(k, 7))
    ret
  end
  if kind == OP_TINT
    tint_cpu(fb, rp_get(k, 0), rp_get(k, 1))
    ret
  end
  if kind == OP_SEG
    ic_seg_cpu(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2))
    ret
  end
  if kind == OP_RING
    rp_unbox(k, 0)
    ring_cpu(rp_get(k, 5))
    ret
  end
  if kind == OP_SNAP
    snap_cpu()
    ret
  end
  if kind == OP_BLEND
    blend_cpu(rp_get(k, 0))
    ret
  end
  if kind == OP_GRADE
    lc_grade_cpu(fb)
    ret
  end
  if kind == OP_FADE
    xfade_cpu(rp_get(k, 0))
    ret
  end
  if kind == OP_POST
    post_cpu(fb, rp_get(k, 0))
    ret
  end
  if kind == OP_HALO
    rp_unbox(k, 0)
    halo_cpu(rp_get(k, 5), rp_get(k, 6), rp_get(k, 7))
    ret
  end
  if kind == OP_GRAD
    rp_unbox(k, 0)
    grad_cpu(rp_get(k, 5), rp_get(k, 6), rp_get(k, 7))
    ret
  end
  if kind == OP_STONE
    fx_rect(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), rp_get(k, 3), rp_get(k, 4))
    theme_stone(fb, rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), rp_get(k, 3))
    ret
  end
  if kind == OP_SPARK
    d = static RPD
    at = rp_get(k, 5)
    n = (rp_get(k, 3) >> 40) * 8
    at = at * 8
    d = slice d at n
    spark_cpu(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), d, rp_get(k, 3))
    ret
  end
  if kind == OP_SHEET
    v = rp_get(k, 1)
    sh_cpu(rp_get(k, 0), sar(v, 32), sar(v << 32, 32), rp_get(k, 2), rp_get(k, 3))
  end
endfn
fn rp_whole k:i64 kind:i64
  if kind == OP_THUMB
    r = thumb_draw(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2))
    ret
  end
  if kind == OP_ART
    art(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), rp_get(k, 3), rp_get(k, 4))
    ret
  end
  if kind == OP_WIN
    th_draw(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), rp_get(k, 3), rp_get(k, 4))
    ret
  end
  if kind == OP_TILE
    tl_blit(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), rp_get(k, 3), rp_get(k, 4), rp_get(k, 5))
    ret
  end
  if kind == OP_PIX
    pix_paint(rp_get(k, 0), rp_get(k, 1), rp_get(k, 2), rp_get(k, 3), rp_get(k, 4))
  end
endfn

; paint what is noted: the tiles that are not as in the last picture, or all of them
fn rp_paint all:i64
  s = static RPST
  h = static RPH
  p = static RPP
  z = static RPL
  bad = static RPV
  fresh = static RPNW
  if all != 0
    rp_full()
  else
    nc = gget(G_W) + 31 >> 5
    nr = gget(G_H) + 31 >> 5
    for r 0 RP_ROWS
      m = bad.u64[r]
      if r < nr
        q = r * RP_COLS
        for i 0 nc
          if h.u64[q + i] != p.u64[q + i]
            m |= 1 << i
          end
        end
      end
      z.u64[r] = m
    end
  end
  n = 0
  for r 0 RP_ROWS
    n = n + sc_bits(z.u64[r])
    bad.u64[r] = 0
    if s.u64[15] == 0
      fresh.u64[r] = 0
    end
    fresh.u64[r] = fresh.u64[r] | z.u64[r]
  end
  for i 0 RP_T
    p.u64[i] = h.u64[i]
  end
  s.u64[15] = 1
  s.u64[5] = n
  s.u64[6] = s.u64[6] + 1
  s.u64[7] = s.u64[7] + n
  if n == 0
    s.u64[12] = s.u64[12] + 1
    s.u64[0] = 0
    ret
  end
  rp_run()
endfn
; for what brings the frame to the screen (boot/hw.p, boot/fwfb.p): may row y be another than it has? And: it has them all now
fn rp_row y:i64 -> i64
  if rps(15) == 0
    ret 1
  end
  f = static RPNW
  ret f.u64[y >> 5]
endfn
fn rp_shown
  rps_set(15, 0)
endfn
fn rp_end
  s = static RPST
  if s.u64[0] == 0
    ret
  end
  all = s.u64[3]
  s.u64[3] = 0
  rp_paint(all)
  s.u64[0] = 0
endfn

; the frame as it stands now, in this box, for code that has to look at it (ground.p). What is there now is not what the finished
; picture shows, so these tiles are painted again at the end
fn rp_show x:i64 y:i64 w:i64 h:i64
  z = static RPL
  bad = static RPV
  c0 = imax(x, 0) >> 5
  c1 = imin(x + w, gget(G_W)) + 31 >> 5
  r0 = imax(y, 0) >> 5
  r1 = imin(y + h, gget(G_H)) + 31 >> 5
  for r 0 RP_ROWS
    m = 0
    if r >= r0
      if r < r1
        if c1 > c0
          m = (1 << c1) - (1 << c0)
        end
      end
    end
    z.u64[r] = m
    bad.u64[r] = bad.u64[r] | m
  end
  rp_run()
  rps_set(0, 1)
endfn
; the number of what stands in a box now
fn rp_sum x:i64 y:i64 w:i64 h:i64 -> i64
  t = static RPH
  c0 = imax(x, 0) >> 5
  c1 = imin(x + w, gget(G_W)) + 31 >> 5
  r0 = imax(y, 0) >> 5
  r1 = imin(y + h, gget(G_H)) + 31 >> 5
  n = 1
  r = r0
  while r < r1
    c = c0
    while c < c1
      n = rp_mix(n, t.u64[r * RP_COLS + c])
      c += 1
    end
    r += 1
  end
  ret n
endfn
; what the box was measured to be when the same stood in it: 1 and the ground is set, or 0
fn rp_known n:i64 at:i64 -> i64
  g = static RPGD
  for i 0 8
    if g.u64[i * 4] == n
      if g.u64[i * 4 + 1] == at
        gnd_set(g.u64[i * 4 + 2], g.u64[i * 4 + 3])
        ret 1
      end
    end
  end
  ret 0
endfn
fn rp_learn n:i64 at:i64
  g = static RPGD
  i = (rps(11) & 7) * 4
  rps_set(11, rps(11) + 1)
  g.u64[i] = n
  g.u64[i + 1] = at
  g.u64[i + 2] = gnd_lo()
  g.u64[i + 3] = gnd_hi()
endfn

; the last picture once more from its list, all of it: for tests/test_part.py, which compares
fn rp_again
  if rps(3) != 0
    ret
  end
  rp_full()
  rp_run()
endfn
