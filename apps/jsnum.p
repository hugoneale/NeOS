; apps/jsnum.p: the numbers of JavaScript, for the browser. A program outside the kernel has no floating point unit to itself, so a number
; with a fraction (a double, IEEE 754) is worked out here in whole numbers, rounded to the nearest as the standard says.
; A value of JavaScript is 64 bits. A double stands for itself; what no double looks like (from 0xFFF8 at the top on) is the rest:
;   0xFFF8 a whole number of 48 bits     0xFFF9 an object     0xFFFA a string     0xFFFB a symbol     (its place in the heap, apps/jsheap.p)
;   0xFFFC undefined, null, false, true and a hole            0xFFFD a part of an object that no script sees
;   0xFFFE a BigInt (apps/jsbig.p)
; A number that is whole and fits 48 bits is always kept as one, so two equal numbers are the same bits (but for -0 and NaN).
const JT_INT 0xFFF8
const JT_OBJ 0xFFF9
const JT_STR 0xFFFA
const JT_SYM 0xFFFB
const JT_ODD 0xFFFC
const JT_REF 0xFFFD
const JT_BIG 0xFFFE
const JV_INT0 0xFFF8000000000000
const JV_OBJ0 0xFFF9000000000000
const JV_STR0 0xFFFA000000000000
const JV_SYM0 0xFFFB000000000000
const JV_REF0 0xFFFD000000000000
const JV_BIG0 0xFFFE000000000000
const JV_UNDEF 0xFFFC000000000000
const JV_NULL 0xFFFC000000000001
const JV_FALSE 0xFFFC000000000002
const JV_TRUE 0xFFFC000000000003
; no value yet: a hole in an array, a let before its line; and what a function answers when it threw
const JV_HOLE 0xFFFC000000000004
const JV_EXC 0xFFFC000000000005
const JV_NAN 0x7FF8000000000000
const JV_INF 0x7FF0000000000000
const JV_NINF 0xFFF0000000000000
const JV_NZERO 0x8000000000000000
const JLOW 0xffffffffffff
; big whole numbers for exact decimals: 6 of them, 48 words of 32 bits each, the last word how many are in use
; the memory from here to JROOMZ (apps/jsdom.p) comes with the first page that has scripts (apps/webwin.p, ww_room; tools/bigprog.py)
static JROOM 16
static JBG 2304
; the digits of a number; the text of a number
static JDG 1280
static JNB 1408
static JDX 64

fn jint v:i64 -> i64
  ret JV_INT0 | (v & JLOW)
endfn

fn jival v:i64 -> i64
  ret sar(v << 16, 16)
endfn

fn jisint v:i64 -> i64
  if (v >> 48) == JT_INT
    ret 1
  end
  ret 0
endfn

fn jisnum v:i64 -> i64
  if v u< 0xFFF9000000000000
    ret 1
  end
  ret 0
endfn

fn jbool b:i64 -> i64
  if b != 0
    ret JV_TRUE
  end
  ret JV_FALSE
endfn

; the upper half of a product of 64 by 64 bits
fn jmulh a:i64 b:i64 -> i64
  al = a & 0xffffffff
  ah = a >> 32
  bl = b & 0xffffffff
  bh = b >> 32
  t = (al * bl) >> 32
  u = ah * bl + t
  t = al * bh + (u & 0xffffffff)
  ret ah * bh + (u >> 32) + (t >> 32)
endfn

fn jclz x:i64 -> i64
  if x == 0
    ret 64
  end
  n = 0
  if x u<= 0xffffffff
    n += 32
    x = x << 32
  end
  if x u<= 0xffffffffffff
    n += 16
    x = x << 16
  end
  if x u<= 0xffffffffffffff
    n += 8
    x = x << 8
  end
  if x u<= 0xfffffffffffffff
    n += 4
    x = x << 4
  end
  if x u<= 0x3fffffffffffffff
    n += 2
    x = x << 2
  end
  if x u<= 0x7fffffffffffffff
    n += 1
  end
  ret n
endfn

; sign, exponent and significand (its top bit set) of sig * 2^e -> a double; the lowest bit of sig also stands for all that was cut off
fn jf_pack s:i64 e:i64 m:i64 -> i64
  if m == 0
    ret s << 63
  end
  x = e + 1086
  if x >= 2047
    ret (s << 63) | JV_INF
  end
  if x <= 0
    k = 1 - x
    if k > 63
      m = 1
    else
      r = m << (64 - k)
      m = m >> k
      if r != 0
        m = m | 1
      end
    end
    x = 0
  else
    x -= 1
  end
  r = m & 0x7ff
  m = m >> 11
  if r > 0x400
    m += 1
  else
    if r == 0x400
      m += m & 1
    end
  end
  if x > 0
    ret (s << 63) | ((x << 52) + m)
  end
  ; below the smallest normal number, or its first one
  ret (s << 63) | m
endfn

; any whole number of 64 bits (unsigned, with a sign) times 2^e
fn jf_norm s:i64 e:i64 m:i64 -> i64
  k = jclz(m)
  if k == 64
    ret s << 63
  end
  ret jf_pack(s, e - k, m << k)
endfn

fn jf_exp b:i64 -> i64
  ret (b >> 52) & 2047
endfn

; the significand of a finite double with its top bit at 63 (0 for a zero), and its exponent
fn jf_sig b:i64 -> i64
  m = b & 0xfffffffffffff
  if jf_exp(b) != 0
    ret (m | 0x10000000000000) << 11
  end
  ret m << jclz(m)
endfn

fn jf_e b:i64 -> i64
  x = jf_exp(b)
  if x != 0
    ret x - 1086
  end
  ret 0 - 1074 - jclz(b & 0xfffffffffffff)
endfn

fn jf_isnan b:i64 -> i64
  if (b & 0x7fffffffffffffff) u> JV_INF
    ret 1
  end
  ret 0
endfn

; a double as a value: whole numbers that fit become whole
fn jf_val b:i64 -> i64
  x = jf_exp(b)
  if b == 0
    ret JV_INT0
  end
  if x == 2047
    if b & 0xfffffffffffff != 0
      ret JV_NAN
    end
    ret b
  end
  if x < 1023
    ret b
  end
  if x > 1069
    ret b
  end
  k = 1075 - x
  m = (b & 0xfffffffffffff) | 0x10000000000000
  if (m >> k) << k != m
    ret b
  end
  m = m >> k
  if b < 0
    m = 0 - m
  end
  ret jint(m)
endfn

