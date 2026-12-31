; apps/jsheap.p: the memory of JavaScript, for the browser: one block of memory for everything a page's scripts make, strings, objects and
; their properties, and the collector that takes back what nothing refers to any more.
; JH is words of 8 bytes. A piece of it begins with a head: its size in words | its kind << 32 | flags << 40 | a mark << 56. Kinds from
; JK_ROPE on hold values in every word, so the collector follows them without knowing what they are; the others hold plain bytes.
; Nothing moves. The collector runs only between two instructions of a script (js_safe), never inside a function of the engine, so those may
; hold a piece in a name; one that calls back into a script keeps what it needs on the scripts' stack (JST).
const JH_WORDS 4194304
const JH_RESERVE 131072
static JH 33554432
static JST 2097152
const JST_N 262144
static JMK 524288
const JMK_N 65536
; which piece each name (an interned string) is: open addressing
const JAT_N 262144
static JAT 1048576
; JFL: pieces that are free, by size: 0 to 63 words exactly, then by powers of two
static JFL 1024
; JG: 0 the end of what is used, 1 words left until the next collection, 2 what was thrown, 3 how many names, 4 set when memory ran out,
; 5 marks that did not fit, 6 words free after the last collection; from 16 on values the collector starts from
static JG 4096
const JG_TOP 0
const JG_LEFT 1
const JG_EXC 2
const JG_NAMES 3
const JG_DEAD 4
const JG_OVER 5
const JG_FREE 6
const JG_SP 7
const JG_HTOP 8
const JG_CUT 496
const JG_CUTEND 497
const JG_ROOT 16
const JG_ROOTS 496
const JK_FREE 0
const JK_STR8 1
const JK_STR16 2
const JK_RAW 3
const JK_ROPE 4
const JK_VALS 5
const JK_OBJ 6
const JK_PROPS 7
const JK_SYM 8
; an object: its words, and its classes
const JO_PROTO 1
const JO_CLS 2
const JO_PROPS 3
const JO_USED 4
const JO_LIVE 5
const JO_ELEMS 6
const JO_LEN 7
const JO_A 8
const JO_B 9
const JO_WORDS 10
const JC_OBJECT 0
const JC_ARRAY 1
const JC_FUNC 2
const JC_NATIVE 3
const JC_BOUND 4
const JC_ERROR 5
const JC_BOOL 6
const JC_NUM 7
const JC_STRING 8
const JC_SYMBOL 9
const JC_DATE 10
const JC_REGEXP 11
const JC_MAP 12
const JC_SET 13
const JC_ARGS 14
const JC_PROMISE 15
const JC_GEN 16
const JC_ITER 17
const JC_BUFFER 18
const JC_TYPED 19
const JC_PROXY 20
const JC_ASYNC 21
const JC_AGEN 22
const JC_NODE 23
const JC_HOST 24
; what else stands in the word JO_CLS: no more properties may be added, all of it is fixed
const JOF_CLOSED 256
const JOF_FROZEN 512
; of a property: may be written, is listed, may be removed; its value is a pair of functions
const JP_W 1
const JP_E 2
const JP_C 4
const JP_A 8
const JP_ALL 7
const JKEYM 0xFFFF0000FFFFFFFF
; flags of a string's head: it is a name; it reads as a number; what was asked already
const JS_NAME 1
const JS_NUM 2

fn jgl k:i64 -> i64
  g = static JG
  ret g.u64[k]
endfn

fn jgs k:i64 v:i64
  g = static JG
  g.u64[k] = v
endfn

fn jh i:i64 -> i64
  h = static JH
  ret h.u64[i]
endfn

fn jhs i:i64 v:i64
  h = static JH
  h.u64[i] = v
endfn

; the piece a value names
fn jp v:i64 -> i64
  ret v & 0xffffffff
endfn

fn jkind i:i64 -> i64
  h = static JH
  ret (h.u64[i] >> 32) & 255
endfn

fn jh_bucket n:i64 -> i64
  if n < 64
    ret n
  end
  ret 127 - jclz(n)
endfn

