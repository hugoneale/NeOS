; media/h264px.p: the dots of an H.264 picture (see media/h264.p): blocks guessed from their neighbours or fetched from other pictures at a
; quarter of a dot, the values left over turned back into dots, and the filter over the edges of the blocks. Eight dots are worked on at
; a time where that is possible, as lanes of 16 bits in one number of 64.
static H2CLP 65536
; a block fetched from a place that reaches over the edge of its picture, a row every 32; the second guess of a block made from two;
; the values between the two passes of the filter in the middle
static H2E 1024
static H2T 1088
static H2J 1024
static H2ED 512
static H2BS 256

fn h2_pxinit
  c = static H2CLP
  for i 0 65536
    c[i] = clamp(i - 32768, 0, 255)
  end
endfn

; ---------------------------------------------------------------- the values left over
; the 4 x 4 at co is added to the picture at o
fn h2_idct4 co:i64 o:i64 st:i64
  c = static H2CF
  f = static H2F
  p = static H2CLP
  for i 0 4
    k = co + i * 4
    a = c.u64[k]
    b = c.u64[k + 1]
    d = c.u64[k + 2]
    e = c.u64[k + 3]
    e0 = a + d
    e1 = a - d
    e2 = sar(b, 1) - e
    e3 = b + sar(e, 1)
    c.u64[k] = e0 + e3
    c.u64[k + 1] = e1 + e2
    c.u64[k + 2] = e1 - e2
    c.u64[k + 3] = e0 - e3
  end
  for i 0 4
    k = co + i
    a = c.u64[k] + 32
    b = c.u64[k + 4]
    d = c.u64[k + 8]
    e = c.u64[k + 12]
    c.u64[k] = 0
    c.u64[k + 4] = 0
    c.u64[k + 8] = 0
    c.u64[k + 12] = 0
    e0 = a + d
    e1 = a - d
    e2 = sar(b, 1) - e
    e3 = b + sar(e, 1)
    q = o + i
    f[q] = p[(f[q] + sar(e0 + e3, 6) + 32768) & 65535]
    q += st
    f[q] = p[(f[q] + sar(e1 + e2, 6) + 32768) & 65535]
    q += st
    f[q] = p[(f[q] + sar(e1 - e2, 6) + 32768) & 65535]
    q += st
    f[q] = p[(f[q] + sar(e0 - e3, 6) + 32768) & 65535]
  end
endfn

; only the first value is there: the same for all n x n dots
fn h2_idc co:i64 o:i64 st:i64 n:i64
  c = static H2CF
  f = static H2F
  p = static H2CLP
  v = sar(c.u64[co] + 32, 6) + 32768
  c.u64[co] = 0
  if v == 32768
    ret
  end
  for y 0 n
    for x 0 n
      f[o + x] = p[(f[o + x] + v) & 65535]
    end
    o += st
  end
endfn

fn h2_idct8 co:i64 o:i64 st:i64
  c = static H2CF
  f = static H2F
  p = static H2CLP
  for pass 0 2
    for i 0 8
      k = co + i * 8
      s = 1
      if pass == 1
        k = co + i
        s = 8
      end
      i0 = c.u64[k]
      i1 = c.u64[k + s]
      i2 = c.u64[k + 2 * s]
      i3 = c.u64[k + 3 * s]
      i4 = c.u64[k + 4 * s]
      i5 = c.u64[k + 5 * s]
      i6 = c.u64[k + 6 * s]
      i7 = c.u64[k + 7 * s]
      if pass == 1
        i0 += 32
      end
      a0 = i0 + i4
      a4 = i0 - i4
      a2 = sar(i2, 1) - i6
      a6 = i2 + sar(i6, 1)
      b0 = a0 + a6
      b2 = a4 + a2
      b4 = a4 - a2
      b6 = a0 - a6
      a1 = i5 - i3 - i7 - sar(i7, 1)
      a3 = i1 + i7 - i3 - sar(i3, 1)
      a5 = i7 - i1 + i5 + sar(i5, 1)
      a7 = i3 + i5 + i1 + sar(i1, 1)
      b1 = sar(a7, 2) + a1
      b3 = a3 + sar(a5, 2)
      b5 = sar(a3, 2) - a5
      b7 = a7 - sar(a1, 2)
      if pass == 0
        c.u64[k] = b0 + b7
        c.u64[k + 1] = b2 + b5
        c.u64[k + 2] = b4 + b3
        c.u64[k + 3] = b6 + b1
        c.u64[k + 4] = b6 - b1
        c.u64[k + 5] = b4 - b3
        c.u64[k + 6] = b2 - b5
        c.u64[k + 7] = b0 - b7
      else
        q = o + i
        f[q] = p[(f[q] + sar(b0 + b7, 6) + 32768) & 65535]
        q += st
        f[q] = p[(f[q] + sar(b2 + b5, 6) + 32768) & 65535]
        q += st
        f[q] = p[(f[q] + sar(b4 + b3, 6) + 32768) & 65535]
        q += st
        f[q] = p[(f[q] + sar(b6 + b1, 6) + 32768) & 65535]
        q += st
        f[q] = p[(f[q] + sar(b6 - b1, 6) + 32768) & 65535]
        q += st
        f[q] = p[(f[q] + sar(b4 - b3, 6) + 32768) & 65535]
        q += st
        f[q] = p[(f[q] + sar(b2 - b5, 6) + 32768) & 65535]
        q += st
        f[q] = p[(f[q] + sar(b0 - b7, 6) + 32768) & 65535]
      end
    end
  end
  for i 0 64
    c.u64[co + i] = 0
  end
endfn

; where this block's dots are: plane 0 the brightness, 1 and 2 the colours
fn h2_where pl:i64 -> i64
  s = static H2S
  a = s.u64[HK_CUR] * s.u64[HK_FSZ]
  lw = s.u64[HK_LW]
  if pl == 0
    ret a + s.u64[HK_MY] * 16 * lw + s.u64[HK_MX] * 16
  end
  ret a + s.u64[HK_YSZ] + (pl - 1) * s.u64[HK_CSZ] + s.u64[HK_MY] * 4 * lw + s.u64[HK_MX] * 8
endfn

