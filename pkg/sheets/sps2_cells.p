; pkg/sheets: the cells and what their formulas come to.
; A cell holds what was typed (in the heap SPS_H), what that is (nothing, a number, text, a formula), its value, and how it is
; shown. A formula is read where it stands every time the table is worked out: there is no second form of it to keep in step.
const SPS_COLS 26
const SPS_ROWS 400
const SPS_N 10400
; four numbers a cell: where its text is and how long (off | len << 32), its value, what it is, spare
static SPS_C 332800
static SPS_H 524288
static SPS_H2 524288
const SPS_HMAX 524000
; what a cell is: bits 0-3 kind, 4-7 format, 8 bold, 9-10 set left, centred, right (0: numbers right, text left), 16-17 state
const SPS_K_NONE 0
const SPS_K_NUM 1
const SPS_K_TEXT 2
const SPS_K_FORM 3
const SPS_K_ERR 4
const SPS_LOOK 0x7f0
; cells of SPS_X: the reader of a formula
const SPS_PPOS 3
const SPS_PEND 4
const SPS_DEPTH 5
const SPS_DEFER 6
const SPS_HTOP 7
const SPS_USEDR 8
const SPS_USEDC 9
const SPS_F_SUM 0x15e7b7
const SPS_F_AVERAGE 0x12dcf260b1419
const SPS_F_MIN 0x144f5e
const SPS_F_MAX 0x144b50
const SPS_F_COUNT 0x4a2c31443
const SPS_F_COUNTA 0x25f49d35e8a
const SPS_F_PRODUCT 0x1729e7c1f236b
const SPS_F_IF 0x25a1
const SPS_F_ROUND 0x5aa10c2f2
const SPS_F_ABS 0x112762
const SPS_F_SQRT 0xb348964
const SPS_F_INT 0x1345cf
const SPS_F_MOD 0x145266
const SPS_F_POWER 0x586f5d7d5
const SPS_F_AND 0x112d77
const SPS_F_OR 0x28bf
const SPS_F_NOT 0x14957f
const SPS_F_PI 0x2939
const SPS_F_TRUE 0xb571b82
const SPS_F_FALSE 0x4d5899feb
const SPS_F_ROUNDUP 0x17bb55d9c5c51
const SPS_F_ROUNDDOWN 0x636dd0e034613458
const SPS_F_MEDIAN 0x2b86b2cb1ba
const SPS_F_SIGN 0xb326b75

fn sps_c cell:i64 k:i64 -> i64
  c = static SPS_C
  ret c.u64[cell * 4 + k]
endfn

fn sps_cs cell:i64 k:i64 v:i64
  c = static SPS_C
  c.u64[cell * 4 + k] = v
endfn

fn sps_kind cell:i64 -> i64
  ret sps_c(cell, 2) & 15
endfn

; what was typed into the cell, copied to dst; returns its length
fn sps_text cell:i64 dst:buf -> i64
  h = static SPS_H
  v = sps_c(cell, 0)
  o = v & 0xffffffff
  n = v >> 32
  for i 0 n
    dst[i] = h[o + i]
  end
  ret n
endfn

; squeeze the heap: only the texts that cells still point at stay
fn sps_squeeze
  h = static SPS_H
  g = static SPS_H2
  top = 0
  for cell 0 SPS_N
    v = sps_c(cell, 0)
    n = v >> 32
    if n != 0
      o = v & 0xffffffff
      for i 0 n
        g[top + i] = h[o + i]
      end
      sps_cs(cell, 0, top | (n << 32))
      top += n
    end
  end
  for i 0 top
    h[i] = g[i]
  end
  sps_s(SPS_HTOP, top)
endfn

