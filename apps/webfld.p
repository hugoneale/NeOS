; apps/webfld.p: the fields of a page's forms: what was typed into them and where the caret stands, tick boxes, lists to choose from,
; sliders, how each of them is drawn, and what a key or a press does to them on a page without scripts. On a page with scripts the
; scripts' own fields (apps/page2.js, page4.js) say what stands in them, and this file draws it.
; WFX: a row of 4 words for each field that was touched or shown, WFR_N at most: 0 its node, 1 how many bytes of text, 2 where they
; begin in WFV, 3 a tick (1 off, 2 on) or in a list one more than the number of the row chosen. The texts stand in WFV one after
; another in the order of the rows, G_FVT bytes in all. WG word G_FVN counts the rows, G_FOCUSN is the field that has the keys (0 none)
const WFR_N 64
static WFX 2048
const WFV_MAX 32768
static WFV 32768
const G_FVN 51
const G_FOCUSN 52
const G_FVT 63
; how many bytes of that field stand behind the caret, and behind the other end of what is selected (the same: nothing is)
const G_BEHIND 67
const G_SELB 68
; its list is open: 1. The row under the keys, the first row shown, and where the list was drawn: x << 32 | y, w << 32 | h, a row's height
const G_POP 69
const G_POPI 70
const G_POPT 71
const G_POPA 72
const G_POPB 73
const G_POPH 74
; where the field that has the keys was drawn, the same two words (for one that is typed into the second is its node); how wide its lines are; where a line ends; the line the caret is in
const G_FLA 75
const G_FLB 76
const G_FLW 77
const G_LEND 78
const G_FTOP 79
; the words "Submit" and "Reset" in WTX, for a button that has none
const G_SUBO 80
; the rows of an open list: the element of each
const WPO_N 600
static WPO 4800

fn wv_get r:i64 k:i64 -> i64
  t = static WFX
  ret t.u64[r * 4 + k]
endfn

fn wv_put r:i64 k:i64 v:i64
  t = static WFX
  t.u64[r * 4 + k] = v
endfn

fn wv_find n:i64 -> i64
  k = wg(G_FVN)
  for i 0 k
    if wv_get(i, 0) == n
      ret i
    end
  end
  ret 0 - 1
endfn

fn wv_len r:i64 -> i64
  ret wv_get(r, 1)
endfn

; a place as one word, and its y again, which can be less than nothing
fn wv_at x:i64 y:i64 -> i64
  ret (x << 32) | (y & 0xffffffff)
endfn

fn wv_y v:i64 -> i64
  v = v & 0xffffffff
  if v >> 31 != 0
    v -= 0x100000000
  end
  ret v
endfn

; the page's fields as they came: nothing is typed, nothing has the keys
fn wv_none
  wg_set(G_FVN, 0)
  wg_set(G_FVT, 0)
  wg_set(G_POP, 0)
  wg_set(G_BEHIND, 0)
  wg_set(G_SELB, 0)
endfn

; the row for field n, with the text the page gave it when there is none yet; -1 when there is no room
fn wv_row n:i64 -> i64
  r = wv_find(n)
  if r >= 0
    ret r
  end
  r = wg(G_FVN)
  if r >= WFR_N
    ret 0 - 1
  end
  off = 0
  m = 0
  tag = nd(n, N_TAG)
  if tag == TG_INPUT
    k = na_find(n, HA_VALUE)
    if k >= 0
      off = na_off(k)
      m = na_len(k)
    end
  end
  if tag == TG_TEXTAREA
    off = nd(n, N_X)
    m = nd(n, N_Y)
  end
  at = wg(G_FVT)
  if m > WFV_MAX - 64 - at
    ret 0 - 1
  end
  v = static WFV
  t = static WTX
  for i 0 m
    v[at + i] = t[off + i]
  end
  wv_put(r, 0, n)
  wv_put(r, 1, m)
  wv_put(r, 2, at)
  wv_put(r, 3, 0)
  wg_set(G_FVT, at + m)
  wg_set(G_FVN, r + 1)
  ret r
endfn

; bytes [a, b) of row r give way to room for k bytes. 1 when there was room
fn wv_make r:i64 a:i64 b:i64 k:i64 -> i64
  v = static WFV
  d = k - b + a
  e = wg(G_FVT)
  if e + d > WFV_MAX
    ret 0
  end
  p = wv_get(r, 2) + b
  if d < 0
    while p < e
      v[p + d] = v[p]
      p += 1
    end
  end
  if d > 0
    q = e - 1
    while q >= p
      v[q + d] = v[q]
      q -= 1
    end
  end
  wv_put(r, 1, wv_len(r) + d)
  n = wg(G_FVN)
  q = r + 1
  while q < n
    wv_put(q, 2, wv_get(q, 2) + d)
    q += 1
  end
  wg_set(G_FVT, e + d)
  ret 1
endfn

; s in place of the bytes [a, b) of row r
fn wv_splice r:i64 a:i64 b:i64 s:buf
  k = len(s)
  if wv_make(r, a, b, k) == 0
    ret
  end
  v = static WFV
  o = wv_get(r, 2) + a
  for i 0 k
    v[o + i] = s[i]
  end
endfn

; 1 for a button made with <input>
fn wv_press n:i64 -> i64
  ty = na_word(n, HA_TYPE)
  oc_ = 0
  if ty == KW_SUBMIT
    oc_ = 1
  end
  if oc_ == 0
    if ty == KW_RESET
      oc_ = 1
    end
  end
  if oc_ == 0
    if ty == TG_BUTTON
      oc_ = 1
    end
  end
  if oc_ == 0
    if ty == KW_IMAGE
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

; 1 for a tick box or one of a row of round ones
fn wv_tickable n:i64 -> i64
  if nd(n, N_TAG) != TG_INPUT
    ret 0
  end
  ty = na_word(n, HA_TYPE)
  oc_ = 0
  if ty == KW_CHECKBOX
    oc_ = 1
  end
  if oc_ == 0
    if ty == KW_RADIO
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 1
  end
  ret 0
endfn

; 1 when it is ticked (h HA_CHECKED) or chosen (HA_SELECTED): as the person left it, or as the page came
fn wv_on n:i64 h:i64 -> i64
  r = wv_find(n)
  if r >= 0
    k = wv_get(r, 3)
    if k != 0
      ret k - 1
    end
  end
  if na_find(n, h) >= 0
    ret 1
  end
  ret 0
endfn

fn wv_ticked n:i64 -> i64
  ret wv_on(n, HA_CHECKED)
endfn

