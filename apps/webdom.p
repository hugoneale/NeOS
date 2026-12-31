; apps/webdom.p: from the bytes of a page to a tree. The first part of the page engine (webdom, webcss, weblay, webdraw).
; A page is written by strangers. Nothing here trusts it: every read and write is checked by the language, every table has an
; end that is tested before it is written to, and a page that is too large or too deep is cut, never followed past the end.
; No allocation: the tree lives in the tables below and is thrown away whole when the next page comes.
;   WSRC   the page as it came (UTF-8 or Latin-1)
;   WTX    its text as the fonts can draw it: ASCII and the sixteen signs of tools/mkassets.py, accents taken off, named and
;          numbered characters worked out, runs of blanks made one outside <pre>
;   WND    the nodes, 16 words each (N_ below); node 1 is the page itself
;   WAT    the attributes, 3 words each: the name's number, where its value is in WTX, how long
;   WCL    the numbers of the class names of every element
; Names (tags, attributes) are numbers: see tools/genweb.py.
const WMAXN 24000
const WMAXA 60000
const WMAXC 60000
const WSRC_MAX 3145728
const WTX_MAX 3145728
static WSRC 3145728
static WTX 3145728
static WND 3072000
static WAT 1440000
static WCL 480000
static WSTK 2048
static WG 2048
; where the style sheets inside the page are: start and end in WSRC, 64 of them
static WCSR 1024
; style sheets that came from files of their own (apps/web.p fetches them): their text, one after the other, and where
; each begins and ends. WG words G_XSN (how many) and G_XEND (bytes of WXS in use); a new page starts with none
const WXS_MAX 1048576
const WXS_N 8
static WXS 1048576
static WXR 256
const G_XSN 49
const G_XEND 50
; words of a node
const N_KIND 0
const N_TAG 1
const N_PAR 2
const N_FIRST 3
const N_LAST 4
const N_NEXT 5
; text: where in WTX and how long. Element: its first attribute and how many
const N_A 6
const N_B 7
const N_ID 8
const N_CLS 9
; the box layout gave it, in the page's own pixels
const N_X 10
const N_Y 11
const N_W 12
const N_H 13
const N_FL 14
const N_PREV 15
const NK_EL 1
const NK_TEXT 2
; words of WG
const G_NN 0
const G_TXN 1
const G_SRCN 2
const G_ATN 3
const G_SP 4
const G_CLN 5
const G_PRE 6
const G_TITLE 7
const G_TITLEN 8
const G_CSRN 9
const G_SEEN 10
; the style sheet being read: which table, and its end
const G_CSRC 11
const G_CEND 12
const G_RLN 13
const G_DCN 14
const G_SLN 15
const G_IMP 16
const G_VW 17
; how large the page is shown, in percent (0: as it is, 100). Outside the words a new page clears: it stays from page to page
const G_ZM 64
; words from 64 on stay when a page is read. G_STRICT 1: what is read was written by the tree of a page with scripts (apps/jsdom.p), every
; element with its end, so nothing is added or closed that is not there; G_STAGN counts its elements
const G_STRICT 65
const G_STAGN 66
const G_VH 18
; the line being filled (apps/weblay.p)
const G_LX4 19
const G_LW 20
const G_LY 21
const G_LX0 22
const G_LS 23
const G_LAL 24
const G_LSP 25
const G_PMB 26
const G_FRN 27
const G_DOCH 28
const G_DOCW 29
const G_LNW 30
const G_BASE 31
const G_BASEN 32
const G_DEPTH 33
const G_CUT 34
const G_LEMPTY 35

fn wg k:i64 -> i64
  g = static WG
  ret g.u64[k]
endfn

fn wg_set k:i64 v:i64
  g = static WG
  g.u64[k] = v
endfn

fn nd n:i64 k:i64 -> i64
  t = static WND
  ret t.u64[n * 16 + k]
endfn

fn nd_set n:i64 k:i64 v:i64
  t = static WND
  t.u64[n * 16 + k] = v
endfn

; a byte of the page, 0 past its end
fn sb i:i64 -> i64
  if i u>= wg(G_SRCN)
    ret 0
  end
  s = static WSRC
  ret s[i]
endfn

fn wt_put c:i64
  n = wg(G_TXN)
  if n u>= WTX_MAX
    wg_set(G_CUT, 1)
    ret
  end
  t = static WTX
  t[n] = c
  wg_set(G_TXN, n + 1)
endfn

fn w_lower c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; the number of a name in the page, capitals as small letters
fn wh_src a:i64 n:i64 -> i64
  h = 0xcbf29ce484222325
  for i 0 n
    c = w_lower(sb(a + i))
    h = (h ^ c) * 0x100000001b3
  end
  ret h
endfn

; the same, letters as they are
fn wh_srcx a:i64 n:i64 -> i64
  h = 0xcbf29ce484222325
  for i 0 n
    h = (h ^ sb(a + i)) * 0x100000001b3
  end
  ret h
endfn

; the number of n bytes of WTX: lo 1 takes capitals as small letters
fn wh_tx a:i64 n:i64 lo:i64 -> i64
  t = static WTX
  h = 0xcbf29ce484222325
  if a + n u> WTX_MAX
    ret 0
  end
  for i 0 n
    c = t[a + i]
    if lo != 0
      c = w_lower(c)
    end
    h = (h ^ c) * 0x100000001b3
  end
  ret h
