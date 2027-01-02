; apps/webtab.p: what is in the browser's tabs. The row of tabs is the desktop's (shell/tabs.p, docs/TABS.md); it names a tab by its slot.
; The page engine and the window have room for one page: the tab that is shown. A tab that is
; not shown is put aside here: its addresses, its history, what was typed into its fields, how far down it was read, the page as it
; came and its style sheets. Showing it again lays the page out from those; nothing is asked of the site but its pictures, whose
; pixels are the desktop's and are given back while no one looks at them. A tab left while its page was on its way asks for it again
; when it is shown, except for a form that was sent: that is never sent twice without the person asking.
; A tab that goes to another window goes with all of this and with the cookies of its jar, as bytes (tb_send): that window is another program.
const TB_N 32
; words of TB: the slot that is shown (-1: none, it has left), bytes of TBA in use, what the desktop was told last; word 7 is -1, so that
; the slot shown is always tb(TB_ORD + tb(TB_CUR)): from word 8 each slot has its own number
const TB_CUR 0
const TB_USED 2
const TB_TOLD 3
const TB_ORD 8
static TB 320
; TBI, 8 words each: 0 in use, 1 where its page is in TBA, 2 bytes of the page, 3 of its style sheets, 4 how many sheets, 5 how
; many typed fields, 6 the field with the keys, 7 1 when TBA has its page
static TBI 2048
; the tab's own words of the window, one after the other as tb_move goes through them
const TB_W 183552
static TBX 5873664
; the pages and sheets of the tabs put aside. When it is full, a tab is put aside without its page and asks for it again
const TBA_MAX 8388608
static TBA 8388608

fn tb k:i64 -> i64
  t = static TB
  ret t.u64[k]
endfn

fn tb_set k:i64 v:i64
  t = static TB
  t.u64[k] = v
endfn

fn ti s:i64 k:i64 -> i64
  t = static TBI
  ret t.u64[s * 8 + k]
endfn

fn ti_set s:i64 k:i64 v:i64
  t = static TBI
  t.u64[s * 8 + k] = v
endfn

fn tb_init
  t = static TBI
  for i 0 256
    t.u64[i] = 0
  end
  for i 0 TB_N
    tb_set(TB_ORD + i, i)
  end
  tb_set(TB_ORD - 1, 0 - 1)
  tb_set(TB_CUR, 0)
  tb_set(TB_USED, 0)
  ti_set(0, 0, 1)
endfn

; a between its own place and TBX at o; back 1: from there. Returns where the next one goes
fn tb_part a:buf o:i64 back:i64 -> i64
  x = static TBX
  n = len(a) >> 3
  p = o >> 3
  if back != 0
    for i 0 n
      a.u64[i] = x.u64[p + i]
    end
  else
    for i 0 n
      x.u64[p + i] = a.u64[i]
    end
  end
  ret o + n * 8
endfn

fn tb_move s:i64 back:i64
  o = s * TB_W
  a = static BR
  o = tb_part(a, o, back)
  b = static BRF
  o = tb_part(b, o, back)
  c = static WXR
  o = tb_part(c, o, back)
  d = static WFV
  o = tb_part(d, o, back)
  r = static WFX
  o = tb_part(r, o, back)
  e = static BRU
  o = tb_part(e, o, back)
  f = static BRE
  o = tb_part(f, o, back)
  g = static BRQ
  o = tb_part(g, o, back)
  h = static BRI
  o = tb_part(h, o, back)
  k = static BRH
  o = tb_part(k, o, back)
endfn

; the page of tab s leaves TBA, and what lies behind it moves up
fn tb_drop s:i64
  if ti(s, 7) == 0
    ret
  end
  a = static TBA
  at = ti(s, 1)
  n = ti(s, 2) + ti(s, 3)
  e = tb(TB_USED) - n
  for i at e
    a[i] = a[i + n]
  end
  tb_set(TB_USED, e)
  for i 0 TB_N
    if ti(i, 7) != 0
      if ti(i, 1) > at
        ti_set(i, 1, ti(i, 1) - n)
      end
    end
  end
  ti_set(s, 7, 0)
endfn

