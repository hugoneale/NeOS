; apps/web.p: the browser's window: an address, back and forward, and the page under them. It runs only as a program outside
; the kernel (prog/PROGS, `browser`), because what it reads was written by strangers: it has no way to the user's files, to
; other windows or to the settings, and one way out, to ask the desktop for a page by its https address (page_ask; the network
; thread fetches it and checks the site's certificate, boot/web.p). The page engine is apps/webdom.p, webcss.p, weblay.p, webdraw.p.
; What comes back is the site's whole answer. Here its headers are read: where it sends the reader on to, what kind of file
; it is, whether the body came in chunks. Then the engine gets the body.
; the row of tabs, and it with the bar under it that has the address
const BR_TABS 34
const BR_TOOL 86
const BR_SIDE 12
; words of BR
const B_SY 0
const B_FOCUS 1
const B_ULEN 2
const B_ELEN 3
const B_STATE 4
const B_ERR 5
const B_HPOS 6
const B_HN 7
const B_LW 8
const B_REDIR 9
const B_FRAG 10
const B_QLEN 11
const B_NOHIST 12
const B_VH 13
const B_OLEN 14
; style sheets in files of their own: how many the page names, which one is next, 1 while one is being fetched; and 1
; while a new page waits for the network to finish with the last thing asked
const B_XN 15
const B_XI 16
const B_XLOAD 17
const B_PEND 18
const B_SEP 19
const B_POLL 20
const B_VW 21
; a file to save: how many bytes, the length of its name, how it stands (0 can be saved, 1 saved, 2 could not be, 3 only a
; part arrived), and 1 while the next answer is to be saved whatever it is (Ctrl+S)
const B_KLEN 22
const B_FLEN 23
const B_KEPT 24
const B_WANT 25
; 1 from when the address bar is given the keys until the first one: what is typed then takes the place of the address
const B_FRESH 26
; what the next br_go is for: 1 a link or a form's question on the page shown, 2 a form of it that sends its fields in the body;
; 0 the person's own address. Then, for the request on its way: 1 when it is such a POST, how many bytes its fields are, and the
; length of the address it comes from (BRI), 0 for none
const B_BY 27
const B_POST 28
const B_PLEN 29
const B_ILEN 30
; how many bytes br_enc may fill
const B_LIM 31
; 1 when the page is plain text
const B_PLAIN 32
; looking for words in the page (Ctrl+F): 1 while its field is open, how many bytes were typed there (BRS)
const B_FIND 33
const B_FDN 34
static BRS 128
; 1 on the page with the bookmarks and the history; 1 in a private tab: nothing of it goes into the history, and its cookies
; are apart from the others' and gone with the last such tab
const B_OWN 35
const B_PRIV 36
; 1: the words in the field for looking are taken as a whole, so the next key writes over them
const B_FDF 37
; which row of BRX was sent on to another address, << 8, and how often
const B_XHOP 60
; the most an answer can hold (boot/web.p, WPB_MAX)
const BR_ANSMAX 8388608
static BRF 256
; B_STATE
const BS_START 0
const BS_LOADING 1
const BS_PAGE 2
const BS_ERROR 3
const BS_OFFER 4
const BR_HMAX 32
static BR 512
; the address of the page shown, the one being typed, the one being fetched, a scratch for a link's own words and for the
; address made of them, and the last 32 pages (each: its length, then its bytes)
static BRU 4096
static BRE 4096
static BRQ 4096
static BRT 4096
static BRO 4096
static BRH 131072
static BRI 4096
; a form's fields as they are sent
const BR_FMAX 65536
static BRB 65544
; what the page asks for besides itself, in turn: style sheets first, then pictures. BRX: the whole address of each, BR_XW
; bytes apart; BRXL: its length, 0 for a picture whose bytes stand in the page itself; BRXK: 0 for a style sheet, for a picture its row in WIM + 1
const BR_XW 640
const BR_XN 96
static BRX 61440
static BRXL 768
static BRXK 768
; for a style sheet that another one asks for (@import): that one's row in WXR + 1
static BRXP 768
; a picture's answer, headers and all, and the pixels being sent to the desktop
const BR_VD 2097152

fn bg k:i64 -> i64
  b = static BR
  ret b.u64[k]
endfn

fn bg_set k:i64 v:i64
  b = static BR
  b.u64[k] = v
endfn

; ---------------------------------------------------------------- addresses
; 1 for a byte a scheme's name may hold
fn br_schemec c:i64 -> i64
  if w_alnum(c) != 0
    ret 1
  end
  if c == 43
    ret 1
  end
  if c == 45
    ret 1
  end
  if c == 46
    ret 1
  end
  ret 0
endfn

fn br_out k:i64 c:i64 -> i64
  if k >= 3000
    ret k
  end
  o = static BRO
  o[k] = c
  ret k + 1
endfn

; "https://" into BRO
fn br_out_https -> i64
  o = static BRO
  o.u64[0] = 0x2f2f3a7370747468
  ret 8
endfn

; ".." and "." taken out of the path of the n bytes in BRO. Returns the new length
fn br_dots n:i64 -> i64
  o = static BRO
  ; the path starts at the first '/' after "https://"
  p = 8
  while p < n
    if o[p] == 47
      break
    end
    p += 1
  end
  if p >= n
    ret n
  end
  r = p
  w = p
  while r < n
    c = o[r]
    if c == 63
      break
    end
    if c == 35
      break
    end
    ; a part starts at r with '/'
    e = r + 1
    while e < n
      c = o[e]
      if c == 47
        break
      end
      if c == 63
        break
      end
      if c == 35
        break
      end
      e += 1
    end
    m = e - r - 1
    dot = 0
    if m == 1
      if o[r + 1] == 46
        dot = 1
      end
    end
    if m == 2
      if o[r + 1] == 46
        if o[r + 2] == 46
          dot = 2
        end
      end
    end
    if dot == 0
      for i r e
        o[w] = o[i]
        w += 1
      end
    else
      if dot == 2
        while w > p
          w -= 1
          if o[w] == 47
            break
          end
        end
      end
      ; "a/." and "a/.." name a folder: its '/' stays
      last = 0
      if e >= n
        last = 1
      else
        if o[e] != 47
          last = 1
        end
      end
      if last != 0
        o[w] = 47
        w += 1
      end
    end
    r = e
  end
  if w == p
    o[w] = 47
    w += 1
  end
  while r < n
    o[w] = o[r]
    w += 1
    r += 1
  end
  ret w
endfn

; the address the m bytes in BRT mean when they stand in the page `base`: into BRO. Returns its length, 0 for what is no
; address of a page (mailto:, javascript: ...)
fn br_resolve base:buf m:i64 -> i64
  t = static BRT
  bn = len(base)
  ; blanks off both ends
  a = 0
  while a < m
    if t[a] > 32
      break
    end
    a += 1
  end
  while m > a
    if t[m - 1] > 32
      break
    end
    m -= 1
  end
  k = 0
  i = a
  if i < m
    if w_alnum(t[i]) != 0
      if t[i] > 57
        while i < m
          if br_schemec(t[i]) == 0
            break
          end
          i += 1
        end
      end
    end
  end
  scheme = 0
  if i > a
    if i < m
      if t[i] == 58
        scheme = 1
      end
    end
  end
  if scheme != 0
    ; http and https alone, and http is asked for as https
    sl = i - a
    ok = 0
    if sl == 5
      ok = 1
    end
    if sl == 4
      ok = 1
    end
    if ok != 0
      if w_lower(t[a]) != 104
        ok = 0
      end
      if w_lower(t[a + 1]) != 116
        ok = 0
      end
      if w_lower(t[a + 2]) != 116
        ok = 0
      end
      if w_lower(t[a + 3]) != 112
        ok = 0
      end
      if sl == 5
        if w_lower(t[a + 4]) != 115
          ok = 0
        end
      end
    end
    if ok == 0
      ret 0
    end
    if i + 2 >= m
      ret 0
    end
    k = br_out_https()
    i3 = i + 3
    for j i3 m
      k = br_out(k, t[j])
    end
    ret br_dots(k)
  end
  if m - a >= 2
    if t[a] == 47
      if t[a + 1] == 47
        k = br_out_https()
        a2 = a + 2
        for j a2 m
          k = br_out(k, t[j])
        end
        ret br_dots(k)
      end
    end
  end
  if bn < 9
    ret 0
  end
  ; the base: where its site ends, where its path ends, where its '#' is
  oe = 8
  while oe < bn
    c = base[oe]
    if c == 47
      break
    end
    if c == 63
      break
    end
    if c == 35
      break
    end
    oe += 1
  end
  pe = oe
  while pe < bn
    c = base[pe]
    if c == 63
      break
    end
    if c == 35
      break
    end
    pe += 1
  end
  he = pe
  while he < bn
    if base[he] == 35
      break
    end
    he += 1
  end
  keep = he
  first = 0
  if a < m
    first = t[a]
  end
  if first == 47
    keep = oe
  end
  if first == 63
    keep = pe
  end
  slash = 0
  rel = 1
  if first == 47
    rel = 0
  end
  if first == 63
    rel = 0
  end
  if first == 35
    rel = 0
  end
  if a >= m
    rel = 0
  end
  if rel != 0
    ; beside the page: up to the last '/' of its path
    keep = oe
    for j oe pe
      if base[j] == 47
        keep = j + 1
      end
    end
    if keep == oe
      slash = 1
    end
  end
  for j 0 keep
    k = br_out(k, base[j])
  end
  if slash != 0
    k = br_out(k, 47)
  end
  for j a m
    k = br_out(k, t[j])
  end
  ret br_dots(k)
endfn

; ---------------------------------------------------------------- the pages seen
fn br_hist_put
  n = bg(B_ULEN)
  if n > 2040
    ret
  end
  h = static BRH
  u = static BRU
  pos = bg(B_HPOS)
  ; the same page again (fetched again) is no new step
  if pos >= 0
    if h.u64[pos * 256] == n
      same = 1
      for i 0 n
        if h[pos * 2048 + 8 + i] != u[i]
          same = 0
        end
      end
      if same != 0
        ret
      end
    end
  end
  pos += 1
  if pos >= BR_HMAX
    for i 0 129024
      h[i] = h[i + 2048]
    end
    pos = BR_HMAX - 1
  end
  h.u64[pos * 256] = n
  for i 0 n
    h[pos * 2048 + 8 + i] = u[i]
  end
  bg_set(B_HPOS, pos)
  bg_set(B_HN, pos + 1)
endfn

; ---------------------------------------------------------------- fetching
fn br_edit_is_url
  u = static BRU
  e = static BRE
  n = bg(B_ULEN)
  for i 0 n
    e[i] = u[i]
  end
  bg_set(B_ELEN, n)
endfn

fn br_fail code:i64
  ww_stop()
  bg_set(B_STATE, BS_ERROR)
  bg_set(B_ERR, code)
endfn

; the cookies that belong to a request for s go with it (from: apps/webjar.p, ck_goes). Below 0 when the desktop did not take them
fn br_line s:buf from:i64 -> i64
  ck_jar(bg(B_PRIV))
  m = ck_line(s, from)
  l = static CKL
  i = 0
  while i < m
    k = wmin(m - i, 4000)
    t = slice l i k
    if page_add(1, t) == 0
      ret 0 - 1
    end
    i += k
  end
  ret 0
endfn

; the desktop is asked for the address s, with what goes along: the cookies that belong to it (apps/webjar.p), and for a form
; its fields and the page's origin. part: 1 for a style sheet or a picture of the page shown, which carries cookies only when it
; is of the page's own site. Returns 1 when it is asked for, 0 when the network is busy, -1 for
; an address that cannot be asked for
fn br_ask s:buf part:i64 -> i64
  one = slice s 0 1
  if page_add(0, one) == 0
    ret 0
  end
  plain = 0
  if part == 0
    plain = bg(B_WANT)
  end
  if plain == 0
    if ww_packed() == 0
      ret 0 - 1
    end
  end
  from = 0
  other = 0
  b = static BRI
  if part != 0
    u = static BRU
    n = bg(B_ULEN)
    f = slice u 0 n
    if ck_same(f, s) == 0
      other = 1
    end
  else
    n = bg(B_ILEN)
    if n > 8
      g = slice b 0 n
      if ck_same(g, s) == 0
        other = 1
      end
    end
  end
  post = 0
  if part == 0
    post = bg(B_POST)
  end
  if other != 0
    from = 1 + post
  end
  if other & part == 0
    if br_line(s, from) < 0
      ret 0 - 1
    end
  end
  if post != 0
    n = bg(B_ILEN)
    g = slice b 0 n
    k = wmin(ck_org(g), 300)
    o = slice b 0 k
    if page_add(2, o) == 0
      ret 0 - 1
    end
    fb = static BRB
    m = bg(B_PLEN)
    i = 0
    while i < m
      k = wmin(m - i, 4000)
      p = slice fb i k
      if page_add(3, p) == 0
        ret 0 - 1
      end
      i += k
    end
  end
  if page_ask(s) == 0
    ret 0 - 1
  end
  k = 0x544547
  if part == 0
    if bg(B_POST) != 0
      k = 0x54534f50
    end
  end
  wk_ask(s, k)
  ret 1
endfn

; ask for the address in BRQ
fn br_send
  q = static BRQ
  n = bg(B_QLEN)
  s = slice q 0 n
  wk_new()
  ; the address bar shows where we are going
  e = static BRE
  for i 0 n
    e[i] = q[i]
  end
  bg_set(B_ELEN, n)
  bg_set(B_XLOAD, 0)
  bg_set(B_XN, 0)
  bg_set(B_PEND, 0)
  r = br_ask(s, 0)
  if r < 0
    br_fail(7)
    ret
  end
  if r == 0
    ; one thing at a time: when something else is still on its way, this waits for it to end
    bg_set(B_PEND, 1)
  end
  bg_set(B_OWN, 0)
  bg_set(B_STATE, BS_LOADING)
endfn

; the address in BRO (n bytes) becomes the one to fetch; hist 0 when it comes out of the list of pages seen
fn br_go n:i64 hist:i64
  if n < 9
    ret
  end
  o = static BRO
  q = static BRQ
  for i 0 n
    q[i] = o[i]
  end
  bg_set(B_QLEN, n)
  by = bg(B_BY)
  bg_set(B_BY, 0)
  bg_set(B_POST, by >> 1)
  m = 0
  if by != 0
    m = bg(B_ULEN)
    u = static BRU
    f = static BRI
    for i 0 m
      f[i] = u[i]
    end
  end
  bg_set(B_ILEN, m)
  bg_set(B_REDIR, 0)
  bg_set(B_WANT, 0)
  nh = 0
  if hist == 0
    nh = 1
  end
  bg_set(B_NOHIST, nh)
  bg_set(B_FOCUS, 0)
  br_send()
endfn

; the first page, which is a part of the browser
fn br_start
  ww_stop()
  s = static WSTART
  d = static WSRC
  for i 0 WSTART_N
    d[i] = s[i]
  end
  mm_leave()
  pw_free()
  e = WSTART_N
  if sh_n(0) > 0
    e = so_own(e, OW_MARKS)
    e = so_list(e, 0, 40)
  end
  wp_parse(e)
  bg_set(B_OWN, 0)
  bg_set(B_STATE, BS_START)
  bg_set(B_PLAIN, 0)
  bg_set(B_ULEN, 0)
  bg_set(B_ELEN, 0)
  bg_set(B_SY, 0)
  bg_set(B_LW, 0)
  bg_set(B_FRAG, 0)
endfn

; the page last shown, asked for again; keep 1: to be saved, not shown
fn br_again keep:i64
  n = bg(B_ULEN)
  if n == 0
    br_start()
    ret
  end
  u = static BRU
  o = static BRO
  for i 0 n
    o[i] = u[i]
  end
  br_go(n, 0)
  bg_set(B_WANT, keep)
endfn

; a step through the pages seen: -1 back, 1 forward
fn br_step d:i64
  if ww_back(d) != 0
    ret
  end
  ; from a screen that is no page (an error, a file) back means the page one came from
  if d < 0
    st = bg(B_STATE)
    if st == BS_ERROR
      br_again(0)
      ret
    end
    if st == BS_OFFER
      br_again(0)
      ret
    end
  end
  pos = bg(B_HPOS) + d
  if pos >= bg(B_HN)
    ret
  end
  if pos < -1
    ret
  end
  bg_set(B_HPOS, pos)
  if pos < 0
    br_start()
    ret
  end
  h = static BRH
  o = static BRO
  n = h.u64[pos * 256]
  for i 0 n
    o[i] = h[pos * 2048 + 8 + i]
  end
  br_go(n, 0)
endfn

; what was typed into the address bar
fn br_typed
  e = static BRE
  t = static BRT
  n = bg(B_ELEN)
  a = 0
  while a < n
    if e[a] > 32
      break
    end
    a += 1
  end
  while n > a
    if e[n - 1] > 32
      break
    end
    n -= 1
  end
  if n == a
    ret
  end
  ; words, not an address (a blank in it, or no dot and no colon): they are looked for on the web
  dots = 0
  blanks = 0
  for j a n
    c = e[j]
    if c == 46
      dots += 1
    end
    if c == 58
      dots += 1
    end
    if c == 32
      blanks += 1
    end
  end
  words = blanks
  if dots == 0
    words = 1
  end
  if words != 0
    o = static BRO
    f = static WFIND
    for j 0 WFIND_N
      o[j] = f[j]
    end
    k = WFIND_N
    for j a n
      k = br_enc(k, e[j])
    end
    br_go(k, 1)
    ret
  end
  ; "name.org/page" means "https://name.org/page"
  has = 0
  i = a
  while i + 2 < n
    if e[i] == 58
      if e[i + 1] == 47
        if e[i + 2] == 47
          has = 1
        end
      end
    end
    i += 1
  end
  k = 0
  if has == 0
    t.u64[0] = 0x2f2f3a7370747468
    k = 8
  end
  for j a n
    if k < 3000
      c = e[j]
      ; a blank in an address is written %20
      if c == 32
        t[k] = 37
        t[k + 1] = 50
        t[k + 2] = 48
        k += 3
      else
        t[k] = c
        k += 1
      end
    end
  end
  u = static BRU
  un = bg(B_ULEN)
  b = slice u 0 un
  m = br_resolve(b, k)
  if m == 0
    br_fail(6)
    ret
  end
  br_go(m, 1)
endfn

; the number of what follows '#' in the n bytes of BRO (as the engine numbers ids), 0 without one; G_ gets no say here
fn br_frag n:i64 -> i64
  o = static BRO
  i = 0
  while i < n
    if o[i] == 35
      break
    end
    i += 1
  end
  if i + 1 >= n
    ret 0
  end
  h = 0xcbf29ce484222325
  i1 = i + 1
  for j i1 n
    h = (h ^ o[j]) * 0x100000001b3
  end
  ret h
endfn

; the address in BRO (n bytes, its place f) in a tab of its own; 0 when there is no room for one more
fn br_apart n:i64 f:i64 -> i64
  un = bg(B_ULEN)
  pr = bg(B_PRIV)
  if tb_new() == 0
    ret 0
  end
  bg_set(B_PRIV, pr)
  ; the new tab has no page yet; the address of the one the link stands on is what br_go calls where it comes from
  bg_set(B_ULEN, un)
  bg_set(B_FRAG, f)
  bg_set(B_BY, 1)
  br_go(n, 1)
  bg_set(B_ULEN, 0)
  ret 1
endfn

; a link was pressed: element a of the page
fn br_link a:i64
  k = na_find(a, HA_HREF)
  if k < 0
    ret
  end
  t = static BRT
  tx = static WTX
  off = na_off(k)
  m = wmin(na_len(k), 3000)
  for i 0 m
    t[i] = tx[off + i]
  end
  if sh_link(m) != 0
    ret
  end
  u = static BRU
  un = bg(B_ULEN)
  b = slice u 0 un
  n = br_resolve(b, m)
  if n == 0
    ret
  end
  f = br_frag(n)
  if f != 0
    ; the same page, another place on it: nothing is fetched
    o = static BRO
    same = 1
    j = 0
    loop
      c = 35
      if j < n
        c = o[j]
      end
      d = 35
      if j < un
        d = u[j]
      end
      if c != d
        same = 0
        break
      end
      if c == 35
        break
      end
      j += 1
    end
    if same != 0
      y = wd_find(f)
      if y >= 0
        bg_set(B_SY, y)
      end
      ret
    end
  end
  if na_word(a, HA_TARGET) == KW__BLANK
    if br_apart(n, f) != 0
      ret
    end
  end
  bg_set(B_FRAG, f)
  bg_set(B_BY, 1)
  br_go(n, 1)
endfn

; 1 when the k letters packed in `word` (lowest first) stand somewhere in the n bytes of the answer at a, capitals or not
fn br_has a:i64 n:i64 word:i64 k:i64 -> i64
  i = 0
  while i + k <= n
    ok = 1
    for j 0 k
      if w_lower(sb(a + i + j)) != (word >> (j * 8)) & 255
        ok = 0
      end
    end
    if ok != 0
      ret 1
    end
    i += 1
  end
  ret 0
endfn

; a body sent in chunks, n bytes from the start of WSRC, made whole in place. Returns its length
fn br_dechunk s:buf -> i64
  n = len(s)
  r = 0
  w = 0
  loop
    size = 0
    digits = 0
    while r < n
      v = w_hexv(s[r])
      if v < 0
        break
      end
      if size < 0x1000000
        size = size * 16 + v
      end
      r += 1
      digits += 1
    end
    if digits == 0
      break
    end
    while r < n
      if s[r] == 10
        break
      end
      r += 1
    end
    r += 1
    if size == 0
      break
    end
    if r >= n
      break
    end
    if size > n - r
      size = n - r
    end
    for i 0 size
      s[w + i] = s[r + i]
    end
    w += size
    r += size
    ; the line end after the chunk
    if r < n
      if s[r] == 13
        r += 1
      end
    end
    if r < n
      if s[r] == 10
        r += 1
      end
    end
  end
  ret w
endfn

; the network thread has an answer: read it, follow it on, or show it
; the whole number in the answer's bytes a to z, -1 when there is none
fn br_dec a:i64 z:i64 -> i64
  v = 0
  if a >= z
    ret 0 - 1
  end
  for i a z
    c = sb(i)
    if c < 48
      ret 0 - 1
    end
    if c > 57
      ret 0 - 1
    end
    if v < 1000000000000
      v = v * 10 + c - 48
    end
  end
  ret v
endfn

; <img src="the address just fetched"> into WSRC; returns its length
fn br_pic_page -> i64
  d = static WSRC
  q = static BRQ
  n = bg(B_QLEN)
  ; <img src="
  d.u64[0] = 0x63727320676d693c
  d[8] = 61
  d[9] = 34
  w = 10
  for i 0 n
    c = q[i]
    if c != 34
      d[w] = c
      w += 1
    end
  end
  d[w] = 34
  d[w + 1] = 62
  ret w + 2
endfn

; a name for the file into BRF: what the site calls it (filename= in the bytes d0, dn of its answer), or the last part of
; its address
fn br_file_name d0:i64 dn:i64 page:i64
  f = static BRF
  w = 0
  at = 0 - 1
  i = 0
  while i + 9 <= dn
    if br_has(d0 + i, 8, 0x656d616e656c6966, 8) != 0
      if sb(d0 + i + 8) == 61
        at = d0 + i + 9
        break
      end
    end
    i += 1
  end
  if at >= 0
    e = d0 + dn
    if sb(at) == 34
      at += 1
    end
    while at < e
      c = sb(at)
      if c == 34
        break
      end
      if c == 59
        break
      end
      if w < 200
        f[w] = c
        w += 1
      end
      at += 1
    end
  else
    q = static BRQ
    n = bg(B_QLEN)
    k = 8
    s = 0
    while k < n
      c = q[k]
      if c == 63
        break
      end
      if c == 35
        break
      end
      if c == 47
        s = 1
        w = 0
      else
        if s != 0
          if w < 200
            f[w] = c
            w += 1
          end
        end
      end
      k += 1
    end
  end
  dots = 0
  for j 0 w
    if f[j] == 46
      dots += 1
    end
    if f[j] < 33
      f[j] = 95
    end
    if f[j] > 126
      f[j] = 95
    end
  end
  if w == 0
    f.u32[0] = 0x65676170
    w = 4
  end
  if page == 1
    if dots == 0
      ; .html
      f[w] = 46
      f[w + 1] = 104
      f[w + 2] = 116
      f[w + 3] = 109
      f[w + 4] = 108
      w += 5
    end
  end
  bg_set(B_FLEN, w)
endfn

; the chunks of the body that starts at r in the answer of sz bytes, each kept; returns how many bytes, -1 when the last one
; never came
fn br_keep_chunks r:i64 sz:i64 -> i64
  t = static BRT
  total = 0
  loop
    o = slice t 0 64
    got = page_part(r, o)
    if got < 3
      ret 0 - 1
    end
    size = 0
    k = 0
    while k < got
      v = w_hexv(t[k])
      if v < 0
        break
      end
      if size < 0x10000000
        size = size * 16 + v
      end
      k += 1
    end
    if k == 0
      ret 0 - 1
    end
    while k < got
      if t[k] == 10
        break
      end
      k += 1
    end
    if k >= got
      ret 0 - 1
    end
    if size == 0
      ret total
    end
    r += k + 1
    if r + size > sz
      ret 0 - 1
    end
    if page_keep(r, size) == 0
      ret 0 - 1
    end
    total += size
    ; the line end after the chunk
    r += size + 2
  end
  ret 0 - 1
endfn

; the answer is a file: it is offered, not shown. hc: where its body starts << 32 | 1 when it came in chunks
fn br_offer hc:i64 d0:i64 dn:i64 kind:i64
  br_file_name(d0, dn, kind)
  b0 = hc >> 32
  sz = page_size()
  want = bg(B_KLEN)
  n = 0 - 1
  if hc & 1 != 0
    n = br_keep_chunks(b0, sz)
  else
    if page_keep(b0, sz - b0) != 0
      n = sz - b0
    end
    if want > n
      n = 0 - 1
    end
    if want < 0
      if sz >= BR_ANSMAX
        n = 0 - 1
      end
    end
  end
  bg_set(B_KEPT, 0)
  if n < 0
    bg_set(B_KEPT, 3)
    n = 0
  end
  bg_set(B_KLEN, n)
  bg_set(B_STATE, BS_OFFER)
endfn

; the person pressed Save
fn br_save
  if bg(B_KEPT) != 0
    if bg(B_KEPT) != 2
      ret
    end
  end
  f = static BRF
  fl = bg(B_FLEN)
  s = slice f 0 fl
  t = static BRT
  o = slice t 0 64
  n = page_save(s, o)
  if n < 1
    bg_set(B_KEPT, 2)
    ret
  end
  for i 0 n
    f[i] = t[i]
  end
  bg_set(B_FLEN, n)
  bg_set(B_KEPT, 1)
endfn

; how large the file is, in words, into BRT from byte 64; returns the length
fn br_size_words -> i64
  t = static BRT
  v = bg(B_KLEN)
  unit = 0
  if v >= 10240
    v = v / 1024
    unit = 1
  end
  d = 1
  while d * 10 <= v
    d = d * 10
  end
  w = 64
  while d > 0
    t[w] = 48 + (v / d) % 10
    w += 1
    d = d / 10
  end
  t[w] = 32
  w += 1
  if unit != 0
    t[w] = 75
    t[w + 1] = 66
    ret w + 2 - 64
  end
  t[w] = 98
  t[w + 1] = 121
  t[w + 2] = 116
  t[w + 3] = 101
  t[w + 4] = 115
  ret w + 5 - 64
endfn

; the screen for a file: what it is called, how large, and the button
fn br_offer_draw w:i64 top:i64
  k = bg(B_KEPT)
  head = AT_BR_FILE
  if k == 1
    head = AT_BR_SAVED
  end
  if k == 2
    head = AT_BR_NOSAVE
  end
  if k == 3
    head = AT_BR_CUT
  end
  dkc(F_ROWT, 0, w, top + 60, head, 0x101418)
  f = static BRF
  n = wmin(bg(B_FLEN), 60)
  s = slice f 0 n
  dsc(F_BODY, 0, top + 100, s, (w << 24) | 0x0b57d0)
  if k == 3
    ret
  end
  m = br_size_words()
  t = static BRT
  s2 = slice t 64 m
  dsc(F_SMALL, 0, top + 128, s2, (w << 24) | 0x5f6368)
  if k != 1
    btn(8, w / 2 - 100, top + 164, 200, AT_BR_SAVE)
  end
endfn

; every Set-Cookie line of an answer's headers, from a to b0 in WSRC, goes to the jar for the address u that was asked for
fn br_cookies a:i64 b0:i64 u:buf date:i64
  ck_jar(bg(B_PRIV))
  while a < b0
    e = a
    while e < b0
      if sb(e) == 10
        break
      end
      e += 1
    end
    if e - a > 11
      if sb(a + 10) == 58
        if wh_src(a, 10) == HH_SET_COOKIE
          z = e
          if sb(e - 1) == 13
            z = e - 1
          end
          ck_set(a + 11, z, u, date)
        end
      end
    end
    a = e + 1
  end
endfn

fn br_done code:i64
  if code != 0
    if code > 6
      code = 5
    end
    br_fail(code)
    ret
  end
  src = static WSRC
  sz = wmin(page_size(), WSRC_MAX)
  off = 0
  while off < sz
    m = wmin(4032, sz - off)
    o = slice src off m
    r = page_part(off, o)
    if r <= 0
      break
    end
    off += r
  end
  sz = off
  ; the engine's tables still hold the last page; from here on they do not
  ww_stop()
  mm_leave()
  pw_free()
  wp_parse(0)
  wg_set(G_SRCN, sz)
  if sz < 12
    br_fail(5)
    ret
  end
  status = (sb(9) - 48) * 100 + (sb(10) - 48) * 10 + sb(11) - 48
  b0 = -1
  loc0 = 0
  locn = 0
  kind = 1
  chunked = 0
  packed = 0
  disp0 = 0
  dispn = 0
  date = 0
  cooks = 0
  bg_set(B_KLEN, 0 - 1)
  ls = 0
  first = 1
  while ls < sz
    lend = ls
    while lend < sz
      if sb(lend) == 10
        break
      end
      lend += 1
    end
    ve = lend
    if ve > ls
      if sb(ve - 1) == 13
        ve -= 1
      end
    end
    if ve == ls
      b0 = lend + 1
      break
    end
    if first == 0
      k = ls
      while k < ve
        if sb(k) == 58
          break
        end
        k += 1
      end
      h = wh_src(ls, k - ls)
      v0 = k + 1
      while v0 < ve
        if sb(v0) != 32
          break
        end
        v0 += 1
      end
      if h == HH_DATE
        date = ck_date(v0, ve)
        ww_date(v0, ve)
      end
      if h == HH_SET_COOKIE
        cooks = 1
      end
      if h == HH_LOCATION
        loc0 = v0
        locn = ve - v0
      end
      if h == HH_CONTENT_DISPOSITION
        disp0 = v0
        dispn = ve - v0
      end
      if h == HH_CONTENT_LENGTH
        bg_set(B_KLEN, br_dec(v0, ve))
      end
      if h == HH_CONTENT_ENCODING
        if w_lower(sb(v0)) == 103
          packed = 1
        end
      end
      if h == HH_TRANSFER_ENCODING
        if br_has(v0, ve - v0, 0x6b6e756863, 5) != 0
          chunked = 1
        end
      end
      if h == HH_CONTENT_TYPE
        kind = 0
        if br_has(v0, ve - v0, 0x6c6d74, 3) != 0
          kind = 1
        end
        if br_has(v0, ve - v0, 0x6c6d78, 3) != 0
          kind = 1
        end
        if br_has(v0, ve - v0, 0x6e69616c70, 5) != 0
          kind = 2
        end
        if br_has(v0, ve - v0, 0x6e6f736a, 4) != 0
          kind = 2
        end
        if kind == 0
          if br_has(v0, ve - v0, 0x2f6567616d69, 6) != 0
            kind = 3
          end
        end
      end
    end
    first = 0
    ls = lend + 1
  end
  if b0 < 0
    br_fail(5)
    ret
  end
  if date > 0
    ct = static CJT
    ct.u64[2] = date
  end
  if cooks != 0
    cq = static BRQ
    cn = bg(B_QLEN)
    cu = slice cq 0 cn
    br_cookies(0, b0, cu, date)
  end
  moved = 0
  if status >= 301
    if status <= 308
      if status != 304
        moved = 1
      end
    end
  end
  if moved != 0
    if locn != 0
      if bg(B_REDIR) >= 6
        br_fail(9)
        ret
      end
      t = static BRT
      locn = wmin(locn, 3000)
      for i 0 locn
        t[i] = sb(loc0 + i)
      end
      q = static BRQ
      qn = bg(B_QLEN)
      b = slice q 0 qn
      n = br_resolve(b, locn)
      if n == 0
        br_fail(6)
        ret
      end
      ob = static BRO
      for i 0 n
        q[i] = ob[i]
      end
      bg_set(B_QLEN, n)
      bg_set(B_REDIR, bg(B_REDIR) + 1)
      ; a form that was sent is not sent again to where its answer points, unless the site says so with 307 or 308
      if status < 307
        bg_set(B_POST, 0)
      end
      br_send()
      ret
    end
  end
  ; "attachment" says the site means it to be saved; Ctrl+S says the person does
  if br_has(disp0, dispn, 0x686361747461, 6) != 0
    kind = 0
  end
  want = bg(B_WANT)
  bg_set(B_WANT, 0)
  if want != 0
    br_offer((b0 << 32) | chunked, disp0, dispn, kind)
    ret
  end
  if kind == 0
    if status != 200
      br_fail(8)
      ret
    end
    if packed & (1 - bg(B_POST)) != 0
      ; a file to save is asked for once more, as it is: the desktop writes what comes from the site, byte for byte
      bg_set(B_WANT, 1)
      br_send()
      ret
    end
    br_offer((b0 << 32) | chunked, disp0, dispn, kind)
    ret
  end
  n = sz - b0
  for i 0 n
    src[i] = src[b0 + i]
  end
  if chunked != 0
    cs = slice src 0 n
    n = br_dechunk(cs)
  end
  if packed != 0
    cs = slice src 0 WSRC_MAX
    n = gz_plain(cs, n)
    if n < 0
      br_fail(5)
      ret
    end
  end
  if kind == 3
    ; a picture by itself: a page with nothing but it, which asks for it again as any page does
    n = br_pic_page()
  end
  bg_set(B_PLAIN, 0)
  if kind == 2
    bg_set(B_PLAIN, 1)
    wp_plain(n)
  else
    wp_parse(n)
  end
  u = static BRU
  q = static BRQ
  qn = bg(B_QLEN)
  for i 0 qn
    u[i] = q[i]
  end
  bg_set(B_ULEN, qn)
  br_edit_is_url()
  bg_set(B_STATE, BS_PAGE)
  bg_set(B_SY, 0)
  bg_set(B_LW, 0)
  if bg(B_NOHIST) == 0
    br_hist_put()
  end
  if bg(B_PRIV) == 0
    if status == 200
      if bg(B_POST) == 0
        sh_add(1)
      end
    end
  end
  if kind != 2
    if (pj_needs() | wk(0)) != 0
      ww_begin()
    end
    br_sheets_find()
    br_sheet_next()
  end
endfn

; ---------------------------------------------------------------- style sheets in files of their own
; node n as a style sheet to fetch: if it is <link rel="stylesheet" href> and not for print, its whole address goes to
; place cnt of BRX. Returns 1 when it did
fn br_sheet_of n:i64 cnt:i64 -> i64
  if nd(n, N_KIND) != NK_EL
    ret 0
  end
  if nd(n, N_TAG) != TG_LINK
    ret 0
  end
  k = na_find(n, HA_REL)
  if k < 0
    ret 0
  end
  tx = static WTX
  ; rel is a list of words, one of them "stylesheet"
  a = na_off(k)
  z = a + na_len(k)
  is = 0
  while a < z
    while a < z
      if tx[a] > 32
        break
      end
      a += 1
    end
    b = a
    while b < z
      if tx[b] <= 32
        break
      end
      b += 1
    end
    if b > a
      if wh_tx(a, b - a, 1) == KW_STYLESHEET
        is = 1
      end
    end
    a = b
  end
  if is == 0
    ret 0
  end
  if na_word(n, HA_MEDIA) == KW_PRINT
    ret 0
  end
  k = na_find(n, HA_HREF)
  if k < 0
    ret 0
  end
  t = static BRT
  off = na_off(k)
  m = wmin(na_len(k), 3000)
  for i 0 m
    t[i] = tx[off + i]
  end
  u = static BRU
  un = bg(B_ULEN)
  base = slice u 0 un
  m = br_resolve(base, m)
  if m < 9
    ret 0
  end
  if m > BR_XW
    ret 0
  end
  x = static BRX
  xl = static BRXL
  xk = static BRXK
  o = static BRO
  for i 0 m
    x[cnt * BR_XW + i] = o[i]
  end
  xl.u64[cnt] = m
  xk.u64[cnt] = 0
  ret 1
endfn

; 1 when the m bytes of the page's text at off are "data:..."
fn br_isdata off:i64 m:i64 -> i64
  t = static WTX
  if m < 6
    ret 0
  end
  if w_lower(t[off]) == 100
    if w_lower(t[off + 1]) == 97
      if w_lower(t[off + 2]) == 116
        if t[off + 4] == 58
          ret 1
        end
      end
    end
  end
  ret 0
endfn

; a number for the address of m bytes in BRO
fn wh_buf m:i64 -> i64
  o = static BRO
  h = 0xcbf29ce484222325
  for i 0 m
    h = (h ^ o[i]) * 0x100000001b3
  end
  ret h
endfn

; one letter of base 64, -1 for another sign
fn br_b64 c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c - 65
    end
  end
  if c >= 97
    if c <= 122
      ret c - 71
    end
  end
  if c >= 48
    if c <= 57
      ret c + 4
    end
  end
  if c == 43
    ret 62
  end
  if c == 45
    ret 62
  end
  if c == 47
    ret 63
  end
  if c == 95
    ret 63
  end
  ret -1
endfn

fn br_hex c:i64 -> i64
  c = w_lower(c)
  if c >= 97
    if c <= 102
      ret c - 87
    end
    ret -1
  end
  c -= 48
  if c u> 9
    ret -1
  end
  ret c
endfn

; the file written into an address "data:type;base64,...": the m bytes at off, in the page's text or (text 1) in BRB, into VD. Its length
fn br_data off:i64 m:i64 text:i64 -> i64
  s = static WTX
  b = static BRB
  d = static VD
  i = 5
  long = 0
  while i < m
    c = 0
    if text == 0
      c = s[off + i]
    else
      c = b[off + i]
    end
    i += 1
    if c == 59
      long = 0
    end
    if c == 54
      long = 6
    end
    if c == 52
      if long == 6
        long = 64
      end
    end
    if c == 44
      break
    end
  end
  n = 0
  v = 0
  bits = 0
  while i < m
    c = 0
    if text == 0
      c = s[off + i]
    else
      c = b[off + i]
    end
    i += 1
    if n >= BR_VD
      ret 0
    end
    if c == 37
      if i + 1 < m
        h = 0
        l = 0
        if text == 0
          h = br_hex(s[off + i])
          l = br_hex(s[off + i + 1])
        else
          h = br_hex(b[off + i])
          l = br_hex(b[off + i + 1])
        end
        if (h | l) >= 0
          c = h * 16 + l
          i += 2
        end
      end
    end
    if long != 64
      d[n] = c
      n += 1
      cont
    end
    k = br_b64(c)
    if k >= 0
      v = ((v << 6) | k) & 0xffffff
      bits += 6
      if bits >= 8
        bits -= 8
        d[n] = (v >> bits) & 255
        n += 1
      end
    end
  end
  ret n
endfn

; node n as a picture to fetch: an <img src>, its whole address to place cnt of BRX and a row in WIM. 1 when it did
fn br_pic_of n:i64 cnt:i64 -> i64
  if nd(n, N_KIND) != NK_EL
    ret 0
  end
  h = HA_SRC
  if nd(n, N_TAG) == TG_VIDEO
    ; what stands there until the film plays
    h = HA_POSTER
  else
    if nd(n, N_TAG) != TG_IMG
      ret 0
    end
  end
  t = static BRT
  tx = static WTX
  xl = static BRXL
  xk = static BRXK
  k = na_find(n, h)
  data = 0
  if k >= 0
    data = br_isdata(na_off(k), na_len(k))
  end
  ; pages that fetch their pictures with a script keep the address elsewhere
  late = na_find(n, HA_DATA_SRC)
  if late >= 0
    if br_isdata(na_off(late), na_len(late)) == 0
      k = late
      data = 0
    end
  end
  off = 0
  m = 0
  if k >= 0
    off = na_off(k)
    m = na_len(k)
  end
  if data != 0
    ; most of these are there to be replaced: the real one may stand in the list of sizes
    if m < 200
      m = 0
    end
  end
  if m == 0
    s = na_find(n, HA_SRCSET)
    if s < 0
      s = na_find(n, HA_DATA_SRCSET)
    end
    if s >= 0
      off = na_off(s)
      z = off + na_len(s)
      while off < z
        if tx[off] > 32
          break
        end
        off += 1
      end
      m = off
      while m < z
        if tx[m] <= 32
          break
        end
        m += 1
      end
      m -= off
      data = br_isdata(off, m)
    else
      if data != 0
        m = na_len(k)
      end
    end
  end
  if m == 0
    ret 0
  end
  if data != 0
    r = wi_new(n)
    if r < 0
      ret 0
    end
    wi_set(r, 12, off)
    wi_set(r, 13, m)
    xl.u64[cnt] = 0
    xk.u64[cnt] = r + 1
    ret 1
  end
  m = wmin(m, 3000)
  for i 0 m
    t[i] = tx[off + i]
  end
  u = static BRU
  un = bg(B_ULEN)
  base = slice u 0 un
  m = br_resolve(base, m)
  if m < 9
    ret 0
  end
  if m > BR_XW
    ret 0
  end
  r = wi_new(n)
  if r < 0
    ret 0
  end
  h = wh_buf(m)
  wi_set(r, 11, h)
  ; the same picture again: fetched once
  for i 0 r
    if wi_get(i, 11) == h
      if wi_get(i, 8) == 0
        ret 0
      end
    end
  end
  x = static BRX
  o = static BRO
  for i 0 m
    x[cnt * BR_XW + i] = o[i]
  end
  xl.u64[cnt] = m
  xk.u64[cnt] = r + 1
  ret 1
endfn

; what the style sheet s asks for with @import at its head, put in the row of things to fetch from place `at`. par: the sheet's row in
; WXR + 1, whose address (it stands in the place before) they are meant from; 0 for a sheet written in the page
fn br_imports s:buf at:i64 par:i64
  n = len(s)
  t = static BRT
  i = 0
  loop
    ; over blanks, remarks and @charset, @layer
    while i < n
      if w_space(s[i]) == 0
        break
      end
      i += 1
    end
    if i + 8 >= n
      break
    end
    if s[i] == 47
      if s[i + 1] != 42
        break
      end
      i += 2
      while i + 1 < n
        if s[i] == 42
          if s[i + 1] == 47
            break
          end
        end
        i += 1
      end
      i += 2
      cont
    end
    if s[i] != 64
      break
    end
    e = i
    while e < n
      if s[e] == 59
        break
      end
      if s[e] == 123
        break
      end
      if s[e] == 34
        ; a name in quotes may hold anything
        e += 1
        while e < n
          if s[e] == 34
            break
          end
          e += 1
        end
      end
      e += 1
    end
    if e >= n
      break
    end
    if s[e] == 123
      break
    end
    if w_lower(s[i + 1]) == 105
      ; @import "address" or url(address), then for what
      a = i + 7
      while a < e
        if w_space(s[a]) == 0
          break
        end
        a += 1
      end
      if w_lower(s[a]) == 117
        a += 4
      end
      while a < e
        c = s[a]
        if w_space(c) == 0
          if c != 34
            if c != 39
              break
            end
          end
        end
        a += 1
      end
      m = 0
      while a < e
        c = s[a]
        a += 1
        if c == 34
          break
        end
        if c == 39
          break
        end
        if c == 41
          break
        end
        if m < 3000
          t[m] = c
          m += 1
        end
      end
      ; not what is only for paper
      only = 0
      while a + 2 < e
        if w_lower(s[a]) == 112
          if w_lower(s[a + 1]) == 114
            if w_lower(s[a + 2]) == 105
              only = 1
            end
          end
        end
        a += 1
      end
      if only == 0
        at += br_import(at, par, m)
      end
    end
    i = e + 1
  end
endfn

; the sheet whose address is the m bytes in BRT, put at place `at`. 1 when there was room and it is new
fn br_import at:i64 par:i64 m:i64 -> i64
  x = static BRX
  xl = static BRXL
  xk = static BRXK
  xp = static BRXP
  o = static BRO
  if par == 0
    u = static BRU
    un = bg(B_ULEN)
    b = slice u 0 un
    m = br_resolve(b, m)
  else
    un = xl.u64[at - 1]
    a = (at - 1) * BR_XW
    ; the one before may be a sister: what asks for both stands before all of them
    k = at - 1
    while k > 0
      if xp.u64[k] != par
        break
      end
      k -= 1
    end
    un = xl.u64[k]
    a = k * BR_XW
    b = slice x a un
    m = br_resolve(b, m)
  end
  if m < 9
    ret 0
  end
  n = bg(B_XN)
  if m > BR_XW
    ret 0
  end
  if n >= BR_XN
    ret 0
  end
  c = 0
  for i 0 n
    if xk.u64[i] == 0
      c += 1
      if xl.u64[i] == m
        same = 1
        a = i * BR_XW
        for j 0 m
          if x[a + j] != o[j]
            same = 0
          end
        end
        if same != 0
          c = WXS_N
        end
      end
    end
  end
  if c >= WXS_N
    ret 0
  end
  i = n
  while i > at
    a = i * BR_XW
    for j 0 BR_XW
      x[a + j] = x[a + j - BR_XW]
    end
    xl.u64[i] = xl.u64[i - 1]
    xk.u64[i] = xk.u64[i - 1]
    xp.u64[i] = xp.u64[i - 1]
    i -= 1
  end
  a = at * BR_XW
  for j 0 m
    x[a + j] = o[j]
  end
  xl.u64[at] = m
  xk.u64[at] = 0
  xp.u64[at] = par
  bg_set(B_XN, n + 1)
  ret 1
endfn

; the style sheets the page names, the first sixteen
fn br_sheets_find
  bg_set(B_XN, 0)
  bg_set(B_XHOP, 9999 << 8)
  bg_set(B_XI, 0)
  nn = wg(G_NN)
  cnt = 0
  for n 2 nn
    if cnt < WXS_N
      cnt += br_sheet_of(n, cnt)
    end
  end
  xp = static BRXP
  for n 0 cnt
    xp.u64[n] = 0
  end
  ; what the sheets written in the page ask for
  bg_set(B_XN, cnt)
  k = wg(G_CSRN)
  r = static WCSR
  sr = static WSRC
  n = 0
  while n < k
    a = r.u64[n * 2]
    m = r.u64[n * 2 + 1] - a
    s = slice sr a m
    br_imports(s, bg(B_XN), 0)
    n += 1
  end
  cnt = bg(B_XN)
  for n 2 nn
    if cnt < BR_XN
      cnt += br_pic_of(n, cnt)
    end
  end
  bg_set(B_XN, cnt)
endfn

; ask for the next one; a sheet that cannot be asked for is left out
; the sheets that have come are here; the rest of them and all pictures are asked for (again)
fn br_rest
  k = bg(B_XI)
  br_sheets_find()
  i = 0
  xk = static BRXK
  if pj(0) != 0
    ; what scripts added came by another way
    k = WXS_N
  end
  while i < k
    if i >= bg(B_XN)
      break
    end
    if xk.u64[i] != 0
      break
    end
    i += 1
  end
  bg_set(B_XI, i)
  br_sheet_next()
endfn

; the page larger (1), smaller (-1) or as it is (0), in the steps other browsers have
fn br_zoom d:i64
  z = wg(G_ZM)
  if z == 0
    z = 100
  end
  t = static BRT
  t.u64[0] = 50
  t.u64[1] = 67
  t.u64[2] = 80
  t.u64[3] = 100
  t.u64[4] = 110
  t.u64[5] = 125
  t.u64[6] = 150
  t.u64[7] = 175
  t.u64[8] = 200
  t.u64[9] = 250
  k = 0
  while k < 9
    if t.u64[k] >= z
      break
    end
    k += 1
  end
  k += d
  if d == 0
    k = 3
  end
  if k < 0
    ret
  end
  if k > 9
    ret
  end
  n = t.u64[k]
  if n == z
    ret
  end
  wg_set(G_ZM, n)
  bg_set(B_LW, 0)
  ; about the same words stay in view
  bg_set(B_SY, bg(B_SY) * n / z)
  if bg(B_STATE) == BS_PAGE
    if wg(G_IMN) > 0
      ; its pictures are made for the size they are shown at
      if bg(B_XLOAD) == 0
        pw_free()
        wg_set(G_IMN, 0)
        br_rest()
      end
    end
  end
endfn

fn br_sheet_next
  x = static BRX
  xl = static BRXL
  loop
    i = bg(B_XI)
    if i >= bg(B_XN)
      bg_set(B_XLOAD, 0)
      ret
    end
    ; what the page's scripts wait for goes before pictures, not before its style sheets
    if ww_waits() == 0
      if ww_net() != 0
        bg_set(B_XLOAD, 2)
        ret
      end
    end
    xo = i * BR_XW
    xn = xl.u64[i]
    if xn == 0
      ; its bytes are here already
      xk = static BRXK
      r = xk.u64[i] - 1
      bg_set(B_XI, i + 1)
      br_pic_bytes(r, br_data(wi_get(r, 12), wi_get(r, 13), 0))
      bg_set(B_LW, 0)
      cont
    end
    s = slice x xo xn
    r = br_ask(s, 1)
    if r > 0
      bg_set(B_XLOAD, 1)
      ret
    end
    if r == 0
      ; the network is busy: web_tick tries again
      bg_set(B_XLOAD, 2)
      ret
    end
    bg_set(B_XI, i + 1)
  end
endfn

; the picture or sheet asked for last is somewhere else, says the answer of sz bytes in s: it is asked for there next
fn br_elsewhere s:buf sz:i64
  i = bg(B_XI) - 1
  if bg(B_XHOP) >> 8 != i
    bg_set(B_XHOP, i << 8)
  end
  if bg(B_XHOP) & 255 >= 5
    ret
  end
  x = static BRX
  xl = static BRXL
  t = static BRT
  o = static BRO
  j = 0
  e = 0
  loop
    ; the next line; an empty one ends the headers
    while j < sz
      if s[j] == 10
        break
      end
      j += 1
    end
    j += 1
    if j + 10 >= sz
      ret
    end
    if s[j] < 32
      ret
    end
    e = j
    while e < sz
      if s[e] == 58
        break
      end
      if s[e] == 10
        break
      end
      e += 1
    end
    h = 0xcbf29ce484222325
    k = j
    while k < e
      h = (h ^ w_lower(s[k])) * 0x100000001b3
      k += 1
    end
    if h == HH_LOCATION
      break
    end
  end
  e += 1
  m = 0
  while e < sz
    c = s[e]
    if c < 32
      break
    end
    if m < 3000
      if m + c != 32
        t[m] = c
        m += 1
      end
    end
    e += 1
  end
  a = i * BR_XW
  un = xl.u64[i]
  b = slice x a un
  m = br_resolve(b, m)
  if m < 9
    ret
  end
  if m > BR_XW
    ret
  end
  for k 0 m
    x[a + k] = o[k]
  end
  xl.u64[i] = m
  bg_set(B_XHOP, bg(B_XHOP) + 1)
  bg_set(B_XI, i)
endfn

; an answer of sz bytes in s, headers first: with status 200 its body is moved to the start of s, made whole if it came in
; chunks, and its length is returned; -1 otherwise
fn br_answer s:buf sz:i64 -> i64
  if sz < 12
    ret 0 - 1
  end
  st = (s[9] - 48) * 100 + (s[10] - 48) * 10 + s[11] - 48
  if st != 200
    if st > 300
      if st < 309
        br_elsewhere(s, sz)
      end
    end
    ret 0 - 1
  end
  ; where the headers end, and whether they say the body comes in chunks
  b0 = 0 - 1
  chunked = 0
  i = 0
  while i + 1 < sz
    c = s[i]
    if c == 10
      d = s[i + 1]
      if d == 10
        b0 = i + 2
        break
      end
      if d == 13
        b0 = i + 3
        break
      end
    end
    if w_lower(c) == 99
      if i + 7 < sz
        same = 1
        for j 0 7
          if w_lower(s[i + j]) != (0x64656b6e756863 >> (j * 8)) & 255
            same = 0
          end
        end
        if same != 0
          chunked = 1
        end
      end
    end
    i += 1
  end
  if b0 < 0
    ret 0 - 1
  end
  if b0 > sz
    ret 0 - 1
  end
  n = sz - b0
  for i 0 n
    s[i] = s[b0 + i]
  end
  if chunked != 0
    cs = slice s 0 n
    n = br_dechunk(cs)
  end
  if n > 18
    ; packed for the way: nothing that is asked for here begins like that by itself
    if s[0] == 31
      if s[1] == 139
        n = gz_plain(s, n)
      end
    end
  end
  ret n
endfn

; read the answer that waits with the desktop into s; returns how many bytes came
fn br_read s:buf sz:i64 -> i64
  off = 0
  while off < sz
    m = wmin(4032, sz - off)
    o = slice s off m
    r = page_part(off, o)
    if r <= 0
      break
    end
    off += r
  end
  ret off
endfn

; the answer for a sheet: with status 200 its text joins the page's styles and the page is laid out again
fn br_sheet_done code:i64
  xs = static WXS
  base = wg(G_XEND)
  sz = page_size()
  k = wg(G_XSN)
  if code != 0
    ret
  end
  if sz > WXS_MAX - base
    ret
  end
  if k >= WXS_N
    ret
  end
  room = WXS_MAX - base
  s = slice xs base room
  sz = br_read(s, sz)
  n = br_answer(s, sz)
  if n < 0
    ret
  end
  ; its own address behind it, as a remark: what it names is meant from there (pw_url, apps/webpics.p)
  bx = static BRX
  bl = static BRXL
  i = bg(B_XI) - 1
  un = bl.u64[i]
  if n + un + 8 < room
    s[n] = 47
    s[n + 1] = 42
    for j 0 un
      s[n + 2 + j] = bx[i * BR_XW + j]
    end
    s[n + 2 + un] = 42
    s[n + 3 + un] = 47
    n += un + 4
  end
  x = static WXR
  x.u64[k * 2] = base
  x.u64[k * 2 + 1] = base + n
  xp = static BRXP
  x.u64[WXS_N * 2 + k] = xp.u64[i]
  wg_set(G_XSN, k + 1)
  wg_set(G_XEND, base + n)
  s = slice xs base n
  br_imports(s, i + 1, k + 1)
  bg_set(B_LW, 0)
  pj_set(2, 1)
endfn

; the answer for the picture of row r: decoded here, in the browser's own process, laid out at the size the page gives
; it, made that size and handed to the desktop, which only ever sees finished pixels
fn br_pic_done code:i64 r:i64
  wi_set(r, 1, 3)
  if code != 0
    ret
  end
  sz = page_size()
  if sz > BR_VD
    ret
  end
  vd = static VD
  s = slice vd 0 BR_VD
  sz = br_read(s, sz)
  n = br_answer(s, sz)
  if n < 16
    ret
  end
  br_pic_bytes(r, n)
endfn

; the same for the file in VD[0, n), however it came. Every row that names the same address gets it
fn br_pic_bytes r:i64 n:i64
  wi_set(r, 1, 3)
  if n < 16
    ret
  end
  pg = static PIXG
  pg.u64[0] = 0
  pg.u64[7] = pw_behind(wi_get(r, 0), 1) ^ 0xffffff
  vector = 0
  rc = picx_load(0, n)
  pg.u64[7] = 0
  pw = pic_get(PC_OW)
  ph = pic_get(PC_OH)
  iw = pic_get(PC_SW)
  ih = pic_get(PC_SH)
  if rc != 0
    if svg_size(0, n) != 0
      ret
    end
    vector = 1
    iw = sg(SG_W)
    ih = sg(SG_H)
    pw = iw
    ph = ih
  end
  if pw * ph == 0
    ret
  end
  if wi_get(r, 8) == 3
    if vector != 0
      ; drawn at the size the box wants
      src = wg(G_CSRC)
      end_ = wg(G_CEND)
      pw_size(wi_get(r, 0), iw, ih, wi_get(r, 5), wi_get(r, 6))
      wg_set(G_CSRC, src)
      wg_set(G_CEND, end_)
      g = static PWR
      pw = g.u64[6]
      ph = g.u64[7]
      while br_toobig(pw, ph) != 0
        pw = pw / 2
        ph = ph / 2
      end
      if svg_draw(wmax(pw, 1), wmax(ph, 1), pw_behind(wi_get(r, 0), 1)) != 0
        ret
      end
    end
    pw_backdone(r, (wmax(pw, 1) << 32) | wmax(ph, 1), iw, ih)
    ret
  end
  h = wi_get(r, 11)
  rows = wg(G_IMN)
  for k 0 rows
    same = 0
    if k == r
      same = 1
    end
    if h != 0
      if wi_get(k, 8) == 0
        if wi_get(k, 11) == h
          same = 1
        end
      end
    end
    if same != 0
      wi_set(k, 3, iw)
      wi_set(k, 4, ih)
      wi_set(k, 1, 1)
    end
  end
  ; how large does the page want them
  vw = bg(B_LW)
  if vw == 0
    vw = bg(B_VW)
  end
  if vw == 0
    vw = 800
  end
  web_layout(vw, wmax(bg(B_VH), 20))
  bg_set(B_LW, 0)
  fn0 = wg(G_FRN)
  for q 0 rows
    if wi_get(q, 1) == 1
      node = wi_get(q, 0)
      dw = 0
      dh = 0
      for k 0 fn0
        if fr(k, FR_NODE) == node
          if fr(k, FR_KIND) == FK_BOX
            dw = fr(k, FR_W)
            dh = fr(k, FR_H)
          end
        end
      end
      wi_set(q, 1, 3)
      ok = 1
      if dw < 1
        ok = 0
      end
      if dh < 1
        ok = 0
      end
      if dw > 4000
        ok = 0
      end
      if dh > 2000
        ok = 0
      end
      under = pw_behind(node, 1)
      if ok != 0
        if vector != 0
          pw = dw
          ph = dh
          while br_toobig(pw, ph) != 0
            pw = pw / 2
            ph = ph / 2
          end
          pw = wmax(pw, 1)
          ph = wmax(ph, 1)
          if svg_draw(pw, ph, under) != 0
            ok = 0
          end
        end
      end
      if ok != 0
        k = pw_give(q, (pw << 32) | ph, dw, dh, wd_rad(node, dw, dh), under)
      end
    end
  end
endfn

; what a drawing cannot be worked out at in one go
fn br_toobig w:i64 h:i64 -> i64
  if h > 480
    ret 1
  end
  if w > 2000
    ret 1
  end
  ret 0
endfn

; the pictures behind boxes that came into view: asked for, now that the network is free. 1 when there are any
fn br_backs -> i64
  rows = wg(G_IMN)
  x = static BRX
  xl = static BRXL
  xk = static BRXK
  t = static BRT
  b = static BRB
  o = static BRO
  u = static BRU
  cnt = 0
  for r 0 rows
    ask = 0
    if wi_get(r, 8) == 3
      if wi_get(r, 1) == 0
        if cnt < BR_XN
          ask = 1
        end
      end
    end
    if ask != 0
      m = pw_url(r, b)
      wi_set(r, 1, 3)
      data = 0
      if m > 5
        if b[4] == 58
          if w_lower(b[0]) == 100
            data = 1
          end
        end
      end
      if data != 0
        if cnt == 0
          ; one at a time: its bytes stay in BRB until it is read
          pws(7, m)
          wi_set(r, 1, 0)
          br_pic_bytes(r, br_data(0, m, 1))
          ret 1
        end
        wi_set(r, 1, 0)
      else
        m = wmin(m, 3000)
        for i 0 m
          t[i] = b[i]
        end
        k = 0
        un = pw_base(r)
        if un > 0
          ; from the address of its style sheet
          base = slice b 0 un
          k = br_resolve(base, m)
        else
          un = bg(B_ULEN)
          base = slice u 0 un
          k = br_resolve(base, m)
        end
        if k >= 9
          if k <= BR_XW
            for i 0 k
              x[cnt * BR_XW + i] = o[i]
            end
            xl.u64[cnt] = k
            xk.u64[cnt] = r + 1
            cnt += 1
          end
        end
      end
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

; the answer for the thing asked for besides the page; then the next one
fn br_extra_done code:i64
  i = bg(B_XI)
  bg_set(B_XI, i + 1)
  xk = static BRXK
  k = xk.u64[i]
  if k == 0
    br_sheet_done(code)
  else
    br_pic_done(code, k - 1)
    bg_set(B_LW, 0)
    pj_set(2, 1)
  end
  br_sheet_next()
endfn

; a picture's pixels on the screen: slot | zoom << 8, x << 32 | y, w << 16 | h, and the slot's pixel at that corner (x << 32 | y)
fn pic_show sz:i64 xy:i64 wh:i64 sxy:i64
  x = sar(xy, 32)
  y = sar(xy << 32, 32)
  pl_put(28 | (sz << 32), x, y, wh, sxy)
endfn

; ---------------------------------------------------------------- forms
; one byte of a field's name or value onto BRB at k, written as an address carries it (letters, digits and - _ . ~ as
; they are, a blank as +, the rest as % and two hex digits). Returns the new end; nothing is added past B_LIM
fn br_enc k:i64 c:i64 -> i64
  o = static BRB
  if k > bg(B_LIM)
    ret k
  end
  plain = 0
  if c >= 48
    if c <= 57
      plain = 1
    end
  end
  if c >= 65
    if c <= 90
      plain = 1
    end
  end
  if c >= 97
    if c <= 122
      plain = 1
    end
  end
  if c == 45
    plain = 1
  end
  if c == 95
    plain = 1
  end
  if c == 46
    plain = 1
  end
  if c == 126
    plain = 1
  end
  if c == 32
    c = 43
    plain = 1
  end
  if plain != 0
    o[k] = c
    ret k + 1
  end
  if c > 126
    c = 63
  end
  hi = c >> 4
  lo = c & 15
  o[k] = 37
  o[k + 1] = hi + 48
  if hi > 9
    o[k + 1] = hi + 55
  end
  o[k + 2] = lo + 48
  if lo > 9
    o[k + 2] = lo + 55
  end
  ret k + 3
