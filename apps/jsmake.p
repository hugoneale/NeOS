; apps/jsmake.p: from the tree of a script (apps/jsread.p) to instructions for apps/jsrun.p, for the browser. First js_res walks the whole tree
; and settles what every name means, which ones a function inside another one keeps (those live in a cell of their own); then each function
; becomes a list of instructions: 32 bits each, the operation and a number of 24 bits.
; Values stand on a stack. Between two statements it is empty, so what a loop or a try needs lives in slots beside the names.
const JB_NOP 0
const JB_CONST 1
const JB_INT 2
const JB_UNDEF 3
const JB_NULL 4
const JB_TRUE 5
const JB_FALSE 6
const JB_HOLE 7
const JB_DUP 8
const JB_DUP2 9
const JB_POP 10
const JB_SWAP 11
const JB_ROT3 12
const JB_RROT3 13
const JB_RROT4 14
const JB_GETL 16
const JB_SETL 17
const JB_POPL 18
const JB_GETC 19
const JB_SETC 20
const JB_POPC 21
const JB_GETU 22
const JB_SETU 23
const JB_NEWCU 24
const JB_NEWCH 25
const JB_WRAPC 26
const JB_COPYC 27
const JB_GETG 28
const JB_SETG 29
const JB_TYPG 30
const JB_DEFV 31
const JB_DEFL 32
const JB_KONST 33
const JB_TDZ 38
const JB_THIS 34
const JB_NEWT 35
const JB_SELF 36
const JB_HOME 37
const JB_GETP 40
const JB_GETP2 41
const JB_SETP 42
const JB_GETE 43
const JB_GETE2 44
const JB_SETE 45
const JB_DELP 46
const JB_DELE 47
const JB_INITP 48
const JB_INITE 49
const JB_INITA 50
const JB_COPYO 51
const JB_RESTO 52
const JB_SGET 53
const JB_SSET 54
const JB_KEY 55
const JB_ADD 64
const JB_SUB 65
const JB_MUL 66
const JB_DIV 67
const JB_MOD 68
const JB_EXP 69
const JB_AND 70
const JB_OR 71
const JB_XOR 72
const JB_SHL 73
const JB_SHR 74
const JB_USHR 75
const JB_EQ 76
const JB_NE 77
const JB_SEQ 78
const JB_SNE 79
const JB_LT 80
const JB_GT 81
const JB_LE 82
const JB_GE 83
const JB_IN 84
const JB_INST 85
const JB_NOT 86
const JB_BNOT 87
const JB_NEG 88
const JB_PLUS 89
const JB_TYPEOF 90
const JB_VOID 91
const JB_INC 92
const JB_DEC 93
const JB_NUM 94
const JB_JMP 96
const JB_JF 97
const JB_JT 98
const JB_JFK 99
const JB_JTK 100
const JB_JNNK 101
const JB_JNUL 102
const JB_JDEF 103
const JB_CALL 104
const JB_NEW 105
const JB_CALLA 106
const JB_NEWA 107
const JB_SUPER 108
const JB_SUPERA 109
const JB_RET 110
const JB_RETD 111
const JB_ARR 112
const JB_PUSH 113
const JB_SPREAD 114
const JB_PUSHH 115
const JB_OBJ 116
const JB_FUNC 117
const JB_CLASS 118
const JB_CLASSX 119
const JB_REGEX 120
const JB_TPLO 121
const JB_THROW 122
const JB_TRY 123
const JB_TRYF 124
const JB_ENDTRY 125
const JB_ITER 126
const JB_ITNEXT 127
const JB_ITSTEP 128
const JB_ITREST 129
const JB_ITCLOSE 130
const JB_FORIN 131
const JB_INNEXT 132
const JB_GEN 133
const JB_YIELD 134
const JB_AWAIT 135
const JB_ASYNC 136
const JB_YSTAR 137
const JB_INITF 138
const JB_FIELDS 139
const JB_TOSTR 140
const JB_IMPORT 141
const JB_AITER 142
const JB_AWNEXT 143
const JB_ERRC 144
; the name of the instruction is a property of the object on top, that is, of the one a with stands on: on goes yes or no
const JB_WHAS 145
; what a function is made of: a piece with these words
const JI_CODE 1
const JI_KONST 2
const JI_NPAR 3
const JI_NLOC 4
const JI_FLAGS 5
const JI_NAME 6
const JI_CAPS 7
const JI_ARGS 8
const JI_REST 9
const JI_LEN 10
const JI_POS 11
; the text it was read from (a raw piece, nothing when it was not kept), where it begins there and ends
const JI_TEXT 12
const JI_FROM 13
const JI_TO 14
const JI_WORDS 15
const JCB_N 262144
static JCB 1048576
static JKB 524288
; what is open around the statement being made, 8 words each: kind, name of its label, breaks and continues waiting for their target
; (chains through the instructions), slot, the finally part
static JCT 32768
static JMS 512
; how deep a script may be nested, counted in parts of parts
const JM_DEEP 1500
const M_PC 0
const M_KN 1
const M_FS 2
const M_SLOT 3
const M_TOP 4
const M_CT 5
const M_FF 6
const M_ERR 7
const M_Q1 8
const M_Q2 9
const M_FN 10
const M_LABEL 11
const M_EVAL 12
; how many with are around the place; their hidden names
const M_WN 13
static JWN 256
const JX_LOOP 1
const JX_SWITCH 2
const JX_LABEL 3
const JX_TRY 4
const JX_FIN 5
const JX_ITER 6
const JX_AITER 7

fn jm k:i64 -> i64
  s = static JMS
  ret s.u64[k]
endfn

fn jms k:i64 v:i64
  s = static JMS
  s.u64[k] = v
endfn
; ---------------------------------------------------------------- what the names mean
const JTAGB 0x8000000000000000

fn js_enter sc:i64
  h = static JH
  v = jnf(sc, 0)
  while v != 0
    n = jnf(v, 0)
    w = h.u64[n + 2]
    if w >> 63 != 0
      jnfs(v, 5, w & 0xffffffff)
    else
      jnfs(v, 5, 0)
    end
    h.u64[n + 2] = JTAGB | v
    jnfs(v, 3, jm(M_FS))
    jnfs(v, 4, jm(M_WN))
    v = jnf(v, 1)
  end
endfn

fn js_exit sc:i64
  h = static JH
  v = jnf(sc, 0)
  while v != 0
    n = jnf(v, 0)
    w = jnf(v, 5)
    if w != 0
      w = w | JTAGB
    end
    h.u64[n + 2] = w
    v = jnf(v, 1)
  end
endfn

fn js_fnof sc:i64 -> i64
  while sc != 0
    if jnfl(sc) & 1 != 0
      ret sc
    end
    sc = jnf(sc, 5)
  end
  ret 0
endfn

; function scope fs keeps variable v of a function around it; its place in the list of kept ones
fn js_cap fs:i64 v:i64 -> i64
  c = jnf(fs, 2)
  last = 0
  while c != 0
    if jnf(c, 0) == v
      ret jnf(c, 2)
    end
    last = c
    c = jnf(c, 1)
  end
  n = jnf(fs, 3)
  c = jn_new(JN_CAP, 0, v, 0)
  jnfs(c, 2, n)
  jnfs(fs, 3, n + 1)
  if last != 0
    jnfs(last, 1, c)
  else
    jnfs(fs, 2, c)
  end
  up = js_fnof(jnf(fs, 5))
  if up != 0
    if up != jnf(v, 3)
      k = js_cap(up, v)
    end
  end
  ret n
endfn

fn js_special n:i64 -> i64
  if n == jp(ja(JA_this))
    ret JVK_THIS
  end
  if n == jp(ja(JA_arguments))
    ret JVK_ARGS
  end
  if n == jp(ja(JA_new_target))
    ret JVK_NEWT
  end
  if n == jp(ja(JA_home))
    ret JVK_HOME
  end
  ret 0
endfn

; the innermost function that is no arrow: `this` and the like belong to it
fn js_owner -> i64
  fs = jm(M_FS)
  h = static JH
  while jnfl(fs) & 2 != 0
    fs = js_fnof(jnf(fs, 5))
  end
  ret fs
endfn

; name node (or none, 0) with name n is used: the row of its variable, 0 for a name of the whole page
fn js_use n:i64 -> i64
  h = static JH
  w = h.u64[n + 2]
  v = 0
  if w >> 63 != 0
    v = w & 0xffffffff
  end
  if v == 0
    k = js_special(n)
    if k == 0
      ret 0
    end
    fs = js_owner()
    v = jn_new(JN_VR, k, n, 0)
    l = jnf(fs, 1)
    if l != 0
      jnfs(l, 1, v)
    else
      jnfs(fs, 0, v)
    end
    jnfs(fs, 1, v)
    jnfs(v, 3, fs)
    h.u64[n + 2] = JTAGB | v
  end
  if jnf(v, 3) != jm(M_FS)
    if jnfl(v) & JVF_TOP != 0
      ret v
    end
    jnfl_or(v, JVF_CAP)
    k = js_cap(jm(M_FS), v)
  end
  ret v
endfn

fn js_reslist p:i64
  loop
    if p == 0
      break
    end
    if jm(M_ERR) != 0
      break
    end
    js_res(p)
    p = jnf(p, 4)
  end
endfn

fn js_resfn p:i64 top:i64
  n0 = 0
  n1 = 0
  a1 = 0
  n2 = 0
  a2 = 0
  n3 = 0
  a3 = 0
  h = static JH
  sc = jnf(p, 5)
  ff = jnfl(p)
  old = jm(M_FS)
  a0 = 0
  if ff & JF_ARROW != 0
    jnfl_or(sc, 2)
  else
    n0 = jp(ja(JA_this))
    n1 = jp(ja(JA_arguments))
    n2 = jp(ja(JA_new_target))
    n3 = jp(ja(JA_home))
    a0 = h.u64[n0 + 2]
    a1 = h.u64[n1 + 2]
    a2 = h.u64[n2 + 2]
    a3 = h.u64[n3 + 2]
    h.u64[n0 + 2] = 0
    h.u64[n1 + 2] = 0
    h.u64[n2 + 2] = 0
    h.u64[n3 + 2] = 0
  end
  jms(M_FS, sc)
  js_enter(sc)
  if top != 0
    v = jnf(sc, 0)
    while v != 0
      jnfl_or(v, JVF_TOP)
      v = jnf(v, 1)
    end
  end
  js_reslist(jnf(p, 1))
  if (ff & JF_DERIVED) != 0
    if (ff & JF_CTOR) != 0
      v = js_use(jp(ja(JA_this)))
    end
  end
  if ff & JF_CTOR != 0
    v = js_use(jp(ja(JA_home)))
  end
  if jnf(p, 2) != 0
    js_res(jnf(p, 2))
  end
  js_exit(sc)
  jms(M_FS, old)
  if (ff & JF_ARROW) == 0
    h.u64[n0 + 2] = a0
    h.u64[n1 + 2] = a1
    h.u64[n2 + 2] = a2
    h.u64[n3 + 2] = a3
  end
