; apps/calc.p: Calculator. Fixed point with 4 decimals (value * 10000), up to 9 integer digits, checked for
; overflow and division by zero. Keys: 0-9 . + - * / = Enter, Backspace, c or Esc clears, % percent, n negate.
; Region ids are the key codes themselves, so a click and a key press are the same event: calc_press.
; Four modes (C_MODE): 0 standard, 1 scientific, 2 programmer, 3 converter. Ctrl+1 to Ctrl+4 choose one.
;   scientific: the same fixed point; sin cos tan and their inverses (degrees or radians), ln, log, e^x, 10^x, powers, roots,
;     factorial, brackets four deep. No floating point anywhere: series in whole numbers scaled by 10^9.
;   programmer: whole 64-bit numbers (not scaled) in hex, decimal, octal or binary; and or xor not, shifts, remainder.
;     Letters a to f type hex digits there, so Esc clears.
;   converter: 70 units in ten kinds; the number typed is converted as it stands.
; Ids from 300 are the keys beside the keypad: 300+ scientific, 320+ programmer, 340+ modes, 350+ kinds, 370+ unit choosers.
const CS 10000
const C_ACC 0
const C_ENT 1
const C_OP 2
const C_FRESH 3
const C_DOT 4
const C_NDEC 5
const C_ERR 6
const C_HN 7
const C_MODE 8
const C_CAT 9
const C_FROM 10
const C_TO 11
const C_BASE 12
const C_RAD 13
const C_2ND 14
const C_PD 15
const C_STK 16
const C_NEW 24
const C_CDEC 25
const C_CRES 26
const CE9 1000000000
const CPI9 3141592654
const CLN2 693147181
const CLN10 2302585093
static CHIST 768
static CUNIT 656
static CTMP 96
static CK1 8

fn calc_init win:i64
  for k 0 28
    as_set(win, k, 0)
  end
  as_set(win, C_FRESH, 1)
  as_set(win, C_BASE, 1)
  as_set(win, C_FROM, 2)
  as_set(win, C_TO, 5)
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
  if op == 5
    ret 38
  end
  if op == 6
    ret 124
  end
  if op == 7
    ret 94
  end
  if op == 8
    ret 60
  end
  if op == 9
    ret 62
  end
  if op == 10
    ret 37
  end
  if op == 11
    ret 94
  end
  ret 47
endfn

fn calc_hist_add win:i64 a:i64 op:i64 b:i64 r:i64
  h = static CHIST
  n = as_get(win, C_HN)
  base = n % 8 * 96
  t = slice h base 96
  p = calc_show(win, a, t, 1)
  t[p] = 32
  t[p + 1] = calc_opch(op)
  t[p + 2] = 32
  p += 3
  rest = 95 - p
  u = slice t p rest
  p += calc_show(win, b, u, 1)
  t[p] = 32
  t[p + 1] = 61
  t[p + 2] = 32
  p += 3
  rest = 95 - p
  u = slice t p rest
  p += calc_show(win, r, u, 1)
  t[95] = p
  as_set(win, C_HN, n + 1)
endfn

; a op b in the mode of the window
fn calc_apply2 win:i64 a:i64 op:i64 b:i64 -> i64
  if as_get(win, C_MODE) == 2
    ret calc_papply(win, a, op, b)
  end
  if op == 10
    if b == 0
      as_set(win, C_ERR, 2)
      ret 0
    end
    ret a % b
  end
  if op == 11
    ret calc_pow(win, a, b)
  end
  ret calc_apply(win, a, op, b)
endfn

fn calc_eval win:i64
  op = as_get(win, C_OP)
  a = as_get(win, C_ACC)
  b = as_get(win, C_ENT)
  r = calc_apply2(win, a, op, b)
  if as_get(win, C_ERR) == 0
    calc_hist_add(win, a, op, b, r)
  end
  as_set(win, C_ACC, r)
  as_set(win, C_ENT, r)
endfn

fn calc_digit win:i64 d:i64
  if as_get(win, C_FRESH) + as_get(win, C_NEW) != 0
    as_set(win, C_ENT, 0)
    as_set(win, C_DOT, 0)
    as_set(win, C_NDEC, 0)
    as_set(win, C_FRESH, 0)
    as_set(win, C_NEW, 0)
  end
  if as_get(win, C_MODE) == 2
    calc_pdigit(win, d)
    ret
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
  as_set(win, C_NEW, 0)
endfn

