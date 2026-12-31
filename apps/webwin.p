; apps/webwin.p: between the scripts of a page (apps/webjs.p) and the browser around them (apps/web.p): when they get their turns, what they ask
; of the network, the page they want to go to, what a site keeps, the questions alert() and its like put to the person, and the
; clicks and keys that go to them. Only the browser's window has it: the tests' Linux programs bring functions of their own.
; WW: 0 where a script wants to go (0 nowhere, 1 a link, 2 instead of this page, 3 a form that sends its fields, 4 a new tab, 10 steps back
; or on), 1 how many steps, 2 the clock when the system's was 0, in ms, 3 how far down the scripts know the page to be, 4 1 while the network
; fetches for a script, 5 random bytes left in WWR, 6 whether the scripts' memory is there (0 not asked, 1 yes, 2 no), 7 1 when the page may
; name pictures nobody asked for, 8 how often that request was sent on, 9 1 when it became a GET on the way, 10 the length of its address,
; 11 where the pointer was, 12 1 while a question waits, 13 which kind, 14 its answer (0 none yet, 1 no, 2 yes), 15 bytes of its text,
; 16 of what was typed, 17 1 until the first key there, 18 bytes in use in WWK, 19 the window
static WW 256
static WWR 1024
; the address the network fetches for a script, as far as it has been sent on
static WWU 4096
static WWT 4096
static WWI 512
static WWE 256
; what the sites keep (localStorage, sessionStorage), as long as the browser runs: pieces of a length, a site's number, which store, how many
; bytes, and those
const WWK_MAX 4194304
static WWK 4194304
; what the page's scripts said with console.log and its like, and what stopped them: lines, the oldest dropped; how many bytes, and those
const WWL_MAX 16000
static WWL 16384
const WWK_ONE 1048576
const JR_GOURL 68
const JR_GOBODY 69
const JR_NETQ 70
; words of a row of what waits for the network: 0 a script's request, 1 a style sheet; the request's number or the element; method,
; address, lines, body, and whose cookies go along (apps/page3.js, ask)
const WQ_W 7

fn ww k:i64 -> i64
  t = static WW
  ret t.u64[k]
endfn

fn wws k:i64 v:i64
  t = static WW
  t.u64[k] = v
endfn

; ---------------------------------------------------------------- time and chance
fn ww_ticks -> i64
  r = syscall 6
  ret r * 10
endfn

fn jx_now -> i64
  ret ww_ticks() + ww(2)
endfn

; the date a site's answer gave, bytes a to z of WSRC ("Wed, 21 Oct 2026 07:28:00 GMT"): from there on the clock is right to the second
fn ww_date a:i64 z:i64
  while a < z
    if sb(a) == 44
      break
    end
    a += 1
  end
  if a + 22 > z
    ret
  end
  d = ww_two(a + 2)
  y = ww_two(a + 9) * 100 + ww_two(a + 11)
  m = ck_month(w_lower(sb(a + 5)) | (w_lower(sb(a + 6)) << 8) | (w_lower(sb(a + 7)) << 16))
  oc_ = 0
  if m == 0
    oc_ = 1
  end
  if oc_ == 0
    if y < 1970
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  s = ww_two(a + 14) * 3600 + ww_two(a + 17) * 60 + ww_two(a + 20)
  wws(2, (ww_days(y, m, d) * 86400 + s) * 1000 - ww_ticks())
endfn

fn ww_two a:i64 -> i64
  ret (sb(a) - 48) * 10 + sb(a + 1) - 48
endfn

; days from 1 January 1970
fn ww_days y:i64 m:i64 d:i64 -> i64
  if m <= 2
    y = y - 1
    m = m + 12
  end
  ret y * 365 + y / 4 - y / 100 + y / 400 + (153 * (m - 3) + 2) / 5 + d - 719469
endfn

; without an answer that says it: the desktop's own day and minute
fn ww_clock
  if ww(2) != 0
    ret
  end
  d = env(6)
  if d == 0
    ret
  end
  hm = env(5) - 1
  wws(2, ((d - 1) * 1440 + hm / 100 * 60 + hm % 100) * 60000 - ww_ticks())
endfn

fn ph_random -> i64
  t = static WWR
  if ww(5) == 0
    n = page_random(t)
    wws(5, 1024)
  end
  k = ww(5) - 1
  wws(5, k)
  c = t[k]
  t[k] = 0
  ret c
endfn

fn jx_seed
  g = static JSEED
  for i 0 16
    g[i] = ph_random()
  end
  g.u64[0] = g.u64[0] | 1
endfn

; ---------------------------------------------------------------- memory
; the scripts' memory is not part of what the program is started with: it comes with the first page that has any. 1 when it is there
fn ww_room -> i64
  if ww(6) != 0
    ret ww(6) & 1
  end
  s = static JROOM
  e = static JROOMZ
  n = 1
  while n > 0
    n = syscall 4096 s e
    if n < 0
      wws(6, 2)
      ret 0
    end
  end
  wws(6, 1)
  ret 1
endfn

; pages with many boxes in each other, and scripts, need more stack than a program is started with: the browser asks once, when it opens (one
; page that is there already stands for the memory the call is about)
fn ww_stack
  s = static WW
  n = 1
  while n > 0
    n = syscall 4096 s s
  end
endfn

; the page that was just read has scripts: they are made ready
fn ww_begin
  if ww_room() == 0
    ret
  end
  ww_clock()
  pj_set(2, 1)
  pj_set(3, (wmax(bg(B_VW), 120) << 32) | wmax(bg(B_VH), 20))
  pj_begin()
  wws(0, 0)
  wws(3, 0)
  wws(4, 0)
  wws(7, 0)
  pj_sync()
endfn

