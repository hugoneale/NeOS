; apps/jsdom.p: the page as the scripts of it see it: every element, text and comment is an object, made from the page's bytes and
; written back to them before the page is laid out again. What scripts call on those objects is in apps/webpage.js; it stands on the
; few functions here, which it gets as $dom and takes away from the page before a script of the page runs.
; A node is an object of the class JC_NODE. JO_A of it is a piece with these words:
const JW_TYPE 1
const JW_NAME 2
const JW_PAR 3
const JW_FIRST 4
const JW_LAST 5
const JW_NEXT 6
const JW_PREV 7
; the text of a text or comment; of an element the list of its attributes, name and value in turn
const JW_DATA 8
; which element of the page last laid out it was, 0 none
const JW_NUM 9
; what a field holds since someone typed or a script set it; whether it is ticked or chosen
const JW_VAL 10
const JW_ON 11
; 1 for a part of a drawing (SVG); of a <template> what is in it
const JW_NS 12
const JW_MORE 13
const JW_WORDS 14
const JW_ELEMENT 1
const JW_TEXT 3
const JW_COMMENT 8
const JW_DOC 9
const JW_DOCTYPE 10
const JW_FRAG 11
; the prototypes by name of the element (#text, #comment, #fragment, #doctype, and * for the rest)
const JR_PROTOS 65
; JWG: 0 the end of what is written, 1 where it goes (0 JSB, 1 the page's bytes), 2 set when it did not fit, 3 how many elements are
; open while reading, 4 how many elements were written, 5 how long the text read is, 6 set by every change of a tree, 7 the document
static JWG 128
; the elements that are open while a page is read, and the number of each one's name
static JDS 8192
static JDH 8192
const JDS_N 1000
; the elements by the number they were written with
static JDM 192000

fn jdg k:i64 -> i64
  g = static JWG
  ret g.u64[k]
endfn

fn jdgs k:i64 v:i64
  g = static JWG
  g.u64[k] = v
endfn

; the elements last written are kept: a click may still name one
fn jd_roots
  m = static JDM
  n = jdg(4)
  a1_ = n + 1
  for i 1 a1_
    jm_value(m.u64[i])
  end
endfn

; where the words of node o are, 0 when it is none
fn jw_at o:i64 -> i64
  if (o >> 48) != JT_OBJ
    ret 0
  end
  if jo_cls(o) != JC_NODE
    ret 0
  end
  ret jp(jh(jp(o) + JO_A))
endfn

fn jw o:i64 k:i64 -> i64
  h = static JH
  ret h.u64[(h.u64[(o & 0xffffffff) + JO_A] & 0xffffffff) + k]
endfn

fn jw_set o:i64 k:i64 v:i64
  h = static JH
  h.u64[(h.u64[(o & 0xffffffff) + JO_A] & 0xffffffff) + k] = v
endfn

; the prototype for a name
fn jw_proto k:i64 -> i64
  m = jgl(JR_PROTOS)
  if (m >> 48) != JT_OBJ
    ret jgl(JR_OBJECT)
  end
  e = jo_find(jp(m), k)
  if e != 0
    ret jh(e + 1)
  end
  if js_find(k, ja(JA_minus), 0) > 0
    e = jo_find(jp(m), ja(JA_minus))
    if e != 0
      ret jh(e + 1)
    end
  end
  e = jo_find(jp(m), ja(JA_star))
  if e != 0
    ret jh(e + 1)
  end
  ret jgl(JR_OBJECT)
endfn

fn jw_new type:i64 name:i64 data:i64 -> i64
  k = name
  if type == JW_TEXT
    k = ja(JA_text_node)
  end
  if type == JW_COMMENT
    k = ja(JA_comment_node)
  end
  if type == JW_DOCTYPE
    k = ja(JA_doctype_node)
  end
  if type == JW_FRAG
    k = ja(JA_fragment_node)
  end
  o = jo_new(JC_NODE, jw_proto(k))
  p = jv_vals(JW_WORDS, JV_UNDEF)
  h = static JH
  h.u64[jp(o) + JO_A] = jref(p)
  h.u64[p + JW_TYPE] = jint(type)
  h.u64[p + JW_NAME] = name
  h.u64[p + JW_DATA] = data
  h.u64[p + JW_NUM] = JV_INT0
  ret o
endfn

; ---------------------------------------------------------------- the tree
fn jw_out o:i64
  p = jw(o, JW_PAR)
  if p == JV_UNDEF
    ret
  end
  a = jw(o, JW_PREV)
  b = jw(o, JW_NEXT)
  if a == JV_UNDEF
    jw_set(p, JW_FIRST, b)
  else
    jw_set(a, JW_NEXT, b)
  end
  if b == JV_UNDEF
    jw_set(p, JW_LAST, a)
  else
    jw_set(b, JW_PREV, a)
  end
  jw_set(o, JW_PAR, JV_UNDEF)
  jw_set(o, JW_PREV, JV_UNDEF)
  jw_set(o, JW_NEXT, JV_UNDEF)
  jdgs(6, 1)
endfn

; o into p before b (JV_UNDEF: at the end). It stands nowhere else then
fn jw_in p:i64 o:i64 b:i64
  a = 0
  jw_out(o)
  if b == JV_UNDEF
    a = jw(p, JW_LAST)
    jw_set(p, JW_LAST, o)
  else
    a = jw(b, JW_PREV)
    jw_set(b, JW_PREV, o)
  end
  if a == JV_UNDEF
    jw_set(p, JW_FIRST, o)
  else
    jw_set(a, JW_NEXT, o)
  end
  jw_set(o, JW_PAR, p)
  jw_set(o, JW_PREV, a)
  jw_set(o, JW_NEXT, b)
  jdgs(6, 1)
endfn

; the node after o in the order of the page, inside root; with skip 1 what is inside o is passed over. JV_UNDEF at the end
fn jw_walk o:i64 root:i64 skip:i64 -> i64
  if skip == 0
    c = jw(o, JW_FIRST)
    if c != JV_UNDEF
      ret c
    end
  end
  loop
    if o == root
      ret JV_UNDEF
    end
    c = jw(o, JW_NEXT)
    if c != JV_UNDEF
      ret c
    end
    o = jw(o, JW_PAR)
    if o == JV_UNDEF
      ret o
    end
  end
  ret 0
endfn

fn jw_type o:i64 -> i64
  ret jival(jw(o, JW_TYPE))
endfn

; $dom.parentNode and the other steps, as getters: JV_NULL where there is nothing
fn jl_nlink k:i64 t:i64 a:i64 n:i64 -> i64
  p = jw_at(t)
  if p == 0
    ret js_type(JA_msg_badthis, JV_HOLE, 0)
  end
  v = jh(p + k)
  if v == JV_UNDEF
    ret JV_NULL
  end
  ret v
endfn

; the next or previous one that is an element: k the way, first JW_FIRST or JW_LAST for a child
fn jl_nelem k:i64 t:i64 a:i64 n:i64 -> i64
  if jw_at(t) == 0
    ret JV_NULL
  end
  v = jw(t, k)
  if k == JW_FIRST
    k = JW_NEXT
  end
  if k == JW_LAST
    k = JW_PREV
  end
  while v != JV_UNDEF
    if jw_type(v) == JW_ELEMENT
      ret v
    end
    v = jw(v, k)
  end
  ret JV_NULL
endfn

; $dom.node(type, name, data)
fn jl_nnode t:i64 a:i64 n:i64 -> i64
  k = jarg(a, n, 1)
  if (k >> 48) == JT_STR
    k = js_name(k)
  end
  ret jw_new(jarg_int(a, n, 0, 1), k, jarg(a, n, 2))
endfn

; $dom.get(node, word) and $dom.set(node, word, value)
fn jl_nget t:i64 a:i64 n:i64 -> i64
  p = jw_at(jarg(a, n, 0))
  if p == 0
    ret JV_UNDEF
  end
  k = jarg_int(a, n, 1, 1)
  oc_ = 0
  if k < 1
    oc_ = 1
  end
  if oc_ == 0
    if k >= JW_WORDS
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_UNDEF
  end
  ret jh(p + k)
endfn

fn jl_nset t:i64 a:i64 n:i64 -> i64
  p = jw_at(jarg(a, n, 0))
  k = jarg_int(a, n, 1, 1)
  oc_ = 0
  if p == 0
    oc_ = 1
  end
  if oc_ == 0
    if k < JW_DATA
      oc_ = 1
    end
  end
  if oc_ == 0
    if k >= JW_WORDS
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_UNDEF
  end
  jhs(p + k, jarg(a, n, 2))
  jdgs(6, 1)
  ret JV_UNDEF
endfn

fn jl_nins t:i64 a:i64 n:i64 -> i64
  p = jarg(a, n, 0)
  o = jarg(a, n, 1)
  b = jarg(a, n, 2)
  if b == JV_NULL
    b = JV_UNDEF
  end
  oc_ = 0
  if jw_at(p) == 0
    oc_ = 1
  end
  if oc_ == 0
    if jw_at(o) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_FALSE
  end
  if b == o
    b = jw(o, JW_NEXT)
  end
  if b != JV_UNDEF
    if jw_at(b) == 0
      ret JV_FALSE
    end
    if jw(b, JW_PAR) != p
      ret JV_FALSE
    end
  end
  ; nothing goes into itself
  q = p
  while q != JV_UNDEF
    if q == o
      ret JV_FALSE
    end
    q = jw(q, JW_PAR)
  end
  jw_in(p, o, b)
  ret JV_TRUE
endfn

fn jl_nrem t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  if jw_at(o) != 0
    jw_out(o)
  end
  ret JV_UNDEF
endfn

; ---------------------------------------------------------------- attributes
; where the value of attribute k stands in the list of o, -1 without it
fn jw_attr o:i64 k:i64 -> i64
  l = jw(o, JW_DATA)
  if (l >> 48) != JT_OBJ
    ret -1
  end
  n = ja_len(l)
  i = 0
  while i < n
    if jl_get(l, i) == k
      ret i + 1
    end
    i += 2
  end
  ret -1
endfn

; the value, JV_UNDEF without one
fn jw_aval o:i64 k:i64 -> i64
  if jw_type(o) != JW_ELEMENT
    ret JV_UNDEF
  end
  i = jw_attr(o, k)
  if i < 0
    ret JV_UNDEF
  end
  ret jl_get(jw(o, JW_DATA), i)
endfn

fn jw_aset o:i64 k:i64 v:i64
  l = jw(o, JW_DATA)
  if (l >> 48) != JT_OBJ
    l = ja_new(0)
    jw_set(o, JW_DATA, l)
  end
  i = jw_attr(o, k)
  if i >= 0
    r = jl_set(l, i, v)
  else
    ja_push(l, k)
    ja_push(l, v)
  end
  jdgs(6, 1)
endfn

fn jl_nga t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  k = jarg(a, n, 1)
  oc_ = 0
  if jw_at(o) == 0
    oc_ = 1
  end
  if oc_ == 0
    if (k >> 48) != JT_STR
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NULL
  end
  v = jw_aval(o, js_name(k))
  if v == JV_UNDEF
    ret JV_NULL
  end
  ret v
endfn

fn jl_nsa t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  k = jarg(a, n, 1)
  oc_ = 0
  if jw_at(o) == 0
    oc_ = 1
  end
  if oc_ == 0
    if (k >> 48) != JT_STR
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_UNDEF
  end
  jw_aset(o, js_name(k), jarg(a, n, 2))
  ret JV_UNDEF
endfn

fn jl_nra t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  k = jarg(a, n, 1)
  oc_ = 0
  if jw_at(o) == 0
    oc_ = 1
  end
  if oc_ == 0
    if (k >> 48) != JT_STR
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_FALSE
  end
  if jw_type(o) != JW_ELEMENT
    ret JV_FALSE
  end
  i = jw_attr(o, js_name(k))
  if i < 0
    ret JV_FALSE
  end
  l = jw(o, JW_DATA)
  m = ja_len(l)
  while i + 1 < m
    r = jl_set(l, i - 1, jl_get(l, i + 1))
    i += 1
  end
  r = ja_setlen(l, jint(m - 2))
  jdgs(6, 1)
  ret JV_TRUE
endfn

; ---------------------------------------------------------------- looking
; 1 when the words of v have w among them
fn jd_word v:i64 w:i64 -> i64
  if (v >> 48) != JT_STR
    ret 0
  end
  n = js_len(v)
  m = js_len(w)
  oc_ = 0
  if m == 0
    oc_ = 1
  end
  if oc_ == 0
    if m > n
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  p = js_flat(v)
  q = js_flat(w)
  i = 0
  while i < n
    while i < n
      if js_ch(p, i) > 32
        break
      end
      i += 1
    end
    s = i
    while i < n
      if js_ch(p, i) <= 32
        break
      end
      i += 1
    end
    if i - s == m
      ok = 1
      for j 0 m
        if js_ch(p, s + j) != js_ch(q, j)
          ok = 0
          break
        end
      end
      if ok != 0
        ret 1
      end
    end
  end
  ret 0
endfn

fn jl_nhc t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  w = jarg(a, n, 1)
  oc_ = 0
  if jw_at(o) == 0
    oc_ = 1
  end
  if oc_ == 0
    if (w >> 48) != JT_STR
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_FALSE
  end
  if jd_word(jw_aval(o, ja(JA_class)), w) != 0
    ret JV_TRUE
  end
  ret JV_FALSE
endfn

; $dom.find(root, kind, word, most): the elements in it with the name (0), the class (1) or the id (2); of name * all
fn jl_nfind t:i64 a:i64 n:i64 -> i64
  root = jarg(a, n, 0)
  l = ja_new(0)
  w = jarg(a, n, 2)
  oc_ = 0
  if jw_at(root) == 0
    oc_ = 1
  end
  if oc_ == 0
    if (w >> 48) != JT_STR
      oc_ = 1
    end
  end
  if oc_ != 0
    ret l
  end
  kind = jarg_int(a, n, 1, 0)
  most = jarg_int(a, n, 3, 0x7fffffff)
  w = js_name(w)
  all = 0
  if w == ja(JA_star)
    all = 1
  end
  cls = ja(JA_class)
  idk = ja(JA_id)
  o = jw_walk(root, root, 0)
  while o != JV_UNDEF
    if jw_type(o) == JW_ELEMENT
      hit = 0
      if kind == 0
        hit = all
        if jw(o, JW_NAME) == w
          hit = 1
        end
      else
        if kind == 1
          hit = jd_word(jw_aval(o, cls), w)
        else
          v = jw_aval(o, idk)
          if v != JV_UNDEF
            hit = js_same(v, w)
          end
        end
      end
      if hit != 0
        ja_push(l, o)
        most -= 1
        if most <= 0
          ret l
        end
      end
    end
    o = jw_walk(o, root, 0)
  end
  ret l
endfn

; ---------------------------------------------------------------- writing
fn jd_o c:i64
  g = static JWG
  n = g.u64[0]
  if g.u64[1] != 0
    if n >= WSRC_MAX
      g.u64[2] = 1
      ret
    end
    s = static WSRC
    s[n] = c
  else
    if n >= JSB_MAX
      g.u64[2] = 1
      ret
    end
    b = static JSB
    b[n] = c
  end
  g.u64[0] = n + 1
endfn

; a word whose letters are packed lowest first
fn jd_ow w:i64
  while w != 0
    jd_o(w & 255)
    w = w >> 8
  end
endfn

; a string; how: 0 as it is, 1 as text, 2 as the value of an attribute
fn jd_ov v:i64 how:i64
  v = js_str(v)
  if (v >> 48) != JT_STR
    ret
  end
  p = js_flat(v)
  n = js_len(v)
  i = 0
  while i < n
    c = js_ch(p, i)
    i += 1
    if how != 0
      if c == 38
        jd_ow(0x3b706d6126)
        cont
      end
      if c == 60
        jd_ow(0x3b746c26)
        cont
      end
      if c == 62
        jd_ow(0x3b746726)
        cont
      end
      if c == 160
        jd_ow(0x3b7073626e26)
        cont
      end
      if c == 34
        if how == 2
          jd_ow(0x3b746f757126)
          cont
        end
      end
    end
    if c < 128
      jd_o(c)
      cont
    end
    if c < 0x800
      jd_o(0xc0 | (c >> 6))
      jd_o(0x80 | (c & 63))
      cont
    end
    if (c & 0xfc00) == 0xd800
      if i < n
        d = js_ch(p, i)
        if (d & 0xfc00) == 0xdc00
          i += 1
          c = 0x10000 + ((c & 1023) << 10) + (d & 1023)
          jd_o(0xf0 | (c >> 18))
          jd_o(0x80 | ((c >> 12) & 63))
          jd_o(0x80 | ((c >> 6) & 63))
          jd_o(0x80 | (c & 63))
          cont
        end
      end
    end
    if (c & 0xf800) == 0xd800
      c = 0xfffd
    end
    jd_o(0xe0 | (c >> 12))
    jd_o(0x80 | ((c >> 6) & 63))
    jd_o(0x80 | (c & 63))
  end
endfn

; the number of an element's name, as the page's reader has it (tools/genweb.py)
fn jd_hash v:i64 -> i64
  p = js_flat(v)
  n = js_len(v)
  h = 0xcbf29ce484222325
  for i 0 n
    h = (h ^ w_lower(js_ch(p, i))) * 0x100000001b3
  end
  ret h
endfn

; 1 for an element whose text is not read as HTML
fn jd_rawtext h:i64 -> i64
  if h < TG_XMP
    if h < TG_SCRIPT
      if h == TG_NOEMBED
        ret 1
      end
    else
      if h == TG_SCRIPT
        ret 1
      else
        if h == TG_STYLE
          ret 1
        end
      end
    end
  else
    if h < TG_NOFRAMES
      if h == TG_XMP
        ret 1
      else
        if h == TG_IFRAME
          ret 1
        end
      end
    else
      if h == TG_NOFRAMES
        ret 1
      else
        if h == TG_NOSCRIPT
          ret 1
        end
      end
    end
  end
  ret 0
endfn

; the start of element o; lay 1: for the page's layout, with what its fields hold now
fn jd_ostart o:i64 h:i64 lay:i64
  jd_o(60)
  jd_ov(jw(o, JW_NAME), 0)
  l = jw(o, JW_DATA)
  val = JV_UNDEF
  on = JV_UNDEF
  if lay != 0
    val = jw(o, JW_VAL)
    on = jw(o, JW_ON)
  end
  onk = ja(JA_checked)
  if h == TG_OPTION
    onk = ja(JA_selected)
  end
  if (l >> 48) == JT_OBJ
    n = ja_len(l)
    i = 0
    while i < n
      k = jl_get(l, i)
      v = jl_get(l, i + 1)
      i += 2
      if val != JV_UNDEF
        if k == ja(JA_value)
          if h == TG_INPUT
            cont
          end
        end
      end
      if on != JV_UNDEF
        if k == onk
          cont
        end
      end
      jd_o(32)
      jd_ov(k, 0)
      jd_ow(0x223d)
      jd_ov(v, 2)
      jd_o(34)
    end
  end
  if val != JV_UNDEF
    if h == TG_INPUT
      jd_o(32)
      jd_ov(ja(JA_value), 0)
      jd_ow(0x223d)
      jd_ov(val, 2)
      jd_o(34)
    end
  end
  if on == JV_TRUE
    jd_o(32)
    jd_ov(onk, 0)
    jd_ow(0x22223d)
  end
  jd_o(62)
endfn

fn jd_oend o:i64
  jd_ow(0x2f3c)
  jd_ov(jw(o, JW_NAME), 0)
  jd_o(62)
endfn

; what is in o, and with outer 1 o itself
fn jd_write root:i64 outer:i64 lay:i64
  o = root
  if outer == 0
    o = jw_walk(root, root, 0)
  end
  svg = 0
  m = static JDM
  while o != JV_UNDEF
    ty = jw_type(o)
    skip = 0
    if ty == JW_TEXT
      q = jw(o, JW_PAR)
      raw = 0
      if q != JV_UNDEF
        if jw_type(q) == JW_ELEMENT
          raw = jd_rawtext(jd_hash(jw(q, JW_NAME)))
        end
      end
      jd_ov(jw(o, JW_DATA), 1 - raw)
    else
      if ty == JW_ELEMENT
        h = jd_hash(jw(o, JW_NAME))
        hide = 0
        if lay != 0
          oc_ = 0
          if h == TG_SCRIPT
            oc_ = 1
          end
          if oc_ == 0
            if h == TG_NOSCRIPT
              oc_ = 1
            end
          end
          if oc_ == 0
            if h == TG_TEMPLATE
              oc_ = 1
            end
          end
          if oc_ != 0
            hide = 1
          end
        end
        if hide != 0
          skip = 1
        else
          if lay != 0
            k = 0
            if svg == 0
              if jdg(4) < WMAXN - 8
                k = jdg(4) + 1
                jdgs(4, k)
                m.u64[k] = o
              end
            end
            jw_set(o, JW_NUM, jint(k))
          end
          jd_ostart(o, h, lay)
          if wp_void(h) != 0
            skip = 2
          else
            if h == TG_SVG
              if svg == 0
                svg = o
              end
            end
            if lay != 0
              oc_ = 0
              if h == TG_CANVAS
                oc_ = 1
              end
              if oc_ == 0
                if h == TG_VIDEO
                  oc_ = 1
                end
              end
              if oc_ == 0
                if h == TG_AUDIO
                  oc_ = 1
                end
              end
              if oc_ == 0
                if h == TG_OBJECT
                  oc_ = 1
                end
              end
              if oc_ == 0
                if h == TG_IFRAME
                  oc_ = 1
                end
              end
              if oc_ != 0
                skip = 3
              end
              if h == TG_TEXTAREA
                v = jw(o, JW_VAL)
                if v != JV_UNDEF
                  jd_ov(v, 1)
                  skip = 3
                end
              end
            else
              if h == TG_TEMPLATE
                c = jw(o, JW_MORE)
                if c != JV_UNDEF
                  jd_write(c, 0, 0)
                end
              end
            end
            if jw(o, JW_FIRST) == JV_UNDEF
              skip = 3
            end
            if skip == 3
              jd_oend(o)
              if svg == o
                svg = 0
              end
            end
          end
        end
      else
        if lay == 0
          if ty == JW_COMMENT
            jd_ow(0x2d2d213c)
            jd_ov(jw(o, JW_DATA), 0)
            jd_ow(0x3e2d2d)
          end
          if ty == JW_DOCTYPE
            jd_ow(0x4f44213c)
            jd_ow(0x50595443)
            jd_ow(0x2045)
          end
          if ty == JW_DOCTYPE
            jd_ov(jw(o, JW_NAME), 0)
            jd_o(62)
          end
        end
      end
    end
    ; on to the next: every element that ends on the way is closed
    if skip == 0
      c = jw(o, JW_FIRST)
      if c != JV_UNDEF
        o = c
        cont
      end
    end
    loop
      if o == root
        ret
      end
      c = jw(o, JW_NEXT)
      if c != JV_UNDEF
        o = c
        break
      end
      o = jw(o, JW_PAR)
      if o == JV_UNDEF
        ret
      end
      if o == root
        if outer == 0
          ret
        end
      end
      if jw_type(o) == JW_ELEMENT
        jd_oend(o)
        if svg == o
          svg = 0
        end
      end
    end
  end
endfn

; $dom.html(node, outer)
fn jl_nhtml t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  if jw_at(o) == 0
    ret jgl(JR_EMPTY)
  end
  jdgs(0, 0)
  jdgs(1, 0)
  if jw_type(o) == JW_ELEMENT
    if jarg_int(a, n, 1, 0) == 0
      c = jw(o, JW_MORE)
      if c != JV_UNDEF
        if jd_hash(jw(o, JW_NAME)) == TG_TEMPLATE
          o = c
        end
      end
    end
  end
  jd_write(o, jarg_int(a, n, 1, 0), 0)
  b = static JSB
  ret js_utf(b, jdg(0))
endfn

; the document as HTML where the page's reader takes it from. Returns how many bytes
fn jd_topage -> i64
  jdgs(0, 0)
  jdgs(1, 1)
  jdgs(4, 0)
  jd_write(jdg(7), 0, 1)
  jdgs(1, 0)
  jdgs(6, 0)
  ret jdg(0)
endfn

; $dom.text(node): all the text in it, one after the other
fn jl_ntext t:i64 a:i64 n:i64 -> i64
  root = jarg(a, n, 0)
  if jw_at(root) == 0
    ret jgl(JR_EMPTY)
  end
  oc_ = 0
  if jw_type(root) == JW_TEXT
    oc_ = 1
  end
  if oc_ == 0
    if jw_type(root) == JW_COMMENT
      oc_ = 1
    end
  end
  if oc_ != 0
    ret jw(root, JW_DATA)
  end
  s = jgl(JR_EMPTY)
  o = jw_walk(root, root, 0)
  while o != JV_UNDEF
    if jw_type(o) == JW_TEXT
      s = js_cat(s, jw(o, JW_DATA))
    end
    o = jw_walk(o, root, 0)
  end
  ret s
endfn

; ---------------------------------------------------------------- reading
fn jd_b i:i64 -> i64
  if i u>= jdg(5)
    ret 0
  end
  s = static JSB
  ret s[i]
endfn

; the bytes [a, z) of JSB as a string. ent 1: its named and numbered characters are worked out, over the bytes themselves,
; which never grow by it
fn jd_str a:i64 z:i64 ent:i64 -> i64
  s = static JSB
  n = z - a
  if n <= 0
    ret jgl(JR_EMPTY)
  end
  k = a
  if ent != 0
    i = a
    while i < z
      c = s[i]
      if c == 38
        e = jd_ent(i, z, ent)
        if e != 0
          c = e & 0xffffffff
          i += e >> 32
          if c < 128
            s[k] = c
            k += 1
          else
            if c < 0x800
              s[k] = 0xc0 | (c >> 6)
              s[k + 1] = 0x80 | (c & 63)
              k += 2
            else
              if c < 0x10000
                s[k] = 0xe0 | (c >> 12)
                s[k + 1] = 0x80 | ((c >> 6) & 63)
                s[k + 2] = 0x80 | (c & 63)
                k += 3
              else
                s[k] = 0xf0 | (c >> 18)
                s[k + 1] = 0x80 | ((c >> 12) & 63)
                s[k + 2] = 0x80 | ((c >> 6) & 63)
                s[k + 3] = 0x80 | (c & 63)
                k += 4
              end
            end
          end
          cont
        end
      end
      if c == 13
        i += 1
        if i < z
          if s[i] == 10
            cont
          end
        end
        c = 10
        s[k] = c
        k += 1
        cont
      end
      s[k] = c
      k += 1
      i += 1
    end
    n = k - a
  end
  w = slice s a n
  ret js_utf(w, n)
endfn

; the character named at the '&' in place i | how many bytes the name takes << 32; 0 when it names none
fn jd_ent i:i64 z:i64 how:i64 -> i64
  q = 0
  s = static JSB
  j = i + 1
  if j >= z
    ret 0
  end
  if s[j] == 35
    j += 1
    base = 10
    if j < z
      if w_lower(s[j]) == 120
        base = 16
        j += 1
      end
    end
    cp = 0
    k = 0
    loop
      if j >= z
        break
      end
      if k >= 8
        break
      end
      v = w_hexv(s[j])
      oc_ = 0
      if v < 0
        oc_ = 1
      end
      if oc_ == 0
        if v >= base
          oc_ = 1
        end
      end
      if oc_ != 0
        break
      end
      cp = cp * base + v
      j += 1
      k += 1
    end
    if k == 0
      ret 0
    end
    if j < z
      if s[j] == 59
        j += 1
      end
    end
    oc_ = 0
    if cp == 0
      oc_ = 1
    end
    if oc_ == 0
      if cp > 0x10ffff
        oc_ = 1
      end
    end
    if oc_ != 0
      cp = 0xfffd
    end
    if (cp & 0xfffff800) == 0xd800
      cp = 0xfffd
    end
    if cp < 0x10000
      if cp >= 0x800
        if j - i < 3
          ret 0
        end
      end
    end
    ret cp | ((j - i) << 32)
  end
  h = 0xcbf29ce484222325
  n = 0
  loop
    if j + n >= z
      break
    end
    if n >= 32
      break
    end
    c = s[j + n]
    if w_alnum(c) == 0
      break
    end
    h = (h ^ c) * 0x100000001b3
    n += 1
  end
  if n == 0
    ret 0
  end
  semi = 0
  if j + n < z
    if s[j + n] == 59
      semi = 1
    end
  end
  e = static WENT
  for q 0 WENT_N
    if e.u64[q * 2] == h
      ; without its ';' only the old names count
      if semi == 0
        if e.u64[q * 2 + 1] > 255
          ret 0
        end
      end
      if how == 1
        if semi == 0
          if j + n < z
            if s[j + n] == 61
              ret 0
            end
          end
        end
      end
      ret e.u64[q * 2 + 1] | ((n + 1 + semi) << 32)
    end
  end
  if how == 1
    ret 0
  end
  ; in text an old name also counts when more letters follow it
  n = jmin(n, 7) - 1
  while n >= 2
    h = 0xcbf29ce484222325
    for i 0 n
      h = (h ^ s[j + i]) * 0x100000001b3
    end
    for q 0 WENT_N
      if e.u64[q * 2] == h
        if e.u64[q * 2 + 1] < 256
          ret e.u64[q * 2 + 1] | ((n + 1) << 32)
        end
      end
    end
    n -= 1
  end
  ret 0
endfn

; the name in [a, z) in small letters, or with ns 1 as it is
fn jd_name a:i64 z:i64 ns:i64 -> i64
  s = static JSB
  if ns == 0
    for i a z
      s[i] = w_lower(s[i])
    end
  end
  a1_ = z - a
  w = slice s a a1_
  ret js_name(js_utf(w, z - a))
endfn

fn jd_top -> i64
  s = static JDS
  ret s.u64[jdg(3) - 1]
endfn

fn jd_toph -> i64
  s = static JDH
  ret s.u64[jdg(3) - 1]
endfn

fn jd_push o:i64 h:i64
  n = jdg(3)
  if n >= JDS_N
    ret
  end
  s = static JDS
  t = static JDH
  s.u64[n] = o
  t.u64[n] = h
  jdgs(3, n + 1)
endfn

; a new element at the end of the one that is open
fn jd_new name:i64 h:i64 -> i64
  o = jw_new(JW_ELEMENT, name, JV_UNDEF)
  t = jd_top()
  if h == TG_SVG
    jw_set(o, JW_NS, jint(1))
  else
    if jw(t, JW_NS) == jint(1)
      if jd_toph() != TG_FOREIGNOBJECT
        jw_set(o, JW_NS, jint(1))
      end
    end
  end
  jw_in(t, o, JV_UNDEF)
  ret o
endfn

; wp_close of apps/webdom.p on this list
fn jd_close t1:i64 t2:i64 s1:i64 s2:i64
  s = static JDH
  k = jdg(3) - 1
  while k >= 1
    t = s.u64[k]
    oc_ = 0
    if t == t1
      oc_ = 1
    end
    if oc_ == 0
      if t == t2
        oc_ = 1
      end
    end
    if oc_ != 0
      jdgs(3, k)
      ret
    end
    oc_ = 0
    if t == s1
      oc_ = 1
    end
    if oc_ == 0
      if t == s2
        oc_ = 1
      end
    end
    if oc_ == 0
      if t == TG_TABLE
        oc_ = 1
      end
    end
    if oc_ == 0
      if t == TG_TEMPLATE
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
    k -= 1
  end
endfn

; 1 when a t is open
fn jd_has t:i64 -> i64
  s = static JDH
  k = jdg(3) - 1
  while k >= 0
    if s.u64[k] == t
      ret 1
    end
    k -= 1
  end
  ret 0
endfn

fn jd_look t:i64 -> i64
  if t < TG_FONT
    if t < TG_I
      if t < TG_A
        if t == TG_STRONG
          ret 1
        end
      else
        if t == TG_A
          ret 1
        else
          if t == TG_B
            ret 1
          end
        end
      end
    else
      if t < TG_U
        if t == TG_I
          ret 1
        end
      else
        if t == TG_U
          ret 1
        else
          if t == TG_S
            ret 1
          end
        end
      end
    end
  else
    if t < TG_TT
      if t < TG_BIG
        if t == TG_FONT
          ret 1
        end
      else
        if t == TG_BIG
          ret 1
        else
          if t == TG_EM
            ret 1
          end
        end
      end
    else
      if t < TG_CODE
        if t == TG_TT
          ret 1
        end
      else
        if t == TG_CODE
          ret 1
        else
          if t == TG_SMALL
            ret 1
          end
        end
      end
    end
  end
  ret 0
endfn

; the open element k ends (the next byte is at j). Is it one for the look of text, others of that kind that were begun in it go on
; after it: <b>one<i>two</b>three</i>
fn jd_reopen k:i64 j:i64
  i = 0
  s = static JDS
  t = static JDH
  n = jdg(3)
  all = jd_look(t.u64[k])
  for i k n
    all = all & jd_look(t.u64[i])
  end
  jdgs(3, k)
  oc_ = 0
  if all == 0
    oc_ = 1
  end
  if oc_ == 0
    if n == k + 1
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  if jd_b(j) == 60
    if jd_b(j + 1) == 47
      ret
    end
  end
  a1_ = k + 1
  for i a1_ n
    o = s.u64[i]
    h = t.u64[i]
    l = jw(o, JW_DATA)
    c = jd_new(jw(o, JW_NAME), h)
    if (l >> 48) == JT_OBJ
      q = ja_new(0)
      jw_set(c, JW_DATA, q)
      m = ja_len(l)
      for x 0 m
        ja_push(q, jl_get(l, x))
      end
    end
    jd_push(c, h)
  end
endfn

; 1 for a part of a table with no table around it
fn jd_stray h:i64 -> i64
  if h < TG_TD
    if h < TG_THEAD
      if h == TG_TBODY
        k = 1
      else
        if h == TG_TFOOT
          k = 1
        else
          ret 0
        end
      end
    else
      if h == TG_THEAD
        k = 1
      else
        if h == TG_COL
          k = 1
        else
          ret 0
        end
      end
    end
  else
    if h < TG_TR
      if h == TG_TD
        k = 1
      else
        if h == TG_TH
          k = 1
        else
          ret 0
        end
      end
    else
      if h < TG_COLGROUP
        if h == TG_TR
          k = 1
        else
          ret 0
        end
      else
        if h == TG_COLGROUP
          k = 1
        else
          if h == TG_CAPTION
            k = 1
          else
            ret 0
          end
        end
      end
    end
  end
  oc_ = 0
  if jd_has(TG_TABLE) != 0
    oc_ = 1
  end
  if oc_ == 0
    if jd_has(TG_TEMPLATE) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  s = static JDH
  if s.u64[0] == 1
    if jdg(8) == 0
      ret 0
    end
  end
  if s.u64[0] < TG_THEAD
    if s.u64[0] == TG_TBODY
      ret 0
    else
      if s.u64[0] == TG_TFOOT
        ret 0
      end
    end
  else
    if s.u64[0] < TG_TR
      if s.u64[0] == TG_THEAD
        ret 0
      end
    else
      if s.u64[0] == TG_TR
        ret 0
      else
        if s.u64[0] == TG_COLGROUP
          ret 0
        end
      end
    end
  end
  if jw(jd_top(), JW_NS) == jint(1)
    ret 0
  end
  ret 1
endfn

fn jd_head t:i64 -> i64
  oc_ = 0
  if t == TG_H1
    oc_ = 1
  end
  if oc_ == 0
    if t == TG_H2
      oc_ = 1
    end
  end
  if oc_ == 0
    if t == TG_H3
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  oc_ = 0
  if t == TG_H4
    oc_ = 1
  end
  if oc_ == 0
    if t == TG_H5
      oc_ = 1
    end
  end
  if oc_ == 0
    if t == TG_H6
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

fn jd_imply t:i64
  if wp_ends_p(t) != 0
    jd_close(TG_P, TG_P, TG_BUTTON, TG_TD)
  end
  if jd_head(t) != 0
    if jd_head(jd_toph()) != 0
      jdgs(3, jdg(3) - 1)
    end
  end
  if t < TG_DT
    if t < TG_TFOOT
      if t < TG_A
        if t == TG_OPTGROUP
          jd_close(TG_OPTION, TG_OPTION, TG_SELECT, TG_SELECT)
          jd_close(TG_OPTGROUP, TG_OPTGROUP, TG_SELECT, TG_SELECT)
        end
      else
        if t == TG_A
          jd_close(TG_A, TG_A, TG_TD, TG_TH)
        else
          if t == TG_TBODY
            jd_group()
          end
        end
      end
    else
      if t < TG_THEAD
        if t == TG_TFOOT
          jd_group()
        end
      else
        if t == TG_THEAD
          jd_group()
        else
          if t == TG_OPTION
            jd_close(TG_OPTION, TG_OPTION, TG_SELECT, TG_SELECT)
          end
        end
      end
    end
  else
    if t < TG_TD
      if t < TG_DD
        if t == TG_DT
          jd_close(TG_DT, TG_DD, TG_DL, TG_DL)
        end
      else
        if t == TG_DD
          jd_close(TG_DT, TG_DD, TG_DL, TG_DL)
        else
          if t == TG_LI
            jd_close(TG_LI, TG_LI, TG_UL, TG_OL)
          end
        end
      end
    else
      if t < TG_TR
        if t == TG_TD
          jd_cell()
        else
          if t == TG_TH
            jd_cell()
          end
        end
      else
        if t == TG_TR
          jd_close(TG_TR, TG_TR, TG_TABLE, TG_TABLE)
          jd_make(TG_TABLE, 0, TG_TBODY)
        else
          if t == TG_BUTTON
            jd_close(TG_BUTTON, TG_BUTTON, TG_BODY, TG_BODY)
          end
        end
      end
    end
  end
endfn

fn jd_group
  jd_close(TG_TBODY, TG_THEAD, TG_TABLE, TG_TABLE)
  jd_close(TG_TFOOT, TG_TFOOT, TG_TABLE, TG_TABLE)
endfn

fn jd_cell
  jd_close(TG_TD, TG_TH, TG_TR, TG_TR)
  jd_make(TG_TABLE, 0, TG_TBODY)
  jd_make(TG_TBODY, TG_THEAD, TG_TR)
  jd_make(TG_TFOOT, TG_TFOOT, TG_TR)
endfn

; when the open element is an a or b: a t in it, opened
fn jd_make a:i64 b:i64 t:i64
  h = jd_toph()
  if h != a
    if h != b
      ret
    end
  end
  k = ja(JA_tbody)
  if t == TG_TR
    k = ja(JA_tr)
  end
  if t == TG_HTML
    k = ja(JA_html)
  end
  if t == TG_HEAD
    k = ja(JA_head)
  end
  if t == TG_BODY
    k = ja(JA_body)
  end
  jd_push(jd_new(k, t), t)
endfn

; a whole page has <html>, <head> and <body>, written or not. JWG 8: 1 while a whole page is read; 9: 1 <html> was seen, 2 <head>, 4 <body>
fn jd_need body:i64
  if jdg(8) == 0
    ret
  end
  if jdg(9) & 1 == 0
    jd_make(1, 1, TG_HTML)
    jdgs(9, jdg(9) | 1)
  end
  if jdg(9) & 4 != 0
    ret
  end
  if body == 0
    if jdg(9) & 2 == 0
      jd_make(TG_HTML, TG_HTML, TG_HEAD)
      jdgs(9, jdg(9) | 2)
    end
    ret
  end
  if jdg(9) & 2 == 0
    jd_make(TG_HTML, TG_HTML, TG_HEAD)
    jdgs(9, jdg(9) | 2)
  end
  jd_close(TG_HEAD, TG_HEAD, 1, 1)
  jd_make(TG_HTML, TG_HTML, TG_BODY)
  jdgs(9, jdg(9) | 4)
endfn

fn jd_text a:i64 z:i64
  if z <= a
    ret
  end
  s = static JSB
  blank = 1
  for i a z
    if w_space(s[i]) == 0
      blank = 0
      break
    end
  end
  h = jd_toph()
  if jdg(8) != 0
    if blank != 0
      if h == 1
        ret
      end
      if h == TG_HTML
        if (jdg(9) & 2) == 0
          ret
        end
      end
    else
      if jdg(9) & 4 == 0
        if h != TG_TITLE
          if h != TG_TEXTAREA
            jd_need(1)
          end
        end
      end
    end
  end
  o = jd_top()
  oc_ = 0
  if h == TG_PRE
    oc_ = 1
  end
  if oc_ == 0
    if h == TG_TEXTAREA
      oc_ = 1
    end
  end
  if oc_ != 0
    if jw(o, JW_FIRST) == JV_UNDEF
      if s[a] == 13
        a += 1
      end
      if a < z
        if s[a] == 10
          a += 1
        end
      end
      if a >= z
        ret
      end
    end
  end
  v = jd_str(a, z, 2)
  l = jw(o, JW_LAST)
  if l != JV_UNDEF
    if jw_type(l) == JW_TEXT
      jw_set(l, JW_DATA, js_cat(jw(l, JW_DATA), v))
      ret
    end
  end
  jw_in(o, jw_new(JW_TEXT, JV_UNDEF, v), JV_UNDEF)
endfn

; the attributes from j on for element o (JV_UNDEF: read and dropped). Returns where the tag ends | 1 << 32 when it ends in "/>"
fn jd_attrs o:i64 j:i64 ns:i64 add:i64 -> i64
  s = static JSB
  n = jdg(5)
  self = 0
  while j < n
    c = s[j]
    if w_space(c) != 0
      j += 1
      cont
    end
    if c == 47
      self = 1
      j += 1
      cont
    end
    if c == 62
      j += 1
      ret j | (self << 32)
    end
    self = 0
    a = j
    j += 1
    while j < n
      c = s[j]
      oc_ = 0
      if w_space(c) != 0
        oc_ = 1
      end
      if oc_ == 0
        if c == 61
          oc_ = 1
        end
      end
      if oc_ == 0
        if c == 62
          oc_ = 1
        end
      end
      if oc_ == 0
        if c == 47
          oc_ = 1
        end
      end
      if oc_ != 0
        break
      end
      j += 1
    end
    z = j
    while j < n
      if w_space(s[j]) == 0
        break
      end
      j += 1
    end
    v = jgl(JR_EMPTY)
    if jd_b(j) == 61
      j += 1
      while j < n
        if w_space(s[j]) == 0
          break
        end
        j += 1
      end
      q = jd_b(j)
      oc_ = 0
      if q == 34
        oc_ = 1
      end
      if oc_ == 0
        if q == 39
          oc_ = 1
        end
      end
      if oc_ != 0
        j += 1
        b = j
        while j < n
          if s[j] == q
            break
          end
          j += 1
        end
        v = jd_str(b, j, 1)
        j += 1
      else
        b = j
        while j < n
          c = s[j]
          oc_ = 0
          if w_space(c) != 0
            oc_ = 1
          end
          if oc_ == 0
            if c == 62
              oc_ = 1
            end
          end
          if oc_ != 0
            break
          end
          j += 1
        end
        v = jd_str(b, j, 1)
      end
    end
    if o != JV_UNDEF
      k = jd_name(a, z, ns)
      if jw_attr(o, k) < 0
        jw_aset(o, k, v)
      end
    end
  end
  ret j | (self << 32)
endfn

; where "</name" of the m bytes at a stands from j on, or the end
fn jd_find a:i64 m:i64 j:i64 -> i64
  s = static JSB
  n = jdg(5) - m - 2
  while j <= n
    if s[j] == 60
      if s[j + 1] == 47
        ok = 1
        for k 0 m
          if w_lower(s[j + 2 + k]) != w_lower(s[a + k])
            ok = 0
            break
          end
        end
        if ok != 0
          ret j
        end
      end
    end
    j += 1
  end
  ret jdg(5)
endfn

fn jd_start i:i64 -> i64
  s = static JSB
  n = jdg(5)
  a = i + 1
  j = a
  while j < n
    c = s[j]
    oc_ = 0
    if w_space(c) != 0
      oc_ = 1
    end
    if oc_ == 0
      if c == 47
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 62
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    j += 1
  end
  m = j - a
  h = 0xcbf29ce484222325
  for q a j
    h = (h ^ w_lower(s[q])) * 0x100000001b3
  end
  if jd_stray(h) != 0
    ret jd_attrs(JV_UNDEF, j, 0, 0) & 0xffffffff
  end
  if jdg(8) != 0
    once = 0
    if h == TG_HTML
      once = 1
    end
    if h == TG_HEAD
      once = 2
    end
    if h == TG_BODY
      once = 4
    end
    if once != 0
      if jdg(9) & once != 0
        ; a second one only adds its attributes
        o = JV_UNDEF
        t = static JDS
        if once == 1
          o = t.u64[1]
        end
        if once == 4
          if jdg(3) > 2
            o = t.u64[2]
          end
        end
        ret jd_attrs(o, j, 0, 1) & 0xffffffff
      end
      if once != 1
        if jdg(9) & 1 == 0
          jd_need(0)
        end
        if once == 2
          if jdg(9) & 2 != 0
            ret jd_attrs(JV_UNDEF, j, 0, 0) & 0xffffffff
          end
        end
      end
      if once == 4
        if jdg(9) & 2 == 0
          jd_need(0)
        end
      end
      if once == 4
        jd_close(TG_HEAD, TG_HEAD, 1, 1)
      end
      jdgs(9, jdg(9) | once)
    else
      head = 0
      if h < TG_TITLE
        if h < TG_LINK
          if h == TG_BASE
            head = 1
          else
            if h == TG_SCRIPT
              head = 1
            end
          end
        else
          if h == TG_LINK
            head = 1
          else
            if h == TG_STYLE
              head = 1
            end
          end
        end
      else
        if h < TG_TEMPLATE
          if h == TG_TITLE
            head = 1
          else
            if h == TG_NOSCRIPT
              head = 1
            end
          end
        else
          if h == TG_TEMPLATE
            head = 1
          else
            if h == TG_META
              head = 1
            end
          end
        end
      end
      if jdg(9) & 4 == 0
        jd_need(1 - head)
      end
    end
  end
  jd_imply(h)
  ns = 0
  if jw(jd_top(), JW_NS) == jint(1)
    if jd_toph() != TG_FOREIGNOBJECT
      ns = 1
    end
  end
  if h == TG_SVG
    ns = 1
  end
  o = jd_new(jd_name(a, j, ns), h)
  r = jd_attrs(o, j, ns, 0)
  j = r & 0xffffffff
  if wp_void(h) != 0
    ret j
  end
  if ns != 0
    if (r >> 32) != 0
      ret j
    end
  end
  raw = jd_rawtext(h)
  if h == TG_TITLE
    if ns == 0
      raw = 2
    end
  end
  if h == TG_TEXTAREA
    raw = 2
  end
  oc_ = 0
  if raw != 0
    if ns == 0
      oc_ = 1
    end
  end
  if oc_ == 0
    if h == TG_STYLE
      oc_ = 1
    end
  end
  if oc_ != 0
    e = jd_find(a, m, j)
    if raw == 2
      jd_push(o, h)
      jd_text(j, e)
      jdgs(3, jdg(3) - 1)
    else
      if e > j
        jw_in(o, jw_new(JW_TEXT, JV_UNDEF, jd_str(j, e, 0)), JV_UNDEF)
      end
    end
    while e < n
      if s[e] == 62
        ret e + 1
      end
      e += 1
    end
    ret n
  end
  if h == TG_TEMPLATE
    c = jw_new(JW_FRAG, JV_UNDEF, JV_UNDEF)
    jw_set(o, JW_MORE, c)
    o = c
  end
  jd_push(o, h)
  ret j
endfn

fn jd_end i:i64 -> i64
  s = static JSB
  n = jdg(5)
  j = i + 2
  h = 0xcbf29ce484222325
  while j < n
    c = s[j]
    oc_ = 0
    if w_space(c) != 0
      oc_ = 1
    end
    if oc_ == 0
      if c == 47
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 62
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    h = (h ^ w_lower(c)) * 0x100000001b3
    j += 1
  end
  while j < n
    j += 1
    if s[j - 1] == 62
      break
    end
  end
  oc_ = 0
  if h == TG_P
    oc_ = 1
  end
  if oc_ == 0
    if h == TG_BR
      oc_ = 1
    end
  end
  if oc_ != 0
    oc_ = 0
    if h == TG_BR
      oc_ = 1
    end
    if oc_ == 0
      if jd_has(TG_P) == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ; the end of one that was never begun is an empty one
      jd_need(1)
      k = ja(JA_p)
      if h == TG_BR
        k = ja(JA_br)
      end
      o = jd_new(k, h)
      ret j
    end
  end
  t = static JDH
  k = jdg(3) - 1
  while k >= 1
    x = t.u64[k]
    if x == h
      ; what comes after the end of the body still belongs to it
      oc_ = 0
      if x == TG_BODY
        oc_ = 1
      end
      if oc_ == 0
        if x == TG_HTML
          oc_ = 1
        end
      end
      if oc_ != 0
        ret j
      end
      jd_reopen(k, j)
      ret j
    end
    if x == TG_TEMPLATE
      ret j
    end
    oc_ = 0
    if x == TG_TD
      oc_ = 1
    end
    if oc_ == 0
      if x == TG_TH
        oc_ = 1
      end
    end
    if oc_ == 0
      if x == TG_TABLE
        oc_ = 1
      end
    end
    if oc_ != 0
      if h != TG_TABLE
        if h != TG_TR
          if h != TG_TBODY
            if h != TG_THEAD
              if h != TG_TFOOT
                ret j
              end
            end
          end
        end
      end
    end
    k -= 1
  end
  ret j
endfn

; the text of n bytes in JSB as nodes at the end of root. whole 1: it is a whole page
fn jd_parse root:i64 n:i64 whole:i64
  s = static JSB
  jdgs(3, 0)
  jdgs(5, n)
  jdgs(8, whole)
  jdgs(9, 0)
  h = 1
  if jw_type(root) == JW_ELEMENT
    h = jd_hash(jw(root, JW_NAME))
  end
  jd_push(root, h)
  i = 0
  ts = 0
  while i < n
    if s[i] != 60
      i += 1
      cont
    end
    d = jd_b(i + 1)
    k = 0
    oc_ = 0
    if d == 33
      oc_ = 1
    end
    if oc_ == 0
      if d == 63
        oc_ = 1
      end
    end
    if oc_ != 0
      k = 3
    else
      if d == 47
        if w_alnum(jd_b(i + 2)) != 0
          k = 2
        end
      else
        if w_alnum(d) != 0
          if d > 57
            k = 1
          end
        end
      end
    end
    if k == 0
      i += 1
      cont
    end
    jd_text(ts, i)
    if jgl(JG_DEAD) != 0
      ret
    end
    if k == 1
      i = jd_start(i)
    else
      if k == 2
        i = jd_end(i)
      else
        a = i + 2
        oc_ = 0
        if d == 33
          if jd_b(i + 2) == 45
            if jd_b(i + 3) == 45
              oc_ = 1
            end
          end
        end
        if oc_ != 0
          a = i + 4
          z = a
          while z < n
            if s[z] == 45
              if jd_b(z + 1) == 45
                if jd_b(z + 2) == 62
                  break
                end
              end
            end
            z += 1
          end
          i = jmin(z + 3, n)
          jw_in(jd_top(), jw_new(JW_COMMENT, JV_UNDEF, jd_str(a, z, 0)), JV_UNDEF)
        else
          z = a
          while z < n
            if s[z] == 62
              break
            end
            z += 1
          end
          i = jmin(z + 1, n)
          if whole != 0
            if d == 33
              if w_lower(jd_b(a)) == 100
                if jw(root, JW_FIRST) == JV_UNDEF
                  jw_in(root, jw_new(JW_DOCTYPE, ja(JA_html), JV_UNDEF), JV_UNDEF)
                end
              end
            end
          end
        end
      end
    end
    ts = i
  end
  jd_text(ts, n)
  if whole != 0
    jd_need(1)
  end
endfn

; $dom.parse(root, text)
fn jl_nparse t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  if jw_at(o) == 0
    ret JV_UNDEF
  end
  v = js_str(jarg(a, n, 1))
  if v == JV_EXC
    ret v
  end
  whole = 0
  if jw_type(o) == JW_DOC
    whole = 1
  end
  jd_parse(o, js_tobuf(v, 0), whole)
  ret JV_UNDEF
endfn

; $dom.page(document): the page that came, as nodes in it. Bytes that are no UTF-8 are Latin-1
fn jl_npage t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  if jw_at(o) == 0
    ret JV_UNDEF
  end
  jdgs(7, o)
  s = static WSRC
  b = static JSB
  m = wg(G_SRCN)
  w = slice s 0 m
  k = 0
  i = 0
  loop
    if i >= m
      break
    end
    if k >= JSB_MAX - 8
      break
    end
    c = s[i]
    if c < 128
      b[k] = c
      k += 1
      i += 1
      cont
    end
    g = ju_get(w, i)
    e = g >> 32
    if e < 2
      b[k] = 0xc0 | (c >> 6)
      b[k + 1] = 0x80 | (c & 63)
      k += 2
      i += 1
      cont
    end
    for j 0 e
      b[k + j] = s[i + j]
    end
    k += e
    i += e
  end
  jd_parse(o, k, 1)
  ret JV_UNDEF
endfn

fn jl_nprotos t:i64 a:i64 n:i64 -> i64
  jgs(JR_PROTOS, jarg(a, n, 0))
  ret JV_UNDEF
endfn

; $dom.dirty(): 1 when a tree was changed since it was last asked or laid out
fn jl_ndirty t:i64 a:i64 n:i64 -> i64
  ret jint(jdg(6))
endfn

; ---------------------------------------------------------------- what the engine asks of objects like these: all is in their prototypes
fn jd_get o:i64 k:i64 -> i64
  oc_ = 0
  if (jh(jp(o) + JO_CLS) & 255) != JC_HOST
    oc_ = 1
  end
  if oc_ == 0
    if (k >> 48) != JT_STR
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_HOLE
  end
  ; the one behind the window: an element's id is a name of the page
  root = jdg(7)
  if jw_at(root) == 0
    ret JV_HOLE
  end
  idk = ja(JA_id)
  nmk = ja(JA_name)
  e = jw_walk(root, root, 0)
  while e != JV_UNDEF
    if jw_type(e) == JW_ELEMENT
      v = jw_aval(e, idk)
      if v != JV_UNDEF
        if js_same(v, k) != 0
          ret e
        end
      end
      v = jw_aval(e, nmk)
      if v != JV_UNDEF
        if js_same(v, k) != 0
          h = jd_hash(jw(e, JW_NAME))
          oc_ = 0
          if h == TG_FORM
            oc_ = 1
          end
          if oc_ == 0
            if h == TG_IMG
              oc_ = 1
            end
          end
          if oc_ == 0
            if h == TG_EMBED
              oc_ = 1
            end
          end
          if oc_ == 0
            if h == TG_OBJECT
              oc_ = 1
            end
          end
          if oc_ == 0
            if h == TG_IFRAME
              oc_ = 1
            end
          end
          if oc_ != 0
            ret e
          end
        end
      end
    end
    e = jw_walk(e, root, 0)
  end
  ret JV_HOLE
endfn

; $dom.named(up): the object that answers with those, before up in the row of prototypes
fn jl_nnamed t:i64 a:i64 n:i64 -> i64
  ret jo_new(JC_HOST, jarg(a, n, 0))
endfn

fn jd_set o:i64 k:i64 v:i64 -> i64
  ret 0
endfn

fn jd_del o:i64 k:i64 -> i64
  ret 0
endfn

fn jd_keys o:i64 a:i64
  ret
endfn
static JROOMZ 16
