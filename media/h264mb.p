; media/h264mb.p: the blocks of an H.264 slice (see media/h264.p): both ways its numbers are packed (CAVLC and CABAC), what kind each block of
; 16 x 16 is, where its pictures come from and the values left over. h2_slicedata reads a slice block by block and hands each to
; media/h264px.p. What the blocks around need to know stands in grids of small blocks (4 x 4), one for the whole picture; the grids of
; the second list of pictures follow those of the first 131072 further on.
; the values of a block: 16 blocks of 16 (or 4 of 64), then 4 and 4 of the colours at 256 and 320, then the DC values: 384, 400, 404
static H2CF 3328
; the contexts of the arithmetic coder
static H2CX 1024
; how many values each small block holds; the colours' (2 x 2 a block) at 131072 and 196608
static H2NZ 262144
; how a small block that stands alone is made
static H2IP 131072
; vectors (x low, y high, 16 bits each), the picture in the list + 1 (0 none), the same picture's place + 1, whether the number of the
; picture was above 0, and how far the vector was from the guess
static H2MV 1048576
static H2RI 262144
static H2RP 262144
static H2RC 262144
static H2MD 524288
; for the picture kept: the vectors and pictures of its small blocks, for the blocks of later pictures without vectors of their own
static H2CM 5600000
static H2CP 1400000
static H2PV 128
static H2SB 64

; ---------------------------------------------------------------- the arithmetic coder
fn h2_refill
  s = static H2S
  b = static H2B
  p = s.u64[HK_CB]
  v = s.u64[HK_CV]
  v = (v << 32) | (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3]
  s.u64[HK_CV] = v
  s.u64[HK_CK] = s.u64[HK_CK] + 32
  if p * 8 > s.u64[HK_BN] + 128
    s.u64[HK_ERR] = 1
  else
    s.u64[HK_CB] = p + 4
  end
endfn

; the coder starts at byte p
fn h2_cstart p:i64
  s = static H2S
  b = static H2B
  s.u64[HK_CV] = (b[p] << 8) | b[p + 1]
  s.u64[HK_CK] = 7
  s.u64[HK_CR] = 510
  s.u64[HK_CB] = p + 2
  h2_refill()
endfn

fn h2_cinit
  s = static H2S
  t = static H2CX
  i = static H2TCI
  o = s.u64[HK_CINI] * 920
  qp = s.u64[HK_QP]
  for c 0 460
    m = i[o + c * 2]
    n = i[o + c * 2 + 1]
    if m >= 128
      m -= 256
    end
    if n >= 128
      n -= 256
    end
    v = clamp(sar(m * qp, 4) + n, 1, 126)
    if v <= 63
      t[c] = 2 * (63 - v)
    else
      t[c] = 2 * (v - 64) + 1
    end
  end
endfn

; the next bit in context c
fn h2_cb c:i64 -> i64
  s = static H2S
  t = static H2CX
  l = static H2TL
  st = t[c]
  r = s.u64[HK_CR]
  k = s.u64[HK_CK]
  v = s.u64[HK_CV]
  a = l[((r & 0xc0) << 1) | st]
  r -= a
  x = r << k
  bit = st & 1
  if v < x
    t[c] = l[512 + st]
    if r < 256
      r = r << 1
      k -= 1
    end
  else
    s.u64[HK_CV] = v - x
    n = l[768 + a]
    r = a << n
    k -= n
    t[c] = l[640 + st]
    bit = bit ^ 1
  end
  s.u64[HK_CR] = r
  s.u64[HK_CK] = k
  if k < 8
    h2_refill()
  end
  ret bit
endfn

; a bit without a context
fn h2_cby -> i64
  s = static H2S
  k = s.u64[HK_CK] - 1
  s.u64[HK_CK] = k
  x = s.u64[HK_CR] << k
  v = s.u64[HK_CV]
  bit = 0
  if v >= x
    s.u64[HK_CV] = v - x
    bit = 1
  end
  if k < 8
    h2_refill()
  end
  ret bit
endfn

; is this the end
fn h2_cterm -> i64
  s = static H2S
  r = s.u64[HK_CR] - 2
  k = s.u64[HK_CK]
  if s.u64[HK_CV] >= r << k
    s.u64[HK_CR] = r
    ret 1
  end
  if r < 256
    r = r << 1
    k -= 1
  end
  s.u64[HK_CR] = r
  s.u64[HK_CK] = k
  if k < 8
    h2_refill()
  end
  ret 0
endfn

; ---------------------------------------------------------------- the blocks around
fn h2_m mb:i64 k:i64 -> i64
  t = static H2MB
  ret t[mb * 16 + k]
endfn

fn h2_ms mb:i64 k:i64 v:i64
  t = static H2MB
  t[mb * 16 + k] = v
endfn

; may a block that stands alone lean on block mb
fn h2_iok mb:i64 -> i64
  s = static H2S
  if s.u64[HK_CIP] != 0
    if h2_m(mb, HB_TY) > HT_PCM
      ret 0
    end
  end
  ret 1
endfn

; block mb is the one being read
fn h2_at mb:i64
  s = static H2S
  ms = static H2MS
  w = s.u64[HK_MW]
  x = mb % w
  y = mb / w
  n = s.u64[HK_SN]
  s.u64[HK_MB] = mb
  s.u64[HK_MX] = x
  s.u64[HK_MY] = y
  s.u64[HK_G] = y * 4 * s.u64[HK_GW] + x * 4
  l = 0
  t = 0
  tr = 0
  tl = 0
  if x > 0
    if ms.u16[mb - 1] == n
      l = 1
    end
  end
  if y > 0
    if ms.u16[mb - w] == n
      t = 1
    end
    if x > 0
      if ms.u16[mb - w - 1] == n
        tl = 1
      end
    end
    if x + 1 < w
      if ms.u16[mb - w + 1] == n
        tr = 1
      end
    end
  end
  s.u64[HK_AL] = l
  s.u64[HK_AT] = t
  s.u64[HK_ATR] = tr
  s.u64[HK_ATL] = tl
  if s.u64[HK_CIP] != 0
    if l != 0
      l = h2_iok(mb - 1)
    end
    if t != 0
      t = h2_iok(mb - w)
    end
    if tr != 0
      tr = h2_iok(mb - w + 1)
    end
    if tl != 0
      tl = h2_iok(mb - w - 1)
    end
  end
  s.u64[HK_IL] = l
  s.u64[HK_IT] = t
  s.u64[HK_ITR] = tr
  s.u64[HK_ITL] = tl
endfn

; the sixteen numbers of this block in a grid of bytes
fn h2_all g:buf o:i64 v:i64
  s = static H2S
  a = (s.u64[HK_G] + o) >> 2
  w = s.u64[HK_GW] >> 2
  v = v * 0x01010101
  g.u32[a] = v
  g.u32[a + w] = v
  g.u32[a + 2 * w] = v
  g.u32[a + 3 * w] = v
endfn

; ---------------------------------------------------------------- vectors
; a part of the block: the vector v in list l for w x h small blocks from bx by on
fn h2_putmv l:i64 bx:i64 by:i64 wh:i64 v:i64
  s = static H2S
  m = static H2MV
  gw = s.u64[HK_GW]
  a = s.u64[HK_G] + by * gw + bx + l * 131072
  w = wh >> 4
  h = wh & 15
  for y 0 h
    for x 0 w
      m.u32[a + x] = v
    end
    a += gw
  end
endfn

