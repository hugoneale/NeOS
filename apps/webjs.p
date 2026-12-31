; apps/webjs.p: the scripts of the page that is shown. A page that has none is laid out from its own bytes as before and nothing here
; runs. For one that has, its bytes become a tree of nodes (apps/jsdom.p), the functions that scripts call are read from
; apps/page1.js to page4.js, and the scripts run in turns between the desktop's calls. When they changed the tree it is written out as HTML
; again (jd_topage) and read by the page's own reader, so styles, layout and drawing know nothing of scripts.
; What the browser around it does (the network, addresses, cookies) is in the functions whose names begin with jl_p here and in apps/web.p.
; PJ: 0 1 while a page has scripts, 1 when they have more to do, in milliseconds of the clock (-1 nothing), 2 the layout is older than the tree,
; 3 the size it was laid out for (w << 32 | h), 4 1 while a script runs, 5 what stopped it, 6 laid out since the scripts heard of it
static PJ 128
const JR_HOOKS 66
const JR_FOCUS 67
; where in the page that is laid out each element that was written stands, and the other way round
static WDK 192000
static WDN 192000
; the pictures' elements while the page is read again
static PJI 2560
; how many steps a script may take in one turn
const PJ_FUEL 600000000

fn pj k:i64 -> i64
  t = static PJ
  ret t.u64[k]
endfn

fn pj_set k:i64 v:i64
  t = static PJ
  t.u64[k] = v
endfn

; the page's reader made node n from the next element that was written
fn wd_note n:i64
  k = wg(G_STAGN) + 1
  wg_set(G_STAGN, k)
  oc_ = 0
  if n == 0
    oc_ = 1
  end
  if oc_ == 0
    if k >= WMAXN
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  t = static WDK
  s = static WDN
  t.u64[k] = n
  s.u64[n] = k
endfn

; the element of the tree that node n of the layout is, JV_NULL for none
fn pj_obj n:i64 -> i64
  s = static WDN
  m = static JDM
  while n > 1
    k = s.u64[n]
    if nd(n, N_KIND) == NK_EL
      if k != 0
        if k <= jdg(4)
          ret m.u64[k]
        end
      end
    end
    n = nd(n, N_PAR)
  end
  ret JV_NULL
endfn

; the node of the layout that element o is, 0 for none
fn pj_node o:i64 -> i64
  if jw_at(o) == 0
    ret 0
  end
  k = jival(jw(o, JW_NUM))
  oc_ = 0
  if k <= 0
    oc_ = 1
  end
  if oc_ == 0
    if k > jdg(4)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  m = static JDM
  if m.u64[k] != o
    ret 0
  end
  t = static WDK
  ret t.u64[k]
endfn

; 1 when the page that was read has a script to run
fn pj_needs -> i64
  nn = wg(G_NN)
  for n 2 nn
    if nd(n, N_KIND) == NK_EL
      if nd(n, N_TAG) == TG_SCRIPT
        ret 1
      end
    end
  end
  ret 0
endfn

fn pj_stop
  pj_set(0, 0)
  pj_set(1, -1)
  jdgs(4, 0)
  jdgs(6, 0)
endfn

; one of the functions in $dom.hooks({ ... }) with the n values on top of the stack, which it takes away
fn pj_call name:i64 n:i64 -> i64
  g = static JG
  base = g.u64[JG_SP] - n
  if pj(0) == 0
    js_drop(n)
    ret JV_UNDEF
  end
  g.u64[JG_FUEL] = PJ_FUEL
  f = js_get(g.u64[JR_HOOKS], ja(name))
  ; the values move up to make room for the function and its this
  js_push(JV_UNDEF)
  js_push(JV_UNDEF)
  s = static JST
  for i 0 n
    k = base + n - 1 - i
    s.u64[k + 2] = s.u64[k]
  end
  s.u64[base] = f
  s.u64[base + 1] = JV_UNDEF
  pj_set(4, 1)
  r = js_callat(base, n)
  if r == JV_EXC
    if g.u64[JG_DEAD] == 0
      jx_report(g.u64[JG_EXC])
    end
    g.u64[JG_EXC] = JV_UNDEF
    r = JV_UNDEF
  end
  js_push(r)
  k = jx_jobs()
  js_drop(1)
  pj_set(4, 0)
  if g.u64[JG_DEAD] != 0
    ; out of memory, or it never ended: the page stays as it is, without its scripts
    pj_set(5, g.u64[JG_DEAD])
    ph_dead(g.u64[JG_DEAD])
    pj_stop()
  end
  ret r
