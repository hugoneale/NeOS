; apps/jsrun.p: running what apps/jsmake.p made, for the browser: calls, properties, the conversions between kinds of values, errors, functions
; that wait (generators, async) and promises. A function called from a script gets a frame here and no depth of this program's own stack;
; only what the built-in functions call back does, and that is counted (JG_DEPTH).
; On the stack a call is: the function, this, the arguments, and then (from the arguments on) the names and values of the function.
static JFR 1179648
const JFR_N 9000
static JTR 65536
const JTR_N 8000
static JAV 16384
const JF_FN 0
const JF_PC 1
const JF_BP 2
const JF_INFO 3
const JF_NEWT 4
const JF_TR 5
const JF_CO 6
const JF_HOW 7
; how a frame came about: by new; from a built-in function, which waits for it; goes on after a yield or await
const JFH_NEW 1
const JFH_ENTRY 2
const JFH_AGAIN 4
; a property that was not written: why (jx_missed)
const JG_MISS 9
const JG_FP 10
const JG_TR 11
const JG_DEPTH 12
const JG_FUEL 13
const JG_CALLEE 14
const JG_NEWT 15
; values the collector starts from
const JR_EMPTY 16
const JR_GLOBAL 17
const JR_LEX 18
const JR_OBJECT 19
const JR_FUNCTION 20
const JR_ARRAY 21
const JR_STRING 22
const JR_NUMBER 23
const JR_BOOLEAN 24
const JR_SYMBOL 25
const JR_ERROR 26
const JR_TYPEERR 27
const JR_RANGEERR 28
const JR_REFERR 29
const JR_SYNERR 30
const JR_DATE 31
const JR_REGEXP 32
const JR_MAP 33
const JR_SET 34
const JR_PROMISE 35
const JR_GENPROTO 36
const JR_ITERPROTO 37
const JR_AGENPROTO 38
const JR_ARRITER 39
const JR_SYMITER 40
const JR_SYMAITER 41
const JR_SYMHAS 42
const JR_SYMTAG 43
const JR_SYMPRIM 44
const JR_SYMSPEC 45
const JR_ARRVALUES 46
const JR_JOBS 47
const JR_RES 48
const JR_RETV 49
const JR_SYMREG 50
const JR_SRC 81
; what import(..) calls, and what the module being read needs of others
const JR_IMPORT 82
const JR_MODS 83
const JR_BIGINT 84
; how many functions of the engine may stand inside each other: each takes some of the program's stack (kernel/proc.p, sys_room makes it 1 MiB)
const JX_DEEP 1600
const JR_SYMSPREAD 72
const JR_SYMUNSCOP 73
const JR_SYMMATCH 74
const JR_SYMMATCHA 75
const JR_SYMREPL 76
const JR_SYMSEARCH 77
const JR_SYMSPLIT 78
const JR_SYMDISP 79
const JR_SYMDISPA 80
const JR_BUFFER 51
const JR_TYPED 52
const JR_WEAKMAP 53
const JR_WEAKSET 54
const JR_WEAKREF 55
const JR_URIERR 56
const JR_EVALERR 57
const JR_AGGERR 58
const JR_HOLD 59
const JR_WINDOW 60
const JR_REJECT 61
const JR_LASTRE 62
const JR_ASYNCFN 63
; what a generator throws at itself to run its finally parts on the way out
const JV_LEAVE 0xFFFC000000000006

fn ja k:i64 -> i64
  a = static JAV
  ret a.u64[k]
endfn

fn jx_roots
  jd_roots()
  a = static JAV
  for i 0 2048
    jm_value(a.u64[i])
  end
  g = static JG
  f = static JFR
  n = g.u64[JG_FP] * 16
  k = 0
  while k < n
    jm_value(f.u64[k])
    jm_value(f.u64[k + JF_NEWT])
    jm_value(f.u64[k + JF_CO])
    jm_push(f.u64[k + JF_INFO])
    k += 16
  end
endfn

fn js_st i:i64 -> i64
  s = static JST
  ret s.u64[i]
endfn

fn js_push v:i64
  s = static JST
  g = static JG
  k = g.u64[JG_SP]
  if k >= JST_N - 8
    g.u64[JG_DEAD] = 1
    ret
  end
  s.u64[k] = v
  g.u64[JG_SP] = k + 1
endfn

fn js_drop n:i64
  g = static JG
  g.u64[JG_SP] = g.u64[JG_SP] - n
endfn

; ---------------------------------------------------------------- errors
fn js_throw v:i64 -> i64
  jgs(JG_EXC, v)
  ret JV_EXC
endfn

fn jx_error proto:i64 msg:i64 -> i64
  e = jo_new(JC_ERROR, proto)
  jo_def(e, ja(JA_message), msg, JP_W | JP_C)
  jx_stack(e, msg)
  ret e
endfn

; where it happened: the names of the functions that were running
fn jx_stack e:i64 msg:i64
  h = static JH
  f = static JFR
  s = js_cat(js_get(e, ja(JA_name)), js_cat(ja(JA_msg_colon), msg))
  if (s >> 48) != JT_STR
    ret
  end
  n = jgl(JG_FP)
  c = 0
  loop
    if n <= 0
      break
    end
    if c >= 12
      break
    end
    n -= 1
    s = js_cat(s, ja(JA_msg_at))
    nm = h.u64[f.u64[n * 16 + JF_INFO] + JI_NAME]
    if js_len(nm) == 0
      nm = ja(JA_anonymous)
    end
    s = js_cat(s, nm)
    c += 1
  end
  jo_def(e, ja(JA_stack), s, JP_W | JP_C)
endfn

; an error of a built-in kind: text a, what the value v looks like (JV_HOLE: nothing), text b (atoms, 0 none)
fn js_fail proto:i64 a:i64 v:i64 b:i64 -> i64
  m = jgl(JR_EMPTY)
  if a != 0
    m = ja(a)
  end
  if v != JV_HOLE
    m = js_cat(m, jx_show(v))
  end
  if b != 0
    m = js_cat(m, ja(b))
  end
  ret js_throw(jx_error(jgl(proto), m))
endfn

fn js_type a:i64 v:i64 b:i64 -> i64
  ret js_fail(JR_TYPEERR, a, v, b)
endfn

; a value in words for a message, without asking the script
fn jx_show v:i64 -> i64
  t = v >> 48
  if t == JT_STR
    if js_len(v) > 60
      ret js_sub(v, 0, 60)
    end
    ret v
  end
  if t == JT_SYM
    ret ja(JA_Symbol)
  end
  if t == JT_OBJ
    c = jo_cls(v)
    oc_ = 0
    if c == JC_FUNC
      oc_ = 1
    end
    if oc_ == 0
      if c == JC_NATIVE
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == JC_BOUND
        oc_ = 1
      end
    end
    if oc_ != 0
      ret js_fname(v)
    end
    ret ja(JA_msg_object)
  end
  ret js_str(v)
endfn

fn js_fname v:i64 -> i64
  h = static JH
  if jo_cls(v) == JC_FUNC
    ret h.u64[(h.u64[jp(v) + JO_A] & 0xffffffff) + JI_NAME]
  end
  r = js_own(v, ja(JA_name))
  if (r >> 48) == JT_STR
    ret r
  end
  ret jgl(JR_EMPTY)
endfn

; ---------------------------------------------------------------- conversions
fn js_true v:i64 -> i64
  if v == JV_TRUE
    ret 1
  end
  t = v >> 48
  if t == JT_ODD
    ret 0
  end
  if t == JT_INT
    if v == JV_INT0
      ret 0
    end
    ret 1
  end
  if t == JT_STR
    if js_len(v) != 0
      ret 1
    end
    ret 0
  end
  if t == JT_BIG
    ret jq_n(jp(v))
  end
  if t >= JT_OBJ
    ret 1
  end
  oc_ = 0
  if v == JV_NZERO
    oc_ = 1
  end
  if oc_ == 0
    if v == JV_NAN
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret 1
endfn

fn js_callable v:i64 -> i64
  if (v >> 48) != JT_OBJ
    ret 0
  end
  c = jo_cls(v)
  oc_ = 0
  if c == JC_FUNC
    oc_ = 1
  end
  if oc_ == 0
    if c == JC_NATIVE
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_BOUND
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  if c == JC_PROXY
    ret js_callable(jh(jp(v) + JO_A))
  end
  ret 0
endfn

; an object as a plain value. hint 0 none, 1 number, 2 string
fn js_prim v:i64 hint:i64 -> i64
  if (v >> 48) != JT_OBJ
    ret v
  end
  f = js_get(v, jgl(JR_SYMPRIM))
  if f == JV_EXC
    ret f
  end
  if js_callable(f) != 0
    n = JA_default
    if hint == 1
      n = JA_number
    end
    if hint == 2
      n = JA_string
    end
    r = js_call1(f, v, ja(n))
    if r == JV_EXC
      ret r
    end
    if (r >> 48) != JT_OBJ
      ret r
    end
    ret js_type(JA_msg_noprim, JV_HOLE, 0)
  end
  a = JA_valueOf
  b = JA_toString
  oc_ = 0
  if hint == 2
    oc_ = 1
  end
  if oc_ == 0
    if hint == 0
      if jo_cls(v) == JC_DATE
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    a = JA_toString
    b = JA_valueOf
  end
  for i 0 2
    f = js_get(v, ja(a))
    if f == JV_EXC
      ret f
    end
    if js_callable(f) != 0
      r = js_call0(f, v)
      if (r >> 48) != JT_OBJ
        ret r
      end
    end
    a = b
  end
  ret js_type(JA_msg_noprim, JV_HOLE, 0)
endfn

fn js_num v:i64 -> i64
  t = v >> 48
  if t < JT_OBJ
    ret v
  end
  if t == JT_ODD
    oc_ = 0
    if v == JV_NULL
      oc_ = 1
    end
    if oc_ == 0
      if v == JV_FALSE
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JV_INT0
    end
    if v == JV_TRUE
      ret jint(1)
    end
    ret JV_NAN
  end
  if t == JT_STR
    ret js_strnum(v)
  end
  if t == JT_SYM
    ret js_type(JA_msg_symnum, JV_HOLE, 0)
  end
  if t == JT_BIG
    ret js_type(JA_msg_bignum, JV_HOLE, 0)
  end
  v = js_prim(v, 1)
  if v == JV_EXC
    ret v
  end
  ret js_num(v)
endfn

fn jc_white c:i64 -> i64
  oc_ = 0
  if c == 32
    oc_ = 1
  end
  if oc_ == 0
    if c >= 9
      if c <= 13
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if c == 160
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0xfeff
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x2028
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x2029
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 0x3000
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= 0x2000
      if c <= 0x200a
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

; text as a number: all of it has to be one
fn js_strnum v:i64 -> i64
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
    ret JV_INT0
  end
  c = js_ch(p, a)
  if c == 48
    if n - a > 2
      b = js_ch(p, a + 1) | 32
      base = 0
      if b == 120
        base = 16
      end
      if b == 111
        base = 8
      end
      if b == 98
        base = 2
      end
      if base != 0
        r = JV_INT0
        a += 2
        while a < n
          d = jc_hex(js_ch(p, a))
          oc_ = 0
          if d < 0
            oc_ = 1
          end
          if oc_ == 0
            if d >= base
              oc_ = 1
            end
          end
          if oc_ != 0
            ret JV_NAN
          end
          r = jn_add(jn_mul(r, jint(base)), jint(d))
          a += 1
        end
        ret r
      end
    end
  end
  neg = 0
  if c == 45
    neg = 1
    a += 1
  end
  if c == 43
    a += 1
  end
  if a == n
    ret JV_NAN
  end
  if js_ch(p, a) == 73
    if n - a == 8
      if js_same(js_sub(v, a, n), ja(JA_Infinity)) != 0
        if neg != 0
          ret JV_NINF
        end
        ret JV_INF
      end
    end
    ret JV_NAN
  end
  k = jx_nbuf(p, a, n)
  if k < 0
    ret JV_NAN
  end
  t = static JNB
  w = slice t 0 k
  q = jx_decimal(w)
  if q != k
    ret JV_NAN
  end
  g = static JDX
  if neg != 0
    ret jn_neg(g.u64[3])
  end
  ret g.u64[3]
endfn

; signs a to n of a piece as bytes in JNB; -1 when one cannot be part of a number
fn jx_nbuf p:i64 a:i64 n:i64 -> i64
  t = static JNB
  k = 0
  loop
    if a >= n
      break
    end
    if k >= 1300
      break
    end
    c = js_ch(p, a)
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
      ret -1
    end
    t[k] = c
    k += 1
    a += 1
  end
  ret k
endfn

fn js_str v:i64 -> i64
  t = v >> 48
  if t == JT_STR
    ret v
  end
  if t < JT_OBJ
    if v == JV_INT0
      ret ja(JA_zero)
    end
    ret js_nb(jn_text(v))
  end
  if t == JT_ODD
    if v == JV_NULL
      ret ja(JA_null)
    end
    if v == JV_TRUE
      ret ja(JA_true)
    end
    if v == JV_FALSE
      ret ja(JA_false)
    end
    ret ja(JA_undefined)
  end
  if t == JT_SYM
    ret js_type(JA_msg_symstr, JV_HOLE, 0)
  end
  if t == JT_BIG
    ret jq_text(v, 10)
  end
  v = js_prim(v, 2)
  if v == JV_EXC
    ret v
  end
  ret js_str(v)
endfn

; the key of a property from any value
fn js_pkey v:i64 -> i64
  t = v >> 48
  if t == JT_INT
    i = jival(v)
    if i >= 0
      if i < 0xffffffff
        ret v
      end
    end
  end
  if t == JT_STR
    ret js_key(v)
  end
  if t == JT_SYM
    ret v
  end
  if t == JT_OBJ
    v = js_prim(v, 2)
    if v == JV_EXC
      ret v
    end
    if (v >> 48) == JT_SYM
      ret v
    end
  end
  v = js_str(v)
  if v == JV_EXC
    ret v
  end
  ret js_key(v)
endfn

; the key back as a string (or symbol)
fn js_keystr k:i64 -> i64
  if (k >> 48) == JT_INT
    ret js_str(k)
  end
  ret k
endfn

fn js_typeof v:i64 -> i64
  t = v >> 48
  if t < JT_OBJ
    ret ja(JA_number)
  end
  if t == JT_STR
    ret ja(JA_string)
  end
  if t == JT_SYM
    ret ja(JA_symbol)
  end
  if t == JT_BIG
    ret ja(JA_bigint)
  end
  if t == JT_OBJ
    if js_callable(v) != 0
      ret ja(JA_function)
    end
    ret ja(JA_object)
  end
  if v == JV_UNDEF
    ret ja(JA_undefined)
  end
  if v == JV_NULL
    ret ja(JA_object)
  end
  if v == JV_HOLE
    ret ja(JA_undefined)
  end
  ret ja(JA_boolean)
endfn

; a value as an object: the thing itself, or a box around it
fn js_obj v:i64 -> i64
  o = 0
  t = v >> 48
  if t == JT_OBJ
    ret v
  end
  oc_ = 0
  if v == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if v == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_type(JA_msg_toobj, JV_HOLE, 0)
  end
  if t == JT_STR
    o = jo_new(JC_STRING, jgl(JR_STRING))
  else
    if t == JT_SYM
      o = jo_new(JC_SYMBOL, jgl(JR_SYMBOL))
    else
      if t == JT_BIG
        o = jo_new(JC_NUM, jgl(JR_BIGINT))
      else
        if t == JT_ODD
          o = jo_new(JC_BOOL, jgl(JR_BOOLEAN))
        else
          o = jo_new(JC_NUM, jgl(JR_NUMBER))
        end
      end
    end
  end
  jhs(jp(o) + JO_A, v)
  ret o
endfn

fn js_seq a:i64 b:i64 -> i64
  if a == b
    if a == JV_NAN
      ret 0
    end
    ret 1
  end
  t = a >> 48
  if t == JT_STR
    if (b >> 48) == JT_STR
      ret js_same(a, b)
    end
  end
  if t < JT_OBJ
    if (b >> 48) < JT_OBJ
      ret jn_eq(a, b)
    end
  end
  if t == JT_BIG
    if (b >> 48) == JT_BIG
      if jq_cmp(a, b) == 0
        ret 1
      end
    end
  end
  ret 0
endfn