; the cell holds s from now on (how it looks stays). 0 when there is no room left
fn sps_set cell:i64 s:buf -> i64
  h = static SPS_H
  n = imin(len(s), 250)
  look = sps_c(cell, 2) & SPS_LOOK
  if n == 0
    sps_cs(cell, 0, 0)
    sps_cs(cell, 1, 0)
    sps_cs(cell, 2, look)
    ret 1
  end
  if sps_g(SPS_HTOP) + n > SPS_HMAX
    sps_squeeze()
    if sps_g(SPS_HTOP) + n > SPS_HMAX
      ret 0
    end
  end
  top = sps_g(SPS_HTOP)
  for i 0 n
    h[top + i] = s[i]
  end
  sps_s(SPS_HTOP, top + n)
  sps_cs(cell, 0, top | (n << 32))
  if s[0] == 61
    if n > 1
      sps_cs(cell, 1, 0)
      sps_cs(cell, 2, look | SPS_K_FORM)
      ret 1
    end
  end
  t = slice s 0 n
  v = sps_parse(t)
  if sps_g(SPS_NOK) != 0
    ; written as money or a percentage: shown so, unless the cell has a format already
    if look & 0xf0 == 0
      look = look | (sps_g(SPS_NFMT) << 4)
    end
    sps_cs(cell, 1, v)
    sps_cs(cell, 2, look | SPS_K_NUM)
    ret 1
  end
  sps_cs(cell, 1, 0)
  sps_cs(cell, 2, look | SPS_K_TEXT)
  ret 1
endfn

; ---------------------------------------------------------------- reading a formula
fn sps_peek -> i64
  h = static SPS_H
  p = sps_g(SPS_PPOS)
  e = sps_g(SPS_PEND)
  while p < e
    if h[p] != 32
      break
    end
    p += 1
  end
  sps_s(SPS_PPOS, p)
  if p >= e
    ret 0
  end
  ret h[p]
endfn

fn sps_skip
  sps_s(SPS_PPOS, sps_g(SPS_PPOS) + 1)
endfn

; a cell's name at the reading place ($ signs allowed): the cell, or -1 when there is none there (the place stays)
fn sps_ref -> i64
  h = static SPS_H
  sps_peek()
  p = sps_g(SPS_PPOS)
  e = sps_g(SPS_PEND)
  if p < e
    if h[p] == 36
      p += 1
    end
  end
  if p >= e
    ret 0 - 1
  end
  c = h[p] & 0xdf
  if c < 65
    ret 0 - 1
  end
  if c > 90
    ret 0 - 1
  end
  col = c - 65
  p += 1
  if p < e
    if h[p] == 36
      p += 1
    end
  end
  row = 0
  nd = 0
  while p < e
    d = h[p]
    if d < 48
      break
    end
    if d > 57
      break
    end
    row = row * 10 + d - 48
    nd += 1
    if nd > 5
      break
    end
    p += 1
  end
  if nd == 0
    ret 0 - 1
  end
  ; a letter or a bracket behind it: it was the start of a name
  if p < e
    d = h[p] & 0xdf
    if d >= 65
      if d <= 90
        ret 0 - 1
      end
    end
    if h[p] == 40
      ret 0 - 1
    end
  end
  sps_s(SPS_PPOS, p)
  if row < 1
    sps_fail(SPS_E_REF)
    ret 0
  end
  if row > SPS_ROWS
    sps_fail(SPS_E_REF)
    ret 0
  end
  ret (row - 1) * SPS_COLS + col
endfn

; what cell comes to, working it out first if it is a formula not yet done. Text counts as nothing
fn sps_val cell:i64 -> i64
  w = sps_c(cell, 2)
  k = w & 15
  if k == SPS_K_NUM
    ret sps_c(cell, 1)
  end
  if k == SPS_K_ERR
    sps_fail(sps_c(cell, 1))
    ret 0
  end
  if k != SPS_K_FORM
    ret 0
  end
  st = (w >> 16) & 3
  if st == 2
    ret sps_c(cell, 1)
  end
  if st == 1
    sps_fail(SPS_E_CYCLE)
    ret 0
  end
  ; too many cells deep for one go: this one waits for the next round
  if sps_g(SPS_DEPTH) >= 12
    sps_s(SPS_DEFER, 1)
    ret 0
  end
  pos = sps_g(SPS_PPOS)
  pe = sps_g(SPS_PEND)
  err = sps_g(SPS_ERR)
  sps_s(SPS_ERR, 0)
  sps_work(cell)
  mine = sps_g(SPS_ERR)
  sps_s(SPS_PPOS, pos)
  sps_s(SPS_PEND, pe)
  sps_s(SPS_ERR, err)
  if mine != 0
    sps_fail(mine)
    ret 0
  end
  if sps_kind(cell) == SPS_K_ERR
    sps_fail(sps_c(cell, 1))
    ret 0
  end
  ret sps_c(cell, 1)