fn h2_putref l:i64 bx:i64 by:i64 wh:i64 r:i64
  s = static H2S
  i = static H2RI
  p = static H2RP
  t = static H2RL
  gw = s.u64[HK_GW]
  a = s.u64[HK_G] + by * gw + bx + l * 131072
  w = wh >> 4
  h = wh & 15
  f = 0
  if r >= 0
    f = t.u64[l * 64 + r] + 1
  end
  r += 1
  for y 0 h
    for x 0 w
      i[a + x] = r
      p[a + x] = f
    end
    a += gw
  end
endfn

; does the small block x1 y1 come before x0 y0 in the order they are read in
fn h2_before x1:i64 y1:i64 x0:i64 y0:i64 -> i64
  a = (x1 & 1) | ((y1 & 1) << 1) | ((x1 & 2) << 1) | ((y1 & 2) << 2)
  b = (x0 & 1) | ((y0 & 1) << 1) | ((x0 & 2) << 1) | ((y0 & 2) << 2)
  if a < b
    ret 1
  end
  ret 0
endfn

; the blocks left, above and above right (else above left) of a part w small blocks wide: their pictures (-1 another list or none, -2 not
; there) and vectors
fn h2_around l:i64 bx:i64 by:i64 w:i64
  s = static H2S
  m = static H2MV
  r = static H2RI
  gw = s.u64[HK_GW]
  g = s.u64[HK_G] + by * gw + bx + l * 131072
  ra = 0 - 2
  ma = 0
  a = 1
  if bx == 0
    a = s.u64[HK_AL]
  end
  if a != 0
    ra = r[g - 1] - 1
    ma = m.u32[g - 1]
  end
  s.u64[HK_RA] = ra
  s.u64[HK_MA] = ma
  ra = 0 - 2
  ma = 0
  a = 1
  if by == 0
    a = s.u64[HK_AT]
  end
  if a != 0
    ra = r[g - gw] - 1
    ma = m.u32[g - gw]
  end
  s.u64[HK_RB] = ra
  s.u64[HK_MVB] = ma
  x = bx + w
  a = 0
  if by == 0
    if x < 4
      a = s.u64[HK_AT]
    else
      a = s.u64[HK_ATR]
    end
  else
    if x < 4
      ; in this block: only when it comes earlier in the order of the small blocks
      a = h2_before(x, by - 1, bx, by)
    end
  end
  c = g - gw + w
  if a == 0
    c = g - gw - 1
    a = 1
    if by == 0
      if bx == 0
        a = s.u64[HK_ATL]
      else
        a = s.u64[HK_AT]
      end
    else
      if bx == 0
        a = s.u64[HK_AL]
      end
    end
  end
  ra = 0 - 2
  ma = 0
  if a != 0
    ra = r[c] - 1
    ma = m.u32[c]
  end
  s.u64[HK_RC] = ra
  s.u64[HK_MC] = ma
endfn

fn h2_med a:i64 b:i64 c:i64 -> i64
  if a > b
    t = a
    a = b
    b = t
  end
  if c <= a
    ret a
  end
  if c >= b
    ret b
  end
  ret c
endfn

fn h2_x v:i64 -> i64
  ret ((v & 0xffff) ^ 0x8000) - 0x8000
endfn

fn h2_y v:i64 -> i64
  ret (((v >> 16) & 0xffff) ^ 0x8000) - 0x8000
endfn

fn h2_pack x:i64 y:i64 -> i64
  ret (x & 0xffff) | ((y & 0xffff) << 16)
endfn

; the guess from the neighbours h2_around found, for picture ref
fn h2_guess ref1:i64 -> i64
  s = static H2S
  ra = s.u64[HK_RA]
  rb = s.u64[HK_RB]
  rc = s.u64[HK_RC]
  if rb == 0 - 2
    if rc == 0 - 2
      if ra != 0 - 2
        ret s.u64[HK_MA]
      end
    end
  end
  n = 0
  v = 0
  if ra == ref1
    n += 1
    v = s.u64[HK_MA]
  end
  if rb == ref1
    n += 1
    v = s.u64[HK_MVB]
  end
  if rc == ref1
    n += 1
    v = s.u64[HK_MC]
  end
  if n == 1
    ret v
  end
  a = s.u64[HK_MA]
  b = s.u64[HK_MVB]
  c = s.u64[HK_MC]
  ret h2_pack(h2_med(h2_x(a), h2_x(b), h2_x(c)), h2_med(h2_y(a), h2_y(b), h2_y(c)))
endfn

; the guess for a part: how 1 and 2 the upper and lower half, 3 and 4 the left and right half, 0 any other
fn h2_mvp l:i64 ref1:i64 bx:i64 by:i64 w:i64 how:i64 -> i64
  s = static H2S
  h2_around(l, bx, by, w)
  if how == 1
    if s.u64[HK_RB] == ref1
      ret s.u64[HK_MVB]
    end
  end
  if how == 2
    if s.u64[HK_RA] == ref1
      ret s.u64[HK_MA]
    end
  end
  if how == 3
    if s.u64[HK_RA] == ref1
      ret s.u64[HK_MA]
    end
  end
  if how == 4
    if s.u64[HK_RC] == ref1
      ret s.u64[HK_MC]
    end
  end
  ret h2_guess(ref1)
endfn

; one half of how far a vector is from its guess: base 40 across, 47 down; a: the same of the neighbours together
fn h2_cmvd base:i64 a:i64 -> i64
  c = base
  if a > 2
    c += 1
  end
  if a > 32
    c += 1
  end
  if h2_cb(c) == 0
    ret 0
  end
  v = 1
  c = base + 3
  while v < 9
    if h2_cb(c) == 0
      break
    end
    if v < 4
      c += 1
    end
    v += 1
  end
  if v >= 9
    k = 3
    while h2_cby() != 0
      v += 1 << k
      k += 1
      if k > 16
        h2_err()
        ret 0
      end
    end
    while k > 0
      k -= 1
      v += h2_cby() << k
    end
  end
  if h2_cby() != 0
    ret 0 - v
  end
  ret v
endfn

; read the vector of a part and put it down
fn h2_readmv l:i64 bx:i64 by:i64 wh:i64 how:i64
  s = static H2S
  r = static H2RI
  d = static H2MD
  gw = s.u64[HK_GW]
  g = s.u64[HK_G] + by * gw + bx + l * 131072
  w = wh >> 4
  h = wh & 15
  p = h2_mvp(l, r[g] - 1, bx, by, w, how)
  dx = 0
  dy = 0
  if s.u64[HK_CABAC] != 0
    a = 0
    b = 0
    k = bx
    if k == 0
      k = s.u64[HK_AL]
    end
    if k != 0
      v = d.u16[g - 1]
      a = v & 255
      b = v >> 8
    end
    k = by
    if k == 0
      k = s.u64[HK_AT]
    end
    if k != 0
      v = d.u16[g - gw]
      a += v & 255
      b += v >> 8
    end
    dx = h2_cmvd(40, a)
    dy = h2_cmvd(47, b)
    a = dx
    if a < 0
      a = 0 - a
    end
    b = dy
    if b < 0
      b = 0 - b
    end
    v = imin(a, 70) | (imin(b, 70) << 8)
    for y 0 h
      for x 0 w
        d.u16[g + x] = v
      end
      g += gw
    end
  else
    dx = h2_se()
    dy = h2_se()
  end
  h2_putmv(l, bx, by, wh, h2_pack(h2_x(p) + dx, h2_y(p) + dy))
endfn