; n words (the head among them), all 0 but the head
fn jh_new n:i64 kind:i64 -> i64
  h = static JH
  f = static JFL
  g = static JG
  if n < 3
    n = 3
  end
  g.u64[1] = g.u64[1] - n
  p = 0
  if n < 64
    p = f.u64[n]
    if p != 0
      f.u64[n] = h.u64[p + 1]
    else
      ; small pieces are cut one after the other from a stretch that is free
      p = g.u64[JG_CUT]
      if p + n > g.u64[JG_CUTEND]
        p = jh_stretch(n)
      end
      if p != 0
        g.u64[JG_CUT] = p + n
      end
    end
  end
  if p == 0
    if n >= 64
      p = jh_fit(n)
    end
    if p == 0
      p = g.u64[0]
      if p + n <= g.u64[8]
        g.u64[0] = p + n
      else
        p = jh_fit(n)
      end
      if p == 0
        ; the callers that ask for much ask jh_room first, so this is the end of the scripts of this page: any piece will do
        g.u64[4] = 1
        p = g.u64[8] - JH_RESERVE
        if n > JH_RESERVE - 64
          n = 3
        end
        g.u64[1] = -1
        h.u64[p] = n | (JK_RAW << 32)
        ret p
      end
    end
  end
  h.u64[p] = n | (kind << 32)
  e = p + n
  for i p e
    if i > p
      h.u64[i] = 0
    end
  end
  ret p
endfn

; a new stretch for small pieces: a free piece, or some of what was never used. 0 when there is neither
fn jh_stretch n:i64 -> i64
  h = static JH
  f = static JFL
  g = static JG
  jh_closecut()
  b = jmax(n, 40)
  while b < 128
    p = f.u64[b]
    if p != 0
      if b != 63
        s = h.u64[p] & 0xffffffff
        if s >= n
          f.u64[b] = h.u64[p + 1]
          g.u64[JG_CUT] = p
          g.u64[JG_CUTEND] = p + s
          ret p
        end
      end
    end
    b += 1
  end
  p = g.u64[0]
  s = jmin(g.u64[8] - p, 4096)
  if s < n
    ret 0
  end
  g.u64[0] = p + s
  g.u64[JG_CUT] = p
  g.u64[JG_CUTEND] = p + s
  ret p
endfn

; what is left of the stretch becomes a free piece again
fn jh_closecut
  h = static JH
  g = static JG
  p = g.u64[JG_CUT]
  s = g.u64[JG_CUTEND] - p
  if s > 0
    jh_free(p, s)
  end
  g.u64[JG_CUT] = 0
  g.u64[JG_CUTEND] = 0
endfn

; a free piece of at least n words, cut to size
fn jh_fit n:i64 -> i64
  h = static JH
  f = static JFL
  b = jh_bucket(n)
  while b < 128
    last = 0
    p = f.u64[b]
    c = 0
    loop
      if p == 0
        break
      end
      if c >= 200
        break
      end
      s = h.u64[p] & 0xffffffff
      oc_ = 0
      if s == n
        oc_ = 1
      end
      if oc_ == 0
        if s >= n + 3
          oc_ = 1
        end
      end
      if oc_ != 0
        q = h.u64[p + 1]
        if last != 0
          h.u64[last + 1] = q
        else
          f.u64[b] = q
        end
        if s > n
          jh_free(p + n, s - n)
        end
        ret p
      end
      last = p
      p = h.u64[p + 1]
      c += 1
    end
    b += 1
  end
  ret 0
endfn

fn jh_free p:i64 n:i64
  h = static JH
  f = static JFL
  h.u64[p] = n
  if n < 3
    ret
  end
  b = jh_bucket(n)
  h.u64[p + 1] = f.u64[b]
  f.u64[b] = p
endfn

; 1 when n words can be had and the reserve stays
fn jh_room n:i64 -> i64
  g = static JG
  if g.u64[0] + n + JH_RESERVE < g.u64[8]
    ret 1
  end
  if g.u64[4] != 0
    ret 0
  end
  if n < 64
    ret jh_spare()
  end
  f = static JFL
  h = static JH
  b = jh_bucket(n) + 1
  while b < 128
    if f.u64[b] != 0
      ret 1
    end
    b += 1
  end
  ret 0
endfn

