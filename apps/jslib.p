
; apps/jslib.p: the built-in objects of the browser's JavaScript: Object, Function, Array, Boolean, Symbol, Error, Math, Map, Set, Promise,
; Proxy, Reflect and the functions of the page. Which name is which function stands in tools/js_lib.txt.
; A built-in function gets (this, where its arguments stand on JST, how many) and gives its answer, or JV_EXC with what it threw in JG_EXC.
; The collector runs only while a script runs: a value kept over a call into the script has to stand on the stack (js_push).
fn jl_setup
  i = 0
  w = static JJB
  w.u64[0] = 0
  h = static JH
  g = static JG
  t = static JTT
  for i 1 JG_ROOTS
    g.u64[i] = JV_UNDEF
  end
  jx_wipe()
  ; the names
  n = jt_names() * 8
  a = static JAV
  p = 0
  a1_ = JA_COUNT + 1
  for i 1 a1_
    k = t[p] | (t[p + 1] << 8)
    a2_ = p + 2
    w = slice t a2_ k
    v = js_name(js_utf(w, k))
    if i <= JKW_COUNT
      h.u64[jp(v)] = h.u64[jp(v)] | (i << 48)
    end
    a.u64[i] = v
    p += 2 + k
  end
  g.u64[JR_OBJECT] = jo_new(JC_OBJECT, JV_NULL)
  g.u64[JR_FUNCTION] = jo_new(JC_OBJECT, g.u64[JR_OBJECT])
  a3_ = JR_PROMISE + 1
  for i JR_ARRAY a3_
    g.u64[i] = jo_new(JC_OBJECT, g.u64[JR_OBJECT])
  end
  a4_ = JR_AGGERR + 1
  for i JR_BUFFER a4_
    g.u64[i] = jo_new(JC_OBJECT, g.u64[JR_OBJECT])
  end
  g.u64[JR_BIGINT] = jo_plain()
  g.u64[JR_ITERPROTO] = jo_plain()
  g.u64[JR_GENPROTO] = jo_new(JC_OBJECT, g.u64[JR_ITERPROTO])
  g.u64[JR_AGENPROTO] = jo_plain()
  g.u64[JR_ARRITER] = jo_new(JC_OBJECT, g.u64[JR_ITERPROTO])
  g.u64[JR_ASYNCFN] = jo_new(JC_OBJECT, g.u64[JR_FUNCTION])
  a5_ = JR_SYMSPEC + 1
  for i JR_SYMITER a5_
    g.u64[i] = js_symbol(JV_UNDEF)
  end
  a6_ = JR_SYMDISPA + 1
  for i JR_SYMSPREAD a6_
    g.u64[i] = js_symbol(JV_UNDEF)
  end
  g.u64[JR_SYMREG] = ja_new(0)
  g.u64[JR_JOBS] = ja_new(0)
  g.u64[JR_REJECT] = ja_new(0)
  g.u64[JR_LEX] = jo_new(JC_OBJECT, JV_NULL)
  g.u64[JR_GLOBAL] = jo_plain()
  g.u64[JR_WINDOW] = g.u64[JR_GLOBAL]
  jo_add(g.u64[JR_GLOBAL], ja(JA_globalThis), g.u64[JR_GLOBAL], JP_W | JP_C)
  jo_add(g.u64[JR_GLOBAL], ja(JA_undefined), JV_UNDEF, 0)
  jl_table()
  g.u64[JR_ARRVALUES] = js_own(g.u64[JR_ARRAY], ja(JA_values))
  h.u64[jp(g.u64[JR_ARRAY]) + JO_CLS] = JC_ARRAY
endfn
const JKW_COUNT JKW_yield

fn jx_wipe
  i = 0
  g = static JG
  for i 0 JG_ROOT
    g.u64[i] = 0
  end
  g.u64[JG_EXC] = JV_UNDEF
  g.u64[JG_NEWT] = JV_UNDEF
  g.u64[JG_TOP] = 1
  g.u64[JG_CUT] = 0
  g.u64[JG_CUTEND] = 0
  g.u64[JG_HTOP] = JH_WORDS
  g.u64[JG_LEFT] = JH_WORDS / 2
  g.u64[JG_FUEL] = 0x7fffffffffff
  a = static JAT
  for i 0 131072
    a.u64[i] = 0
  end
  f = static JFL
  for i 0 128
    f.u64[i] = 0
  end
  a = static JAV
  for i 0 2048
    a.u64[i] = 0
  end
  g.u64[JR_EMPTY] = jsv(jstr8(0))
  g.u64[JR_EMPTY] = js_name(g.u64[JR_EMPTY])
endfn

; the table of tools/genjs.py: each row makes a function or a value of one of the built-in objects
fn jl_table
  h = static JH
  g = static JG
  t = static JTT
  n = jt_table()
  i = 0
  o = g.u64[JR_GLOBAL]
  c = o
  while i < n
    w = t.u64[i]
    i += 1
    op = w & 15
    k = (w >> 4) & 0xffff
    if k & 0x8000 != 0
      k = g.u64[k & 0x7fff]
    else
      if k != 0
        k = js_key(ja(k))
      end
    end
    id = (w >> 20) & 0x3fff
    if op < 7
      if op < 4
        if op < 2
          if op == 1
            c = jx_native(id, jint((w >> 34) & 63))
            h.u64[jp(c) + JO_CLS] = JC_NATIVE | 2048
            h.u64[jp(c) + JO_LEN] = k
            p = g.u64[(w >> 40) & 255]
            if (w >> 40) & 255 == 0
              p = jo_plain()
            end
            a = (w >> 48) & 255
            if a != 0
              h.u64[jp(p) + JO_PROTO] = g.u64[a]
            end
            if a > JR_OBJECT
              h.u64[jp(c) + JO_PROTO] = js_own(g.u64[a], ja(JA_constructor))
            end
            jo_add(c, ja(JA_prototype), p, 0)
            jo_def(p, ja(JA_constructor), c, JP_W | JP_C)
            jo_def(g.u64[JR_GLOBAL], k, c, JP_W | JP_C)
            o = p
          end
        else
          if op == 2
            o = jo_plain()
            c = o
            jo_def(g.u64[JR_GLOBAL], k, o, JP_W | JP_C)
          else
            if op == 3
              o = js_own(c, ja(JA_prototype))
            end
          end
        end
      else
        if op < 5
          if op == 4
            o = c
          end
        else
          if op == 5
            o = g.u64[(w >> 40) & 255]
          else
            if op == 6
              f = jx_native(id, jint((w >> 34) & 63))
              h.u64[jp(f) + JO_LEN] = k
              jo_def(o, k, f, JP_W | JP_C)
            end
          end
        end
      end
    else
      if op < 10
        if op < 8
          if op == 7
            f = jx_native(id, jint(op - 7))
            h.u64[jp(f) + JO_LEN] = k
            js_accessor(o, k, op - 6, f, JP_C)
          end
        else
          if op == 8
            f = jx_native(id, jint(op - 7))
            h.u64[jp(f) + JO_LEN] = k
            js_accessor(o, k, op - 6, f, JP_C)
          else
            if op == 9
              jo_def(o, k, t.u64[i], 0)
              i += 1
            end
          end
        end
      else
        if op < 11
          if op == 10
            f = id
            if f & 0x2000 != 0
              f = g.u64[f & 0x1fff]
            else
              f = ja(f)
            end
            jo_def(o, k, js_own(o, f), JP_W | JP_C)
          end
        else
          if op == 11
            jo_def(o, k, ja(id), JP_C | JP_W)
          else
            if op == 12
              h.u64[jp(g.u64[(w >> 40) & 255]) + 1] = js_cat(ja(JA_Symbol_dot), k)
              jo_def(o, k, g.u64[(w >> 40) & 255], 0)
            end
          end
        end
      end
    end
  end
endfn

fn js_symbol v:i64 -> i64
  p = jh_new(3, JK_SYM)
  jhs(p + 1, v)
  ret JV_SYM0 | p
endfn

; ---------------------------------------------------------------- small helps
; the length of anything like a list
fn jv_len o:i64 -> i64
  h = static JH
  if (h.u64[jp(o) + JO_CLS] & 255) == JC_ARRAY
    ret h.u64[jp(o) + JO_LEN]
  end
  v = js_get(o, ja(JA_length))
  if v == JV_EXC
    ret -1
  end
  v = js_num(v)
  if v == JV_EXC
    ret -1
  end
  n = jn_int(v)
  if n < 0
    ret 0
  end
  ret n
endfn

fn jv_at o:i64 i:i64 -> i64
  v = JV_HOLE
  if jo_cls(o) == JC_ARRAY
    v = jl_get(o, i)
  end
  if v != JV_HOLE
    ret v
  end
  ret js_get(o, js_ikey(i))
endfn

; the key of place i, also beyond what a list can hold
fn js_ikey i:i64 -> i64
  if i >= 0
    if i < 0xffffffff
      ret jint(i)
    end
  end
  ret js_name(js_str(jn_i(i)))
endfn

fn jv_there o:i64 i:i64 -> i64
  if jo_cls(o) == JC_ARRAY
    if jl_get(o, i) != JV_HOLE
      ret 1
    end
  end
  ret js_has(o, js_ikey(i))
endfn

; argument i as a whole number, d when it is missing; -0x8000000000000000 when that threw (then JG_EXC says what)
fn jarg_int a:i64 n:i64 i:i64 d:i64 -> i64
  v = jarg(a, n, i)
  if v == JV_UNDEF
    ret d
  end
  if (v >> 48) == JT_INT
    ret jival(v)
  end
  v = js_num(v)
  if v == JV_EXC
    ret JX_BAD
  end
  ret jmax(jn_int(v), 0 - 0x3fffffffffffffff)
endfn
const JX_BAD 0x8000000000000000

; a place counted from the end when below 0, held within 0 to n
fn jx_place i:i64 n:i64 -> i64
  if i < 0
    ret jmax(i + n, 0)
  end
  ret jmin(i, n)
endfn

fn jl_self t:i64 a:i64 n:i64 -> i64
  ret t
endfn

fn jl_nothing t:i64 a:i64 n:i64 -> i64
  ret JV_UNDEF
endfn

fn jl_plainctor t:i64 a:i64 n:i64 -> i64
  if jgl(JG_NEWT) == JV_UNDEF
    ret js_type(JA_msg_newp, JV_HOLE, 0)
  end
  p = js_get(jgl(JG_CALLEE), ja(JA_prototype))
  ret jo_new(JC_OBJECT, p)
endfn

; ---------------------------------------------------------------- Object
fn jl_Object t:i64 a:i64 n:i64 -> i64
  w = jgl(JG_NEWT)
  if w != JV_UNDEF
    if w != jgl(JG_CALLEE)
      ret jo_new(JC_OBJECT, js_newproto(JR_OBJECT))
    end
  end
  v = jarg(a, n, 0)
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
    ret jo_plain()
  end
  ret js_obj(v)
endfn

; how 0 hasOwnProperty, 1 propertyIsEnumerable, 2 Object.hasOwn
fn jl_hasown how:i64 t:i64 a:i64 n:i64 -> i64
  i = 0
  if how == 2
    t = jarg(a, n, 0)
    i = 1
  end
  k = js_pkey(jarg(a, n, i))
  if k == JV_EXC
    ret k
  end
  t = js_obj(t)
  if t == JV_EXC
    ret t
  end
  if jo_cls(t) == JC_PROXY
    t = jx_ptarget(t)
  end
  f = js_flags(t, k)
  if f < 0
    ret JV_FALSE
  end
  if how == 1
    if (f & JP_E) == 0
      ret JV_FALSE
    end
  end
  ret JV_TRUE
endfn

; the flags of an own property, -1 when there is none
fn js_flags o:i64 k:i64 -> i64
  h = static JH
  if (o >> 48) != JT_OBJ
    ret -1
  end
  e = jo_find(jp(o), k)
  if e != 0
    ret jp_flags(e)
  end
  if js_own(o, k) == JV_HOLE
    ret -1
  end
  c = jo_cls(o)
  f = h.u64[jp(o) + JO_CLS]
  if (k >> 48) == JT_INT
    oc_ = 0
    if c == JC_STRING
      oc_ = 1
    end
    if oc_ == 0
      if (f & JOF_FROZEN) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret JP_E
    end
    ret JP_ALL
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
    ret JP_C
  end
  if c == JC_ARRAY
    if (f & JOF_FROZEN) == 0
      ret JP_W
    end
  end
  if c >= JC_NODE
    ret JP_ALL
  end
  ret 0
endfn

fn jl_isproto t:i64 a:i64 n:i64 -> i64
  v = jarg(a, n, 0)
  while (v >> 48) == JT_OBJ
    v = js_proto(v)
    if v == t
      ret JV_TRUE
    end
  end
  ret JV_FALSE
endfn

fn jl_objstr t:i64 a:i64 n:i64 -> i64
  k = JA_Object
  if t == JV_UNDEF
    k = JA_Undefined
  else
    if t == JV_NULL
      k = JA_Null
    else
      t = js_obj(t)
      c = jo_cls(t)
      if c < JC_BOOL
        if c < JC_NATIVE
          if c == JC_ARRAY
            k = JA_Array
          else
            if c == JC_FUNC
              k = JA_Function
            end
          end
        else
          if c < JC_BOUND
            if c == JC_NATIVE
              k = JA_Function
            end
          else
            if c == JC_BOUND
              k = JA_Function
            else
              if c == JC_ERROR
                k = JA_Error
              end
            end
          end
        end
      else
        if c < JC_DATE
          if c < JC_NUM
            if c == JC_BOOL
              k = JA_Boolean
            end
          else
            if c == JC_NUM
              k = JA_Number
            else
              if c == JC_STRING
                k = JA_String
              end
            end
          end
        else
          if c < JC_REGEXP
            if c == JC_DATE
              k = JA_Date
            end
          else
            if c == JC_REGEXP
              k = JA_RegExp
            else
              if c == JC_ARGS
                k = JA_Arguments
              end
            end
          end
        end
      end
      v = js_get(t, jgl(JR_SYMTAG))
      if v == JV_EXC
        ret v
      end
      if (v >> 48) == JT_STR
        ret js_cat(js_cat(ja(JA_msg_bracket), v), ja(JA_rbracket))
      end
    end
  end
  ret js_cat(js_cat(ja(JA_msg_bracket), ja(k)), ja(JA_rbracket))