endfn

; what a script threw and nobody caught
fn jx_report e:i64
  g = static JG
  g.u64[JG_EXC] = JV_UNDEF
  f = js_get(g.u64[JR_HOOKS], ja(JA_report))
  if js_callable(f) == 0
    ph_word(e)
    ret
  end
  r = js_call1(f, JV_UNDEF, e)
  if r == JV_EXC
    g.u64[JG_EXC] = JV_UNDEF
  end
endfn

fn jx_reported p:i64
  g = static JG
  f = js_get(g.u64[JR_HOOKS], ja(JA_rejected))
  if js_callable(f) == 0
    ret
  end
  r = js_call2(f, JV_UNDEF, p, jh(jp(p) + JO_A))
  if r == JV_EXC
    g.u64[JG_EXC] = JV_UNDEF
  end
endfn

; the page in WSRC has scripts: its tree is made and they are put in order. They run in pj_tick
fn pj_begin
  g = static JG
  pj_set(0, 0)
  pj_set(5, 0)
  jdgs(4, 0)
  jl_setup()
  n = jt_page()
  g.u64[JG_FUEL] = PJ_FUEL
  f = jx_compile(n, 0)
  if f == 0
    ph_word(g.u64[JG_EXC])
    ret
  end
  r = jx_runpiece(f)
  if r == JV_EXC
    ph_word(g.u64[JG_EXC])
    ret
  end
  if g.u64[JG_DEAD] != 0
    ret
  end
  pj_set(0, 1)
  pj_set(1, 0)
  r = pj_call(JA_begin, 0)
  jdgs(6, 1)
endfn

fn pj_now -> i64
  ret jx_now()
endfn

; a turn of the scripts, when it is time for one. Returns 1 when they ran
fn pj_tick -> i64
  if pj(0) == 0
    ret 0
  end
  w = pj(1)
  oc_ = 0
  if w < 0
    oc_ = 1
  end
  if oc_ == 0
    if jx_now() < w
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  r = pj_call(JA_tick, 0)
  pj_after(r)
  ret 1
endfn

fn pj_after r:i64
  if pj(0) == 0
    ret
  end
  pj_set(1, -1)
  if (r >> 48) == JT_INT
    if jival(r) >= 0
      pj_set(1, jx_now() + jival(r))
    end
  else
    if r != JV_UNDEF
      pj_set(1, jx_now() + 1000)
    end
  end
endfn

; something was told to the scripts: they get a turn right after
fn pj_soon
  if pj(0) != 0
    pj_set(1, 0)
  end
endfn

; ---------------------------------------------------------------- from the tree to the page
; the page as the tree is now. What was fetched for it stays: sheets, pictures (each goes on with its element)
fn pj_sync
  r = 0
  oc_ = 0
  if pj(0) == 0
    oc_ = 1
  end
  if oc_ == 0
    if jdg(6) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  t = static PJI
  rows = wg(G_IMN)
  for r 0 rows
    n = wi_get(r, 0)
    t.u64[r * 2] = pj_obj(n)
    t.u64[r * 2 + 1] = pj_srcno(n)
  end
  xsn = wg(G_XSN)
  xend = wg(G_XEND)
  over = pj_obj(wg(G_HOV))
  plays = pj_obj(wg(G_MNODE))
  mwh = wg(G_MWH)
  n = jd_topage()
  wg_set(G_STRICT, 1)
  wg_set(G_STAGN, 0)
  s = static WDN
  for i 0 WMAXN
    s.u64[i] = 0
  end
  wp_parse(n)
  wg_set(G_STRICT, 0)
  wg_set(G_XSN, xsn)
  wg_set(G_XEND, xend)
  wg_set(G_IMN, rows)
  for r 0 rows
    k = 0
    if t.u64[r * 2] != JV_NULL
      k = pj_node(t.u64[r * 2])
    end
    if wi_get(r, 8) == 0
      ; another address: another picture
      if pj_srcno(k) != t.u64[r * 2 + 1]
        k = 0
      end
    end
    wi_set(r, 0, k)
  end
  f = jgl(JR_FOCUS)
  k = pj_node(f)
  if jw_at(f) != 0
    wg_set(G_FOCUSN, k)
  end
  wg_set(G_HOV, pj_node(over))
  wg_set(G_MNODE, pj_node(plays))
  wg_set(G_MWH, mwh)
  wg_set(G_FOCS, wg(G_FOCUSN))
  pj_set(2, 1)
