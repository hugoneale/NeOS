; apps/jsbig.p: the whole numbers of JavaScript that have no largest one (1n, BigInt). A piece of the heap holds one: word 1 how many places it
; has, with bit 32 set when it is below zero, and from word 2 on its places of 32 bits, the lowest first, the last one never 0. Zero has none.
; None of this asks the script anything, so the collector never runs in the middle of it.
; more places than this are refused: 524288 bits
const JQ_MOST 16384

fn jq_new n:i64 -> i64
  h = static JH
  oc_ = 0
  if n > JQ_MOST
    oc_ = 1
  end
  if oc_ == 0
    if jh_room(n + 10) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  p = jh_new(n + 3, JK_RAW)
  h.u64[p + 1] = n
  for i 0 n
    h.u64[p + 2 + i] = 0
  end
  ret p
endfn

fn jq_big -> i64
  ret js_fail(JR_RANGEERR, JA_msg_bigbig, JV_HOLE, 0)
endfn

fn jq_n p:i64 -> i64
  ret jh(p + 1) & 0xffffffff
endfn

fn jq_neg p:i64 -> i64
  ret (jh(p + 1) >> 32) & 1
endfn

; the value of a piece whose first n places may end in noughts
fn jq_val p:i64 n:i64 neg:i64 -> i64
  h = static JH
  while n > 0
    if h.u64[p + 1 + n] != 0
      break
    end
    n -= 1
  end
  if n == 0
    neg = 0
  end
  h.u64[p + 1] = n | (neg << 32)
  ret JV_BIG0 | p
endfn

; m * 2^s
fn jq_of m:i64 s:i64 neg:i64 -> i64
  h = static JH
  w = s >> 5
  s = s & 31
  p = jq_new(w + 3)
  if p == 0
    ret jq_big()
  end
  h.u64[p + 2 + w] = (m << s) & 0xffffffff
  m = m >> (32 - s)
  h.u64[p + 3 + w] = m & 0xffffffff
  h.u64[p + 4 + w] = m >> 32
  ret jq_val(p, w + 3, neg)
endfn

; a whole number as a double or as 48 bits
fn jq_from v:i64 -> i64
  if (v >> 48) == JT_INT
    v = jival(v)
    if v < 0
      ret jq_of(0 - v, 0, 1)
    end
    ret jq_of(v, 0, 0)
  end
  e = jf_e(v)
  m = jf_sig(v)
  if e < 0
    m = m >> (0 - e)
    e = 0
  end
  ret jq_of(m, e, v >> 63)
endfn

; the nearest number; k 1: towards the double that is asked for by Number()
fn jq_num v:i64 -> i64
  h = static JH
  p = jp(v)
  n = jq_n(p)
  if n == 0
    ret JV_INT0
  end
  a = h.u64[p + 1 + n]
  b = 0
  c = 0
  if n > 1
    b = h.u64[p + n]
  end
  if n > 2
    c = h.u64[p + n - 1]
  end
  k = jclz(a << 32)
  m = (a << 32) | b
  if k != 0
    m = (m << k) | (c >> (32 - k))
  end
  r = (c << (32 + k)) & 0xffffffffffffffff
  if k == 0
    r = c
  end
  i = n - 3
  while i > 0
    i -= 1
    r = r | h.u64[p + 2 + i]
  end
  if r != 0
    m = m | 1
  end
  ret jf_val(jf_pack(jq_neg(p), n * 32 - 64 - k, m))
endfn

; ---------------------------------------------------------------- without the signs
fn jq_mcmp p:i64 q:i64 -> i64
  h = static JH
  n = jq_n(p)
  m = jq_n(q)
  if n < m
    ret -1
  end
  if n > m
    ret 1
  end
  while n > 0
    n -= 1
    a = h.u64[p + 2 + n]
    b = h.u64[q + 2 + n]
    if a < b
      ret -1
    end
    if a > b
      ret 1
    end
  end
  ret 0