; the page goes: nothing of its scripts runs from here on
fn ww_stop
  if ww(6) != 1
    ret
  end
  pj_stop()
  wg_set(G_BEHIND, 0)
  wws(0, 0)
  wws(4, 0)
  wws(7, 0)
endfn

; a line of the page's console: how 0 to 4 as the script said it, 5 an error nothing caught
fn ww_say how:i64 v:i64
  i = 0
  l = static WWL
  b = static WWT
  jgs(JG_EXC, JV_UNDEF)
  v = js_str(v)
  n = 0
  if (v >> 48) == JT_STR
    n = js_bytes(js_sub(v, 0, jmin(js_len(v), 900)), b)
  end
  jgs(JG_EXC, JV_UNDEF)
  at = l.u64[0]
  if at + n + 2 > WWL_MAX
    k = WWL_MAX / 2
    while k < at
      if l[8 + k] == 10
        break
      end
      k += 1
    end
    k = jmin(k + 1, at)
    at -= k
    for i 0 at
      l[8 + i] = l[8 + k + i]
    end
  end
  l[8 + at] = 48 + how
  for i 0 n
    c = b[i]
    if c < 32
      c = 32
    end
    l[9 + at + i] = c
  end
  l[9 + at + n] = 10
  l.u64[0] = at + n + 2
endfn

fn ph_word v:i64
  ww_say(5, v)
endfn

; the scripts were stopped for good: 1 they took too long, 2 there was no memory left (a line of its own kind, without words)
fn ph_dead k:i64
  l = static WWL
  at = l.u64[0]
  if at + 3 <= WWL_MAX
    l[8 + at] = 54
    l[9 + at] = 48 + k
    l[10 + at] = 10
    l.u64[0] = at + 3
  end
  wws(4, 0)
endfn

fn ph_log how:i64 v:i64
  ww_say(how, v)
endfn

fn ph_down -> i64
  ret bg(B_SY)
endfn

fn ph_keys o:i64
  ww_field(o)
endfn

; ---------------------------------------------------------------- addresses
; a string of a script into b, at most its length; returns how many bytes
fn ww_put v:i64 b:buf -> i64
  ret js_bytes(js_str(v), b)
endfn

fn jl_purl t:i64 a:i64 n:i64 -> i64
  u = static BRU
  m = bg(B_ULEN)
  s = slice u 0 m
  ret js_utf(s, m)
endfn

; the page the person came from: all of its address on the same site, else the site alone
fn jl_pfrom t:i64 a:i64 n:i64 -> i64
  b = static BRI
  m = bg(B_ILEN)
  if m < 9
    ret jgl(JR_EMPTY)
  end
  s = slice b 0 m
  u = static BRU
  k = bg(B_ULEN)
  o = slice u 0 k
  if ck_same(s, o) == 0
    m = ck_org(s)
  end
  s = slice b 0 m
  ret js_utf(s, m)
endfn

; $dom.shown(address, how): the page's address is another one now, without a request (0 instead of the last, 1 one more, 2 a step among them)
fn jl_pshown t:i64 a:i64 n:i64 -> i64
  b = static BRT
  o = slice b 0 2040
  m = ww_put(jarg(a, n, 0), o)
  if m < 9
    ret JV_UNDEF
  end
  u = static BRU
  for i 0 m
    u[i] = b[i]
  end
  bg_set(B_ULEN, m)
  ww_step(m)
  if bg(B_FOCUS) == 0
    br_edit_is_url()
  end
  if jarg_int(a, n, 1, 0) == 1
    if bg(B_PRIV) == 0
      sh_add(1)
    end
  end
  ret JV_UNDEF
endfn

; the step of the list of pages one stands on is the address in BRU
fn ww_step m:i64
  p = bg(B_HPOS)
  oc_ = 0
  if p < 0
    oc_ = 1
  end
  if oc_ == 0
    if m > 2040
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  h = static BRH
  u = static BRU
  h.u64[p * 256] = m
  for i 0 m
    h[p * 2048 + 8 + i] = u[i]
  end
endfn

fn jl_pgo t:i64 a:i64 n:i64 -> i64
  jgs(JR_GOURL, jarg(a, n, 0))
  jgs(JR_GOBODY, jarg(a, n, 2))
  k = jarg_int(a, n, 1, 0)
  wws(0, k + 1)
  ret JV_UNDEF
endfn

fn jl_pback t:i64 a:i64 n:i64 -> i64
  wws(0, 10)
  wws(1, jarg_int(a, n, 0, 0))
  ret JV_UNDEF
endfn

; after a turn of the scripts: where they want to go
fn ww_after
  k = ww(0)
  oc_ = 0
  if k == 0
    oc_ = 1
  end
  if oc_ == 0
    if pj(4) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  wws(0, 0)
  if k == 10
    br_step(ww(1))
    ret
  end
  t = static BRT
  s = slice t 0 3000
  m = ww_put(jgl(JR_GOURL), s)
  un = bg(B_ULEN)
  u = static BRU
  b = slice u 0 un
  n = br_resolve(b, m)
  if n < 9
    ret
  end
  f = br_frag(n)
  if k == 3
    d = static BRB
    w = slice d 0 BR_FMAX
    m = js_len(js_str(jgl(JR_GOBODY)))
    if m > BR_FMAX - 8
      br_fail(5)
      ret
    end
    bg_set(B_PLEN, ww_put(jgl(JR_GOBODY), w))
    bg_set(B_FRAG, f)
    bg_set(B_BY, 2)
    br_go(n, 1)
    ret
  end
  if k == 4
    r = br_apart(n, f)
    ret
  end
  bg_set(B_FRAG, f)
  bg_set(B_BY, 1)
  br_go(n, 2 - k)
  if k == 2
    if bg(B_NOHIST) != 0
      ; the page that comes takes this one's place in the list
      q = static BRQ
      p = bg(B_HPOS)
      if p >= 0
        if n <= 2040
          h = static BRH
          h.u64[p * 256] = n
          for i 0 n
            h[p * 2048 + 8 + i] = q[i]
          end
        end
      end
    end
  end
