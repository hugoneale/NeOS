; shell/unlz.p: the programs NeOS brings along, unpacked. prog/gen.py packs them with LZMA (raw, lc 3, lp 0, pb 0): half the size of
; the plain copies it wrote before, and every byte there costs more than two in the code of the image. Compact P-Type.
; in: the pack where it lies behind the code, a byte at a time (uw_pack_byte, shell/usrwin.p), n bytes. Out: UPK, as large as the
; programs are (build/proggen.p). Whatever stands in the pack, nothing outside the two is read or written.
; 0 the range, 1 the code, 2 the next byte of the pack, 3 how many there are
static LZS 64
; how likely the next bit is 0, of 2048: 0 a match (by state), 12 a repeat, 24 36 48 which one, 60 a single byte of it, 72 distances,
; 328 their middle bits, 456 their lowest, 472 and 760 lengths, 1048 the bytes themselves
static LZP 16384
const LZ_PROBS 7192

fn lz_byte -> i64 !hw
  s = static LZS
  i = s.u64[2]
  s.u64[2] = i + 1
  if i u>= s.u64[3]
    ret 0
  end
  ret uw_pack_byte(i)
endfn

fn lz_bit i:i64 -> i64 !hw
  s = static LZS
  p = static LZP
  r = s.u64[0]
  c = s.u64[1]
  v = p.u16[i]
  b = (r >> 11) * v
  bit = 0
  if c u< b
    r = b
    p.u16[i] = v + ((2048 - v) >> 5)
  else
    r = r - b
    c = c - b
    p.u16[i] = v - (v >> 5)
    bit = 1
  end
  if r u< 16777216
    r = r << 8
    c = (c << 8) | lz_byte()
  end
  s.u64[0] = r
  s.u64[1] = c
  ret bit
endfn

; n bits, the highest first, each by those before it
fn lz_tree o:i64 n:i64 -> i64 !hw
  m = 1
  for i 0 n
    m = m * 2 + lz_bit(o + m)
  end
  ret m - (1 << n)
endfn

; the same, the lowest first
fn lz_low o:i64 n:i64 -> i64 !hw
  m = 1
  r = 0
  for i 0 n
    b = lz_bit(o + m)
    m = m * 2 + b
    r = r | (b << i)
  end
  ret r
endfn

; n bits that are as likely 0 as 1
fn lz_even n:i64 -> i64 !hw
  s = static LZS
  v = 0
  for i 0 n
    r = s.u64[0] >> 1
    c = s.u64[1]
    v = v * 2
    if c u>= r
      c = c - r
      v += 1
    end
    if r u< 16777216
      r = r << 8
      c = (c << 8) | lz_byte()
    end
    s.u64[0] = r
    s.u64[1] = c
  end
  ret v
endfn

fn lz_len o:i64 -> i64 !hw
  if lz_bit(o) == 0
    ret 2 + lz_tree(o + 8, 3)
  end
  if lz_bit(o + 1) == 0
    ret 10 + lz_tree(o + 16, 3)
  end
  ret 18 + lz_tree(o + 32, 8)
endfn

; how far back a match of `len` bytes lies
fn lz_dist len:i64 -> i64 !hw
  k = len - 2
  if k > 3
    k = 3
  end
  d = lz_tree(72 + k * 64, 6)
  if d < 4
    ret d + 1
  end
  n = (d >> 1) - 1
  a = (2 | (d & 1)) << n
  if d < 14
    ret a + lz_low(328 + a - d, n) + 1
  end
  a = a + (lz_even(n - 4) << 4)
  ret a + lz_low(456, 4) + 1
endfn

; n packed bytes to `want` plain ones: 1, or 0 when they are damaged
fn unlz n:i64 want:i64 -> i64 !hw
  s = static LZS
  p = static LZP
  o = static UPK
  if want u> len(o)
    ret 0
  end
  for i 0 LZ_PROBS
    p.u16[i] = 1024
  end
  s.u64[0] = 0xffffffff
  s.u64[1] = 0
  s.u64[2] = 1
  s.u64[3] = n
  for i 0 4
    s.u64[1] = (s.u64[1] << 8) | lz_byte()
  end
  w = 0
  st = 0
  d0 = 1
  d1 = 1
  d2 = 1
  d3 = 1
  d = 1
  while w u< want
    if s.u64[2] u> n + 8
      ret 0
    end
    if lz_bit(st) == 0
      prev = 0
      if w != 0
        prev = o[w - 1]
      end
      q = 1048 + (prev >> 5) * 768
      m = 1
      if st >= 7
        ; after a match the byte the match would have gone on with tells much about this one
        if d0 u> w
          ret 0
        end
        g = o[w - d0]
        while m < 256
          g = g << 1
          h = g & 256
          b = lz_bit(q + 256 + h + m)
          m = m * 2 + b
          if (h >> 8) != b break
        end
      end
      while m < 256
        m = m * 2 + lz_bit(q + m)
      end
      o[w] = m & 255
      w += 1
      if st < 4
        st = 0
      else
        if st < 10
          st = st - 3
        else
          st = st - 6
        end
      end
    else
      len = 0
      if lz_bit(12 + st) == 0
        d3 = d2
        d2 = d1
        d1 = d0
        len = lz_len(472)
        d0 = lz_dist(len)
        if st < 7
          st = 7
        else
          st = 10
        end
      else
        if lz_bit(24 + st) == 0
          if lz_bit(60 + st) == 0
            len = 1
          end
        else
          if lz_bit(36 + st) == 0
            d = d1
          else
            if lz_bit(48 + st) == 0
              d = d2
            else
              d = d3
              d3 = d2
            end
            d2 = d1
          end
          d1 = d0
          d0 = d
        end
        if len == 0
          len = lz_len(760)
          if st < 7
            st = 8
          else
            st = 11
          end
        else
          if st < 7
            st = 9
          else
            st = 11
          end
        end
      end
      if d0 u> w
        ret 0
      end
      if len u> want - w
        ret 0
      end
      for i 0 len
        o[w] = o[w - d0]
        w += 1
      end
    end
  end
  ret 1
endfn

; prog/gen.py wrote where each call and jump goes counted from the start of the bytes, so that calls of one function read alike: back
; to how far away it lies
fn lz_calls o:buf n:i64
  i = 0
  n = n - 4
  while i < n
    c = o[i] & 0xfe
    i = i + 1
    if c == 0xe8
      v = o[i] | (o[i + 1] << 8) | (o[i + 2] << 16) | (o[i + 3] << 24)
      v = v - i
      o[i] = v & 255
      o[i + 1] = (v >> 8) & 255
      o[i + 2] = (v >> 16) & 255
      o[i + 3] = (v >> 24) & 255
      i = i + 4
    end
  end
endfn
