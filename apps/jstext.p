
; apps/jstext.p: text, numbers as text, JSON and the coding of addresses, for the browser's JavaScript.
; ---------------------------------------------------------------- letters
fn js_lowc c:i64 -> i64
  if c < 128
    if c >= 65
      if c <= 90
        ret c + 32
      end
    end
    ret c
  end
  if c < 0x250
    if c >= 192
      if c <= 222
        if c != 215
          ret c + 32
        end
      end
    end
    if c >= 0x100
      if c <= 0x17e
        if c == 0x130
          ret 105
        end
        if c == 0x178
          ret 255
        end
        oc_ = 0
        if c >= 0x139
          if c <= 0x148
            oc_ = 1
          end
        end
        if oc_ == 0
          if c >= 0x179
            if c <= 0x17e
              oc_ = 1
            end
          end
        end
        if oc_ != 0
          if c & 1 != 0
            ret c + 1
          end
          ret c
        end
        oc_ = 0
        if c == 0x131
          oc_ = 1
        end
        if oc_ == 0
          if c == 0x138
            oc_ = 1
          end
        end
        if oc_ == 0
          if c == 0x149
            oc_ = 1
          end
        end
        if oc_ != 0
          ret c
        end
        ret c | 1
      end
    end
    if c >= 0x1cd
      if c <= 0x1dc
        if c & 1 != 0
          ret c + 1
        end
        ret c
      end
    end
    if c >= 0x1de
      if c != 0x1f0
        if c != 0x1dd
          if c < 0x234
            ret c | 1
          end
        end
      end
    end
    ret c
  end
  if c >= 0x391
    if c <= 0x3a9
      ret c + 32
    end
  end
  if c >= 0x410
    if c <= 0x42f
      ret c + 32
    end
  end
  if c >= 0x400
    if c <= 0x40f
      ret c + 80
    end
  end
  if c == 0x386
    ret 0x3ac
  end
  if c >= 0x388
    if c <= 0x38a
      ret c + 37
    end
  end
  if c == 0x38c
    ret 0x3cc
  end
  oc_ = 0
  if c == 0x38e
    oc_ = 1
  end
  if oc_ == 0
    if c == 0x38f
      oc_ = 1
    end
  end
  if oc_ != 0
    ret c + 63
  end
  oc_ = 0
  if c >= 0x460
    if c <= 0x481
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x48a
      if c <= 0x4bf
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x4d0
      if c <= 0x52f
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret c | 1
  end
  if c >= 0x531
    if c <= 0x556
      ret c + 48
    end
  end
  oc_ = 0
  if c >= 0x1e00
    if c <= 0x1eff
      if c < 0x1e95
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x1e00
      if c <= 0x1eff
        if c > 0x1e9f
          oc_ = 1
        end
      end
    end
  end
  if oc_ != 0
    ret c | 1
  end
  if c >= 0x2160
    if c <= 0x216f
      ret c + 16
    end
  end
  if c >= 0xff21
    if c <= 0xff3a
      ret c + 32
    end
  end
  if c >= 0x10400
    if c <= 0x10427
      ret c + 40
    end
  end
  ret c
endfn

fn js_upc c:i64 -> i64
  if c < 128
    if c >= 97
      if c <= 122
        ret c - 32
      end
    end
    ret c
  end
  if c == 255
    ret 0x178
  end
  if c == 181
    ret 0x39c
  end
  if c == 0x131
    ret 73
  end
  if c == 0x17f
    ret 83
  end
  if c == 0x3c2
    ret 0x3a3
  end
  ; the large letter is one of the few places below whose small one this is
  if c < 0x250
    if c >= 224
      if c <= 254
        if c != 247
          ret c - 32
        end
      end
    end
    if c >= 0x101
      if js_lowc(c - 1) == c
        ret c - 1
      end
    end
    ret c
  end
  oc_ = 0
  if c >= 0x3b1
    if c <= 0x3c9
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x430
      if c <= 0x44f
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret c - 32
  end
  if c >= 0x450
    if c <= 0x45f
      ret c - 80
    end
  end
  if c >= 0x3ac
    if c <= 0x3ce
      for k 0x386 0x390
        if js_lowc(k) == c
          ret k
        end
      end
      ret c
    end
  end
  if c >= 0x561
    if c <= 0x586
      ret c - 48
    end
  end
  if c >= 0x2170
    if c <= 0x217f
      ret c - 16
    end
  end
  if c >= 0xff41
    if c <= 0xff5a
      ret c - 32
    end
  end
  if c >= 0x10428
    if c <= 0x1044f
      ret c - 40
    end
  end
  oc_ = 0
  if c >= 0x460
    if c <= 0x52f
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x1e00
      if c <= 0x1eff
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    if js_lowc(c - 1) == c
      ret c - 1
    end
  end
  ret c
endfn

; what stands for all cases of a sign when case does not matter
fn js_fold c:i64 -> i64
  if c < 128
    ret js_lowc(c)
  end
  if c == 0x3c2
    ret 0x3c3
  end
  ret js_lowc(c)
endfn

fn js_letter c:i64 -> i64
  if c < 128
    c = c | 32
    if c >= 97
      if c <= 122
        ret 1
      end
    end
    ret 0
  end
  oc_ = 0
  if c == 170
    oc_ = 1
  end
  if oc_ == 0
    if c == 181
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 186
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  if c < 192
    ret 0
  end
  oc_ = 0
  if c == 215
    oc_ = 1
  end
  if oc_ == 0
    if c == 247
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  if c <= 0x2c1
    ret 1
  end
  if c < 0x370
    ret 0
  end
  oc_ = 0
  if c <= 0x373
    oc_ = 1
  end
  if oc_ == 0
    if c == 0x376
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x377
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x37f
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x386
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  if c < 0x388
    ret 0
  end
  if c <= 0x481
    ret 1
  end
  if c < 0x48a
    ret 0
  end
  oc_ = 0
  if c <= 0x556
    oc_ = 1
  end
  if oc_ == 0
    if c >= 0x561
      if c <= 0x587
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x5d0
      if c <= 0x5ea
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x620
      if c <= 0x64a
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x671
      if c <= 0x6d3
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x904
      if c <= 0x939
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  oc_ = 0
  if c >= 0xe01
    if c <= 0xe30
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x10a0
      if c <= 0x10ff
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x1100
      if c <= 0x11ff
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x1e00
      if c <= 0x1fbc
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  oc_ = 0
  if c == 0x2102
    oc_ = 1
  end
  if oc_ == 0
    if c == 0x2107
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x210a
      if c <= 0x2113
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c == 0x2115
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x2119
      if c <= 0x211d
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c == 0x2124
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x2126
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x2128
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  oc_ = 0
  if c == 0x3005
    oc_ = 1
  end
  if oc_ == 0
    if c == 0x3006
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x3041
      if c <= 0x3096
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x30a1
      if c <= 0x30fa
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x3105
      if c <= 0x318e
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x3400
      if c <= 0x4dbf
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x4e00
      if c <= 0x9fff
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  oc_ = 0
  if c >= 0xa000
    if c <= 0xa48c
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0xac00
      if c <= 0xd7a3
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0xf900
      if c <= 0xfaff
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0xff21
      if c <= 0xff3a
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0xff41
      if c <= 0xff5a
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0xff66
      if c <= 0xffdc
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  oc_ = 0
  if c >= 0x10400
    if c <= 0x1049d
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x1d400
      if c <= 0x1d7cb
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 0x20000
      if c <= 0x323af
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- String
; this of a text function, as text
fn js_this t:i64 -> i64
  if (t >> 48) == JT_STR
    ret t
  end
  oc_ = 0
  if t == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if t == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  ret js_str(t)