endfn

fn w_alnum c:i64 -> i64
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  c = w_lower(c)
  if c >= 97
    if c <= 122
      ret 1
    end
  end
  ret 0
endfn

fn w_space c:i64 -> i64
  if c == 32
    ret 1
  end
  if c >= 9
    if c <= 13
      ret 1
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- characters
; what the fonts draw for a character above ASCII: up to four bytes packed lowest first, 0xff nothing, 0 they have nothing like it
fn wc_map cp:i64 -> i64
  if cp >= 0xa0
    if cp < 0x250
      d = static WCMD
      ret d.u32[cp - 0xa0]
    end
  end
  if cp >= 0x300
    if cp < 0x370
      ret 0xff
    end
  end
  s = static WCMS
  for i 0 WCMS_N
    if s.u32[i * 2] == cp
      ret s.u32[i * 2 + 1]
    end
  end
  ret 0
endfn

fn wc_emit cp:i64
  if cp < 128
    if cp >= 32
      wt_put(cp)
    end
    ret
  end
  if cp == 0xa0
    ; a space that does not part a line: drawn as a blank (every byte below 32 is), never taken for one
    wt_put(31)
    ret
  end
  v = wc_map(cp)
  if v == 0xff
    ret
  end
  if v == 0
    wt_put(63)
    ret
  end
  while v != 0
    wt_put(v & 255)
    v = v >> 8
  end
endfn

; a character of several bytes at i: drawn, and where the next one starts. A byte that is no UTF-8 is taken as Latin-1
fn wp_utf i:i64 -> i64
  c = sb(i)
  n = 0
  cp = c
  if c >= 0xf0
    n = 3
    cp = c & 7
  else
    if c >= 0xe0
      n = 2
      cp = c & 15
    else
      if c >= 0xc0
        n = 1
        cp = c & 31
      end
    end
  end
  for k 0 n
    d = sb(i + 1 + k)
    if d & 0xc0 != 0x80
      wc_emit(c)
      ret i + 1
    end
    cp = (cp << 6) | (d & 63)
  end
  wc_emit(cp)
  ret i + 1 + n
endfn

fn w_hexv c:i64 -> i64
  if c >= 48
    if c <= 57
      ret c - 48
    end
  end
  c = w_lower(c)
  if c >= 97
    if c <= 102
      ret c - 87
    end
  end
  ret -1
endfn

; '&' at i: the character it names is drawn, or the '&' itself. Returns where to go on
fn wp_ent i:i64 -> i64
  j = i + 1
  if sb(j) == 35
    j += 1
    base = 10
    if w_lower(sb(j)) == 120
      base = 16
      j += 1
    end
    cp = 0
    k = 0
    while k < 8
      v = w_hexv(sb(j))
      if v < 0
        break
      end
      if v >= base
        break
      end
      cp = cp * base + v
      j += 1
      k += 1
    end
    if k == 0
      wt_put(38)
      ret i + 1
    end
    if sb(j) == 59
      j += 1
    end
    wc_emit(cp)
    ret j
  end
  n = 0
  while n < 32
    if w_alnum(sb(j + n)) == 0
      break
    end
    n += 1
  end
  if n != 0
    hh = wh_srcx(j, n)
    e = static WENT
    for q 0 WENT_N
      if e.u64[q * 2] == hh
        j += n
        if sb(j) == 59
          j += 1
        end
        wc_emit(e.u64[q * 2 + 1])
        ret j
      end
    end
  end
  wt_put(38)
  ret i + 1
endfn

; the page's bytes [a, b) as text in WTX; col 1 makes every run of blanks one. Returns where it starts; it ends at G_TXN
fn wp_text a:i64 b:i64 col:i64 -> i64
  st = wg(G_TXN)
  i = a
  sp = 0
  while i < b
    c = sb(i)
    if c == 38
      i = wp_ent(i)
      sp = 0
    else
      if c < 128
        i += 1
        if w_space(c) != 0
          if col != 0
            if sp == 0
              wt_put(32)
            end
            sp = 1
          else
            if c == 10
              wt_put(10)
            end
            if c == 32
              wt_put(32)
            end
            if c == 9
              wt_put(32)
              wt_put(32)
            end
          end
        else
          sp = 0
          if c >= 32
            wt_put(c)
          end
        end
      else
        i = wp_utf(i)
        sp = 0
      end
    end
  end
  ret st
endfn

; ---------------------------------------------------------------- the tree
fn wp_top -> i64
  s = static WSTK
  ret s.u64[wg(G_SP) - 1]
endfn

; a new node, the last child of the element that is open. 0 when the table is full
fn wn_new kind:i64 tag:i64 -> i64
  n = wg(G_NN)
  if n >= WMAXN
    wg_set(G_CUT, 1)
    ret 0
  end
  wg_set(G_NN, n + 1)
  for k 0 16
    nd_set(n, k, 0)
  end
  p = wp_top()
  nd_set(n, N_KIND, kind)
  nd_set(n, N_TAG, tag)
  nd_set(n, N_PAR, p)
  l = nd(p, N_LAST)
  if l == 0
    nd_set(p, N_FIRST, n)
  else
    nd_set(l, N_NEXT, n)
    nd_set(n, N_PREV, l)
  end
  nd_set(p, N_LAST, n)
  ret n
