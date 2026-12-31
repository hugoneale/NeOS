; apps/pngz.p: a picture written as PNG a row at a time, in little memory. 8 bits each of red, green and blue; every row filtered
; (none, left or up, whichever leaves the smallest numbers) and packed with deflate's fixed codes, with matches found through one table
; of the places three bytes were last seen in the last 32768. The file comes out in pieces of a few thousand bytes:
;   pnz_begin(w, h)          1, or 0 for a picture wider than 4096 or empty
;   pnz_row(src, at, up)     the next row: its pixels at src.u32[at ..], the row above it at src.u32[up ..] (up < 0 for the first)
;   n = pnz_take()           after any row and after the end: when n > 0, PNZO[0 .. n) is the next piece of the file
;   pnz_end()                after the last row; then one more pnz_take
; Whole numbers, no allocation. The desktop's screenshots (shell/shot.p), the Image Viewer's copies and apps/picw.p write with it.
const PNZ_WMAX 4096
; the piece of the file being made: a row adds at most 14 KB to it
static PNZO 40960
; the filtered bytes last packed, at least 32768 of them, and the row being packed
static PNZF 65536
; where three bytes were last seen in the whole stream, + 1
static PNZH 131072
static PNWC 2048
; 0 bytes in PNZO, 1 bits waiting, 2 how many, 3 4 the two sums of adler32, 5 1 when PNZO ran over, 6 where the open IDAT begins + 1,
; 7 width, 8 place in the stream of PNZF[0], 9 bytes in PNZF, 10 bytes of them packed
static PNWS 128

fn pnw_g k:i64 -> i64
  s = static PNWS
  ret s.u64[k]
endfn

fn pnw_s k:i64 v:i64
  s = static PNWS
  s.u64[k] = v
endfn

fn pnw_byte v:i64
  o = static PNZO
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

fn pnz_crc from:i64 to:i64 -> i64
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
  o = static PNZO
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

; the IDAT that is open is closed: its length in front and its check behind
fn pnz_shut
  at = pnw_g(6)
  if at == 0
    ret
  end
  at -= 1
  e = pnw_g(0)
  n = e - at - 8
  o = static PNZO
  if pnw_g(5) == 0
    o[at] = (n >> 24) & 255
    o[at + 1] = (n >> 16) & 255
    o[at + 2] = (n >> 8) & 255
    o[at + 3] = n & 255
  end
  pnw_be32(pnz_crc(at + 4, e))
  pnw_s(6, 0)
endfn

fn pnz_open
  if pnw_g(6) != 0
    ret
  end
  pnw_s(6, pnw_g(0) + 1)
  pnw_be32(0)
  pnw_be32(0x49444154)
endfn

fn pnz_begin w:i64 h:i64 -> i64
  if w < 1
    ret 0
  end
  if h < 1
    ret 0
  end
  if w > PNZ_WMAX
    ret 0
  end
  for i 0 16
    pnw_s(i, 0)
  end
  hd = static PNZH
  for i 0 32768
    hd.u32[i] = 0
  end
  pnw_s(7, w)
  pnw_s(3, 1)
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
  pnw_be32(pnz_crc(12, 29))
  pnz_open()
  pnw_byte(0x78)
  pnw_byte(0x9c)
  ; one block, the last, in the fixed codes
  pnw_bits(3, 3)
  ret 1
endfn

; PNZF[from .. to) packed; what lies before from can be pointed back at
fn pnz_pack from:i64 to:i64
  f = static PNZF
  hd = static PNZH
  s = static PNWS
  base = s.u64[8]
  a = s.u64[3]
  b = s.u64[4]
  i = from
  while i < to
    m = 0
    d = 0
    if i + 3 <= to
      hh = ((f[i] << 10) ^ (f[i + 1] << 5) ^ f[i + 2]) & 32767
      c = hd.u32[hh]
      hd.u32[hh] = base + i + 1
      if c > base
        c = c - 1 - base
        d = i - c
        if d <= 32768
          top = imin(258, to - i)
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
          if j + 3 <= to
            hh = ((f[j] << 10) ^ (f[j + 1] << 5) ^ f[j + 2]) & 32767
            hd.u32[hh] = base + j + 1
          end
        end
      end
    end
    i += m
  end
  s.u64[3] = a
  s.u64[4] = b
endfn

fn pnz_row src:buf at:i64 up:i64
  w = pnw_g(7)
  if w == 0
    ret
  end
  pnz_open()
  f = static PNZF
  p = pnw_g(9)
  ; room for this row: the oldest bytes go, 32768 stay
  if p + w * 3 + 1 > len(f)
    sh = p - 32768
    for i 0 32768
      f[i] = f[sh + i]
    end
    pnw_s(8, pnw_g(8) + sh)
    p = 32768
  end
  s0 = 0
  s1 = 0
  s2 = 0
  for x 0 w
    c = src.u32[at + x]
    l = 0
    if x > 0
      l = src.u32[at + x - 1]
    end
    u = 0
    if up >= 0
      u = src.u32[up + x]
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
  from = p
  f[p] = ft
  p += 1
  for x 0 w
    c = src.u32[at + x]
    l = 0
    if ft == 1
      if x > 0
        l = src.u32[at + x - 1]
      end
    end
    if ft == 2
      if up >= 0
        l = src.u32[up + x]
      end
    end
    f[p] = ((c >> 16) - (l >> 16)) & 255
    f[p + 1] = ((c >> 8) - (l >> 8)) & 255
    f[p + 2] = (c - l) & 255
    p += 3
  end
  pnw_s(9, p)
  pnz_pack(from, p)
endfn

; after the last row: the end of the packed stream, its sum, and the end of the file
fn pnz_end
  if pnw_g(7) == 0
    ret
  end
  pnz_open()
  pnw_sym(256)
  if pnw_g(2) > 0
    pnw_bits(0, 8 - pnw_g(2))
  end
  pnw_be32((pnw_g(4) << 16) | pnw_g(3))
  pnz_shut()
  pnw_be32(0)
  pnw_be32(0x49454e44)
  pnw_be32(0xae426082)
  pnw_s(7, 0)
endfn

; the bytes of PNZO that are ready for the file: all of it once there are 16 KB or the picture has ended, else 0. -1 when it ran over
fn pnz_take -> i64
  if pnw_g(5) != 0
    ret 0 - 1
  end
  n = pnw_g(0)
  if pnw_g(7) != 0
    if n < 16384
      ret 0
    end
  end
  pnz_shut()
  n = pnw_g(0)
  pnw_s(0, 0)
  ret n
endfn

; the picture of w x h at src.u32[base ..], its rows stride pixels apart, into the file f from its first byte: the bytes written, or 0
; when the drive would not take them (what was written then stays: the caller removes the file)
fn pnz_file f:i64 src:buf base:i64 whs:i64 -> i64
  w = (whs >> 32) & 65535
  h = (whs >> 48) & 65535
  stride = whs & 0xffffffff
  if pnz_begin(w, h) == 0
    ret 0
  end
  o = static PNZO
  off = 0
  y = 0
  loop
    if y < h
      up = 0 - 1
      if y > 0
        up = base + (y - 1) * stride
      end
      pnz_row(src, base + y * stride, up)
    else
      pnz_end()
    end
    n = pnz_take()
    if n < 0
      ret 0
    end
    if n > 0
      d = slice o 0 n
      if afs_write(f, off, d, n) != n
        ret 0
      end
      off += n
    end
    if y >= h
      break
    end
    y += 1
  end
  ret off
endfn