; a number (either kind) as a double
fn jn_d v:i64 -> i64
  if (v >> 48) != JT_INT
    ret v
  end
  i = jival(v)
  if i < 0
    ret jf_norm(1, 0, 0 - i)
  end
  ret jf_norm(0, 0, i)
endfn

; a whole number of 64 bits as a value
fn jn_i i:i64 -> i64
  if ((i + 0x800000000000) >> 48) == 0
    ret jint(i)
  end
  if i < 0
    ret jf_norm(1, 0, 0 - i)
  end
  ret jf_norm(0, 0, i)
endfn

fn jf_add a:i64 b:i64 -> i64
  m = 0
  xa = jf_exp(a)
  xb = jf_exp(b)
  oc_ = 0
  if xa == 2047
    oc_ = 1
  end
  if oc_ == 0
    if xb == 2047
      oc_ = 1
    end
  end
  if oc_ != 0
    oc_ = 0
    if jf_isnan(a) != 0
      oc_ = 1
    end
    if oc_ == 0
      if jf_isnan(b) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JV_NAN
    end
    if xa != 2047
      ret b
    end
    if xb != 2047
      ret a
    end
    if a == b
      ret a
    end
    ret JV_NAN
  end
  if (a << 1) u< (b << 1)
    t = a
    a = b
    b = t
  end
  s = a >> 63
  ma = jf_sig(a)
  mb = jf_sig(b)
  if mb == 0
    if ma == 0
      ret a & b
    end
    ret a
  end
  ea = jf_e(a)
  k = ea - jf_e(b)
  ma = ma >> 1
  mb = mb >> 1
  if k > 62
    mb = 1
  else
    if k > 0
      r = mb & ((1 << k) - 1)
      mb = mb >> k
      if r != 0
        mb = mb | 1
      end
    end
  end
  if (b >> 63) == s
    m = ma + mb
  else
    m = ma - mb
    if m == 0
      ret 0
    end
  end
  k = jclz(m)
  ret jf_pack(s, ea + 1 - k, m << k)
endfn

fn jf_neg a:i64 -> i64
  if jf_isnan(a) != 0
    ret a
  end
  ret a ^ JV_NZERO
endfn

fn jf_sub a:i64 b:i64 -> i64
  ret jf_add(a, jf_neg(b))
endfn

fn jf_mul a:i64 b:i64 -> i64
  s = (a ^ b) >> 63
  xa = jf_exp(a)
  xb = jf_exp(b)
  oc_ = 0
  if xa == 2047
    oc_ = 1
  end
  if oc_ == 0
    if xb == 2047
      oc_ = 1
    end
  end
  if oc_ != 0
    oc_ = 0
    if jf_isnan(a) != 0
      oc_ = 1
    end
    if oc_ == 0
      if jf_isnan(b) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JV_NAN
    end
    oc_ = 0
    if (a << 1) == 0
      oc_ = 1
    end
    if oc_ == 0
      if (b << 1) == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JV_NAN
    end
    ret (s << 63) | JV_INF
  end
  oc_ = 0
  if (a << 1) == 0
    oc_ = 1
  end
  if oc_ == 0
    if (b << 1) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret s << 63
  end
  ma = jf_sig(a)
  mb = jf_sig(b)
  h = jmulh(ma, mb)
  e = jf_e(a) + jf_e(b) + 64
  l = ma * mb
  if h > 0
    h = (h << 1) | (l >> 63)
    l = l << 1
    e -= 1
  end
  if l != 0
    h = h | 1
  end
  ret jf_pack(s, e, h)
endfn

fn jf_div a:i64 b:i64 -> i64
  s = (a ^ b) >> 63
  xa = jf_exp(a)
  xb = jf_exp(b)
  if xa == 2047
    oc_ = 0
    if xb == 2047
      oc_ = 1
    end
    if oc_ == 0
      if jf_isnan(a) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JV_NAN
    end
    ret (s << 63) | JV_INF
  end
  if xb == 2047
    if jf_isnan(b) != 0
      ret JV_NAN
    end
    ret s << 63
  end
  if (b << 1) == 0
    if (a << 1) == 0
      ret JV_NAN
    end
    ret (s << 63) | JV_INF
  end
  if (a << 1) == 0
    ret s << 63
  end
  r = jf_sig(a) >> 1
  d = jf_sig(b) >> 1
  e = jf_e(a) - jf_e(b)
  if r u< d
    r = r << 1
    e -= 1
  end
  ; r / d is in [1, 2): 57 bits of it
  q = 0
  for i 0 57
    q = q << 1
    if r u>= d
      r -= d
      q = q | 1
    end
    r = r << 1
  end
  q = q << 7
  if r != 0
    q = q | 1
  end
  ret jf_pack(s, e - 63, q)
endfn

fn jf_sqrt a:i64 -> i64
  if (a << 1) == 0
    ret a
  end
  oc_ = 0
  if jf_isnan(a) != 0
    oc_ = 1
  end
  if oc_ == 0
    if a < 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NAN
  end
  if a == JV_INF
    ret a
  end
  m = jf_sig(a)
  e = jf_e(a)
  ; an even exponent, 62 or 63 bits of it above the point
  if e & 1 != 0
    m = m >> 1
    e += 1
  end
  r = 0
  q = 0
  for i 0 58
    r = (r << 2) | (m >> 62)
    m = m << 2
    q = q << 1
    t = (q << 1) | 1
    if r u>= t
      r -= t
      q = q | 1
    end
  end
  k = jclz(q)
  q = q << k
  if r != 0
    q = q | 1
  end
  ret jf_pack(0, sar(e, 1) - 26 - k, q)
endfn

; 1 when a < b, 0 when not, -1 when one of them is no number
fn jf_lt a:i64 b:i64 -> i64
  oc_ = 0
  if jf_isnan(a) != 0
    oc_ = 1
  end
  if oc_ == 0
    if jf_isnan(b) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret -1
  end
  if a < 0
    a = JV_NZERO - a
  end
  if b < 0
    b = JV_NZERO - b
  end
  if a < b
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- the same on values
fn jn_add a:i64 b:i64 -> i64
  if (a >> 48) == JT_INT
    if (b >> 48) == JT_INT
      ret jn_i(jival(a) + jival(b))
    end
  end
  ret jf_val(jf_add(jn_d(a), jn_d(b)))
endfn

fn jn_sub a:i64 b:i64 -> i64
  if (a >> 48) == JT_INT
    if (b >> 48) == JT_INT
      ret jn_i(jival(a) - jival(b))
    end
  end
  ret jf_val(jf_sub(jn_d(a), jn_d(b)))