endfn

; field n of the form onto BRB at k, as name=value after B_SEP (0 for none), which is & from then on.
; by: the button that was pressed (other buttons say nothing). Returns the new end
fn br_pair n:i64 k:i64 by:i64 -> i64
  tag = nd(n, N_TAG)
  if wv_off(n) != 0
    ret k
  end
  take = 0
  if wv_typed(n) != 0
    take = 1
  end
  if tag == TG_SELECT
    take = 1
  end
  if tag == TG_INPUT
    ty = na_word(n, HA_TYPE)
    if ty == KW_HIDDEN
      take = 1
    end
    if ty == KW_RANGE
      take = 1
    end
    if ty == HA_COLOR
      take = 1
    end
    if wv_tickable(n) != 0
      take = wv_ticked(n)
    end
  end
  if n == by
    take = 1
  end
  if take == 0
    ret k
  end
  kn = na_find(n, HA_NAME)
  if kn < 0
    ret k
  end
  if na_len(kn) == 0
    ret k
  end
  if tag == TG_SELECT
    ; each row that is chosen
    many = 0
    if na_find(n, HA_MULTIPLE) >= 0
      many = 1
    end
    c = wv_chosen(n)
    i = 0
    q = wv_next(n, n)
    while q != 0
      if nd(q, N_TAG) == TG_OPTION
        on = 0
        if i == c
          on = 1
        end
        if many != 0
          on = wv_on(q, HA_SELECTED)
        end
        if na_find(q, HA_DISABLED) >= 0
          on = 0
        end
        if on != 0
          k = br_pair1(q, k, kn)
        end
        i += 1
      end
      q = wv_next(n, q)
    end
    ret k
  end
  ret br_pair1(n, k, kn)
