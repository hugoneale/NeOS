; apps/webmore.p: the later part of CSS, read for apps/webbox.p: rows and columns that share out their room (flex, grid), boxes
; that are moved or taken out of the page (position, transform: translate), lengths that are worked out (calc, min, max, clamp).
; WPT (tools/genweb.py) says for each of these properties where its value goes and how it is read; the rest is by hand below.
; WCAL: a length that is worked out, 8 words: what kind (WC_), then px, em, rem, percent, vw, vh in thousandths, or two other rows
const WC_SUM 0
const WC_MIN 1
const WC_MAX 2
const WC_ADD 3
const WC_NUM 4
const WCAL_N 8192
static WCAL 524288
; WLC: such a length for one element, where a share is part of it: the row of WCAL and the size of the element's letters
const WLC_N 16384
static WLC 262144
; WGT: the columns and rows of grids, 4 words each: 0 the least (a length as declared), 1 the most, 2 whether it repeats
; (1 as often as there is room, 2 the same and what stays empty goes), 3 unused. A template is offset << 16 | how many
const WGT_N 8192
static WGT 262144
; WGA: the named parts of grids: rows, columns, then a name's number for each place
const WGA_N 16384
static WGA 131072
; WMS: 0 rows of WCAL used, 1 of WLC, 2 of WGT, 3 words of WGA, 4 where cv_calc stands, 5 an ::after that clears was met, 6 the first
; row of WSL that parts in brackets use, 7 and 9 what the selector being read weighs, 8 bytes of WAVS used
static WMS 128
const A_START 1
const A_END 2
const A_CENTER 3
const A_BETWEEN 4
const A_AROUND 5
const A_EVENLY 6
const A_STRETCH 7
const A_BASE 8
const Z_AUTO -1000000

fn wm k:i64 -> i64
  t = static WMS
  ret t.u64[k]
endfn

fn wm_set k:i64 v:i64
  t = static WMS
  t.u64[k] = v
endfn

fn wm_reset
  wm_set(0, 0)
  wm_set(1, 0)
  wm_set(2, 0)
  wm_set(3, 0)
  wm_set(6, WMAXP)
  wm_set(8, 0)
endfn

; ---------------------------------------------------------------- lengths that are worked out
fn wc r:i64 k:i64 -> i64
  t = static WCAL
  ret t.u64[r * 8 + k]
endfn

fn wc_set r:i64 k:i64 v:i64
  t = static WCAL
  t.u64[r * 8 + k] = v
endfn

; a new row of this kind, or -1 when the table is full
fn wc_new kind:i64 a:i64 b:i64 -> i64
  r = wm(0)
  if r >= WCAL_N
    ret -1
  end
  wm_set(0, r + 1)
  wc_set(r, 0, kind)
  wc_set(r, 1, a)
  wc_set(r, 2, b)
  for k 3 8
    wc_set(r, k, 0)
  end
  ret r
endfn

; row a times m thousandths
fn wc_scale a:i64 m:i64 -> i64
  kind = wc(a, 0)
  r = wc_new(kind, 0, 0)
  if r < 0
    ret r
  end
  if kind == WC_NUM
    wc_set(r, 1, wc(a, 1) * m / 1000)
    ret r
  end
  if kind == WC_SUM
    for k 1 7
      wc_set(r, k, wc(a, k) * m / 1000)
    end
    ret r
  end
  if m < 0
    if kind == WC_MIN
      wc_set(r, 0, WC_MAX)
    end
    if kind == WC_MAX
      wc_set(r, 0, WC_MIN)
    end
  end
  b = wc_scale(wc(a, 1), m)
  c = wc_scale(wc(a, 2), m)
  if b < 0
    ret -1
  end
  if c < 0
    ret -1
  end
  wc_set(r, 1, b)
  wc_set(r, 2, c)
  ret r
endfn

; the two rows put together
fn wc_plus a:i64 b:i64 -> i64
  if wc(a, 0) == wc(b, 0)
    kind = wc(a, 0)
    if kind == WC_NUM
      ret wc_new(WC_NUM, wc(a, 1) + wc(b, 1), 0)
    end
    if kind == WC_SUM
      r = wc_new(WC_SUM, 0, 0)
      if r >= 0
        for k 1 7
          wc_set(r, k, wc(a, k) + wc(b, k))
        end
      end
      ret r
    end
  end
  ret wc_new(WC_ADD, a, b)