endfn

fn jq_madd p:i64 q:i64 neg:i64 -> i64
  h = static JH
  n = jq_n(p)
  m = jq_n(q)
  if n < m
    x = p
    p = q
    q = x
    x = n
    n = m
    m = x
  end
  r = jq_new(n + 1)
  if r == 0
    ret jq_big()
  end
  c = 0
  for i 0 n
    c += h.u64[p + 2 + i]
    if i < m
      c += h.u64[q + 2 + i]
    end
    h.u64[r + 2 + i] = c & 0xffffffff
    c = c >> 32
  end
  h.u64[r + 2 + n] = c
  ret jq_val(r, n + 1, neg)
endfn

; p has to be the larger one
fn jq_msub p:i64 q:i64 neg:i64 -> i64
  h = static JH
  n = jq_n(p)
  m = jq_n(q)
  r = jq_new(n)
  if r == 0
    ret jq_big()
  end
  c = 0
  for i 0 n
    c += h.u64[p + 2 + i]
    if i < m
      c -= h.u64[q + 2 + i]
    end
    h.u64[r + 2 + i] = c & 0xffffffff
    c = sar(c, 32)
  end
  ret jq_val(r, n, neg)
endfn

fn jq_add a:i64 b:i64 sub:i64 -> i64
  p = jp(a)
  q = jp(b)
  s = jq_neg(p)
  t = jq_neg(q) ^ sub
  if s == t
    ret jq_madd(p, q, s)
  end
  c = jq_mcmp(p, q)
  if c == 0
    ret jq_of(0, 0, 0)
  end
  if c > 0
    ret jq_msub(p, q, s)
  end
  ret jq_msub(q, p, t)
endfn

fn jq_mul a:i64 b:i64 -> i64
  h = static JH
  p = jp(a)
  q = jp(b)
  n = jq_n(p)
  m = jq_n(q)
  r = jq_new(n + m + 1)
  if r == 0
    ret jq_big()
  end
  for i 0 n
    x = h.u64[p + 2 + i]
    c = 0
    o = r + 2 + i
    if x != 0
      for j 0 m
        c += x * h.u64[q + 2 + j] + h.u64[o + j]
        h.u64[o + j] = c & 0xffffffff
        c = c >> 32
      end
      h.u64[o + m] = c
    end
  end
  ret jq_val(r, n + m, jq_neg(p) ^ jq_neg(q))
endfn

; the first n places of p divided by d, below 2^32, in place; the rest
fn jq_small p:i64 n:i64 d:i64 -> i64
  h = static JH
  c = 0
  while n > 0
    n -= 1
    c = (c << 32) | h.u64[p + 2 + n]
    h.u64[p + 2 + n] = udiv(c, d)
    c = urem(c, d)
  end
  ret c
endfn

fn jq_copy p:i64 more:i64 -> i64
  h = static JH
  n = jq_n(p)
  r = jq_new(n + more)
  if r == 0
    ret 0
  end
  for i 0 n
    h.u64[r + 2 + i] = h.u64[p + 2 + i]
  end
  ret r
endfn

