; apps/jsdate.p: dates, and memory by bytes (ArrayBuffer, the typed lists, DataView, TextEncoder), for the browser's JavaScript.
; The clock of NeOS is the clock of the script: its place on earth is taken as that of UTC.
; JDT: a time in parts: 1 year, 2 month (0 to 11), 3 day, 4 hours, 5 minutes, 6 seconds, 7 thousandths, 8 day of the week
static JDT 128

; days since 1970 of a day, months and days may be anything
fn js_days y:i64 m:i64 d:i64 -> i64
  y += jx_fdiv(m, 12)
  m = jx_fmod(m, 12)
  ; years that begin in March
  if m < 2
    y -= 1
    m += 12
  end
  c = jx_fdiv(y, 100)
  ret 365 * y + jx_fdiv(y, 4) - c + jx_fdiv(y, 400) + (153 * (m - 2) + 2) / 5 + d - 1 - 719468
endfn

fn jx_fdiv a:i64 b:i64 -> i64
  if a >= 0
    ret a / b
  end
  ret 0 - (b - 1 - a) / b
endfn

fn jx_fmod a:i64 b:i64 -> i64
  ret a - jx_fdiv(a, b) * b
endfn

; the parts of ms since 1970
fn js_parts ms:i64
  t = static JDT
  d = jx_fdiv(ms, 86400000)
  r = ms - d * 86400000
  t.u64[4] = r / 3600000
  t.u64[5] = r / 60000 % 60
  t.u64[6] = r / 1000 % 60
  t.u64[7] = r % 1000
  t.u64[8] = jx_fmod(d + 4, 7)
  z = d + 719468
  e = jx_fdiv(z, 146097)
  q = z - e * 146097
  y = (q - q / 1460 + q / 36524 - q / 146096) / 365
  k = q - (365 * y + y / 4 - y / 100)
  m = (5 * k + 2) / 153
  t.u64[3] = k - (153 * m + 2) / 5 + 1
  y += e * 400
  m += 2
  if m > 11
    m -= 12
    y += 1
  end
  t.u64[1] = y
  t.u64[2] = m
endfn

; the ms the parts stand for, as a value; NaN when that is out of reach
fn js_fromparts -> i64
  t = static JDT
  for i 1 8
    if jabs(t.u64[i]) > 0x100000000000
      ret JV_NAN
    end
  end
  oc_ = 0
  if jabs(t.u64[1]) > 400000
    oc_ = 1
  end
  if oc_ == 0
    if jabs(t.u64[2]) > 5000000
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NAN
  end
  d = js_days(t.u64[1], t.u64[2], 1) + t.u64[3] - 1
  if jabs(d) > 300000000
    ret JV_NAN
  end
  ms = d * 86400000 + t.u64[4] * 3600000 + t.u64[5] * 60000 + t.u64[6] * 1000 + t.u64[7]
  if jabs(ms) > 8640000000000000
    ret JV_NAN
  end
  ret jn_i(ms)
endfn

fn js_datelist a:i64 n:i64 -> i64
  i = 0
  t = static JDT
  t.u64[2] = 0
  t.u64[3] = 1
  for i 4 8
    t.u64[i] = 0
  end
  bad = 0
  a1_ = jmin(n, 7)
  for i 0 a1_
    v = js_num(js_st(a + i))
    if v == JV_EXC
      ret v
    end
    if js_finite(v) == 0
      bad = 1
    end
    t.u64[i + 1] = jn_int(v)
  end
  if bad != 0
    ret JV_NAN
  end
  y = t.u64[1]
  if y >= 0
    if y < 100
      t.u64[1] = y + 1900
    end
  end
  ret js_fromparts()
endfn

fn jl_Date t:i64 a:i64 n:i64 -> i64
  v = 0
  w = jgl(JG_NEWT)
  if w == JV_UNDEF
    ret js_datestr(jn_i(jx_now()), 2)
  end
  if n == 0
    v = jn_i(jx_now())
  else
    if n == 1
      v = js_st(a)
      if jv_cls(v) == JC_DATE
        v = jh(jp(v) + JO_A)
      else
        v = js_prim(v, 0)
        if v == JV_EXC
          ret v
        end
        if (v >> 48) == JT_STR
          v = js_readdate(v)
        else
          v = js_num(v)
        end
        if v == JV_EXC
          ret v
        end
        v = js_clip(v)
      end
    else
      v = js_datelist(a, n)
    end
  end
  if v == JV_EXC
    ret v
  end
  jgs(JG_NEWT, w)
  o = jo_new(JC_DATE, js_newproto(JR_DATE))
  jhs(jp(o) + JO_A, v)
  ret o
endfn

fn js_clip v:i64 -> i64
  if js_finite(v) == 0
    ret JV_NAN
  end
  k = jn_int(v)
  if jabs(k) > 8640000000000000
    ret JV_NAN
  end
  ret jn_i(k)
endfn

fn jl_dnow t:i64 a:i64 n:i64 -> i64
  ret jn_i(jx_now())
endfn

fn jl_dutc t:i64 a:i64 n:i64 -> i64
  ret js_datelist(a, n)
endfn

fn jl_dparse t:i64 a:i64 n:i64 -> i64
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  ret js_readdate(s)
endfn

fn js_dateof t:i64 -> i64
  if jv_cls(t) != JC_DATE
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  ret jh(jp(t) + JO_A)
endfn