; the values of the colours, which every kind of block has
fn h2_crest
  s = static H2S
  c = static H2CF
  z = static H2NZ
  q = static H2DQ
  mb = s.u64[HK_MB]
  cbp = h2_m(mb, HB_CBP) >> 4
  if cbp == 0
    ret
  end
  mat = 4
  if h2_m(mb, HB_TY) <= HT_PCM
    mat = 1
  end
  st = s.u64[HK_LW] / 2
  cw = s.u64[HK_GW] / 2
  for k 0 2
    if (h2_m(mb, HB_DC) >> (1 + k)) & 1 != 0
      o = 400 + k * 4
      m = q.u32[((mat + k) * 52 + s.u64[HK_QPC + k]) * 16]
      a = c.u64[o]
      b = c.u64[o + 1]
      d = c.u64[o + 2]
      e = c.u64[o + 3]
      c.u64[o] = 0
      c.u64[o + 1] = 0
      c.u64[o + 2] = 0
      c.u64[o + 3] = 0
      w = 256 + k * 64
      c.u64[w] = sar((a + b + d + e) * m, 5)
      c.u64[w + 16] = sar((a - b + d - e) * m, 5)
      c.u64[w + 32] = sar((a + b - d - e) * m, 5)
      c.u64[w + 48] = sar((a - b - d + e) * m, 5)
    end
    o = h2_where(1 + k)
    g = 131072 + k * 65536 + s.u64[HK_MY] * 2 * cw + s.u64[HK_MX] * 2
    for i 0 4
      n = z[g + (i >> 1) * cw + (i & 1)]
      p = o + (i >> 1) * 4 * st + (i & 1) * 4
      if n != 0
        h2_idct4(256 + k * 64 + i * 16, p, st)
      else
        h2_idc(256 + k * 64 + i * 16, p, st, 4)
      end
    end
  end
endfn

; the values of a block that was fetched from other pictures
fn h2_rest ty:i64
  s = static H2S
  z = static H2NZ
  mb = s.u64[HK_MB]
  cbp = h2_m(mb, HB_CBP)
  if cbp == 0
    ret
  end
  o = h2_where(0)
  st = s.u64[HK_LW]
  gw = s.u64[HK_GW]
  t8 = h2_m(mb, HB_T8)
  for q 0 4
    if (cbp >> q) & 1 != 0
      qx = (q & 1) * 2
      qy = (q >> 1) * 2
      g = s.u64[HK_G] + qy * gw + qx
      p = o + qy * 4 * st + qx * 4
      if t8 != 0
        if z[g] + z[g + 1] + z[g + gw] + z[g + gw + 1] != 0
          h2_idct8(q * 64, p, st)
        end
      else
        for i 0 4
          x = i & 1
          y = i >> 1
          if z[g + y * gw + x] != 0
            h2_idct4((q * 4 + i) * 16, p + y * 4 * st + x * 4, st)
          end
        end
      end
    end
  end
  h2_crest()
endfn

; ---------------------------------------------------------------- blocks guessed from their neighbours
; the neighbours of an n x n block at o go into H2ED: [n - 1 - y] left, [n] the corner, [n + 1 + x] above and above right. l t c r: which
; are there
fn h2_edges o:i64 st:i64 n:i64 have:i64
  f = static H2F
  e = static H2ED
  if have & 1 != 0
    for y 0 n
      e.u64[n - 1 - y] = f[o + y * st - 1]
    end
  end
  if have & 4 != 0
    e.u64[n] = f[o - st - 1]
  end
  if have & 2 != 0
    a = o - st
    for x 0 n
      e.u64[n + 1 + x] = f[a + x]
    end
    v = f[a + n - 1]
    for x 0 n
      if have & 8 != 0
        v = f[a + n + x]
      end
      e.u64[n + n + 1 + x] = v
    end
  end
endfn

; the neighbours of an 8 x 8, smoothed
fn h2_smooth have:i64
  e = static H2ED
  l0 = e.u64[7]
  c0 = e.u64[8]
  t0 = e.u64[9]
  if have & 2 != 0
    p = t0
    if have & 4 != 0
      p = c0
    end
    for x 9 24
      v = e.u64[x]
      e.u64[x] = (p + 2 * v + e.u64[x + 1] + 2) >> 2
      p = v
    end
    e.u64[24] = (p + 3 * e.u64[24] + 2) >> 2
  end
  if have & 1 != 0
    p = l0
    if have & 4 != 0
      p = c0
    end
    i = 7
    while i > 0
      v = e.u64[i]
      e.u64[i] = (p + 2 * v + e.u64[i - 1] + 2) >> 2
      p = v
      i -= 1
    end
    e.u64[0] = (p + 3 * e.u64[0] + 2) >> 2
  end
  if have & 4 != 0
    a = c0
    b = c0
    if have & 1 != 0
      a = l0
    end
    if have & 2 != 0
      b = t0
    end
    if have & 3 == 1
      b = c0
    end
    e.u64[8] = (a + 2 * c0 + b + 2) >> 2
  end
endfn

; the n x n at o guessed the way m says from the neighbours in H2ED
fn h2_guessn o:i64 st:i64 n:i64 m:i64 have:i64
  f = static H2F
  e = static H2ED
  t = n + 1
  if m == 2
    v = 128
    a = 0
    b = 0
    for i 0 n
      a += e.u64[t + i]
      b += e.u64[i]
    end
    sh = 2
    if n == 8
      sh = 3
    end
    k = have & 3
    if k == 3
      v = (a + b + n) >> (sh + 1)
    end
    if k == 1
      v = (b + n / 2) >> sh
    end
    if k == 2
      v = (a + n / 2) >> sh
    end
    for y 0 n
      for x 0 n
        f[o + x] = v
      end
      o += st
    end
    ret
  end
  for y 0 n
    for x 0 n
      v = 0
      if m == 0
        v = e.u64[t + x]
      end
      if m == 1
        v = e.u64[n - 1 - y]
      end
      if m == 3
        i = t + x + y
        if x + y == 2 * n - 2
          v = (e.u64[i] + 3 * e.u64[i + 1] + 2) >> 2
        else
          v = (e.u64[i] + 2 * e.u64[i + 1] + e.u64[i + 2] + 2) >> 2
        end
      end
      if m == 4
        i = n + x - y
        v = (e.u64[i - 1] + 2 * e.u64[i] + e.u64[i + 1] + 2) >> 2
      end
      if m == 5
        z = 2 * x - y
        if z >= 0 - 1
          i = n + x - (y >> 1)
          if z & 1 == 0
            v = (e.u64[i] + e.u64[i + 1] + 1) >> 1
          else
            if z < 0
              i = n + 0
              v = (e.u64[i - 1] + 2 * e.u64[i] + e.u64[i + 1] + 2) >> 2
            else
              v = (e.u64[i - 1] + 2 * e.u64[i] + e.u64[i + 1] + 2) >> 2
            end
          end
        else
          i = n - (y - 2 * x - 1)
          v = (e.u64[i - 1] + 2 * e.u64[i] + e.u64[i + 1] + 2) >> 2
        end
      end
      if m == 6
        z = 2 * y - x
        if z >= 0 - 1
          i = n - y + (x >> 1)
          if z & 1 == 0
            v = (e.u64[i] + e.u64[i - 1] + 1) >> 1
          else
            if z < 0
              i = n + 0
            end
            v = (e.u64[i - 1] + 2 * e.u64[i] + e.u64[i + 1] + 2) >> 2
          end
        else
          i = n + (x - 2 * y - 1)
          v = (e.u64[i - 1] + 2 * e.u64[i] + e.u64[i + 1] + 2) >> 2
        end
      end
      if m == 7
        i = t + x + (y >> 1)
        if y & 1 == 0
          v = (e.u64[i] + e.u64[i + 1] + 1) >> 1
        else
          v = (e.u64[i] + 2 * e.u64[i + 1] + e.u64[i + 2] + 2) >> 2
        end
      end
      if m == 8
        z = x + 2 * y
        i = n - 1 - y - (x >> 1)
        if z > 2 * n - 3
          v = e.u64[0]
        else
          if z == 2 * n - 3
            v = (e.u64[1] + 3 * e.u64[0] + 2) >> 2
          else
            if z & 1 == 0
              v = (e.u64[i] + e.u64[i - 1] + 1) >> 1
            else
              v = (e.u64[i] + 2 * e.u64[i - 1] + e.u64[i - 2] + 2) >> 2
            end
          end
        end
      end
      f[o + x] = v
    end
    o += st
  end
