; ---------------------------------------------------------------- pages with scripts
; The input begins with a line 'J' and the window's width; then lines
;   U address            the page's own address
;   F address bytes      a file of the network, its bytes on the lines after it (headers and body, as a server sends them)
;   K text               the cookies the page finds
;   P bytes              the page itself, its bytes after it
; and after that what the person does, a line each: C selector (a click on it), T text (typed), N name code (a key by its name), H selector
; (the mouse over it), W ms (time goes by), X text (a script), S y (scrolled). The clock of the page is not the real one: it jumps to the next
; timer when nothing else is left to do. Output: C how text for what the console was told, G how address body, A address how, L for each
; request, X what stopped the scripts; at the end, after a line '=', the page's tree as HTML.
static HJ 512
static HJT 32768
static HJQ 4096

; HJ: 0 the clock in ms, 1 how many files, 2 scrolled down, 3 how many answers wait, 4 cookies from, 5 their bytes, 6 address from, 7 its bytes,
; 8 random, 9 what is kept
fn hjg k:i64 -> i64
  t = static HJ
  ret t.u64[k]
endfn

fn hjs k:i64 v:i64
  t = static HJ
  t.u64[k] = v
endfn

fn jx_now -> i64
  ret hjg(0) + 1700000000000
endfn

fn jx_seed
  g = static JSEED
  g.u64[0] = 12345678901234567
  g.u64[1] = 98765432109876543
endfn

fn putv v:i64 !os
  v = js_str(v)
  if (v >> 48) != JT_STR
    ret
  end
  b = static HJT
  m = js_len(v)
  i = 0
  while i < m
    e = jmin(i + 8000, m)
    n = js_bytes(js_sub(v, i, e), b)
    for k 0 n
      putc(b[k])
    end
    i = e
  end
endfn

fn ph_word v:i64 !os
  putc(88)
  putc(32)
  jgs(JG_EXC, JV_UNDEF)
  putv(v)
  putc(10)
endfn

fn ph_dead k:i64 !os
  putc(88)
  putc(32)
  putn(k)
  putc(10)
endfn

fn ph_log how:i64 v:i64 !os
  putc(67)
  putc(32)
  putn(how)
  putv(v)
  putc(10)
endfn

fn ph_random -> i64
  hjs(8, hjg(8) * 1103515245 + 12345)
  ret hjg(8) >> 16
endfn

fn ph_down -> i64
  ret hjg(2)
endfn

fn ph_keys o:i64
  ret
endfn

fn hj_str a:i64 n:i64 -> i64
  b = static IN
  s = slice b a n
  ret js_utf(s, n)
endfn

fn jl_purl t:i64 a:i64 n:i64 -> i64
  ret hj_str(hjg(6), hjg(7))
endfn

fn jl_pfrom t:i64 a:i64 n:i64 -> i64
  ret jgl(JR_EMPTY)
endfn

fn jl_pshown t:i64 a:i64 n:i64 -> i64 !os
  putc(65)
  putc(32)
  putv(jarg(a, n, 1))
  putc(32)
  putv(jarg(a, n, 0))
  putc(10)
  ret JV_UNDEF
endfn

fn jl_pgo t:i64 a:i64 n:i64 -> i64 !os
  putc(71)
  putc(32)
  putv(jarg(a, n, 1))
  putc(32)
  putv(jarg(a, n, 0))
  putc(32)
  if n > 2
    putv(jarg(a, n, 2))
  end
  putc(10)
  ret JV_UNDEF
endfn

fn jl_psay t:i64 a:i64 n:i64 -> i64 !os
  ph_log(3, jarg(a, n, 1))
  k = jarg_int(a, n, 0, 0)
  if k == 1
    ret JV_FALSE
  end
  if k == 2
    ret JV_NULL
  end
  ret JV_UNDEF
endfn

fn jl_pback t:i64 a:i64 n:i64 -> i64
  ret JV_UNDEF
endfn
const JR_KEPT 68