endfn

fn js_res p:i64
  if p == 0
    ret
  end
  h = static JH
  d = jm(M_LABEL) + 1
  jms(M_LABEL, d)
  if d > JM_DEEP
    jms(M_ERR, 3)
  end
  if jm(M_ERR) == 0
    js_res2(p)
  end
  jms(M_LABEL, jm(M_LABEL) - 1)
endfn

; name node p stands for something of another module: it becomes (0, I[number].name)
fn js_resimp p:i64 q:i64
  h = static JH
  a = jn_new(JN_IDX, 0, jr_id(ja(JA_mod_all)), jn_val(JN_NUM, h.u64[q + 1]))
  if h.u64[q + 2] != JV_UNDEF
    a = jn_new(JN_MEM, 0, a, jn_val(JN_STR, h.u64[q + 2]))
  end
  h.u64[p] = (h.u64[p] >> 32 << 32) | JN_SEQ
  jnfs(p, 0, jn_val(JN_NUM, JV_INT0))
  jnfs(p, 1, a)
  js_res(a)
endfn

fn js_res2 p:i64
  k = jnk(p)
  if k < JN_RE
    if k < JN_LOGIC
      if k < JN_OBJ
        if k < JN_TAG
          if k < JN_STR
            if k == JN_NUM
              ret
            end
          else
            if k == JN_STR
              ret
            else
              if k == JN_TPL
                js_reslist(jnf(p, 0))
              end
            end
          end
        else
          if k < JN_ID
            if k == JN_TAG
              if k != JN_LABEL
                js_res(jnf(p, 0))
              end
              if k == JN_LABEL
                js_res(jnf(p, 1))
              else
                js_reslist(jnf(p, 1))
              end
            end
          else
            if k == JN_ID
              a = jnf(p, 0)
              v = js_use(a)
              if v != 0
                if jnfl(v) & JVF_IMP != 0
                  js_resimp(p, jnf(v, 2))
                  ret
                end
              end
              jnfs(p, 1, v)
              n = jm(M_WN)
              if n != 0
                if js_special(a) == 0
                  ; every with between here and where the name was made known may have it: the innermost first in the list
                  t = static JWN
                  i = 0
                  if v != 0
                    i = jnf(v, 4)
                  end
                  while i < n
                    w = jn_new(JN_ID, 0, t.u64[i], js_use(t.u64[i]))
                    jnfs(w, 2, jnf(p, 2))
                    jnfs(p, 2, w)
                    i += 1
                  end
                end
              end
            else
              if k == JN_ARR
                js_reslist(jnf(p, 0))
              end
            end
          end
        end
      else
        if k < JN_UN
          if k < JN_FUNC
            if k == JN_OBJ
              q = jnf(p, 0)
              while q != 0
                if jnfl(q) & JPF_COMP != 0
                  js_res(jnf(q, 0))
                end
                js_res(jnf(q, 1))
                q = jnf(q, 4)
              end
            end
          else
            if k == JN_FUNC
              js_resfn(p, 0)
            else
              if k == JN_CLASS
                js_res(jnf(p, 1))
                sc = jnf(p, 5)
                js_enter(sc)
                js_res(jnf(p, 0))
                q = jnf(p, 2)
                while q != 0
                  if jnfl(q) & JPF_COMP != 0
                    js_res(jnf(q, 0))
                  end
                  js_res(jnf(q, 1))
                  q = jnf(q, 4)
                end
                js_exit(sc)
              end
            end
          end
        else
          if k < JN_POST
            if k == JN_UN
              js_res(jnf(p, 0))
            end
          else
            if k == JN_POST
              js_res(jnf(p, 0))
            else
              if k == JN_BIN
                ; a + b + c + ... leans to the left, as deep as it is long: down first, then back up
                top = p
                loop
                  oc_ = 0
                  if jnk(jnf(p, 0)) == JN_BIN
                    oc_ = 1
                  end
                  if oc_ == 0
                    if jnk(jnf(p, 0)) == JN_LOGIC
                      oc_ = 1
                    end
                  end
                  if oc_ == 0
                    if jnk(jnf(p, 0)) == JN_SEQ
                      oc_ = 1
                    end
                  end
                  if oc_ == 0
                    break
                  end
                  q = jnf(p, 0)
                  jnfs(q, 5, p)
                  p = q
                end
                js_res(jnf(p, 0))
                loop
                  js_res(jnf(p, 1))
                  if p == top
                    break
                  end
                  p = jnf(p, 5)
                end
              end
            end
          end
        end
      end
    else
      if k < JN_IDX
        if k < JN_CALL
          if k < JN_ASSIGN
            if k == JN_LOGIC
              ; a + b + c + ... leans to the left, as deep as it is long: down first, then back up
              top = p
              loop
                oc_ = 0
                if jnk(jnf(p, 0)) == JN_BIN
                  oc_ = 1
                end
                if oc_ == 0
                  if jnk(jnf(p, 0)) == JN_LOGIC
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if jnk(jnf(p, 0)) == JN_SEQ
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  break
                end
                q = jnf(p, 0)
                jnfs(q, 5, p)
                p = q
              end
              js_res(jnf(p, 0))
              loop
                js_res(jnf(p, 1))
                if p == top
                  break
                end
                p = jnf(p, 5)
              end
            end
          else
            if k == JN_ASSIGN
              js_res(jnf(p, 0))
              js_res(jnf(p, 1))
            else
              if k == JN_COND
                while p != 0
                  js_res(jnf(p, 0))
                  js_res(jnf(p, 1))
                  q = jnf(p, 2)
                  if q == 0
                    ret
                  end
                  if jnk(q) != k
                    js_res(q)
                    ret
                  end
                  p = q
                end
              end
            end
          end
        else
          if k < JN_NEW
            if k == JN_CALL
              if k != JN_LABEL
                js_res(jnf(p, 0))
              end
              if k == JN_LABEL
                js_res(jnf(p, 1))
              else
                js_reslist(jnf(p, 1))
              end
            end
          else
            if k == JN_NEW
              if k != JN_LABEL
                js_res(jnf(p, 0))
              end
              if k == JN_LABEL
                js_res(jnf(p, 1))
              else
                js_reslist(jnf(p, 1))
              end
            else
              if k == JN_MEM
                js_res(jnf(p, 0))
              end
            end
          end
        end
      else
        if k < JN_SPREAD
          if k < JN_CHAIN
            if k == JN_IDX
              js_res(jnf(p, 0))
              js_res(jnf(p, 1))
            end
          else
            if k == JN_CHAIN
              js_res(jnf(p, 0))
            else
              if k == JN_SEQ
                ; a + b + c + ... leans to the left, as deep as it is long: down first, then back up
                top = p
                loop
                  oc_ = 0
                  if jnk(jnf(p, 0)) == JN_BIN
                    oc_ = 1
                  end
                  if oc_ == 0
                    if jnk(jnf(p, 0)) == JN_LOGIC
                      oc_ = 1
                    end
                  end
                  if oc_ == 0
                    if jnk(jnf(p, 0)) == JN_SEQ
                      oc_ = 1
                    end
                  end
                  if oc_ == 0
                    break
                  end
                  q = jnf(p, 0)
                  jnfs(q, 5, p)
                  p = q
                end
                js_res(jnf(p, 0))
                loop
                  js_res(jnf(p, 1))
                  if p == top
                    break
                  end
                  p = jnf(p, 5)
                end
              end
            end
          end
        else
          if k < JN_YIELD
            if k == JN_SPREAD
              js_res(jnf(p, 0))
            end
          else
            if k == JN_YIELD
              js_res(jnf(p, 0))
            else
              if k == JN_AWAIT
                js_res(jnf(p, 0))
              end
            end
          end
        end
      end
    end
  else
    if k < JN_FOR
      if k < JN_PAREN
        if k < JN_ODD
          if k < JN_HOLE
            if k == JN_RE
              ret
            end
          else
            if k == JN_HOLE
              ret
            else
              if k == JN_SUPER
                v = js_use(jp(ja(JA_home)))
                v = js_use(jp(ja(JA_this)))
                v = js_use(jp(ja(JA_new_target)))
              end
            end
          end
        else
          if k < JN_IMPORT
            if k == JN_ODD
              ret
            end
          else
            if k == JN_IMPORT
              js_reslist(jnf(p, 0))
            else
              if k == JN_PRE
                js_res(jnf(p, 0))
              end
            end
          end
        end
      else
        if k < JN_DECL
          if k < JN_BLOCK
            if k == JN_PAREN
              js_res(jnf(p, 0))
            end
          else
            if k == JN_BLOCK
              sc = jnf(p, 5)
              if sc != 0
                js_enter(sc)
              end
              if jnfl(p) & 2 != 0
                ; with (a) b: the block { const its hidden name = a; b }
                a = jnf(p, 0)
                js_res(a)
                n = jm(M_WN)
                if n >= 30
                  jms(M_ERR, 3)
                  ret
                end
                t = static JWN
                t.u64[n] = jnf(jnf(jnf(a, 0), 0), 0)
                jms(M_WN, n + 1)
                js_res(jnf(a, 4))
                jms(M_WN, n)
              else
                js_reslist(jnf(p, 0))
              end
              if sc != 0
                js_exit(sc)
              end
            else
              if k == JN_VAR
                js_reslist(jnf(p, 0))
              end
            end
          end
        else
          if k < JN_EXPR
            if k == JN_DECL
              js_res(jnf(p, 0))
              js_res(jnf(p, 1))
            end
          else
            if k == JN_EXPR
              js_res(jnf(p, 0))
            else
              if k == JN_IF
                while p != 0
                  js_res(jnf(p, 0))
                  js_res(jnf(p, 1))
                  q = jnf(p, 2)
                  if q == 0
                    ret
                  end
                  if jnk(q) != k
                    js_res(q)
                    ret
                  end
                  p = q
                end
              end
            end
          end
        end
      end
    else
      if k < JN_CONT
        if k < JN_DO
          if k < JN_FORIN
            if k == JN_FOR
              js_enter(jnf(p, 5))
              js_res(jnf(p, 0))
              js_res(jnf(p, 1))
              js_res(jnf(p, 2))
              js_res(jnf(p, 3))
              js_exit(jnf(p, 5))
            end
          else
            if k == JN_FORIN
              js_enter(jnf(p, 5))
              js_res(jnf(p, 0))
              js_res(jnf(p, 1))
              js_res(jnf(p, 2))
              js_res(jnf(p, 3))
              js_exit(jnf(p, 5))
            else
              if k == JN_WHILE
                js_res(jnf(p, 0))
                js_res(jnf(p, 1))
              end
            end
          end
        else
          if k < JN_RET
            if k == JN_DO
              js_res(jnf(p, 0))
              js_res(jnf(p, 1))
            end
          else
            if k == JN_RET
              js_res(jnf(p, 0))
            else
              if k == JN_BRK
                ret
              end
            end
          end
        end
      else
        if k < JN_SWITCH
          if k < JN_THROW
            if k == JN_CONT
              ret
            end
          else
            if k == JN_THROW
              js_res(jnf(p, 0))
            else
              if k == JN_TRY
                js_res(jnf(p, 0))
                if jnf(p, 2) != 0
                  js_enter(jnf(p, 5))
                  js_res(jnf(p, 1))
                  js_res(jnf(p, 2))
                  js_exit(jnf(p, 5))
                end
                js_res(jnf(p, 3))
              end
            end
          end
        else
          if k < JN_LABEL
            if k == JN_SWITCH
              js_res(jnf(p, 0))
              js_enter(jnf(p, 5))
              q = jnf(p, 1)
              while q != 0
                js_res(jnf(q, 0))
                js_res(jnf(q, 1))
                q = jnf(q, 4)
              end
              js_exit(jnf(p, 5))
            end
          else
            if k == JN_LABEL
              if k != JN_LABEL
                js_res(jnf(p, 0))
              end
              if k == JN_LABEL
                js_res(jnf(p, 1))
              else
                js_reslist(jnf(p, 1))
              end
            else
              if k == JN_EMPTY
                ret
              end
            end
          end
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- instructions
fn je op:i64 a:i64 -> i64
  c = static JCB
  k = jm(M_PC)
  if k >= JCB_N - 8
    jms(M_ERR, 2)
    k = 0
  end
  c.u32[k] = op | (a << 8)
  jms(M_PC, k + 1)
  ret k