endfn

; a slope over n x n dots from the edges
fn h2_plane o:i64 st:i64 n:i64
  f = static H2F
  p = static H2CLP
  k = n / 2
  h = 0
  v = 0
  a = o - st
  for i 0 k
    j = i + 1
    h += j * (f[a + k - 1 + j] - f[a + k - 1 - j])
    v += j * (f[o + (k - 1 + j) * st - 1] - f[o + (k - 1 - j) * st - 1])
  end
  b = 0
  c = 0
  if n == 16
    b = sar(5 * h + 32, 6)
    c = sar(5 * v + 32, 6)
  else
    b = sar(17 * h + 16, 5)
    c = sar(17 * v + 16, 5)
  end
  g = 16 * (f[o + (n - 1) * st - 1] + f[a + n - 1]) + 16 - (k - 1) * (b + c)
  for y 0 n
    w = g
    for x 0 n
      f[o + x] = p[(sar(w, 5) + 32768) & 65535]
      w += b
    end
    g += c
    o += st
  end
endfn

fn h2_flat o:i64 st:i64 wh:i64 v:i64
  f = static H2F
  w = wh >> 8
  h = wh & 255
  for y 0 h
    for x 0 w
      f[o + x] = v
    end
    o += st
  end
endfn

; n x n dots (16, or 8 for the colours): m 0 from above, 1 from the left
fn h2_line o:i64 st:i64 n:i64 m:i64
  f = static H2F
  a = o - st
  for y 0 n
    if m == 0
      for x 0 n
        f[o + x] = f[a + x]
      end
    else
      v = f[o - 1]
      for x 0 n
        f[o + x] = v
      end
    end
    o += st
  end
endfn

; the mean of n dots from o on, one every d, times n
fn h2_total o:i64 d:i64 n:i64 -> i64
  f = static H2F
  v = 0
  for i 0 n
    v += f[o]
    o += d
  end
  ret v
endfn

fn h2_ipaint ty:i64 m16:i64 cm:i64
  s = static H2S
  z = static H2NZ
  c = static H2CF
  q = static H2DQ
  ip = static H2IP
  st = s.u64[HK_LW]
  gw = s.u64[HK_GW]
  g = s.u64[HK_G]
  il = s.u64[HK_IL]
  it = s.u64[HK_IT]
  o = h2_where(0)
  if ty == HT_I4
    for i 0 16
      bx = (i & 1) | ((i >> 1) & 2)
      by = ((i >> 1) & 1) | ((i >> 2) & 2)
      have = 0
      if bx > 0
        have = 1
      else
        have = il
      end
      if by > 0
        have = have | 2
      else
        have = have | (it * 2)
      end
      if by == 0
        if bx == 0
          have = have | (s.u64[HK_ITL] * 4)
        else
          have = have | (it * 4)
        end
        if bx == 3
          have = have | (s.u64[HK_ITR] * 8)
        else
          have = have | (it * 8)
        end
      else
        if bx == 0
          have = have | (il * 4)
        else
          have = have | 4
        end
        if bx < 3
          have = have | (h2_before(bx + 1, by - 1, bx, by) * 8)
        end
      end
      a = g + by * gw + bx
      p = o + by * 4 * st + bx * 4
      h2_edges(p, st, 4, have)
      h2_guessn(p, st, 4, ip[a], have)
      if z[a] != 0
        h2_idct4(i * 16, p, st)
      end
    end
  end
  if ty == HT_I8
    for i 0 4
      bx = i & 1
      by = i >> 1
      have = il
      if bx > 0
        have = 1
      end
      if by > 0
        have = have | 2
      else
        have = have | (it * 2)
      end
      if i == 0
        have = have | (s.u64[HK_ITL] * 4) | (it * 8)
      end
      if i == 1
        have = have | (it * 4) | (s.u64[HK_ITR] * 8)
      end
      if i == 2
        have = have | (il * 4) | 8
      end
      if i == 3
        have = have | 4
      end
      a = g + by * 2 * gw + bx * 2
      p = o + by * 8 * st + bx * 8
      h2_edges(p, st, 8, have)
      h2_smooth(have)
      h2_guessn(p, st, 8, ip[a], have)
      if z[a] + z[a + 1] + z[a + gw] + z[a + gw + 1] != 0
        h2_idct8(i * 64, p, st)
      end
    end
  end
  if ty == HT_I16
    if m16 == 0
      if it != 0
        h2_line(o, st, 16, 0)
      end
    end
    if m16 == 1
      if il != 0
        h2_line(o, st, 16, 1)
      end
    end
    if m16 == 2
      v = 128
      if il != 0
        v = h2_total(o - 1, st, 16)
        if it != 0
          v = (v + h2_total(o - st, 1, 16) + 16) >> 5
        else
          v = (v + 8) >> 4
        end
      else
        if it != 0
          v = (h2_total(o - st, 1, 16) + 8) >> 4
        end
      end
      h2_flat(o, st, 0x1010, v)
    end
    if m16 == 3
      if il & it & s.u64[HK_ITL] != 0
        h2_plane(o, st, 16)
      end
    end
    ; the first values of the sixteen blocks have a transform of their own
    if h2_m(s.u64[HK_MB], HB_DC) & 1 != 0
      mu = q.u32[s.u64[HK_QP] * 16]
      for i 0 4
        k = 384 + i * 4
        a = c.u64[k] + c.u64[k + 1]
        b = c.u64[k] - c.u64[k + 1]
        d = c.u64[k + 2] + c.u64[k + 3]
        e = c.u64[k + 2] - c.u64[k + 3]
        c.u64[k] = a + d
        c.u64[k + 1] = a - d
        c.u64[k + 2] = b - e
        c.u64[k + 3] = b + e
      end
      for i 0 4
        k = 384 + i
        a = c.u64[k] + c.u64[k + 4]
        b = c.u64[k] - c.u64[k + 4]
        d = c.u64[k + 8] + c.u64[k + 12]
        e = c.u64[k + 8] - c.u64[k + 12]
        c.u64[k] = a + d
        c.u64[k + 4] = a - d
        c.u64[k + 8] = b - e
        c.u64[k + 12] = b + e
      end
      for i 0 16
        bx = (i & 1) | ((i >> 1) & 2)
        by = ((i >> 1) & 1) | ((i >> 2) & 2)
        k = 384 + by * 4 + bx
        c.u64[i * 16] = sar(c.u64[k] * mu + 32, 6)
        c.u64[k] = 0
      end
    end
    for i 0 16
      bx = (i & 1) | ((i >> 1) & 2)
      by = ((i >> 1) & 1) | ((i >> 2) & 2)
      p = o + by * 4 * st + bx * 4
      if z[g + by * gw + bx] != 0
        h2_idct4(i * 16, p, st)
      else
        h2_idc(i * 16, p, st, 4)
      end
    end
  end
  ; ---- the colours
  st = st / 2
  for k 1 3
    o = h2_where(k)
    if cm == 0
      for i 0 4
        x = (i & 1) * 4
        y = (i >> 1) * 4
        a = 0 - 1
        b = 0 - 1
        if il != 0
          a = h2_total(o + y * st - 1, st, 4)
        end
        if it != 0
          b = h2_total(o - st + x, 1, 4)
        end
        v = 128
        if a >= 0
          v = (a + 2) >> 2
          if b >= 0
            v = (a + b + 4) >> 3
          end
        else
          if b >= 0
            v = (b + 2) >> 2
          end
        end
        if i == 1
          if b >= 0
            v = (b + 2) >> 2
          end
        end
        if i == 2
          if a >= 0
            v = (a + 2) >> 2
          end
        end
        s.u64[200 + i] = v
      end
      for i 0 4
        h2_flat(o + (i >> 1) * 4 * st + (i & 1) * 4, st, 0x0404, s.u64[200 + i])
      end
    end
    if cm == 1
      if il != 0
        h2_line(o, st, 8, 1)
      end
    end
    if cm == 2
      if it != 0
        h2_line(o, st, 8, 0)
      end
    end
    if cm == 3
      if il & it & s.u64[HK_ITL] != 0
        h2_plane(o, st, 8)
      end
    end
  end
  h2_crest()