endfn

fn wp_push n:i64
  sp = wg(G_SP)
  if sp >= 200
    ret
  end
  s = static WSTK
  s.u64[sp] = n
  wg_set(G_SP, sp + 1)
  if nd(n, N_TAG) == TG_PRE
    wg_set(G_PRE, wg(G_PRE) + 1)
  end
endfn

; close open elements until k are left
fn wp_popto k:i64
  s = static WSTK
  sp = wg(G_SP)
  while sp > k
    sp -= 1
    if nd(s.u64[sp], N_TAG) == TG_PRE
      wg_set(G_PRE, wg(G_PRE) - 1)
    end
  end
  wg_set(G_SP, sp)
endfn

; an element that a new one ends without being told: the nearest open t1 or t2, unless s1, s2 or a table stands between
fn wp_close t1:i64 t2:i64 s1:i64 s2:i64
  s = static WSTK
  k = wg(G_SP) - 1
  while k >= 1
    t = nd(s.u64[k], N_TAG)
    hit = 0
    if t == t1
      hit = 1
    end
    if t == t2
      hit = 1
    end
    if hit != 0
      wp_popto(k)
      ret
    end
    if t == s1
      ret
    end
    if t == s2
      ret
    end
    if t == TG_TABLE
      ret
    end
    k -= 1
  end
endfn

; 1 for an element whose start ends an open paragraph
fn wp_ends_p t:i64 -> i64
  r = 0
  if t == TG_P
    r = 1
  end
  if t == TG_DIV
    r = 1
  end
  if t == TG_UL
    r = 1
  end
  if t == TG_OL
    r = 1
  end
  if t == TG_DL
    r = 1
  end
  if t == TG_TABLE
    r = 1
  end
  if t == TG_PRE
    r = 1
  end
  if t == TG_HR
    r = 1
  end
  if t == TG_H1
    r = 1
  end
  if t == TG_H2
    r = 1
  end
  if t == TG_H3
    r = 1
  end
  if t == TG_H4
    r = 1
  end
  if t == TG_H5
    r = 1
  end
  if t == TG_H6
    r = 1
  end
  if t == TG_BLOCKQUOTE
    r = 1
  end
  if t == TG_FORM
    r = 1
  end
  if t == TG_SECTION
    r = 1
  end
  if t == TG_ARTICLE
    r = 1
  end
  if t == TG_ASIDE
    r = 1
  end
  if t == TG_HEADER
    r = 1
  end
  if t == TG_FOOTER
    r = 1
  end
  if t == TG_NAV
    r = 1
  end
  if t == TG_MAIN
    r = 1
  end
  if t == TG_ADDRESS
    r = 1
  end
  if t == TG_FIELDSET
    r = 1
  end
  if t == TG_FIGURE
    r = 1
  end
  if t == TG_FIGCAPTION
    r = 1
  end
  if t == TG_DETAILS
    r = 1
  end
  if t == TG_CENTER
    r = 1
  end
  if t == TG_MENU
    r = 1
  end
  ret r
endfn

fn wp_imply t:i64
  if wg(G_STRICT) != 0
    ret
  end
  if wp_ends_p(t) != 0
    wp_close(TG_P, 0, TG_TD, TG_TH)
  end
  if t == TG_LI
    wp_close(TG_LI, 0, TG_UL, TG_OL)
  end
  if t == TG_DT
    wp_close(TG_DT, TG_DD, TG_DL, 0)
  end
  if t == TG_DD
    wp_close(TG_DT, TG_DD, TG_DL, 0)
  end
  if t == TG_TR
    wp_close(TG_TR, 0, 0, 0)
  end
  if t == TG_TD
    wp_close(TG_TD, TG_TH, TG_TR, 0)
  end
  if t == TG_TH
    wp_close(TG_TD, TG_TH, TG_TR, 0)
  end
  g = 0
  if t == TG_TBODY
    g = 1
  end
  if t == TG_THEAD
    g = 1
  end
  if t == TG_TFOOT
    g = 1
  end
  if g != 0
    wp_close(TG_TBODY, TG_THEAD, 0, 0)
    wp_close(TG_TFOOT, 0, 0, 0)
  end
  if t == TG_OPTION
    wp_close(TG_OPTION, 0, TG_SELECT, 0)
  end
  if t == TG_A
    wp_close(TG_A, 0, TG_TD, TG_TH)
  end
endfn

; 1 for an element that has no end and nothing inside
fn wp_void t:i64 -> i64
  r = 0
  if t == TG_BR
    r = 1
  end
  if t == TG_HR
    r = 1
  end
  if t == TG_IMG
    r = 1
  end
  if t == TG_INPUT
    r = 1
  end
  if t == TG_META
    r = 1
  end
  if t == TG_LINK
    r = 1
  end
  if t == TG_BASE
    r = 1
  end
  if t == TG_AREA
    r = 1
  end
  if t == TG_COL
    r = 1
  end
  if t == TG_EMBED
    r = 1
  end
  if t == TG_SOURCE
    r = 1
  end
  if t == TG_TRACK
    r = 1
  end
  if t == TG_WBR
    r = 1
  end
  if t == TG_PARAM
    r = 1
  end
  ret r