endfn

; the first sign after the blanks from where the reader stands
fn ca_peek z:i64 -> i64
  i = cs_ws(wm(4), z)
  wm_set(4, i)
  if i >= z
    ret 0
  end
  ret cb(i)
endfn

; a number, a length, something in brackets or one of the functions: its row, -1 when it cannot be read
fn ca_one z:i64 deep:i64 -> i64
  c = ca_peek(z)
  i = wm(4)
  if c == 40
    wm_set(4, i + 1)
    r = ca_sum(z, deep + 1)
    if ca_peek(z) == 41
      wm_set(4, wm(4) + 1)
    end
    ret r
  end
  m = cv_num(i, z)
  j = cv_numend()
  if j == i
    e = cs_ident(i, z)
    if cb(e) != 40
      ret -1
    end
    f = wh_css(i, e - i, 1)
    wm_set(4, e + 1)
    kind = -1
    if f == KW_CALC
      kind = 0
    end
    if f == KW__WEBKIT_CALC
      kind = 0
    end
    if f == KW_MIN
      kind = WC_MIN
    end
    if f == KW_MAX
      kind = WC_MAX
    end
    if f == KW_CLAMP
      kind = 9
    end
    if kind < 0
      ret -1
    end
    r = ca_sum(z, deep + 1)
    first = r
    n = 1
    while r >= 0
      c = ca_peek(z)
      if c != 44
        break
      end
      wm_set(4, wm(4) + 1)
      b = ca_sum(z, deep + 1)
      if b < 0
        ret -1
      end
      if kind == 9
        ; clamp(least, wish, most): the larger of the least and (the smaller of the wish and the most)
        if n == 1
          first = r
          r = b
        else
          b = wc_new(WC_MIN, r, b)
          if b < 0
            ret -1
          end
          r = wc_new(WC_MAX, first, b)
        end
      else
        r = wc_new(kind, r, b)
      end
      n += 1
    end
    if ca_peek(z) == 41
      wm_set(4, wm(4) + 1)
    end
    ret r
  end
  if cv_numpct() != 0
    wm_set(4, j)
    r = wc_new(WC_SUM, 0, 0)
    if r >= 0
      wc_set(r, 4, m)
    end
    ret r
  end
  e = cs_ident(j, z)
  wm_set(4, e)
  if e == j
    ret wc_new(WC_NUM, m, 0)
  end
  v = cv_len(i, e)
  if v == W_NONE
    ret -1
  end
  u = v & 15
  m = sar(v - u, 4)
  k = 1
  if u == LU_EM
    k = 2
  end
  if u == LU_REM
    k = 3
  end
  if u == LU_VW
    k = 5
  end
  if u == LU_VH
    k = 6
  end
  r = wc_new(WC_SUM, 0, 0)
  if r >= 0
    wc_set(r, k, m)
  end
  ret r
endfn

fn ca_mul z:i64 deep:i64 -> i64
  a = ca_one(z, deep)
  while a >= 0
    c = ca_peek(z)
    if c == 42
      wm_set(4, wm(4) + 1)
      b = ca_one(z, deep)
      if b < 0
        ret -1
      end
      if wc(a, 0) == WC_NUM
        a = wc_scale(b, wc(a, 1))
      else
        if wc(b, 0) != WC_NUM
          ret -1
        end
        a = wc_scale(a, wc(b, 1))
      end
      cont
    end
    if c == 47
      wm_set(4, wm(4) + 1)
      b = ca_one(z, deep)
      if b < 0
        ret -1
      end
      if wc(b, 0) != WC_NUM
        ret -1
      end
      d = wc(b, 1)
      if d == 0
        ret -1
      end
      ; in millionths, so that a third stays a third
      a = wc_scale(wc_scale(a, 1000000 / d), 1000)
      cont
    end
    break
  end
  ret a
endfn

fn ca_sum z:i64 deep:i64 -> i64
  if deep > 24
    ret -1
  end
  a = ca_mul(z, deep)
  while a >= 0
    c = ca_peek(z)
    m = 0
    if c == 43
      m = 1000
    end
    if c == 45
      m = -1000
    end
    if m == 0
      break
    end
    wm_set(4, wm(4) + 1)
    b = ca_mul(z, deep)
    if b < 0
      ret -1
    end
    if m < 0
      b = wc_scale(b, m)
      if b < 0
        ret -1
      end
    end
    a = wc_plus(a, b)
  end
  ret a