endfn

; name kn = what field or row n holds
fn br_pair1 n:i64 k:i64 kn:i64 -> i64
  ty = na_word(n, HA_TYPE)
  o = static BRB
  tx = static WTX
  if k > bg(B_LIM)
    ret k
  end
  if bg(B_SEP) != 0
    o[k] = bg(B_SEP)
    k += 1
  end
  bg_set(B_SEP, 38)
  a = na_off(kn)
  m = na_len(kn)
  for i 0 m
    k = br_enc(k, tx[a + i])
  end
  o[k] = 61
  k += 1
  r = wv_find(n)
  if wv_tickable(n) != 0
    r = 0 - 1
  end
  if nd(n, N_TAG) == TG_TEXTAREA
    r = wv_row(n)
  end
  if nd(n, N_TAG) == TG_OPTION
    r = 0 - 1
    if na_find(n, HA_VALUE) < 0
      wv_words(n)
      a = wg(G_BOFF)
      m = wg(G_BLEN)
      for i 0 m
        k = br_enc(k, tx[a + i])
      end
      ret k
    end
  end
  if r >= 0
    v = static WFV
    m = wv_len(r)
    a = wv_get(r, 2)
    for i 0 m
      if v[a + i] == 10
        k = br_enc(k, 13)
      end
      k = br_enc(k, v[a + i])
    end
    ret k
  end
  kv = na_find(n, HA_VALUE)
  if kv >= 0
    a = na_off(kv)
    m = na_len(kv)
    for i 0 m
      k = br_enc(k, tx[a + i])
    end
  else
    small = 0
    if ty == KW_CHECKBOX
      small = 1
    end
    if ty == KW_RADIO
      small = 1
    end
    if small != 0
      k = br_enc(k, 111)
      k = br_enc(k, 110)
    end
  end
  ret k