endfn

; work the formula of cell out and note what it comes to
fn sps_work cell:i64
  w = sps_c(cell, 2)
  t = sps_c(cell, 0)
  sps_cs(cell, 2, (w & 0xffff) | (1 << 16))
  sps_s(SPS_DEPTH, sps_g(SPS_DEPTH) + 1)
  sps_s(SPS_PPOS, (t & 0xffffffff) + 1)
  sps_s(SPS_PEND, (t & 0xffffffff) + (t >> 32))
  sps_s(SPS_ERR, 0)
  v = sps_expr()
  if sps_peek() != 0
    sps_fail(SPS_E_SYNTAX)
  end
  sps_s(SPS_DEPTH, sps_g(SPS_DEPTH) - 1)
  if sps_g(SPS_DEFER) != 0
    ; not done: something it needs was too deep
    sps_cs(cell, 2, w & 0xffff)
    ret
  end
  e = sps_g(SPS_ERR)
  if e != 0
    sps_cs(cell, 1, e)
    sps_cs(cell, 2, (w & 0xfff0) | SPS_K_ERR | (2 << 16))
    ; an error cell is still a formula: its text starts with =
    ret
  end
  sps_cs(cell, 1, v)
  sps_cs(cell, 2, (w & 0xffff) | (2 << 16))
endfn

fn sps_expr -> i64
  a = sps_sum()
  loop
    c = sps_peek()
    op = 0
    if c == 61
      op = 1
      sps_skip()
    end
    if c == 60
      op = 2
      sps_skip()
      d = sps_peek()
      if d == 62
        op = 3
        sps_skip()
      end
      if d == 61
        op = 4
        sps_skip()
      end
    end
    if c == 62
      op = 5
      sps_skip()
      if sps_peek() == 61
        op = 6
        sps_skip()
      end
    end
    if op == 0
      break
    end
    b = sps_sum()
    r = 0
    if op == 1
      if a == b
        r = 1
      end
    end
    if op == 2
      if a < b
        r = 1
      end
    end
    if op == 3
      if a != b
        r = 1
      end
    end
    if op == 4
      if a <= b
        r = 1
      end
    end
    if op == 5
      if a > b
        r = 1
      end
    end
    if op == 6
      if a >= b
        r = 1
      end
    end
    a = r * SPS_ONE
  end
  ret a
endfn

fn sps_sum -> i64
  a = sps_term()
  loop
    c = sps_peek()
    if c == 43
      sps_skip()
      a = a + sps_term()
    else
      if c == 45
        sps_skip()
        a = a - sps_term()
      else
        break
      end
    end
  end
  ret a
endfn

fn sps_term -> i64
  a = sps_power()
  loop
    c = sps_peek()
    if c == 42
      sps_skip()
      a = sps_mul(a, sps_power())
    else
      if c == 47
        sps_skip()
        a = sps_div(a, sps_power())
      else
        break
      end
    end
  end
  ret a
endfn

fn sps_power -> i64
  a = sps_unary()
  if sps_peek() == 94
    sps_skip()
    a = sps_pow(a, sps_unary())
  end
  ret a
endfn

fn sps_unary -> i64
  c = sps_peek()
  if c == 45
    sps_skip()
    ret 0 - sps_unary()
  end
  if c == 43
    sps_skip()
    ret sps_unary()
  end
  a = sps_atom()
  if sps_peek() == 37
    sps_skip()
    a = a / 100
  end
  ret a
endfn