endfn

fn jn_mul a:i64 b:i64 -> i64
  if (a >> 48) == JT_INT
    if (b >> 48) == JT_INT
      x = jival(a)
      y = jival(b)
      if x + 0x40000000 u< 0x80000000
        if y + 0x40000000 u< 0x80000000
          r = x * y
          if r != 0
            ret jn_i(r)
          end
          oc_ = 0
          if x < 0
            oc_ = 1
          end
          if oc_ == 0
            if y < 0
              oc_ = 1
            end
          end
          if oc_ != 0
            ret JV_NZERO
          end
          ret JV_INT0
        end
      end
    end
  end
  ret jf_val(jf_mul(jn_d(a), jn_d(b)))
endfn

fn jn_div a:i64 b:i64 -> i64
  if (a >> 48) == JT_INT
    if (b >> 48) == JT_INT
      x = jival(a)
      y = jival(b)
      if y != 0
        if x != 0
          q = x / y
          if q * y == x
            ret jn_i(q)
          end
        end
      end
    end
  end
  ret jf_val(jf_div(jn_d(a), jn_d(b)))
endfn

fn jn_neg a:i64 -> i64
  if a == JV_INT0
    ret JV_NZERO
  end
  if (a >> 48) == JT_INT
    ret jn_i(0 - jival(a))
  end
  ret jf_val(jf_neg(a))
endfn

fn jf_mod a:i64 b:i64 -> i64
  oc_ = 0
  if jf_isnan(a) != 0
    oc_ = 1
  end
  if oc_ == 0
    if jf_isnan(b) != 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if jf_exp(a) == 2047
      oc_ = 1
    end
  end
  if oc_ == 0
    if (b << 1) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NAN
  end
  oc_ = 0
  if jf_exp(b) == 2047
    oc_ = 1
  end
  if oc_ == 0
    if (a << 1) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret a
  end
  s = a >> 63
  m = jf_sig(a) >> 1
  d = jf_sig(b) >> 1
  k = jf_e(a) - jf_e(b)
  if k < 0
    ret a
  end
  loop
    if m u>= d
      m -= d
    end
    oc_ = 0
    if k == 0
      oc_ = 1
    end
    if oc_ == 0
      if m == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    m = m << 1
    k -= 1
  end
  ret jf_norm(s, jf_e(b) + 1, m)
endfn

fn jn_mod a:i64 b:i64 -> i64
  if (a >> 48) == JT_INT
    if (b >> 48) == JT_INT
      x = jival(a)
      y = jival(b)
      if y != 0
        r = x % y
        if r == 0
          if x < 0
            ret JV_NZERO
          end
        end
        ret jint(r)
      end
    end
  end
  ret jf_val(jf_mod(jn_d(a), jn_d(b)))
endfn

fn jn_lt a:i64 b:i64 -> i64
  if (a >> 48) == JT_INT
    if (b >> 48) == JT_INT
      if jival(a) < jival(b)
        ret 1
      end
      ret 0
    end
  end
  ret jf_lt(jn_d(a), jn_d(b))
endfn

fn jn_eq a:i64 b:i64 -> i64
  if a == b
    if a == JV_NAN
      ret 0
    end
    ret 1
  end
  if a == JV_NZERO
    if b == JV_INT0
      ret 1
    end
  end
  if b == JV_NZERO
    if a == JV_INT0
      ret 1
    end
  end
  ret 0
endfn

; towards zero, as a whole number of 64 bits; 0 for NaN, the ends for what is larger
fn jn_int v:i64 -> i64
  if (v >> 48) == JT_INT
    ret jival(v)
  end
  if jf_isnan(v) != 0
    ret 0
  end
  x = jf_exp(v)
  if x < 1023
    ret 0
  end
  if x >= 1085
    if v < 0
      ret 0 - 0x3fffffffffffffff
    end
    ret 0x3fffffffffffffff
  end
  m = (v & 0xfffffffffffff) | 0x10000000000000
  if x >= 1075
    m = m << (x - 1075)
  else
    m = m >> (1075 - x)
  end
  if v < 0
    ret 0 - m
  end
  ret m
endfn

; the lowest 32 bits of a number, as the operators on bits want them (without sign)
fn jn_u32 v:i64 -> i64
  if (v >> 48) == JT_INT
    ret v & 0xffffffff
  end
  x = jf_exp(v)
  oc_ = 0
  if x < 1023
    oc_ = 1
  end
  if oc_ == 0
    if x == 2047
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  m = (v & 0xfffffffffffff) | 0x10000000000000
  if x >= 1075
    if x >= 1075 + 32
      ret 0
    end
    m = m << (x - 1075)
  else
    m = m >> (1075 - x)
  end
  if v < 0
    m = 0 - m
  end
  ret m & 0xffffffff
endfn

fn jn_i32 v:i64 -> i64
  v = jn_u32(v)
  ret sar(v << 32, 32)
endfn

; k 0 floor, 1 ceil, 2 towards zero, 3 round (halves go up)
fn jn_whole v:i64 k:i64 -> i64
  r = 0
  if (v >> 48) == JT_INT
    ret v
  end
  x = jf_exp(v)
  if x >= 1075
    ret v
  end
  if v == JV_NZERO
    ret v
  end
  if k == 3
    if x < 1021
      if v < 0
        ret JV_NZERO
      end
      ret JV_INT0
    end
    f = jn_whole(v, 0)
    if jn_lt(jn_sub(v, f), 0x3fe0000000000000) != 0
      r = f
    else
      r = jn_add(f, jint(1))
    end
    if r == JV_INT0
      if v < 0
        ret JV_NZERO
      end
    end
    ret r
  end
  i = jn_int(v)
  if jn_d(jn_i(i)) == v
    ret v
  end
  if k == 0
    if v < 0
      i -= 1
    end
  end
  if k == 1
    if v > 0
      i += 1
    end
  end
  if i == 0
    if v < 0
      ret JV_NZERO
    end
  end
  ret jn_i(i)
endfn

; ---------------------------------------------------------------- big whole numbers
fn jb_get r:i64 k:i64 -> i64
  b = static JBG
  ret b.u64[r * 48 + k]
endfn

fn jb_set r:i64 v:i64
  b = static JBG
  r = r * 48
  b.u64[r] = v & 0xffffffff
  b.u64[r + 1] = v >> 32
  n = 0
  if v != 0
    n = 1
  end
  if v >> 32 != 0
    n = 2
  end
  b.u64[r + 47] = n
endfn