; ==: 1, 0 or JV_EXC
fn js_eq a:i64 b:i64 -> i64
  ta = a >> 48
  tb = b >> 48
  if ta < JT_INT
    ta = JT_INT
  end
  if tb < JT_INT
    tb = JT_INT
  end
  if ta == tb
    if ta != JT_ODD
      ret js_seq(a, b)
    end
  end
  ua = 0
  ub = 0
  oc_ = 0
  if a == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if a == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    ua = 1
  end
  oc_ = 0
  if b == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if b == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    ub = 1
  end
  if ua | ub != 0
    ret ua & ub
  end
  if a == b
    ret 1
  end
  if ta == JT_OBJ
    if tb == JT_OBJ
      ret 0
    end
  end
  if ta == JT_OBJ
    a = js_prim(a, 0)
    if a == JV_EXC
      ret a
    end
    ret js_eq(a, b)
  end
  if tb == JT_OBJ
    b = js_prim(b, 0)
    if b == JV_EXC
      ret b
    end
    ret js_eq(a, b)
  end
  oc_ = 0
  if ta == JT_SYM
    oc_ = 1
  end
  if oc_ == 0
    if tb == JT_SYM
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  oc_ = 0
  if ta == JT_BIG
    oc_ = 1
  end
  if oc_ == 0
    if tb == JT_BIG
      oc_ = 1
    end
  end
  if oc_ != 0
    if jq_any(a, b) == 0
      ret 1
    end
    ret 0
  end
  ret jn_eq(js_num(a), js_num(b))
endfn

; a < b: 1, 0, -1 (one is no number) or JV_EXC. first 1: b is asked for its value first
fn js_less a:i64 b:i64 first:i64 -> i64
  if first != 0
    b = js_prim(b, 1)
    if b == JV_EXC
      ret b
    end
  end
  a = js_prim(a, 1)
  if a == JV_EXC
    ret a
  end
  b = js_prim(b, 1)
  if b == JV_EXC
    ret b
  end
  if (a >> 48) == JT_STR
    if (b >> 48) == JT_STR
      if js_cmp(a, b) < 0
        ret 1
      end
      ret 0
    end
  end
  oc_ = 0
  if (a >> 48) == JT_BIG
    if (a >> 48) != JT_SYM
      if (b >> 48) != JT_SYM
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if (b >> 48) == JT_BIG
      if (a >> 48) != JT_SYM
        if (b >> 48) != JT_SYM
          oc_ = 1
        end
      end
    end
  end
  if oc_ != 0
    c = jq_any(a, b)
    oc_ = 0
    if c == 2
      oc_ = 1
    end
    if oc_ == 0
      if c == -2
        oc_ = 1
      end
    end
    if oc_ != 0
      ret -1
    end
    if c < 0
      ret 1
    end
    ret 0
  end
  a = js_num(a)
  if a == JV_EXC
    ret a
  end
  b = js_num(b)
  if b == JV_EXC
    ret b
  end
  ret jn_lt(a, b)
endfn

; +, when not both are whole numbers. The two stay where the collector sees them
fn js_plus a:i64 b:i64 -> i64
  a = js_prim(a, 0)
  if a == JV_EXC
    ret a
  end
  js_push(a)
  b = js_prim(b, 0)
  js_drop(1)
  if b == JV_EXC
    ret b
  end
  oc_ = 0
  if (a >> 48) == JT_STR
    oc_ = 1
  end
  if oc_ == 0
    if (b >> 48) == JT_STR
      oc_ = 1
    end
  end
  if oc_ != 0
    a = js_str(a)
    if a == JV_EXC
      ret a
    end
    b = js_str(b)
    if b == JV_EXC
      ret b
    end
    ret js_cat(a, b)
  end
  oc_ = 0
  if (a >> 48) == JT_BIG
    oc_ = 1
  end
  if oc_ == 0
    if (b >> 48) == JT_BIG
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jq_op(JB_ADD, a, b)
  end
  a = js_num(a)
  if a == JV_EXC
    ret a
  end
  b = js_num(b)
  if b == JV_EXC
    ret b
  end
  ret jn_add(a, b)
endfn

; the operators on two numbers
fn js_arith op:i64 a:i64 b:i64 -> i64
  a = js_numeric(a)
  if a == JV_EXC
    ret a
  end
  b = js_numeric(b)
  if b == JV_EXC
    ret b
  end
  oc_ = 0
  if (a >> 48) == JT_BIG
    oc_ = 1
  end
  if oc_ == 0
    if (b >> 48) == JT_BIG
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jq_op(op, a, b)
  end
  if op < JB_AND
    if op < JB_DIV
      if op == JB_SUB
        ret jn_sub(a, b)
      else
        if op == JB_MUL
          ret jn_mul(a, b)
        end
      end
    else
      if op < JB_MOD
        if op == JB_DIV
          ret jn_div(a, b)
        end
      else
        if op == JB_MOD
          ret jn_mod(a, b)
        else
          if op == JB_EXP
            ret jf_val(jm_pow(jn_d(a), jn_d(b)))
          end
        end
      end
    end
  else
    if op < JB_SHL
      if op < JB_OR
        if op == JB_AND
          ret jint(sar((jn_u32(a) & jn_u32(b)) << 32, 32))
        end
      else
        if op == JB_OR
          ret jint(sar((jn_u32(a) | jn_u32(b)) << 32, 32))
        else
          if op == JB_XOR
            ret jint(sar((jn_u32(a) ^ jn_u32(b)) << 32, 32))
          end
        end
      end
    else
      if op < JB_SHR
        if op == JB_SHL
          ret jint(sar((jn_u32(a) << (jn_u32(b) & 31)) << 32, 32))
        end
      else
        if op == JB_SHR
          ret jint(sar(jn_i32(a), jn_u32(b) & 31))
        else
          if op == JB_USHR
            ret jint(jn_u32(a) >> (jn_u32(b) & 31))
          end
        end
      end
    end
  end
  ret JV_NAN
endfn

; ---------------------------------------------------------------- properties
fn jo_plain -> i64
  ret jo_new(JC_OBJECT, jgl(JR_OBJECT))
endfn

fn ja_new n:i64 -> i64
  a = jo_new(JC_ARRAY, jgl(JR_ARRAY))
  if n != 0
    k = jl_room(jp(a), n)
  end
  ret a
endfn

; the own property k of object o: its value, the pair of its functions (a JT_REF), or JV_HOLE when it has none
fn js_own o:i64 k:i64 -> i64
  h = static JH
  p = o & 0xffffffff
  c = h.u64[p + JO_CLS] & 255
  if c != 0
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
      if (k >> 48) == JT_INT
        v = jl_get(o, k & JLOW)
        if v != JV_HOLE
          ret v
        end
      else
        if c == JC_ARRAY
          if k == ja(JA_length)
            ret jint(h.u64[p + JO_LEN])
          end
        end
      end
    else
      if c >= JC_STRING
        if c == JC_STRING
          v = h.u64[p + JO_A]
          if k == ja(JA_length)
            ret jint(js_len(v))
          end
          if (k >> 48) == JT_INT
            if (k & JLOW) < js_len(v)
              ret js_one(js_ch(js_flat(v), k & JLOW))
            end
          end
        else
          if c == JC_TYPED
            if (k >> 48) == JT_INT
              ret jy_get(o, k & JLOW)
            end
          else
            if c >= JC_NODE
              v = jd_get(o, k)
              if v != JV_HOLE
                ret v
              end
            else
              if c == JC_REGEXP
                if k == ja(JA_lastIndex)
                  ret h.u64[p + JO_LEN]
                end
              end
            end
          end
        end
      end
    end
  end
  e = jo_find(p, k)
  if e != 0
    ret h.u64[e + 1]
  end
  oc_ = 0
  if c == JC_FUNC
    oc_ = 1
  end
  if oc_ == 0
    if c == JC_NATIVE
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_lazy(o, k)
  end
  ret JV_HOLE
endfn

; what every function has, made when it is first asked for
fn js_lazy o:i64 k:i64 -> i64
  r = 0
  h = static JH
  p = jp(o)
  if (h.u64[p + JO_CLS] & 255) == JC_NATIVE
    if k == ja(JA_name)
      if h.u64[p + JO_LEN] != 0
        ret h.u64[p + JO_LEN]
      end
    end
    if k == ja(JA_length)
      if h.u64[p + JO_ELEMS] != 0
        ret h.u64[p + JO_ELEMS]
      end
    end
    ret JV_HOLE
  end
  i = h.u64[p + JO_A] & 0xffffffff
  if k == ja(JA_prototype)
    f = h.u64[i + JI_FLAGS]
    if f & JF_GEN != 0
      if f & JF_ASYNC != 0
        r = jo_new(JC_OBJECT, jgl(JR_AGENPROTO))
      else
        r = jo_new(JC_OBJECT, jgl(JR_GENPROTO))
      end
    else
      if f & (JF_ARROW | JF_ASYNC | JF_METHOD) != 0
        ret JV_HOLE
      end
      r = jo_plain()
      jo_add(r, ja(JA_constructor), o, JP_W | JP_C)
    end
    jo_add(o, k, r, JP_W)
    ret r
  end
  if (h.u64[p + JO_CLS] & 1024) == 0
    if k == ja(JA_name)
      ret h.u64[i + JI_NAME]
    end
    if k == ja(JA_length)
      ret jint(h.u64[i + JI_LEN])
    end
  end
  ret JV_HOLE
endfn

fn js_proto o:i64 -> i64
  h = static JH
  ret h.u64[(o & 0xffffffff) + JO_PROTO]
endfn

; property k of any value; me: whose getters are asked
fn js_get o:i64 k:i64 -> i64
  t = o >> 48
  q = o
  if t != JT_OBJ
    if t == JT_STR
      if k == ja(JA_length)
        ret jint(js_len(o))
      end
      if (k >> 48) == JT_INT
        if (k & JLOW) < js_len(o)
          ret js_one(js_ch(js_flat(o), k & JLOW))
        end
        ret JV_UNDEF
      end
      q = jgl(JR_STRING)
    else
      if t < JT_OBJ
        q = jgl(JR_NUMBER)
      else
        if t == JT_SYM
          q = jgl(JR_SYMBOL)
        else
          if t == JT_BIG
            q = jgl(JR_BIGINT)
          else
            oc_ = 0
            if o == JV_TRUE
              oc_ = 1
            end
            if oc_ == 0
              if o == JV_FALSE
                oc_ = 1
              end
            end
            if oc_ != 0
              q = jgl(JR_BOOLEAN)
            else
              if o == JV_HOLE
                ret js_fail(JR_REFERR, JA_msg_tdz, JV_HOLE, 0)
              else
                a = js_cat(ja(JA_msg_noread), js_str(o))
                a = js_cat(a, ja(JA_msg_reading))
                a = js_cat(js_cat(a, jx_show(k)), ja(JA_msg_quote))
                ret js_throw(jx_error(jgl(JR_TYPEERR), a))
              end
            end
          end
        end
      end
    end
  end
  ret js_getfrom(q, k, o)
endfn

fn js_getfrom q:i64 k:i64 me:i64 -> i64
  h = static JH
  n = 0
  while (q >> 48) == JT_OBJ
    if (h.u64[(q & 0xffffffff) + JO_CLS] & 255) == JC_PROXY
      ret jx_pget(q, k, me)
    end
    v = js_own(q, k)
    if v != JV_HOLE
      if (v >> 48) == JT_REF
        f = h.u64[(v & 0xffffffff) + 1]
        if f == JV_UNDEF
          ret f
        end
        ret js_call0(f, me)
      end
      ret v
    end
    q = h.u64[(q & 0xffffffff) + JO_PROTO]
    n += 1
    if n > 1000
      break
    end
  end
  ret JV_UNDEF
endfn

fn js_has o:i64 k:i64 -> i64
  n = 0
  loop
    if (o >> 48) != JT_OBJ
      break
    end
    if n >= 1000
      break
    end
    if jo_cls(o) == JC_PROXY
      ret jx_phas(o, k)
    end
    if js_own(o, k) != JV_HOLE
      ret 1
    end
    o = js_proto(o)
    n += 1
  end
  ret 0
endfn

; o[k] = v; JV_EXC when that threw
fn js_set o:i64 k:i64 v:i64 -> i64
  ret js_setfor(o, k, v, o)
endfn

; o.k was not written, or not taken away (4): an error in strict code, nothing in the rest. Why it was not stands in JG_MISS: 1 it may not be
; written, 2 it has only a getter, 3 the object takes nothing new
fn jx_strict -> i64
  h = static JH
  f = static JFR
  ret h.u64[f.u64[(jgl(JG_FP) - 1) * 16 + JF_INFO] + JI_FLAGS] & JF_STRICT
endfn

fn jx_missed o:i64 k:i64 v:i64 -> i64
  why = jgl(JG_MISS)
  jgs(JG_MISS, 0)
  oc_ = 0
  if jx_strict() == 0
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
  a = ja(JA_msg_readonly)
  if why == 2
    a = ja(JA_msg_getonly)
  end
  if why == 3
    a = ja(JA_msg_nonewp)
  end
  if why == 4
    a = ja(JA_msg_nodel)
  end
  a = js_cat(a, js_keystr(jx_show(k)))
  if why == 3
    ret js_throw(jx_error(jgl(JR_TYPEERR), js_cat(a, ja(JA_msg_noext))))
  end
  if why == 2
    a = js_cat(a, ja(JA_msg_of))
  else
    if why == 1
      a = js_cat(a, ja(JA_msg_ofobj))
    else
      a = js_cat(a, ja(JA_msg_ofdel))
    end
  end
  w = ja(JA_msg_object)
  if jv_cls(o) == JC_ARRAY
    w = ja(JA_msg_array)
  end
  a = js_cat(a, w)
  if why == 2
    a = js_cat(a, ja(JA_msg_only))
  end
  if why == 1
    a = js_cat(a, ja(JA_msg_tick))
  end
  ret js_throw(jx_error(jgl(JR_TYPEERR), a))
endfn

fn js_setfor o:i64 k:i64 v:i64 me:i64 -> i64
  h = static JH
  if (o >> 48) != JT_OBJ
    oc_ = 0
    if o == JV_UNDEF
      oc_ = 1
    end
    if oc_ == 0
      if o == JV_NULL
        oc_ = 1
      end
    end
    if oc_ != 0
      a = js_cat(ja(JA_msg_noset), js_str(o))
      a = js_cat(a, ja(JA_msg_setting))
      a = js_cat(js_cat(a, jx_show(k)), ja(JA_msg_quote))
      ret js_throw(jx_error(jgl(JR_TYPEERR), a))
    end
    jgs(JG_MISS, 1)
    ret v
  end
  p = o & 0xffffffff
  w = h.u64[p + JO_CLS]
  c = w & 255
  if c != 0
    oc_ = 0
    if c == JC_ARRAY
      if (w & (JOF_CLOSED | JOF_FROZEN)) == 0
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == JC_ARGS
        if (w & (JOF_CLOSED | JOF_FROZEN)) == 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      if (k >> 48) == JT_INT
        i = k & JLOW
        oc_ = 0
        if i < h.u64[p + JO_LEN]
          oc_ = 1
        end
        if oc_ == 0
          if jo_find(jp(js_proto(o)), k) == 0
            oc_ = 1
          end
        end
        if oc_ != 0
          if jl_set(o, i, v) != 0
            ret v
          end
          if jo_find(p, k) == 0
            jo_add(o, k, v, JP_ALL)
          end
          if i >= h.u64[p + JO_LEN]
            h.u64[p + JO_LEN] = i + 1
          end
        end
      else
        if c == JC_ARRAY
          if k == ja(JA_length)
            ret ja_setlen(o, v)
          end
        end
      end
    else
      oc_ = 0
      if c == JC_TYPED
        if (k >> 48) == JT_INT
          oc_ = 1
        end
      end
      if oc_ != 0
        ret jy_set(o, k & JLOW, v)
      else
        oc_ = 0
        if c == JC_REGEXP
          if k == ja(JA_lastIndex)
            oc_ = 1
          end
        end
        if oc_ != 0
          h.u64[p + JO_LEN] = v
          ret v
        else
          if c == JC_PROXY
            ret jx_pset(o, k, v, me)
          else
            if c >= JC_NODE
              r = jd_set(o, k, v)
              if r == JV_EXC
                ret r
              end
              if r != 0
                ret v
              end
            else
              if c == JC_FUNC
                if k == ja(JA_prototype)
                  r = js_lazy(o, k)
                end
              end
            end
          end
        end
      end
    end
  end
  e = jo_find(p, k)
  if e != 0
    f = (h.u64[e] >> 40) & 255
    if f & JP_A != 0
      f = h.u64[(h.u64[e + 1] & 0xffffffff) + 2]
      if f == JV_UNDEF
        jgs(JG_MISS, 2)
        ret v
      end
      r = js_call1(f, me, v)
      if r == JV_EXC
        ret r
      end
      jgs(JG_MISS, 0)
      ret v
    end
    if f & JP_W != 0
      h.u64[e + 1] = v
      ret v
    end
    jgs(JG_MISS, 1)
    ret v
  end
  ; an ancestor may have a setter, or a property that may not be written
  q = h.u64[p + JO_PROTO]
  n = 0
  loop
    if (q >> 48) != JT_OBJ
      break
    end
    if n >= 1000
      break
    end
    c = h.u64[(q & 0xffffffff) + JO_CLS] & 255
    if c == JC_PROXY
      ret jx_pset(q, k, v, me)
    end
    if c >= JC_NODE
      r = jd_set(q, k, v)
      if r == JV_EXC
        ret r
      end
      if r != 0
        ret v
      end
    end
    e = jo_find(q & 0xffffffff, k)
    if e != 0
      f = (h.u64[e] >> 40) & 255
      if f & JP_A != 0
        f = h.u64[(h.u64[e + 1] & 0xffffffff) + 2]
        if f == JV_UNDEF
          jgs(JG_MISS, 2)
          ret v
        end
        r = js_call1(f, me, v)
        if r == JV_EXC
          ret r
        end
        jgs(JG_MISS, 0)
        ret v
      end
      if (f & JP_W) == 0
        jgs(JG_MISS, 1)
        ret v
      end
      break
    end
    q = h.u64[(q & 0xffffffff) + JO_PROTO]
    n += 1
  end
  if w & (JOF_CLOSED | JOF_FROZEN) != 0
    if (k >> 48) == JT_INT
      if (w & JOF_FROZEN) == 0
        if jl_get(o, k & JLOW) != JV_HOLE
          r = jl_set(o, k & JLOW, v)
          ret v
        end
      end
    end
    jgs(JG_MISS, 3)
    if (k >> 48) == JT_INT
      if jl_get(o, k & JLOW) != JV_HOLE
        jgs(JG_MISS, 1)
      end
    end
    ret v
  end
  jo_add(o, k, v, JP_ALL)
  ret v