endfn

fn jl_String t:i64 a:i64 n:i64 -> i64
  w = jgl(JG_NEWT)
  s = jgl(JR_EMPTY)
  if n != 0
    s = js_st(a)
    if w == JV_UNDEF
      if (s >> 48) == JT_SYM
        ret js_symshow(s)
      end
    end
    s = js_str(s)
    if s == JV_EXC
      ret s
    end
  end
  if w == JV_UNDEF
    ret s
  end
  jgs(JG_NEWT, w)
  o = jo_new(JC_STRING, js_newproto(JR_STRING))
  jhs(jp(o) + JO_A, s)
  ret o
endfn

fn jl_strval t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) == JC_STRING
    ret jh(jp(t) + JO_A)
  end
  if (t >> 48) == JT_STR
    ret t
  end
  ret js_type(JA_msg_badthis, JV_HOLE, 0)
endfn

; how 0 at, 1 charAt, 2 charCodeAt, 3 codePointAt
fn jl_strat how:i64 t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  i = jarg_int(a, n, 0, 0)
  if i == JX_BAD
    ret JV_EXC
  end
  m = js_len(s)
  if how == 0
    if i < 0
      i += m
    end
  end
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if i >= m
      oc_ = 1
    end
  end
  if oc_ != 0
    if how == 1
      ret jgl(JR_EMPTY)
    end
    if how == 2
      ret JV_NAN
    end
    ret JV_UNDEF
  end
  p = js_flat(s)
  c = js_ch(p, i)
  if how < 2
    ret js_one(c)
  end
  if how == 3
    if (c & 0xfc00) == 0xd800
      if i + 1 < m
        d = js_ch(p, i + 1)
        if (d & 0xfc00) == 0xdc00
          ret jint(0x10000 + ((c & 1023) << 10) + (d & 1023))
        end
      end
    end
  end
  ret jint(c)
endfn

fn jl_strcat t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  for i 0 n
    if s == JV_EXC
      ret s
    end
    v = js_str(js_st(a + i))
    if v == JV_EXC
      ret v
    end
    s = js_cat(s, v)
  end
  ret s
endfn

; where the text w stands in s from place i on, -1 for nowhere
fn js_find s:i64 w:i64 i:i64 -> i64
  h = static JH
  n = js_len(s)
  m = js_len(w)
  if m == 0
    if i <= n
      ret i
    end
    ret -1
  end
  p = js_flat(s)
  q = js_flat(w)
  e = n - m
  c = js_ch(q, 0)
  if jkind(p) == JK_STR8
    if c > 255
      ret -1
    end
    b = (p + 3) * 8
    while i <= e
      if h[b + i] == c
        k = 1
        while k < m
          if h[b + i + k] != js_ch(q, k)
            break
          end
          k += 1
        end
        if k == m
          ret i
        end
      end
      i += 1
    end
    ret -1
  end
  while i <= e
    if js_ch(p, i) == c
      k = 1
      while k < m
        if js_ch(p, i + k) != js_ch(q, k)
          break
        end
        k += 1
      end
      if k == m
        ret i
      end
    end
    i += 1
  end
  ret -1
endfn

fn js_starts s:i64 w:i64 i:i64 -> i64
  m = js_len(w)
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if i + m > js_len(s)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  p = js_flat(s)
  q = js_flat(w)
  for k 0 m
    if js_ch(p, i + k) != js_ch(q, k)
      ret 0
    end
  end
  ret 1
endfn

; how 0 indexOf, 1 lastIndexOf, 2 includes, 3 startsWith, 4 endsWith
fn jl_strfind how:i64 t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  w = jarg(a, n, 0)
  if how >= 2
    if jv_cls(w) == JC_REGEXP
      ret js_type(JA_msg_noregex, JV_HOLE, 0)
    end
  end
  w = js_str(w)
  if w == JV_EXC
    ret w
  end
  m = js_len(s)
  d = 0
  oc_ = 0
  if how == 1
    oc_ = 1
  end
  if oc_ == 0
    if how == 4
      oc_ = 1
    end
  end
  if oc_ != 0
    d = m
  end
  v = jarg(a, n, 1)
  i = d
  if v != JV_UNDEF
    v = js_num(v)
    if v == JV_EXC
      ret v
    end
    oc_ = 0
    if v != JV_NAN
      oc_ = 1
    end
    if oc_ == 0
      if how != 1
        oc_ = 1
      end
    end
    if oc_ != 0
      i = jmin(jmax(jn_int(v), 0), m)
    end
  end
  if how == 1
    i = jmin(i, m - js_len(w))
    while i >= 0
      if js_starts(s, w, i) != 0
        ret jint(i)
      end
      i -= 1
    end
    ret jint(-1)
  end
  if how == 3
    ret jbool(js_starts(s, w, i))
  end
  if how == 4
    ret jbool(js_starts(s, w, i - js_len(w)))
  end
  i = js_find(s, w, i)
  if how == 0
    ret jint(i)
  end
  if i < 0
    ret JV_FALSE
  end
  ret JV_TRUE
endfn

; the order of a dictionary: letters without their marks and case first
fn js_plain c:i64 -> i64
  if c < 128
    ret js_lowc(c)
  end
  if c >= 192
    if c < 0x180
      c = js_lowc(c)
      oc_ = 0
      if c >= 224
        if c <= 229
          oc_ = 1
        end
      end
      if oc_ == 0
        if c >= 0x101
          if c <= 0x105
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ret 97
      end
      oc_ = 0
      if c == 231
        oc_ = 1
      end
      if oc_ == 0
        if c >= 0x107
          if c <= 0x10d
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ret 99
      end
      oc_ = 0
      if c >= 232
        if c <= 235
          oc_ = 1
        end
      end
      if oc_ == 0
        if c >= 0x113
          if c <= 0x11b
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ret 101
      end
      oc_ = 0
      if c >= 236
        if c <= 239
          oc_ = 1
        end
      end
      if oc_ == 0
        if c >= 0x129
          if c <= 0x12f
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ret 105
      end
      oc_ = 0
      if c == 241
        oc_ = 1
      end
      if oc_ == 0
        if c >= 0x144
          if c <= 0x148
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ret 110
      end
      oc_ = 0
      if c >= 242
        if c <= 246
          oc_ = 1
        end
      end
      if oc_ == 0
        if c == 248
          oc_ = 1
        end
      end
      if oc_ == 0
        if c >= 0x14d
          if c <= 0x151
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ret 111
      end
      oc_ = 0
      if c >= 249
        if c <= 252
          oc_ = 1
        end
      end
      if oc_ == 0
        if c >= 0x169
          if c <= 0x173
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ret 117
      end
      oc_ = 0
      if c == 253
        oc_ = 1
      end
      if oc_ == 0
        if c == 255
          oc_ = 1
        end
      end
      if oc_ != 0
        ret 121
      end
      if c >= 0x15b
        if c <= 0x161
          ret 115
        end
      end
      if c >= 0x17a
        if c <= 0x17e
          ret 122
        end
      end
    end
  end
  ret js_lowc(c)
endfn

fn js_rank c:i64 -> i64
  ; blanks and signs come before digits, digits before letters
  if js_letter(c) != 0
    ret c + 0x40000
  end
  if c >= 48
    if c <= 57
      ret c + 0x20000
    end
  end
  ret c