; 0 the time itself, 1 to 8 a part, 9 minutes from UTC, 10 the year since 1900
fn jl_dget how:i64 t:i64 a:i64 n:i64 -> i64
  v = js_dateof(t)
  oc_ = 0
  if v == JV_EXC
    oc_ = 1
  end
  if oc_ == 0
    if how == 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if v == JV_NAN
      oc_ = 1
    end
  end
  if oc_ != 0
    ret v
  end
  if how == 9
    ret JV_INT0
  end
  js_parts(jn_int(v))
  d = static JDT
  if how == 10
    ret jint(d.u64[1] - 1900)
  end
  ret jint(d.u64[how])
endfn

fn jl_dset how:i64 t:i64 a:i64 n:i64 -> i64
  i = 0
  v = js_dateof(t)
  if v == JV_EXC
    ret v
  end
  if how == 0
    v = js_num(jarg(a, n, 0))
    if v == JV_EXC
      ret v
    end
    v = js_clip(v)
    jhs(jp(t) + JO_A, v)
    ret v
  end
  most = 4
  if how == 1
    most = 3
  end
  if how == 2
    most = 2
  end
  if how == 3
    most = 1
  end
  if how >= 4
    most = 8 - how
  end
  ; what is asked may run a script, so the parts are taken apart afterwards
  k = jgl(JG_SP)
  m = jmin(n, most)
  bad = 0
  for i 0 m
    x = js_num(js_st(a + i))
    if x == JV_EXC
      ret x
    end
    if js_finite(x) == 0
      bad = 1
    end
    js_push(x)
  end
  if n == 0
    bad = 1
  end
  if v == JV_NAN
    if how != 1
      ret v
    end
    v = JV_INT0
  end
  js_parts(jn_int(v))
  d = static JDT
  for i 0 m
    d.u64[how + i] = jn_int(js_st(k + i))
  end
  v = JV_NAN
  if bad == 0
    v = js_fromparts()
  end
  jhs(jp(t) + JO_A, v)
  ret v
endfn

fn js_pad v:i64 n:i64 -> i64
  s = js_str(jint(v))
  while js_len(s) < n
    s = js_cat(ja(JA_zero), s)
  end
  ret s
endfn

fn js_add3 a:i64 b:i64 c:i64 -> i64
  ret js_cat(js_cat(a, b), c)
endfn

fn js_word3 a:i64 i:i64 -> i64
  ret js_sub(ja(a), i * 3, i * 3 + 3)
endfn

; how 0 ISO, 2 the long form, 3 its day, 4 its time, 5 UTC, 6 as English writes both, 7 the day, 8 the time
fn js_datestr v:i64 how:i64 -> i64
  s = 0
  d = static JDT
  if v == JV_NAN
    ret ja(JA_invaliddate)
  end
  js_parts(jn_int(v))
  y = d.u64[1]
  c = ja(JA_colon)
  sp = ja(JA_space)
  tm = js_add3(js_add3(js_pad(d.u64[4], 2), c, js_pad(d.u64[5], 2)), c, js_pad(d.u64[6], 2))
  if how == 0
    q = ja(JA_minus)
    oc_ = 0
    if y >= 0
      if y <= 9999
        oc_ = 1
      end
    end
    if oc_ != 0
      s = js_pad(y, 4)
    else
      if y < 0
        s = js_cat(q, js_pad(0 - y, 6))
      else
        s = js_cat(js_one(43), js_pad(y, 6))
      end
    end
    s = js_add3(js_add3(js_add3(s, q, js_pad(d.u64[2] + 1, 2)), q, js_pad(d.u64[3], 2)), js_one(84), tm)
    ret js_cat(js_add3(s, js_one(46), js_pad(d.u64[7], 3)), js_one(90))
  end
  if how >= 6
    s = js_add3(js_str(jint(d.u64[2] + 1)), ja(JA_slash), js_str(jint(d.u64[3])))
    s = js_add3(s, ja(JA_slash), js_str(jint(y)))
    if how == 7
      ret s
    end
    h = d.u64[4]
    k = 65
    if h >= 12
      k = 80
    end
    h = h % 12
    if h == 0
      h = 12
    end
    tm = js_cat(js_str(jint(h)), js_sub(tm, 2, 8))
    tm = js_cat(js_add3(tm, sp, js_one(k)), js_one(77))
    if how == 8
      ret tm
    end
    ret js_add3(js_cat(s, ja(JA_comma)), sp, tm)
  end
  w = js_word3(JA_daynames, d.u64[8])
  m = js_word3(JA_monthnames, d.u64[2])
  ys = js_pad(jabs(y), 4)
  if y < 0
    ys = js_cat(ja(JA_minus), js_pad(0 - y, 6))
  end
  dd = js_pad(d.u64[3], 2)
  if how == 5
    s = js_add3(js_cat(w, ja(JA_comma)), sp, dd)
    s = js_add3(js_add3(js_add3(s, sp, m), sp, ys), sp, tm)
    ret js_add3(s, sp, ja(JA_GMT))
  end
  tm = js_cat(tm, ja(JA_gmtlong))
  if how == 4
    ret tm
  end
  s = js_add3(js_add3(js_add3(w, sp, m), sp, dd), sp, ys)
  if how == 3
    ret s
  end
  ret js_add3(s, sp, tm)
endfn