endfn

; 1 for an element whose inside is not a part of the tree: taken whole up to its end
fn wp_raw t:i64 -> i64
  r = 0
  if t == TG_SCRIPT
    r = 1
  end
  if t == TG_STYLE
    r = 1
  end
  if t == TG_TITLE
    r = 1
  end
  if t == TG_TEXTAREA
    r = 1
  end
  if t == TG_SVG
    r = 1
  end
  if t == TG_IFRAME
    r = 1
  end
  if t == TG_TEMPLATE
    r = 1
  end
  if t == TG_NOEMBED
    r = 1
  end
  if t == TG_NOFRAMES
    r = 1
  end
  if t == TG_XMP
    r = 1
  end
  if t == TG_CANVAS
    r = 1
  end
  if t == TG_VIDEO
    r = 1
  end
  if t == TG_AUDIO
    r = 1
  end
  if t == TG_OBJECT
    r = 1
  end
  ret r
endfn

; the class names in WTX[off, off + n) as numbers for element nn
fn wp_classes nn:i64 off:i64 n:i64
  t = static WTX
  c = static WCL
  first = wg(G_CLN)
  cnt = 0
  i = 0
  while i < n
    while i < n
      if w_space(t[off + i]) == 0
        break
      end
      i += 1
    end
    a = i
    while i < n
      if w_space(t[off + i]) != 0
        break
      end
      i += 1
    end
    if i > a
      k = wg(G_CLN)
      if k < WMAXC
        if cnt < 255
          c.u64[k] = wh_tx(off + a, i - a, 0)
          wg_set(G_CLN, k + 1)
          cnt += 1
        end
      end
    end
  end
  nd_set(nn, N_CLS, (first << 8) | cnt)
endfn

; the attributes of the tag whose name ended at j, for element nn (0: read and dropped). Returns where the tag ends
fn wp_attrs nn:i64 j:i64 -> i64
  n = wg(G_SRCN)
  first = wg(G_ATN)
  cnt = 0
  at = static WAT
  loop
    while j < n
      c = sb(j)
      ok = w_space(c)
      if c == 47
        ok = 1
      end
      if ok == 0
        break
      end
      j += 1
    end
    if j >= n
      break
    end
    if sb(j) == 62
      j += 1
      break
    end
    a = j
    while j < n
      c = sb(j)
      stop = w_space(c)
      if c == 61
        stop = 1
      end
      if c == 62
        stop = 1
      end
      if c == 47
        stop = 1
      end
      if stop != 0
        break
      end
      j += 1
    end
    if j == a
      j += 1
      cont
    end
    hh = wh_src(a, j - a)
    while j < n
      if w_space(sb(j)) == 0
        break
      end
      j += 1
    end
    voff = wg(G_TXN)
    if sb(j) == 61
      j += 1
      while j < n
        if w_space(sb(j)) == 0
          break
        end
        j += 1
      end
      q = sb(j)
      quoted = 0
      if q == 34
        quoted = 1
      end
      if q == 39
        quoted = 1
      end
      if quoted != 0
        j += 1
        s = j
        while j < n
          if sb(j) == q
            break
          end
          j += 1
        end
        voff = wp_text(s, j, 0)
        j += 1
      else
        s = j
        while j < n
          c = sb(j)
          if w_space(c) != 0
            break
          end
          if c == 62
            break
          end
          j += 1
        end
        voff = wp_text(s, j, 0)
      end
    end
    vlen = wg(G_TXN) - voff
    if nn != 0
      k = wg(G_ATN)
      if k < WMAXA
        at.u64[k * 3] = hh
        at.u64[k * 3 + 1] = voff
        at.u64[k * 3 + 2] = vlen
        wg_set(G_ATN, k + 1)
        cnt += 1
      end
      if hh == HA_ID
        nd_set(nn, N_ID, wh_tx(voff, vlen, 0))
      end
      if hh == HA_CLASS
        wp_classes(nn, voff, vlen)
      end
    end
  end
  if nn != 0
    nd_set(nn, N_A, first)
    nd_set(nn, N_B, cnt)
  end
  ret j
endfn

; which attribute of element n has the name h: its place in WAT, or -1
fn na_find n:i64 h:i64 -> i64
  at = static WAT
  a = nd(n, N_A)
  c = nd(n, N_B)
  for i 0 c
    if at.u64[(a + i) * 3] == h
      ret a + i
    end
  end
  ret -1
endfn

fn na_off k:i64 -> i64
  at = static WAT
  ret at.u64[k * 3 + 1]
endfn

fn na_len k:i64 -> i64
  at = static WAT
  ret at.u64[k * 3 + 2]
endfn

; the number of an attribute's value read as a word (capitals as small letters), 0 without the attribute
fn na_word n:i64 h:i64 -> i64
  k = na_find(n, h)
  if k < 0
    ret 0
  end
  ret wh_tx(na_off(k), na_len(k), 1)
endfn