endfn

fn js_locale a:i64 b:i64 -> i64
  i = 0
  n = js_len(a)
  m = js_len(b)
  p = js_flat(a)
  q = js_flat(b)
  k = jmin(n, m)
  for i 0 k
    x = js_rank(js_plain(js_ch(p, i)))
    y = js_rank(js_plain(js_ch(q, i)))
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
  ; the same letters: without a mark before with one, small before large
  for i 0 n
    x = js_lowc(js_ch(p, i))
    y = js_lowc(js_ch(q, i))
    if x < y
      ret -1
    end
    if x > y
      ret 1
    end
  end
  for i 0 n
    x = js_ch(p, i)
    y = js_ch(q, i)
    if x > y
      ret -1
    end
    if x < y
      ret 1
    end
  end
  ret 0
endfn

fn jl_strcmp t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  w = js_str(jarg(a, n, 0))
  if w == JV_EXC
    ret w
  end
  ret jint(js_locale(s, w))
endfn

fn js_repeat s:i64 k:i64 -> i64
  r = jgl(JR_EMPTY)
  while k > 0
    if k & 1 != 0
      r = js_cat(r, s)
    end
    k = k >> 1
    if k != 0
      s = js_cat(s, s)
    end
    if jgl(JG_DEAD) != 0
      ret r
    end
  end
  ret r
endfn

fn jl_strrep t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  v = js_num(jarg(a, n, 0))
  if v == JV_EXC
    ret v
  end
  k = jn_int(v)
  oc_ = 0
  if k < 0
    oc_ = 1
  end
  if oc_ == 0
    if k * js_len(s) > 0x1fffffff
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_count, v, 0)
  end
  ret js_repeat(s, k)
endfn

fn jl_strpad end_:i64 t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  k = jarg_int(a, n, 0, 0)
  if k == JX_BAD
    ret JV_EXC
  end
  f = ja(JA_space)
  if jarg(a, n, 1) != JV_UNDEF
    f = js_str(jarg(a, n, 1))
  end
  if f == JV_EXC
    ret f
  end
  m = js_len(s)
  oc_ = 0
  if k <= m
    oc_ = 1
  end
  if oc_ == 0
    if js_len(f) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret s
  end
  if k > 0x1fffffff
    ret js_fail(JR_RANGEERR, JA_msg_count, jarg(a, n, 0), 0)
  end
  k -= m
  f = js_sub(js_repeat(f, k / js_len(f) + 1), 0, k)
  if end_ != 0
    ret js_cat(s, f)
  end
  ret js_cat(f, s)
endfn

; how 0 slice, 1 substring, 2 substr
fn jl_strsub how:i64 t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  m = js_len(s)
  i = jarg_int(a, n, 0, 0)
  e = jarg_int(a, n, 1, m)
  oc_ = 0
  if i == JX_BAD
    oc_ = 1
  end
  if oc_ == 0
    if e == JX_BAD
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_EXC
  end
  if how == 0
    i = jx_place(i, m)
    e = jx_place(e, m)
  else
    if how == 1
      i = jmin(jmax(i, 0), m)
      e = jmin(jmax(e, 0), m)
      if i > e
        x = i
        i = e
        e = x
      end
    else
      i = jx_place(i, m)
      e = jmin(i + jmax(e, 0), m)
    end
  end
  ret js_sub(s, i, e)
endfn

fn jl_strcase up:i64 t:i64 a:i64 n:i64 -> i64
  i = 0
  q = 0
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  p = js_flat(s)
  m = js_len(s)
  same = 1
  wide = 0
  more = 0
  for i 0 m
    c = js_ch(p, i)
    d = js_lowc(c)
    if up != 0
      d = js_upc(c)
    end
    if c == 223
      if up != 0
        more += 1
      end
    end
    if c != d
      same = 0
    end
    if d > 255
      wide = 1
    end
  end
  if same != 0
    if more == 0
      ret s
    end
  end
  if wide != 0
    q = jstr16(m + more)
  else
    q = jstr8(m + more)
  end
  k = 0
  for i 0 m
    c = js_ch(p, i)
    if up != 0
      if c == 223
        js_put(q, k, 83)
        k += 1
        c = 83
      else
        c = js_upc(c)
      end
    else
      d = c
      c = js_lowc(c)
      ; sigma at the end of a word
      if d == 0x3a3
        if i > 0
          if js_letter(js_ch(p, i - 1)) != 0
            e = 0
            if i + 1 < m
              e = js_letter(js_ch(p, i + 1))
            end
            if e == 0
              c = 0x3c2
            end
          end
        end
      end
    end
    js_put(q, k, c)
    k += 1
  end
  ret jsv(q)
endfn

; how 1 in front, 2 behind, 3 both
fn jl_strtrim how:i64 t:i64 a:i64 n:i64 -> i64
  s = js_this(t)
  if s == JV_EXC
    ret s
  end
  p = js_flat(s)
  e = js_len(s)
  i = 0
  if how & 1 != 0
    while i < e
      if jc_white(js_ch(p, i)) == 0
        break
      end
      i += 1
    end
  end
  if how & 2 != 0
    while e > i
      if jc_white(js_ch(p, e - 1)) == 0
        break
      end
      e -= 1
    end
  end
  ret js_sub(s, i, e)
endfn

fn jl_fromcc full:i64 t:i64 a:i64 n:i64 -> i64
  i = 0
  r = jgl(JR_EMPTY)
  if n > 60
    ; many: straight into one piece
    q = jstr16(n * 2)
    k = 0
    for i 0 n
      v = js_num(js_st(a + i))
      if v == JV_EXC
        ret v
      end
      c = jn_u32(v)
      if full == 0
        c = c & 0xffff
      end
      if c > 0xffff
        js_put(q, k, 0xd800 + ((c - 0x10000) >> 10))
        k += 1
        c = 0xdc00 + (c & 1023)
      end
      js_put(q, k, c)
      k += 1
    end
    ret js_sub(jsv(q), 0, k)
  end
  for i 0 n
    v = js_num(js_st(a + i))
    if v == JV_EXC
      ret v
    end
    c = jn_u32(v)
    if full == 0
      c = c & 0xffff
    else
      oc_ = 0
      if c > 0x10ffff
        oc_ = 1
      end
      if oc_ == 0
        if jn_i(c) != v
          oc_ = 1
        end
      end
      if oc_ != 0
        ret js_fail(JR_RANGEERR, JA_msg_badcode, v, 0)
      end
    end
    if c > 0xffff
      r = js_cat(r, js_one(0xd800 + ((c - 0x10000) >> 10)))
      c = 0xdc00 + (c & 1023)
    end
    r = js_cat(r, js_one(c))
  end
  ret r
endfn

fn jl_strraw t:i64 a:i64 n:i64 -> i64
  l = js_get(jarg(a, n, 0), ja(JA_raw))
  if l == JV_EXC
    ret l
  end
  l = js_obj(l)
  if l == JV_EXC
    ret l
  end
  m = jv_len(l)
  r = jgl(JR_EMPTY)
  for i 0 m
    v = js_str(jv_at(l, i))
    if v == JV_EXC
      ret v
    end
    r = js_cat(r, v)
    if i + 1 < m
      if i + 1 < n
        v = js_str(js_st(a + i + 1))
        if v == JV_EXC
          ret v
        end
        r = js_cat(r, v)
      end
    end
  end
  ret r