fn jl_dstr how:i64 t:i64 a:i64 n:i64 -> i64
  v = js_dateof(t)
  if v == JV_EXC
    ret v
  end
  if v == JV_NAN
    if how < 2
      if how == 1
        ret JV_NULL
      end
      ret js_fail(JR_RANGEERR, JA_msg_date, JV_HOLE, 0)
    end
  end
  if how == 1
    how = 0
  end
  if how >= 6
    if v != JV_NAN
      if (jarg(a, n, 1) >> 48) == JT_OBJ
        ret js_dateopts(v, jarg(a, n, 1), how)
      end
    end
  end
  ret js_datestr(v, how)
endfn

; a date as the options of toLocaleDateString say, in English
fn js_dateopts v:i64 o:i64 how:i64 -> i64
  d = static JDT
  sp = ja(JA_space)
  e = jgl(JR_EMPTY)
  mo = js_get(o, ja(JA_month))
  yr = js_get(o, ja(JA_year))
  da = js_get(o, ja(JA_day))
  wd = js_get(o, ja(JA_weekday))
  hr = js_get(o, ja(JA_hour))
  js_parts(jn_int(v))
  if (mo >> 48) != JT_STR
    if (yr >> 48) != JT_STR
      if (da >> 48) != JT_STR
        if (wd >> 48) != JT_STR
          if (hr >> 48) != JT_STR
            ret js_datestr(v, how)
          end
        end
      end
    end
  end
  s = e
  longm = js_same(js_str(mo), ja(JA_long))
  words = longm | js_same(js_str(mo), ja(JA_short))
  if (wd >> 48) == JT_STR
    s = js_word3(JA_daynames, d.u64[8])
    if js_same(wd, ja(JA_long)) != 0
      s = jl_get(js_split1(ja(JA_daylong), 44), d.u64[8])
    end
  end
  if words != 0
    m = js_word3(JA_monthnames, d.u64[2])
    if longm != 0
      m = jl_get(js_split1(ja(JA_monthlong), 44), d.u64[2])
    end
    if js_len(s) != 0
      s = js_add3(s, ja(JA_comma), sp)
    end
    s = js_cat(s, m)
    if (da >> 48) == JT_STR
      s = js_add3(s, sp, js_str(jint(d.u64[3])))
    end
    if (yr >> 48) == JT_STR
      if (da >> 48) == JT_STR
        s = js_cat(s, ja(JA_comma))
      end
      s = js_add3(s, sp, js_str(jint(d.u64[1])))
    end
  else
    r = e
    if (mo >> 48) == JT_STR
      k = 1
      if js_same(mo, ja(JA_two_digit)) != 0
        k = 2
      end
      r = js_pad(d.u64[2] + 1, k)
    end
    if (da >> 48) == JT_STR
      k = 1
      if js_same(da, ja(JA_two_digit)) != 0
        k = 2
      end
      if js_len(r) != 0
        r = js_cat(r, ja(JA_slash))
      end
      r = js_cat(r, js_pad(d.u64[3], k))
    end
    if (yr >> 48) == JT_STR
      if js_len(r) != 0
        r = js_cat(r, ja(JA_slash))
      end
      y = js_str(jint(d.u64[1]))
      if js_same(yr, ja(JA_two_digit)) != 0
        y = js_pad(d.u64[1] % 100, 2)
      end
      r = js_cat(r, y)
    end
    if js_len(s) > 0
      if js_len(r) > 0
        s = js_add3(s, ja(JA_comma), sp)
      end
    end
    s = js_cat(s, r)
  end
  if (hr >> 48) == JT_STR
    r = js_datestr(v, 8)
    if js_get(o, ja(JA_second)) == JV_UNDEF
      n = js_len(r)
      r = js_cat(js_sub(r, 0, n - 6), js_sub(r, n - 3, n))
    end
    if js_same(hr, ja(JA_two_digit)) != 0
      if js_ch(js_flat(r), 1) == 58
        r = js_cat(ja(JA_zero), r)
      end
    end
    if js_len(s) != 0
      s = js_add3(s, ja(JA_comma), sp)
    end
    s = js_cat(s, r)
  end
  ret s
endfn

; ---------------------------------------------------------------- a date read
; the digits from place i of p: their number | how many << 32
fn js_digits p:i64 i:i64 n:i64 -> i64
  v = 0
  k = 0
  loop
    if i + k >= n
      break
    end
    if k >= 9
      break
    end
    c = js_ch(p, i + k) - 48
    if c u> 9
      break
    end
    v = v * 10 + c
    k += 1
  end
  ret v | (k << 32)
endfn

