; apps/cm_num.p (compact P-Type): the Terminal's commands for sums, codes, chance, days and time. Numbers with a point are f64, held in an i64 as P-Type does

; ---------------------------------------------------------------- numbers with a point
static CMF 2048
; CMFS: 0 where it is read, 1 where it ends, 2 what went wrong: 0 nothing, 1 not a sum, 2 divided by zero, 3 no such word
static CMFS 64
; v with ten digits behind the point at the most, without the zeros at its end
fn out_f v:i64
  if feq(v, v) == 0
    out("not a number")
    ret
  end
  if flt(v, 0.0) != 0
    out_c(45)
    v = fsub(0.0, v)
  end
  if feq(v, 0.0) != 0
    out_c(48)
    ret
  end
  big = flt(1000000000000000.0, v)
  small = flt(v, 0.000001)
  e = 0
  if big + small != 0
    if flt(1.0e300, v) != 0
      out("too large")
      ret
    end
    while fle(10.0, v) != 0
      v = fdiv(v, 10.0)
      e += 1
    end
    while flt(v, 1.0) != 0
      v = fmul(v, 10.0)
      e -= 1
    end
  end
  ; no more digits than the number has
  d = 10
  lim = 1.0
  q = v
  while fle(100000.0, q) != 0
    q = fdiv(q, 10.0)
    d -= 1
    if d == 0
      break
    end
  end
  p = 1
  for i 0 d
    p = p * 10
  end
  w = ftoi(v)
  f = ftoi(fadd(fmul(fsub(v, itof(w)), itof(p)), 0.5))
  if f >= p
    w += 1
    f -= p
  end
  out_num(w)
  if f > 0
    out_c(46)
    while f > 0
      p = p / 10
      out_c(48 + f / p)
      f = f % p
    end
  end
  if e != 0
    out("e")
    out_num(e)
  end
endfn
fn f_abs v:i64 -> i64
  if flt(v, 0.0) != 0
    ret fsub(0.0, v)
  end
  ret v
endfn
; the whole number below v
fn f_floor v:i64 -> i64
  if flt(4000000000000000.0, f_abs(v)) != 0
    ret v
  end
  w = itof(ftoi(v))
  if flt(v, w) != 0
    w = fsub(w, 1.0)
  end
  ret w
endfn
fn f_sin x:i64 -> i64
  ; into -pi..pi, then the series
  t = 6.283185307179586
  x = fsub(x, fmul(t, f_floor(fadd(fdiv(x, t), 0.5))))
  y = fmul(x, x)
  s = x
  a = x
  for k 1 14
    a = fdiv(fmul(fsub(0.0, a), y), itof((2 * k) * (2 * k + 1)))
    s = fadd(s, a)
  end
  ; what is nothing but the rest of rounding is nothing
  if flt(f_abs(s), 0.000000000000001) != 0
    ret 0.0
  end
  ret s
endfn
fn f_exp x:i64 -> i64
  ; 2 to the whole part of x / ln 2, times the series of the rest
  n = ftoi(f_floor(fadd(fdiv(x, 0.6931471805599453), 0.5)))
  if n > 1023
    ret fdiv(1.0, 0.0)
  end
  if n < 0 - 1022
    ret 0.0
  end
  r = fsub(x, fmul(itof(n), 0.6931471805599453))
  s = 1.0
  a = 1.0
  for k 1 20
    a = fdiv(fmul(a, r), itof(k))
    s = fadd(s, a)
  end
  ret fmul(s, (n + 1023) << 52)
endfn
fn f_ln x:i64 -> i64
  if fle(x, 0.0) != 0
    ret fdiv(0.0, 0.0)
  end
  e = (x >> 52) - 1023
  m = (x & 0xfffffffffffff) | 1023 << 52
  if flt(1.4142135623730951, m) != 0
    m = fdiv(m, 2.0)
    e += 1
  end
  z = fdiv(fsub(m, 1.0), fadd(m, 1.0))
  y = fmul(z, z)
  s = 0.0
  a = z
  for k 0 22
    s = fadd(s, fdiv(a, itof(2 * k + 1)))
    a = fmul(a, y)
  end
  ret fadd(fmul(2.0, s), fmul(itof(e), 0.6931471805599453))
endfn
fn f_pow a:i64 b:i64 -> i64
  ; a whole power is multiplied out, which is exact as long as it fits
  n = ftoi(b)
  if is_ne(feq(itof(n), b), 0) * is_lt(n, 1024) * is_gt(n, 0 - 1024) != 0
    r = 1.0
    m = imax(n, 0 - n)
    while m > 0
      if m & 1 != 0
        r = fmul(r, a)
      end
      a = fmul(a, a)
      m = m >> 1
    end
    if n < 0
      ret fdiv(1.0, r)
    end
    ret r
  end
  ret f_exp(fmul(b, f_ln(a)))
endfn
fn f_atan x:i64 -> i64
  ; halved three times, then the series
  for k 0 3
    x = fdiv(x, fadd(1.0, fsqrt(fadd(1.0, fmul(x, x)))))
  end
  y = fmul(x, x)
  s = 0.0
  a = x
  for k 0 24
    s = fadd(s, fdiv(a, itof(2 * k + 1)))
    a = fmul(fsub(0.0, a), y)
  end
  ret fmul(s, 8.0)
endfn

; ---------------------------------------------------------------- sums
fn mq k:i64 -> i64
  s = static CMFS
  ret s.u64[k]
endfn
fn mq_set k:i64 v:i64
  s = static CMFS
  s.u64[k] = v
endfn
fn mq_err e:i64
  if mq(2) == 0
    mq_set(2, e)
  end
endfn
fn mq_peek -> i64
  b = static CMF
  while mq(0) < mq(1)
    c = b[mq(0)]
    if c > 32
      ret c
    end
    mq_set(0, mq(0) + 1)
  end
  ret 0
endfn
fn mq_go
  mq_set(0, mq(0) + 1)