endfn

; the colours of a block of a film that has none
fn h2_grey
  s = static H2S
  h2_flat(h2_where(1), s.u64[HK_LW] / 2, 0x0808, 128)
  h2_flat(h2_where(2), s.u64[HK_LW] / 2, 0x0808, 128)
endfn

; ---------------------------------------------------------------- blocks fetched from other pictures
; what the functions below work on: 0 where from, 1 its row, 2 where to, 3 its row, 4 how wide, 5 how high, 6 how far the dots of h2_taps are apart
static H2A 64

; the dots at so as they are; av: the mean of them and what is there
fn h2_copy src:buf so:i64 dst:buf av:i64
  a = static H2A
  ss = a.u64[1]
  o = a.u64[2]
  ds = a.u64[3]
  w = a.u64[4]
  h = a.u64[5]
  for y 0 h
    x = 0
    while x < w
      p = so + x
      t = slice src p 8
      v = t.u64[0]
      p = o + x
      t = slice dst p 8
      if av != 0
        b = t.u64[0]
        v = (v | b) - (((v ^ b) >> 1) & 0x7f7f7f7f7f7f7f7f)
      end
      if w == 4
        t.u32[0] = v & 0xffffffff
      else
        t.u64[0] = v
      end
      x += 8
    end
    so += ss
    o += ds
  end
endfn

; halfway between dots, H2A[6] apart: six of them weigh 1 -5 20 20 -5 1
fn h2_taps src:buf so:i64 dst:buf av:i64
  q = static H2A
  d = q.u64[6]
  ss = q.u64[1]
  o = q.u64[2]
  ds = q.u64[3]
  w = q.u64[4]
  h = q.u64[5]
  for y 0 h
    x = 0
    while x < w
      p = so + x - 2 * d
      t = slice src p 8
      a = t.u64[0]
      p += d
      t = slice src p 8
      b = t.u64[0]
      p += d
      t = slice src p 8
      c = t.u64[0]
      p += d
      t = slice src p 8
      e = t.u64[0]
      p += d
      t = slice src p 8
      f = t.u64[0]
      p += d
      t = slice src p 8
      g = t.u64[0]
      ; the even dots: 2560 more so that no lane goes below nothing, and 16 to round
      v = (a & 0x00ff00ff00ff00ff) + (g & 0x00ff00ff00ff00ff) + 0x0a100a100a100a10
      v += 20 * ((c & 0x00ff00ff00ff00ff) + (e & 0x00ff00ff00ff00ff))
      v -= 5 * ((b & 0x00ff00ff00ff00ff) + (f & 0x00ff00ff00ff00ff))
      v = (v >> 5) & 0x07ff07ff07ff07ff
      ; less 80, not below 0, not above 255
      v += 0x7fb07fb07fb07fb0
      m = ((v >> 15) & 0x0001000100010001) * 0x7fff
      v = v & m
      m = (((v + 0x7f007f007f007f00) >> 15) & 0x0001000100010001) * 0xff
      r = (v | m) & 0x00ff00ff00ff00ff
      a = a >> 8
      b = b >> 8
      c = c >> 8
      e = e >> 8
      f = f >> 8
      g = g >> 8
      v = (a & 0x00ff00ff00ff00ff) + (g & 0x00ff00ff00ff00ff) + 0x0a100a100a100a10
      v += 20 * ((c & 0x00ff00ff00ff00ff) + (e & 0x00ff00ff00ff00ff))
      v -= 5 * ((b & 0x00ff00ff00ff00ff) + (f & 0x00ff00ff00ff00ff))
      v = (v >> 5) & 0x07ff07ff07ff07ff
      v += 0x7fb07fb07fb07fb0
      m = ((v >> 15) & 0x0001000100010001) * 0x7fff
      v = v & m
      m = (((v + 0x7f007f007f007f00) >> 15) & 0x0001000100010001) * 0xff
      r = r | (((v | m) & 0x00ff00ff00ff00ff) << 8)
      p = o + x
      t = slice dst p 8
      if av != 0
        b = t.u64[0]
        r = (r | b) - (((r ^ b) >> 1) & 0x7f7f7f7f7f7f7f7f)
      end
      if w == 4
        t.u32[0] = r & 0xffffffff
      else
        t.u64[0] = r
      end
      x += 8
    end
    so += ss
    o += ds
  end