fn js_readdate s:i64 -> i64
  t = static JDT
  p = js_flat(s)
  n = js_len(s)
  i = 0
  while i < n
    if jc_white(js_ch(p, i)) == 0
      break
    end
    i += 1
  end
  for k 1 8
    t.u64[k] = 0
  end
  t.u64[3] = 1
  ; 2024-01-31T12:34:56.789Z
  sign = 1
  a = i
  if i < n
    c = js_ch(p, i)
    oc_ = 0
    if c == 43
      oc_ = 1
    end
    if oc_ == 0
      if c == 45
        oc_ = 1
      end
    end
    if oc_ != 0
      a = i + 1
    end
    if c == 45
      sign = -1
    end
  end
  w = js_digits(p, a, n)
  k = w >> 32
  oc_ = 0
  if k == 4
    if a == i
      oc_ = 1
    end
  end
  if oc_ == 0
    if k == 6
      if a > i
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    e = a + k
    c = 0
    if e < n
      c = js_ch(p, e)
    end
    oc_ = 0
    if c == 0
      oc_ = 1
    end
    if oc_ == 0
      if c == 45
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 84
        oc_ = 1
      end
    end
    if oc_ != 0
      t.u64[1] = (w & 0xffffffff) * sign
      part = 2
      loop
        if c != 45
          break
        end
        if part >= 4
          break
        end
        w = js_digits(p, e + 1, n)
        if (w >> 32) != 2
          ret js_worddate(p, n, i)
        end
        t.u64[part] = w & 0xffffffff
        e += 3
        c = 0
        if e < n
          c = js_ch(p, e)
        end
        part += 1
      end
      if part > 2
        t.u64[2] = t.u64[2] - 1
      end
      oc_ = 0
      if t.u64[2] u> 11
        oc_ = 1
      end
      if oc_ == 0
        if t.u64[3] < 1
          oc_ = 1
        end
      end
      if oc_ == 0
        if t.u64[3] > 31
          oc_ = 1
        end
      end
      if oc_ != 0
        ret JV_NAN
      end
      oc_ = 0
      if c == 84
        oc_ = 1
      end
      if oc_ == 0
        if c == 116
          oc_ = 1
        end
      end
      if oc_ == 0
        if c == 32
          oc_ = 1
        end
      end
      if oc_ != 0
        e = js_clock(p, e + 1, n)
      end
      oc_ = 0
      if e < 0
        oc_ = 1
      end
      if oc_ == 0
        if e < n
          oc_ = 1
        end
      end
      if oc_ != 0
        ret JV_NAN
      end
      ret js_fromparts()
    end
  end
  ret js_worddate(p, n, i)
endfn

; hours, minutes and what follows from place i on; -1 when that is none
fn js_clock p:i64 i:i64 n:i64 -> i64
  j = 0
  t = static JDT
  w = js_digits(p, i, n)
  k = w >> 32
  oc_ = 0
  if k < 1
    oc_ = 1
  end
  if oc_ == 0
    if k > 2
      oc_ = 1
    end
  end
  if oc_ != 0
    ret -1
  end
  t.u64[4] = w & 0xffffffff
  i += k
  if i >= n
    ret -1
  end
  if js_ch(p, i) != 58
    ret -1
  end
  w = js_digits(p, i + 1, n)
  if (w >> 32) != 2
    ret -1
  end
  t.u64[5] = w & 0xffffffff
  i += 3
  if i < n
    if js_ch(p, i) == 58
      w = js_digits(p, i + 1, n)
      if (w >> 32) != 2
        ret -1
      end
      t.u64[6] = w & 0xffffffff
      i += 3
      if i < n
        if js_ch(p, i) == 46
          i += 1
          w = js_digits(p, i, n)
          k = w >> 32
          v = w & 0xffffffff
          for j k 3
            v = v * 10
          end
          for j 3 k
            v = v / 10
          end
          t.u64[7] = v
          i += k
          while i < n
            if js_ch(p, i) - 48 u> 9
              break
            end
            i += 1
          end
        end
      end
    end
  end
  oc_ = 0
  if t.u64[4] > 24
    oc_ = 1
  end
  if oc_ == 0
    if t.u64[5] > 59
      oc_ = 1
    end
  end
  if oc_ == 0
    if t.u64[6] > 59
      oc_ = 1
    end
  end
  if oc_ != 0
    ret -1
  end
  ret js_zone(p, i, n)
endfn

; Z, or +hh:mm: the parts become those of UTC
fn js_zone p:i64 i:i64 n:i64 -> i64
  m = 0
  t = static JDT
  if i >= n
    ret i
  end
  c = js_ch(p, i)
  oc_ = 0
  if c == 90
    oc_ = 1
  end
  if oc_ == 0
    if c == 122
      oc_ = 1
    end
  end
  if oc_ != 0
    ret i + 1
  end
  if c != 43
    if c != 45
      ret i
    end
  end
  w = js_digits(p, i + 1, n)
  k = w >> 32
  v = w & 0xffffffff
  i += 1 + k
  if k == 4
    m = v / 100 * 60 + v % 100
  else
    oc_ = 0
    if k == 2
      oc_ = 1
    end
    if oc_ == 0
      if k == 1
        oc_ = 1
      end
    end
    if oc_ != 0
      m = v * 60
      if i < n
        if js_ch(p, i) == 58
          w = js_digits(p, i + 1, n)
          m += w & 0xffffffff
          i += 1 + (w >> 32)
        end
      end
    else
      ret -1
    end
  end
  if c == 43
    m = 0 - m
  end
  t.u64[5] = t.u64[5] + m
  ret i
endfn