endfn

fn jl_objlstr t:i64 a:i64 n:i64 -> i64
  f = js_get(t, ja(JA_toString))
  if f == JV_EXC
    ret f
  end
  ret js_call0(f, t)
endfn

fn jl_objval t:i64 a:i64 n:i64 -> i64
  ret js_obj(t)
endfn

fn jl_getproto how:i64 t:i64 a:i64 n:i64 -> i64
  if how == 0
    t = jarg(a, n, 0)
  end
  t = js_obj(t)
  if t == JV_EXC
    ret t
  end
  if jo_cls(t) == JC_PROXY
    f = jx_trap(t, JA_getPrototypeOf)
    if f == JV_EXC
      ret f
    end
    if f != 0
      ret js_call1(f, jh(jp(t) + JO_B), jx_ptarget(t))
    end
    ret js_proto(jx_ptarget(t))
  end
  ret js_proto(t)
endfn

; how 0 Object.setPrototypeOf, 1 the setter, 2 Reflect's
fn jl_setproto how:i64 t:i64 a:i64 n:i64 -> i64
  i = 1
  if how == 1
    i = 0
  else
    t = jarg(a, n, 0)
  end
  p = jarg(a, n, i)
  if (p >> 48) != JT_OBJ
    if p != JV_NULL
      if how == 1
        ret JV_UNDEF
      end
      ret js_type(JA_msg_protoarg, JV_HOLE, 0)
    end
  end
  r = JV_TRUE
  if (t >> 48) == JT_OBJ
    ; no circle
    q = p
    c = 0
    loop
      if (q >> 48) != JT_OBJ
        break
      end
      if c >= 1000
        break
      end
      if q == t
        ret js_type(JA_msg_cyclic, JV_HOLE, 0)
      end
      q = js_proto(q)
      c += 1
    end
    o = t
    if jo_cls(t) == JC_PROXY
      o = jx_ptarget(t)
    end
    if jh(jp(o) + JO_CLS) & JOF_CLOSED != 0
      r = JV_FALSE
    else
      jhs(jp(o) + JO_PROTO, p)
    end
  end
  if how == 1
    ret JV_UNDEF
  end
  if how == 2
    ret r
  end
  ret t
endfn

; how 0 keys, 1 values, 2 both, 3 all names, 4 symbols, 5 all names and symbols
fn jl_keys how:i64 t:i64 a:i64 n:i64 -> i64
  i = 0
  o = js_obj(jarg(a, n, 0))
  if o == JV_EXC
    ret o
  end
  js_push(o)
  r = ja_new(0)
  js_push(r)
  k = 1
  if how < 3
    k = 5
  end
  if how >= 4
    k = 3
  end
  e = js_keys(o, r, k)
  if e == JV_EXC
    ret e
  end
  if how == 3
    c = jo_cls(o)
    oc_ = 0
    if c == JC_ARRAY
      oc_ = 1
    end
    if oc_ == 0
      if c == JC_STRING
        oc_ = 1
      end
    end
    if oc_ != 0
      ja_push(r, ja(JA_length))
    end
    if c == JC_FUNC
      if js_own(o, ja(JA_prototype)) != JV_HOLE
        if jo_find(jp(o), ja(JA_prototype)) == 0
          ja_push(r, ja(JA_prototype))
        end
      end
    end
  end
  if how == 4
    q = ja_new(0)
    m = ja_len(r)
    for i 0 m
      v = jl_get(r, i)
      if (v >> 48) == JT_SYM
        ja_push(q, v)
      end
    end
    ret q
  end
  oc_ = 0
  if how == 0
    oc_ = 1
  end
  if oc_ == 0
    if how > 2
      oc_ = 1
    end
  end
  if oc_ != 0
    ret r
  end
  m = ja_len(r)
  for i 0 m
    k = jl_get(r, i)
    v = js_get(o, js_pkey(k))
    if v == JV_EXC
      ret v
    end
    if how == 2
      v = js_two(k, v)
    end
    x = jl_set(r, i, v)
  end
  ret r
endfn

; a list of two
fn js_two a:i64 b:i64 -> i64
  r = ja_new(2)
  ja_push(r, a)
  ja_push(r, b)
  ret r
endfn

fn jl_assign t:i64 a:i64 n:i64 -> i64
  o = js_obj(jarg(a, n, 0))
  if o == JV_EXC
    ret o
  end
  js_push(o)
  r = ja_new(0)
  js_push(r)
  e1_ = n
  i = 1 - 1
  loop
    i += 1
    if i >= e1_
      break
    end
    v = jarg(a, n, i)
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
      cont
    end
    v = js_obj(v)
    js_push(v)
    x = ja_setlen(r, JV_INT0)
    if js_keys(v, r, 6) == JV_EXC
      ret JV_EXC
    end
    m = ja_len(r)
    for j 0 m
      k = js_pkey(jl_get(r, j))
      x = js_get(v, k)
      if x == JV_EXC
        ret x
      end
      if js_set(o, k, x) == JV_EXC
        ret JV_EXC
      end
    end
    js_drop(1)
  end
  ret o
endfn

fn jl_create t:i64 a:i64 n:i64 -> i64
  p = jarg(a, n, 0)
  if (p >> 48) != JT_OBJ
    if p != JV_NULL
      ret js_type(JA_msg_protoarg, JV_HOLE, 0)
    end
  end
  o = jo_new(JC_OBJECT, p)
  js_push(o)
  d = jarg(a, n, 1)
  if (d >> 48) == JT_OBJ
    ret js_defall(o, d)
  end
  ret o
endfn

fn js_defall o:i64 d:i64 -> i64
  r = ja_new(0)
  js_push(r)
  if js_keys(d, r, 6) == JV_EXC
    ret JV_EXC
  end
  m = ja_len(r)
  for i 0 m
    k = js_pkey(jl_get(r, i))
    v = js_get(d, k)
    if v == JV_EXC
      ret v
    end
    if js_define(o, k, v) == JV_EXC
      ret JV_EXC
    end
  end
  ret o
endfn

fn jl_defprops t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  if (o >> 48) != JT_OBJ
    ret js_type(0, o, JA_msg_notobj)
  end
  ret js_defall(o, jarg(a, n, 1))
endfn

; how 1: Reflect's, which answers false instead of throwing
fn jl_defprop how:i64 t:i64 a:i64 n:i64 -> i64
  r = 0
  o = jarg(a, n, 0)
  if (o >> 48) != JT_OBJ
    ret js_type(0, o, JA_msg_notobj)
  end
  k = js_pkey(jarg(a, n, 1))
  if k == JV_EXC
    ret k
  end
  if jo_cls(o) == JC_PROXY
    f = jx_trap(o, JA_defineProperty)
    if f == JV_EXC
      ret f
    end
    if f != 0
      r = js_call3(f, jh(jp(o) + JO_B), jx_ptarget(o), js_keystr(k), jarg(a, n, 2))
      if r == JV_EXC
        ret r
      end
      if how != 0
        ret jbool(js_true(r))
      end
      ret o
    end
    r = js_define(jx_ptarget(o), k, jarg(a, n, 2))
  else
    r = js_define(o, k, jarg(a, n, 2))
  end
  if how != 0
    if r == JV_EXC
      jgs(JG_EXC, JV_UNDEF)
      ret JV_FALSE
    end
    ret JV_TRUE
  end
  if r == JV_EXC
    ret r
  end
  ret o
endfn

; property k of o as the description d says
fn js_define o:i64 k:i64 d:i64 -> i64
  i = 0
  h = static JH
  if (d >> 48) != JT_OBJ
    ret js_type(JA_msg_desc, JV_HOLE, 0)
  end
  js_push(o)
  js_push(d)
  at = jgl(JG_SP)
  js_push(JV_HOLE)
  js_push(JV_HOLE)
  js_push(JV_HOLE)
  s = static JST
  old = js_flags(o, k)
  f = old & JP_ALL
  if old < 0
    f = 0
    if h.u64[jp(o) + JO_CLS] & (JOF_CLOSED | JOF_FROZEN) != 0
      ret js_fail(JR_TYPEERR, JA_msg_closed, k, 0)
    end
  end
  bits = JP_E
  nm = JA_enumerable
  for i 0 3
    if js_has(d, ja(nm)) == 1
      v = js_get(d, ja(nm))
      if v == JV_EXC
        ret v
      end
      f = f & ~bits
      if js_true(v) != 0
        f = f | bits
      end
      if bits == JP_W
        if old >= 0
          if (old & JP_A) != 0
            old = JP_C
          end
        end
      end
    end
    if i == 0
      bits = JP_C
      nm = JA_configurable
    else
      bits = JP_W
      nm = JA_writable
    end
  end
  nm = JA_value
  for i 0 3
    if js_has(d, ja(nm)) == 1
      v = js_get(d, ja(nm))
      if v == JV_EXC
        ret v
      end
      s.u64[at + i] = v
    end
    if i == 0
      nm = JA_get
    else
      nm = JA_set
    end
  end
  if old >= 0
    if (old & JP_C) == 0
      ; what may not be changed: only the same again, or a new value where that may be written
      if f & JP_C != 0
        ret js_fail(JR_TYPEERR, JA_msg_redefine, k, 0)
      end
      if (f ^ old) & JP_E != 0
        ret js_fail(JR_TYPEERR, JA_msg_redefine, k, 0)
      end
      if (old & JP_W) == 0
        if s.u64[at] != JV_HOLE
          if js_isis(js_own(o, k), s.u64[at]) == 0
            ret js_fail(JR_TYPEERR, JA_msg_redefine, k, 0)
          end
        end
        oc_ = 0
        if s.u64[at + 1] != JV_HOLE
          oc_ = 1
        end
        if oc_ == 0
          if s.u64[at + 2] != JV_HOLE
            oc_ = 1
          end
        end
        if oc_ == 0
          if (f & JP_W) != 0
            oc_ = 1
          end
        end
        if oc_ != 0
          ret js_fail(JR_TYPEERR, JA_msg_redefine, k, 0)
        end
        ret o
      end
    end
  end
  oc_ = 0
  if s.u64[at + 1] != JV_HOLE
    oc_ = 1
  end
  if oc_ == 0
    if s.u64[at + 2] != JV_HOLE
      oc_ = 1
    end
  end
  if oc_ != 0
    f = f & (JP_E | JP_C)
    if s.u64[at + 1] != JV_HOLE
      js_accessor(o, k, 1, s.u64[at + 1], f)
    end
    if s.u64[at + 2] != JV_HOLE
      js_accessor(o, k, 2, s.u64[at + 2], f)
    end
    ret o
  end
  if old >= 0
    if (old & JP_A) != 0
      if s.u64[at] == JV_HOLE
        e = jo_find(jp(o), k)
        h.u64[e] = k | ((f & (JP_E | JP_C) | JP_A) << 40)
        ret o
      end
    end
  end
  v = s.u64[at]
  if jo_cls(o) == JC_ARRAY
    if k == ja(JA_length)
      if v != JV_HOLE
        ret ja_setlen(o, v)
      end
      ret o
    end
  end
  if v == JV_HOLE
    v = JV_UNDEF
    if old >= 0
      v = js_own(o, k)
    end
  end
  if (k >> 48) == JT_INT
    if jo_haslist(o) != 0
      n = ja_len(o)
      jo_def(o, k, v, f)
      if jival(k) >= n
        jhs(jp(o) + JO_LEN, jival(k) + 1)
      end
      ret o
    end
  end
  jo_def(o, k, v, f)
  ret o
endfn

fn js_desc o:i64 k:i64 -> i64
  h = static JH
  f = js_flags(o, k)
  if f < 0
    ret JV_UNDEF
  end
  r = jo_plain()
  if f & JP_A != 0
    q = jp(jh(jo_find(jp(o), k) + 1))
    jo_add(r, ja(JA_get), h.u64[q + 1], JP_ALL)
    jo_add(r, ja(JA_set), h.u64[q + 2], JP_ALL)
  else
    jo_add(r, ja(JA_value), js_own(o, k), JP_ALL)
    jo_add(r, ja(JA_writable), jbool(f & JP_W), JP_ALL)
  end
  jo_add(r, ja(JA_enumerable), jbool((f & JP_E) >> 1), JP_ALL)
  jo_add(r, ja(JA_configurable), jbool((f & JP_C) >> 2), JP_ALL)
  ret r
endfn

fn jl_getdesc t:i64 a:i64 n:i64 -> i64
  o = js_obj(jarg(a, n, 0))
  if o == JV_EXC
    ret o
  end
  k = js_pkey(jarg(a, n, 1))
  if k == JV_EXC
    ret k
  end
  if jo_cls(o) == JC_PROXY
    f = jx_trap(o, JA_getOwnPropertyDescriptor)
    if f == JV_EXC
      ret f
    end
    if f != 0
      ret js_call2(f, jh(jp(o) + JO_B), jx_ptarget(o), js_keystr(k))
    end
    o = jx_ptarget(o)
  end
  ret js_desc(o, k)
endfn

fn jl_getdescs t:i64 a:i64 n:i64 -> i64
  o = js_obj(jarg(a, n, 0))
  if o == JV_EXC
    ret o
  end
  r = jo_plain()
  q = ja_new(0)
  e = js_keys(o, q, 3)
  m = ja_len(q)
  for i 0 m
    k = js_pkey(jl_get(q, i))
    jo_def(r, k, js_desc(o, k), JP_ALL)
  end
  ret r
endfn

