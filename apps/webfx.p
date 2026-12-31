; apps/webfx.p: what page styles do beyond boxes and letters: things put in front of and behind an element's content (::before, ::after),
; rules for the element under the pointer or with the keys (:hover, :focus), shadows, edges with a colour for each side, dots at the end
; of a line that is cut off, pictures that fill their box without being squeezed (object-fit), and bars that stay in sight (sticky)
; WG words: how many nodes the page has by itself (those made here come after them); a wp_parse of another page sets it to 0
const G_NN0 81
; the element under the pointer, and which field had the keys when the styles were last worked out
const G_HOV 82
const G_FOCS 83
; rows of WHV in use: the parts of selectors that ask for the pointer or the keys
const G_HVN 84
; entries of WLQ
const G_PQN 85
; 1 when a rule asks whether a box is ticked
const G_CHN 86
; 1 for a page that says what it is (<!doctype>): lines are as high as the standard says
const G_STD 87
; the element that plays (apps/webav.p), how large its picture is (w << 32 | h), and 1 when a page was looked through for one that starts by itself
const G_MNODE 91
const G_MWH 92
const G_MLOOK 93
; flags of a part of a selector (SP_PS)
const PS_AFTER 32
const PS_BEFORE 1024
const PS_HOVER 2048
const PS_FOCUS 4096
const PS_WITHIN 8192
const WHV_N 1024
static WHV 8192
; for each rule that says what comes before or after an element: the element | after << 32, the rule. In the order of the elements
const WLQ_N 8192
static WLQ 131072
; S_SHAD: 0 none, else 1 << 62 | how far right + 128 << 54 | down + 128 << 46 | blurred over << 39 | larger by + 64 << 32 | clear << 24 | colour
; S_BC0 to 3: the colour of each side, -1 as all of them (S_BCOL). S_OFIT: 1 cover, 2 contain
const S_SHAD 72
const S_BC0 73
const S_OFIT 77
const SM_DOTS 512
; counters: what an element sets back and counts on, rows of WBX + 1
const S_CRES 78
const S_CINC 79
; 1 when a rule counts
const G_CTU 88
; the counters in use: name, the element in which they count, how far they are
const G_CTN 89
const WCTR_N 128
static WCTR 3072

; ---------------------------------------------------------------- reading
; a colour of an edge: one that cannot be seen is one too; -2 when it is no colour
fn cd_edge a:i64 z:i64 -> i64
  c = cv_color(a, z)
  if c == 0 - 1
    ret 0xff000000
  end
  ret c
endfn