; the forms with words: Jan 31, 2024 12:34:56 GMT+0100, 31 January 2024, 1/31/2024
fn js_worddate p:i64 n:i64 i:i64 -> i64
  t = static JDT
  for k 1 8
    t.u64[k] = 0
  end
  month = -1
  day = -1
  year = -1
  pm = 0
  while i < n
    c = js_ch(p, i)
    if c >= 48
      if c <= 57
        w = js_digits(p, i, n)
        k = w >> 32
        v = w & 0xffffffff
        e = i + k
        d = 0
        if e < n
          d = js_ch(p, e)
        end
        if d == 58
          i = js_clock(p, i, n)
          if i < 0
            ret JV_NAN
          end
          cont
        end
        if d == 47
          if year < 0
            if k == 4
              year = v
              i = e + 1
              cont
            end
          end
        end
        if d == 47
          if month < 0
            month = v - 1
            i = e + 1
            cont
          end
        end
        oc_ = 0
        if day < 0
          if k <= 2
            oc_ = 1
          end
        end
        if oc_ != 0
          day = v
        else
          if year < 0
            year = v
            if k <= 2
              year = v + 1900
              if v < 50
                year = v + 2000
              end
            end
          else
            ret JV_NAN
          end
        end
        i = e
        cont
      end
    end
    c = js_lowc(c)
    if c >= 97
      if c <= 122
        e = i
        while e < n
          d = js_lowc(js_ch(p, e))
          oc_ = 0
          if d < 97
            oc_ = 1
          end
          if oc_ == 0
            if d > 122
              oc_ = 1
            end
          end
          if oc_ != 0
            break
          end
          e += 1
        end
        if e - i == 2
          d = js_lowc(js_ch(p, i + 1))
          if d == 109
            if c == 112
              pm = 12
            end
          end
          if d == 109
            if c == 97
              pm = 24
            end
          end
        end
        if e - i == 1
          if c != 122
            if c != 116
              ret JV_NAN
            end
          end
        end
        if e - i >= 3
          q = js_flat(ja(JA_monthnames))
          k = 0
          z = 0
          while k < 12
            if js_lowc(js_ch(q, k * 3)) == c
              if js_ch(q, k * 3 + 1) == js_lowc(js_ch(p, i + 1))
                if js_ch(q, k * 3 + 2) == js_lowc(js_ch(p, i + 2))
                  month = k
                  z = 1
                  break
                end
              end
            end
            k += 1
          end
          if z == 0
            ; days of the week and names of zones say nothing new; other words do
            q = js_flat(ja(JA_daynames))
            for k 0 7
              if js_lowc(js_ch(q, k * 3)) == c
                if js_ch(q, k * 3 + 1) == js_lowc(js_ch(p, i + 1))
                  z = 1
                end
              end
            end
            oc_ = 0
            if c == 103
              if e - i == 3
                oc_ = 1
              end
            end
            if oc_ == 0
              if c == 117
                if e - i == 3
                  oc_ = 1
                end
              end
            end
            if oc_ != 0
              z = 2
            end
            if z == 0
              ret JV_NAN
            end
            if z == 2
              if e < n
                e = js_zone(p, e, n)
                if e < 0
                  ret JV_NAN
                end
              end
            end
          end
        end
        i = e
        cont
      end
    end
    oc_ = 0
    if c == 43
      oc_ = 1
    end
    if oc_ == 0
      if c == 45
        oc_ = 1
      end
    end
    if oc_ != 0
      if year >= 0
        e = js_zone(p, i, n)
        if e < 0
          ret JV_NAN
        end
        i = jmax(e, i + 1)
        cont
      end
    end
    if c == 40
      loop
        if i >= n
          break
        end
        if js_ch(p, i) == 41
          break
        end
        i += 1
      end
    end
    i += 1
  end
  oc_ = 0
  if month < 0
    oc_ = 1
  end
  if oc_ == 0
    if month > 11
      oc_ = 1
    end
  end
  if oc_ == 0
    if day < 1
      oc_ = 1
    end
  end
  if oc_ == 0
    if day > 31
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NAN
  end
  if year < 0
    year = 2001
  end
  if pm == 12
    if t.u64[4] < 12
      t.u64[4] = t.u64[4] + 12
    end
  end
  if pm == 24
    if t.u64[4] == 12
      t.u64[4] = 0
    end
  end
  t.u64[1] = year
  t.u64[2] = month
  t.u64[3] = day
  ret js_fromparts()
endfn

; ---------------------------------------------------------------- memory by bytes
; ArrayBuffer: JO_A its piece, JO_LEN its bytes. A typed list: JO_A the buffer, JO_B kind | where it begins << 8, JO_LEN how many.
; kinds: 0 i8, 1 u8, 2 u8 held within 0 to 255, 3 i16, 4 u16, 5 i32, 6 u32, 7 f32, 8 f64
fn jy_size k:i64 -> i64
  if k < 3
    ret 1
  end
  if k < 5
    ret 2
  end
  if k < 8
    ret 4
  end
  ret 8
endfn

fn jy_buf n:i64 -> i64
  oc_ = 0
  if n > 200000000
    oc_ = 1
  end
  if oc_ == 0
    if jh_room(n / 8 + 10) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_badlen, JV_HOLE, 0)
  end
  b = jo_new(JC_BUFFER, jgl(JR_BUFFER))
  jhs(jp(b) + JO_LEN, n)
  jhs(jp(b) + JO_A, jref(jh_new(2 + n / 8, JK_RAW)))
  ret b
endfn

; a list of kind k with n places from byte from of buffer b on
fn jy_new k:i64 b:i64 from:i64 n:i64 -> i64
  h = static JH
  p = js_get(js_get(jgl(JR_GLOBAL), ja(JA_Uint8Array)), ja(JA_prototype))
  l = js_split1(ja(JA_typednames), 44)
  p = js_own(js_own(jgl(JR_GLOBAL), js_key(jl_get(l, k))), ja(JA_prototype))
  o = jo_new(JC_TYPED, p)
  h.u64[jp(o) + JO_A] = b
  h.u64[jp(o) + JO_B] = k | (from << 8)
  h.u64[jp(o) + JO_LEN] = n
  ret o