; a whole number at the start of an attribute's value, -1 without one
fn na_num n:i64 h:i64 -> i64
  k = na_find(n, h)
  if k < 0
    ret -1
  end
  t = static WTX
  o = na_off(k)
  m = na_len(k)
  v = 0
  d = 0
  for i 0 m
    c = t[o + i]
    if c < 48
      break
    end
    if c > 57
      break
    end
    if v < 100000
      v = v * 10 + c - 48
    end
    d += 1
  end
  if d == 0
    ret -1
  end
  ret v
endfn

; 1 when the number is followed by '%'
fn na_pct n:i64 h:i64 -> i64
  k = na_find(n, h)
  if k < 0
    ret 0
  end
  m = na_len(k)
  if m == 0
    ret 0
  end
  t = static WTX
  if t[na_off(k) + m - 1] == 37
    ret 1
  end
  ret 0
endfn

; where "</name" stands from j on (the name is the m bytes at a), or the end of the page
fn wp_find_close j:i64 a:i64 m:i64 -> i64
  n = wg(G_SRCN)
  while j < n
    if sb(j) == 60
      if sb(j + 1) == 47
        ok = 1
        for k 0 m
          if w_lower(sb(j + 2 + k)) != w_lower(sb(a + k))
            ok = 0
          end
        end
        if ok != 0
          ret j
        end
      end
    end
    j += 1
  end
  ret n
endfn

fn wp_after_gt j:i64 -> i64
  n = wg(G_SRCN)
  while j < n
    if sb(j) == 62
      ret j + 1
    end
    j += 1
  end
  ret n
endfn

; the text between tags, as a node
fn wp_flush a:i64 b:i64
  if b <= a
    ret
  end
  p = wp_top()
  t = nd(p, N_TAG)
  col = 1
  if wg(G_PRE) != 0
    col = 0
  end
  if t == TG_PRE
    if nd(p, N_FIRST) == 0
      ; the line end right after <pre> is not a line of its text
      if sb(a) == 13
        a += 1
      end
      if sb(a) == 10
        a += 1
      end
    end
  end
  save = wg(G_TXN)
  for i a b
    if w_space(sb(i)) == 0
      wp_body(0)
      p = wp_top()
      t = nd(p, N_TAG)
      break
    end
  end
  off = wp_text(a, b, col)
  m = wg(G_TXN) - off
  ; blanks alone mean nothing where only rows, items or the page's parts may stand
  drop = 0
  if m == 0
    drop = 1
  end
  if m == 1
    tx = static WTX
    if tx[off] == 32
      bare = 0
      if p == 1
        bare = 1
      end
      if t == TG_HTML
        bare = 1
      end
      if t == TG_HEAD
        bare = 1
      end
      if t == TG_TABLE
        bare = 1
      end
      if t == TG_TBODY
        bare = 1
      end
      if t == TG_THEAD
        bare = 1
      end
      if t == TG_TFOOT
        bare = 1
      end
      if t == TG_TR
        bare = 1
      end
      if t == TG_UL
        bare = 1
      end
      if t == TG_OL
        bare = 1
      end
      if t == TG_DL
        bare = 1
      end
      if t == TG_SELECT
        bare = 1
      end
      drop = bare
    end
  end
  if drop != 0
    wg_set(G_TXN, save)
    ret
  end
  nn = wn_new(NK_TEXT, 0)
  if nn == 0
    wg_set(G_TXN, save)
    ret
  end
  nd_set(nn, N_A, off)
  nd_set(nn, N_B, m)
endfn

; a page has an <html> and in it a <body>, written or not: the first thing that is shown opens them. k 1: the <html> alone
fn wp_body k:i64
  if wg(G_STRICT) != 0
    ret
  end
  p = wp_top()
  t = nd(p, N_TAG)
  up = 0
  if p == 1
    up = 1
  end
  if t == TG_HTML
    up = 1
  end
  if t == TG_HEAD
    if k == 0
      up = 1
      wp_popto(wg(G_SP) - 1)
    end
  end
  if up == 0
    ret
  end
  if wg(G_SEEN) & 1 == 0
    wg_set(G_SEEN, wg(G_SEEN) | 1)
    n = wn_new(NK_EL, TG_HTML)
    if n != 0
      wp_push(n)
    end
  end
  if k == 0
    if wg(G_SEEN) & 4 == 0
      wg_set(G_SEEN, wg(G_SEEN) | 4)
      n = wn_new(NK_EL, TG_BODY)
      if n != 0
        wp_push(n)
      end
    end
  end
endfn

; "</name>" at i
fn wp_endtag i:i64 -> i64
  j = i + 2
  a = j
  loop
    c = sb(j)
    ok = w_alnum(c)
    if c == 45
      ok = 1
    end
    if c == 58
      ok = 1
    end
    if ok == 0
      break
    end
    j += 1
  end
  hh = wh_src(a, j - a)
  j = wp_after_gt(j)
  s = static WSTK
  k = wg(G_SP) - 1
  while k >= 1
    t = nd(s.u64[k], N_TAG)
    if t == hh
      ; what comes after the end of the body still belongs to it
      if t == TG_BODY
        k += 1
      end
      if t == TG_HTML
        k = wg(G_SP)
      end
      wp_popto(k)
      break
    end
    ; what ends inside a table's cell does not end the cell
    wall = 0
    if t == TG_TD
      wall = 1
    end
    if t == TG_TH
      wall = 1
    end
    if t == TG_TABLE
      wall = 1
    end
    if wall != 0
      own = 0
      if hh == TG_TABLE
        own = 1
      end
      if hh == TG_TR
        own = 1
      end
      if hh == TG_TBODY
        own = 1
      end
      if hh == TG_BODY
        own = 1
      end
      if hh == TG_HTML
        own = 1
      end
      if own == 0
        break
      end
    end
    k -= 1
  end
  ret j