endfn

fn ja_setlen o:i64 v:i64 -> i64
  h = static JH
  v = js_num(v)
  if v == JV_EXC
    ret v
  end
  p = jp(o)
  n = jn_int(v)
  oc_ = 0
  if n < 0
    oc_ = 1
  end
  if oc_ == 0
    if n > 0xffffffff
      oc_ = 1
    end
  end
  if oc_ == 0
    if jn_i(n) != v
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_badlen, JV_HOLE, 0)
  end
  old = h.u64[p + JO_LEN]
  q = h.u64[p + JO_ELEMS] & 0xffffffff
  if q != 0
    e = jmin(old, (h.u64[q] & 0xffffffff) - 1)
    for i n e
      h.u64[q + 1 + i] = JV_HOLE
    end
  end
  h.u64[p + JO_LEN] = n
  ret v
endfn

fn js_delete o:i64 k:i64 -> i64
  oc_ = 0
  if o == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if o == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_type(JA_msg_toobj, JV_HOLE, 0)
  end
  if (o >> 48) != JT_OBJ
    ret JV_TRUE
  end
  if jo_cls(o) == JC_PROXY
    ret jx_pdel(o, k)
  end
  if jo_cls(o) >= JC_NODE
    if jd_del(o, k) != 0
      ret JV_TRUE
    end
  end
  e = jo_find(jp(o), k)
  if e != 0
    if (jp_flags(e) & JP_C) == 0
      ret JV_FALSE
    end
  end
  if jh(jp(o) + JO_CLS) & JOF_FROZEN != 0
    ret JV_FALSE
  end
  jo_del(o, k)
  ret JV_TRUE
endfn

; k gets a function to read it or to write it (kind 1 or 2); what is there of the other stays
fn js_accessor o:i64 k:i64 kind:i64 f:i64 fl:i64
  h = static JH
  e = jo_find(jp(o), k)
  q = jv_vals(2, JV_UNDEF)
  if e != 0
    if jp_flags(e) & JP_A != 0
      old = jp(h.u64[e + 1])
      h.u64[q + 1] = h.u64[old + 1]
      h.u64[q + 2] = h.u64[old + 2]
    end
  end
  h.u64[q + kind] = f
  jo_def(o, k, jref(q), fl | JP_A)
endfn

; the own keys of o into array a: strings (how 1), symbols too (2), only what is listed (4)
fn js_keys o:i64 a:i64 how:i64 -> i64
  i = 0
  h = static JH
  p = jp(o)
  c = jo_cls(o)
  if c == JC_PROXY
    ret jx_pkeys(o, a, how)
  end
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
    n = h.u64[p + JO_LEN]
    q = h.u64[p + JO_ELEMS] & 0xffffffff
    if q != 0
      n = jmin(n, (h.u64[q] & 0xffffffff) - 1)
    else
      n = 0
    end
    for i 0 n
      if h.u64[q + 1 + i] != JV_HOLE
        ja_push(a, js_str(jint(i)))
      end
    end
  end
  if c == JC_STRING
    n = js_len(h.u64[p + JO_A])
    for i 0 n
      ja_push(a, js_str(jint(i)))
    end
  end
  if c == JC_TYPED
    n = h.u64[p + JO_LEN]
    for i 0 n
      ja_push(a, js_str(jint(i)))
    end
  end
  if c >= JC_NODE
    jd_keys(o, a)
  end
  q = h.u64[p + JO_PROPS] & 0xffffffff
  n = h.u64[p + JO_USED]
  if q == 0
    ret 0
  end
  ; whole numbers first, in their order
  any = 0
  for i 0 n
    if (h.u64[q + 3 + i * 2] >> 48) == JT_INT
      any += 1
    end
  end
  last = -1
  while any > 0
    best = 0x7fffffffffff
    fl = 0
    for i 0 n
      w = h.u64[q + 3 + i * 2]
      if (w >> 48) == JT_INT
        x = w & 0xffffffff
        if x > last
          if x < best
            best = x
            fl = (w >> 40) & 255
          end
        end
      end
    end
    last = best
    any -= 1
    oc_ = 0
    if (how & 4) == 0
      oc_ = 1
    end
    if oc_ == 0
      if (fl & JP_E) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ja_push(a, js_str(jint(best)))
    end
  end
  for i 0 n
    w = h.u64[q + 3 + i * 2]
    oc_ = 0
    if (w >> 48) == JT_STR
      if (how & 4) == 0
        oc_ = 1
      end
    end
    if oc_ == 0
      if (w >> 48) == JT_STR
        if ((w >> 40) & JP_E) != 0
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      oc_ = 0
      if js_len(w & JKEYM) == 0
        oc_ = 1
      end
      if oc_ == 0
        if js_ch(jp(w), 0) != 1
          oc_ = 1
        end
      end
      if oc_ != 0
        ja_push(a, w & JKEYM)
      end
    end
  end
  if how & 2 != 0
    for i 0 n
      w = h.u64[q + 3 + i * 2]
      oc_ = 0
      if (w >> 48) == JT_SYM
        if (how & 4) == 0
          oc_ = 1
        end
      end
      if oc_ == 0
        if (w >> 48) == JT_SYM
          if ((w >> 40) & JP_E) != 0
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        ja_push(a, w & JKEYM)
      end
    end
  end
  ret 0
endfn

; every own listed property of v is copied to o; not: an array of keys to leave out, or 0
fn js_copy o:i64 v:i64 not:i64 -> i64
  oc_ = 0
  if v == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if v == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    ret o
  end
  if (v >> 48) != JT_OBJ
    if (v >> 48) != JT_STR
      ret o
    end
    v = js_obj(v)
  end
  js_push(v)
  a = ja_new(0)
  js_push(a)
  r = js_keys(v, a, 7 - 1)
  n = ja_len(a)
  for i 0 n
    k = js_pkey(jl_get(a, i))
    skip = 0
    if not != 0
      m = ja_len(not)
      for j 0 m
        if js_pkey(jl_get(not, j)) == k
          skip = 1
        end
      end
    end
    if skip == 0
      x = js_get(v, k)
      if x == JV_EXC
        js_drop(2)
        ret x
      end
      jo_def(o, k, x, JP_ALL)
    end
  end
  js_drop(2)
  ret o
endfn

; ---------------------------------------------------------------- calls
fn js_call0 f:i64 t:i64 -> i64
  k = jgl(JG_SP)
  js_push(f)
  js_push(t)
  ret js_callat(k, 0)
endfn

fn js_call1 f:i64 t:i64 a:i64 -> i64
  k = jgl(JG_SP)
  js_push(f)
  js_push(t)
  js_push(a)
  ret js_callat(k, 1)
endfn

fn js_call2 f:i64 t:i64 a:i64 b:i64 -> i64
  k = jgl(JG_SP)
  js_push(f)
  js_push(t)
  js_push(a)
  js_push(b)
  ret js_callat(k, 2)
endfn

fn js_call3 f:i64 t:i64 a:i64 b:i64 c:i64 -> i64
  k = jgl(JG_SP)
  js_push(f)
  js_push(t)
  js_push(a)
  js_push(b)
  js_push(c)
  ret js_callat(k, 3)
endfn

; the function at k of the stack with n arguments behind it; the stack is as it was before it afterwards
fn js_callat k:i64 n:i64 -> i64
  d = jgl(JG_DEPTH)
  if d > JX_DEEP
    jgs(JG_SP, k)
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  jgs(JG_DEPTH, d + 1)
  r = js_enterfn(k, n, JV_UNDEF, JFH_ENTRY)
  if r == 1
    r = js_run(0)
  else
    if r == 0
      r = jgl(JR_RES)
    end
  end
  jgs(JG_DEPTH, d)
  jgs(JG_SP, k)
  ret r
endfn

; new f(..) from a built-in function: the same layout
fn js_newat k:i64 n:i64 newt:i64 -> i64
  d = jgl(JG_DEPTH)
  if d > JX_DEEP
    jgs(JG_SP, k)
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  jgs(JG_DEPTH, d + 1)
  r = js_make(k, n, newt, JFH_ENTRY)
  if r == 1
    r = js_run(0)
  else
    if r == 0
      r = jgl(JR_RES)
    end
  end
  jgs(JG_DEPTH, d)
  jgs(JG_SP, k)
  ret r
endfn

; the bound function at k: what it was bound to goes in its place, with its arguments in front. Returns how many there are now
fn js_unbind k:i64 n:i64 -> i64
  h = static JH
  s = static JST
  f = jp(s.u64[k])
  b = jp(h.u64[f + JO_B])
  m = (h.u64[b] & 0xffffffff) - 2
  if k + n + m + 100 > JST_N
    jgs(JG_DEAD, 1)
    ret n
  end
  i = n
  while i > 0
    i -= 1
    s.u64[k + 2 + m + i] = s.u64[k + 2 + i]
  end
  s.u64[k] = h.u64[f + JO_A]
  s.u64[k + 1] = h.u64[b + 1]
  for j 0 m
    s.u64[k + 2 + j] = h.u64[b + 2 + j]
  end
  jgs(JG_SP, k + 2 + m + n)
  ret n + m
endfn

; 1: a frame was made and js_run goes on in it; 0: done, the answer is in JR_RES; JV_EXC
fn js_enterfn k:i64 n:i64 newt:i64 how:i64 -> i64
  j = 0
  s = static JST
  h = static JH
  g = static JG
  f = s.u64[k]
  if (f >> 48) != JT_OBJ
    ret js_type(0, f, JA_msg_notfn)
  end
  c = h.u64[(f & 0xffffffff) + JO_CLS] & 255
  while c == JC_BOUND
    n = js_unbind(k, n)
    f = s.u64[k]
    c = jo_cls(f)
  end
  if c == JC_NATIVE
    g.u64[JG_SP] = k + 2 + n
    g.u64[JG_CALLEE] = f
    g.u64[JG_NEWT] = newt
    if g.u64[JG_DEPTH] > JX_DEEP + 2
      ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
    end
    g.u64[JG_DEPTH] = g.u64[JG_DEPTH] + 1
    r = jl_call(h.u64[(f & 0xffffffff) + JO_A], s.u64[k + 1], k + 2, n)
    g.u64[JG_DEPTH] = g.u64[JG_DEPTH] - 1
    if r == JV_EXC
      ret r
    end
    g.u64[JR_RES] = r
    ret 0
  end
  if c == JC_PROXY
    ret jx_pcall(k, n, newt, how)
  end
  if c != JC_FUNC
    ret js_type(0, f, JA_msg_notfn)
  end
  i = h.u64[(f & 0xffffffff) + JO_A] & 0xffffffff
  fl = h.u64[i + JI_FLAGS]
  if (fl & JF_CTOR) != 0
    if (how & JFH_NEW) == 0
      ret js_type(JA_msg_class, js_fname(f), JA_msg_nonew)
    end
  end
  fp = g.u64[JG_FP]
  np = h.u64[i + JI_NPAR]
  nl = h.u64[i + JI_NLOC]
  oc_ = 0
  if fp >= JFR_N
    oc_ = 1
  end
  if oc_ == 0
    if k + 2 + jmax(n, np) + nl + 2000 > JST_N
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  bp = k + 2
  extra = 0
  slot_ = h.u64[i + JI_ARGS]
  if slot_ != 0
    a = jo_new(JC_ARGS, g.u64[JR_OBJECT])
    if n != 0
      r = jl_room(jp(a), n)
    end
    for j 0 n
      r = jl_set(a, j, s.u64[bp + j])
    end
    jo_add(a, ja(JA_length), jint(n), JP_W | JP_C)
    jo_add(a, g.u64[JR_SYMITER], g.u64[JR_ARRVALUES], JP_W | JP_C)
    extra = a
  end
  rest = h.u64[i + JI_REST]
  if rest != 0
    a = ja_new(0)
    a1_ = rest - 1
    for j a1_ n
      ja_push(a, s.u64[bp + j])
    end
    n = jmin(n, rest - 1)
    s.u64[bp + rest - 1] = a
    a2_ = rest - 1
    for j n a2_
      s.u64[bp + j] = JV_UNDEF
    end
    n = rest
  end
  e = bp + nl
  j = bp + n
  if n > np
    j = bp + np
  end
  while j < e
    s.u64[j] = JV_UNDEF
    j += 1
  end
  if slot_ != 0
    s.u64[bp + slot_ - 1] = extra
  end
  if (fl & (JF_STRICT | JF_ARROW)) == 0
    t = s.u64[k + 1]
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
      s.u64[k + 1] = g.u64[JR_WINDOW]
    else
      if (t >> 48) != JT_OBJ
        s.u64[k + 1] = js_obj(t)
      end
    end
  end
  r = static JFR
  q = fp * 16
  r.u64[q + JF_FN] = f
  r.u64[q + JF_PC] = 0
  r.u64[q + JF_BP] = bp
  r.u64[q + JF_INFO] = i
  r.u64[q + JF_NEWT] = newt
  r.u64[q + JF_TR] = g.u64[JG_TR]
  r.u64[q + JF_CO] = 0
  r.u64[q + JF_HOW] = how
  g.u64[JG_FP] = fp + 1
  g.u64[JG_SP] = e
  ret 1
endfn

; new: the object is made and the function at k runs on it. Answers as js_enterfn
fn js_make k:i64 n:i64 newt:i64 how:i64 -> i64
  s = static JST
  h = static JH
  f = s.u64[k]
  while jv_cls(f) == JC_BOUND
    n = js_unbind(k, n)
    if newt == f
      newt = s.u64[k]
    end
    f = s.u64[k]
  end
  c = jv_cls(f)
  if c == JC_NATIVE
    if h.u64[jp(f) + JO_CLS] & 2048 != 0
      ret js_enterfn(k, n, newt, how | JFH_NEW)
    end
    ret js_type(0, f, JA_msg_notctor)
  end
  if c == JC_PROXY
    ret jx_pcall(k, n, newt, how)
  end
  if c != JC_FUNC
    ret js_type(0, f, JA_msg_notctor)
  end
  fl = h.u64[(h.u64[jp(f) + JO_A] & 0xffffffff) + JI_FLAGS]
  oc_ = 0
  if (fl & (JF_ARROW | JF_ASYNC | JF_GEN)) != 0
    oc_ = 1
  end
  if oc_ == 0
    if (fl & (JF_METHOD | JF_CTOR)) == JF_METHOD
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_type(0, f, JA_msg_notctor)
  end
  if fl & JF_DERIVED != 0
    s.u64[k + 1] = JV_HOLE
  else
    p = js_get(newt, ja(JA_prototype))
    if p == JV_EXC
      ret p
    end
    if (p >> 48) != JT_OBJ
      p = jgl(JR_OBJECT)
    end
    s.u64[k + 1] = jo_new(JC_OBJECT, p)
  end
  ret js_enterfn(k, n, newt, how | JFH_NEW)
endfn

; for a built-in constructor: the prototype its new object gets
fn js_newproto def:i64 -> i64
  t = jgl(JG_NEWT)
  oc_ = 0
  if (t >> 48) != JT_OBJ
    oc_ = 1
  end
  if oc_ == 0
    if t == jgl(JG_CALLEE)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jgl(def)
  end
  p = js_get(t, ja(JA_prototype))
  if (p >> 48) == JT_OBJ
    ret p
  end
  ret jgl(def)
endfn

; a list as the arguments of a call: laid onto the stack in place of itself. Returns how many
fn js_lay a:i64 -> i64
  g = static JG
  k = g.u64[JG_SP] - 1
  n = ja_len(a)
  if k + n + 2000 > JST_N
    ret -1
  end
  s = static JST
  for i 0 n
    v = jl_get(a, i)
    if v == JV_HOLE
      v = JV_UNDEF
    end
    s.u64[k + i] = v
  end
  g.u64[JG_SP] = k + n
  ret n