; a declaration of the kinds above, h its name, its value in [a, z): 1 when it was one
fn cd_fx h:i64 a:i64 z:i64 -> i64
  if h < CP_COUNTER_INCREMENT
    if h < CP_BORDER_BOTTOM_COLOR
      if h < CP_COUNTER_RESET
        if h == CP_BORDER_TOP_COLOR
          cd_side(0, a, z)
          ret 1
        end
      else
        if h == CP_COUNTER_RESET
          cd_count(P_CRES, a, z)
          ret 1
        else
          if h == CP_OBJECT_FIT
            k = wh_css(a, z - a, 1)
            v = 0
            oc_ = 0
            if k == KW_COVER
              oc_ = 1
            end
            if oc_ == 0
              if k == KW_NONE
                oc_ = 1
              end
            end
            if oc_ != 0
              v = 1
            end
            oc_ = 0
            if k == KW_CONTAIN
              oc_ = 1
            end
            if oc_ == 0
              if k == KW_SCALE_DOWN
                oc_ = 1
              end
            end
            if oc_ != 0
              v = 2
            end
            cd_put(P_OFIT, v)
            ret 1
          end
        end
      end
    else
      if h < CP_BORDER_LEFT_COLOR
        if h == CP_BORDER_BOTTOM_COLOR
          cd_side(2, a, z)
          ret 1
        end
      else
        if h == CP_BORDER_LEFT_COLOR
          cd_side(3, a, z)
          ret 1
        else
          if h == CP_BOX_SHADOW
            cd_shadow(a, z)
            ret 1
          end
        end
      end
    end
  else
    if h < CP__WEBKIT_BOX_SHADOW
      if h < CP_BORDER_COLOR
        if h == CP_COUNTER_INCREMENT
          cd_count(P_CINC, a, z)
          ret 1
        end
      else
        if h == CP_BORDER_COLOR
          ; one to four colours: top, right, bottom, left
          e = cv_tok(a, z)
          c0 = cd_edge(a, e)
          if c0 < 0
            ret 1
          end
          cd_put(P_BCOL, c0)
          i = cv_sep(e, z)
          if i >= z
            ret 1
          end
          e = cv_tok(i, z)
          c1 = cd_edge(i, e)
          c2 = c0
          c3 = c1
          i = cv_sep(e, z)
          if i < z
            e = cv_tok(i, z)
            c2 = cd_edge(i, e)
            i = cv_sep(e, z)
            if i < z
              c3 = cd_edge(i, cv_tok(i, z))
            end
          end
          cd_put(P_BC0, c0)
          if c1 >= 0
            cd_put(P_BC0 + 1, c1)
          end
          if c2 >= 0
            cd_put(P_BC0 + 2, c2)
          end
          if c3 >= 0
            cd_put(P_BC0 + 3, c3)
          end
          ret 1
        else
          if h == CP_CONTENT
            k = wh_css(a, z - a, 1)
            oc_ = 0
            if k == KW_NONE
              oc_ = 1
            end
            if oc_ == 0
              if k == KW_NORMAL
                oc_ = 1
              end
            end
            if oc_ != 0
              cd_put(P_CONT, 0)
            else
              cd_put(P_CONT, bx_text(a, z))
            end
            ret 1
          end
        end
      end
    else
      if h < CP_BORDER_RIGHT_COLOR
        if h == CP__WEBKIT_BOX_SHADOW
          cd_shadow(a, z)
          ret 1
        else
          if h == CP_TEXT_OVERFLOW
            v = 0
            if wh_css(a, z - a, 1) == KW_ELLIPSIS
              v = 1
            end
            cd_put(P_DOTS, v)
            ret 1
          end
        end
      else
        if h == CP_BORDER_RIGHT_COLOR
          cd_side(1, a, z)
          ret 1
        else
          if h == CP_COUNTER_SET
            cd_count(P_CRES, a, z)
            ret 1
          end
        end
      end
    end
  end
  ret 0
endfn

fn cd_side k:i64 a:i64 z:i64
  c = cd_edge(a, z)
  if c >= 0
    cd_put(P_BC0 + k, c)
  end
endfn

; a shadow: right, down, blurred over, larger by, and a colour in any place. The first of several; not one that falls inwards
fn cd_shadow a:i64 z:i64
  i = a
  n = 0
  col = 0
  w = 0
  loop
    while i < z
      if w_space(cb(i)) == 0
        break
      end
      i += 1
    end
    if i >= z
      break
    end
    if cb(i) == 44
      break
    end
    e = cv_tok(i, z)
    h = wh_css(i, e - i, 1)
    if h == KW_NONE
      cd_put(P_SHAD, 0)
      ret
    end
    if h == KW_INSET
      cd_put(P_SHAD, 0)
      ret
    end
    v = cv_len(i, e)
    if v != W_NONE
      v = ws_len(v, 16, 0)
      if n == 0
        w = w | ((clamp(v, 0 - 127, 127) + 128) << 54)
      end
      if n == 1
        w = w | ((clamp(v, 0 - 127, 127) + 128) << 46)
      end
      if n == 2
        w = w | (clamp(v, 0, 127) << 39)
      end
      if n == 3
        w = w | ((clamp(v, 0 - 63, 63) + 64) << 32)
      end
      n += 1
    else
      c = cv_color(i, e)
      if c >= 0
        col = c
      end
      if c == 0 - 1
        col = 0xff000000
      end
    end
    i = e
  end
  if n < 2
    ret
  end
  if n < 4
    w = w | (64 << 32)
  end
  cd_put(P_SHAD, w | (1 << 62) | (col & 0xffffffff))
endfn

; the state named hh in a selector, part p: its flag, 0 when it is not one of these
fn css_live hh:i64 p:i64 -> i64
  f = 0
  if hh == KW_BEFORE
    ret PS_BEFORE
  end
  if hh == KW_CHECKED
    wg_set(G_CHN, 1)
  end
  if hh == KW_HOVER
    f = PS_HOVER
  end
  oc_ = 0
  if hh == KW_FOCUS
    oc_ = 1
  end
  if oc_ == 0
    if hh == KW_FOCUS_VISIBLE
      oc_ = 1
    end
  end
  if oc_ != 0
    f = PS_FOCUS
  end
  if hh == KW_FOCUS_WITHIN
    f = PS_WITHIN
  end
  if f == 0
    ret 0
  end
  k = wg(G_HVN)
  if k < WHV_N
    t = static WHV
    t.u64[k] = p
    wg_set(G_HVN, k + 1)
  end
  ret f