; the desktop hears the name of the tab that is shown when it changed: the page's title, else its address without https://; then the address
static TBN 256
; the tab whose sound can be heard now, -1 for none
fn tb_loud -> i64
  if mm(MM_ON) == 0
    ret 0 - 1
  end
  if mm(MM_ST) != 2
    ret 0 - 1
  end
  if mm(MM_HASSND) == 0
    ret 0 - 1
  end
  if mm(MM_MUTE) != 0
    ret 0 - 1
  end
  for s 0 TB_N
    if ti(s, 0) != 0
      if tb(TB_ORD + s) == mm(MM_TAB)
        ret s
      end
    end
  end
  ret 0 - 1
endfn

fn tb_tell
  if tb(TB_CUR) < 0
    ret
  end
  bi_tab(tb(TB_CUR))
  t = static TBN
  n = 0
  st = bg(B_STATE)
  if bg(B_OWN) != 0
    st = BS_START
  end
  u = static BRU
  un = bg(B_ULEN)
  if st != BS_PAGE
    u = static BRQ
    un = bg(B_QLEN)
  end
  if st == BS_START
    un = 0
  end
  un = wmax(un - 8, 0)
  if st == BS_PAGE
    n = wmax(wmin(wg(G_TITLEN), 64), 0)
    x = static WTX
    at = wg(G_TITLE)
    for i 0 n
      t[i] = x[at + i]
    end
  end
  if n == 0
    n = wmin(un, 64)
    for i 0 n
      t[i] = u[8 + i]
    end
  end
  if n == 0
    b = static ATB
    k = AT_BR_NEW + bg(B_PRIV)
    if bg(B_OWN) != 0
      k = AT_BR_SETT
    end
    n = atext(k)
    for i 0 n
      t[i] = b[i]
    end
  end
  bt = static BBT
  bo = tb(TB_CUR) * 72
  bt.u64[bo >> 3] = n
  for i 0 n
    bt[bo + 8 + i] = t[i]
  end
  t[n] = 0
  n += 1
  m = wmin(un, 96)
  if bg(B_OWN) != 0
    m = 0
  end
  for i 0 m
    t[n + i] = u[8 + i]
  end
  n += m
  f = bg(B_PRIV) * 8
  if st == BS_LOADING
    f = f | 4
  end
  loud = tb_loud()
  if loud == tb(TB_CUR)
    f = f | 16
  end
  if bb(23) != 0
    ; what played in another tab is over
    was = bb(23) - 1
    if was != tb(TB_CUR)
      if was != loud
        bbs(23, 0)
        bo = was * 72
        hn = bt.u64[bo >> 3]
        w = static BRT
        for i 0 hn
          w[i] = bt[bo + 8 + i]
        end
        w[hn] = 0
        hn += 1
        o = slice w 0 hn
        if ti(was, 0) != 0
          tk_say(0, was, 0, o)
        end
      end
    end
  end
  if loud >= 0
    bbs(23, loud + 1)
  end
  h = 0xcbf29ce484222325 ^ (f | tb(TB_CUR) << 8)
  for i 0 n
    h = (h ^ t[i]) * 0x100000001b3
  end
  h = h | 1
  if h == tb(TB_TOLD)
    ret
  end
  tb_set(TB_TOLD, h)
  o = slice t 0 n
  tk_say(0, tb(TB_CUR), f, o)
endfn

; which of the fields with something typed into them (the rows of WFX) are for a password, a bit each, for each tab that is put aside
static TBP 256
fn tb_secret -> i64
  r = 0
  k = wmin(wg(G_FVN), 64)
  for i 0 k
    n = wv_get(i, 0)
    if nd(n, N_TAG) == TG_INPUT
      if na_word(n, HA_TYPE) == KW_PASSWORD
        r = r | 1 << i
      end
    end
  end
  ret r