endfn

; ---------------------------------------------------------------- an error looks for a try
; 1: found, the top frame goes on there; 0: the frame a built-in function waits for is gone
fn js_unwind -> i64
  g = static JG
  r = static JFR
  t = static JTR
  s = static JST
  h = static JH
  loop
    fp = g.u64[JG_FP] - 1
    q = fp * 16
    base = r.u64[q + JF_TR]
    bp = r.u64[q + JF_BP]
    exc = g.u64[JG_EXC]
    while g.u64[JG_TR] > base
      k = g.u64[JG_TR] - 1
      g.u64[JG_TR] = k
      w = t.u64[k]
      if (w & 1) == 0
        if exc == JV_LEAVE
          cont
        end
      end
      if g.u64[JG_DEAD] != 0
        cont
      end
      ; the value waits on the stack
      sp = bp + h.u64[r.u64[q + JF_INFO] + JI_NLOC]
      s.u64[sp] = exc
      g.u64[JG_SP] = sp + 1
      r.u64[q + JF_PC] = w >> 1
      g.u64[JG_EXC] = JV_UNDEF
      ret 1
    end
    co = r.u64[q + JF_CO]
    how = r.u64[q + JF_HOW]
    g.u64[JG_FP] = fp
    g.u64[JG_SP] = bp - 1
    if co != 0
      h.u64[jp(co) + JO_LEN] = 3
      c = jo_cls(co)
      if c == JC_ASYNC
        if g.u64[JG_DEAD] == 0
          ; an async function answers with a promise that failed
          p = h.u64[jp(co) + JO_B]
          jx_reject(p, exc)
          g.u64[JG_EXC] = JV_UNDEF
          s.u64[bp - 2] = p
          if how & JFH_ENTRY != 0
            g.u64[JR_RES] = p
            ret 2
          end
          ret 1
        end
      end
    end
    if how & JFH_ENTRY != 0
      ret 0
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- functions that wait
; the top frame is put away in co: words 1 function, 2 this, 3 pc, 4 new.target, 5 values, 6 tries, then those
fn jx_save co:i64 pc:i64 sp:i64
  i = 0
  g = static JG
  r = static JFR
  t = static JTR
  s = static JST
  h = static JH
  fp = g.u64[JG_FP] - 1
  q = fp * 16
  bp = r.u64[q + JF_BP]
  base = r.u64[q + JF_TR]
  n = sp - bp
  m = g.u64[JG_TR] - base
  p = jh_new(7 + n + m, JK_VALS)
  if g.u64[JG_DEAD] != 0
    ret
  end
  h.u64[p + 1] = r.u64[q + JF_FN]
  h.u64[p + 2] = s.u64[bp - 1]
  h.u64[p + 3] = pc
  h.u64[p + 4] = r.u64[q + JF_NEWT]
  h.u64[p + 5] = n
  h.u64[p + 6] = m
  for i 0 n
    h.u64[p + 7 + i] = s.u64[bp + i]
  end
  for i 0 m
    h.u64[p + 7 + n + i] = t.u64[base + i]
  end
  h.u64[jp(co) + JO_A] = jref(p)
  g.u64[JG_TR] = base
  g.u64[JG_FP] = fp
  g.u64[JG_SP] = bp - 2
endfn

; it goes on, with v as what its yield or await gives (mode 0), throwing it (1), or leaving (2). Returns what it gives next, or JV_EXC
fn jx_resume co:i64 mode:i64 v:i64 -> i64
  i = 0
  g = static JG
  r = static JFR
  t = static JTR
  s = static JST
  h = static JH
  c = jp(co)
  if g.u64[JG_DEPTH] > JX_DEEP
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  start = 0
  if h.u64[c + JO_LEN] == 0
    start = 1
  end
  p = h.u64[c + JO_A] & 0xffffffff
  k = g.u64[JG_SP]
  n = h.u64[p + 5]
  m = h.u64[p + 6]
  fp = g.u64[JG_FP]
  oc_ = 0
  if k + n + 3000 > JST_N
    oc_ = 1
  end
  if oc_ == 0
    if fp >= JFR_N
      oc_ = 1
    end
  end
  if oc_ == 0
    if g.u64[JG_TR] + m >= JTR_N
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  h.u64[c + JO_LEN] = 2
  s.u64[k] = h.u64[p + 1]
  s.u64[k + 1] = h.u64[p + 2]
  bp = k + 2
  for i 0 n
    s.u64[bp + i] = h.u64[p + 7 + i]
  end
  base = g.u64[JG_TR]
  for i 0 m
    t.u64[base + i] = h.u64[p + 7 + n + i]
  end
  q = fp * 16
  r.u64[q + JF_FN] = h.u64[p + 1]
  r.u64[q + JF_PC] = h.u64[p + 3]
  r.u64[q + JF_BP] = bp
  r.u64[q + JF_INFO] = h.u64[jp(h.u64[p + 1]) + JO_A] & 0xffffffff
  r.u64[q + JF_NEWT] = h.u64[p + 4]
  r.u64[q + JF_TR] = base
  r.u64[q + JF_CO] = co
  r.u64[q + JF_HOW] = JFH_ENTRY | JFH_AGAIN
  g.u64[JG_TR] = base + m
  g.u64[JG_FP] = fp + 1
  sp = bp + n
  h.u64[c + JO_A] = 0
  if mode == 0
    if start == 0
      s.u64[sp] = v
      sp += 1
    end
  end
  g.u64[JG_SP] = sp
  g.u64[JG_DEPTH] = g.u64[JG_DEPTH] + 1
  ex = 0
  if mode == 1
    g.u64[JG_EXC] = v
    ex = 1
  end
  if mode == 2
    g.u64[JG_EXC] = JV_LEAVE
    g.u64[JR_RETV] = v
    ex = 1
  end
  v = js_run(ex)
  g.u64[JG_DEPTH] = g.u64[JG_DEPTH] - 1
  g.u64[JG_SP] = k
  ret v
endfn

; ---------------------------------------------------------------- lists step by step
; what a for .. of goes through: slots s and s + 1 of the frame (bp + s): a plain array and a place in it, or an iterator and its next
fn jx_iter o:i64 at:i64 plain:i64 -> i64
  s = static JST
  g = static JG
  f = js_get(o, g.u64[JR_SYMITER])
  if f == JV_EXC
    ret f
  end
  if f == g.u64[JR_ARRVALUES]
    if plain != 0
      if jv_cls(o) == JC_ARRAY
        s.u64[at] = o
        s.u64[at + 1] = JV_INT0
        ret 1
      end
    end
  end
  if js_callable(f) == 0
    ret js_type(0, o, JA_msg_notiter)
  end
  i = js_call0(f, o)
  if i == JV_EXC
    ret i
  end
  if (i >> 48) != JT_OBJ
    ret js_type(0, i, JA_msg_notiter)
  end
  s.u64[at] = i
  s.u64[at + 1] = JV_UNDEF
  f = js_get(i, ja(JA_next))
  if f == JV_EXC
    ret f
  end
  s.u64[at + 1] = f
  ret 1
endfn

; the next value, JV_HOLE when there is none left, or JV_EXC
fn jx_next at:i64 -> i64
  s = static JST
  n = s.u64[at + 1]
  if n == JV_HOLE
    ret n
  end
  o = s.u64[at]
  if (n >> 48) == JT_INT
    i = n & JLOW
    if i >= ja_len(o)
      s.u64[at + 1] = JV_HOLE
      ret JV_HOLE
    end
    s.u64[at + 1] = n + 1
    v = jl_get(o, i)
    if v == JV_HOLE
      ret js_get(o, jint(i))
    end
    ret v
  end
  if jv_cls(o) == JC_ITER
    if jv_cls(n) == JC_NATIVE
      if jh(jp(n) + JO_A) == JL_iternext
        v = jl_step(o)
        oc_ = 0
        if v == JV_HOLE
          oc_ = 1
        end
        if oc_ == 0
          if v == JV_EXC
            oc_ = 1
          end
        end
        if oc_ != 0
          s.u64[at + 1] = JV_HOLE
        end
        ret v
      end
    end
  end
  r = js_call0(n, o)
  if r == JV_EXC
    s.u64[at + 1] = JV_HOLE
    ret r
  end
  if (r >> 48) != JT_OBJ
    ret js_type(JA_msg_itres, r, JA_msg_notobj)
  end
  js_push(r)
  d = js_get(r, ja(JA_done))
  if d == JV_EXC
    ret d
  end
  if js_true(d) != 0
    js_drop(1)
    s.u64[at + 1] = JV_HOLE
    ret JV_HOLE
  end
  v = js_get(r, ja(JA_value))
  js_drop(1)
  ret v
endfn

fn jx_close at:i64 -> i64
  s = static JST
  n = s.u64[at + 1]
  s.u64[at + 1] = JV_HOLE
  oc_ = 0
  if n == JV_HOLE
    oc_ = 1
  end
  if oc_ == 0
    if (n >> 48) == JT_INT
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  o = s.u64[at]
  f = js_get(o, ja(JA_return))
  if f == JV_EXC
    ret f
  end
  if js_callable(f) != 0
    ret js_call0(f, o)
  end
  ret 1
endfn

fn jx_result v:i64 done:i64 -> i64
  o = jo_plain()
  jo_add(o, ja(JA_value), v, JP_ALL)
  jo_add(o, ja(JA_done), jbool(done), JP_ALL)
  ret o
endfn

; ---------------------------------------------------------------- promises
; JO_LEN 0 open, 1 kept, 2 failed; JO_A its value; JO_B who waits: an array of pieces [kept, failed, promise that follows, co]
fn jx_promise -> i64
  p = jo_new(JC_PROMISE, jgl(JR_PROMISE))
  jhs(jp(p) + JO_A, JV_UNDEF)
  ret p
endfn

fn jx_job kind:i64 a:i64 b:i64 c:i64
  q = jv_vals(4, JV_UNDEF)
  h = static JH
  h.u64[q + 1] = jint(kind)
  h.u64[q + 2] = a
  h.u64[q + 3] = b
  h.u64[q + 4] = c
  ja_push(jgl(JR_JOBS), jref(q))
endfn

fn jx_settle p:i64 state:i64 v:i64
  h = static JH
  q = jp(p)
  if h.u64[q + JO_LEN] != 0
    ret
  end
  h.u64[q + JO_LEN] = state
  h.u64[q + JO_A] = v
  l = h.u64[q + JO_B]
  h.u64[q + JO_B] = 0
  if l != 0
    n = ja_len(l)
    for i 0 n
      jx_job(state, jl_get(l, i), v, JV_UNDEF)
    end
  else
    if state == 2
      ja_push(jgl(JR_REJECT), p)
    end
  end
endfn

fn jx_reject p:i64 v:i64
  jx_settle(p, 2, v)
endfn

; a promise takes on v: another promise's end, or v itself
fn jx_fulfil p:i64 v:i64
  if p == v
    jx_reject(p, jx_error(jgl(JR_TYPEERR), ja(JA_msg_cycle)))
    ret
  end
  if (v >> 48) != JT_OBJ
    jx_settle(p, 1, v)
    ret
  end
  if jo_cls(v) == JC_PROMISE
    if js_proto(v) == jgl(JR_PROMISE)
      if js_own(v, ja(JA_then)) == JV_HOLE
        jx_job(3, p, v, JV_UNDEF)
        ret
      end
    end
  end
  f = js_get(v, ja(JA_then))
  if f == JV_EXC
    e = jgl(JG_EXC)
    jgs(JG_EXC, JV_UNDEF)
    jx_reject(p, e)
    ret
  end
  if js_callable(f) != 0
    jx_job(4, p, v, f)
  else
    jx_settle(p, 1, v)
  end
endfn

; f and r are asked when p ends; next: the promise that takes their answer (or JV_UNDEF); co: a waiting function instead
fn jx_then p:i64 f:i64 r:i64 next:i64 co:i64
  h = static JH
  q = jv_vals(4, JV_UNDEF)
  h.u64[q + 1] = f
  h.u64[q + 2] = r
  h.u64[q + 3] = next
  h.u64[q + 4] = co
  p = jp(p)
  s = h.u64[p + JO_LEN]
  h.u64[p + JO_CLS] = h.u64[p + JO_CLS] | 1024
  if s != 0
    jx_job(s, jref(q), h.u64[p + JO_A], JV_UNDEF)
    ret
  end
  if h.u64[p + JO_B] == 0
    h.u64[p + JO_B] = ja_new(0)
  end
  ja_push(h.u64[p + JO_B], jref(q))
endfn

; v as a promise
fn jx_topromise v:i64 -> i64
  if jv_cls(v) == JC_PROMISE
    ret v
  end
  js_push(v)
  p = jx_promise()
  js_push(p)
  jx_fulfil(p, v)
  js_drop(2)
  ret p
endfn

; the two functions a promise's maker gets; both know when one was used
fn jx_pair p:i64 a:i64
  q = jv_vals(2, JV_FALSE)
  jhs(q + 1, p)
  f = jx_native(JL_resolver, jint(1))
  jhs(jp(f) + JO_B, jref(q))
  js_push(f)
  f = jx_native(JL_rejecter, jint(1))
  jhs(jp(f) + JO_B, jref(q))
  js_push(f)
endfn

fn jx_native id:i64 n:i64 -> i64
  f = jo_new(JC_NATIVE, jgl(JR_FUNCTION))
  jhs(jp(f) + JO_A, id)
  jhs(jp(f) + JO_ELEMS, n)
  ret f
endfn

fn jl_resolver t:i64 a:i64 n:i64 -> i64
  h = static JH
  q = jp(h.u64[jp(jgl(JG_CALLEE)) + JO_B])
  if h.u64[q + 2] == JV_TRUE
    ret JV_UNDEF
  end
  h.u64[q + 2] = JV_TRUE
  jx_fulfil(h.u64[q + 1], jarg(a, n, 0))
  ret JV_UNDEF
endfn

fn jl_rejecter t:i64 a:i64 n:i64 -> i64
  h = static JH
  q = jp(h.u64[jp(jgl(JG_CALLEE)) + JO_B])
  if h.u64[q + 2] == JV_TRUE
    ret JV_UNDEF
  end
  h.u64[q + 2] = JV_TRUE
  jx_reject(h.u64[q + 1], jarg(a, n, 0))
  ret JV_UNDEF
endfn

fn jarg a:i64 n:i64 i:i64 -> i64
  if i >= n
    ret JV_UNDEF
  end
  ret js_st(a + i)
endfn
; everything that waits for the running script to end, in order. Returns how much was done
static JJB 8

fn jx_jobs -> i64
  k = 0
  h = static JH
  g = static JG
  w = static JJB
  if w.u64[0] != 0
    ret 0
  end
  w.u64[0] = 1
  i = 0
  loop
    l = g.u64[JR_JOBS]
    oc_ = 0
    if i >= ja_len(l)
      oc_ = 1
    end
    if oc_ == 0
      if g.u64[JG_DEAD] != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    j = jp(jl_get(l, i))
    r = jl_set(l, i, JV_UNDEF)
    i += 1
    base = g.u64[JG_SP]
    js_push(jref(j))
    kind = jival(h.u64[j + 1])
    q = h.u64[j + 2]
    v = h.u64[j + 3]
    if kind <= 2
      q = jp(q)
      co = h.u64[q + 4]
      next = h.u64[q + 3]
      if (co >> 48) == JT_OBJ
        if jo_cls(co) == JC_AGEN
          jx_agrun(co, kind - 1, v)
        else
          r = jx_resume(co, kind - 1, v)
        end
        if g.u64[JG_EXC] != JV_UNDEF
          g.u64[JG_EXC] = JV_UNDEF
        end
      else
        f = h.u64[q + kind]
        if js_callable(f) != 0
          r = js_call1(f, JV_UNDEF, v)
          if r == JV_EXC
            e = g.u64[JG_EXC]
            g.u64[JG_EXC] = JV_UNDEF
            if next != JV_UNDEF
              jx_reject(next, e)
            end
          else
            if next != JV_UNDEF
              js_push(r)
              jx_fulfil(next, r)
            end
          end
        else
          if next != JV_UNDEF
            if kind == 1
              jx_settle(next, 1, v)
            else
              jx_reject(next, v)
            end
          end
        end
      end
    else
      if kind == 3
        jx_then(v, JV_UNDEF, JV_UNDEF, q, JV_UNDEF)
      else
        if kind == 4
          jx_pair(q, 0)
          f1 = js_st(g.u64[JG_SP] - 2)
          f2 = js_st(g.u64[JG_SP] - 1)
          r = js_call2(h.u64[j + 4], v, f1, f2)
          if r == JV_EXC
            e = g.u64[JG_EXC]
            g.u64[JG_EXC] = JV_UNDEF
            r = js_call1(f2, JV_UNDEF, e)
          end
        else
          if kind == 5
            r = js_call0(q, JV_UNDEF)
            if r == JV_EXC
              jx_report(g.u64[JG_EXC])
              g.u64[JG_EXC] = JV_UNDEF
            end
          end
        end
      end
    end
    g.u64[JG_SP] = base
    if g.u64[1] < 0
      jh_collect(base)
    end
    if i > 4000
      ; what was done is dropped from the front now and then
      n = ja_len(l)
      for k i n
        r = jl_set(l, k - i, jl_get(l, k))
      end
      r = ja_setlen(l, jint(n - i))
      i = 0
    end
  end
  r = ja_setlen(g.u64[JR_JOBS], JV_INT0)
  ; promises that failed with nobody to hear it
  l = g.u64[JR_REJECT]
  n = ja_len(l)
  for k 0 n
    p = jl_get(l, k)
    if (jh(jp(p) + JO_CLS) & 1024) == 0
      jx_reported(p)
    end
  end
  r = ja_setlen(l, JV_INT0)
  w.u64[0] = 0
  ret i