; a / b (rest 0) or what is left (rest 1), towards zero: long division, a place at a time
fn jq_div a:i64 b:i64 rest:i64 -> i64
  i = 0
  h = static JH
  p = jp(a)
  q = jp(b)
  n = jq_n(p)
  m = jq_n(q)
  if m == 0
    ret js_fail(JR_RANGEERR, JA_msg_bigzero, JV_HOLE, 0)
  end
  neg = jq_neg(p)
  if jq_mcmp(p, q) < 0
    if rest != 0
      ret a
    end
    ret jq_of(0, 0, 0)
  end
  u = jq_copy(p, 1)
  if u == 0
    ret jq_big()
  end
  if m == 1
    c = jq_small(u, n, h.u64[q + 2])
    if rest != 0
      ret jq_of(c, 0, neg)
    end
    ret jq_val(u, n, neg ^ jq_neg(q))
  end
  v = jq_copy(q, 0)
  r = jq_new(n - m + 1)
  oc_ = 0
  if v == 0
    oc_ = 1
  end
  if oc_ == 0
    if r == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jq_big()
  end
  ; both moved up until the highest bit of b is set
  k = jclz(h.u64[q + 1 + m] << 32)
  jq_up(u, n + 1, k)
  jq_up(v, m, k)
  y = h.u64[v + 1 + m]
  z = h.u64[v + m]
  j = n - m
  while j >= 0
    o = u + 2 + j
    t = (h.u64[o + m] << 32) | h.u64[o + m - 1]
    d = udiv(t, y)
    e = urem(t, y)
    loop
      oc_ = 0
      if d > 0xffffffff
        oc_ = 1
      end
      if oc_ == 0
        if d * z u> ((e << 32) | h.u64[o + m - 2])
          oc_ = 1
        end
      end
      if oc_ == 0
        break
      end
      d -= 1
      e += y
      if e > 0xffffffff
        break
      end
    end
    c = 0
    w = 0
    for i 0 m
      w += d * h.u64[v + 2 + i]
      c += h.u64[o + i] - (w & 0xffffffff)
      h.u64[o + i] = c & 0xffffffff
      c = sar(c, 32)
      w = w >> 32
    end
    c += h.u64[o + m] - w
    h.u64[o + m] = c & 0xffffffff
    if c < 0
      ; one too many: b is given back once
      d -= 1
      c = 0
      for i 0 m
        c += h.u64[o + i] + h.u64[v + 2 + i]
        h.u64[o + i] = c & 0xffffffff
        c = c >> 32
      end
      h.u64[o + m] = (h.u64[o + m] + c) & 0xffffffff
    end
    h.u64[r + 2 + j] = d
    j -= 1
  end
  if rest == 0
    ret jq_val(r, n - m + 1, neg ^ jq_neg(q))
  end
  for i 0 m
    h.u64[u + 2 + i] = ((h.u64[u + 2 + i] | (h.u64[u + 3 + i] << 32)) >> k) & 0xffffffff
  end
  ret jq_val(u, m, neg)
endfn

; n places times 2^k, k below 32
fn jq_up p:i64 n:i64 k:i64
  h = static JH
  c = 0
  for i 0 n
    c = c | (h.u64[p + 2 + i] << k)
    h.u64[p + 2 + i] = c & 0xffffffff
    c = c >> 32
  end
endfn

; a << k, or a >> -k with the rest thrown away downwards
fn jq_shift a:i64 k:i64 -> i64
  i = 0
  h = static JH
  p = jp(a)
  n = jq_n(p)
  neg = jq_neg(p)
  oc_ = 0
  if n == 0
    oc_ = 1
  end
  if oc_ == 0
    if k == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret a
  end
  if k > 0
    if k > JQ_MOST * 32
      ret jq_big()
    end
    w = k >> 5
    r = jq_new(n + w + 1)
    if r == 0
      ret jq_big()
    end
    for i 0 n
      h.u64[r + 2 + w + i] = h.u64[p + 2 + i]
    end
    jq_up(r + w, n + 1, k & 31)
    ret jq_val(r, n + w + 1, neg)
  end
  k = 0 - k
  w = k >> 5
  k = k & 31
  if w >= n
    ret jq_of(neg, 0, neg)
  end
  r = jq_new(n - w + 1)
  if r == 0
    ret jq_big()
  end
  c = 0
  for i 0 w
    c = c | h.u64[p + 2 + i]
  end
  c = c | (h.u64[p + 2 + w] & ((1 << k) - 1))
  for i w n
    x = h.u64[p + 2 + i]
    if i + 1 < n
      x = x | (h.u64[p + 3 + i] << 32)
    end
    h.u64[r + 2 + i - w] = (x >> k) & 0xffffffff
  end
  if neg != 0
    if c != 0
      i = 0
      loop
        x = h.u64[r + 2 + i] + 1
        h.u64[r + 2 + i] = x & 0xffffffff
        if x <= 0xffffffff
          break
        end
        i += 1
      end
    end
  end
  ret jq_val(r, n - w + 1, neg)
