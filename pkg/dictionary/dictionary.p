; pkg/dictionary: Dictionary. Type the start of a word: the words that begin so stand at the left, the meaning of the chosen one
; at the right. 1,500 of the most used English words come with it, each with its main meaning (WordNet 3.0, Princeton University:
; LICENSE-WordNet.txt; pkg/dictionary/words.txt, packed into the program by gendict.py). Words of your own can be added: they
; are kept in Documents/My words.txt, a line each as  word|n|what it means  (n noun, v verb, a adjective, r adverb), stand first
; in the list, and can be removed again.
const DCT_QN 0        ; what is typed: its length and caret
const DCT_QC 1
const DCT_SEL 2       ; the chosen row of the list
const DCT_TOP 3
const DCT_MODE 4      ; 0 looking up, 1 adding: the word, 2 adding: what it means
const DCT_POS 5       ; the kind of the word being added, 0 to 3
const DCT_WN 6        ; the word being added: its length and caret
const DCT_WC 7
const DCT_EN 8        ; its meaning: length and caret
const DCT_EC 9
const DCT_MSG 10
const DCT_MSGT 11
const DCT_NOWN 12     ; set by dct_find: how many of your own words match, and the first and last + 1 of the ones that came with it
const DCT_LO 13
const DCT_HI 14
const DCT_UCAP 32768
; DCT_G: 0 the words are unpacked, 1 bytes of your own words, 2 that file as it was read
static DCT_G 64
static DCT_U 32768    ; your own words, as the file holds them
static DCT_M 512      ; where the matching ones of them start: 64 at most
static DCT_Q 640      ; what is typed: 40 bytes a window
static DCT_E 2560     ; a word being added: 160 bytes a window, the word (32) then its meaning (120)
static DCT_K 256      ; pairs waiting to be unpacked

fn dct_g k:i64 -> i64
  t = static DCT_G
  ret t.u64[k]
endfn
fn dct_gset k:i64 v:i64
  t = static DCT_G
  t.u64[k] = v
endfn
fn dct_say win:i64 k:i64
  as_set(win, DCT_MSG, k)
  as_set(win, DCT_MSGT, 1)
endfn

; ---------------------------------------------------------------- the words that came with it
; DCT_Z holds them packed (gendict.py): a byte with an entry in DCT_PT stands for the two bytes there. DCT_T gets the text,
; DCT_I where each line starts
fn dct_unpack
  if dct_g(0) != 0
    ret
  end
  dct_gset(0, 1)
  dct_data()
  z = static DCT_Z
  p = static DCT_PT
  t = static DCT_T
  ix = static DCT_I
  st = static DCT_K
  n = 0
  ln = 1
  ix.u64[0] = 0
  for i 0 DCT_PACKED
    st[0] = z[i]
    sp = 1
    while sp > 0
      sp -= 1
      c = st[sp]
      a = p[c * 2]
      if a != 0
        st[sp] = p[c * 2 + 1]
        st[sp + 1] = a
        sp += 2
      else
        if n < DCT_RAW
          t[n] = c
          n += 1
          if c == 10
            if ln <= DCT_WORDS
              ix.u64[ln] = n
              ln += 1
            end
          end
        end
      end
    end
  end
endfn
; where line i of them starts
fn dct_at i:i64 -> i64
  ix = static DCT_I
  ret ix.u64[i]
endfn

; the word that starts at place p of b[0..n) against what is typed, q[0..m): -1 when it comes before every word that starts so,
; 0 when it starts so, 1 when it comes after. Capital letters count as small ones
fn dct_cmp b:buf p:i64 q:buf m:i64 -> i64
  n = len(b)
  for k 0 m
    c = 124
    if p + k < n
      c = b[p + k]
    end
    if c == 124
      ret 0 - 1
    end
    if c == 10
      ret 0 - 1
    end
    c = evd_lower(c)
    d = evd_lower(q[k])
    if c < d
      ret 0 - 1
    end
    if c > d
      ret 1
    end
  end
  ret 0
endfn

; the first of the words that came with it that does not come before what is typed (after = 0), or that comes after all that start so (1)
fn dct_bound q:buf m:i64 after:i64 -> i64
  t = static DCT_T
  lo = 0
  hi = DCT_WORDS
  while lo < hi
    mid = (lo + hi) / 2
    r = dct_cmp(t, dct_at(mid), q, m)
    if r < after
      lo = mid + 1
    else
      hi = mid
    end
  end
  ret lo