endfn

; a length written as a function in [a, z)
fn cv_calc a:i64 z:i64 -> i64
  keep = wm(4)
  wm_set(4, a)
  r = ca_one(z, 0)
  wm_set(4, keep)
  if r < 0
    ret W_NONE
  end
  if wc(r, 0) == WC_NUM
    ret wc(r, 1) * 16 + LU_NUM
  end
  ret r * 16 + LU_CALC
endfn

; whether a share is part of row r
fn wc_share r:i64 -> i64
  k = wc(r, 0)
  if k == WC_SUM
    if wc(r, 4) != 0
      ret 1
    end
    ret 0
  end
  if k == WC_NUM
    ret 0
  end
  ret wc_share(wc(r, 1)) | wc_share(wc(r, 2))
endfn

; row r in pixels, for letters fs high, shares taken of base
fn wc_val r:i64 fs:i64 base:i64 -> i64
  k = wc(r, 0)
  if k == WC_NUM
    ret 0
  end
  if k == WC_SUM
    m = ws_zoom(wc(r, 1)) * 100
    m += wc(r, 2) * fs * 100
    m += wc(r, 3) * ws_zoom(16) * 100
    m += wc(r, 4) * base
    m += wc(r, 5) * wg(G_VW)
    m += wc(r, 6) * wg(G_VH)
    if m < 0
      ret 0 - (0 - m) / 100000
    end
    ret m / 100000
  end
  a = wc_val(wc(r, 1), fs, base)
  b = wc_val(wc(r, 2), fs, base)
  if k == WC_MIN
    ret wmin(a, b)
  end
  if k == WC_MAX
    ret wmax(a, b)
  end
  ret a + b
endfn

; row r as a style's length: in pixels, or kept for later when a share is part of it and shares are allowed
fn wc_len r:i64 fs:i64 pct:i64 -> i64
  if pct != 0
    if wc_share(r) != 0
      n = wm(1)
      if n >= WLC_N
        ret 0
      end
      t = static WLC
      t.u64[n * 2] = r
      t.u64[n * 2 + 1] = fs
      wm_set(1, n + 1)
      ret WL_CALC + n
    end
  end
  ret wc_val(r, fs, 0)
endfn

fn wl_calc v:i64 base:i64 -> i64
  t = static WLC
  n = v - WL_CALC
  ret wc_val(t.u64[n * 2], t.u64[n * 2 + 1], base)
endfn

; ---------------------------------------------------------------- declarations
; where something goes: the word's A_ number, -1 when it is none of these words
fn cv_place a:i64 z:i64 -> i64
  hh = wh_css(a, z - a, 1)
  t = static WPL
  for i 0 WPL_N
    if t.u64[i * 2] == hh
      ret t.u64[i * 2 + 1]
    end
  end
  ret -1
endfn

; two places, the second the same as the first when it is not there
fn cd_two p:i64 q:i64 a:i64 z:i64
  i = cv_sep(a, z)
  e = cv_tok(i, z)
  v = cv_place(i, e)
  if v < 0
    ret
  end
  cd_put(p, v)
  i = cv_sep(e, z)
  if i < z
    e = cv_tok(i, z)
    u = cv_place(i, e)
    if u >= 0
      v = u
    end
  end
  cd_put(q, v)
endfn

; flex: none | auto | initial | grow shrink basis
fn cd_flex a:i64 z:i64
  hh = wh_css(a, z - a, 1)
  if hh == KW_NONE
    cd_put(P_GROW, 0)
    cd_put(P_SHRINK, 0)
    cd_put(P_BASIS, LU_AUTO)
    ret
  end
  if hh == KW_AUTO
    cd_put(P_GROW, 1000)
    cd_put(P_SHRINK, 1000)
    cd_put(P_BASIS, LU_AUTO)
    ret
  end
  if hh == KW_INITIAL
    cd_put(P_GROW, 0)
    cd_put(P_SHRINK, 1000)
    cd_put(P_BASIS, LU_AUTO)
    ret
  end
  g = 1000
  s = 1000
  b = LU_PX
  n = 0
  i = a
  loop
    i = cv_sep(i, z)
    if i >= z
      break
    end
    e = cv_tok(i, z)
    v = cv_len(i, e)
    if v == W_NONE
      ; `content` and its like
      b = LU_AUTO
    else
      u = v & 15
      num = 0
      if u == LU_NUM
        num = 1
      end
      if v == LU_PX
        if n < 2
          num = 1
        end
      end
      if num != 0
        m = sar(v - u, 4)
        if n == 0
          g = m
        else
          s = m
        end
        n += 1
      else
        b = v
      end
    end
    i = e
  end
  cd_put(P_GROW, g)
  cd_put(P_SHRINK, s)
  cd_put(P_BASIS, b)