; the number of the picture a part leans on, for the 8 x 8 at bx by (0 or 2)
fn h2_readref l:i64 bx:i64 by:i64 -> i64
  s = static H2S
  n = s.u64[HK_N0 + l]
  if n <= 1
    ret 0
  end
  v = 0
  if s.u64[HK_CABAC] != 0
    r = static H2RC
    gw = s.u64[HK_GW]
    g = s.u64[HK_G] + by * gw + bx + l * 131072
    c = 0
    k = bx
    if k == 0
      k = s.u64[HK_AL]
    end
    if k != 0
      c = r[g - 1]
    end
    k = by
    if k == 0
      k = s.u64[HK_AT]
    end
    if k != 0
      c += 2 * r[g - gw]
    end
    while h2_cb(54 + c) != 0
      v += 1
      c = (c >> 2) + 4
      if v >= 32
        break
      end
    end
  else
    if n == 2
      v = h2_bits(1) ^ 1
    else
      v = h2_ue()
    end
  end
  if v >= n
    h2_err()
    ret 0
  end
  ret v
endfn

; ---------------------------------------------------------------- blocks without vectors of their own
; the four 8 x 8 (or those in `mask`) get vectors from the neighbours or from the picture before; 1 when all are alike
fn h2_direct mask:i64 -> i64
  s = static H2S
  cm = static H2CM
  cp = static H2CP
  gw = s.u64[HK_GW]
  g = s.u64[HK_G]
  col = s.u64[HK_COLS]
  base = col * s.u64[HK_MBS] * 16 + g
  d8 = s.u64[HK_D8]
  one = 1
  if s.u64[HK_SDIR] != 0
    r0 = 0
    r1 = 0
    v0 = 0
    v1 = 0
    for l 0 2
      h2_around(l, 0, 0, 4)
      r = s.u64[HK_RA]
      k = s.u64[HK_RB]
      if k >= 0
        if r < 0
          r = k
        end
        r = imin(r, k)
      end
      k = s.u64[HK_RC]
      if k >= 0
        if r < 0
          r = k
        end
        r = imin(r, k)
      end
      v = 0
      if r >= 0
        v = h2_guess(r)
      else
        r = 0 - 1
      end
      if l == 0
        r0 = r
        v0 = v
      else
        r1 = r
        v1 = v
      end
    end
    if r0 & r1 < 0
      r0 = 0
      r1 = 0
      v0 = 0
      v1 = 0
    end
    ; where the picture after stands still, so does this
    may = 0
    if s.u64[HK_COLSH] != 0
      if r0 == 0
        if v0 != 0
          may = 1
        end
      end
      if r1 == 0
        if v1 != 0
          may = 1
        end
      end
    end
    still = 0
    for q 0 4
      if (mask >> q) & 1 != 0
        bx = (q & 1) * 2
        by = (q >> 1) * 2
        h2_putref(0, bx, by, 34, r0)
        h2_putref(1, bx, by, 34, r1)
        h2_putmv(0, bx, by, 34, v0)
        h2_putmv(1, bx, by, 34, v1)
        if may != 0
          for i 0 4
            x = bx + (i & 1)
            y = by + (i >> 1)
            if d8 != 0
              x = (q & 1) * 3
              y = (q >> 1) * 3
            end
            z = 0
            a = base + y * gw + x
            if cp[a] & 128 != 0
              v = cm.u32[a]
              ; both halves of the vector between -1 and 1
              if ((v & 0xffff) + 1) & 0xffff <= 2
                if ((v >> 16) + 1) & 0xffff <= 2
                  z = 1
                end
              end
            end
            if z != 0
              still += 1
              wh = 17
              x = bx + (i & 1)
              y = by + (i >> 1)
              if d8 != 0
                wh = 34
                x = bx
                y = by
              end
              if r0 == 0
                h2_putmv(0, x, y, wh, 0)
              end
              if r1 == 0
                h2_putmv(1, x, y, wh, 0)
              end
              if d8 != 0
                still += 3
              end
            end
            if d8 != 0
              break
            end
          end
        end
      end
    end
    if still != 0
      if still != 16
        one = 0
      end
    end
    ret one
  end
  ; ---- from the times
  t = static H2IW
  l0 = static H2RL
  n0 = s.u64[HK_N0]
  fr = 0 - 1
  fv = 0
  for q 0 4
    if (mask >> q) & 1 != 0
      bx = (q & 1) * 2
      by = (q >> 1) * 2
      h2_putref(1, bx, by, 34, 0)
      for i 0 4
        x = bx + (i & 1)
        y = by + (i >> 1)
        if d8 != 0
          x = (q & 1) * 3
          y = (q >> 1) * 3
        end
        a = base + y * gw + x
        c = cp[a] & 127
        v = 0
        r = 0
        if c != 0
          v = cm.u32[a]
          k = 0
          while k < n0
            if l0.u64[k] == c - 1
              r = k
              break
            end
            k += 1
          end
        end
        d = t.u64[1024 + r]
        w0 = v
        w1 = 0
        if d != 9999
          mx = h2_x(v)
          my = h2_y(v)
          ax = sar(d * mx + 128, 8)
          ay = sar(d * my + 128, 8)
          w0 = h2_pack(ax, ay)
          w1 = h2_pack(ax - mx, ay - my)
        end
        if fr < 0
          fr = r
          fv = v
        end
        if fr != r
          one = 0
        end
        if fv != v
          one = 0
        end
        if d8 != 0
          h2_putref(0, bx, by, 34, r)
          h2_putmv(0, bx, by, 34, w0)
          h2_putmv(1, bx, by, 34, w1)
          break
        end
        x = bx + (i & 1)
        y = by + (i >> 1)
        h2_putref(0, x, y, 17, r)
        h2_putmv(0, x, y, 17, w0)
        h2_putmv(1, x, y, 17, w1)
      end
    end
  end
  ret one
endfn

; ---------------------------------------------------------------- the values left over
; CAVLC: a code of tree k
fn h2_vlc k:i64 -> i64
  t = static H2TT
  r = static H2TR
  v = h2_peek(16)
  node = r.u16[k]
  for i 0 16
    x = t.u16[node * 2 + ((v >> (15 - i)) & 1)]
    if x >= 0x8000
      h2_skip(i + 1)
      ret x & 0x7fff
    end
    if x == 0
      break
    end
    node = x
  end
  h2_err()
  ret 0
endfn

; up to nmax values: tree k says how many; they go to H2CF from co on in the order at sc, times the numbers at dq (-1: as they are; r: how
; many bits the product is above). Returns how many
fn h2_vres k:i64 co:i64 sc:i64 nmax:i64 dq:i64 r:i64 -> i64
  s = static H2S
  c = static H2CF
  z = static H2TSC
  q = static H2DQ
  lv = static H2PV
  x = h2_vlc(k)
  n = x >> 2
  t1 = x & 3
  if n == 0
    ret 0
  end
  if n > nmax
    h2_err()
    ret 0
  end
  sl = 0
  if n > 10
    if t1 < 3
      sl = 1
    end
  end
  for i 0 n
    if i < t1
      lv.u64[i] = 1 - 2 * h2_bits(1)
    else
      p = 0
      while h2_bits(1) == 0
        p += 1
        if p > 25
          h2_err()
          ret 0
        end
        if s.u64[HK_ERR] != 0
          ret 0
        end
      end
      a = imin(p, 15) << sl
      sz = sl
      if p == 14
        if sl == 0
          sz = 4
        end
      end
      if p >= 15
        sz = p - 3
      end
      if sz > 0
        a += h2_bits(sz)
      end
      if p >= 15
        if sl == 0
          a += 15
        end
      end
      if p >= 16
        a += (1 << (p - 3)) - 4096
      end
      if i == t1
        if t1 < 3
          a += 2
        end
      end
      v = (a + 2) >> 1
      m = v
      if a & 1 != 0
        v = 0 - ((a + 1) >> 1)
        m = 0 - v
      end
      lv.u64[i] = v
      if sl == 0
        sl = 1
      end
      if sl < 6
        if m > 3 << (sl - 1)
          sl += 1
        end
      end
    end
  end
  zl = 0
  if n < nmax
    if k == 4
      zl = h2_vlc(19 + n)
    else
      zl = h2_vlc(4 + n)
    end
  end
  i = n - 1 + zl
  if i >= nmax
    h2_err()
    ret 0
  end
  half = 0
  if r > 0
    half = 1 << (r - 1)
  end
  for j 0 n
    if i < 0
      h2_err()
      ret n
    end
    p = z[sc + i]
    v = lv.u64[j]
    if dq >= 0
      v = sar(v * q.u32[dq + p] + half, r)
    end
    c.u64[co + p] = v
    i -= 1
    if zl > 0
      if j < n - 1
        x = h2_vlc(22 + imin(zl, 7))
        zl -= x
        i -= x
      end
    end
  end
  ret n
