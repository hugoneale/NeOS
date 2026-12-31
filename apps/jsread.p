; apps/jsread.p: from the text of a script to a tree, for the browser. The text is JSB (UTF-8). The tree lives at the far end of JH, growing
; towards the values, and is gone once apps/jsmake.p has made instructions of it.
; A node is 4 words: kind | flags << 8 | where in the text << 32, then six halves: a, b, c, d, the next node of its list, x (its scope).
; Whether `(a, b)` is a list of parameters shows only at the `=>` behind it, so what stands in brackets is read as an expression first;
; the kinds are the same, and jsmake reads an expression as a pattern where it has to be one.
const JR_DEEP 1000
const JSB_MAX 4194304
static JSB 4194320
static JPARS 1024
; the token at hand: kind, value, line end before it, where it begins and ends, its number when it is a word of the language
const J_TK 0
const J_TV 1
const J_NL 2
const J_TS 3
const J_TE 4
const J_KW 5
const J_NN 6
const J_ERR 7
const J_EPOS 8
const J_DEEP 9
; what is around: the function's scope, the innermost scope, flags of the function (JF_)
const J_FS 10
const J_SCR 11
const J_FF 12
const J_NOIN 13
const J_C 14
const J_CE 15
const J_ESC 16
; for a module: 1 while one is read, how many modules it names, where in JSB the function that hands out what it exports is added to
const J_MOD 17
const J_MODN 18
const J_TAIL 19
; the name something nameless gets that is exported as default, and 1 when await stands outside of functions
const J_ANON 20
const J_TLA 21
const J_LAST 22
const JTK_END 0
const JTK_NUM 1
const JTK_STR 2
const JTK_TPL 3
const JTK_ID 4
const JTK_P 5
const JTK_RE 6
const JTK_PRIV 7
; signs, packed
const JQ_ARROW 0x3e3d
const JQ_DOTS 0x2e2e2e
const JQ_OPT 0x2e3f
; kinds of nodes
const JN_NUM 1
const JN_STR 2
const JN_TPL 3
const JN_TAG 4
const JN_ID 5
const JN_ARR 6
const JN_OBJ 7
const JN_PROP 8
const JN_FUNC 9
const JN_CLASS 10
const JN_UN 11
const JN_POST 12
const JN_BIN 13
const JN_LOGIC 14
const JN_ASSIGN 15
const JN_COND 16
const JN_CALL 17
const JN_NEW 18
const JN_MEM 19
const JN_IDX 20
const JN_CHAIN 21
const JN_SEQ 22
const JN_SPREAD 23
const JN_YIELD 24
const JN_AWAIT 25
const JN_RE 26
const JN_HOLE 27
const JN_SUPER 28
const JN_ODD 29
const JN_IMPORT 30
const JN_PRE 31
const JN_PAREN 32
const JN_BLOCK 40
const JN_VAR 41
const JN_DECL 42
const JN_EXPR 43
const JN_IF 44
const JN_FOR 45
const JN_FORIN 46
const JN_WHILE 47
const JN_DO 48
const JN_RET 49
const JN_BRK 50
const JN_CONT 51
const JN_THROW 52
const JN_TRY 53
const JN_SWITCH 54
const JN_CASE 55
const JN_LABEL 56
const JN_EMPTY 57
const JN_SC 60
const JN_VR 61
const JN_CAP 62
; flags of a function
const JF_ARROW 1
const JF_ASYNC 2
const JF_GEN 4
const JF_EXPR 8
const JF_STRICT 16
const JF_METHOD 32
const JF_CTOR 64
const JF_DERIVED 128
const JF_FIELDS 256
const JF_SIMPLE 512
const JF_BODY 1024
const JF_DECL 2048
const JF_GETSET 4096
; flags of a property in { } and in a class
const JPF_GET 1
const JPF_SET 2
const JPF_SPREAD 4
const JPF_COMP 8
const JPF_METHOD 16
const JPF_SHORT 32
const JPF_STATIC 64
const JPF_FIELD 128
const JPF_BLOCK 256
; kinds of names
const JVK_VAR 0
const JVK_LET 1
const JVK_CONST 2
const JVK_PARAM 3
const JVK_FN 4
const JVK_CLASS 5
const JVK_THIS 6
const JVK_ARGS 7
const JVK_NEWT 8
const JVK_HOME 9
const JVK_SELF 10
const JVK_CATCH 11
const JVF_CAP 16
const JVF_TOP 32
; its first value is written already
const JVF_INIT 64
; it stands for something of another module: where, in half 2 until the names have their slots
const JVF_IMP 128

fn jr k:i64 -> i64
  s = static JPARS
  ret s.u64[k]
endfn

fn jrs k:i64 v:i64
  s = static JPARS
  s.u64[k] = v
endfn

fn jn_new kind:i64 fl:i64 a:i64 b:i64 -> i64
  g = static JG
  h = static JH
  p = g.u64[JG_HTOP] - 4
  if p - g.u64[JG_TOP] < JH_RESERVE + 1024
    jr_err(2)
    p = g.u64[JG_HTOP]
    if p + 4 > JH_WORDS
      p -= 4
      g.u64[JG_HTOP] = p
    end
  else
    g.u64[JG_HTOP] = p
  end
  h.u64[p] = kind | (fl << 8) | (jr(J_TS) << 32)
  h.u64[p + 1] = a | (b << 32)
  h.u64[p + 2] = 0
  h.u64[p + 3] = 0
  ret p
endfn

fn jn_val kind:i64 v:i64 -> i64
  p = jn_new(kind, 0, 0, 0)
  jhs(p + 1, v)
  ret p
endfn

; half k of a node: 0 a, 1 b, 2 c, 3 d, 4 next, 5 x
fn jnf p:i64 k:i64 -> i64
  h = static JH
  ret h.u32[p * 2 + 2 + k]
endfn

fn jnfs p:i64 k:i64 v:i64
  h = static JH
  h.u32[p * 2 + 2 + k] = v
endfn

fn jnk p:i64 -> i64
  h = static JH
  ret h.u64[p] & 255
endfn

fn jnfl p:i64 -> i64
  h = static JH
  ret (h.u64[p] >> 8) & 0xffffff
endfn

fn jnfl_or p:i64 f:i64
  h = static JH
  h.u64[p] = h.u64[p] | (f << 8)
endfn

fn jnpos p:i64 -> i64
  h = static JH
  ret h.u64[p] >> 32
endfn

; 1 something else was expected here, 2 too large, 3 too deep, 4 text without an end, 5 not a target of =
fn jr_err e:i64
  if jr(J_ERR) == 0
    jrs(J_ERR, e)
    jrs(J_EPOS, jr(J_TS))
  end
  jrs(J_TK, JTK_END)
  jrs(J_TV, 0)
  jrs(J_KW, 0)
  jrs(J_TE, jr(J_NN))
endfn

; ---------------------------------------------------------------- signs into tokens
fn jc_id c:i64 -> i64
  if c >= 97
    if c <= 122
      ret 1
    end
  end
  if c >= 65
    if c <= 90
      ret 1
    end
  end
  oc_ = 0
  if c == 95
    oc_ = 1
  end
  if oc_ == 0
    if c == 36
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 128
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

fn jc_digit c:i64 -> i64
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  ret 0
endfn

fn jc_hex c:i64 -> i64
  if c >= 48
    if c <= 57
      ret c - 48
    end
  end
  if c >= 97
    if c <= 102
      ret c - 87
    end
  end
  if c >= 65
    if c <= 70
      ret c - 55
    end
  end
  ret -1
endfn

; past blanks and remarks; notes whether a line ended
fn jr_blank i:i64 -> i64
  s = static JSB
  n = jr(J_NN)
  while i < n
    c = s[i]
    if c == 10
      jrs(J_NL, 1)
      i += 1
      cont
    end
    oc_ = 0
    if c == 32
      oc_ = 1
    end
    if oc_ == 0
      if c == 13
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 9
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 11
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 12
        oc_ = 1
      end
    end
    if oc_ != 0
      i += 1
      cont
    end
    if c == 47
      d = s[i + 1]
      if d == 47
        while i < n
          if s[i] == 10
            break
          end
          i += 1
        end
        cont
      end
      if d == 42
        i += 2
        while i < n
          if s[i] == 42
            if s[i + 1] == 47
              break
            end
          end
          if s[i] == 10
            jrs(J_NL, 1)
          end
          i += 1
        end
        i += 2
        cont
      end
      break
    end
    ; a blank that does not break, the mark at the start of a file, the ends of lines of Unicode
    if c == 0xc2
      if s[i + 1] == 0xa0
        i += 2
        cont
      end
    end
    if c == 0xef
      if s[i + 1] == 0xbb
        i += 3
        cont
      end
    end
    if c == 0xe2
      if s[i + 1] == 0x80
        if (s[i + 2] | 1) == 0xa9
          jrs(J_NL, 1)
          i += 3
          cont
        end
      end
    end
    if c == 60
      if s[i + 1] == 33
        if s[i + 2] == 45
          if s[i + 3] == 45
            while i < n
              if s[i] == 10
                break
              end
              i += 1
            end
            cont
          end
        end
      end
    end
    if c == 45
      if s[i + 1] == 45
        if s[i + 2] == 62
          if jr(J_NL) != 0
            while i < n
              if s[i] == 10
                break
              end
              i += 1
            end
            cont
          end
        end
      end
    end
    break
  end
  ret i
endfn

; the name that stands in the text from a to b, as an interned string
fn jr_name a:i64 b:i64 -> i64
  k = 0
  s = static JSB
  h = static JH
  t = static JAT
  x = 0x811c9dc5
  hi = 0
  for i a b
    c = s[i]
    hi = hi | c
    x = ((x ^ c) * 0x01000193) & 0xffffffff
  end
  n = b - a
  if hi > 127
    w = slice s a n
    ret js_name(js_utf(w, n))
  end
  if x == 0
    x = 1
  end
  i = x & (JAT_N - 1)
  loop
    q = t.u32[i]
    if q == 0
      break
    end
    w1 = h.u64[q + 1]
    if w1 == n | (x << 32)
      if ((h.u64[q] >> 32) & 255) == JK_STR8
        f = (q + 3) * 8
        k = 0
        while k < n
          if h[f + k] != s[a + k]
            break
          end
          k += 1
        end
        if k == n
          ret jsv(q)
        end
      end
    end
    i = (i + 1) & (JAT_N - 1)
  end
  q = jstr8(n)
  f = (q + 3) * 8
  for k 0 n
    h[f + k] = s[a + k]
  end
  ret js_name(jsv(q))
endfn