endfn

; a number for the address of the picture that node n shows
fn pj_srcno n:i64 -> i64
  if n < 2
    ret 0
  end
  h = 0
  k = na_find(n, HA_SRC)
  if k >= 0
    h = wh_tx(na_off(k), na_len(k), 0)
  end
  k = na_find(n, HA_SRCSET)
  if k >= 0
    h = h ^ wh_tx(na_off(k), na_len(k), 0)
  end
  ret h
endfn

; the page is laid out as the tree is now, for the window it is in
fn pj_lay
  pj_sync()
  if pj(2) == 0
    ret
  end
  w = pj(3)
  web_layout(w >> 32, w & 0xffffffff)
  pj_set(2, 0)
  pj_set(6, 1)
endfn

; the window's own layout is done: scripts that watch sizes are told in their next turn
fn pj_laid vw:i64 vh:i64
  w = (vw << 32) | vh
  if pj(0) != 0
    if pj(3) != 0
      if pj(3) != w
        r = pj_call(JA_resized, 0)
        pj_soon()
      end
    end
  end
  pj_set(3, w)
  pj_set(2, 0)
  pj_set(6, 1)
endfn

; before the page is painted: frames that scripts asked for, then those who watch what is seen
fn pj_frame
  if pj(0) == 0
    ret
  end
  if pj(6) != 0
    pj_set(6, 0)
    r = pj_call(JA_laid, 0)
  end
  r = pj_call(JA_frame, 0)
endfn

fn pj_unzoom v:i64 -> i64
  z = wg(G_ZM)
  oc_ = 0
  if z == 0
    oc_ = 1
  end
  if oc_ == 0
    if z == 100
      oc_ = 1
    end
  end
  if oc_ != 0
    ret v
  end
  ret v * 100 / z
endfn

; $dom.box(e): where e is on the page, or null
fn jl_pbox t:i64 a:i64 n:i64 -> i64
  pj_lay()
  o = jarg(a, n, 0)
  k = pj_node(o)
  if k == 0
    ret JV_NULL
  end
  if st(k, S_DISP) == D_NONE
    ret JV_NULL
  end
  x = nd(k, N_X)
  y = nd(k, N_Y)
  w = nd(k, N_W)
  h = nd(k, N_H)
  bx = st(k, S_BL) + st(k, S_BR)
  by = st(k, S_BT) + st(k, S_BB)
  if nd(k, N_FL) & NF_BOX == 0
    ; it stands in lines: around all pieces of it
    x1 = -1
    y1 = -1
    x = 0x7fffffff
    y = 0x7fffffff
    fn0 = wg(G_FRN)
    for i 0 fn0
      q = fr(i, FR_NODE)
      while q > k
        q = nd(q, N_PAR)
      end
      if q == k
        x = wmin(x, fr(i, FR_X))
        y = wmin(y, fr(i, FR_Y))
        x1 = wmax(x1, fr(i, FR_X) + fr(i, FR_W))
        y1 = wmax(y1, fr(i, FR_Y) + fr(i, FR_H))
      end
    end
    if x1 < 0
      ; nothing of it is in a line: where its box around stands
      q = nd(k, N_PAR)
      while q > 1
        if nd(q, N_FL) & NF_BOX != 0
          break
        end
        q = nd(q, N_PAR)
      end
      x = nd(q, N_X)
      y = nd(q, N_Y)
      x1 = x
      y1 = y
    end
    w = x1 - x
    h = y1 - y
  end
  y += wd_down(k)
  r = ja_new(0)
  ja_push(r, jint(pj_unzoom(x)))
  ja_push(r, jint(pj_unzoom(y)))
  ja_push(r, jint(pj_unzoom(w)))
  ja_push(r, jint(pj_unzoom(h)))
  ja_push(r, jint(bx))
  ja_push(r, jint(by))
  ret r
endfn

; $dom.st(e, k): word k of its style, null when it has none
fn jl_pst t:i64 a:i64 n:i64 -> i64
  pj_lay()
  k = pj_node(jarg(a, n, 0))
  i = jarg_int(a, n, 1, 0)
  oc_ = 0
  if k == 0
    oc_ = 1
  end
  if oc_ == 0
    if i u>= 72
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_NULL
  end
  ret jint(st(k, i))