endfn
; the number that stands at the reading place: 12, 3.5, .5, 1e6, 0x1f, 0b101
fn mq_num -> i64
  b = static CMF
  e = mq(1)
  p = mq(0)
  v = 0.0
  from = p
  if p + 2 < e
    if b[p] == 48
      base = 0
      if b[p + 1] | 32 == 'x'
        base = 16
      end
      if b[p + 1] | 32 == 'b'
        base = 2
      end
      if base != 0
        p += 2
        w = 0
        while p < e
          d = cm_digit(b[p])
          if is_lt(d, 0) + is_ge(d, base) != 0
            break
          end
          w = w * base + d
          p += 1
        end
        mq_set(0, p)
        ret itof(w)
      end
    end
  end
  while p < e
    if btw(b[p], 48, 57) == 0
      break
    end
    v = fadd(fmul(v, 10.0), itof(b[p] - 48))
    p += 1
  end
  if p < e
    if b[p] == 46
      p += 1
      u = 1.0
      while p < e
        if btw(b[p], 48, 57) == 0
          break
        end
        v = fadd(fmul(v, 10.0), itof(b[p] - 48))
        u = fmul(u, 10.0)
        p += 1
      end
      v = fdiv(v, u)
    end
  end
  if p + 1 < e
    if b[p] | 32 == 'e'
      q = p + 1
      neg = is_eq(b[q], 45)
      if either(b[q], 45, 43) != 0
        q += 1
      end
      w = 0
      n = 0
      while q < e
        if btw(b[q], 48, 57) == 0
          break
        end
        w = w * 10 + b[q] - 48
        n += 1
        q += 1
      end
      if n > 0
        if neg != 0
          w = 0 - w
        end
        v = fmul(v, f_pow(10.0, itof(clamp(w, 0 - 320, 320))))
        p = q
      end
    end
  end
  if p == from
    mq_err(1)
    mq_go()
  end
  mq_set(0, imax(p, mq(0)))
  ret v
endfn
fn cm_digit c:i64 -> i64
  if btw(c, 48, 57) != 0
    ret c - 48
  end
  c = c | 32
  if btw(c, 'a', 'z') != 0
    ret c - 87
  end
  ret 0 - 1
endfn
fn mq_atom -> i64
  b = static CMF
  c = mq_peek()
  if c == 40
    mq_go()
    v = mq_sum()
    if mq_peek() != 41
      mq_err(1)
    end
    mq_go()
    ret v
  end
  if btw(c | 32, 'a', 'z') == 0
    ret mq_num()
  end
  a = mq(0)
  p = a
  while p < mq(1)
    if btw(b[p] | 32, 'a', 'z') == 0
      break
    end
    p += 1
  end
  mq_set(0, p)
  n = p - a
  w = slice(b, a, n)
  if uw_eq(w, n, "pi", 2) != 0
    ret 3.141592653589793
  end
  if uw_eq(w, n, "e", 1) != 0
    ret 2.718281828459045
  end
  v = mq_atom()
  if uw_eq(w, n, "sqrt", 4) != 0
    if flt(v, 0.0) != 0
      mq_err(4)
      ret 0.0
    end
    ret fsqrt(v)
  end
  if uw_eq(w, n, "sin", 3) != 0
    ret f_sin(v)
  end
  if uw_eq(w, n, "cos", 3) != 0
    ret f_sin(fadd(v, 1.5707963267948966))
  end
  if uw_eq(w, n, "tan", 3) != 0
    x = f_sin(fadd(v, 1.5707963267948966))
    if feq(x, 0.0) != 0
      mq_err(2)
      ret 0.0
    end
    ret fdiv(f_sin(v), x)
  end
  if uw_eq(w, n, "atan", 4) != 0
    ret f_atan(v)
  end
  if uw_eq(w, n, "exp", 3) != 0
    ret f_exp(v)
  end
  if uw_eq(w, n, "ln", 2) + uw_eq(w, n, "log", 3) != 0
    if fle(v, 0.0) != 0
      mq_err(4)
      ret 0.0
    end
    if n == 2
      ret f_ln(v)
    end
    ret fdiv(f_ln(v), 2.302585092994046)
  end
  if uw_eq(w, n, "abs", 3) != 0
    ret f_abs(v)
  end
  if uw_eq(w, n, "floor", 5) != 0
    ret f_floor(v)
  end
  if uw_eq(w, n, "ceil", 4) != 0
    ret fsub(0.0, f_floor(fsub(0.0, v)))
  end
  if uw_eq(w, n, "round", 5) != 0
    ret f_floor(fadd(v, 0.5))
  end
  mq_err(3)
  ret 0.0
endfn
fn mq_power -> i64
  s = static CMFS
  s.u64[3] = s.u64[3] + 1
  if s.u64[3] > 200
    mq_err(1)
    ret 0.0
  end
  c = mq_peek()
  if c == 45
    mq_go()
    ret fsub(0.0, mq_power())
  end
  if c == 43
    mq_go()
    ret mq_power()
  end
  v = mq_atom()
  if mq_peek() == 94
    mq_go()
    v = f_pow(v, mq_power())
  end
  ret v
endfn
fn mq_times -> i64
  v = mq_power()
  loop
    c = mq_peek()
    if either(c, 42, 47) + is_eq(c, 37) == 0
      break
    end
    mq_go()
    w = mq_power()
    if c == 42
      v = fmul(v, w)
    else
      if feq(w, 0.0) != 0
        mq_err(2)
        w = 1.0
      end
      if c == 47
        v = fdiv(v, w)
      else
        v = fsub(v, fmul(w, f_floor(fdiv(v, w))))
      end
    end
    if mq(2) != 0
      break
    end
  end
  ret v
endfn
fn mq_sum -> i64
  v = mq_times()
  loop
    c = mq_peek()
    if either(c, 43, 45) == 0
      break
    end
    mq_go()
    w = mq_times()
    if c == 45
      w = fsub(0.0, w)
    end
    v = fadd(v, w)
    if mq(2) != 0
      break
    end
  end
  ret v
endfn
; the words from k to the last one as a sum; its value, and mq(2) says whether it was one
fn mq_words k:i64 -> i64
  b = static CMF
  p = static NSHAP
  n = 0
  m = arg_n()
  for i k m
    l = arg_l(i)
    if n + l + 1 < 2048
      for j 0 l
        b[n + j] = p[arg_s(i) + j]
      end
      b[n + l] = 32
      n += l + 1
    end
  end
  mq_set(0, 0)
  mq_set(1, n)
  mq_set(2, 0)
  mq_set(3, 0)
  v = mq_sum()
  if mq_peek() != 0
    mq_err(1)
  end
  ret v