; a number written in the formula
fn sps_number -> i64
  h = static SPS_H
  p = sps_g(SPS_PPOS)
  e = sps_g(SPS_PEND)
  q = p
  while q < e
    c = h[q]
    ok = 0
    if c >= 48
      if c <= 57
        ok = 1
      end
    end
    if c == 46
      ok = 1
    end
    if ok == 0
      break
    end
    q += 1
  end
  n = q - p
  s = slice h p n
  v = sps_parse(s)
  if sps_g(SPS_NOK) == 0
    sps_fail(SPS_E_SYNTAX)
  end
  sps_s(SPS_PPOS, q)
  ret v
endfn

fn sps_atom -> i64
  h = static SPS_H
  c = sps_peek()
  if c == 0
    sps_fail(SPS_E_SYNTAX)
    ret 0
  end
  if c == 40
    sps_skip()
    v = sps_expr()
    if sps_peek() != 41
      sps_fail(SPS_E_SYNTAX)
      ret 0
    end
    sps_skip()
    ret v
  end
  if c >= 48
    if c <= 57
      ret sps_number()
    end
  end
  if c == 46
    ret sps_number()
  end
  cell = sps_ref()
  if cell >= 0
    if sps_g(SPS_ERR) != 0
      ret 0
    end
    ret sps_val(cell)
  end
  ; a name with brackets behind it
  p = sps_g(SPS_PPOS)
  e = sps_g(SPS_PEND)
  k = 0
  n = 0
  while p < e
    d = h[p]
    if d >= 97
      if d <= 122
        d -= 32
      end
    end
    ok = 0
    if d >= 65
      if d <= 90
        ok = 1
      end
    end
    if n > 0
      if d >= 48
        if d <= 57
          ok = 1
        end
      end
    end
    if ok == 0
      break
    end
    k = k * 131 + d
    n += 1
    p += 1
  end
  if n == 0
    sps_fail(SPS_E_SYNTAX)
    sps_s(SPS_PPOS, e)
    ret 0
  end
  sps_s(SPS_PPOS, p)
  if k == SPS_F_TRUE
    if sps_peek() != 40
      ret SPS_ONE
    end
  end
  if k == SPS_F_FALSE
    if sps_peek() != 40
      ret 0
    end
  end
  if sps_peek() != 40
    sps_fail(SPS_E_NAME)
    sps_s(SPS_PPOS, e)
    ret 0
  end
  sps_skip()
  v = sps_call(k)
  if sps_g(SPS_ERR) == 0
    if sps_peek() != 41
      sps_fail(SPS_E_SYNTAX)
      ret 0
    end
    sps_skip()
  end
  ret v
endfn

; the next thing between the brackets of a function: 1 when there is one (a comma before it is eaten)
fn sps_more first:i64 -> i64
  c = sps_peek()
  if c == 41
    ret 0
  end
  if c == 0
    sps_fail(SPS_E_SYNTAX)
    ret 0
  end
  if first == 0
    if c != 44
      if c != 59
        sps_fail(SPS_E_SYNTAX)
        ret 0
      end
    end
    sps_skip()
  end
  ret 1
endfn

; a block of cells at the reading place, as A1:B5: first << 32 | last, or -1 when it is no block (the place stays)
fn sps_block -> i64
  pos = sps_g(SPS_PPOS)
  a = sps_ref()
  if a < 0
    ret 0 - 1
  end
  if sps_peek() != 58
    sps_s(SPS_PPOS, pos)
    ret 0 - 1
  end
  sps_skip()
  b = sps_ref()
  if b < 0
    sps_fail(SPS_E_SYNTAX)
    ret 0
  end
  ret (a << 32) | b
endfn