endfn

; $dom.cvar(name): what the page's sheets say a name of their own (--name) stands for, null when nothing
fn jl_pcvar t:i64 a:i64 n:i64 -> i64
  pj_lay()
  b = static WVB
  m = js_bytes(js_str(jarg(a, n, 0)), b)
  h = 0xcbf29ce484222325
  for i 0 m
    h = (h ^ b[i]) * 0x100000001b3
  end
  k = var_find(h)
  if k < 0
    ret JV_NULL
  end
  v = static WVAR
  src = wg(G_CSRC)
  end_ = wg(G_CEND)
  wg_set(G_CSRC, v.u64[k * 4 + 1])
  wg_set(G_CEND, v.u64[k * 4 + 3])
  m = var_expand(v.u64[k * 4 + 2], v.u64[k * 4 + 3], 3)
  wg_set(G_CSRC, src)
  wg_set(G_CEND, end_)
  if m < 0
    ret JV_NULL
  end
  w = slice b 0 m
  ret js_utf(w, m)
endfn

; $dom.view(): the window's width and height, how far down it is, the page's width and height
fn jl_pview t:i64 a:i64 n:i64 -> i64
  pj_lay()
  r = ja_new(0)
  w = pj(3)
  ja_push(r, jint(pj_unzoom(w >> 32)))
  ja_push(r, jint(pj_unzoom(w & 0xffffffff)))
  ja_push(r, JV_INT0)
  ja_push(r, jint(pj_unzoom(ph_down())))
  ja_push(r, jint(pj_unzoom(wmax(wg(G_DOCW), w >> 32))))
  ja_push(r, jint(pj_unzoom(wmax(wg(G_DOCH), w & 0xffffffff))))
  ret r
endfn

; $dom.at(x, y): the element there
fn jl_pat t:i64 a:i64 n:i64 -> i64
  pj_lay()
  ret pj_obj(wd_hit(jarg_int(a, n, 0, 0), jarg_int(a, n, 1, 0) + ph_down()))
endfn

; $dom.media(text): whether a @media question is answered with yes
fn jl_pmedia t:i64 a:i64 n:i64 -> i64
  x = static WTX
  o = WTX_MAX - 4096
  w = slice x o 4000
  m = js_bytes(js_str(jarg(a, n, 0)), w)
  src = wg(G_CSRC)
  end_ = wg(G_CEND)
  vw = wg(G_VW)
  wg_set(G_CSRC, 2)
  wg_set(G_CEND, o + m)
  wg_set(G_VW, pj(3) >> 32)
  r = 1
  if m != 0
    r = css_media(o, o + m)
  end
  wg_set(G_CSRC, src)
  wg_set(G_CEND, end_)
  wg_set(G_VW, vw)
  if r != 0
    ret JV_TRUE
  end
  ret JV_FALSE
endfn

fn jl_pfocus t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  jgs(JR_FOCUS, o)
  wg_set(G_FOCUSN, pj_node(o))
  ph_keys(o)
  ret JV_UNDEF
endfn

fn jl_phooks t:i64 a:i64 n:i64 -> i64
  jgs(JR_HOOKS, jarg(a, n, 0))
  ret JV_UNDEF
endfn

fn jl_pnow t:i64 a:i64 n:i64 -> i64
  ret jint(jx_now())
endfn

; $dom.jobs(): what promises have waiting is done, now that nothing of the page runs
fn jl_pjobs t:i64 a:i64 n:i64 -> i64
  r = jx_jobs()
  ret JV_UNDEF
endfn

; $dom.run(text): a script of the page
fn jl_prun t:i64 a:i64 n:i64 -> i64
  k = js_tobuf(js_str(jarg(a, n, 0)), 0)
  js_keepsrc(k)
  f = jx_compile(k, 0)
  if f == 0
    ret JV_EXC
  end
  ret jx_runpiece(f)
endfn