endfn

; the byte in JH where place i begins
fn jy_at p:i64 i:i64 -> i64
  h = static JH
  b = h.u64[p + JO_A] & 0xffffffff
  w = h.u64[p + JO_B]
  ret ((h.u64[b + JO_A] & 0xffffffff) + 1) * 8 + (w >> 8) + i * jy_size(w & 255)
endfn

fn jy_get o:i64 i:i64 -> i64
  h = static JH
  p = jp(o)
  if i >= h.u64[p + JO_LEN]
    ret JV_UNDEF
  end
  ret jy_read(jy_at(p, i), h.u64[p + JO_B] & 255)
endfn

fn jy_read a:i64 k:i64 -> i64
  h = static JH
  v = 0
  n = jy_size(k)
  for i 0 n
    v = v | (h[a + i] << (i * 8))
  end
  if k < 7
    if k < 3
      if k == 0
        ret jint(sar(v << 56, 56))
      end
    else
      if k == 3
        ret jint(sar(v << 48, 48))
      else
        if k == 5
          ret jint(sar(v << 32, 32))
        end
      end
    end
  else
    if k < 9
      if k == 7
        ret jf_val(js_f32(v))
      else
        if k == 8
          ret jf_val(v)
        end
      end
    else
      if k == 9
        if v < 0
          ret jq_of(0 - v, 0, 1)
        end
        ret jq_of(v, 0, 0)
      else
        if k == 10
          ret jq_of(v, 0, 0)
        end
      end
    end
  end
  ret jint(v)
endfn

; a value as a list of kind k keeps it
fn jy_num k:i64 v:i64 -> i64
  if k > 8
    ret js_tobig(v, 1)
  end
  ret js_num(v)
endfn

fn jy_set o:i64 i:i64 v:i64 -> i64
  h = static JH
  p = jp(o)
  w = jy_num(h.u64[p + JO_B] & 255, v)
  if w == JV_EXC
    ret w
  end
  if i >= h.u64[p + JO_LEN]
    ret v
  end
  jy_write(jy_at(p, i), h.u64[p + JO_B] & 255, w)
  ret v
endfn

fn jy_write a:i64 k:i64 v:i64
  w = 0
  h = static JH
  if k == 2
    if v == JV_NAN
      v = JV_INT0
    end
    if (v >> 48) != JT_INT
      x = jn_whole(v, 0)
      y = jn_sub(v, x)
      if y == 0x3fe0000000000000
        v = jint(jn_int(x) + (jn_int(x) & 1))
      else
        v = jn_whole(v, 3)
      end
    end
    w = jmin(jmax(jn_int(v), 0), 255)
  else
    if k == 7
      w = js_tof32(jn_d(v))
    else
      if k == 8
        w = jn_d(v)
      else
        if k > 8
          w = jq_u64(v)
        else
          w = jn_u32(v)
        end
      end
    end
  end
  n = jy_size(k)
  for i 0 n
    h[a + i] = (w >> (i * 8)) & 255
  end
endfn

; r has the words of another list or buffer: it gets bytes of its own
fn jy_dup r:i64
  n = 0
  z = 0
  a = 0
  h = static JH
  p = jp(r)
  if jo_cls(r) == JC_TYPED
    k = h.u64[p + JO_B] & 255
    n = h.u64[p + JO_LEN] * jy_size(k)
    a = jy_at(p, 0)
    b = jy_buf(n)
    if b == JV_EXC
      ret
    end
    h.u64[p + JO_A] = b
    h.u64[p + JO_B] = k
    z = jy_at(p, 0)
  else
    n = h.u64[p + JO_LEN]
    a = ((h.u64[p + JO_A] & 0xffffffff) + 1) * 8
    b = jy_buf(n)
    if b == JV_EXC
      ret
    end
    h.u64[p + JO_A] = h.u64[jp(b) + JO_A]
    z = ((h.u64[p + JO_A] & 0xffffffff) + 1) * 8
  end
  for i 0 n
    h[z + i] = h[a + i]
  end
endfn

fn jl_ArrayBuffer t:i64 a:i64 n:i64 -> i64
  if jgl(JG_NEWT) == JV_UNDEF
    ret js_type(JA_msg_newp, JV_HOLE, 0)
  end
  k = jarg_int(a, n, 0, 0)
  if k == JX_BAD
    ret JV_EXC
  end
  if k < 0
    k = 0x7fffffff
  end
  ret jy_buf(k)
endfn

fn jl_bslice t:i64 a:i64 n:i64 -> i64
  h = static JH
  if jv_cls(t) != JC_BUFFER
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  m = h.u64[jp(t) + JO_LEN]
  i = jx_place(jarg_int(a, n, 0, 0), m)
  e = jmax(jx_place(jarg_int(a, n, 1, m), m), i)
  b = jy_buf(e - i)
  if b == JV_EXC
    ret b
  end
  x = ((h.u64[jp(t) + JO_A] & 0xffffffff) + 1) * 8 + i
  y = ((h.u64[jp(b) + JO_A] & 0xffffffff) + 1) * 8
  a1_ = e - i
  for j 0 a1_
    h[y + j] = h[x + j]
  end
  ret b