endfn

; the tree for a small block by how many values the ones left and above hold; o: 0 the brightness, else where the colour's grid is
fn h2_vtree g:i64 bx:i64 by:i64 gw:i64 -> i64
  s = static H2S
  z = static H2NZ
  n = 0
  c = 0
  k = bx
  if k == 0
    k = s.u64[HK_AL]
  end
  if k != 0
    n = z[g - 1]
    c = 1
  end
  k = by
  if k == 0
    k = s.u64[HK_AT]
  end
  if k != 0
    n += z[g - gw]
    if c != 0
      n = (n + 1) >> 1
    end
  end
  if n < 2
    ret 0
  end
  if n < 4
    ret 1
  end
  if n < 8
    ret 2
  end
  ret 3
endfn

; CABAC: the values of a block of kind cat (0 DC and 1 the rest of a 16 x 16, 2 a 4 x 4, 3 DC and 4 the rest of a colour, 5 an 8 x 8), as
; h2_vres. inc: which context says whether there are any (-1: there are)
fn h2_cres cat:i64 inc:i64 co:i64 dq:i64 -> i64
  s = static H2S
  c = static H2CF
  z = static H2TSC
  q = static H2DQ
  t8 = static H2TS8
  ps = static H2PV
  if inc >= 0
    if h2_cb(85 + cat * 4 + inc) == 0
      ret 0
    end
  end
  sig = 105
  last = 166
  lev = 227
  nmax = 16
  sc = 0
  r = 4
  if cat == 1
    sig = 120
    last = 181
    lev = 237
    nmax = 15
    sc = 1
  end
  if cat == 2
    sig = 134
    last = 195
    lev = 247
  end
  if cat == 3
    sig = 149
    last = 210
    lev = 257
    nmax = 4
    sc = 16
  end
  if cat == 4
    sig = 152
    last = 213
    lev = 266
    nmax = 15
    sc = 1
  end
  if cat == 5
    sig = 402
    last = 417
    lev = 426
    nmax = 64
    sc = 64
    r = 6
  end
  ; ---- where they are
  n = 0
  i = 0
  m = nmax - 1
  while i < m
    a = i
    b = i
    if cat == 5
      a = t8[i]
      b = t8[64 + i]
    end
    if cat == 3
      a = imin(i, 2)
      b = a
    end
    if h2_cb(sig + a) != 0
      ps.u16[n] = i
      n += 1
      if h2_cb(last + b) != 0
        break
      end
    end
    i += 1
  end
  if i == m
    ps.u16[n] = i
    n += 1
  end
  ; ---- how large, from the last to the first
  node = 0
  half = (1 << r) >> 1
  j = n - 1
  while j >= 0
    a = node + 1
    if node >= 4
      a = 0
    end
    v = 1
    if h2_cb(lev + a) == 0
      if node < 3
        node += 1
      end
    else
      a = 5
      if node >= 4
        a = node + 2
      end
      if cat == 3
        a = imin(a, 8)
      end
      v = 2
      while v < 15
        if h2_cb(lev + a) == 0
          break
        end
        v += 1
      end
      if v >= 15
        k = 0
        while h2_cby() != 0
          k += 1
          if k > 20
            h2_err()
            ret n
          end
        end
        v = 1
        while k > 0
          v = v + v + h2_cby()
          k -= 1
        end
        v += 14
      end
      if node < 4
        node = 4
      else
        node = imin(node + 1, 7)
      end
    end
    if h2_cby() != 0
      v = 0 - v
    end
    p = z[sc + ps.u16[j]]
    if dq >= 0
      v = sar(v * q.u32[dq + p] + half, r)
    end
    c.u64[co + p] = v
    j -= 1
  end
  ret n
endfn

; which context says whether a small block holds values
fn h2_cinc g:i64 bx:i64 by:i64 gw:i64 intra:i64 -> i64
  s = static H2S
  z = static H2NZ
  a = intra
  k = bx
  if k == 0
    k = s.u64[HK_AL]
  end
  if k != 0
    a = 0
    if z[g - 1] != 0
      a = 1
    end
  end
  b = intra
  k = by
  if k == 0
    k = s.u64[HK_AT]
  end
  if k != 0
    b = 0
    if z[g - gw] != 0
      b = 1
    end
  end
  ret a + 2 * b
endfn

; the same for the DC block b (0 brightness, 1 and 2 the colours)
fn h2_cdc b:i64 intra:i64 -> i64
  s = static H2S
  mb = s.u64[HK_MB]
  a = intra
  if s.u64[HK_AL] != 0
    a = (h2_m(mb - 1, HB_DC) >> b) & 1
  end
  c = intra
  if s.u64[HK_AT] != 0
    c = (h2_m(mb - s.u64[HK_MW], HB_DC) >> b) & 1
  end
  ret a + 2 * c
endfn