endfn

fn je0 op:i64
  k = je(op, 0)
endfn

; the jump at k goes to where the next instruction will be
fn je_here k:i64
  c = static JCB
  c.u32[k] = (c.u32[k] & 255) | (jm(M_PC) << 8)
endfn

; a chain of jumps that wait for one target: each holds where the one before it is (plus 1)
fn je_chain k:i64 to:i64
  c = static JCB
  while k != 0
    n = c.u32[k - 1] >> 8
    c.u32[k - 1] = (c.u32[k - 1] & 255) | (to << 8)
    k = n
  end
endfn

; a constant's number
fn jk v:i64 -> i64
  t = static JKB
  n = jm(M_KN)
  i = n
  e = jmax(n - 200, 0)
  while i > e
    i -= 1
    if t.u64[i] == v
      if v != 0
        ret i
      end
    end
  end
  if n >= 65000
    jms(M_ERR, 2)
    ret 0
  end
  t.u64[n] = v
  jms(M_KN, n + 1)
  ret n
endfn

fn jek op:i64 v:i64
  k = je(op, jk(v))
endfn

fn jslot n:i64 -> i64
  k = jm(M_SLOT)
  jms(M_SLOT, k + n)
  if k + n > jm(M_TOP)
    jms(M_TOP, k + n)
  end
  ret k
endfn

fn jm_put v:i64
  if jisint(v) != 0
    i = jival(v)
    if i + 0x800000 u< 0x1000000
      k = je(JB_INT, i & 0xffffff)
      ret
    end
  end
  jek(JB_CONST, v)
endfn

; the places of the names of a scope, and a cell for each one that a function keeps
fn jm_open sc:i64
  if sc == 0
    ret
  end
  v = jnf(sc, 0)
  while v != 0
    f = jnfl(v)
    if (f & JVF_TOP) == 0
      k = f & 15
      oc_ = 0
      if k == JVK_PARAM
        if jnf(v, 2) != 0
          oc_ = 1
        end
      end
      if oc_ != 0
        s = jnf(v, 2) - 1
      else
        s = jslot(1)
        jnfs(v, 2, s + 1)
        if f & JVF_CAP != 0
          oc_ = 0
          if k == JVK_LET
            oc_ = 1
          end
          if oc_ == 0
            if k == JVK_CONST
              oc_ = 1
            end
          end
          if oc_ == 0
            if k == JVK_CLASS
              oc_ = 1
            end
          end
          if oc_ != 0
            k = je(JB_NEWCH, s)
          else
            k = je(JB_NEWCU, s)
          end
        else
          oc_ = 0
          if k == JVK_LET
            oc_ = 1
          end
          if oc_ == 0
            if k == JVK_CONST
              oc_ = 1
            end
          end
          if oc_ != 0
            je0(JB_UNDEF)
            k = je(JB_POPL, s)
          end
        end
      end
    end
    v = jnf(v, 1)
  end
endfn

; read, write (the value stays), or give its first value to (the value goes) variable v; name n for one of the whole page
fn jm_get v:i64 n:i64
  if v == 0
    jek(JB_GETG, jsv(n))
    ret
  end
  f = jnfl(v)
  if f & JVF_TOP != 0
    jek(JB_GETG, jsv(n))
    ret
  end
  if jnf(v, 3) != jm(M_FS)
    k = je(JB_GETU, js_cap(jm(M_FS), v))
    ret
  end
  if f & JVF_CAP != 0
    k = je(JB_GETC, jnf(v, 2) - 1)
    ret
  end
  k = f & 15
  oc_ = 0
  if k == JVK_LET
    if (f & JVF_INIT) == 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if k == JVK_CONST
      if (f & JVF_INIT) == 0
        oc_ = 1
      end
    end
  end
  if oc_ == 0
    if k == JVK_CLASS
      if (f & JVF_INIT) == 0
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    je0(JB_TDZ)
  end
  k = je(JB_GETL, jnf(v, 2) - 1)
endfn

fn jm_set v:i64 n:i64
  if v == 0
    jek(JB_SETG, jsv(n))
    ret
  end
  f = jnfl(v)
  k = f & 15
  if k == JVK_CONST
    jek(JB_KONST, jsv(n))
    ret
  end
  if k == JVK_SELF
    ret
  end
  if f & JVF_TOP != 0
    jek(JB_SETG, jsv(n))
    ret
  end
  if jnf(v, 3) != jm(M_FS)
    k = je(JB_SETU, js_cap(jm(M_FS), v))
    ret
  end
  if f & JVF_CAP != 0
    k = je(JB_SETC, jnf(v, 2) - 1)
  else
    k = je(JB_SETL, jnf(v, 2) - 1)
  end
endfn

fn jm_init v:i64 n:i64
  f = 0
  if v != 0
    f = jnfl(v)
  end
  oc_ = 0
  if v == 0
    oc_ = 1
  end
  if oc_ == 0
    if (f & JVF_TOP) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    k = f & 15
    oc_ = 0
    if k == JVK_LET
      oc_ = 1
    end
    if oc_ == 0
      if k == JVK_CONST
        oc_ = 1
      end
    end
    if oc_ == 0
      if k == JVK_CLASS
        oc_ = 1
      end
    end
    if oc_ != 0
      jek(JB_DEFL, jsv(n))
      ret
    end
    jek(JB_SETG, jsv(n))
    je0(JB_POP)
    ret
  end
  jnfl_or(v, JVF_INIT)
  if jnf(v, 3) != jm(M_FS)
    k = je(JB_SETU, js_cap(jm(M_FS), v))
    je0(JB_POP)
    ret
  end
  if f & JVF_CAP != 0
    k = je(JB_POPC, jnf(v, 2) - 1)
  else
    k = je(JB_POPL, jnf(v, 2) - 1)
  end
endfn

fn jm_byname n:i64 kind:i64 -> i64
  ; the row of a special name of the function at hand, 0 when it is not used
  fs = jm(M_FS)
  v = jnf(fs, 0)
  while v != 0
    if (jnfl(v) & 15) == kind
      ret v
    end
    v = jnf(v, 1)
  end
  ret 0
endfn

; this, new.target and the like from anywhere: found again as js_res left them
fn jm_special name:i64 kind:i64
  fs = jm(M_FS)
  n = jp(name)
  v = jm_byname(n, kind)
  if v != 0
    jm_get(v, n)
    ret
  end
  c = jnf(fs, 2)
  while c != 0
    v = jnf(c, 0)
    if jnf(v, 0) == n
      jm_get(v, n)
      ret
    end
    c = jnf(c, 1)
  end
  je0(JB_UNDEF)
endfn

; name node p is read; w: the with that may have it, from there on
fn jm_idget p:i64 w:i64
  if w == 0
    jm_get(jnf(p, 1), jnf(p, 0))
    ret
  end
  j = jm_wtest(p, w)
  jek(JB_GETP, js_key(jsv(jnf(p, 0))))
  e = je(JB_JMP, 0)
  je_here(j)
  je0(JB_POP)
  jm_idget(p, jnf(w, 2))
  je_here(e)
endfn

; the object of the with w goes on top; the jump is taken when it has no p
fn jm_wtest p:i64 w:i64 -> i64
  jm_get(jnf(w, 1), jnf(w, 0))
  jek(JB_WHAS, jsv(jnf(p, 0)))
  ret je(JB_JF, 0)
endfn

; the value on top goes into name node p and stays
fn jm_idset p:i64 w:i64
  if w == 0
    jm_set(jnf(p, 1), jnf(p, 0))
    ret
  end
  j = jm_wtest(p, w)
  je0(JB_SWAP)
  jek(JB_SETP, js_key(jsv(jnf(p, 0))))
  e = je(JB_JMP, 0)
  je_here(j)
  je0(JB_POP)
  jm_idset(p, jnf(w, 2))
  je_here(e)
endfn

; name node p is called: function and this
fn jm_idcall p:i64 w:i64
  if w == 0
    jm_get(jnf(p, 1), jnf(p, 0))
    je0(JB_UNDEF)
    ret
  end
  j = jm_wtest(p, w)
  jek(JB_GETP2, js_key(jsv(jnf(p, 0))))
  je0(JB_SWAP)
  e = je(JB_JMP, 0)
  je_here(j)
  je0(JB_POP)
  jm_idcall(p, jnf(w, 2))
  je_here(e)
endfn