fn jb_copy to:i64 r:i64
  b = static JBG
  to = to * 48
  r = r * 48
  for i 0 48
    b.u64[to + i] = b.u64[r + i]
  end
endfn

fn jb_mul r:i64 m:i64
  b = static JBG
  r = r * 48
  n = b.u64[r + 47]
  c = 0
  for i 0 n
    c += b.u64[r + i] * m
    b.u64[r + i] = c & 0xffffffff
    c = c >> 32
  end
  if c != 0
    if n < 46
      b.u64[r + n] = c
      b.u64[r + 47] = n + 1
    end
  end
endfn

fn jb_shl r:i64 k:i64
  j = 0
  b = static JBG
  r = r * 48
  n = b.u64[r + 47]
  if n == 0
    ret
  end
  w = k >> 5
  k = k & 31
  i = n
  while i > 0
    i -= 1
    if i + w < 46
      b.u64[r + i + w] = b.u64[r + i]
    end
  end
  for j 0 w
    b.u64[r + j] = 0
  end
  n = jmin(n + w, 46)
  c = 0
  for j w n
    c += b.u64[r + j] << k
    b.u64[r + j] = c & 0xffffffff
    c = c >> 32
  end
  if c != 0
    if n < 46
      b.u64[r + n] = c
      n += 1
    end
  end
  b.u64[r + 47] = n
endfn

; -1, 0, 1: a against b
fn jb_cmp a:i64 r:i64 -> i64
  b = static JBG
  a = a * 48
  r = r * 48
  i = b.u64[a + 47]
  j = b.u64[r + 47]
  if i < j
    ret -1
  end
  if i > j
    ret 1
  end
  while i > 0
    i -= 1
    x = b.u64[a + i]
    y = b.u64[r + i]
    if x < y
      ret -1
    end
    if x > y
      ret 1
    end
  end
  ret 0
endfn

fn jb_trim a:i64
  b = static JBG
  a = a * 48
  n = b.u64[a + 47]
  while n > 0
    if b.u64[a + n - 1] != 0
      break
    end
    n -= 1
  end
  b.u64[a + 47] = n
endfn

fn jb_sub a:i64 r:i64
  b = static JBG
  aa = a * 48
  r = r * 48
  n = b.u64[aa + 47]
  k = b.u64[r + 47]
  c = 0
  for i 0 n
    x = b.u64[aa + i] - c
    if i < k
      x -= b.u64[r + i]
    end
    c = 0
    if x < 0
      x += 0x100000000
      c = 1
    end
    b.u64[aa + i] = x
  end
  jb_trim(a)
endfn

fn jb_add a:i64 r:i64
  b = static JBG
  a = a * 48
  r = r * 48
  n = b.u64[a + 47]
  k = b.u64[r + 47]
  m = jmax(n, k)
  c = 0
  for i 0 m
    if i < n
      c += b.u64[a + i]
    end
    if i < k
      c += b.u64[r + i]
    end
    b.u64[a + i] = c & 0xffffffff
    c = c >> 32
  end
  if c != 0
    if m < 46
      b.u64[a + m] = c
      m += 1
    end
  end
  b.u64[a + 47] = m
endfn

fn jb_bits r:i64 -> i64
  n = jb_get(r, 47)
  if n == 0
    ret 0
  end
  ret n * 32 - (jclz(jb_get(r, n - 1)) - 32)
endfn

fn jb_pow10 r:i64 k:i64
  while k >= 9
    jb_mul(r, 1000000000)
    k -= 9
  end
  while k > 0
    jb_mul(r, 10)
    k -= 1
  end
endfn

; ---------------------------------------------------------------- decimals
; m * 10^e (m below 2^64) as a double, rounded once
fn jf_dec m:i64 e:i64 -> i64
  i = 0
  if m == 0
    ret 0
  end
  if e > 310
    ret JV_INF
  end
  if e < -345
    ret 0
  end
  if (m >> 53) == 0
    if e >= -22
      if e <= 22
        ; both parts are exact, so one step rounds once
        p = 1
        a = jf_norm(0, 0, m)
        k = jabs(e)
        x = jmin(k, 19)
        for i 0 x
          p = p * 10
        end
        d = jf_norm(0, 0, p)
        p = 1
        k -= x
        for i 0 k
          p = p * 10
        end
        d = jf_mul(d, jf_norm(0, 0, p))
        if e < 0
          ret jf_div(a, d)
        end
        ret jf_mul(a, d)
      end
    end
  end
  jb_set(0, m)
  jb_set(1, 1)
  if e > 0
    jb_pow10(0, e)
  else
    jb_pow10(1, 0 - e)
  end
  k = jb_bits(0) - jb_bits(1)
  if k > 0
    jb_shl(1, k)
  else
    jb_shl(0, 0 - k)
  end
  if jb_cmp(0, 1) < 0
    jb_shl(0, 1)
    k -= 1
  end
  q = 0
  for i 0 64
    q = q << 1
    if jb_cmp(0, 1) >= 0
      jb_sub(0, 1)
      q = q | 1
    end
    jb_shl(0, 1)
  end
  if jb_get(0, 47) != 0
    q = q | 1
  end
  ret jf_pack(0, k - 63, q)
endfn