fn wv_tick_set n:i64 t:i64
  r = wv_row(n)
  if r >= 0
    wv_put(r, 3, t + 1)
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
    e1_ = nn
    q = 2 - 1
    loop
      q += 1
      if q >= e1_
        break
      end
      if nd(q, N_KIND) != NK_EL
        cont
      end
      if wv_tickable(q) == 0
        cont
      end
      b = na_find(q, HA_NAME)
      if b < 0
        cont
      end
      oc_ = 0
      if wh_tx(na_off(b), na_len(b), 0) != h
        oc_ = 1
      end
      if oc_ == 0
        if na_word(q, HA_TYPE) != KW_RADIO
          oc_ = 1
        end
      end
      if oc_ != 0
        cont
      end
      if wv_ticked(q) != 0
        wv_tick_set(q, 0)
      end
    end
  end
  wv_tick_set(n, 1)
endfn

; 1 for a field one types into
fn wv_typed n:i64 -> i64
  if nd(n, N_KIND) != NK_EL
    ret 0
  end
  if nd(n, N_TAG) == TG_TEXTAREA
    ret 1
  end
  if nd(n, N_TAG) != TG_INPUT
    ret 0
  end
  oc_ = 0
  if wv_press(n) != 0
    oc_ = 1
  end
  if oc_ == 0
    if wv_tickable(n) != 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ty = na_word(n, HA_TYPE)
  oc_ = 0
  if ty == KW_HIDDEN
    oc_ = 1
  end
  if oc_ == 0
    if ty == KW_FILE
      oc_ = 1
    end
  end
  if oc_ == 0
    if ty == KW_RANGE
      oc_ = 1
    end
  end
  if oc_ == 0
    if ty == HA_COLOR
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret 1
endfn

; 1 for one that is switched off, itself or with the group it stands in
fn wv_off n:i64 -> i64
  if na_find(n, HA_DISABLED) >= 0
    ret 1
  end
  p = nd(n, N_PAR)
  while p > 1
    if nd(p, N_TAG) == TG_FIELDSET
      if na_find(p, HA_DISABLED) >= 0
        ret 1
      end
    end
    p = nd(p, N_PAR)
  end
  ret 0
endfn

; 1 for an element that Tab goes to
fn wv_stop n:i64 -> i64
  if nd(n, N_KIND) != NK_EL
    ret 0
  end
  tag = nd(n, N_TAG)
  if tag != TG_INPUT
    if tag != TG_TEXTAREA
      if tag != TG_SELECT
        if tag != TG_BUTTON
          ret 0
        end
      end
    end
  end
  oc_ = 0
  if st(n, S_DISP) == D_NONE
    oc_ = 1
  end
  if oc_ == 0
    if na_word(n, HA_TYPE) == KW_HIDDEN
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0
  end
  ret 1 - wv_off(n)
endfn

; ---------------------------------------------------------------- lists to choose from
; the option or group after q in list n; the list itself starts it. 0 when there is no other
fn wv_next n:i64 q:i64 -> i64
  nn = wg(G_NN)
  q += 1
  while q < nn
    p = nd(q, N_PAR)
    while p > n
      p = nd(p, N_PAR)
    end
    if p != n
      ret 0
    end
    if nd(q, N_KIND) == NK_EL
      oc_ = 0
      if nd(q, N_TAG) == TG_OPTION
        oc_ = 1
      end
      if oc_ == 0
        if nd(q, N_TAG) == TG_OPTGROUP
          oc_ = 1
        end
      end
      if oc_ != 0
        ret q
      end
    end
    q += 1
  end
  ret 0
endfn

; option k of list n, 0 when it has fewer
fn wv_opt n:i64 k:i64 -> i64
  q = wv_next(n, n)
  while q != 0
    if nd(q, N_TAG) == TG_OPTION
      if k == 0
        ret q
      end
      k -= 1
    end
    q = wv_next(n, q)
  end
  ret 0
endfn

; the words of option q: G_BOFF and G_BLEN
fn wv_words q:i64
  wg_set(G_BLEN, 0)
  k = na_find(q, HA_LABEL)
  if k >= 0
    if na_len(k) > 0
      wg_set(G_BOFF, na_off(k))
      wg_set(G_BLEN, na_len(k))
      ret
    end
  end
  if nd(q, N_TAG) != TG_OPTION
    ret
  end
  c = nd(q, N_FIRST)
  t = static WTX
  while c != 0
    if nd(c, N_KIND) == NK_TEXT
      a = nd(c, N_A)
      m = nd(c, N_B)
      while m > 0
        if t[a] > 32
          break
        end
        a += 1
        m -= 1
      end
      while m > 0
        if t[a + m - 1] > 32
          break
        end
        m -= 1
      end
      if m > 0
        wg_set(G_BOFF, a)
        wg_set(G_BLEN, m)
        ret
      end
    end
    c = nd(c, N_NEXT)
  end
endfn

; 1 for a list that shows its rows on the page: how many
fn wv_rows n:i64 -> i64
  k = na_num(n, HA_SIZE)
  if na_find(n, HA_MULTIPLE) >= 0
    if k < 1
      k = 4
    end
    ret wmin(k, 100)
  end
  if k > 1
    ret wmin(k, 100)
  end
  ret 0
endfn

; the number of the row chosen in list n: the last one marked, else the first that can be; -1 for none
fn wv_chosen n:i64 -> i64
  r = wv_find(n)
  if r >= 0
    if wv_get(r, 3) != 0
      ret wv_get(r, 3) - 1
    end
  end
  k = 0
  hit = 0 - 1
  one = 0 - 1
  q = wv_next(n, n)
  while q != 0
    if nd(q, N_TAG) == TG_OPTION
      if na_find(q, HA_SELECTED) >= 0
        hit = k
      end
      if one < 0
        if na_find(q, HA_DISABLED) < 0
          one = k
        end
      end
      k += 1
    end
    q = wv_next(n, q)
  end
  if hit >= 0
    ret hit
  end
  if wv_rows(n) != 0
    ret 0 - 1
  end
  ret one
endfn

; row k of list n is chosen; in a list of many it is turned over
fn wv_pick n:i64 k:i64
  if na_find(n, HA_MULTIPLE) >= 0
    q = wv_opt(n, k)
    if q != 0
      wv_tick_set(q, 1 - wv_on(q, HA_SELECTED))
    end
    ret
  end
  wv_tick_set(n, k)
endfn

; from row k of list n the next one up (d -1) or down (1) that can be chosen; k when there is none
fn wv_step n:i64 k:i64 d:i64 -> i64
  i = k + d
  while i >= 0
    q = wv_opt(n, i)
    if q == 0
      ret k
    end
    if na_find(q, HA_DISABLED) < 0
      ret i
    end
    i += d
  end
  ret k
endfn