fn jl_pkeep t:i64 a:i64 n:i64 -> i64
  k = JR_KEPT + (jarg_int(a, n, 0, 0) & 1)
  if n > 1
    if js_len(jarg(a, n, 1)) > 262144
      ret JV_FALSE
    end
    jgs(k, jarg(a, n, 1))
    ret JV_TRUE
  end
  ret jgl(k)
endfn

fn jl_pcookie t:i64 a:i64 n:i64 -> i64
  if n > 0
    v = jarg(a, n, 0)
    m = js_find(v, js_one(59), 0)
    if m >= 0
      v = js_sub(v, 0, m)
    end
    if jgl(JR_KEPT + 2) != JV_UNDEF
      v = js_cat(js_cat(jgl(JR_KEPT + 2), js_cat(js_one(59), ja(JA_space))), v)
    end
    jgs(JR_KEPT + 2, v)
    ret JV_UNDEF
  end
  v = jgl(JR_KEPT + 2)
  if v == JV_UNDEF
    ret hj_str(hjg(4), hjg(5))
  end
  ret v
endfn

fn jl_pscroll t:i64 a:i64 n:i64 -> i64
  y = jarg_int(a, n, 0, 0)
  y = jmin(y, wg(G_DOCH) - (pj(3) & 0xffffffff))
  hjs(2, jmax(y, 0))
  ret JV_UNDEF
endfn

fn jl_ploading t:i64 a:i64 n:i64 -> i64
  ret JV_FALSE
endfn

fn jl_pcopy t:i64 a:i64 n:i64 -> i64
  ret JV_UNDEF
endfn

fn jl_ppop t:i64 a:i64 n:i64 -> i64
  ret JV_UNDEF
endfn

fn jl_pspot t:i64 a:i64 n:i64 -> i64
  ret jint(0 - 1)
endfn

fn jl_pline t:i64 a:i64 n:i64 -> i64
  ret JV_INT0
endfn

fn jl_pclip t:i64 a:i64 n:i64 -> i64
  ret jgl(JR_EMPTY)
endfn

fn jl_pav t:i64 a:i64 n:i64 -> i64
  r = ja_new(0)
  for i 0 6
    ja_push(r, JV_INT0)
  end
  ret r
endfn

fn jl_pcaret t:i64 a:i64 n:i64 -> i64
  ret JV_UNDEF
endfn

fn hj_ask kind:i64 e:i64 v:i64 !os
  ; the file with this address is found when its answer is due
  l = jgl(JR_KEPT + 3)
  if (l >> 48) != JT_OBJ
    l = ja_new(0)
    jgs(JR_KEPT + 3, l)
  end
  ja_push(l, jint(kind))
  ja_push(l, e)
  ja_push(l, v)
endfn

fn jl_psheet t:i64 a:i64 n:i64 -> i64 !os
  hj_ask(1, jarg(a, n, 0), jarg(a, n, 1))
  ret JV_UNDEF
endfn

fn jl_pask t:i64 a:i64 n:i64 -> i64 !os
  putc(76)
  putc(32)
  putv(jarg(a, n, 1))
  putc(32)
  putv(jarg(a, n, 2))
  putc(32)
  putn(jarg_int(a, n, 5, 0))
  putv(jarg(a, n, 3))
  putc(10)
  hj_ask(0, jarg(a, n, 0), jarg(a, n, 2))
  ret JV_TRUE
endfn