; all the values of this block. t: what it is
fn h2_residual t:i64 cbp:i64 t8:i64
  s = static H2S
  z = static H2NZ
  mb = s.u64[HK_MB]
  gw = s.u64[HK_GW]
  g = s.u64[HK_G]
  ca = s.u64[HK_CABAC]
  qp = s.u64[HK_QP]
  intra = 0
  mat = 3
  if t <= HT_PCM
    intra = 1
    mat = 0
  end
  dc = 0
  dq = (mat * 52 + qp) * 16
  if t == HT_I16
    n = 0
    if ca != 0
      n = h2_cres(0, h2_cdc(0, 1), 384, 0 - 1)
    else
      n = h2_vres(h2_vtree(g, 0, 0, gw), 384, 0, 16, 0 - 1, 0)
    end
    if n != 0
      dc = 1
    end
  end
  for q 0 4
    if (cbp >> q) & 1 != 0
      qx = (q & 1) * 2
      qy = (q >> 1) * 2
      if t8 != 0
        d8 = 4992 + ((mat / 3) * 52 + qp) * 64
        a = g + qy * gw + qx
        if ca != 0
          n = h2_cres(5, 0 - 1, q * 64, d8)
          z[a] = n
          z[a + 1] = n
          z[a + gw] = n
          z[a + gw + 1] = n
        else
          for i 0 4
            bx = qx + (i & 1)
            by = qy + (i >> 1)
            a = g + by * gw + bx
            z[a] = h2_vres(h2_vtree(a, bx, by, gw), q * 64, 128 + i * 16, 16, d8, 6)
          end
        end
      else
        for i 0 4
          bx = qx + (i & 1)
          by = qy + (i >> 1)
          a = g + by * gw + bx
          co = (q * 4 + i) * 16
          n = 0
          if t == HT_I16
            if ca != 0
              n = h2_cres(1, h2_cinc(a, bx, by, gw, intra), co, dq)
            else
              n = h2_vres(h2_vtree(a, bx, by, gw), co, 1, 15, dq, 4)
            end
          else
            if ca != 0
              n = h2_cres(2, h2_cinc(a, bx, by, gw, intra), co, dq)
            else
              n = h2_vres(h2_vtree(a, bx, by, gw), co, 0, 16, dq, 4)
            end
          end
          z[a] = n
        end
      end
      if s.u64[HK_ERR] != 0
        ret
      end
    end
  end
  if cbp >> 4 != 0
    for c 0 2
      n = 0
      if ca != 0
        n = h2_cres(3, h2_cdc(1 + c, intra), 400 + c * 4, 0 - 1)
      else
        n = h2_vres(4, 400 + c * 4, 16, 4, 0 - 1, 0)
      end
      if n != 0
        dc = dc | (2 << c)
      end
    end
  end
  if cbp >> 4 == 2
    cw = gw / 2
    for c 0 2
      dq = ((mat + 1 + c) * 52 + s.u64[HK_QPC + c]) * 16
      cg = 131072 + c * 65536 + s.u64[HK_MY] * 2 * cw + s.u64[HK_MX] * 2
      for i 0 4
        bx = i & 1
        by = i >> 1
        a = cg + by * cw + bx
        co = 256 + c * 64 + i * 16
        if ca != 0
          z[a] = h2_cres(4, h2_cinc(a, bx, by, cw, intra), co, dq)
        else
          z[a] = h2_vres(h2_vtree(a, bx, by, cw), co, 1, 15, dq, 4)
        end
      end
    end
  end
  h2_ms(mb, HB_DC, dc)
endfn

fn h2_zeronz v:i64
  s = static H2S
  z = static H2NZ
  h2_all(z, 0, v)
  cw = s.u64[HK_GW] / 2
  a = (131072 + s.u64[HK_MY] * 2 * cw + s.u64[HK_MX] * 2) >> 1
  v = v * 0x0101
  z.u16[a] = v
  z.u16[a + cw / 2] = v
  z.u16[a + 32768] = v
  z.u16[a + 32768 + cw / 2] = v
endfn

; the quantisers of the colours for the brightness's
fn h2_setqp q:i64
  s = static H2S
  t = static H2TQC
  s.u64[HK_QP] = q
  s.u64[HK_QPC] = t[clamp(q + s.u64[HK_QOC], 0, 51)]
  s.u64[HK_QPR] = t[clamp(q + s.u64[HK_QOR], 0, 51)]
endfn

; what is the same for every block: its marks for the blocks to come and for the edge filter
fn h2_note t:i64 cbp:i64 t8:i64
  s = static H2S
  m = static H2MB
  ms = static H2MS
  mb = s.u64[HK_MB]
  o = mb * 16
  m[o] = t
  m[o + HB_CBP] = cbp
  m[o + HB_QP] = s.u64[HK_QP]
  m[o + HB_T8] = t8
  m[o + HB_CPM] = 0
  m[o + HB_DC] = 0
  m[o + HB_IDC] = s.u64[HK_IDC]
  m[o + HB_OA] = s.u64[HK_OA]
  m[o + HB_OB] = s.u64[HK_OB]
  m[o + HB_QC] = s.u64[HK_QPC]
  m[o + HB_QR] = s.u64[HK_QPR]
  ms.u16[mb] = s.u64[HK_SN]
endfn

; no vectors, no pictures: a block that stands alone
fn h2_alone
  s = static H2S
  r = static H2RI
  p = static H2RP
  h2_all(r, 0, 0)
  h2_all(r, 131072, 0)
  h2_all(p, 0, 0)
  h2_all(p, 131072, 0)
  h2_putmv(0, 0, 0, 68, 0)
  h2_putmv(1, 0, 0, 68, 0)
endfn

; nothing read for the numbers of the pictures and the vectors: what the arithmetic coder looks at around
fn h2_quiet
  s = static H2S
  c = static H2RC
  d = static H2MD
  gw = s.u64[HK_GW] >> 2
  h2_all(c, 0, 0)
  h2_all(c, 131072, 0)
  a = s.u64[HK_G] >> 2
  for i 0 4
    d.u64[a] = 0
    d.u64[a + 32768] = 0
    a += gw
  end
endfn

; ---------------------------------------------------------------- a block left out
fn h2_skipped
  s = static H2S
  ip = static H2IP
  b = s.u64[HK_STYPE]
  h2_zeronz(0)
  h2_all(ip, 0, 2)
  h2_quiet()
  s.u64[HK_LQD] = 0
  if b == 0
    h2_around(0, 0, 0, 4)
    v = 0
    ok = s.u64[HK_AL] & s.u64[HK_AT]
    if ok != 0
      if s.u64[HK_RA] == 0
        if s.u64[HK_MA] == 0
          ok = 0
        end
      end
      if s.u64[HK_RB] == 0
        if s.u64[HK_MVB] == 0
          ok = 0
        end
      end
    end
    if ok != 0
      v = h2_guess(0)
    end
    h2_putref(0, 0, 0, 68, 0)
    h2_putref(1, 0, 0, 68, 0 - 1)
    h2_putmv(0, 0, 0, 68, v)
    h2_putmv(1, 0, 0, 68, 0)
    h2_note(HT_PSKIP, 0, 0)
    h2_part(0, 0, 4, 4)
  else
    one = h2_direct(15)
    h2_note(HT_BSKIP, 0, 0)
    h2_dparts(15, one)
  end
endfn

; the dots of the 8 x 8 in mask that have no vectors of their own
fn h2_dparts mask:i64 one:i64
  s = static H2S
  if mask == 15
    if one != 0
      h2_part(0, 0, 4, 4)
      ret
    end
  end
  for q 0 4
    if (mask >> q) & 1 != 0
      bx = (q & 1) * 2
      by = (q >> 1) * 2
      if s.u64[HK_D8] != 0
        h2_part(bx, by, 2, 2)
      else
        if h2_alike(bx, by) != 0
          h2_part(bx, by, 2, 2)
        else
          h2_part(bx, by, 1, 1)
          h2_part(bx + 1, by, 1, 1)
          h2_part(bx, by + 1, 1, 1)
          h2_part(bx + 1, by + 1, 1, 1)
        end
      end
    end
  end
endfn

fn h2_alike bx:i64 by:i64 -> i64
  s = static H2S
  m = static H2MV
  r = static H2RI
  gw = s.u64[HK_GW]
  a = s.u64[HK_G] + by * gw + bx
  for l 0 2
    v = m.u32[a]
    if m.u32[a + 1] != v
      ret 0
    end
    if m.u32[a + gw] != v
      ret 0
    end
    if m.u32[a + gw + 1] != v
      ret 0
    end
    v = r[a]
    if r[a + 1] != v
      ret 0
    end
    if r[a + gw] != v
      ret 0
    end
    if r[a + gw + 1] != v
      ret 0
    end
    a += 131072
  end
  ret 1
endfn