fn calc_press win:i64 c:i64
  if as_get(win, C_ERR) != 0
    if c != 99
      if c < 340
        ret
      end
    end
  end
  if c >= 300
    calc_panel(win, c)
    ret
  end
  mode = as_get(win, C_MODE)
  if mode == 2
    if c >= 65
      if c <= 70
        calc_digit(win, c - 55)
        ret
      end
    end
    if c == 46
      ret
    end
    if c == 37
      calc_oper(win, 10)
      ret
    end
    if c == 38
      calc_oper(win, 5)
      ret
    end
    if c == 124
      calc_oper(win, 6)
      ret
    end
    if c == 94
      calc_oper(win, 7)
      ret
    end
  end
  if c == 40
    calc_open(win)
    ret
  end
  if c == 41
    calc_close(win)
    ret
  end
  if mode == 1
    if c == 94
      calc_oper(win, 11)
      ret
    end
    if c == 33
      calc_sci(win, 16)
      ret
    end
    if c == 114
      calc_sci(win, 13)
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
    if as_get(win, C_FRESH) + as_get(win, C_NEW) != 0
      as_set(win, C_ENT, 0)
      as_set(win, C_NDEC, 0)
      as_set(win, C_FRESH, 0)
      as_set(win, C_NEW, 0)
    end
    as_set(win, C_DOT, 1)
    ret
  end
  if c == 99
    for k 0 7
      as_set(win, k, 0)
    end
    as_set(win, C_FRESH, 1)
    as_set(win, C_NEW, 0)
    as_set(win, C_PD, 0)
    as_set(win, C_2ND, 0)
    ret
  end
  if c == 98
    if as_get(win, C_FRESH) + as_get(win, C_NEW) == 0
      e = as_get(win, C_ENT)
      if mode == 2
        b = calc_base(win)
        if b == 10
          e = e / 10
        else
          e = udiv(e, b)
        end
        as_set(win, C_ENT, e)
        ret
      end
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
    while as_get(win, C_PD) > 0
      calc_close(win)
    end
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
  if mods & 4 != 0
    if c | 32 == 118
      ; what was copied is typed in, as far as it is a sum
      cb = static CLIP
      m = imin(clip_len(), 100)
      for i 0 m
        if cb[i] > 32
          if cb[i] < 127
            calc_key(win, cb[i], 0)
          end
        end
      end
      ret
    end
    if c == 99
      if as_get(win, C_ERR) == 0
        d = static LNP
        n = calc_show(win, as_get(win, C_ENT), d, 0)
        e = slice d 0 n
        clip_set(e)
      end
      ret
    end
  end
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
  if mods & 4 != 0
    if c >= 49
      if c <= 52
        calc_press(win, 291 + c)
      end
    end
    ret
  end
  if as_get(win, C_MODE) == 2
    if c >= 97
      if c <= 102
        calc_press(win, c - 32)
        ret
      end
    end
  end
  if c >= 300
    ret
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

; ---------------------------------------------------------------- the window, on Lattice (apps/frame.p)
; parts: 1 the display, 2 the modes, 3 what stands beside it, CF_KEY + code a key of the keypad, CF_SIDE + code one of the keys beside it
const CF_KEY 512
const CF_SIDE 1024
fn calc_key_tree code:i64 kind:i64 kh:i64
  i = fm_part(CF_KEY + code, 30, 60, kh)
  el(i, EC_GROW, 1)
  el(i, EC_TAG, kind)
endfn
fn calc_pad_tree kh:i64
  i = el_open(EK_GRID, 5)
  el_pad(i, 0, 0, 2)
  el(i, EC_COLS, 4)
  el(i, EC_GROW, 1)
  calc_key_tree(99, 1, kh)
  calc_key_tree(98, 1, kh)
  calc_key_tree(37, 1, kh)
  calc_key_tree(47, 2, kh)
  for n 7 10
    calc_key_tree(48 + n, 0, kh)
  end
  calc_key_tree(42, 2, kh)
  for n 4 7
    calc_key_tree(48 + n, 0, kh)
  end
  calc_key_tree(45, 2, kh)
  for n 1 4
    calc_key_tree(48 + n, 0, kh)
  end
  calc_key_tree(43, 2, kh)
  calc_key_tree(110, 1, kh)
  calc_key_tree(48, 0, kh)
  calc_key_tree(46, 0, kh)
  calc_key_tree(61, 3, kh)
  el_close()
endfn
; beside the keypad: what was worked out before, more keys, the bases, or the converter
fn calc_side_tree mode:i64 kh:i64
  i = el_open(EK_COL, 6)
  gap = 4
  if mode == 3
    gap = 3
  end
  el_pad(i, 0, 0, gap)
  el(i, EC_GROW, 1)
  if mode == 0
    i = fm_part(3, 150, 260, 300)
    el(i, EC_GROW, 1)
    el(i, EC_GROWY, 1)
    el_close()
    ret
  end
  i = fm_part(3, 150, 260, 128)
  el(i, EC_GROW, 1)
  i = el_open(EK_GRID, 7)
  el_pad(i, 0, 0, 2)
  el(i, EC_GROW, 1)
  el(i, EC_COLS, 4)
  n = 20
  first = 300
  least = 30
  if mode == 2
    n = 19
    first = 320
  end
  if mode == 3
    el_pad(i, 0, 0, 1)
    el(i, EC_COLS, 2)
    n = 10
    first = 350
    kh = 30
    least = 70
  end
  for j 0 n
    i = fm_part(CF_SIDE + first + j, least, 60, kh)
    el(i, EC_GROW, 1)
  end
  el_close()
  if mode == 3
    for j 0 2
      i = fm_part(8 + j, 150, 260, 36)
      el(i, EC_GROW, 1)
    end
    i = fm_tool(374, 200, AT_CALC_SWAP)
    el(i, EC_GROW, 1)
  end
  el_close()
endfn
fn calc_tree win:i64 w:i64 h:i64
  mode = as_get(win, C_MODE)
  ; as far from the title bar as from the sides, where there is room; then the keys are as tall as they look best
  py = 2
  if h >= 580
    py = 6
  end
  kh = clamp((h - py * 8 - 128 - 16 - 52 - 32) / 5, 30, 62)
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 6, py, 4)
  i = el_open(EK_ROW, 254)
  el_pad(i, 0, 0, 6)
  el(i, EC_GROW, 1)
  i = el_open(EK_COL, 4)
  el_pad(i, 0, 0, 4)
  if w >= 600
    el(i, EC_MW, 368)
    el(i, EC_MAXW, 368)
  else
    el(i, EC_GROW, 1)
  end
  i = fm_part(1, 180, 368, 128)
  el(i, EC_GROW, 1)
  calc_pad_tree(kh)
  el_close()
  if w >= 600
    calc_side_tree(mode, kh)
  end
  el_close()
  i = fm_part(2, 200, 400, 36)
  el(i, EC_GROW, 1)
  el_close()