endfn

; n places of a the way a machine keeps them: below zero all bits turned round and one added
fn jq_two p:i64 n:i64 -> i64
  h = static JH
  r = jq_new(n)
  if r == 0
    ret 0
  end
  m = jmin(jq_n(p), n)
  for i 0 m
    h.u64[r + 2 + i] = h.u64[p + 2 + i]
  end
  if jq_neg(p) != 0
    jq_turn(r, n)
  end
  ret r
endfn

fn jq_turn r:i64 n:i64
  h = static JH
  c = 1
  for i 0 n
    c += h.u64[r + 2 + i] ^ 0xffffffff
    h.u64[r + 2 + i] = c & 0xffffffff
    c = c >> 32
  end
endfn

; op 0 and, 1 or, 2 exclusive or
fn jq_bits a:i64 b:i64 op:i64 -> i64
  h = static JH
  n = jmax(jq_n(jp(a)), jq_n(jp(b))) + 1
  p = jq_two(jp(a), n)
  q = jq_two(jp(b), n)
  oc_ = 0
  if p == 0
    oc_ = 1
  end
  if oc_ == 0
    if q == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jq_big()
  end
  for i 0 n
    x = h.u64[p + 2 + i]
    y = h.u64[q + 2 + i]
    if op == 0
      x = x & y
    else
      if op == 1
        x = x | y
      else
        x = x ^ y
      end
    end
    h.u64[p + 2 + i] = x
  end
  s = h.u64[p + 1 + n] >> 31
  if s != 0
    jq_turn(p, n)
  end
  ret jq_val(p, n, s)
endfn

; the lowest b bits; sign 1: the highest of them says whether it is below zero
fn jq_cut a:i64 b:i64 sign:i64 -> i64
  h = static JH
  if b == 0
    ret jq_of(0, 0, 0)
  end
  m = jq_n(jp(a))
  n = (b + 31) >> 5
  if n > m + 1
    ; all of it stays as it is, unless it has to lose its sign
    oc_ = 0
    if sign != 0
      oc_ = 1
    end
    if oc_ == 0
      if jq_neg(jp(a)) == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret a
    end
  end
  p = jq_two(jp(a), n)
  if p == 0
    ret jq_big()
  end
  k = b & 31
  if k != 0
    h.u64[p + 1 + n] = h.u64[p + 1 + n] & ((1 << k) - 1)
  end
  s = 0
  if sign != 0
    s = (h.u64[p + 1 + n] >> ((b - 1) & 31)) & 1
    if s != 0
      if k != 0
        h.u64[p + 1 + n] = h.u64[p + 1 + n] | (0xffffffff ^ ((1 << k) - 1))
      end
      jq_turn(p, n)
    end
  end
  ret jq_val(p, n, s)
endfn

; the lowest 64 bits
fn jq_u64 v:i64 -> i64
  h = static JH
  p = jp(v)
  n = jq_n(p)
  x = 0
  if n > 0
    x = h.u64[p + 2]
  end
  if n > 1
    x = x | (h.u64[p + 3] << 32)
  end
  if jq_neg(p) != 0
    x = 0 - x
  end
  ret x
endfn

