; pkg/sheets: numbers. NeOS keeps no floating point state for programs, so a number here is a whole count of millionths:
; 1.5 is 1500000. That holds twelve digits before the point and six behind it, which is money, measurements and percentages
; without the rounding surprises of binary fractions (0.1 + 0.2 is 0.3 here). Every name starts with sps_ or SPS_.
const SPS_ONE 1000000
const SPS_BIG 9000000000000000000
; errors a cell can show
const SPS_E_DIV 1
const SPS_E_NAME 2
const SPS_E_REF 3
const SPS_E_CYCLE 4
const SPS_E_NUM 5
const SPS_E_SYNTAX 6
static SPS_X 2048
; cells of SPS_X the arithmetic uses
const SPS_ERR 0
const SPS_NFMT 1
const SPS_NOK 2

fn sps_g k:i64 -> i64
  t = static SPS_X
  ret t.u64[k]
endfn

fn sps_s k:i64 v:i64
  t = static SPS_X
  t.u64[k] = v
endfn

fn sps_fail e:i64
  if sps_g(SPS_ERR) == 0
    sps_s(SPS_ERR, e)
  end
endfn

fn sps_abs v:i64 -> i64
  if v < 0
    ret 0 - v
  end
  ret v
endfn

; a * b
fn sps_mul a:i64 b:i64 -> i64
  neg = 0
  if a < 0
    a = 0 - a
    neg = 1 - neg
  end
  if b < 0
    b = 0 - b
    neg = 1 - neg
  end
  ai = a / SPS_ONE
  af = a % SPS_ONE
  bi = b / SPS_ONE
  bf = b % SPS_ONE
  if ai != 0
    if bi > 9000000000000 / ai
      sps_fail(SPS_E_NUM)
      ret 0
    end
  end
  r = ai * bi * SPS_ONE + ai * bf + af * bi + (af * bf + 500000) / SPS_ONE
  if r < 0
    sps_fail(SPS_E_NUM)
    ret 0
  end
  if neg != 0
    r = 0 - r
  end
  ret r
endfn

; a / b
fn sps_div a:i64 b:i64 -> i64
  if b == 0
    sps_fail(SPS_E_DIV)
    ret 0
  end
  neg = 0
  if a < 0
    a = 0 - a
    neg = 1 - neg
  end
  if b < 0
    b = 0 - b
    neg = 1 - neg
  end
  q = a / b
  r = a % b
  if q > 9000000000000
    sps_fail(SPS_E_NUM)
    ret 0
  end
  ; the rest times a million would not fit for a very large divisor: give up digits that cannot matter
  while r > 9000000000000
    r = r >> 1
    b = b >> 1
  end
  v = q * SPS_ONE + (r * SPS_ONE + b / 2) / b
  if neg != 0
    v = 0 - v
  end
  ret v
endfn

; the whole root of a whole number
fn sps_isqrt n:i64 -> i64
  if n <= 0
    ret 0
  end
  x = n
  y = (x + 1) / 2
  while y < x
    x = y
    y = (x + n / x) / 2
  end
  ret x
endfn

fn sps_sqrt a:i64 -> i64
  if a < 0
    sps_fail(SPS_E_NUM)
    ret 0
  end
  if a < 9000000000000
    ret sps_isqrt(a * SPS_ONE)
  end
  ret sps_isqrt(a) * 1000
endfn

; a to the power b: whole powers, their inverses, and halves
fn sps_pow a:i64 b:i64 -> i64
  n = b / SPS_ONE
  f = b % SPS_ONE
  if f != 0
    if f == 500000
      if b > 0
        ret sps_mul(sps_pow(a, n * SPS_ONE), sps_sqrt(a))
      end
    end
    sps_fail(SPS_E_NUM)
    ret 0
  end
  inv = 0
  if n < 0
    n = 0 - n
    inv = 1
  end
  if n > 4000
    sps_fail(SPS_E_NUM)
    ret 0
  end
  r = SPS_ONE
  p = a
  while n > 0
    if n & 1 != 0
      r = sps_mul(r, p)
    end
    n = n >> 1
    if n > 0
      p = sps_mul(p, p)
    end
    if sps_g(SPS_ERR) != 0
      ret 0
    end
  end
  if inv != 0
    ret sps_div(SPS_ONE, r)
  end
  ret r
endfn

; round v to n places behind the point (n may be negative), halves away from zero
fn sps_round v:i64 n:i64 -> i64
  if n >= 6
    ret v
  end
  u = 1
  k = 6 - n
  if k > 18
    ret 0
  end
  for i 0 k
    u = u * 10
  end
  neg = 0
  if v < 0
    v = 0 - v
    neg = 1
  end
  v = (v + u / 2) / u * u
  if neg != 0
    v = 0 - v
  end
  ret v