endfn

; "<name ...>" at i
fn wp_starttag i:i64 -> i64
  a = i + 1
  j = a
  loop
    c = sb(j)
    ok = w_alnum(c)
    if c == 45
      ok = 1
    end
    if c == 58
      ok = 1
    end
    if ok == 0
      break
    end
    j += 1
  end
  m = j - a
  hh = wh_src(a, m)
  ; one page, one head, one body: a second one adds nothing
  once = 0
  if hh == TG_HTML
    once = 1
  end
  if hh == TG_HEAD
    once = 2
  end
  if hh == TG_BODY
    once = 4
  end
  if wg(G_STRICT) != 0
    once = 0
  end
  if once != 0
    seen = wg(G_SEEN)
    if seen & once != 0
      ret wp_attrs(0, j)
    end
    if once == 4
      wp_imply(hh)
    end
    if once != 1
      wp_body(1)
    end
    wg_set(G_SEEN, wg(G_SEEN) | once)
  else
    head = 0
    if hh == TG_TITLE
      head = 1
    end
    if hh == TG_META
      head = 1
    end
    if hh == TG_LINK
      head = 1
    end
    if hh == TG_STYLE
      head = 1
    end
    if hh == TG_SCRIPT
      head = 1
    end
    if hh == TG_BASE
      head = 1
    end
    if hh == TG_NOSCRIPT
      if nd(wp_top(), N_TAG) == TG_HEAD
        head = 1
      end
    end
    if hh == TG_TEMPLATE
      head = 1
    end
    wp_body(head)
  end
  wp_imply(hh)
  nn = wn_new(NK_EL, hh)
  if wg(G_STRICT) != 0
    wd_note(nn)
  end
  j = wp_attrs(nn, j)
  if wp_void(hh) != 0
    ret j
  end
  if wp_raw(hh) != 0
    e = 0
    if hh == TG_SVG
      if sb(j - 2) == 47
        ret j
      end
      e = wp_svg_end(j, a, m)
      if nn != 0
        sw_new(nn, i, wmin(wp_after_gt(e), wg(G_SRCN)))
      end
      ret wp_after_gt(e)
    end
    e = wp_find_close(j, a, m)
    if hh == TG_STYLE
      k = wg(G_CSRN)
      if k < 64
        r = static WCSR
        r.u64[k * 2] = j
        r.u64[k * 2 + 1] = e
        wg_set(G_CSRN, k + 1)
      end
    end
    if hh == TG_TITLE
      if wg(G_TITLEN) == 0
        off = wp_text(j, e, 1)
        wg_set(G_TITLE, off)
        wg_set(G_TITLEN, wg(G_TXN) - off)
      end
    end
    if hh == TG_TEXTAREA
      if nn != 0
        off = wp_text(j, e, 0)
        nd_set(nn, N_X, off)
        nd_set(nn, N_Y, wg(G_TXN) - off)
      end
    end
    ret wp_after_gt(e)
  end
  if nn != 0
    wp_push(nn)
  end
  ret j
endfn

; "<!" or "<?" at i
fn wp_decl i:i64 -> i64
  n = wg(G_SRCN)
  if sb(i + 1) == 33
    if sb(i + 2) == 45
      if sb(i + 3) == 45
        j = i + 4
        while j < n
          if sb(j) == 45
            if sb(j + 1) == 45
              if sb(j + 2) == 62
                ret j + 3
              end
            end
          end
          j += 1
        end
        ret n
      end
    end
  end
  ret wp_after_gt(i)
endfn

; the tree of the page in WSRC[0, n)
fn wp_parse n:i64
  g = static WG
  for k 0 64
    g.u64[k] = 0
  end
  if n > WSRC_MAX
    n = WSRC_MAX
    wg_set(G_CUT, 1)
  end
  wg_set(G_SRCN, n)
  wg_set(G_NN, 2)
  for k 0 32
    nd_set(0, k, 0)
  end
  nd_set(1, N_KIND, NK_EL)
  s = static WSTK
  s.u64[0] = 1
  wg_set(G_SP, 1)
  i = 0
  ts = 0
  while i < n
    if sb(i) != 60
      i += 1
      cont
    end
    d = sb(i + 1)
    k = 0
    if w_alnum(d) != 0
      k = 1
      if d < 58
        k = 0
      end
    end
    if d == 47
      if w_alnum(sb(i + 2)) != 0
        k = 2
      end
    end
    if d == 33
      k = 3
    end
    if d == 63
      k = 3
    end
    if k == 0
      i += 1
      cont
    end
    wp_flush(ts, i)
    if k == 1
      i = wp_starttag(i)
    end
    if k == 2
      i = wp_endtag(i)
    end
    if k == 3
      i = wp_decl(i)
    end
    ts = i
  end
  wp_flush(ts, n)