; the value on top goes into what p names (a name, a member or a pattern) and is gone. init 1: a declaration's first value
fn jm_into p:i64 init:i64
  s = 0
  k = jnk(p)
  if k == JN_PAREN
    p = jnf(p, 0)
    k = jnk(p)
  end
  if k == JN_ID
    if init != 0
      jm_init(jnf(p, 1), jnf(p, 0))
    else
      jm_idset(p, jnf(p, 2))
      je0(JB_POP)
    end
    ret
  end
  if k == JN_MEM
    if jnk(jnf(p, 0)) == JN_SUPER
      je0(JB_POP)
      ret
    end
    jm_x(jnf(p, 0))
    je0(JB_SWAP)
    jek(JB_SETP, js_key(jh(jnf(p, 1) + 1)))
    je0(JB_POP)
    ret
  end
  if k == JN_IDX
    jm_x(jnf(p, 0))
    jm_x(jnf(p, 1))
    je0(JB_ROT3)
    je0(JB_SETE)
    je0(JB_POP)
    ret
  end
  if k == JN_ASSIGN
    ; with a value of its own for when there is none
    j = je(JB_JDEF, 0)
    jm_x(jnf(p, 1))
    je_here(j)
    jm_into(jnf(p, 0), init)
    ret
  end
  if k == JN_ARR
    keep = jm(M_SLOT)
    s = jslot(2)
    k = je(JB_ITER, s)
    q = jnf(p, 0)
    while q != 0
      if jnk(q) == JN_SPREAD
        k = je(JB_ITREST, s)
        jm_into(jnf(q, 0), init)
      else
        k = je(JB_ITSTEP, s)
        if jnk(q) == JN_HOLE
          je0(JB_POP)
        else
          jm_into(q, init)
        end
      end
      q = jnf(q, 4)
    end
    k = je(JB_ITCLOSE, s)
    jms(M_SLOT, keep)
    ret
  end
  if k == JN_OBJ
    q = jnf(p, 0)
    if q == 0
      je0(JB_DUP)
      jek(JB_GETP, jgl(16))
      je0(JB_POP)
    end
    rest = 0
    while q != 0
      if jnfl(q) & JPF_SPREAD != 0
        rest = 1
      end
      q = jnf(q, 4)
    end
    keep = jm(M_SLOT)
    if rest != 0
      ; the keys that were taken, for what is left over
      s = jslot(1)
      je0(JB_ARR)
      k = je(JB_POPL, s)
    end
    q = jnf(p, 0)
    while q != 0
      f = jnfl(q)
      if f & JPF_SPREAD != 0
        je0(JB_DUP)
        k = je(JB_GETL, s)
        je0(JB_RESTO)
        jm_into(jnf(q, 1), init)
      else
        je0(JB_DUP)
        if f & JPF_COMP != 0
          jm_x(jnf(q, 0))
          je0(JB_KEY)
        else
          if rest != 0
            jm_put(jh(jnf(q, 0) + 1))
          end
        end
        if rest != 0
          je0(JB_DUP)
          k = je(JB_GETL, s)
          je0(JB_SWAP)
          je0(JB_PUSH)
          je0(JB_POP)
        end
        oc_ = 0
        if rest != 0
          oc_ = 1
        end
        if oc_ == 0
          if (f & JPF_COMP) != 0
            oc_ = 1
          end
        end
        if oc_ != 0
          je0(JB_GETE)
        else
          jek(JB_GETP, jm_key(jnf(q, 0)))
        end
        jm_into(jnf(q, 1), init)
      end
      q = jnf(q, 4)
    end
    je0(JB_POP)
    jms(M_SLOT, keep)
    ret
  end
  if k == JN_CALL
    jm_x(p)
    je0(JB_POP)
    je0(JB_POP)
    ret
  end
  if k == JN_SEQ
    je0(JB_KONST)
    je0(JB_POP)
    ret
  end
  jms(M_ERR, 5)
endfn

; the key of a property written as a string or a number
fn jm_key q:i64 -> i64
  v = jh(q + 1)
  if jnk(q) == JN_STR
    ret js_key(v)
  end
  if jisint(v) != 0
    if jival(v) >= 0
      if jival(v) < 0xffffffff
        ret v
      end
    end
  end
  ret js_pkey(v)
endfn

; ---------------------------------------------------------------- expressions: each leaves one value
fn jm_x p:i64
  d = jm(M_LABEL) + 1
  jms(M_LABEL, d)
  if d > JM_DEEP
    jms(M_ERR, 3)
  end
  if jm(M_ERR) == 0
    if p != 0
      jm_x2(p)
    end
  end
  jms(M_LABEL, jm(M_LABEL) - 1)
endfn

; arguments on the stack: how many, or -1 when they are in a list because one of them is ...
fn jm_args a:i64 -> i64
  q = a
  n = 0
  while q != 0
    if jnk(q) == JN_SPREAD
      n = -1
      break
    end
    n += 1
    q = jnf(q, 4)
  end
  if n >= 0
    while a != 0
      jm_x(a)
      a = jnf(a, 4)
    end
    ret n
  end
  jm_list(a)
  ret -1
endfn

; a list of values, holes and ... as an array
fn jm_list a:i64
  k = je(JB_ARR, 0)
  while a != 0
    k = jnk(a)
    if k == JN_HOLE
      je0(JB_PUSHH)
    else
      if k == JN_SPREAD
        jm_x(jnf(a, 0))
        je0(JB_SPREAD)
      else
        jm_x(a)
        je0(JB_PUSH)
      end
    end
    a = jnf(a, 4)
  end
endfn

fn jm_fn p:i64 op:i64
  ; made later, when the function around it is done: the constant is filled in then
  t = static JKB
  n = jm(M_KN)
  if n >= 65000
    jms(M_ERR, 2)
    ret
  end
  t.u64[n] = 0
  jms(M_KN, n + 1)
  k = je(op, n)
  q = jn_new(JN_CAP, 0, p, n)
  jnfs(q, 3, jm_caps(p))
  l = jm(M_Q2)
  if l != 0
    jnfs(l, 4, q)
  else
    jms(M_Q1, q)
  end
  jms(M_Q2, q)
endfn

; what function p keeps of the functions around it: from their slots (even) or from what they keep themselves (odd). A piece, or 0
fn jm_caps p:i64 -> i64
  h = static JH
  sc = jnf(p, 5)
  m = jnf(sc, 3)
  if m == 0
    ret 0
  end
  up = jm(M_FS)
  q = jh_new(2 + m, JK_RAW)
  h.u64[q + 1] = m
  k = jnf(sc, 2)
  i = 0
  while k != 0
    v = jnf(k, 0)
    if jnf(v, 3) == up
      h.u64[q + 2 + i] = (jnf(v, 2) - 1) * 2
    else
      h.u64[q + 2 + i] = js_cap(up, v) * 2 + 1
    end
    i += 1
    k = jnf(k, 1)
  end
  ret q
endfn

fn jm_assign p:i64
  op = jnfl(p)
  a = jnf(p, 0)
  b = jnf(p, 1)
  k = jnk(a)
  if op == 1
    if k == JN_ID
      jm_x(b)
      jm_idset(a, jnf(a, 2))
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
      jm_x(b)
      je0(JB_DUP)
      jm_into(a, 0)
      ret
    end
  end
  j = 0
  if k == JN_ID
    jm_idget(a, jnf(a, 2))
    if op < 8
      j = jm_short(op)
      jm_x(b)
      jm_idset(a, jnf(a, 2))
      je_here(j)
      ret
    end
    jm_x(b)
    je0(op)
    jm_idset(a, jnf(a, 2))
    ret
  end
  oc_ = 0
  if k == JN_MEM
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_IDX
      oc_ = 1
    end
  end
  if oc_ != 0
    if jnk(jnf(a, 0)) == JN_SUPER
      jm_superkey(a)
      if op != 1
        jm_superkey(a)
        je0(JB_SGET)
      end
      jm_x(b)
      if op != 1
        je0(op)
      end
      je0(JB_SSET)
      ret
    end
    jm_x(jnf(a, 0))
    if k == JN_IDX
      jm_x(jnf(a, 1))
    end
    if op != 1
      if k == JN_MEM
        je0(JB_DUP)
        jek(JB_GETP, js_key(jh(jnf(a, 1) + 1)))
      else
        je0(JB_KEY)
        je0(JB_DUP2)
        je0(JB_GETE)
      end
      if op < 8
        j = jm_short(op)
      end
    end
    jm_x(b)
    if op >= 8
      je0(op)
    end
    if k == JN_MEM
      jek(JB_SETP, js_key(jh(jnf(a, 1) + 1)))
    else
      je0(JB_SETE)
    end
    if j != 0
      ; it was there already: what is under it goes
      e = je(JB_JMP, 0)
      je_here(j)
      if k == JN_MEM
        je0(JB_SWAP)
        je0(JB_POP)
      else
        je0(JB_RROT3)
        je0(JB_POP)
        je0(JB_POP)
      end
      je_here(e)
    end
    ret
  end
  if k == JN_SEQ
    jm_x(b)
    je0(JB_KONST)
    ret
  end
  jm_x(a)
  jms(M_ERR, 5)
endfn

; what a module exports without a name is called default
fn jm_called n:i64 -> i64
  if n == jp(ja(JA_mod_default))
    ret jp(ja(JA_default))
  end
  ret n
endfn

; && (2) || (3) ?? (4): the jump past the right side
fn jm_short op:i64 -> i64
  if op == 2
    ret je(JB_JFK, 0)
  end
  if op == 3
    ret je(JB_JTK, 0)
  end
  ret je(JB_JNNK, 0)
endfn

; super.name or super[x]: where to look, the key, whose
fn jm_superkey a:i64
  jm_special(ja(JA_home), JVK_HOME)
  if jnk(a) == JN_MEM
    jek(JB_CONST, js_key(jh(jnf(a, 1) + 1)))
  else
    jm_x(jnf(a, 1))
  end
  jm_special(ja(JA_this), JVK_THIS)
endfn

; ++ and --: post 1 leaves the old value
fn jm_step p:i64 post:i64
  a = jnf(p, 0)
  op = JB_INC + jnfl(p)
  k = jnk(a)
  if k == JN_ID
    jm_idget(a, jnf(a, 2))
    if post != 0
      je0(JB_NUM)
      je0(JB_DUP)
    end
    je0(op)
    jm_idset(a, jnf(a, 2))
    if post != 0
      je0(JB_POP)
    end
    ret
  end
  ; what was imported cannot be changed from here
  if k == JN_SEQ
    je0(JB_UNDEF)
    je0(JB_KONST)
    ret
  end
  jm_x(jnf(a, 0))
  if k == JN_MEM
    n = js_key(jh(jnf(a, 1) + 1))
    je0(JB_DUP)
    jek(JB_GETP, n)
    if post != 0
      je0(JB_NUM)
      je0(JB_DUP)
      je0(JB_RROT3)
    end
    je0(op)
    jek(JB_SETP, n)
    if post != 0
      je0(JB_POP)
    end
    ret
  end
  jm_x(jnf(a, 1))
  je0(JB_KEY)
  je0(JB_DUP2)
  je0(JB_GETE)
  if post != 0
    je0(JB_NUM)
    je0(JB_DUP)
    je0(JB_RROT4)
  end
  je0(op)
  je0(JB_SETE)
  if post != 0
    je0(JB_POP)
  end
endfn

; what is called and whose it is: two values, function and this
fn jm_callee a:i64
  if jnk(a) == JN_PAREN
    a = jnf(a, 0)
  end
  k = jnk(a)
  f = jnfl(a)
  if k == JN_CHAIN
    ; (a?.b)(): the chain ends inside
    keep = jm(M_EVAL)
    jms(M_EVAL, 0)
    jm_callee(jnf(a, 0))
    j = jm(M_EVAL)
    jms(M_EVAL, keep)
    if j != 0
      e = je(JB_JMP, 0)
      je_chain(j, jm(M_PC))
      je0(JB_UNDEF)
      je_here(e)
    end
    ret
  end
  oc_ = 0
  if k == JN_MEM
    oc_ = 1
  end
  if oc_ == 0
    if k == JN_IDX
      oc_ = 1
    end
  end
  if oc_ != 0
    if jnk(jnf(a, 0)) == JN_SUPER
      jm_superkey(a)
      je0(JB_SGET)
      jm_special(ja(JA_this), JVK_THIS)
      ret
    end
    jm_x(jnf(a, 0))
    if f & 1 != 0
      jm_opt()
    end
    if k == JN_MEM
      jek(JB_GETP2, js_key(jh(jnf(a, 1) + 1)))
    else
      jm_x(jnf(a, 1))
      je0(JB_GETE2)
    end
    je0(JB_SWAP)
    ret
  end
  if k == JN_ID
    jm_idcall(a, jnf(a, 2))
    ret
  end
  jm_x(a)
  je0(JB_UNDEF)