endfn

; ---------------------------------------------------------------- what a site keeps
; the piece of this page's site in store k (0 local, 1 session), -1 when there is none
fn ww_kept k:i64 -> i64
  b = static WWK
  h = ww_site()
  k = ww_store(k)
  p = 0
  e = ww(18)
  while p < e
    if b.u64[p / 8 + 1] == h
      if b.u64[p / 8 + 2] == k
        ret p
      end
    end
    p += b.u64[p / 8]
  end
  ret 0 - 1
endfn

fn ww_site -> i64
  u = static BRU
  n = bg(B_ULEN)
  s = slice u 0 n
  ret ww_hash(u, ck_org(s))
endfn

fn ww_hash u:buf n:i64 -> i64
  h = 0xcbf29ce484222325
  for i 0 n
    h = (h ^ w_lower(u[i])) * 0x100000001b3
  end
  ret h
endfn

; private tabs have stores of their own, and a session's store is its tab's
fn ww_store k:i64 -> i64
  r = bg(B_PRIV) * 2 + k
  if k != 0
    r = r | ((tb(TB_ORD + tb(TB_CUR)) + 1) << 8)
  end
  ret r
endfn

fn ww_drop p:i64
  b = static WWK
  n = b.u64[p / 8] / 8
  e = ww(18) / 8 - n
  a1_ = p / 8
  for i a1_ e
    b.u64[i] = b.u64[i + n]
  end
  wws(18, e * 8)
endfn

; with the last private tab goes what its sites kept; with a tab (its place in TBI) the stores of its session. which: 0, or that place + 1
fn ww_forget which:i64
  b = static WWK
  p = 0
  while p < ww(18)
    k = b.u64[p / 8 + 2]
    gone = 0
    if which == 0
      if k & 2 != 0
        gone = 1
      end
    end
    if which != 0
      if k >> 8 == which
        gone = 1
      end
    end
    if gone != 0
      ww_drop(p)
    else
      p += b.u64[p / 8]
    end
  end
endfn

; $dom.keep(k): the store's text, undefined for none; $dom.keep(k, text): it is this now, false when there is no room for so much
fn jl_pkeep t:i64 a:i64 n:i64 -> i64
  b = static WWK
  k = jarg_int(a, n, 0, 0) & 1
  p = ww_kept(k)
  if n < 2
    if p < 0
      ret JV_UNDEF
    end
    m = b.u64[p / 8 + 3]
    a1_ = p + 32
    s = slice b a1_ m
    ret js_utf(s, m)
  end
  v = js_str(jarg(a, n, 1))
  most = js_len(v) * 3 + 48
  if js_len(v) > WWK_ONE
    ret JV_FALSE
  end
  if p >= 0
    ww_drop(p)
  end
  ; the oldest give way
  loop
    if ww(18) + most <= WWK_MAX
      break
    end
    if ww(18) <= 0
      break
    end
    ww_drop(0)
  end
  p = ww(18)
  a2_ = p + 32
  s = slice b a2_ most
  m = js_bytes(v, s)
  b.u64[p / 8] = (m + 47) & (0 - 8)
  b.u64[p / 8 + 1] = ww_site()
  b.u64[p / 8 + 2] = ww_store(k)
  b.u64[p / 8 + 3] = m
  wws(18, p + b.u64[p / 8])
  sk_stored(b.u64[p / 8 + 2])
  ret JV_TRUE
endfn

; document.cookie: the site's cookies but those it keeps from its scripts; one more
fn jl_pcookie t:i64 a:i64 n:i64 -> i64
  u = static BRU
  m = bg(B_ULEN)
  s = slice u 0 m
  ck_jar(bg(B_PRIV))
  if n == 0
    m = ck_line(s, 8)
    l = static CKL
    o = slice l 0 m
    ret js_utf(o, m)
  end
  ; the jar reads from WSRC: the line goes behind the page
  at = WSRC_MAX - 8192
  old = wg(G_SRCN)
  if old > at
    ret JV_UNDEF
  end
  w = static WSRC
  o = slice w at 8000
  k = ww_put(jarg(a, n, 0), o)
  wg_set(G_SRCN, at + k)
  r = ck_set(at, at + k, s, 0 - 1)
  wg_set(G_SRCN, old)
  ret JV_UNDEF
endfn

fn jl_pscroll t:i64 a:i64 n:i64 -> i64
  y = jarg_int(a, n, 0, 0)
  z = wg(G_ZM)
  if z != 0
    y = y * z / 100
  end
  y = wmin(y, wg(G_DOCH) - (pj(3) & 0xffffffff))
  bg_set(B_SY, wmax(y, 0))
  wws(3, bg(B_SY))
  ret JV_UNDEF
endfn

; $dom.loading(): whether style sheets or pictures of the page are still to come
fn jl_ploading t:i64 a:i64 n:i64 -> i64
  if bg(B_XLOAD) != 0
    ret JV_TRUE
  end
  ret JV_FALSE
endfn

fn jl_pcopy t:i64 a:i64 n:i64 -> i64
  b = static BRB
  o = slice b 0 16384
  m = ww_put(jarg(a, n, 0), o)
  s = slice b 0 m
  clip_set(s)
  ret JV_UNDEF
endfn

; ---------------------------------------------------------------- the field that has the keys
fn jl_pcaret t:i64 a:i64 n:i64 -> i64
  ww_field(jarg(a, n, 0))
  ret JV_UNDEF
endfn