; ---------------------------------------------------------------- what a block is
; a block that stands alone, as CABAC says it from context c on; first: in a picture of such blocks only
fn h2_citype c:i64 first:i64 -> i64
  s = static H2S
  if first != 0
    k = 0
    if s.u64[HK_AL] != 0
      if h2_m(s.u64[HK_MB] - 1, HB_TY) > HT_I8
        k += 1
      end
    end
    if s.u64[HK_AT] != 0
      if h2_m(s.u64[HK_MB] - s.u64[HK_MW], HB_TY) > HT_I8
        k += 1
      end
    end
    if h2_cb(c + k) == 0
      ret 0
    end
    c += 2
  else
    if h2_cb(c) == 0
      ret 0
    end
  end
  if h2_cterm() != 0
    ret 25
  end
  t = 1 + 12 * h2_cb(c + 1)
  if h2_cb(c + 2) != 0
    t += 4 + 4 * h2_cb(c + 2 + first)
  end
  t += 2 * h2_cb(c + 3 + first)
  t += h2_cb(c + 3 + 2 * first)
  ret t
endfn

fn h2_cptype -> i64
  if h2_cb(14) == 0
    if h2_cb(15) == 0
      ret 3 * h2_cb(16)
    end
    ret 2 - h2_cb(17)
  end
  ret 5 + h2_citype(17, 0)
endfn

fn h2_cbtype -> i64
  s = static H2S
  k = 27
  if s.u64[HK_AL] != 0
    if h2_m(s.u64[HK_MB] - 1, HB_TY) < HT_BDIR
      k += 1
    end
  end
  if s.u64[HK_AT] != 0
    if h2_m(s.u64[HK_MB] - s.u64[HK_MW], HB_TY) < HT_BDIR
      k += 1
    end
  end
  if h2_cb(k) == 0
    ret 0
  end
  if h2_cb(30) == 0
    ret 1 + h2_cb(32)
  end
  b = h2_cb(31) << 3
  b += h2_cb(32) << 2
  b += h2_cb(32) << 1
  b += h2_cb(32)
  if b < 8
    ret b + 3
  end
  if b == 13
    ret 23 + h2_citype(32, 0)
  end
  if b == 14
    ret 11
  end
  if b == 15
    ret 22
  end
  b = (b << 1) | h2_cb(32)
  ret b - 4
endfn

fn h2_csub b:i64 -> i64
  if b == 0
    if h2_cb(21) != 0
      ret 0
    end
    if h2_cb(22) == 0
      ret 1
    end
    if h2_cb(23) != 0
      ret 2
    end
    ret 3
  end
  if h2_cb(36) == 0
    ret 0
  end
  if h2_cb(37) == 0
    ret 1 + h2_cb(39)
  end
  t = 3
  if h2_cb(38) != 0
    if h2_cb(39) != 0
      ret 11 + h2_cb(39)
    end
    t += 4
  end
  t += 2 * h2_cb(39)
  t += h2_cb(39)
  ret t
endfn

; which of the 8 x 8 and colours hold values
fn h2_ccbp -> i64
  s = static H2S
  mb = s.u64[HK_MB]
  l = 47
  if s.u64[HK_AL] != 0
    l = h2_m(mb - 1, HB_CBP)
  end
  t = 47
  if s.u64[HK_AT] != 0
    t = h2_m(mb - s.u64[HK_MW], HB_CBP)
  end
  b = h2_cb(73 + (((l >> 1) & 1) ^ 1) + 2 * (((t >> 2) & 1) ^ 1))
  b = b | (h2_cb(73 + ((b & 1) ^ 1) + 2 * (((t >> 3) & 1) ^ 1)) << 1)
  b = b | (h2_cb(73 + (((l >> 3) & 1) ^ 1) + 2 * ((b & 1) ^ 1)) << 2)
  b = b | (h2_cb(73 + (((b >> 2) & 1) ^ 1) + 2 * (((b >> 1) & 1) ^ 1)) << 3)
  if h2_sg(s.u64[HK_SPS] - 1, SP_MONO) != 0
    ret b
  end
  l = l >> 4
  t = t >> 4
  if s.u64[HK_AL] == 0
    l = 0
  end
  if s.u64[HK_AT] == 0
    t = 0
  end
  k = 0
  if l != 0
    k = 1
  end
  if t != 0
    k += 2
  end
  if h2_cb(77 + k) == 0
    ret b
  end
  k = 4
  if l == 2
    k += 1
  end
  if t == 2
    k += 2
  end
  ret b | ((1 + h2_cb(77 + k)) << 4)
endfn

; the step of the quantiser
fn h2_dqp
  s = static H2S
  d = 0
  if s.u64[HK_CABAC] != 0
    c = 0
    if s.u64[HK_LQD] != 0
      c = 1
    end
    v = 0
    while h2_cb(60 + c) != 0
      c = 2 + (c >> 1)
      v += 1
      if v > 104
        h2_err()
        ret
      end
    end
    d = (v + 1) >> 1
    if v & 1 == 0
      d = 0 - d
    end
  else
    d = h2_se()
  end
  s.u64[HK_LQD] = d
  if d < 0 - 26
    h2_err()
    ret
  end
  if d > 26
    h2_err()
    ret
  end
  h2_setqp((s.u64[HK_QP] + d + 52) % 52)
endfn

; how the small blocks of a block that stands alone are made: n 1 for 4 x 4, 2 for 8 x 8
fn h2_imodes n:i64
  s = static H2S
  ip = static H2IP
  gw = s.u64[HK_GW]
  g = s.u64[HK_G]
  ca = s.u64[HK_CABAC]
  k = 16 / (n * n)
  for i 0 k
    bx = 0
    by = 0
    if n == 1
      bx = (i & 1) | ((i >> 1) & 2)
      by = ((i >> 1) & 1) | ((i >> 2) & 2)
    else
      bx = (i & 1) * 2
      by = (i >> 1) * 2
    end
    a = g + by * gw + bx
    l = 1
    if bx == 0
      l = s.u64[HK_IL]
    end
    t = 1
    if by == 0
      t = s.u64[HK_IT]
    end
    p = 2
    if l & t != 0
      p = imin(ip[a - 1], ip[a - gw])
    end
    if ca != 0
      if h2_cb(68) == 0
        m = h2_cb(69)
        m += 2 * h2_cb(69)
        m += 4 * h2_cb(69)
        if m >= p
          m += 1
        end
        p = m
      end
    else
      if h2_bits(1) == 0
        m = h2_bits(3)
        if m >= p
          m += 1
        end
        p = m
      end
    end
    ip[a] = p
    if n == 2
      ip[a + 1] = p
      ip[a + gw] = p
      ip[a + gw + 1] = p
    end
  end
endfn

fn h2_cmode -> i64
  s = static H2S
  if h2_sg(s.u64[HK_SPS] - 1, SP_MONO) != 0
    ret 0
  end
  if s.u64[HK_CABAC] == 0
    m = h2_ue()
    if m > 3
      h2_err()
      ret 0
    end
    ret m
  end
  mb = s.u64[HK_MB]
  k = 0
  if s.u64[HK_AL] != 0
    if h2_m(mb - 1, HB_CPM) != 0
      k = 1
    end
  end
  if s.u64[HK_AT] != 0
    if h2_m(mb - s.u64[HK_MW], HB_CPM) != 0
      k += 1
    end
  end
  if h2_cb(64 + k) == 0
    ret 0
  end
  if h2_cb(67) == 0
    ret 1
  end
  ret 2 + h2_cb(67)
endfn

