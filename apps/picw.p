; apps/picw.p: writing a picture as a PNG file. 8 bits each of red, green and blue, rows filtered (none, left or up, whichever leaves
; the smallest numbers), packed with deflate's fixed codes and matches found through one table of the places three bytes were last
; seen. Whole numbers, no allocation; a picture that would not fit in PNWO answers 0.
;   n = pnw_png(base, w, h)    the picture at pixel base of VIMG (rows of PIX_W, apps/pic.p) becomes n bytes of PNG in PNWO
; Paint saves with it, the Image Viewer keeps what it turned or cut, and the desktop its screenshots.
static PNWO 8388608
; the rows after filtering, each with its filter byte in front
static PNWF 6400000
; where three bytes were last seen, + 1
static PNWH 262144
static PNWC 2048
; 0 bytes written, 1 bits waiting, 2 how many, 3 4 the two sums of adler32, 5 1 when the room ran out
static PNWS 64

fn pnw_g k:i64 -> i64
  s = static PNWS
  ret s.u64[k]
endfn

fn pnw_s k:i64 v:i64
  s = static PNWS
  s.u64[k] = v
endfn

fn pnw_byte v:i64
  o = static PNWO
  s = static PNWS
  p = s.u64[0]
  if p >= len(o)
    s.u64[5] = 1
    ret
  end
  o[p] = v & 255
  s.u64[0] = p + 1
endfn

fn pnw_be32 v:i64
  pnw_byte(v >> 24)
  pnw_byte(v >> 16)
  pnw_byte(v >> 8)
  pnw_byte(v)
endfn

; n bits, the lowest first
fn pnw_bits v:i64 n:i64
  s = static PNWS
  b = s.u64[1] | (v << s.u64[2])
  k = s.u64[2] + n
  while k >= 8
    pnw_byte(b)
    b = b >> 8
    k -= 8
  end
  s.u64[1] = b
  s.u64[2] = k
endfn

; a code of n bits, the highest first, as deflate wants its codes
fn pnw_code c:i64 n:i64
  r = 0
  for i 0 n
    r = (r << 1) | ((c >> i) & 1)
  end
  pnw_bits(r, n)
endfn

; literal or length symbol 0..287 in the fixed code
fn pnw_sym v:i64
  if v < 144
    pnw_code(48 + v, 8)
    ret
  end
  if v < 256
    pnw_code(400 + v - 144, 9)
    ret
  end
  if v < 280
    pnw_code(v - 256, 7)
    ret
  end
  pnw_code(192 + v - 280, 8)
endfn

; a match of n bytes (3..258) d bytes back (1..32768)
fn pnw_match n:i64 d:i64
  ; length: symbol 257 + i with e extra bits, starting at base
  sy = 285
  ex = 0
  bs = 258
  if n < 258
    i = 0
    bs = 3
    loop
      ex = 0
      if i >= 8
        ex = (i - 4) / 4
      end
      if n < bs + (1 << ex)
        break
      end
      bs += 1 << ex
      i += 1
    end
    sy = 257 + i
  end
  pnw_sym(sy)
  if ex > 0
    pnw_bits(n - bs, ex)
  end
  i = 0
  bs = 1
  loop
    ex = 0
    if i >= 4
      ex = (i - 2) / 2
    end
    if d < bs + (1 << ex)
      break
    end
    bs += 1 << ex
    i += 1
  end
  pnw_code(i, 5)
  if ex > 0
    pnw_bits(d - bs, ex)
  end
endfn

fn pnw_crc from:i64 to:i64 -> i64
  t = static PNWC
  if t.u32[1] == 0
    for i 0 256
      c = i
      for k 0 8
        if c & 1 != 0
          c = (c >> 1) ^ 0xedb88320
        else
          c = c >> 1
        end
      end
      t.u32[i] = c
    end
  end
  o = static PNWO
  c = 0xffffffff
  for i from to
    c = t.u32[(c ^ o[i]) & 255] ^ (c >> 8)
  end
  ret c ^ 0xffffffff
endfn

fn pnw_abs v:i64 -> i64
  if v > 127
    ret 256 - v
  end
  ret v
endfn