endfn

; 1 when a is b or stands in it
fn nd_in a:i64 b:i64 -> i64
  while a > b
    a = nd(a, N_PAR)
  end
  if a == b
    if b > 0
      ret 1
    end
  end
  ret 0
endfn

; 1 when tick box or row n is ticked
fn ws_ticked n:i64 -> i64
  if nd(n, N_TAG) == TG_OPTION
    ret wv_on(n, HA_SELECTED)
  end
  ret wv_ticked(n)
endfn

; element n against the flags ps of a part: 1 when they hold
fn ws_live n:i64 ps:i64 -> i64
  if ps & PS_HOVER != 0
    if nd_in(wg(G_HOV), n) == 0
      ret 0
    end
  end
  if ps & PS_FOCUS != 0
    if wg(G_FOCUSN) != n
      ret 0
    end
  end
  if ps & PS_WITHIN != 0
    if nd_in(wg(G_FOCUSN), n) == 0
      ret 0
    end
  end
  ret 1
endfn

; the pointer or the keys go from element a to b (WG word g says so from now on): 1 when a rule cares for one of those they leave or
; come to, and the page has to be laid out again
fn ws_moved g:i64 a:i64 b:i64 -> i64
  r = 0
  if wg(G_HVN) != 0
    if a != b
      r = ws_left(g, a, b) | ws_left(g, b, a)
    end
  end
  wg_set(g, b)
  ret r
endfn

; 1 when a rule cares for an element around a that is not around b, while a has them
fn ws_left g:i64 a:i64 b:i64 -> i64
  wg_set(g, a)
  k = wg(G_HVN)
  t = static WHV
  x = a
  while x > 1
    if nd_in(b, x) != 0
      ret 0
    end
    if nd(x, N_KIND) == NK_EL
      for i 0 k
        if ws_simple(t.u64[i], x) != 0
          ret 1
        end
      end
    end
    x = nd(x, N_PAR)
  end
  ret 0
endfn

; ---------------------------------------------------------------- counters
fn cd_count p:i64 a:i64 z:i64
  if wh_css(a, z - a, 1) == KW_NONE
    cd_put(p, 0)
    ret
  end
  wg_set(G_CTU, 1)
  cd_put(p, bx_text(a, z))
endfn
; a name in [i, z) of WBT: where it ends << 32 | nothing; its hash goes to G_CTH
const G_CTH 90

fn ct_name i:i64 z:i64 -> i64
  y = static WBT
  h = 0xcbf29ce484222325
  while i < z
    c = y[i]
    oc_ = 0
    if w_space(c) != 0
      oc_ = 1
    end
    if oc_ == 0
      if c == 44
        oc_ = 1
      end
    end
    if oc_ == 0
      if c == 41
        oc_ = 1
      end
    end
    if oc_ != 0
      break
    end
    h = (h ^ c) * 0x100000001b3
    i += 1
  end
  wg_set(G_CTH, h)
  ret i
endfn

; those whose element is left are gone
fn ct_trim n:i64
  t = static WCTR
  k = wg(G_CTN)
  while k > 0
    if nd_in(n, t.u64[k * 3 - 2]) != 0
      break
    end
    k -= 1
  end
  wg_set(G_CTN, k)
endfn