; the first answer that waits; 1 when there was one
fn hj_answer -> i64 !os
  i = 0
  l = jgl(JR_KEPT + 3)
  if (l >> 48) != JT_OBJ
    ret 0
  end
  if ja_len(l) == 0
    ret 0
  end
  kind = jl_get(l, 0)
  e = jl_get(l, 1)
  u = jl_get(l, 2)
  js_push(e)
  js_push(u)
  a1_ = ja_len(l)
  for i 3 a1_
    r = jl_set(l, i - 3, jl_get(l, i))
  end
  r = ja_setlen(l, jint(ja_len(l) - 3))
  js_drop(2)
  t = static HJQ
  k = hjg(1)
  b = static IN
  f = -1
  for i 0 k
    if js_same(hj_str(t.u64[i * 4], t.u64[i * 4 + 1]), u) != 0
      f = i
    end
  end
  if kind == jint(1)
    ok = JV_FALSE
    if f >= 0
      ok = JV_TRUE
      z = t.u64[f * 4 + 2] + t.u64[f * 4 + 3]
      j = hj_body(t.u64[f * 4 + 2], z)
      x = static WXS
      at = wg(G_XEND)
      for i j z
        x[at + i - j] = b[i]
      end
      c = static WXR
      c.u64[wg(G_XSN) * 2] = at
      c.u64[wg(G_XSN) * 2 + 1] = at + z - j
      wg_set(G_XSN, wg(G_XSN) + 1)
      wg_set(G_XEND, at + z - j)
      pj_set(2, 1)
    end
    js_push(e)
    js_push(ok)
    r = pj_call(JA_sheet, 2)
    pj_soon()
    ret 1
  end
  js_push(e)
  if f < 0
    js_push(jint(404))
    js_push(jgl(JR_EMPTY))
    r = pj_call(JA_answer, 3)
    pj_soon()
    ret 1
  end
  a = t.u64[f * 4 + 2]
  z = a + t.u64[f * 4 + 3]
  j = hj_body(a, z)
  js_push(jint((b[a + 9] - 48) * 100 + (b[a + 10] - 48) * 10 + b[a + 11] - 48))
  js_push(hj_str(a, j - a))
  a2_ = z - j
  s = slice b j a2_
  js_push(pj_bytes(s))
  js_push(u)
  r = pj_call(JA_answer, 5)
  pj_soon()
  ret 1
endfn

; where the body of an answer begins
fn hj_body a:i64 z:i64 -> i64
  b = static IN
  while a + 1 < z
    if b[a] == 10
      if b[a + 1] == 10
        ret a + 2
      end
      if b[a + 1] == 13
        ret a + 3
      end
    end
    a += 1
  end
  ret z
endfn

; until there is nothing to do, at most to the clock t
fn hj_run t:i64 !os
  e1_ = 3000
  i = 0 - 1
  loop
    i += 1
    if i >= e1_
      break
    end
    if pj(0) == 0
      ret
    end
    r = pj_tick()
    pj_lay()
    pj_frame()
    pj_lay()
    if hj_answer() != 0
      cont
    end
    w = pj(1)
    if w < 0
      break
    end
    if r != 0
      if w <= jx_now()
        cont
      end
    end
    if w - 1700000000000 > t
      break
    end
    hjs(0, jmax(w - 1700000000000, hjg(0)))
  end
  hjs(0, jmax(hjg(0), jmin(t, hjg(0) + 60000)))
endfn

; the element that a selector finds
fn hj_find a:i64 n:i64 -> i64
  js_push(hj_str(a, n))
  f = js_get(jgl(JR_WINDOW), ja(JA_document))
  r = js_get(f, ja(JA_querySelector))
  v = js_st(jgl(JG_SP) - 1)
  r = js_call1(r, f, v)
  js_drop(1)
  if r == JV_EXC
    jgs(JG_EXC, JV_UNDEF)
    ret JV_NULL
  end
  ret r
endfn

fn hj_num a:i64 -> i64
  b = static IN
  v = 0
  loop
    if b[a] < 48
      break
    end
    if b[a] > 57
      break
    end
    v = v * 10 + b[a] - 48
    a += 1
  end
  ret v
endfn

fn hj_key v:i64 code:i64 n:i64 !os
  js_push(v)
  js_push(code)
  js_push(jint(n))
  js_push(JV_INT0)
  r = pj_call(JA_key, 4)
  pj_soon()
endfn