endfn
fn cm_math win:i64
  if arg_n() < 2
    nsh_usage()
    ret
  end
  v = mq_words(1)
  e = mq(2)
  if e == 0
    out_f(v)
    out_nl()
    ret
  end
  if e == 1
    nsh_fail("this is not a sum")
  end
  if e == 2
    nsh_fail("nothing can be divided by zero")
  end
  if e == 3
    nsh_fail("no such word. There are sqrt sin cos tan atan log ln exp abs round floor ceil pi e")
  end
  if e == 4
    nsh_fail("there is no such root or logarithm")
  end
endfn
; units: what they measure, the name, how many of the first one of its kind it is
static CMUN "l m 1\nl km 1000\nl cm 0.01\nl mm 0.001\nl mile 1609.344\nl yard 0.9144\nl foot 0.3048\nl feet 0.3048\nl ft 0.3048\nl inch 0.0254\nl in 0.0254\nl seamile 1852\nl lightyear 9460730472580800\nw kg 1\nw g 0.001\nw mg 0.000001\nw t 1000\nw lb 0.45359237\nw pound 0.45359237\nw oz 0.028349523125\nw ounce 0.028349523125\nw stone 6.35029318\nv l 1\nv litre 1\nv liter 1\nv ml 0.001\nv cl 0.01\nv dl 0.1\nv m3 1000\nv gallon 3.785411784\nv ukgallon 4.54609\nv pint 0.473176473\nv ukpint 0.56826125\nv cup 0.2365882365\nv tbsp 0.01478676478125\nv tsp 0.00492892159375\ns ms 1\ns kmh 0.2777777777777778\ns mph 0.44704\ns knot 0.5144444444444445\nt sec 1\nt min 60\nt hour 3600\nt day 86400\nt week 604800\nt year 31557600\na m2 1\na km2 1000000\na ha 10000\na acre 4046.8564224\na ft2 0.09290304\nd byte 1\nd bit 0.125\nd kb 1000\nd mb 1000000\nd gb 1000000000\nd tb 1000000000000\nd kib 1024\nd mib 1048576\nd gib 1073741824\nd tib 1099511627776\ne j 1\ne kj 1000\ne cal 4.184\ne kcal 4184\ne wh 3600\ne kwh 3600000\np pa 1\np hpa 100\np bar 100000\np atm 101325\np psi 6894.757293168\ng deg 1\ng rad 57.29577951308232\nc c 1\nc f 2\nc k 3\n"
; where unit word k stands in CMUN, -1 when nobody knows it. Ends of many (miles, hours, inches) are understood
fn cm_unit k:i64 -> i64
  t = static CMUN
  p = static NSHAP
  n = len(t)
  m = arg_l(k)
  w = slice(p, arg_s(k), m)
  for cut 0 3
    l = m - cut
    i = 0
    if is_gt(l, 0) * (is_eq(cut, 0) + is_gt(l, 1)) != 0
      if cut > 0
        if files_lower(w[l]) != 's'
          if is_eq(cut, 1) + is_ne(files_lower(w[l]), 'e') != 0
            i = n
          end
        end
      end
      while i < n
        e = i
        while t[e] != 10
          e += 1
        end
        q = i + 2
        while t[q] != 32
          q += 1
        end
        if q - i - 2 == l
          ok = 1
          for j 0 l
            if files_lower(w[j]) != t[i + 2 + j]
              ok = 0
              break
            end
          end
          if ok != 0
            ret i
          end
        end
        i = e + 1
      end
    end
  end
  ret 0 - 1
endfn
fn cm_unitf u:i64 -> i64
  t = static CMUN
  b = static CMF
  q = u + 2
  while t[q] != 32
    q += 1
  end
  n = 0
  while t[q + 1 + n] != 10
    b[n] = t[q + 1 + n]
    n += 1
  end
  mq_set(0, 0)
  mq_set(1, n)
  ret mq_num()
endfn
fn cm_convert win:i64
  t = static CMUN
  if arg_n() == 1
    was = 0
    i = 0
    while i < len(t)
      if t[i] != was
        if was != 0
          out_nl()
        end
        was = t[i]
      else
        out_c(32)
      end
      q = i + 2
      while t[q] != 32
        out_c(t[q])
        q += 1
      end
      while t[q] != 10
        q += 1
      end
      i = q + 1
    end
    out_nl()
    ret
  end
  ; 5 miles km, 5 miles to km, 5 miles in km
  n = arg_n()
  if n == 5
    if arg_is(3, "to") + arg_is(3, "in") != 0
      arg_drop(3)
      n = 4
    end
  end
  if n != 4
    nsh_usage()
    ret
  end
  p = static NSHAP
  b = static CMF
  m = imin(arg_l(1), 60)
  for i 0 m
    b[i] = p[arg_s(1) + i]
  end
  mq_set(0, 0)
  mq_set(1, m)
  mq_set(2, 0)
  mq_set(3, 0)
  v = mq_power()
  if is_ne(mq(2), 0) + is_lt(mq(0), m) != 0
    nsh_errk("not a number: ", 1)
    ret
  end
  a = cm_unit(2)
  if a < 0
    nsh_errk("no such unit: ", 2)
    ret
  end
  c = cm_unit(3)
  if c < 0
    nsh_errk("no such unit: ", 3)
    ret
  end
  if t[a] != t[c]
    nsh_fail("these two do not measure the same thing")
    ret
  end
  if t[a] == 'c'
    ; degrees: everything by way of Celsius
    x = t[a + 2]
    if x == 'f'
      v = fdiv(fmul(fsub(v, 32.0), 5.0), 9.0)
    end
    if x == 'k'
      v = fsub(v, 273.15)
    end
    x = t[c + 2]
    if x == 'f'
      v = fadd(fdiv(fmul(v, 9.0), 5.0), 32.0)
    end
    if x == 'k'
      v = fadd(v, 273.15)
    end
  else
    v = fdiv(fmul(v, cm_unitf(a)), cm_unitf(c))
  end
  out_f(v)
  out_nl()