fn jq_pow a:i64 b:i64 -> i64
  p = jp(b)
  if jq_neg(p) != 0
    ret js_fail(JR_RANGEERR, JA_msg_bigexp, JV_HOLE, 0)
  end
  e = jq_u64(b)
  r = jq_of(1, 0, 0)
  if e == 0
    if jq_n(p) == 0
      ret r
    end
  end
  q = jp(a)
  n = jq_n(q)
  if n == 0
    ret a
  end
  if n == 1
    if jh(q + 2) == 1
      if e & 1 != 0
        ret a
      end
      ret r
    end
  end
  oc_ = 0
  if jq_n(p) > 1
    oc_ = 1
  end
  if oc_ == 0
    if e > JQ_MOST * 32
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jq_big()
  end
  loop
    if e & 1 != 0
      r = jq_mul(r, a)
    end
    e = e >> 1
    oc_ = 0
    if e == 0
      oc_ = 1
    end
    if oc_ == 0
      if r == JV_EXC
        oc_ = 1
      end
    end
    if oc_ != 0
      ret r
    end
    a = jq_mul(a, a)
    if a == JV_EXC
      ret a
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- as text
fn jq_text v:i64 base:i64 -> i64
  i = 0
  h = static JH
  p = jp(v)
  n = jq_n(p)
  if n == 0
    ret ja(JA_zero)
  end
  ; as many digits at once as fit 32 bits
  k = 1
  d = base
  while d * base <= 0xffffffff
    d = d * base
    k += 1
  end
  u = jq_copy(p, 0)
  bits = 63 - jclz(base)
  m = n * 32 / bits + 2
  oc_ = 0
  if u == 0
    oc_ = 1
  end
  if oc_ == 0
    if jh_room(m) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jq_big()
  end
  s = jh_new(m / 8 + 4, JK_RAW)
  at = (s + 2) * 8
  w = 0
  while n > 0
    c = jq_small(u, n, d)
    if h.u64[u + 1 + n] == 0
      n -= 1
    end
    for i 0 k
      oc_ = 0
      if n > 0
        oc_ = 1
      end
      if oc_ == 0
        if c > 0
          oc_ = 1
        end
      end
      if oc_ != 0
        x = urem(c, base)
        c = udiv(c, base)
        if x > 9
          x += 39
        end
        h[at + w] = x + 48
        w += 1
      end
    end
  end
  s = jq_neg(p)
  r = jstr8(w + s)
  if s != 0
    js_put(r, 0, 45)
  end
  for i 0 w
    js_put(r, s + i, h[at + w - 1 - i])
  end
  ret jsv(r)
endfn

; the digits from i to n of a string's piece p (0: of the script that is being read, where _ may stand between them). JV_HOLE when one is none
fn jq_read p:i64 i:i64 n:i64 base:i64 -> i64
  c = 0
  h = static JH
  t = static JSB
  r = jq_new((n - i) / 6 + 2)
  if r == 0
    ret jq_big()
  end
  m = 0
  while i < n
    if p != 0
      c = js_ch(p, i)
    else
      c = t[i]
    end
    i += 1
    if c == 95
      if p == 0
        cont
      end
    end
    c = jc_hex(c)
    oc_ = 0
    if c < 0
      oc_ = 1
    end
    if oc_ == 0
      if c >= base
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JV_HOLE
    end
    for j 0 m
      c += h.u64[r + 2 + j] * base
      h.u64[r + 2 + j] = c & 0xffffffff
      c = c >> 32
    end
    if c != 0
      h.u64[r + 2 + m] = c
      m += 1
    end
  end
  ret jq_val(r, m, 0)
endfn

; text as a whole number, or JV_HOLE
fn jq_str v:i64 -> i64
  p = js_flat(v)
  n = js_len(v)
  a = 0
  while a < n
    if jc_white(js_ch(p, a)) == 0
      break
    end
    a += 1
  end
  while n > a
    if jc_white(js_ch(p, n - 1)) == 0
      break
    end
    n -= 1
  end
  if a == n
    ret jq_of(0, 0, 0)
  end
  c = js_ch(p, a)
  if c == 48
    if n - a > 2
      b = js_ch(p, a + 1) | 32
      if b == 120
        ret jq_read(p, a + 2, n, 16)
      end
      if b == 111
        ret jq_read(p, a + 2, n, 8)
      end
      if b == 98
        ret jq_read(p, a + 2, n, 2)
      end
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
    a += 1
    if a == n
      ret JV_HOLE
    end
  end
  v = jq_read(p, a, n, 10)
  if c == 45
    if v != JV_HOLE
      if v != JV_EXC
        ret jq_minus(v)
      end
    end
  end
  ret v