; the first row after k whose words begin with the letter c, k when none does
fn wv_letter n:i64 k:i64 c:i64 -> i64
  c = w_lower(c)
  t = static WTX
  i = 0
  one = 0 - 1
  q = wv_next(n, n)
  while q != 0
    if nd(q, N_TAG) == TG_OPTION
      wv_words(q)
      if wg(G_BLEN) > 0
        if w_lower(t[wg(G_BOFF)]) == c
          if i > k
            ret i
          end
          if one < 0
            one = i
          end
        end
      end
      i += 1
    end
    q = wv_next(n, q)
  end
  if one >= 0
    ret one
  end
  ret k
endfn

fn wv_open n:i64
  wg_set(G_POP, 1)
  wg_set(G_POPI, wmax(wv_chosen(n), 0))
  wg_set(G_POPT, 0)
  wg_set(G_POPA, 0)
  wg_set(G_POPB, 0)
endfn

; ---------------------------------------------------------------- numbers
; an attribute read as a number, in thousandths; no when there is none
fn wv_milli n:i64 h:i64 no:i64 -> i64
  k = na_find(n, h)
  if k < 0
    ret no
  end
  t = static WTX
  a1_ = na_off(k)
  a2_ = na_len(k)
  s = slice t a1_ a2_
  ret wv_num(s, no)
endfn

fn wv_num s:buf no:i64 -> i64
  m = len(s)
  i = 0
  neg = 0
  if m > 0
    if s[0] == 45
      neg = 1
      i = 1
    end
  end
  v = 0
  d = 0
  dot = 0
  while i < m
    c = s[i]
    oc_ = 0
    if c == 46
      if dot == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      dot = 1000
    else
      oc_ = 0
      if c >= 48
        if c <= 57
          oc_ = 1
        end
      end
      if oc_ != 0
        d = 1
        if dot == 0
          v = wmin(v * 10 + c * 1000 - 48000, 1000000000000)
        else
          if dot > 1
            dot = dot / 10
            v += (c - 48) * dot
          end
        end
      else
        break
      end
    end
    i += 1
  end
  if d == 0
    ret no
  end
  if neg != 0
    ret 0 - v
  end
  ret v
endfn

; v thousandths as text in place of what stands in row r
fn wv_write r:i64 v:i64
  b = static WFD
  i = 40
  neg = 0
  if v < 0
    neg = 1
    v = 0 - v
  end
  f = v % 1000
  v = v / 1000
  if f != 0
    k = 3
    while f % 10 == 0
      f = f / 10
      k -= 1
    end
    while k > 0
      i -= 1
      b[i] = 48 + f % 10
      f = f / 10
      k -= 1
    end
    i -= 1
    b[i] = 46
  end
  loop
    i -= 1
    b[i] = 48 + v % 10
    v = v / 10
    if v == 0
      break
    end
  end
  if neg != 0
    i -= 1
    b[i] = 45
  end
  m = 40 - i
  s = slice b i m
  wv_splice(r, 0, wv_len(r), s)
endfn

; what field n of numbers holds, in thousandths
fn wv_value n:i64 no:i64 -> i64
  r = wv_find(n)
  if r < 0
    ret wv_milli(n, HA_VALUE, no)
  end
  v = static WFV
  a1_ = wv_get(r, 2)
  a2_ = wv_len(r)
  s = slice v a1_ a2_
  ret wv_num(s, no)
endfn

; field n of numbers gets v, kept between its ends and on one of its steps
fn wv_value_set n:i64 v:i64
  lo = wv_milli(n, HA_MIN, 0 - 1000000000000)
  hi = wv_milli(n, HA_MAX, 1000000000000)
  if na_word(n, HA_TYPE) == KW_RANGE
    lo = wv_milli(n, HA_MIN, 0)
    hi = wv_milli(n, HA_MAX, 100000)
  end
  s = wv_milli(n, HA_STEP, 1000)
  if s > 0
    if lo > 0 - 1000000000000
      v = lo + (v - lo + s / 2) / s * s
    end
  end
  v = wmax(wmin(v, hi), lo)
  r = wv_row(n)
  if r >= 0
    wv_write(r, v)
  end
endfn

; how far along slider n stands, 0 to 1000
fn wv_share n:i64 -> i64
  tag = nd(n, N_TAG)
  lo = wv_milli(n, HA_MIN, 0)
  if tag == TG_PROGRESS
    lo = 0
  end
  hi = 100000
  if tag != TG_INPUT
    hi = 1000
  end
  hi = wv_milli(n, HA_MAX, hi)
  if hi <= lo
    ret 0
  end
  v = wv_value(n, (lo + hi) / 2)
  ret wmax(wmin((v - lo) * 1000 / (hi - lo), 1000), 0)
endfn

; ---------------------------------------------------------------- lines and the caret
; the line of a text of m bytes at b in WFV that begins at a, w4 quarters of a pixel wide: where the next one begins, -1 after the
; last; G_LEND: where its words end
fn wv_line b:i64 a:i64 m:i64 f:i64 w4:i64 -> i64
  v = static WFV
  u = 0
  sp = 0
  i = a
  while i < m
    c = v[b + i]
    if c == 10
      wg_set(G_LEND, i)
      ret i + 1
    end
    u += wf_adv(f, c)
    if c == 32
      sp = i + 1
    else
      if u > w4
        if i > a
          if sp > a
            i = sp
          end
          wg_set(G_LEND, i)
          ret i
        end
      end
    end
    i += 1
  end
  wg_set(G_LEND, m)
  ret 0 - 1
endfn

; the bytes [a, e) at b in WFV, how wide
fn wv_wide b:i64 a:i64 e:i64 f:i64 -> i64
  v = static WFV
  u = 0
  while a < e
    u += wf_adv(f, v[b + a])
    a += 1
  end
  ret u
endfn

; of the line [a, e) the place x quarters of a pixel in
fn wv_near b:i64 a:i64 e:i64 f:i64 x:i64 -> i64
  v = static WFV
  u = 0
  while a < e
    c = wf_adv(f, v[b + a])
    if u + c / 2 > x
      ret a
    end
    u += c
    a += 1
  end
  ret a
endfn

; the caret in the field that has the keys
fn wv_caret r:i64 -> i64
  ret wmax(wv_len(r) - wg(G_BEHIND), 0)
endfn

; from the caret of row r of field n: 1 a line down, -1 up, 2 the end of the line, -2 its start. Returns the place
fn wv_go n:i64 r:i64 d:i64 -> i64
  m = wv_len(r)
  c = wv_caret(r)
  if nd(n, N_TAG) != TG_TEXTAREA
    if d < 0
      ret 0
    end
    ret m
  end
  f = st(n, S_FONT)
  w4 = wmax(wg(G_FLW), 40)
  b = wv_get(r, 2)
  a = 0
  was = 0 - 1
  wase = 0
  loop
    x = wv_line(b, a, m, f, w4)
    e = wg(G_LEND)
    in = 0
    oc_ = 0
    if x < 0
      oc_ = 1
    end
    if oc_ == 0
      if c < x
        oc_ = 1
      end
    end
    if oc_ != 0
      in = 1
    end
    if in != 0
      if d == 2
        ret e
      end
      if d == 0 - 2
        ret a
      end
      at = wv_wide(b, a, wmin(c, e), f)
      if d < 0
        if was < 0
          ret 0
        end
        ret wv_near(b, was, wase, f, at)
      end
      if x < 0
        ret m
      end
      y = wv_line(b, x, m, f, w4)
      ret wv_near(b, x, wg(G_LEND), f, at)
    end
    was = a
    wase = e
    if wase == x
      wase = x - 1
    end
    a = x
  end
  ret m