endfn
; v written with digits of a base
fn out_base v:i64 b:i64
  o = static NSHN
  n = 0
  if v == 0
    out_c(48)
    ret
  end
  while v != 0
    d = urem(v, b)
    c = 48 + d
    if d > 9
      c = 87 + d
    end
    o[n] = c
    n += 1
    v = udiv(v, b)
  end
  while n > 0
    n -= 1
    out_c(o[n])
  end
endfn
fn cm_base win:i64
  if nsh_ok(1, 2) == 0
    ret
  end
  p = static NSHAP
  a = arg_s(1)
  n = arg_l(1)
  b = 10
  i = 0
  if n > 2
    if p[a] == 48
      if p[a + 1] | 32 == 'x'
        b = 16
        i = 2
      end
      if p[a + 1] | 32 == 'b'
        b = 2
        i = 2
      end
      if p[a + 1] | 32 == 'o'
        b = 8
        i = 2
      end
    end
  end
  v = 0
  while i < n
    d = cm_digit(p[a + i])
    if is_lt(d, 0) + is_ge(d, b) != 0
      nsh_errk("not a whole number: ", 1)
      ret
    end
    v = v * b + d
    i += 1
  end
  if arg_n() > 2
    t = arg_num(2)
    if btw(t, 2, 36) == 0
      nsh_fail("a base is from 2 to 36")
      ret
    end
    out_base(v, t)
    out_nl()
    ret
  end
  out_key("decimal")
  out_base(v, 10)
  out_nl()
  out_key("hexadecimal")
  out("0x")
  out_base(v, 16)
  out_nl()
  out_key("octal")
  out("0o")
  out_base(v, 8)
  out_nl()
  out_key("binary")
  out("0b")
  out_base(v, 2)
  out_nl()
endfn
fn cm_isnums k:i64 -> i64
  n = arg_n()
  for i k n
    if arg_isnum(i) == 0
      nsh_errk("not a whole number: ", i)
      ret 0
    end
  end
  ret 1
endfn
fn cm_range win:i64
  if nsh_ok(2, 3) * cm_isnums(1) == 0
    ret
  end
  a = arg_num(1)
  e = arg_num(2)
  s = 1
  if a > e
    s = 0 - 1
  end
  if arg_n() > 3
    s = arg_num(3)
  end
  if is_eq(s, 0) + is_gt(a, e) * is_gt(s, 0) + is_lt(a, e) * is_lt(s, 0) != 0
    nsh_fail("with that step the end is never reached")
    ret
  end
  while nq(NQ_CUT) == 0
    if is_gt(a, e) * is_gt(s, 0) + is_lt(a, e) * is_lt(s, 0) != 0
      break
    end
    out_num(a)
    out_nl()
    a += s
  end
endfn
; the numbers that came in, thousandths: where the next one is from p on, -1 none. Its value is in CMFS word 4
fn cm_nextnum p:i64 -> i64
  n = inp_l()
  while p < n
    if btw(inp_at(p), 48, 57) != 0
      q = p
      if q > 0
        if inp_at(q - 1) == 45
          q -= 1
        end
      end
      mq_set(4, cm_milli(inp_s() + q, n - q))
      while p < n
        if btw(inp_at(p), 48, 57) + is_eq(inp_at(p), 46) == 0
          break
        end
        p += 1
      end
      ret p
    end
    p += 1
  end
  ret 0 - 1
endfn
; a number of thousandths
fn out_milli v:i64
  if v < 0
    out_c(45)
    v = 0 - v
  end
  out_num(v / 1000)
  f = v % 1000
  if f != 0
    out_c(46)
    out_c(48 + f / 100)
    if f % 100 != 0
      out_c(48 + f / 10 % 10)
      if f % 10 != 0
        out_c(48 + f % 10)
      end
    end
  end
  out_nl()
endfn
fn cm_total win:i64
  q = static CMQ
  q.u64[1] = 0
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  p = 0
  n = 0
  sum = 0
  lo = 0
  hi = 0
  loop
    p = cm_nextnum(p)
    if p < 0
      break
    end
    v = mq(4)
    if n == 0
      lo = v
      hi = v
    end
    lo = imin(lo, v)
    hi = imax(hi, v)
    sum += v
    n += 1
  end
  if n == 0
    nsh_fail("there is no number in it")
    ret
  end
  if nq(NQ_TTY) == 0
    out_milli(sum)
    ret
  end
  out_key("sum")
  out_milli(sum)
  out_kn("how many", n)
  out_key("mean")
  out_milli(sum / n)
  out_key("smallest")
  out_milli(lo)
  out_key("largest")
  out_milli(hi)
endfn
fn cm_bars win:i64
  q = static CMQ
  q.u64[1] = 0
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = cm_gatherl(1)
  hi = 1
  w = 0
  to1 = imax(n, 0)
  for i 0 to1
    p = cm_barnum(i)
    if p >= 0
      hi = imax(hi, mq(4))
      w = imax(w, imin(p - cm_ls(i), 24))
    end
  end
  room = imax(term_cols(nq(NQ_WIN)) - w - 16, 10)
  to2 = imax(n, 0)
  for i 0 to2
    p = cm_barnum(i)
    if p >= 0
      l = imin(p - cm_ls(i), 24)
      out_in(cm_ls(i), l)
      out_sp(w - l + 1)
      v = mq(4)
      out_col(TLK_NAME)
      k = imax(v, 0) * room / hi
      for j 0 k
        out_c(35)
      end
      out_col(TLK_INK)
      out_c(32)
      out_milli(v)
    end
  end
endfn
; the last number of line i; where it begins, -1 when there is none
fn cm_barnum i:i64 -> i64
  a = cm_ls(i)
  p = a + cm_ll(i)
  while p > a
    if btw(inp_at(p - 1), 48, 57) != 0
      break
    end
    p -= 1
  end
  e = p
  while p > a
    if btw(inp_at(p - 1), 48, 57) + is_eq(inp_at(p - 1), 46) == 0
      break
    end
    p -= 1
  end
  if p == e
    ret 0 - 1
  end
  mq_set(4, cm_milli(inp_s() + p, e - p))
  ret p