; near the end of the memory: is there something left for small things
fn jh_spare -> i64
  f = static JFL
  h = static JH
  b = 70
  while b < 128
    if f.u64[b] != 0
      ret 1
    end
    b += 1
  end
  ret 0
endfn

fn jm_push p:i64
  h = static JH
  w = h.u64[p]
  if (w >> 56) & 1 != 0
    ret
  end
  h.u64[p] = w | 0x100000000000000
  if ((w >> 32) & 255) < JK_ROPE
    ret
  end
  g = static JG
  k = g.u64[9]
  if k >= JMK_N
    g.u64[5] = 1
    ret
  end
  m = static JMK
  m.u64[k] = p
  g.u64[9] = k + 1
endfn

fn jm_value v:i64
  t = v >> 48
  if t < JT_OBJ
    ret
  end
  if t == JT_ODD
    ret
  end
  if t > JT_BIG
    ret
  end
  jm_push(v & 0xffffffff)
endfn

fn jm_drain
  h = static JH
  m = static JMK
  g = static JG
  loop
    k = g.u64[9]
    if k == 0
      ret
    end
    k -= 1
    g.u64[9] = k
    p = m.u64[k]
    e = p + (h.u64[p] & 0xffffffff)
    p += 1
    for i p e
      v = h.u64[i]
      if v u>= 0xFFF9000000000000
        jm_value(v)
      end
    end
  end
endfn

; everything that can still be reached is marked, the rest becomes free. sp: how much of the stack is in use
fn jh_collect sp:i64
  i = 0
  h = static JH
  g = static JG
  s = static JST
  f = static JFL
  jh_closecut()
  g.u64[5] = 0
  g.u64[9] = 0
  jm_value(g.u64[2])
  for i JG_ROOT JG_ROOTS
    jm_value(g.u64[i])
  end
  jm_drain()
  for i 0 sp
    v = s.u64[i]
    if v u>= 0xFFF9000000000000
      jm_value(v)
      jm_drain()
    end
  end
  jx_roots()
  jm_drain()
  top = g.u64[0]
  while g.u64[5] != 0
    ; more to follow than the list held: look for marked pieces whose own were not marked
    g.u64[5] = 0
    p = 1
    while p < top
      w = h.u64[p]
      if (w >> 56) & 1 != 0
        if ((w >> 32) & 255) >= JK_ROPE
          e = p + (w & 0xffffffff)
          q = p + 1
          for i q e
            jm_value(h.u64[i])
          end
          jm_drain()
        end
      end
      p += w & 0xffffffff
    end
  end
  for i 0 128
    f.u64[i] = 0
  end
  a = static JAT
  for i 0 131072
    a.u64[i] = 0
  end
  g.u64[3] = 0
  ; the sweep: neighbours that are free become one
  p = 1
  run = 0
  live = 0
  while p < top
    w = h.u64[p]
    n = w & 0xffffffff
    if (w >> 56) & 1 != 0
      if run != 0
        jh_free(run, p - run)
        run = 0
      end
      h.u64[p] = w & 0xffffffffffffff
      live += n
      if ((w >> 40) & JS_NAME) != 0
        if ((w >> 32) & 255) <= JK_STR16
          jh_name_put(p)
        end
      end
    else
      if run == 0
        run = p
      end
    end
    p += n
  end
  if run != 0
    g.u64[0] = run
  end
  free = g.u64[8] - 1 - live
  g.u64[6] = free
  g.u64[1] = jmax(sar(free - JH_RESERVE, 1), 4096)
  if free < JH_RESERVE * 2
    g.u64[4] = 1
  end
endfn

; ---------------------------------------------------------------- strings
; words: 1 length | hash << 32, 2 what the name stands for while a script is being read, 3 on the signs, one byte each or two
fn jstr8 n:i64 -> i64
  p = jh_new(3 + ((n + 7) >> 3), JK_STR8)
  jhs(p + 1, n)
  ret p
endfn

fn jstr16 n:i64 -> i64
  p = jh_new(3 + ((n * 2 + 7) >> 3), JK_STR16)
  jhs(p + 1, n)
  ret p
endfn

fn jsv p:i64 -> i64
  ret JV_STR0 | p
endfn