; what stands in field o, which has the keys, and where its caret is, is what the window draws in it (WFV, apps/webfld.p)
fn ww_field o:i64
  k = pj_node(o)
  oc_ = 0
  if k == 0
    oc_ = 1
  end
  if oc_ == 0
    if k != wg(G_FOCUSN)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  if wv_typed(k) == 0
    ret
  end
  js_push(o)
  v = js_get(o, ja(JA_value))
  if (v >> 48) != JT_STR
    js_drop(1)
    ret
  end
  js_push(v)
  c = js_get(o, ja(JA_selectionEnd))
  b = js_get(o, ja(JA_selectionStart))
  js_drop(2)
  m = jmin(js_len(v), WFV_MAX - 64)
  e = m
  if (c >> 48) == JT_INT
    e = jmin(jival(c), m)
  end
  a = e
  if (b >> 48) == JT_INT
    a = jmin(jival(b), e)
  end
  wg_set(G_FVN, 0)
  wg_set(G_FVT, 0)
  r = wv_row(k)
  if r < 0
    ret
  end
  if wv_make(r, 0, wv_len(r), m) == 0
    ret
  end
  f = static WFV
  q = wv_get(r, 2)
  p = js_flat(v)
  for i 0 m
    c = js_ch(p, i)
    if c != 10
      oc_ = 0
      if c > 126
        oc_ = 1
      end
      if oc_ == 0
        if c < 32
          oc_ = 1
        end
      end
      if oc_ != 0
        c = wc_map(c)
        oc_ = 0
        if c > 254
          oc_ = 1
        end
        if oc_ == 0
          if c < 32
            oc_ = 1
          end
        end
        if oc_ != 0
          c = 63
        end
      end
    end
    f[q + i] = c
  end
  wg_set(G_BEHIND, m - e)
  wg_set(G_SELB, m - a)
endfn

; $dom.pop(list): it opens under its field
fn jl_ppop t:i64 a:i64 n:i64 -> i64
  k = pj_node(jarg(a, n, 0))
  if k != 0
    if k == wg(G_FOCUSN)
      wv_open(k)
    end
  end
  ret JV_UNDEF
endfn

; $dom.spot(field, x, y): the place in its text under a press; in a list the number of the row; -1 for none
fn jl_pspot t:i64 a:i64 n:i64 -> i64
  k = pj_node(jarg(a, n, 0))
  if k == 0
    ret jint(0 - 1)
  end
  x = ws_zoom(jarg_int(a, n, 1, 0)) + 1
  y = ws_zoom(jarg_int(a, n, 2, 0)) + TITLEH + BR_TOOL
  if nd(k, N_TAG) == TG_SELECT
    ret jint(br_row_at(k, y - TITLEH - BR_TOOL + bg(B_SY) - br_field_y(k)))
  end
  if wv_typed(k) == 0
    ret jint(0 - 1)
  end
  ret jint(br_spot(k, x, y))
endfn

; $dom.line(field, how): the caret's way up, down, to the start or the end of its line
fn jl_pline t:i64 a:i64 n:i64 -> i64
  k = pj_node(jarg(a, n, 0))
  oc_ = 0
  if k == 0
    oc_ = 1
  end
  if oc_ == 0
    if k != wg(G_FOCUSN)
      oc_ = 1
    end
  end
  if oc_ != 0
    ret JV_INT0
  end
  if wv_typed(k) == 0
    ret JV_INT0
  end
  ww_field(jarg(a, n, 0))
  r = wv_row(k)
  if r < 0
    ret JV_INT0
  end
  ret jint(wv_go(k, r, jarg_int(a, n, 1, 0)))
endfn

; $dom.clip(): what was copied last
fn jl_pclip t:i64 a:i64 n:i64 -> i64
  c = static CLIP
  ret js_utf(c, clip_len())
endfn

; the person chose row k of list n
fn ww_chosen n:i64 k:i64
  js_push(pj_obj(n))
  js_push(jint(k))
  r = pj_call(JA_picked, 2)
  ww_soon()
endfn

; ---------------------------------------------------------------- the network
fn ww_queue -> i64
  l = jgl(JR_NETQ)
  if (l >> 48) != JT_OBJ
    l = ja_new(0)
    jgs(JR_NETQ, l)
  end
  ret l
endfn

fn jl_psheet t:i64 a:i64 n:i64 -> i64
  l = ww_queue()
  ja_push(l, jint(1))
  ja_push(l, jarg(a, n, 0))
  ja_push(l, JV_UNDEF)
  ja_push(l, jarg(a, n, 1))
  ja_push(l, JV_UNDEF)
  ja_push(l, JV_UNDEF)
  ja_push(l, JV_INT0)
  ret JV_UNDEF
endfn

; $dom.ask(number, method, address, lines, body, how): true when it will be sent
fn jl_pask t:i64 a:i64 n:i64 -> i64
  l = ww_queue()
  if ja_len(l) >= 128 * WQ_W
    ret JV_FALSE
  end
  ja_push(l, JV_INT0)
  for i 0 6
    ja_push(l, jarg(a, n, i))
  end
  ret JV_TRUE
endfn

; the row in front is done with
fn ww_shift
  l = ww_queue()
  n = ja_len(l)
  for i WQ_W n
    r = jl_set(l, i - WQ_W, jl_get(l, i))
  end
  r = ja_setlen(l, jint(n - WQ_W))
  wws(4, 0)
  wws(8, 0)
  wws(9, 0)
  wws(10, 0)
endfn

; the network is asked for the next thing a script waits for. 1 when there is one, even when the network is still busy with another
fn ww_net -> i64
  if pj(0) == 0
    ret 0
  end
  if ww(4) != 0
    ret 1
  end
  l = ww_queue()
  if ja_len(l) == 0
    ret 0
  end
  r = ww_send(l)
  if r > 0
    wws(4, 1)
  end
  if r < 0
    ww_fail()
  end
  ret 1
endfn