; how 1 no new properties, 2 none removed either, 3 none changed; 5 Reflect's
fn jl_freeze how:i64 t:i64 a:i64 n:i64 -> i64
  h = static JH
  o = jarg(a, n, 0)
  if (o >> 48) != JT_OBJ
    ret o
  end
  p = jp(o)
  w = h.u64[p + JO_CLS] | JOF_CLOSED
  k = how & 3
  if k == 3
    w = w | JOF_FROZEN
  end
  h.u64[p + JO_CLS] = w
  if k > 1
    q = h.u64[p + JO_PROPS] & 0xffffffff
    m = 0
    if q != 0
      m = h.u64[p + JO_USED]
    end
    for i 0 m
      e = q + 3 + i * 2
      x = h.u64[e]
      if x != 0
        f = (x >> 40) & 255
        f = f & ~JP_C
        if k == 3
          f = f & ~JP_W
        end
        h.u64[e] = x & JKEYM | (f << 40)
      end
    end
  end
  if how == 5
    ret JV_TRUE
  end
  ret o
endfn

; how 1 may it get more properties, 2 is it sealed, 3 frozen
fn jl_isfrozen how:i64 t:i64 a:i64 n:i64 -> i64
  h = static JH
  o = jarg(a, n, 0)
  if (o >> 48) != JT_OBJ
    if how == 1
      ret JV_FALSE
    end
    ret JV_TRUE
  end
  p = jp(o)
  w = h.u64[p + JO_CLS]
  if how == 1
    if w & JOF_CLOSED != 0
      ret JV_FALSE
    end
    ret JV_TRUE
  end
  if (w & JOF_CLOSED) == 0
    ret JV_FALSE
  end
  if w & JOF_FROZEN != 0
    ret JV_TRUE
  end
  if how == 3
    if jo_haslist(o) != 0
      if h.u64[p + JO_LEN] != 0
        ret JV_FALSE
      end
    end
  end
  q = h.u64[p + JO_PROPS] & 0xffffffff
  m = 0
  if q != 0
    m = h.u64[p + JO_USED]
  end
  for i 0 m
    x = h.u64[q + 3 + i * 2]
    if x != 0
      f = (x >> 40) & 255
      if f & JP_C != 0
        ret JV_FALSE
      end
      if how == 3
        if (f & JP_W) != 0
          ret JV_FALSE
        end
      end
    end
  end
  ret JV_TRUE
endfn

fn js_isis a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  oc_ = 0
  if a == JV_NZERO
    oc_ = 1
  end
  if oc_ == 0
    if b == JV_NZERO
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret js_seq(a, b)
endfn

fn jl_is t:i64 a:i64 n:i64 -> i64
  ret jbool(js_isis(jarg(a, n, 0), jarg(a, n, 1)))
endfn

; the things v goes through, as a list; f a function each goes through first, or JV_UNDEF
fn js_list v:i64 f:i64 me:i64 -> i64
  js_push(v)
  r = ja_new(0)
  js_push(r)
  at = jgl(JG_SP)
  js_push(JV_UNDEF)
  js_push(JV_UNDEF)
  m = js_get(v, jgl(JR_SYMITER))
  if m == JV_EXC
    ret m
  end
  i = 0
  oc_ = 0
  if m == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if m == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    v = js_obj(v)
    if v == JV_EXC
      ret v
    end
    n = jv_len(v)
    if n < 0
      ret JV_EXC
    end
    while i < n
      x = jv_at(v, i)
      if x == JV_EXC
        ret x
      end
      if f != JV_UNDEF
        x = js_call2(f, me, x, jint(i))
        if x == JV_EXC
          ret x
        end
      end
      ja_push(r, x)
      i += 1
      if jgl(JG_DEAD) != 0
        ret r
      end
    end
    ret r
  end
  if jx_iter(v, at, 1) == JV_EXC
    ret JV_EXC
  end
  loop
    x = jx_next(at)
    if x == JV_EXC
      ret x
    end
    if x == JV_HOLE
      break
    end
    if f != JV_UNDEF
      x = js_call2(f, me, x, jint(i))
      if x == JV_EXC
        e = jgl(JG_EXC)
        x = jx_close(at)
        jgs(JG_EXC, e)
        ret JV_EXC
      end
    end
    ja_push(r, x)
    i += 1
    if jgl(JG_DEAD) != 0
      break
    end
  end
  ret r
endfn

fn jl_fromentries t:i64 a:i64 n:i64 -> i64
  l = js_list(jarg(a, n, 0), JV_UNDEF, JV_UNDEF)
  if l == JV_EXC
    ret l
  end
  js_push(l)
  r = jo_plain()
  js_push(r)
  m = ja_len(l)
  for i 0 m
    e = jl_get(l, i)
    k = js_get(e, jint(0))
    if k == JV_EXC
      ret k
    end
    k = js_pkey(k)
    if k == JV_EXC
      ret k
    end
    v = js_get(e, jint(1))
    if v == JV_EXC
      ret v
    end
    jo_def(r, k, v, JP_ALL)
  end
  ret r
endfn

fn jl_groupby t:i64 a:i64 n:i64 -> i64
  l = js_list(jarg(a, n, 0), JV_UNDEF, JV_UNDEF)
  if l == JV_EXC
    ret l
  end
  js_push(l)
  r = jo_new(JC_OBJECT, JV_NULL)
  js_push(r)
  m = ja_len(l)
  for i 0 m
    k = js_call2(jarg(a, n, 1), JV_UNDEF, jl_get(l, i), jint(i))
    if k == JV_EXC
      ret k
    end
    k = js_pkey(k)
    if k == JV_EXC
      ret k
    end
    g = js_own(r, k)
    if g == JV_HOLE
      g = ja_new(0)
      jo_add(r, k, g, JP_ALL)
    end
    ja_push(g, jl_get(l, i))
  end
  ret r
endfn

; ---------------------------------------------------------------- Function
; the text s of a script is read and made: a function piece, or 0 with what was wrong in JG_EXC. how 2: its last value is wanted
; the n bytes of JSB are kept for those who ask functions of the script how they read
fn js_keepsrc n:i64
  if jh_room(n / 8 + 4) == 0
    ret
  end
  p = jh_new(2 + n / 8, JK_RAW)
  h = static JH
  s = static JSB
  k = (n + 7) / 8
  for i 0 k
    h.u64[p + 1 + i] = s.u64[i]
  end
  jgs(JR_SRC, jref(p))
endfn

fn jx_compile n:i64 how:i64 -> i64
  g = static JG
  top = g.u64[JG_HTOP]
  t = jr_script(n, 0)
  r = 0
  if t != 0
    r = jm_script(t, how)
  end
  if r == 0
    jx_unname()
  end
  g.u64[JG_HTOP] = top
  g.u64[JR_SRC] = JV_UNDEF
  if r != 0
    ret r
  end
  m = ja(JA_msg_syntax)
  oc_ = 0
  if t != 0
    oc_ = 1
  end
  if oc_ == 0
    if jr(J_ERR) == 2
      oc_ = 1
    end
  end
  if oc_ == 0
    if jr(J_ERR) == 3
      oc_ = 1
    end
  end
  if oc_ != 0
    m = ja(JA_msg_toobig)
  else
    s = static JSB
    line = 1
    e = jmin(jr(J_EPOS), n)
    for i 0 e
      if s[i] == 10
        line += 1
      end
    end
    m = js_cat(m, js_str(jint(line)))
  end
  jgs(JG_EXC, jx_error(jgl(JR_SYNERR), m))
  ret 0
endfn

; a script that broke off leaves its names bound to things that are gone
fn jx_unname
  h = static JH
  a = static JAT
  for i 0 JAT_N
    p = a.u32[i]
    if p != 0
      h.u64[p + 2] = 0
    end
  end
endfn

; a string into JSB as UTF-8 from place n on. Returns where it ends
fn js_tobuf v:i64 n:i64 -> i64
  b = static JSB
  a1_ = JSB_MAX - n
  w = slice b n a1_
  ret n + js_bytes(v, w)
endfn

; a string as UTF-8 into b, as much as fits whole signs. Returns how many bytes
fn js_bytes v:i64 b:buf -> i64
  p = js_flat(v)
  m = js_len(v)
  z = len(b)
  n = 0
  i = 0
  while i < m
    c = js_ch(p, i)
    i += 1
    if n + 4 > z
      ret n
    end
    if c < 128
      b[n] = c
      n += 1
      cont
    end
    if c < 0x800
      b[n] = 0xc0 | (c >> 6)
      b[n + 1] = 0x80 | (c & 63)
      n += 2
      cont
    end
    if (c & 0xfc00) == 0xd800
      if i < m
        d = js_ch(p, i)
        if (d & 0xfc00) == 0xdc00
          i += 1
          c = 0x10000 + ((c & 1023) << 10) + (d & 1023)
          b[n] = 0xf0 | (c >> 18)
          b[n + 1] = 0x80 | ((c >> 12) & 63)
          b[n + 2] = 0x80 | ((c >> 6) & 63)
          b[n + 3] = 0x80 | (c & 63)
          n += 4
          cont
        end
      end
    end
    if (c & 0xf800) == 0xd800
      c = 0xfffd
    end
    b[n] = 0xe0 | (c >> 12)
    b[n + 1] = 0x80 | ((c >> 6) & 63)
    b[n + 2] = 0x80 | (c & 63)
    n += 3
  end
  ret n
endfn

; what a function piece gives when it runs as a script
fn jx_runpiece r:i64 -> i64
  f = jo_new(JC_FUNC, jgl(JR_FUNCTION))
  jhs(jp(f) + JO_A, jref(r))
  ret js_call0(f, jgl(JR_WINDOW))
endfn

fn jl_Function t:i64 a:i64 n:i64 -> i64
  k = js_tobuf(ja(JA_fnhead), 0)
  for i 0 n
    if i == n - 1
      k = js_tobuf(ja(JA_fnbody), k)
    else
      if i > 0
        k = js_tobuf(ja(JA_comma), k)
      end
    end
    v = js_str(jarg(a, n, i))
    if v == JV_EXC
      ret v
    end
    k = js_tobuf(v, k)
  end
  if n == 0
    k = js_tobuf(ja(JA_fnbody), k)
  end
  k = js_tobuf(ja(JA_fntail), k)
  js_keepsrc(k)
  r = jx_compile(k, 2)
  if r == 0
    ret JV_EXC
  end
  ret jx_runpiece(r)
endfn

fn jl_eval t:i64 a:i64 n:i64 -> i64
  v = jarg(a, n, 0)
  if (v >> 48) != JT_STR
    ret v
  end
  k = js_tobuf(v, 0)
  js_keepsrc(k)
  r = jx_compile(k, 2)
  if r == 0
    ret JV_EXC
  end
  ret jx_runpiece(r)
endfn

fn jl_fcall t:i64 a:i64 n:i64 -> i64
  k = jgl(JG_SP)
  js_push(t)
  js_push(jarg(a, n, 0))
  for i 1 n
    js_push(js_st(a + i))
  end
  ret js_callat(k, jmax(n - 1, 0))
endfn

fn js_applylist f:i64 t:i64 l:i64 -> i64
  k = jgl(JG_SP)
  js_push(f)
  js_push(t)
  m = js_pushlist(l)
  if m < 0
    ret JV_EXC
  end
  ret js_callat(k, m)
endfn

; what is in a list-like thing onto the stack; how many, -1 when that threw
fn js_pushlist l:i64 -> i64
  oc_ = 0
  if l == JV_UNDEF
    oc_ = 1
  end
  if oc_ == 0
    if l == JV_NULL
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  if (l >> 48) != JT_OBJ
    l = js_type(0, l, JA_msg_notobj)
    ret -1
  end
  n = jv_len(l)
  if n < 0
    ret -1
  end
  if jgl(JG_SP) + n + 3000 > JST_N
    l = js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
    ret -1
  end
  for i 0 n
    v = jv_at(l, i)
    if v == JV_EXC
      ret -1
    end
    js_push(v)
  end
  ret n
endfn

fn jl_fapply t:i64 a:i64 n:i64 -> i64
  ret js_applylist(t, jarg(a, n, 0), jarg(a, n, 1))
endfn

fn jl_rapply t:i64 a:i64 n:i64 -> i64
  ret js_applylist(jarg(a, n, 0), jarg(a, n, 1), jarg(a, n, 2))
endfn

fn jl_rconstruct t:i64 a:i64 n:i64 -> i64
  f = jarg(a, n, 0)
  w = f
  if n > 2
    w = jarg(a, n, 2)
  end
  k = jgl(JG_SP)
  js_push(f)
  js_push(JV_UNDEF)
  m = js_pushlist(jarg(a, n, 1))
  if m < 0
    ret JV_EXC
  end
  ret js_newat(k, m, w)
endfn

; new f(v)
fn js_new1 f:i64 v:i64 -> i64
  k = jgl(JG_SP)
  js_push(f)
  js_push(JV_UNDEF)
  js_push(v)
  ret js_newat(k, 1, f)
endfn

fn jl_fbind t:i64 a:i64 n:i64 -> i64
  if js_callable(t) == 0
    ret js_type(0, t, JA_msg_notfn)
  end
  m = jmax(n, 1)
  q = jv_vals(m, JV_UNDEF)
  for i 0 n
    jhs(q + 1 + i, js_st(a + i))
  end
  f = jo_new(JC_BOUND, js_proto(t))
  jhs(jp(f) + JO_A, t)
  jhs(jp(f) + JO_B, jref(q))
  l = js_get(t, ja(JA_length))
  k = 0
  if (l >> 48) == JT_INT
    k = jmax(jival(l) - (m - 1), 0)
  end
  jo_add(f, ja(JA_length), jint(k), JP_C)
  jo_add(f, ja(JA_name), js_cat(ja(JA_msg_bound), js_fname(t)), JP_C)
  ret f
endfn