; one sign of a string or template at i: its number in J_C (-1 for none: a line that goes on), the place after it is returned
fn jr_esc i:i64 -> i64
  s = static JSB
  c = s[i]
  if c != 92
    if c < 128
      jrs(J_C, c)
      ret i + 1
    end
    e = jr(J_NN)
    w = slice s i 4
    c = ju_get(w, 0)
    jrs(J_C, c & 0xffffffff)
    ret i + (c >> 32)
  end
  c = s[i + 1]
  i += 2
  r = c
  if c < 55
    if c < 50
      if c < 48
        if c == 10
          r = -1
        else
          if c == 13
            if s[i] == 10
              i += 1
            end
            r = -1
          else
            if c >= 128
              a1_ = i - 1
              w = slice s a1_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        end
      else
        if c == 48
          r = c - 48
          loop
            if s[i] < 48
              break
            end
            if s[i] > 55
              break
            end
            if r > 31
              break
            end
            r = r * 8 + s[i] - 48
            i += 1
          end
        else
          if c == 49
            r = c - 48
            loop
              if s[i] < 48
                break
              end
              if s[i] > 55
                break
              end
              if r > 31
                break
              end
              r = r * 8 + s[i] - 48
              i += 1
            end
          else
            if c >= 128
              a2_ = i - 1
              w = slice s a2_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        end
      end
    else
      if c < 52
        if c == 50
          r = c - 48
          loop
            if s[i] < 48
              break
            end
            if s[i] > 55
              break
            end
            if r > 31
              break
            end
            r = r * 8 + s[i] - 48
            i += 1
          end
        else
          if c == 51
            r = c - 48
            loop
              if s[i] < 48
                break
              end
              if s[i] > 55
                break
              end
              if r > 31
                break
              end
              r = r * 8 + s[i] - 48
              i += 1
            end
          else
            if c >= 128
              a3_ = i - 1
              w = slice s a3_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        end
      else
        if c < 53
          if c == 52
            r = c - 48
            loop
              if s[i] < 48
                break
              end
              if s[i] > 55
                break
              end
              if r > 31
                break
              end
              r = r * 8 + s[i] - 48
              i += 1
            end
          else
            if c >= 128
              a4_ = i - 1
              w = slice s a4_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        else
          if c == 53
            r = c - 48
            loop
              if s[i] < 48
                break
              end
              if s[i] > 55
                break
              end
              if r > 31
                break
              end
              r = r * 8 + s[i] - 48
              i += 1
            end
          else
            if c == 54
              r = c - 48
              loop
                if s[i] < 48
                  break
                end
                if s[i] > 55
                  break
                end
                if r > 31
                  break
                end
                r = r * 8 + s[i] - 48
                i += 1
              end
            else
              if c >= 128
                a5_ = i - 1
                w = slice s a5_ 4
                c = ju_get(w, 0)
                r = c & 0xffffffff
                i += (c >> 32) - 1
                oc_ = 0
                if r == 0x2028
                  oc_ = 1
                end
                if oc_ == 0
                  if r == 0x2029
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  r = -1
                end
              end
            end
          end
        end
      end
    end
  else
    if c < 114
      if c < 102
        if c == 55
          r = c - 48
          loop
            if s[i] < 48
              break
            end
            if s[i] > 55
              break
            end
            if r > 31
              break
            end
            r = r * 8 + s[i] - 48
            i += 1
          end
        else
          if c == 98
            r = 8
          else
            if c >= 128
              a6_ = i - 1
              w = slice s a6_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        end
      else
        if c == 102
          r = 12
        else
          if c == 110
            r = 10
          else
            if c >= 128
              a7_ = i - 1
              w = slice s a7_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        end
      end
    else
      if c < 117
        if c == 114
          r = 13
        else
          if c == 116
            r = 9
          else
            if c >= 128
              a8_ = i - 1
              w = slice s a8_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        end
      else
        if c < 118
          if c == 117
            r = 0
            if s[i] == 123
              i += 1
              while jc_hex(s[i]) >= 0
                r = (r * 16 + jc_hex(s[i])) & 0x1fffff
                i += 1
              end
              i += 1
            else
              for k 0 4
                r = r * 16 + jc_hex(s[i + k])
              end
              r = r & 0xffff
              i += 4
            end
          else
            if c >= 128
              a9_ = i - 1
              w = slice s a9_ 4
              c = ju_get(w, 0)
              r = c & 0xffffffff
              i += (c >> 32) - 1
              oc_ = 0
              if r == 0x2028
                oc_ = 1
              end
              if oc_ == 0
                if r == 0x2029
                  oc_ = 1
                end
              end
              if oc_ != 0
                r = -1
              end
            end
          end
        else
          if c == 118
            r = 11
          else
            if c == 120
              r = jc_hex(s[i]) * 16 + jc_hex(s[i + 1])
              i += 2
            else
              if c >= 128
                a10_ = i - 1
                w = slice s a10_ 4
                c = ju_get(w, 0)
                r = c & 0xffffffff
                i += (c >> 32) - 1
                oc_ = 0
                if r == 0x2028
                  oc_ = 1
                end
                if oc_ == 0
                  if r == 0x2029
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  r = -1
                end
              end
            end
          end
        end
      end
    end
  end
  jrs(J_C, r)
  ret i
endfn