endfn

; ---------------------------------------------------------------- async generators: JO_B is the list of who asked, three values each
fn jx_agask co:i64 mode:i64 v:i64 -> i64
  h = static JH
  p = jx_promise()
  js_push(p)
  l = h.u64[jp(co) + JO_B]
  ja_push(l, jint(mode))
  ja_push(l, v)
  ja_push(l, p)
  if h.u64[jp(co) + JO_LEN] != 2
    jx_agnext(co)
  end
  js_drop(1)
  ret p
endfn

; the first who asked is answered
fn jx_aganswer co:i64 v:i64 done:i64 bad:i64
  h = static JH
  l = h.u64[jp(co) + JO_B]
  if ja_len(l) < 3
    ret
  end
  p = jl_get(l, 2)
  n = ja_len(l)
  for i 3 n
    r = jl_set(l, i - 3, jl_get(l, i))
  end
  js_push(p)
  js_push(v)
  r = ja_setlen(l, jint(n - 3))
  if bad != 0
    jx_reject(p, v)
  else
    jx_settle(p, 1, jx_result(v, done))
  end
  js_drop(2)
endfn

fn jx_agnext co:i64
  h = static JH
  l = h.u64[jp(co) + JO_B]
  loop
    if ja_len(l) < 3
      break
    end
    if h.u64[jp(co) + JO_LEN] == 2
      break
    end
    mode = jival(jl_get(l, 0))
    v = jl_get(l, 1)
    s = h.u64[jp(co) + JO_LEN]
    if s == 0
      if mode != 0
        h.u64[jp(co) + JO_LEN] = 3
        s = 3
      end
    end
    if s == 3
      if mode == 0
        jx_aganswer(co, JV_UNDEF, 1, 0)
      else
        if mode == 2
          jx_aganswer(co, v, 1, 0)
        else
          jx_aganswer(co, v, 1, 1)
        end
      end
    else
      jx_agrun(co, mode, v)
    end
  end
endfn

; it runs on until it yields, waits or ends
fn jx_agrun co:i64 mode:i64 v:i64
  h = static JH
  g = static JG
  r = jx_resume(co, mode, v)
  s = h.u64[jp(co) + JO_LEN]
  if r == JV_EXC
    e = g.u64[JG_EXC]
    g.u64[JG_EXC] = JV_UNDEF
    h.u64[jp(co) + JO_LEN] = 3
    if e == JV_LEAVE
      jx_aganswer(co, g.u64[JR_RETV], 1, 0)
    else
      jx_aganswer(co, e, 1, 1)
    end
  else
    if s == 3
      jx_aganswer(co, r, 1, 0)
    else
      if s == 1
        jx_aganswer(co, r, 0, 0)
      else
        ret
      end
    end
  end
  jx_agnext(co)
endfn

; next, throw and return of a generator
fn jx_gennext co:i64 mode:i64 v:i64 -> i64
  h = static JH
  if jv_cls(co) != JC_GEN
    ret js_type(0, co, JA_msg_notgen)
  end
  s = h.u64[jp(co) + JO_LEN]
  if s == 2
    ret js_type(JA_msg_running, JV_HOLE, 0)
  end
  if s == 0
    if mode != 0
      s = 3
      h.u64[jp(co) + JO_LEN] = 3
    end
  end
  if s == 3
    if mode == 1
      ret js_throw(v)
    end
    if mode == 2
      ret jx_result(v, 1)
    end
    ret jx_result(JV_UNDEF, 1)
  end
  r = jx_resume(co, mode, v)
  if r == JV_EXC
    h.u64[jp(co) + JO_LEN] = 3
    if jgl(JG_EXC) == JV_LEAVE
      jgs(JG_EXC, JV_UNDEF)
      ret jx_result(jgl(JR_RETV), 1)
    end
    ret r
  end
  d = 0
  if h.u64[jp(co) + JO_LEN] == 3
    d = 1
  end
  ret jx_result(r, d)
endfn

; ---------------------------------------------------------------- classes
; fields of a new object: home's list of keys and functions
fn jx_fields home:i64 o:i64 -> i64
  l = jh(jp(home) + JO_B)
  if jv_cls(l) != JC_ARRAY
    ret 1
  end
  ret jx_fieldlist(l, o)
endfn

fn jx_fieldlist l:i64 o:i64 -> i64
  n = ja_len(l)
  i = 0
  while i < n
    f = jl_get(l, i + 1)
    v = JV_UNDEF
    if (f >> 48) == JT_OBJ
      v = js_call0(f, o)
      if v == JV_EXC
        ret v
      end
      if js_callable(v) != 0
        jx_nameit(v, jl_get(l, i))
      end
    end
    jo_def(o, jl_get(l, i), v, JP_ALL)
    i += 2
  end
  ret 1
endfn

; [parent] constructor (or null) on the stack: becomes the class and its prototype. up 1: with a parent
fn jx_class name:i64 up:i64 -> i64
  h = static JH
  g = static JG
  s = static JST
  k = g.u64[JG_SP]
  f = s.u64[k - 1]
  pf = g.u64[JR_FUNCTION]
  pp = g.u64[JR_OBJECT]
  if up != 0
    b = s.u64[k - 2]
    if b == JV_NULL
      pp = JV_NULL
    else
      if js_callable(b) == 0
        ret js_type(JA_msg_extends, b, JA_msg_notctor)
      end
      pf = b
      pp = js_get(b, ja(JA_prototype))
      if pp == JV_EXC
        ret pp
      end
      if (pp >> 48) != JT_OBJ
        if pp != JV_NULL
          ret js_type(JA_msg_extends, b, JA_msg_notctor)
        end
      end
    end
  end
  o = jo_new(JC_OBJECT, pp)
  if up != 0
    k -= 1
  end
  s.u64[k] = o
  if f == JV_NULL
    f = jx_native(JL_defctor, JV_INT0)
    h.u64[jp(f) + JO_CLS] = JC_NATIVE | 2048 | (up << 12)
    jo_add(f, ja(JA_name), name, JP_C)
    h.u64[jp(f) + JO_B] = o
  else
    h.u64[jp(f) + JO_LEN] = o
    i = h.u64[jp(f) + JO_A] & 0xffffffff
    h.u64[i + JI_NAME] = name
    jo_add(f, ja(JA_name), name, JP_C)
  end
  h.u64[jp(f) + JO_PROTO] = pf
  jo_def(f, ja(JA_prototype), o, 0)
  jo_def(o, ja(JA_constructor), f, JP_W | JP_C)
  h.u64[jp(o) + JO_A] = f
  s.u64[k - 1] = f
  g.u64[JG_SP] = k + 1
  ret 1
endfn

; the constructor of a class that has none
fn jl_defctor t:i64 a:i64 n:i64 -> i64
  o = 0
  h = static JH
  me = jgl(JG_CALLEE)
  newt = jgl(JG_NEWT)
  if (newt >> 48) != JT_OBJ
    ret js_type(JA_msg_class, js_fname(me), JA_msg_nonew)
  end
  home = h.u64[jp(me) + JO_B]
  if h.u64[jp(me) + JO_CLS] & 4096 != 0
    k = jgl(JG_SP)
    js_push(js_proto(me))
    js_push(JV_UNDEF)
    for i 0 n
      js_push(js_st(a + i))
    end
    o = js_newat(k, n, newt)
    if o == JV_EXC
      ret o
    end
  else
    p = js_get(newt, ja(JA_prototype))
    if (p >> 48) != JT_OBJ
      p = jgl(JR_OBJECT)
    end
    o = jo_new(JC_OBJECT, p)
  end
  js_push(o)
  r = jx_fields(home, o)
  js_drop(1)
  if r == JV_EXC
    ret r
  end
  ret o
endfn

fn js_isinst v:i64 f:i64 -> i64
  if (f >> 48) != JT_OBJ
    ret js_type(JA_msg_instof, JV_HOLE, 0)
  end
  g = js_get(f, jgl(JR_SYMHAS))
  if g == JV_EXC
    ret g
  end
  if js_callable(g) != 0
    r = js_call1(g, f, v)
    if r == JV_EXC
      ret r
    end
    ret js_true(r)
  end
  if js_callable(f) == 0
    ret js_type(JA_msg_instof, JV_HOLE, 0)
  end
  ret js_plaininst(v, f)
endfn

fn js_plaininst v:i64 f:i64 -> i64
  while jv_cls(f) == JC_BOUND
    f = jh(jp(f) + JO_A)
  end
  if (v >> 48) != JT_OBJ
    ret 0
  end
  p = js_get(f, ja(JA_prototype))
  if p == JV_EXC
    ret p
  end
  n = 0
  while n < 1000
    v = js_proto(v)
    if v == p
      ret 1
    end
    if (v >> 48) != JT_OBJ
      ret 0
    end
    n += 1
  end
  ret 0
endfn

fn jx_closure i:i64 fr:i64 -> i64
  h = static JH
  r = static JFR
  s = static JST
  f = jo_new(JC_FUNC, jgl(JR_FUNCTION))
  p = jp(f)
  h.u64[p + JO_A] = jref(i)
  c = h.u64[i + JI_CAPS] & 0xffffffff
  if h.u64[i + JI_FLAGS] & JF_ASYNC != 0
    h.u64[p + JO_PROTO] = jgl(JR_ASYNCFN)
  end
  if c == 0
    ret f
  end
  n = h.u64[c + 1]
  q = jv_vals(n, JV_UNDEF)
  h.u64[p + JO_B] = jref(q)
  bp = r.u64[fr + JF_BP]
  up = 0
  if fr >= 0
    up = h.u64[jp(r.u64[fr + JF_FN]) + JO_B] & 0xffffffff
  end
  for k 0 n
    w = h.u64[c + 2 + k]
    if w & 1 != 0
      h.u64[q + 1 + k] = h.u64[up + 1 + (w >> 1)]
    else
      h.u64[q + 1 + k] = s.u64[bp + (w >> 1)]
    end
  end
  ret f
endfn

; names of the whole page
fn jx_global k:i64 -> i64
  h = static JH
  g = static JG
  e = jo_find(jp(g.u64[JR_LEX]), k)
  if e != 0
    v = h.u64[e + 1]
    if v == JV_HOLE
      ret js_fail(JR_REFERR, JA_msg_tdz, k, 0)
    end
    ret v
  end
  o = g.u64[JR_WINDOW]
  e = jo_find(jp(o), k)
  if e != 0
    v = h.u64[e + 1]
    if (v >> 48) != JT_REF
      ret v
    end
  end
  if js_has(o, k) != 0
    ret js_get(o, k)
  end
  ret js_fail(JR_REFERR, 0, js_keystr(k), JA_msg_undef)
endfn

fn jx_setglobal k:i64 v:i64 -> i64
  h = static JH
  e = jo_find(jp(jgl(JR_LEX)), k)
  if e != 0
    if (jp_flags(e) & JP_W) == 0
      ret js_type(JA_msg_const, JV_HOLE, 0)
    end
    h.u64[e + 1] = v
    ret v
  end
  w = jgl(JR_WINDOW)
  ; a name nobody made known, in strict code
  if jx_strict() != 0
    if js_has(w, k) == 0
      ret js_fail(JR_REFERR, 0, k, JA_msg_undef)
    end
  end
  ret js_set(w, k, v)
endfn

fn jx_deflex k:i64 v:i64
  jo_def(jgl(JR_LEX), k, v, JP_W)
endfn