fn jl_fstr t:i64 a:i64 n:i64 -> i64
  if js_callable(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  if jo_cls(t) == JC_FUNC
    h = static JH
    i = h.u64[jp(t) + JO_A] & 0xffffffff
    q = h.u64[i + JI_TEXT]
    f = h.u64[i + JI_FLAGS]
    z = jival(h.u64[i + JI_TO])
    a = jival(h.u64[i + JI_FROM])
    if (q >> 48) == JT_REF
      if z > a
        b = (jp(q) + 1) * 8
        a1_ = b + a
        a2_ = z - a
        s = slice h a1_ a2_
        r = js_utf(s, z - a)
        if (f & JF_METHOD) != 0
          if (f & JF_CTOR) == 0
            r = js_cat(js_fname(t), r)
          end
        end
        if (f & JF_ASYNC) != 0
          if (f & JF_ARROW) == 0
            r = js_cat(ja(JA_msg_async), r)
          end
        end
        ret r
      end
    end
  else
    if jo_cls(t) == JC_NATIVE
      if jival(jh(jp(t) + JO_A)) == JL_defctor
        ret js_cat(js_cat(ja(JA_msg_cls), js_fname(t)), ja(JA_msg_empty))
      end
    end
  end
  ret js_cat(js_cat(ja(JA_msg_fn), js_fname(t)), ja(JA_msg_native))
endfn

fn jl_fhas t:i64 a:i64 n:i64 -> i64
  if js_callable(t) == 0
    ret JV_FALSE
  end
  r = js_plaininst(jarg(a, n, 0), t)
  if r == JV_EXC
    ret r
  end
  ret jbool(r)
endfn

; ---------------------------------------------------------------- Array
fn jl_Array t:i64 a:i64 n:i64 -> i64
  p = js_newproto(JR_ARRAY)
  r = ja_new(0)
  jhs(jp(r) + JO_PROTO, p)
  v = jarg(a, n, 0)
  oc_ = 0
  if n == 1
    if (v >> 48) == JT_INT
      oc_ = 1
    end
  end
  if oc_ == 0
    if n == 1
      if (v >> 48) < JT_OBJ
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    if ja_setlen(r, v) == JV_EXC
      ret JV_EXC
    end
    ret r
  end
  for i 0 n
    ja_push(r, js_st(a + i))
  end
  ret r
endfn

fn jl_isarray t:i64 a:i64 n:i64 -> i64
  v = jarg(a, n, 0)
  while jv_cls(v) == JC_PROXY
    v = jx_ptarget(v)
  end
  if jv_cls(v) == JC_ARRAY
    ret JV_TRUE
  end
  ret JV_FALSE
endfn

fn jl_of t:i64 a:i64 n:i64 -> i64
  r = ja_new(n)
  for i 0 n
    ja_push(r, js_st(a + i))
  end
  ret js_aslist(t, r)
endfn

; a list made by a class that descends from Array becomes one of its kind
fn js_aslist t:i64 r:i64 -> i64
  oc_ = 0
  if r == JV_EXC
    oc_ = 1
  end
  if oc_ == 0
    if jv_cls(t) == JC_NATIVE
      oc_ = 1
    end
  end
  if oc_ == 0
    if js_callable(t) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret r
  end
  js_push(r)
  o = js_newat0(t)
  if o == JV_EXC
    ret o
  end
  if jv_cls(o) != JC_ARRAY
    ret r
  end
  js_push(o)
  n = ja_len(r)
  for i 0 n
    ja_push(o, jl_get(r, i))
  end
  ret o
endfn

fn js_newat0 f:i64 -> i64
  k = jgl(JG_SP)
  js_push(f)
  js_push(JV_UNDEF)
  ret js_newat(k, 0, f)
endfn

fn jl_from t:i64 a:i64 n:i64 -> i64
  v = jarg(a, n, 0)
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
    ret js_type(0, v, JA_msg_notiter)
  end
  f = jarg(a, n, 1)
  if f != JV_UNDEF
    if js_callable(f) == 0
      ret js_type(0, f, JA_msg_notfn)
    end
  end
  ret js_aslist(t, js_list(v, f, jarg(a, n, 2)))
endfn

fn jl_at t:i64 a:i64 n:i64 -> i64
  t = js_obj(t)
  if t == JV_EXC
    ret t
  end
  m = jv_len(t)
  i = jarg_int(a, n, 0, 0)
  oc_ = 0
  if m < 0
    oc_ = 1
  end
  if oc_ == 0
    if i == JX_BAD
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_EXC
  end
  if i < 0
    i += m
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
    ret JV_UNDEF
  end
  ret jv_at(t, i)
endfn

fn jl_concat t:i64 a:i64 n:i64 -> i64
  t = js_obj(t)
  if t == JV_EXC
    ret t
  end
  r = ja_new(0)
  js_push(r)
  a1_ = n + 1
  for i 0 a1_
    v = t
    if i != 0
      v = js_st(a + i - 1)
    end
    s = 0
    if jv_cls(v) == JC_ARRAY
      s = 1
    else
      if (v >> 48) == JT_OBJ
        s = js_true(js_get(v, jgl(JR_SYMSPREAD)))
      end
    end
    if s != 0
      m = jv_len(v)
      if m < 0
        ret JV_EXC
      end
      if jh_room(m + 100) == 0
        jgs(JG_DEAD, 1)
        ret r
      end
      x = jl_room(jp(r), ja_len(r) + m)
      for j 0 m
        x = JV_HOLE
        if jv_there(v, j) != 0
          x = jv_at(v, j)
        end
        ja_push(r, x)
      end
    else
      ja_push(r, v)
    end
  end
  ret r
endfn

fn jl_copywithin t:i64 a:i64 n:i64 -> i64
  i = 0
  m = jv_len(t)
  to = jx_place(jarg_int(a, n, 0, 0), m)
  from = jx_place(jarg_int(a, n, 1, 0), m)
  e = jx_place(jarg_int(a, n, 2, m), m)
  c = jmin(e - from, m - to)
  if c <= 0
    ret t
  end
  r = ja_new(c)
  for i 0 c
    ja_push(r, jv_at(t, from + i))
  end
  for i 0 c
    x = js_set(t, js_ikey(to + i), jl_get(r, i))
  end
  ret t
endfn

; how 0 forEach, 1 map, 2 filter, 3 some, 4 every, 5 find, 6 findIndex, 7 findLast, 8 findLastIndex
fn jl_each how:i64 t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  js_push(o)
  f = jarg(a, n, 0)
  me = jarg(a, n, 1)
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  if js_callable(f) == 0
    ret js_type(0, f, JA_msg_notfn)
  end
  r = JV_UNDEF
  oc_ = 0
  if how == 1
    oc_ = 1
  end
  if oc_ == 0
    if how == 2
      oc_ = 1
    end
  end
  if oc_ != 0
    r = ja_new(0)
    js_push(r)
    if how == 1
      x = ja_setlen(r, jint(m))
    end
  end
  i = 0
  d = 1
  if how >= 7
    i = m - 1
    d = -1
  end
  loop
    if i < 0
      break
    end
    if i >= m
      break
    end
    v = JV_HOLE
    if jo_cls(o) == JC_ARRAY
      v = jl_get(o, i)
    end
    if v == JV_HOLE
      oc_ = 0
      if how >= 5
        oc_ = 1
      end
      if oc_ == 0
        if js_has(o, js_ikey(i)) != 0
          oc_ = 1
        end
      end
      if oc_ != 0
        v = js_get(o, js_ikey(i))
      end
    end
    if v == JV_EXC
      ret v
    end
    if v != JV_HOLE
      js_push(v)
      x = js_call3(f, me, v, jn_i(i), o)
      js_drop(1)
      if x == JV_EXC
        ret x
      end
      if how < 5
        if how < 3
          if how == 1
            x = jl_set(r, i, x)
          else
            if how == 2
              if js_true(x) != 0
                ja_push(r, v)
              end
            end
          end
        else
          if how == 3
            if js_true(x) != 0
              ret JV_TRUE
            end
          else
            if how == 4
              if js_true(x) == 0
                ret JV_FALSE
              end
            end
          end
        end
      else
        if how < 7
          if how == 5
            if js_true(x) != 0
              ret v
            end
          else
            if how == 6
              if js_true(x) != 0
                ret jn_i(i)
              end
            end
          end
        else
          if how == 7
            if js_true(x) != 0
              ret v
            end
          else
            if how == 8
              if js_true(x) != 0
                ret jn_i(i)
              end
            end
          end
        end
      end
    end
    i += d
  end
  if how == 3
    ret JV_FALSE
  end
  if how == 4
    ret JV_TRUE
  end
  oc_ = 0
  if how == 6
    oc_ = 1
  end
  if oc_ == 0
    if how == 8
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jint(-1)
  end
  ret r
endfn

fn jl_fill t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  m = jv_len(o)
  i = jarg_int(a, n, 1, 0)
  e = jarg_int(a, n, 2, m)
  oc_ = 0
  if m < 0
    oc_ = 1
  end
  if oc_ == 0
    if i == JX_BAD
      oc_ = 1
    end
  end
  if oc_ == 0
    if e == JX_BAD
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_EXC
  end
  i = jx_place(i, m)
  e = jx_place(e, m)
  v = jarg(a, n, 0)
  if jo_cls(o) == JC_ARRAY
    if e > i
      x = jl_room(jp(o), e)
    end
  end
  while i < e
    if js_set(o, js_ikey(i), v) == JV_EXC
      ret JV_EXC
    end
    i += 1
  end
  ret o
endfn

fn js_flatten r:i64 o:i64 d:i64
  m = ja_len(o)
  e1_ = m
  i = 0 - 1
  loop
    i += 1
    if i >= e1_
      break
    end
    v = jl_get(o, i)
    if v == JV_HOLE
      cont
    end
    oc_ = 0
    if d > 0
      if jv_cls(v) == JC_ARRAY
        if jgl(JG_DEPTH) < 34
          oc_ = 1
        end
      end
    end
    if oc_ != 0
      jgs(JG_DEPTH, jgl(JG_DEPTH) + 1)
      js_flatten(r, v, d - 1)
      jgs(JG_DEPTH, jgl(JG_DEPTH) - 1)
    else
      ja_push(r, v)
    end
    if jgl(JG_DEAD) != 0
      ret
    end
  end
endfn

fn jl_flat t:i64 a:i64 n:i64 -> i64
  d = jarg_int(a, n, 0, 1)
  if d == JX_BAD
    ret JV_EXC
  end
  r = ja_new(0)
  if jv_cls(t) != JC_ARRAY
    t = jl_slice(t, a, 0)
    if t == JV_EXC
      ret t
    end
  end
  js_push(t)
  js_push(r)
  js_flatten(r, t, d)
  js_drop(2)
  ret r
endfn

fn jl_flatmap t:i64 a:i64 n:i64 -> i64
  m = jl_each(1, t, a, n)
  if m == JV_EXC
    ret m
  end
  r = ja_new(0)
  js_flatten(r, m, 1)
  ret r
endfn

; how 0 the first place, 1 the last, 2 is it there
fn jl_index how:i64 t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  v = jarg(a, n, 0)
  d = 0
  if how == 1
    d = m - 1
  end
  i = jarg_int(a, n, 1, d)
  if i == JX_BAD
    ret JV_EXC
  end
  if how == 1
    if i < 0
      i += m
    end
    i = jmin(i, m - 1)
  else
    i = jx_place(i, m)
  end
  loop
    if i < 0
      break
    end
    if i >= m
      break
    end
    x = JV_HOLE
    if jo_cls(o) == JC_ARRAY
      x = jl_get(o, i)
    end
    if x == JV_HOLE
      oc_ = 0
      if how == 2
        oc_ = 1
      end
      if oc_ == 0
        if js_has(o, js_ikey(i)) != 0
          oc_ = 1
        end
      end
      if oc_ != 0
        x = js_get(o, js_ikey(i))
      end
    end
    if x == JV_EXC
      ret x
    end
    if x != JV_HOLE
      oc_ = 0
      if x == v
        oc_ = 1
      end
      if oc_ == 0
        if js_seq(x, v) != 0
          oc_ = 1
        end
      end
      if oc_ != 0
        if how == 2
          ret JV_TRUE
        end
        if v != JV_NAN
          ret jn_i(i)
        end
      end
    end
    if how == 1
      i -= 1
    else
      i += 1
    end
  end
  if how == 2
    ret JV_FALSE
  end
  ret jint(-1)
endfn

fn jl_join t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  js_push(o)
  s = jarg(a, n, 0)
  if s == JV_UNDEF
    s = ja(JA_comma)
  end
  s = js_str(s)
  if s == JV_EXC
    ret s
  end
  js_push(s)
  ; a list inside itself gives nothing
  if jh(jp(o) + JO_CLS) & 1024 != 0
    ret jgl(JR_EMPTY)
  end
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  jhs(jp(o) + JO_CLS, jh(jp(o) + JO_CLS) | 1024)
  r = jgl(JR_EMPTY)
  k = jgl(JG_SP)
  js_push(r)
  for i 0 m
    if i != 0
      r = js_cat(r, s)
    end
    v = jv_at(o, i)
    if v != JV_UNDEF
      if v != JV_NULL
        if v != JV_EXC
          jhs2(k, r)
          v = js_str(v)
          if v != JV_EXC
            r = js_cat(r, v)
          end
        end
      end
    end
    if v == JV_EXC
      r = v
      break
    end
    if jgl(JG_DEAD) != 0
      break
    end
  end
  jhs(jp(o) + JO_CLS, jh(jp(o) + JO_CLS) & ~1024)
  ret r
endfn

; a place on the stack gets v
fn jhs2 k:i64 v:i64
  s = static JST
  s.u64[k] = v
endfn

fn jl_arrstr t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_ARRAY
    if jv_cls(t) != JC_TYPED
      ret jl_objstr(t, a, n)
    end
  end
  ret jl_join(t, 0, 0)
endfn

fn jl_pop t:i64 a:i64 n:i64 -> i64
  m = jv_len(t)
  if m < 0
    ret JV_EXC
  end
  if m == 0
    ret JV_UNDEF
  end
  v = jv_at(t, m - 1)
  if v == JV_EXC
    ret v
  end
  if jv_cls(t) == JC_ARRAY
    if jh(jp(t) + JO_CLS) & JOF_FROZEN != 0
      ret js_type(JA_msg_frozen, JV_HOLE, 0)
    end
    x = jl_set(t, m - 1, JV_HOLE)
    jhs(jp(t) + JO_LEN, m - 1)
    ret v
  end
  x = js_delete(t, js_ikey(m - 1))
  x = js_set(t, ja(JA_length), jn_i(m - 1))
  ret v
endfn

fn jl_push t:i64 a:i64 n:i64 -> i64
  i = 0
  if jv_cls(t) == JC_ARRAY
    if jh(jp(t) + JO_CLS) & (JOF_CLOSED | JOF_FROZEN) != 0
      ret js_type(JA_msg_frozen, JV_HOLE, 0)
    end
    for i 0 n
      ja_push(t, js_st(a + i))
    end
    ret jn_i(ja_len(t))
  end
  m = jv_len(t)
  if m < 0
    ret JV_EXC
  end
  for i 0 n
    if js_set(t, js_ikey(m + i), js_st(a + i)) == JV_EXC
      ret JV_EXC
    end
  end
  if js_set(t, ja(JA_length), jn_i(m + n)) == JV_EXC
    ret JV_EXC
  end
  ret jn_i(m + n)
endfn

fn jl_reduce how:i64 t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  js_push(o)
  f = jarg(a, n, 0)
  if js_callable(f) == 0
    ret js_type(0, f, JA_msg_notfn)
  end
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  i = 0
  d = 1
  if how != 0
    i = m - 1
    d = -1
  end
  v = JV_HOLE
  if n > 1
    v = js_st(a + 1)
  end
  loop
    if i < 0
      break
    end
    if i >= m
      break
    end
    if jv_there(o, i) != 0
      x = jv_at(o, i)
      if x == JV_EXC
        ret x
      end
      if v == JV_HOLE
        v = x
      else
        k = jgl(JG_SP)
        js_push(f)
        js_push(JV_UNDEF)
        js_push(v)
        js_push(x)
        js_push(jn_i(i))
        js_push(o)
        v = js_callat(k, 4)
        if v == JV_EXC
          ret v
        end
      end
    end
    i += d
  end
  if v == JV_HOLE
    ret js_type(JA_msg_reduce, JV_HOLE, 0)
  end
  ret v
endfn

; a copy of anything like a list; holes become undefined when fill is 1
fn js_dup o:i64 fill:i64 -> i64
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  r = ja_new(m)
  for i 0 m
    x = JV_HOLE
    oc_ = 0
    if fill != 0
      oc_ = 1
    end
    if oc_ == 0
      if jv_there(o, i) != 0
        oc_ = 1
      end
    end
    if oc_ != 0
      x = jv_at(o, i)
    end
    if x == JV_EXC
      ret x
    end
    ja_push(r, x)
  end
  ret r
endfn

fn jl_reverse copy:i64 t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  if copy != 0
    o = js_dup(o, 1)
  end
  if o == JV_EXC
    ret o
  end
  m = jv_len(o)
  i = 0
  j = m - 1
  while i < j
    x = JV_HOLE
    y = JV_HOLE
    if jv_there(o, i) != 0
      x = jv_at(o, i)
    end
    if jv_there(o, j) != 0
      y = jv_at(o, j)
    end
    js_putat(o, i, y)
    js_putat(o, j, x)
    i += 1
    j -= 1
  end
  ret o
endfn

; element i becomes v, which may be a hole
fn js_putat o:i64 i:i64 v:i64
  if v == JV_HOLE
    x = js_delete(o, js_ikey(i))
  else
    x = js_set(o, js_ikey(i), v)
  end
endfn

fn jl_shift t:i64 a:i64 n:i64 -> i64
  i = 0
  h = static JH
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  if m == 0
    ret JV_UNDEF
  end
  v = jv_at(o, 0)
  p = jp(o)
  if jo_cls(o) == JC_ARRAY
    if h.u64[p + JO_CLS] & JOF_FROZEN != 0
      ret js_type(JA_msg_frozen, JV_HOLE, 0)
    end
    q = h.u64[p + JO_ELEMS] & 0xffffffff
    if q != 0
      e = q + jmin(m, (h.u64[q] & 0xffffffff) - 1)
      i = q + 1
      while i < e
        h.u64[i] = h.u64[i + 1]
        i += 1
      end
      h.u64[e] = JV_HOLE
    end
    h.u64[p + JO_LEN] = m - 1
    ret v
  end
  for i 1 m
    x = JV_HOLE
    if jv_there(o, i) != 0
      x = jv_at(o, i)
    end
    js_putat(o, i - 1, x)
  end
  js_putat(o, m - 1, JV_HOLE)
  x = js_set(o, ja(JA_length), jn_i(m - 1))
  ret v
endfn

fn jl_slice t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  m = jv_len(o)
  i = jarg_int(a, n, 0, 0)
  e = jarg_int(a, n, 1, m)
  oc_ = 0
  if m < 0
    oc_ = 1
  end
  if oc_ == 0
    if i == JX_BAD
      oc_ = 1
    end
  end
  if oc_ == 0
    if e == JX_BAD
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_EXC
  end
  i = jx_place(i, m)
  e = jx_place(e, m)
  r = ja_new(0)
  if e > i
    if jh_room(e - i + 100) == 0
      jgs(JG_DEAD, 1)
      ret r
    end
    x = jl_room(jp(r), e - i)
  end
  while i < e
    x = JV_HOLE
    if jv_there(o, i) != 0
      x = jv_at(o, i)
    end
    ja_push(r, x)
    i += 1
  end
  ret r
endfn

fn jl_splice t:i64 a:i64 n:i64 -> i64
  j = 0
  h = static JH
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  m = jv_len(o)
  i = jarg_int(a, n, 0, 0)
  oc_ = 0
  if m < 0
    oc_ = 1
  end
  if oc_ == 0
    if i == JX_BAD
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_EXC
  end
  i = jx_place(i, m)
  c = m - i
  if n == 0
    c = 0
  end
  if n > 1
    c = jarg_int(a, n, 1, 0)
    if c == JX_BAD
      ret JV_EXC
    end
    c = jmin(jmax(c, 0), m - i)
  end
  r = ja_new(c)
  for j 0 c
    x = JV_HOLE
    if jv_there(o, i + j) != 0
      x = jv_at(o, i + j)
    end
    ja_push(r, x)
  end
  x = js_move(o, i + c, i + jmax(n - 2, 0), m)
  if x == JV_EXC
    ret x
  end
  for j 2 n
    x = js_set(o, js_ikey(i + j - 2), js_st(a + j))
  end
  ret r
endfn

; what stands from place from on in a list of m goes to place to; the length follows
fn js_move o:i64 from:i64 to:i64 m:i64 -> i64
  i = 0
  h = static JH
  p = jp(o)
  d = to - from
  if d == 0
    ret o
  end
  if jo_cls(o) == JC_ARRAY
    if h.u64[p + JO_CLS] & (JOF_CLOSED | JOF_FROZEN) != 0
      ret js_type(JA_msg_frozen, JV_HOLE, 0)
    end
    if jl_room(p, m + jmax(d, 0)) == 0
      ret o
    end
    q = (h.u64[p + JO_ELEMS] & 0xffffffff) + 1
    if d > 0
      i = m - 1
      while i >= from
        h.u64[q + i + d] = h.u64[q + i]
        i -= 1
      end
    else
      for i from m
        h.u64[q + i + d] = h.u64[q + i]
      end
      a1_ = m + d
      for i a1_ m
        h.u64[q + i] = JV_HOLE
      end
    end
    h.u64[p + JO_LEN] = m + d
    ret o
  end
  if d > 0
    i = m - 1
    while i >= from
      x = JV_HOLE
      if jv_there(o, i) != 0
        x = jv_at(o, i)
      end
      js_putat(o, i + d, x)
      i -= 1
    end
  else
    for i from m
      x = JV_HOLE
      if jv_there(o, i) != 0
        x = jv_at(o, i)
      end
      js_putat(o, i + d, x)
    end
    a2_ = m + d
    for i a2_ m
      js_putat(o, i, JV_HOLE)
    end
  end
  ret js_set(o, ja(JA_length), jn_i(m + d))
endfn

fn jl_unshift t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  if js_move(o, 0, n, m) == JV_EXC
    ret JV_EXC
  end
  for i 0 n
    x = js_set(o, js_ikey(i), js_st(a + i))
  end
  ret jn_i(m + n)
endfn

fn jl_with t:i64 a:i64 n:i64 -> i64
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  r = js_dup(o, 1)
  if r == JV_EXC
    ret r
  end
  i = jarg_int(a, n, 0, 0)
  if i == JX_BAD
    ret JV_EXC
  end
  if i < 0
    i += ja_len(r)
  end
  oc_ = 0
  if i < 0
    oc_ = 1
  end
  if oc_ == 0
    if i >= ja_len(r)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_fail(JR_RANGEERR, JA_msg_index, JV_HOLE, 0)
  end
  x = jl_set(r, i, jarg(a, n, 1))
  ret r
endfn

; is x to stand behind y. f: the function that says so, or JV_UNDEF. 1, 0 or JV_EXC
fn js_after x:i64 y:i64 f:i64 -> i64
  if f == JV_UNDEF
    if js_cmp(x, y) > 0
      ret 1
    end
    ret 0
  end
  r = js_call2(f, JV_UNDEF, x, y)
  if r == JV_EXC
    ret r
  end
  if (r >> 48) != JT_INT
    r = js_num(r)
    if r == JV_EXC
      ret r
    end
  end
  if jn_lt(JV_INT0, r) == 1
    ret 1
  end
  ret 0
endfn

; the places of l (a list without holes) in order, as a new list of numbers; both lists stand on the stack meanwhile
fn js_order l:i64 f:i64 -> i64
  n = ja_len(l)
  js_push(l)
  p = ja_new(n)
  js_push(p)
  q = ja_new(n)
  js_push(q)
  for i 0 n
    ja_push(p, jint(i))
    ja_push(q, JV_INT0)
  end
  ; runs of 8 by putting each in its place, then merging
  w = 8
  i = 0
  while i < n
    e = jmin(i + w, n)
    for j i e
      v = jl_get(p, j)
      k = j
      while k > i
        u = jl_get(p, k - 1)
        r = js_after(jl_get(l, jival(u)), jl_get(l, jival(v)), f)
        if r == JV_EXC
          ret r
        end
        if r == 0
          break
        end
        x = jl_set(p, k, u)
        k -= 1
      end
      x = jl_set(p, k, v)
    end
    i = e
  end
  while w < n
    i = 0
    while i < n
      m = jmin(i + w, n)
      e = jmin(m + w, n)
      j = i
      k = m
      o = i
      while o < e
        r = 0
        if j >= m
          r = 1
        else
          if k < e
            r = js_after(jl_get(l, jival(jl_get(p, j))), jl_get(l, jival(jl_get(p, k))), f)
            if r == JV_EXC
              ret r
            end
          end
        end
        if r != 0
          x = jl_set(q, o, jl_get(p, k))
          k += 1
        else
          x = jl_set(q, o, jl_get(p, j))
          j += 1
        end
        o += 1
      end
      i = e
    end
    x = p
    p = q
    q = x
    w = w * 2
  end
  ret p
endfn

fn jl_sort copy:i64 t:i64 a:i64 n:i64 -> i64
  i = 0
  f = jarg(a, n, 0)
  if f != JV_UNDEF
    if js_callable(f) == 0
      ret js_type(0, f, JA_msg_notfn)
    end
  end
  o = js_obj(t)
  if o == JV_EXC
    ret o
  end
  if copy != 0
    o = js_dup(o, 1)
  end
  if o == JV_EXC
    ret o
  end
  js_push(o)
  m = jv_len(o)
  if m < 0
    ret JV_EXC
  end
  ; undefined goes to the end, holes behind that
  l = ja_new(0)
  js_push(l)
  u = 0
  for i 0 m
    if jv_there(o, i) != 0
      v = jv_at(o, i)
      if v == JV_EXC
        ret v
      end
      if v == JV_UNDEF
        u += 1
      else
        ja_push(l, v)
      end
    end
  end
  k = l
  if f == JV_UNDEF
    k = ja_new(0)
    js_push(k)
    c = ja_len(l)
    for i 0 c
      v = js_str(jl_get(l, i))
      if v == JV_EXC
        ret v
      end
      ja_push(k, v)
    end
  end
  p = js_order(k, f)
  if p == JV_EXC
    ret p
  end
  c = ja_len(l)
  for i 0 c
    if js_set(o, js_ikey(i), jl_get(l, jival(jl_get(p, i)))) == JV_EXC
      ret JV_EXC
    end
  end
  a1_ = c + u
  for i c a1_
    x = js_set(o, js_ikey(i), JV_UNDEF)
  end
  a2_ = c + u
  for i a2_ m
    x = js_delete(o, js_ikey(i))
  end
  ret o
endfn

; ---------------------------------------------------------------- going through things
; how: 0 values, 1 places, 2 both; 3 the signs of a text; 5 keys of a map, 6 its values, 7 both; 8 a set's twice; 9 what a pattern finds
fn jl_iter how:i64 t:i64 a:i64 n:i64 -> i64
  if how == 3
    t = js_str(t)
    if t == JV_EXC
      ret t
    end
  else
    if how >= 5
      if jv_cls(t) != JC_MAP
        if jv_cls(t) != JC_SET
          ret js_type(JA_msg_badthis, JV_HOLE, 0)
        end
      end
    else
      t = js_obj(t)
      if t == JV_EXC
        ret t
      end
    end
  end
  ret js_iter(how, t)
endfn

fn js_iter how:i64 t:i64 -> i64
  i = jo_new(JC_ITER, jgl(JR_ARRITER))
  jhs(jp(i) + JO_A, t)
  jhs(jp(i) + JO_B, how)
  ret i
endfn

fn jl_step o:i64 -> i64
  h = static JH
  p = jp(o)
  t = h.u64[p + JO_A]
  how = h.u64[p + JO_B]
  i = h.u64[p + JO_LEN]
  if t == JV_UNDEF
    ret JV_HOLE
  end
  v = JV_HOLE
  if how < 3
    n = jv_len(t)
    if n < 0
      ret JV_EXC
    end
    if i < n
      h.u64[p + JO_LEN] = i + 1
      if how == 1
        ret jn_i(i)
      end
      v = jv_at(t, i)
      if v == JV_EXC
        ret v
      end
      if how == 2
        v = js_two(jn_i(i), v)
      end
      ret v
    end
  else
    if how == 3
      n = js_len(t)
      if i < n
        q = js_flat(t)
        c = js_ch(q, i)
        e = i + 1
        if (c & 0xfc00) == 0xd800
          if e < n
            if (js_ch(q, e) & 0xfc00) == 0xdc00
              e += 1
            end
          end
        end
        h.u64[p + JO_LEN] = e
        ret js_sub(t, i, e)
      end
    else
      if how == 9
        ret jr_iterstep(o)
      else
        m = jp(t)
        e = h.u64[m + JO_A] & 0xffffffff
        n = h.u64[m + JO_LEN]
        while i < n
          k = h.u64[e + 1 + i * 2]
          v = h.u64[e + 2 + i * 2]
          i += 1
          if k != JV_HOLE
            h.u64[p + JO_LEN] = i
            if how == 5
              ret k
            end
            if how == 6
              ret v
            end
            if how == 8
              ret js_two(k, k)
            end
            ret js_two(k, v)
          end
        end
      end
    end
  end
  h.u64[p + JO_A] = JV_UNDEF
  ret JV_HOLE
endfn

fn jl_iternext t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_ITER
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  v = jl_step(t)
  if v == JV_EXC
    ret v
  end
  if v == JV_HOLE
    ret jx_result(JV_UNDEF, 1)
  end
  ret jx_result(v, 0)
endfn

fn jl_gen mode:i64 t:i64 a:i64 n:i64 -> i64
  ret jx_gennext(t, mode, jarg(a, n, 0))
endfn

fn jl_agen mode:i64 t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_AGEN
    ret js_type(0, t, JA_msg_notgen)
  end
  ret jx_agask(t, mode, jarg(a, n, 0))
endfn

; ---------------------------------------------------------------- Boolean, Symbol, Error
fn jl_Boolean t:i64 a:i64 n:i64 -> i64
  v = jbool(js_true(jarg(a, n, 0)))
  if jgl(JG_NEWT) == JV_UNDEF
    ret v
  end
  o = jo_new(JC_BOOL, js_newproto(JR_BOOLEAN))
  jhs(jp(o) + JO_A, v)
  ret o
endfn

fn jl_boolval t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) == JC_BOOL
    ret jh(jp(t) + JO_A)
  end
  oc_ = 0
  if t == JV_TRUE
    oc_ = 1
  end
  if oc_ == 0
    if t == JV_FALSE
      oc_ = 1
    end
  end
  if oc_ != 0
    ret t
  end
  ret js_type(JA_msg_badthis, JV_HOLE, 0)