endfn

; one track of a grid's template in [a, z) into row r of WGT: 1 when it could be read
fn gt_track r:i64 a:i64 z:i64 rep:i64 -> i64
  t = static WGT
  lo = LU_AUTO
  hi = LU_AUTO
  if cb(z - 1) == 41
    e = cs_ident(a, z)
    f = wh_css(a, e - a, 1)
    if f == KW_MINMAX
      i = cv_sep(e + 1, z)
      j = cv_tok(i, z - 1)
      lo = gt_len(i, j)
      i = cv_sep(j, z - 1)
      j = cv_tok(i, z - 1)
      hi = gt_len(i, j)
      if lo & 15 == LU_FR
        lo = LU_AUTO
      end
    else
      if f == KW_FIT_CONTENT
        lo = LU_AUTO
        hi = LU_AUTO
      else
        lo = gt_len(a, z)
        hi = lo
      end
    end
  else
    hi = gt_len(a, z)
    lo = hi
    if hi & 15 == LU_FR
      lo = LU_AUTO
    end
  end
  if lo == W_NONE
    ret 0
  end
  if hi == W_NONE
    ret 0
  end
  t.u64[r * 4] = lo
  t.u64[r * 4 + 1] = hi
  t.u64[r * 4 + 2] = rep
  ret 1
endfn

; a track's length: also a share of what is left (fr), and the words for as wide as what stands in it
fn gt_len a:i64 z:i64 -> i64
  m = cv_num(a, z)
  i = cv_numend()
  if i > a
    if z - i == 2
      if w_lower(cb(i)) == 102
        if w_lower(cb(i + 1)) == 114
          ret m * 16 + LU_FR
        end
      end
    end
  end
  v = cv_len(a, z)
  if v != W_NONE
    ret v
  end
  hh = wh_css(a, z - a, 1)
  if hh == KW_MIN_CONTENT
    ret LU_AUTO
  end
  if hh == KW_MAX_CONTENT
    ret LU_AUTO
  end
  ret W_NONE
endfn

; the tracks in [a, z), put behind the others in WGT; how many, -1 when something could not be read
fn gt_tracks a:i64 z:i64 rep:i64 -> i64
  n = 0
  i = a
  loop
    i = cs_ws(i, z)
    if i >= z
      break
    end
    c = cb(i)
    if c == 91
      ; [names of lines]
      while i < z
        if cb(i) == 93
          break
        end
        i += 1
      end
      i += 1
      cont
    end
    if c == 44
      i += 1
      cont
    end
    if c == 47
      i += 1
      cont
    end
    e = cv_tok(i, z)
    j = cs_ident(i, e)
    if wh_css(i, j - i, 1) == KW_REPEAT
      if cb(j) == 40
        k = cv_sep(j + 1, e)
        q = cv_tok(k, e)
        f = wh_css(k, q - k, 1)
        times = 1
        r = 0
        if f == KW_AUTO_FILL
          r = 1
        end
        if f == KW_AUTO_FIT
          r = 2
        end
        if r == 0
          times = cv_num(k, q) / 1000
        end
        if times < 1
          ret -1
        end
        if times > 100
          times = 100
        end
        from = cv_sep(q, e)
        for y 0 times
          m = gt_tracks(from, e - 1, r)
          if m < 0
            ret -1
          end
          n += m
        end
        i = e
        cont
      end
    end
    r = wm(2)
    if r >= WGT_N
      ret -1
    end
    if gt_track(r, i, e, rep) == 0
      ret -1
    end
    wm_set(2, r + 1)
    n += 1
    i = e
  end
  ret n
endfn

