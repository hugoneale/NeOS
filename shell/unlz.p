; Compact P-Type (lowered by `p op` in the build). LZMA as Python's lzma module writes it (raw, no heading), for the pack of programs
; that lies behind the system's code (prog/gen.py packs, shell/usrwin.p unpacks).
; The coder: LZS 0 range, 1 code, 2 the next byte of the input; LZQ the chances, 11 bits each
static LZS 32
static LZQ 65536
; where in LZQ each table begins, in entries
const LZ_REP 192
const LZ_REPG0 204
const LZ_REPG1 216
const LZ_REPG2 228
const LZ_REP0L 240
const LZ_SLOT 432
const LZ_SPEC 688
const LZ_ALIGN 804
const LZ_LEN 820
const LZ_RLEN 1334
const LZ_LIT 1848
; how the pack was made: 3 bits of the byte before choose the table for a byte, no bits of the place
const LZ_LC 3
const LZ_PM 0

; one bit with the chance at i
fn lz_bit z:buf i:i64 -> i64
  v = 0
  s = static LZS
  q = static LZQ
  r = s.u64[0]
  c = s.u64[1]
  p = q.u16[i]
  b = (r >> 11) * p
  if c < b
    q.u16[i] = p + ((2048 - p) >> 5)
    r = b
    v = 0
  else
    q.u16[i] = p - (p >> 5)
    r = r - b
    c = c - b
    v = 1
  end
  if r < 0x1000000
    k = s.u64[2]
    r = r << 8
    c = (c << 8) | z[k]
    s.u64[2] = k + 1
  end
  s.u64[0] = r
  s.u64[1] = c
  ret v
endfn

; n bits, each with the chance that the ones before it lead to; the highest first
fn lz_tree z:buf t:i64 n:i64 -> i64
  m = 1
  for i 0 n
    m = m * 2 + lz_bit(z, t + m)
  end
  ret m - (1 << n)
endfn

; the lowest first
fn lz_rtree z:buf t:i64 n:i64 -> i64
  m = 1
  v = 0
  for i 0 n
    b = lz_bit(z, t + m)
    m = m * 2 + b
    v = v | (b << i)
  end
  ret v
endfn

; n bits that are as likely 0 as 1
fn lz_direct z:buf n:i64 -> i64
  s = static LZS
  r = s.u64[0]
  c = s.u64[1]
  k = s.u64[2]
  v = 0
  for i 0 n
    r = r >> 1
    v = v * 2
    if c >= r
      c = c - r
      v = v + 1
    end
    if r < 0x1000000
      r = r << 8
      c = (c << 8) | z[k]
      k = k + 1
    end
  end
  s.u64[0] = r
  s.u64[1] = c
  s.u64[2] = k
  ret v
endfn

fn lz_len z:buf t:i64 ps:i64 -> i64
  if lz_bit(z, t) == 0
    ret 2 + lz_tree(z, t + 2 + ps * 8, 3)
  end
  if lz_bit(z, t + 1) == 0
    ret 10 + lz_tree(z, t + 130 + ps * 8, 3)
  end
  ret 18 + lz_tree(z, t + 258, 8)
endfn

; one byte; before: the byte in front of it, m: the byte the last distance points at (256: the last thing was a byte too)
fn lz_byte z:buf before:i64 m:i64 -> i64
  t = LZ_LIT + (before >> (8 - LZ_LC)) * 768
  y = 1
  if m < 256
    loop
      if y >= 256
        ret y & 255
      end
      m = m * 2
      a = m & 256
      b = lz_bit(z, t + 256 + a + y)
      y = y * 2 + b
      if a != b * 256
        break
      end
    end
  end
  while y < 256
    y = y * 2 + lz_bit(z, t + y)
  end
  ret y & 255
endfn

; the packed bytes z become n bytes in o; 1 when all of them were there
fn lz_unpack z:buf o:buf n:i64 -> i64
  i = 0
  d = 0
  s = static LZS
  q = static LZQ
  top = len z
  if top < 32
    ret 0
  end
  top = top - 24
  k = (LZ_LIT + (768 << LZ_LC)) / 4
  for i 0 k
    q.u64[i] = 0x0400040004000400
  end
  c = 0
  for i 1 5
    c = (c << 8) | z[i]
  end
  s.u64[0] = 0xffffffff
  s.u64[1] = c
  s.u64[2] = 5
  st = 0
  r0 = 0
  r1 = 0
  r2 = 0
  r3 = 0
  w = 0
  while w < n
    ; damaged bytes end here, not outside the pack
    if s.u64[2] > top
      ret 0
    end
    ps = w & LZ_PM
    if lz_bit(z, st * 16 + ps) == 0
      b = 0
      if w != 0
        b = o[w - 1]
      end
      m = 256
      if st >= 7
        m = o[w - r0 - 1]
      end
      o[w] = lz_byte(z, b, m)
      w = w + 1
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
      l = 0
      if lz_bit(z, LZ_REP + st) == 0
        r3 = r2
        r2 = r1
        r1 = r0
        l = lz_len(z, LZ_LEN, ps)
        k = l - 2
        if k > 3
          k = 3
        end
        r0 = lz_tree(z, LZ_SLOT + k * 64, 6)
        if r0 > 3
          d = r0
          k = (d >> 1) - 1
          r0 = (2 | (d & 1)) << k
          if d < 14
            r0 = r0 + lz_rtree(z, LZ_SPEC + r0 - d, k)
          else
            v = lz_direct(z, k - 4)
            r0 = r0 + (v << 4)
            r0 = r0 + lz_rtree(z, LZ_ALIGN, 4)
          end
        end
        if st < 7
          st = 7
        else
          st = 10
        end
      else
        if lz_bit(z, LZ_REPG0 + st) == 0
          if lz_bit(z, LZ_REP0L + st * 16 + ps) == 0
            l = 1
          end
        else
          if lz_bit(z, LZ_REPG1 + st) == 0
            d = r1
          else
            if lz_bit(z, LZ_REPG2 + st) == 0
              d = r2
            else
              d = r3
              r3 = r2
            end
            r2 = r1
          end
          r1 = r0
          r0 = d
        end
        if l == 1
          if st < 7
            st = 9
          else
            st = 11
          end
        else
          l = lz_len(z, LZ_RLEN, ps)
          if st < 7
            st = 8
          else
            st = 11
          end
        end
      end
      if r0 >= w
        ret 0
      end
      if l > n - w
        ret 0
      end
      k = w - r0 - 1
      for i 0 l
        o[w + i] = o[k + i]
      end
      w = w + l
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