endfn

fn jl_boolstr t:i64 a:i64 n:i64 -> i64
  v = jl_boolval(t, a, n)
  if v == JV_EXC
    ret v
  end
  ret js_str(v)
endfn

fn jl_Symbol t:i64 a:i64 n:i64 -> i64
  if jgl(JG_NEWT) != JV_UNDEF
    ret js_type(0, jgl(JG_CALLEE), JA_msg_notctor)
  end
  v = jarg(a, n, 0)
  if v != JV_UNDEF
    v = js_str(v)
  end
  if v == JV_EXC
    ret v
  end
  ret js_symbol(v)
endfn

fn jl_symval t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) == JC_SYMBOL
    ret jh(jp(t) + JO_A)
  end
  if (t >> 48) == JT_SYM
    ret t
  end
  ret js_type(JA_msg_badthis, JV_HOLE, 0)
endfn

fn jl_symdesc t:i64 a:i64 n:i64 -> i64
  v = jl_symval(t, a, n)
  if v == JV_EXC
    ret v
  end
  ret jh(jp(v) + 1)
endfn

fn js_symshow v:i64 -> i64
  d = jh(jp(v) + 1)
  if d == JV_UNDEF
    d = jgl(JR_EMPTY)
  end
  ret js_cat(js_cat(ja(JA_msg_symopen), d), ja(JA_rparen))
