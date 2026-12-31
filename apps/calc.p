; apps/calc.p: Calculator. Fixed point with 4 decimals (value * 10000), up to 9 integer digits, checked for
; overflow and division by zero. Keys: 0-9 . + - * / = Enter, Backspace, c or Esc clears, % percent, n negate.
; Region ids are the key codes themselves, so a click and a key press are the same event: calc_press.
const CS 10000
const C_ACC 0
const C_ENT 1
const C_OP 2
const C_FRESH 3
const C_DOT 4
const C_NDEC 5
const C_ERR 6
const C_HN 7
static CHIST 512
static CTMP 96
static CK1 8

fn calc_init win:i64
  for k 0 12
    as_set(win, k, 0)
  end
  as_set(win, C_FRESH, 1)
endfn

; v as text with up to 4 decimals (a result is trimmed; while typing, exactly ndec decimals and a lone dot)
fn calc_fmt v:i64 dst:buf typing:i64 dot:i64 ndec:i64 -> i64
  n = 0
  a = v
  if v < 0
    dst[0] = 45
    n = 1
    a = 0 - v
  end
  rest = len(dst) - n
  t = slice dst n rest
  n += uw_utoa(t, 0, a / CS)
  f = a % CS
  if typing != 0
    if dot != 0
      dst[n] = 46
      n += 1
      p = CS
      for i 0 ndec
        p = p / 10
        dst[n] = 48 + f / p % 10
        n += 1
      end
    end
    ret n
  end
  if f != 0
    dst[n] = 46
    n += 1
    p = CS
    while f != 0
      p = p / 10
      dst[n] = 48 + f / p
      n += 1
      f = f % p
    end
  end
  ret n
endfn

; a op b in fixed point; err cell: 1 overflow, 2 divide by zero
fn calc_apply win:i64 a:i64 op:i64 b:i64 -> i64
  lim = 99999999999999
  r = 0
  if op == 1
    r = a + b
  end
  if op == 2
    r = a - b
  end
  sg = 1
  x = a
  y = b
  if x < 0
    x = 0 - x
    sg = 0 - sg
  end
  if y < 0
    y = 0 - y
    sg = 0 - sg
  end
  if op == 3
    ip = x / CS
    if y != 0
      if ip > 9000000000000000 / y
        as_set(win, C_ERR, 1)
        ret 0
      end
    end
    r = (ip * y + (x % CS) * y / CS) * sg
  end
  if op == 4
    if y == 0
      as_set(win, C_ERR, 2)
      ret 0
    end
    q = x / y
    rem = x % y
    r = (q * CS + rem * CS / y) * sg
  end
  if r > lim
    as_set(win, C_ERR, 1)
    ret 0
  end
  if r < 0 - lim
    as_set(win, C_ERR, 1)
    ret 0
  end
  ret r
endfn

fn calc_opch op:i64 -> i64
  if op == 1
    ret 43
  end
  if op == 2
    ret 45
  end
  if op == 3
    ret 42
  end
  ret 47
endfn

fn calc_hist_add win:i64 a:i64 op:i64 b:i64 r:i64
  h = static CHIST
  n = as_get(win, C_HN)
  base = n % 8 * 64
  t = slice h base 64
  p = calc_fmt(a, t, 0, 0, 0)
  t[p] = 32
  t[p + 1] = calc_opch(op)
  t[p + 2] = 32
  p += 3
  rest = 63 - p
  u = slice t p rest
  p += calc_fmt(b, u, 0, 0, 0)
  t[p] = 32
  t[p + 1] = 61
  t[p + 2] = 32
  p += 3
  rest = 63 - p
  u = slice t p rest
  p += calc_fmt(r, u, 0, 0, 0)
  t[63] = p
  as_set(win, C_HN, n + 1)
endfn

fn calc_eval win:i64
  op = as_get(win, C_OP)
  a = as_get(win, C_ACC)
  b = as_get(win, C_ENT)
  r = calc_apply(win, a, op, b)
  if as_get(win, C_ERR) == 0
    calc_hist_add(win, a, op, b, r)
  end
  as_set(win, C_ACC, r)
  as_set(win, C_ENT, r)
endfn