; row 0 of l is sent: 1 when the desktop took it, 0 when the network is busy, -1 when it cannot be sent
fn ww_send l:i64 -> i64
  w = static WWU
  if ww(10) == 0
    s = slice w 0 3000
    wws(10, ww_put(jl_get(l, 3), s))
  end
  un = ww(10)
  u = slice w 0 un
  t = static WWT
  one = slice t 0 1
  if page_add(0, one) == 0
    ret 0
  end
  sheet = jl_get(l, 0) & 1
  how = 3
  if sheet == 0
    if (jl_get(l, 6) >> 48) == JT_INT
      how = jival(jl_get(l, 6))
    end
  end
  p = static BRU
  pn = bg(B_ULEN)
  page = slice p 0 pn
  same = ck_same(page, u)
  ; whose cookies: a file of the page's own (3) carries them on its own site only, another site's when the script asks for it (1) and
  ; that site lets its cookies go with other sites' requests, never with 2
  m = 0
  ck_jar(bg(B_PRIV))
  if how != 2
    from = 0
    if same == 0
      from = 2
    end
    oc_ = 0
    if same != 0
      oc_ = 1
    end
    if oc_ == 0
      if how != 3
        oc_ = 1
      end
    end
    if oc_ != 0
      m = br_line(u, from)
    end
  end
  if m < 0
    ret 0 - 1
  end
  if how == 3
    ret ww_ask(u)
  end
  s = slice t 0 16
  k = ww_put(jl_get(l, 2), s)
  get = 0
  if ww(9) != 0
    get = 1
  end
  if get != 0
    t.u32[0] = 0x544547
    k = 3
  end
  if k == 3
    if t[0] == 71
      get = 1
    end
  end
  if k == 4
    if t[0] == 72
      get = 1
    end
  end
  s = slice t 0 k
  if page_add(4, s) == 0
    ret 0 - 1
  end
  ; where it comes from: to another site, and with everything that changes something
  far = 1
  a = ck_org(page)
  if a == ck_org(u)
    far = 0
    for i 0 a
      if p[i] != w[i]
        far = 1
      end
    end
  end
  oc_ = 0
  if far != 0
    oc_ = 1
  end
  if oc_ == 0
    if get == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    s = slice p 0 a
    if page_add(2, s) == 0
      ret 0 - 1
    end
  end
  ; its lines, one after the other
  v = js_str(jl_get(l, 4))
  a = 0
  m = js_len(v)
  q = js_flat(v)
  while a < m
    k = 0
    while a < m
      c = js_ch(q, a)
      a += 1
      if c == 10
        break
      end
      if c > 126
        c = 63
      end
      if c != 13
        if k < 4000
          t[k] = c
          k += 1
        end
      end
    end
    skip = 0
    if ww(9) != 0
      if t.u64[0] == 0x2d746e65746e6f63
        skip = 1
      end
    end
    if k > 0
      if skip == 0
        s = slice t 0 k
        r = page_add(5, s)
      end
    end
  end
  v = jl_get(l, 5)
  if ww(9) == 0
    if (v >> 48) == JT_OBJ
      m = ww_bytes(v)
      if m > 262144
        ret 0 - 1
      end
      h = static JH
      o = jy_at(jp(v), 0)
      a = 0
      while a < m
        k = wmin(m - a, 4000)
        a1_ = o + a
        s = slice h a1_ k
        if page_add(6, s) == 0
          ret 0 - 1
        end
        a += k
      end
    end
  end
  ret ww_ask(u)
endfn

; the site may pack its answer for the way (apps/gz.p): one line of the request says so
fn ww_packed -> i64
  t = static WWE
  t.u64[8] = 0x652d747065636361
  t.u64[9] = 0x3a676e69646f636e
  t.u64[10] = 0x70697a6720
  s = slice t 64 21
  ret page_add(5, s)
endfn

fn ww_ask u:buf -> i64
  if ww_packed() == 0
    ret 0 - 1
  end
  if page_ask(u) == 0
    ret 0 - 1
  end
  l = ww_queue()
  s = static WWE
  s.u64[8] = 0x544547
  if ja_len(l) != 0
    if ww(9) == 0
      if (jl_get(l, 2) >> 48) == JT_STR
        if js_len(jl_get(l, 2)) < 9
          s.u64[8] = 0
          o = slice s 64 9
          n = ww_put(jl_get(l, 2), o)
        end
      end
    end
  end
  wk_ask(u, s.u64[8])
  ret 1
endfn

; how many bytes a Uint8Array has
fn ww_bytes v:i64 -> i64
  r = js_get(v, ja(JA_length))
  if (r >> 48) != JT_INT
    ret 0
  end
  ret jival(r)
endfn

; what waited in front hears that nothing came
fn ww_fail
  l = ww_queue()
  kind = jl_get(l, 0) & 1
  js_push(jl_get(l, 1))
  ww_shift()
  if kind != 0
    js_push(JV_FALSE)
    r = pj_call(JA_sheet, 2)
  else
    js_push(JV_INT0)
    js_push(jgl(JR_EMPTY))
    r = pj_call(JA_answer, 3)
  end
  pj_soon()
endfn