endfn

; halfway both across and down
fn h2_middle src:buf so:i64 dst:buf
  q = static H2A
  j = static H2J
  ss = q.u64[1]
  o = q.u64[2]
  ds = q.u64[3]
  w = q.u64[4]
  h = q.u64[5]
  so -= 2 * ss
  h5 = h + 5
  for y 0 h5
    x = 0
    k = y * 4
    while x < w
      p = so + x - 2
      t = slice src p 8
      a = t.u64[0]
      p += 1
      t = slice src p 8
      b = t.u64[0]
      p += 1
      t = slice src p 8
      c = t.u64[0]
      p += 1
      t = slice src p 8
      e = t.u64[0]
      p += 1
      t = slice src p 8
      f = t.u64[0]
      p += 1
      t = slice src p 8
      g = t.u64[0]
      v = (a & 0x00ff00ff00ff00ff) + (g & 0x00ff00ff00ff00ff) + 0x0a000a000a000a00
      v += 20 * ((c & 0x00ff00ff00ff00ff) + (e & 0x00ff00ff00ff00ff))
      j.u64[k] = v - 5 * ((b & 0x00ff00ff00ff00ff) + (f & 0x00ff00ff00ff00ff))
      v = ((a >> 8) & 0x00ff00ff00ff00ff) + ((g >> 8) & 0x00ff00ff00ff00ff) + 0x0a000a000a000a00
      v += 20 * (((c >> 8) & 0x00ff00ff00ff00ff) + ((e >> 8) & 0x00ff00ff00ff00ff))
      j.u64[k + 1] = v - 5 * (((b >> 8) & 0x00ff00ff00ff00ff) + ((f >> 8) & 0x00ff00ff00ff00ff))
      x += 8
      k += 2
    end
    so += ss
  end
  for y 0 h
    x = 0
    k = y * 4
    while x < w
      r = 0
      for i 0 2
        a = j.u64[k]
        b = j.u64[k + 4]
        c = j.u64[k + 8]
        e = j.u64[k + 12]
        f = j.u64[k + 16]
        g = j.u64[k + 20]
        ; two lanes of 32 bits at a time; 336 * 1024 more than it is
        v = (a & 0x0000ffff0000ffff) + (g & 0x0000ffff0000ffff) + 0x0004020000040200
        v += 20 * ((c & 0x0000ffff0000ffff) + (e & 0x0000ffff0000ffff))
        v -= 5 * ((b & 0x0000ffff0000ffff) + (f & 0x0000ffff0000ffff))
        u = ((a >> 16) & 0x0000ffff0000ffff) + ((g >> 16) & 0x0000ffff0000ffff) + 0x0004020000040200
        u += 20 * (((c >> 16) & 0x0000ffff0000ffff) + ((e >> 16) & 0x0000ffff0000ffff))
        u -= 5 * (((b >> 16) & 0x0000ffff0000ffff) + ((f >> 16) & 0x0000ffff0000ffff))
        v = ((v >> 10) & 0x0000ffff0000ffff) | (((u >> 10) & 0x0000ffff0000ffff) << 16)
        v += 0x7eb07eb07eb07eb0
        m = ((v >> 15) & 0x0001000100010001) * 0x7fff
        v = v & m
        m = (((v + 0x7f007f007f007f00) >> 15) & 0x0001000100010001) * 0xff
        r = r | (((v | m) & 0x00ff00ff00ff00ff) << (i * 8))
        k += 1
      end
      p = o + x
      t = slice dst p 8
      if w == 4
        t.u32[0] = r & 0xffffffff
      else
        t.u64[0] = r
      end
      x += 8
    end
    o += ds
  end
endfn

; the brightness of a block at the quarter fx fy
fn h2_luma src:buf dst:buf fx:i64 fy:i64
  a = static H2A
  so = a.u64[0]
  ss = a.u64[1]
  if fx | fy == 0
    h2_copy(src, so, dst, 0)
    ret
  end
  r = so
  if fy == 3
    r += ss
  end
  c = so
  if fx == 3
    c += 1
  end
  if fy == 0
    a.u64[6] = 1
    h2_taps(src, so, dst, 0)
    if fx != 2
      h2_copy(src, c, dst, 1)
    end
    ret
  end
  if fx == 0
    a.u64[6] = ss
    h2_taps(src, so, dst, 0)
    if fy != 2
      h2_copy(src, r, dst, 1)
    end
    ret
  end
  if fx & fy & 1 != 0
    a.u64[6] = 1
    h2_taps(src, r, dst, 0)
    a.u64[6] = ss
    h2_taps(src, c, dst, 1)
    ret
  end
  h2_middle(src, so, dst)
  if fy != 2
    a.u64[6] = 1
    h2_taps(src, r, dst, 1)
  end
  if fx != 2
    a.u64[6] = ss
    h2_taps(src, c, dst, 1)
  end
endfn

; a colour of a block at the eighth fx fy
fn h2_chroma src:buf dst:buf fx:i64 fy:i64
  q = static H2A
  so = q.u64[0]
  ss = q.u64[1]
  o = q.u64[2]
  ds = q.u64[3]
  w = q.u64[4]
  h = q.u64[5]
  wa = (8 - fx) * (8 - fy)
  wb = fx * (8 - fy)
  wc = (8 - fx) * fy
  wd = fx * fy
  whole = 0
  if fx | fy == 0
    whole = 1
  end
  t = slice src so 8
  c = t.u64[0]
  p = so + 1
  t = slice src p 8
  d = t.u64[0]
  for y 0 h
    so += ss
    a = c
    b = d
    t = slice src so 8
    c = t.u64[0]
    p = so + 1
    t = slice src p 8
    d = t.u64[0]
    r = a
    if whole == 0
      r = wa * (a & 0x00ff00ff00ff00ff) + wb * (b & 0x00ff00ff00ff00ff) + wc * (c & 0x00ff00ff00ff00ff) + wd * (d & 0x00ff00ff00ff00ff)
      r = ((r + 0x0020002000200020) >> 6) & 0x00ff00ff00ff00ff
      v = wa * ((a >> 8) & 0x00ff00ff00ff00ff) + wb * ((b >> 8) & 0x00ff00ff00ff00ff) + wc * ((c >> 8) & 0x00ff00ff00ff00ff) + wd * ((d >> 8) & 0x00ff00ff00ff00ff)
      r = r | ((((v + 0x0020002000200020) >> 6) & 0x00ff00ff00ff00ff) << 8)
    end
    t = slice dst o 8
    if w == 8
      t.u64[0] = r
    else
      if w == 4
        t.u32[0] = r & 0xffffffff
      else
        t.u16[0] = r & 0xffff
      end
    end
    o += ds
  end