endfn

fn jq_minus v:i64 -> i64
  p = jp(v)
  if jq_n(p) == 0
    ret v
  end
  q = jq_copy(p, 0)
  if q == 0
    ret jq_big()
  end
  ret jq_val(q, jq_n(p), 1 - jq_neg(p))
endfn

; ---------------------------------------------------------------- beside the other values
fn jq_is v:i64 -> i64
  if (v >> 48) == JT_BIG
    ret 1
  end
  ret 0
endfn

fn jq_cmp a:i64 b:i64 -> i64
  s = jq_neg(jp(a))
  t = jq_neg(jp(b))
  if s != t
    ret t - s
  end
  c = jq_mcmp(jp(a), jp(b))
  if s != 0
    ret 0 - c
  end
  ret c
endfn

; -1, 0, 1 like jq_cmp when b is a plain number; 2 when it is none
fn jq_vs a:i64 b:i64 -> i64
  if b == JV_NAN
    ret 2
  end
  if b == JV_INF
    ret -1
  end
  if b == JV_NINF
    ret 1
  end
  w = jn_whole(b, 0)
  c = jq_cmp(a, jq_from(w))
  if c == 0
    if jn_eq(w, b) == 0
      ret -1
    end
  end
  ret c
endfn

; a against b, one of them a BigInt, the other one no object: as jq_vs
fn jq_any a:i64 b:i64 -> i64
  if jq_is(a) == 0
    c = jq_any(b, a)
    if c == 2
      ret c
    end
    ret 0 - c
  end
  if jq_is(b) != 0
    ret jq_cmp(a, b)
  end
  if (b >> 48) == JT_STR
    b = jq_str(b)
    oc_ = 0
    if b == JV_HOLE
      oc_ = 1
    end
    if oc_ == 0
      if b == JV_EXC
        oc_ = 1
      end
    end
    if oc_ != 0
      ret 2
    end
    ret jq_cmp(a, b)
  end
  if (b >> 48) == JT_SYM
    ret 2
  end
  ret jq_vs(a, js_num(b))
endfn

; a value for an operator: a BigInt as it is, the rest as a number
fn js_numeric v:i64 -> i64
  v = js_prim(v, 1)
  oc_ = 0
  if (v >> 48) == JT_BIG
    oc_ = 1
  end
  if oc_ == 0
    if v == JV_EXC
      oc_ = 1
    end
  end
  if oc_ != 0
    ret v
  end
  ret js_num(v)
endfn