endfn

; ?. : nothing there ends the whole chain
fn jm_opt
  k = je(JB_JNUL, jm(M_EVAL))
  jms(M_EVAL, k + 1)
endfn

fn jm_x2 p:i64
  k = jnk(p)
  a = jnf(p, 0)
  b = jnf(p, 1)
  f = jnfl(p)
  if k < JN_COND
    if k < JN_FUNC
      if k < JN_TAG
        if k < JN_STR
          if k == JN_NUM
            jm_put(jh(p + 1))
          else
            jms(M_ERR, 1)
          end
        else
          if k == JN_STR
            jm_put(jh(p + 1))
          else
            if k == JN_TPL
              jm_x(a)
              a = jnf(a, 4)
              while a != 0
                jm_x(a)
                je0(JB_TOSTR)
                je0(JB_ADD)
                a = jnf(a, 4)
                if a != 0
                  if js_len(jh(a + 1)) != 0
                    jm_x(a)
                    je0(JB_ADD)
                  end
                  a = jnf(a, 4)
                end
              end
            else
              jms(M_ERR, 1)
            end
          end
        end
      else
        if k < JN_ARR
          if k == JN_TAG
            jm_callee(a)
            jm_tpl(b)
            n = 1
            b = jnf(b, 4)
            while b != 0
              jm_x(b)
              n += 1
              b = jnf(b, 4)
              b = jnf(b, 4)
            end
            j = je(JB_CALL, n)
          else
            if k == JN_ID
              oc_ = 0
              if a == jp(ja(JA_undefined))
                if b == 0
                  oc_ = 1
                end
              end
              if oc_ != 0
                je0(JB_UNDEF)
              else
                jm_idget(p, jnf(p, 2))
              end
            else
              jms(M_ERR, 1)
            end
          end
        else
          if k == JN_ARR
            jm_list(a)
          else
            if k == JN_OBJ
              jm_object(p)
            else
              jms(M_ERR, 1)
            end
          end
        end
      end
    else
      if k < JN_POST
        if k < JN_CLASS
          if k == JN_FUNC
            jm_fn(p, JB_FUNC)
          else
            jms(M_ERR, 1)
          end
        else
          if k == JN_CLASS
            jm_class(p)
          else
            if k == JN_UN
              if f == JB_TYPEOF
                if jnk(a) == JN_ID
                  g = jnf(a, 1)
                  if g != 0
                    g = 1 - ((jnfl(g) >> 5) & 1)
                  end
                  if g == 0
                    w = jnf(a, 2)
                    e = 0
                    if w != 0
                      ; (one with is looked at, the innermost)
                      j = jm_wtest(a, w)
                      jek(JB_GETP, js_key(jsv(jnf(a, 0))))
                      je0(JB_TYPEOF)
                      e = je(JB_JMP, 0)
                      je_here(j)
                      je0(JB_POP)
                    end
                    jek(JB_TYPG, jsv(jnf(a, 0)))
                    if w != 0
                      je_here(e)
                    end
                    ret
                  end
                end
              end
              if f == JB_DELP
                if jnk(a) == JN_PAREN
                  a = jnf(a, 0)
                end
                k = jnk(a)
                if k == JN_CHAIN
                  a = jnf(a, 0)
                  keep = jm(M_EVAL)
                  jms(M_EVAL, 0)
                  jm_x(jnf(a, 0))
                  if jnfl(a) & 1 != 0
                    jm_opt()
                  end
                  jm_delete(a)
                  e = jm(M_EVAL)
                  je_chain(e, jm(M_PC))
                  jms(M_EVAL, keep)
                  ret
                end
                oc_ = 0
                if k == JN_MEM
                  oc_ = 1
                end
                if oc_ == 0
                  if k == JN_IDX
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  jm_x(jnf(a, 0))
                  jm_delete(a)
                  ret
                end
                jm_x(a)
                je0(JB_POP)
                je0(JB_TRUE)
                ret
              end
              jm_x(a)
              je0(f)
            else
              jms(M_ERR, 1)
            end
          end
        end
      else
        if k < JN_LOGIC
          if k == JN_POST
            jm_step(p, 1)
          else
            if k == JN_BIN
              top = p
              loop
                oc_ = 0
                if jnk(jnf(p, 0)) == JN_BIN
                  oc_ = 1
                end
                if oc_ == 0
                  if jnk(jnf(p, 0)) == JN_LOGIC
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if jnk(jnf(p, 0)) == JN_SEQ
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  break
                end
                q = jnf(p, 0)
                jnfs(q, 5, p)
                p = q
              end
              jm_x(jnf(p, 0))
              loop
                k = jnk(p)
                if k == JN_BIN
                  jm_x(jnf(p, 1))
                  je0(jnfl(p))
                else
                  if k == JN_SEQ
                    je0(JB_POP)
                    jm_x(jnf(p, 1))
                  else
                    j = jm_short(jnfl(p))
                    jm_x(jnf(p, 1))
                    je_here(j)
                  end
                end
                if p == top
                  break
                end
                p = jnf(p, 5)
              end
            else
              jms(M_ERR, 1)
            end
          end
        else
          if k == JN_LOGIC
            top = p
            loop
              oc_ = 0
              if jnk(jnf(p, 0)) == JN_BIN
                oc_ = 1
              end
              if oc_ == 0
                if jnk(jnf(p, 0)) == JN_LOGIC
                  oc_ = 1
                end
              end
              if oc_ == 0
                if jnk(jnf(p, 0)) == JN_SEQ
                  oc_ = 1
                end
              end
              if oc_ == 0
                break
              end
              q = jnf(p, 0)
              jnfs(q, 5, p)
              p = q
            end
            jm_x(jnf(p, 0))
            loop
              k = jnk(p)
              if k == JN_BIN
                jm_x(jnf(p, 1))
                je0(jnfl(p))
              else
                if k == JN_SEQ
                  je0(JB_POP)
                  jm_x(jnf(p, 1))
                else
                  j = jm_short(jnfl(p))
                  jm_x(jnf(p, 1))
                  je_here(j)
                end
              end
              if p == top
                break
              end
              p = jnf(p, 5)
            end
          else
            if k == JN_ASSIGN
              jm_assign(p)
            else
              jms(M_ERR, 1)
            end
          end
        end
      end
    end
  else
    if k < JN_YIELD
      if k < JN_MEM
        if k < JN_CALL
          if k == JN_COND
            chain = 0
            loop
              jm_x(jnf(p, 0))
              j = je(JB_JF, 0)
              jm_x(jnf(p, 1))
              e = je(JB_JMP, chain)
              chain = e + 1
              je_here(j)
              p = jnf(p, 2)
              if jnk(p) != JN_COND
                break
              end
            end
            jm_x(p)
            je_chain(chain, jm(M_PC))
          else
            jms(M_ERR, 1)
          end
        else
          if k == JN_CALL
            if jnk(a) == JN_SUPER
              jm_special(ja(JA_home), JVK_HOME)
              jm_special(ja(JA_new_target), JVK_NEWT)
              n = jm_args(b)
              if n < 0
                je0(JB_SUPERA)
              else
                j = je(JB_SUPER, n)
              end
              ; the object is there now, with its fields
              je0(JB_DUP)
              jm_thisset()
              jm_special(ja(JA_home), JVK_HOME)
              jm_special(ja(JA_this), JVK_THIS)
              je0(JB_INITF)
              ret
            end
            jm_callee(a)
            if f & 1 != 0
              ; f?.(): look at the function, under its this
              je0(JB_SWAP)
              jm_opt2()
              je0(JB_SWAP)
            end
            n = jm_args(b)
            if n < 0
              je0(JB_CALLA)
            else
              j = je(JB_CALL, n)
            end
          else
            if k == JN_NEW
              jm_x(a)
              je0(JB_UNDEF)
              n = jm_args(b)
              if n < 0
                je0(JB_NEWA)
              else
                j = je(JB_NEW, n)
              end
            else
              jms(M_ERR, 1)
            end
          end
        end
      else
        if k < JN_CHAIN
          if k == JN_MEM
            if jnk(a) == JN_SUPER
              jm_superkey(p)
              je0(JB_SGET)
              ret
            end
            jm_x(a)
            if f & 1 != 0
              jm_opt()
            end
            if k == JN_MEM
              jek(JB_GETP, js_key(jh(b + 1)))
            else
              jm_x(b)
              je0(JB_GETE)
            end
          else
            if k == JN_IDX
              if jnk(a) == JN_SUPER
                jm_superkey(p)
                je0(JB_SGET)
                ret
              end
              jm_x(a)
              if f & 1 != 0
                jm_opt()
              end
              if k == JN_MEM
                jek(JB_GETP, js_key(jh(b + 1)))
              else
                jm_x(b)
                je0(JB_GETE)
              end
            else
              jms(M_ERR, 1)
            end
          end
        else
          if k == JN_CHAIN
            keep = jm(M_EVAL)
            jms(M_EVAL, 0)
            jm_x(a)
            j = jm(M_EVAL)
            je_chain(j, jm(M_PC))
            jms(M_EVAL, keep)
          else
            if k == JN_SEQ
              top = p
              loop
                oc_ = 0
                if jnk(jnf(p, 0)) == JN_BIN
                  oc_ = 1
                end
                if oc_ == 0
                  if jnk(jnf(p, 0)) == JN_LOGIC
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  if jnk(jnf(p, 0)) == JN_SEQ
                    oc_ = 1
                  end
                end
                if oc_ == 0
                  break
                end
                q = jnf(p, 0)
                jnfs(q, 5, p)
                p = q
              end
              jm_x(jnf(p, 0))
              loop
                k = jnk(p)
                if k == JN_BIN
                  jm_x(jnf(p, 1))
                  je0(jnfl(p))
                else
                  if k == JN_SEQ
                    je0(JB_POP)
                    jm_x(jnf(p, 1))
                  else
                    j = jm_short(jnfl(p))
                    jm_x(jnf(p, 1))
                    je_here(j)
                  end
                end
                if p == top
                  break
                end
                p = jnf(p, 5)
              end
            else
              jms(M_ERR, 1)
            end
          end
        end
      end
    else
      if k < JN_ODD
        if k < JN_RE
          if k == JN_YIELD
            if a != 0
              jm_x(a)
            else
              je0(JB_UNDEF)
            end
            if f != 0
              keep = jm(M_SLOT)
              s = jslot(3)
              if jm(M_FF) & JF_ASYNC != 0
                j = je(JB_AITER, s)
              else
                j = je(JB_ITER, s + 0x400000)
              end
              je0(JB_UNDEF)
              j = je(JB_YSTAR, s)
              jms(M_SLOT, keep)
            else
              if jm(M_FF) & JF_ASYNC != 0
                je0(JB_AWAIT)
              end
              je0(JB_YIELD)
            end
          else
            if k == JN_AWAIT
              jm_x(a)
              je0(JB_AWAIT)
            else
              jms(M_ERR, 1)
            end
          end
        else
          if k == JN_RE
            jek(JB_CONST, jsv(a))
            jek(JB_REGEX, jsv(b))
          else
            if k == JN_SUPER
              jm_special(ja(JA_this), JVK_THIS)
            else
              jms(M_ERR, 1)
            end
          end
        end
      else
        if k < JN_PRE
          if k == JN_ODD
            v = jh(p + 1)
            if v == JV_NULL
              je0(JB_NULL)
            else
              if v == JV_TRUE
                je0(JB_TRUE)
              else
                if v == JV_FALSE
                  je0(JB_FALSE)
                else
                  je0(JB_UNDEF)
                end
              end
            end
          else
            if k == JN_IMPORT
              if a != 0
                jm_x(a)
              else
                je0(JB_UNDEF)
              end
              je0(JB_IMPORT)
            else
              jms(M_ERR, 1)
            end
          end
        else
          if k == JN_PRE
            jm_step(p, 0)
          else
            if k == JN_PAREN
              jm_x(a)
            else
              jms(M_ERR, 1)
            end
          end
        end
      end
    end
  end