endfn

; a page that is plain text, not HTML: all of it as written, in one <pre>
fn wp_plain n:i64
  wp_parse(0)
  if n > WSRC_MAX
    n = WSRC_MAX
    wg_set(G_CUT, 1)
  end
  wg_set(G_SRCN, n)
  wp_body(0)
  e = wn_new(NK_EL, TG_PRE)
  if e == 0
    ret
  end
  wp_push(e)
  t = wn_new(NK_TEXT, 0)
  if t == 0
    ret
  end
  off = wg(G_TXN)
  for i 0 n
    c = sb(i)
    if c == 10
      wt_put(10)
    end
    if c == 9
      wt_put(32)
      wt_put(32)
    end
    if c >= 32
      if c < 127
        wt_put(c)
      end
    end
  end
  nd_set(t, N_A, off)
  nd_set(t, N_B, wg(G_TXN) - off)
endfn

; ---------------------------------------------------------------- what was typed into the page's fields
; WFV: rows of 128 bytes for the fields that were typed in, 16 at most: word 0 the field's node, word 1 how many bytes,
; the text from byte 16 (WFV_MAX at most). WG word G_FVN counts the rows, G_FOCUSN is the field being typed in (0 none).
; A new page starts with none
const WFV_N 16
const WFV_MAX 100
static WFV 2048
const G_FVN 51
const G_FOCUSN 52
; how many bytes of that field stand behind the caret, on a page with scripts (apps/webwin.p)
const G_BEHIND 67

fn wv_find n:i64 -> i64
  v = static WFV
  k = wg(G_FVN)
  for i 0 k
    if v.u64[i * 16] == n
      ret i
    end
  end
  ret 0 - 1
endfn

fn wv_len r:i64 -> i64
  v = static WFV
  ret v.u64[r * 16 + 1]
endfn

; the row for field n, made from the value the page gave it when there is none yet; -1 when all rows are taken
fn wv_row n:i64 -> i64
  r = wv_find(n)
  if r >= 0
    ret r
  end
  r = wg(G_FVN)
  if r >= WFV_N
    ret 0 - 1
  end
  v = static WFV
  t = static WTX
  m = 0
  k = na_find(n, HA_VALUE)
  if k >= 0
    off = na_off(k)
    m = na_len(k)
    if m > WFV_MAX
      m = WFV_MAX
    end
    for i 0 m
      v[r * 128 + 16 + i] = t[off + i]
    end
  end
  v.u64[r * 16] = n
  v.u64[r * 16 + 1] = m
  wg_set(G_FVN, r + 1)
  ret r
endfn

; a key into field n: 8 takes the last byte away, anything else is added
fn wv_key n:i64 c:i64
  r = wv_row(n)
  if r < 0
    ret
  end
  v = static WFV
  m = v.u64[r * 16 + 1]
  if c == 8
    if m > 0
      v.u64[r * 16 + 1] = m - 1
    end
    ret
  end
  if m < WFV_MAX
    v[r * 128 + 16 + m] = c
    v.u64[r * 16 + 1] = m + 1
  end
endfn

; 1 for a tick box or one of a row of round ones
fn wv_tickable n:i64 -> i64
  if nd(n, N_TAG) != TG_INPUT
    ret 0
  end
  ty = na_word(n, HA_TYPE)
  if ty == KW_CHECKBOX
    ret 1
  end
  if ty == KW_RADIO
    ret 1
  end
  ret 0
endfn

; 1 when it is ticked: as the person left it, or as the page came. Its row's length is the tick
fn wv_ticked n:i64 -> i64
  r = wv_find(n)
  if r >= 0
    ret wv_len(r)
  end
  if na_find(n, HA_CHECKED) >= 0
    ret 1
  end
  ret 0
endfn

fn wv_tick_set n:i64 t:i64
  r = wv_row(n)
  if r >= 0
    v = static WFV
    v.u64[r * 16 + 1] = t
  end
endfn

; a click on it: a tick box turns over; a round one is ticked and the others of its name on the page are not
fn wv_tick n:i64
  if na_word(n, HA_TYPE) == KW_CHECKBOX
    wv_tick_set(n, 1 - wv_ticked(n))
    ret
  end
  a = na_find(n, HA_NAME)
  if a >= 0
    h = wh_tx(na_off(a), na_len(a), 0)
    nn = wg(G_NN)
    for q 2 nn
      if nd(q, N_KIND) == NK_EL
        if wv_tickable(q) != 0
          b = na_find(q, HA_NAME)
          same = 0
          if b >= 0
            if wh_tx(na_off(b), na_len(b), 0) == h
              if na_word(q, HA_TYPE) == KW_RADIO
                same = wv_ticked(q)
              end
            end
          end
          if same != 0
            wv_tick_set(q, 0)
          end
        end
      end
    end
  end
  wv_tick_set(n, 1)
endfn