endfn
; the tab that is shown is put aside
fn tb_leave
  s = tb(TB_CUR)
  if s < 0
    ret
  end
  tb_set(TB_CUR, 0 - 1)
  sec = static TBP
  sec.u64[s] = tb_secret()
  pw_free()
  bg_set(B_XLOAD, 0)
  bg_set(B_PEND, 0)
  tb_drop(s)
  st = bg(B_STATE)
  if pj(0) != 0
    ; what its scripts made of it cannot be put aside: it is asked for again
    st = BS_ERROR
    ww_stop()
  end
  keep = 0
  if st == BS_PAGE
    keep = 1
  end
  if st == BS_START
    keep = 1
  end
  n = wg(G_SRCN)
  m = wg(G_XEND)
  at = tb(TB_USED)
  if at + n + m > TBA_MAX
    keep = 0
  end
  if keep != 0
    a = static TBA
    w = static WSRC
    for i 0 n
      a[at + i] = w[i]
    end
    x = static WXS
    k = at + n
    for i 0 m
      a[k + i] = x[i]
    end
    ti_set(s, 1, at)
    ti_set(s, 2, n)
    ti_set(s, 3, m)
    ti_set(s, 4, wg(G_XSN))
    ti_set(s, 5, wg(G_FVN) | (wg(G_FVT) << 32))
    ti_set(s, 6, wg(G_FOCUSN))
    ti_set(s, 7, 1)
    tb_set(TB_USED, k + m)
  end
  tb_move(s, 0)
endfn

; tab s is shown; what was shown before has been put aside or closed
fn tb_enter s:i64
  tb_set(TB_CUR, s)
  tb_set(TB_TOLD, 0)
  tb_move(s, 1)
  bg_set(B_LW, 0)
  st = bg(B_STATE)
  if ti(s, 7) != 0
    n = ti(s, 2)
    m = ti(s, 3)
    at = ti(s, 1)
    a = static TBA
    w = static WSRC
    for i 0 n
      w[i] = a[at + i]
    end
    if bg(B_PLAIN) != 0
      wp_plain(n)
    else
      wp_parse(n)
    end
    x = static WXS
    at += n
    for i 0 m
      x[i] = a[at + i]
    end
    wg_set(G_XSN, ti(s, 4))
    wg_set(G_XEND, m)
    wg_set(G_FVN, ti(s, 5) & 0xffffffff)
    wg_set(G_FVT, ti(s, 5) >> 32)
    wv_focus(ti(s, 6))
    tb_drop(s)
    if st == BS_PAGE
      if bg(B_PLAIN) == 0
        br_rest()
      end
    end
    ret
  end
  ; there is no page to lay out: nothing of the tab before may show
  wp_parse(0)
  if st == BS_ERROR
    ret
  end
  if st == BS_OFFER
    if bg(B_KEPT) != 0
      ret
    end
    st = BS_LOADING
  end
  if st == BS_LOADING
    if bg(B_POST) != 0
      br_fail(5)
      ret
    end
    br_send()
    ret
  end
  y = wmax(bg(B_SY), bg(B_BACKY))
  br_again(0)
  bg_set(B_BACKY, y)
endfn

fn tb_show s:i64
  if s == tb(TB_CUR)
    ret
  end
  tb_leave()
  if ti(s, 0) == 0
    tb_open(s)
    ret
  end
  tb_enter(s)
endfn

; the window's words as a new tab has them, with the browser's own first page and the keys in the address bar
fn tb_blank
  b = static BR
  vh = bg(B_VH)
  vw = bg(B_VW)
  for i 0 64
    b.u64[i] = 0
  end
  bg_set(B_VH, vh)
  bg_set(B_VW, vw)
  bg_set(B_HPOS, 0 - 1)
  br_start()
  bg_set(B_FOCUS, 1)
endfn

; an empty tab in slot s, shown
fn tb_open s:i64
  ti_set(s, 0, 1)
  ti_set(s, 7, 0)
  tb_set(TB_CUR, s)
  tb_set(TB_TOLD, 0)
  tb_blank()
endfn

; the browser opens a tab by itself, beside the one that is shown. 0 when there are as many as there can be
fn tb_new -> i64
  s = tk_new(0)
  if s < 0
    ret 0
  end
  tb_leave()
  tb_open(s)
  ret 1
endfn

; what is kept of tab s goes. It is not shown (any more)
fn tb_gone s:i64
  if mm(MM_TAB) == s
    mm_stop()
  end
  tb_drop(s)
  ti_set(s, 0, 0)
  ww_forget(s + 1)
endfn

; 1 when tab s is a private one
fn tb_priv s:i64 -> i64
  if s == tb(TB_CUR)
    ret bg(B_PRIV)
  end
  x = static TBX
  ret x.u64[s * TB_W / 8 + B_PRIV]
endfn

; with the last private tab its cookies go
fn tb_privs
  for s 0 TB_N
    if ti(s, 0) != 0
      if tb_priv(s) != 0
        ret
      end
    end
  end
  ck_forget()
  ww_forget(0)