; ---------------------------------------------------------------- the machine
; the top frame runs until the one a built-in function waits for ends. ex 1: it begins with an error (in JG_EXC). Returns the answer or JV_EXC
fn js_run ex:i64 -> i64
  v = 0
  k = 0
  i = 0
  y = 0
  h = static JH
  s = static JST
  g = static JG
  ev = 1 + ex
  pc = 0
  sp = 0
  bp = 0
  kb = 0
  code = 0
  cb = 0
  loop
    if ev != 0
      if ev == 2
        g.u64[JG_SP] = sp
        k = js_unwind()
        if k == 0
          ret JV_EXC
        end
        if k == 2
          ret g.u64[JR_RES]
        end
      end
      r = static JFR
      q = (g.u64[JG_FP] - 1) * 16
      pc = r.u64[q + JF_PC]
      bp = r.u64[q + JF_BP]
      i = r.u64[q + JF_INFO]
      code = (h.u64[i + JI_CODE] & 0xffffffff) * 2 + 2
      kb = (h.u64[i + JI_KONST] & 0xffffffff) + 1
      cb = (h.u64[(r.u64[q + JF_FN] & 0xffffffff) + JO_B] & 0xffffffff) + 1
      sp = g.u64[JG_SP]
      ev = 0
      if g.u64[1] < 0
        jh_collect(sp)
      end
      if g.u64[JG_DEAD] != 0
        ev = 2
        g.u64[JG_EXC] = JV_UNDEF
        cont
      end
      f = g.u64[JG_FUEL] - 1
      g.u64[JG_FUEL] = f
      if f < 0
        g.u64[JG_DEAD] = 2
        ev = 2
        g.u64[JG_EXC] = JV_UNDEF
        cont
      end
    end
    w = h.u32[code + pc]
    pc += 1
    op = w & 255
    a = w >> 8
    if op < 64
      if op < JB_GETG
        if op < JB_RROT4
          if op < JB_HOLE
            if op < JB_NULL
              if op < JB_INT
                if op == JB_CONST
                  s.u64[sp] = h.u64[kb + a]
                  sp += 1
                end
              else
                if op == JB_INT
                  s.u64[sp] = JV_INT0 | (sar(a << 40, 40) & JLOW)
                  sp += 1
                else
                  if op == JB_UNDEF
                    s.u64[sp] = JV_UNDEF
                    sp += 1
                  end
                end
              end
            else
              if op < JB_TRUE
                if op == JB_NULL
                  s.u64[sp] = JV_NULL
                  sp += 1
                end
              else
                if op == JB_TRUE
                  s.u64[sp] = JV_TRUE
                  sp += 1
                else
                  if op == JB_FALSE
                    s.u64[sp] = JV_FALSE
                    sp += 1
                  end
                end
              end
            end
          else
            if op < JB_POP
              if op < JB_DUP
                if op == JB_HOLE
                  s.u64[sp] = JV_HOLE
                  sp += 1
                end
              else
                if op == JB_DUP
                  s.u64[sp] = s.u64[sp - 1]
                  sp += 1
                else
                  if op == JB_DUP2
                    s.u64[sp] = s.u64[sp - 2]
                    s.u64[sp + 1] = s.u64[sp - 1]
                    sp += 2
                  end
                end
              end
            else
              if op < JB_ROT3
                if op == JB_POP
                  sp -= 1
                else
                  if op == JB_SWAP
                    v = s.u64[sp - 1]
                    s.u64[sp - 1] = s.u64[sp - 2]
                    s.u64[sp - 2] = v
                  end
                end
              else
                if op == JB_ROT3
                  v = s.u64[sp - 3]
                  s.u64[sp - 3] = s.u64[sp - 2]
                  s.u64[sp - 2] = s.u64[sp - 1]
                  s.u64[sp - 1] = v
                else
                  if op == JB_RROT3
                    v = s.u64[sp - 1]
                    s.u64[sp - 1] = s.u64[sp - 2]
                    s.u64[sp - 2] = s.u64[sp - 3]
                    s.u64[sp - 3] = v
                  end
                end
              end
            end
          end
        else
          if op < JB_POPC
            if op < JB_POPL
              if op < JB_GETL
                if op == JB_RROT4
                  v = s.u64[sp - 1]
                  s.u64[sp - 1] = s.u64[sp - 2]
                  s.u64[sp - 2] = s.u64[sp - 3]
                  s.u64[sp - 3] = s.u64[sp - 4]
                  s.u64[sp - 4] = v
                end
              else
                if op == JB_GETL
                  s.u64[sp] = s.u64[bp + a]
                  sp += 1
                else
                  if op == JB_SETL
                    s.u64[bp + a] = s.u64[sp - 1]
                  end
                end
              end
            else
              if op < JB_GETC
                if op == JB_POPL
                  sp -= 1
                  s.u64[bp + a] = s.u64[sp]
                end
              else
                if op == JB_GETC
                  v = h.u64[(s.u64[bp + a] & 0xffffffff) + 1]
                  s.u64[sp] = v
                  sp += 1
                  if v == JV_HOLE
                    v = js_fail(JR_REFERR, JA_msg_tdz, JV_HOLE, 0)
                    ev = 2
                  end
                else
                  if op == JB_SETC
                    k = (s.u64[bp + a] & 0xffffffff) + 1
                    if h.u64[k] == JV_HOLE
                      v = js_fail(JR_REFERR, JA_msg_tdz, JV_HOLE, 0)
                      ev = 2
                    else
                      h.u64[k] = s.u64[sp - 1]
                    end
                  end
                end
              end
            end
          else
            if op < JB_NEWCU
              if op < JB_GETU
                if op == JB_POPC
                  sp -= 1
                  h.u64[(s.u64[bp + a] & 0xffffffff) + 1] = s.u64[sp]
                end
              else
                if op == JB_GETU
                  v = h.u64[(h.u64[cb + a] & 0xffffffff) + 1]
                  s.u64[sp] = v
                  sp += 1
                  if v == JV_HOLE
                    v = js_fail(JR_REFERR, JA_msg_tdz, JV_HOLE, 0)
                    ev = 2
                  end
                else
                  if op == JB_SETU
                    h.u64[(h.u64[cb + a] & 0xffffffff) + 1] = s.u64[sp - 1]
                  end
                end
              end
            else
              if op < JB_WRAPC
                if op == JB_NEWCU
                  k = jv_vals(1, JV_UNDEF)
                  s.u64[bp + a] = JV_REF0 | k
                else
                  if op == JB_NEWCH
                    k = jv_vals(1, JV_HOLE)
                    s.u64[bp + a] = JV_REF0 | k
                  end
                end
              else
                if op == JB_WRAPC
                  k = jv_vals(1, s.u64[bp + a])
                  s.u64[bp + a] = JV_REF0 | k
                else
                  if op == JB_COPYC
                    k = jv_vals(1, h.u64[(s.u64[bp + a] & 0xffffffff) + 1])
                    s.u64[bp + a] = JV_REF0 | k
                  end
                end
              end
            end
          end
        end
      else
        if op < JB_SETP
          if op < JB_THIS
            if op < JB_DEFV
              if op < JB_SETG
                if op == JB_GETG
                  g.u64[JG_SP] = sp
                  v = jx_global(h.u64[kb + a])
                  s.u64[sp] = v
                  sp += 1
                  if v == JV_EXC
                    ev = 2
                  end
                end
              else
                if op == JB_SETG
                  g.u64[JG_SP] = sp
                  v = jx_setglobal(h.u64[kb + a], s.u64[sp - 1])
                  if g.u64[JG_MISS] != 0
                    v = jx_missed(g.u64[JR_WINDOW], h.u64[kb + a], v)
                  end
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  if op == JB_TYPG
                    g.u64[JG_SP] = sp
                    v = h.u64[kb + a]
                    k = jo_find(jp(g.u64[JR_LEX]), v)
                    if k != 0
                      v = h.u64[k + 1]
                    else
                      v = js_get(g.u64[JR_WINDOW], v)
                    end
                    if v == JV_EXC
                      ev = 2
                    else
                      s.u64[sp] = js_typeof(v)
                    end
                    sp += 1
                  end
                end
              end
            else
              if op < JB_DEFL
                if op == JB_DEFV
                  v = h.u64[kb + a]
                  if js_own(g.u64[JR_WINDOW], v) == JV_HOLE
                    jo_add(g.u64[JR_WINDOW], v, JV_UNDEF, JP_W | JP_E)
                  end
                end
              else
                if op == JB_DEFL
                  sp -= 1
                  jx_deflex(h.u64[kb + a], s.u64[sp])
                else
                  if op == JB_KONST
                    v = js_type(JA_msg_const, JV_HOLE, 0)
                    ev = 2
                  end
                end
              end
            end
          else
            if op < JB_HOME
              if op < JB_NEWT
                if op == JB_THIS
                  s.u64[sp] = s.u64[bp - 1]
                  sp += 1
                end
              else
                if op == JB_NEWT
                  r = static JFR
                  q = (g.u64[JG_FP] - 1) * 16
                  if op == JB_NEWT
                    s.u64[sp] = r.u64[q + JF_NEWT]
                  else
                    s.u64[sp] = r.u64[q + JF_FN]
                  end
                  sp += 1
                else
                  if op == JB_SELF
                    r = static JFR
                    q = (g.u64[JG_FP] - 1) * 16
                    if op == JB_NEWT
                      s.u64[sp] = r.u64[q + JF_NEWT]
                    else
                      s.u64[sp] = r.u64[q + JF_FN]
                    end
                    sp += 1
                  end
                end
              end
            else
              if op < JB_GETP
                if op == JB_HOME
                  r = static JFR
                  q = (g.u64[JG_FP] - 1) * 16
                  v = h.u64[(r.u64[q + JF_FN] & 0xffffffff) + JO_LEN]
                  if (v >> 48) != JT_OBJ
                    v = JV_UNDEF
                  end
                  s.u64[sp] = v
                  sp += 1
                else
                  if op == JB_TDZ
                    v = js_fail(JR_REFERR, JA_msg_tdz, JV_HOLE, 0)
                    ev = 2
                  end
                end
              else
                if op == JB_GETP
                  g.u64[JG_SP] = sp
                  v = js_get(s.u64[sp - 1], h.u64[kb + a])
                  s.u64[sp - 1] = v
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  if op == JB_GETP2
                    g.u64[JG_SP] = sp
                    v = js_get(s.u64[sp - 1], h.u64[kb + a])
                    s.u64[sp] = v
                    sp += 1
                    if v == JV_EXC
                      ev = 2
                    else
                      if (v >> 48) != JT_OBJ
                        ; the likely next thing is a call: say what is missing by name
                        if (h.u32[code + pc] & 255) == JB_SWAP
                          g.u64[JR_HOLD] = h.u64[kb + a]
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        else
          if op < JB_INITE
            if op < JB_SETE
              if op < JB_GETE
                if op == JB_SETP
                  g.u64[JG_SP] = sp
                  v = js_set(s.u64[sp - 2], h.u64[kb + a], s.u64[sp - 1])
                  if g.u64[JG_MISS] != 0
                    v = jx_missed(s.u64[sp - 2], h.u64[kb + a], v)
                  end
                  sp -= 1
                  s.u64[sp - 1] = s.u64[sp]
                  if v == JV_EXC
                    ev = 2
                  end
                end
              else
                if op == JB_GETE
                  x = s.u64[sp - 2]
                  y = s.u64[sp - 1]
                  v = JV_HOLE
                  if (y >> 48) == JT_INT
                    if (x >> 48) == JT_OBJ
                      if (h.u64[(x & 0xffffffff) + JO_CLS] & 255) == JC_ARRAY
                        v = jl_get(x, y & JLOW)
                      end
                    end
                  end
                  if v == JV_HOLE
                    g.u64[JG_SP] = sp
                    oc_ = 0
                    if x == JV_UNDEF
                      if (y >> 48) == JT_OBJ
                        oc_ = 1
                      end
                    end
                    if oc_ == 0
                      if x == JV_NULL
                        if (y >> 48) == JT_OBJ
                          oc_ = 1
                        end
                      end
                    end
                    if oc_ != 0
                      y = ja(JA_msg_object)
                    end
                    y = js_pkey(y)
                    if y == JV_EXC
                      v = y
                    else
                      v = js_get(x, y)
                    end
                  end
                  if op == JB_GETE
                    sp -= 1
                  end
                  s.u64[sp - 1] = v
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  if op == JB_GETE2
                    x = s.u64[sp - 2]
                    y = s.u64[sp - 1]
                    v = JV_HOLE
                    if (y >> 48) == JT_INT
                      if (x >> 48) == JT_OBJ
                        if (h.u64[(x & 0xffffffff) + JO_CLS] & 255) == JC_ARRAY
                          v = jl_get(x, y & JLOW)
                        end
                      end
                    end
                    if v == JV_HOLE
                      g.u64[JG_SP] = sp
                      oc_ = 0
                      if x == JV_UNDEF
                        if (y >> 48) == JT_OBJ
                          oc_ = 1
                        end
                      end
                      if oc_ == 0
                        if x == JV_NULL
                          if (y >> 48) == JT_OBJ
                            oc_ = 1
                          end
                        end
                      end
                      if oc_ != 0
                        y = ja(JA_msg_object)
                      end
                      y = js_pkey(y)
                      if y == JV_EXC
                        v = y
                      else
                        v = js_get(x, y)
                      end
                    end
                    if op == JB_GETE
                      sp -= 1
                    end
                    s.u64[sp - 1] = v
                    if v == JV_EXC
                      ev = 2
                    end
                  end
                end
              end
            else
              if op < JB_DELE
                if op == JB_SETE
                  g.u64[JG_SP] = sp
                  y = js_pkey(s.u64[sp - 2])
                  if y == JV_EXC
                    ev = 2
                    cont
                  end
                  v = js_set(s.u64[sp - 3], y, s.u64[sp - 1])
                  if g.u64[JG_MISS] != 0
                    v = jx_missed(s.u64[sp - 3], y, v)
                  end
                  sp -= 2
                  s.u64[sp - 1] = s.u64[sp + 1]
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  if op == JB_DELP
                    g.u64[JG_SP] = sp
                    v = js_delete(s.u64[sp - 1], h.u64[kb + a])
                    if v == JV_FALSE
                      g.u64[JG_MISS] = 4
                      v = jx_missed(s.u64[sp - 1], h.u64[kb + a], v)
                    end
                    s.u64[sp - 1] = v
                    if v == JV_EXC
                      ev = 2
                    end
                  end
                end
              else
                if op == JB_DELE
                  g.u64[JG_SP] = sp
                  y = js_pkey(s.u64[sp - 1])
                  v = y
                  if y != JV_EXC
                    v = js_delete(s.u64[sp - 2], y)
                  end
                  if v == JV_FALSE
                    g.u64[JG_MISS] = 4
                    v = jx_missed(s.u64[sp - 2], y, v)
                  end
                  sp -= 1
                  s.u64[sp - 1] = v
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  if op == JB_INITP
                    sp -= 1
                    v = h.u64[kb + a]
                    if v == ja(JA_proto)
                      y = s.u64[sp]
                      oc_ = 0
                      if (y >> 48) == JT_OBJ
                        oc_ = 1
                      end
                      if oc_ == 0
                        if y == JV_NULL
                          oc_ = 1
                        end
                      end
                      if oc_ != 0
                        h.u64[jp(s.u64[sp - 1]) + JO_PROTO] = y
                      end
                    else
                      jo_def(s.u64[sp - 1], v, s.u64[sp], JP_ALL)
                    end
                  end
                end
              end
            end
          else
            if op < JB_RESTO
              if op < JB_INITA
                if op == JB_INITE
                  sp -= 2
                  k = JP_ALL
                  v = s.u64[sp + 1]
                  if a != 0
                    if a == 3
                      k = JP_W | JP_C
                    end
                    h.u64[jp(v) + JO_LEN] = s.u64[sp - 1]
                  end
                  if js_callable(v) != 0
                    jx_nameit(v, s.u64[sp])
                  end
                  jo_def(s.u64[sp - 1], s.u64[sp], v, k)
                end
              else
                if op == JB_INITA
                  g.u64[JG_SP] = sp
                  if a >= 8
                    sp -= 1
                    v = s.u64[sp]
                    if a == 8
                      h.u64[jp(v) + JO_LEN] = s.u64[sp - 1]
                      v = js_call0(v, s.u64[sp - 1])
                    else
                      n = ja_len(v)
                      y = jl_get(v, 1)
                      if (y >> 48) == JT_OBJ
                        h.u64[jp(y) + JO_LEN] = s.u64[sp - 1]
                      end
                      v = jx_fieldlist(v, s.u64[sp - 1])
                    end
                    if v == JV_EXC
                      ev = 2
                    end
                  else
                    sp -= 2
                    v = s.u64[sp + 1]
                    h.u64[jp(v) + JO_LEN] = s.u64[sp - 1]
                    k = JP_C
                    if a & 4 != 0
                      k = JP_C | JP_E
                    end
                    js_accessor(s.u64[sp - 1], s.u64[sp], a & 3, v, k)
                    y = s.u64[sp]
                    if (y >> 48) == JT_STR
                      if a & 1 != 0
                        y = js_cat(ja(JA_msg_get), y)
                      else
                        y = js_cat(ja(JA_msg_set), y)
                      end
                      h.u64[(h.u64[jp(v) + JO_A] & 0xffffffff) + JI_NAME] = y
                    end
                  end
                else
                  if op == JB_COPYO
                    g.u64[JG_SP] = sp
                    v = js_copy(s.u64[sp - 2], s.u64[sp - 1], 0)
                    sp -= 1
                    if v == JV_EXC
                      ev = 2
                    end
                  end
                end
              end
            else
              if op < JB_SSET
                if op == JB_RESTO
                  g.u64[JG_SP] = sp
                  v = jo_plain()
                  js_push(v)
                  v = js_copy(v, s.u64[sp - 2], s.u64[sp - 1])
                  sp -= 1
                  s.u64[sp - 1] = v
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  if op == JB_SGET
                    ; home, key, this
                    g.u64[JG_SP] = sp
                    y = js_pkey(s.u64[sp - 2])
                    v = JV_UNDEF
                    x = s.u64[sp - 3]
                    if (x >> 48) == JT_OBJ
                      v = js_getfrom(js_proto(x), y, s.u64[sp - 1])
                    end
                    sp -= 2
                    s.u64[sp - 1] = v
                    if v == JV_EXC
                      ev = 2
                    end
                  end
                end
              else
                if op == JB_SSET
                  ; home, key, this, value
                  g.u64[JG_SP] = sp
                  v = js_set(s.u64[sp - 2], js_pkey(s.u64[sp - 3]), s.u64[sp - 1])
                  sp -= 3
                  s.u64[sp - 1] = s.u64[sp + 2]
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  if op == JB_KEY
                    v = s.u64[sp - 1]
                    oc_ = 0
                    if (v >> 48) != JT_INT
                      oc_ = 1
                    end
                    if oc_ == 0
                      if v & JLOW >= 0xffffffff
                        oc_ = 1
                      end
                    end
                    if oc_ != 0
                      g.u64[JG_SP] = sp
                      v = js_pkey(v)
                      s.u64[sp - 1] = v
                      if v == JV_EXC
                        ev = 2
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
      cont
    end
    if op < 96
      if op < JB_IN
        sp -= 1
        x = s.u64[sp - 1]
        y = s.u64[sp]
        if (x >> 48) == JT_INT
          if (y >> 48) == JT_INT
            ; both whole: the common case, here
            i = sar(x << 16, 16)
            j = sar(y << 16, 16)
            k = -1
            if op < JB_AND
              if op == JB_ADD
                i = i + j
                k = 0
              else
                if op == JB_SUB
                  i = i - j
                  k = 0
                end
              end
              oc_ = 0
              if k == 0
                if ((i + 0x800000000000) >> 48) == 0
                  oc_ = 1
                end
              end
              if oc_ != 0
                v = JV_INT0 | (i & JLOW)
              else
                if op == JB_MUL
                  v = jn_mul(x, y)
                else
                  if k == 0
                    v = jn_i(i)
                  else
                    v = js_arith(op, x, y)
                  end
                end
              end
            else
              if op < JB_EQ
                if op == JB_AND
                  v = JV_INT0 | (sar((i & j) << 32, 32) & JLOW)
                else
                  if op == JB_OR
                    v = JV_INT0 | (sar((i | j) << 32, 32) & JLOW)
                  else
                    v = js_arith(op, x, y)
                  end
                end
              else
                k = 0
                if op < JB_LT
                  if op < JB_SEQ
                    if op == JB_EQ
                      if i == j
                        k = 1
                      end
                    else
                      if op == JB_NE
                        if i != j
                          k = 1
                        end
                      end
                    end
                  else
                    if op == JB_SEQ
                      if i == j
                        k = 1
                      end
                    else
                      if op == JB_SNE
                        if i != j
                          k = 1
                        end
                      end
                    end
                  end
                else
                  if op < JB_LE
                    if op == JB_LT
                      if i < j
                        k = 1
                      end
                    else
                      if op == JB_GT
                        if i > j
                          k = 1
                        end
                      end
                    end
                  else
                    if op == JB_LE
                      if i <= j
                        k = 1
                      end
                    else
                      if op == JB_GE
                        if i >= j
                          k = 1
                        end
                      end
                    end
                  end
                end
                v = JV_FALSE - k + k * 2
              end
            end
            s.u64[sp - 1] = v
            cont
          end
        end
        g.u64[JG_SP] = sp + 1
        if op < JB_SNE
          if op < JB_NE
            if op == JB_ADD
              oc_ = 0
              if (x >> 48) == JT_STR
                if (y >> 48) == JT_STR
                  oc_ = 1
                end
              end
              if oc_ != 0
                v = js_cat(x, y)
              else
                v = js_plus(x, y)
              end
            else
              if op == JB_EQ
                v = js_eq(x, y)
                if v != JV_EXC
                  v = jbool(v)
                end
              else
                v = js_arith(op, x, y)
              end
            end
          else
            if op == JB_NE
              v = js_eq(x, y)
              if v != JV_EXC
                v = jbool(1 - v)
              end
            else
              if op == JB_SEQ
                v = jbool(js_seq(x, y))
              else
                v = js_arith(op, x, y)
              end
            end
          end
        else
          if op < JB_GT
            if op == JB_SNE
              v = jbool(1 - js_seq(x, y))
            else
              if op == JB_LT
                v = js_less(x, y, 0)
                if v != JV_EXC
                  v = jbool((v + 1) >> 1)
                end
              else
                v = js_arith(op, x, y)
              end
            end
          else
            if op < JB_LE
              if op == JB_GT
                v = js_less(y, x, 1)
                if v != JV_EXC
                  v = jbool((v + 1) >> 1)
                end
              else
                v = js_arith(op, x, y)
              end
            else
              if op == JB_LE
                v = js_less(y, x, 1)
                if v != JV_EXC
                  if v == 0
                    v = JV_TRUE
                  else
                    v = JV_FALSE
                  end
                end
              else
                if op == JB_GE
                  v = js_less(x, y, 0)
                  if v != JV_EXC
                    if v == 0
                      v = JV_TRUE
                    else
                      v = JV_FALSE
                    end
                  end
                else
                  v = js_arith(op, x, y)
                end
              end
            end
          end
        end
        s.u64[sp - 1] = v
        if v == JV_EXC
          ev = 2
        end
        cont
      end
      g.u64[JG_SP] = sp
      v = s.u64[sp - 1]
      if op < JB_PLUS
        if op < JB_NOT
          if op == JB_IN
            sp -= 1
            y = v
            if (y >> 48) != JT_OBJ
              v = js_type(JA_msg_in, y, 0)
            else
              x = js_pkey(s.u64[sp - 1])
              v = x
              if x != JV_EXC
                v = js_has(y, x)
                if v != JV_EXC
                  v = jbool(v)
                end
              end
            end
          else
            if op == JB_INST
              sp -= 1
              v = js_isinst(s.u64[sp - 1], v)
              if v != JV_EXC
                v = jbool(v)
              end
            end
          end
        else
          if op < JB_BNOT
            if op == JB_NOT
              k = js_true(v)
              v = JV_TRUE
              if k != 0
                v = JV_FALSE
              end
            end
          else
            if op == JB_BNOT
              v = js_numeric(v)
              if (v >> 48) == JT_BIG
                v = jq_add(jq_minus(v), jq_of(1, 0, 0), 1)
              else
                if v != JV_EXC
                  v = jint(~jn_i32(v))
                end
              end
            else
              if op == JB_NEG
                v = js_numeric(v)
                if (v >> 48) == JT_BIG
                  v = jq_minus(v)
                else
                  if v != JV_EXC
                    v = jn_neg(v)
                  end
                end
              end
            end
          end
        end
      else
        if op < JB_INC
          if op < JB_TYPEOF
            if op == JB_PLUS
              v = js_num(v)
            end
          else
            if op == JB_TYPEOF
              v = js_typeof(v)
            else
              if op == JB_VOID
                v = JV_UNDEF
              end
            end
          end
        else
          if op < JB_DEC
            if op == JB_INC
              if (v >> 48) != JT_INT
                v = js_numeric(v)
              end
              if (v >> 48) == JT_BIG
                v = jq_add(v, jq_of(1, 0, 0), op - JB_INC)
              else
                if v != JV_EXC
                  if op == JB_INC
                    v = jn_add(v, JV_INT0 + 1)
                  else
                    v = jn_sub(v, JV_INT0 + 1)
                  end
                end
              end
            end
          else
            if op == JB_DEC
              if (v >> 48) != JT_INT
                v = js_numeric(v)
              end
              if (v >> 48) == JT_BIG
                v = jq_add(v, jq_of(1, 0, 0), op - JB_INC)
              else
                if v != JV_EXC
                  if op == JB_INC
                    v = jn_add(v, JV_INT0 + 1)
                  else
                    v = jn_sub(v, JV_INT0 + 1)
                  end
                end
              end
            else
              if op == JB_NUM
                v = js_numeric(v)
              end
            end
          end
        end
      end
      s.u64[sp - 1] = v
      if v == JV_EXC
        ev = 2
      end
      cont
    end
    if op < 104
      if op < JB_JTK
        if op < JB_JT
          if op == JB_JMP
            if a < pc
              pc = a
              k = g.u64[JG_FUEL] - 1
              g.u64[JG_FUEL] = k
              if g.u64[1] < 0
                jh_collect(sp)
              end
              oc_ = 0
              if k < 0
                oc_ = 1
              end
              if oc_ == 0
                if g.u64[JG_DEAD] != 0
                  oc_ = 1
                end
              end
              if oc_ != 0
                if g.u64[JG_DEAD] == 0
                  g.u64[JG_DEAD] = 2
                end
                ev = 2
              end
            else
              pc = a
            end
          else
            if op == JB_JF
              sp -= 1
              v = s.u64[sp]
              if v == JV_TRUE
                k = 1
              else
                if v == JV_FALSE
                  k = 0
                else
                  k = js_true(v)
                end
              end
              if op - JB_JF == k
                if a < pc
                  k = g.u64[JG_FUEL] - 1
                  g.u64[JG_FUEL] = k
                  if g.u64[1] < 0
                    jh_collect(sp)
                  end
                  oc_ = 0
                  if k < 0
                    oc_ = 1
                  end
                  if oc_ == 0
                    if g.u64[JG_DEAD] != 0
                      oc_ = 1
                    end
                  end
                  if oc_ != 0
                    if g.u64[JG_DEAD] == 0
                      g.u64[JG_DEAD] = 2
                    end
                    ev = 2
                  end
                end
                pc = a
              end
            end
          end
        else
          if op == JB_JT
            sp -= 1
            v = s.u64[sp]
            if v == JV_TRUE
              k = 1
            else
              if v == JV_FALSE
                k = 0
              else
                k = js_true(v)
              end
            end
            if op - JB_JF == k
              if a < pc
                k = g.u64[JG_FUEL] - 1
                g.u64[JG_FUEL] = k
                if g.u64[1] < 0
                  jh_collect(sp)
                end
                oc_ = 0
                if k < 0
                  oc_ = 1
                end
                if oc_ == 0
                  if g.u64[JG_DEAD] != 0
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  if g.u64[JG_DEAD] == 0
                    g.u64[JG_DEAD] = 2
                  end
                  ev = 2
                end
              end
              pc = a
            end
          else
            if op == JB_JFK
              if js_true(s.u64[sp - 1]) != 0
                sp -= 1
              else
                pc = a
              end
            end
          end
        end
      else
        if op < JB_JNUL
          if op == JB_JTK
            if js_true(s.u64[sp - 1]) != 0
              pc = a
            else
              sp -= 1
            end
          else
            if op == JB_JNNK
              v = s.u64[sp - 1]
              oc_ = 0
              if v == JV_UNDEF
                oc_ = 1
              end
              if oc_ == 0
                if v == JV_NULL
                  oc_ = 1
                end
              end
              if oc_ != 0
                sp -= 1
              else
                pc = a
              end
            end
          end
        else
          if op == JB_JNUL
            v = s.u64[sp - 1]
            oc_ = 0
            if v == JV_UNDEF
              oc_ = 1
            end
            if oc_ == 0
              if v == JV_NULL
                oc_ = 1
              end
            end
            if oc_ != 0
              s.u64[sp - 1] = JV_UNDEF
              pc = a
            end
          else
            if op == JB_JDEF
              if s.u64[sp - 1] == JV_UNDEF
                sp -= 1
              else
                pc = a
              end
            end
          end
        end
      end
      cont
    end
    if op < 112
      r = static JFR
      q = (g.u64[JG_FP] - 1) * 16
      r.u64[q + JF_PC] = pc
      g.u64[JG_SP] = sp
      if op < JB_SUPER
        if op < JB_CALLA
          if op == JB_CALL
            k = sp - a - 2
            v = js_enterfn(k, a, JV_UNDEF, 0)
            if v == 1
              ev = 1
              cont
            end
            if v == JV_EXC
              ev = 2
              cont
            end
            s.u64[k] = g.u64[JR_RES]
            sp = k + 1
            if g.u64[1] < 0
              jh_collect(sp)
            end
          else
            if op == JB_NEW
              k = sp - a - 2
              v = js_make(k, a, s.u64[k], 0)
              if v == 1
                ev = 1
                cont
              end
              if v == JV_EXC
                ev = 2
                cont
              end
              s.u64[k] = g.u64[JR_RES]
              sp = k + 1
              if g.u64[1] < 0
                jh_collect(sp)
              end
            end
          end
        else
          if op == JB_CALLA
            k = sp - 3
            n = js_lay(s.u64[sp - 1])
            if n < 0
              v = js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
            else
              if op == JB_CALLA
                v = js_enterfn(k, n, JV_UNDEF, 0)
              else
                if op == JB_NEWA
                  v = js_make(k, n, s.u64[k], 0)
                else
                  y = s.u64[k + 1]
                  s.u64[k] = js_proto(h.u64[jp(s.u64[k]) + JO_A])
                  v = js_make(k, n, y, 0)
                end
              end
            end
            if v == 1
              ev = 1
              cont
            end
            if v == JV_EXC
              ev = 2
              cont
            end
            s.u64[k] = g.u64[JR_RES]
            sp = k + 1
          else
            if op == JB_NEWA
              k = sp - 3
              n = js_lay(s.u64[sp - 1])
              if n < 0
                v = js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
              else
                if op == JB_CALLA
                  v = js_enterfn(k, n, JV_UNDEF, 0)
                else
                  if op == JB_NEWA
                    v = js_make(k, n, s.u64[k], 0)
                  else
                    y = s.u64[k + 1]
                    s.u64[k] = js_proto(h.u64[jp(s.u64[k]) + JO_A])
                    v = js_make(k, n, y, 0)
                  end
                end
              end
              if v == 1
                ev = 1
                cont
              end
              if v == JV_EXC
                ev = 2
                cont
              end
              s.u64[k] = g.u64[JR_RES]
              sp = k + 1
            end
          end
        end
      else
        if op < JB_RET
          if op == JB_SUPER
            k = sp - a - 2
            y = s.u64[k + 1]
            s.u64[k] = js_proto(h.u64[jp(s.u64[k]) + JO_A])
            v = js_make(k, a, y, 0)
            if v == 1
              ev = 1
              cont
            end
            if v == JV_EXC
              ev = 2
              cont
            end
            s.u64[k] = g.u64[JR_RES]
            sp = k + 1
          else
            if op == JB_SUPERA
              k = sp - 3
              n = js_lay(s.u64[sp - 1])
              if n < 0
                v = js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
              else
                if op == JB_CALLA
                  v = js_enterfn(k, n, JV_UNDEF, 0)
                else
                  if op == JB_NEWA
                    v = js_make(k, n, s.u64[k], 0)
                  else
                    y = s.u64[k + 1]
                    s.u64[k] = js_proto(h.u64[jp(s.u64[k]) + JO_A])
                    v = js_make(k, n, y, 0)
                  end
                end
              end
              if v == 1
                ev = 1
                cont
              end
              if v == JV_EXC
                ev = 2
                cont
              end
              s.u64[k] = g.u64[JR_RES]
              sp = k + 1
            end
          end
        else
          if op == JB_RET
            if op == JB_RETD
              sp -= 1
              y = s.u64[sp]
              v = s.u64[sp - 1]
              if (v >> 48) != JT_OBJ
                v = y
                if y == JV_HOLE
                  v = js_fail(JR_REFERR, JA_msg_nosuper, JV_HOLE, 0)
                  ev = 2
                  cont
                end
              end
            else
              v = s.u64[sp - 1]
            end
            k = r.u64[q + JF_HOW]
            if (k & JFH_NEW) != 0
              if (v >> 48) != JT_OBJ
                v = s.u64[bp - 1]
              end
            end
            y = r.u64[q + JF_CO]
            if y != 0
              h.u64[jp(y) + JO_LEN] = 3
              if jo_cls(y) == JC_ASYNC
                jx_fulfil(h.u64[jp(y) + JO_B], v)
                v = h.u64[jp(y) + JO_B]
              end
            end
            g.u64[JG_FP] = g.u64[JG_FP] - 1
            g.u64[JG_TR] = r.u64[q + JF_TR]
            s.u64[bp - 2] = v
            g.u64[JG_SP] = bp - 1
            if k & JFH_ENTRY != 0
              ret v
            end
            ev = 1
          else
            if op == JB_RETD
              if op == JB_RETD
                sp -= 1
                y = s.u64[sp]
                v = s.u64[sp - 1]
                if (v >> 48) != JT_OBJ
                  v = y
                  if y == JV_HOLE
                    v = js_fail(JR_REFERR, JA_msg_nosuper, JV_HOLE, 0)
                    ev = 2
                    cont
                  end
                end
              else
                v = s.u64[sp - 1]
              end
              k = r.u64[q + JF_HOW]
              if (k & JFH_NEW) != 0
                if (v >> 48) != JT_OBJ
                  v = s.u64[bp - 1]
                end
              end
              y = r.u64[q + JF_CO]
              if y != 0
                h.u64[jp(y) + JO_LEN] = 3
                if jo_cls(y) == JC_ASYNC
                  jx_fulfil(h.u64[jp(y) + JO_B], v)
                  v = h.u64[jp(y) + JO_B]
                end
              end
              g.u64[JG_FP] = g.u64[JG_FP] - 1
              g.u64[JG_TR] = r.u64[q + JF_TR]
              s.u64[bp - 2] = v
              g.u64[JG_SP] = bp - 1
              if k & JFH_ENTRY != 0
                ret v
              end
              ev = 1
            end
          end
        end
      end
      cont
    end
    g.u64[JG_SP] = sp
    if op < JB_ITSTEP
      if op < JB_REGEX
        if op < JB_OBJ
          if op < JB_SPREAD
            if op == JB_ARR
              s.u64[sp] = ja_new(0)
              sp += 1
            else
              if op == JB_PUSH
                sp -= 1
                ja_push(s.u64[sp - 1], s.u64[sp])
              end
            end
          else
            if op == JB_SPREAD
              js_push(JV_UNDEF)
              js_push(JV_UNDEF)
              v = jx_iter(s.u64[sp - 1], sp, 1)
              while v != JV_EXC
                v = jx_next(sp)
                if v == JV_HOLE
                  break
                end
                if v != JV_EXC
                  ja_push(s.u64[sp - 2], v)
                end
              end
              sp -= 1
              if v == JV_EXC
                ev = 2
              end
            else
              if op == JB_PUSHH
                ja_push(s.u64[sp - 1], JV_HOLE)
              end
            end
          end
        else
          if op < JB_CLASS
            if op == JB_OBJ
              s.u64[sp] = jo_plain()
              sp += 1
            else
              if op == JB_FUNC
                v = jx_closure(h.u64[kb + a] & 0xffffffff, (g.u64[JG_FP] - 1) * 16)
                s.u64[sp] = v
                sp += 1
              end
            end
          else
            if op == JB_CLASS
              v = jx_class(h.u64[kb + a], op - JB_CLASS)
              sp = g.u64[JG_SP]
              if v == JV_EXC
                ev = 2
              end
            else
              if op == JB_CLASSX
                v = jx_class(h.u64[kb + a], op - JB_CLASS)
                sp = g.u64[JG_SP]
                if v == JV_EXC
                  ev = 2
                end
              end
            end
          end
        end
      else
        if op < JB_TRYF
          if op < JB_THROW
            if op == JB_REGEX
              v = jr_new(s.u64[sp - 1], h.u64[kb + a], jgl(JR_REGEXP))
              s.u64[sp - 1] = v
              if v == JV_EXC
                ev = 2
              end
            else
              if op == JB_TPLO
                k = h.u64[kb + a] & 0xffffffff
                n = ((h.u64[k] & 0xffffffff) - 1) / 2
                v = h.u64[k + 1]
                if jv_cls(v) != JC_ARRAY
                  v = ja_new(n)
                  s.u64[sp] = v
                  y = ja_new(n)
                  for i 0 n
                    ja_push(v, h.u64[k + 1 + i])
                    ja_push(y, h.u64[k + 1 + n + i])
                  end
                  jo_add(v, ja(JA_raw), y, 0)
                  h.u64[k + 1] = v
                end
                s.u64[sp] = v
                sp += 1
              end
            end
          else
            if op == JB_THROW
              v = js_throw(s.u64[sp - 1])
              ev = 2
            else
              if op == JB_TRY
                t = static JTR
                k = g.u64[JG_TR]
                if k >= JTR_N
                  v = js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
                  ev = 2
                  cont
                end
                t.u64[k] = a * 2 + op - JB_TRY
                g.u64[JG_TR] = k + 1
              end
            end
          end
        else
          if op < JB_ITER
            if op == JB_TRYF
              t = static JTR
              k = g.u64[JG_TR]
              if k >= JTR_N
                v = js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
                ev = 2
                cont
              end
              t.u64[k] = a * 2 + op - JB_TRY
              g.u64[JG_TR] = k + 1
            else
              if op == JB_ENDTRY
                g.u64[JG_TR] = g.u64[JG_TR] - 1
              end
            end
          else
            if op == JB_ITER
              k = 1 - ((a >> 22) & 1)
              a = a & 0x3fffff
              v = jx_iter(s.u64[sp - 1], bp + a, k)
              sp -= 1
              if v == JV_EXC
                ev = 2
              end
            else
              if op == JB_ITNEXT
                v = jx_next(bp + a)
                if v == JV_EXC
                  ev = 2
                else
                  if v != JV_HOLE
                    s.u64[sp] = v
                    sp += 1
                    pc += 1
                  end
                end
              end
            end
          end
        end
      end
    else
      if op < JB_ASYNC
        if op < JB_INNEXT
          if op < JB_ITCLOSE
            if op == JB_ITSTEP
              v = jx_next(bp + a)
              if v == JV_EXC
                ev = 2
              end
              if v == JV_HOLE
                v = JV_UNDEF
              end
              s.u64[sp] = v
              sp += 1
            else
              if op == JB_ITREST
                y = ja_new(0)
                s.u64[sp] = y
                sp += 1
                g.u64[JG_SP] = sp
                loop
                  v = jx_next(bp + a)
                  if v == JV_EXC
                    ev = 2
                    break
                  end
                  if v == JV_HOLE
                    break
                  end
                  ja_push(y, v)
                end
              end
            end
          else
            if op == JB_ITCLOSE
              if jx_close(bp + a) == JV_EXC
                ev = 2
              end
            else
              if op == JB_FORIN
                y = ja_new(0)
                x = s.u64[sp - 1]
                s.u64[bp + a] = y
                s.u64[bp + a + 1] = JV_INT0
                if (x >> 48) == JT_STR
                  x = js_obj(x)
                end
                s.u64[bp + a + 2] = x
                k = 0
                if (x >> 48) == JT_OBJ
                  k = jx_forin(x, y)
                end
                sp -= 1
                if k == JV_EXC
                  ev = 2
                end
              end
            end
          end
        else
          if op < JB_YIELD
            if op == JB_INNEXT
              y = s.u64[bp + a]
              loop
                i = jival(s.u64[bp + a + 1])
                if i >= ja_len(y)
                  break
                end
                s.u64[bp + a + 1] = jint(i + 1)
                v = jl_get(y, i)
                x = 1
                if jv_cls(s.u64[bp + a + 2]) != JC_PROXY
                  x = js_has(s.u64[bp + a + 2], js_key(v))
                end
                if x != 0
                  s.u64[sp] = v
                  sp += 1
                  pc += 1
                  break
                end
              end
            else
              if op == JB_GEN
                r = static JFR
                q = (g.u64[JG_FP] - 1) * 16
                k = r.u64[q + JF_HOW]
                v = js_get(r.u64[q + JF_FN], ja(JA_prototype))
                if a != 0
                  if (v >> 48) != JT_OBJ
                    v = g.u64[JR_AGENPROTO]
                  end
                  y = jo_new(JC_AGEN, v)
                  h.u64[jp(y) + JO_B] = ja_new(0)
                else
                  if (v >> 48) != JT_OBJ
                    v = g.u64[JR_GENPROTO]
                  end
                  y = jo_new(JC_GEN, v)
                end
                jx_save(y, pc, sp)
                s.u64[bp - 2] = y
                g.u64[JG_SP] = bp - 1
                if k & JFH_ENTRY != 0
                  ret y
                end
                ev = 1
              end
            end
          else
            if op == JB_YIELD
              r = static JFR
              q = (g.u64[JG_FP] - 1) * 16
              y = r.u64[q + JF_CO]
              v = s.u64[sp - 1]
              if op == JB_YSTAR
                x = js_call1(s.u64[bp + a + 1], s.u64[bp + a], v)
                if x == JV_EXC
                  ev = 2
                  cont
                end
                s.u64[sp - 1] = x
                v = js_get(x, ja(JA_done))
                if v == JV_EXC
                  ev = 2
                  cont
                end
                k = js_true(v)
                v = js_get(x, ja(JA_value))
                if v == JV_EXC
                  ev = 2
                  cont
                end
                s.u64[sp - 1] = v
                if k != 0
                  cont
                end
                pc -= 1
              end
              h.u64[jp(y) + JO_LEN] = 1
              jx_save(y, pc, sp - 1)
              ret v
            else
              if op == JB_AWAIT
                r = static JFR
                q = (g.u64[JG_FP] - 1) * 16
                y = r.u64[q + JF_CO]
                k = r.u64[q + JF_HOW]
                v = jx_topromise(s.u64[sp - 1])
                s.u64[sp - 1] = v
                jx_then(v, JV_UNDEF, JV_UNDEF, JV_UNDEF, y)
                h.u64[jp(y) + JO_LEN] = 2
                jx_save(y, pc, sp - 1)
                v = JV_UNDEF
                if (k & JFH_AGAIN) == 0
                  v = h.u64[jp(y) + JO_B]
                end
                if k & JFH_ENTRY != 0
                  ret v
                end
                s.u64[bp - 2] = v
                g.u64[JG_SP] = bp - 1
                ev = 1
              end
            end
          end
        end
      else
        if op < JB_TOSTR
          if op < JB_INITF
            if op == JB_ASYNC
              y = jo_new(JC_ASYNC, JV_NULL)
              h.u64[jp(y) + JO_B] = jx_promise()
              h.u64[jp(y) + JO_LEN] = 2
              r = static JFR
              q = (g.u64[JG_FP] - 1) * 16
              r.u64[q + JF_CO] = y
            else
              if op == JB_YSTAR
                r = static JFR
                q = (g.u64[JG_FP] - 1) * 16
                y = r.u64[q + JF_CO]
                v = s.u64[sp - 1]
                if op == JB_YSTAR
                  x = js_call1(s.u64[bp + a + 1], s.u64[bp + a], v)
                  if x == JV_EXC
                    ev = 2
                    cont
                  end
                  s.u64[sp - 1] = x
                  v = js_get(x, ja(JA_done))
                  if v == JV_EXC
                    ev = 2
                    cont
                  end
                  k = js_true(v)
                  v = js_get(x, ja(JA_value))
                  if v == JV_EXC
                    ev = 2
                    cont
                  end
                  s.u64[sp - 1] = v
                  if k != 0
                    cont
                  end
                  pc -= 1
                end
                h.u64[jp(y) + JO_LEN] = 1
                jx_save(y, pc, sp - 1)
                ret v
              end
            end
          else
            if op == JB_INITF
              v = jx_fields(s.u64[sp - 2], s.u64[sp - 1])
              sp -= 1
              s.u64[sp - 1] = s.u64[sp]
              if v == JV_EXC
                ev = 2
              end
            else
              if op == JB_FIELDS
                sp -= 1
                y = s.u64[sp]
                n = ja_len(y)
                for i 0 n
                  v = jl_get(y, i)
                  if (v >> 48) == JT_OBJ
                    h.u64[jp(v) + JO_LEN] = s.u64[sp - 1]
                  end
                end
                h.u64[jp(s.u64[sp - 1]) + JO_B] = y
              end
            end
          end
        else
          if op < JB_AITER
            if op == JB_TOSTR
              v = js_str(s.u64[sp - 1])
              s.u64[sp - 1] = v
              if v == JV_EXC
                ev = 2
              end
            else
              if op == JB_IMPORT
                ; the page brings the function that fetches modules (apps/page5.js)
                x = g.u64[JR_IMPORT]
                if js_callable(x) == 0
                  v = js_type(JA_msg_noimport, JV_HOLE, 0)
                else
                  v = js_call1(x, JV_UNDEF, s.u64[sp - 1])
                end
                s.u64[sp - 1] = v
                if v == JV_EXC
                  ev = 2
                end
              end
            end
          else
            if op < JB_AWNEXT
              if op == JB_AITER
                x = s.u64[sp - 1]
                v = js_get(x, g.u64[JR_SYMAITER])
                s.u64[bp + a + 2] = JV_UNDEF
                oc_ = 0
                if v == JV_UNDEF
                  oc_ = 1
                end
                if oc_ == 0
                  if v == JV_NULL
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  v = jx_iter(x, bp + a, 0)
                  s.u64[bp + a + 2] = JV_NULL
                else
                  if v != JV_EXC
                    v = js_call0(v, x)
                    if v != JV_EXC
                      s.u64[bp + a] = v
                      v = js_get(v, ja(JA_next))
                      s.u64[bp + a + 1] = v
                    end
                  end
                end
                sp -= 1
                if v == JV_EXC
                  ev = 2
                end
              end
            else
              if op == JB_AWNEXT
                if a & 0x400000 != 0
                  a = a & 0x3fffff
                  v = s.u64[sp - 1]
                  if s.u64[bp + a + 2] == JV_TRUE
                    s.u64[bp + a + 2] = JV_NULL
                    k = 0
                  else
                    k = js_true(js_get(v, ja(JA_done)))
                    v = js_get(v, ja(JA_value))
                  end
                  if k != 0
                    s.u64[sp - 1] = JV_FALSE
                  else
                    s.u64[sp - 1] = v
                    s.u64[sp] = JV_TRUE
                    sp += 1
                  end
                  if v == JV_EXC
                    ev = 2
                  end
                else
                  v = js_call0(s.u64[bp + a + 1], s.u64[bp + a])
                  s.u64[sp] = v
                  sp += 1
                  if v == JV_EXC
                    ev = 2
                    cont
                  end
                  if s.u64[bp + a + 2] == JV_NULL
                    if js_true(js_get(v, ja(JA_done))) == 0
                      v = js_get(v, ja(JA_value))
                      s.u64[sp - 1] = v
                      s.u64[bp + a + 2] = JV_TRUE
                      if v == JV_EXC
                        ev = 2
                      end
                    end
                  end
                end
              else
                if op == JB_WHAS
                  x = s.u64[sp - 1]
                  if (x >> 48) != JT_OBJ
                    x = js_obj(x)
                    s.u64[sp - 1] = x
                  end
                  if x == JV_EXC
                    ev = 2
                  else
                    v = js_has(x, js_key(h.u64[kb + a]))
                    if v == JV_EXC
                      ev = 2
                    end
                    s.u64[sp] = jbool(v & 1)
                    sp += 1
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  ret 0
endfn