endfn

; 1 when node n stands inside node form
fn br_inside n:i64 form:i64 -> i64
  a = nd(n, N_PAR)
  while a > 1
    if a == form
      ret 1
    end
    a = nd(a, N_PAR)
  end
  ret 0
endfn

; send the form that field fd stands in: as a question in the address (GET), or its fields in the body when the form says so
; (POST), as a sign-in does. by: the button pressed, 0 for Enter
fn br_submit fd:i64 by:i64
  form = nd(fd, N_PAR)
  while form > 1
    if nd(form, N_TAG) == TG_FORM
      break
    end
    form = nd(form, N_PAR)
  end
  if form <= 1
    ret
  end
  post = 0
  if na_word(form, HA_METHOD) == KW_POST
    post = 1
  end
  t = static BRT
  tx = static WTX
  m = 0
  k = na_find(form, HA_ACTION)
  if k >= 0
    off = na_off(k)
    m = wmin(na_len(k), 2000)
    for i 0 m
      t[i] = tx[off + i]
    end
  end
  u = static BRU
  un = bg(B_ULEN)
  if un == 0
    ret
  end
  base = slice u 0 un
  n = br_resolve(base, m)
  if n == 0
    ret
  end
  ; the question the address had, and any place on the page, give way to the form's
  o = static BRO
  e = 0
  while e < n
    c = o[e]
    if c == 63
      if post == 0
        break
      end
    end
    if c == 35
      break
    end
    e += 1
  end
  sep = 63
  lim = 2900 - e
  if post != 0
    sep = 0
    lim = BR_FMAX - 8
  end
  if lim < 1
    ret
  end
  bg_set(B_LIM, lim)
  bg_set(B_SEP, sep)
  k = 0
  nn = wg(G_NN)
  for q 2 nn
    if nd(q, N_KIND) == NK_EL
      if br_inside(q, form) != 0
        k = br_pair(q, k, by)
      end
    end
  end
  wv_focus(0)
  bg_set(B_FRAG, 0)
  if post != 0
    if k > lim
      ; more than one request may carry: half a form is not sent
      br_fail(5)
      ret
    end
    bg_set(B_PLEN, k)
    bg_set(B_BY, 2)
    br_go(e, 1)
    ret
  end
  a = static BRB
  for i 0 k
    o[e + i] = a[i]
  end
  bg_set(B_BY, 1)
  br_go(e + k, 1)