endfn

; the place in the text of field n, which has the keys, under (x, y) of the window
fn wv_under n:i64 x:i64 y:i64 -> i64
  r = wv_row(n)
  if r < 0
    ret 0
  end
  f = st(n, S_FONT)
  m = wv_len(r)
  b = wv_get(r, 2)
  x = (x - (wg(G_FLA) >> 32)) * 4
  y -= wv_y(wg(G_FLA))
  if nd(n, N_TAG) != TG_TEXTAREA
    if na_word(n, HA_TYPE) == KW_PASSWORD
      ret wmin(m, wmax(wg(G_FTOP) + (x + 8) / wmax(wf_adv(f, 128), 1), 0))
    end
    ret wv_near(b, wmin(wg(G_FTOP), m), m, f, x)
  end
  k = wmax(y, 0) / wmax(wl_lh(n), 1) + wg(G_FTOP)
  a = 0
  loop
    nx = wv_line(b, a, m, f, wmax(wg(G_FLW), 40))
    oc_ = 0
    if k == 0
      oc_ = 1
    end
    if oc_ == 0
      if nx < 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret wv_near(b, a, wg(G_LEND), f, x)
    end
    k -= 1
    a = nx
  end
  ret m
endfn

; the caret of row r goes to p; keep 1: what lies between is selected
fn wv_to r:i64 p:i64 keep:i64
  wg_set(G_BEHIND, wv_len(r) - p)
  if keep == 0
    wg_set(G_SELB, wg(G_BEHIND))
  end
endfn

; what is selected in row r gives way to s
fn wv_type n:i64 r:i64 s:buf
  m = wv_len(r)
  a = m - wmax(wg(G_BEHIND), wg(G_SELB))
  b = m - wmin(wg(G_BEHIND), wg(G_SELB))
  if na_find(n, HA_READONLY) >= 0
    ret
  end
  k = len(s)
  x = na_num(n, HA_MAXLENGTH)
  if x > 0
    k = wmin(k, wmax(x - m + b - a, 0))
  end
  q = slice s 0 k
  wv_splice(r, a, b, q)
  wv_to(r, wmin(a + k, wv_len(r)), 0)
endfn

; a key in field n of a page without scripts, one that is typed into: 1 when it was used up
fn wv_edit n:i64 c:i64 mods:i64 -> i64
  r = wv_row(n)
  if r < 0
    ret 1
  end
  m = wv_len(r)
  if wg(G_BEHIND) > m
    wg_set(G_BEHIND, m)
  end
  if wg(G_SELB) > m
    wg_set(G_SELB, m)
  end
  e = m - wg(G_BEHIND)
  s = m - wg(G_SELB)
  lo = wmin(e, s)
  hi = wmax(e, s)
  keep = 0
  if mods & 8 != 0
    keep = 1
  end
  area = 0
  if nd(n, N_TAG) == TG_TEXTAREA
    area = 1
  end
  t = static WFD
  if mods & 4 != 0
    if c == 97
      wg_set(G_BEHIND, 0)
      wg_set(G_SELB, m)
      ret 1
    end
    oc_ = 0
    if c == 99
      oc_ = 1
    end
    if oc_ == 0
      if c == 120
        oc_ = 1
      end
    end
    if oc_ != 0
      oc_ = 0
      if lo == hi
        oc_ = 1
      end
      if oc_ == 0
        if na_word(n, HA_TYPE) == KW_PASSWORD
          oc_ = 1
        end
      end
      if oc_ != 0
        ret 1
      end
      v = static WFV
      at = wv_get(r, 2) + lo
      k = hi - lo
      b = slice v at k
      clip_set(b)
      if c == 120
        b = slice t 0 0
        wv_type(n, r, b)
      end
      ret 1
    end
    if c == 118
      k = clip_len()
      q = static CLIP
      if area == 0
        for i 0 k
          if q[i] == 10
            k = i
            break
          end
        end
      end
      b = slice q 0 k
      wv_type(n, r, b)
      ret 1
    end
    ret 0
  end
  if c < 202
    if c < 200
      if c == 8
        if lo == hi
          wg_set(G_SELB, wmin(wg(G_BEHIND) + 1, m))
        end
        b = slice t 0 0
        wv_type(n, r, b)
        ret 1
      else
        if c == 127
          if lo == hi
            wg_set(G_SELB, wmax(wg(G_BEHIND) - 1, 0))
          end
          b = slice t 0 0
          wv_type(n, r, b)
          ret 1
        end
      end
    else
      if c == 200
        oc_ = 0
        if lo < hi
          if keep == 0
            oc_ = 1
          end
        end
        if oc_ != 0
          wv_to(r, lo, 0)
        else
          wv_to(r, wmax(e - 1, 0), keep)
        end
        ret 1
      else
        if c == 201
          oc_ = 0
          if lo < hi
            if keep == 0
              oc_ = 1
            end
          end
          if oc_ != 0
            wv_to(r, hi, 0)
          else
            wv_to(r, wmin(e + 1, m), keep)
          end
          ret 1
        end
      end
    end
  else
    if c < 208
      if c == 202
        if na_word(n, HA_TYPE) == KW_NUMBER
          wv_value_set(n, wv_value(n, 0) + wv_milli(n, HA_STEP, 1000))
          ret 1
        end
        wv_to(r, wv_go(n, r, 0 - 1), keep)
        ret 1
      else
        if c == 203
          if na_word(n, HA_TYPE) == KW_NUMBER
            wv_value_set(n, wv_value(n, 0) - wv_milli(n, HA_STEP, 1000))
            ret 1
          end
          wv_to(r, wv_go(n, r, 1), keep)
          ret 1
        end
      end
    else
      if c == 208
        wv_to(r, wv_go(n, r, 0 - 2), keep)
        ret 1
      else
        if c == 214
          wv_to(r, wv_go(n, r, 2), keep)
          ret 1
        end
      end
    end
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
    if area == 0
      ret 0
    end
    c = 10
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
  end
  t[0] = c
  b = slice t 0 1
  wv_type(n, r, b)
  ret 1
endfn