; $dom.module(text): a module: [its function*, 1 when it waits outside of its functions, what it needs of others] (apps/jsread.p, modules)
fn jl_pmodule t:i64 a:i64 n:i64 -> i64
  f = 0
  w_ = 0
  v = js_str(jarg(a, n, 0))
  if v == JV_EXC
    ret v
  end
  p = static JPARS
  for w_ 0 2
    k = js_tobuf(ja(JA_mod_head), 0)
    if w_ != 0
      k = js_tobuf(ja(JA_mod_wait), 0)
    end
    k = js_tobuf(v, k)
    k = js_tobuf(ja(JA_mod_tail), k)
    js_keepsrc(k)
    l = ja_new(0)
    jgs(JR_MODS, l)
    p.u64[J_TAIL] = k
    p.u64[J_MOD] = 1
    e = js_tobuf(ja(JA_mod_end), k)
    f = jx_compile(e, 2)
    if f != 0
      f = jx_runpiece(f)
    end
    oc_ = 0
    if f != 0
      oc_ = 1
    end
    if oc_ == 0
      if p.u64[J_TLA] == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    jgs(JG_EXC, JV_UNDEF)
  end
  oc_ = 0
  if f == 0
    oc_ = 1
  end
  if oc_ == 0
    if f == JV_EXC
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_EXC
  end
  js_push(f)
  r = ja_new(0)
  js_drop(1)
  ja_push(r, f)
  ja_push(r, jint(w_))
  ja_push(r, jgl(JR_MODS))
  ret r
endfn

; $dom.importer(f): f is what import(..) calls in a script that is no module
fn jl_pimporter t:i64 a:i64 n:i64 -> i64
  jgs(JR_IMPORT, jarg(a, n, 0))
  ret JV_UNDEF
endfn

; the attributes' names of an element
fn jl_nnames t:i64 a:i64 n:i64 -> i64
  o = jarg(a, n, 0)
  r = ja_new(0)
  if jw_at(o) == 0
    ret r
  end
  l = jw(o, JW_DATA)
  oc_ = 0
  if jw_type(o) != JW_ELEMENT
    oc_ = 1
  end
  if oc_ == 0
    if (l >> 48) != JT_OBJ
      oc_ = 1
    end
  end
  if oc_ != 0
    ret r
  end
  m = ja_len(l)
  i = 0
  while i < m
    ja_push(r, jl_get(l, i))
    i += 2
  end
  ret r
endfn

; what is printed for whoever writes pages: the values one after the other. how: 0 said, 1 a warning, 2 an error
fn jl_conlog how:i64 t:i64 a:i64 n:i64 -> i64
  s = jgl(JR_EMPTY)
  for i 0 n
    if i != 0
      s = js_cat(s, ja(JA_space))
    end
    v = js_st(a + i)
    if (v >> 48) == JT_SYM
      v = js_symshow(v)
    else
      if (v >> 48) == JT_OBJ
        if jv_cls(v) != JC_ERROR
          if js_callable(v) == 0
            if jv_cls(v) < JC_NODE
              w = js_plainshow(v)
              if w != JV_UNDEF
                v = w
              end
            end
          end
        end
      end
    end
    v = js_str(v)
    if v == JV_EXC
      jgs(JG_EXC, JV_UNDEF)
      v = jgl(JR_EMPTY)
    end
    s = js_cat(s, v)
    js_push(s)
  end
  js_drop(n)
  ph_log(how, s)
  ret JV_UNDEF
endfn

; an object as JSON, JV_UNDEF when it has no such form
fn js_plainshow v:i64 -> i64
  js_push(v)
  r = jl_jtext(JV_UNDEF, jgl(JG_SP) - 1, 1)
  js_drop(1)
  if r == JV_EXC
    jgs(JG_EXC, JV_UNDEF)
    ret JV_UNDEF
  end
  ret r
endfn

fn jl_conassert t:i64 a:i64 n:i64 -> i64
  if js_true(jarg(a, n, 0)) != 0
    ret JV_UNDEF
  end
  ret jl_conlog(2, t, a + 1, jmax(n - 1, 0))
endfn

; $dom.log(how, text): 2 an error, 3 what alert() says
fn jl_plog t:i64 a:i64 n:i64 -> i64
  ph_log(jarg_int(a, n, 0, 0), jarg(a, n, 1))
  ret JV_UNDEF
endfn

fn jl_prandom t:i64 a:i64 n:i64 -> i64
  ret jint(ph_random() & 255)
endfn

; bytes b[0, n) as a Uint8Array
fn pj_bytes b:buf -> i64
  n = len(b)
  q = jy_buf(n)
  if jgl(JG_DEAD) != 0
    ret JV_UNDEF
  end
  o = jy_new(1, q, 0, n)
  h = static JH
  p = jy_at(jp(o), 0)
  for i 0 n
    h[p + i] = b[i]
  end
  ret o
endfn
