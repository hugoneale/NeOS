; apps/gz.p: what a site packed for the way (Content-Encoding: gzip; RFC 1951 and 1952) is unpacked, in the memory it came in: the packed bytes
; move to the end of the room and the plain ones are written from its start. When they would meet, or anything is not as the format
; says, there is no answer (-1). Everything comes from strangers: every place that is read or written is checked.
; GZ words: 0 next byte to read, 1 where the packed bytes end, 2 the bits waiting, 3 how many, 4 1 once something was wrong
static GZ 64
; codes of letters and lengths (0), of distances (1): how many there are of each length (GZC, 16 each), the symbols in order (GZS, 320 each), and
; for codes of up to 10 bits the symbol at once: GZT, 1024 each, symbol << 4 | length, 0 for a longer one
static GZC 256
static GZS 5120
static GZT 16384
static GZL 2560
static GZO 128

fn gz k:i64 -> i64
  g = static GZ
  ret g.u64[k]
endfn

; at least 48 bits are waiting afterwards, noughts behind the end; reading far past it is an error
fn gz_fill b:buf
  g = static GZ
  p = g.u64[0]
  e = g.u64[1]
  v = g.u64[2]
  n = g.u64[3]
  while n <= 48
    if p < e
      v = v | (b[p] << n)
    else
      if p > e + 8
        g.u64[4] = 1
      end
    end
    p += 1
    n += 8
  end
  g.u64[0] = p
  g.u64[2] = v
  g.u64[3] = n
endfn

fn gz_bits b:buf n:i64 -> i64
  g = static GZ
  if g.u64[3] < n
    gz_fill(b)
  end
  v = g.u64[2]
  g.u64[2] = v >> n
  g.u64[3] = g.u64[3] - n
  ret v & ((1 << n) - 1)
endfn

; the code k from the lengths GZL[a, a + n). 0 when it cannot be one
fn gz_code k:i64 a:i64 n:i64 -> i64
  i = 0
  l = static GZL
  c = static GZC
  s = static GZS
  t = static GZT
  o = static GZO
  c0 = k * 16
  s0 = k * 320
  t0 = k * 1024
  for i 0 16
    c.u64[c0 + i] = 0
  end
  for i 0 n
    x = c0 + l.u64[a + i]
    c.u64[x] = c.u64[x] + 1
  end
  c.u64[c0] = 0
  left = 1
  for i 1 16
    left = left * 2 - c.u64[c0 + i]
    if left < 0
      ret 0
    end
  end
  o.u64[1] = 0
  for i 1 15
    o.u64[i + 1] = o.u64[i] + c.u64[c0 + i]
  end
  for i 0 n
    x = l.u64[a + i]
    if x != 0
      s.u64[s0 + o.u64[x]] = i
      o.u64[x] = o.u64[x] + 1
    end
  end
  for i 0 1024
    t.u64[t0 + i] = 0
  end
  ; the short codes: each with everything that may follow it
  code = 0
  at = 0
  for i 1 11
    m = c.u64[c0 + i]
    for j 0 m
      r = 0
      v = code
      for q 0 i
        r = (r << 1) | (v & 1)
        v = v >> 1
      end
      while r < 1024
        t.u64[t0 + r] = (s.u64[s0 + at] << 4) | i
        r += 1 << i
      end
      code += 1
      at += 1
    end
    code = code << 1
  end
  ret 1
endfn

; the next symbol of code k, from the bits that wait
fn gz_sym k:i64 -> i64
  g = static GZ
  t = static GZT
  v = g.u64[2]
  x = t.u64[k * 1024 + (v & 1023)]
  if x != 0
    n = x & 15
    g.u64[2] = v >> n
    g.u64[3] = g.u64[3] - n
    ret x >> 4
  end
  c = static GZC
  s = static GZS
  code = 0
  first = 0
  at = 0
  for i 1 16
    code = code | (v & 1)
    v = v >> 1
    m = c.u64[k * 16 + i]
    if code - m < first
      g.u64[2] = v
      g.u64[3] = g.u64[3] - i
      ret s.u64[k * 320 + at + code - first]
    end
    at += m
    first = (first + m) << 1
    code = code << 1
  end
  g.u64[4] = 1
  ret 256
endfn

; the order in which the lengths of the code for the lengths come
fn gz_order i:i64 -> i64
  if i < 3
    ret 16 + i
  end
  if i == 3
    ret 0
  end
  if i & 1 != 0
    ret 7 - ((i - 5) >> 1)
  end
  ret 8 + ((i - 4) >> 1)
endfn