; a method or field written as [key] takes its name from there
fn jx_nameit f:i64 k:i64
  h = static JH
  p = jp(f)
  c = h.u64[p + JO_CLS]
  e = jo_find(p, ja(JA_name))
  if e != 0
    if (h.u64[e + 1] >> 48) != JT_STR
      ret
    end
    if js_len(h.u64[e + 1]) != 0
      ret
    end
  else
    if (c & 255) != JC_FUNC
      ret
    else
      if js_len(h.u64[(h.u64[p + JO_A] & 0xffffffff) + JI_NAME]) != 0
        ret
      end
    end
  end
  if (k >> 48) == JT_INT
    k = js_str(k)
  end
  if (k >> 48) == JT_SYM
    k = jh(jp(k) + 1)
    if k == JV_UNDEF
      ret
    end
    k = js_cat(js_cat(js_one(91), k), js_one(93))
  end
  jo_def(f, ja(JA_name), k, JP_C)
endfn

; what for .. in goes through: listed keys of the object and of what it descends from, each once
fn jx_forin o:i64 a:i64 -> i64
  n = 0
  loop
    if (o >> 48) != JT_OBJ
      break
    end
    if n >= 100
      break
    end
    from = ja_len(a)
    r = js_keys(o, a, 5)
    if r == JV_EXC
      ret r
    end
    if n > 0
      if from > 0
        ; those already there go again
        m = ja_len(a)
        k = from
        for i from m
          v = jl_get(a, i)
          dup = 0
          for j 0 from
            if js_same(jl_get(a, j), v) != 0
              dup = 1
              break
            end
          end
          if dup == 0
            r = jl_set(a, k, v)
            k += 1
          end
        end
        r = ja_setlen(a, jint(k))
      end
    end
    o = js_proto(o)
    n += 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- objects that stand before others (Proxy): JO_A the one behind, JO_B who is asked