; the digits of the double b (finite, above 0) into JDG as numbers 0 to 9. how 0: as few as tell it from its neighbours; 1: n digits;
; 2: n digits behind the point. JDX word 0: the power of ten of the first digit, plus one (0.ddd * 10^x). Returns how many
fn jd_digits b:i64 how:i64 n:i64 -> i64
  g = static JDG
  x = static JDX
  m = b & 0xfffffffffffff
  e = jf_exp(b)
  if e != 0
    m = m | 0x10000000000000
  else
    e = 1
  end
  e -= 1075
  edge = 0
  if m == 0x10000000000000
    edge = 1
  end
  ; 0 the number, 1 what it is measured by, 2 and 3 half the way to the next number below and above
  jb_set(0, m)
  jb_set(1, 1)
  jb_set(2, 1)
  if e >= 0
    jb_shl(0, e + 1 + edge)
    jb_shl(1, 1 + edge)
    jb_shl(2, e)
  else
    jb_shl(0, 1 + edge)
    jb_shl(1, 1 + edge - e)
  end
  jb_copy(3, 2)
  if edge != 0
    jb_shl(3, 1)
  end
  k = (e + 63 - jclz(m)) * 1233
  k = sar(k, 12)
  if k >= 0
    jb_pow10(1, k)
  else
    jb_pow10(0, 0 - k)
    jb_pow10(2, 0 - k)
    jb_pow10(3, 0 - k)
  end
  even = 1 - (m & 1)
  ; the guess k is right or one too small, or one too large
  loop
    jb_copy(4, 0)
    if how == 0
      jb_add(4, 3)
    end
    c = jb_cmp(4, 1)
    oc_ = 0
    if c > 0
      oc_ = 1
    end
    if oc_ == 0
      if c == 0
        if how != 0
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if c == 0
        if even != 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      k += 1
      jb_mul(1, 10)
      cont
    end
    break
  end
  loop
    jb_copy(4, 0)
    if how == 0
      jb_add(4, 3)
    end
    jb_mul(4, 10)
    c = jb_cmp(4, 1)
    oc_ = 0
    if c < 0
      oc_ = 1
    end
    if oc_ == 0
      if c == 0
        if how == 0
          if even == 0
            oc_ = 1
          end
        end
      end
    end
    if oc_ != 0
      k -= 1
      jb_mul(0, 10)
      jb_mul(2, 10)
      jb_mul(3, 10)
      cont
    end
    break
  end
  x.u64[0] = k
  if how == 2
    n += k
  end
  c = 0
  if how == 0
    loop
      jb_mul(0, 10)
      jb_mul(2, 10)
      jb_mul(3, 10)
      d = 0
      while jb_cmp(0, 1) >= 0
        jb_sub(0, 1)
        d += 1
      end
      lo = jb_cmp(0, 2)
      jb_copy(4, 0)
      jb_add(4, 3)
      hi = jb_cmp(4, 1)
      low = 0
      high = 0
      oc_ = 0
      if lo < 0
        oc_ = 1
      end
      if oc_ == 0
        if lo == 0
          if even != 0
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        low = 1
      end
      oc_ = 0
      if hi > 0
        oc_ = 1
      end
      if oc_ == 0
        if hi == 0
          if even != 0
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        high = 1
      end
      if low + high == 0
        g[c] = d
        c += 1
        cont
      end
      if low + high == 2
        jb_shl(0, 1)
        c4 = jb_cmp(0, 1)
        oc_ = 0
        if c4 < 0
          oc_ = 1
        end
        if oc_ == 0
          if c4 == 0
            if (d & 1) == 0
              oc_ = 1
            end
          end
        end
        if oc_ != 0
          high = 0
        end
      end
      if high != 0
        d += 1
      end
      g[c] = d
      ret c + 1
    end
  end
  if n < 0
    ret 0
  end
  n = jmin(n, 1200)
  while c < n
    jb_mul(0, 10)
    d = 0
    while jb_cmp(0, 1) >= 0
      jb_sub(0, 1)
      d += 1
    end
    g[c] = d
    c += 1
  end
  ; the rest is a half or more: one up
  jb_shl(0, 1)
  if jb_cmp(0, 1) >= 0
    i = c
    loop
      if i == 0
        ; 9.99 became 10: a new first digit
        j = c
        while j > 0
          g[j] = g[j - 1]
          j -= 1
        end
        g[0] = 1
        x.u64[0] = k + 1
        if how == 2
          ret c + 1
        end
        ret jmax(c, 1)
      end
      i -= 1
      if g[i] < 9
        g[i] = g[i] + 1
        break
      end
      g[i] = 0
    end
  end
  ret c
endfn

fn jt_c n:i64 c:i64 -> i64
  t = static JNB
  if n u< 1400
    t[n] = c
  end
  ret n + 1
endfn

; a whole number, not negative, in a base from 2 to 36, at place n of JNB
fn jt_u n:i64 v:i64 base:i64 -> i64
  g = static JDG
  k = 0
  loop
    d = urem(v, base)
    v = udiv(v, base)
    if d > 9
      d += 39
    end
    g[k] = d + 48
    k += 1
    if v == 0
      break
    end
  end
  while k > 0
    k -= 1
    n = jt_c(n, g[k])
  end
  ret n
endfn

fn jt_word n:i64 w:i64 -> i64
  while w != 0
    n = jt_c(n, w & 255)
    w = w >> 8
  end
  ret n
endfn

fn jt_exp n:i64 e:i64 -> i64
  n = jt_c(n, 101)
  if e < 0
    n = jt_c(n, 45)
    e = 0 - e
  else
    n = jt_c(n, 43)
  end
  ret jt_u(n, e, 10)
endfn

; a number as text in JNB; returns its length
fn jn_text v:i64 -> i64
  j = 0
  if (v >> 48) == JT_INT
    i = jival(v)
    n = 0
    if i < 0
      n = jt_c(0, 45)
      i = 0 - i
    end
    ret jt_u(n, i, 10)
  end
  if jf_isnan(v) != 0
    ret jt_word(0, 0x4e614e)
  end
  if v == JV_NZERO
    ret jt_c(0, 48)
  end
  n = 0
  if v < 0
    n = jt_c(0, 45)
    v = v ^ JV_NZERO
  end
  if v == JV_INF
    ret jt_c(jt_word(n, 0x7974696e69666e49 & 0xffffffffffffff), 121)
  end
  g = static JDG
  x = static JDX
  c = 0
  e = jf_exp(v)
  if e >= 1023 - 20
    if e < 1075
      ; most numbers have few decimals: the first power of ten that makes this one whole, checked by going back
      p = 1
      for k 1 10
        p = p * 10
        m = jf_mul(v, jn_d(jint(p)))
        q = jn_whole(jf_val(m), 3)
        if (q >> 48) == JT_INT
          if jf_div(jn_d(q), jn_d(jint(p))) == v
            q = jival(q)
            c = jt_u(1000, q, 10) - 1000
            t = static JNB
            for j 0 c
              g[j] = t[1000 + j] - 48
            end
            x.u64[0] = c - k
            break
          end
        end
      end
    end
  end
  if c == 0
    c = jd_digits(v, 0, 0)
  end
  while c > 1
    if g[c - 1] != 0
      break
    end
    c -= 1
  end
  e = x.u64[0]
  oc_ = 0
  if e > 21
    oc_ = 1
  end
  if oc_ == 0
    if e < -5
      oc_ = 1
    end
  end
  if oc_ != 0
    n = jt_c(n, g[0] + 48)
    if c > 1
      n = jt_c(n, 46)
      for j 1 c
        n = jt_c(n, g[j] + 48)
      end
    end
    e1 = e - 1
    ret jt_exp(n, e1)
  end
  if e <= 0
    n = jt_c(jt_c(n, 48), 46)
    z = 0 - e
    for j 0 z
      n = jt_c(n, 48)
    end
    for j 0 c
      n = jt_c(n, g[j] + 48)
    end
    ret n
  end
  z = jmax(c, e)
  for j 0 z
    if j == e
      n = jt_c(n, 46)
    end
    if j < c
      n = jt_c(n, g[j] + 48)
    else
      n = jt_c(n, 48)
    end
  end
  ret n