endfn

; ---------------------------------------------------------------- your own words
fn dct_read
  ino = evd_path(AT_DCT_PATH)
  u = static DCT_U
  n = evd_load(ino, u, DCT_UCAP)
  ; a last line without its line break gets one
  if n > 0
    if u[n - 1] != 10
      if n < DCT_UCAP
        u[n] = 10
        n += 1
      end
    end
  end
  dct_gset(1, n)
  dct_gset(2, evd_ver(ino))
endfn

fn dct_write win:i64 -> i64
  ino = evd_make(AT_DCT_PATH, AT_DCT_DIR, AT_DCT_FILE, VKIND_FILE)
  u = static DCT_U
  if evd_save(ino, u, dct_g(1)) == 0
    dct_say(win, AT_DCT_NOROOM)
    ret 0
  end
  dct_gset(2, evd_ver(ino))
  ret 1
endfn

; is the line of your own words at place p one this app can show: word|kind|meaning
fn dct_good p:i64 e:i64 -> i64
  u = static DCT_U
  k = p
  while k < e
    if u[k] == 124
      break
    end
    k += 1
  end
  if k == p
    ret 0
  end
  if k + 2 >= e
    ret 0
  end
  if u[k + 2] != 124
    ret 0
  end
  ret 1
endfn

; what matches what is typed in this window: your own words into DCT_M, the range of the others into the window's cells.
; Returns how many rows the list has
fn dct_find win:i64 -> i64
  q = static DCT_Q
  u = static DCT_U
  m = static DCT_M
  qn = as_get(win, DCT_QN)
  qa = win * 40
  qs = slice q qa qn
  n = dct_g(1)
  us = slice u 0 n
  own = 0
  p = 0
  while p < n
    e = evd_eol(u, n, p)
    if own < 64
      if dct_good(p, e) != 0
        if dct_cmp(us, p, qs, qn) == 0
          m.u64[own] = p
          own += 1
        end
      end
    end
    p = e + 1
  end
  lo = dct_bound(qs, qn, 0)
  hi = dct_bound(qs, qn, 1)
  as_set(win, DCT_NOWN, own)
  as_set(win, DCT_LO, lo)
  as_set(win, DCT_HI, hi)
  ret own + hi - lo
endfn

; row j of the list after dct_find: where its line starts, + 1 << 32 when it is one of your own
fn dct_row win:i64 j:i64 -> i64
  own = as_get(win, DCT_NOWN)
  if j < own
    m = static DCT_M
    ret m.u64[j] | 1 << 32
  end
  ret dct_at(as_get(win, DCT_LO) + j - own)
endfn

; keep the word that is being added
fn dct_keep win:i64
  e = static DCT_E
  u = static DCT_U
  at = win * 160
  wn = as_get(win, DCT_WN)
  en = as_get(win, DCT_EN)
  if wn == 0
    as_set(win, DCT_MODE, 1)
    dct_say(win, AT_DCT_NEEDS)
    ret
  end
  if en == 0
    as_set(win, DCT_MODE, 2)
    dct_say(win, AT_DCT_NEEDS)
    ret
  end
  n = dct_g(1)
  if n + wn + en + 4 > DCT_UCAP
    dct_say(win, AT_DCT_FULL)
    ret
  end
  for k 0 wn
    u[n + k] = e[at + k]
  end
  n += wn
  u[n] = 124
  ; n v a r
  u[n + 1] = (0x7261766e >> (as_get(win, DCT_POS) * 8)) & 255
  u[n + 2] = 124
  n += 3
  for k 0 en
    u[n + k] = e[at + 32 + k]
  end
  n += en
  u[n] = 10
  old = dct_g(1)
  dct_gset(1, n + 1)
  if dct_write(win) == 0
    dct_gset(1, old)
    ret
  end
  ; show it: what was typed becomes the new word
  q = static DCT_Q
  wn = imin(wn, 30)
  for k 0 wn
    q[win * 40 + k] = e[at + k]
  end
  as_set(win, DCT_QN, wn)
  as_set(win, DCT_QC, wn)
  as_set(win, DCT_SEL, 0)
  as_set(win, DCT_TOP, 0)
  as_set(win, DCT_MODE, 0)
  dct_say(win, AT_DCT_ADDED)
endfn