fn jx_trap o:i64 name:i64 -> i64
  h = static JH
  b = h.u64[jp(o) + JO_B]
  if (b >> 48) != JT_OBJ
    ret js_type(JA_msg_revoked, JV_HOLE, 0)
  end
  f = js_get(b, ja(name))
  if f == JV_EXC
    ret f
  end
  if js_callable(f) != 0
    ret f
  end
  ret 0
endfn

fn jx_ptarget o:i64 -> i64
  ret jh(jp(o) + JO_A)
endfn

fn jx_pget o:i64 k:i64 me:i64 -> i64
  f = jx_trap(o, JA_get)
  if f == JV_EXC
    ret f
  end
  if f == 0
    ret js_getfrom(jx_ptarget(o), k, me)
  end
  ret js_call3(f, jh(jp(o) + JO_B), jx_ptarget(o), js_keystr(k), me)
endfn

fn jx_pset o:i64 k:i64 v:i64 me:i64 -> i64
  f = jx_trap(o, JA_set)
  if f == JV_EXC
    ret f
  end
  if f == 0
    ret js_set(jx_ptarget(o), k, v)
  end
  i = jgl(JG_SP)
  js_push(f)
  js_push(jh(jp(o) + JO_B))
  js_push(jx_ptarget(o))
  js_push(js_keystr(k))
  js_push(v)
  js_push(me)
  r = js_callat(i, 4)
  if r == JV_EXC
    ret r
  end
  if js_true(r) == 0
    ret js_type(JA_msg_trapset, k, JA_msg_quote)
  end
  ret v
endfn

fn jx_phas o:i64 k:i64 -> i64
  f = jx_trap(o, JA_has)
  if f == JV_EXC
    ret f
  end
  if f == 0
    ret js_has(jx_ptarget(o), k)
  end
  r = js_call2(f, jh(jp(o) + JO_B), jx_ptarget(o), js_keystr(k))
  if r == JV_EXC
    ret r
  end
  ret js_true(r)
endfn

fn jx_pdel o:i64 k:i64 -> i64
  f = jx_trap(o, JA_deleteProperty)
  if f == JV_EXC
    ret f
  end
  if f == 0
    ret js_delete(jx_ptarget(o), k)
  end
  r = js_call2(f, jh(jp(o) + JO_B), jx_ptarget(o), js_keystr(k))
  if r == JV_EXC
    ret r
  end
  ret jbool(js_true(r))
endfn

fn jx_pkeys o:i64 a:i64 how:i64 -> i64
  f = jx_trap(o, JA_ownKeys)
  if f == JV_EXC
    ret f
  end
  if f == 0
    ret js_keys(jx_ptarget(o), a, how)
  end
  r = js_call1(f, jh(jp(o) + JO_B), jx_ptarget(o))
  if jv_cls(r) != JC_ARRAY
    ret r
  end
  n = ja_len(r)
  i = -1
  while i < n - 1
    i += 1
    v = jl_get(r, i)
    if (v >> 48) != JT_STR
      if (how & 2) == 0
        cont
      end
    end
    if how & 4 != 0
      ; only those that say they are to be listed
      js_push(r)
      js_push(o)
      js_push(v)
      d = jl_getdesc(JV_UNDEF, jgl(JG_SP) - 2, 2)
      js_drop(3)
      if d == JV_EXC
        ret d
      end
      if (d >> 48) != JT_OBJ
        cont
      end
      e = js_get(d, ja(JA_enumerable))
      if js_true(e) == 0
        cont
      end
    end
    ja_push(a, v)
  end
  ret 0
endfn

fn jx_pcall k:i64 n:i64 newt:i64 how:i64 -> i64
  r = 0
  s = static JST
  o = s.u64[k]
  t = JA_apply
  if newt != JV_UNDEF
    t = JA_construct
  end
  f = jx_trap(o, t)
  if f == JV_EXC
    ret f
  end
  b = jx_ptarget(o)
  if f == 0
    s.u64[k] = b
    if newt != JV_UNDEF
      if newt == o
        newt = b
      end
      ret js_make(k, n, newt, how)
    end
    ret js_enterfn(k, n, newt, how)
  end
  a = ja_new(n)
  for i 0 n
    ja_push(a, s.u64[k + 2 + i])
  end
  if newt != JV_UNDEF
    r = js_call3(f, jh(jp(o) + JO_B), b, a, newt)
  else
    r = js_call3(f, jh(jp(o) + JO_B), b, s.u64[k + 1], a)
  end
  if r == JV_EXC
    ret r
  end
  jgs(JR_RES, r)
  ret 0
endfn