endfn

; ---------------------------------------------------------------- a tab as bytes
; TZB: eight words (the mark, TB_W, bytes of the page and of its sheets, how many sheets, the typed fields, the field with the keys, how
; many cookies), then the tab's words and each cookie with the runs of zeros left out, then the page and the sheets. A page that is too
; big to go along is asked for again there
const TZ_MARK 0x3142415442574e
const TZ_MAX 3145728
const TZ_PAGE 1572864
const TZ_SMALL 131072
static TZB 3145728
; 0 where it is written or read, 1 1: there was no room, 2 its end
static TZW 24
; words of a from i to e, packed: how many zeros, how many words that follow, those words, again
fn tz_put a:buf i:i64 e:i64
  z = static TZB
  w = static TZW
  o = w.u64[0]
  while i < e
    n = i
    while i < e
      if a.u64[i] != 0
        break
      end
      i += 1
    end
    n = i - n
    k = i
    while i < e
      if a.u64[i] == 0
        break
      end
      i += 1
    end
    m = i - k
    if o + m + 1 > TZ_MAX / 8
      w.u64[1] = 1
      ret
    end
    z.u64[o] = n << 32 | m
    o += 1
    for j 0 m
      z.u64[o + j] = a.u64[k + j]
    end
    o += m
  end
  w.u64[0] = o
endfn
fn tz_get a:buf i:i64 e:i64
  z = static TZB
  w = static TZW
  o = w.u64[0]
  top = w.u64[2]
  while i < e
    if o >= top
      w.u64[1] = 1
      ret
    end
    n = z.u64[o] >> 32
    m = z.u64[o] & 0xffffffff
    o += 1
    if n + m > e - i
      w.u64[1] = 1
      ret
    end
    if m > top - o
      w.u64[1] = 1
      ret
    end
    if n + m == 0
      w.u64[1] = 1
      ret
    end
    for j 0 n
      a.u64[i + j] = 0
    end
    i += n
    for j 0 m
      a.u64[i + j] = z.u64[o + j]
    end
    i += m
    o += m
  end
  w.u64[0] = o
endfn
; tab s, which is put aside, into TZB: its bytes, 0 when it has no room. page 0: without the page, which is asked for again; 1 with it and
; the cookies of its jar; 2 with the page when it is a small one, and no cookies
fn tz_make s:i64 page:i64 -> i64
  z = static TZB
  w = static TZW
  w.u64[0] = 8
  w.u64[1] = 0
  x = static TBX
  a = s * TB_W / 8
  e = a + TB_W / 8
  tz_put(x, a, e)
  if w.u64[1] != 0
    ret 0
  end
  c = static CJ
  nc = 0
  if page == 1
    j = tb_priv(s)
    for i 0 CJ_N
      if cj(i, 0) != 0
        if cj(i, 6) == j
          o = w.u64[0]
          a = i * CJ_W / 8
          e = a + CJ_W / 8
          tz_put(c, a, e)
          if w.u64[1] != 0
            w.u64[1] = 0
            w.u64[0] = o
            break
          end
          nc += 1
        end
      end
    end
  end
  n = 0
  m = 0
  o = w.u64[0] * 8
  if (wmin(page, 1) & ti(s, 7)) != 0
    n = ti(s, 2)
    m = ti(s, 3)
    top = TZ_PAGE
    if page == 2
      top = TZ_SMALL
    end
    if n + m > wmin(top, TZ_MAX - o)
      n = 0 - 1
      m = 0
    end
  else
    n = 0 - 1
  end
  z.u64[0] = TZ_MARK
  z.u64[1] = TB_W
  z.u64[2] = n
  z.u64[3] = m
  z.u64[4] = ti(s, 4)
  z.u64[5] = ti(s, 5)
  z.u64[6] = ti(s, 6)
  z.u64[7] = nc
  if n < 0
    ret o
  end
  b = static TBA
  a = ti(s, 1)
  n += m
  for i 0 n
    z[o + i] = b[a + i]
  end
  ret o + n