endfn

fn jm_opt2
  ; as jm_opt with `this` below: both go
  k = je(JB_JNNK, 0)
  je0(JB_POP)
  j = je(JB_UNDEF, 0)
  j = je(JB_JMP, jm(M_EVAL))
  jms(M_EVAL, j + 1)
  je_here(k)
endfn

fn jm_delete a:i64
  if jnk(a) == JN_MEM
    jek(JB_DELP, js_key(jh(jnf(a, 1) + 1)))
  else
    jm_x(jnf(a, 1))
    je0(JB_DELE)
  end
endfn

fn jm_thisset
  fs = jm(M_FS)
  n = jp(ja(JA_this))
  v = jm_byname(n, JVK_THIS)
  if v != 0
    jm_init(v, n)
    ret
  end
  c = jnf(fs, 2)
  while c != 0
    v = jnf(c, 0)
    if jnf(v, 0) == n
      jm_init(v, n)
      ret
    end
    c = jnf(c, 1)
  end
  je0(JB_POP)
endfn

; the texts of a tagged template as one frozen list, the same each time
fn jm_tpl b:i64
  s = static JSB
  n = 0
  q = b
  while q != 0
    n += 1
    q = jnf(q, 4)
    if q != 0
      q = jnf(q, 4)
    end
  end
  p = jv_vals(n * 2, JV_UNDEF)
  i = 0
  while b != 0
    jhs(p + 1 + i, jh(b + 1))
    v = jr_string(jnpos(b), 96, 1)
    jhs(p + 1 + n + i, v)
    i += 1
    b = jnf(b, 4)
    if b != 0
      b = jnf(b, 4)
    end
  end
  jek(JB_TPLO, jref(p))
endfn

fn jm_object p:i64
  je0(JB_OBJ)
  q = jnf(p, 0)
  while q != 0
    f = jnfl(q)
    a = jnf(q, 0)
    b = jnf(q, 1)
    if f & JPF_SPREAD != 0
      jm_x(b)
      je0(JB_COPYO)
    else
      isfn = 0
      if (f & (JPF_GET | JPF_SET | JPF_METHOD)) != 0
        isfn = 1
      end
      if f & JPF_COMP != 0
        jm_x(a)
        je0(JB_KEY)
        jm_x(b)
        if f & (JPF_GET | JPF_SET) != 0
          k = je(JB_INITA, (f & 3) | 4)
        else
          if isfn != 0
            k = je(JB_INITE, 2)
          else
            je0(JB_INITE)
          end
        end
      else
        if f & (JPF_GET | JPF_SET) != 0
          jek(JB_CONST, jm_key(a))
          jm_x(b)
          k = je(JB_INITA, (f & 3) | 4)
        else
          if isfn != 0
            jek(JB_CONST, jm_key(a))
            jm_x(b)
            k = je(JB_INITE, 2)
          else
            jm_x(b)
            jek(JB_INITP, jm_key(a))
          end
        end
      end
    end
    q = jnf(q, 4)
  end
endfn

; a class: function and prototype stay on the stack while its members are added
fn jm_class p:i64
  sc = jnf(p, 5)
  keep = jm(M_SLOT)
  b = jnf(p, 1)
  if b != 0
    jm_x(b)
  end
  jm_open(sc)
  name = 0
  if jnf(p, 0) != 0
    name = jnf(jnf(p, 0), 0)
  end
  ctor = jnf(p, 3)
  have = 0
  q = jnf(p, 2)
  while q != 0
    if jnfl(q) & JPF_BLOCK != 0
      if (jnfl(q) & JPF_STATIC) == 0
        have = jnf(q, 1)
      end
    end
    q = jnf(q, 4)
  end
  if have == 0
    name2 = ctor
    if name == 0
      name = name2
    end
  end
  if have != 0
    jm_fn(have, JB_FUNC)
  else
    je0(JB_NULL)
  end
  name = jm_called(name)
  if name == 0
    name = jp(jgl(16))
  end
  if b != 0
    jek(JB_CLASSX, jsv(name))
  else
    jek(JB_CLASS, jsv(name))
  end
  ; now: function, prototype
  fields = 0
  q = jnf(p, 2)
  while q != 0
    f = jnfl(q)
    if (f & JPF_BLOCK) == 0
      if f & JPF_FIELD != 0
        fields = 1
        if f & JPF_COMP != 0
          ; its key is worked out once, now
          s = jslot(1)
          jm_x(jnf(q, 0))
          je0(JB_KEY)
          k = je(JB_POPL, s)
          jnfs(q, 2, s + 1)
        end
      else
        if f & JPF_STATIC != 0
          je0(JB_SWAP)
        end
        if f & JPF_COMP != 0
          jm_x(jnf(q, 0))
          je0(JB_KEY)
        else
          jek(JB_CONST, jm_key(jnf(q, 0)))
        end
        jm_x(jnf(q, 1))
        if f & 3 != 0
          k = je(JB_INITA, f & 3)
        else
          k = je(JB_INITE, 3)
        end
        if f & JPF_STATIC != 0
          je0(JB_SWAP)
        end
      end
    end
    q = jnf(q, 4)
  end
  if jnf(p, 0) != 0
    v = jnf(jnf(p, 0), 1)
    if v != 0
      je0(JB_SWAP)
      je0(JB_DUP)
      jm_init(v, name)
      je0(JB_SWAP)
    end
  end
  if fields != 0
    ; the fields of each object: a list of key and function in turn, kept with the class
    je0(JB_ARR)
    q = jnf(p, 2)
    while q != 0
      f = jnfl(q)
      if (f & JPF_FIELD) != 0
        if (f & JPF_STATIC) == 0
          jm_field(q)
        end
      end
      q = jnf(q, 4)
    end
    je0(JB_FIELDS)
  end
  ; what belongs to the class itself, in order
  q = jnf(p, 2)
  je0(JB_POP)
  while q != 0
    f = jnfl(q)
    if f & JPF_STATIC != 0
      if f & JPF_BLOCK != 0
        je0(JB_DUP)
        jm_fn(jnf(q, 1), JB_FUNC)
        k = je(JB_INITA, 8)
      else
        if f & JPF_FIELD != 0
          je0(JB_ARR)
          jm_field(q)
          k = je(JB_INITA, 9)
        end
      end
    end
    q = jnf(q, 4)
  end
  jms(M_SLOT, keep)
endfn

fn jm_field q:i64
  if jnfl(q) & JPF_COMP != 0
    k = je(JB_GETL, jnf(q, 2) - 1)
  else
    jek(JB_CONST, jm_key(jnf(q, 0)))
  end
  je0(JB_PUSH)
  if jnf(q, 1) != 0
    jm_x(jnf(q, 1))
  else
    je0(JB_UNDEF)
  end
  je0(JB_PUSH)
endfn

; ---------------------------------------------------------------- statements
fn jx_ k:i64 w:i64 -> i64
  t = static JCT
  ret t.u64[k * 8 + w]
endfn

fn jx_set k:i64 w:i64 v:i64
  t = static JCT
  t.u64[k * 8 + w] = v
endfn

fn jx_push kind:i64 a:i64 b:i64 -> i64
  k = jm(M_CT)
  if k >= 500
    jms(M_ERR, 3)
    ret k
  end
  t = static JCT
  t.u64[k * 8] = kind
  t.u64[k * 8 + 1] = 0
  t.u64[k * 8 + 2] = 0
  t.u64[k * 8 + 3] = 0
  t.u64[k * 8 + 4] = a
  t.u64[k * 8 + 5] = b
  jms(M_CT, k + 1)
  ret k
endfn

; the labels right before a loop are the loop's too
fn jx_label name:i64 -> i64
  k = jm(M_CT)
  while k > 0
    k -= 1
    if jx_(k, 0) == JX_LABEL
      if jx_(k, 1) == name
        ret k
      end
    end
  end
  ret -1
endfn

; what has to be done on the way out from entry k - 1 down to entry to (which stays)
fn jm_leave to:i64
  i = 0
  k = jm(M_CT)
  keep = k
  while k > to
    k -= 1
    kind = jx_(k, 0)
    if kind == JX_TRY
      je0(JB_ENDTRY)
    end
    if kind == JX_ITER
      j = je(JB_ITCLOSE, jx_(k, 4))
    end
    if kind == JX_FIN
      je0(JB_ENDTRY)
      ; the part itself is made as if it stood outside: what is open from here on is not seen meanwhile
      for i k keep
        jx_set(i, 0, jx_(i, 0) + 1000)
      end
      slot_ = jm(M_SLOT)
      jms(M_SLOT, jm(M_TOP))
      jm_s(jx_(k, 5))
      jms(M_SLOT, slot_)
      for i k keep
        jx_set(i, 0, jx_(i, 0) - 1000)
      end
    end
  end
endfn

fn jm_break name:i64 cont_:i64
  k = jm(M_CT)
  e = -1
  if name != 0
    e = jx_label(name)
    if e < 0
      jms(M_ERR, 7)
      ret
    end
    if cont_ != 0
      ; the loop the label stands before
      while e < k
        if jx_(e, 0) == JX_LOOP
          break
        end
        e += 1
      end
      if e == k
        jms(M_ERR, 7)
        ret
      end
    end
  else
    while k > 0
      k -= 1
      kind = jx_(k, 0)
      oc_ = 0
      if kind == JX_LOOP
        oc_ = 1
      end
      if oc_ == 0
        if kind == JX_SWITCH
          if cont_ == 0
            oc_ = 1
          end
        end
      end
      if oc_ != 0
        e = k
        break
      end
    end
    if e < 0
      jms(M_ERR, 7)
      ret
    end
  end
  e1 = e + 1
  if cont_ != 0
    if e1 < jm(M_CT)
      ; the next round of a loop over a list goes on with the list
      if jx_(e1, 0) == JX_ITER
        e1 += 1
      end
    end
  end
  jm_leave(e1)
  if cont_ != 0
    j = je(JB_JMP, jx_(e, 3))
    jx_set(e, 3, j + 1)
  else
    j = je(JB_JMP, jx_(e, 2))
    jx_set(e, 2, j + 1)
  end