endfn

; toFixed (how 2), toExponential (3, d -1: as many as needed) and toPrecision (1) of a finite number
fn jn_fixed v:i64 how:i64 d:i64 -> i64
  i = 0
  g = static JDG
  x = static JDX
  v = jn_d(v)
  n = 0
  if v < 0
    if v != JV_NZERO
      n = jt_c(0, 45)
      v = v ^ JV_NZERO
    end
  end
  if v == JV_NZERO
    v = 0
  end
  c = 0
  e = 1
  if v != 0
    if how == 2
      c = jd_digits(v, 2, d)
    else
      if how == 1
        c = jd_digits(v, 1, d)
      else
        if d < 0
          c = jd_digits(v, 0, 0)
        else
          c = jd_digits(v, 1, d + 1)
        end
      end
    end
    e = x.u64[0]
  end
  if how == 2
    if c == 0
      e = 1 - d
    end
    if c == 0
      if v != 0
        if n != 0
          if e > 0
            n = n
          end
        end
      end
    end
    z = 0
    if e <= 0
      n = jt_c(n, 48)
    else
      while z < e
        if z < c
          n = jt_c(n, g[z] + 48)
        else
          n = jt_c(n, 48)
        end
        z += 1
      end
    end
    if d == 0
      ret n
    end
    n = jt_c(n, 46)
    for i 0 d
      k = e + i
      oc_ = 0
      if k >= 0
        if k < c
          oc_ = 1
        end
      end
      if oc_ != 0
        n = jt_c(n, g[k] + 48)
      else
        n = jt_c(n, 48)
      end
    end
    ret n
  end
  if how == 1
    if e > -6
      if e <= d
        if e <= 0
          n = jt_c(jt_c(n, 48), 46)
          z = 0 - e
          for i 0 z
            n = jt_c(n, 48)
          end
        end
        for i 0 d
          if i == e
            if i > 0
              n = jt_c(n, 46)
            end
          end
          if i < c
            n = jt_c(n, g[i] + 48)
          else
            n = jt_c(n, 48)
          end
        end
        ret n
      end
    end
  end
  z = d
  if how == 3
    z = d + 1
  end
  if d < 0
    z = jmax(c, 1)
  end
  if c == 0
    n = jt_c(n, 48)
  else
    n = jt_c(n, g[0] + 48)
  end
  if z > 1
    n = jt_c(n, 46)
  end
  for i 1 z
    if i < c
      n = jt_c(n, g[i] + 48)
    else
      n = jt_c(n, 48)
    end
  end
  e1 = e - 1
  ret jt_exp(n, e1)
endfn

; in another base, with up to 52 places behind the point
fn jn_base v:i64 base:i64 -> i64
  i = 0
  n = 0
  if (v >> 48) == JT_INT
    i = jival(v)
    if i < 0
      n = jt_c(0, 45)
      i = 0 - i
    end
    ret jt_u(n, i, base)
  end
  oc_ = 0
  if jf_isnan(v) != 0
    oc_ = 1
  end
  if oc_ == 0
    if jf_exp(v) == 2047
      oc_ = 1
    end
  end
  if oc_ == 0
    if v == JV_NZERO
      oc_ = 1
    end
  end
  if oc_ == 0
    if base == 10
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jn_text(v)
  end
  if v < 0
    n = jt_c(0, 45)
    v = v ^ JV_NZERO
  end
  w = jn_whole(v, 0)
  f = jn_sub(v, w)
  if jf_exp(jn_d(w)) > 1085
    ; larger than 63 bits: digit after digit from the end
    k = 1300
    t = static JNB
    b = jint(base)
    loop
      if k <= 300
        break
      end
      if jn_lt(w, jint(1)) != 0
        break
      end
      d = jn_int(jn_mod(w, b))
      w = jn_whole(jn_div(jn_sub(w, jint(d)), b), 0)
      if d > 9
        d += 39
      end
      k -= 1
      t[k] = d + 48
    end
    for i k 1300
      n = jt_c(n, t[i])
    end
  else
    n = jt_u(n, jn_int(w), base)
  end
  if jn_lt(JV_INT0, f) != 1
    ret n
  end
  n = jt_c(n, 46)
  first = n
  t = static JNB
  half = 0x3fe0000000000000
  one = jint(1)
  b = jint(base)
  ; as many places as tell the number from its neighbour
  gap = jf_val(jf_norm(0, jf_exp(v) - 1076, 1))
  for i 0 1100
    f = jn_mul(f, b)
    gap = jn_mul(gap, b)
    d = jn_int(f)
    f = jn_sub(f, jint(d))
    if d > 9
      d += 39
    end
    n = jt_c(n, d + 48)
    oc_ = 0
    if jn_lt(half, f) == 1
      oc_ = 1
    end
    if oc_ == 0
      if f == half
        if (d & 1) != 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      if jn_lt(one, jn_add(f, gap)) == 1
        ; round up: carry through the places
        loop
          n -= 1
          if n < first
            break
          end
          d = t[n] + 1
          if d == 58
            d = 97
          end
          if d - 48 < base
            if d < 97
              t[n] = d
              n += 1
              break
            end
          end
          if d >= 97
            if d - 87 < base
              t[n] = d
              n += 1
              break
            end
          end
        end
        break
      end
    end
    if jn_lt(f, gap) == 1
      break
    end
  end
  ret n
endfn

; ---------------------------------------------------------------- roots, powers, angles
; Inside, a part of one is a whole number of 1/2^62 or 1/2^64, which is finer than what a double keeps.
; 2^(n + f/2^64)
fn jm_two n:i64 f:i64 -> i64
  r = jmulh(f, 0xB17217F7D1CF79AC)
  a = 1 << 62
  k = 22
  while k > 0
    a = (1 << 62) + jmulh(r, a) / k
    k -= 1
  end
  ret jf_norm(0, n - 62, a)
endfn