; a block's own codes. 0 when they are none
fn gz_own b:buf -> i64
  i = 0
  n = 0
  l = static GZL
  nl = gz_bits(b, 5) + 257
  nd = gz_bits(b, 5) + 1
  nc = gz_bits(b, 4) + 4
  oc_ = 0
  if nl > 286
    oc_ = 1
  end
  if oc_ == 0
    if nd > 30
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  for i 0 19
    l.u64[i] = 0
  end
  for i 0 nc
    x = gz_order(i)
    l.u64[x] = gz_bits(b, 3)
  end
  if gz_code(0, 0, 19) == 0
    ret 0
  end
  i = 0
  while i < nl + nd
    gz_fill(b)
    if gz(4) != 0
      ret 0
    end
    x = gz_sym(0)
    if x < 16
      l.u64[i] = x
      i += 1
      cont
    end
    v = 0
    if x == 16
      if i == 0
        ret 0
      end
      v = l.u64[i - 1]
      n = 3 + gz_bits(b, 2)
    else
      if x == 17
        n = 3 + gz_bits(b, 3)
      else
        n = 11 + gz_bits(b, 7)
      end
    end
    if i + n > nl + nd
      ret 0
    end
    while n > 0
      l.u64[i] = v
      i += 1
      n -= 1
    end
  end
  if l.u64[256] == 0
    ret 0
  end
  if gz_code(1, nl, nd) == 0
    ret 0
  end
  ret gz_code(0, 0, nl)
endfn

fn gz_fixed -> i64
  i = 0
  l = static GZL
  for i 0 144
    l.u64[i] = 8
  end
  for i 144 256
    l.u64[i] = 9
  end
  for i 256 280
    l.u64[i] = 7
  end
  for i 280 288
    l.u64[i] = 8
  end
  for i 288 318
    l.u64[i] = 5
  end
  r = gz_code(1, 288, 30)
  ret gz_code(0, 0, 288)
endfn

; b holds n packed bytes. Returns how many plain ones are at its start then, -1 when that cannot be
fn gz_plain b:buf n:i64 -> i64
  k = 0
  y = 0
  j = 0
  g = static GZ
  room = len(b)
  oc_ = 0
  if n < 18
    oc_ = 1
  end
  if oc_ == 0
    if n > room
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0 - 1
  end
  d = room - n
  i = n
  if d != 0
    while i > 0
      i -= 1
      b[d + i] = b[i]
    end
  end
  ; the head: what it says of itself is passed over
  oc_ = 0
  if b[d] != 31
    oc_ = 1
  end
  if oc_ == 0
    if b[d + 1] != 139
      oc_ = 1
    end
  end
  if oc_ == 0
    if b[d + 2] != 8
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0 - 1
  end
  f = b[d + 3]
  p = d + 10
  e = room - 8
  if f & 4 != 0
    p += 2 + b[p] + (b[p + 1] << 8)
  end
  for k 3 5
    if (f >> k) & 1 != 0
      while p < e
        p += 1
        if b[p - 1] == 0
          break
        end
      end
    end
  end
  if f & 2 != 0
    p += 2
  end
  if p >= e
    ret 0 - 1
  end
  g.u64[0] = p
  g.u64[1] = e
  g.u64[2] = 0
  g.u64[3] = 0
  g.u64[4] = 0
  want = b[room - 4] | (b[room - 3] << 8) | (b[room - 2] << 16) | (b[room - 1] << 24)
  o = 0
  last = 0
  while last == 0
    last = gz_bits(b, 1)
    how = gz_bits(b, 2)
    if how == 3
      ret 0 - 1
    end
    if how == 0
      ; as it is: from the next whole byte on
      k = gz_bits(b, g.u64[3] & 7)
      k = gz_bits(b, 16)
      x = gz_bits(b, 16)
      p = g.u64[0] - (g.u64[3] >> 3)
      oc_ = 0
      if x != (k ^ 0xffff)
        oc_ = 1
      end
      if oc_ == 0
        if p + k > e
          oc_ = 1
        end
      end
      if oc_ != 0
        ret 0 - 1
      end
      g.u64[2] = 0
      g.u64[3] = 0
      g.u64[0] = p + k
      for j 0 k
        b[o + j] = b[p + j]
      end
      o += k
      cont
    end
    if how == 1
      k = gz_fixed()
    else
      k = gz_own(b)
    end
    if k == 0
      ret 0 - 1
    end
    loop
      if g.u64[3] < 48
        gz_fill(b)
      end
      if g.u64[4] != 0
        ret 0 - 1
      end
      x = gz_sym(0)
      if x < 256
        ; never over what is still to be read
        if o >= g.u64[0] - 8
          ret 0 - 1
        end
        b[o] = x
        o += 1
        cont
      end
      if x == 256
        break
      end
      x -= 257
      if x > 28
        ret 0 - 1
      end
      if x < 8
        k = 3 + x
      else
        if x == 28
          k = 258
        else
          y = (x >> 2) - 1
          k = 3 + ((4 + (x & 3)) << y) + gz_bits(b, y)
        end
      end
      if g.u64[3] < 32
        gz_fill(b)
      end
      x = gz_sym(1)
      if x > 29
        ret 0 - 1
      end
      if x < 4
        y = 1 + x
      else
        y = (x >> 1) - 1
        y = 1 + ((2 + (x & 1)) << y) + gz_bits(b, y)
      end
      oc_ = 0
      if y > o
        oc_ = 1
      end
      if oc_ == 0
        if o + k > g.u64[0] - 8
          oc_ = 1
        end
      end
      if oc_ != 0
        ret 0 - 1
      end
      from = o - y
      for j 0 k
        b[o + j] = b[from + j]
      end
      o += k
    end
    if g.u64[4] != 0
      ret 0 - 1
    end
  end
  if (o & 0xffffffff) != want
    ret 0 - 1
  end
  ret o
endfn