; ---------------------------------------------------------------- how big
; what is around the words of element n: across (h 0) or down (1), of a box lw wide
fn wv_edge n:i64 lw:i64 h:i64 -> i64
  if h != 0
    ret st(n, S_BT) + st(n, S_BB) + wl_res(st(n, S_PT), lw) + wl_res(st(n, S_PB), lw)
  end
  ret st(n, S_BL) + st(n, S_BR) + wl_res(st(n, S_PL), lw) + wl_res(st(n, S_PR), lw)
endfn

; "Submit" or "Reset", for a button the page gave no words: G_BOFF, G_BLEN
fn wv_name reset:i64
  i = 0
  o = wg(G_SUBO)
  t = static WTX
  w = static WFW
  ok = 0
  if o + 11 <= wg(G_TXN)
    ok = 1
    for i 0 11
      if t[o + i] != w[i]
        ok = 0
        break
      end
    end
  end
  if ok == 0
    o = wg(G_TXN)
    for i 0 11
      wt_put(w[i])
    end
    if wg(G_TXN) != o + 11
      ret
    end
    wg_set(G_SUBO, o)
  end
  if reset != 0
    wg_set(G_BOFF, o + 6)
    wg_set(G_BLEN, 5)
    ret
  end
  wg_set(G_BOFF, o)
  wg_set(G_BLEN, 6)
endfn

; the natural size of field n without what is around it: w << 32 | h. G_BOFF, G_BLEN: its words
fn wv_size n:i64 -> i64
  tag = nd(n, N_TAG)
  f = st(n, S_FONT)
  lh = wl_lh(n)
  fs = wmax(st(n, S_FS), 1)
  w = 0
  h = lh
  k = 0 - 1
  if tag == TG_INPUT
    ty = na_word(n, HA_TYPE)
    k = na_find(n, HA_VALUE)
    if k >= 0
      wg_set(G_BOFF, na_off(k))
      wg_set(G_BLEN, na_len(k))
    end
    if ty == KW_RANGE
      ret (ws_zoom(129) << 32) | ws_zoom(16)
    end
    if ty == HA_COLOR
      ret (ws_zoom(44) << 32) | ws_zoom(23)
    end
    if wv_tickable(n) != 0
      wg_set(G_BLEN, 0)
      ret (ws_zoom(13) << 32) | ws_zoom(13)
    end
    if wv_press(n) != 0
      if k < 0
        if ty == KW_SUBMIT
          wv_name(0)
        end
      end
      if k < 0
        if ty == KW_RESET
          wv_name(1)
        end
      end
      ret (((wf_w4(f, wg(G_BOFF), wg(G_BLEN)) + 3) >> 2) << 32) | h
    end
    sz = na_num(n, HA_SIZE)
    if sz < 1
      sz = 20
    end
    w = wmin(sz, 200) * fs * 575 / 1000
    if ty == KW_FILE
      w = fs * 19
    end
  end
  if tag == TG_TEXTAREA
    c = na_num(n, HA_COLS)
    r = na_num(n, HA_ROWS)
    if c < 1
      c = 20
    end
    if r < 1
      r = 2
    end
    w = wmin(c, 300) * wf_adv(f, 48) / 4 + 15
    h = wmin(r, 300) * lh
  end
  if tag == TG_SELECT
    q = wv_next(n, n)
    i = 0
    loop
      if q == 0
        break
      end
      if i >= WPO_N
        break
      end
      wv_words(q)
      w = wmax(w, (wf_w4(f, wg(G_BOFF), wg(G_BLEN)) + 3) >> 2)
      q = wv_next(n, q)
      i += 1
    end
    wg_set(G_BLEN, 0)
    r = wv_rows(n)
    if r != 0
      h = r * lh
      w += 8
    else
      w += 22
    end
  end
  oc_ = 0
  if tag == TG_PROGRESS
    oc_ = 1
  end
  if oc_ == 0
    if tag == TG_METER
      oc_ = 1
    end
  end
  if oc_ != 0
    w = fs * 10
    if tag == TG_METER
      w = fs * 5
    end
  end
  oc_ = 0
  if tag == TG_PROGRESS
    oc_ = 1
  end
  if oc_ == 0
    if tag == TG_METER
      oc_ = 1
    end
  end
  if oc_ != 0
    h = fs
  end
  ret (w << 32) | h
endfn

; 1 for the elements this file knows
fn wv_field n:i64 -> i64
  if nd(n, N_TAG) < TG_PROGRESS
    if nd(n, N_TAG) == TG_SELECT
      ret 1
    else
      if nd(n, N_TAG) == TG_TEXTAREA
        ret 1
      end
    end
  else
    if nd(n, N_TAG) < TG_INPUT
      if nd(n, N_TAG) == TG_PROGRESS
        ret 1
      end
    else
      if nd(n, N_TAG) == TG_INPUT
        ret 1
      else
        if nd(n, N_TAG) == TG_METER
          ret 1
        end
      end
    end
  end
  ret 0
endfn
; ---------------------------------------------------------------- drawing
static WFD 128

; words s at (x, y), cut off where the box they stand in ends
fn wd_say f:i64 x:i64 y:i64 s:buf col:i64
  m = len(s)
  if lb(L_CUT) != 0
    mid = y + wf_lh(f) / 2
    oc_ = 0
    if mid < lb(L_CY0)
      oc_ = 1
    end
    if oc_ == 0
      if mid >= lb(L_CY1)
        oc_ = 1
      end
    end
    if oc_ == 0
      if x + 1 < lb(L_CX0)
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
    u = (lb(L_CX1) - x) * 4
    for i 0 m
      u -= wf_adv(f, s[i])
      if u < 0
        m = i
        break
      end
    end
  end
  if m <= 0
    ret
  end
  k = slice s 0 m
  dt(f, x, y, k, col)
endfn

; words of the page in the width w; ali 3 in the middle, 2 at the right
fn wd_label f:i64 x:i64 y:i64 w:i64 col:i64 ali:i64
  o = wg(G_BOFF)
  m = wd_fit(f, o, wg(G_BLEN), w)
  if m <= 0
    ret
  end
  d = w - ((wf_w4(f, o, m) + 3) >> 2)
  if ali == 3
    x += d / 2
  end
  if ali == 2
    x += d
  end
  t = static WTX
  s = slice t o m
  wd_say(f, x, y, s, col)
endfn

; the edge around the field that has the keys
fn wd_ring n:i64 x:i64 y:i64 w:i64 h:i64
  if wg(G_FOCUSN) != n
    ret
  end
  b = st(n, S_BG)
  if b < 0
    if st(n, S_BT) == 0
      ret
    end
  end
  crect(x - 2, y - 2, w + 4, h + 4, pk(wmax(wd_rad(n, w, h), 3) + 2, 0x0b57d0, 256))
  if b < 0
    crect(x, y, w, h, pk(wd_rad(n, w, h), pw_behind(n, 0), 256))
  end
