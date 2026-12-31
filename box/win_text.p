; box/win_text.p: text and numbers of the C library for the program in the box (after box/win_crt.p): the printf family, reading
; numbers, and the small functions on strings and letters. A number with a point is written from its exact value, digit by digit (every
; double is a finite decimal), and rounded once, to the nearest, a tie to the even digit.
;
; Where the text goes. WPS: 0 what (0 standard output, 1 an open file, 2 the program's memory), 1 the file or the address, 2 the room
; there, 3 how much was written or would have been, 4 bytes waiting for standard output
static WPS 40
; the exact number: limbs of nine digits, the highest first; WPT_P of them before the point. Then its digits
const WPT_P 36
const WPT_N 160
static WPL 1280
static WPG 1448
; what one number becomes before it is padded, and the parts of the format: 0 flags, 1 width, 2 precision or -1, 3 length so far
static WPB 1100
static WPF 32
const WPX_LEFT 1
const WPX_PLUS 2
const WPX_SPACE 4
const WPX_ALT 8
const WPX_ZERO 16
static WPR 16

fn wt_drain !hw !os
  p = static WPS
  if p.u64[4] != 0
    s = static WB
    wb_out(s.u64[WB_TEB] + 4096 + 0xd20, p.u64[4])
    p.u64[4] = 0
  end
endfn

fn wt_c c:i64 !hw !os
  p = static WPS
  n = p.u64[3]
  p.u64[3] = n + 1
  if p.u64[0] == 0
    s = static WB
    wp8(s.u64[WB_TEB] + 4096 + 0xd20 + p.u64[4], c)
    p.u64[4] = p.u64[4] + 1
    if p.u64[4] == 8
      wt_drain()
    end
  end
  if p.u64[0] == 1
    x = wh_putc(p.u64[1], c)
  end
  if p.u64[0] == 2
    if n u< p.u64[2]
      if wg_ok(p.u64[1] + n, 1) != 0
        wp8(p.u64[1] + n, c)
      end
    end
  end
endfn

fn wt_rep c:i64 n:i64 !hw !os
  for i 0 n
    wt_c(c)
  end
endfn

; add a letter to WPB
fn wt_b c:i64
  b = static WPB
  f = static WPF
  n = f.u64[3]
  if n < 1100
    b[n] = c
    f.u64[3] = n + 1
  end
endfn

; WPB goes out, filled up to the width. pre: how many letters at its start are a sign or 0x, which stay before filling zeros
fn wt_pad pre:i64 !hw !os
  b = static WPB
  f = static WPF
  n = f.u64[3]
  fill = imax2(f.u64[1] - n, 0)
  fl = f.u64[0]
  if fl & WPX_LEFT != 0
    for i 0 n
      wt_c(b[i])
    end
    wt_rep(32, fill)
    ret
  end
  if fl & WPX_ZERO != 0
    for i 0 pre
      wt_c(b[i])
    end
    wt_rep(48, fill)
    for i pre n
      wt_c(b[i])
    end
    ret
  end
  wt_rep(32, fill)
  for i 0 n
    wt_c(b[i])
  end
endfn

fn imax2 a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn

fn wt_sign neg:i64 -> i64
  f = static WPF
  if neg != 0
    wt_b(45)
    ret 1
  end
  if f.u64[0] & WPX_PLUS != 0
    wt_b(43)
    ret 1
  end
  if f.u64[0] & WPX_SPACE != 0
    wt_b(32)
    ret 1
  end
  ret 0
endfn

; a whole number: v without a sign, neg whether it had one, base 8, 10 or 16, up for capitals; sg: it is of a kind that has a sign
fn wt_int v:i64 neg:i64 base:i64 up:i64 sg:i64 !hw !os
  f = static WPF
  t = static WPG
  f.u64[3] = 0
  pre = 0
  if sg != 0
    pre = wt_sign(neg)
  end
  if f.u64[0] & WPX_ALT != 0
    if base == 16
      if v != 0
        wt_b(48)
        wt_b(120 - up * 32)
        pre += 2
      end
    end
  end
  n = 0
  w = v
  while w != 0
    d = urem(w, base) + 48
    w = udiv(w, base)
    if d > 57
      d += 39 - up * 32
    end
    t[n] = d
    n += 1
  end
  pr = f.u64[2]
  if pr < 0
    pr = 1
  else
    ; a precision takes the place of the filling zeros
    f.u64[0] = f.u64[0] & (WPX_ZERO ^ 31)
  end
  if base == 8
    if f.u64[0] & WPX_ALT != 0
      if pr <= n
        pr = n + 1
      end
    end
  end
  if pr > 1000
    pr = 1000
  end
  for i n pr
    wt_b(48)
  end
  while n > 0
    n -= 1
    wt_b(t[n])
  end
  wt_pad(pre)
endfn

; the exact digits of the double v (its sign apart) into WPG, WPT_N * 9 of them, the point after WPT_P * 9
fn wt_exact v:i64
  l = static WPL
  g = static WPG
  for i 0 WPT_N
    l.u64[i] = 0
  end
  e = (v >> 52) & 2047
  m = v & 0xfffffffffffff
  if e == 0
    e = 1
  else
    m = m | 0x10000000000000
  end
  e -= 1075
  l.u64[WPT_P - 1] = m % 1000000000
  l.u64[WPT_P - 2] = m / 1000000000
  while e > 0
    k = 29
    if e < 29
      k = e
    end
    c = 0
    i = WPT_P
    while i > 0
      i -= 1
      x = (l.u64[i] << k) + c
      l.u64[i] = x % 1000000000
      c = x / 1000000000
    end
    e -= k
  end
  while e < 0
    k = 29
    if 0 - e < 29
      k = 0 - e
    end
    r = 0
    for i 0 WPT_N
      x = r * 1000000000 + l.u64[i]
      l.u64[i] = x >> k
      r = x & ((1 << k) - 1)
    end
    e += k
  end
  for i 0 WPT_N
    x = l.u64[i]
    j = 9
    while j > 0
      j -= 1
      g[i * 9 + j] = x % 10
      x = x / 10
    end
  end
endfn

; round WPG so that n digits stay. When that carries into a digit before all others there is room for it: the highest limb is never full
fn wt_round n:i64
  g = static WPG
  z = WPT_N * 9
  if n >= z
    ret
  end
  if n < 1
    ret
  end
  up = 0
  if g[n] > 5
    up = 1
  end
  if g[n] == 5
    a = n + 1
    for i a z
      if g[i] != 0
        up = 1
      end
    end
    if g[n - 1] & 1 != 0
      up = 1
    end
  end
  for i n z
    g[i] = 0
  end
  i = n
  while up != 0
    i -= 1
    g[i] = g[i] + 1
    up = 0
    if g[i] == 10
      g[i] = 0
      if i > 0
        up = 1
      end
    end
  end
endfn

; where the first digit that is not 0 stands in WPG, or -1
fn wt_first -> i64
  g = static WPG
  for i 0 1440
    if g[i] != 0
      ret i
    end
  end
  ret -1
endfn

; the double v as %f, %e or %g (how: 102, 101, 103), up for capitals
fn wt_dbl v:i64 how:i64 up:i64 !hw !os
  f = static WPF
  g = static WPG
  f.u64[3] = 0
  pre = wt_sign(v >> 63)
  pr = f.u64[2]
  if pr < 0
    pr = 6
  end
  if pr > 700
    pr = 700
  end
  P = WPT_P * 9
  if (v >> 52) & 2047 == 2047
    ; 1.#INF and 1.#QNAN are what msvcrt.dll writes, followed by zeros up to the precision
    w = 0x464e49232e31
    n = 6
    if v & 0xfffffffffffff != 0
      w = 0x4e414e51232e31
      n = 7
      if v == 0xfff8000000000000
        w = 0x444e49232e31
        n = 6
      end
    end
    for i 0 n
      wt_b((w >> (i * 8)) & 255)
    end
    a = n - 2
    if how == 103
      a = pr
    end
    for i a pr
      wt_b(48)
    end
    f.u64[0] = f.u64[0] & (WPX_ZERO ^ 31)
    wt_pad(pre)
    ret
  end
  wt_exact(v & 0x7fffffffffffffff)
  alt = f.u64[0] & WPX_ALT
  sci = 0
  if how == 101
    sci = 1
  end
  strip = 0
  if how == 103
    if pr == 0
      pr = 1
    end
    k = wt_first()
    if k >= 0
      wt_round(k + pr)
      k = wt_first()
    else
      k = P - 1
    end
    x = P - 1 - k
    if alt == 0
      strip = 1
    end
    if x < -4
      sci = 1
    end
    if x >= pr
      sci = 1
    end
    if sci != 0
      pr -= 1
    else
      pr -= 1 + x
    end
  end
  if sci != 0
    k = wt_first()
    x = 0
    if k >= 0
      wt_round(k + pr + 1)
      k = wt_first()
      x = P - 1 - k
    else
      k = P - 1
    end
    if strip != 0
      while pr > 0
        if g[k + pr] != 0 break
        pr -= 1
      end
    end
    wt_b(48 + g[k])
    if pr + alt > 0
      wt_b(46)
    end
    for i 0 pr
      d = 0
      if k + 1 + i < WPT_N * 9
        d = g[k + 1 + i]
      end
      wt_b(48 + d)
    end
    wt_b(101 - up * 32)
    if x < 0
      wt_b(45)
      x = 0 - x
    else
      wt_b(43)
    end
    ; three digits, as msvcrt.dll has them
    wt_b(48 + x / 100)
    wt_b(48 + x / 10 % 10)
    wt_b(48 + x % 10)
    wt_pad(pre)
    ret
  end
  wt_round(P + pr)
  k = wt_first()
  if k < 0
    k = P - 1
  end
  if k > P - 1
    k = P - 1
  end
  if strip != 0
    while pr > 0
      if g[P + pr - 1] != 0 break
      pr -= 1
    end
  end
  for i k P
    wt_b(48 + g[i])
  end
  if pr + alt > 0
    wt_b(46)
  end
  for i 0 pr
    d = 0
    if P + i < WPT_N * 9
      d = g[P + i]
    end
    wt_b(48 + d)
  end
  wt_pad(pre)
endfn

; text at address a, wide or not, at most the precision
fn wt_str a:i64 wide:i64 !hw !os
  f = static WPF
  n = 0
  lim = f.u64[2]
  if lim < 0
    lim = 0x7fffffff
  end
  loop
    if n >= lim break
    if wide != 0
      if wg_ok(a + n * 2, 2) == 0 break
      if wg16(a + n * 2) == 0 break
    else
      if wg_ok(a + n, 1) == 0 break
      if wg8(a + n) == 0 break
    end
    n += 1
  end
  fill = imax2(f.u64[1] - n, 0)
  left = f.u64[0] & WPX_LEFT
  if left == 0
    wt_rep(32, fill)
  end
  for i 0 n
    if wide != 0
      c = wg16(a + i * 2)
      if c > 255
        c = 63
      end
      wt_c(c)
    else
      wt_c(wg8(a + i))
    end
  end
  if left != 0
    wt_rep(32, fill)
  end
endfn

; the digits at address p: their value, and how many they were in WPR word 0
fn wt_num p:i64 -> i64 !hw
  r = static WPR
  v = 0
  n = 0
  loop
    if wg_ok(p + n, 1) == 0 break
    c = wg8(p + n)
    if c < 48 break
    if c > 57 break
    if v < 100000
      v = v * 10 + c - 48
    end
    n += 1
  end
  r.u64[0] = n
  ret v
endfn

; one argument written as conversion c asks. size 4 or 8 bytes, 2 and 1 for h and hh; wide for l before s and c
fn wt_one c:i64 v:i64 size:i64 wide:i64 !hw !os
  f = static WPF
  sg = 0
  if c == 100
    sg = 1
  end
  if c == 105
    sg = 1
  end
  base = 0
  if c == 117
    base = 10
  end
  if c == 120
    base = 16
  end
  if c == 88
    base = 16
  end
  if c == 111
    base = 8
  end
  if sg != 0
    base = 10
  end
  if base != 0
    k = 64 - size * 8
    neg = 0
    v = v << k
    if sg != 0
      v = sar(v, k)
      if v < 0
        neg = 1
        v = 0 - v
      end
    else
      v = v >> k
    end
    up = 0
    if c == 88
      up = 1
    end
    wt_int(v, neg, base, up, sg)
    ret
  end
  if c == 112
    f.u64[2] = 16
    wt_int(v, 0, 16, 1, 0)
    ret
  end
  if c == 115
    if v == 0
      ; (null)
      w = 0x296c6c756e28
      f.u64[3] = 0
      for i 0 6
        wt_b((w >> (i * 8)) & 255)
      end
      f.u64[0] = f.u64[0] & WPX_LEFT
      wt_pad(0)
      ret
    end
    wt_str(v, wide)
    ret
  end
  if c == 99
    f.u64[3] = 0
    wt_b(v & 255)
    f.u64[0] = f.u64[0] & WPX_LEFT
    wt_pad(0)
    ret
  end
  l = c | 32
  if l >= 101
    if l <= 103
      up = 0
      if c < 97
        up = 1
      end
      wt_dbl(v, l, up)
    end
  end
endfn

; the format at address p with its arguments at ap, eight bytes each. 0, or 2 when the program has ended over it
fn wt_format p:i64 ap:i64 -> i64 !hw !os
  f = static WPF
  r = static WPR
  loop
    if wg_ok(p, 1) == 0
      ret wb_bad(p)
    end
    c = wg8(p)
    if c == 0 break
    p += 1
    if c != 37
      wt_c(c)
    else
      fl = 0
      loop
        c = wg8(p)
        b = 0
        if c == 45
          b = WPX_LEFT
        end
        if c == 43
          b = WPX_PLUS
        end
        if c == 32
          b = WPX_SPACE
        end
        if c == 35
          b = WPX_ALT
        end
        if c == 48
          b = WPX_ZERO
        end
        if b == 0 break
        fl = fl | b
        p += 1
      end
      w = wt_num(p)
      p += r.u64[0]
      if wg8(p) == 42
        p += 1
        if wg_ok(ap, 8) == 0
          ret wb_bad(ap)
        end
        w = sar(wg64(ap) << 32, 32)
        ap += 8
        if w < 0
          fl = fl | WPX_LEFT
          w = 0 - w
        end
      end
      pr = -1
      if wg8(p) == 46
        p += 1
        pr = wt_num(p)
        p += r.u64[0]
        if wg8(p) == 42
          p += 1
          if wg_ok(ap, 8) == 0
            ret wb_bad(ap)
          end
          pr = sar(wg64(ap) << 32, 32)
          ap += 8
          if pr < 0
            pr = -1
          end
        end
      end
      f.u64[0] = fl
      f.u64[1] = w
      f.u64[2] = pr
      ; l is 32 bits on Windows; ll, I64, I, z, j and t are 64
      size = 4
      wide = 0
      loop
        c = wg8(p)
        m = 0
        if c == 104
          m = 1
          size = size / 2
        end
        if c == 108
          m = 1
          if wide != 0
            size = 8
          end
          wide = 1
        end
        if c == 119
          m = 1
          wide = 1
        end
        if c == 76
          m = 1
        end
        if c == 122
          m = 1
          size = 8
        end
        if c == 106
          m = 1
          size = 8
        end
        if c == 116
          m = 1
          size = 8
        end
        if c == 73
          m = 1
          size = 8
          if wg8(p + 1) == 54
            m = 3
          end
          if wg8(p + 1) == 51
            m = 3
            size = 4
          end
        end
        if m == 0 break
        p += m
      end
      if size == 0
        size = 1
      end
      if c == 83
        c = 115
        wide = 1
      end
      if c == 67
        c = 99
      end
      if c == 0
        ret 0
      end
      p += 1
      if c == 37
        wt_c(37)
      else
        if wg_ok(ap, 8) == 0
          ret wb_bad(ap)
        end
        wt_one(c, wg64(ap), size, wide)
        ap += 8
      end
    end
  end
  ret 0
endfn

; the printf family: k says where it goes and which arguments it has. 1 answered, 2 the program has ended
fn wt_printf f:i64 -> i64 !hw !os
  c = static WBC
  p = static WPS
  s = static WB
  ; the first four arguments into the room the caller keeps for them, so that all stand in one row
  sp = c.u64[19]
  if wg_ok(sp + 8, 32) == 0
    ret wb_bad(sp)
  end
  wp64(sp + 8, c.u64[13])
  wp64(sp + 16, c.u64[12])
  wp64(sp + 24, c.u64[7])
  wp64(sp + 32, c.u64[6])
  ; how many arguments come before the format, whether a list follows it, and whether a room is told
  at = 1
  list = 0
  room = -1
  p.u64[0] = 2
  if f == WBF_PRINTF
    at = 0
  end
  if f == WBF_VPRINTF
    at = 0
    list = 1
  end
  if f == WBF_VFPRINTF
    list = 1
  end
  if f == WBF_VSPRINTF
    list = 1
  end
  if f == WBF_U_SNPRINTF
    at = 2
    room = c.u64[12]
  end
  if f == WBF_U_VSNPRINTF
    at = 2
    room = c.u64[12]
    list = 1
  end
  if at == 0
    p.u64[0] = 0
  end
  st = 0
  if f == WBF_FPRINTF
    st = 1
  end
  if f == WBF_VFPRINTF
    st = 1
  end
  p.u64[1] = c.u64[13]
  if st != 0
    if wb_isout(c.u64[13]) != 0
      p.u64[0] = 0
    else
      k = wh_stream(c.u64[13])
      if k < 0
        c.u64[14] = 0xffffffff
        ret 1
      end
      p.u64[0] = 1
      p.u64[1] = k
    end
  end
  p.u64[2] = room
  p.u64[3] = 0
  p.u64[4] = 0
  fm = wg64(sp + 8 + at * 8)
  ap = sp + 16 + at * 8
  if list != 0
    ap = wg64(ap)
  end
  r = wt_format(fm, ap)
  if r != 0
    ret 2
  end
  wt_drain()
  n = p.u64[3]
  if p.u64[0] == 2
    ; the zero at the end, where there is room; without it, -1, as these functions do
    if n u< room
      if wg_ok(p.u64[1] + n, 1) == 0
        ret wb_bad(p.u64[1] + n)
      end
      wp8(p.u64[1] + n, 0)
    else
      if n != room
        n = 0xffffffff
      end
    end
  end
  c.u64[14] = n
  ret 1
endfn

; ---- reading a whole number: base 0 finds it out; lim: bits of the answer; sg: it may be below 0. endp gets where it stopped, when not 0
fn wt_read a:i64 endp:i64 base:i64 lim:i64 sg:i64 -> i64 !hw
  p = a
  c = 0
  loop
    c = 0
    if wg_ok(p, 1) != 0
      c = wg8(p)
    end
    sp = 0
    if c == 32
      sp = 1
    end
    if c >= 9
      if c <= 13
        sp = 1
      end
    end
    if sp == 0 break
    p += 1
  end
  neg = 0
  if c == 45
    neg = 1
    p += 1
  end
  if c == 43
    p += 1
  end
  z = wt_at(p)
  x = wt_at(p + 1) | 32
  hex = 0
  if z == 48
    if x == 120
      if wt_digit(wt_at(p + 2)) < 16
        hex = 1
      end
    end
  end
  if base == 0
    base = 10
    if z == 48
      base = 8
    end
    if hex != 0
      base = 16
    end
  end
  if base == 16
    if hex != 0
      p += 2
    end
  end
  v = 0
  n = 0
  over = 0
  top = -1
  if lim != 64
    top = (1 << lim) - 1
  end
  loop
    d = wt_digit(wt_at(p))
    if d >= base break
    if v u> udiv(top - d, base)
      over = 1
    end
    v = v * base + d
    p += 1
    n += 1
  end
  if endp != 0
    if wg_ok(endp, 8) != 0
      e = p
      if n == 0
        e = a
      end
      wp64(endp, e)
    end
  end
  if sg != 0
    m = 1 << (lim - 1)
    if v u> m - 1
      if neg == 0
        over = 1
      end
      if v u> m
        over = 1
      end
    end
    if over != 0
      wt_range()
      ret m - 1 + neg
    end
  else
    if over != 0
      wt_range()
      ret top
    end
  end
  if neg != 0
    v = 0 - v
  end
  ret v
endfn

fn wt_range !hw
  s = static WB
  wp32(s.u64[WB_CTEB] + 4096 + 0xa00, 34)
endfn

fn wt_at p:i64 -> i64 !hw
  if wg_ok(p, 1) == 0
    ret 0
  end
  ret wg8(p)
endfn

fn wt_digit c:i64 -> i64
  if c >= 48
    if c <= 57
      ret c - 48
    end
  end
  l = c | 32
  if l >= 97
    if l <= 122
      ret l - 87
    end
  end
  ret 99
endfn

fn wt_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; two texts compared without regard to capitals, at most n letters
fn wt_icmp a:i64 b:i64 n:i64 -> i64 !hw
  i = 0
  while i u< n
    x = wt_low(wt_at(a + i))
    y = wt_low(wt_at(b + i))
    if x != y
      ret x - y
    end
    if x == 0 break
    i += 1
  end
  ret 0
endfn

; what kind of letter c is: bits 1 capital, 2 small, 4 digit, 8 space, 16 mark, 32 control, 64 other hexadecimal letter
fn wt_kind c:i64 -> i64
  if c < 0
    ret 0
  end
  if c > 126
    if c == 127
      ret 32
    end
    ret 0
  end
  if c < 32
    r = 32
    if c >= 9
      if c <= 13
        r = 40
      end
    end
    ret r
  end
  if c == 32
    ret 8
  end
  if wt_digit(c) < 10
    ret 4
  end
  l = c | 32
  if l >= 97
    if l <= 122
      r = 2
      if c < 97
        r = 1
      end
      if l <= 102
        r = r | 64
      end
      ret r
    end
  end
  ret 16
endfn

; copy up to n letters of text b to address a; fill: zeros up to n. The place after the last letter, or -1 when the program has ended
fn wt_copy a:i64 b:i64 n:i64 fill:i64 -> i64 !hw
  i = 0
  while i u< n
    if wg_ok(b + i, 1) == 0
      x = wb_bad(b + i)
      ret -1
    end
    c = wg8(b + i)
    if c == 0 break
    if wg_ok(a + i, 1) == 0
      x = wb_bad(a + i)
      ret -1
    end
    wp8(a + i, c)
    i += 1
  end
  e = a + i
  if fill != 0
    while i u< n
      if wg_ok(a + i, 1) == 0
        x = wb_bad(a + i)
        ret -1
      end
      wp8(a + i, 0)
      i += 1
    end
  end
  ret e
endfn

; sort n things of size z at a by the program's own function: a heap, so it needs no room and never takes the time of a square
fn wt_swap a:i64 b:i64 z:i64 !hw
  for i 0 z
    x = wg8(a + i)
    wp8(a + i, wg8(b + i))
    wp8(b + i, x)
  end
endfn

; -1, 0 or 1 as the program's function says, or 2 when it ended
fn wt_ask fn_:i64 a:i64 b:i64 -> i64 !hw !os
  if wb_callg(fn_, a, b) != 0
    ret 2
  end
  s = static WB
  r = sar(s.u64[WB_CBRAX] << 32, 32)
  if r < 0
    ret -1
  end
  if r > 0
    ret 1
  end
  ret 0
endfn

fn wt_sift a:i64 i:i64 n:i64 z:i64 fn_:i64 -> i64 !hw !os
  loop
    k = i * 2 + 1
    if k >= n break
    if k + 1 < n
      r = wt_ask(fn_, a + k * z, a + (k + 1) * z)
      if r == 2
        ret 2
      end
      if r < 0
        k += 1
      end
    end
    r = wt_ask(fn_, a + i * z, a + k * z)
    if r == 2
      ret 2
    end
    if r >= 0 break
    wt_swap(a + i * z, a + k * z, z)
    i = k
  end
  ret 0
endfn

fn wt_sort a:i64 n:i64 z:i64 fn_:i64 -> i64 !hw !os
  if z == 0
    ret 0
  end
  if n u> udiv(WB_HEAPMAX, z)
    ret wb_bad(a)
  end
  if n < 2
    ret 0
  end
  if wg_ok(a, n * z) == 0
    ret wb_bad(a)
  end
  i = n / 2
  while i > 0
    i -= 1
    if wt_sift(a, i, n, z, fn_) != 0
      ret 2
    end
  end
  i = n - 1
  while i > 0
    wt_swap(a, a + i * z, z)
    if wt_sift(a, 0, i, z, fn_) != 0
      ret 2
    end
    i -= 1
  end
  ret 0
endfn

fn wt_find a:i64 b:i64 -> i64 !hw
  loop
    i = 0
    loop
      y = wt_at(b + i)
      if y == 0
        ret a
      end
      if wt_at(a + i) != y break
      i += 1
    end
    if wt_at(a) == 0 break
    a += 1
  end
  ret 0
endfn

; ---- what the program asks: 1 answered, 2 the program has ended, 0 not one of these
fn wt_strs f:i64 -> i64 !hw !os
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  m = 0
  if f == WBF_STRCPY
    m = 1
  end
  if f == WBF_STRCAT
    m = 2
  end
  if f == WBF_STRNCPY
    m = 3
  end
  if f == WBF_STRNCAT
    m = 4
  end
  if m != 0
    to = a0
    n = -1
    fill = 0
    if m == 2
      to = a0 + wb_strlen(a0)
    end
    if m == 4
      to = a0 + wb_strlen(a0)
      n = a2
    end
    if m == 3
      n = a2
      fill = 1
    end
    e = wt_copy(to, a1, n, fill)
    if e == -1
      ret 2
    end
    if m != 3
      if wg_ok(e, 1) == 0
        ret wb_bad(e)
      end
      wp8(e, 0)
    end
    c.u64[14] = a0
    ret 1
  end
  if f == WBF_U_STRDUP
    n = wb_strlen(a0) + 1
    r = wb_alloc(n, 16)
    if r != 0
      if wb_move(r, a0, n) != 0
        ret 2
      end
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_STRCHR
    m = 1
  end
  if f == WBF_STRRCHR
    m = 2
  end
  if f == WBF_MEMCHR
    m = 3
  end
  if m != 0
    r = 0
    n = a2
    if m != 3
      n = wb_strlen(a0) + 1
    end
    i = 0
    while i u< n
      if wt_at(a0 + i) == a1 & 255
        r = a0 + i
        if m != 2 break
      end
      i += 1
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_STRSTR
    c.u64[14] = wt_find(a0, a1)
    ret 1
  end
  if f == WBF_U_STRICMP
    c.u64[14] = wt_icmp(a0, a1, WB_HEAPMAX) & 0xffffffff
    ret 1
  end
  if f == WBF_U_STRNICMP
    c.u64[14] = wt_icmp(a0, a1, a2) & 0xffffffff
    ret 1
  end
  if f == WBF_QSORT
    if wt_sort(a0, a1, a2, c.u64[6]) != 0
      ret 2
    end
    ret 1
  end
  if f == WBF_GETENV
    c.u64[14] = 0
    ret 1
  end
  if f == WBF_RAND
    r = static WPR
    r.u64[1] = (r.u64[1] * 214013 + 2531011) & 0xffffffff
    c.u64[14] = (r.u64[1] >> 16) & 0x7fff
    ret 1
  end
  if f == WBF_SRAND
    r = static WPR
    r.u64[1] = a0 & 0xffffffff
    ret 1
  end
  if f == WBF_CLOCK
    t = syscall 6
    c.u64[14] = t * 10
    ret 1
  end
  ret 0
endfn

fn wt_nums f:i64 -> i64 !hw
  c = static WBC
  a0 = c.u64[13]
  a1 = c.u64[12]
  b = c.u64[7] & 0xffffffff
  m = 1
  v = 0
  if f == WBF_ATOI
    v = wt_read(a0, 0, 10, 32, 1) & 0xffffffff
    m = 0
  end
  if f == WBF_ATOL
    v = wt_read(a0, 0, 10, 32, 1) & 0xffffffff
    m = 0
  end
  if f == WBF_U_ATOI64
    v = wt_read(a0, 0, 10, 64, 1)
    m = 0
  end
  if f == WBF_STRTOL
    v = wt_read(a0, a1, b, 32, 1) & 0xffffffff
    m = 0
  end
  if f == WBF_STRTOUL
    v = wt_read(a0, a1, b, 32, 0) & 0xffffffff
    m = 0
  end
  if f == WBF_U_STRTOI64
    v = wt_read(a0, a1, b, 64, 1)
    m = 0
  end
  if f == WBF_U_STRTOUI64
    v = wt_read(a0, a1, b, 64, 0)
    m = 0
  end
  if m == 0
    c.u64[14] = v
    ret 1
  end
  ch = sar(a0 << 32, 32)
  if f == WBF_TOLOWER
    c.u64[14] = wt_low(ch) & 0xffffffff
    ret 1
  end
  if f == WBF_TOUPPER
    if wt_kind(ch) & 2 != 0
      ch -= 32
    end
    c.u64[14] = ch & 0xffffffff
    ret 1
  end
  k = 0
  if f == WBF_ISALPHA
    k = 3
  end
  if f == WBF_ISUPPER
    k = 1
  end
  if f == WBF_ISLOWER
    k = 2
  end
  if f == WBF_ISDIGIT
    k = 4
  end
  if f == WBF_ISALNUM
    k = 7
  end
  if f == WBF_ISSPACE
    k = 8
  end
  if f == WBF_ISPUNCT
    k = 16
  end
  if f == WBF_ISCNTRL
    k = 32
  end
  if f == WBF_ISXDIGIT
    k = 68
  end
  if k != 0
    c.u64[14] = wt_kind(ch) & k
    ret 1
  end
  if f == WBF_ISPRINT
    r = 0
    if ch >= 32
      if ch < 127
        r = 1
      end
    end
    c.u64[14] = r
    ret 1
  end
  if f == WBF_ABS
    if ch < 0
      ch = 0 - ch
    end
    c.u64[14] = ch & 0xffffffff
    ret 1
  end
  ret 0
endfn

fn wb_text f:i64 -> i64 !hw !os
  if f - WBF_PRINTF u< 8
    ret wt_printf(f)
  end
  r = wt_strs(f)
  if r != 0
    ret r
  end
  ret wt_nums(f)
endfn