endfn

; ---------------------------------------------------------------- Number
fn jl_Number t:i64 a:i64 n:i64 -> i64
  w = jgl(JG_NEWT)
  v = JV_INT0
  if n != 0
    v = js_numeric(js_st(a))
    if (v >> 48) == JT_BIG
      v = jq_num(v)
    end
  end
  oc_ = 0
  if v == JV_EXC
    oc_ = 1
  end
  if oc_ == 0
    if w == JV_UNDEF
      oc_ = 1
    end
  end
  if oc_ != 0
    ret v
  end
  jgs(JG_NEWT, w)
  o = jo_new(JC_NUM, js_newproto(JR_NUMBER))
  jhs(jp(o) + JO_A, v)
  ret o
endfn

fn jl_numval t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) == JC_NUM
    t = jh(jp(t) + JO_A)
  end
  if (t >> 48) < JT_OBJ
    ret t
  end
  ret js_type(JA_msg_badthis, JV_HOLE, 0)
endfn

fn js_finite v:i64 -> i64
  oc_ = 0
  if v == JV_NAN
    oc_ = 1
  end
  if oc_ == 0
    if v == JV_INF
      oc_ = 1
    end
  end
  if oc_ == 0
    if v == JV_NINF
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret 1
endfn

fn jl_numstr t:i64 a:i64 n:i64 -> i64
  v = jl_numval(t, a, n)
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
  oc_ = 0
  if b == 10
    oc_ = 1
  end
  if oc_ == 0
    if js_finite(v) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_str(v)
  end
  ret js_nb(jn_base(v, b))
endfn

; how 2 toFixed, 3 toExponential, 1 toPrecision
fn jl_numfix how:i64 t:i64 a:i64 n:i64 -> i64
  v = jl_numval(t, a, n)
  if v == JV_EXC
    ret v
  end
  w = jarg(a, n, 0)
  d = jarg_int(a, n, 0, 0)
  if d == JX_BAD
    ret JV_EXC
  end
  if js_finite(v) == 0
    ret js_str(v)
  end
  if how == 1
    if w == JV_UNDEF
      ret js_str(v)
    end
  end
  oc_ = 0
  if d < 0
    oc_ = 1
  end
  if oc_ == 0
    if d > 100
      oc_ = 1
    end
  end
  if oc_ == 0
    if how == 1
      if d == 0
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_digits, JV_HOLE, 0)
  end
  if how == 3
    if w == JV_UNDEF
      d = -1
    end
  end
  if how == 2
    if jf_lt(jn_d(v) & 0x7fffffffffffffff, 0x444b1ae4d6e2ef50) == 0
      ret js_str(v)
    end
  end
  ret js_nb(jn_fixed(v, how, d))
endfn

; how 0 finite, 1 whole, 2 NaN, 3 whole and exact
fn jl_numis how:i64 t:i64 a:i64 n:i64 -> i64
  v = jarg(a, n, 0)
  k = v >> 48
  if k > JT_INT
    ret JV_FALSE
  end
  if how == 2
    ret jbool(js_isis(v, JV_NAN))
  end
  if js_finite(v) == 0
    ret JV_FALSE
  end
  oc_ = 0
  if how == 0
    oc_ = 1
  end
  if oc_ == 0
    if k == JT_INT
      oc_ = 1
    end
  end
  if oc_ == 0
    if v == JV_NZERO
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_TRUE
  end
  if jn_whole(v, 0) != v
    ret JV_FALSE
  end
  if how == 1
    ret JV_TRUE
  end
  ret jbool(jf_lt(v & 0x7fffffffffffffff, 0x4340000000000000))
endfn

; a number with a comma between thousands, as English writes it. lo, hi: how many places at least and at most
fn js_grouped v:i64 lo:i64 hi:i64 -> i64
  if js_finite(v) == 0
    if v == JV_INF
      ret js_one(0x221e)
    end
    if v == JV_NINF
      ret js_cat(ja(JA_minus), js_one(0x221e))
    end
    ret js_str(v)
  end
  t = static JNB
  if jf_lt(jn_d(v) & 0x7fffffffffffffff, 0x444b1ae4d6e2ef50) == 0
    ret js_str(v)
  end
  s = js_nb(jn_fixed(v, 2, hi))
  p = js_flat(s)
  n = js_len(s)
  a = 0
  if js_ch(p, 0) == 45
    a = 1
  end
  dot = a
  loop
    if dot >= n
      break
    end
    if js_ch(p, dot) == 46
      break
    end
    dot += 1
  end
  e = n
  loop
    if e <= dot + 1 + lo
      break
    end
    if js_ch(p, e - 1) != 48
      break
    end
    e -= 1
  end
  if e == dot + 1
    e = dot
  end
  r = jgl(JR_EMPTY)
  i = a
  zero = 1
  for k a e
    c = js_ch(p, k)
    if c != 48
      if c != 46
        zero = 0
      end
    end
  end
  if a != 0
    if zero == 0
      r = ja(JA_minus)
    end
  end
  k = i + (dot - i) % 3
  if k > i
    r = js_cat(r, js_sub(s, i, k))
  end
  while k < dot
    if k > i
      r = js_cat(r, ja(JA_comma))
    end
    r = js_cat(r, js_sub(s, k, k + 3))
    k += 3
  end
  ret js_cat(r, js_sub(s, dot, e))
endfn

fn jl_numloc t:i64 a:i64 n:i64 -> i64
  v = jl_numval(t, a, n)
  if v == JV_EXC
    ret v
  end
  ret js_numopts(v, jarg(a, n, 1))
endfn

; as the options of toLocaleString and of Intl.NumberFormat say
fn js_numopts v:i64 o:i64 -> i64
  lo = 0
  hi = 3
  pre = jgl(JR_EMPTY)
  post = pre
  if (o >> 48) == JT_OBJ
    st = js_get(o, ja(JA_style))
    if (st >> 48) == JT_STR
      if js_same(st, ja(JA_currency)) != 0
        lo = 2
        hi = 2
        c = js_str(js_get(o, ja(JA_currency)))
        pre = js_cat(c, js_one(160))
        if js_same(c, ja(JA_USD)) != 0
          pre = js_one(36)
        end
        if js_same(c, ja(JA_EUR)) != 0
          pre = js_one(0x20ac)
        end
        if js_same(c, ja(JA_GBP)) != 0
          pre = js_one(163)
        end
        if js_same(c, ja(JA_JPY)) != 0
          pre = js_one(165)
          lo = 0
          hi = 0
        end
      end
      if js_same(st, ja(JA_percent)) != 0
        v = jn_mul(v, jint(100))
        hi = 0
        post = js_one(37)
      end
    end
    x = js_get(o, ja(JA_minimumFractionDigits))
    if (x >> 48) == JT_INT
      lo = jmin(jmax(jival(x), 0), 20)
      hi = jmax(hi, lo)
    end
    x = js_get(o, ja(JA_maximumFractionDigits))
    if (x >> 48) == JT_INT
      hi = jmin(jmax(jival(x), 0), 20)
      lo = jmin(lo, hi)
    end
  end
  neg = jn_lt(v, JV_INT0)
  if neg == 1
    if js_len(pre) > 0
      ret js_cat(js_cat(js_cat(ja(JA_minus), pre), js_grouped(jn_neg(v), lo, hi)), post)
    end
  end
  ret js_cat(js_cat(pre, js_grouped(v, lo, hi)), post)