endfn
fn calc_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  mode = as_get(win, C_MODE)
  calc_tree(win, w, h - TITLEH)
  fm_solve(A_CALC, x, y + TITLEH, w, h - TITLEH)
  i = fm_at(1)
  if fm_w(i) != 0
    calc_display(win, fm_x(i), fm_y(i), fm_w(i))
  end
  i = fm_at(2)
  if fm_w(i) != 0
    segs(340, fm_x(i), fm_y(i), 4 << 32 | (fm_w(i) / 4), AT_CALC_M0 << 8 | mode)
  end
  i = fm_at(3)
  if fm_w(i) != 0
    hx = fm_x(i)
    hw = fm_w(i)
    if mode == 0
      calc_side0(win, hx, fm_y(i), hw, fm_h(i))
    end
    if mode == 1
      calc_side1(win, hx, fm_y(i), hw)
    end
    if mode == 2
      calc_side2(win, hx, fm_y(i), hw)
    end
    if mode == 3
      calc_side3(win, hx, fm_y(i), hw)
    end
  end
  for j 0 2
    i = fm_at(8 + j)
    if fm_w(i) != 0
      calc_unit(win, j, fm_x(i), fm_y(i), fm_w(i))
    end
  end
  n = el_count()
  for i 0 n
    k = el_get(i, EC_KEY)
    w2 = fm_w(i)
    if w2 != 0
      if k >= CF_KEY
        if k < CF_SIDE
          calc_k(fm_x(i), fm_y(i), w2, fm_h(i), k - CF_KEY, el_get(i, EC_TAG))
        else
          if k < 2048
            calc_sk(win, k - CF_SIDE, fm_x(i), fm_y(i), w2 << 16 | fm_h(i))
          end
        end
      end
    end
  end
  fm_draw(A_CALC, win)
endfn
fn calc_display win:i64 px:i64 y:i64 pw:i64
  ink = th_ink()
  mode = as_get(win, C_MODE)
  ; display
  edged(px, y, pw, 128, 10)
  tip_area(1, px, y, pw, 128)
  tmp = static CTMP
  op = as_get(win, C_OP)
  if op != 0
    n = calc_show(win, as_get(win, C_ACC), tmp, 1)
    tmp[n] = 32
    tmp[n + 1] = calc_opch(op)
    n2 = n + 2
    s = slice tmp 0 n2
    dsr(F_BODY, px + pw - 20, y + 12, s, th_muted())
  else
    if mode == 3
      dkr(F_BODY, px + pw - 20, y + 12, AT_CALC_U0 + calc_uidx(win, C_FROM), th_muted())
    end
  end
  pd = as_get(win, C_PD)
  if pd != 0
    for i 0 pd
      tmp[i] = 40
    end
    s = slice tmp 0 pd
    dt(F_BODY, px + 20, y + 12, s, th_muted())
  end
  err = as_get(win, C_ERR)
  if err != 0
    k = AT_CALC_OVF
    if err == 2
      k = AT_CALC_DIV0
    end
    if err == 3
      k = AT_CALC_NAN
    end
    sw = dkw(F_H2, k)
    dk(F_H2, px + pw - 20 - sw, y + 56, k, th_acc_text())
  else
    n = calc_show(win, as_get(win, C_ENT), tmp, 0)
    s = slice tmp 0 n
    f = F_TITLE
    if dtw(f, s) > pw - 40
      f = F_WORD
    end
    if dtw(f, s) > pw - 40
      f = F_H2
    end
    fy = y + 42
    if f == F_WORD
      fy = y + 48
    end
    if f == F_H2
      fy = y + 66
      ; a long binary number: the low digits stay in sight, all of it stands beside the keypad
      while dtw(f, s) > pw - 40
        n -= 1
        s = slice s 1 n
      end
    end
    dsr(f, px + pw - 20, fy, s, ink)
  end
endfn

; the last `rows` sums, newest first, from (hx, ty) down
fn calc_hlist win:i64 hx:i64 ty:i64 hw:i64 rows:i64
  hn = as_get(win, C_HN)
  ch = static CHIST
  if hn == 0
    dk(F_BODY, hx, ty + 2, AT_NOHIST, fit(hw, th_muted()))
  end
  shown = imin(hn, rows)
  for i 0 shown
    idx = hn - 1 - i
    base = idx % 8 * 96
    tl = ch[base + 95]
    t = slice ch base tl
    dtf(F_BODY, hx, ty + i * 40, t, fit(hw, th_ink()))
  end
endfn

fn calc_side0 win:i64 hx:i64 y:i64 hw:i64 h:i64
  dk(F_ROWT, hx, y, AT_HISTORY, th_ink())
  sep(hx, y + 38, hw)
  calc_hlist(win, hx, y + 52, hw, clamp((h - 52) / 40, 1, 8))
  tip_area(2, hx, y, hw, h)
endfn

; scientific: the last three sums, then twenty keys
fn calc_side1 win:i64 hx:i64 y:i64 hw:i64
  edged(hx, y, hw, 128, 10)
  calc_hlist(win, hx + 16, y + 10, hw - 32, 3)
  tip_area(2, hx, y, hw, 128)
endfn