fn js_len v:i64 -> i64
  h = static JH
  ret h.u64[(v & 0xffffffff) + 1] & 0xffffffff
endfn

; a string joined from parts becomes one piece. Returns the piece
fn js_flat v:i64 -> i64
  q = 0
  i = 0
  h = static JH
  p = v & 0xffffffff
  if ((h.u64[p] >> 32) & 255) != JK_ROPE
    ret p
  end
  if h.u64[p + 3] == 0
    ret h.u64[p + 2] & 0xffffffff
  end
  n = h.u64[p + 1] & 0xffffffff
  wide = (h.u64[p] >> 40) & 1
  if wide != 0
    q = jstr16(n)
  else
    q = jstr8(n)
  end
  if jgl(JG_DEAD) != 0
    ret jp(jgl(16))
  end
  at = (q + 3) * 8
  if wide != 0
    at = (q + 3) * 4
  end
  ; from the end to the front: the right part first, the left one waits on the stack
  s = static JMK
  k = 1
  s.u64[0] = p
  e = n
  while k > 0
    k -= 1
    r = s.u64[k]
    w = (h.u64[r] >> 32) & 255
    if w == JK_ROPE
      if h.u64[r + 3] == 0
        s.u64[k] = h.u64[r + 2] & 0xffffffff
        k += 1
        cont
      end
      if k + 2 >= JMK_N
        ret jp(jgl(16))
      end
      s.u64[k] = h.u64[r + 2] & 0xffffffff
      s.u64[k + 1] = h.u64[r + 3] & 0xffffffff
      k += 2
      cont
    end
    m = h.u64[r + 1] & 0xffffffff
    e -= m
    if w == JK_STR8
      from = (r + 3) * 8
      if wide != 0
        for i 0 m
          h.u16[at + e + i] = h[from + i]
        end
      else
        for i 0 m
          h[at + e + i] = h[from + i]
        end
      end
    else
      from = (r + 3) * 4
      for i 0 m
        h.u16[at + e + i] = h.u16[from + i]
      end
    end
  end
  h.u64[p + 2] = jsv(q)
  h.u64[p + 3] = 0
  ret q
endfn

; sign i of a piece js_flat gave
fn js_ch p:i64 i:i64 -> i64
  h = static JH
  if ((h.u64[p] >> 32) & 255) == JK_STR8
    ret h[(p + 3) * 8 + i]
  end
  ret h.u16[(p + 3) * 4 + i]
endfn

fn js_put p:i64 i:i64 c:i64
  h = static JH
  ; a piece there was no room for lies at the end of the heap (jh_new)
  if ((h.u64[p] >> 32) & 255) == JK_STR8
    i = (p + 3) * 8 + i
    if i u< JH_WORDS * 8
      h[i] = c
    end
  else
    i = (p + 3) * 4 + i
    if i u< JH_WORDS * 4
      h.u16[i] = c
    end
  end
endfn

fn js_one c:i64 -> i64
  p = 0
  if c < 256
    p = jstr8(1)
  else
    p = jstr16(1)
  end
  js_put(p, 0, c)
  ret jsv(p)
endfn

fn js_wide v:i64 -> i64
  w = jh(jp(v))
  k = (w >> 32) & 255
  if k == JK_ROPE
    ret (w >> 40) & 1
  end
  if k == JK_STR16
    ret 1
  end
  ret 0
endfn

fn js_cat a:i64 b:i64 -> i64
  p = 0
  i = 0
  n = js_len(a)
  m = js_len(b)
  if n == 0
    ret b
  end
  if m == 0
    ret a
  end
  if n + m > 0x3fffffff
    jgs(JG_DEAD, 1)
    ret a
  end
  w = js_wide(a) | js_wide(b)
  if n + m > 40
    p = jh_new(4, JK_ROPE)
    h = static JH
    h.u64[p] = h.u64[p] | (w << 40)
    h.u64[p + 1] = n + m
    h.u64[p + 2] = a
    h.u64[p + 3] = b
    ret jsv(p)
  end
  if w != 0
    p = jstr16(n + m)
  else
    p = jstr8(n + m)
  end
  a = js_flat(a)
  b = js_flat(b)
  for i 0 n
    js_put(p, i, js_ch(a, i))
  end
  for i 0 m
    js_put(p, n + i, js_ch(b, i))
  end
  ret jsv(p)