endfn

; ---------------------------------------------------------------- the window
fn web_init win:i64
  ww_stack()
  wgen_init()
  bg_set(B_HPOS, 0 - 1)
  bg_set(B_HN, 0)
  tb_init()
  sh_load()
  sk_load()
  br_start()
endfn

; what the app drawer was given for the web, if anything: it is taken as if typed into the address bar
fn br_handed
  ; into a place of its own first: with nothing handed over, what comes back is not the drawer's
  b = static BRT
  o = slice b 0 200
  n = page_first(o)
  if n > 0
    if bg(B_STATE) != BS_START
      ; a page that is open stays: this gets a tab of its own
      tb_new()
    end
    e = static BRE
    for i 0 n
      e[i] = b[i]
    end
    bg_set(B_ELEN, n)
    br_typed()
  end
endfn

; the pointer moved over the page: a rule may care (:hover), and a film shows its controls under it
fn br_pointed
  if wg(G_HVN) == 0
    if mm(MM_ST) == 0
      ret
    end
  end
  p = env(147)
  n = 0
  if p != 0
    y = ((p - 1) & 0xffffffff) - TITLEH - BR_TOOL
    x = (p - 1) >> 32
    if y >= 0
      if y < bg(B_VH)
        if x < bg(B_VW)
          n = wd_hit(x - 1, y + bg(B_SY))
        end
      end
    end
  end
  ; what the engine made itself (::before) stands for what it is in; G_NN0 is 0 while there is no page laid out
  if wg(G_NN0) == 0
    n = 0
  end
  while n > 0
    if n < wg(G_NN0)
      break
    end
    n = nd(n, N_PAR)
  end
  if ws_moved(G_HOV, wg(G_HOV), n) != 0
    bg_set(B_LW, 0)
  end