; programmer: the number in all four bases, then the keys
fn calc_side2 win:i64 hx:i64 y:i64 hw:i64
  edged(hx, y, hw, 128, 10)
  tip_area(3, hx, y, hw, 128)
  tmp = static CTMP
  v = as_get(win, C_ENT)
  ty = y + 8
  for i 0 4
    dk(F_SMALL, hx + 14, ty, AT_CALC_P0 + i, th_muted())
    n = calc_pfmt(v, tmp, calc_basen(i))
    if n > 32
      n2 = n - 32
      s = slice tmp 0 n2
      dtf(F_SMALL, hx + 58, ty, s, fit(hw - 70, th_ink()))
      ty += 20
      s = slice tmp n2 32
      dtf(F_SMALL, hx + 58, ty, s, fit(hw - 70, th_ink()))
    else
      s = slice tmp 0 n
      dtf(F_SMALL, hx + 58, ty, s, fit(hw - 70, th_ink()))
    end
    ty += 23
  end
endfn

; converter: the answer, the ten kinds, the two units
fn calc_side3 win:i64 hx:i64 y:i64 hw:i64
  edged(hx, y, hw, 128, 10)
  tmp = static CTMP
  b = static ATB
  r = calc_conv(win, as_get(win, C_ENT))
  dec = as_get(win, C_CDEC)
  as_set(win, C_CRES, r)
  if dec < 0
    dk(F_H2, hx + 16, y + 16, AT_CALC_OVF, th_acc_text())
  else
    tmp[0] = 61
    tmp[1] = 32
    u = slice tmp 2 90
    n = 2 + calc_fmtd(r, u, dec)
    s = slice tmp 0 n
    f = F_H2
    if dtw(f, s) > hw - 32
      f = F_ROWT
    end
    dtf(f, hx + 16, y + 16, s, fit(hw - 32, th_ink()))
  end
  dk(F_BODY, hx + 16, y + 84, AT_CALC_U0 + calc_uidx(win, C_TO), fit(hw - 32, th_muted()))
endfn
fn calc_unit win:i64 j:i64 hx:i64 y:i64 hw:i64
  tmp = static CTMP
  b = static ATB
  k1 = static CK1
  k1[0] = 60
  s = slice k1 0 1
  btns(370 + j * 2, hx, y, 40, s)
  n = atext(AT_CALC_FROM + j)
  for i 0 n
    tmp[i] = b[i]
  end
  m = atext(AT_CALC_U0 + calc_uidx(win, C_FROM + j))
  for i 0 m
    tmp[n + i] = b[i]
  end
  nm = n + m
  s = slice tmp 0 nm
  dsc(F_BODY, hx + 44, y + 7, s, fit(hw - 88, th_ink()))
  k1[0] = 62
  s = slice k1 0 1
  btns(371 + j * 2, hx + hw - 40, y, 40, s)
endfn
; one thing beside the keypad by its number: a key of the scientific (300) or the programmer's mode (320), or a kind of unit (350). wh = width << 16 | height
fn calc_sk win:i64 id:i64 x:i64 y:i64 wh:i64
  b = static ATB
  if id >= 350
    c = id - 350
    w = wh >> 16
    row_bg(x, y, w, 30, sel_flag(c, as_get(win, C_CAT)))
    fm_word(F_BODY, x + 10, y + 4, AT_CALC_C0 + c, fit(w - 16, th_ink()))
    hit(id, x, y, w, 30)
    ret
  end
  kind = 1
  if id < 320
    i = id - 300
    k = AT_CALC_S0 + i
    if i == 14
      kind = 2
    end
    if i == 19
      kind = 2
    end
    if as_get(win, C_2ND) != 0
      if i == 0
        kind = 3
      end
      if i >= 4
        if i <= 6
          k = AT_CALC_S20 + i - 4
        end
      end
    end
    if i == 1
      if as_get(win, C_RAD) != 0
        k = AT_CALC_S23
      end
    end
    n = atext(k)
    s = slice b 0 n
    kind_set(kind)
    key_btn(id, x, y, wh, s)
  else
    i = id - 320
    kind = 2
    if i < 4
      kind = 1
      if i == as_get(win, C_BASE)
        kind = 3
      end
    else
      if i < 10
        kind = 0
      else
        if i < 12
          kind = 1
        end
      end
    end
    if i == 15
      kind = 1
    end
    n = atext(AT_CALC_P0 + i)
    s = slice b 0 n
    kind_set(kind)
    key_btn(id, x, y, wh, s)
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

; ---------------------------------------------------------------- brackets
fn calc_open win:i64
  pd = as_get(win, C_PD)
  if pd >= 4
    ret
  end
  as_set(win, C_STK + pd * 2, as_get(win, C_ACC))
  as_set(win, C_STK + pd * 2 + 1, as_get(win, C_OP))
  as_set(win, C_PD, pd + 1)
  as_set(win, C_OP, 0)
  as_set(win, C_FRESH, 1)
  as_set(win, C_NEW, 0)
endfn

fn calc_close win:i64
  pd = as_get(win, C_PD)
  if pd == 0
    ret
  end
  if as_get(win, C_OP) != 0
    if as_get(win, C_FRESH) == 0
      calc_eval(win)
    else
      as_set(win, C_ENT, as_get(win, C_ACC))
    end
  end
  pd -= 1
  as_set(win, C_ACC, as_get(win, C_STK + pd * 2))
  as_set(win, C_OP, as_get(win, C_STK + pd * 2 + 1))
  as_set(win, C_PD, pd)
  as_set(win, C_FRESH, 0)
  as_set(win, C_NEW, 1)
endfn