endfn

; signs a to z of a string
fn js_sub v:i64 a:i64 z:i64 -> i64
  i = 0
  q = 0
  if z <= a
    ret jgl(16)
  end
  p = js_flat(v)
  if a == 0
    if z == js_len(v)
      ret v
    end
  end
  n = z - a
  h = static JH
  if ((h.u64[p] >> 32) & 255) == JK_STR8
    q = jstr8(n)
    x = (p + 3) * 8 + a
    y = (q + 3) * 8
    for i 0 n
      h[y + i] = h[x + i]
    end
    ret jsv(q)
  end
  c = 0
  x = (p + 3) * 4 + a
  for i 0 n
    c = c | h.u16[x + i]
  end
  if c < 256
    q = jstr8(n)
  else
    q = jstr16(n)
  end
  for i 0 n
    js_put(q, i, h.u16[x + i])
  end
  ret jsv(q)
endfn

fn js_same a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  n = js_len(a)
  if n != js_len(b)
    ret 0
  end
  a = js_flat(a)
  b = js_flat(b)
  if a == b
    ret 1
  end
  if jh(a) & jh(b) & 0x10000000000 != 0
    ret 0
  end
  for i 0 n
    if js_ch(a, i) != js_ch(b, i)
      ret 0
    end
  end
  ret 1
endfn

; -1, 0, 1 by the numbers of the signs
fn js_cmp a:i64 b:i64 -> i64
  n = js_len(a)
  m = js_len(b)
  a = js_flat(a)
  b = js_flat(b)
  k = jmin(n, m)
  for i 0 k
    x = js_ch(a, i)
    y = js_ch(b, i)
    if x < y
      ret -1
    end
    if x > y
      ret 1
    end
  end
  if n < m
    ret -1
  end
  if n > m
    ret 1
  end
  ret 0
endfn

fn js_hash p:i64 -> i64
  h = static JH
  w = h.u64[p + 1]
  if w >> 32 != 0
    ret w >> 32
  end
  n = w & 0xffffffff
  x = 0x811c9dc5
  for i 0 n
    x = ((x ^ js_ch(p, i)) * 0x01000193) & 0xffffffff
  end
  if x == 0
    x = 1
  end
  h.u64[p + 1] = w | (x << 32)
  ret x
endfn

fn jh_name_put p:i64
  a = static JAT
  i = js_hash(p) & (JAT_N - 1)
  while a.u32[i] != 0
    i = (i + 1) & (JAT_N - 1)
  end
  a.u32[i] = p
  jgs(JG_NAMES, jgl(JG_NAMES) + 1)
endfn

; the one string that stands for all equal ones; names are compared by their place
fn js_name v:i64 -> i64
  h = static JH
  p = js_flat(v)
  w = h.u64[p]
  if (w >> 40) & JS_NAME != 0
    ret jsv(p)
  end
  a = static JAT
  i = js_hash(p) & (JAT_N - 1)
  s = jsv(p)
  loop
    q = a.u32[i]
    if q == 0
      break
    end
    if js_hash(q) == js_hash(p)
      if js_same(jsv(q), s) != 0
        ret jsv(q)
      end
    end
    i = (i + 1) & (JAT_N - 1)
  end
  if jgl(JG_NAMES) > 200000
    jgs(JG_DEAD, 1)
    ret jgl(16)
  end
  ; one byte a sign wherever that is enough, so equal names have equal kinds
  f = JS_NAME
  k = js_index(p)
  if k >= 0
    f = f | JS_NUM
  end
  h.u64[p] = w | (f << 40)
  a.u32[i] = p
  jgs(JG_NAMES, jgl(JG_NAMES) + 1)
  ret s
endfn

; the place in a list a string reads as ("12", not "012"), -1 for none
fn js_index p:i64 -> i64
  n = jh(p + 1) & 0xffffffff
  if n == 0
    ret -1
  end
  if n > 10
    ret -1
  end
  v = 0
  for i 0 n
    c = js_ch(p, i) - 48
    if c u> 9
      ret -1
    end
    v = v * 10 + c
  end
  if n > 1
    if js_ch(p, 0) == 48
      ret -1
    end
  end
  if v >= 0xffffffff
    ret -1
  end
  ret v