; take the chosen word out of your own words
fn dct_remove win:i64
  n = dct_find(win)
  j = as_get(win, DCT_SEL)
  if j >= as_get(win, DCT_NOWN)
    ret
  end
  u = static DCT_U
  p = dct_row(win, j) & 0xffffffff
  un = dct_g(1)
  e = imin(evd_eol(u, un, p) + 1, un)
  un = evd_shift(u, un, e, p - e)
  dct_gset(1, un)
  if dct_write(win) != 0
    dct_say(win, AT_DCT_GONE)
  end
  as_set(win, DCT_SEL, 0)
endfn

; the chosen word and its meaning to the clipboard
fn dct_copy win:i64
  n = dct_find(win)
  j = as_get(win, DCT_SEL)
  if j >= n
    ret
  end
  r = dct_row(win, j)
  p = r & 0xffffffff
  if r >> 32 != 0
    u = static DCT_U
    m = evd_eol(u, dct_g(1), p) - p
    s = slice u p m
    clip_set(s)
  else
    t = static DCT_T
    m = evd_eol(t, DCT_RAW, p) - p
    s = slice t p m
    clip_set(s)
  end
  dct_say(win, AT_DCT_COPIED)
endfn

; ---------------------------------------------------------------- the window
fn dct_init win:i64
  for k 0 16
    as_set(win, k, 0)
  end
  dct_unpack()
  dct_read()
endfn

; start adding a word: what is typed is a first guess at it
fn dct_begin win:i64
  q = static DCT_Q
  e = static DCT_E
  n = as_get(win, DCT_QN)
  for k 0 n
    e[win * 160 + k] = q[win * 40 + k]
  end
  as_set(win, DCT_WN, n)
  as_set(win, DCT_WC, n)
  as_set(win, DCT_EN, 0)
  as_set(win, DCT_EC, 0)
  as_set(win, DCT_POS, 0)
  as_set(win, DCT_MODE, 1)
  if n > 0
    as_set(win, DCT_MODE, 2)
  end
endfn

fn dct_key win:i64 c:i64 mods:i64
  mode = as_get(win, DCT_MODE)
  as_set(win, DCT_MSGT, 0)
  ; a bar parts the three pieces of a line in the file
  if c == 124
    ret
  end
  if mode != 0
    e = static DCT_E
    at = win * 160
    if c == 27
      as_set(win, DCT_MODE, 0)
      ret
    end
    if c == 13
      if mode == 1
        as_set(win, DCT_MODE, 2)
      else
        dct_keep(win)
      end
      ret
    end
    if c == 9
      as_set(win, DCT_MODE, 3 - mode)
      ret
    end
    if mode == 1
      s = slice e at 32
      r = evd_edit(s, as_get(win, DCT_WN) << 16 | as_get(win, DCT_WC), 30, c, mods)
      as_set(win, DCT_WN, r >> 16)
      as_set(win, DCT_WC, r & 65535)
    else
      a2 = at + 32
      s = slice e a2 124
      r = evd_edit(s, as_get(win, DCT_EN) << 16 | as_get(win, DCT_EC), 120, c, mods)
      as_set(win, DCT_EN, r >> 16)
      as_set(win, DCT_EC, r & 65535)
    end
    ret
  end
  if c == 202
    as_set(win, DCT_SEL, imax(as_get(win, DCT_SEL) - 1, 0))
    ret
  end
  if c == 203
    n = dct_find(win)
    as_set(win, DCT_SEL, clamp(as_get(win, DCT_SEL) + 1, 0, imax(n - 1, 0)))
    ret
  end
  q = static DCT_Q
  at = win * 40
  s = slice q at 40
  n = as_get(win, DCT_QN)
  if mods & 4 != 0
    if c == 99
      ln_join(s, n, as_get(win, DCT_QC))
      if ln(1) == ln(2)
        dct_copy(win)
        ret
      end
    end
  end
  if c == 27
    as_set(win, DCT_QN, 0)
    as_set(win, DCT_QC, 0)
  else
    r = evd_edit(s, n << 16 | as_get(win, DCT_QC), 30, c, mods)
    as_set(win, DCT_QN, r >> 16)
    as_set(win, DCT_QC, r & 65535)
  end
  if as_get(win, DCT_QN) != n
    as_set(win, DCT_SEL, 0)
    as_set(win, DCT_TOP, 0)
  end
endfn