endfn
fn cm_primes win:i64
  if nsh_ok(1, 1) * cm_isnums(1) == 0
    ret
  end
  n = arg_num(1)
  if n > 2000000
    nsh_fail("up to 2000000")
    ret
  end
  if nsh_need(1, imax(n + 1, 1)) == 0
    ret
  end
  w = static CMW
  to3 = imax(n + 1, 0)
  for i 0 to3
    w[i] = 0
  end
  i = 2
  while i <= n
    if w[i] == 0
      out_num(i)
      out_nl()
      j = i * i
      while j <= n
        w[j] = 1
        j += i
      end
    end
    i += 1
  end
endfn
fn cm_factor win:i64
  if nsh_ok(1, NSH_ARGS) * cm_isnums(1) == 0
    ret
  end
  m = arg_n()
  for k 1 m
    v = arg_num(k)
    out_num(v)
    out_c(58)
    if v < 2
      out(" nothing")
    end
    if v > 1000000000000
      nsh_fail("up to 1000000000000")
      ret
    end
    p = 2
    while p * p <= v
      while v % p == 0
        out_c(32)
        out_num(p)
        v = v / p
      end
      p += 1
    end
    if v > 1
      out_c(32)
      out_num(v)
    end
    out_nl()
  end
endfn
static CMRO "1000 m\n900 cm\n500 d\n400 cd\n100 c\n90 xc\n50 l\n40 xl\n10 x\n9 ix\n5 v\n4 iv\n1 i\n"
fn cm_roman win:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  t = static CMRO
  p = static NSHAP
  if arg_isnum(1) != 0
    v = arg_num(1)
    if btw(v, 1, 3999) == 0
      nsh_fail("the Romans wrote 1 to 3999")
      ret
    end
    i = 0
    while i < len(t)
      n = nsh_num(slice(t, i, 4))
      while t[i] != 32
        i += 1
      end
      while v >= n
        j = i + 1
        while t[j] != 10
          out_c(t[j] - 32)
          j += 1
        end
        v -= n
      end
      while t[i] != 10
        i += 1
      end
      i += 1
    end
    out_nl()
    ret
  end
  v = 0
  last = 0
  a = arg_s(1)
  i = arg_l(1) - 1
  while i >= 0
    c = p[a + i] | 32
    d = 0
    if c == 'i'
      d = 1
    end
    if c == 'v'
      d = 5
    end
    if c == 'x'
      d = 10
    end
    if c == 'l'
      d = 50
    end
    if c == 'c'
      d = 100
    end
    if c == 'd'
      d = 500
    end
    if c == 'm'
      d = 1000
    end
    if d == 0
      nsh_errk("not a number: ", 1)
      ret
    end
    if d < last
      v -= d
    else
      v += d
      last = d
    end
    i -= 1
  end
  out_num(v)
  out_nl()
endfn