endfn

; a piece of a plane that starts at base (st wide, sh high) from x y on, more than one dot of which may lie outside: into H2E
fn h2_reach base:i64 st:i64 sh:i64 x:i64 y:i64 wh:i64
  f = static H2F
  e = static H2E
  w = wh >> 8
  h = wh & 255
  for j 0 h
    r = base + clamp(y + j, 0, sh - 1) * st
    for i 0 w
      e[j * 32 + i] = f[r + clamp(x + i, 0, st - 1)]
    end
  end
endfn

; the block bx by, w x h small blocks, from picture f at the vector v; to: 0 into the picture, 1 into H2T
fn h2_fetch f:i64 v:i64 bxy:i64 w:i64 h:i64 to:i64
  s = static H2S
  a = static H2A
  fr = static H2F
  e = static H2E
  t2 = static H2T
  lw = s.u64[HK_LW]
  hh = s.u64[HK_MH] * 16
  bx = bxy >> 4
  by = bxy & 15
  mx = h2_x(v)
  my = h2_y(v)
  px = s.u64[HK_MX] * 16 + bx * 4
  py = s.u64[HK_MY] * 16 + by * 4
  x = px + sar(mx, 2)
  y = py + sar(my, 2)
  w4 = w * 4
  h4 = h * 4
  base = f * s.u64[HK_FSZ]
  a.u64[4] = w4
  a.u64[5] = h4
  if to == 0
    a.u64[2] = s.u64[HK_CUR] * s.u64[HK_FSZ] + py * lw + px
    a.u64[3] = lw
  else
    a.u64[2] = 0
    a.u64[3] = 32
  end
  out = 0
  if x < 2
    out = 1
  end
  if y < 2
    out = 1
  end
  if x + w4 + 3 > lw
    out = 1
  end
  if y + h4 + 3 > hh
    out = 1
  end
  if out != 0
    h2_reach(base, lw, hh, x - 2, y - 2, ((w4 + 5) << 8) | (h4 + 5))
    a.u64[0] = 66
    a.u64[1] = 32
    if to == 0
      h2_luma(e, fr, mx & 3, my & 3)
    else
      h2_luma(e, t2, mx & 3, my & 3)
    end
  else
    a.u64[0] = base + y * lw + x
    a.u64[1] = lw
    if to == 0
      h2_luma(fr, fr, mx & 3, my & 3)
    else
      h2_luma(fr, t2, mx & 3, my & 3)
    end
  end
  ; ---- the colours
  px = px / 2
  py = py / 2
  x = px + sar(mx, 3)
  y = py + sar(my, 3)
  lw = lw / 2
  hh = hh / 2
  w4 = w * 2
  h4 = h * 2
  a.u64[4] = w4
  a.u64[5] = h4
  out = 0
  if x < 0
    out = 1
  end
  if y < 0
    out = 1
  end
  if x + w4 + 1 > lw
    out = 1
  end
  if y + h4 + 1 > hh
    out = 1
  end
  base += s.u64[HK_YSZ]
  o = s.u64[HK_CUR] * s.u64[HK_FSZ] + s.u64[HK_YSZ] + py * lw + px
  for k 0 2
    if to == 0
      a.u64[2] = o
      a.u64[3] = lw
    else
      a.u64[2] = 512 + k * 256
      a.u64[3] = 32
    end
    if out != 0
      h2_reach(base, lw, hh, x, y, ((w4 + 1) << 8) | (h4 + 1))
      a.u64[0] = 0
      a.u64[1] = 32
      if to == 0
        h2_chroma(e, fr, mx & 7, my & 7)
      else
        h2_chroma(e, t2, mx & 7, my & 7)
      end
    else
      a.u64[0] = base + y * lw + x
      a.u64[1] = lw
      if to == 0
        h2_chroma(fr, fr, mx & 7, my & 7)
      else
        h2_chroma(fr, t2, mx & 7, my & 7)
      end
    end
    base += s.u64[HK_CSZ]
    o += s.u64[HK_CSZ]
  end
endfn

; w x h dots at o of the picture and at to of H2T become their mean
fn h2_mean o:i64 st:i64 to:i64 w:i64 h:i64
  f = static H2F
  t2 = static H2T
  for y 0 h
    x = 0
    while x < w
      p = o + x
      t = slice f p 8
      p = to + x
      u = slice t2 p 8
      a = t.u64[0]
      b = u.u64[0]
      a = (a | b) - (((a ^ b) >> 1) & 0x7f7f7f7f7f7f7f7f)
      if w >= 8
        t.u64[0] = a
      else
        if w == 4
          t.u32[0] = a & 0xffffffff
        else
          t.u16[0] = a & 0xffff
        end
      end
      x += 8
    end
    o += st
    to += 32
  end
endfn

; w x h dots at o of the picture weighed: times w0 (and those of H2T at to times w1), shifted by lwd, and `more` added
fn h2_weigh o:i64 st:i64 to:i64 wh:i64 w01:i64 lm:i64
  f = static H2F
  t2 = static H2T
  c = static H2CLP
  w = wh >> 8
  h = wh & 255
  w0 = sar(w01, 16)
  w1 = h2_x(w01)
  lwd = lm & 15
  more = sar(lm, 4) + 32768
  if to < 0
    r = 0
    if lwd >= 1
      r = 1 << (lwd - 1)
    end
    for y 0 h
      for x 0 w
        f[o + x] = c[(sar(f[o + x] * w0 + r, lwd) + more) & 65535]
      end
      o += st
    end
    ret
  end
  r = 1 << lwd
  lwd += 1
  for y 0 h
    for x 0 w
      f[o + x] = c[(sar(f[o + x] * w0 + t2[to + x] * w1 + r, lwd) + more) & 65535]
    end
    o += st
    to += 32
  end
endfn