fn dct_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, DCT_MSGT, 0)
  if hit == 1
    as_set(win, DCT_MODE, 0)
  end
  if hit == 2
    dct_begin(win)
  end
  if hit == 3
    dct_keep(win)
  end
  if hit == 4
    as_set(win, DCT_MODE, 0)
  end
  if hit == 5
    dct_remove(win)
  end
  if hit == 6
    dct_copy(win)
  end
  if hit == 7
    as_set(win, DCT_MODE, 1)
  end
  if hit == 8
    as_set(win, DCT_MODE, 2)
  end
  if hit >= 10
    if hit < 14
      as_set(win, DCT_POS, hit - 10)
    end
  end
  if hit >= 100
    as_set(win, DCT_SEL, as_get(win, DCT_TOP) + hit - 100)
    as_set(win, DCT_MODE, 0)
  end
endfn

; the kind of word that letter c names (n v a r): 0 to 3
fn dct_kind c:i64 -> i64
  if c == 118
    ret 1
  end
  if c == 97
    ret 2
  end
  if c == 114
    ret 3
  end
  ret 0
endfn

; the field and the list at the left, 290 wide; n rows
fn dct_side win:i64 x:i64 y:i64 h:i64 wn:i64
  sw = wn >> 32
  n = wn & 0xffffffff
  ink = th_ink()
  mut = th_muted()
  q = static DCT_Q
  top = y + TITLEH + 12
  qn = as_get(win, DCT_QN)
  qa = win * 40
  qs = slice q qa qn
  foc = 0
  if as_get(win, DCT_MODE) == 0
    foc = 1
  end
  evd_field(x + 16, top, sw - 33, qs, as_get(win, DCT_QC) << 1 | foc)
  if qn == 0
    fm_word(F_SMALL, x + 36, top + 9, AT_DCT_SEARCH, fit(sw - 60, mut))
  end
  hit(1, x + 16, top, sw - 33, 36)
  sep(x + 1, top + 47, sw - 2)
  ly = top + 54
  low = y + h - 12
  vis = imax((low - ly) / 34, 1)
  sel = clamp(as_get(win, DCT_SEL), 0, imax(n - 1, 0))
  as_set(win, DCT_SEL, sel)
  tp = uw_scroll_to(as_get(win, DCT_TOP), sel, vis, n)
  as_set(win, DCT_TOP, tp)
  for r 0 vis
    j = tp + r
    if j < n
      ry = ly + r * 34
      on = 0
      if j == sel
        on = 1
      end
      row_bg(x + 16, ry, sw - 33, 32, on)
      v = dct_row(win, j)
      dct_word(v, x + 28, ry + 5, fit(sw - 91, ink))
      if v >> 32 != 0
        rrect(x + sw - 35, ry + 12, 8, 8, pk(4, pu_bar(PU_TEAL), 256))
      end
      hit(100 + r, x + 16, ry, sw - 33, 32)
    end
  end
  if n == 0
    dk(F_SMALL, x + 22, ly + 8, AT_DCT_NONE, mut)
  end
  if n > vis
    bh = imax((low - ly) * vis / n, 24)
    rrect(x + sw - 8, ly + (low - ly - bh) * tp / imax(n - vis, 1), 4, bh, pk(2, mut, 120))
  end
  rrect(x + sw - 1, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
endfn

; the word of row value v (dct_row) at (x, y) in the body font, cut to the width in wc; returns the place after its bar
fn dct_word v:i64 x:i64 y:i64 wc:i64 -> i64
  p = v & 0xffffffff
  k = p
  if v >> 32 != 0
    u = static DCT_U
    n = dct_g(1)
    while k < n
      if u[k] == 124
        break
      end
      k += 1
    end
    m = k - p
    s = slice u p m
    wd = dtf(F_BODY, x, y, s, wc)
  else
    t = static DCT_T
    while k < DCT_RAW
      if t[k] == 124
        break
      end
      k += 1
    end
    m = k - p
    s = slice t p m
    wd = dtf(F_BODY, x, y, s, wc)
  end
  ret k + 1
endfn

; the chosen word at the right: from x, w wide
fn dct_show win:i64 v:i64 x:i64 y:i64 w:i64
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 18
  p = v & 0xffffffff
  own = v >> 32
  b = static DCT_T
  n = DCT_RAW
  if own != 0
    b = static DCT_U
    n = dct_g(1)
  end
  k = p
  while k < n
    if b[k] == 124
      break
    end
    k += 1
  end
  m = k - p
  s = slice b p m
  wd = dtf(F_H1, x, top, s, fit(w, ink))
  kind = 0
  if k + 1 < n
    kind = dct_kind(b[k + 1])
  end
  dk(F_BODY, x, top + 54, AT_DCT_PN + kind, th_acc_text())
  sep(x, top + 86, w)
  g = imin(k + 3, n)
  e = evd_eol(b, n, g)
  m = e - g
  s = slice b g m
  lines = imin(evd_wrap(s, m, F_ROWT, w), 8)
  for i 0 lines
    a = evd_ls(i)
    c = evd_le(s, m, i) - a
    a += g
    t = slice b a c
    wd = dt(F_ROWT, x, top + 102 + i * 32, t, ink)
  end
  by = top + 118 + lines * 32
  btni(6, x, by, 90, 29 << 16 | AT_DCT_COPY)
  if own != 0
    btni(5, x + 98, by, 110, 31 << 16 | AT_DCT_REMOVE)
    rrect(x + 222, by + 14, 8, 8, pk(4, pu_bar(PU_TEAL), 256))
    dk(F_SMALL, x + 238, by + 9, AT_DCT_OWN, mut)
  end
endfn

; adding a word: from x, w wide
fn dct_form win:i64 x:i64 y:i64 w:i64
  mut = th_muted()
  e = static DCT_E
  top = y + TITLEH + 18
  mode = as_get(win, DCT_MODE)
  at = win * 160
  dk(F_ROWT, x, top, AT_DCT_ADD, th_ink())
  dk(F_SMALL, x, top + 46, AT_DCT_WORD, mut)
  n = as_get(win, DCT_WN)
  s = slice e at n
  evd_field(x, top + 68, 300, s, as_get(win, DCT_WC) << 1 | (2 - mode))
  hit(7, x, top + 68, 300, 36)
  segs(10, x, top + 116, 4 << 32 | 100, AT_DCT_PN << 8 | as_get(win, DCT_POS))
  dk(F_SMALL, x, top + 170, AT_DCT_MEANS, mut)
  n = as_get(win, DCT_EN)
  a2 = at + 32
  s = slice e a2 n
  evd_field(x, top + 192, w, s, as_get(win, DCT_EC) << 1 | (mode - 1))
  hit(8, x, top + 192, w, 36)
  hot_set(1)
  btn(3, x, top + 246, 100, AT_DCT_KEEP)
  btn(4, x + 108, top + 246, 100, AT_DCT_CANCEL)
endfn

fn dct_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  mut = th_muted()
  dct_unpack()
  n = dct_find(win)
  fm_beside(A_DICTIONARY << 16 | 291, win, x, y, w, h)
  i = fm_at(1)
  if fm_w(i) != 0
    dct_side(win, fm_x(i), y, h, fm_w(i) << 32 | n)
  end
  i = fm_at(2)
  px = fm_x(i) + 27
  pw = fm_w(i) - 55
  if pw <= 0
    ret
  end
  mode = as_get(win, DCT_MODE)
  if mode != 0
    dct_form(win, px, y, pw)
  else
    if n > 0
      dct_show(win, dct_row(win, as_get(win, DCT_SEL)), px, y, pw)
    else
      dk(F_ROWT, px, y + TITLEH + 18, AT_DCT_NONE, th_ink())
      fm_word(F_BODY, px, y + TITLEH + 58, AT_DCT_NONE2, fit(pw, mut))
    end
    btni(2, px, y + h - 92, 140, 28 << 16 | AT_DCT_ADD)
  end
  if as_get(win, DCT_MSGT) != 0
    dkr(F_SMALL, px + pw, y + h - 82, as_get(win, DCT_MSG), th_acc_text())
  end
  sep(px, y + h - 46, pw)
  fm_word(F_TINY, px, y + h - 34, AT_DCT_CREDIT, fit(pw, mut))
endfn

; what is there again when it is opened the next time (apps/keep.p): what was looked up, and a word that is being added
fn dct_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  kp_cells(win, 0, 10)
  b = static DCT_Q
  at = win * 40
  s = slice b at 40
  n = kp_bytes(s, 40)
  b = static DCT_E
  at = win * 160
  s = slice b at 160
  n = kp_bytes(s, 160)
endfn