; both are BigInt, or it is an error
fn jq_op op:i64 a:i64 b:i64 -> i64
  if (jq_is(a) & jq_is(b)) == 0
    ret js_type(JA_msg_bigmix, JV_HOLE, 0)
  end
  if op < JB_EXP
    if op < JB_MUL
      if op == JB_ADD
        ret jq_add(a, b, 0)
      else
        if op == JB_SUB
          ret jq_add(a, b, 1)
        end
      end
    else
      if op < JB_DIV
        if op == JB_MUL
          ret jq_mul(a, b)
        end
      else
        if op == JB_DIV
          ret jq_div(a, b, 0)
        else
          if op == JB_MOD
            ret jq_div(a, b, 1)
          end
        end
      end
    end
  else
    if op < JB_XOR
      if op < JB_AND
        if op == JB_EXP
          ret jq_pow(a, b)
        end
      else
        if op == JB_AND
          ret jq_bits(a, b, 0)
        else
          if op == JB_OR
            ret jq_bits(a, b, 1)
          end
        end
      end
    else
      if op < JB_SHL
        if op == JB_XOR
          ret jq_bits(a, b, 2)
        end
      else
        if op == JB_SHL
          k = jq_u64(b)
          if jq_n(jp(b)) > 1
            k = 0x7fffffff
            if jq_neg(jp(b)) != 0
              k = 0 - k
            end
          end
          if op == JB_SHR
            k = 0 - k
          end
          ret jq_shift(a, k)
        else
          if op == JB_SHR
            k = jq_u64(b)
            if jq_n(jp(b)) > 1
              k = 0x7fffffff
              if jq_neg(jp(b)) != 0
                k = 0 - k
              end
            end
            if op == JB_SHR
              k = 0 - k
            end
            ret jq_shift(a, k)
          end
        end
      end
    end
  end
  ret js_type(JA_msg_bigushr, JV_HOLE, 0)
endfn

; what BigInt(v) makes of a value; strict 1: a plain number is refused
fn js_tobig v:i64 strict:i64 -> i64
  v = js_prim(v, 1)
  t = v >> 48
  oc_ = 0
  if v == JV_EXC
    oc_ = 1
  end
  if oc_ == 0
    if t == JT_BIG
      oc_ = 1
    end
  end
  if oc_ != 0
    ret v
  end
  if v == JV_TRUE
    ret jq_of(1, 0, 0)
  end
  if v == JV_FALSE
    ret jq_of(0, 0, 0)
  end
  if t == JT_STR
    r = jq_str(v)
    if r != JV_HOLE
      ret r
    end
    ret js_fail(JR_SYNERR, JA_msg_tobig, v, JA_msg_toabig)
  end
  oc_ = 0
  if t == JT_ODD
    oc_ = 1
  end
  if oc_ == 0
    if t == JT_SYM
      oc_ = 1
    end
  end
  if oc_ == 0
    if strict != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_type(JA_msg_tobig, v, JA_msg_toabig)
  end
  if js_finite(v) != 0
    if jn_eq(jn_whole(v, 0), v) != 0
      ret jq_from(v)
    end
  end
  ret js_fail(JR_RANGEERR, JA_msg_thenum, v, JA_msg_nobig)
endfn

; ---------------------------------------------------------------- BigInt
fn jl_BigInt t:i64 a:i64 n:i64 -> i64
  if jgl(JG_NEWT) != JV_UNDEF
    ret js_type(0, jgl(JG_CALLEE), JA_msg_notctor)
  end
  ret js_tobig(jarg(a, n, 0), 0)
endfn

fn jl_bigval t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) == JC_NUM
    t = jh(jp(t) + JO_A)
  end
  if jq_is(t) != 0
    ret t
  end
  ret js_type(JA_msg_badthis, JV_HOLE, 0)
endfn

fn jl_bigstr t:i64 a:i64 n:i64 -> i64
  v = jl_bigval(t, a, n)
  if v == JV_EXC
    ret v
  end
  b = jarg_int(a, n, 0, 10)
  if b == JX_BAD
    ret JV_EXC
  end
  oc_ = 0
  if b < 2
    oc_ = 1
  end
  if oc_ == 0
    if b > 36
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_radix, JV_HOLE, 0)
  end
  ret jq_text(v, b)
endfn

fn jl_bigcut sign:i64 t:i64 a:i64 n:i64 -> i64
  b = jarg_int(a, n, 0, 0)
  if b == JX_BAD
    ret JV_EXC
  end
  if b < 0
    ret js_fail(JR_RANGEERR, JA_msg_index, JV_HOLE, 0)
  end
  v = js_tobig(jarg(a, n, 1), 1)
  if v == JV_EXC
    ret v
  end
  ret jq_cut(v, b, sign)
endfn