; the functions that take any number of values and blocks. Its tally is kept in SPS_X from SPS_TALLY on, saved around calls inside
const SPS_TALLY 16
const SPS_MEDON 23
static SPS_MED 83200
fn sps_tally v:i64 isnum:i64
  if isnum == 0
    sps_s(SPS_TALLY + 4, sps_g(SPS_TALLY + 4) + 1)
    ret
  end
  m = static SPS_MED
  n = sps_g(SPS_TALLY)
  if n < 10400
    if sps_g(SPS_MEDON) == 1
      m.u64[n] = v
    end
  end
  sps_s(SPS_TALLY, n + 1)
  sps_s(SPS_TALLY + 4, sps_g(SPS_TALLY + 4) + 1)
  sps_s(SPS_TALLY + 1, sps_g(SPS_TALLY + 1) + v)
  if n == 0
    sps_s(SPS_TALLY + 2, v)
    sps_s(SPS_TALLY + 3, v)
    sps_s(SPS_TALLY + 5, v)
    ret
  end
  if v < sps_g(SPS_TALLY + 2)
    sps_s(SPS_TALLY + 2, v)
  end
  if v > sps_g(SPS_TALLY + 3)
    sps_s(SPS_TALLY + 3, v)
  end
  if sps_g(SPS_MEDON) == 2
    sps_s(SPS_TALLY + 5, sps_mul(sps_g(SPS_TALLY + 5), v))
  end
endfn

; go through the values between the brackets, tallying. A value worked out on the way may tally itself (SUM(A1, SUM(B1:B3))),
; so the tally of this call is set aside while one is read
fn sps_gather
  first = 1
  n = 0
  sum = 0
  lo = 0
  hi = 0
  cnt = 0
  prod = 0
  loop
    if sps_more(first) == 0
      break
    end
    first = 0
    r = sps_block()
    if sps_g(SPS_ERR) != 0
      break
    end
    if r >= 0
      a = r >> 32
      b = r & 0xffffffff
      r0 = imin(a / SPS_COLS, b / SPS_COLS)
      r1 = imax(a / SPS_COLS, b / SPS_COLS) + 1
      c0 = imin(a % SPS_COLS, b % SPS_COLS)
      c1 = imax(a % SPS_COLS, b % SPS_COLS) + 1
      r1 = imin(r1, sps_g(SPS_USEDR))
      for rr r0 r1
        for cc c0 c1
          cell = rr * SPS_COLS + cc
          k = sps_kind(cell)
          if k != SPS_K_NONE
            ; set this call's tally aside, read the cell, put it back
            n = sps_g(SPS_TALLY)
            sum = sps_g(SPS_TALLY + 1)
            lo = sps_g(SPS_TALLY + 2)
            hi = sps_g(SPS_TALLY + 3)
            cnt = sps_g(SPS_TALLY + 4)
            prod = sps_g(SPS_TALLY + 5)
            v = sps_val(cell)
            sps_s(SPS_TALLY, n)
            sps_s(SPS_TALLY + 1, sum)
            sps_s(SPS_TALLY + 2, lo)
            sps_s(SPS_TALLY + 3, hi)
            sps_s(SPS_TALLY + 4, cnt)
            sps_s(SPS_TALLY + 5, prod)
            if sps_kind(cell) == SPS_K_TEXT
              sps_tally(0, 0)
            else
              sps_tally(v, 1)
            end
          end
        end
      end
    else
      n = sps_g(SPS_TALLY)
      sum = sps_g(SPS_TALLY + 1)
      lo = sps_g(SPS_TALLY + 2)
      hi = sps_g(SPS_TALLY + 3)
      cnt = sps_g(SPS_TALLY + 4)
      prod = sps_g(SPS_TALLY + 5)
      v = sps_expr()
      sps_s(SPS_TALLY, n)
      sps_s(SPS_TALLY + 1, sum)
      sps_s(SPS_TALLY + 2, lo)
      sps_s(SPS_TALLY + 3, hi)
      sps_s(SPS_TALLY + 4, cnt)
      sps_s(SPS_TALLY + 5, prod)
      sps_tally(v, 1)
    end
    if sps_g(SPS_ERR) != 0
      break
    end
  end
endfn

; the middle one of the tallied values
fn sps_median -> i64
  m = static SPS_MED
  n = imin(sps_g(SPS_TALLY), 10400)
  if n == 0
    sps_fail(SPS_E_NUM)
    ret 0
  end
  for i 1 n
    v = m.u64[i]
    j = i
    while j > 0
      if m.u64[j - 1] <= v
        break
      end
      m.u64[j] = m.u64[j - 1]
      j -= 1
    end
    m.u64[j] = v
  end
  if n & 1 != 0
    ret m.u64[n / 2]
  end
  ret (m.u64[n / 2 - 1] + m.u64[n / 2]) / 2