fn hj_mouse a:i64 n:i64 over:i64 !os
  e = hj_find(a, n)
  js_push(e)
  b = jl_pbox(JV_UNDEF, jgl(JG_SP) - 1, 1)
  js_drop(1)
  if b == JV_NULL
    ph_word(ja(JA_undefined))
    ret
  end
  x = jival(jl_get(b, 0)) + jival(jl_get(b, 2)) / 2
  y = jival(jl_get(b, 1)) + jival(jl_get(b, 3)) / 2
  js_push(pj_obj(wd_hit(x, y)))
  js_push(jint(x))
  js_push(jint(y - hjg(2)))
  if over != 0
    r = pj_call(JA_hover, 3)
  else
    js_push(JV_INT0)
    js_push(JV_INT0)
    r = pj_call(JA_press, 5)
  end
  pj_soon()
endfn

fn hj_main n:i64 !os
  k = 0
  m = 0
  b = static IN
  q = static HJQ
  vw = hj_num(2)
  i = 0
  while i < n
    if b[i] == 10
      i += 1
      break
    end
    i += 1
  end
  while i < n
    c = b[i]
    a = i + 2
    e = a
    while e < n
      if b[e] == 10
        break
      end
      e += 1
    end
    i = e + 1
    if c == 85
      hjs(6, a)
      hjs(7, e - a)
    end
    if c == 75
      hjs(4, a)
      hjs(5, e - a)
    end
    if c == 70
      s = a
      while b[s] != 32
        s += 1
      end
      k = hjg(1)
      q.u64[k * 4] = a
      q.u64[k * 4 + 1] = s - a
      q.u64[k * 4 + 2] = i
      q.u64[k * 4 + 3] = hj_num(s + 1)
      hjs(1, k + 1)
      i += hj_num(s + 1) + 1
    end
    if c == 80
      m = hj_num(a)
      w = static WSRC
      for k 0 m
        w[k] = b[i + k]
      end
      i += m + 1
      break
    end
  end
  hadv_init()
  wgen_init()
  wp_parse(m)
  pj_set(3, (vw << 32) | 600)
  if pj_needs() != 0
    pj_begin()
  end
  hj_run(400)
  loop
    if i >= n
      break
    end
    if pj(0) == 0
      break
    end
    c = b[i]
    a = i + 2
    e = a
    while e < n
      if b[e] == 10
        break
      end
      e += 1
    end
    i = e + 1
    if c == 67
      hj_mouse(a, e - a, 0)
    end
    if c == 72
      hj_mouse(a, e - a, 1)
    end
    if c == 87
      hj_run(hjg(0) + hj_num(a))
      cont
    end
    if c == 83
      hjs(2, hj_num(a))
      r = pj_call(JA_scrolled, 0)
      pj_soon()
    end
    if c == 84
      for k a e
        hj_key(js_one(b[k]), js_one(b[k]), b[k])
      end
    end
    if c == 78
      s = a
      while b[s] != 32
        s += 1
      end
      hj_key(hj_str(a, s - a), hj_str(a, s - a), hj_num(s + 1))
    end
    if c == 88
      js_push(hj_str(a, e - a))
      r = jl_prun(JV_UNDEF, jgl(JG_SP) - 1, 1)
      js_drop(1)
      if r == JV_EXC
        jx_report(jgl(JG_EXC))
      end
      r = jx_jobs()
      pj_soon()
    end
    hj_run(hjg(0) + 50)
  end
  putc(61)
  putc(10)
  if pj(0) != 0
    pj_lay()
    jdgs(0, 0)
    jdgs(1, 0)
    jd_write(jdg(7), 0, 0)
    s = static JSB
    m = jdg(0)
    for k 0 m
      putc(s[k])
    end
    putc(10)
  end
  putc(68)
  putc(32)
  putn(wg(G_DOCW))
  putn(wg(G_DOCH))
  putn(wg(G_NN))
  putn(wg(G_FRN))
  putc(10)
  wd_paint(0, 0, 0, wg(G_DOCH))
  flush()
endfn