; element n sets back (inc 0) or counts on (inc 1) what row v - 1 of WBX names
fn ct_do n:i64 v:i64 inc:i64
  if v <= 0
    ret
  end
  t = static WCTR
  b = static WBX
  y = static WBT
  i = b.u64[v * 4 - 3]
  z = i + b.u64[v * 4 - 2]
  par = nd(n, N_PAR)
  while i < z
    if w_space(y[i]) != 0
      i += 1
      cont
    end
    e = ct_name(i, z)
    if e == i
      ret
    end
    i = e
    h = wg(G_CTH)
    while i < z
      if w_space(y[i]) == 0
        break
      end
      i += 1
    end
    x = inc
    if i < z
      neg = 0
      if y[i] == 45
        if i + 1 < z
          if y[i + 1] >= 48
            if y[i + 1] <= 57
              neg = 1
              i += 1
            end
          end
        end
      end
      if y[i] >= 48
        if y[i] <= 57
          x = 0
          while i < z
            oc_ = 0
            if y[i] < 48
              oc_ = 1
            end
            if oc_ == 0
              if y[i] > 57
                oc_ = 1
              end
            end
            if oc_ != 0
              break
            end
            x = x * 10 + y[i] - 48
            i += 1
          end
          if neg != 0
            x = 0 - x
          end
        end
      end
    end
    k = wg(G_CTN)
    j = k - 1
    while j >= 0
      if t.u64[j * 3] == h
        oc_ = 0
        if inc != 0
          oc_ = 1
        end
        if oc_ == 0
          if t.u64[j * 3 + 1] == par
            oc_ = 1
          end
        end
        if oc_ != 0
          break
        end
      end
      j -= 1
    end
    if j < 0
      if k >= WCTR_N
        ret
      end
      t.u64[k * 3] = h
      t.u64[k * 3 + 1] = par
      t.u64[k * 3 + 2] = 0
      wg_set(G_CTN, k + 1)
      j = k
    end
    if inc != 0
      t.u64[j * 3 + 2] = t.u64[j * 3 + 2] + x
    else
      t.u64[j * 3 + 2] = x
    end
  end
endfn

fn ct_put v:i64
  if v < 0
    wt_put(45)
    v = 0 - v
  end
  if v >= 10
    ct_put(v / 10)
  end
  wt_put(48 + v % 10)
endfn

; counter(name) and counters(name, "between") at i, behind the bracket, up to z
fn ct_say i:i64 z:i64 all:i64
  t = static WCTR
  y = static WBT
  while i < z
    if w_space(y[i]) == 0
      break
    end
    i += 1
  end
  i = ct_name(i, z)
  h = wg(G_CTH)
  a = 0
  m = 0
  while i < z
    c = y[i]
    i += 1
    oc_ = 0
    if c == 34
      oc_ = 1
    end
    if oc_ == 0
      if c == 39
        oc_ = 1
      end
    end
    if oc_ != 0
      a = i
      while i < z
        if y[i] == c
          break
        end
        i += 1
      end
      m = i - a
      break
    end
  end
  k = wg(G_CTN)
  j = 0
  if all == 0
    j = k - 1
    while j > 0
      if t.u64[j * 3] == h
        break
      end
      j -= 1
    end
    if j < 0
      j = 0
    end
  end
  got = 0
  while j < k
    if t.u64[j * 3] == h
      if got != 0
        for q 0 m
          wt_put(y[a + q])
        end
      end
      ct_put(t.u64[j * 3 + 2])
      got = 1
    end
    j += 1
  end
  if got == 0
    wt_put(48)
  end
endfn

; ---------------------------------------------------------------- before and after
; rule r says what comes before (or after) element n; it is seen to when every element has its style
fn ws_later n:i64 r:i64 ps:i64
  k = wg(G_PQN)
  if k >= WLQ_N
    ret
  end
  t = static WLQ
  if ps & PS_AFTER != 0
    n = n | (1 << 32)
  end
  t.u64[k * 2] = n
  t.u64[k * 2 + 1] = r
  wg_set(G_PQN, k + 1)
endfn

; the nodes made for the last layout go
fn ws_clean
  k = wg(G_NN0)
  nn = wg(G_NN)
  if k == 0
    wg_set(G_NN0, nn)
    k = nn
  end
  n = k
  while n < nn
    p = nd(n, N_PAR)
    if p < k
      a = nd(n, N_PREV)
      b = nd(n, N_NEXT)
      if a != 0
        nd_set(a, N_NEXT, b)
      else
        nd_set(p, N_FIRST, b)
      end
      if b != 0
        nd_set(b, N_PREV, a)
      else
        nd_set(p, N_LAST, a)
      end
    end
    n += 1
  end
  wg_set(G_NN, k)
  wg_set(G_PQN, 0)
endfn

; what the rules in WLQ make
fn ws_made
  t = static WLQ
  k = wg(G_PQN)
  i = 0
  wg_set(G_CTN, 0)
  if wg(G_CTU) != 0
    ; every element in its turn: any may count
    nn = wg(G_NN0)
    n = 2
    while n < nn
      if nd(n, N_KIND) == NK_EL
        if st(n, S_DISP) != D_NONE
          ct_trim(n)
          ct_do(n, st(n, S_CRES), 0)
          ct_do(n, st(n, S_CINC), 1)
        end
        if i < k
          if t.u64[i * 2] & 0xffffffff == n
            i = ws_both(i, k)
          end
        end
      end
      n += 1
    end
    ret
  end
  while i < k
    i = ws_both(i, k)
  end