; the network is done with what a script asked for
fn ww_done code:i64
  k = 0
  if pj(0) == 0
    wws(4, 0)
    ret
  end
  l = ww_queue()
  if ja_len(l) == 0
    wws(4, 0)
    ret
  end
  b = static JSB
  a1_ = JSB_MAX - 64
  s = slice b 0 a1_
  sz = 0
  if code == 0
    if page_size() <= JSB_MAX - 64
      sz = br_read(s, page_size())
    end
  end
  if sz < 12
    ww_fail()
    ret
  end
  status = (b[9] - 48) * 100 + (b[10] - 48) * 10 + b[11] - 48
  kind = jl_get(l, 0) & 1
  un = ww(10)
  w = static WWU
  u = slice w 0 un
  ; the lines in front of the body
  b0 = 0 - 1
  chunked = 0
  packed = 0
  to = 0
  ton = 0
  i = 0
  first = 0
  while i < sz
    e = i
    while e < sz
      if b[e] == 10
        break
      end
      e += 1
    end
    z = e
    if z > i
      if b[z - 1] == 13
        z = z - 1
      end
    end
    if z == i
      b0 = e + 1
      break
    end
    c = i
    h = 0xcbf29ce484222325
    while c < z
      if b[c] == 58
        break
      end
      h = (h ^ w_lower(b[c])) * 0x100000001b3
      c += 1
    end
    c += 1
    while c < z
      if b[c] != 32
        break
      end
      c += 1
    end
    if h == HH_TRANSFER_ENCODING
      if c < z
        if w_lower(b[c]) == 99
          chunked = 1
        end
      end
    end
    if h == HH_LOCATION
      to = c
      ton = z - c
    end
    if h == HH_CONTENT_ENCODING
      if c < z
        if w_lower(b[c]) == 103
          packed = 1
        end
      end
    end
    i = e + 1
  end
  if b0 < 0
    ww_fail()
    ret
  end
  how = 3
  if kind == 0
    if (jl_get(l, 6) >> 48) == JT_INT
      how = jival(jl_get(l, 6))
    end
  end
  if how < 2
    ; its cookies: the jar reads from WSRC, so its lines go behind the page for a moment
    at = WSRC_MAX - 65536
    old = wg(G_SRCN)
    if old <= at
      if b0 <= 65536
        src = static WSRC
        for k 0 b0
          src[at + k] = b[k]
        end
        wg_set(G_SRCN, at + b0)
        br_cookies(at, at + b0, u, 0)
        wg_set(G_SRCN, old)
      end
    end
  end
  if status >= 301
    if status <= 308
      if status != 304
        if ton > 0
          ; sent on
          if ww(8) >= 10
            ww_fail()
            ret
          end
          wws(8, ww(8) + 1)
          t = static BRT
          m = wmin(ton, 3000)
          for k 0 m
            t[k] = b[to + k]
          end
          m = br_resolve(u, m)
          if m < 9
            ww_fail()
            ret
          end
          o = static BRO
          n = 0
          while n < m
            if o[n] == 35
              break
            end
            w[n] = o[n]
            n += 1
          end
          wws(10, n)
          if status == 303
            wws(9, 1)
          end
          if status < 303
            if js_len(js_str(jl_get(l, 2))) == 4
              wws(9, 1)
            end
          end
          wws(4, 0)
          r = ww_net()
          ret
        end
      end
    end
  end
  n = sz - b0
  body = slice b b0 n
  if chunked != 0
    n = br_dechunk(body)
  end
  if packed != 0
    a2_ = JSB_MAX - 64 - b0
    body = slice b b0 a2_
    n = gz_plain(body, n)
    if n < 0
      ww_fail()
      ret
    end
  end
  body = slice b b0 n
  e = jl_get(l, 1)
  js_push(e)
  if kind != 0
    ok = JV_FALSE
    if status == 200
      if ww_sheet(body, u) != 0
        ok = JV_TRUE
      end
    end
    ww_shift()
    js_push(ok)
    r = pj_call(JA_sheet, 2)
    pj_soon()
    ret
  end
  js_push(jint(status))
  s = slice b 0 b0
  js_push(js_utf(s, b0))
  js_push(pj_bytes(body))
  js_push(js_utf(u, un))
  ww_shift()
  r = pj_call(JA_answer, 5)
  pj_soon()
endfn

; a style sheet s from address u joins the page's. 1 when there was room
fn ww_sheet s:buf u:buf -> i64
  i = 0
  k = wg(G_XSN)
  at = wg(G_XEND)
  n = len(s)
  un = len(u)
  oc_ = 0
  if k >= WXS_N
    oc_ = 1
  end
  if oc_ == 0
    if at + n + un + 8 > WXS_MAX
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  x = static WXS
  for i 0 n
    x[at + i] = s[i]
  end
  ; its own address behind it, as br_sheet_done writes it
  e = at + n
  x[e] = 47
  x[e + 1] = 42
  for i 0 un
    x[e + 2 + i] = u[i]
  end
  x[e + 2 + un] = 42
  x[e + 3 + un] = 47
  e = e + un + 4
  r = static WXR
  r.u64[k * 2] = at
  r.u64[k * 2 + 1] = e
  wg_set(G_XSN, k + 1)
  wg_set(G_XEND, e)
  ww_old()
  ret 1
endfn

; the page has to be laid out again
fn ww_old
  bg_set(B_LW, 0)
  pj_set(2, 1)
endfn

; ---------------------------------------------------------------- pictures
; the scripts hear which pictures have come and which will not
fn ww_told
  n = wg(G_IMN)
  for r 0 n
    if wi_get(r, 8) == 0
      if wi_get(r, 14) == 0
        if wi_get(r, 1) >= 2
          wi_set(r, 14, 1)
          k = wi_get(r, 0)
          if k != 0
            js_push(pj_obj(k))
            z = wi_get(r, 4)
            w = wi_get(r, 3)
            js_push(jint(w))
            js_push(jint(z))
            q = pj_call(JA_picture, 3)
            pj_soon()
            if pj(0) == 0
              ret
            end
            n = wmin(n, wg(G_IMN))
          end
        end
      end
    end
  end
endfn