; 1 for a field one types a line into
fn wv_typed n:i64 -> i64
  if nd(n, N_KIND) != NK_EL
    ret 0
  end
  if nd(n, N_TAG) != TG_INPUT
    ret 0
  end
  ty = na_word(n, HA_TYPE)
  if ty == KW_HIDDEN
    ret 0
  end
  if ty == KW_CHECKBOX
    ret 0
  end
  if ty == KW_RADIO
    ret 0
  end
  if ty == KW_SUBMIT
    ret 0
  end
  if ty == KW_RESET
    ret 0
  end
  if ty == TG_BUTTON
    ret 0
  end
  if ty == KW_IMAGE
    ret 0
  end
  if ty == KW_FILE
    ret 0
  end
  ret 1
endfn

; ---------------------------------------------------------------- the page's pictures
; WIM: a row of 16 words for each picture, WIM_N at most: 0 the node, 1 how far it is (0 asked for, 1 its size is known, 2 its pixels
; are with the desktop, 3 there is none), 2 the desktop's slot, 3 4 its own width and height, 5 6 the size its pixels were handed over at,
; 7 where they begin in the slot (x << 32 | y), 8 what it is (0 an <img>, 1 an <svg>, 2 colours behind a box, 3 a file behind a box),
; 9 its number among those that are not an <img>, 10 a pixel of the slot is so many percent of one of the page, 11 the number of its
; address. WG word G_IMN counts the rows. A new page starts with none. More on them in apps/webpics.p
const WIM_N 160
static WIM 20480
; the drawings that stand in the page (<svg>), in the order of their nodes: the node, where its text begins and ends in WSRC, its number
const WSV_N 1024
static WSV 32768
const G_SVN 61
const G_IMN 53
; where the page is cut off on the screen, for pictures: the first line and the one after the last
const G_CLIP0 54
const G_CLIP1 55

fn wi_find n:i64 -> i64
  t = static WIM
  k = wg(G_IMN)
  for i 0 k
    if t.u64[i * 16] == n
      if t.u64[i * 16 + 8] == 0
        ret i
      end
    end
  end
  ret 0 - 1
endfn

fn wi_get r:i64 k:i64 -> i64
  t = static WIM
  ret t.u64[r * 16 + k]
endfn

fn wi_set r:i64 k:i64 v:i64
  t = static WIM
  t.u64[r * 16 + k] = v
endfn

; a row for the picture of node n, -1 when all are taken
fn wi_new n:i64 -> i64
  r = wg(G_IMN)
  if r >= WIM_N
    ret 0 - 1
  end
  for k 0 16
    wi_set(r, k, 0)
  end
  wi_set(r, 0, n)
  wg_set(G_IMN, r + 1)
  ret r
endfn

; the row of WSV for node n, -1 when it has none
fn sw_row n:i64 -> i64
  t = static WSV
  lo = 0
  hi = wg(G_SVN)
  while lo < hi
    m = (lo + hi) / 2
    if t.u64[m * 4] < n
      lo = m + 1
    else
      hi = m
    end
  end
  if lo < wg(G_SVN)
    if t.u64[lo * 4] == n
      ret lo
    end
  end
  ret -1
endfn

; the end of the drawing whose inside begins at j: past its own </svg>, with drawings inside it passed over
fn wp_svg_end j:i64 a:i64 m:i64 -> i64
  deep = 1
  i = j
  loop
    e = wp_find_close(i, a, m)
    while i < e
      if sb(i) == 60
        if w_lower(sb(i + 1)) == 115
          if w_lower(sb(i + 2)) == 118
            if w_lower(sb(i + 3)) == 103
              deep += 1
            end
          end
        end
      end
      i += 1
    end
    deep -= 1
    if deep <= 0
      ret e
    end
    if e >= wg(G_SRCN)
      ret e
    end
    i = e + 2
  end
  ret j
endfn

fn sw_new n:i64 a:i64 z:i64
  k = wg(G_SVN)
  if k >= WSV_N
    ret
  end
  t = static WSV
  h = 0xcbf29ce484222325
  for i a z
    h = (h ^ sb(i)) * 0x100000001b3
  end
  t.u64[k * 4] = n
  t.u64[k * 4 + 1] = a
  t.u64[k * 4 + 2] = z
  t.u64[k * 4 + 3] = h
  wg_set(G_SVN, k + 1)
endfn

; the size a drawing's viewBox gives it, w << 32 | h in thousandths; 0 without one
fn sw_box n:i64 -> i64
  k = na_find(n, HA_VIEWBOX)
  if k < 0
    ret 0
  end
  t = static WTX
  i = na_off(k)
  z = i + na_len(k)
  v = 0
  w = 0
  for part 0 4
    while i < z
      c = t[i]
      if c == 45
        break
      end
      if c == 46
        break
      end
      if c - 48 u<= 9
        break
      end
      i += 1
    end
    v = 0
    f = 1000
    dot = 0
    while i < z
      c = t[i]
      if c == 46
        dot = 1
      else
        if c - 48 u> 9
          if c != 45
            break
          end
          if part > 1
            break
          end
          if v != 0
            break
          end
        else
          if dot == 0
            if v < 1000000000
              v = v * 10 + (c - 48) * 1000
            end
          else
            f = f / 10
            v += (c - 48) * f
          end
        end
      end
      i += 1
    end
    if part == 2
      w = v
    end
  end
  if w == 0
    ret 0
  end
  if v == 0
    ret 0
  end
  ret (w << 32) | v
endfn