endfn
; tab s into TZB as the desktop keeps it, for when it or the machine has been closed: what was typed into a field for a password is left
; out, and so are the cookies, which have a place of their own (apps/webkeep.p). The tab stays as it is, also the one that shows. Its
; bytes, 0 when there is nothing to keep: a private tab, or one that has only the browser's own first page
static TZS 34816
fn tz_keep s:i64 -> i64
  if ti(s, 0) == 0
    ret 0
  end
  if tb_priv(s) != 0
    ret 0
  end
  sec = static TBP
  x = static TBX
  o = s * TB_W / 8
  cur = 0
  if s == tb(TB_CUR)
    cur = 1
    sec.u64[s] = tb_secret()
    tb_move(s, 0)
    x.u64[o + B_XLOAD] = 0
    x.u64[o + B_PEND] = 0
    st = bg(B_STATE)
    n = wg(G_SRCN)
    m = wg(G_XEND)
    at = tb(TB_USED)
    ok = 1
    if pj(0) != 0
      ok = 0
    end
    if st != BS_PAGE
      ok = 0
    end
    if n + m > wmin(TZ_SMALL, TBA_MAX - at)
      ok = 0
    end
    if ok != 0
      a = static TBA
      w = static WSRC
      for i 0 n
        a[at + i] = w[i]
      end
      c = static WXS
      for i 0 m
        a[at + n + i] = c[i]
      end
      ti_set(s, 1, at)
      ti_set(s, 2, n)
      ti_set(s, 3, m)
      ti_set(s, 4, wg(G_XSN))
      ti_set(s, 5, wg(G_FVN) | (wg(G_FVT) << 32))
      ti_set(s, 6, wg(G_FOCUSN))
      ti_set(s, 7, 1)
      tb_set(TB_USED, at + n + m)
    end
  end
  r = 0
  st = x.u64[o + B_STATE]
  if st != BS_START
    r = 1
  end
  if x.u64[o + B_HN] != 0
    r = 1
  end
  if r != 0
    ; the rows and the texts of the fields, as tb_move lays them: behind BR, BRF and WXR
    f = o + (512 + 256 + 512) / 8
    k = static TZS
    for i 0 4352
      k.u64[i] = x.u64[f + i]
    end
    for i 0 64
      if (sec.u64[s] >> i) & 1 != 0
        at = f * 8 + x.u64[f + 4096 + i * 4 + 2]
        e = x.u64[f + 4096 + i * 4 + 1]
        if at + e <= (f + 4096) * 8
          for j 0 e
            x[at + j] = 0
          end
        end
        x.u64[f + 4096 + i * 4 + 1] = 0
      end
    end
    r = tz_make(s, 2)
    for i 0 4352
      x.u64[f + i] = k.u64[i]
    end
  end
  if cur != 0
    if ti(s, 7) != 0
      tb_drop(s)
    end
  end
  ret r
endfn
; the browser is about to end by itself: what is new in its tabs goes to the desktop first
fn tb_bye
  for s 0 TB_N
    t = tk_ask(0, s)
    if t >= 0
      tb_ev(10, s, t)
    end
  end
endfn
; and back into slot s; k bytes came. 0 when it is not a tab
fn tz_open s:i64 k:i64 -> i64
  z = static TZB
  w = static TZW
  if k < 64
    ret 0
  end
  if z.u64[0] != TZ_MARK
    ret 0
  end
  if z.u64[1] != TB_W
    ret 0
  end
  tb_gone(s)
  w.u64[0] = 8
  w.u64[1] = 0
  w.u64[2] = k / 8
  x = static TBX
  a = s * TB_W / 8
  e = a + TB_W / 8
  tz_get(x, a, e)
  if w.u64[1] != 0
    ret 0
  end
  ti_set(s, 0, 1)
  ; nobody said which of its fields are for passwords: none of them is kept until it has been shown
  sec = static TBP
  sec.u64[s] = 0 - 1
  nc = z.u64[7]
  for i 0 nc
    q = static TZC
    e = CJ_W / 8
    tz_get(q, 0, e)
    if w.u64[1] != 0
      ret 1
    end
    tz_cookie()
  end
  n = z.u64[2]
  m = z.u64[3]
  o = w.u64[0] * 8
  if n < 0
    ret 1
  end
  if m < 0
    ret 1
  end
  if n > k - o
    ret 1
  end
  if m > k - o - n
    ret 1
  end
  at = tb(TB_USED)
  if n + m > TBA_MAX - at
    ret 1
  end
  b = static TBA
  t = n + m
  for i 0 t
    b[at + i] = z[o + i]
  end
  ti_set(s, 1, at)
  ti_set(s, 2, n)
  ti_set(s, 3, m)
  ti_set(s, 4, z.u64[4])
  ti_set(s, 5, z.u64[5])
  ti_set(s, 6, z.u64[6])
  ti_set(s, 7, 1)
  tb_set(TB_USED, at + t)
  ret 1