endfn

; what comes before and after the element of row i. The row of the next element
fn ws_both i:i64 k:i64 -> i64
  t = static WLQ
  n = t.u64[i * 2] & 0xffffffff
  e = i
  while e < k
    if t.u64[e * 2] & 0xffffffff != n
      break
    end
    e += 1
  end
  if st(n, S_DISP) != D_NONE
    if li_replaced(nd(n, N_TAG)) == 0
      if nd(n, N_TAG) != TG_BR
        ws_make(n, 0, i, e)
        ws_make(n, 1, i, e)
      end
    end
  end
  ret e
endfn

fn ws_make n:i64 after:i64 i:i64 e:i64
  k = 0
  t = static WLQ
  w = static WRL
  pv = static WPV
  ps = static WPS
  for k 0 P_COUNT
    pv.u64[k] = 0
    ps.u64[k] = 0 - 1
  end
  got = 0
  while i < e
    if t.u64[i * 2] >> 32 == after
      r = t.u64[i * 2 + 1]
      ws_apply(w.u64[r * 6 + 3], w.u64[r * 6 + 4], w.u64[r * 6 + 2])
      got = 1
    end
    i += 1
  end
  oc_ = 0
  if got == 0
    oc_ = 1
  end
  if oc_ == 0
    if ps.u64[P_CONT] < 0
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  c = pv.u64[P_CONT]
  oc_ = 0
  if c <= 0
    oc_ = 1
  end
  if oc_ == 0
    if wg(G_NN) + 2 >= WMAXN
      oc_ = 1
    end
  end
  if oc_ != 0
    ret
  end
  q = wg(G_NN)
  wg_set(G_NN, q + 1)
  for k 0 16
    nd_set(q, k, 0)
  end
  nd_set(q, N_KIND, NK_EL)
  nd_set(q, N_TAG, TG_SPAN)
  nd_set(q, N_PAR, n)
  if after != 0
    a = nd(n, N_LAST)
    nd_set(q, N_PREV, a)
    if a != 0
      nd_set(a, N_NEXT, q)
    else
      nd_set(n, N_FIRST, q)
    end
    nd_set(n, N_LAST, q)
  else
    a = nd(n, N_FIRST)
    nd_set(q, N_NEXT, a)
    if a != 0
      nd_set(a, N_PREV, q)
    else
      nd_set(n, N_LAST, q)
    end
    nd_set(n, N_FIRST, q)
  end
  off = wg(G_TXN)
  if ps.u64[P_CRES] >= 0
    ct_do(q, pv.u64[P_CRES], 0)
  end
  if ps.u64[P_CINC] >= 0
    ct_do(q, pv.u64[P_CINC], 1)
  end
  ws_words(n, c - 1)
  m = wg(G_TXN) - off
  if m > 0
    x = q + 1
    wg_set(G_NN, x + 1)
    for k 0 16
      nd_set(x, k, 0)
    end
    nd_set(x, N_KIND, NK_TEXT)
    nd_set(x, N_PAR, q)
    nd_set(x, N_A, off)
    nd_set(x, N_B, m)
    nd_set(q, N_FIRST, x)
    nd_set(q, N_LAST, x)
  end
  wm_set(5, 0)
  ws_compute(q)
endfn