fn cd_tracks p:i64 a:i64 z:i64
  if wh_css(a, z - a, 1) == KW_NONE
    cd_put(p, 0)
    ret
  end
  r = wm(2)
  n = gt_tracks(a, z, 0)
  if n <= 0
    wm_set(2, r)
    ret
  end
  cd_put(p, (r << 16) | wmin(n, 1000))
endfn

; grid-template-areas: one row of names in quotes for each row
fn cd_areas a:i64 z:i64
  t = static WGA
  at = wm(3)
  rows = 0
  cols = 0
  k = at + 2
  i = a
  while i < z
    c = cb(i)
    q = 0
    if c == 34
      q = 1
    end
    if c == 39
      q = 1
    end
    if q == 0
      i += 1
      cont
    end
    e = cs_quote(i, z) - 1
    j = i + 1
    n = 0
    loop
      j = cs_ws(j, e)
      if j >= e
        break
      end
      s = j
      while j < e
        if w_space(cb(j)) != 0
          break
        end
        j += 1
      end
      if k >= WGA_N
        ret
      end
      h = wh_css(s, j - s, 0)
      if cb(s) == 46
        h = 0
      end
      t.u64[k] = h
      k += 1
      n += 1
    end
    if rows == 0
      cols = n
    end
    if n != cols
      ret
    end
    rows += 1
    i = e + 1
  end
  if rows * cols == 0
    ret
  end
  t.u64[at] = rows
  t.u64[at + 1] = cols
  wm_set(3, k)
  cd_put(P_GTA, at + 1)
endfn

; a line's number, "span 2", or auto, in [a, z): 0 auto, 1000 + the line, 4000 + how many it goes over
fn cv_line a:i64 z:i64 -> i64
  i = cs_ws(a, z)
  e = cs_ident(i, z)
  if wh_css(i, e - i, 1) == KW_SPAN
    i = cs_ws(e, z)
    m = cv_num(i, z) / 1000
    ret 4000 + wmin(wmax(m, 1), 500)
  end
  m = cv_num(i, z)
  if cv_numend() == i
    ret 0
  end
  m = m / 1000
  ret 1000 + wmin(wmax(m, -500), 500)
endfn

; "start / end" for the columns (sh 0) or the rows (sh 32) of a grid. Four numbers of 16 bits stand in one word: column start,
; column end, row start, row end
fn cd_line2 p:i64 a:i64 z:i64
  k = a
  while k < z
    if cb(k) == 47
      break
    end
    k += 1
  end
  s = cv_line(a, k)
  e = 0
  if k < z
    e = cv_line(k + 1, z)
  end
  cd_put(p, s | (e << 16))
endfn

; grid-area: a name, or up to four lines
fn cd_area a:i64 z:i64
  cut = -1
  for q a z
    if cb(q) == 47
      cut = q
      break
    end
  end
  if cut < 0
    m = cv_line(a, z)
    if m == 0
      e = cs_ident(a, z)
      if wh_css(a, e - a, 1) != KW_AUTO
        cd_put(P_GAREA, wh_css(a, e - a, 0))
      end
    else
      cd_put(P_GLINE, m)
    end
    ret
  end
  v0 = 0
  v1 = 0
  v2 = 0
  v3 = 0
  i = a
  for k 0 4
    j = i
    while j < z
      if cb(j) == 47
        break
      end
      j += 1
    end
    v = 0
    if i < z
      v = cv_line(i, j)
    end
    if k == 0
      v0 = v
    end
    if k == 1
      v1 = v
    end
    if k == 2
      v2 = v
    end
    if k == 3
      v3 = v
    end
    i = j + 1
  end
  cd_put(P_GLINE, v0 | (v2 << 16))
  cd_put(P_GCOL, v1 | (v3 << 16))
endfn

; transform: only being moved is followed. A length as declared for each way
fn cd_transform a:i64 z:i64
  if wh_css(a, z - a, 1) == KW_NONE
    cd_put(P_TRX, LU_PX)
    cd_put(P_TRY, LU_PX)
    ret
  end
  i = a
  loop
    i = cv_sep(i, z)
    if i >= z
      break
    end
    e = cv_tok(i, z)
    j = cs_ident(i, e)
    f = wh_css(i, j - i, 1)
    if cb(j) == 40
      way = 0
      if f == KW_TRANSLATE
        way = 3
      end
      if f == KW_TRANSLATE3D
        way = 3
      end
      if f == KW_TRANSLATEX
        way = 1
      end
      if f == KW_TRANSLATEY
        way = 2
      end
      if way != 0
        k = cv_sep(j + 1, e)
        q = cv_tok(k, e - 1)
        v = cv_len(k, q)
        if v != W_NONE
          if way & 1 != 0
            cd_put(P_TRX, v)
          else
            cd_put(P_TRY, v)
          end
        end
        if way == 3
          k = cv_sep(q, e)
          if k < e - 1
            q = cv_tok(k, e - 1)
            v = cv_len(k, q)
            if v != W_NONE
              cd_put(P_TRY, v)
            end
          end
        end
      end
    end
    i = e
  end
