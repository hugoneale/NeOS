; apps/webtab.p: the browser's tabs. The page engine and the window have room for one page: the tab that is shown. A tab that is
; not shown is put aside here: its addresses, its history, what was typed into its fields, how far down it was read, the page as it
; came and its style sheets. Showing it again lays the page out from those; nothing is asked of the site but its pictures, whose
; pixels are the desktop's and are given back while no one looks at them. A tab left while its page was on its way asks for it again
; when it is shown, except for a form that was sent: that is never sent twice without the person asking.
const TB_N 8
; words of TB: which tab is shown (its place in the row), how many there are, bytes of TBA in use; from word 8 the tabs in their
; order, each the number of its place in TBI, TBX and TBT
const TB_CUR 0
const TB_CNT 1
const TB_USED 2
const TB_ORD 8
static TB 128
; TBI, 8 words each: 0 in use, 1 where its page is in TBA, 2 bytes of the page, 3 of its style sheets, 4 how many sheets, 5 how
; many typed fields, 6 the field with the keys, 7 1 when TBA has its page
static TBI 512
; the tab's own words of the window, one after the other as tb_move goes through them
const TB_W 183552
static TBX 1468416
; its name: the length, then up to 56 bytes
static TBT 512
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
  for i 0 64
    t.u64[i] = 0
  end
  tb_set(TB_CUR, 0)
  tb_set(TB_CNT, 1)
  tb_set(TB_USED, 0)
  tb_set(TB_ORD, 0)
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

; the name of the tab that is shown, into TBT: the page's title, else its address without https://
fn tb_name
  s = tb(TB_ORD + tb(TB_CUR))
  t = static TBT
  o = s * 64 + 8
  n = 0
  st = bg(B_STATE)
  if bg(B_OWN) != 0
    if st == BS_START
      st = BS_PAGE
    end
  end
  if st == BS_PAGE
    n = wmin(wg(G_TITLEN), 56)
    x = static WTX
    at = wg(G_TITLE)
    for i 0 n
      t[o + i] = x[at + i]
    end
  end
  if n == 0
    if st != BS_START
      if st == BS_PAGE
        n = wmin(bg(B_ULEN) - 8, 56)
        u = static BRU
        for i 0 n
          t[o + i] = u[8 + i]
        end
      else
        n = wmin(bg(B_QLEN) - 8, 56)
        q = static BRQ
        for i 0 n
          t[o + i] = q[8 + i]
        end
      end
    end
  end
  t.u64[s * 8] = wmax(n, 0)
endfn

; the tab that is shown is put aside
fn tb_leave
  s = tb(TB_ORD + tb(TB_CUR))
  tb_name()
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

; the tab at place p of the row is shown; what was shown before has been put aside or closed
fn tb_enter p:i64
  tb_set(TB_CUR, p)
  s = tb(TB_ORD + p)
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
  br_again(0)
endfn

fn tb_show p:i64
  if p >= tb(TB_CNT)
    ret
  end
  if p == tb(TB_CUR)
    ret
  end
  tb_leave()
  tb_enter(p)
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

; one more tab, at the end of the row, and shown. 0 when there are as many as there can be
fn tb_new -> i64
  n = tb(TB_CNT)
  if n >= TB_N
    ret 0
  end
  tb_leave()
  s = 0
  while s < TB_N - 1
    if ti(s, 0) == 0
      break
    end
    s += 1
  end
  ti_set(s, 0, 1)
  ti_set(s, 7, 0)
  tb_set(TB_ORD + n, s)
  tb_set(TB_CNT, n + 1)
  tb_set(TB_CUR, n)
  tb_blank()
  ret 1
endfn

; the tab at place p is closed; the last one becomes a new one
fn tb_close p:i64
  n = tb(TB_CNT)
  if p >= n
    ret
  end
  if n == 1
    ww_forget(tb(TB_ORD) + 1)
    tb_blank()
    tb_privs()
    ret
  end
  s = tb(TB_ORD + p)
  if mm(MM_TAB) == s
    mm_stop()
  end
  cur = tb(TB_CUR)
  if p == cur
    pw_free()
  end
  tb_drop(s)
  ti_set(s, 0, 0)
  if p == cur
    ww_stop()
  end
  ww_forget(s + 1)
  n -= 1
  for i p n
    tb_set(TB_ORD + i, tb(TB_ORD + i + 1))
  end
  tb_set(TB_CNT, n)
  if p == cur
    tb_enter(wmin(p, n - 1))
    tb_privs()
    ret
  end
  if p < cur
    tb_set(TB_CUR, cur - 1)
  end
  tb_privs()
endfn

; 1 when the tab at place p is a private one
fn tb_priv p:i64 -> i64
  if p == tb(TB_CUR)
    ret bg(B_PRIV)
  end
  x = static TBX
  o = tb(TB_ORD + p) * TB_W / 8
  ret x.u64[o + B_PRIV]
endfn

; with the last private tab its cookies go
fn tb_privs
  n = tb(TB_CNT)
  for p 0 n
    if tb_priv(p) != 0
      ret
    end
  end
  ck_forget()
  ww_forget(0)
endfn

fn tb_draw w:i64
  n = tb(TB_CNT)
  cur = tb(TB_CUR)
  tb_name()
  rrect(0, TITLEH + 1, w, BR_TABS - 1, pk(0, th_line(), 256))
  tw = wmin((w - 44) / n, 190)
  t = static TBT
  y = TITLEH + 4
  z = static TBZ
  z[0] = 140
  z[1] = 43
  xs = slice z 0 1
  for i 0 n
    x = 4 + i * tw
    ink = th_muted()
    if i == cur
      rrect(x, y, tw - 2, BR_TABS - 4, pk(6, th_card(), 256))
      ink = th_ink()
    end
    if tb_priv(i) != 0
      ; a private tab is dark
      bgc = 0x3a3150
      if i == cur
        bgc = 0x5a4a86
      end
      rrect(x, y, tw - 2, BR_TABS - 4, pk(6, bgc, 256))
      ink = 0xffffff
    end
    s = tb(TB_ORD + i)
    m = t.u64[s * 8]
    room = wmax(tw - 40, 1)
    if m == 0
      dk(F_SMALL, x + 10, y + 6, AT_BR_NEW + tb_priv(i), ink)
    else
      at = s * 64 + 8
      q = slice t at m
      dtf(F_SMALL, x + 10, y + 6, q, fit(room, ink))
    end
    hit(10 + i, x, y, tw - 28, BR_TABS - 4)
    dt(F_SMALL, x + tw - 20, y + 6, xs, ink)
    hit(20 + i, x + tw - 28, y, 26, BR_TABS - 4)
  end
  if n < TB_N
    x2 = 4 + n * tw
    ps = slice z 1 1
    dt(F_BODY, x2 + 10, y + 4, ps, th_ink())
    hit(30, x2, y, 32, BR_TABS - 4)
  end
endfn
static TBZ 8