endfn

fn web_tick win:i64
  sk_turn()
  if bg(B_STATE) == BS_PAGE
    mm_auto()
  end
  if mm_tick() != 0
    ; the network works for a film: the scripts go on, everything else that is to be fetched waits
    if bg(B_STATE) == BS_PAGE
      br_pointed()
      n = ww_turn()
    end
    ret
  end
  if bg(B_STATE) == BS_PAGE
    br_pointed()
  end
  if bg(B_STATE) == BS_PAGE
    if ww_turn() != 0
      ret
    end
    if ww(4) != 0
      ; the network works for a script
      s = page_state()
      if s >= 10
        wk_got(s - 10)
        ww_done(s - 10)
        ww_after()
      end
      if s == 0
        ww_done(5)
      end
      ret
    end
  end
  if bg(B_XLOAD) != 0
    if bg(B_STATE) == BS_PAGE
      if bg(B_XLOAD) == 2
        br_sheet_next()
        ret
      end
      s = page_state()
      if s >= 10
        wk_got(s - 10)
        br_extra_done(s - 10)
      end
      if s == 0
        bg_set(B_XI, bg(B_XI) + 1)
        br_sheet_next()
      end
    else
      bg_set(B_XLOAD, 0)
    end
    ret
  end
  if bg(B_STATE) != BS_LOADING
    ; pictures the last painting asked for
    if bg(B_STATE) == BS_PAGE
      if ww_net() != 0
        ret
      end
      if ww_pics() != 0
        ret
      end
    end
    k = pw_work(12)
    if bg(B_STATE) == BS_PAGE
      if bg(B_PLAIN) == 0
        k = br_backs()
      end
    end
    ; a look now and then (about twice a second) for something the app drawer hands over
    bg_set(B_POLL, bg(B_POLL) + 1)
    if bg(B_POLL) >= 8
      bg_set(B_POLL, 0)
      br_handed()
    end
    ret
  end
  if bg(B_PEND) != 0
    ; the page waits until the network is free
    q = static BRQ
    qn = bg(B_QLEN)
    a = slice q 0 qn
    r = br_ask(a, 0)
    if r == 0
      ret
    end
    if r < 0
      br_fail(7)
      ret
    end
    bg_set(B_PEND, 0)
    ret
  end
  s = page_state()
  if s >= 10
    wk_got(s - 10)
    br_done(s - 10)
  end
  if s == 0
    ; the desktop no longer knows of the request
    br_fail(5)
  end
endfn

fn br_scroll d:i64
  if wg(G_POP) != 0
    ; the open list moves, not the page under it
    s = 3
    if d < 0
      s = 0 - 3
    end
    wg_set(G_POPT, wmax(wg(G_POPT) + s, 0))
    ret
  end
  y = bg(B_SY) + d
  if y < 0
    y = 0
  end
  bg_set(B_SY, y)
endfn

