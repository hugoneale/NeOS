; apps/webshelf.p: bookmarks and history. The browser keeps both as lists of lines, `address <tab> title`, the newest last, in its
; memory, and the desktop writes them to two text files, Browser/Bookmarks.txt and Browser/History.txt in the home folder
; (page_shelve, page_shelved; the browser itself has no folder and cannot name a file). The page that shows them is the browser's
; own: it is made here as HTML and laid out like any page. Titles and addresses come from strangers, so each sign that means
; something in HTML is written as its name.
; Shelf 0: bookmarks, 1: history. BSV: SH_MAX bytes for each; BSN: how many are used
const SH_MAX 32768
static BSV 65536
static BSN 16

fn sh_n k:i64 -> i64
  n = static BSN
  ret n.u64[k]
endfn

fn sh_load
  n = static BSN
  b = static BSV
  for k 0 2
    p = 0
    base = k * SH_MAX
    while p < SH_MAX
      at = base + p
      m = wmin(4000, SH_MAX - p)
      o = slice b at m
      r = page_shelf(k, p, o)
      if r <= 0
        break
      end
      p += r
    end
    ; a file someone cut in the middle of a line: only whole lines count
    while p > 0
      if b[base + p - 1] == 10
        break
      end
      p -= 1
    end
    n.u64[k] = p
  end
endfn

fn sh_save k:i64
  b = static BSV
  n = sh_n(k)
  p = 0
  one = slice b 0 1
  if page_shelve(k, 0 - 1, one) == 0
    ret
  end
  while p < n
    m = wmin(4000, n - p)
    at = k * SH_MAX + p
    s = slice b at m
    if page_shelve(k, p, s) == 0
      ret
    end
    p += m
  end
  page_shelved(k)
endfn

; where line i of shelf k starts, counted from the newest (0) back; -1 when there are not so many
fn sh_line k:i64 i:i64 -> i64
  b = static BSV
  base = k * SH_MAX
  p = sh_n(k)
  loop
    if p <= 0
      ret 0 - 1
    end
    p -= 1
    while p > 0
      if b[base + p - 1] == 10
        break
      end
      p -= 1
    end
    if i == 0
      ret p
    end
    i -= 1
  end
  ret 0 - 1
endfn

; the end of the line at p (its line end not counted)
fn sh_end k:i64 p:i64 -> i64
  b = static BSV
  n = sh_n(k)
  base = k * SH_MAX
  while p < n
    if b[base + p] == 10
      break
    end
    p += 1
  end
  ret p
endfn

fn sh_cut k:i64 p:i64
  b = static BSV
  c = static BSN
  base = k * SH_MAX
  e = sh_end(k, p) + 1
  n = sh_n(k)
  d = e - p
  m = n - e
  for i 0 m
    b[base + p + i] = b[base + e + i]
  end
  c.u64[k] = n - d
endfn

; where the line for address u stands, -1 when there is none
fn sh_find k:i64 u:buf -> i64
  b = static BSV
  base = k * SH_MAX
  n = sh_n(k)
  un = len(u)
  p = 0
  while p < n
    e = sh_end(k, p)
    if e - p > un
      if b[base + p + un] == 9
        i = 0
        while i < un
          if b[base + p + i] != u[i]
            break
          end
          i += 1
        end
        if i == un
          ret p
        end
      end
    end
    p = e + 1
  end
  ret 0 - 1
endfn

; the page that is shown becomes the newest line of shelf k; a line it had goes
fn sh_add k:i64
  n = bg(B_ULEN)
  if n < 9
    ret
  end
  if n > 2000
    ret
  end
  a = static BRU
  u = slice a 0 n
  p = sh_find(k, u)
  if p >= 0
    sh_cut(k, p)
  end
  tn = wmin(wg(G_TITLEN), 120)
  need = n + tn + 2
  while sh_n(k) + need > SH_MAX
    sh_cut(k, 0)
  end
  b = static BSV
  c = static BSN
  w = k * SH_MAX + sh_n(k)
  for i 0 n
    b[w + i] = u[i]
  end
  w += n
  b[w] = 9
  w += 1
  x = static WTX
  at = wg(G_TITLE)
  for i 0 tn
    ch = x[at + i]
    if ch < 32
      ch = 32
    end
    if ch > 126
      ch = 45
    end
    b[w + i] = ch
  end
  w += tn
  b[w] = 10
  c.u64[k] = w + 1 - k * SH_MAX
  sh_save(k)
endfn