; row r of WBX, the value of `content`, as text at the end of WTX: words in quotes, attr(name)
fn ws_words n:i64 r:i64
  t = static WBX
  y = static WBT
  x = static WTX
  i = t.u64[r * 4 + 1]
  z = i + t.u64[r * 4 + 2]
  while i < z
    c = y[i]
    i += 1
    oc_ = 0
    if c == 34
      oc_ = 1
    end
    if oc_ == 0
      if c == 39
        oc_ = 1
      end
    end
    if oc_ != 0
      end_ = c
      while i < z
        c = y[i]
        i += 1
        if c == end_
          break
        end
        if c == 92
          if i < z
            v = 0
            k = 0
            loop
              if i >= z
                break
              end
              if k >= 6
                break
              end
              h = w_hexv(y[i])
              if h < 0
                break
              end
              v = (v << 4) | h
              i += 1
              k += 1
            end
            if k != 0
              if i < z
                if w_space(y[i]) != 0
                  i += 1
                end
              end
              if v == 10
                v = 32
              end
              ws_sign(v)
            else
              ws_sign(y[i])
              i += 1
            end
            cont
          end
        end
        if c < 128
          ws_sign(c)
          cont
        end
        k = 1
        v = c & 31
        if c >= 0xe0
          k = 2
          v = c & 15
        end
        if c >= 0xf0
          k = 3
          v = c & 7
        end
        loop
          if k <= 0
            break
          end
          if i >= z
            break
          end
          v = (v << 6) | (y[i] & 63)
          i += 1
          k -= 1
        end
        ws_sign(v)
      end
      cont
    end
    if w_lower(c) == 97
      if i + 5 < z
        if w_lower(y[i]) == 116
          if w_lower(y[i + 1]) == 116
            if w_lower(y[i + 2]) == 114
              if y[i + 3] == 40
                i += 4
                h = 0xcbf29ce484222325
                while i < z
                  c = w_lower(y[i])
                  i += 1
                  oc_ = 0
                  if c == 41
                    oc_ = 1
                  end
                  if oc_ == 0
                    if c == 44
                      oc_ = 1
                    end
                  end
                  if oc_ != 0
                    break
                  end
                  if w_space(c) == 0
                    h = (h ^ c) * 0x100000001b3
                  end
                end
                k = na_find(n, h)
                if k >= 0
                  a = na_off(k)
                  m = na_len(k)
                  for q 0 m
                    wt_put(x[a + q])
                  end
                end
                cont
              end
            end
          end
        end
      end
    end
    ; a picture, a number that counts: nothing is shown for it; its brackets are gone over
    if c == 40
      if i > 7
        if w_lower(y[i - 2]) == 114
          if w_lower(y[i - 8]) == 99
            ct_say(i, z, 0)
          end
        end
        if w_lower(y[i - 2]) == 115
          if w_lower(y[i - 3]) == 114
            ct_say(i, z, 1)
          end
        end
      end
      while i < z
        if y[i] == 41
          break
        end
        i += 1
      end
    end
  end
endfn

; one sign; those of the fonts sites bring with them for their little pictures are left out
fn ws_sign v:i64
  if v >= 0xe000
    if v <= 0xf8ff
      ret
    end
  end
  if v >= 0xf0000
    ret
  end
  wc_emit(v)
endfn

; ---------------------------------------------------------------- what an element gets
fn ws_fx n:i64
  pv = static WPV
  ps = static WPS
  if ps.u64[P_SHAD] >= 0
    st_set(n, S_SHAD, pv.u64[P_SHAD])
  end
  if ps.u64[P_CRES] >= 0
    st_set(n, S_CRES, pv.u64[P_CRES])
  end
  if ps.u64[P_CINC] >= 0
    st_set(n, S_CINC, pv.u64[P_CINC])
  end
  if ps.u64[P_OFIT] >= 0
    st_set(n, S_OFIT, pv.u64[P_OFIT])
  end
  if ps.u64[P_DOTS] >= 0
    if pv.u64[P_DOTS] != 0
      st_set(n, S_MISC, st(n, S_MISC) | SM_DOTS)
    end
  end
  for k 0 4
    v = 0 - 1
    if ps.u64[P_BC0 + k] >= 0
      if ps.u64[P_BC0 + k] >= ps.u64[P_BCOL]
        v = pv.u64[P_BC0 + k]
      end
    end
    st_set(n, S_BC0 + k, v)
  end
endfn

; the colour of side k of box n: of what lies behind it when it is clear, -1 when nothing of it is to be seen
fn wd_side n:i64 k:i64 -> i64
  c = st(n, S_BC0 + k)
  if c < 0
    c = st(n, S_BCOL)
  end
  if c < 0
    c = st(n, S_COLOR)
  end
  a = c >> 24
  if a >= 250
    ret 0 - 1
  end
  c = c & 0xffffff
  a = (255 - a) * (1000 - st(n, S_CLEARLY)) / 1000
  if a < 255
    c = pw_mixc(c, pw_behind(n, 1), a)
  end
  ret c
endfn

; 1 when all four sides are drawn in one colour
fn wd_alike n:i64 -> i64
  c = st(n, S_BC0)
  for k 1 4
    if st(n, S_BC0 + k) != c
      ret 0
    end
  end
  ret 1
endfn