endfn

; field n in the box at (x, y), wh its width << 16 | height
fn wd_field n:i64 x:i64 y:i64 wh:i64
  i = 0
  w = wh >> 16
  h = wh & 0xffff
  tag = nd(n, N_TAG)
  ty = 0
  if tag == TG_INPUT
    ty = na_word(n, HA_TYPE)
  end
  if wv_tickable(n) != 0
    p = 2
    if ty == KW_RADIO
      p = wmin(w, h) / 2
    end
    if wg(G_FOCUSN) == n
      crect(x - 2, y - 2, w + 4, h + 4, pk(p + 2, 0x9cc0f7, 256))
    end
    on = wv_ticked(n)
    c = 0x767676
    if on != 0
      c = 0x0b57d0
    end
    if wv_off(n) != 0
      c = 0xb8bcc4
    end
    crect(x, y, w, h, pk(p, c, 256))
    if on == 0
      crect(x + 1, y + 1, w - 2, h - 2, pk(wmax(p - 1, 0), 0xffffff, 256))
      ret
    end
    if ty == KW_RADIO
      crect(x + 2, y + 2, w - 4, h - 4, pk(wmax(p - 2, 0), 0xffffff, 256))
      crect(x + 4, y + 4, w - 8, h - 8, pk(wmax(p - 4, 0), c, 256))
      ret
    end
    b = static WFD
    b[0] = 135
    s = slice b 0 1
    wd_say(F_SMALL, x + (w * 4 - wf_adv(F_SMALL, 135)) / 8, y + (h - wf_lh(F_SMALL)) / 2, s, 0xffffff)
    ret
  end
  bar = 0
  oc_ = 0
  if tag == TG_PROGRESS
    oc_ = 1
  end
  if oc_ == 0
    if tag == TG_METER
      oc_ = 1
    end
  end
  if oc_ != 0
    bar = 1
  end
  oc_ = 0
  if bar != 0
    oc_ = 1
  end
  if oc_ == 0
    if ty == KW_RANGE
      oc_ = 1
    end
  end
  if oc_ != 0
    v = wv_share(n)
    c = 0x0b57d0
    if tag == TG_METER
      c = 0x188038
    end
    if wv_off(n) != 0
      c = 0xb8bcc4
    end
    if bar != 0
      crect(x, y, w, h, pk(wmin(h / 2, 4), 0xe4e6ea, 256))
      if na_find(n, HA_VALUE) < 0
        v = 0
      end
      if v != 0
        crect(x, y, wmax(w * v / 1000, 2), h, pk(wmin(h / 2, 4), c, 256))
      end
      ret
    end
    k = wmin(16, h)
    at = (w - k) * v / 1000
    crect(x, y + h / 2 - 2, w, 4, pk(2, 0xd3d7de, 256))
    crect(x, y + h / 2 - 2, at + k / 2, 4, pk(2, c, 256))
    if wg(G_FOCUSN) == n
      crect(x + at - 3, y + (h - k) / 2 - 3, k + 6, k + 6, pk(k / 2 + 3, 0x9cc0f7, 256))
    end
    crect(x + at, y + (h - k) / 2, k, k, pk(k / 2, c, 256))
    ret
  end
  wd_ring(n, x, y, w, h)
  wd_boxat(n, x, y, w, h)
  f = st(n, S_FONT)
  lh = wf_lh(f)
  col = wd_ink(n, st(n, S_COLOR))
  pale = pw_mixc(col, pw_behind(n, 1), 140)
  if wv_off(n) != 0
    col = pale
  end
  ix = x + st(n, S_BL) + wl_res(st(n, S_PL), w)
  iy = y + st(n, S_BT) + wl_res(st(n, S_PT), w)
  iw = w - wv_edge(n, w, 0)
  ih = h - wv_edge(n, w, 1)
  mid = iy + (ih - lh) / 2
  ali = 1
  if st(n, S_ALIGN) == 1
    ali = 3
  end
  if st(n, S_ALIGN) == 2
    ali = 2
  end
  if tag == TG_SELECT
    wd_list(n, ix, iy, (iw << 16) | ih, col)
    if wg(G_FOCUSN) == n
      wg_set(G_FLA, wv_at(x, y))
      wg_set(G_FLB, (w << 32) | h)
    end
    ret
  end
  k = wv_size(n)
  if ty == HA_COLOR
    c = 0
    r = na_find(n, HA_VALUE)
    if r >= 0
      t = static WTX
      o = na_off(r)
      q = na_len(r)
      i = 1
      while i < q
        d = w_lower(t[o + i])
        if d >= 97
          d -= 39
        end
        c = (c << 4) | ((d - 48) & 15)
        i += 1
      end
    end
    crect(ix, iy, iw, ih, pk(1, c & 0xffffff, 256))
    ret
  end
  if wv_press(n) != 0
    wd_label(f, ix, mid, iw, col, 3)
    ret
  end
  if ty == KW_FILE
    wd_file(n, ix, mid, (iw << 16) | lh, col)
    ret
  end
  r = wv_row(n)
  m = 0
  if r >= 0
    m = wv_len(r)
  end
  focus = 0
  if wg(G_FOCUSN) == n
    focus = 1
  end
  if m == 0
    k = na_find(n, HA_PLACEHOLDER)
    if k >= 0
      wg_set(G_BOFF, na_off(k))
      wg_set(G_BLEN, na_len(k))
      if tag == TG_TEXTAREA
        mid = iy + (wl_lh(n) - lh) / 2
        ali = 1
      end
      wd_label(f, ix, mid, iw, pale, ali)
    end
    oc_ = 0
    if focus == 0
      oc_ = 1
    end
    if oc_ == 0
      if r < 0
        oc_ = 1
      end
    end
    if oc_ != 0
      ret
    end
  end
  b = wv_get(r, 2)
  v = static WFV
  c = m
  s0 = 0
  s1 = 0
  if focus != 0
    c = wv_caret(r)
    s0 = wmax(m - wmax(wg(G_BEHIND), wg(G_SELB)), 0)
    s1 = m - wmin(wg(G_BEHIND), wg(G_SELB))
  end
  w4 = iw * 4
  if tag == TG_TEXTAREA
    ; its lines are as far apart as the page says
    up = wl_lh(n)
    fit = wmax(ih / wmax(up, 1), 1)
    mid = (up - lh) / 2
    w4 = wmax(w4 - 48, 40)
    ; which line the caret is in, and how many there are
    a = 0
    k = 0
    in = 0
    loop
      nx = wv_line(b, a, m, f, w4)
      if c >= a
        in = k
      end
      k += 1
      if nx < 0
        break
      end
      a = nx
    end
    top = 0
    if focus != 0
      top = wmax(in - fit + 1, 0)
      wg_set(G_FTOP, top)
      wg_set(G_FLA, wv_at(ix, iy))
      wg_set(G_FLW, w4)
      wg_set(G_FLB, n)
    end
    a = 0
    i = 0
    while i < top + fit
      nx = wv_line(b, a, m, f, w4)
      e = wg(G_LEND)
      if i >= top
        yy = iy + (i - top) * up + mid
        if s0 < s1
          if s0 <= e
            if s1 > a
              x0 = wv_wide(b, a, wmax(s0, a), f) >> 2
              x1 = wv_wide(b, a, wmin(s1, e), f) >> 2
              crect(ix + x0, yy, wmax(x1 - x0, 3), lh, pk(0, 0xb3d4fc, 256))
            end
          end
        end
        o = b + a
        q = wmin(e - a, 2000)
        s = slice v o q
        wd_say(f, ix, yy, s, col)
        if focus != 0
          if i == in
            if s0 == s1
              crect(ix + (wv_wide(b, a, wmin(c, e), f) >> 2), yy, 1, lh, pk(0, col, 256))
            end
          end
        end
      end
      if nx < 0
        break
      end
      a = nx
      i += 1
    end
    if k > fit
      q = wmax(ih * fit / k, 12)
      crect(ix + iw - 5, iy + (ih - q) * top / (k - fit), 5, q, pk(2, 0xc0c4cc, 256))
    end
    ret
  end
  dots = 0
  if ty == KW_PASSWORD
    dots = wf_adv(f, 128)
  end
  ; the part shown has the caret in it, and as much in front of it as there is room for
  a = c
  u = 0
  while a > 0
    k = dots
    if k == 0
      k = wf_adv(f, v[b + a - 1])
    end
    if u + k > w4 - 8
      break
    end
    u += k
    a -= 1
  end
  if focus == 0
    a = 0
  end
  e = a
  u = 0
  xc = 0
  x0 = 0
  x1 = 0
  while e <= m
    if e == c
      xc = u
    end
    if e <= s0
      x0 = u
    end
    if e <= s1
      x1 = u
    end
    if e == m
      break
    end
    k = dots
    if k == 0
      k = wf_adv(f, v[b + e])
    end
    if u + k > w4
      break
    end
    u += k
    e += 1
  end
  if a == 0
    if e == m
      if ali == 3
        ix += (w4 - u) / 8
      end
      if ali == 2
        ix += (w4 - u) / 4 - 1
      end
    end
  end
  if focus != 0
    wg_set(G_FTOP, a)
    wg_set(G_FLA, wv_at(ix, mid))
    wg_set(G_FLB, n)
  end
  if x1 > x0
    crect(ix + (x0 >> 2), mid, (x1 - x0) >> 2, lh, pk(0, 0xb3d4fc, 256))
  end
  q = e - a
  if dots != 0
    t = static WFD
    q = wmin(q, 120)
    for i 0 q
      t[i] = 128
    end
    s = slice t 0 q
    wd_say(f, ix, mid, s, col)
  else
    o = b + a
    s = slice v o q
    wd_say(f, ix, mid, s, col)
  end
  if focus != 0
    if s0 == s1
      crect(ix + (xc >> 2), mid, 1, lh, pk(0, col, 256))
    end
  end