endfn

fn jl_blen t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_BUFFER
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  ret jint(jh(jp(t) + JO_LEN))
endfn

fn jl_isview t:i64 a:i64 n:i64 -> i64
  if jv_cls(jarg(a, n, 0)) == JC_TYPED
    ret JV_TRUE
  end
  ret JV_FALSE
endfn

fn jl_Typed k:i64 t:i64 a:i64 n:i64 -> i64
  l = 0
  i = 0
  r = 0
  h = static JH
  w = jgl(JG_NEWT)
  me = jgl(JG_CALLEE)
  if w == JV_UNDEF
    ret js_type(JA_msg_newp, JV_HOLE, 0)
  end
  z = jy_size(k)
  v = jarg(a, n, 0)
  if jv_cls(v) == JC_BUFFER
    m = h.u64[jp(v) + JO_LEN]
    i = jarg_int(a, n, 1, 0)
    if i == JX_BAD
      ret JV_EXC
    end
    oc_ = 0
    if i < 0
      oc_ = 1
    end
    if oc_ == 0
      if i > m
        oc_ = 1
      end
    end
    if oc_ == 0
      if i % z != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret js_fail(JR_RANGEERR, JA_msg_badlen, JV_HOLE, 0)
    end
    c = jarg_int(a, n, 2, (m - i) / z)
    oc_ = 0
    if c < 0
      oc_ = 1
    end
    if oc_ == 0
      if i + c * z > m
        oc_ = 1
      end
    end
    if oc_ != 0
      ret js_fail(JR_RANGEERR, JA_msg_badlen, JV_HOLE, 0)
    end
    r = jy_new(k, v, i, c)
  else
    if (v >> 48) == JT_OBJ
      ; the values of a list, or of anything that can be gone through
      if jv_cls(v) == JC_TYPED
        l = js_dup(v, 1)
      else
        l = js_list(v, JV_UNDEF, JV_UNDEF)
      end
      if l == JV_EXC
        ret l
      end
      js_push(l)
      m = ja_len(l)
      b = jy_buf(m * z)
      if b == JV_EXC
        ret b
      end
      r = jy_new(k, b, 0, m)
      js_push(r)
      for i 0 m
        x = jl_get(l, i)
        if x == JV_HOLE
          x = JV_UNDEF
        end
        if jy_set(r, i, x) == JV_EXC
          ret JV_EXC
        end
      end
    else
      m = jarg_int(a, n, 0, 0)
      if m == JX_BAD
        ret JV_EXC
      end
      if m < 0
        m = 0x7fffffff
      end
      b = jy_buf(m * z)
      if b == JV_EXC
        ret b
      end
      r = jy_new(k, b, 0, m)
    end
  end
  if w != me
    p = js_get(w, ja(JA_prototype))
    if (p >> 48) == JT_OBJ
      h.u64[jp(r) + JO_PROTO] = p
    end
  end
  ret r
endfn

fn jl_yget how:i64 t:i64 a:i64 n:i64 -> i64
  h = static JH
  if jv_cls(t) != JC_TYPED
    if how == 4
      ret JV_UNDEF
    end
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  p = jp(t)
  k = h.u64[p + JO_B]
  if how == 0
    ret jint(h.u64[p + JO_LEN])
  end
  if how == 1
    ret jint(h.u64[p + JO_LEN] * jy_size(k & 255))
  end
  if how == 2
    ret jint(k >> 8)
  end
  if how == 3
    ret h.u64[p + JO_A]
  end
  ret jl_get(js_split1(ja(JA_typednames), 44), k & 255)
endfn

fn jy_kind t:i64 -> i64
  ret jh(jp(t) + JO_B) & 255
endfn

; a list of kind k from an ordinary one
fn jy_from k:i64 l:i64 -> i64
  if l == JV_EXC
    ret l
  end
  js_push(l)
  m = ja_len(l)
  b = jy_buf(m * jy_size(k))
  if b == JV_EXC
    ret b
  end
  r = jy_new(k, b, 0, m)
  js_push(r)
  for i 0 m
    if jy_set(r, i, jl_get(l, i)) == JV_EXC
      ret JV_EXC
    end
  end
  ret r
endfn

fn jl_yeach how:i64 t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  ret jy_from(jy_kind(t), jl_each(how, t, a, n))
endfn

fn jl_yslice t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  ret jy_from(jy_kind(t), jl_slice(t, a, n))
endfn

fn jl_ysort t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  l = js_dup(t, 1)
  js_push(l)
  m = ja_len(l)
  f = jarg(a, n, 0)
  if f == JV_UNDEF
    f = jx_native(JL_bynumber, JV_INT0)
    js_push(f)
  end
  p = js_order(l, f)
  if p == JV_EXC
    ret p
  end
  for i 0 m
    x = jy_set(t, i, jl_get(l, jival(jl_get(p, i))))
  end
  ret t
endfn

fn jl_bynumber t:i64 a:i64 n:i64 -> i64
  ret jint(jn_lt(js_st(a + 1), js_st(a)))
endfn

fn jl_ysub t:i64 a:i64 n:i64 -> i64
  h = static JH
  if jv_cls(t) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  p = jp(t)
  m = h.u64[p + JO_LEN]
  i = jx_place(jarg_int(a, n, 0, 0), m)
  e = jmax(jx_place(jarg_int(a, n, 1, m), m), i)
  k = jy_kind(t)
  ret jy_new(k, h.u64[p + JO_A], (h.u64[p + JO_B] >> 8) + i * jy_size(k), e - i)