; pictures that scripts put on the page are asked for. 1 when there are any
fn ww_pics -> i64
  if ww(7) == 0
    ret 0
  end
  wws(7, 0)
  nn = wg(G_NN)
  cnt = 0
  for n 2 nn
    if cnt < BR_XN
      if nd(n, N_KIND) == NK_EL
        if nd(n, N_TAG) == TG_IMG
          if wi_find(n) < 0
            cnt += br_pic_of(n, cnt)
          end
        end
      end
    end
  end
  if wg(G_IMN) >= WIM_N
    ; every place is taken: when many are of pictures that are gone, all begin afresh
    gone = 0
    for r 0 WIM_N
      if wi_get(r, 0) == 0
        gone += 1
      end
    end
    if gone > 40
      pw_free()
      br_rest()
      ret 1
    end
  end
  if cnt == 0
    ret 0
  end
  bg_set(B_XN, cnt)
  bg_set(B_XI, 0)
  br_sheet_next()
  ret 1
endfn

; ---------------------------------------------------------------- turns
; style sheets come before scripts: these would measure a page that is not what it will be
fn ww_waits -> i64
  if bg(B_XLOAD) == 0
    ret 0
  end
  k = static BRXK
  i = bg(B_XI)
  if i < bg(B_XN)
    if k.u64[i] == 0
      ret 1
    end
  end
  ret 0
endfn

; time has passed: the scripts' turn. 1 when the page is on its way to another
fn ww_turn -> i64
  if pj(0) == 0
    ret 0
  end
  if ww_waits() != 0
    ret 0
  end
  if bg(B_SY) != ww(3)
    wws(3, bg(B_SY))
    r = pj_call(JA_scrolled, 0)
    pj_soon()
  end
  p = env(147)
  if p != ww(11)
    if ww(12) == 0
      wws(11, p)
      y = ((p - 1) & 0xffffffff) - TITLEH - BR_TOOL
      x = (p - 1) >> 32
      if p != 0
        if y >= 0
          if x < bg(B_VW)
            js_push(pj_obj(wd_hit(x - 1, y + bg(B_SY))))
            js_push(jint(pj_unzoom(x - 1)))
            js_push(jint(pj_unzoom(y)))
            r = pj_call(JA_hover, 3)
            pj_soon()
          end
        end
      end
    end
  end
  ww_told()
  ; as many turns as fit into a moment: a page starts with many short ones
  e = ww_ticks() + 40
  for i 0 200
    if pj_tick() == 0
      break
    end
    if ww(0) != 0
      break
    end
    if ww_ticks() >= e
      break
    end
  end
  ww_after()
  if bg(B_STATE) != BS_PAGE
    ret 1
  end
  ret 0
endfn

; before the page is painted: what the scripts changed is on it
fn ww_draw
  oc_ = 0
  if pj(0) == 0
    oc_ = 1
  end
  if oc_ == 0
    if pj(4) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  if ww_waits() == 0
    pj_frame()
  end
  if jdg(6) != 0
    wws(7, 1)
  end
  pj_sync()
  ww_field(jgl(JR_FOCUS))
  if pj(2) != 0
    bg_set(B_LW, 0)
  end
endfn

; a press at (x, y) of the window, py down the page
fn ww_press x:i64 y:i64 py:i64
  js_push(pj_obj(wd_hit(x - 1, py)))
  js_push(jint(pj_unzoom(x - 1)))
  js_push(jint(pj_unzoom(y)))
  js_push(JV_INT0)
  js_push(JV_INT0)
  r = pj_call(JA_press, 5)
  ww_soon()
endfn

; something happened to the page: its scripts go on right away
fn ww_soon
  pj_soon()
  if ww(0) == 0
    r = pj_tick()
  end
  ww_after()
endfn

; a key goes to the page first. 1 when it needed it for itself
fn ww_key c:i64 mods:i64 -> i64
  v = 0
  m = 0
  if mods & 4 != 0
    m = m | 1
  end
  if mods & 8 != 0
    m = m | 2
  end
  if mods & 2 != 0
    m = m | 4
  end
  n = 0
  k = 0
  if c < 201
    if c < 13
      if c < 9
        if c == 8
          k = JA_Backspace
          n = 8
        end
      else
        if c == 9
          k = JA_Tab
          n = 9
        else
          if c == 10
            k = JA_Enter
            n = 13
          end
        end
      end
    else
      if c < 127
        if c == 13
          k = JA_Enter
          n = 13
        else
          if c == 27
            k = JA_Escape
            n = 27
          end
        end
      else
        if c == 127
          k = JA_Delete
          n = 46
        else
          if c == 200
            k = JA_ArrowLeft
            n = 37
          end
        end
      end
    end
  else
    if c < 208
      if c < 202
        if c == 201
          k = JA_ArrowRight
          n = 39
        end
      else
        if c == 202
          k = JA_ArrowUp
          n = 38
        else
          if c == 203
            k = JA_ArrowDown
            n = 40
          end
        end
      end
    else
      if c < 211
        if c == 208
          k = JA_Home
          n = 36
        else
          if c == 210
            k = JA_PageUp
            n = 33
          end
        end
      else
        if c == 211
          k = JA_PageDown
          n = 34
        else
          if c == 214
            k = JA_End
            n = 35
          end
        end
      end
    end
  end
  if k != 0
    v = ja(k)
  else
    oc_ = 0
    if c < 32
      oc_ = 1
    end
    if oc_ == 0
      if c > 126
        oc_ = 1
      end
    end
    if oc_ != 0
      ret 0
    end
    v = js_one(c)
    n = c
  end
  js_push(v)
  js_push(v)
  js_push(jint(n))
  js_push(jint(m))
  r = pj_call(JA_key, 4)
  ww_soon()
  if bg(B_STATE) != BS_PAGE
    ret 1
  end
  if r == JV_TRUE
    ret 1
  end
  ret 0
endfn