endfn

fn jl_symstr t:i64 a:i64 n:i64 -> i64
  v = jl_symval(t, a, n)
  if v == JV_EXC
    ret v
  end
  ret js_symshow(v)
endfn

fn jl_symfor t:i64 a:i64 n:i64 -> i64
  k = js_str(jarg(a, n, 0))
  if k == JV_EXC
    ret k
  end
  l = jgl(JR_SYMREG)
  m = ja_len(l)
  for i 0 m
    s = jl_get(l, i)
    if js_same(jh(jp(s) + 1), k) != 0
      ret s
    end
  end
  s = js_symbol(k)
  ja_push(l, s)
  ret s
endfn

fn jl_symkey t:i64 a:i64 n:i64 -> i64
  l = jgl(JR_SYMREG)
  m = ja_len(l)
  for i 0 m
    if jl_get(l, i) == jarg(a, n, 0)
      ret jh(jp(jl_get(l, i)) + 1)
    end
  end
  ret JV_UNDEF
endfn

fn jl_Error root:i64 t:i64 a:i64 n:i64 -> i64
  p = js_newproto(root)
  i = 0
  if root == JR_AGGERR
    i = 1
  end
  e = jo_new(JC_ERROR, p)
  js_push(e)
  m = jarg(a, n, i)
  if m != JV_UNDEF
    m = js_str(m)
    if m == JV_EXC
      ret m
    end
    jo_add(e, ja(JA_message), m, JP_W | JP_C)
  else
    m = jgl(JR_EMPTY)
  end
  o = jarg(a, n, i + 1)
  if (o >> 48) == JT_OBJ
    if js_has(o, ja(JA_cause)) == 1
      jo_add(e, ja(JA_cause), js_get(o, ja(JA_cause)), JP_W | JP_C)
    end
  end
  if i != 0
    l = js_list(jarg(a, n, 0), JV_UNDEF, JV_UNDEF)
    if l == JV_EXC
      ret l
    end
    jo_add(e, ja(JA_errors), l, JP_W | JP_C)
  end
  jx_stack(e, m)
  ret e
endfn

fn jl_errstr t:i64 a:i64 n:i64 -> i64
  if (t >> 48) != JT_OBJ
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  x = js_get(t, ja(JA_name))
  if x == JV_EXC
    ret x
  end
  if x == JV_UNDEF
    x = ja(JA_Error)
  end
  x = js_str(x)
  m = js_get(t, ja(JA_message))
  if m == JV_EXC
    ret m
  end
  if m == JV_UNDEF
    m = jgl(JR_EMPTY)
  end
  m = js_str(m)
  oc_ = 0
  if m == JV_EXC
    oc_ = 1
  end
  if oc_ == 0
    if x == JV_EXC
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_EXC
  end
  if js_len(x) == 0
    ret m
  end
  if js_len(m) == 0
    ret x
  end
  ret js_cat(js_cat(x, ja(JA_msg_colon)), m)
endfn

; ---------------------------------------------------------------- Math
fn jl_math how:i64 t:i64 a:i64 n:i64 -> i64
  v = js_num(jarg(a, n, 0))
  if v == JV_EXC
    ret v
  end
  whole = 0
  if (v >> 48) == JT_INT
    whole = 1
  end
  if how < 6
    if how == 0
      if whole != 0
        ret jn_i(jabs(jival(v)))
      end
      ret v & 0x7fffffffffffffff
    end
    if how == 5
      oc_ = 0
      if v == JV_NAN
        oc_ = 1
      end
      if oc_ == 0
        if v == JV_NZERO
          oc_ = 1
        end
      end
      if oc_ != 0
        ret v
      end
      if jn_lt(v, JV_INT0) == 1
        ret jint(-1)
      end
      if jn_lt(JV_INT0, v) == 1
        ret jint(1)
      end
      ret v
    end
    if whole != 0
      ret v
    end
    ret jn_whole(v, how - 1)
  end
  d = jn_d(v)
  one = 0x3ff0000000000000
  half = 0x3fe0000000000000
  r = JV_NAN
  if how < 17
    if how < 11
      if how < 8
        if how == 6
          r = jf_sqrt(d)
        else
          if how == 7
            s = d & JV_NZERO
            d = d & 0x7fffffffffffffff
            r = d
            if d != 0
              if d != JV_INF
                if d <= JV_INF
                  r = jm_pow(d, 0x3fd5555555555555)
                  ; one step of Newton: r - (r - d/r^2) / 3
                  r = jf_sub(r, jf_div(jf_sub(r, jf_div(d, jf_mul(r, r))), 0x4008000000000000))
                end
              end
            end
            r = r | s
          end
        end
      else
        if how < 9
          if how == 8
            r = jm_exp(d)
          end
        else
          if how == 9
            if jf_lt(d & 0x7fffffffffffffff, 0x3ee4f8b588e368f1) != 0
              r = jf_add(d, jf_mul(half, jf_mul(d, d)))
            else
              r = jf_sub(jm_exp(d), one)
            end
            if d == JV_NZERO
              r = d
            end
          else
            if how == 10
              r = jm_log(d)
            end
          end
        end
      end
    else
      if how < 14
        if how < 12
          if how == 11
            if jf_lt(d & 0x7fffffffffffffff, 0x3ee4f8b588e368f1) != 0
              r = jf_sub(d, jf_mul(half, jf_mul(d, d)))
            else
              r = jm_log(jf_add(d, one))
            end
            if d == JV_NZERO
              r = d
            end
          end
        else
          if how == 12
            r = jf_div(jm_log(d), 0x3fe62e42fefa39ef)
            r = js_nearint(r)
          else
            if how == 13
              r = jf_div(jm_log(d), 0x40026bb1bbb55516)
              r = js_nearint(r)
            end
          end
        end
      else
        if how < 15
          if how == 14
            r = jm_sin(d, 0)
          end
        else
          if how == 15
            r = jm_sin(d, 1)
          else
            if how == 16
              r = jf_div(jm_sin(d, 0), jm_sin(d, 1))
            end
          end
        end
      end
    end
  else
    if how < 22
      if how < 19
        if how == 17
          r = jm_atan2(d, jf_sqrt(jf_mul(jf_sub(one, d), jf_add(one, d))))
        else
          if how == 18
            r = jm_atan2(jf_sqrt(jf_mul(jf_sub(one, d), jf_add(one, d))), d)
          end
        end
      else
        if how < 20
          if how == 19
            r = jm_atan(d)
          end
        else
          if how == 20
            x = jm_exp(d)
            y = jf_div(one, x)
            if how == 20
              r = jf_mul(half, jf_sub(x, y))
            else
              if how == 21
                r = jf_mul(half, jf_add(x, y))
              else
                r = jf_div(jf_sub(x, y), jf_add(x, y))
                if x == JV_INF
                  r = one
                end
                if x == 0
                  r = one | JV_NZERO
                end
              end
            end
            if d == JV_NZERO
              if how != 21
                r = d
              end
            end
          else
            if how == 21
              x = jm_exp(d)
              y = jf_div(one, x)
              if how == 20
                r = jf_mul(half, jf_sub(x, y))
              else
                if how == 21
                  r = jf_mul(half, jf_add(x, y))
                else
                  r = jf_div(jf_sub(x, y), jf_add(x, y))
                  if x == JV_INF
                    r = one
                  end
                  if x == 0
                    r = one | JV_NZERO
                  end
                end
              end
              if d == JV_NZERO
                if how != 21
                  r = d
                end
              end
            end
          end
        end
      end
    else
      if how < 25
        if how < 23
          if how == 22
            x = jm_exp(d)
            y = jf_div(one, x)
            if how == 20
              r = jf_mul(half, jf_sub(x, y))
            else
              if how == 21
                r = jf_mul(half, jf_add(x, y))
              else
                r = jf_div(jf_sub(x, y), jf_add(x, y))
                if x == JV_INF
                  r = one
                end
                if x == 0
                  r = one | JV_NZERO
                end
              end
            end
            if d == JV_NZERO
              if how != 21
                r = d
              end
            end
          end
        else
          if how == 23
            r = js_f32(js_tof32(d))
          else
            if how == 24
              ret jint(jclz(jn_u32(v)) - 32)
            end
          end
        end
      else
        if how < 26
          if how == 25
            s = d & JV_NZERO
            d = d & 0x7fffffffffffffff
            r = jm_log(jf_add(d, jf_sqrt(jf_add(jf_mul(d, d), one)))) | s
          end
        else
          if how == 26
            r = jm_log(jf_add(d, jf_sqrt(jf_sub(jf_mul(d, d), one))))
          else
            if how == 27
              r = jf_mul(half, jm_log(jf_div(jf_add(one, d), jf_sub(one, d))))
            end
          end
        end
      end
    end
  end
  ret jf_val(r)
endfn

; a logarithm that should be whole is
fn js_nearint d:i64 -> i64
  v = jf_val(d)
  oc_ = 0
  if (v >> 48) == JT_INT
    oc_ = 1
  end
  if oc_ == 0
    if v == JV_NAN
      oc_ = 1
    end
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
    ret d
  end
  w = jn_d(jn_whole(v, 3))
  e = jf_sub(d, w) & 0x7fffffffffffffff
  if jf_lt(e, 0x3d10000000000000) != 0
    ret w
  end
  ret d
endfn

; a double as the 32 bits of a float, to the nearest (halves to even), and back
fn js_tof32 d:i64 -> i64
  s = (d >> 63) << 31
  e = ((d >> 52) & 2047) - 1023
  m = d & 0xfffffffffffff
  if e == 1024
    if m != 0
      ret s | 0x7fc00000
    end
    ret s | 0x7f800000
  end
  if e < -150
    ret s
  end
  m = m | 0x10000000000000
  k = 29
  if e < -126
    k = 29 + (0 - 126 - e)
  end
  r = m >> k
  x = m & ((1 << k) - 1)
  y = 1 << (k - 1)
  oc_ = 0
  if x > y
    oc_ = 1
  end
  if oc_ == 0
    if x == y
      if (r & 1) != 0
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    r += 1
  end
  if e < -126
    ret s | r
  end
  r = r + ((e + 126) << 23)
  if r >= 0x7f800000
    r = 0x7f800000
  end
  ret s | r