; what is typed into the field for looking is looked for; jump 1: from where the page stands
fn br_look jump:i64
  s = static BRS
  f = static WFQ
  n = bg(B_FDN)
  for i 0 n
    f[i] = w_lower(s[i])
  end
  wg_set(G_FQN, n)
  wd_search()
  if jump != 0
    if wg(G_FQC) > 0
      wd_match_from(bg(B_SY))
      br_look_go(0)
    end
  end
endfn

; d places on (-1: back), round at the end, and the page moves so that it can be seen
fn br_look_go d:i64
  c = wg(G_FQC)
  if c == 0
    ret
  end
  k = (wg(G_FQK) + d + c) % c
  wg_set(G_FQK, k)
  y = wd_match_y(k)
  vh = bg(B_VH)
  if y > bg(B_SY) + 56
    if y + 40 < bg(B_SY) + vh
      ret
    end
  end
  bg_set(B_SY, wmax(y - vh / 3, 0))
endfn

; the bookmarks and the history, in this tab when it is empty, else in a new one
fn br_shelf
  if bg(B_STATE) != BS_START
    if tb_new() == 0
      ret
    end
  end
  sh_page()
  bg_set(B_FOCUS, 0)
endfn

; the mark for a bookmark at (x, y): full when the page has one
fn br_ribbon x:i64 y:i64
  full = 0
  n = bg(B_ULEN)
  if bg(B_STATE) == BS_PAGE
    if n > 0
      a = static BRU
      u = slice a 0 n
      if sh_find(0, u) >= 0
        full = 1
      end
    end
  end
  col = th_muted()
  if full != 0
    col = th_acc()
  end
  rrect(x, y, 14, 18, pk(2, col, 256))
  if full == 0
    rrect(x + 2, y + 2, 10, 16, pk(0, th_card(), 256))
  end
  for i 0 5
    rrect(x + 7 - 5 + i, y + 18 - i, 10 - i * 2, 1, pk(0, th_card(), 256))
    if full == 0
      rrect(x + 7 - 5 + i - 1, y + 17 - i, 2, 1, pk(0, col, 256))
      rrect(x + 7 + 5 - i - 1, y + 17 - i, 2, 1, pk(0, col, 256))
    end
  end
endfn

fn br_look_open
  st = bg(B_STATE)
  if st != BS_PAGE
    if st != BS_START
      ret
    end
  end
  bg_set(B_FIND, 1)
  bg_set(B_FDF, 1)
  bg_set(B_FOCUS, 0)
  wv_focus(0)
  br_look(1)
endfn

fn br_look_close
  bg_set(B_FIND, 0)
  wg_set(G_FQN, 0)
  wg_set(G_FQC, 0)
endfn

fn br_look_key c:i64 mods:i64
  if c == 27
    br_look_close()
    ret
  end
  if c == 10
    c = 13
  end
  if c == 13
    d = 1
    if mods & 8 != 0
      d = 0 - 1
    end
    br_look_go(d)
    ret
  end
  ok = 0
  if c == 8
    ok = 1
  end
  if c >= 32
    if c <= 126
      ok = 1
    end
  end
  if ok != 0
    s = static BRS
    if bg(B_FDF) != 0
      bg_set(B_FDN, 0)
    end
    bg_set(B_FDF, 0)
    bg_set(B_FDN, uw_edit(s, bg(B_FDN), 100, c))
    br_look(1)
  end
endfn

; v in digits into BRT at p; returns where they end
fn br_dig p:i64 v:i64 -> i64
  t = static BRT
  d = 1
  while v / d >= 10
    d = d * 10
  end
  while d > 0
    t[p] = 48 + v / d % 10
    p += 1
    d = d / 10
  end
  ret p
endfn

; the field for looking, over the top right of the page: the words, which place of how many, back, on, and away
fn br_look_draw vw:i64 top:i64
  w = wmin(360, vw - 8)
  x = vw - w - 4
  y = top + 4
  rrect(x, y, w, 48, pk(8, th_card(), 256))
  edged(x, y, w, 48, 8)
  s = static BRS
  n = bg(B_FDN)
  q = slice s 0 n
  own = 1
  if bg(B_FOCUS) != 0
    own = 0
  end
  if wg(G_FOCUSN) != 0
    own = 0
  end
  fw = wmax(w - 194, 40)
  tfield(x + 6, y + 6, fw, q, own)
  hit(31, x, y, w, 48)
  t = static BRT
  c = wg(G_FQC)
  k = 0
  if c > 0
    k = wg(G_FQK) + 1
  end
  p = br_dig(0, k)
  t[p] = 47
  p = br_dig(p + 1, c)
  r = slice t 0 p
  dt(F_SMALL, x + fw + 14, y + 15, r, th_muted())
  t[60] = 130
  t[61] = 131
  t[62] = 140
  bx = x + w - 112
  for i 0 3
    at = 60 + i
    b = slice t at 1
    btns(32 + i, bx + i * 36, y + 6, 32, b)
  end
endfn

; field n has the keys from now on (0: none has), with the caret at its end
fn wv_focus n:i64
  wg_set(G_FOCUSN, n)
  wg_set(G_POP, 0)
  wg_set(G_BEHIND, 0)
  wg_set(G_SELB, 0)
endfn

; row k of list n was chosen by the person: the scripts of the page hear of it
fn br_choose n:i64 k:i64
  wg_set(G_POP, 0)
  if k < 0
    ret
  end
  if pj(0) != 0
    ww_chosen(n, k)
    ret
  end
  wv_pick(n, k)
endfn

; a press while a list is open, or on one: 1 when that was all it did
fn br_pop_press x:i64 y:i64 -> i64
  if wg(G_POP) == 0
    ret 0
  end
  k = wv_pop_at(x, y)
  if k == 0 - 2
    ret 1
  end
  br_choose(wg(G_FOCUSN), k)
  ret 1
endfn

; which row of list n, which shows its rows, is y pixels down from its top: its number among the options, -1 for none
fn br_row_at n:i64 y:i64 -> i64
  r = (y - st(n, S_BT) - wl_res(st(n, S_PT), 0)) / wmax(wl_lh(n), 1)
  i = 0
  q = wv_next(n, n)
  while q != 0
    opt = 0
    if nd(q, N_TAG) == TG_OPTION
      opt = 1
    end
    if r == 0
      if opt == 0
        ret 0 - 1
      end
      if na_find(q, HA_DISABLED) >= 0
        ret 0 - 1
      end
      ret i
    end
    r -= 1
    i += opt
    q = wv_next(n, q)
  end
  ret 0 - 1
endfn

; a key in field n of a page without scripts that one does not type into, or that wv_edit has no use for: 1 when it was used up
fn br_field_key n:i64 c:i64 -> i64
  tag = nd(n, N_TAG)
  go = 0
  if c == 13
    go = 1
  end
  if c == 10
    go = 1
  end
  press = 0
  if c == 32
    press = 1
  end
  if go != 0
    press = 1
  end
  if tag == TG_SELECT
    k = wv_chosen(n)
    if press != 0
      if wv_rows(n) == 0
        wv_open(n)
      end
      ret 1
    end
    i = k
    if c == 202
      i = wv_step(n, k, 0 - 1)
    end
    if c == 203
      i = wv_step(n, k, 1)
    end
    if c > 32
      if c < 127
        i = wv_letter(n, k, c)
      end
    end
    if i == k
      ret 0
    end
    if na_find(n, HA_MULTIPLE) < 0
      wv_pick(n, i)
    end
    ret 1
  end
  if wv_tickable(n) != 0
    if c == 32
      wv_tick(n)
      ret 1
    end
  end
  if na_word(n, HA_TYPE) == KW_RANGE
    d = 0
    if c == 200
      d = 0 - 1
    end
    if c == 202
      d = 1
    end
    if c == 201
      d = 1
    end
    if c == 203
      d = 0 - 1
    end
    if d != 0
      wv_value_set(n, wv_value(n, (wv_milli(n, HA_MIN, 0) + wv_milli(n, HA_MAX, 100000)) / 2) + d * wv_milli(n, HA_STEP, 1000))
      ret 1
    end
  end
  pressed = 0
  if tag == TG_BUTTON
    pressed = 1
  end
  if tag == TG_INPUT
    pressed = wv_press(n)
  end
  if pressed != 0
    if press != 0
      br_button(n)
      ret 1
    end
    ret 0
  end
  if go != 0
    br_submit(n, 0)
    ret 1
  end
  ret 0
endfn

; button n of a page without scripts is pressed
fn br_button n:i64
  ty = na_word(n, HA_TYPE)
  if ty == TG_BUTTON
    ret
  end
  if ty == KW_RESET
    ; the fields are as the page came
    f = wg(G_FOCUSN)
    wv_none()
    wv_focus(f)
    ret
  end
  br_submit(n, n)
endfn

; Tab: the keys go to the next field, after the last one to the first; what stands in it is selected
fn br_field_next fd:i64
  nn = wg(G_NN)
  n = fd
  for i 2 nn
    n += 1
    if n >= nn
      n = 2
    end
    if wv_stop(n) != 0
      wv_focus(n)
      if wv_typed(n) != 0
        r = wv_row(n)
        if r >= 0
          wg_set(G_SELB, wv_len(r))
        end
      end
      ret
    end
  end
endfn

fn web_key win:i64 c:i64 mods:i64
  if wk_key(c, mods) != 0
    ret
  end
  if c == 212
    br_scroll(0 - (mods >> 8) * 72)
    ret
  end
  if c == 213
    br_scroll((mods >> 8) * 72)
    ret
  end
  if mods == 4
    ; Ctrl with Page Up and Page Down goes along the tabs
    if c == 210
      tb_show((tb(TB_CUR) + tb(TB_CNT) - 1) % tb(TB_CNT))
      ret
    end
    if c == 211
      tb_show((tb(TB_CUR) + 1) % tb(TB_CNT))
      ret
    end
  end
  past = 0
  if c >= 210
    past = 1
    if wg(G_FOCUSN) != 0
      if (bg(B_FOCUS) | bg(B_FIND)) == 0
        ; an open list and the text of a field have their own ends
        if wg(G_POP) != 0
          past = 0
        end
        if c == 214
          if pj(0) == 0
            if wv_typed(wg(G_FOCUSN)) != 0
              past = 0
            end
          end
        end
      end
    end
  end
  if past != 0
    if pj(0) != 0
      if (bg(B_FOCUS) | bg(B_FIND)) == 0
        if bg(B_STATE) == BS_PAGE
          if ww_key(c, mods) != 0
            ret
          end
        end
      end
    end
    ; the page moves also while the address bar or a field has the keys
    br_scroll_key(c, mods)
    ret
  end
  if mods == 12
    if c == 43
      br_zoom(1)
    end
    if c | 32 == 110
      if tb_new() != 0
        bg_set(B_PRIV, 1)
      end
    end
    ret
  end
  if mods == 4
    if c == 115
      ; save: the file that is offered, or the page that is shown, asked for once more to have it as it came
      if bg(B_STATE) == BS_OFFER
        br_save()
        ret
      end
      if bg(B_STATE) == BS_PAGE
        br_again(1)
      end
      ret
    end
    if c == 116
      tb_new()
      ret
    end
    if c == 119
      tb_close(tb(TB_CUR))
      ret
    end
    if c >= 49
      if c <= 56
        tb_show(c - 49)
        ret
      end
    end
    if c == 61
      br_zoom(1)
      ret
    end
    if c == 45
      br_zoom(0 - 1)
      ret
    end
    if c == 48
      br_zoom(0)
      ret
    end
    if c == 100
      sh_star()
      ret
    end
    if c == 97
      ; all of the field that has the keys: the next key writes over it
      if bg(B_FOCUS) != 0
        bg_set(B_FRESH, 1)
        ret
      end
      if bg(B_FIND) != 0
        bg_set(B_FDF, 1)
        ret
      end
    end
    if c == 104
      br_shelf()
      ret
    end
    if c == 102
      br_look_open()
      ret
    end
    if c == 108
      bg_set(B_FOCUS, 1)
      bg_set(B_FRESH, 1)
      ret
    end
    if c == 114
      if bg(B_ULEN) != 0
        u = static BRU
        o = static BRO
        n = bg(B_ULEN)
        for i 0 n
          o[i] = u[i]
        end
        br_go(n, 1)
      end
      ret
    end
  end
  if mods == 2
    if c == 200
      br_step(0 - 1)
      ret
    end
    if c == 201
      br_step(1)
      ret
    end
  end
  fd = wg(G_FOCUSN)
  if bg(B_FOCUS) != 0
    fd = 0
  end
  if wg(G_POP) != 0
    if fd != 0
      k = wv_pop_key(c)
      if k >= 0
        br_choose(fd, k)
      end
      ret
    end
  end
  if pj(0) != 0
    if (bg(B_FOCUS) | bg(B_FIND)) == 0
      if bg(B_STATE) == BS_PAGE
        ; a page with scripts hears of the key first, and does with its fields what is to be done
        if ww_key(c, mods) != 0
          ret
        end
        fd = 0
      end
    end
  end
  if c == 9
    if fd == 0
      if (bg(B_FOCUS) | bg(B_FIND)) == 0
        if bg(B_STATE) == BS_PAGE
          br_field_next(1)
        end
        ret
      end
    end
  end
  if fd != 0
    ; a field of the page has the keys
    if c == 27
      wv_focus(0)
      ret
    end
    if c == 9
      br_field_next(fd)
      ret
    end
    if wv_typed(fd) != 0
      if wv_edit(fd, c, mods) != 0
        ret
      end
    end
    if br_field_key(fd, c) != 0
      ret
    end
    if wv_typed(fd) != 0
      ret
    end
  end
  if bg(B_FOCUS) != 0
    if c == 13
      br_typed()
      ret
    end
    if c == 10
      br_typed()
      ret
    end
    if c == 27
      bg_set(B_FOCUS, 0)
      br_edit_is_url()
      ret
    end
    ok = 0
    if c == 8
      ok = 1
    end
    if c >= 32
      if c <= 126
        ok = 1
      end
    end
    if ok != 0
      e = static BRE
      if bg(B_FRESH) != 0
        bg_set(B_ELEN, 0)
      end
      bg_set(B_FRESH, 0)
      bg_set(B_ELEN, uw_edit(e, bg(B_ELEN), 2000, c))
    end
    ret
  end
  if bg(B_FIND) != 0
    br_look_key(c, mods)
    ret
  end
  br_scroll_key(c, mods)
  if c == 8
    br_step(0 - 1)
  end