endfn

fn jl_parseFloat t:i64 a:i64 n:i64 -> i64
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  p = js_flat(s)
  e = js_len(s)
  i = 0
  while i < e
    if jc_white(js_ch(p, i)) == 0
      break
    end
    i += 1
  end
  if i == e
    ret JV_NAN
  end
  neg = 0
  c = js_ch(p, i)
  if c == 45
    neg = 1
  end
  oc_ = 0
  if c == 45
    oc_ = 1
  end
  if oc_ == 0
    if c == 43
      oc_ = 1
    end
  end
  if oc_ != 0
    i += 1
  end
  if js_starts(s, ja(JA_Infinity), i) != 0
    if neg != 0
      ret JV_NINF
    end
    ret JV_INF
  end
  b = static JNB
  k = 0
  loop
    if i >= e
      break
    end
    if k >= 1300
      break
    end
    c = js_ch(p, i)
    oc_ = 0
    if c > 126
      oc_ = 1
    end
    if oc_ == 0
      if c == 95
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    b[k] = c
    k += 1
    i += 1
  end
  w = slice b 0 k
  if jx_decimal(w) == 0
    ret JV_NAN
  end
  g = static JDX
  if neg != 0
    ret jn_neg(g.u64[3])
  end
  ret g.u64[3]
endfn

fn jl_parseInt t:i64 a:i64 n:i64 -> i64
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  js_push(s)
  b = js_num(jarg(a, n, 1))
  if b == JV_EXC
    ret b
  end
  b = jn_i32(b)
  p = js_flat(s)
  e = js_len(s)
  i = 0
  while i < e
    if jc_white(js_ch(p, i)) == 0
      break
    end
    i += 1
  end
  neg = 0
  if i < e
    c = js_ch(p, i)
    if c == 45
      neg = 1
    end
    oc_ = 0
    if c == 45
      oc_ = 1
    end
    if oc_ == 0
      if c == 43
        oc_ = 1
      end
    end
    if oc_ != 0
      i += 1
    end
  end
  oc_ = 0
  if b == 0
    oc_ = 1
  end
  if oc_ == 0
    if b == 16
      oc_ = 1
    end
  end
  if oc_ != 0
    if i + 1 < e
      if js_ch(p, i) == 48
        if (js_ch(p, i + 1) | 32) == 120
          i += 2
          b = 16
        end
      end
    end
  end
  if b == 0
    b = 10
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
    ret JV_NAN
  end
  start = i
  v = 0
  r = JV_INT0
  big = 0
  while i < e
    c = js_ch(p, i)
    d = 99
    oc_ = 0
    if c >= 48
      if c <= 57
        oc_ = 1
      end
    end
    if oc_ != 0
      d = c - 48
    else
      if c < 128
        c = c | 32
        if c >= 97
          if c <= 122
            d = c - 87
          end
        end
      end
    end
    if d >= b
      break
    end
    oc_ = 0
    if v < 0x100000000000
      if big == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      v = v * b + d
    else
      if big == 0
        r = jn_i(v)
        big = 1
      end
      r = jn_add(jn_mul(r, jint(b)), jint(d))
    end
    i += 1
  end
  if i == start
    ret JV_NAN
  end
  if big == 0
    r = jn_i(v)
  else
    if b == 10
      ; many digits: read once more, exactly
      k = jx_nbuf(p, start, i)
      if k > 0
        z = static JNB
        w = slice z 0 k
        k = jx_decimal(w)
        g = static JDX
        r = g.u64[3]
      end
    end
  end
  if neg != 0
    ret jn_neg(r)
  end
  ret r
endfn
; ---------------------------------------------------------------- JSON
; reading: what is open stands on the stack of values, so depth costs nothing of our own
static JJP 64

fn jj_c -> i64
  j = static JJP
  while j.u64[1] < j.u64[2]
    c = js_ch(j.u64[0], j.u64[1])
    if c > 32
      ret c
    end
    if c != 32
      if c != 10
        if c != 13
          if c != 9
            ret c
          end
        end
      end
    end
    j.u64[1] = j.u64[1] + 1
  end
  ret -1
endfn

fn jj_bad -> i64
  j = static JJP
  if j.u64[1] >= j.u64[2]
    ret js_fail(JR_SYNERR, JA_msg_jsonend, JV_HOLE, 0)
  end
  ret js_fail(JR_SYNERR, JA_msg_json, jint(j.u64[1]), 0)
endfn

; the text behind a quote, JV_EXC when it is not whole
fn jj_text -> i64
  j = static JJP
  p = j.u64[0]
  n = j.u64[2]
  a = j.u64[1] + 1
  i = a
  esc = 0
  while i < n
    c = js_ch(p, i)
    if c == 34
      break
    end
    if c < 32
      j.u64[1] = i
      ret jj_bad()
    end
    if c == 92
      esc = 1
      i += 1
    end
    i += 1
  end
  if i >= n
    j.u64[1] = n
    ret jj_bad()
  end
  j.u64[1] = i + 1
  if esc == 0
    ret js_sub(jsv(p), a, i)
  end
  z = i
  q = jstr16(z - a)
  if jgl(JG_DEAD) != 0
    ret JV_EXC
  end
  k = 0
  i = a
  while i < z
    c = js_ch(p, i)
    i += 1
    if c == 92
      c = js_ch(p, i)
      i += 1
      if c < 102
        if c < 92
          if c == 34
            c = c
          else
            if c == 47
              c = c
            else
              j.u64[1] = i - 1
              ret jj_bad()
            end
          end
        else
          if c == 92
            c = c
          else
            if c == 98
              c = 8
            else
              j.u64[1] = i - 1
              ret jj_bad()
            end
          end
        end
      else
        if c < 114
          if c == 102
            c = 12
          else
            if c == 110
              c = 10
            else
              j.u64[1] = i - 1
              ret jj_bad()
            end
          end
        else
          if c < 116
            if c == 114
              c = 13
            else
              j.u64[1] = i - 1
              ret jj_bad()
            end
          else
            if c == 116
              c = 9
            else
              if c == 117
                c = 0
                for m 0 4
                  d = -1
                  if i < z
                    d = jc_hex(js_ch(p, i))
                  end
                  if d < 0
                    j.u64[1] = i
                    ret jj_bad()
                  end
                  c = c * 16 + d
                  i += 1
                end
              else
                j.u64[1] = i - 1
                ret jj_bad()
              end
            end
          end
        end
      end
    end
    js_put(q, k, c)
    k += 1
  end
  ret js_sub(jsv(q), 0, k)
endfn