endfn

; the key of a property from a string: a place in a list as a whole number, else the name
fn js_key v:i64 -> i64
  v = js_name(v)
  if (jh(jp(v)) >> 40) & JS_NUM != 0
    ret jint(js_index(jp(v)))
  end
  ret v
endfn

; a string from n bytes of a buffer in UTF-8
fn js_utf s:buf n:i64 -> i64
  p = 0
  w = 0
  m = 0
  i = 0
  while i < n
    c = s[i]
    if c < 128
      i += 1
      m += 1
      cont
    end
    c = ju_get(s, i)
    i += c >> 32
    c = c & 0xffffffff
    if c > 255
      w = 1
    end
    m += 1
    if c > 0xffff
      m += 1
    end
  end
  if w != 0
    p = jstr16(m)
  else
    p = jstr8(m)
  end
  i = 0
  k = 0
  while i < n
    c = s[i]
    if c < 128
      i += 1
    else
      c = ju_get(s, i)
      i += c >> 32
      c = c & 0xffffffff
    end
    if c > 0xffff
      c -= 0x10000
      js_put(p, k, 0xd800 + (c >> 10))
      k += 1
      c = 0xdc00 + (c & 1023)
    end
    js_put(p, k, c)
    k += 1
  end
  ret jsv(p)
endfn

; the sign at s[i] in UTF-8 | how many bytes it has << 32. A byte that fits nothing is a sign of its own (U+FFFD)
fn ju_get s:buf i:i64 -> i64
  n = len(s)
  c = s[i]
  if c < 128
    ret c | (1 << 32)
  end
  k = 0
  oc_ = 0
  if c >= 0xf0
    if c < 0xf5
      oc_ = 1
    end
  end
  if oc_ != 0
    k = 3
    c = c & 7
  else
    oc_ = 0
    if c >= 0xe0
      if c < 0xf0
        oc_ = 1
      end
    end
    if oc_ != 0
      k = 2
      c = c & 15
    else
      if c >= 0xc2
        if c < 0xe0
          k = 1
          c = c & 31
        end
      end
    end
  end
  oc_ = 0
  if k == 0
    oc_ = 1
  end
  if oc_ == 0
    if i + k >= n
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0xfffd | (1 << 32)
  end
  for j 0 k
    d = s[i + j + 1]
    if (d & 0xc0) != 0x80
      ret 0xfffd | (1 << 32)
    end
    c = (c << 6) | (d & 63)
  end
  ret c | ((k + 1) << 32)
endfn

; the text of a number as a string (jn_text and the others left it in JNB)
fn js_nb n:i64 -> i64
  t = static JNB
  p = jstr8(n)
  h = static JH
  a = (p + 3) * 8
  for i 0 n
    h[a + i] = t[i]
  end
  ret jsv(p)
endfn

; ---------------------------------------------------------------- objects
fn jo_new cls:i64 proto:i64 -> i64
  p = jh_new(JO_WORDS, JK_OBJ)
  h = static JH
  h.u64[p + JO_PROTO] = proto
  h.u64[p + JO_CLS] = cls
  ret JV_OBJ0 | p
endfn

fn jo_cls v:i64 -> i64
  h = static JH
  ret h.u64[(v & 0xffffffff) + JO_CLS] & 255
endfn

; the class of any value, -1 when it is no object
fn jv_cls v:i64 -> i64
  if (v >> 48) != JT_OBJ
    ret -1
  end
  ret jo_cls(v)
endfn

fn jref p:i64 -> i64
  ret JV_REF0 | p
endfn