endfn

fn sps_many k:i64 -> i64
  for i 0 6
    sps_s(SPS_TALLY + i, 0)
  end
  was = sps_g(SPS_MEDON)
  sps_s(SPS_MEDON, 0)
  if k == SPS_F_MEDIAN
    sps_s(SPS_MEDON, 1)
  end
  if k == SPS_F_PRODUCT
    sps_s(SPS_MEDON, 2)
  end
  sps_gather()
  sps_s(SPS_MEDON, was)
  n = sps_g(SPS_TALLY)
  if k == SPS_F_SUM
    ret sps_g(SPS_TALLY + 1)
  end
  if k == SPS_F_COUNT
    ret n * SPS_ONE
  end
  if k == SPS_F_COUNTA
    ret sps_g(SPS_TALLY + 4) * SPS_ONE
  end
  if k == SPS_F_PRODUCT
    ret sps_g(SPS_TALLY + 5)
  end
  if k == SPS_F_MEDIAN
    ret sps_median()
  end
  if k == SPS_F_AVERAGE
    if n == 0
      sps_fail(SPS_E_DIV)
      ret 0
    end
    ret sps_g(SPS_TALLY + 1) / n
  end
  if k == SPS_F_MIN
    ret sps_g(SPS_TALLY + 2)
  end
  ret sps_g(SPS_TALLY + 3)
endfn

; one value between the brackets
fn sps_arg first:i64 -> i64
  if sps_more(first) == 0
    sps_fail(SPS_E_SYNTAX)
    ret 0
  end
  ret sps_expr()
endfn

; IF: only the side that is chosen can fail
fn sps_if -> i64
  c = sps_arg(1)
  if sps_g(SPS_ERR) != 0
    ret 0
  end
  a = sps_arg(0)
  ea = sps_g(SPS_ERR)
  sps_s(SPS_ERR, 0)
  b = 0
  eb = 0
  if sps_peek() != 41
    b = sps_arg(0)
    eb = sps_g(SPS_ERR)
  end
  sps_s(SPS_ERR, 0)
  if sps_peek() != 41
    sps_fail(SPS_E_SYNTAX)
    ret 0
  end
  if c != 0
    sps_s(SPS_ERR, ea)
    ret a
  end
  sps_s(SPS_ERR, eb)
  ret b
endfn

; AND, OR
fn sps_logic k:i64 -> i64
  first = 1
  all = 1
  any = 0
  loop
    if sps_more(first) == 0
      break
    end
    first = 0
    v = sps_expr()
    if sps_g(SPS_ERR) != 0
      ret 0
    end
    if v != 0
      any = 1
    else
      all = 0
    end
  end
  if k == SPS_F_AND
    ret all * SPS_ONE
  end
  ret any * SPS_ONE
endfn

; v cut to n places behind the point: towards zero, or away from it when up is set
fn sps_cut v:i64 n:i64 up:i64 -> i64
  if n >= 6
    ret v
  end
  k = 6 - n
  if k > 18
    ret 0
  end
  u = 1
  for i 0 k
    u = u * 10
  end
  neg = 0
  if v < 0
    v = 0 - v
    neg = 1
  end
  if up != 0
    v += u - 1
  end
  v = v / u * u
  if neg != 0
    v = 0 - v
  end
  ret v
endfn