; the rows into PNWF, each filtered the way that leaves the smallest sum; returns the bytes
fn pnw_rows base:i64 w:i64 h:i64 -> i64
  im = static VIMG
  f = static PNWF
  p = 0
  for y 0 h
    row = base + y * PIX_W
    s0 = 0
    s1 = 0
    s2 = 0
    for x 0 w
      c = im.u32[row + x]
      l = 0
      if x > 0
        l = im.u32[row + x - 1]
      end
      u = 0
      if y > 0
        u = im.u32[row - PIX_W + x]
      end
      for k 0 3
        sh = 16 - k * 8
        v = (c >> sh) & 255
        s0 += pnw_abs(v)
        s1 += pnw_abs((v - ((l >> sh) & 255)) & 255)
        s2 += pnw_abs((v - ((u >> sh) & 255)) & 255)
      end
    end
    ft = 0
    if s1 < s0
      ft = 1
      s0 = s1
    end
    if s2 < s0
      ft = 2
    end
    f[p] = ft
    p += 1
    for x 0 w
      c = im.u32[row + x]
      l = 0
      if ft == 1
        if x > 0
          l = im.u32[row + x - 1]
        end
      end
      if ft == 2
        if y > 0
          l = im.u32[row - PIX_W + x]
        end
      end
      f[p] = ((c >> 16) - (l >> 16)) & 255
      f[p + 1] = ((c >> 8) - (l >> 8)) & 255
      f[p + 2] = (c - l) & 255
      p += 3
    end
  end
  ret p
endfn

; PNWF[0 .. n) as one zlib stream into PNWO
fn pnw_deflate n:i64
  f = static PNWF
  hd = static PNWH
  for i 0 65536
    hd.u32[i] = 0
  end
  pnw_byte(0x78)
  pnw_byte(0x9c)
  pnw_s(1, 0)
  pnw_s(2, 0)
  ; the last block, fixed codes
  pnw_bits(3, 3)
  a = 1
  b = 0
  i = 0
  while i < n
    m = 0
    d = 0
    if i + 3 <= n
      hh = ((f[i] << 10) ^ (f[i + 1] << 5) ^ f[i + 2]) & 65535
      c = hd.u32[hh]
      hd.u32[hh] = i + 1
      if c != 0
        c -= 1
        d = i - c
        if d <= 32768
          top = imin(258, n - i)
          while m < top
            if f[c + m] != f[i + m]
              break
            end
            m += 1
          end
        end
      end
    end
    if m >= 4
      pnw_match(m, d)
    else
      m = 1
      pnw_sym(f[i])
    end
    for k 0 m
      a += f[i + k]
      if a >= 65521
        a -= 65521
      end
      b += a
      if b >= 65521
        b -= 65521
      end
    end
    ; the places inside a short match are remembered too; a long run needs only its start
    if m > 1
      if m <= 16
        for k 1 m
          j = i + k
          if j + 3 <= n
            hh = ((f[j] << 10) ^ (f[j + 1] << 5) ^ f[j + 2]) & 65535
            hd.u32[hh] = j + 1
          end
        end
      end
    end
    i += m
  end
  pnw_sym(256)
  if pnw_g(2) > 0
    pnw_bits(0, 8 - pnw_g(2))
  end
  pnw_be32((b << 16) | a)
endfn

; the picture of w x h at pixel base of VIMG as a PNG file in PNWO: its bytes, or 0 when it is too large for the room
fn pnw_png base:i64 w:i64 h:i64 -> i64
  if w < 1
    ret 0
  end
  if h < 1
    ret 0
  end
  f = static PNWF
  if h * (w * 3 + 1) > len(f)
    ret 0
  end
  for i 0 8
    pnw_s(i, 0)
  end
  pnw_be32(0x89504e47)
  pnw_be32(0x0d0a1a0a)
  pnw_be32(13)
  pnw_be32(0x49484452)
  pnw_be32(w)
  pnw_be32(h)
  pnw_byte(8)
  pnw_byte(2)
  pnw_byte(0)
  pnw_byte(0)
  pnw_byte(0)
  pnw_be32(pnw_crc(12, 29))
  ; IDAT: its length is known when it is written
  at = pnw_g(0)
  pnw_be32(0)
  pnw_be32(0x49444154)
  pnw_deflate(pnw_rows(base, w, h))
  e = pnw_g(0)
  o = static PNWO
  n = e - at - 8
  if pnw_g(5) == 0
    o[at] = (n >> 24) & 255
    o[at + 1] = (n >> 16) & 255
    o[at + 2] = (n >> 8) & 255
    o[at + 3] = n & 255
  end
  pnw_be32(pnw_crc(at + 4, e))
  pnw_be32(0)
  pnw_be32(0x49454e44)
  pnw_be32(0xae426082)
  if pnw_g(5) != 0
    ret 0
  end
  ret pnw_g(0)
endfn