; bookmark the page, or take its bookmark away
fn sh_star
  if bg(B_STATE) != BS_PAGE
    ret
  end
  a = static BRU
  n = bg(B_ULEN)
  if n == 0
    ret
  end
  u = slice a 0 n
  p = sh_find(0, u)
  if p >= 0
    sh_cut(0, p)
    sh_save(0)
    ret
  end
  sh_add(0)
endfn

; ---------------------------------------------------------------- the page that shows them, made in WSRC
; piece k of the texts in WOWN (tools/genweb.py) goes to p; returns the new end
fn so_own p:i64 k:i64 -> i64
  d = static WSRC
  o = static WOWN
  x = static WOWX
  a = x.u64[k]
  n = x.u64[k + 1] - a
  for i 0 n
    d[p + i] = o[a + i]
  end
  ret p + n
endfn

; bytes a..e of BSV as text of a page
fn so_text p:i64 a:i64 e:i64 -> i64
  d = static WSRC
  b = static BSV
  while a < e
    c = b[a]
    k = 0
    if c == 38
      k = OW_AMP
    end
    if c == 60
      k = OW_LT
    end
    if c == 62
      k = OW_GT
    end
    if c == 34
      k = OW_QUOT
    end
    if k != 0
      p = so_own(p, k)
    else
      d[p] = c
      p += 1
    end
    a += 1
  end
  ret p
endfn

fn so_num p:i64 v:i64 -> i64
  d = static WSRC
  t = static BRT
  n = br_dig(0, v)
  for i 0 n
    d[p + i] = t[i]
  end
  ret p + n
endfn

; the lines of shelf k, the newest first, mx at most; each with its title as a link and a link that takes it away
fn so_list p:i64 k:i64 mx:i64 -> i64
  b = static BSV
  base = k * SH_MAX
  i = 0
  while i < mx
    a = sh_line(k, i)
    if a < 0
      break
    end
    e = sh_end(k, a)
    t = a
    while t < e
      if b[base + t] == 9
        break
      end
      t += 1
    end
    p = so_own(p, OW_A)
    p = so_text(p, base + a, base + t)
    p = so_own(p, OW_B)
    if t + 1 < e
      p = so_text(p, base + t + 1, base + e)
    else
      p = so_text(p, base + a + 8, base + t)
    end
    p = so_own(p, OW_C)
    p = so_text(p, base + a + 8, base + wmin(t, a + 60))
    p = so_own(p, OW_D)
    p = so_num(p, k)
    p = so_own(p, OW_COLON)
    p = so_num(p, i)
    p = so_own(p, OW_E)
    i += 1
  end
  if i == 0
    p = so_own(p, OW_NONE)
  end
  ret p
endfn

; the page with the bookmarks and the history
fn sh_page
  ww_stop()
  pw_free()
  p = so_own(0, OW_HEAD)
  p = so_list(p, 0, 400)
  p = so_own(p, OW_HIST)
  p = so_list(p, 1, 200)
  p = so_own(p, OW_SITES)
  if sk(5) != 0
    p = so_own(p, OW_SOFF)
  else
    p = so_own(p, OW_SON)
  end
  p = sk_list(p)
  p = so_own(p, OW_END)
  wp_parse(p)
  bg_set(B_STATE, BS_START)
  bg_set(B_PLAIN, 0)
  bg_set(B_OWN, 1)
  bg_set(B_ULEN, 0)
  bg_set(B_ELEN, 0)
  bg_set(B_LW, 0)
  bg_set(B_FRAG, 0)
endfn

; a link of that page that is no address: x:0:12 takes line 12 of shelf 0 away, x:1:c the whole history; x:2 to x:4 are webkeep.p's. t[0..m] in BRT.
; 1 when it was one
fn sh_link m:i64 -> i64
  if bg(B_ULEN) != 0
    ret 0
  end
  if m < 5
    ret 0
  end
  t = static BRT
  if t[0] != 120
    ret 0
  end
  if t[1] != 58
    ret 0
  end
  k = t[2] - 48
  if k u> 1
    v = 0
    for i 4 m
      v = v * 10 + t[i] - 48
    end
    sk_link(k, v)
    y = bg(B_SY)
    sh_page()
    bg_set(B_SY, y)
    ret 1
  end
  if t[4] == 99
    c = static BSN
    c.u64[k] = 0
  else
    v = 0
    for i 4 m
      v = v * 10 + t[i] - 48
    end
    p = sh_line(k, v)
    if p >= 0
      sh_cut(k, p)
    end
  end
  sh_save(k)
  y = bg(B_SY)
  sh_page()
  bg_set(B_SY, y)
  ret 1
endfn