fn js_parsejson s:i64 -> i64
  j = static JJP
  h = static JH
  j.u64[0] = js_flat(s)
  j.u64[1] = 0
  j.u64[2] = js_len(s)
  base = jgl(JG_SP)
  st = static JST
  loop
    ; a value begins
    c = jj_c()
    v = JV_HOLE
    if c == 123
      j.u64[1] = j.u64[1] + 1
      o = jo_plain()
      if jj_c() == 125
        j.u64[1] = j.u64[1] + 1
        v = o
      else
        js_push(o)
        k = jj_key()
        if k == JV_EXC
          jgs(JG_SP, base)
          ret k
        end
        js_push(k)
        cont
      end
    else
      if c == 91
        j.u64[1] = j.u64[1] + 1
        o = ja_new(0)
        if jj_c() == 93
          j.u64[1] = j.u64[1] + 1
          v = o
        else
          js_push(o)
          cont
        end
      else
        if c == 34
          v = jj_text()
        else
          oc_ = 0
          if c == 45
            oc_ = 1
          end
          if oc_ == 0
            if c >= 48
              if c <= 57
                oc_ = 1
              end
            end
          end
          if oc_ != 0
            v = jj_num()
          else
            if c == 116
              v = jj_word(JA_true, JV_TRUE)
            else
              if c == 102
                v = jj_word(JA_false, JV_FALSE)
              else
                if c == 110
                  v = jj_word(JA_null, JV_NULL)
                else
                  v = jj_bad()
                end
              end
            end
          end
        end
      end
    end
    ; it goes into what is open
    loop
      oc_ = 0
      if v == JV_EXC
        oc_ = 1
      end
      if oc_ == 0
        if jgl(JG_DEAD) != 0
          oc_ = 1
        end
      end
      if oc_ != 0
        jgs(JG_SP, base)
        ret JV_EXC
      end
      sp = jgl(JG_SP)
      if sp == base
        if jj_c() != -1
          ret jj_bad()
        end
        ret v
      end
      if sp > JST_N - 100
        jgs(JG_DEAD, 1)
        ret JV_EXC
      end
      top = st.u64[sp - 1]
      if jv_cls(top) == JC_ARRAY
        ja_push(top, v)
        c = jj_c()
        if c == 44
          j.u64[1] = j.u64[1] + 1
          break
        end
        if c != 93
          v = jj_bad()
          cont
        end
        j.u64[1] = j.u64[1] + 1
        v = top
        jgs(JG_SP, sp - 1)
        cont
      end
      o = st.u64[sp - 2]
      jo_def(o, top, v, JP_ALL)
      jgs(JG_SP, sp - 1)
      c = jj_c()
      if c == 44
        j.u64[1] = j.u64[1] + 1
        k = jj_key()
        if k == JV_EXC
          v = k
          cont
        end
        js_push(k)
        break
      end
      if c != 125
        v = jj_bad()
        cont
      end
      j.u64[1] = j.u64[1] + 1
      v = o
      jgs(JG_SP, sp - 2)
    end
  end
  ret 0
endfn

fn jj_key -> i64
  j = static JJP
  if jj_c() != 34
    ret jj_bad()
  end
  k = jj_text()
  if k == JV_EXC
    ret k
  end
  if jj_c() != 58
    ret jj_bad()
  end
  j.u64[1] = j.u64[1] + 1
  ret js_key(k)
endfn

fn jj_word a:i64 v:i64 -> i64
  j = static JJP
  if js_starts(jsv(j.u64[0]), ja(a), j.u64[1]) == 0
    ret jj_bad()
  end
  j.u64[1] = j.u64[1] + js_len(ja(a))
  ret v
endfn

fn jj_num -> i64
  j = static JJP
  p = j.u64[0]
  a = j.u64[1]
  n = j.u64[2]
  i = a
  neg = 0
  if js_ch(p, i) == 45
    neg = 1
    i += 1
  end
  s = i
  v = 0
  loop
    if i >= n
      break
    end
    if i - s >= 14
      break
    end
    c = js_ch(p, i) - 48
    if c u> 9
      break
    end
    v = v * 10 + c
    i += 1
  end
  c = 0
  if i < n
    c = js_ch(p, i)
  end
  if i == s
    j.u64[1] = i
    ret jj_bad()
  end
  if js_ch(p, s) == 48
    if i > s + 1
      j.u64[1] = s + 1
      ret jj_bad()
    end
  end
  oc_ = 0
  if c != 46
    if (c | 32) != 101
      if c < 48
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c != 46
      if (c | 32) != 101
        if c > 57
          oc_ = 1
        end
      end
    end
  end
  if oc_ != 0
    j.u64[1] = i
    if neg != 0
      if v == 0
        ret JV_NZERO
      end
      ret jint(0 - v)
    end
    ret jint(v)
  end
  b = static JNB
  i = s
  k = 0
  last = 0
  loop
    if i >= n
      break
    end
    if k >= 1300
      break
    end
    c = js_ch(p, i)
    oc_ = 0
    if c < 48
      if c != 46
        if c != 43
          if c != 45
            if (c | 32) != 101
              oc_ = 1
            end
          end
        end
      end
    end
    if oc_ == 0
      if c > 57
        if c != 46
          if c != 43
            if c != 45
              if (c | 32) != 101
                oc_ = 1
              end
            end
          end
        end
      end
    end
    if oc_ != 0
      break
    end
    b[k] = c
    last = c
    k += 1
    i += 1
  end
  w = slice b 0 k
  j.u64[1] = i
  oc_ = 0
  if jx_decimal(w) != k
    oc_ = 1
  end
  if oc_ == 0
    if last < 48
      oc_ = 1
    end
  end
  if oc_ == 0
    if last > 57
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jj_bad()
  end
  g = static JDX
  if neg != 0
    ret jn_neg(g.u64[3])
  end
  ret g.u64[3]
endfn

fn jl_jparse t:i64 a:i64 n:i64 -> i64
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  js_push(s)
  v = js_parsejson(s)
  f = jarg(a, n, 1)
  oc_ = 0
  if v == JV_EXC
    oc_ = 1
  end
  if oc_ == 0
    if js_callable(f) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret v
  end
  o = jo_plain()
  js_push(o)
  jo_add(o, jgl(JR_EMPTY), v, JP_ALL)
  ret jj_revive(o, jgl(JR_EMPTY), f)
endfn

fn jj_revive o:i64 k:i64 f:i64 -> i64
  d = jgl(JG_DEPTH)
  if d > JX_DEEP
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  v = js_get(o, js_pkey(k))
  if (v >> 48) == JT_OBJ
    jgs(JG_DEPTH, d + 1)
    l = ja_new(0)
    js_push(l)
    x = js_keys(v, l, 5)
    n = ja_len(l)
    for i 0 n
      e = jl_get(l, i)
      x = jj_revive(v, e, f)
      if x == JV_EXC
        ret x
      end
      if x == JV_UNDEF
        x = js_delete(v, js_pkey(e))
      else
        jo_def(v, js_pkey(e), x, JP_ALL)
      end
    end
    js_drop(1)
    jgs(JG_DEPTH, d)
  end
  ret js_call2(f, o, k, v)
endfn
; writing. JJW: the function that chooses, the list of keys, the blanks of one level, the text so far (a place on the stack)
static JJW 64

fn jj_out v:i64
  w = static JJW
  k = w.u64[3]
  jhs2(k, js_cat(js_st(k), v))
endfn

fn jl_jtext t:i64 a:i64 n:i64 -> i64
  w = static JJW
  f = jarg(a, n, 1)
  l = JV_UNDEF
  if js_callable(f) == 0
    if jv_cls(f) == JC_ARRAY
      l = f
    end
    f = JV_UNDEF
  end
  g = jarg(a, n, 2)
  oc_ = 0
  if jv_cls(g) == JC_NUM
    oc_ = 1
  end
  if oc_ == 0
    if jv_cls(g) == JC_STRING
      oc_ = 1
    end
  end
  if oc_ != 0
    g = jh(jp(g) + JO_A)
  end
  if (g >> 48) < JT_OBJ
    g = js_repeat(ja(JA_space), jmin(jmax(jn_int(g), 0), 10))
  else
    if (g >> 48) == JT_STR
      g = js_sub(g, 0, jmin(js_len(g), 10))
    else
      g = jgl(JR_EMPTY)
    end
  end
  s0 = w.u64[0]
  s1 = w.u64[1]
  s2 = w.u64[2]
  s3 = w.u64[3]
  js_push(g)
  k = jgl(JG_SP)
  js_push(jgl(JR_EMPTY))
  w.u64[0] = f
  w.u64[1] = l
  w.u64[2] = g
  w.u64[3] = k
  v = jarg(a, n, 0)
  o = JV_UNDEF
  if f != JV_UNDEF
    o = jo_plain()
    jo_add(o, jgl(JR_EMPTY), v, JP_ALL)
    js_push(o)
  end
  r = jj_write(o, jgl(JR_EMPTY), v, 0, jgl(JR_EMPTY))
  if r == 1
    r = js_st(k)
  end
  w.u64[0] = s0
  w.u64[1] = s1
  w.u64[2] = s2
  w.u64[3] = s3
  ret r