; the part of w x h small blocks at bx by from the pictures its vectors name
fn h2_part bx:i64 by:i64 w:i64 h:i64
  s = static H2S
  m = static H2MV
  ri = static H2RI
  rp = static H2RP
  wt = static H2WT
  iw = static H2IW
  g = s.u64[HK_G] + by * s.u64[HK_GW] + bx
  r0 = ri[g]
  r1 = ri[g + 131072]
  bxy = (bx << 4) | by
  wp = s.u64[HK_WP]
  if r0 != 0
    h2_fetch(rp[g] - 1, m.u32[g], bxy, w, h, 0)
    if r1 != 0
      h2_fetch(rp[g + 131072] - 1, m.u32[g + 131072], bxy, w, h, 1)
    end
  else
    if r1 == 0
      ret
    end
    h2_fetch(rp[g + 131072] - 1, m.u32[g + 131072], bxy, w, h, 0)
  end
  both = 0
  if r0 != 0
    if r1 != 0
      both = 1
    end
  end
  if wp == 2
    if both == 0
      wp = 0
    else
      if iw.u64[(r0 - 1) * 32 + r1 - 1] == 32
        wp = 0
      end
    end
  end
  if both == 0
    if wp == 0
      ret
    end
  end
  lw = s.u64[HK_LW]
  o = s.u64[HK_CUR] * s.u64[HK_FSZ]
  for k 0 3
    st = lw
    pw = w * 4
    ph = h * 4
    p = o + (s.u64[HK_MY] * 16 + by * 4) * lw + s.u64[HK_MX] * 16 + bx * 4
    to = 0
    if k > 0
      st = lw / 2
      pw = w * 2
      ph = h * 2
      p = o + s.u64[HK_YSZ] + (k - 1) * s.u64[HK_CSZ] + (s.u64[HK_MY] * 8 + by * 2) * st + s.u64[HK_MX] * 8 + bx * 2
      to = 256 + k * 256
    end
    if wp == 0
      h2_mean(p, st, to, pw, ph)
    end
    if wp == 2
      a = iw.u64[(r0 - 1) * 32 + r1 - 1]
      h2_weigh(p, st, to, (pw << 8) | ph, ((64 - a) << 16) | (a & 0xffff), 5)
    end
    if wp == 1
      lwd = s.u64[HK_LWD]
      if k > 0
        lwd = s.u64[HK_CWD]
      end
      if both != 0
        a = (r0 - 1) * 6 + k * 2
        b = (32 + r1 - 1) * 6 + k * 2
        more = sar(wt.u64[a + 1] + wt.u64[b + 1] + 1, 1)
        h2_weigh(p, st, to, (pw << 8) | ph, (wt.u64[a] << 16) | (wt.u64[b] & 0xffff), (more << 4) | lwd)
      else
        a = (r0 - 1) * 6 + k * 2
        if r0 == 0
          a = (32 + r1 - 1) * 6 + k * 2
        end
        h2_weigh(p, st, 0 - 1, (pw << 8) | ph, wt.u64[a] << 16, (wt.u64[a + 1] << 4) | lwd)
      end
    end
  end
endfn

; ---------------------------------------------------------------- blocks the film did not bring
fn h2_conceal
  s = static H2S
  ms = static H2MS
  f = static H2F
  n = s.u64[HK_MBS]
  from = 0 - 1
  ready = 0
  s.u64[HK_SN] = 65535
  for mb 0 n
    if ms.u16[mb] == 0
      if ready == 0
        ready = 1
        nf = s.u64[HK_NF]
        for i 0 nf
          if i != s.u64[HK_CUR]
            if h2_fg(i, HF_REF) == 1
              if from < 0
                from = i
              else
                if h2_fg(i, HF_PN) > h2_fg(from, HF_PN)
                  from = i
                end
              end
            end
          end
        end
      end
      h2_at(mb)
      h2_setqp(0)
      s.u64[HK_IDC] = 1
      h2_alone()
      h2_zeronz(0)
      h2_note(HT_PSKIP, 0, 0)
      if s.u64[HK_NRI] != 0
        h2_keepcol()
      end
      d = (from - s.u64[HK_CUR]) * s.u64[HK_FSZ]
      for k 0 3
        o = h2_where(k)
        st = s.u64[HK_LW]
        w = 16
        if k > 0
          st = st / 2
          w = 8
        end
        for y 0 w
          for x 0 w
            v = 128
            if from >= 0
              v = f[o + x + d]
            end
            f[o + x] = v
          end
          o += st
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- the filter over the edges
; 1 when two vectors are a whole dot or more apart
fn h2_far a:i64 b:i64 -> i64
  if a == b
    ret 0
  end
  if ((a & 0xffff) - (b & 0xffff) + 3) & 0xffff > 6
    ret 1
  end
  if ((a >> 16) - (b >> 16) + 3) & 0xffff > 6
    ret 1
  end
  ret 0
endfn

; how strong the edge between small blocks p and q is filtered, neither of which stands alone
fn h2_strong p:i64 q:i64 -> i64
  z = static H2NZ
  r = static H2RP
  m = static H2MV
  if z[p] | z[q] != 0
    ret 2
  end
  p0 = r[p]
  p1 = r[p + 131072]
  q0 = r[q]
  q1 = r[q + 131072]
  a0 = m.u32[p]
  a1 = m.u32[p + 131072]
  b0 = m.u32[q]
  b1 = m.u32[q + 131072]
  straight = 0
  if p0 == q0
    if p1 == q1
      straight = 1
    end
  end
  cross = 0
  if p0 == q1
    if p1 == q0
      cross = 1
    end
  end
  if straight != 0
    if h2_far(a0, b0) | h2_far(a1, b1) == 0
      ret 0
    end
  end
  if cross != 0
    if h2_far(a0, b1) | h2_far(a1, b0) == 0
      ret 0
    end
  end
  ret 1
endfn