endfn

; the number written in s: digits, a point, commas between thousands, a minus or brackets, a currency sign in front, a percent
; sign behind. SPS_NOK says whether it was one, SPS_NFMT how it was written (0 plain, 1 with commas, 2 money, 3 percent)
fn sps_parse s:buf -> i64
  n = len(s)
  i = 0
  sps_s(SPS_NOK, 0)
  sps_s(SPS_NFMT, 0)
  while i < n
    if s[i] != 32
      break
    end
    i += 1
  end
  while n > i
    if s[n - 1] != 32
      break
    end
    n -= 1
  end
  neg = 0
  fmt = 0
  if i < n
    if s[i] == 45
      neg = 1
      i += 1
    end
  end
  if i < n
    if s[i] == 43
      if neg == 0
        i += 1
      end
    end
  end
  if i < n
    if s[i] == 36
      fmt = 2
      i += 1
    end
  end
  if i < n
    if s[i] == 45
      if neg == 0
        neg = 1
        i += 1
      end
    end
  end
  v = 0
  digits = 0
  rd = 0
  while i < n
    c = s[i]
    if c == 44
      if digits == 0
        ret 0
      end
      if fmt == 0
        fmt = 1
      end
    else
      if c < 48
        break
      end
      if c > 57
        break
      end
      if v > 900000000000
        ret 0
      end
      v = v * 10 + c - 48
      digits += 1
    end
    i += 1
  end
  v = v * SPS_ONE
  if i < n
    if s[i] == 46
      i += 1
      u = 100000
      while i < n
        c = s[i]
        if c < 48
          break
        end
        if c > 57
          break
        end
        if u > 0
          v += (c - 48) * u
          u = u / 10
        else
          ; a seventh digit rounds the sixth
          if rd == 0
            if c >= 53
              v += 1
            end
            rd = 1
          end
        end
        digits += 1
        i += 1
      end
    end
  end
  if digits == 0
    ret 0
  end
  if i < n
    if s[i] == 37
      if fmt == 2
        ret 0
      end
      fmt = 3
      v = v / 100
      i += 1
    end
  end
  if i != n
    ret 0
  end
  if neg != 0
    v = 0 - v
  end
  sps_s(SPS_NOK, 1)
  sps_s(SPS_NFMT, fmt)
  ret v
endfn

; digits of the whole number v into dst at o, with commas between thousands when sep is set; returns the place behind them
fn sps_digits dst:buf o:i64 v:i64 sep:i64 -> i64
  n = 1
  t = v
  while t >= 10
    t = t / 10
    n += 1
  end
  total = n
  if sep != 0
    total = n + (n - 1) / 3
  end
  p = o + total
  k = 0
  loop
    p -= 1
    dst[p] = 48 + v % 10
    v = v / 10
    k += 1
    if k == n
      break
    end
    if sep != 0
      if k % 3 == 0
        p -= 1
        dst[p] = 44
      end
    end
  end
  ret o + total
endfn

; v as it is shown in format fmt: 0 general, 1 two places with commas, 2 money, 3 percent, 4 whole with commas. Returns the length
fn sps_fmt v:i64 fmt:i64 dst:buf -> i64
  o = 0
  places = 6
  trim = 1
  sep = 0
  if fmt == 1
    places = 2
    trim = 0
    sep = 1
  end
  if fmt == 2
    places = 2
    trim = 0
    sep = 1
  end
  if fmt == 3
    v = v * 100
    places = 2
  end
  if fmt == 4
    places = 0
    sep = 1
  end
  v = sps_round(v, places)
  if v < 0
    dst[o] = 45
    o += 1
    v = 0 - v
  end
  if fmt == 2
    dst[o] = 36
    o += 1
  end
  o = sps_digits(dst, o, v / SPS_ONE, sep)
  f = v % SPS_ONE
  if places > 0
    last = places
    if trim != 0
      ; no zeros at the end
      last = 0
      u = 100000
      t = f
      for i 0 places
        if t / u != 0
          last = i + 1
        end
        t = t % u
        u = u / 10
      end
    end
    if last > 0
      dst[o] = 46
      o += 1
      u = 100000
      for i 0 last
        dst[o] = 48 + f / u
        f = f % u
        u = u / 10
        o += 1
      end
    end
  end
  if fmt == 3
    dst[o] = 37
    o += 1
  end
  ret o
endfn