; ---------------------------------------------------------------- how a number is shown
; v in the mode of the window; hist = 1 for the history (never typing, binary as hex)
fn calc_show win:i64 v:i64 dst:buf hist:i64 -> i64
  if as_get(win, C_MODE) == 2
    b = calc_base(win)
    if hist != 0
      if b == 2
        dst[0] = 48
        dst[1] = 120
        rest = len(dst) - 2
        t = slice dst 2 rest
        ret 2 + calc_pfmt(v, t, 16)
      end
    end
    ret calc_pfmt(v, dst, b)
  end
  typing = 0
  if hist == 0
    if as_get(win, C_FRESH) + as_get(win, C_NEW) == 0
      typing = 1
    end
  end
  ret calc_fmt(v, dst, typing, as_get(win, C_DOT), as_get(win, C_NDEC))
endfn

fn calc_basen i:i64 -> i64
  if i == 0
    ret 16
  end
  if i == 1
    ret 10
  end
  if i == 2
    ret 8
  end
  ret 2
endfn

fn calc_base win:i64 -> i64
  ret calc_basen(as_get(win, C_BASE))
endfn

; a whole 64-bit number in base 16, 10 (signed), 8 or 2
fn calc_pfmt v:i64 dst:buf base:i64 -> i64
  if base == 10
    ret uw_itoa(dst, 0, v)
  end
  sh = 4
  if base == 8
    sh = 3
  end
  if base == 2
    sh = 1
  end
  nd = (63 + sh) / sh
  n = 0
  for i 0 nd
    d = v >> ((nd - 1 - i) * sh) & (base - 1)
    if n + d != 0
      if d < 10
        dst[n] = 48 + d
      else
        dst[n] = 55 + d
      end
      n += 1
    end
  end
  if n == 0
    dst[0] = 48
    n = 1
  end
  ret n
endfn

; v with `dec` decimals, the zeros at the end left off
fn calc_fmtd v:i64 dst:buf dec:i64 -> i64
  n = 0
  a = v
  if v < 0
    dst[0] = 45
    n = 1
    a = 0 - v
  end
  p = 1
  for i 0 dec
    p = p * 10
  end
  rest = len(dst) - n
  t = slice dst n rest
  n += uw_utoa(t, 0, a / p)
  f = a % p
  if f != 0
    dst[n] = 46
    n += 1
    while f != 0
      p = p / 10
      dst[n] = 48 + f / p
      n += 1
      f = f % p
    end
  end
  ret n
endfn

; ---------------------------------------------------------------- programmer
fn calc_pdigit win:i64 d:i64
  b = calc_base(win)
  if d >= b
    ret
  end
  e = as_get(win, C_ENT)
  if b == 10
    if e < 0
      ret
    end
    if e > (0x7fffffffffffffff - d) / 10
      ret
    end
    e = e * 10 + d
  else
    sh = 4
    if b == 8
      sh = 3
    end
    if b == 2
      sh = 1
    end
    if e >> (64 - sh) != 0
      ret
    end
    e = e << sh | d
  end
  as_set(win, C_ENT, e)
endfn

fn calc_papply win:i64 a:i64 op:i64 b:i64 -> i64
  if op == 1
    ret a + b
  end
  if op == 2
    ret a - b
  end
  if op == 3
    ret a * b
  end
  if op == 5
    ret a & b
  end
  if op == 6
    ret a | b
  end
  if op == 7
    ret a ^ b
  end
  if op == 8
    ret a << (b & 63)
  end
  if op == 9
    ret a >> (b & 63)
  end
  if b == 0
    as_set(win, C_ERR, 2)
    ret 0
  end
  ; the one division that overflows
  if b == 0 - 1
    if op == 4
      ret 0 - a
    end
    ret 0
  end
  if op == 4
    ret a / b
  end
  ret a % b
endfn

fn calc_prg win:i64 i:i64
  if i < 4
    as_set(win, C_BASE, i)
    ret
  end
  if i < 10
    calc_digit(win, i + 6)
    ret
  end
  if i == 10
    calc_open(win)
    ret
  end
  if i == 11
    calc_close(win)
    ret
  end
  if i == 15
    as_set(win, C_ENT, 0 - as_get(win, C_ENT) - 1)
    as_set(win, C_FRESH, 0)
    as_set(win, C_NEW, 1)
    ret
  end
  if i < 15
    calc_oper(win, i - 7)
    ret
  end
  if i < 19
    calc_oper(win, i - 8)
  end
endfn

; ---------------------------------------------------------------- the keys beside the keypad
fn calc_panel win:i64 c:i64
  mode = as_get(win, C_MODE)
  if c >= 340
    if c < 344
      if c - 340 != mode
        for k 0 7
          as_set(win, k, 0)
        end
        as_set(win, C_FRESH, 1)
        as_set(win, C_NEW, 0)
        as_set(win, C_PD, 0)
        as_set(win, C_2ND, 0)
        as_set(win, C_MODE, c - 340)
      end
      ret
    end
  end
  if c >= 350
    if c < 360
      as_set(win, C_CAT, c - 350)
      as_set(win, C_FROM, 0)
      as_set(win, C_TO, 1)
      ret
    end
  end
  if c >= 370
    if c < 374
      j = (c - 370) / 2
      n = calc_ucount(as_get(win, C_CAT))
      v = as_get(win, C_FROM + j)
      if c % 2 == 0
        v = (v + n - 1) % n
      else
        v = (v + 1) % n
      end
      as_set(win, C_FROM + j, v)
      ret
    end
  end
  if c == 374
    v = as_get(win, C_FROM)
    as_set(win, C_FROM, as_get(win, C_TO))
    as_set(win, C_TO, v)
    ret
  end
  if c < 320
    if mode == 1
      calc_sci(win, c - 300)
    end
    ret
  end
  if c < 340
    if mode == 2
      calc_prg(win, c - 320)
    end
  end