endfn

fn jl_yset t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  l = js_obj(jarg(a, n, 0))
  if l == JV_EXC
    ret l
  end
  l = js_dup(l, 1)
  if l == JV_EXC
    ret l
  end
  js_push(l)
  i = jarg_int(a, n, 1, 0)
  m = ja_len(l)
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if i + m > jh(jp(t) + JO_LEN)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_badlen, JV_HOLE, 0)
  end
  for j 0 m
    if jy_set(t, i + j, jl_get(l, j)) == JV_EXC
      ret JV_EXC
    end
  end
  ret JV_UNDEF
endfn

fn jl_yfrom t:i64 a:i64 n:i64 -> i64
  l = js_list(jarg(a, n, 0), jarg(a, n, 1), jarg(a, n, 2))
  if l == JV_EXC
    ret l
  end
  ret js_new1(t, l)
endfn

fn jl_yof t:i64 a:i64 n:i64 -> i64
  l = ja_new(n)
  for i 0 n
    ja_push(l, js_st(a + i))
  end
  ret js_new1(t, l)
endfn

fn jl_DataView t:i64 a:i64 n:i64 -> i64
  h = static JH
  if jgl(JG_NEWT) == JV_UNDEF
    ret js_type(JA_msg_newp, JV_HOLE, 0)
  end
  v = jarg(a, n, 0)
  if jv_cls(v) != JC_BUFFER
    ret js_type(0, v, JA_msg_notobj)
  end
  p = js_newat_proto()
  m = h.u64[jp(v) + JO_LEN]
  i = jarg_int(a, n, 1, 0)
  c = jarg_int(a, n, 2, m - i)
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if c < 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if i + c > m
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_badlen, JV_HOLE, 0)
  end
  o = jo_new(JC_TYPED, p)
  h.u64[jp(o) + JO_A] = v
  h.u64[jp(o) + JO_B] = 1 | (i << 8)
  h.u64[jp(o) + JO_LEN] = c
  ret o
endfn

fn js_newat_proto -> i64
  ret js_get(jgl(JG_NEWT), ja(JA_prototype))
endfn

fn jl_vget k:i64 t:i64 a:i64 n:i64 -> i64
  b = static JBYTES
  h = static JH
  if jv_cls(t) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  i = jarg_int(a, n, 0, 0)
  z = jy_size(k)
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if i + z > jh(jp(t) + JO_LEN)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_index, JV_HOLE, 0)
  end
  x = jy_at(jp(t), i)
  oc_ = 0
  if js_true(jarg(a, n, 1)) != 0
    oc_ = 1
  end
  if oc_ == 0
    if z == 1
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jy_read(x, k)
  end
  jy_flip(x, z)
  v = jy_read(x, k)
  jy_flip(x, z)
  ret v
endfn

fn jl_vset k:i64 t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  i = jarg_int(a, n, 0, 0)
  z = jy_size(k)
  v = jy_num(k, jarg(a, n, 1))
  if v == JV_EXC
    ret v
  end
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if i + z > jh(jp(t) + JO_LEN)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_index, JV_HOLE, 0)
  end
  x = jy_at(jp(t), i)
  jy_write(x, k, v)
  if js_true(jarg(a, n, 2)) == 0
    jy_flip(x, z)
  end
  ret JV_UNDEF
endfn

fn jy_flip a:i64 n:i64
  h = static JH
  i = 0
  j = n - 1
  while i < j
    x = h[a + i]
    h[a + i] = h[a + j]
    h[a + j] = x
    i += 1
    j -= 1
  end
endfn

fn jl_tencode t:i64 a:i64 n:i64 -> i64
  h = static JH
  s = jarg(a, n, 0)
  if s == JV_UNDEF
    s = jgl(JR_EMPTY)
  end
  s = js_str(s)
  if s == JV_EXC
    ret s
  end
  m = js_len(s) * 3 + 8
  q = jy_buf(m)
  if q == JV_EXC
    ret q
  end
  x = ((h.u64[jp(q) + JO_A] & 0xffffffff) + 1) * 8
  w = slice h x m
  k = js_bytes(s, w)
  h.u64[jp(q) + JO_LEN] = k
  ret jy_new(1, q, 0, k)
endfn

fn jl_tdecode t:i64 a:i64 n:i64 -> i64
  h = static JH
  v = jarg(a, n, 0)
  if v == JV_UNDEF
    ret jgl(JR_EMPTY)
  end
  if jv_cls(v) == JC_BUFFER
    v = jy_new(1, v, 0, h.u64[jp(v) + JO_LEN])
  end
  if jv_cls(v) != JC_TYPED
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  m = h.u64[jp(v) + JO_LEN] * jy_size(jy_kind(v))
  x = jy_at(jp(v), 0)
  if m >= 3
    if h[x] == 0xef
      if h[x + 1] == 0xbb
        if h[x + 2] == 0xbf
          x += 3
          m -= 3
        end
      end
    end
  end
  if jh_room(m / 4 + 100) == 0
    jgs(JG_DEAD, 1)
    ret jgl(JR_EMPTY)
  end
  w = slice h x m
  ret js_utf(w, m)
endfn