endfn

; a declaration of one of these properties: 1 when it was one
fn cd_more h:i64 a:i64 z:i64 -> i64
  t = static WPT
  for i 0 WPT_N
    if t.u64[i * 2] == h
      w = t.u64[i * 2 + 1]
      p = w & 0xff
      kind = (w >> 8) & 0xff
      v = W_NONE
      if kind == 4
        e = cv_tok(a, z)
        v = cv_len(a, e)
        if v != W_NONE
          cd_put(p, v)
          k = cv_sep(e, z)
          if k < z
            v = cv_len(k, cv_tok(k, z))
          end
          if v != W_NONE
            cd_put(w >> 16, v)
          end
        end
        ret 1
      end
      if kind == 1
        v = cv_len(a, z)
        if v == W_NONE
          x = wh_css(a, z - a, 1)
          if x == KW_NONE
            v = LU_AUTO
          end
          if x == KW_NORMAL
            v = LU_PX
          end
        end
      end
      if kind == 2
        v = cv_plain(a, z)
        if v == W_NONE
          if wh_css(a, z - a, 1) == KW_AUTO
            v = Z_AUTO * 1000
          end
        end
      end
      if kind == 3
        ; a word before it (`safe`, `first`) says nothing here
        b = z
        while b > a
          if w_space(cb(b - 1)) != 0
            break
          end
          b -= 1
        end
        v = cv_place(b, z)
        if v < 0
          v = W_NONE
        end
      end
      if v != W_NONE
        cd_put(p, v)
      end
      ret 1
    end
  end
  if h == CP_INSET
    cd_sides(P_TOP, a, z, 0)
    ret 1
  end
  if h == CP_FLEX
    cd_flex(a, z)
    ret 1
  end
  gap = 0
  if h == CP_GAP
    gap = 1
  end
  if h == CP_GRID_GAP
    gap = 1
  end
  if gap != 0
    e = cv_tok(a, z)
    v = cv_len(a, e)
    if v != W_NONE
      cd_put(P_GAPR, v)
      i = cv_sep(e, z)
      if i < z
        u = cv_len(i, cv_tok(i, z))
        if u != W_NONE
          v = u
        end
      end
      cd_put(P_GAPC, v)
    end
    ret 1
  end
  if h == CP_PLACE_ITEMS
    cd_two(P_AI, P_JI, a, z)
    ret 1
  end
  if h == CP_PLACE_CONTENT
    cd_two(P_AC, P_JUST, a, z)
    ret 1
  end
  if h == CP_PLACE_SELF
    cd_two(P_AS, P_JS, a, z)
    ret 1
  end
  hh = wh_css(a, z - a, 1)
  over = 0
  if h == CP_OVERFLOW
    over = 1
  end
  if h == CP_OVERFLOW_X
    over = 1
  end
  if h == CP_OVERFLOW_Y
    over = 1
  end
  if over != 0
    e = cv_tok(a, z)
    hh = wh_css(a, e - a, 1)
    v = 1
    if hh == KW_VISIBLE
      v = 0
    end
    cd_put(P_OVER, v)
    ret 1
  end
  if h == CP_CLEAR
    v = 0
    if hh == KW_LEFT
      v = 1
    end
    if hh == KW_RIGHT
      v = 2
    end
    if hh == KW_BOTH
      v = 3
    end
    cd_put(P_CLEAR, v)
    ret 1
  end
  if h == CP_VERTICAL_ALIGN
    v = 0
    if hh == KW_MIDDLE
      v = 1
    end
    if hh == KW_TOP
      v = 2
    end
    if hh == KW_TEXT_TOP
      v = 2
    end
    cd_put(P_VALIGN, v)
    ret 1
  end
  if h == CP_GRID_TEMPLATE_COLUMNS
    cd_tracks(P_GTC, a, z)
    ret 1
  end
  if h == CP_GRID_TEMPLATE_ROWS
    cd_tracks(P_GTR, a, z)
    ret 1
  end
  if h == CP_GRID_TEMPLATE_AREAS
    if hh == KW_NONE
      cd_put(P_GTA, 0)
    else
      cd_areas(a, z)
    end
    ret 1
  end
  if h == CP_GRID_TEMPLATE
    cut = -1
    d = 0
    for q a z
      c = cb(q)
      if c == 40
        d += 1
      end
      if c == 41
        d -= 1
      end
      if c == 47
        if d == 0
          cut = q
        end
      end
    end
    cd_areas(a, z)
    if cut >= 0
      cd_tracks(P_GTC, cs_ws(cut + 1, z), z)
      e = cut
      while e > a
        if w_space(cb(e - 1)) == 0
          break
        end
        e -= 1
      end
      cd_tracks(P_GTR, a, e)
    end
    ret 1
  end
  if h == CP_GRID_AREA
    cd_area(a, z)
    ret 1
  end
  if h == CP_GRID_COLUMN
    cd_line2(P_GCOL, a, z)
    ret 1
  end
  if h == CP_GRID_ROW
    cd_line2(P_GLINE, a, z)
    ret 1
  end
  if h == CP_GRID_COLUMN_START
    cd_put(P_GCOL, cv_line(a, z))
    ret 1
  end
  if h == CP_GRID_ROW_START
    cd_put(P_GLINE, cv_line(a, z))
    ret 1
  end
  if h == CP_GRID_AUTO_FLOW
    e = cv_tok(a, z)
    v = 0
    if wh_css(a, e - a, 1) == KW_COLUMN
      v = 1
    end
    cd_put(P_GFLOW, v)
    ret 1
  end
  if h == CP_ASPECT_RATIO
    i = a
    if hh != KW_AUTO
      e = cs_ident(i, z)
      if wh_css(i, e - i, 1) == KW_AUTO
        i = cs_ws(e, z)
      end
    end
    m = cv_num(i, z)
    j = cv_numend()
    if j == i
      cd_put(P_ASPECT, 0)
      ret 1
    end
    q = 1000
    k = cv_sep(j, z)
    if k < z
      q = cv_num(k, z)
    end
    if q > 0
      cd_put(P_ASPECT, m * 1000 / q)
    end
    ret 1
  end
  if h == CP_TRANSFORM
    cd_transform(a, z)
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- styles
; what an element has when nothing is said
fn ws_plain n:i64
  st_set(n, S_SHRINK, 1000)
  st_set(n, S_BASIS, WL_AUTO)
  for k 0 4
    st_set(n, S_TOP + k, WL_AUTO)
  end
  st_set(n, S_Z, Z_AUTO)
  st_set(n, S_MAXH, WL_AUTO)
  st_set(n, S_GAR, WL_AUTO)