; where property k of the object at p stands (the word of its key), 0 for none
fn jo_find p:i64 k:i64 -> i64
  h = static JH
  q = h.u64[p + JO_PROPS] & 0xffffffff
  if q == 0
    ret 0
  end
  n = h.u64[p + JO_USED]
  t = h.u64[q + 2] & 0xffffffff
  if t != 0
    m = h.u64[t + 1]
    i = ((k * 0x9E3779B1) >> 7) & m
    t = (t + 2) * 2
    loop
      e = h.u32[t + i]
      if e == 0
        ret 0
      end
      if h.u64[q + 1 + e * 2] & JKEYM == k
        ret q + 1 + e * 2
      end
      i = (i + 1) & m
    end
  end
  q += 3
  e = q + n * 2
  while q < e
    if h.u64[q] & JKEYM == k
      ret q
    end
    q += 2
  end
  ret 0
endfn

; room for one more property, and the table that finds them once there are more than 12
fn jo_grow p:i64
  i = 0
  h = static JH
  q = h.u64[p + JO_PROPS] & 0xffffffff
  n = h.u64[p + JO_USED]
  live = h.u64[p + JO_LIVE]
  cap = 4
  if live >= 4
    cap = live * 2
  end
  if live >= 1000
    cap = live + live / 2
  end
  r = jh_new(3 + cap * 2, JK_PROPS)
  if jgl(JG_DEAD) != 0
    ret
  end
  h.u64[r + 1] = cap
  k = 0
  if q != 0
    for i 0 n
      w = h.u64[q + 3 + i * 2]
      if w != 0
        h.u64[r + 3 + k * 2] = w
        h.u64[r + 4 + k * 2] = h.u64[q + 4 + i * 2]
        k += 1
      end
    end
  end
  h.u64[p + JO_USED] = k
  h.u64[p + JO_PROPS] = jref(r)
  if cap <= 12
    ret
  end
  m = 32
  while m < cap * 2
    m = m * 2
  end
  t = jh_new(2 + m / 2, JK_RAW)
  if jgl(JG_DEAD) != 0
    h.u64[p + JO_USED] = 0
    ret
  end
  h.u64[t + 1] = m - 1
  h.u64[r + 2] = jref(t)
  for i 0 k
    jo_hash_put(t, h.u64[r + 3 + i * 2] & JKEYM, i + 1)
  end
endfn

fn jo_hash_put t:i64 k:i64 e:i64
  h = static JH
  m = h.u64[t + 1]
  i = ((k * 0x9E3779B1) >> 7) & m
  t = (t + 2) * 2
  while h.u32[t + i] != 0
    i = (i + 1) & m
  end
  h.u32[t + i] = e
endfn

; a property that is not there yet
fn jo_add o:i64 k:i64 v:i64 f:i64
  h = static JH
  p = o & 0xffffffff
  q = h.u64[p + JO_PROPS] & 0xffffffff
  n = h.u64[p + JO_USED]
  oc_ = 0
  if q == 0
    oc_ = 1
  end
  if oc_ == 0
    if n >= h.u64[q + 1]
      oc_ = 1
    end
  end
  if oc_ != 0
    jo_grow(p)
    if jgl(JG_DEAD) != 0
      ret
    end
    q = h.u64[p + JO_PROPS] & 0xffffffff
    n = h.u64[p + JO_USED]
  end
  h.u64[q + 3 + n * 2] = k | (f << 40)
  h.u64[q + 4 + n * 2] = v
  h.u64[p + JO_USED] = n + 1
  h.u64[p + JO_LIVE] = h.u64[p + JO_LIVE] + 1
  t = h.u64[q + 2] & 0xffffffff
  if t != 0
    jo_hash_put(t, k, n + 1)
  end
endfn

; set or add an own property without asking anyone; f its flags
fn jo_def o:i64 k:i64 v:i64 f:i64
  if (k >> 48) == JT_INT
    if jo_haslist(o) != 0
      if f == JP_ALL
        if jl_set(o, jival(k), v) != 0
          ret
        end
      else
        if jl_get(o, jival(k)) != JV_HOLE
          jl_set(o, jival(k), JV_HOLE)
        end
      end
    end
  end
  e = jo_find(jp(o), k)
  if e == 0
    jo_add(o, k, v, f)
    ret
  end
  h = static JH
  h.u64[e] = k | (f << 40)
  h.u64[e + 1] = v
endfn