endfn

; ---------------------------------------------------------------- scientific
fn calc_sci win:i64 i:i64
  if i == 0
    as_set(win, C_2ND, 1 - as_get(win, C_2ND))
    ret
  end
  if i == 1
    as_set(win, C_RAD, 1 - as_get(win, C_RAD))
    ret
  end
  if i == 2
    calc_open(win)
    ret
  end
  if i == 3
    calc_close(win)
    ret
  end
  if i == 14
    calc_oper(win, 11)
    ret
  end
  if i == 19
    calc_oper(win, 10)
    ret
  end
  r = calc_un(win, i, as_get(win, C_ENT))
  if r > 99999999999999
    as_set(win, C_ERR, 1)
  end
  if r < 0 - 99999999999999
    as_set(win, C_ERR, 1)
  end
  if as_get(win, C_ERR) != 0
    r = 0
  end
  as_set(win, C_ENT, r)
  as_set(win, C_FRESH, 0)
  as_set(win, C_NEW, 1)
  as_set(win, C_2ND, 0)
endfn

; one-number functions, by the place of their key
fn calc_un win:i64 i:i64 e:i64 -> i64
  inv = as_get(win, C_2ND)
  if i >= 4
    if i <= 6
      if inv != 0
        ret calc_atrig(win, i - 4, e)
      end
      ret calc_trig(win, i - 4, e)
    end
  end
  if i == 7
    ret 31416
  end
  if i == 8
    ret calc_r4(calc_ln9(win, e))
  end
  if i == 9
    l = calc_ln9(win, e)
    ; ln / ln 10, in two steps to stay inside 64 bits
    sg = 1
    if l < 0
      sg = 0 - 1
      l = 0 - l
    end
    q = l / CLN10 * CE9 + l % CLN10 * CE9 / CLN10
    ret calc_r4(q) * sg
  end
  if i == 10
    if e > 400000
      as_set(win, C_ERR, 1)
      ret 0
    end
    if e < 0 - 400000
      ret 0
    end
    ret calc_exp4(win, e * 100000)
  end
  if i == 11
    ret 27183
  end
  if i == 12
    ret calc_apply(win, e, 3, e)
  end
  if i == 13
    if e < 0
      as_set(win, C_ERR, 3)
      ret 0
    end
    ret calc_isqrt(e * CS)
  end
  if i == 15
    ret calc_apply(win, CS, 4, e)
  end
  if i == 16
    if e < 0
      as_set(win, C_ERR, 3)
      ret 0
    end
    if e % CS != 0
      as_set(win, C_ERR, 3)
      ret 0
    end
    if e > 16 * CS
      as_set(win, C_ERR, 1)
      ret 0
    end
    r = 1
    top = e / CS + 1
    for k 2 top
      r = r * k
    end
    ret r * CS
  end
  if i == 17
    if e < 0
      ret 0 - e
    end
    ret e
  end
  if i == 18
    if e > 200000
      as_set(win, C_ERR, 1)
      ret 0
    end
    if e < 0 - 200000
      ret 0
    end
    ret calc_exp4(win, e * CLN10 / CS)
  end
  ret e
endfn

; 10^9-scaled to the 4 decimals of the display, rounded
fn calc_r4 v:i64 -> i64
  if v < 0
    ret 0 - (50000 - v) / 100000
  end
  ret (v + 50000) / 100000
endfn

fn calc_isqrt n:i64 -> i64
  if n < 2
    ret n
  end
  x = n
  y = (x + 1) / 2
  while y < x
    x = y
    y = (x + n / x) / 2
  end
  ret x
endfn

; sine of x (0 to 2 pi, scaled 10^9), scaled 10^9
fn calc_sin9 x:i64 -> i64
  sg = 1
  if x > CPI9
    x -= CPI9
    sg = 0 - 1
  end
  if x > CPI9 / 2
    x = CPI9 - x
  end
  t = x
  s = x
  for k 1 13
    t = 0 - t * x / CE9 * x / CE9 / (2 * k * (2 * k + 1))
    s += t
  end
  ret s * sg
endfn

; the angle typed, as radians scaled 10^9 in 0 to 2 pi
fn calc_ang9 win:i64 v:i64 -> i64
  two = CPI9 * 2
  if as_get(win, C_RAD) != 0
    if v > 1000000000000
      as_set(win, C_ERR, 1)
      ret 0
    end
    if v < 0 - 1000000000000
      as_set(win, C_ERR, 1)
      ret 0
    end
    x = v * 100000 % two
    if x < 0
      x += two
    end
    ret x
  end
  d = v % 3600000
  if d < 0
    d += 3600000
  end
  ret d * 1745329252 / 1000000
endfn

; which: 0 sin, 1 cos, 2 tan
fn calc_trig win:i64 which:i64 v:i64 -> i64
  x = calc_ang9(win, v)
  s = calc_sin9(x)
  c = calc_sin9((x + CPI9 / 2) % (CPI9 * 2))
  if which == 0
    ret calc_r4(s)
  end
  if which == 1
    ret calc_r4(c)
  end
  a = c
  if a < 0
    a = 0 - a
  end
  if a < 100
    as_set(win, C_ERR, 3)
    ret 0
  end
  ret calc_r4(s * CE9 / c)
endfn