endfn

fn jx_pop k:i64
  je_chain(jx_(k, 2), jm(M_PC))
  jms(M_CT, k)
endfn

; functions declared among these statements are there from the start
fn jm_hoist a:i64
  while a != 0
    if jnk(a) == JN_FUNC
      if (jnfl(a) & JF_DECL) != 0
        jm_fn(a, JB_FUNC)
        n = jnf(a, 0)
        jm_bindfn(n)
      end
    end
    q = a
    while jnk(q) == JN_LABEL
      q = jnf(q, 1)
    end
    a = jnf(a, 4)
  end
endfn

fn jm_bindfn n:i64
  fs = jm(M_FS)
  v = jnf(fs, 0)
  while v != 0
    if jnf(v, 0) == n
      jm_init(v, n)
      ret
    end
    v = jnf(v, 1)
  end
  jm_init(0, n)
endfn

fn jm_list_s a:i64
  jm_hoist(a)
  while a != 0
    oc_ = 0
    if jnk(a) != JN_FUNC
      oc_ = 1
    end
    if oc_ == 0
      if (jnfl(a) & JF_DECL) == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      jm_s(a)
    end
    a = jnf(a, 4)
  end
endfn

fn jm_s p:i64
  if p == 0
    ret
  end
  d = jm(M_LABEL) + 1
  jms(M_LABEL, d)
  if d > JM_DEEP
    jms(M_ERR, 3)
  end
  if jm(M_ERR) == 0
    jm_s2(p)
  end
  jms(M_LABEL, jm(M_LABEL) - 1)
endfn

; each round of a loop has its own copy of the names its head made, where a function keeps them
fn jm_copies sc:i64
  v = jnf(sc, 0)
  while v != 0
    f = jnfl(v)
    if (f & JVF_CAP) != 0
      if (f & JVF_TOP) == 0
        k = je(JB_COPYC, jnf(v, 2) - 1)
      end
    end
    v = jnf(v, 1)
  end
endfn

fn jm_s2 p:i64
  c1 = 0
  j1 = 0
  k = jnk(p)
  a = jnf(p, 0)
  b = jnf(p, 1)
  f = jnfl(p)
  keep = jm(M_SLOT)
  if k < JN_DO
    if k < JN_EXPR
      if k < JN_BLOCK
        if k == JN_FUNC
          ; as the body of an if: made where it stands
          jm_fn(p, JB_FUNC)
          jm_bindfn(jnf(p, 0))
        else
          if k == JN_CLASS
            jm_x(p)
            fs = jnf(p, 0)
            n = 0
            if fs != 0
              n = jnf(fs, 0)
            end
            jm_bindclass(p, n)
          else
            jms(M_ERR, 1)
          end
        end
      else
        if k == JN_BLOCK
          jm_open(jnf(p, 5))
          jm_list_s(a)
          jms(M_SLOT, keep)
        else
          if k == JN_VAR
            while a != 0
              b = jnf(a, 1)
              if b != 0
                jm_x(b)
                jm_into(jnf(a, 0), 1)
              else
                if f != JVK_VAR
                  je0(JB_UNDEF)
                  jm_into(jnf(a, 0), 1)
                end
              end
              a = jnf(a, 4)
            end
          else
            jms(M_ERR, 1)
          end
        end
      end
    else
      if k < JN_FOR
        if k == JN_EXPR
          jm_x(a)
          je0(JB_POP)
        else
          if k == JN_IF
            chain = 0
            loop
              jm_x(jnf(p, 0))
              j = je(JB_JF, 0)
              jm_s(jnf(p, 1))
              q = jnf(p, 2)
              if q == 0
                je_here(j)
                break
              end
              e = je(JB_JMP, chain)
              chain = e + 1
              je_here(j)
              if jnk(q) != JN_IF
                jm_s(q)
                break
              end
              p = q
            end
            je_chain(chain, jm(M_PC))
          else
            jms(M_ERR, 1)
          end
        end
      else
        if k < JN_FORIN
          if k == JN_FOR
            sc = jnf(p, 5)
            jm_open(sc)
            if a != 0
              if jnk(a) == JN_VAR
                jm_s(a)
              else
                jm_x(a)
                je0(JB_POP)
              end
            end
            jm_copies(sc)
            c = jx_push(JX_LOOP, 0, 0)
            top = jm(M_PC)
            j = 0
            if b != 0
              jm_x(b)
              j = je(JB_JF, 0)
            end
            jm_s(jnf(p, 3))
            je_chain(jx_(c, 3), jm(M_PC))
            jm_copies(sc)
            q = jnf(p, 2)
            if q != 0
              jm_x(q)
              je0(JB_POP)
            end
            e = je(JB_JMP, top)
            if b != 0
              je_here(j)
            end
            jx_pop(c)
            jms(M_SLOT, keep)
          else
            jms(M_ERR, 1)
          end
        else
          if k == JN_FORIN
            jm_forin(p)
          else
            if k == JN_WHILE
              c = jx_push(JX_LOOP, 0, 0)
              top = jm(M_PC)
              jm_x(a)
              j = je(JB_JF, 0)
              jm_s(b)
              je_chain(jx_(c, 3), top)
              e = je(JB_JMP, top)
              je_here(j)
              jx_pop(c)
            else
              jms(M_ERR, 1)
            end
          end
        end
      end
    end
  else
    if k < JN_THROW
      if k < JN_BRK
        if k == JN_DO
          c = jx_push(JX_LOOP, 0, 0)
          top = jm(M_PC)
          jm_s(a)
          je_chain(jx_(c, 3), jm(M_PC))
          jm_x(b)
          j = je(JB_JT, top)
          jx_pop(c)
        else
          if k == JN_RET
            if a != 0
              jm_x(a)
            else
              je0(JB_UNDEF)
            end
            if (jm(M_FF) & (JF_ASYNC | JF_GEN)) == (JF_ASYNC | JF_GEN)
              je0(JB_AWAIT)
            end
            n = 0
            q = jm(M_CT)
            while q > 0
              q -= 1
              k = jx_(q, 0)
              oc_ = 0
              if k == JX_FIN
                oc_ = 1
              end
              if oc_ == 0
                if k == JX_TRY
                  oc_ = 1
                end
              end
              if oc_ == 0
                if k == JX_ITER
                  oc_ = 1
                end
              end
              if oc_ == 0
                if k == JX_AITER
                  oc_ = 1
                end
              end
              if oc_ != 0
                n = 1
              end
            end
            if n != 0
              s = jslot(1)
              j = je(JB_POPL, s)
              jm_leave(0)
              j = je(JB_GETL, s)
              jms(M_SLOT, keep)
            end
            jm_ret()
          else
            jms(M_ERR, 1)
          end
        end
      else
        if k == JN_BRK
          jm_break(a, 0)
        else
          if k == JN_CONT
            jm_break(a, 1)
          else
            jms(M_ERR, 1)
          end
        end
      end
    else
      if k < JN_SWITCH
        if k == JN_THROW
          jm_x(a)
          je0(JB_THROW)
        else
          if k == JN_TRY
            fin = jnf(p, 3)
            if fin != 0
              j1 = je(JB_TRYF, 0)
              c1 = jx_push(JX_FIN, 0, fin)
            end
            if jnf(p, 2) != 0
              j2 = je(JB_TRY, 0)
              c = jx_push(JX_TRY, 0, 0)
              jm_s(a)
              jms(M_CT, c)
              je0(JB_ENDTRY)
              e = je(JB_JMP, 0)
              je_here(j2)
              jm_open(jnf(p, 5))
              if b != 0
                jm_into(b, 1)
              else
                je0(JB_POP)
              end
              jm_s(jnf(p, 2))
              jms(M_SLOT, keep)
              je_here(e)
            else
              jm_s(a)
            end
            if fin != 0
              jms(M_CT, c1)
              je0(JB_ENDTRY)
              jm_s(fin)
              e = je(JB_JMP, 0)
              je_here(j1)
              s = jslot(1)
              j = je(JB_POPL, s)
              jm_s(fin)
              j = je(JB_GETL, s)
              j = je(JB_THROW, 1)
              jms(M_SLOT, keep)
              je_here(e)
            end
          else
            jms(M_ERR, 1)
          end
        end
      else
        if k < JN_LABEL
          if k == JN_SWITCH
            jm_x(a)
            s = jslot(1)
            j = je(JB_POPL, s)
            jm_open(jnf(p, 5))
            c = jx_push(JX_SWITCH, 0, 0)
            q = b
            while q != 0
              k = jnf(jnf(q, 1), 0)
              jm_hoist(k)
              q = jnf(q, 4)
            end
            q = b
            while q != 0
              if jnf(q, 0) != 0
                j = je(JB_GETL, s)
                jm_x(jnf(q, 0))
                je0(JB_SEQ)
                j = je(JB_JT, 0)
                jnfs(q, 2, j)
              end
              q = jnf(q, 4)
            end
            d = je(JB_JMP, 0)
            other = 0
            q = b
            while q != 0
              if jnf(q, 0) != 0
                je_here(jnf(q, 2))
              else
                other = 1
                je_here(d)
              end
              k = jnf(jnf(q, 1), 0)
              while k != 0
                oc_ = 0
                if jnk(k) != JN_FUNC
                  oc_ = 1
                end
                if oc_ == 0
                  if (jnfl(k) & JF_DECL) == 0
                    oc_ = 1
                  end
                end
                if oc_ != 0
                  jm_s(k)
                end
                k = jnf(k, 4)
              end
              q = jnf(q, 4)
            end
            if other == 0
              je_here(d)
            end
            jx_pop(c)
            jms(M_SLOT, keep)
          else
            jms(M_ERR, 1)
          end
        else
          if k == JN_LABEL
            c = jx_push(JX_LABEL, 0, 0)
            jx_set(c, 1, a)
            jm_s(b)
            jx_pop(c)
          else
            if k == JN_EMPTY
              ret
            else
              jms(M_ERR, 1)
            end
          end
        end
      end
    end
  end
endfn

fn jm_bindclass p:i64 n:i64
  ; the class's name outside: the row js_read made in the scope around it, found by walking out from its own scope
  sc = jnf(jnf(p, 5), 5)
  while sc != 0
    v = jnf(sc, 0)
    while v != 0
      if jnf(v, 0) == n
        jm_init(v, n)
        ret
      end
      v = jnf(v, 1)
    end
    sc = jnf(sc, 5)
  end
  jm_init(0, n)
endfn