endfn

fn js_f32 w:i64 -> i64
  s = (w >> 31) << 63
  e = (w >> 23) & 255
  m = w & 0x7fffff
  if e == 255
    if m != 0
      ret JV_NAN
    end
    ret s | JV_INF
  end
  if e == 0
    if m == 0
      ret s
    end
    k = jclz(m) - 40
    m = (m << k) & 0x7fffff
    e = 1 - k
  end
  ret s | ((e + 896) << 52) | (m << 29)
endfn

fn jl_math2 how:i64 t:i64 a:i64 n:i64 -> i64
  x = js_num(jarg(a, n, 0))
  if x == JV_EXC
    ret x
  end
  y = js_num(jarg(a, n, 1))
  if y == JV_EXC
    ret y
  end
  if how == 0
    ret jf_val(jm_atan2(jn_d(x), jn_d(y)))
  end
  if how == 1
    ret jf_val(jm_pow(jn_d(x), jn_d(y)))
  end
  ret jint(sar((jn_u32(x) * jn_u32(y)) << 32, 32))
endfn

fn jl_minmax how:i64 t:i64 a:i64 n:i64 -> i64
  r = JV_INF
  if how != 0
    r = JV_NINF
  end
  bad = 0
  for i 0 n
    v = js_num(js_st(a + i))
    if v == JV_EXC
      ret v
    end
    if v == JV_NAN
      bad = 1
    end
    if how != 0
      oc_ = 0
      if jn_lt(r, v) == 1
        oc_ = 1
      end
      if oc_ == 0
        if r == JV_NZERO
          if v == JV_INT0
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        r = v
      end
    else
      oc_ = 0
      if jn_lt(v, r) == 1
        oc_ = 1
      end
      if oc_ == 0
        if v == JV_NZERO
          if r == JV_INT0
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        r = v
      end
    end
  end
  if bad != 0
    ret JV_NAN
  end
  ret r
endfn

fn jl_hypot t:i64 a:i64 n:i64 -> i64
  r = 0
  for i 0 n
    v = js_num(js_st(a + i))
    if v == JV_EXC
      ret v
    end
    d = jn_d(v)
    r = jf_add(r, jf_mul(d, d))
  end
  ret jf_val(jf_sqrt(r))
endfn

fn jl_random t:i64 a:i64 n:i64 -> i64
  g = static JSEED
  if g.u64[0] == 0
    jx_seed()
  end
  ; xorshift128+
  x = g.u64[0]
  y = g.u64[1]
  g.u64[0] = y
  x = x ^ (x << 23)
  x = x ^ (x >> 17) ^ y ^ (y >> 26)
  g.u64[1] = x
  r = (x + y) >> 11
  if r == 0
    ret JV_INT0
  end
  ret jf_val(jf_norm(0, 0 - 53, r))
endfn
static JSEED 16

; ---------------------------------------------------------------- Map and Set: JO_A keys and values in turn, JO_LEN how many places are used, JO_ELEMS
; how many are left (as a value), JO_B the table that finds them
fn js_mhash k:i64 -> i64
  if (k >> 48) == JT_STR
    ret js_hash(js_flat(k)) * 0x9E3779B1
  end
  if (k >> 48) == JT_BIG
    k = jq_u64(k)
  end
  ret (k ^ (k >> 32)) * 0x9E3779B1
endfn

; the place of key k in the map at p, -1 for none
fn js_mfind p:i64 k:i64 -> i64
  h = static JH
  t = h.u64[p + JO_B] & 0xffffffff
  if t == 0
    ret -1
  end
  if k == JV_NZERO
    k = JV_INT0
  end
  m = h.u64[t + 1]
  i = (js_mhash(k) >> 8) & m
  e = h.u64[p + JO_A] & 0xffffffff
  s = 0
  if (k >> 48) == JT_STR
    s = 1
  end
  t = (t + 2) * 2
  loop
    j = h.u32[t + i]
    if j == 0
      ret -1
    end
    x = h.u64[e + j * 2 - 1]
    if x == k
      ret j - 1
    end
    if s != 0
      if (x >> 48) == JT_STR
        if js_same(x, k) != 0
          ret j - 1
        end
      end
    end
    if (k >> 48) == JT_BIG
      if js_seq(x, k) != 0
        ret j - 1
      end
    end
    i = (i + 1) & m
  end
  ret 0
endfn

fn js_mput p:i64 k:i64 v:i64
  h = static JH
  if k == JV_NZERO
    k = JV_INT0
  end
  i = js_mfind(p, k)
  e = h.u64[p + JO_A] & 0xffffffff
  if i >= 0
    h.u64[e + 2 + i * 2] = v
    ret
  end
  n = h.u64[p + JO_LEN]
  cap = 0
  if e != 0
    cap = (h.u64[e] & 0xffffffff) / 2
  end
  if n + 1 >= cap
    live = jival(h.u64[p + JO_ELEMS])
    if e == 0
      live = 0
      h.u64[p + JO_ELEMS] = JV_INT0
    end
    cap = 8
    if live >= 4
      cap = live * 2 + 2
    end
    if jh_room(cap * 5) == 0
      jgs(JG_DEAD, 1)
      ret
    end
    q = jh_new(cap * 2 + 1, JK_VALS)
    m = 16
    while m < cap * 2
      m = m * 2
    end
    t = jh_new(2 + m / 2, JK_RAW)
    h.u64[t + 1] = m - 1
    k2 = 0
    for j 0 n
      x = h.u64[e + 1 + j * 2]
      if x != JV_HOLE
        h.u64[q + 1 + k2 * 2] = x
        h.u64[q + 2 + k2 * 2] = h.u64[e + 2 + j * 2]
        k2 += 1
        js_mtab(t, x, k2)
      end
    end
    n = k2
    e = q
    h.u64[p + JO_A] = jref(q)
    h.u64[p + JO_B] = jref(t)
  end
  h.u64[e + 1 + n * 2] = k
  h.u64[e + 2 + n * 2] = v
  h.u64[p + JO_LEN] = n + 1
  h.u64[p + JO_ELEMS] = h.u64[p + JO_ELEMS] + 1
  js_mtab(h.u64[p + JO_B] & 0xffffffff, k, n + 1)
endfn

fn js_mtab t:i64 k:i64 e:i64
  h = static JH
  m = h.u64[t + 1]
  i = (js_mhash(k) >> 8) & m
  t = (t + 2) * 2
  while h.u32[t + i] != 0
    i = (i + 1) & m
  end
  h.u32[t + i] = e
endfn

fn js_msize p:i64 -> i64
  h = static JH
  if h.u64[p + JO_ELEMS] == 0
    ret 0
  end
  ret jival(h.u64[p + JO_ELEMS])
endfn

; this, when it is a map or a set of any kind
fn js_ismap t:i64 -> i64
  c = jv_cls(t)
  oc_ = 0
  if c == JC_MAP
    oc_ = 1
  end
  if oc_ == 0
    if c == JC_SET
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

fn jl_Map cls:i64 t:i64 a:i64 n:i64 -> i64
  if jgl(JG_NEWT) == JV_UNDEF
    ret js_type(JA_msg_newp, JV_HOLE, 0)
  end
  p = JR_MAP
  if cls == 13
    p = JR_SET
  end
  if cls == 14
    p = JR_WEAKMAP
    cls = JC_MAP
  end
  if cls == 15
    p = JR_WEAKSET
    cls = JC_SET
  end
  m = jo_new(cls, js_newproto(p))
  js_push(m)
  v = jarg(a, n, 0)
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
    ret m
  end
  l = js_list(v, JV_UNDEF, JV_UNDEF)
  if l == JV_EXC
    ret l
  end
  js_push(l)
  c = ja_len(l)
  for i 0 c
    e = jl_get(l, i)
    x = e
    if cls == JC_MAP
      if (e >> 48) != JT_OBJ
        ret js_type(0, e, JA_msg_notobj)
      end
      e = js_get(x, jint(0))
      if e == JV_EXC
        ret e
      end
      x = js_get(x, jint(1))
      if x == JV_EXC
        ret x
      end
    end
    js_mput(jp(m), e, x)
  end
  ret m
endfn

fn jl_mget t:i64 a:i64 n:i64 -> i64
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  i = js_mfind(jp(t), jarg(a, n, 0))
  if i < 0
    ret JV_UNDEF
  end
  ret jh(jp(jh(jp(t) + JO_A)) + 2 + i * 2)
endfn

fn jl_mset t:i64 a:i64 n:i64 -> i64
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  js_mput(jp(t), jarg(a, n, 0), jarg(a, n, 1))
  ret t
endfn

fn jl_sadd t:i64 a:i64 n:i64 -> i64
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  js_mput(jp(t), jarg(a, n, 0), jarg(a, n, 0))
  ret t
endfn

fn jl_mhas t:i64 a:i64 n:i64 -> i64
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  if js_mfind(jp(t), jarg(a, n, 0)) < 0
    ret JV_FALSE
  end
  ret JV_TRUE
endfn

fn jl_mdel t:i64 a:i64 n:i64 -> i64
  h = static JH
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  p = jp(t)
  i = js_mfind(p, jarg(a, n, 0))
  if i < 0
    ret JV_FALSE
  end
  e = h.u64[p + JO_A] & 0xffffffff
  h.u64[e + 1 + i * 2] = JV_HOLE
  h.u64[e + 2 + i * 2] = JV_UNDEF
  h.u64[p + JO_ELEMS] = h.u64[p + JO_ELEMS] - 1
  ret JV_TRUE
endfn

fn jl_mclear t:i64 a:i64 n:i64 -> i64
  h = static JH
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  p = jp(t)
  h.u64[p + JO_A] = 0
  h.u64[p + JO_B] = 0
  h.u64[p + JO_LEN] = 0
  h.u64[p + JO_ELEMS] = JV_INT0
  ret JV_UNDEF
endfn

fn jl_msize t:i64 a:i64 n:i64 -> i64
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  ret jint(js_msize(jp(t)))
endfn

fn jl_meach t:i64 a:i64 n:i64 -> i64
  h = static JH
  if js_ismap(t) == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  f = jarg(a, n, 0)
  if js_callable(f) == 0
    ret js_type(0, f, JA_msg_notfn)
  end
  p = jp(t)
  i = 0
  while i < h.u64[p + JO_LEN]
    e = h.u64[p + JO_A] & 0xffffffff
    k = h.u64[e + 1 + i * 2]
    i += 1
    if k != JV_HOLE
      if js_call3(f, jarg(a, n, 1), h.u64[e + i * 2], k, t) == JV_EXC
        ret JV_EXC
      end
    end
  end
  ret JV_UNDEF
endfn

fn jl_mgroup t:i64 a:i64 n:i64 -> i64
  g = 0
  l = js_list(jarg(a, n, 0), JV_UNDEF, JV_UNDEF)
  if l == JV_EXC
    ret l
  end
  js_push(l)
  r = jo_new(JC_MAP, jgl(JR_MAP))
  js_push(r)
  m = ja_len(l)
  for i 0 m
    k = js_call2(jarg(a, n, 1), JV_UNDEF, jl_get(l, i), jint(i))
    if k == JV_EXC
      ret k
    end
    j = js_mfind(jp(r), k)
    if j < 0
      g = ja_new(0)
      js_mput(jp(r), k, g)
    else
      g = jh(jp(jh(jp(r) + JO_A)) + 2 + j * 2)
    end
    ja_push(g, jl_get(l, i))
  end
  ret r
endfn

fn jl_WeakRef t:i64 a:i64 n:i64 -> i64
  o = jo_new(JC_OBJECT, js_newproto(JR_WEAKREF))
  jhs(jp(o) + JO_A, jarg(a, n, 0))
  ret o
endfn

fn jl_deref t:i64 a:i64 n:i64 -> i64
  if (t >> 48) != JT_OBJ
    ret JV_UNDEF
  end
  ret jh(jp(t) + JO_A)
endfn

; ---------------------------------------------------------------- Promise
fn jl_Promise t:i64 a:i64 n:i64 -> i64
  if jgl(JG_NEWT) == JV_UNDEF
    ret js_type(JA_msg_newp, JV_HOLE, 0)
  end
  f = jarg(a, n, 0)
  if js_callable(f) == 0
    ret js_type(0, f, JA_msg_notfn)
  end
  p = jx_promise()
  jhs(jp(p) + JO_PROTO, js_newproto(JR_PROMISE))
  js_push(p)
  jx_pair(p, 0)
  k = jgl(JG_SP)
  bad = js_st(k - 1)
  r = js_call2(f, JV_UNDEF, js_st(k - 2), bad)
  if r == JV_EXC
    if jgl(JG_DEAD) != 0
      ret r
    end
    e = jgl(JG_EXC)
    jgs(JG_EXC, JV_UNDEF)
    r = js_call1(bad, JV_UNDEF, e)
  end
  ret p
endfn

fn jl_then t:i64 a:i64 n:i64 -> i64
  if jv_cls(t) != JC_PROMISE
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  p = jx_promise()
  jhs(jp(p) + JO_PROTO, js_proto(t))
  jx_then(t, jarg(a, n, 0), jarg(a, n, 1), p, JV_UNDEF)
  ret p
endfn

fn js_then t:i64 f:i64 g:i64 -> i64
  h = js_get(t, ja(JA_then))
  if h == JV_EXC
    ret h
  end
  ret js_call2(h, t, f, g)
endfn

fn jl_catch t:i64 a:i64 n:i64 -> i64
  ret js_then(t, JV_UNDEF, jarg(a, n, 0))
endfn

; a function of our own that keeps values with it
fn js_keeping id:i64 a:i64 b:i64 c:i64 d:i64 -> i64
  h = static JH
  q = jv_vals(4, JV_UNDEF)
  h.u64[q + 1] = a
  h.u64[q + 2] = b
  h.u64[q + 3] = c
  h.u64[q + 4] = d
  f = jx_native(id, jint(1))
  h.u64[jp(f) + JO_B] = jref(q)
  ret f