fn calc_digit win:i64 d:i64
  if as_get(win, C_FRESH) != 0
    as_set(win, C_ENT, 0)
    as_set(win, C_DOT, 0)
    as_set(win, C_NDEC, 0)
    as_set(win, C_FRESH, 0)
  end
  e = as_get(win, C_ENT)
  neg = 0
  if e < 0
    neg = 1
    e = 0 - e
  end
  if as_get(win, C_DOT) == 0
    ip = e / CS
    if ip < 100000000
      e = (ip * 10 + d) * CS
    end
  else
    nd = as_get(win, C_NDEC)
    if nd < 4
      p = CS
      nd1 = nd + 1
      for i 0 nd1
        p = p / 10
      end
      e += d * p
      as_set(win, C_NDEC, nd + 1)
    end
  end
  if neg != 0
    e = 0 - e
  end
  as_set(win, C_ENT, e)
endfn

fn calc_oper win:i64 op:i64
  if as_get(win, C_OP) != 0
    if as_get(win, C_FRESH) == 0
      calc_eval(win)
    end
  else
    as_set(win, C_ACC, as_get(win, C_ENT))
  end
  as_set(win, C_OP, op)
  as_set(win, C_FRESH, 1)
endfn

fn calc_press win:i64 c:i64
  if as_get(win, C_ERR) != 0
    if c != 99
      ret
    end
  end
  if c >= 48
    if c <= 57
      calc_digit(win, c - 48)
      ret
    end
  end
  if c == 46
    if as_get(win, C_FRESH) != 0
      as_set(win, C_ENT, 0)
      as_set(win, C_NDEC, 0)
      as_set(win, C_FRESH, 0)
    end
    as_set(win, C_DOT, 1)
    ret
  end
  if c == 99
    for k 0 7
      as_set(win, k, 0)
    end
    as_set(win, C_FRESH, 1)
    ret
  end
  if c == 98
    if as_get(win, C_FRESH) == 0
      e = as_get(win, C_ENT)
      nd = as_get(win, C_NDEC)
      if as_get(win, C_DOT) != 0
        if nd == 0
          as_set(win, C_DOT, 0)
        else
          p = CS
          for i 0 nd
            p = p / 10
          end
          e = e / (p * 10) * (p * 10)
          as_set(win, C_NDEC, nd - 1)
        end
      else
        e = e / (CS * 10) * CS
      end
      as_set(win, C_ENT, e)
    end
    ret
  end
  if c == 110
    as_set(win, C_ENT, 0 - as_get(win, C_ENT))
    ret
  end
  if c == 37
    e = as_get(win, C_ENT)
    a = as_get(win, C_ACC)
    if as_get(win, C_OP) != 0
      e = a / CS * e / 100 + a % CS * e / CS / 100
    else
      e = e / 100
    end
    as_set(win, C_ENT, e)
    as_set(win, C_FRESH, 0)
    ret
  end
  if c == 43
    calc_oper(win, 1)
    ret
  end
  if c == 45
    calc_oper(win, 2)
    ret
  end
  if c == 42
    calc_oper(win, 3)
    ret
  end
  if c == 47
    calc_oper(win, 4)
    ret
  end
  if c == 61
    if as_get(win, C_OP) != 0
      if as_get(win, C_FRESH) == 0
        calc_eval(win)
      end
      as_set(win, C_OP, 0)
      as_set(win, C_FRESH, 1)
    end
    ret
  end
endfn

; ---------------------------------------------------------------- handlers
fn calc_key win:i64 c:i64 mods:i64
  if c == 13
    c = 61
  end
  if c == 10
    c = 61
  end
  if c == 27
    c = 99
  end
  if c == 120
    c = 42
  end
  if c == 8
    c = 98
  end
  calc_press(win, c)
endfn

fn calc_click win:i64 hit:i64 x:i64 y:i64
  if hit != 0
    calc_press(win, hit)
  end
endfn

fn calc_tick win:i64
endfn