; the dots as they are
fn h2_pcm
  s = static H2S
  b = static H2B
  f = static H2F
  p = 0
  if s.u64[HK_CABAC] != 0
    p = (s.u64[HK_CB] * 8 - s.u64[HK_CK] + 7) >> 3
  else
    p = (s.u64[HK_BP] + 7) >> 3
  end
  n = 384
  if h2_sg(s.u64[HK_SPS] - 1, SP_MONO) != 0
    n = 256
  end
  if (p + n) * 8 > s.u64[HK_BN] + 8
    h2_err()
    ret
  end
  lw = s.u64[HK_LW]
  a = s.u64[HK_CUR] * s.u64[HK_FSZ]
  o = a + s.u64[HK_MY] * 16 * lw + s.u64[HK_MX] * 16
  for y 0 16
    for x 0 16
      f[o + x] = b[p + x]
    end
    p += 16
    o += lw
  end
  if n == 384
    o = a + s.u64[HK_YSZ] + s.u64[HK_MY] * 4 * lw + s.u64[HK_MX] * 8
    for c 0 2
      q = o
      for y 0 8
        for x 0 8
          f[q + x] = b[p + x]
        end
        p += 8
        q += lw / 2
      end
      o += s.u64[HK_CSZ]
    end
  else
    h2_grey()
  end
  if s.u64[HK_CABAC] != 0
    h2_cstart(p)
  else
    s.u64[HK_BP] = imin(p * 8, s.u64[HK_BN])
  end
  h2_zeronz(16)
  q = s.u64[HK_QP]
  h2_setqp(0)
  h2_note(HT_PCM, 47, 0)
  h2_ms(s.u64[HK_MB], HB_DC, 7)
  h2_setqp(q)
  s.u64[HK_LQD] = 0
endfn

; ---------------------------------------------------------------- a block that stands alone; t as the standard counts them
fn h2_intra t:i64
  s = static H2S
  ip = static H2IP
  h2_alone()
  h2_quiet()
  if t == 25
    h2_all(ip, 0, 2)
    h2_pcm()
    ret
  end
  if t > 25
    h2_err()
    ret
  end
  h2_zeronz(0)
  ty = HT_I16
  t8 = 0
  cbp = 0
  if t == 0
    ty = HT_I4
    if s.u64[HK_PT8] != 0
      if s.u64[HK_CABAC] != 0
        t8 = h2_cb(399 + h2_t8ctx())
      else
        t8 = h2_bits(1)
      end
    end
    if t8 != 0
      ty = HT_I8
    end
    h2_imodes(1 + t8)
  else
    h2_all(ip, 0, 2)
    cbp = (((t - 1) / 4) % 3) << 4
    if t >= 13
      cbp += 15
    end
  end
  cm = h2_cmode()
  if t == 0
    if s.u64[HK_CABAC] != 0
      cbp = h2_ccbp()
    else
      cbp = h2_ue()
      if cbp > 47
        h2_err()
        ret
      end
      cb = static H2TCB
      if h2_sg(s.u64[HK_SPS] - 1, SP_MONO) != 0
        cbp = h2_monocbp(cbp, 0)
      else
        cbp = cb[cbp]
      end
    end
  end
  go = cbp
  if t != 0
    go = 1
  end
  if go != 0
    h2_dqp()
  else
    s.u64[HK_LQD] = 0
  end
  h2_note(ty, cbp, t8)
  h2_ms(s.u64[HK_MB], HB_CPM, cm)
  if go != 0
    h2_residual(ty, cbp, t8)
  end
  if s.u64[HK_ERR] != 0
    ret
  end
  h2_ipaint(ty, (t - 1) & 3, cm)
endfn

; without colours the 16 patterns have an order of their own
fn h2_monocbp v:i64 inter:i64 -> i64
  if v > 15
    h2_err()
    ret 0
  end
  if inter != 0
    ret (0x96edb7fca5384210 >> (v * 4)) & 15
  end
  ret (0x968421ca53edb70f >> (v * 4)) & 15
endfn

fn h2_t8ctx -> i64
  s = static H2S
  mb = s.u64[HK_MB]
  k = 0
  if s.u64[HK_AL] != 0
    k = h2_m(mb - 1, HB_T8)
  end
  if s.u64[HK_AT] != 0
    k += h2_m(mb - s.u64[HK_MW], HB_T8)
  end
  ret k
endfn

; ---------------------------------------------------------------- a block made from other pictures
; the pictures and vectors of a block in one or two parts: shape 0 whole, 1 upper and lower, 2 left and right; p0 and p1: which lists (bit
; 0 the first, bit 1 the second) each part uses
fn h2_parts shape:i64 p0:i64 p1:i64
  s = static H2S
  rc = static H2RC
  gw = s.u64[HK_GW]
  n = 2
  if shape == 0
    n = 1
  end
  h2_quiet()
  for what 0 2
    for l 0 2
      for i 0 n
        bx = 0
        by = 0
        wh = 68
        how = 0
        if shape == 1
          wh = 66
          by = i * 2
          how = 1 + i
        end
        if shape == 2
          wh = 36
          bx = i * 2
          how = 3 + i
        end
        p = p0
        if i == 1
          p = p1
        end
        use1 = (p >> l) & 1
        if what == 0
          r = 0 - 1
          if use1 != 0
            r = h2_readref(l, bx, by)
            if r > 0
              a = s.u64[HK_G] + by * gw + bx + l * 131072
              w = wh >> 4
              h = wh & 15
              for y 0 h
                for x 0 w
                  rc[a + x] = 1
                end
                a += gw
              end
            end
          end
          h2_putref(l, bx, by, wh, r)
        else
          if use1 != 0
            h2_readmv(l, bx, by, wh, how)
          else
            h2_putmv(l, bx, by, wh, 0)
          end
        end
      end
    end
  end
endfn

; four 8 x 8, each with a way of its own; ref0: they all lean on the first picture. Returns 1 when none is cut smaller
fn h2_eights ref0:i64 -> i64
  s = static H2S
  sb = static H2SB
  rc = static H2RC
  gw = s.u64[HK_GW]
  b = s.u64[HK_STYPE]
  whole = 1
  dir = 0
  h2_quiet()
  for q 0 4
    t = 0
    if s.u64[HK_CABAC] != 0
      t = h2_csub(b)
    else
      t = h2_ue()
    end
    if b == 0
      if t > 3
        h2_err()
        ret 0
      end
      sb.u64[q] = 1 | (t << 4)
      if t != 0
        whole = 0
      end
    else
      if t > 12
        h2_err()
        ret 0
      end
      if t == 0
        sb.u64[q] = 0
        dir = dir | (1 << q)
        if s.u64[HK_D8] == 0
          whole = 0
        end
      else
        ; lists and cut of each
        c = 0
        if t >= 4
          whole = 0
          c = 1
          if t >= 10
            c = 3
          else
            c = 1 + (t & 1)
          end
        end
        sb.u64[q] = h2_blists(t) | (c << 4)
      end
    end
  end
  if dir != 0
    x = h2_direct(dir)
  end
  sb.u64[4] = dir
  for l 0 2
    for q 0 4
      if (dir >> q) & 1 == 0
        bx = (q & 1) * 2
        by = (q >> 1) * 2
        r = 0 - 1
        if (sb.u64[q] >> l) & 1 != 0
          r = 0
          if ref0 == 0
            r = h2_readref(l, bx, by)
          end
          if r > 0
            a = s.u64[HK_G] + by * gw + bx + l * 131072
            rc[a] = 1
            rc[a + 1] = 1
            rc[a + gw] = 1
            rc[a + gw + 1] = 1
          end
        end
        h2_putref(l, bx, by, 34, r)
      end
    end
  end
  for l 0 2
    for q 0 4
      if (dir >> q) & 1 == 0
        bx = (q & 1) * 2
        by = (q >> 1) * 2
        c = sb.u64[q] >> 4
        if (sb.u64[q] >> l) & 1 != 0
          if c == 0
            h2_readmv(l, bx, by, 34, 0)
          end
          if c == 1
            h2_readmv(l, bx, by, 33, 0)
            h2_readmv(l, bx, by + 1, 33, 0)
          end
          if c == 2
            h2_readmv(l, bx, by, 18, 0)
            h2_readmv(l, bx + 1, by, 18, 0)
          end
          if c == 3
            h2_readmv(l, bx, by, 17, 0)
            h2_readmv(l, bx + 1, by, 17, 0)
            h2_readmv(l, bx, by + 1, 17, 0)
            h2_readmv(l, bx + 1, by + 1, 17, 0)
          end
        else
          h2_putmv(l, bx, by, 34, 0)
        end
      end
    end
  end
  ret whole