; s, and the top 64 bits m (times 2^e) of a number: 2 to that power, after multiplying by l / 2^63
fn jm_twom s:i64 e:i64 m:i64 l:i64 -> i64
  n = 0
  f = 0
  h = jmulh(m, l)
  o = m * l
  ; the point is k bits up from the end of h:o
  k = 63 - e
  if k < 100
    if s != 0
      ret 0
    end
    ret JV_INF
  end
  if k >= 192
    n = 0
    f = 0
  else
    if k == 128
      n = 0
      f = h
    else
      if k > 128
        n = 0
        f = h >> (k - 128)
      else
        q = k - 64
        n = h >> q
        f = (h << (64 - q)) | (o >> q)
      end
    end
  end
  if s != 0
    n = 0 - n
    if f != 0
      n -= 1
      f = 0 - f
    end
  end
  if n > 1100
    ret JV_INF
  end
  if n < -1100
    ret 0
  end
  ret jm_two(n, f)
endfn

fn jm_exp d:i64 -> i64
  if jf_isnan(d) != 0
    ret d
  end
  if d == JV_INF
    ret d
  end
  if d == JV_NINF
    ret 0
  end
  if (d << 1) == 0
    ret 0x3ff0000000000000
  end
  if jf_exp(d) < 960
    ret jf_add(0x3ff0000000000000, d)
  end
  ret jm_twom(d >> 63, jf_e(d), jf_sig(d), 0xB8AA3B295C17F0BC)
endfn

; t in units of 1/2^62, |t| below 0.18: (atanh(t) / t) in the same units, from t squared
fn jm_ath q:i64 -> i64
  a = 0
  k = 27
  while k > 0
    a = (1 << 62) / k + (jmulh(q << 1, a) << 1)
    k -= 2
  end
  ret a
endfn

; the logarithm of a finite number above 0, times c (1 for the natural one)
fn jm_log d:i64 -> i64
  one = 0
  oc_ = 0
  if jf_isnan(d) != 0
    oc_ = 1
  end
  if oc_ == 0
    if d == JV_INF
      oc_ = 1
    end
  end
  if oc_ != 0
    ret d
  end
  if (d << 1) == 0
    ret JV_NINF
  end
  if d < 0
    ret JV_NAN
  end
  m = jf_sig(d)
  e = jf_e(d) + 63
  ; m / 2^63 in [1, 2): to [0.7, 1.4)
  if m u> 0xB504F333F9DE6484
    e += 1
    one = jf_pack(0, -64, m)
  else
    one = jf_pack(0, -63, m)
  end
  u = jf_div(jf_sub(one, 0x3ff0000000000000), jf_add(one, 0x3ff0000000000000))
  if (u << 1) == 0
    ret jf_mul(jn_d(jint(e)), 0x3FE62E42FEFA39EF)
  end
  ; u squared, exactly enough
  w = jf_mul(u, u)
  q = jm_fix(w)
  a = jf_norm(0, -62, jm_ath(q))
  r = jf_mul(jf_mul(u, a), 0x4000000000000000)
  if e == 0
    ret r
  end
  x = jn_d(jint(e))
  ; ln 2 in two parts, the first with zeros at its end so that its product is exact
  ret jf_add(jf_mul(x, 0x3FE62E42FEE00000), jf_add(jf_mul(x, 0x3DEA39EF35793C76), r))
endfn

; a double in [0, 2) in units of 1/2^62
fn jm_fix d:i64 -> i64
  if (d << 1) == 0
    ret 0
  end
  k = jf_e(d) + 62
  m = jf_sig(d)
  if k <= -64
    ret 0
  end
  if k < 0
    ret m >> (0 - k)
  end
  ret m
endfn

fn jm_pow a:i64 b:i64 -> i64
  f = 0
  mm = 0
  x = 0
  one = 0x3ff0000000000000
  if (b << 1) == 0
    ret one
  end
  oc_ = 0
  if jf_isnan(b) != 0
    oc_ = 1
  end
  if oc_ == 0
    if jf_isnan(a) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NAN
  end
  if (b & 0x7fffffffffffffff) == JV_INF
    x = jf_lt(a & 0x7fffffffffffffff, one)
    if (a & 0x7fffffffffffffff) == one
      ret JV_NAN
    end
    if x == (b >> 63)
      ret JV_INF
    end
    ret 0
  end
  v = jf_val(b)
  odd = 0
  if (v >> 48) == JT_INT
    odd = v & 1
  else
    if jf_exp(b) < 1075
      odd = jn_int(b) & 1
    end
  end
  whole = 0
  oc_ = 0
  if (v >> 48) == JT_INT
    oc_ = 1
  end
  if oc_ == 0
    if jn_whole(v, 2) == v
      oc_ = 1
    end
  end
  if oc_ != 0
    whole = 1
  end
  oc_ = 0
  if (a << 1) == 0
    oc_ = 1
  end
  if oc_ == 0
    if (a & 0x7fffffffffffffff) == JV_INF
      oc_ = 1
    end
  end
  if oc_ != 0
    big = 0
    if (a << 1) != 0
      big = 1
    end
    if b < 0
      big = 1 - big
    end
    r = 0
    if big != 0
      r = JV_INF
    end
    if odd != 0
      if a < 0
        r = r | JV_NZERO
      end
    end
    ret r
  end
  if a < 0
    if whole == 0
      ret JV_NAN
    end
  end
  s = 0
  if a < 0
    s = odd
    a = a ^ JV_NZERO
  end
  if whole != 0
    if (v >> 48) == JT_INT
      n = jabs(jival(v))
      if a == 0x4024000000000000
        if n <= 330
          ret jf_dec(1, jival(v)) | (s << 63)
        end
      end
      r = one
      p = a
      ; small powers of whole numbers come out exactly
      if n <= 64
        if (jf_val(a) >> 48) == JT_INT
          while n != 0
            if n & 1 != 0
              r = jf_mul(r, p)
            end
            n = n >> 1
            if n != 0
              p = jf_mul(p, p)
            end
          end
          if jf_exp(r) < 1076
            if b < 0
              r = jf_div(one, r)
            end
            ret r | (s << 63)
          end
        end
      end
      if v == jint(2)
        ret jf_mul(a, a)
      end
    end
  end
  ; the logarithm to base 2 with 64 good bits: whole part and the rest apart
  m = jf_sig(a)
  e = jf_e(a) + 63
  if m u> 0xB504F333F9DE6484
    e += 1
    f = m >> 2
  else
    f = m >> 1
  end
  ; f in units of 1/2^62; t = (f - 1) / (f + 1), 64 bits by long division
  num = f - (1 << 62)
  neg = 0
  if num < 0
    neg = 1
    num = 0 - num
  end
  den = (f + (1 << 62)) >> 1
  num = num >> 1
  t = 0
  for i 0 62
    num = num << 1
    t = t << 1
    if num u>= den
      num -= den
      t = t | 1
    end
  end
  w = jmulh(t << 1, t << 1)
  lg = jmulh(t << 1, jm_ath(w)) << 1
  ; 2 * lg / ln 2
  lg = jmulh(lg, 0xB8AA3B295C17F0BC)
  ; lg is now in units of 1/2^60 of what is wanted (2 * 2^63 / 2^64 = 1)
  lg = lg << 2
  if neg != 0
    lg = 0 - lg
  end
  ; e + lg / 2^62 as sign, significand, exponent
  sg = 0
  if e == 0
    if lg == 0
      ret one | (s << 63)
    end
    if lg < 0
      sg = 1
      lg = 0 - lg
    end
    k = jclz(lg)
    mm = lg << k
    x = -62 - k
  else
    if e < 0
      sg = 1
      e = 0 - e
      lg = 0 - lg
    end
    k = jclz(e) - 1
    ; e has 64 - k - 1 bits: 62 - ... room below the point
    sh = jmin(k, 62)
    mm = (e << sh) + sar(lg, 62 - sh)
    x = 0 - sh
    k = jclz(mm)
    mm = mm << k
    x -= k
  end
  sb = b >> 63
  h = jmulh(mm, jf_sig(b))
  k = jclz(h)
  r = jm_twom(sg ^ sb, x + jf_e(b) + 64 - k, h << k, 0x8000000000000000)
  ret r | (s << 63)