; the edge of box n, side by side
fn wd_sides n:i64 x:i64 y:i64 w:i64 h:i64
  t = wmin(st(n, S_BT), h)
  b = wmin(st(n, S_BB), h - t)
  l = wmin(st(n, S_BL), w)
  r = wmin(st(n, S_BR), w - l)
  if w == l + r
    if h == t + b
      if l + r > 0
        if wd_alike(n) == 0
          wd_arrow(n, x, y, (w << 32) | h)
          ret
        end
      end
    end
  end
  if t > 0
    c = wd_side(n, 0)
    if c >= 0
      crect(x, y, w, t, pk(0, c, 256))
    end
  end
  if b > 0
    c = wd_side(n, 2)
    if c >= 0
      crect(x, y + h - b, w, b, pk(0, c, 256))
    end
  end
  if l > 0
    c = wd_side(n, 3)
    if c >= 0
      crect(x, y + t, l, h - t - b, pk(0, c, 256))
    end
  end
  if r > 0
    c = wd_side(n, 1)
    if c >= 0
      crect(x + w - r, y + t, r, h - t - b, pk(0, c, 256))
    end
  end
endfn

; a box that is nothing but edges: the sides meet along a slope, which is how pages draw small arrows
fn wd_arrow n:i64 x:i64 y:i64 wh:i64
  w = wh >> 32
  h = wh & 0xffffffff
  t = st(n, S_BT)
  b = st(n, S_BB)
  l = st(n, S_BL)
  r = st(n, S_BR)
  if h > 200
    ret
  end
  c0 = wd_side(n, 0)
  c1 = wd_side(n, 1)
  c2 = wd_side(n, 2)
  c3 = wd_side(n, 3)
  for i 0 h
    ; where the side on the left ends in this line, and where the one on the right begins
    u = i * 2 + 1
    v = t * 2
    c = c0
    if i >= t
      u = (h - i) * 2 - 1
      v = b * 2
      c = c2
    end
    a = l * u / v
    e = w - r * u / v
    if c >= 0
      if e > a
        crect(x + a, y + i, e - a, 1, pk(0, c, 256))
      end
    end
    if c3 >= 0
      if a > 0
        crect(x, y + i, a, 1, pk(0, c3, 256))
      end
    end
    if c1 >= 0
      if w > e
        crect(x + e, y + i, w - e, 1, pk(0, c1, 256))
      end
    end
  end
endfn

; the shadow of box n, under it: a few boxes over each other, each a little smaller
fn wd_shadow n:i64 x:i64 y:i64 w:i64 h:i64
  s = st(n, S_SHAD)
  if s == 0
    ret
  end
  a = (255 - ((s >> 24) & 255)) * (1000 - st(n, S_CLEARLY)) / 1000
  if a < 2
    ret
  end
  col = s & 0xffffff
  b = (s >> 39) & 127
  g = ((s >> 32) & 127) - 64
  x += ((s >> 54) & 255) - 128 - g
  y += ((s >> 46) & 255) - 128 - g
  w += g * 2
  h += g * 2
  r = wd_rad(n, w, h)
  if r > 0
    r = wmax(r + g, 0)
  end
  k = clamp(b / 2, 1, 8)
  half = b / 2
  p = wmax(a * 256 / 255 / k, 1)
  if a < k
    k = a
  end
  for i 0 k
    o = half - i * b / k
    if k == 1
      o = 0
    end
    if w + o * 2 > 0
      if h + o * 2 > 0
        crect(x - o, y - o, w + o * 2, h + o * 2, pk(wmax(r + o, 0), col, p))
      end
    end
  end
endfn

; 1 when the words of element sn end in dots where their box cuts them off
fn wd_dots sn:i64 -> i64
  while sn > 1
    if nd(sn, N_FL) & NF_BOX != 0
      if st(sn, S_MISC) & SM_DOTS != 0
        ret 1
      end
      ret 0
    end
    sn = nd(sn, N_PAR)
  end
  ret 0
endfn

; ---------------------------------------------------------------- pictures in their box
; how large a picture of sw x sh is made for a box of w x h: w << 32 | h, larger than the box where it is cut off
fn pw_fit n:i64 sw:i64 sh:i64 w:i64 h:i64 -> i64
  k = st(n, S_OFIT)
  oc_ = 0
  if k == 0
    oc_ = 1
  end
  if oc_ == 0
    if sw < 1
      oc_ = 1
    end
  end
  if oc_ == 0
    if sh < 1
      oc_ = 1
    end
  end
  if oc_ != 0
    ret (w << 32) | h
  end
  wide = 0
  if w * sh > h * sw
    wide = 1
  end
  if k == 1
    wide = 1 - wide
  end
  ; wide 1: as high as the box
  if wide != 0
    ret (wmax(h * sw / sh, 1) << 32) | h
  end
  ret (w << 32) | wmax(w * sh / sw, 1)