fn jo_del o:i64 k:i64
  if (k >> 48) == JT_INT
    if jo_haslist(o) != 0
      if jl_get(o, jival(k)) != JV_HOLE
        jl_set(o, jival(k), JV_HOLE)
        ret
      end
    end
  end
  h = static JH
  p = jp(o)
  e = jo_find(p, k)
  if e == 0
    ret
  end
  ; the place stays empty: the table goes on finding what came after it
  h.u64[e] = 0
  h.u64[e + 1] = 0
  h.u64[p + JO_LIVE] = h.u64[p + JO_LIVE] - 1
endfn

fn jp_flags e:i64 -> i64
  ret (jh(e) >> 40) & 255
endfn

; ---------------------------------------------------------------- lists
fn jo_haslist o:i64 -> i64
  c = jo_cls(o)
  oc_ = 0
  if c == JC_ARRAY
    oc_ = 1
  end
  if oc_ == 0
    if c == JC_ARGS
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

fn ja_len o:i64 -> i64
  ret jh(jp(o) + JO_LEN)
endfn

; element i that stands in the list proper, or a hole
fn jl_get o:i64 i:i64 -> i64
  h = static JH
  p = o & 0xffffffff
  if i u>= h.u64[p + JO_LEN]
    ret JV_HOLE
  end
  q = h.u64[p + JO_ELEMS] & 0xffffffff
  if q == 0
    ret JV_HOLE
  end
  if i + 1 >= h.u64[q] & 0xffffffff
    ret JV_HOLE
  end
  ret h.u64[q + 1 + i]
endfn

; room for n elements
fn jl_room p:i64 n:i64 -> i64
  i = 0
  h = static JH
  q = h.u64[p + JO_ELEMS] & 0xffffffff
  have = 0
  if q != 0
    have = (h.u64[q] & 0xffffffff) - 1
  end
  if n <= have
    ret 1
  end
  c = jmax(n, jmin(have * 2, have + 200000))
  c = jmax(c, 6)
  if c > 1000
    if jh_room(c + 1) == 0
      if jh_room(n + 1) == 0
        jgs(JG_DEAD, 1)
        ret 0
      end
      c = n
    end
  end
  r = jh_new(c + 1, JK_VALS)
  if jgl(JG_DEAD) != 0
    ret 0
  end
  for i 0 have
    h.u64[r + 1 + i] = h.u64[q + 1 + i]
  end
  for i have c
    h.u64[r + 1 + i] = JV_HOLE
  end
  h.u64[p + JO_ELEMS] = jref(r)
  ret 1
endfn

; element i becomes v; 0 when it is too far out for a list, and has to be a property
fn jl_set o:i64 i:i64 v:i64 -> i64
  h = static JH
  p = o & 0xffffffff
  n = h.u64[p + JO_LEN]
  q = h.u64[p + JO_ELEMS] & 0xffffffff
  oc_ = 0
  if q == 0
    oc_ = 1
  end
  if oc_ == 0
    if i + 1 >= h.u64[q] & 0xffffffff
      oc_ = 1
    end
  end
  if oc_ != 0
    if i > n + 5000
      if i > n * 2
        ret 0
      end
    end
    if i > 50000000
      ret 0
    end
    if v == JV_HOLE
      ret 1
    end
    if jl_room(p, i + 1) == 0
      ret 1
    end
    q = h.u64[p + JO_ELEMS] & 0xffffffff
  end
  h.u64[q + 1 + i] = v
  if i >= n
    if v != JV_HOLE
      h.u64[p + JO_LEN] = i + 1
    end
  end
  ret 1
endfn

fn ja_push o:i64 v:i64
  p = jp(o)
  n = jh(p + JO_LEN)
  if v == JV_HOLE
    if jl_room(p, n + 1) != 0
      jhs(p + JO_LEN, n + 1)
    end
    ret
  end
  if jl_set(o, n, v) != 0
    ret
  end
  jo_add(o, jint(n), v, JP_ALL)
  jhs(p + JO_LEN, n + 1)
endfn

; a fresh piece of n values, empty
fn jv_vals n:i64 v:i64 -> i64
  p = jh_new(n + 1, JK_VALS)
  h = static JH
  if jgl(JG_DEAD) != 0
    ret p
  end
  for i 0 n
    h.u64[p + 1 + i] = v
  end
  ret p
endfn