; the string from i up to its end sign q (for a template: ` or ${). Leaves the place of the end in J_CE. raw 1: signs as they stand
fn jr_string i:i64 q:i64 raw:i64 -> i64
  p = 0
  s = static JSB
  n = jr(J_NN)
  a = i
  m = 0
  hi = 0
  while i < n
    c = s[i]
    if c == q
      break
    end
    if q == 96
      if c == 36
        if s[i + 1] == 123
          break
        end
      end
    end
    if c == 10
      if q != 96
        break
      end
    end
    if c < 128
      if c != 92
        i += 1
        m += 1
        cont
      end
    end
    if raw != 0
      if c == 92
        i += 1
        m += 1
        cont
      end
    end
    i = jr_esc(i)
    c = jr(J_C)
    if c >= 0
      hi = hi | c
      m += 1
      if c > 0xffff
        m += 1
      end
    end
  end
  if i >= n
    jr_err(4)
    ret jgl(16)
  end
  if s[i] == 10
    jr_err(4)
    ret jgl(16)
  end
  jrs(J_CE, i)
  z = i
  if m > 30000
    if jh_room(m) == 0
      jr_err(2)
      ret jgl(16)
    end
  end
  if hi > 255
    p = jstr16(m)
  else
    p = jstr8(m)
  end
  i = a
  k = 0
  while i < z
    c = s[i]
    plain = 0
    if c < 128
      if c != 92
        plain = 1
      end
    end
    if c == 92
      plain = raw
    end
    if plain != 0
      i += 1
    else
      i = jr_esc(i)
      c = jr(J_C)
      if c < 0
        cont
      end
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

; a number at i, as the script writes it
fn jr_number i:i64 -> i64
  s = static JSB
  c = s[i + 1] | 32
  b = 0
  if s[i] == 48
    if c == 120
      b = 16
    end
    if c == 98
      b = 2
    end
    if c == 111
      b = 8
    end
    if b == 0
      if jc_digit(s[i + 1]) != 0
        ; the old way to write in eights
        b = 8
        i -= 1
      end
    end
  end
  if b != 0
    i += 2
    z = i
    v = JV_INT0
    loop
      c = s[i]
      if c == 95
        i += 1
        cont
      end
      d = jc_hex(c)
      oc_ = 0
      if d < 0
        oc_ = 1
      end
      if oc_ == 0
        if d >= b
          oc_ = 1
        end
      end
      if oc_ != 0
        break
      end
      v = jn_add(jn_mul(v, jint(b)), jint(d))
      i += 1
    end
    if s[i] == 110
      v = jq_read(0, z, i, b)
      i += 1
    end
    jrs(J_CE, i)
    ret v
  end
  a1_ = jr(J_NN) - i + 1
  w = slice s i a1_
  k = jx_decimal(w)
  z = i + (k & 0xffffffff)
  if s[z] == 110
    v = jq_read(0, i, z, 10)
    jrs(J_CE, z + 1)
    ret v
  end
  jrs(J_CE, z)
  g = static JDX
  ret g.u64[3]
endfn

; a decimal number at the start of s: JDX word 3 its value; returns how many bytes it is (0: there is none)
fn jx_decimal s:buf -> i64
  g = static JDX
  z = len(s)
  i = 0
  m = 0
  e = 0
  any = 0
  dot = 0
  while i < z
    c = s[i]
    if c == 95
      if any != 0
        i += 1
        cont
      end
    end
    if c == 46
      if dot != 0
        break
      end
      dot = 1
      i += 1
      cont
    end
    if jc_digit(c) == 0
      break
    end
    any = 1
    if m u< 1000000000000000000
      m = m * 10 + c - 48
      if dot != 0
        e -= 1
      end
    else
      if dot == 0
        e += 1
      end
    end
    i += 1
  end
  g.u64[3] = JV_NAN
  if any == 0
    ret 0
  end
  if i + 1 < z
    if (s[i] | 32) == 101
      j = i + 1
      neg = 0
      if s[j] == 43
        j += 1
      else
        if s[j] == 45
          neg = 1
          j += 1
        end
      end
      if j < z
        if jc_digit(s[j]) != 0
          x = 0
          while j < z
            if jc_digit(s[j]) == 0
              break
            end
            if x < 100000
              x = x * 10 + s[j] - 48
            end
            j += 1
          end
          if neg != 0
            x = 0 - x
          end
          e += x
          i = j
        end
      end
    end
  end
  if e == 0
    g.u64[3] = jn_i(m)
  else
    g.u64[3] = jf_val(jf_dec(m, e))
  end
  ret i
endfn

; the next token. A / begins a pattern only where jr_prim asks for one
fn jr_next
  s = static JSB
  t = static JPARS
  if t.u64[J_ERR] != 0
    ret
  end
  t.u64[J_LAST] = t.u64[J_TE]
  t.u64[J_NL] = 0
  i = jr_blank(t.u64[J_TE])
  t.u64[J_TS] = i
  t.u64[J_KW] = 0
  t.u64[J_ESC] = 0
  if i >= t.u64[J_NN]
    t.u64[J_TK] = JTK_END
    t.u64[J_TV] = 0
    t.u64[J_TE] = i
    ret
  end
  c = s[i]
  oc_ = 0
  if jc_id(c) != 0
    oc_ = 1
  end
  if oc_ == 0
    if c == 92
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 35
      if jc_id(s[i + 1]) != 0
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    jr_word(i)
    ret
  end
  oc_ = 0
  if jc_digit(c) != 0
    oc_ = 1
  end
  if oc_ == 0
    if c == 46
      if jc_digit(s[i + 1]) != 0
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    t.u64[J_TV] = jr_number(i)
    t.u64[J_TK] = JTK_NUM
    t.u64[J_TE] = t.u64[J_CE]
    if jc_id(s[t.u64[J_CE]]) != 0
      jr_err(1)
    end
    ret
  end
  oc_ = 0
  if c == 34
    oc_ = 1
  end
  if oc_ == 0
    if c == 39
      oc_ = 1
    end
  end
  if oc_ != 0
    v = jr_string(i + 1, c, 0)
    if t.u64[J_ERR] != 0
      ret
    end
    t.u64[J_TV] = v
    t.u64[J_TK] = JTK_STR
    t.u64[J_TE] = t.u64[J_CE] + 1
    ret
  end
  if c == 96
    t.u64[J_TK] = JTK_TPL
    t.u64[J_TE] = i + 1
    ret
  end
  t.u64[J_TK] = JTK_P
  ; the longest sign that begins here
  d = s[i + 1]
  e = s[i + 2]
  n = 1
  v = c
  oc_ = 0
  if d == 61
    if c == 61
      oc_ = 1
    end
  end
  if oc_ == 0
    if d == 61
      if c == 33
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    n = 2
    if e == 61
      n = 3
    end
  else
    oc_ = 0
    if d == 61
      if c == 43
        oc_ = 1
      end
    end
    if oc_ == 0
      if d == 61
        if c == 45
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 42
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 47
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 37
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 38
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 124
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 94
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 60
          oc_ = 1
        end
      end
    end
    if oc_ == 0
      if d == 61
        if c == 62
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      n = 2
    else
      oc_ = 0
      if c == 61
        if d == 62
          oc_ = 1
        end
      end
      if oc_ != 0
        n = 2
      else
        oc_ = 0
        if c == 46
          if d == 46
            if e == 46
              oc_ = 1
            end
          end
        end
        if oc_ != 0
          n = 3
        else
          oc_ = 0
          if c == 63
            if d == 46
              if jc_digit(e) == 0
                oc_ = 1
              end
            end
          end
          if oc_ != 0
            n = 2
          else
            oc_ = 0
            if d == c
              if c == 43
                oc_ = 1
              end
            end
            if oc_ == 0
              if d == c
                if c == 45
                  oc_ = 1
                end
              end
            end
            if oc_ != 0
              n = 2
            else
              oc_ = 0
              if d == c
                if c == 38
                  oc_ = 1
                end
              end
              if oc_ == 0
                if d == c
                  if c == 124
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if d == c
                  if c == 63
                    oc_ = 1
                  end
                end
              end
              if oc_ == 0
                if d == c
                  if c == 42
                    oc_ = 1
                  end
                end
              end
              if oc_ != 0
                n = 2
                if e == 61
                  n = 3
                end
              else
                oc_ = 0
                if d == c
                  if c == 60
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if d == c
                    if c == 62
                      oc_ = 1
                    end
                  end
                end
                if oc_ != 0
                  n = 2
                  if e == 61
                    n = 3
                  end
                  if c == 62
                    if e == 62
                      n = 3
                      if s[i + 3] == 61
                        n = 4
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  for k 1 n
    v = v | (s[i + k] << (k * 8))
  end
  t.u64[J_TV] = v
  t.u64[J_TE] = i + n
endfn

fn jr_word i:i64
  v = 0
  s = static JSB
  t = static JPARS
  t.u64[J_TK] = JTK_ID
  a = i
  if s[i] == 35
    i += 1
    t.u64[J_TK] = JTK_PRIV
  end
  b = i
  esc = 0
  loop
    c = s[i]
    if c == 92
      esc = 1
      break
    end
    if jc_id(c) == 0
      if jc_digit(c) == 0
        break
      end
    end
    if c == 0xe2
      if s[i + 1] == 0x80
        if (s[i + 2] | 1) == 0xa9
          break
        end
      end
    end
    if c == 0xc2
      if s[i + 1] == 0xa0
        break
      end
    end
    i += 1
  end
  if esc != 0
    ; a name with a sign written as a number: put together from its parts
    v = jr_name(b, i)
    loop
      c = s[i]
      if c == 92
        i = jr_esc(i)
        c = jr(J_C)
      else
        oc_ = 0
        if jc_id(c) != 0
          oc_ = 1
        end
        if oc_ == 0
          if jc_digit(c) != 0
            oc_ = 1
          end
        end
        if oc_ != 0
          i = jr_esc(i)
          c = jr(J_C)
        else
          break
        end
      end
      v = js_cat(v, js_one(c & 0xffff))
    end
    v = js_name(v)
  else
    v = jr_name(b, i)
    t.u64[J_KW] = (jh(jp(v)) >> 48) & 255
  end
  if t.u64[J_TK] == JTK_PRIV
    ; #name: a name no script can write otherwise
    t.u64[J_KW] = 0
    v = js_name(js_cat(js_one(1), v))
  end
  t.u64[J_TV] = v
  t.u64[J_TE] = i
endfn

fn jr_is p:i64 -> i64
  t = static JPARS
  if t.u64[J_TV] == p
    if t.u64[J_TK] == JTK_P
      ret 1
    end
  end
  ret 0
endfn

fn jr_take p:i64 -> i64
  if jr_is(p) != 0
    jr_next()
    ret 1
  end
  ret 0
endfn

fn jr_want p:i64
  if jr_is(p) != 0
    jr_next()
    ret
  end
  jr_err(1)
endfn

fn jr_kw k:i64 -> i64
  t = static JPARS
  if t.u64[J_KW] == k
    ret 1
  end
  ret 0
endfn

; is the token after this one, on the same line when nl is 1, ...: 1 a sign p, 2 any word
fn jr_ahead p:i64 -> i64
  s = static JSB
  k = jr(J_NL)
  jrs(J_NL, 0)
  i = jr_blank(jr(J_TE))
  l = jr(J_NL)
  jrs(J_NL, k)
  c = s[i]
  if l != 0
    c = c | 256
  end
  if p != 0
    ret c & 255
  end
  ret c
endfn

; ---------------------------------------------------------------- scopes
fn js_open fs:i64 -> i64
  p = jn_new(JN_SC, fs, 0, 0)
  jnfs(p, 5, jr(J_SCR))
  jrs(J_SCR, p)
  if fs != 0
    jrs(J_FS, p)
  end
  ret p
endfn

; a name is made known in scope sc; returns its row
fn js_declare sc:i64 name:i64 kind:i64 -> i64
  h = static JH
  n = jp(name)
  ; the name's own word: the last scope that made it known, and its row there
  w = h.u64[n + 2]
  if w >> 32 == sc
    v = w & 0xffffffff
    k = jnfl(v) & 15
    if kind == JVK_FN
      if k == JVK_VAR
        jnfl_or(v, JVK_FN)
      end
    end
    ret v
  end
  v = jnf(sc, 0)
  while v != 0
    if jnf(v, 0) == n
      h.u64[n + 2] = (sc << 32) | v
      ret v
    end
    v = jnf(v, 1)
  end
  v = jn_new(JN_VR, kind, n, 0)
  l = jnf(sc, 1)
  if l != 0
    jnfs(l, 1, v)
  else
    jnfs(sc, 0, v)
  end
  jnfs(sc, 1, v)
  h.u64[n + 2] = (sc << 32) | v
  ret v
endfn

; every name in a pattern (or a lone name) is made known
fn js_bind p:i64 kind:i64
  if p == 0
    ret
  end
  sc = jr(J_SCR)
  oc_ = 0
  if kind == JVK_VAR
    oc_ = 1
  end
  if oc_ == 0
    if kind == JVK_PARAM
      oc_ = 1
    end
  end
  if oc_ != 0
    sc = jr(J_FS)
  end
  k = jnk(p)
  if k == JN_ID
    v = js_declare(sc, jsv(jnf(p, 0)), kind)
    ret
  end
  oc_ = 0
  if k == JN_ASSIGN
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_SPREAD
      oc_ = 1
    end
  end
  if oc_ != 0
    js_bind(jnf(p, 0), kind)
    ret
  end
  oc_ = 0
  if k == JN_ARR
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_OBJ
      oc_ = 1
    end
  end
  if oc_ != 0
    q = jnf(p, 0)
    while q != 0
      if jnk(q) == JN_PROP
        js_bind(jnf(q, 1), kind)
      else
        js_bind(q, kind)
      end
      q = jnf(q, 4)
    end
    ret
  end
  if k == JN_HOLE
    ret
  end
  jr_err(5)
endfn

; ---------------------------------------------------------------- expressions
fn jr_id v:i64 -> i64
  ret jn_new(JN_ID, 0, jp(v), 0)
endfn

fn jr_seq -> i64
  a = jr_assign()
  while jr_is(44) != 0
    jr_next()
    b = jr_assign()
    a = jn_new(JN_SEQ, 0, a, b)
  end
  ret a
endfn

; may this word be a name here
fn jr_isname -> i64
  t = static JPARS
  if t.u64[J_TK] != JTK_ID
    ret 0
  end
  k = t.u64[J_KW]
  oc_ = 0
  if k == 0
    oc_ = 1
  end
  if oc_ == 0
    if k > JKW_RESERVED
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

; a target of = must be a name, a member or a pattern
fn jr_target a:i64 simple:i64
  k = jnk(a)
  if k == JN_PAREN
    jr_target(jnf(a, 0), 1)
    ret
  end
  oc_ = 0
  if k == JN_ID
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_MEM
      oc_ = 1
    end
  end
  if oc_ == 0
    if k == JN_IDX
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  if simple == 0
    oc_ = 0
    if k == JN_ARR
      oc_ = 1
    end
    if oc_ == 0
      if k == JN_OBJ
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
  end
  if k == JN_CALL
    ret
  end
  jr_err(5)
endfn

fn jr_deeper -> i64
  d = jr(J_DEEP) + 1
  jrs(J_DEEP, d)
  if d > JR_DEEP
    jr_err(3)
    ret 1
  end
  ret 0
endfn

fn jr_assign -> i64
  t = static JPARS
  if jr_deeper() != 0
    ret jn_new(JN_ODD, 0, 0, 0)
  end
  r = jr_assign2()
  t.u64[J_DEEP] = t.u64[J_DEEP] - 1
  ret r
endfn

fn jr_assign2 -> i64
  a = 0
  t = static JPARS
  k = t.u64[J_KW]
  start = t.u64[J_TS]
  if k != 0
    if k == JKW_async
      if jr_ahead(0) < 256
        c = jr_ahead(1)
        oc_ = 0
        if c == 40
          oc_ = 1
        end
        if oc_ == 0
          if jc_id(c) != 0
            oc_ = 1
          end
        end
        if oc_ == 0
          if c == 92
            oc_ = 1
          end
        end
        if oc_ != 0
          ; async x => , async (..) => , or a call of something called async (jr_prim)
          if c != 40
            if jr_isfunc() == 0
              jr_next()
              if jr_isname() != 0
                a = jr_id(t.u64[J_TV])
                jr_next()
                if jr_is(JQ_ARROW) != 0
                  ret jr_arrow(a, JF_ASYNC, start)
                end
              end
              jr_err(1)
              ret a
            end
          end
        end
      end
    end
    if k == JKW_yield
      if (t.u64[J_FF] & JF_GEN) != 0
        jr_next()
        f = 0
        a = 0
        if t.u64[J_NL] == 0
          if jr_take(42) != 0
            f = 1
          end
          if jr_is(41) == 0
            if jr_is(93) == 0
              if jr_is(125) == 0
                if jr_is(44) == 0
                  if jr_is(59) == 0
                    if jr_is(58) == 0
                      if t.u64[J_TK] != JTK_END
                        if jr_kw(JKW_in) == 0
                          a = jr_assign()
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
        ret jn_new(JN_YIELD, f, a, 0)
      end
    end
  end
  a = jr_bin(1)
  if t.u64[J_TK] != JTK_P
    ret a
  end
  v = t.u64[J_TV]
  if v == JQ_ARROW
    if t.u64[J_NL] == 0
      k = jnk(a)
      if k == JN_ID
        ret jr_arrow(a, 0, start)
      end
      if k == JN_PAREN
        ret jr_arrow(a, jnfl(a) & JF_ASYNC, start)
      end
      jr_err(1)
      ret a
    end
  end
  if jnk(a) == JN_PAREN
    if (jnfl(a) & JF_BODY) != 0
      jr_err(1)
      ret a
    end
  end
  if v == 63
    ; a ? b : c ? d : e ... goes on to the right: a chain, not a depth
    first = 0
    last = 0
    loop
      jr_next()
      q = t.u64[J_NOIN]
      t.u64[J_NOIN] = 0
      b = jr_assign()
      t.u64[J_NOIN] = q
      jr_want(58)
      n = jn_new(JN_COND, 0, a, b)
      if last != 0
        jnfs(last, 2, n)
      else
        first = n
      end
      last = n
      if jr_deeper() != 0
        ret first
      end
      a = jr_assign3()
      t.u64[J_DEEP] = t.u64[J_DEEP] - 1
      oc_ = 0
      if jr_is(63) == 0
        oc_ = 1
      end
      if oc_ == 0
        if jnk(a) == JN_FUNC
          oc_ = 1
        end
      end
      if oc_ != 0
        break
      end
      if jnk(a) == JN_ASSIGN
        break
      end
    end
    jnfs(last, 2, a)
    ret first
  end
  op = jr_asop(v)
  if op == 0
    ret a
  end
  if op == 1
    jr_target(a, 0)
  else
    jr_target(a, 1)
  end
  if jnk(a) == JN_PAREN
    a = jnf(a, 0)
  end
  jr_next()
  b = jr_assign()
  if op == 1
    if jnk(a) == JN_ID
      jr_named(b, jnf(a, 0))
    end
  end
  ret jn_new(JN_ASSIGN, op, a, b)
endfn

; the right end of a ? b : here - an assignment without its own ? : , which the caller goes on with
fn jr_assign3 -> i64
  t = static JPARS
  k = t.u64[J_KW]
  oc_ = 0
  if k == JKW_async
    oc_ = 1
  end
  if oc_ == 0
    if k == JKW_yield
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jr_assign2()
  end
  start = t.u64[J_TS]
  a = jr_bin(1)
  if t.u64[J_TK] != JTK_P
    ret a
  end
  v = t.u64[J_TV]
  if v == 63
    ret a
  end
  if v == JQ_ARROW
    k = jnk(a)
    oc_ = 0
    if k == JN_ID
      oc_ = 1
    end
    if oc_ == 0
      if k == JN_PAREN
        oc_ = 1
      end
    end
    if oc_ != 0
      ret jr_arrow(a, jnfl(a) & JF_ASYNC, start)
    end
  end
  op = jr_asop(v)
  if op == 0
    ret a
  end
  jr_target(a, 0)
  if jnk(a) == JN_PAREN
    a = jnf(a, 0)
  end
  jr_next()
  b = jr_assign()
  ret jn_new(JN_ASSIGN, op, a, b)
endfn

; a function or class without a name takes the one it is given to
fn jr_named f:i64 name:i64
  k = jnk(f)
  oc_ = 0
  if k == JN_FUNC
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_CLASS
      oc_ = 1
    end
  end
  if oc_ != 0
    if jnf(f, 0) == 0
      if k == JN_FUNC
        jnfs(f, 0, name)
      else
        jnfs(f, 3, name)
      end
    end
  end
endfn

; 1 for =, else the instruction to do first; 0 when v is no assignment. JB_ numbers are those of apps/jsmake.p
fn jr_asop v:i64 -> i64
  if v == 61
    ret 1
  end
  if v < 256
    ret 0
  end
  if (v >> 8) == 61
    c = v & 255
    if c < 45
      if c < 42
        if c == 37
          ret JB_MOD
        else
          if c == 38
            ret JB_AND
          end
        end
      else
        if c == 42
          ret JB_MUL
        else
          if c == 43
            ret JB_ADD
          end
        end
      end
    else
      if c < 94
        if c == 45
          ret JB_SUB
        else
          if c == 47
            ret JB_DIV
          end
        end
      else
        if c == 94
          ret JB_XOR
        else
          if c == 124
            ret JB_OR
          end
        end
      end
    end
    ret 0
  end
  if v < 0x3d3e3e
    if v < 0x3d2a2a
      if v == 0x3d2626
        ret 2
      end
    else
      if v == 0x3d2a2a
        ret JB_EXP
      else
        if v == 0x3d3c3c
          ret JB_SHL
        end
      end
    end
  else
    if v < 0x3d7c7c
      if v == 0x3d3e3e
        ret JB_SHR
      else
        if v == 0x3d3f3f
          ret 4
        end
      end
    else
      if v == 0x3d7c7c
        ret 3
      else
        if v == 0x3d3e3e3e
          ret JB_USHR
        end
      end
    end
  end
  ret 0
endfn

; how tightly the operator at hand binds | its instruction << 8; 0 when it is none
fn jr_binop -> i64
  t = static JPARS
  if t.u64[J_TK] == JTK_ID
    if t.u64[J_KW] == JKW_in
      if t.u64[J_NOIN] == 0
        ret 8 | (JB_IN << 8)
      end
    end
    if t.u64[J_KW] == JKW_instanceof
      ret 8 | (JB_INST << 8)
    end
    ret 0
  end
  if t.u64[J_TK] != JTK_P
    ret 0
  end
  v = t.u64[J_TV]
  if v < 0x2a2a
    if v < 47
      if v < 42
        if v == 37
          ret 11 | (JB_MOD << 8)
        else
          if v == 38
            ret 6 | (JB_AND << 8)
          end
        end
      else
        if v < 43
          if v == 42
            ret 11 | (JB_MUL << 8)
          end
        else
          if v == 43
            ret 10 | (JB_ADD << 8)
          else
            if v == 45
              ret 10 | (JB_SUB << 8)
            end
          end
        end
      end
    else
      if v < 94
        if v < 60
          if v == 47
            ret 11 | (JB_DIV << 8)
          end
        else
          if v == 60
            ret 8 | (JB_LT << 8)
          else
            if v == 62
              ret 8 | (JB_GT << 8)
            end
          end
        end
      else
        if v < 124
          if v == 94
            ret 5 | (JB_XOR << 8)
          end
        else
          if v == 124
            ret 4 | (JB_OR << 8)
          else
            if v == 0x2626
              ret 3 | (2 << 8)
            end
          end
        end
      end
    end
  else
    if v < 0x3e3e
      if v < 0x3d3c
        if v < 0x3c3c
          if v == 0x2a2a
            ret 12 | (JB_EXP << 8)
          end
        else
          if v == 0x3c3c
            ret 9 | (JB_SHL << 8)
          else
            if v == 0x3d21
              ret 7 | (JB_NE << 8)
            end
          end
        end
      else
        if v < 0x3d3d
          if v == 0x3d3c
            ret 8 | (JB_LE << 8)
          end
        else
          if v == 0x3d3d
            ret 7 | (JB_EQ << 8)
          else
            if v == 0x3d3e
              ret 8 | (JB_GE << 8)
            end
          end
        end
      end
    else
      if v < 0x3d3d21
        if v < 0x3f3f
          if v == 0x3e3e
            ret 9 | (JB_SHR << 8)
          end
        else
          if v == 0x3f3f
            ret 1 | (4 << 8)
          else
            if v == 0x7c7c
              ret 2 | (3 << 8)
            end
          end
        end
      else
        if v < 0x3d3d3d
          if v == 0x3d3d21
            ret 7 | (JB_SNE << 8)
          end
        else
          if v == 0x3d3d3d
            ret 7 | (JB_SEQ << 8)
          else
            if v == 0x3e3e3e
              ret 9 | (JB_USHR << 8)
            end
          end
        end
      end
    end
  end
  ret 0
endfn

fn jr_bin low:i64 -> i64
  b = 0
  a = jr_unary()
  loop
    op = jr_binop()
    p = op & 255
    oc_ = 0
    if p < low
      oc_ = 1
    end
    if oc_ == 0
      if p == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret a
    end
    op = op >> 8
    jr_next()
    if p == 12
      b = jr_bin(12)
    else
      b = jr_bin(p + 1)
    end
    if p < 4
      a = jn_new(JN_LOGIC, op, a, b)
    else
      a = jn_new(JN_BIN, op, a, b)
    end
  end
  ret 0
endfn

fn jr_unary -> i64
  t = static JPARS
  k = t.u64[J_TK]
  op = 0
  if k == JTK_P
    v = t.u64[J_TV]
    if v < 126
      if v < 43
        if v == 33
          op = JB_NOT
        end
      else
        if v == 43
          op = JB_PLUS
        else
          if v == 45
            op = JB_NEG
          end
        end
      end
    else
      if v < 0x2b2b
        if v == 126
          op = JB_BNOT
        end
      else
        if v == 0x2b2b
          if jr_deeper() != 0
            ret jn_new(JN_ODD, 0, 0, 0)
          end
          jr_next()
          a = jr_unary()
          t.u64[J_DEEP] = t.u64[J_DEEP] - 1
          jr_target(a, 1)
          if jnk(a) == JN_PAREN
            a = jnf(a, 0)
          end
          f = 0
          if v == 0x2d2d
            f = 1
          end
          ret jn_new(JN_PRE, f, a, 0)
        else
          if v == 0x2d2d
            if jr_deeper() != 0
              ret jn_new(JN_ODD, 0, 0, 0)
            end
            jr_next()
            a = jr_unary()
            t.u64[J_DEEP] = t.u64[J_DEEP] - 1
            jr_target(a, 1)
            if jnk(a) == JN_PAREN
              a = jnf(a, 0)
            end
            f = 0
            if v == 0x2d2d
              f = 1
            end
            ret jn_new(JN_PRE, f, a, 0)
          end
        end
      end
    end
  else
    if k == JTK_ID
      k = t.u64[J_KW]
      if k == JKW_typeof
        op = JB_TYPEOF
      else
        if k == JKW_void
          op = JB_VOID
        else
          if k == JKW_delete
            op = JB_DELP
          else
            if k == JKW_await
              if (jr_await() | (t.u64[J_FF] & JF_ASYNC)) != 0
                if jr_deeper() != 0
                  ret jn_new(JN_ODD, 0, 0, 0)
                end
                jr_next()
                a = jr_unary()
                t.u64[J_DEEP] = t.u64[J_DEEP] - 1
                ret jn_new(JN_AWAIT, 0, a, 0)
              end
            end
          end
        end
      end
    end
  end
  if op != 0
    if jr_deeper() != 0
      ret jn_new(JN_ODD, 0, 0, 0)
    end
    jr_next()
    a = jr_unary()
    t.u64[J_DEEP] = t.u64[J_DEEP] - 1
    if op == JB_NEG
      if jnk(a) == JN_NUM
        if jq_is(jh(a + 1)) == 0
          ret jn_val(JN_NUM, jn_neg(jh(a + 1)))
        end
      end
    end
    ret jn_new(JN_UN, op, a, 0)
  end
  a = jr_post(jr_prim(), 1)
  if t.u64[J_TK] == JTK_P
    if t.u64[J_NL] == 0
      v = t.u64[J_TV]
      oc_ = 0
      if v == 0x2b2b
        oc_ = 1
      end
      if oc_ == 0
        if v == 0x2d2d
          oc_ = 1
        end
      end
      if oc_ != 0
        jr_target(a, 1)
        if jnk(a) == JN_PAREN
          a = jnf(a, 0)
        end
        f = 0
        if v == 0x2d2d
          f = 1
        end
        jr_next()
        ret jn_new(JN_POST, f, a, 0)
      end
    end
  end
  ret a
endfn

; what follows a value: .name [x] (..) `..` and ?. ; calls 0: not the brackets of a call (they belong to a new)
fn jr_post a:i64 calls:i64 -> i64
  t = static JPARS
  chain = 0
  loop
    k = t.u64[J_TK]
    if k == JTK_TPL
      b = jr_template(1)
      a = jn_new(JN_TAG, 0, a, b)
      cont
    end
    if k != JTK_P
      break
    end
    v = t.u64[J_TV]
    f = 0
    if v == JQ_OPT
      if calls == 0
        break
      end
      chain = 1
      f = 1
      jr_next()
      v = t.u64[J_TV]
      if t.u64[J_TK] == JTK_TPL
        jr_err(1)
      end
      if t.u64[J_TK] != JTK_P
        v = 46
      else
        if v != 40
          if v != 91
            v = 46
          end
        end
      end
    else
      if v == 46
        jr_next()
      end
    end
    if v == 46
      if t.u64[J_TK] != JTK_ID
        if t.u64[J_TK] != JTK_PRIV
          jr_err(1)
          ret a
        end
      end
      b = jn_val(JN_STR, t.u64[J_TV])
      jr_next()
      a = jn_new(JN_MEM, f, a, b)
      cont
    end
    if v == 91
      jr_next()
      q = t.u64[J_NOIN]
      t.u64[J_NOIN] = 0
      b = jr_seq()
      t.u64[J_NOIN] = q
      jr_want(93)
      a = jn_new(JN_IDX, f, a, b)
      cont
    end
    if v == 40
      if calls != 0
        if jnk(a) == JN_PAREN
          if (jnfl(a) & JF_BODY) != 0
            break
          end
        end
        b = jr_args()
        a = jn_new(JN_CALL, f, a, b)
        cont
      end
    end
    break
  end
  if chain != 0
    a = jn_new(JN_CHAIN, 0, a, 0)
  end
  ret a
endfn

; ( a, b, ...c ): the first of the list
fn jr_args -> i64
  a = 0
  t = static JPARS
  q = t.u64[J_NOIN]
  t.u64[J_NOIN] = 0
  jr_next()
  first = 0
  last = 0
  loop
    if jr_is(41) != 0
      break
    end
    if t.u64[J_ERR] != 0
      break
    end
    if jr_take(JQ_DOTS) != 0
      a = jr_assign()
      a = jn_new(JN_SPREAD, 0, a, 0)
    else
      a = jr_assign()
    end
    if last != 0
      jnfs(last, 4, a)
    else
      first = a
    end
    last = a
    if jr_take(44) == 0
      break
    end
  end
  jr_want(41)
  t.u64[J_NOIN] = q
  ret first
endfn

; `text ${value} text`: strings and values in turn. tagged 1: keeps where each text stands, for its raw form
fn jr_template tagged:i64 -> i64
  t = static JPARS
  s = static JSB
  first = 0
  last = 0
  loop
    i = t.u64[J_TE]
    v = jr_string(i, 96, 0)
    if t.u64[J_ERR] != 0
      ret first
    end
    a = jn_val(JN_STR, v)
    h = static JH
    h.u64[a] = (h.u64[a] & 0xffffffff) | (i << 32)
    jnfs(a, 5, t.u64[J_CE])
    if last != 0
      jnfs(last, 4, a)
    else
      first = a
    end
    last = a
    e = t.u64[J_CE]
    if s[e] == 96
      t.u64[J_TE] = e + 1
      jr_next()
      ret first
    end
    t.u64[J_TE] = e + 2
    jr_next()
    q = t.u64[J_NOIN]
    t.u64[J_NOIN] = 0
    a = jr_seq()
    t.u64[J_NOIN] = q
    if jr_is(125) == 0
      jr_err(1)
      ret first
    end
    jnfs(last, 4, a)
    last = a
  end
  ret 0
endfn

; is `function` the word after async, on the same line
fn jr_isfunc -> i64
  s = static JSB
  k = jr(J_NL)
  i = jr_blank(jr(J_TE))
  jrs(J_NL, k)
  w = slice s i 8
  if w.u64[0] == 0x6e6f6974636e7566
    if jc_id(s[i + 8]) == 0
      if jc_digit(s[i + 8]) == 0
        ret 1
      end
    end
  end
  ret 0
endfn

fn jr_prim -> i64
  a = 0
  t = static JPARS
  s = static JSB
  k = t.u64[J_TK]
  v = t.u64[J_TV]
  if k == JTK_ID
    w = t.u64[J_KW]
    oc_ = 0
    if w == 0
      oc_ = 1
    end
    if oc_ == 0
      if w > JKW_RESERVED
        oc_ = 1
      end
    end
    if oc_ != 0
      if w == JKW_async
        if jr_isfunc() != 0
          if jr_ahead(0) < 256
            jr_next()
            ret jr_func(JF_ASYNC | JF_EXPR)
          end
        end
      end
      if w == JKW_async
        if jr_ahead(0) == 40
          ; async ( ... ): a call, or an arrow function
          a = jr_id(v)
          jr_next()
          b = jr_paren()
          if jr_is(JQ_ARROW) != 0
            if t.u64[J_NL] == 0
              jnfl_or(b, JF_ASYNC)
              ret b
            end
          end
          c = jnf(b, 0)
          if c != 0
            if jnk(c) == JN_SEQ
              c = jr_unseq(c)
            end
          end
          ret jn_new(JN_CALL, 0, a, c)
        end
      end
      a = jr_id(v)
      jr_next()
      ret a
    end
    if w < JKW_this
      if w < JKW_import
        if w < JKW_delete
          if w == JKW_class
            ret jr_class(1)
          end
        else
          if w == JKW_delete
            ret jr_unary()
          else
            if w == JKW_function
              ret jr_func(JF_EXPR)
            end
          end
        end
      else
        if w < JKW_new
          if w == JKW_import
            jr_next()
            if jr_take(46) != 0
              jr_next()
              if t.u64[J_MOD] == 0
                jr_err(1)
              end
              ret jr_id(ja(JA_mod_meta))
            end
            a = jr_args()
            if t.u64[J_MOD] != 0
              ret jn_new(JN_CALL, 0, jr_id(ja(JA_mod_import)), a)
            end
            ret jn_new(JN_IMPORT, 0, a, 0)
          end
        else
          if w == JKW_new
            jr_next()
            if jr_take(46) != 0
              jr_next()
              ret jr_id(ja(JA_new_target))
            end
            if jr_deeper() != 0
              ret jn_new(JN_ODD, 0, 0, 0)
            end
            if jr_kw(JKW_new) != 0
              a = jr_prim()
            else
              a = jr_post(jr_prim(), 0)
            end
            b = 0
            if jr_is(40) != 0
              b = jr_args()
            end
            t.u64[J_DEEP] = t.u64[J_DEEP] - 1
            ret jn_new(JN_NEW, 0, a, b)
          else
            if w == JKW_super
              jr_next()
              ret jn_new(JN_SUPER, 0, 0, 0)
            end
          end
        end
      end
    else
      if w < JKW_null
        if w < JKW_typeof
          if w == JKW_this
            a = jr_id(v)
            jr_next()
            ret a
          end
        else
          if w == JKW_typeof
            ret jr_unary()
          else
            if w == JKW_void
              ret jr_unary()
            end
          end
        end
      else
        if w < JKW_true
          if w == JKW_null
            a = jn_val(JN_ODD, JV_NULL)
            if w == JKW_true
              jhs(a + 1, JV_TRUE)
            end
            if w == JKW_false
              jhs(a + 1, JV_FALSE)
            end
            jr_next()
            ret a
          end
        else
          if w == JKW_true
            a = jn_val(JN_ODD, JV_NULL)
            if w == JKW_true
              jhs(a + 1, JV_TRUE)
            end
            if w == JKW_false
              jhs(a + 1, JV_FALSE)
            end
            jr_next()
            ret a
          else
            if w == JKW_false
              a = jn_val(JN_ODD, JV_NULL)
              if w == JKW_true
                jhs(a + 1, JV_TRUE)
              end
              if w == JKW_false
                jhs(a + 1, JV_FALSE)
              end
              jr_next()
              ret a
            end
          end
        end
      end
    end
    jr_err(1)
    ret jn_new(JN_ODD, 0, 0, 0)
  end
  if k == JTK_NUM
    a = jn_val(JN_NUM, v)
    jr_next()
    ret a
  end
  if k == JTK_STR
    a = jn_val(JN_STR, v)
    jr_next()
    ret a
  end
  if k == JTK_TPL
    a = jr_template(0)
    ret jn_new(JN_TPL, 0, a, 0)
  end
  if k == JTK_PRIV
    a = jn_val(JN_STR, v)
    jr_next()
    ret a
  end
  if k == JTK_P
    if v == 40
      ret jr_paren()
    end
    if v == 91
      ret jr_array()
    end
    if v == 123
      ret jr_object()
    end
    oc_ = 0
    if v == 47
      oc_ = 1
    end
    if oc_ == 0
      if v == 0x3d2f
        oc_ = 1
      end
    end
    if oc_ != 0
      ret jr_regex()
    end
  end
  jr_err(1)
  ret jn_new(JN_ODD, 0, 0, 0)
endfn

; a sequence (a, b, c) taken apart into a list
fn jr_unseq a:i64 -> i64
  last = 0
  while jnk(a) == JN_SEQ
    b = jnf(a, 1)
    jnfs(b, 4, last)
    last = b
    a = jnf(a, 0)
  end
  jnfs(a, 4, last)
  ret a
endfn

; ( ... ): JN_PAREN. JF_BODY in its flags: only parameters may look like this, so an arrow has to follow
fn jr_paren -> i64
  b = 0
  t = static JPARS
  p = jn_new(JN_PAREN, 0, 0, 0)
  q = t.u64[J_NOIN]
  t.u64[J_NOIN] = 0
  jr_next()
  a = 0
  only = 0
  loop
    if jr_is(41) != 0
      only = 1
      break
    end
    if jr_take(JQ_DOTS) != 0
      b = jr_assign()
      b = jn_new(JN_SPREAD, 0, b, 0)
      only = 1
    else
      b = jr_assign()
    end
    if a != 0
      a = jn_new(JN_SEQ, 0, a, b)
    else
      a = b
    end
    if only != 0
      break
    end
    if jr_take(44) == 0
      break
    end
  end
  jr_want(41)
  t.u64[J_NOIN] = q
  jnfs(p, 0, a)
  if only != 0
    jnfl_or(p, JF_BODY)
  end
  ret p
endfn

fn jr_array -> i64
  a = 0
  t = static JPARS
  p = jn_new(JN_ARR, 0, 0, 0)
  q = t.u64[J_NOIN]
  t.u64[J_NOIN] = 0
  jr_next()
  last = 0
  n = 0
  loop
    if jr_is(93) != 0
      break
    end
    if t.u64[J_ERR] != 0
      break
    end
    if jr_is(44) != 0
      a = jn_new(JN_HOLE, 0, 0, 0)
      jr_next()
    else
      if jr_take(JQ_DOTS) != 0
        a = jr_assign()
        a = jn_new(JN_SPREAD, 0, a, 0)
      else
        a = jr_assign()
      end
      if jr_is(93) == 0
        jr_want(44)
      end
    end
    if last != 0
      jnfs(last, 4, a)
    else
      jnfs(p, 0, a)
    end
    last = a
    n += 1
  end
  jr_want(93)
  jnfs(p, 1, n)
  t.u64[J_NOIN] = q
  ret p
endfn

; the key of a property: a string or number, or [ value ] (then JPF_COMP is set in the node returned as a JN_PROP)
fn jr_key -> i64
  t = static JPARS
  k = t.u64[J_TK]
  v = t.u64[J_TV]
  oc_ = 0
  if k == JTK_ID
    oc_ = 1
  end
  if oc_ == 0
    if k == JTK_STR
      oc_ = 1
    end
  end
  if oc_ == 0
    if k == JTK_PRIV
      oc_ = 1
    end
  end
  if oc_ != 0
    if k == JTK_STR
      v = js_name(v)
    end
    a = jn_val(JN_STR, v)
    jr_next()
    ret jn_new(JN_PROP, 0, a, 0)
  end
  if k == JTK_NUM
    a = jn_val(JN_NUM, v)
    jr_next()
    ret jn_new(JN_PROP, 0, a, 0)
  end
  if jr_take(91) != 0
    a = jr_assign()
    jr_want(93)
    ret jn_new(JN_PROP, JPF_COMP, a, 0)
  end
  jr_err(1)
  ret jn_new(JN_PROP, 0, 0, 0)
endfn

; get, set, async and * before a key: flags of the function << 16 | flags of the property. A word followed by ( , : } = or ; is the key itself
fn jr_mods -> i64
  t = static JPARS
  f = 0
  k = t.u64[J_KW]
  oc_ = 0
  if k == JKW_get
    oc_ = 1
  end
  if oc_ == 0
    if k == JKW_set
      oc_ = 1
    end
  end
  if oc_ == 0
    if k == JKW_async
      oc_ = 1
    end
  end
  if oc_ != 0
    c = jr_ahead(1)
    if c != 40
      if c != 44
        if c != 58
          if c != 125
            if c != 61
              if c != 59
                if k == JKW_async
                  if jr_ahead(0) >= 256
                    ret 0
                  end
                  f = JF_ASYNC << 16
                else
                  if c == 42
                    ret 0
                  else
                    if k == JKW_get
                      f = JPF_GET
                    else
                      f = JPF_SET
                    end
                  end
                end
                jr_next()
              end
            end
          end
        end
      end
    end
  end
  if jr_take(42) != 0
    f = f | (JF_GEN << 16)
  end
  ret f
endfn

fn jr_object -> i64
  b = 0
  a = 0
  t = static JPARS
  p = jn_new(JN_OBJ, 0, 0, 0)
  q = t.u64[J_NOIN]
  t.u64[J_NOIN] = 0
  jr_next()
  last = 0
  loop
    if jr_is(125) != 0
      break
    end
    if t.u64[J_ERR] != 0
      break
    end
    if jr_take(JQ_DOTS) != 0
      b = jr_assign()
      a = jn_new(JN_PROP, JPF_SPREAD, 0, b)
    else
      isid = jr_isname()
      m = jr_mods()
      if m != 0
        isid = 0
      end
      v = t.u64[J_TV]
      a = jr_key()
      if m & 3 != 0
        b = jr_method(JF_GETSET)
        jnfl_or(a, m & 3)
      else
        oc_ = 0
        if jr_is(40) != 0
          oc_ = 1
        end
        if oc_ == 0
          if (m >> 16) != 0
            oc_ = 1
          end
        end
        if oc_ != 0
          b = jr_method(m >> 16)
          jnfl_or(a, JPF_METHOD)
        else
          if jr_take(58) != 0
            b = jr_assign()
          else
            if isid == 0
              jr_err(1)
            end
            b = jr_id(v)
            jnfl_or(a, JPF_SHORT)
            if jr_is(61) != 0
              ; { a = 1 }: only as a pattern
              jr_next()
              c = jr_assign()
              jr_named(c, jp(v))
              b = jn_new(JN_ASSIGN, 1, b, c)
            end
          end
        end
      end
      if (jnfl(a) & JPF_COMP) == 0
        if jnf(a, 0) != 0
          if jnk(jnf(a, 0)) == JN_STR
            jr_named(b, jp(jh(jnf(a, 0) + 1)))
          end
        end
      end
      jnfs(a, 1, b)
    end
    if last != 0
      jnfs(last, 4, a)
    else
      jnfs(p, 0, a)
    end
    last = a
    if jr_is(125) == 0
      jr_want(44)
    end
  end
  jr_want(125)
  t.u64[J_NOIN] = q
  ret p
endfn

fn jr_regex -> i64
  t = static JPARS
  s = static JSB
  i = t.u64[J_TS] + 1
  a = i
  set = 0
  n = t.u64[J_NN]
  loop
    if i >= n
      jr_err(4)
      ret jn_new(JN_ODD, 0, 0, 0)
    end
    c = s[i]
    if c == 10
      jr_err(4)
      ret jn_new(JN_ODD, 0, 0, 0)
    end
    if c == 92
      i += 2
      cont
    end
    if c == 91
      set = 1
    end
    if c == 93
      set = 0
    end
    if c == 47
      if set == 0
        break
      end
    end
    i += 1
  end
  z = i
  i += 1
  while jc_id(s[i]) != 0
    i += 1
  end
  k = z - a
  w = slice s a k
  p = jp(js_utf(w, k))
  f = jp(jr_name(z + 1, i))
  t.u64[J_TE] = i
  r = jn_new(JN_RE, 0, p, f)
  jr_next()
  ret r
endfn

; ---------------------------------------------------------------- functions
; what is around a function is put aside while it is read: three words
fn jr_enter ff:i64 -> i64
  t = static JPARS
  k = jn_new(JN_ODD, t.u64[J_FF], t.u64[J_FS], t.u64[J_SCR])
  jnfs(k, 2, t.u64[J_NOIN])
  t.u64[J_NOIN] = 0
  t.u64[J_FF] = ff
  sc = js_open(1)
  if t.u64[J_MOD] == 1
    t.u64[J_MOD] = sc
  end
  ret k
endfn

fn jr_leave k:i64
  t = static JPARS
  t.u64[J_FF] = jnfl(k)
  t.u64[J_FS] = jnf(k, 0)
  t.u64[J_SCR] = jnf(k, 1)
  t.u64[J_NOIN] = jnf(k, 2)
endfn

fn jr_params f:i64
  a = 0
  t = static JPARS
  jr_want(40)
  last = 0
  plain = JF_SIMPLE
  loop
    if jr_is(41) != 0
      break
    end
    if t.u64[J_ERR] != 0
      break
    end
    if jr_take(JQ_DOTS) != 0
      a = jr_pattern()
      a = jn_new(JN_SPREAD, 0, a, 0)
      plain = 0
    else
      a = jr_pattern()
      if jnk(a) != JN_ID
        plain = 0
      end
      if jr_is(61) != 0
        jr_next()
        b = jr_assign()
        if jnk(a) == JN_ID
          jr_named(b, jnf(a, 0))
        end
        a = jn_new(JN_ASSIGN, 1, a, b)
        plain = 0
      end
    end
    js_bind(a, JVK_PARAM)
    if last != 0
      jnfs(last, 4, a)
    else
      jnfs(f, 1, a)
    end
    last = a
    if jr_take(44) == 0
      break
    end
  end
  jr_want(41)
  jnfl_or(f, plain)
endfn

; the { } of a function
fn jr_body f:i64
  t = static JPARS
  jr_want(123)
  b = jn_new(JN_BLOCK, 0, 0, 0)
  if t.u64[J_TK] == JTK_STR
    v = t.u64[J_TV]
    if js_len(v) == 10
      if js_same(v, ja(JA_use_strict)) != 0
        t.u64[J_FF] = t.u64[J_FF] | JF_STRICT
      end
    end
  end
  jr_list(b, 125)
  if jr_is(125) == 0
    jr_err(1)
  end
  jnfs(f, 2, b)
endfn

; function node f was read from the byte at start to the end of the last token
fn jr_span f:i64 start:i64 -> i64
  jnfs(f, 3, jn_new(JN_ODD, 0, start, jr(J_LAST)))
  ret f
endfn

; function name(..) {..}, from the word function on
fn jr_func ff:i64 -> i64
  start = jr(J_TS)
  ret jr_span(jr_func2(ff), start)
endfn

fn jr_func2 ff:i64 -> i64
  t = static JPARS
  jr_next()
  if jr_take(42) != 0
    ff = ff | JF_GEN
  end
  f = jn_new(JN_FUNC, 0, 0, 0)
  name = 0
  oc_ = 0
  if t.u64[J_TK] == JTK_ID
    if jr_is(40) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    name = t.u64[J_TV]
    jr_next()
    jnfs(f, 0, jp(name))
    if ff & JF_DECL != 0
      v = js_declare(jr(J_FS), name, JVK_FN)
    end
  else
    if (ff & JF_DECL) != 0
      if t.u64[J_ANON] != 0
        name = t.u64[J_ANON]
        jnfs(f, 0, jp(name))
        v = js_declare(jr(J_FS), name, JVK_FN)
      end
    end
  end
  ff = ff | (t.u64[J_FF] & JF_STRICT)
  k = jr_enter(ff)
  jnfs(f, 5, t.u64[J_SCR])
  jr_params(f)
  jr_body(f)
  if name != 0
    if (ff & JF_DECL) == 0
      ; its own name is known inside, unless something else there is called that
      v = js_declare(t.u64[J_FS], name, JVK_SELF)
    end
  end
  jnfl_or(f, t.u64[J_FF])
  jr_leave(k)
  jr_next()
  ret f
endfn

; (..) {..} behind the key of a method
fn jr_method ff:i64 -> i64
  start = jr(J_TS)
  ret jr_span(jr_method2(ff), start)
endfn

fn jr_method2 ff:i64 -> i64
  t = static JPARS
  f = jn_new(JN_FUNC, 0, 0, 0)
  ff = ff | JF_METHOD | (t.u64[J_FF] & JF_STRICT)
  k = jr_enter(ff)
  jnfs(f, 5, t.u64[J_SCR])
  jr_params(f)
  jr_body(f)
  jnfl_or(f, t.u64[J_FF])
  jr_leave(k)
  jr_next()
  ret f
endfn

; a => .., with a read as an expression already
fn jr_arrow a:i64 ff:i64 start:i64 -> i64
  ret jr_span(jr_arrow2(a, ff), start)
endfn

fn jr_arrow2 a:i64 ff:i64 -> i64
  t = static JPARS
  f = jn_new(JN_FUNC, 0, 0, 0)
  ff = ff | JF_ARROW | JF_EXPR | (t.u64[J_FF] & JF_STRICT)
  q = t.u64[J_NOIN]
  k = jr_enter(ff)
  jnfs(f, 5, t.u64[J_SCR])
  if jnk(a) == JN_PAREN
    a = jnf(a, 0)
  end
  if a != 0
    a = jr_unseq(a)
  end
  jnfs(f, 1, a)
  plain = JF_SIMPLE
  while a != 0
    if jnk(a) != JN_ID
      plain = 0
    end
    js_bind(a, JVK_PARAM)
    a = jnf(a, 4)
  end
  jr_next()
  if jr_is(123) != 0
    jr_body(f)
    jnfl_or(f, t.u64[J_FF] | plain)
    jr_leave(k)
    jr_next()
    ret f
  end
  t.u64[J_NOIN] = q
  b = jr_assign()
  jnfs(f, 2, b)
  jnfl_or(f, t.u64[J_FF] | plain | JF_BODY)
  jr_leave(k)
  ret f
endfn

; class name extends x { .. }: a the name inside, b what it extends, c its members, d the name it takes when it has none
fn jr_class expr:i64 -> i64
  start = jr(J_TS)
  p = jr_class2(expr)
  ; what the class reads like is kept with its constructor
  q = jnf(p, 2)
  while q != 0
    if (jnfl(q) & (JPF_BLOCK | JPF_STATIC)) == JPF_BLOCK
      f = jr_span(jnf(q, 1), start)
    end
    q = jnf(q, 4)
  end
  ret p
endfn

fn jr_class2 expr:i64 -> i64
  b = 0
  a = 0
  t = static JPARS
  p = jn_new(JN_CLASS, 0, 0, 0)
  jr_next()
  old = t.u64[J_FF]
  t.u64[J_FF] = old | JF_STRICT
  sc = t.u64[J_SCR]
  oc_ = 0
  if expr == 0
    if t.u64[J_ANON] != 0
      if jr_isname() == 0
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    v = t.u64[J_ANON]
    r = js_declare(sc, v, JVK_CLASS)
    n = js_open(0)
    jnfs(p, 5, n)
    jnfs(p, 0, jr_id(v))
  else
    if jr_isname() != 0
      v = t.u64[J_TV]
      if expr == 0
        r = js_declare(sc, v, JVK_CLASS)
      end
      n = js_open(0)
      jnfs(p, 5, n)
      r = js_declare(n, v, JVK_CONST)
      jnfs(p, 0, jr_id(v))
      jr_next()
    else
      n = js_open(0)
      jnfs(p, 5, n)
    end
  end
  derived = 0
  if jr_kw(JKW_extends) != 0
    jr_next()
    if jr_deeper() != 0
      ret p
    end
    jnfs(p, 1, jr_post(jr_prim(), 1))
    jrs(J_DEEP, jr(J_DEEP) - 1)
    derived = JF_DERIVED
  end
  jr_want(123)
  last = 0
  loop
    if jr_is(125) != 0
      break
    end
    if t.u64[J_ERR] != 0
      break
    end
    if jr_take(59) != 0
      cont
    end
    f = 0
    if jr_kw(JKW_static) != 0
      c = jr_ahead(1)
      if c != 40
        if c != 61
          if c != 59
            if c != 125
              f = JPF_STATIC
              jr_next()
            end
          end
        end
      end
    end
    oc_ = 0
    if f != 0
      if jr_is(123) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ; static { .. }
      a = jn_new(JN_PROP, JPF_STATIC | JPF_BLOCK, 0, 0)
      g = jn_new(JN_FUNC, 0, 0, 0)
      k = jr_enter(JF_METHOD | JF_STRICT | JF_SIMPLE)
      jnfs(g, 5, t.u64[J_SCR])
      jr_body(g)
      jnfl_or(g, t.u64[J_FF])
      jr_leave(k)
      jr_next()
      jnfs(a, 1, g)
    else
      m = jr_mods()
      v = t.u64[J_TV]
      isc = 0
      oc_ = 0
      if t.u64[J_TK] == JTK_ID
        oc_ = 1
      end
      if oc_ == 0
        if t.u64[J_TK] == JTK_STR
          oc_ = 1
        end
      end
      if oc_ != 0
        if f == 0
          if m == 0
            if js_same(v, ja(JA_constructor)) != 0
              isc = 1
            end
          end
        end
      end
      a = jr_key()
      jnfl_or(a, f | (m & 3))
      if jr_is(40) != 0
        g = m >> 16
        if m & 3 != 0
          g = g | JF_GETSET
        end
        if isc != 0
          g = g | JF_CTOR | derived
        end
        b = jr_method(g)
        if isc != 0
          jnfs(p, 3, b)
        end
        jnfl_or(a, JPF_METHOD)
        if isc != 0
          jnfl_or(a, JPF_BLOCK)
        end
      else
        ; a field: its value is worked out as a function of the object being made
        jnfl_or(a, JPF_FIELD)
        b = 0
        if jr_take(61) != 0
          b = jn_new(JN_FUNC, 0, 0, 0)
          k = jr_enter(JF_METHOD | JF_STRICT | JF_SIMPLE | JF_BODY)
          jnfs(b, 5, t.u64[J_SCR])
          c = jr_assign()
          if jnk(jnf(a, 0)) == JN_STR
            if (jnfl(a) & JPF_COMP) == 0
              jr_named(c, jp(jh(jnf(a, 0) + 1)))
            end
          end
          jnfs(b, 2, c)
          jnfl_or(b, t.u64[J_FF])
          jr_leave(k)
        end
        if jr_take(59) == 0
          if t.u64[J_NL] == 0
            if jr_is(125) == 0
              jr_err(1)
            end
          end
        end
      end
      if jnf(a, 0) != 0
        if b != 0
          if (jnfl(a) & (JPF_COMP | JPF_FIELD)) == 0
            if jnk(jnf(a, 0)) == JN_STR
              jr_named(b, jp(jh(jnf(a, 0) + 1)))
            end
          end
        end
      end
      jnfs(a, 1, b)
    end
    if last != 0
      jnfs(last, 4, a)
    else
      jnfs(p, 2, a)
    end
    last = a
  end
  t.u64[J_FF] = old
  t.u64[J_SCR] = sc
  jr_want(125)
  ret p
endfn

; a name, [..] or {..} that is made known
fn jr_pattern -> i64
  t = static JPARS
  if jr_is(91) != 0
    ret jr_array()
  end
  if jr_is(123) != 0
    ret jr_object()
  end
  if jr_isname() != 0
    a = jr_id(t.u64[J_TV])
    jr_next()
    ret a
  end
  jr_err(1)
  ret jn_new(JN_ODD, 0, 0, 0)
endfn

; ---------------------------------------------------------------- statements
fn jr_semi
  t = static JPARS
  if jr_is(59) != 0
    jr_next()
    ret
  end
  oc_ = 0
  if jr_is(125) != 0
    oc_ = 1
  end
  if oc_ == 0
    if t.u64[J_NL] != 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if t.u64[J_TK] == JTK_END
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  jr_err(1)
endfn

; statements up to the sign e (0: the end of the text), as the list of block b
fn jr_list b:i64 e:i64
  t = static JPARS
  last = 0
  loop
    if t.u64[J_ERR] != 0
      ret
    end
    if t.u64[J_TK] == JTK_END
      if e != 0
        jr_err(1)
      end
      ret
    end
    if e != 0
      if jr_is(e) != 0
        ret
      end
    end
    if jnfl(b) & 1 != 0
      oc_ = 0
      if t.u64[J_KW] == JKW_case
        oc_ = 1
      end
      if oc_ == 0
        if t.u64[J_KW] == JKW_default
          oc_ = 1
        end
      end
      if oc_ != 0
        ret
      end
    end
    a = jr_stmt()
    if last != 0
      jnfs(last, 4, a)
    else
      jnfs(b, 0, a)
    end
    last = a
  end
endfn

fn jr_block -> i64
  t = static JPARS
  sc = t.u64[J_SCR]
  b = jn_new(JN_BLOCK, 0, 0, 0)
  jnfs(b, 5, js_open(0))
  jr_want(123)
  jr_list(b, 125)
  jr_want(125)
  t.u64[J_SCR] = sc
  ret b
endfn

; var, let, const: without the ; behind it
fn jr_var kind:i64 -> i64
  t = static JPARS
  p = jn_new(JN_VAR, kind, 0, 0)
  jr_next()
  last = 0
  loop
    a = jr_pattern()
    js_bind(a, kind)
    b = 0
    if jr_take(61) != 0
      b = jr_assign()
      if jnk(a) == JN_ID
        jr_named(b, jnf(a, 0))
      end
    end
    d = jn_new(JN_DECL, kind, a, b)
    if last != 0
      jnfs(last, 4, d)
    else
      jnfs(p, 0, d)
    end
    last = d
    if jr_take(44) == 0
      break
    end
  end
  ret p
endfn

fn jr_stmt -> i64
  t = static JPARS
  if jr_deeper() != 0
    ret jn_new(JN_EMPTY, 0, 0, 0)
  end
  r = jr_stmt2()
  t.u64[J_DEEP] = t.u64[J_DEEP] - 1
  ret r
endfn

fn jr_stmt2 -> i64
  t = static JPARS
  k = t.u64[J_TK]
  if k == JTK_P
    if t.u64[J_TV] == 123
      ret jr_block()
    end
    if t.u64[J_TV] == 59
      jr_next()
      ret jn_new(JN_EMPTY, 0, 0, 0)
    end
  end
  if k == JTK_ID
    k = t.u64[J_KW]
    if k != 0
      if k < JKW_import
        if k < JKW_do
          if k < JKW_const
            if k == JKW_break
              jr_next()
              a = 0
              if t.u64[J_NL] == 0
                if jr_isname() != 0
                  a = jp(t.u64[J_TV])
                  jr_next()
                end
              end
              jr_semi()
              if k == JKW_break
                ret jn_new(JN_BRK, 0, a, 0)
              end
              ret jn_new(JN_CONT, 0, a, 0)
            else
              if k == JKW_class
                ret jr_class(0)
              end
            end
          else
            if k < JKW_continue
              if k == JKW_const
                a = jr_var(JVK_CONST)
                jr_semi()
                ret a
              end
            else
              if k == JKW_continue
                jr_next()
                a = 0
                if t.u64[J_NL] == 0
                  if jr_isname() != 0
                    a = jp(t.u64[J_TV])
                    jr_next()
                  end
                end
                jr_semi()
                if k == JKW_break
                  ret jn_new(JN_BRK, 0, a, 0)
                end
                ret jn_new(JN_CONT, 0, a, 0)
              else
                if k == JKW_debugger
                  jr_next()
                  jr_semi()
                  ret jn_new(JN_EMPTY, 0, 0, 0)
                end
              end
            end
          end
        else
          if k < JKW_for
            if k == JKW_do
              jr_next()
              a = jr_stmt()
              if jr_kw(JKW_while) == 0
                jr_err(1)
              end
              jr_next()
              jr_want(40)
              b = jr_seq()
              jr_want(41)
              c = jr_take(59)
              ret jn_new(JN_DO, 0, a, b)
            else
              if k == JKW_export
                if jm_top() == 0
                  jr_err(6)
                  ret jn_new(JN_EMPTY, 0, 0, 0)
                end
                ret jm_export()
              end
            end
          else
            if k < JKW_function
              if k == JKW_for
                ret jr_for()
              end
            else
              if k == JKW_function
                ret jr_func(JF_DECL)
              else
                if k == JKW_if
                  ret jr_if()
                end
              end
            end
          end
        end
      else
        if k < JKW_var
          if k < JKW_switch
            if k == JKW_import
              c = jr_ahead(1)
              if c != 40
                if c != 46
                  if jm_top() == 0
                    jr_err(6)
                    ret jn_new(JN_EMPTY, 0, 0, 0)
                  end
                  ret jm_import()
                end
              end
            else
              if k == JKW_return
                jr_next()
                a = 0
                if jr_is(59) == 0
                  if jr_is(125) == 0
                    if t.u64[J_NL] == 0
                      if t.u64[J_TK] != JTK_END
                        a = jr_seq()
                      end
                    end
                  end
                end
                jr_semi()
                ret jn_new(JN_RET, 0, a, 0)
              end
            end
          else
            if k < JKW_throw
              if k == JKW_switch
                ret jr_switch()
              end
            else
              if k == JKW_throw
                jr_next()
                a = jr_seq()
                jr_semi()
                ret jn_new(JN_THROW, 0, a, 0)
              else
                if k == JKW_try
                  ret jr_try()
                end
              end
            end
          end
        else
          if k < JKW_with
            if k == JKW_var
              a = jr_var(JVK_VAR)
              jr_semi()
              ret a
            else
              if k == JKW_while
                jr_next()
                jr_want(40)
                a = jr_seq()
                jr_want(41)
                b = jr_stmt()
                ret jn_new(JN_WHILE, 0, a, b)
              end
            end
          else
            if k < JKW_let
              if k == JKW_with
                jr_next()
                if (t.u64[J_FF] & JF_STRICT) != 0
                  jr_err(1)
                end
                jr_want(40)
                a = jr_seq()
                jr_want(41)
                sc = t.u64[J_SCR]
                b = jn_new(JN_BLOCK, 2, 0, 0)
                jnfs(b, 5, js_open(0))
                v = js_name(js_cat(js_one(2), js_str(jint(b))))
                c = js_declare(t.u64[J_SCR], v, JVK_CONST)
                a = jn_new(JN_DECL, 0, jn_new(JN_ID, 0, jp(v), 0), a)
                a = jn_new(JN_VAR, JVK_CONST, a, 0)
                jnfs(b, 0, a)
                jnfs(a, 4, jr_stmt())
                t.u64[J_SCR] = sc
                ret b
              end
            else
              if k == JKW_let
                c = jr_ahead(1)
                oc_ = 0
                if c == 91
                  oc_ = 1
                end
                if oc_ == 0
                  if c == 123
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if jc_id(c) != 0
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if c == 92
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  a = jr_var(JVK_LET)
                  jr_semi()
                  ret a
                end
              else
                if k == JKW_async
                  if jr_isfunc() != 0
                    if jr_ahead(0) < 256
                      jr_next()
                      ret jr_func(JF_DECL | JF_ASYNC)
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
    oc_ = 0
    if k == 0
      oc_ = 1
    end
    if oc_ == 0
      if k > JKW_RESERVED
        oc_ = 1
      end
    end
    if oc_ != 0
      if jr_ahead(1) == 58
        a = jp(t.u64[J_TV])
        jr_next()
        jr_next()
        b = jr_stmt()
        ret jn_new(JN_LABEL, 0, a, b)
      end
    end
  end
  a = jr_seq()
  jr_semi()
  if jnk(a) == JN_PAREN
    if (jnfl(a) & JF_BODY) != 0
      jr_err(1)
    end
  end
  ret jn_new(JN_EXPR, 0, a, 0)
endfn

; if .. else if .. else: a chain, not a depth
fn jr_if -> i64
  t = static JPARS
  first = 0
  last = 0
  loop
    jr_next()
    jr_want(40)
    a = jr_seq()
    jr_want(41)
    b = jr_stmt()
    n = jn_new(JN_IF, 0, a, b)
    if last != 0
      jnfs(last, 2, n)
    else
      first = n
    end
    last = n
    if jr_kw(JKW_else) == 0
      ret first
    end
    jr_next()
    if jr_kw(JKW_if) == 0
      break
    end
  end
  jnfs(last, 2, jr_stmt())
  ret first
endfn

fn jr_for -> i64
  b = 0
  p = 0
  t = static JPARS
  jr_next()
  f = 0
  if jr_kw(JKW_await) != 0
    f = 2
    jr_await()
    jr_next()
  end
  jr_want(40)
  sc = t.u64[J_SCR]
  n = js_open(0)
  a = 0
  t.u64[J_NOIN] = 1
  k = t.u64[J_KW]
  c = jr_ahead(1)
  if k == JKW_var
    a = jr_var(JVK_VAR)
  else
    if k == JKW_const
      a = jr_var(JVK_CONST)
    else
      oc_ = 0
      if k == JKW_let
        if c == 91
          oc_ = 1
        end
      end
      if oc_ == 0
        if k == JKW_let
          if c == 123
            oc_ = 1
          end
        end
      end
      if oc_ == 0
        if k == JKW_let
          if jc_id(c) != 0
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        a = jr_var(JVK_LET)
      else
        if jr_is(59) == 0
          a = jr_seq()
        end
      end
    end
  end
  t.u64[J_NOIN] = 0
  k = t.u64[J_KW]
  oc_ = 0
  if k == JKW_of
    oc_ = 1
  end
  if oc_ == 0
    if k == JKW_in
      oc_ = 1
    end
  end
  if oc_ != 0
    if k == JKW_of
      f = f | 1
    end
    jr_next()
    if f != 0
      b = jr_assign()
    else
      b = jr_seq()
    end
    jr_want(41)
    c = jr_stmt()
    p = jn_new(JN_FORIN, f, a, b)
    jnfs(p, 2, c)
  else
    jr_want(59)
    b = 0
    if jr_is(59) == 0
      b = jr_seq()
    end
    jr_want(59)
    c = 0
    if jr_is(41) == 0
      c = jr_seq()
    end
    jr_want(41)
    d = jr_stmt()
    p = jn_new(JN_FOR, 0, a, b)
    jnfs(p, 2, c)
    jnfs(p, 3, d)
  end
  jnfs(p, 5, n)
  t.u64[J_SCR] = sc
  ret p
endfn

fn jr_try -> i64
  t = static JPARS
  p = jn_new(JN_TRY, 0, 0, 0)
  jr_next()
  jnfs(p, 0, jr_block())
  if jr_kw(JKW_catch) != 0
    jr_next()
    sc = t.u64[J_SCR]
    jnfs(p, 5, js_open(0))
    if jr_take(40) != 0
      a = jr_pattern()
      js_bind(a, JVK_CATCH)
      jnfs(p, 1, a)
      jr_want(41)
    end
    jnfs(p, 2, jr_block())
    t.u64[J_SCR] = sc
  end
  if jr_kw(JKW_finally) != 0
    jr_next()
    jnfs(p, 3, jr_block())
  end
  if jnf(p, 2) == 0
    if jnf(p, 3) == 0
      jr_err(1)
    end
  end
  ret p
endfn

fn jr_switch -> i64
  t = static JPARS
  p = jn_new(JN_SWITCH, 0, 0, 0)
  jr_next()
  jr_want(40)
  jnfs(p, 0, jr_seq())
  jr_want(41)
  jr_want(123)
  sc = t.u64[J_SCR]
  jnfs(p, 5, js_open(0))
  last = 0
  loop
    if jr_is(125) != 0
      break
    end
    if t.u64[J_ERR] != 0
      break
    end
    c = jn_new(JN_CASE, 0, 0, 0)
    if jr_kw(JKW_case) != 0
      jr_next()
      jnfs(c, 0, jr_seq())
    else
      if jr_kw(JKW_default) != 0
        jr_next()
      else
        jr_err(1)
      end
    end
    jr_want(58)
    b = jn_new(JN_BLOCK, 1, 0, 0)
    jr_list(b, 125)
    jnfs(c, 1, b)
    if last != 0
      jnfs(last, 4, c)
    else
      jnfs(p, 1, c)
    end
    last = c
  end
  jr_want(125)
  t.u64[J_SCR] = sc
  ret p
endfn

; ---------------------------------------------------------------- modules
; A module is read as the body of a function* (async, when await stands outside of its functions). Its first turn makes its functions and hands
; out what it exports, its second runs it: so modules that need each other are all made before the first of them runs (apps/page5.js, link).
; The text in JSB is   (function*(X, I, META, IMPORT) {"use strict"; X(E()); yield; ... and behind it   function E() { return {   }}})
; where every export adds a line that reads it, "name": () => name,   and a name that was imported is read from the other module each time
; it is used: I[number of the import].name. X, I, E and the others are names nobody writes (tools/genjs.py, mod_).
; await outside of the functions of a module: it is read again as one that waits
fn jr_await -> i64
  t = static JPARS
  oc_ = 0
  if t.u64[J_MOD] < 2
    oc_ = 1
  end
  if oc_ == 0
    if t.u64[J_FS] != t.u64[J_MOD]
      oc_ = 1
    end
  end
  if oc_ == 0
    if (t.u64[J_FF] & JF_ASYNC) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  t.u64[J_TLA] = 1
  jr_err(1)
  ret 0
endfn

; is this a place where import and export may stand
fn jm_top -> i64
  t = static JPARS
  oc_ = 0
  if t.u64[J_MOD] == 0
    oc_ = 1
  end
  if oc_ == 0
    if t.u64[J_SCR] != t.u64[J_FS]
      oc_ = 1
    end
  end
  if oc_ == 0
    if t.u64[J_FS] != t.u64[J_MOD]
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret 1
endfn

; the word w (as, from) is next and is taken
fn jm_word w:i64 -> i64
  t = static JPARS
  if t.u64[J_TK] != JTK_ID
    ret 0
  end
  if js_same(t.u64[J_TV], ja(w)) == 0
    ret 0
  end
  jr_next()
  ret 1
endfn

; a name as another module sees it: any word or a string
fn jm_name -> i64
  t = static JPARS
  v = t.u64[J_TV]
  if t.u64[J_TK] != JTK_ID
    if t.u64[J_TK] != JTK_STR
      jr_err(1)
      ret jgl(JR_EMPTY)
    end
  end
  jr_next()
  ret js_key(v)
endfn

; name is known here as what module number k calls key (0: all of that module)
fn jm_known name:i64 k:i64 key:i64
  v = js_declare(jr(J_SCR), name, JVK_CONST)
  if jnfl(v) & JVF_IMP != 0
    jr_err(1)
  end
  jnfl_or(v, JVF_IMP)
  a = jn_val(JN_NUM, jint(k))
  jnfs(v, 2, a)
  if key != 0
    jhs(a + 2, key)
  else
    jhs(a + 2, JV_UNDEF)
  end
endfn

; from "module": it is number k, its row for the loader is l
fn jm_from l:i64
  t = static JPARS
  if t.u64[J_TK] != JTK_STR
    jr_err(1)
    ret
  end
  jhs(jp(jh(jp(l) + JO_ELEMS)) + 1, t.u64[J_TV])
  jr_next()
  oc_ = 0
  if jr_kw(JKW_with) != 0
    oc_ = 1
  end
  if oc_ == 0
    if jm_word(JA_assert) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    if jr_kw(JKW_with) != 0
      jr_next()
    end
    jr_want(123)
    loop
      if jr_is(125) != 0
        break
      end
      if t.u64[J_ERR] != 0
        break
      end
      jr_next()
    end
    jr_want(125)
  end
  jr_semi()
endfn

; a row for the loader: the module's name, 1 when all it exports is exported here too, then the names that must be there
fn jm_row -> i64
  l = ja_new(0)
  ja_push(l, jgl(JR_EMPTY))
  ja_push(l, JV_INT0)
  ja_push(jgl(JR_MODS), l)
  jrs(J_MODN, jr(J_MODN) + 1)
  ret l
endfn

fn jm_import -> i64
  t = static JPARS
  jr_next()
  k = t.u64[J_MODN]
  l = jm_row()
  if t.u64[J_TK] != JTK_STR
    more = 1
    if jr_isname() != 0
      jm_known(t.u64[J_TV], k, ja(JA_default))
      ja_push(l, ja(JA_default))
      jr_next()
      more = jr_take(44)
    end
    if more != 0
      if jr_take(42) != 0
        if jm_word(JA_as) == 0
          jr_err(1)
        end
        if jr_isname() == 0
          jr_err(1)
          ret jn_new(JN_EMPTY, 0, 0, 0)
        end
        jm_known(t.u64[J_TV], k, 0)
        jr_next()
      else
        jr_want(123)
        loop
          if jr_is(125) != 0
            break
          end
          if t.u64[J_ERR] != 0
            break
          end
          v = t.u64[J_TV]
          plain = jr_isname()
          a = jm_name()
          if jm_word(JA_as) != 0
            v = t.u64[J_TV]
            plain = jr_isname()
            jr_next()
          end
          if plain == 0
            jr_err(1)
            break
          end
          jm_known(v, k, a)
          ja_push(l, a)
          if jr_take(44) == 0
            break
          end
        end
        jr_want(125)
      end
    end
    if jm_word(JA_from) == 0
      jr_err(1)
    end
  end
  jm_from(l)
  ret jn_new(JN_EMPTY, 0, 0, 0)
endfn

; the row "name": () => .. behind the module's text: value v of this module, or of module number k what it calls v (UNDEF: all of it)
fn jm_out name:i64 v:i64 k:i64
  j = 0
  b = static JSB
  i = jr(J_TAIL)
  if i + js_len(name) * 3 + 200 > JSB_MAX
    jr_err(2)
    ret
  end
  if v != JV_UNDEF
    if i + js_len(name) * 3 + js_len(v) * 3 + 200 > JSB_MAX
      jr_err(2)
      ret
    end
  end
  b[i] = 34
  e = js_tobuf(name, i + 1)
  a1_ = i + 1
  for j a1_ e
    oc_ = 0
    if b[j] == 34
      oc_ = 1
    end
    if oc_ == 0
      if b[j] == 92
        oc_ = 1
      end
    end
    if oc_ == 0
      if b[j] == 10
        oc_ = 1
      end
    end
    if oc_ == 0
      if b[j] == 13
        oc_ = 1
      end
    end
    if oc_ != 0
      jr_err(1)
      ret
    end
  end
  b[e] = 34
  e = js_tobuf(ja(JA_mod_row), e + 1)
  if k >= 0
    e = js_tobuf(ja(JA_mod_all), e)
    b[e] = 91
    e = js_tobuf(js_str(jint(k)), e + 1)
    b[e] = 93
    e += 1
    if v != JV_UNDEF
      b[e] = 91
      b[e + 1] = 34
      i = e + 2
      e = js_tobuf(v, i)
      for j i e
        oc_ = 0
        if b[j] == 34
          oc_ = 1
        end
        if oc_ == 0
          if b[j] == 92
            oc_ = 1
          end
        end
        if oc_ == 0
          if b[j] == 10
            oc_ = 1
          end
        end
        if oc_ == 0
          if b[j] == 13
            oc_ = 1
          end
        end
        if oc_ != 0
          jr_err(1)
          ret
        end
      end
      b[e] = 34
      b[e + 1] = 93
      e += 2
    end
  else
    e = js_tobuf(v, e)
  end
  b[e] = 44
  jrs(J_TAIL, e + 1)
  e = js_tobuf(ja(JA_mod_end), e + 1)
  a2_ = e + 16
  for j e a2_
    b[j] = 0
  end
  jrs(J_NN, e)
endfn

; every name in pattern p is exported as it is called
fn jm_outs p:i64
  if p == 0
    ret
  end
  k = jnk(p)
  if k == JN_ID
    jm_out(jsv(jnf(p, 0)), jsv(jnf(p, 0)), -1)
    ret
  end
  oc_ = 0
  if k == JN_ASSIGN
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_SPREAD
      oc_ = 1
    end
  end
  if oc_ != 0
    jm_outs(jnf(p, 0))
    ret
  end
  oc_ = 0
  if k == JN_ARR
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_OBJ
      oc_ = 1
    end
  end
  if oc_ != 0
    q = jnf(p, 0)
    while q != 0
      if jnk(q) == JN_PROP
        jm_outs(jnf(q, 1))
      else
        jm_outs(q)
      end
      q = jnf(q, 4)
    end
  end
endfn

fn jm_export -> i64
  a = 0
  t = static JPARS
  none = jn_new(JN_EMPTY, 0, 0, 0)
  jr_next()
  if jr_take(42) != 0
    k = t.u64[J_MODN]
    l = jm_row()
    if jm_word(JA_as) != 0
      jm_out(jm_name(), JV_UNDEF, k)
    else
      ja_set1(l)
    end
    if jm_word(JA_from) == 0
      jr_err(1)
    end
    jm_from(l)
    ret none
  end
  if jr_take(123) != 0
    names = ja_new(0)
    js_push(names)
    loop
      if jr_is(125) != 0
        break
      end
      if t.u64[J_ERR] != 0
        break
      end
      a = jm_name()
      b = a
      if jm_word(JA_as) != 0
        b = jm_name()
      end
      ja_push(names, a)
      ja_push(names, b)
      if jr_take(44) == 0
        break
      end
    end
    jr_want(125)
    m = ja_len(names)
    i = 0
    if jm_word(JA_from) != 0
      k = t.u64[J_MODN]
      l = jm_row()
      while i < m
        ja_push(l, jl_get(names, i))
        jm_out(jl_get(names, i + 1), jl_get(names, i), k)
        i += 2
      end
      js_drop(1)
      jm_from(l)
      ret none
    end
    while i < m
      jm_out(jl_get(names, i + 1), jl_get(names, i), -1)
      i += 2
    end
    js_drop(1)
    jr_semi()
    ret none
  end
  if jr_kw(JKW_default) != 0
    jr_next()
    d = ja(JA_mod_default)
    k = t.u64[J_KW]
    oc_ = 0
    if k == JKW_function
      oc_ = 1
    end
    if oc_ == 0
      if k == JKW_class
        oc_ = 1
      end
    end
    if oc_ == 0
      if k == JKW_async
        if jr_isfunc() != 0
          if jr_ahead(0) < 256
            oc_ = 1
          end
        end
      end
    end
    if oc_ != 0
      t.u64[J_ANON] = d
      if k == JKW_class
        a = jr_class(0)
      else
        ff = JF_DECL
        if k == JKW_async
          jr_next()
          ff = ff | JF_ASYNC
        end
        a = jr_func(ff)
      end
      t.u64[J_ANON] = 0
      n = jnf(a, 0)
      if k == JKW_class
        n = jnf(n, 0)
      end
      jm_out(ja(JA_default), jsv(n), -1)
      ret a
    end
    b = jr_assign()
    jr_named(b, jp(ja(JA_default)))
    jr_semi()
    a = jr_id(d)
    js_bind(a, JVK_CONST)
    jm_out(ja(JA_default), d, -1)
    ret jn_new(JN_VAR, JVK_CONST, jn_new(JN_DECL, JVK_CONST, a, b), 0)
  end
  a = jr_stmt()
  k = jnk(a)
  if k == JN_VAR
    q = jnf(a, 0)
    while q != 0
      jm_outs(jnf(q, 0))
      q = jnf(q, 4)
    end
  else
    if k == JN_FUNC
      jm_out(jsv(jnf(a, 0)), jsv(jnf(a, 0)), -1)
    else
      if k == JN_CLASS
        jm_outs(jnf(a, 0))
      else
        jr_err(1)
      end
    end
  end
  ret a
endfn

fn ja_set1 l:i64
  x = jl_set(l, 1, jint(1))
endfn

; the n bytes in JSB: the tree of a whole script (a function without parameters), 0 when it cannot be read (J_ERR, J_EPOS)
fn jr_script n:i64 ff:i64 -> i64
  i = 0
  t = static JPARS
  s = static JSB
  tail = t.u64[J_TAIL]
  mod = t.u64[J_MOD]
  for i 0 J_LAST
    t.u64[i] = 0
  end
  t.u64[J_TAIL] = tail
  t.u64[J_MOD] = mod
  a1_ = n + 16
  for i n a1_
    s[i] = 0
  end
  t.u64[J_NN] = n
  if s[0] == 35
    if s[1] == 33
      i = 0
      while i < n
        if s[i] == 10
          break
        end
        i += 1
      end
      t.u64[J_TE] = i
    end
  end
  f = jn_new(JN_FUNC, ff | JF_SIMPLE, 0, 0)
  t.u64[J_FF] = ff
  jnfs(f, 5, js_open(1))
  jr_next()
  if t.u64[J_TK] == JTK_STR
    if js_same(t.u64[J_TV], ja(JA_use_strict)) != 0
      t.u64[J_FF] = ff | JF_STRICT
    end
  end
  b = jn_new(JN_BLOCK, 0, 0, 0)
  jr_list(b, 0)
  jnfs(f, 2, b)
  jnfl_or(f, t.u64[J_FF])
  t.u64[J_MOD] = 0
  if t.u64[J_ERR] != 0
    ret 0
  end
  ret f
endfn