endfn

; the angle d (finite) as quarter turns: JDX word 1 how many (its last two bits), word 2 what is left, a double from -pi/4 to pi/4
fn jm_turn d:i64
  p = 0
  e = 0
  x = static JDX
  if jf_exp(d) < 1022
    x.u64[1] = 0
    x.u64[2] = d
    ret
  end
  m = jf_sig(d)
  k = jf_e(d)
  if k > -1
    x.u64[1] = 0
    x.u64[2] = 0
    ret
  end
  ; m times 2 / pi (128 bits behind the point): a:b:c with the point k + 192 bits up from the end
  h0 = 0xA2F9836E4E441529
  l0 = 0xFC2757D1F534DDC0
  c = m * l0
  t = jmulh(m, l0)
  b = m * h0
  a = jmulh(m, h0)
  b = b + t
  if b u< t
    a += 1
  end
  ; the point lies n bits up in a: what is above it are whole quarter turns, the rest goes to the top of a:b
  n = 0 - k
  if n == 64
    p = 0
  else
    p = a >> n
    a = (a << (64 - n)) | (b >> n)
    b = (b << (64 - n)) | (c >> n)
  end
  neg = 0
  if a >> 63 != 0
    p += 1
    neg = 1
    a = ~a
    b = 0 - b
    if b == 0
      a += 1
    end
  end
  k = jclz(a)
  if k == 64
    a = b
    b = 0
    e = -128
  else
    e = -64
  end
  k = jclz(a)
  if k > 0
    if k < 64
      a = (a << k) | (b >> (64 - k))
      e -= k
    end
  end
  r = jf_mul(jf_pack(0, e, a), 0x3FF921FB54442D18)
  if a == 0
    r = 0
  end
  if d < 0
    p = 0 - p
    neg = 1 - neg
  end
  x.u64[1] = p & 3
  x.u64[2] = r | (neg << 63)
endfn

; k 0 sine, 1 cosine
fn jm_sin d:i64 k:i64 -> i64
  if jf_exp(d) == 2047
    ret JV_NAN
  end
  jm_turn(d)
  x = static JDX
  p = (x.u64[1] + k) & 3
  r = x.u64[2]
  s = jm_fix(jf_mul(r, r))
  one = 1 << 62
  a = one
  i = 10
  if p & 1 != 0
    while i > 0
      a = one - (jmulh(s << 1, a) << 1) / ((2 * i - 1) * 2 * i)
      i -= 1
    end
    a = jf_norm(0, -62, a)
  else
    while i > 0
      a = one - (jmulh(s << 1, a) << 1) / (2 * i * (2 * i + 1))
      i -= 1
    end
    a = jf_mul(r, jf_norm(0, -62, a))
  end
  if p & 2 != 0
    a = jf_neg(a)
  end
  ret a
endfn

fn jm_atan d:i64 -> i64
  if jf_isnan(d) != 0
    ret d
  end
  s = d & JV_NZERO
  d = d ^ s
  one = 0x3ff0000000000000
  if d == JV_INF
    ret s | 0x3FF921FB54442D18
  end
  if jf_exp(d) < 990
    ret s | d
  end
  inv = 0
  if jf_lt(one, d) == 1
    inv = 1
    d = jf_div(one, d)
  end
  ; above the tangent of an eighth: what is missing to a quarter of pi
  base = 0
  if jf_lt(0x3fda827999fcef32, d) == 1
    base = 0x3FE921FB54442D18
    d = jf_div(jf_sub(d, one), jf_add(d, one))
  end
  if d == 0
    ret s | base
  end
  for i 0 1
    d = jf_div(d, jf_add(one, jf_sqrt(jf_add(one, jf_mul(d, d)))))
  end
  q = jm_fix(jf_mul(d, d))
  a = 0
  k = 35
  while k > 0
    a = (1 << 62) / k - (jmulh(q << 1, a) << 1)
    k -= 2
  end
  r = jf_mul(jf_mul(d, jf_norm(0, -62, a)), 0x4000000000000000)
  if base != 0
    r = jf_add(base, r)
  end
  if inv != 0
    r = jf_sub(0x3FF921FB54442D18, r)
  end
  ret r | s
endfn

fn jm_atan2 y:i64 x:i64 -> i64
  oc_ = 0
  if jf_isnan(x) != 0
    oc_ = 1
  end
  if oc_ == 0
    if jf_isnan(y) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NAN
  end
  s = y & JV_NZERO
  y = y ^ s
  pi = 0x400921FB54442D18
  if y == 0
    if x < 0
      ret s | pi
    end
    ret s
  end
  if (x << 1) == 0
    ret s | 0x3FF921FB54442D18
  end
  if y == JV_INF
    if x == JV_INF
      ret s | 0x3FE921FB54442D18
    end
    if x == JV_NINF
      ret s | 0x4002D97C7F3321D2
    end
    ret s | 0x3FF921FB54442D18
  end
  r = jm_atan(jf_div(y, x & 0x7fffffffffffffff))
  if x < 0
    r = jf_sub(pi, r)
  end
  ret s | r
endfn

fn jmin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn

fn jmax a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn

fn jabs a:i64 -> i64
  if a < 0
    ret 0 - a
  end
  ret a
endfn