endfn

; v, which is o[k], is written: 1; JV_UNDEF when it is nothing JSON knows; JV_EXC. pre: what goes before it when it is something
fn jj_write o:i64 k:i64 v:i64 deep:i64 pre:i64 -> i64
  w = static JJW
  js_push(pre)
  if (v >> 48) == JT_OBJ
    f = js_get(v, ja(JA_toJSON))
    if f == JV_EXC
      ret f
    end
    if js_callable(f) != 0
      v = js_call1(f, v, k)
    end
  end
  if w.u64[0] != JV_UNDEF
    if v != JV_EXC
      v = js_call2(w.u64[0], o, k, v)
    end
  end
  if v == JV_EXC
    ret v
  end
  t = v >> 48
  if t == JT_OBJ
    c = jo_cls(v)
    oc_ = 0
    if c == JC_NUM
      oc_ = 1
    end
    if oc_ == 0
      if c == JC_STRING
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == JC_BOOL
        oc_ = 1
      end
    end
    if oc_ != 0
      v = jh(jp(v) + JO_A)
      t = v >> 48
    end
  end
  if t == JT_STR
    jj_out(js_cat(pre, jj_quote(v)))
    ret 1
  end
  if t < JT_OBJ
    if js_finite(v) != 0
      jj_out(js_cat(pre, js_str(v)))
    else
      jj_out(js_cat(pre, ja(JA_null)))
    end
    ret 1
  end
  if t == JT_ODD
    if v != JV_UNDEF
      if v != JV_HOLE
        jj_out(js_cat(pre, js_str(v)))
        ret 1
      end
    end
  end
  if t == JT_BIG
    ret js_type(JA_msg_bigjson, JV_HOLE, 0)
  end
  if t != JT_OBJ
    ret JV_UNDEF
  end
  if js_callable(v) != 0
    ret JV_UNDEF
  end
  d = jgl(JG_DEPTH)
  oc_ = 0
  if deep > 1000
    oc_ = 1
  end
  if oc_ == 0
    if d > JX_DEEP
      oc_ = 1
    end
  end
  if oc_ != 0
    if deep > 1000
      ret js_type(JA_msg_circular, JV_HOLE, 0)
    end
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  ; the same thing around itself
  if jh(jp(v) + JO_CLS) & 8192 != 0
    ret js_type(JA_msg_circular, JV_HOLE, 0)
  end
  jhs(jp(v) + JO_CLS, jh(jp(v) + JO_CLS) | 8192)
  if deep & 1 != 0
    jgs(JG_DEPTH, d + 1)
  end
  js_push(v)
  r = jj_inside(v, deep, pre)
  jgs(JG_DEPTH, d)
  jhs(jp(v) + JO_CLS, jh(jp(v) + JO_CLS) & ~8192)
  ret r
endfn

fn jj_inside v:i64 deep:i64 pre:i64 -> i64
  n = 0
  r = 0
  w = static JJW
  g = w.u64[2]
  b = js_len(g)
  sp = jgl(JG_SP)
  list = 0
  if jo_cls(v) == JC_ARRAY
    list = 1
  end
  if list != 0
    jj_out(js_cat(pre, js_one(91)))
  else
    jj_out(js_cat(pre, js_one(123)))
  end
  nl = jgl(JR_EMPTY)
  if b != 0
    nl = js_cat(ja(JA_linebreak), js_repeat(g, deep + 1))
  end
  js_push(nl)
  l = JV_UNDEF
  if list != 0
    n = ja_len(v)
  else
    l = w.u64[1]
    if l == JV_UNDEF
      l = ja_new(0)
      js_push(l)
      if js_keys(v, l, 5) == JV_EXC
        ret JV_EXC
      end
    end
    n = ja_len(l)
  end
  any = 0
  for i 0 n
    p = nl
    if any != 0
      p = js_cat(ja(JA_comma), nl)
    end
    if list != 0
      x = jl_get(v, i)
      if x == JV_HOLE
        x = JV_UNDEF
      end
      r = jj_write(v, js_str(jint(i)), x, deep + 1, p)
      if r == JV_UNDEF
        jj_out(js_cat(p, ja(JA_null)))
      end
    else
      k = js_str(jl_get(l, i))
      x = js_get(v, js_key(k))
      if x == JV_EXC
        ret x
      end
      p = js_cat(js_cat(p, jj_quote(k)), ja(JA_colon))
      if b != 0
        p = js_cat(p, ja(JA_space))
      end
      r = jj_write(v, k, x, deep + 1, p)
    end
    oc_ = 0
    if r == JV_EXC
      oc_ = 1
    end
    if oc_ == 0
      if jgl(JG_DEAD) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JV_EXC
    end
    oc_ = 0
    if r == 1
      oc_ = 1
    end
    if oc_ == 0
      if list != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      any = 1
    end
    jgs(JG_SP, sp + 2)
  end
  if any != 0
    if b != 0
      jj_out(js_cat(ja(JA_linebreak), js_repeat(g, deep)))
    end
  end
  if list != 0
    jj_out(js_one(93))
  else
    jj_out(js_one(125))
  end
  jgs(JG_SP, sp)
  ret 1
endfn

fn jj_quote v:i64 -> i64
  q = 0
  p = js_flat(v)
  n = js_len(v)
  m = 2
  for i 0 n
    c = js_ch(p, i)
    m += 1
    oc_ = 0
    if c == 34
      oc_ = 1
    end
    if oc_ == 0
      if c == 92
        oc_ = 1
      end
    end
    if oc_ == 0
      if c >= 8
        if c <= 13
          if c != 11
            oc_ = 1
          end
        end
      end
    end
    if oc_ != 0
      m += 1
    else
      oc_ = 0
      if c < 32
        oc_ = 1
      end
      if oc_ == 0
        if (c & 0xf800) == 0xd800
          oc_ = 1
        end
      end
      if oc_ != 0
        m += jj_need(p, i, n)
      end
    end
  end
  if js_wide(jsv(p)) != 0
    q = jstr16(m)
  else
    q = jstr8(m)
  end
  js_put(q, 0, 34)
  k = 1
  e1_ = n
  i = 0 - 1
  loop
    i += 1
    if i >= e1_
      break
    end
    c = js_ch(p, i)
    d = 0
    oc_ = 0
    if c == 34
      oc_ = 1
    end
    if oc_ == 0
      if c == 92
        oc_ = 1
      end
    end
    if oc_ != 0
      d = c
    else
      if c < 32
        if c == 10
          d = 110
        else
          if c == 13
            d = 114
          else
            if c == 9
              d = 116
            else
              if c == 8
                d = 98
              else
                if c == 12
                  d = 102
                else
                  d = 1
                end
              end
            end
          end
        end
      else
        if (c & 0xf800) == 0xd800
          d = jj_need(p, i, n) / 5
        end
      end
    end
    if d == 0
      js_put(q, k, c)
      k += 1
      cont
    end
    js_put(q, k, 92)
    k += 1
    if d != 1
      js_put(q, k, d)
      k += 1
      cont
    end
    js_put(q, k, 117)
    for j 0 4
      e = (c >> (12 - j * 4)) & 15
      e += 48
      if e > 57
        e += 39
      end
      js_put(q, k + 1 + j, e)
    end
    k += 5
  end
  js_put(q, k, 34)
  ret js_sub(jsv(q), 0, k + 1)