endfn

; a plain number or word from property p into style word k
fn ws_put n:i64 p:i64 k:i64
  ps = static WPS
  pv = static WPV
  if ps.u64[p] >= 0
    st_set(n, k, pv.u64[p])
  end
endfn

; a length from property p into style word k; auto counts as `none`
fn ws_putl n:i64 p:i64 k:i64 fs:i64 none:i64
  ps = static WPS
  pv = static WPV
  if ps.u64[p] >= 0
    v = ws_len(pv.u64[p], fs, 1)
    if v == WL_AUTO
      v = none
    end
    st_set(n, k, v)
  end
endfn

fn ws_more n:i64 fs:i64
  ps = static WPS
  pv = static WPV
  ws_plain(n)
  o = 1000 - st(nd(n, N_PAR), S_CLEARLY)
  if ps.u64[P_OPAC] >= 0
    o = o * clamp(pv.u64[P_OPAC], 0, 1000) / 1000
  end
  st_set(n, S_CLEARLY, 1000 - o)
  ws_put(n, P_GROW, S_GROW)
  ws_put(n, P_SHRINK, S_SHRINK)
  ws_putl(n, P_BASIS, S_BASIS, fs, WL_AUTO)
  ws_put(n, P_JUST, S_JUST)
  ws_put(n, P_AI, S_AI)
  ws_put(n, P_AS, S_AS)
  ws_put(n, P_AC, S_AC)
  ws_put(n, P_JI, S_JI)
  ws_put(n, P_JS, S_JS)
  if ps.u64[P_ORDER] >= 0
    st_set(n, S_ORDER, pv.u64[P_ORDER] / 1000)
  end
  if ps.u64[P_Z] >= 0
    st_set(n, S_Z, pv.u64[P_Z] / 1000)
  end
  ws_putl(n, P_GAPR, S_GAPR, fs, 0)
  ws_putl(n, P_GAPC, S_GAPC, fs, 0)
  for k 0 4
    ws_putl(n, P_TOP + k, S_TOP + k, fs, WL_AUTO)
  end
  ws_putl(n, P_MINH, S_MINH, fs, 0)
  ws_putl(n, P_MAXH, S_MAXH, fs, WL_AUTO)
  ws_putl(n, P_GAR, S_GAR, fs, WL_AUTO)
  ws_put(n, P_OVER, S_OVER)
  ws_put(n, P_CLEAR, S_CLEAR)
  ws_put(n, P_GTC, S_GTC)
  ws_put(n, P_GTR, S_GTR)
  ws_put(n, P_GTA, S_GTA)
  ws_put(n, P_GCOL, S_GCOL)
  ws_put(n, P_GLINE, S_GLINE)
  ws_put(n, P_GAREA, S_GAREA)
  ws_put(n, P_ASPECT, S_ASPECT)
  ws_put(n, P_POS, S_POS)
  ws_put(n, P_FLOAT, S_FLOAT)
  ws_putm(n, P_TRX, S_TRX, fs)
  ws_putm(n, P_TRY, S_TRY, fs)
  m = st(n, S_MISC)
  if ps.u64[P_FDIR] >= 0
    v = pv.u64[P_FDIR]
    if v & 1 != 0
      m = m | SM_COLUMN
    end
    if v & 2 != 0
      m = m | SM_BACK
    end
  end
  if ps.u64[P_VALIGN] >= 0
    v = pv.u64[P_VALIGN]
    if v == 1
      m = m | SM_MID
    end
    if v == 2
      m = m | SM_TOP
    end
  end
  if ps.u64[P_GFLOW] >= 0
    if pv.u64[P_GFLOW] != 0
      m = m | SM_GCOLS
    end
  end
  st_set(n, S_MISC, m)
  pos = st(n, S_POS)
  out = 0
  if pos == 2
    out = 1
  end
  if pos == 3
    out = 1
  end
  if out != 0
    st_set(n, S_FLOAT, 0)
    if ps.u64[P_OPAC] >= 0
      if pv.u64[P_OPAC] == 0
        ; a menu or a window of the page that waits for a script or the pointer
        st_set(n, S_FL, st(n, S_FL) | SF_HIDDEN)
      end
    end
  end
  ; what floats, is taken out, or stands in a row or a grid is a box, whatever it was
  box = out
  if st(n, S_FLOAT) != 0
    box = 1
  end
  d = st(nd(n, N_PAR), S_DISP)
  inside = 0
  if d == D_FLEX
    inside = 1
  end
  if d == D_IFLEX
    inside = 1
  end
  if d == D_GRID
    inside = 1
  end
  if d == D_IGRID
    inside = 1
  end
  if inside != 0
    box = 1
    st_set(n, S_FLOAT, 0)
  end
  if box != 0
    d = st(n, S_DISP)
    if d == D_INLINE
      st_set(n, S_DISP, D_BLOCK)
    end
    if d == D_IBLOCK
      st_set(n, S_DISP, D_BLOCK)
    end
    if d == D_IFLEX
      st_set(n, S_DISP, D_FLEX)
    end
    if d == D_IGRID
      st_set(n, S_DISP, D_GRID)
    end
  end
endfn

; how far a box is moved: pixels * 2, or thousandths of a percent of its own size * 2 + 1
fn ws_putm n:i64 p:i64 k:i64 fs:i64
  ps = static WPS
  pv = static WPV
  if ps.u64[p] < 0
    ret
  end
  v = pv.u64[p]
  if v & 15 == LU_PCT
    st_set(n, k, sar(v, 4) * 2 + 1)
    ret
  end
  st_set(n, k, ws_len(v, fs, 0) * 2)
endfn