fn jm_ret
  ff = jm(M_FF)
  oc_ = 0
  if (ff & JF_CTOR) != 0
    if (ff & JF_DERIVED) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    jm_special(ja(JA_this), JVK_THIS)
    je0(JB_RETD)
  else
    je0(JB_RET)
  end
endfn

fn jm_forin p:i64
  j = 0
  j2 = 0
  keep = jm(M_SLOT)
  a = jnf(p, 0)
  b = jnf(p, 1)
  f = jnfl(p)
  sc = jnf(p, 5)
  jm_x(b)
  s = jslot(3)
  kind = JX_ITER
  op = JB_ITNEXT
  if f == 0
    k = je(JB_FORIN, s)
    op = JB_INNEXT
    kind = JX_SWITCH + 100
  else
    if f & 2 != 0
      k = je(JB_AITER, s)
      kind = JX_AITER
    else
      k = je(JB_ITER, s)
    end
  end
  ; two entries: a break ends the loop from outside of what closes the list
  c = jx_push(JX_LOOP, 0, 0)
  top = jm(M_PC)
  if f & 2 != 0
    k = je(JB_AWNEXT, s)
    je0(JB_AWAIT)
    k = je(JB_AWNEXT, s | 0x400000)
    j = je(JB_JF, 0)
    j2 = 0
  else
    j = je(op, s)
    j2 = je(JB_JMP, 0)
  end
  jm_open(sc)
  if jnk(a) == JN_VAR
    jm_into(jnf(jnf(a, 0), 0), 1)
  else
    jm_into(a, 0)
  end
  d = 0
  if kind == JX_ITER
    d = jx_push(JX_ITER, s, 0)
  end
  jm_s(jnf(p, 2))
  if d != 0
    ; a break inside has closed the list; a continue has not
    jms(M_CT, d)
  end
  je_chain(jx_(c, 3), top)
  e = je(JB_JMP, top)
  if f & 2 != 0
    je_here(j)
  else
    je_here(j2)
  end
  jx_pop(c)
  jms(M_SLOT, keep)
endfn

; ---------------------------------------------------------------- functions
; instructions and constants of function p as a piece; the functions inside it wait in the list M_Q1
fn jm_func p:i64 top:i64 -> i64
  i = 0
  h = static JH
  sc = jnf(p, 5)
  ff = jnfl(p)
  jms(M_PC, 0)
  jms(M_KN, 0)
  jms(M_FS, sc)
  jms(M_FF, ff)
  jms(M_CT, 0)
  jms(M_EVAL, 0)
  jms(M_LABEL, 0)
  jms(M_WN, 0)
  ; parameters take the first places
  n = 0
  many = 0
  rest = 0
  a = jnf(p, 1)
  while a != 0
    if jnk(a) == JN_SPREAD
      rest = n + 1
    else
      if many == 0
        if jnk(a) != JN_ASSIGN
          many = 0
        end
      end
    end
    n += 1
    a = jnf(a, 4)
  end
  flen = 0
  a = jnf(p, 1)
  while a != 0
    oc_ = 0
    if jnk(a) == JN_ASSIGN
      oc_ = 1
    end
    if oc_ == 0
      if jnk(a) == JN_SPREAD
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    flen += 1
    a = jnf(a, 4)
  end
  jms(M_SLOT, n)
  jms(M_TOP, n)
  v = jnf(sc, 0)
  while v != 0
    jnfs(v, 2, 0)
    v = jnf(v, 1)
  end
  if ff & JF_SIMPLE != 0
    a = jnf(p, 1)
    i = 0
    while a != 0
      v = jnf(sc, 0)
      while v != 0
        if jnf(v, 0) == jnf(a, 0)
          if (jnfl(v) & 15) != JVK_SELF
            jnfs(v, 2, i + 1)
            break
          end
        end
        v = jnf(v, 1)
      end
      i += 1
      a = jnf(a, 4)
    end
    v = jnf(sc, 0)
    while v != 0
      ; a parameter named twice, or one a function keeps
      if (jnfl(v) & JVF_CAP) != 0
        if jnf(v, 2) != 0
          k = je(JB_WRAPC, jnf(v, 2) - 1)
        end
      end
      v = jnf(v, 1)
    end
  end
  ; the other names of the function
  args = 0
  v = jnf(sc, 0)
  while v != 0
    f = jnfl(v)
    oc_ = 0
    if (f & JVF_TOP) == 0
      if jnf(v, 2) == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      s = jslot(1)
      jnfs(v, 2, s + 1)
      k = f & 15
      nm = jnf(v, 0)
      if k == JVK_ARGS
        args = s + 1
        if f & JVF_CAP != 0
          k = je(JB_WRAPC, s)
        end
      else
        oc_ = 0
        if k >= JVK_THIS
          if k <= JVK_SELF
            oc_ = 1
          end
        end
        if oc_ != 0
          if f & JVF_CAP != 0
            k2 = je(JB_NEWCU, s)
          end
          if k == JVK_THIS
            oc_ = 0
            if (ff & JF_CTOR) != 0
              if (ff & JF_DERIVED) != 0
                oc_ = 1
              end
            end
            if oc_ != 0
              je0(JB_HOLE)
            else
              je0(JB_THIS)
            end
          end
          if k == JVK_NEWT
            je0(JB_NEWT)
          end
          if k == JVK_HOME
            je0(JB_HOME)
          end
          if k == JVK_SELF
            je0(JB_SELF)
          end
          jm_init(v, nm)
        else
          if f & JVF_CAP != 0
            oc_ = 0
            if k == JVK_LET
              oc_ = 1
            end
            if oc_ == 0
              if k == JVK_CONST
                oc_ = 1
              end
            end
            if oc_ == 0
              if k == JVK_CLASS
                oc_ = 1
              end
            end
            if oc_ != 0
              k = je(JB_NEWCH, s)
            else
              k = je(JB_NEWCU, s)
            end
          end
        end
      end
    else
      if f & JVF_TOP != 0
        k = f & 15
        oc_ = 0
        if k == JVK_VAR
          oc_ = 1
        end
        if oc_ == 0
          if k == JVK_FN
            oc_ = 1
          end
        end
        if oc_ != 0
          jek(JB_DEFV, jsv(jnf(v, 0)))
        end
      end
    end
    v = jnf(v, 1)
  end
  if (ff & JF_CTOR) != 0
    if (ff & JF_DERIVED) == 0
      je0(JB_HOME)
      je0(JB_THIS)
      je0(JB_INITF)
      je0(JB_POP)
    end
  end
  if (ff & (JF_ASYNC | JF_GEN)) == JF_ASYNC
    je0(JB_ASYNC)
  end
  if (ff & JF_SIMPLE) == 0
    a = jnf(p, 1)
    i = 0
    while a != 0
      k = je(JB_GETL, i)
      if jnk(a) == JN_SPREAD
        jm_into(jnf(a, 0), 1)
      else
        jm_into(a, 1)
      end
      i += 1
      a = jnf(a, 4)
    end
  end
  if ff & JF_GEN != 0
    k = je(JB_GEN, (ff & JF_ASYNC) >> 1)
  end
  b = jnf(p, 2)
  if ff & JF_BODY != 0
    jm_x(b)
    jm_ret()
  else
    a = jnf(b, 0)
    if top == 2
      ; the value of the last statement is the answer
      jm_hoist(a)
      while a != 0
        oc_ = 0
        if jnf(a, 4) == 0
          if jnk(a) == JN_EXPR
            oc_ = 1
          end
        end
        if oc_ != 0
          jm_x(jnf(a, 0))
          je0(JB_RET)
        else
          oc_ = 0
          if jnk(a) != JN_FUNC
            oc_ = 1
          end
          if oc_ == 0
            if (jnfl(a) & JF_DECL) == 0
              oc_ = 1
            end
          end
          if oc_ != 0
            jm_s(a)
          end
        end
        a = jnf(a, 4)
      end
    else
      jm_list_s(a)
    end
    je0(JB_UNDEF)
    jm_ret()
  end
  if jm(M_ERR) != 0
    ret 0
  end
  c = static JCB
  t = static JKB
  m = jm(M_PC)
  if jh_room(m / 2 + jm(M_KN) + 100) == 0
    jms(M_ERR, 2)
    ret 0
  end
  q = jh_new(1 + (m + 1) / 2, JK_RAW)
  for i 0 m
    h.u32[q * 2 + 2 + i] = c.u32[i]
  end
  r = jh_new(JI_WORDS, JK_VALS)
  h.u64[r + JI_CODE] = jref(q)
  m = jm(M_KN)
  q = jh_new(1 + m, JK_VALS)
  for i 0 m
    h.u64[q + 1 + i] = t.u64[i]
  end
  h.u64[r + JI_KONST] = jref(q)
  h.u64[r + JI_NPAR] = n
  h.u64[r + JI_NLOC] = jm(M_TOP)
  h.u64[r + JI_FLAGS] = ff
  k = jm_called(jnf(p, 0))
  if k != 0
    h.u64[r + JI_NAME] = jsv(k)
  else
    h.u64[r + JI_NAME] = jgl(16)
  end
  h.u64[r + JI_ARGS] = args
  h.u64[r + JI_REST] = rest
  h.u64[r + JI_LEN] = flen
  h.u64[r + JI_POS] = jnpos(p)
  h.u64[r + JI_TEXT] = jgl(JR_SRC)
  h.u64[r + JI_FROM] = JV_INT0
  h.u64[r + JI_TO] = JV_INT0
  q = jnf(p, 3)
  if q != 0
    h.u64[r + JI_FROM] = jint(jnf(q, 0))
    h.u64[r + JI_TO] = jint(jnf(q, 1))
  end
  ret r
endfn

; the tree p as a function piece, everything inside it too. how 0 a script, 2 one whose last value is wanted. 0: it cannot be made (M_ERR)
fn jm_script p:i64 how:i64 -> i64
  h = static JH
  for i 0 32
    jms(i, 0)
  end
  js_resfn(p, 1)
  if jm(M_ERR) != 0
    ret 0
  end
  how2 = how
  if how == 0
    how2 = 1
  end
  jms(M_Q1, 0)
  jms(M_Q2, 0)
  r = jm_func(p, how2)
  if r == 0
    ret 0
  end
  jm_fill(0, jm(M_Q1), r)
  q = jm(M_Q1)
  while q != 0
    ; the slots of the functions around it were settled when those were made
    first = jm(M_Q2)
    c = jm_func(jnf(q, 0), 0)
    if c == 0
      ret 0
    end
    if jnf(q, 3) != 0
      h.u64[c + JI_CAPS] = jref(jnf(q, 3))
    end
    l = jnf(first, 4)
    jm_fill(0, l, c)
    o = jnf(q, 2)
    k = h.u64[o + JI_KONST] & 0xffffffff
    h.u64[k + 1 + jnf(q, 1)] = jref(c)
    q = jnf(q, 4)
  end
  ret r
endfn

; the functions from q on in the waiting list belong to piece r
fn jm_fill a:i64 q:i64 r:i64
  while q != 0
    jnfs(q, 2, r)
    q = jnf(q, 4)
  end
endfn