; function k, with the reading place behind its opening bracket
fn sps_call k:i64 -> i64
  many = 0
  if k == SPS_F_SUM
    many = 1
  end
  if k == SPS_F_AVERAGE
    many = 1
  end
  if k == SPS_F_MIN
    many = 1
  end
  if k == SPS_F_MAX
    many = 1
  end
  if k == SPS_F_COUNT
    many = 1
  end
  if k == SPS_F_COUNTA
    many = 1
  end
  if k == SPS_F_PRODUCT
    many = 1
  end
  if k == SPS_F_MEDIAN
    many = 1
  end
  if many != 0
    ret sps_many(k)
  end
  if k == SPS_F_IF
    ret sps_if()
  end
  if k == SPS_F_AND
    ret sps_logic(k)
  end
  if k == SPS_F_OR
    ret sps_logic(k)
  end
  if k == SPS_F_PI
    ret 3141593
  end
  if k == SPS_F_TRUE
    ret SPS_ONE
  end
  if k == SPS_F_FALSE
    ret 0
  end
  a = sps_arg(1)
  if k == SPS_F_ABS
    ret sps_abs(a)
  end
  if k == SPS_F_SQRT
    ret sps_sqrt(a)
  end
  if k == SPS_F_INT
    r = a / SPS_ONE * SPS_ONE
    if r > a
      r -= SPS_ONE
    end
    ret r
  end
  if k == SPS_F_NOT
    if a == 0
      ret SPS_ONE
    end
    ret 0
  end
  if k == SPS_F_SIGN
    if a > 0
      ret SPS_ONE
    end
    if a < 0
      ret 0 - SPS_ONE
    end
    ret 0
  end
  ; the rest take a second value; ROUND may leave it out
  two = 0
  if k == SPS_F_ROUND
    two = 1
  end
  if k == SPS_F_ROUNDUP
    two = 1
  end
  if k == SPS_F_ROUNDDOWN
    two = 1
  end
  if k == SPS_F_MOD
    two = 1
  end
  if k == SPS_F_POWER
    two = 1
  end
  if two == 0
    sps_s(SPS_ERR, 0)
    sps_fail(SPS_E_NAME)
    ret 0
  end
  b = 0
  if sps_peek() != 41
    b = sps_arg(0)
  else
    if k != SPS_F_ROUND
      sps_fail(SPS_E_SYNTAX)
      ret 0
    end
  end
  if k == SPS_F_ROUND
    ret sps_round(a, b / SPS_ONE)
  end
  if k == SPS_F_ROUNDDOWN
    ret sps_cut(a, b / SPS_ONE, 0)
  end
  if k == SPS_F_ROUNDUP
    ret sps_cut(a, b / SPS_ONE, 1)
  end
  if k == SPS_F_MOD
    if b == 0
      sps_fail(SPS_E_DIV)
      ret 0
    end
    r = a % b
    ; the sign of the divisor, as other tables have it
    if r < 0
      if b > 0
        r += b
      end
    end
    if r > 0
      if b < 0
        r += b
      end
    end
    ret r
  end
  if k == SPS_F_POWER
    ret sps_pow(a, b)
  end
  sps_fail(SPS_E_NAME)
  ret 0
endfn

; ---------------------------------------------------------------- the whole table
; work every formula out again; also notes how far down and right the table is used
fn sps_recalc
  ur = 0
  uc = 0
  for cell 0 SPS_N
    w = sps_c(cell, 2)
    k = w & 15
    if k != SPS_K_NONE
      ur = cell / SPS_COLS + 1
      if cell % SPS_COLS >= uc
        uc = cell % SPS_COLS + 1
      end
    end
    if sps_c(cell, 0) != 0
      if k >= SPS_K_FORM
        sps_cs(cell, 2, (w & 0xfff0) | SPS_K_FORM)
      end
    end
  end
  sps_s(SPS_USEDR, ur)
  sps_s(SPS_USEDC, uc)
  last = ur * SPS_COLS
  for round 0 60
    left = 0
    for cell 0 last
      w = sps_c(cell, 2)
      if w & 15 == SPS_K_FORM
        if (w >> 16) & 3 == 0
          sps_s(SPS_DEPTH, 0)
          sps_s(SPS_DEFER, 0)
          sps_work(cell)
          if sps_g(SPS_DEFER) != 0
            left += 1
          end
        end
      end
    end
    if left == 0
      break
    end
  end
  sps_s(SPS_DEFER, 0)
  sps_s(SPS_ERR, 0)
endfn