fn calc_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  px = x + 28
  pw = 364
  if w < 600
    pw = w - 56
  end
  ; display
  edged(px, y + 52, pw, 128, 10)
  tmp = static CTMP
  op = as_get(win, C_OP)
  if op != 0
    n = calc_fmt(as_get(win, C_ACC), tmp, 0, 0, 0)
    tmp[n] = 32
    tmp[n + 1] = calc_opch(op)
    n2 = n + 2
    s = slice tmp 0 n2
    dsr(F_BODY, px + pw - 20, y + 64, s, th_muted())
  end
  err = as_get(win, C_ERR)
  if err != 0
    k = AT_CALC_OVF
    if err == 2
      k = AT_CALC_DIV0
    end
    sw = dkw(F_H2, k)
    dk(F_H2, px + pw - 20 - sw, y + 108, k, th_acc_text())
  else
    typing = 1 - as_get(win, C_FRESH)
    n = calc_fmt(as_get(win, C_ENT), tmp, typing, as_get(win, C_DOT), as_get(win, C_NDEC))
    s = slice tmp 0 n
    f = F_TITLE
    if dtw(f, s) > pw - 40
      f = F_WORD
    end
    if dtw(f, s) > pw - 40
      f = F_H2
    end
    fy = y + 94
    if f == F_WORD
      fy = y + 100
    end
    if f == F_H2
      fy = y + 118
    end
    dsr(f, px + pw - 20, fy, s, ink)
  end
  ; keypad: 4 columns x 5 rows
  bw = (pw - 36) / 4
  ky = y + 196
  for r 0 5
    calc_row(win, px, ky + r * 70, bw, 62, r)
  end
  ; history
  if w >= 600
    hx = px + pw + 28
    hw = w - hx + x - 28
    dk(F_ROWT, hx, y + 52, AT_HISTORY, ink)
    sep(hx, y + 90, hw)
    hn = as_get(win, C_HN)
    ch = static CHIST
    if hn == 0
      dk(F_BODY, hx, y + 106, AT_NOHIST, th_muted())
    end
    shown = imin(hn, 8)
    for i 0 shown
      idx = hn - 1 - i
      base = idx % 8 * 64
      tl = ch[base + 63]
      t = slice ch base tl
      dtf(F_BODY, hx, y + 104 + i * 40, t, fit(hw, ink))
    end
  end
endfn

; one keypad row; codes are the region ids; kind 0 number, 1 function, 2 operator
fn calc_row win:i64 px:i64 ky:i64 bw:i64 bh:i64 r:i64
  s = bw + 12
  if r == 0
    calc_k(px, ky, bw, bh, 99, 1)
    calc_k(px + s, ky, bw, bh, 98, 1)
    calc_k(px + s * 2, ky, bw, bh, 37, 1)
    calc_k(px + s * 3, ky, bw, bh, 47, 2)
  end
  if r == 1
    calc_k(px, ky, bw, bh, 55, 0)
    calc_k(px + s, ky, bw, bh, 56, 0)
    calc_k(px + s * 2, ky, bw, bh, 57, 0)
    calc_k(px + s * 3, ky, bw, bh, 42, 2)
  end
  if r == 2
    calc_k(px, ky, bw, bh, 52, 0)
    calc_k(px + s, ky, bw, bh, 53, 0)
    calc_k(px + s * 2, ky, bw, bh, 54, 0)
    calc_k(px + s * 3, ky, bw, bh, 45, 2)
  end
  if r == 3
    calc_k(px, ky, bw, bh, 49, 0)
    calc_k(px + s, ky, bw, bh, 50, 0)
    calc_k(px + s * 2, ky, bw, bh, 51, 0)
    calc_k(px + s * 3, ky, bw, bh, 43, 2)
  end
  if r == 4
    calc_k(px, ky, bw, bh, 110, 1)
    calc_k(px + s, ky, bw, bh, 48, 0)
    calc_k(px + s * 2, ky, bw, bh, 46, 0)
    calc_k(px + s * 3, ky, bw, bh, 61, 3)
  end
endfn

; a key: code = region id; the label is the character, with symbols for the function keys
fn calc_k x:i64 y:i64 w:i64 h:i64 code:i64 kind:i64
  b = static CK1
  n = 1
  b[0] = code
  if code == 99
    b[0] = 67
  end
  if code == 98
    b[0] = 143
  end
  if code == 110
    b[0] = 43
    b[1] = 47
    b[2] = 45
    n = 3
  end
  if code == 47
    b[0] = 141
  end
  if code == 42
    b[0] = 140
  end
  if code == 45
    b[0] = 142
  end
  s = slice b 0 n
  kind_set(kind)
  key_btn(code, x, y, (w << 16) | h, s)
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn calc_bar win:i64 m:i64
  ctx_new()
  if m == 2
    ctx_put(AT_CX_PASTE, 75, CT_PASTE << 32, ctx_noclip())
    ctx_put(AT_CX_CLEAR, 81, CT_KEY << 32 | 27, 0)
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show): what was copied is typed in, digit by digit
fn calc_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    calc_bar(win, ctx_bar(hit))
    ret
  end
  ctx_new()
  ctx_put(AT_CX_PASTE, 75, CT_PASTE << 32, ctx_noclip())
  ctx_put(AT_CX_CLEAR, 81, CT_KEY << 32 | 27, 0)
  ctx_show(win)
endfn