endfn

; a field for a file: a button and the name
fn wd_file n:i64 x:i64 y:i64 wh:i64 col:i64
  w = wh >> 16
  h = wh & 0xffff
  f = st(n, S_FONT)
  t = static WFW
  b = slice t 11 11
  k = 11
  u = 0
  for i 0 k
    u += wf_adv(f, b[i])
  end
  u = (u >> 2) + 12
  crect(x, y - 1, u, h + 2, pk(3, 0xe9e9ed, 256))
  wd_say(f, x + 6, y, b, 0x101418)
  b = slice t 22 14
  wd_say(f, x + u + 6, y, b, col)
endfn

; list n: the row chosen and an arrow, or its rows
fn wd_list n:i64 x:i64 y:i64 wh:i64 col:i64
  w = wh >> 16
  h = wh & 0xffff
  f = st(n, S_FONT)
  lh = wl_lh(n)
  k = wv_chosen(n)
  if wv_rows(n) == 0
    if k >= 0
      wv_words(wv_opt(n, k))
      wd_label(f, x + 4, y + (h - wf_lh(f)) / 2, w - 20, col, 1)
    end
    if st(n, S_BGI) == 0
      b = static WFD
      b[0] = 131
      ax = x + w - 12
      ay = y + h / 2 - 2
      for i 0 5
        crect(ax + i, ay + i, 9 - i * 2, 1, pk(0, col, 256))
      end
    end
    ret
  end
  many = 0
  if na_find(n, HA_MULTIPLE) >= 0
    many = 1
  end
  i = 0
  yy = y
  q = wv_next(n, n)
  loop
    if q == 0
      break
    end
    if yy + lh > y + h + 2
      break
    end
    wv_words(q)
    on = 0
    c = col
    d = 3
    if nd(q, N_TAG) == TG_OPTION
      if many != 0
        on = wv_on(q, HA_SELECTED)
      else
        if i == k
          on = 1
        end
      end
      i += 1
      if nd(q, N_PAR) != n
        d = 14
      end
      if na_find(q, HA_DISABLED) >= 0
        c = 0x9aa0a6
      end
    end
    if on != 0
      crect(x, yy, w, lh, pk(0, 0xcfe1fb, 256))
      c = 0x101418
    end
    wd_label(f, x + d, yy + (lh - wf_lh(f)) / 2, w - d, c, 1)
    yy += lh
    q = wv_next(n, q)
  end
endfn