; arc tangent of y (0 and up, scaled 10^9), radians scaled 10^9
fn calc_atan9 y:i64 -> i64
  if y > CE9
    ret CPI9 / 2 - calc_atan9(CE9 * CE9 / y)
  end
  ; halve the angle twice, then the series runs on a small number
  for k 0 2
    y2 = y * y / CE9
    sq = calc_isqrt((CE9 + y2) * CE9)
    y = y * CE9 / (CE9 + sq)
  end
  y2 = y * y / CE9
  t = y
  s = y
  for k 1 14
    t = 0 - t * y2 / CE9
    s += t / (2 * k + 1)
  end
  ret s * 4
endfn

; which: 0 asin, 1 acos, 2 atan; the answer in degrees or radians, 4 decimals
fn calc_atrig win:i64 which:i64 v:i64 -> i64
  sg = 1
  a = v
  if a < 0
    a = 0 - a
    sg = 0 - 1
  end
  r = 0
  if which == 2
    if a > 10000
      r = CPI9 / 2 - calc_atan9(10000000000000 / a)
    else
      r = calc_atan9(a * 100000)
    end
  else
    if a > 10000
      as_set(win, C_ERR, 3)
      ret 0
    end
    if a == 10000
      r = CPI9 / 2
    else
      x = a * 100000
      c = calc_isqrt((CE9 - x * x / CE9) * CE9)
      r = calc_atan9(x * CE9 / c)
    end
  end
  r = r * sg
  if which == 1
    r = CPI9 / 2 - r
  end
  if as_get(win, C_RAD) != 0
    ret calc_r4(r)
  end
  ; radians to degrees: * 180 / pi
  sg = 1
  if r < 0
    r = 0 - r
    sg = 0 - 1
  end
  ret calc_r4(r * 572957795 / 10000000) * sg
endfn

; natural logarithm of v (4 decimals), scaled 10^9
fn calc_ln9 win:i64 v:i64 -> i64
  if v <= 0
    as_set(win, C_ERR, 3)
    ret 0
  end
  ; v = m * 2^k with m from 1 up to 2 (scaled 10^8)
  m = v * CS
  k = 0
  while m >= 200000000
    m = (m + 1) / 2
    k += 1
  end
  while m < 100000000
    m = m * 2
    k -= 1
  end
  m = m * 10
  ; ln m = 2 atanh((m - 1) / (m + 1))
  z = (m - CE9) * CE9 / (m + CE9)
  z2 = z * z / CE9
  t = z
  s = z
  for j 1 14
    t = t * z2 / CE9
    s += t / (2 * j + 1)
  end
  ret s * 2 + k * CLN2
endfn

; e^x for x scaled 10^9 (about -11 to 33), 4 decimals
fn calc_exp4 win:i64 x:i64 -> i64
  if x > 32300000000
    as_set(win, C_ERR, 1)
    ret 0
  end
  if x < 0 - 11000000000
    ret 0
  end
  k = x / CLN2
  r = x - k * CLN2
  if r < 0
    r += CLN2
    k -= 1
  end
  t = CE9
  s = CE9
  for j 1 20
    t = t * r / CE9 / j
    s += t
  end
  if k < 0
    s = s >> (0 - k)
    ret calc_r4(s)
  end
  while k > 0
    if s >= 2000000000000000000
      break
    end
    s = s * 2
    k -= 1
  end
  s = (s + 50000) / 100000
  while k > 0
    if s > 99999999999999
      as_set(win, C_ERR, 1)
      ret 0
    end
    s = s * 2
    k -= 1
  end
  ret s
endfn

; a to the power b: whole powers by multiplying, the others as e^(b ln a)
fn calc_pow win:i64 a:i64 b:i64 -> i64
  if b % CS == 0
    n = b / CS
    if n < 0
      n = 0 - n
    end
    if n <= 64
      r = CS
      for k 0 n
        r = calc_apply(win, r, 3, a)
        if as_get(win, C_ERR) != 0
          ret 0
        end
      end
      if b < 0
        r = calc_apply(win, CS, 4, r)
      end
      ret r
    end
  end
  if a == 0
    if b > 0
      ret 0
    end
  end
  l = calc_ln9(win, a)
  if as_get(win, C_ERR) != 0
    ret 0
  end
  if b > 100000000
    as_set(win, C_ERR, 1)
    ret 0
  end
  if b < 0 - 100000000
    as_set(win, C_ERR, 1)
    ret 0
  end
  ret calc_exp4(win, l * b / CS)
endfn

; ---------------------------------------------------------------- converter
; a unit is mantissa * 10^exponent of the first-named unit of its kind: metre, gram, square metre, millilitre, metre a second,
; second, byte, joule, pascal. Temperature goes its own way. Places 70 to 80 hold where each kind starts.
fn calc_u i:i64 m:i64 e:i64
  t = static CUNIT
  t.u64[i] = m << 5 | (e + 16)
endfn