endfn

fn js_kept i:i64 -> i64
  h = static JH
  ret h.u64[(h.u64[jp(jgl(JG_CALLEE)) + JO_B] & 0xffffffff) + 1 + i]
endfn

fn jl_finally t:i64 a:i64 n:i64 -> i64
  f = jarg(a, n, 0)
  if js_callable(f) == 0
    ret js_then(t, f, f)
  end
  x = js_keeping(JL_finstep, f, JV_FALSE, JV_UNDEF, JV_UNDEF)
  js_push(x)
  y = js_keeping(JL_finstep, f, JV_TRUE, JV_UNDEF, JV_UNDEF)
  ret js_then(t, x, y)
endfn

; the function of finally ran; then what was there goes on
fn jl_finstep t:i64 a:i64 n:i64 -> i64
  v = jarg(a, n, 0)
  bad = js_kept(1)
  r = js_call0(js_kept(0), JV_UNDEF)
  if r == JV_EXC
    ret r
  end
  p = jx_topromise(r)
  js_push(p)
  ret js_then(p, js_keeping(JL_finpass, v, bad, JV_UNDEF, JV_UNDEF), JV_UNDEF)
endfn

fn jl_finpass t:i64 a:i64 n:i64 -> i64
  v = js_kept(0)
  if js_kept(1) == JV_TRUE
    ret js_throw(v)
  end
  ret v
endfn

fn jl_presolve t:i64 a:i64 n:i64 -> i64
  v = jarg(a, n, 0)
  if jv_cls(v) == JC_PROMISE
    ret v
  end
  ret jx_topromise(v)
endfn

fn jl_preject t:i64 a:i64 n:i64 -> i64
  p = jx_promise()
  jx_reject(p, jarg(a, n, 0))
  ret p
endfn

fn jl_pwith t:i64 a:i64 n:i64 -> i64
  p = jx_promise()
  jx_pair(p, 0)
  k = jgl(JG_SP)
  o = jo_plain()
  jo_add(o, ja(JA_promise), p, JP_ALL)
  jo_add(o, ja(JA_resolve), js_st(k - 2), JP_ALL)
  jo_add(o, ja(JA_reject), js_st(k - 1), JP_ALL)
  ret o
endfn

; how 0 all, 1 allSettled, 2 any, 3 race
fn jl_pall how:i64 t:i64 a:i64 n:i64 -> i64
  i = 0
  p = jx_promise()
  js_push(p)
  l = js_list(jarg(a, n, 0), JV_UNDEF, JV_UNDEF)
  if l == JV_EXC
    if jgl(JG_DEAD) != 0
      ret l
    end
    e = jgl(JG_EXC)
    jgs(JG_EXC, JV_UNDEF)
    jx_reject(p, e)
    ret p
  end
  js_push(l)
  m = ja_len(l)
  ; what came in, and how many are still to come
  r = ja_new(m)
  js_push(r)
  for i 0 m
    ja_push(r, JV_UNDEF)
  end
  q = jo_plain()
  js_push(q)
  jhs(jp(q) + JO_A, jint(m))
  if m == 0
    if how != 3
      js_allend(how, p, r)
    end
  end
  for i 0 m
    v = jx_topromise(jl_get(l, i))
    js_push(v)
    w = js_two(r, q)
    js_push(w)
    f = JV_UNDEF
    g = JV_UNDEF
    oc_ = 0
    if how == 3
      oc_ = 1
    end
    if oc_ == 0
      if how == 2
        oc_ = 1
      end
    end
    if oc_ != 0
      f = js_keeping(JL_allone, p, JV_INT0, JV_UNDEF, JV_UNDEF)
    else
      f = js_keeping(JL_allstep, p, jint(i), w, jint(how))
    end
    js_push(f)
    oc_ = 0
    if how == 3
      oc_ = 1
    end
    if oc_ == 0
      if how == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      g = js_keeping(JL_allone, p, jint(1), JV_UNDEF, JV_UNDEF)
    else
      if how == 1
        g = js_keeping(JL_allstep, p, jint(i), w, jint(4))
      else
        g = js_keeping(JL_allstep, p, jint(i), w, jint(2))
      end
    end
    if js_then(v, f, g) == JV_EXC
      ret JV_EXC
    end
    js_drop(3)
  end
  ret p
endfn

; one decides for all
fn jl_allone t:i64 a:i64 n:i64 -> i64
  if js_kept(1) == JV_INT0
    jx_fulfil(js_kept(0), jarg(a, n, 0))
  else
    jx_reject(js_kept(0), jarg(a, n, 0))
  end
  ret JV_UNDEF
endfn

fn jl_allstep t:i64 a:i64 n:i64 -> i64
  p = js_kept(0)
  i = jival(js_kept(1))
  w = js_kept(2)
  how = jival(js_kept(3))
  if i < 0
    ret JV_UNDEF
  end
  jhs(jp(jh(jp(jgl(JG_CALLEE)) + JO_B)) + 2, jint(-1))
  r = jl_get(w, 0)
  q = jl_get(w, 1)
  v = jarg(a, n, 0)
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
    o = jo_plain()
    k = JA_fulfilled
    x = JA_value
    if how == 4
      k = JA_rejected
      x = JA_reason
    end
    jo_add(o, ja(JA_status), ja(k), JP_ALL)
    jo_add(o, ja(x), v, JP_ALL)
    v = o
  end
  x = jl_set(r, i, v)
  c = jival(jh(jp(q) + JO_A)) - 1
  jhs(jp(q) + JO_A, jint(c))
  if c == 0
    js_allend(how, p, r)
  end
  ret JV_UNDEF
endfn

fn js_allend how:i64 p:i64 r:i64
  if how != 2
    jx_settle(p, 1, r)
    ret
  end
  e = jx_error(jgl(JR_AGGERR), ja(JA_msg_anyrej))
  jo_def(e, ja(JA_errors), r, JP_W | JP_C)
  jx_reject(p, e)
endfn

fn jl_microtask t:i64 a:i64 n:i64 -> i64
  f = jarg(a, n, 0)
  if js_callable(f) == 0
    ret js_type(0, f, JA_msg_notfn)
  end
  jx_job(5, f, JV_UNDEF, JV_UNDEF)
  ret JV_UNDEF
endfn

; ---------------------------------------------------------------- Proxy, Reflect
fn js_behind o:i64 -> i64
  if jv_cls(o) != JC_PROXY
    ret 0
  end
  ret jh(jp(o) + JO_LEN)
endfn

fn jl_Proxy t:i64 a:i64 n:i64 -> i64
  if jgl(JG_NEWT) == JV_UNDEF
    ret js_type(JA_msg_newp, JV_HOLE, 0)
  end
  o = jarg(a, n, 0)
  b = jarg(a, n, 1)
  if (o >> 48) != JT_OBJ
    ret js_type(0, o, JA_msg_notobj)
  end
  if (b >> 48) != JT_OBJ
    ret js_type(0, b, JA_msg_notobj)
  end
  ; each reads through the next: a row of them takes stack
  d = jmax(js_behind(o), js_behind(b)) + 1
  if d > 60
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  p = jo_new(JC_PROXY, js_proto(o))
  jhs(jp(p) + JO_LEN, d)
  jhs(jp(p) + JO_A, o)
  jhs(jp(p) + JO_B, b)
  ret p
endfn

fn jl_rdelete t:i64 a:i64 n:i64 -> i64
  k = js_pkey(jarg(a, n, 1))
  if k == JV_EXC
    ret k
  end
  ret js_delete(jarg(a, n, 0), k)
endfn

fn jl_rget2 t:i64 a:i64 n:i64 -> i64
  k = js_pkey(jarg(a, n, 1))
  if k == JV_EXC
    ret k
  end
  o = jarg(a, n, 0)
  if (o >> 48) != JT_OBJ
    ret js_type(0, o, JA_msg_notobj)
  end
  me = o
  if n > 2
    me = jarg(a, n, 2)
  end
  ret js_getfrom(o, k, me)
endfn

fn jl_rhas t:i64 a:i64 n:i64 -> i64
  k = js_pkey(jarg(a, n, 1))
  if k == JV_EXC
    ret k
  end
  r = js_has(jarg(a, n, 0), k)
  if r == JV_EXC
    ret r
  end
  ret jbool(r)
endfn

fn jl_rset t:i64 a:i64 n:i64 -> i64
  k = js_pkey(jarg(a, n, 1))
  if k == JV_EXC
    ret k
  end
  o = jarg(a, n, 0)
  if (o >> 48) != JT_OBJ
    ret js_type(0, o, JA_msg_notobj)
  end
  f = js_flags(o, k)
  if f < 0
    if (jh(jp(o) + JO_CLS) & JOF_CLOSED) != 0
      ret JV_FALSE
    end
  end
  if f >= 0
    if (f & (JP_W | JP_A)) == 0
      ret JV_FALSE
    end
  end
  me = o
  if n > 3
    if jo_cls(o) != JC_PROXY
      me = jarg(a, n, 3)
    end
  end
  oc_ = 0
  if me != o
    if f < 0
      if jv_cls(me) == JC_PROXY
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if me != o
      if (f & JP_A) == 0
        if jv_cls(me) == JC_PROXY
          oc_ = 1
        end
      end
    end
  end
  if oc_ != 0
    ; the one asked stands before this one: the value goes to this one
    me = o
  end
  if js_setfor(o, k, jarg(a, n, 2), me) == JV_EXC
    ret JV_EXC
  end
  ret JV_TRUE
endfn

; ---------------------------------------------------------------- functions of the page itself
fn jl_gis how:i64 t:i64 a:i64 n:i64 -> i64
  v = js_num(jarg(a, n, 0))
  if v == JV_EXC
    ret v
  end
  if how != 0
    ret jbool(js_isis(v, JV_NAN))
  end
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
    ret JV_FALSE
  end
  ret JV_TRUE
endfn

; a copy of a value with everything in it; m: what was copied already
fn js_clone v:i64 m:i64 -> i64
  r = 0
  if (v >> 48) == JT_SYM
    ret js_type(JA_msg_noclone, JV_HOLE, 0)
  end
  if (v >> 48) != JT_OBJ
    ret v
  end
  i = js_mfind(jp(m), v)
  if i >= 0
    ret jh(jp(jh(jp(m) + JO_A)) + 2 + i * 2)
  end
  d = jgl(JG_DEPTH)
  if d > JX_DEEP
    ret js_fail(JR_RANGEERR, JA_msg_deep, JV_HOLE, 0)
  end
  c = jo_cls(v)
  oc_ = 0
  if js_callable(v) != 0
    oc_ = 1
  end
  if oc_ == 0
    if c == JC_PROXY
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_PROMISE
      oc_ = 1
    end
  end
  if oc_ == 0
    if c >= JC_NODE
      oc_ = 1
    end
  end
  if oc_ != 0
    ret js_type(JA_msg_noclone, JV_HOLE, 0)
  end
  jgs(JG_DEPTH, d + 1)
  p = JR_OBJECT
  oc_ = 0
  if c == JC_ARRAY
    oc_ = 1
  end
  if oc_ == 0
    if c == JC_MAP
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_SET
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_DATE
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_REGEXP
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_ERROR
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_TYPED
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_BUFFER
      oc_ = 1
    end
  end
  if oc_ != 0
    r = jo_new(c, js_proto(v))
  else
    r = jo_new(JC_OBJECT, jgl(p))
  end
  js_mput(jp(m), v, r)
  oc_ = 0
  if c == JC_DATE
    oc_ = 1
  end
  if oc_ == 0
    if c == JC_REGEXP
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_BOOL
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_NUM
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_STRING
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_TYPED
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == JC_BUFFER
      oc_ = 1
    end
  end
  if oc_ != 0
    jhs(jp(r) + JO_CLS, c)
    jhs(jp(r) + JO_A, jh(jp(v) + JO_A))
    jhs(jp(r) + JO_B, jh(jp(v) + JO_B))
    jhs(jp(r) + JO_LEN, jh(jp(v) + JO_LEN))
    oc_ = 0
    if c == JC_TYPED
      oc_ = 1
    end
    if oc_ == 0
      if c == JC_BUFFER
        oc_ = 1
      end
    end
    if oc_ != 0
      jy_dup(r)
    end
  else
    oc_ = 0
    if c == JC_MAP
      oc_ = 1
    end
    if oc_ == 0
      if c == JC_SET
        oc_ = 1
      end
    end
    if oc_ != 0
      n = jh(jp(v) + JO_LEN)
      e = jp(jh(jp(v) + JO_A))
      for i 0 n
        k = jh(e + 1 + i * 2)
        if k != JV_HOLE
          k = js_clone(k, m)
          x = js_clone(jh(e + 2 + i * 2), m)
          oc_ = 0
          if x == JV_EXC
            oc_ = 1
          end
          if oc_ == 0
            if k == JV_EXC
              oc_ = 1
            end
          end
          if oc_ != 0
            jgs(JG_DEPTH, d)
            ret JV_EXC
          end
          js_mput(jp(r), k, x)
        end
      end
    else
      if c == JC_ARRAY
        x = ja_setlen(r, jint(ja_len(v)))
      end
      l = ja_new(0)
      js_push(l)
      w = 5
      if c == JC_ERROR
        w = 1
      end
      x = js_keys(v, l, w)
      n = ja_len(l)
      for i 0 n
        k = js_pkey(jl_get(l, i))
        x = js_get(v, k)
        if x != JV_EXC
          x = js_clone(x, m)
        end
        if x == JV_EXC
          jgs(JG_DEPTH, d)
          ret JV_EXC
        end
        jo_def(r, k, x, JP_ALL)
      end
      js_drop(1)
    end
  end
  jgs(JG_DEPTH, d)
  ret r
endfn

fn jl_clone t:i64 a:i64 n:i64 -> i64
  m = jo_new(JC_MAP, jgl(JR_MAP))
  js_push(m)
  ret js_clone(jarg(a, n, 0), m)
endfn