endfn

; ---------------------------------------------------------------- boxes that stay in sight
; every such box becomes a layer of its own: painted after the page, moved by wd_dy
fn ly_sticky
  nn = wg(G_NN)
  e1_ = nn
  n = 2 - 1
  loop
    n += 1
    if n >= e1_
      break
    end
    if st(n, S_POS) != 4
      cont
    end
    oc_ = 0
    if st(n, S_TOP) == WL_AUTO
      oc_ = 1
    end
    if oc_ == 0
      if nd(n, N_FL) & NF_BOX == 0
        oc_ = 1
      end
    end
    if oc_ != 0
      cont
    end
    ; one that something around it scrolls or hides stays with that
    p = nd(n, N_PAR)
    ok = 1
    while p > 1
      if st(p, S_OVER) != 0
        if nd(p, N_TAG) != TG_BODY
          if nd(p, N_TAG) != TG_HTML
            ok = 0
            break
          end
        end
      end
      p = nd(p, N_PAR)
    end
    if ok == 0
      cont
    end
    k = wg(G_FRN)
    a = 0
    while a < k
      if nd_in(fr(a, FR_NODE), n) != 0
        break
      end
      a += 1
    end
    e = a
    while e < k
      if fr(e, FR_NODE) != 0
        if nd_in(fr(e, FR_NODE), n) == 0
          break
        end
      end
      e += 1
    end
    q = nd(n, N_PAR)
    ly_add(n, a | (e << 32), q)
  end
endfn

; how far layer q goes down with the reader, whose window shows vh lines from sy on
fn wd_dy q:i64 sy:i64 -> i64
  if q == 0
    ret 0
  end
  n = ly(q, 0)
  d = 0
  while n > 1
    if st(n, S_POS) == 4
      if nd(n, N_FL) >> 8 != 0
        if st(n, S_TOP) != WL_AUTO
          if ly(nd(n, N_FL) >> 8, 0) == n
            p = nd(n, N_PAR)
            low = nd(p, N_Y) + nd(p, N_H) - st(p, S_BB) - nd(n, N_Y) - nd(n, N_H)
            d += clamp(sy + wl_res(st(n, S_TOP), lb(L_CBH)) - nd(n, N_Y), 0, wmax(low, 0))
          end
        end
      end
    end
    n = nd(n, N_PAR)
  end
  ret d
endfn

; how much further down than its place on the page element n is seen, where the reader was when it was last painted
fn wd_down n:i64 -> i64
  sy = lb(L_SY)
  while n > 1
    q = nd(n, N_FL) >> 8
    if q != 0
      if ly(q, 3) >> 32 != 0
        ret sy
      end
      ret wd_dy(q, sy)
    end
    n = nd(n, N_PAR)
  end
  ret 0
endfn

; ---------------------------------------------------------------- sound and films
; how large <video> or <audio> n is by itself, w << 32 | h: as its picture, or its first picture, or as every browser has it
fn wd_media_size n:i64 -> i64
  if nd(n, N_TAG) == TG_AUDIO
    ret (300 << 32) | 54
  end
  if n == wg(G_MNODE)
    if wg(G_MWH) != 0
      ret wg(G_MWH)
    end
  end
  r = wi_find(n)
  if r >= 0
    oc_ = 0
    if wi_get(r, 1) == 1
      oc_ = 1
    end
    if oc_ == 0
      if wi_get(r, 1) == 2
        oc_ = 1
      end
    end
    if oc_ != 0
      if wi_get(r, 3) * wi_get(r, 4) != 0
        ret (wi_get(r, 3) << 32) | wi_get(r, 4)
      end
    end
  end
  ; the numbers a page gives with it say its shape until its picture is known
  w = na_num(n, HA_WIDTH)
  h = na_num(n, HA_HEIGHT)
  if w > 0
    if h > 0
      ret (w << 32) | h
    end
  end
  ret (300 << 32) | 150
endfn

; the Browser has a player for it (apps/webav.p); here it is a dark box
fn wd_media n:i64 x:i64 y:i64 wh:i64
  rrect(x, y, wh >> 16, wh & 65535, pk(0, 0x101216, 256))
endfn