; ---------------------------------------------------------------- chance
; random bytes come from the system (mc_random: the kernel's generator), 256 at a time. CMRP: how many of them are used
static CMRB 256
static CMRP 16
fn cm_rand -> i64
  b = static CMRB
  p = static CMRP
  if p.u64[1] == 0
    if mc_random(b) < 256
      nsh_fail("this PC gives no numbers of chance now")
    end
    p.u64[1] = 32
  end
  k = p.u64[1] - 1
  p.u64[1] = k
  v = b.u64[k]
  b.u64[k] = 0
  ret v
endfn
; 0 to n - 1, each as likely as the others
fn cm_chance n:i64 -> i64
  if n < 2
    ret 0
  end
  ; the few values at the top that would make the small ones likelier are thrown away
  m = 0x7fffffffffffffff
  lim = m - m % n
  loop
    v = cm_rand() & m
    if v < lim
      ret v % n
    end
  end
  ret 0
endfn
fn cm_random win:i64
  if nsh_ok(0, 2) * cm_isnums(1) == 0
    ret
  end
  a = 1
  e = 100
  if arg_n() == 2
    e = arg_num(1)
  end
  if arg_n() == 3
    a = arg_num(1)
    e = arg_num(2)
  end
  if e < a
    x = a
    a = e
    e = x
  end
  out_num(a + cm_chance(e - a + 1))
  out_nl()
endfn
fn cm_dice win:i64
  if nsh_ok(0, 2) * cm_isnums(1) == 0
    ret
  end
  n = 1
  s = 6
  if arg_n() > 1
    n = clamp(arg_num(1), 1, 100)
  end
  if arg_n() > 2
    s = clamp(arg_num(2), 2, 1000000)
  end
  sum = 0
  for i 0 n
    v = 1 + cm_chance(s)
    sum += v
    out_num(v)
    out_c(32)
  end
  if n > 1
    out(" together ")
    out_num(sum)
  end
  out_nl()
endfn
fn cm_coin win:i64
  if cm_chance(2) == 0
    out_line("heads")
  else
    out_line("tails")
  end
endfn
static CMPA "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789-_+=!?"
static CMPC "bdfghklmnprstvz"
static CMPV "aeiou"
fn cm_password win:i64
  easy = nsh_opt("easy")
  if nsh_ok(0, 1) * cm_isnums(1) == 0
    ret
  end
  n = 20
  if arg_n() > 1
    n = arg_num(1)
  end
  if btw(n, 8, 200) == 0
    nsh_fail("a password has 8 to 200 letters")
    ret
  end
  a = static CMPA
  c = static CMPC
  v = static CMPV
  if easy == 0
    for i 0 n
      out_c(a[cm_chance(len(a))])
    end
  else
    ; four letters that can be said, a line between them, and a digit at the end
    to4 = n - 1
    for i 0 to4
      if i % 5 == 4
        out_c(45)
      else
        if i % 5 & 1 == 0
          out_c(c[cm_chance(len(c))])
        else
          out_c(v[cm_chance(len(v))])
        end
      end
    end
    out_c(48 + cm_chance(10))
  end
  out_nl()
endfn
fn cm_newid win:i64
  x = cm_rand()
  y = cm_rand()
  ; version 4, as the rules for such ids have it (RFC 9562)
  x = (x & 0xffffffffffff0fff) | 0x4000
  y = (y & 0x3fffffffffffffff) | 1 << 63
  for i 0 32
    if either(i, 8, 12) + either(i, 16, 20) != 0
      out_c(45)
    end
    v = x
    k = i
    if i > 15
      v = y
      k = i - 16
    end
    out_c(cm_hexdigit(v >> ((15 - k) * 4)))
  end
  out_nl()
endfn

; ---------------------------------------------------------------- codes
; SHA-256 (FIPS 180-4) of the input. CMSH: 0 to 7 the state, 8 to 71 the words of a block
static CMSK hex 428a2f9871374491b5c0fbcfe9b5dba53956c25b59f111f1923f82a4ab1c5ed5d807aa9812835b01243185be550c7dc372be5d7480deb1fe9bdc06a7c19bf174e49b69c1efbe47860fc19dc6240ca1cc2de92c6f4a7484aa5cb0a9dc76f988da983e5152a831c66db00327c8bf597fc7c6e00bf3d5a7914706ca63511429296727b70a852e1b21384d2c6dfc53380d13650a7354766a0abb81c2c92e92722c85a2bfe8a1a81a664bc24b8b70c76c51a3d192e819d6990624f40e3585106aa07019a4c1161e376c082748774c34b0bcb5391c0cb34ed8aa4a5b9cca4f682e6ff3748f82ee78a5636f84c878148cc7020890befffaa4506cebbef9a3f7c67178f2
static CMSI hex 6a09e667bb67ae853c6ef372a54ff53a510e527f9b05688c1f83d9ab5be0cd19
static CMSH 1024
fn cm_be b:buf i:i64 -> i64
  ret b[i] << 24 | b[i + 1] << 16 | b[i + 2] << 8 | b[i + 3]
endfn
fn cm_shab off:i64
  h = static CMSH
  k = static CMSK
  n = inp_l()
  ; the block: the input, then 0x80, zeros and how many bits there are
  for i 0 16
    v = 0
    for j 0 4
      p = off + i * 4 + j
      c = 0
      if p < n
        c = inp_at(p)
      end
      if p == n
        c = 128
      end
      v = v << 8 | c
    end
    h.u64[8 + i] = v
  end
  if off + 64 >= n + 9
    h.u64[22] = n * 8 >> 32
    h.u64[23] = n * 8 & 0xffffffff
  end
  for i 16 64
    a = h.u64[8 + i - 15]
    b = h.u64[8 + i - 2]
    s0 = rotr32(a, 7) ^ rotr32(a, 18) ^ (a >> 3)
    s1 = rotr32(b, 17) ^ rotr32(b, 19) ^ (b >> 10)
    h.u64[8 + i] = (h.u64[8 + i - 16] + s0 + h.u64[8 + i - 7] + s1) & 0xffffffff
  end
  a = h.u64[0]
  b = h.u64[1]
  c = h.u64[2]
  d = h.u64[3]
  e = h.u64[4]
  f = h.u64[5]
  g = h.u64[6]
  z = h.u64[7]
  for i 0 64
    s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
    t1 = z + s1 + ((e & f) ^ ((e ^ 0xffffffff) & g)) + cm_be(k, i * 4) + h.u64[8 + i]
    s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
    t2 = s0 + ((a & b) ^ (a & c) ^ (b & c))
    z = g
    g = f
    f = e
    e = (d + t1) & 0xffffffff
    d = c
    c = b
    b = a
    a = (t1 + t2) & 0xffffffff
  end
  h.u64[0] = (h.u64[0] + a) & 0xffffffff
  h.u64[1] = (h.u64[1] + b) & 0xffffffff
  h.u64[2] = (h.u64[2] + c) & 0xffffffff
  h.u64[3] = (h.u64[3] + d) & 0xffffffff
  h.u64[4] = (h.u64[4] + e) & 0xffffffff
  h.u64[5] = (h.u64[5] + f) & 0xffffffff
  h.u64[6] = (h.u64[6] + g) & 0xffffffff
  h.u64[7] = (h.u64[7] + z) & 0xffffffff
endfn
fn cm_sha
  h = static CMSH
  s = static CMSI
  for i 0 8
    h.u64[i] = cm_be(s, i * 4)
  end
  off = 0
  while off < inp_l() + 9
    cm_shab(off)
    off += 64
  end
  for i 0 8
    k = 28
    while k >= 0
      out_c(cm_hexdigit(h.u64[i] >> k))
      k -= 4
    end
  end
endfn
; each file on a line of its own, or what comes in: how 1 SHA-256, 2 CRC-32 and the size
fn cm_prints how:i64
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  n = arg_n()
  if n == 1
    if nsh_gather(1) == 0
      ret
    end
    cm_print1(how)
    out_nl()
    ret
  end
  for k 1 n
    f = nsh_file(k)
    if f == 0
      ret
    end
    nq_set(NQ_INL, 0)
    if inp_add(f) == 0
      ret
    end
    cm_print1(how)
    out_sp(2)
    p = static NSHAP
    out_line(slice(p, arg_s(k), arg_l(k)))
  end
endfn
fn cm_print1 how:i64
  if how == 1
    cm_sha()
    ret
  end
  n = inp_l()
  c = 0xffffffff
  for i 0 n
    c = c ^ inp_at(i)
    for j 0 8
      x = c & 1
      c = c >> 1
      if x != 0
        c = c ^ 0xedb88320
      end
    end
  end
  c = c ^ 0xffffffff
  k = 28
  while k >= 0
    out_c(cm_hexdigit(c >> k))
    k -= 4
  end
  out_sp(2)
  out_num(n)
endfn
fn cm_hash win:i64
  cm_prints(1)
endfn
fn cm_crc win:i64
  cm_prints(2)
endfn
static CMB "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
fn cm_base64 win:i64
  back = nsh_opt("back")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  t = static CMB
  n = inp_l()
  if back != 0
    v = 0
    k = 0
    for i 0 n
      c = inp_at(i)
      d = 0 - 1
      for j 0 64
        if t[j] == c
          d = j
          break
        end
      end
      if d >= 0
        v = (v << 6 | d) & 0xffffff
        k += 6
        if k >= 8
          k -= 8
          out_c(v >> k & 255)
        end
      else
        if is_gt(c, 32) * is_ne(c, 61) != 0
          nq_set(NQ_OUTL, 0)
          nsh_fail("this is not base64")
          ret
        end
      end
    end
    ret
  end
  i = 0
  w = 0
  while i < n
    v = inp_at(i) << 16 | inp_at(i + 1) << 8 | inp_at(i + 2)
    out_c(t[v >> 18])
    out_c(t[v >> 12 & 63])
    if i + 1 < n
      out_c(t[v >> 6 & 63])
    else
      out_c(61)
    end
    if i + 2 < n
      out_c(t[v & 63])
    else
      out_c(61)
    end
    i += 3
    w += 4
    if is_eq(w, 76) * is_lt(i, n) != 0
      out_nl()
      w = 0
    end
  end
  out_nl()
endfn
fn cm_hex win:i64
  back = nsh_opt("back")
  if nsh_ok(0, NSH_ARGS) == 0
    ret
  end
  if nsh_gather(1) == 0
    ret
  end
  n = inp_l()
  if back != 0
    v = 0
    k = 0
    for i 0 n
      c = inp_at(i)
      d = cm_digit(c)
      if btw(d, 0, 15) != 0
        v = v * 16 + d
        k += 1
        if k == 2
          out_c(v)
          v = 0
          k = 0
        end
      else
        if c > 32
          nq_set(NQ_OUTL, 0)
          nsh_fail("these are not pairs of digits")
          ret
        end
      end
    end
    ret
  end
  for i 0 n
    c = inp_at(i)
    out_c(cm_hexdigit(c >> 4))
    out_c(cm_hexdigit(c))
    if i & 31 == 31
      out_nl()
    end
  end
  if n & 31 != 0
    out_nl()
  end
endfn
; the words of the command as what comes in, when there are any
fn cm_wordsin -> i64
  if arg_n() == 1
    if nq(NQ_PIPE) == 0
      nsh_usage()
      ret 0
    end
    ret 1
  end
  o = static NSHIO
  p = static NSHAP
  at = inp_s()
  n = arg_n()
  m = 0
  for k 1 n
    if k > 1
      o[at + m] = 32
      m += 1
    end
    for i 0 arg_l(k)
      o[at + m] = p[arg_s(k) + i]
      m += 1
    end
  end
  nq_set(NQ_INL, m)
  ret 1
endfn
fn cm_urltext win:i64
  back = nsh_opt("back")
  if nsh_ok(0, NSH_ARGS) * cm_wordsin() == 0
    ret
  end
  n = inp_l()
  if n > 0
    if inp_at(n - 1) == 10
      n -= 1
    end
  end
  i = 0
  while i < n
    c = inp_at(i)
    if back != 0
      if c == 43
        c = 32
      end
      if c == 37
        h = cm_digit(inp_at(i + 1))
        l = cm_digit(inp_at(i + 2))
        if btw(h, 0, 15) * btw(l, 0, 15) != 0
          c = h * 16 + l
          i += 2
        end
      end
      out_c(c)
    else
      if nsh_isname(c) + either(c, 45, 46) + is_eq(c, 126) != 0
        out_c(c)
      else
        out_c(37)
        h = cm_hexdigit(c >> 4)
        l = cm_hexdigit(c)
        if h > 96
          h -= 32
        end
        if l > 96
          l -= 32
        end
        out_c(h)
        out_c(l)
      end
    end
    i += 1
  end
  out_nl()
endfn
static CMMO ".- -... -.-. -.. . ..-. --. .... .. .--- -.- .-.. -- -. --- .--. --.- .-. ... - ..- ...- .-- -..- -.-- --.. ----- .---- ..--- ...-- ....- ..... -.... --... ---.. ----. "
fn cm_morse win:i64
  if nsh_ok(0, NSH_ARGS) * cm_wordsin() == 0
    ret
  end
  t = static CMMO
  n = inp_l()
  for i 0 n
    c = files_lower(inp_at(i))
    k = 0 - 1
    if is_gt(i, 0) * is_ge(c, 32) != 0
      out_c(32)
    end
    if btw(c, 'a', 'z') != 0
      k = c - 'a'
    end
    if btw(c, 48, 57) != 0
      k = 26 + c - 48
    end
    if k >= 0
      p = 0
      while k > 0
        if t[p] == 32
          k -= 1
        end
        p += 1
      end
      while t[p] != 32
        out_c(t[p])
        p += 1
      end
    end
    if c == 32
      out_c(47)
    end
  end
  out_nl()
endfn

; ---------------------------------------------------------------- days and time (the sums with days are in apps/calendar.p)
static CMDN "MondayTuesdayWednesdayThursdayFridaySaturdaySunday"
static CMMN "JanuaryFebruaryMarchAprilMayJuneJulyAugustSeptemberOctoberNovemberDecember"
fn out_dayname d:i64
  t = static CMDN
  ; where each name begins, as letters
  x = "\x00\x06\x0d\x16\x1e$,2"
  w = d % 7
  a = x[w]
  e = x[w + 1]
  out(slice(t, a, e - a))
endfn
fn out_monthname m:i64
  t = static CMMN
  x = "\x00\x07\x0f\x14\x19\x1c $*3:BJ"
  m = clamp(m, 1, 12)
  a = x[m - 1]
  e = x[m]
  out(slice(t, a, e - a))
endfn
fn cm_today -> i64
  ret cal_today()
endfn
; the day as 2027-01-02 at place p of b: ten letters
fn cm_ymd b:buf p:i64 days:i64 -> i64
  cal_stamp(b, p, days)
  ret 10
endfn
fn out_date days:i64
  v = cal_to_ymd(days)
  out_dayname(cal_weekday(days))
  out_c(32)
  out_num(v % 100)
  out_c(32)
  out_monthname(v / 100 % 100)
  out_c(32)
  out_num(v / 10000)
endfn
; word k as a day: 2027-03-01, today, tomorrow, yesterday; -1 and an error when it is none
fn cm_date k:i64 -> i64
  p = static NSHAP
  if arg_is(k, "today") != 0
    ret cm_today()
  end
  if arg_is(k, "tomorrow") != 0
    ret cm_today() + 1
  end
  if arg_is(k, "yesterday") != 0
    ret cm_today() - 1
  end
  a = arg_s(k)
  n = arg_l(k)
  ok = is_eq(n, 10)
  if ok != 0
    for i 0 10
      want = 1
      if either(i, 4, 7) != 0
        want = 0
        ok = ok * is_eq(p[a + i], 45)
      end
      if want != 0
        ok = ok * btw(p[a + i], 48, 57)
      end
    end
  end
  if ok != 0
    v = nsh_num(slice(p, a, 4)) * 10000 + nsh_num(slice(p, a + 5, 2)) * 100 + nsh_num(slice(p, a + 8, 2))
    if v >= 19700101
      d = cal_from_ymd(v)
      ; 2027-02-30 is no day
      if cal_to_ymd(d) == v
        ret d
      end
    end
  end
  nsh_errk("a day is written 2027-03-01, today or tomorrow. Not: ", k)
  ret 0 - 1
endfn
fn cm_hasday -> i64
  if gget(G_DAY) > 0
    ret 1
  end
  nsh_fail("this PC does not say what day it is")
  ret 0
endfn
fn cm_now win:i64
  if nsh_ok(0, 0) == 0
    ret
  end
  hm = gget(G_HM)
  if gget(G_DAY) > 0
    out_date(cm_today())
    if hm > 0
      out(", ")
    end
  end
  if hm > 0
    hm -= 1
    out_2(hm / 100)
    out_c(58)
    out_2(hm % 100)
  end
  if gget(G_DAY) + hm <= 0
    nsh_fail("this PC does not say what time it is")
    ret
  end
  out_nl()
endfn
fn cm_month win:i64
  if nsh_ok(0, 2) * cm_isnums(1) == 0
    ret
  end
  if arg_n() < 3
    if cm_hasday() == 0
      ret
    end
  end
  today = cm_today()
  v = cal_to_ymd(today)
  m = v / 100 % 100
  y = v / 10000
  if arg_n() > 1
    m = arg_num(1)
  end
  if arg_n() > 2
    y = arg_num(2)
  end
  if btw(m, 1, 12) * btw(y, 1970, 9999) == 0
    nsh_fail("a month from 1 to 12, and a year from 1970 on")
    ret
  end
  d = cal_from_ymd(y * 10000 + m * 100 + 1)
  e = cal_first(d + 31)
  out("     ")
  out_monthname(m)
  out_c(32)
  out_num(y)
  out_nl()
  out_col(TLK_MUTED)
  out_line(" Mo Tu We Th Fr Sa Su")
  out_col(TLK_INK)
  w = cal_weekday(d)
  out_sp(w * 3)
  while d < e
    if d == today
      out_col(TLK_NAME)
    end
    out_numw(cal_to_ymd(d) % 100, 3)
    if d == today
      out_col(TLK_INK)
    end
    w += 1
    d += 1
    if is_eq(w, 7) + is_eq(d, e) != 0
      out_nl()
      w = 0
    end
  end
endfn
fn cm_day win:i64
  if nsh_ok(1, 2) == 0
    ret
  end
  d = cm_date(1)
  if d < 0
    ret
  end
  if arg_n() > 2
    p = static NSHAP
    a = arg_s(2)
    n = arg_l(2)
    if n > 1
      if p[a] == 43
        a += 1
        n -= 1
      end
    end
    x = nsh_num(slice(p, a, n))
    if x == 0
      nsh_usage()
      ret
    end
    d += clamp(x, 0 - 1000000, 1000000)
  end
  if d < 0
    nsh_fail("that is before 1970")
    ret
  end
  b = static NSHN
  n = cm_ymd(b, 0, d)
  out(slice(b, 0, n))
  out_sp(2)
  out_date(d)
  out_nl()
endfn
fn cm_until win:i64
  if nsh_ok(1, 2) == 0
    ret
  end
  a = cm_today()
  k = 1
  if arg_n() > 2
    a = cm_date(1)
    k = 2
  else
    if cm_hasday() == 0
      ret
    end
  end
  b = cm_date(k)
  if is_lt(a, 0) + is_lt(b, 0) != 0
    ret
  end
  n = b - a
  out_num(n)
  if imax(n, 0 - n) == 1
    out(" day")
  else
    out(" days")
  end
  if is_gt(imax(n, 0 - n), 13) * is_ne(nq(NQ_TTY), 0) != 0
    out(", ")
    out_num(imax(n, 0 - n) / 7)
    out(" weeks")
    if imax(n, 0 - n) % 7 != 0
      out(" and ")
      out_num(imax(n, 0 - n) % 7)
      out(" days")
    end
  end
  out_nl()
endfn
fn cm_wait win:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  if arg_isnum(1) * btw(arg_num(1), 1, 86400) == 0
    nsh_usage()
    ret
  end
  nq_set(NQ_WAIT, tick_real() + arg_num(1) * 1000 / 33)
endfn
fn cm_timer win:i64
  if nsh_ok(1, 1) == 0
    ret
  end
  p = static NSHAP
  v = imax(nsh_num(slice(p, arg_s(1), arg_l(1))), 0)
  c = p[arg_s(1) + imax(arg_l(1) - 1, 0)] | 32
  if c == 'h'
    v = v * 3600
  else
    if c != 's'
      v = v * 60
    end
  end
  if btw(v, 1, 86400) == 0
    nsh_fail("a timer is a number of minutes, or 90s, or 2h, up to a day")
    ret
  end
  w = nq(NQ_WIN)
  njob_set(w, NJ_KIND, 4)
  njob_set(w, NJ_DUE, tick_real() + v * 1000 / 33)
  nsh_note("it rings in this Terminal. Ctrl+C stops it")
endfn
; so many seconds as people say them
fn out_secs s:i64
  if s >= 86400
    out_num(s / 86400)
    out(" days ")
  end
  if s >= 3600
    out_num(s / 3600 % 24)
    out(" h ")
  end
  if s >= 60
    out_num(s / 60 % 60)
    out(" min ")
  end
  if s < 3600
    out_num(s % 60)
    out(" s")
  end
endfn
fn cm_upsecs -> i64
  if sys_get(SYS_OK) != 0
    ret sys_get(SYS_UP)
  end
  ret tick_real() * 33 / 1000
endfn
fn cm_uptime win:i64
  out_secs(cm_upsecs())
  out_nl()
endfn