; one edge of the brightness: 16 dots from o on, one every `al`, with their neighbours `ac` apart. bs: four strengths, 8 bits each
fn h2_edge o:i64 al:i64 ac:i64 bs:i64 qp:i64
  f = static H2F
  s = static H2S
  t = static H2TAB
  tc = static H2TC0
  cl = static H2CLP
  ia = clamp(qp + s.u64[HK_OA] - 12, 0, 51)
  ib = clamp(qp + s.u64[HK_OB] - 12, 0, 51)
  al0 = t[ia]
  be = t[64 + ib]
  if al0 == 0
    ret
  end
  if be == 0
    ret
  end
  for i 0 4
    b = (bs >> (i * 8)) & 255
    if b == 0
      o += 4 * al
    else
      tc0 = tc[ia * 4 + (b & 3)]
      for j 0 4
        p0 = f[o - ac]
        q0 = f[o]
        d = p0 - q0
        if (d + al0 - 1) u< 2 * al0 - 1
          p1 = f[o - 2 * ac]
          q1 = f[o + ac]
          if (p1 - p0 + be - 1) u< 2 * be - 1
            if (q1 - q0 + be - 1) u< 2 * be - 1
              p2 = f[o - 3 * ac]
              q2 = f[o + 2 * ac]
              ap = 0
              if (p2 - p0 + be - 1) u< 2 * be - 1
                ap = 1
              end
              aq = 0
              if (q2 - q0 + be - 1) u< 2 * be - 1
                aq = 1
              end
              if b < 4
                c = tc0 + ap + aq
                d = clamp(sar((q0 - p0) * 4 + p1 - q1 + 4, 3), 0 - c, c)
                if ap != 0
                  f[o - 2 * ac] = p1 + clamp(sar(p2 + ((p0 + q0 + 1) >> 1) - 2 * p1, 1), 0 - tc0, tc0)
                end
                if aq != 0
                  f[o + ac] = q1 + clamp(sar(q2 + ((p0 + q0 + 1) >> 1) - 2 * q1, 1), 0 - tc0, tc0)
                end
                f[o - ac] = cl[p0 + d + 32768]
                f[o] = cl[q0 - d + 32768]
              else
                near = 0
                k = (al0 >> 2) + 2
                if (d + k - 1) u< 2 * k - 1
                  near = 1
                end
                if ap & near != 0
                  p3 = f[o - 4 * ac]
                  f[o - ac] = (p2 + 2 * p1 + 2 * p0 + 2 * q0 + q1 + 4) >> 3
                  f[o - 2 * ac] = (p2 + p1 + p0 + q0 + 2) >> 2
                  f[o - 3 * ac] = (2 * p3 + 3 * p2 + p1 + p0 + q0 + 4) >> 3
                else
                  f[o - ac] = (2 * p1 + p0 + q1 + 2) >> 2
                end
                if aq & near != 0
                  q3 = f[o + 3 * ac]
                  f[o] = (p1 + 2 * p0 + 2 * q0 + 2 * q1 + q2 + 4) >> 3
                  f[o + ac] = (p0 + q0 + q1 + q2 + 2) >> 2
                  f[o + 2 * ac] = (2 * q3 + 3 * q2 + q1 + q0 + p0 + 4) >> 3
                else
                  f[o] = (2 * q1 + q0 + p1 + 2) >> 2
                end
              end
            end
          end
        end
        o += al
      end
    end
  end
endfn

; the same for a colour: 8 dots
fn h2_cedge o:i64 al:i64 ac:i64 bs:i64 qp:i64
  f = static H2F
  s = static H2S
  t = static H2TAB
  tc = static H2TC0
  cl = static H2CLP
  ia = clamp(qp + s.u64[HK_OA] - 12, 0, 51)
  ib = clamp(qp + s.u64[HK_OB] - 12, 0, 51)
  al0 = t[ia]
  be = t[64 + ib]
  if al0 == 0
    ret
  end
  if be == 0
    ret
  end
  for i 0 8
    b = (bs >> ((i >> 1) * 8)) & 255
    if b != 0
      p0 = f[o - ac]
      q0 = f[o]
      if (p0 - q0 + al0 - 1) u< 2 * al0 - 1
        p1 = f[o - 2 * ac]
        q1 = f[o + ac]
        if (p1 - p0 + be - 1) u< 2 * be - 1
          if (q1 - q0 + be - 1) u< 2 * be - 1
            if b < 4
              c = tc[ia * 4 + b] + 1
              d = clamp(sar((q0 - p0) * 4 + p1 - q1 + 4, 3), 0 - c, c)
              f[o - ac] = cl[p0 + d + 32768]
              f[o] = cl[q0 - d + 32768]
            else
              f[o - ac] = (2 * p1 + p0 + q1 + 2) >> 2
              f[o] = (2 * q1 + q0 + p1 + 2) >> 2
            end
          end
        end
      end
    end
    o += al
  end
endfn

fn h2_filter
  s = static H2S
  m = static H2MB
  ms = static H2MS
  z = static H2NZ
  n = s.u64[HK_MBS]
  mw = s.u64[HK_MW]
  gw = s.u64[HK_GW]
  lw = s.u64[HK_LW]
  cw = lw / 2
  for mb 0 n
    a = mb * 16
    idc = m[a + HB_IDC]
    if idc != 1
      x = mb % mw
      y = mb / mw
      s.u64[HK_MX] = x
      s.u64[HK_MY] = y
      s.u64[HK_OA] = m[a + HB_OA]
      s.u64[HK_OB] = m[a + HB_OB]
      ty = m[a]
      t8 = m[a + HB_T8]
      g = y * 4 * gw + x * 4
      if t8 != 0
        if ty > HT_PCM
          for q 0 4
            k = g + (q >> 1) * 2 * gw + (q & 1) * 2
            v = z[k] | z[k + 1] | z[k + gw] | z[k + gw + 1]
            z[k] = v
            z[k + 1] = v
            z[k + gw] = v
            z[k + gw + 1] = v
          end
        end
      end
      o = h2_where(0)
      o1 = h2_where(1)
      for dir 0 2
        ; dir 0: the edges that stand, from the left; 1: those that lie, from the top
        nb = mb - 1
        first = x
        al = lw
        ac = 1
        cal = cw
        gl = gw
        gc = 1
        if dir == 1
          nb = mb - mw
          first = y
          al = 1
          ac = lw
          cal = 1
          gl = 1
          gc = gw
        end
        cac = 1
        if dir == 1
          cac = cw
        end
        e0 = 0
        if first == 0
          e0 = 1
        else
          if idc == 2
            if ms.u16[nb] != ms.u16[mb]
              e0 = 1
            end
          end
        end
        for e e0 4
          go = 1
          if t8 & e != 0
            go = 0
          end
          if e > 0
            if ty == HT_PSKIP
              go = 0
            end
          end
          if go != 0
            bs = 0
            qp = m[a + HB_QP]
            qb = m[a + HB_QC]
            qr = m[a + HB_QR]
            alone = 0
            if ty <= HT_PCM
              alone = 1
            end
            if e == 0
              b = nb * 16
              if m[b] <= HT_PCM
                alone = 1
              end
              qp = (qp + m[b + HB_QP] + 1) >> 1
              qb = (qb + m[b + HB_QC] + 1) >> 1
              qr = (qr + m[b + HB_QR] + 1) >> 1
            end
            if alone != 0
              bs = 0x03030303
              if e == 0
                bs = 0x04040404
              end
            else
              k = g + e * gc
              for i 0 4
                bs = bs | (h2_strong(k - gc, k) << (i * 8))
                k += gl
              end
            end
            if bs != 0
              h2_edge(o + e * 4 * ac, al, ac, bs, qp)
              if e & 1 == 0
                h2_cedge(o1 + e * 2 * cac, cal, cac, bs, qb)
                h2_cedge(o1 + s.u64[HK_CSZ] + e * 2 * cac, cal, cac, bs, qr)
              end
            end
          end
        end
      end
    end
  end
endfn