endfn

; which lists an 8 x 8 of kind t (1 to 12) uses
fn h2_blists t:i64 -> i64
  if t <= 3
    ret t
  end
  if t >= 10
    ret t - 9
  end
  ret (t - 4) / 2 + 1
endfn

fn h2_inter t:i64
  s = static H2S
  sb = static H2SB
  ip = static H2IP
  b = s.u64[HK_STYPE]
  h2_zeronz(0)
  h2_all(ip, 0, 2)
  shape = 0
  p0 = 1
  p1 = 1
  ty = HT_P
  small = 1
  one = 0
  eight = 0
  if b == 0
    if t <= 2
      shape = t
    else
      eight = 1
      small = h2_eights(t - 3)
    end
  else
    ty = HT_B
    if t == 0
      ty = HT_BDIR
      h2_quiet()
      one = h2_direct(15)
      small = s.u64[HK_D8]
    end
    if t >= 1
      if t <= 3
        p0 = t
      end
    end
    if t >= 4
      if t <= 21
        shape = 1 + (t & 1)
        ; the lists of the first part, then of the second
        k = (t - 4) / 2
        p0 = h2_pair(k, 0)
        p1 = h2_pair(k, 1)
      end
    end
    if t == 22
      eight = 1
      small = h2_eights(0)
    end
  end
  if eight == 0
    if ty != HT_BDIR
      h2_parts(shape, p0, p1)
    end
  end
  if s.u64[HK_ERR] != 0
    ret
  end
  cbp = 0
  if s.u64[HK_CABAC] != 0
    cbp = h2_ccbp()
  else
    cbp = h2_ue()
    if cbp > 47
      h2_err()
      ret
    end
    cb = static H2TCB
    if h2_sg(s.u64[HK_SPS] - 1, SP_MONO) != 0
      cbp = h2_monocbp(cbp, 1)
    else
      cbp = cb[48 + cbp]
    end
  end
  t8 = 0
  if cbp & 15 != 0
    if s.u64[HK_PT8] & small != 0
      if s.u64[HK_CABAC] != 0
        t8 = h2_cb(399 + h2_t8ctx())
      else
        t8 = h2_bits(1)
      end
    end
  end
  if cbp != 0
    h2_dqp()
  else
    s.u64[HK_LQD] = 0
  end
  h2_note(ty, cbp, t8)
  if cbp != 0
    h2_residual(ty, cbp, t8)
  end
  if s.u64[HK_ERR] != 0
    ret
  end
  ; ---- its dots
  if eight != 0
    if sb.u64[4] != 0
      h2_dparts(sb.u64[4], 0)
    end
    for q 0 4
      bx = (q & 1) * 2
      by = (q >> 1) * 2
      if sb.u64[q] != 0
        c = sb.u64[q] >> 4
        if c == 0
          h2_part(bx, by, 2, 2)
        end
        if c == 1
          h2_part(bx, by, 2, 1)
          h2_part(bx, by + 1, 2, 1)
        end
        if c == 2
          h2_part(bx, by, 1, 2)
          h2_part(bx + 1, by, 1, 2)
        end
        if c == 3
          h2_part(bx, by, 1, 1)
          h2_part(bx + 1, by, 1, 1)
          h2_part(bx, by + 1, 1, 1)
          h2_part(bx + 1, by + 1, 1, 1)
        end
      end
    end
  else
    if ty == HT_BDIR
      h2_dparts(15, one)
    else
      if shape == 0
        h2_part(0, 0, 4, 4)
      end
      if shape == 1
        h2_part(0, 0, 4, 2)
        h2_part(0, 2, 4, 2)
      end
      if shape == 2
        h2_part(0, 0, 2, 4)
        h2_part(2, 0, 2, 4)
      end
    end
  end
  h2_rest(ty)
endfn

; the lists of the two parts of a block of kind 4 + 2k or 5 + 2k
fn h2_pair k:i64 i:i64 -> i64
  if i == 0
    ret (0x333212121 >> (k * 4)) & 15
  end
  ret (0x321331221 >> (k * 4)) & 15
endfn

; for the pictures to come: the vector of each small block
fn h2_keepcol
  s = static H2S
  cm = static H2CM
  cp = static H2CP
  m = static H2MV
  r = static H2RI
  p = static H2RP
  gw = s.u64[HK_GW]
  g = s.u64[HK_G]
  a = s.u64[HK_CUR] * s.u64[HK_MBS] * 16 + g
  for y 0 4
    for x 0 4
      k = g + x
      if p[k] == 0
        k += 131072
      end
      v = p[k]
      if r[k] == 1
        v = v | 128
      end
      cp[a + x] = v
      cm.u32[a + x] = m.u32[k]
    end
    g += gw
    a += gw
  end
endfn

; ---------------------------------------------------------------- the slice
fn h2_slicedata first:i64
  s = static H2S
  ms = static H2MS
  mbs = s.u64[HK_MBS]
  ca = s.u64[HK_CABAC]
  st = s.u64[HK_STYPE]
  mb = first
  h2_setqp(s.u64[HK_QP])
  s.u64[HK_LQD] = 0
  run = 0 - 1
  if ca != 0
    h2_cinit()
    h2_cstart((s.u64[HK_BP] + 7) >> 3)
  end
  while mb < mbs
    if ms.u16[mb] != 0
      ; it is there already: damage
      ret
    end
    h2_at(mb)
    skip = 0
    if st != 2
      if ca != 0
        k = 11
        if st == 1
          k = 24
        end
        if s.u64[HK_AL] != 0
          t = h2_m(mb - 1, HB_TY)
          if t != HT_PSKIP
            if t != HT_BSKIP
              k += 1
            end
          end
        end
        if s.u64[HK_AT] != 0
          t = h2_m(mb - s.u64[HK_MW], HB_TY)
          if t != HT_PSKIP
            if t != HT_BSKIP
              k += 1
            end
          end
        end
        skip = h2_cb(k)
      else
        if run < 0
          run = h2_ue()
          if run > mbs - mb
            ret
          end
        end
        if run > 0
          skip = 1
          run -= 1
        else
          run = 0 - 1
        end
      end
    end
    if skip != 0
      h2_skipped()
    else
      t = 0
      if ca != 0
        if st == 2
          t = 5 + h2_citype(3, 1)
        end
        if st == 0
          t = h2_cptype()
        end
        if st == 1
          t = h2_cbtype()
        end
      else
        t = h2_ue()
        if st == 2
          t += 5
        end
      end
      k = 5
      if st == 1
        k = 23
      end
      if t >= k
        h2_intra(t - k)
      else
        h2_inter(t)
      end
    end
    if s.u64[HK_ERR] != 0
      ms.u16[mb] = 0
      ret
    end
    if s.u64[HK_NRI] != 0
      h2_keepcol()
    end
    mb += 1
    if ca != 0
      if h2_cterm() != 0
        ret
      end
    else
      if run <= 0
        if s.u64[HK_BP] >= s.u64[HK_BN]
          ret
        end
      end
    end
  end
endfn