fn calc_units
  t = static CUNIT
  if t.u64[2] != 0
    ret
  end
  calc_u(0, 1, -3)
  calc_u(1, 1, -2)
  calc_u(2, 1, 0)
  calc_u(3, 1, 3)
  calc_u(4, 254, -4)
  calc_u(5, 3048, -4)
  calc_u(6, 9144, -4)
  calc_u(7, 1609344, -3)
  calc_u(8, 1852, 0)
  calc_u(9, 1, -3)
  calc_u(10, 1, 0)
  calc_u(11, 1, 3)
  calc_u(12, 1, 6)
  calc_u(13, 2834952313, -8)
  calc_u(14, 45359237, -5)
  calc_u(15, 635029318, -5)
  calc_u(16, 1, 0)
  calc_u(17, 1, 0)
  calc_u(18, 1, 0)
  calc_u(19, 1, -4)
  calc_u(20, 1, 0)
  calc_u(21, 1, 4)
  calc_u(22, 1, 6)
  calc_u(23, 64516, -8)
  calc_u(24, 9290304, -8)
  calc_u(25, 4046856422, -6)
  calc_u(26, 2589988110, -3)
  calc_u(27, 1, 0)
  calc_u(28, 1, 3)
  calc_u(29, 1, 6)
  calc_u(30, 492892159, -8)
  calc_u(31, 147867648, -7)
  calc_u(32, 2365882365, -7)
  calc_u(33, 473176473, -6)
  calc_u(34, 56826125, -5)
  calc_u(35, 3785411784, -6)
  calc_u(36, 454609, -2)
  calc_u(37, 1, 0)
  calc_u(38, 277777778, -9)
  calc_u(39, 44704, -5)
  calc_u(40, 514444444, -9)
  calc_u(41, 3048, -4)
  calc_u(42, 1, -3)
  calc_u(43, 1, 0)
  calc_u(44, 6, 1)
  calc_u(45, 36, 2)
  calc_u(46, 864, 2)
  calc_u(47, 6048, 2)
  calc_u(48, 315576, 2)
  calc_u(49, 125, -3)
  calc_u(50, 1, 0)
  calc_u(51, 1, 3)
  calc_u(52, 1, 6)
  calc_u(53, 1, 9)
  calc_u(54, 1, 12)
  calc_u(55, 1024, 0)
  calc_u(56, 1048576, 0)
  calc_u(57, 1073741824, 0)
  calc_u(58, 1, 0)
  calc_u(59, 1, 3)
  calc_u(60, 4184, -3)
  calc_u(61, 4184, 0)
  calc_u(62, 36, 2)
  calc_u(63, 36, 5)
  calc_u(64, 1, 0)
  calc_u(65, 1, 3)
  calc_u(66, 1, 5)
  calc_u(67, 689475729, -5)
  calc_u(68, 101325, 0)
  calc_u(69, 133322387, -6)
  calc_u(70, 0, 0)
  calc_u(71, 9, 0)
  calc_u(72, 16, 0)
  calc_u(73, 19, 0)
  calc_u(74, 27, 0)
  calc_u(75, 37, 0)
  calc_u(76, 42, 0)
  calc_u(77, 49, 0)
  calc_u(78, 58, 0)
  calc_u(79, 64, 0)
  calc_u(80, 70, 0)
endfn

fn calc_ustart c:i64 -> i64
  calc_units()
  t = static CUNIT
  ret t.u64[70 + c] >> 5
endfn

fn calc_ucount c:i64 -> i64
  ret calc_ustart(c + 1) - calc_ustart(c)
endfn

; the place in the whole table of the unit in cell `cell` (C_FROM or C_TO)
fn calc_uidx win:i64 cell:i64 -> i64
  c = as_get(win, C_CAT)
  ret calc_ustart(c) + as_get(win, cell) % calc_ucount(c)
endfn

; a * b / c without leaving 64 bits on the way; -1 when the answer does not fit
fn calc_muldiv a:i64 b:i64 c:i64 -> i64
  q = 0
  r = 0
  for i 0 64
    if q > 4000000000000000000
      ret 0 - 1
    end
    q = q * 2
    r = r * 2
    if a >> (63 - i) & 1 != 0
      r += b
    end
    q += r / c
    r = r % c
  end
  ret q
endfn

; a * b / c * 10^d; -1 when it does not fit
fn calc_scale a:i64 b:i64 c:i64 d:i64 -> i64
  for k 0 8
    if d < 0
      c = c * 10
      d += 1
    end
    if d > 0
      b = b * 10
      d -= 1
    end
  end
  q = calc_muldiv(a, b, c)
  if q < 0
    ret q
  end
  while d > 0
    if q > 900000000000000000
      ret 0 - 1
    end
    q = q * 10
    d -= 1
  end
  while d < 0
    q = q / 10
    d += 1
  end
  ret q
endfn

; the number typed (4 decimals) in the other unit; C_CDEC = how many decimals the answer carries, -1 when it is too big
fn calc_conv win:i64 v:i64 -> i64
  fi = calc_uidx(win, C_FROM)
  ti = calc_uidx(win, C_TO)
  as_set(win, C_CDEC, 4)
  if as_get(win, C_CAT) == 2
    f = fi - calc_ustart(2)
    g = ti - calc_ustart(2)
    k = v
    if f == 0
      k = v + 2731500
    end
    if f == 1
      k = (v + 4596700) * 5 / 9
    end
    if g == 0
      ret k - 2731500
    end
    if g == 1
      ret k * 9 / 5 - 4596700
    end
    ret k
  end
  t = static CUNIT
  pf = t.u64[fi]
  pt = t.u64[ti]
  d = (pf & 31) - (pt & 31)
  sg = 1
  a = v
  if a < 0
    a = 0 - a
    sg = 0 - 1
  end
  as_set(win, C_CDEC, 8)
  r = calc_scale(a, pf >> 5, pt >> 5, d + 4)
  if r < 0
    as_set(win, C_CDEC, 4)
    r = calc_scale(a, pf >> 5, pt >> 5, d)
  end
  if r < 0
    as_set(win, C_CDEC, 0 - 1)
    ret 0
  end
  ret r * sg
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
  ctx_ctrl(AT_CX_COPY, 57, 99, 0)
  ctx_put(AT_CX_CLEAR, 81, CT_KEY << 32 | 27, 0)
  ctx_show(win)
endfn

; what is there again when it is opened the next time (apps/keep.p): the number, the sum it stands in, the history
fn calc_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  h = static CHIST
  kp_cells(win, 0, 27)
  kp_sparse(h, 96)
endfn