endfn
; the cookie in TZC goes into the jar, in the place of the same one or into a free place
static TZC 4608
fn tz_cookie
  b = static TZC
  c = static CJ
  best = 0 - 1
  for i 0 CJ_N
    if cj(i, 0) == 0
      if best < 0
        best = i
      end
    else
      same = 1
      for k 1 4
        if cj(i, k) != b.u64[k]
          same = 0
        end
      end
      if cj(i, 6) != b.u64[6]
        same = 0
      end
      if same != 0
        same = tz_same(i, CJ_HOST, b.u64[2]) & tz_same(i, CJ_PATH, b.u64[3]) & tz_same(i, CJ_TEXT, b.u64[1])
      end
      if same != 0
        best = i
        break
      end
    end
  end
  if best < 0
    ret
  end
  for k 0 576
    c.u64[best * 576 + k] = b.u64[k]
  end
endfn
fn tz_same i:i64 at:i64 n:i64 -> i64
  b = static TZC
  c = static CJ
  o = i * CJ_W + at
  n = wmin(n, CJ_W - at)
  for k 0 n
    if c[o + k] != b[at + k]
      ret 0
    end
  end
  ret 1
endfn

; n bytes of TZB to the desktop as transfer t. 1 when it took them
fn tz_give t:i64 n:i64 -> i64
  if n == 0
    ret 0
  end
  if tk_room(0, t, n) == 0
    ret 0
  end
  z = static TZB
  i = 0
  while i < n
    m = wmin(n - i, 3968)
    p = slice z i m
    if tk_give(0, t, i, p) == 0
      ret 0
    end
    i += m
  end
  tk_given(0, t, n)
  ret 1
endfn
; what the desktop wants done with slot s (shell/tabs.p): 1 show, 2 close, 3 new, 4 hand over, 5 take, 6 hand over a copy, 10 a copy to keep
fn tb_ev op:i64 s:i64 t:i64
  if s u>= TB_N
    ret
  end
  cur = tb(TB_CUR)
  if op == 10
    n = tz_keep(s)
    if n == 0
      tk_given(0, t, 0)
    else
      if tz_give(t, n) == 0
        tk_given(0, t, 0 - 1)
      end
    end
    ret
  end
  if op == 1
    tb_show(s)
  end
  if op == 3
    tb_leave()
    tb_open(s)
  end
  if op == 5
    n = tk_size(0, t)
    z = static TZB
    n = wmin(n, TZ_MAX)
    i = 0
    while i < n
      m = wmin(n - i, 3968)
      p = slice z i m
      g = tk_take(0, t, i, p)
      if g <= 0
        break
      end
      i += g
    end
    tk_took(0, t)
    ok = tz_open(s, i)
    if s == cur
      pw_free()
      ww_stop()
      if ok != 0
        tb_enter(s)
      else
        tb_open(s)
      end
    end
    ret
  end
  if op == 1
    ret
  end
  if op == 3
    ret
  end
  if ti(s, 0) == 0
    if op != 2
      tk_given(0, t, 0)
    else
      if t >= 0
        tk_given(0, t, 0)
      end
      tk_gone(0, s)
    end
    ret
  end
  if s == cur
    tb_leave()
  end
  if op == 2
    if t >= 0
      ; a closed tab can come back. Of a private one nothing is kept
      if tz_give(t, tz_keep(s)) == 0
        tk_given(0, t, 0)
      end
    end
    tb_gone(s)
    tb_privs()
    tk_gone(0, s)
    ret
  end
  ok = tz_give(t, tz_make(s, 1))
  if ok == 0
    ok = tz_give(t, tz_make(s, 0))
  end
  if op == 4
    if ok != 0
      tb_gone(s)
      tb_privs()
      ret
    end
    ; it stays here
    if s == cur
      tb_enter(s)
    end
    tk_given(0, t, 0 - 1)
    ret
  end
  if ok == 0
    tk_given(0, t, 0)
  end
  if s == cur
    tb_enter(s)
  end
endfn