endfn

; the keys that move the page, and the wheel
fn br_scroll_key c:i64 mods:i64
  page = wmax(bg(B_VH) - 60, 40)
  if c == 210
    br_scroll(0 - page)
  end
  if c == 211
    br_scroll(page)
  end
  if c == 214
    br_scroll(wg(G_DOCH))
  end
  if c == 203
    br_scroll(60)
  end
  if c == 202
    br_scroll(0 - 60)
  end
  if c == 32
    if mods == 8
      br_scroll(0 - page)
    else
      br_scroll(page)
    end
  end
  if c == 208
    bg_set(B_SY, 0)
  end
endfn

fn web_click win:i64 h:i64 x:i64 y:i64
  if wk_hit(h) != 0
    ret
  end
  top = TITLEH + BR_TOOL
  if h == 4
    if bg(B_FOCUS) == 0
      bg_set(B_FRESH, 1)
    end
    bg_set(B_FOCUS, 1)
    ret
  end
  bg_set(B_FOCUS, 0)
  if h >= 10
    if h < 18
      tb_show(h - 10)
    end
    if h >= 20
      if h < 28
        tb_close(h - 20)
      end
    end
    if h == 30
      tb_new()
    end
    if h == 35
      sh_star()
    end
    if h == 36
      br_shelf()
    end
    if h == 31
      wv_focus(0)
    end
    if h == 32
      br_look_go(0 - 1)
    end
    if h == 33
      br_look_go(1)
    end
    if h == 34
      br_look_close()
    end
    ret
  end
  if h == 2
    br_step(0 - 1)
  end
  if h == 3
    br_step(1)
  end
  if h == 7
    br_send()
  end
  if h == 8
    br_save()
    ret
  end
  st = bg(B_STATE)
  shown = 0
  if st == BS_START
    shown = 1
  end
  if st == BS_PAGE
    shown = 1
  end
  if shown == 0
    ret
  end
  vh = wmax(bg(B_VH), 1)
  if h == 6
    bg_set(B_SY, wmax((y - top) * wg(G_DOCH) / vh - vh / 2, 0))
  end
  if h == 1
    py = y - top + bg(B_SY)
    if br_pop_press(x, y) != 0
      ret
    end
    if pj(0) != 0
      ww_press(x, y - top, py)
      ret
    end
    wv_focus(0)
    fd = wd_field_at(x - 1, py)
    if fd != 0
      if wv_off(fd) != 0
        ret
      end
      wv_focus(fd)
      br_press_field(fd, x, y)
      ret
    end
    a = wd_link_at(x - 1, py)
    if a != 0
      br_link(a)
    else
      a = mm_press(wd_hit(x - 1, py), x - 1, py)
    end
  end
endfn

; where on the page field n is drawn: the number of its piece, -1 when it is not
fn br_piece n:i64 -> i64
  fn0 = wg(G_FRN)
  for k 0 fn0
    if fr(k, FR_NODE) == n
      if fr(k, FR_KIND) == FK_BOX
        ret k
      end
    end
  end
  ret 0 - 1
endfn

; how far down the page its top is; one that stays put while the page moves counts from the top of what is seen
fn br_field_y n:i64 -> i64
  k = br_piece(n)
  if k < 0
    ret 0
  end
  y = fr(k, FR_Y)
  q = n
  while q > 1
    if st(q, S_POS) == 3
      ret y + bg(B_SY)
    end
    q = nd(q, N_PAR)
  end
  ret y
endfn

; the place in the text of field n under (x, y) of the window
fn br_spot n:i64 x:i64 y:i64 -> i64
  k = br_piece(n)
  if k < 0
    ret 0
  end
  if wg(G_FLB) != n
    ; it has not been drawn with the keys: it begins at its start
    fw = fr(k, FR_W)
    iy = br_field_y(n) - bg(B_SY) + TITLEH + BR_TOOL + st(n, S_BT) + wl_res(st(n, S_PT), fw)
    ix = fr(k, FR_X) + 1 + st(n, S_BL) + wl_res(st(n, S_PL), fw)
    w = fw - wv_edge(n, fw, 0)
    if st(n, S_ALIGN) != 0
      r = wv_row(n)
      if r >= 0
        d = wmax(w * 4 - wv_wide(wv_get(r, 2), 0, wv_len(r), st(n, S_FONT)), 0) / 4
        if st(n, S_ALIGN) == 1
          d = d / 2
        end
        if nd(n, N_TAG) != TG_TEXTAREA
          ix += d
        end
      end
    end
    wg_set(G_FLA, wv_at(ix, iy))
    wg_set(G_FLW, wmax(w * 4 - 48, 40))
    wg_set(G_FTOP, 0)
  end
  ret wv_under(n, x, y)
endfn

; a press at (x, y) of the window on field n, which has the keys now
fn br_press_field n:i64 x:i64 y:i64
  if wv_typed(n) != 0
    r = wv_row(n)
    if r >= 0
      wv_to(r, br_spot(n, x, y), 0)
    end
    ret
  end
  fx = 0
  fw = 1
  k = br_piece(n)
  if k >= 0
    fx = fr(k, FR_X)
    fw = fr(k, FR_W)
  end
  if wv_tickable(n) != 0
    wv_tick(n)
    if wg(G_CHN) != 0
      bg_set(B_LW, 0)
    end
    ret
  end
  if nd(n, N_TAG) == TG_SELECT
    if wv_rows(n) == 0
      wv_open(n)
      ret
    end
    k = br_row_at(n, y - TITLEH - BR_TOOL + bg(B_SY) - br_field_y(n))
    if k >= 0
      wv_pick(n, k)
    end
    ret
  end
  if na_word(n, HA_TYPE) == KW_RANGE
    lo = wv_milli(n, HA_MIN, 0)
    hi = wv_milli(n, HA_MAX, 100000)
    at = wmax(wmin(x - 1 - fx - 8, fw - 16), 0)
    wv_value_set(n, lo + (hi - lo) * at / wmax(fw - 16, 1))
    ret
  end
  if nd(n, N_TAG) == TG_BUTTON
    br_button(n)
    ret
  end
  if wv_press(n) != 0
    br_button(n)
  end
endfn

fn web_draw win:i64 w:i64 h:i64
  top = TITLEH + BR_TOOL
  vw = wmax(w - BR_SIDE, 120)
  vh = wmax(h - top - wk_h(h), 20)
  bg_set(B_VH, vh)
  bg_set(B_VW, vw)
  st = bg(B_STATE)
  if st == BS_OFFER
    rrect(0, top, w, vh, pk(0, 0xffffff, 256))
    br_offer_draw(w, top)
    st = BS_ERROR
  end
  if bg(B_STATE) == BS_ERROR
    rrect(0, top, w, vh, pk(0, 0xffffff, 256))
    dkc(F_ROWT, 0, w, top + 70, AT_BR_E1 + bg(B_ERR) - 1, 0x101418)
    if bg(B_QLEN) != 0
      btn(7, w / 2 - 70, top + 120, 140, AT_BR_AGAIN)
    end
  end
  if st != BS_ERROR
    ww_draw()
    if ws_moved(G_FOCS, wg(G_FOCS), wg(G_FOCUSN)) != 0
      bg_set(B_LW, 0)
    end
    if bg(B_LW) != vw
      web_layout(vw, vh)
      bg_set(B_LW, vw)
      pj_laid(vw, vh)
      if bg(B_FIND) != 0
        ; another page, or its lines are new
        br_look(0)
      end
      f = bg(B_FRAG)
      if f != 0
        y = wd_find(f)
        if y >= 0
          bg_set(B_SY, y)
        end
        bg_set(B_FRAG, 0)
      end
    end
    dh = wg(G_DOCH)
    sy = bg(B_SY)
    if sy > dh - vh
      sy = dh - vh
    end
    if sy < 0
      sy = 0
    end
    bg_set(B_SY, sy)
    ; one pixel in from the window's edge: the desktop leaves out text that starts on the edge itself
    wd_paint(1, top, sy, vh)
    rrect(vw, top, w - vw, vh, pk(0, 0xf1f3f6, 256))
    if dh > vh
      th = wmax(vh * vh / dh, 28)
      ty = top + sy * (vh - th) / (dh - vh)
      rrect(vw + 3, ty, w - vw - 6, th, pk(3, 0x9aa1ad, 256))
      hit(6, vw, top, w - vw, vh)
    end
    hit(1, 0, top, vw, vh)
    if bg(B_FIND) != 0
      br_look_draw(vw, top)
    end
  end
  wk_draw(w, h)
  ; the bar over the page
  bar = TITLEH + BR_TABS
  tb_draw(w)
  rrect(0, bar, w, BR_TOOL - BR_TABS, pk(0, th_card(), 256))
  rrect(0, top - 1, w, 1, pk(0, th_line(), 256))
  t = static BRT
  t[0] = 143
  t[1] = 138
  s = slice t 0 1
  btns(2, 12, bar + 8, 40, s)
  s2 = slice t 1 1
  btns(3, 58, bar + 8, 40, s2)
  e = static BRE
  en = bg(B_ELEN)
  fw = wmax(w - 210, 60)
  edged(w - 92, bar + 8, 36, 36, 8)
  br_ribbon(w - 81, bar + 17)
  hit(35, w - 92, bar + 8, 36, 36)
  t[2] = 133
  s3 = slice t 2 1
  btns(36, w - 48, bar + 8, 36, s3)
  if en == 0
    if bg(B_FOCUS) == 0
      edged(110, bar + 8, fw, 36, 8)
      dk(F_BODY, 122, bar + 16, AT_BR_HINT, th_muted())
      en = 0 - 1
    end
  end
  if en >= 0
    es = slice e 0 en
    tfield(110, bar + 8, fw, es, bg(B_FOCUS))
  end
  hit(4, 110, bar + 8, fw, 36)
  if st == BS_LOADING
    rrect(0, top - 3, w, 3, pk(0, th_acc(), 256))
    lw = dkw(F_SMALL, AT_BR_LOAD)
    if fw > lw + 160
      ; at the end of the address field, over an address that is long enough to reach there
      rrect(w - 114 - lw, bar + 12, lw + 8, 28, pk(4, th_card(), 256))
      dkr(F_SMALL, w - 110, bar + 17, AT_BR_LOAD, th_muted())
    end
  end
  ww_saydraw(w, h)
endfn