; the open list of the field that has the keys, over the page between the lines y0 and y1 of the window
fn wd_pop y0:i64 y1:i64
  if wg(G_POP) == 0
    ret
  end
  n = wg(G_FOCUSN)
  oc_ = 0
  if n == 0
    oc_ = 1
  end
  if oc_ == 0
    if wg(G_FLB) == 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  if nd(n, N_TAG) != TG_SELECT
    ret
  end
  o = static WPO
  c = 0
  i = 0
  cur = 0
  q = wv_next(n, n)
  loop
    if q == 0
      break
    end
    if c >= WPO_N
      break
    end
    if nd(q, N_TAG) == TG_OPTION
      if i == wg(G_POPI)
        cur = c
      end
      i += 1
    end
    o.u64[c] = q
    c += 1
    q = wv_next(n, q)
  end
  if c == 0
    wg_set(G_POP, 0)
    ret
  end
  f = st(n, S_FONT)
  rh = wf_lh(f) + 6
  x = wg(G_FLA) >> 32
  y = wv_y(wg(G_FLA))
  w = wmax(wg(G_FLB) >> 32, (wv_size(n) >> 32) + 12)
  h = wg(G_FLB) & 0xffffffff
  under = y1 - y - h - 4
  over = y - y0 - 4
  k = wmin(c, 14)
  room = under
  if k * rh > under
    if over > under
      room = over
    end
  end
  k = wmax(wmin(k, (room - 8) / rh), 1)
  hh = k * rh + 8
  oc_ = 0
  if room == over
    if room != under
      oc_ = 1
    end
  end
  if oc_ != 0
    y = y - hh - 2
  else
    y = y + h + 2
  end
  t = wg(G_POPT)
  oc_ = 0
  if wg(G_POPA) == 0
    oc_ = 1
  end
  if oc_ == 0
    if wg(G_POPH) != cur
      oc_ = 1
    end
  end
  if oc_ != 0
    if cur < t
      t = cur
    end
    if cur >= t + k
      t = cur - k + 1
    end
  end
  t = wmax(wmin(t, c - k), 0)
  wg_set(G_POPT, t)
  wg_set(G_POPH, cur)
  wg_set(G_POPA, (x << 32) | y)
  wg_set(G_POPB, (w << 32) | hh)
  rrect(x - 1, y - 1, w + 2, hh + 3, pk(7, 0xaab0ba, 256))
  rrect(x, y, w, hh, pk(6, 0xffffff, 256))
  now = wv_chosen(n)
  i = 0
  for r 0 c
    q = o.u64[r]
    opt = 0
    if nd(q, N_TAG) == TG_OPTION
      opt = 1
    end
    if r >= t
      if r < t + k
        yy = y + 4 + (r - t) * rh
        ink = 0x101418
        d = 10
        if opt != 0
          if nd(q, N_PAR) != n
            d = 22
          end
          if na_find(q, HA_DISABLED) >= 0
            ink = 0x9aa0a6
          end
          if r == cur
            rrect(x + 3, yy, w - 6, rh, pk(4, 0x0b57d0, 256))
            ink = 0xffffff
          else
            if i == now
              rrect(x + 3, yy, w - 6, rh, pk(4, 0xe8eaed, 256))
            end
          end
        else
          ink = 0x5f6368
        end
        wv_words(q)
        lb_set(L_CUT, 0)
        wd_label(f, x + d, yy + 3, w - d - 8, ink, 1)
      end
    end
    i += opt
  end
  if k < c
    q = wmax((hh - 8) * k / c, 12)
    rrect(x + w - 5, y + 4 + (hh - 8 - q) * t / (c - k), 3, q, pk(1, 0xb0b5bd, 256))
  end
endfn

; the row of the open list at (x, y) of the window: its number among the options, -1 beside the list, -2 for a row that cannot be chosen
fn wv_pop_at x:i64 y:i64 -> i64
  a = wg(G_POPA)
  b = wg(G_POPB)
  x -= a >> 32
  y -= (a & 0xffffffff) + 4
  h = (b & 0xffffffff) - 8
  oc_ = 0
  if x < 0
    oc_ = 1
  end
  if oc_ == 0
    if x >= b >> 32
      oc_ = 1
    end
  end
  if oc_ == 0
    if y < 0 - 4
      oc_ = 1
    end
  end
  if oc_ == 0
    if y >= h + 4
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0 - 1
  end
  n = wg(G_FOCUSN)
  r = wg(G_POPT) + wmax(wmin(y, h - 1), 0) / (wf_lh(st(n, S_FONT)) + 6)
  o = static WPO
  k = 0
  for i 0 r
    if nd(o.u64[i], N_TAG) == TG_OPTION
      k += 1
    end
  end
  q = o.u64[r]
  oc_ = 0
  if nd(q, N_TAG) != TG_OPTION
    oc_ = 1
  end
  if oc_ == 0
    if na_find(q, HA_DISABLED) >= 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret 0 - 2
  end
  ret k
endfn

; a key while the list is open: the number of the row chosen, -1 for none yet, -2 when the list was closed
fn wv_pop_key c:i64 -> i64
  n = wg(G_FOCUSN)
  i = wg(G_POPI)
  oc_ = 0
  if c == 27
    oc_ = 1
  end
  if oc_ == 0
    if c == 9
      oc_ = 1
    end
  end
  if oc_ != 0
    wg_set(G_POP, 0)
    ret 0 - 2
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
  if oc_ == 0
    if c == 32
      oc_ = 1
    end
  end
  if oc_ != 0
    ret i
  end
  if c == 202
    i = wv_step(n, i, 0 - 1)
  end
  if c == 203
    i = wv_step(n, i, 1)
  end
  if c == 208
    i = wv_step(n, 0 - 1, 1)
  end
  oc_ = 0
  if c == 210
    oc_ = 1
  end
  if oc_ == 0
    if c == 211
      oc_ = 1
    end
  end
  if oc_ == 0
    if c == 214
      oc_ = 1
    end
  end
  if oc_ != 0
    d = 1
    if c == 210
      d = 0 - 1
    end
    k = 10
    if c == 214
      k = WPO_N
    end
    for q 0 k
      j = wv_step(n, i, d)
      if j == i
        break
      end
      i = j
    end
  end
  if c > 32
    if c < 127
      i = wv_letter(n, i, c)
    end
  end
  wg_set(G_POPI, i)
  ret 0 - 1
endfn

; the field a press on element a goes to: itself or, inside a <label>, the one the label is for. 0 none
fn wv_aim a:i64 -> i64
  while a > 1
    t = nd(a, N_TAG)
    oc_ = 0
    if t == TG_INPUT
      oc_ = 1
    end
    if oc_ == 0
      if t == TG_BUTTON
        oc_ = 1
      end
    end
    if oc_ == 0
      if t == TG_TEXTAREA
        oc_ = 1
      end
    end
    if oc_ == 0
      if t == TG_SELECT
        oc_ = 1
      end
    end
    if oc_ != 0
      ret a
    end
    if t == TG_A
      if na_find(a, HA_HREF) >= 0
        ret 0
      end
    end
    if t == TG_LABEL
      nn = wg(G_NN)
      k = na_find(a, HA_FOR)
      h = 0
      if k >= 0
        h = wh_tx(na_off(k), na_len(k), 0)
      end
      q = 2
      if k < 0
        q = a + 1
      end
      while q < nn
        if nd(q, N_KIND) == NK_EL
          if k >= 0
            if nd(q, N_ID) == h
              ret q
            end
          else
            p = nd(q, N_PAR)
            while p > a
              p = nd(p, N_PAR)
            end
            if p != a
              ret 0
            end
            if wv_stop(q) != 0
              ret q
            end
          end
        end
        q += 1
      end
      ret 0
    end
    a = nd(a, N_PAR)
  end
  ret 0
endfn