; a step back (-1) or on (1): among the addresses the page gave itself first. 1 when that was it
fn ww_back d:i64 -> i64
  oc_ = 0
  if pj(0) == 0
    oc_ = 1
  end
  if oc_ == 0
    if bg(B_STATE) != BS_PAGE
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  js_push(jint(d))
  r = pj_call(JA_back, 1)
  ww_soon()
  if r == JV_TRUE
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- what a page asks the person
; alert (0), confirm (1) and prompt (2): the script waits until the person has answered, and so does this function: it goes on hearing what happens to
; the window by itself
fn jl_psay t:i64 a:i64 n:i64 -> i64
  k = jarg_int(a, n, 0, 0)
  if ww(12) != 0
    ret JV_FALSE
  end
  ; what the script asked of the network before its question is on its way while the person thinks
  if ww(4) == 0
    if ww_waits() == 0
      l = ww_queue()
      if ja_len(l) != 0
        if ww_send(l) > 0
          wws(4, 1)
        end
      end
    end
  end
  s = static WWT
  wws(15, ww_put(jarg(a, n, 1), s))
  i = static WWI
  o = slice i 0 200
  wws(16, ww_put(jarg(a, n, 2), o))
  wws(12, 1)
  wws(13, k)
  wws(14, 0)
  wws(17, 1)
  while ww(14) == 0
    rt_draw(cw())
    ww_hear(cw())
  end
  wws(12, 0)
  if k == 0
    ret JV_UNDEF
  end
  if ww(14) == 1
    if k == 1
      ret JV_FALSE
    end
    ret JV_NULL
  end
  if k == 1
    ret JV_TRUE
  end
  a1_ = ww(16)
  o = slice i 0 a1_
  ret js_utf(o, ww(16))
endfn

; the next thing that happens to the window while a question waits
fn ww_hear win:i64
  ev = static WWE
  r = syscall 10 ev 1
  dq_stale()
  env_load()
  cw_set(win)
  while r == 1
    k = ev.u64[0]
    if k == 2
      ww_saykey(ev.u64[1])
    end
    if k == 3
      if ev.u64[1] == 40
        wws(14, 2)
      end
      if ev.u64[1] == 41
        wws(14, 1)
      end
    end
    oc_ = 0
    if k == 4
      oc_ = 1
    end
    if oc_ == 0
      if k == 8
        oc_ = 1
      end
    end
    if oc_ != 0
      ; the window closes: the program ends here, in the middle of the script
      r = syscall 0 0
    end
    r = syscall 10 ev 0
  end
  if r < 0
    r = syscall 0 2
  end
endfn

fn ww_saykey c:i64
  if c == 27
    wws(14, 1)
    ret
  end
  oc_ = 0
  if c == 13
    oc_ = 1
  end
  if oc_ == 0
    if c == 10
      oc_ = 1
    end
  end
  if oc_ != 0
    wws(14, 2)
    ret
  end
  if ww(13) != 2
    ret
  end
  oc_ = 0
  if c != 8
    if c < 32
      oc_ = 1
    end
  end
  if oc_ == 0
    if c != 8
      if c > 126
        oc_ = 1
      end
    end
  end
  if oc_ != 0
    ret
  end
  i = static WWI
  if ww(17) != 0
    wws(16, 0)
  end
  wws(17, 0)
  wws(16, uw_edit(i, ww(16), 200, c))
endfn

; the question over the page: who asks, what, and the buttons
fn ww_saydraw w:i64 h:i64
  if ww(12) == 0
    ret
  end
  bw = wmin(460, w - 24)
  s = static WWT
  n = ww(15)
  lh = wf_lh(F_BODY)
  lines = ww_lines(n, bw - 40, 0, 0)
  lines = wmin(lines, 10)
  bh = 116 + lines * lh
  if ww(13) == 2
    bh += 52
  end
  x = (w - bw) / 2
  y = TITLEH + BR_TOOL + 12
  hit(42, 0, TITLEH, w, h)
  rrect(0, TITLEH, w, h, pk(0, 0x101418, 90))
  rrect(x, y, bw, bh, pk(12, th_card(), 256))
  edged(x, y, bw, bh, 12)
  u = static BRU
  m = bg(B_ULEN)
  o = slice u 0 m
  k = ck_hend(o)
  a1_ = k - 8
  o = slice u 8 a1_
  r = dtf(F_SMALL, x + 20, y + 14, o, fit(bw - 40, th_muted()))
  r = ww_lines(n, bw - 40, x + 20, y + 42)
  yy = y + 52 + lines * lh
  if ww(13) == 2
    i = static WWI
    a2_ = ww(16)
    o = slice i 0 a2_
    tfield(x + 20, yy, bw - 40, o, 1)
    yy += 52
  end
  hot_set(1)
  btn(40, x + bw - 130, yy, 110, AT_BR_OK)
  if ww(13) != 0
    btn(41, x + bw - 250, yy, 110, AT_BR_NO)
  end
endfn

; the n bytes of WWT in lines of at most w pixels: how many, and with y they are written there
fn ww_lines n:i64 w:i64 x:i64 y:i64 -> i64
  s = static WWT
  i = 0
  lines = 0
  loop
    if i >= n
      break
    end
    if lines >= 10
      break
    end
    a = i
    cut = 0 - 1
    px = 0
    while i < n
      c = s[i]
      if c == 10
        break
      end
      px += wf_adv(F_BODY, c)
      if px > w * 4
        break
      end
      if c == 32
        cut = i
      end
      i += 1
    end
    e = i
    if i < n
      if s[i] == 10
        i += 1
      else
        if cut > a
          e = cut
          i = cut + 1
        else
          if i == a
            i += 1
            e = i
          end
        end
      end
    end
    if y != 0
      if e > a
        a1_ = e - a
        o = slice s a a1_
        r = dt(F_BODY, x, y + lines * wf_lh(F_BODY), o, th_ink())
      end
    end
    lines += 1
  end
  ret lines
endfn