endfn

; 5 when the sign has to be written with its number: a control, or half of a pair alone
fn jj_need p:i64 i:i64 n:i64 -> i64
  c = js_ch(p, i)
  if (c & 0xf800) != 0xd800
    ret 5
  end
  if (c & 0xfc00) == 0xd800
    if i + 1 < n
      if (js_ch(p, i + 1) & 0xfc00) == 0xdc00
        ret 0
      end
    end
    ret 5
  end
  if i > 0
    if (js_ch(p, i - 1) & 0xfc00) == 0xd800
      ret 0
    end
  end
  ret 5
endfn

; ---------------------------------------------------------------- addresses
; does the sign stand as it is: k 0 a whole address, 1 a part of one, 2 escape
fn js_plainurl c:i64 k:i64 -> i64
  oc_ = 0
  if c >= 48
    if c <= 57
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 65
      if c <= 90
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c >= 97
      if c <= 122
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  oc_ = 0
  if c == 45
    oc_ = 1
  end
  if oc_ == 0
    if c == 95
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 46
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 42
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  if k == 2
    oc_ = 0
    if c == 64
      oc_ = 1
    end
    if oc_ == 0
      if c == 43
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 47
        oc_ = 1
      end
    end
    if oc_ != 0
      ret 1
    end
    ret 0
  end
  oc_ = 0
  if c == 33
    oc_ = 1
  end
  if oc_ == 0
    if c == 126
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 39
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 40
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 41
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  if k == 1
    ret 0
  end
  oc_ = 0
  if c == 59
    oc_ = 1
  end
  if oc_ == 0
    if c == 44
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 47
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 63
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 58
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 64
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 38
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 61
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 43
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 36
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 35
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

fn js_hexd v:i64 -> i64
  if v > 9
    ret v + 55
  end
  ret v + 48
endfn

fn jl_encode how:i64 t:i64 a:i64 n:i64 -> i64
  j = 0
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  p = js_flat(s)
  m = js_len(s)
  c = 0
  for i 0 m
    if js_plainurl(js_ch(p, i), how) == 0
      c += 1
    end
  end
  if c == 0
    ret s
  end
  q = jstr8(m + c * 11)
  k = 0
  i = 0
  b = static JBYTES
  while i < m
    c = js_ch(p, i)
    if js_plainurl(c, how) != 0
      js_put(q, k, c)
      k += 1
      i += 1
      cont
    end
    if how == 2
      js_put(q, k, 37)
      k += 1
      j = 4
      if c > 255
        js_put(q, k, 117)
        k += 1
        j = 12
      end
      while j >= 0
        js_put(q, k, js_hexd((c >> j) & 15))
        k += 1
        j -= 4
      end
      i += 1
      cont
    end
    e = i + 1
    if (c & 0xf800) == 0xd800
      d = 0
      if e < m
        d = js_ch(p, e)
      end
      oc_ = 0
      if (c & 0xfc00) != 0xd800
        oc_ = 1
      end
      if oc_ == 0
        if (d & 0xfc00) != 0xdc00
          oc_ = 1
        end
      end
      if oc_ != 0
        ret js_fail(JR_URIERR, JA_msg_uri, JV_HOLE, 0)
      end
      e += 1
    end
    z = js_bytes(js_sub(s, i, e), b)
    for j 0 z
      js_put(q, k, 37)
      js_put(q, k + 1, js_hexd(b[j] >> 4))
      js_put(q, k + 2, js_hexd(b[j] & 15))
      k += 3
    end
    i = e
  end
  ret js_sub(jsv(q), 0, k)
endfn
static JBYTES 16

fn jl_decode how:i64 t:i64 a:i64 n:i64 -> i64
  j = 0
  s = js_str(jarg(a, n, 0))
  if s == JV_EXC
    ret s
  end
  if js_find(s, js_one(37), 0) < 0
    ret s
  end
  p = js_flat(s)
  m = js_len(s)
  q = jstr16(m)
  b = static JBYTES
  k = 0
  i = 0
  while i < m
    c = js_ch(p, i)
    if c != 37
      js_put(q, k, c)
      k += 1
      i += 1
      cont
    end
    v = js_hexat(p, i + 1, m, 2)
    if how == 2
      if v < 0
        if i + 5 < m
          if js_ch(p, i + 1) == 117
            v = js_hexat(p, i + 2, m, 4)
            i += 3
          end
        end
      end
      if v < 0
        v = 37
        i -= 2
      end
      js_put(q, k, v)
      k += 1
      i += 3
      cont
    end
    if v < 0
      ret js_fail(JR_URIERR, JA_msg_uri, JV_HOLE, 0)
    end
    b[0] = v
    z = 1
    if v >= 0xf0
      z = 4
    else
      if v >= 0xe0
        z = 3
      else
        if v >= 0xc0
          z = 2
        end
      end
    end
    for j 1 z
      if i + j * 3 >= m
        ret js_fail(JR_URIERR, JA_msg_uri, JV_HOLE, 0)
      end
      v = js_hexat(p, i + j * 3 + 1, m, 2)
      oc_ = 0
      if v < 0
        oc_ = 1
      end
      if oc_ == 0
        if js_ch(p, i + j * 3) != 37
          oc_ = 1
        end
      end
      if oc_ != 0
        ret js_fail(JR_URIERR, JA_msg_uri, JV_HOLE, 0)
      end
      b[j] = v
    end
    w = slice b 0 z
    c = ju_get(w, 0)
    oc_ = 0
    if (c >> 32) != z
      oc_ = 1
    end
    if oc_ == 0
      if (c & 0xffffffff) == 0xfffd
        if b[0] != 0xef
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      ret js_fail(JR_URIERR, JA_msg_uri, JV_HOLE, 0)
    end
    c = c & 0xffffffff
    oc_ = 0
    if how == 0
      if js_plainurl(c, 0) != 0
        if js_plainurl(c, 1) == 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      ; signs that divide an address stay as they were written
      for j 0 3
        js_put(q, k + j, js_ch(p, i + j))
      end
      k += 3
    else
      if c > 0xffff
        js_put(q, k, 0xd800 + ((c - 0x10000) >> 10))
        js_put(q, k + 1, 0xdc00 + (c & 1023))
        k += 2
      else
        js_put(q, k, c)
        k += 1
      end
    end
    i += z * 3
  end
  ret js_sub(jsv(q), 0, k)
endfn

fn js_hexat p:i64 i:i64 m:i64 n:i64 -> i64
  if i + n > m
    ret -1
  end
  v = 0
  for j 0 n
    d = jc_hex(js_ch(p, i + j))
    if d < 0
      ret -1
    end
    v = v * 16 + d
  end
  ret v
endfn
