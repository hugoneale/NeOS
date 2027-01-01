; pkg/sheets: charts of the cells that were chosen when Chart was pressed: bars, lines, or the parts of a whole.
; Columns are series, rows are points. A first row of text names the series; a first column of text names the points.
table SPS_ATAN 0 3 5 8 10 13 15 18 20 23 25 28 30 33 35 38 40 42 45 47 49 52 54 56 58 61 63 65 67 69 71 74 76 78 80 82 84 85 87 89 91 93 95 96 98 100 102 103 105 106 108 110 111 113 114 116 117 119 120 121 123 124 125 127 128
table SPS_CCOL 0x1f66c8 0xc8102e 0x1f7a40 0xd9620f 0x7b3fc4 0x12807a 0xb58900 0xc2338b 0x5f6368 0x1b3a8a 0x7a4a2a 0xe53935
static SPS_CH 512
; SPS_CH as numbers: 0 first row of points, 1 points, 2 first series column, 3 series, 4 column of names or -1, 5 row of names or -1,
; 6 lowest, 7 highest, 8 step, 16.. where the parts of the whole end
fn sps_chg k:i64 -> i64
  c = static SPS_CH
  ret c.u64[k]
endfn

fn sps_chs k:i64 v:i64
  c = static SPS_CH
  c.u64[k] = v
endfn

fn sps_isnum cell:i64 -> i64
  k = sps_kind(cell)
  if k == SPS_K_NUM
    ret 1
  end
  if k == SPS_K_FORM
    ret 1
  end
  ret 0
endfn

; value of series s at point p
fn sps_chv s:i64 p:i64 -> i64
  cell = (sps_chg(0) + p) * SPS_COLS + sps_chg(2) + s
  if sps_isnum(cell) == 0
    ret 0
  end
  ret sps_c(cell, 1)
endfn

; find the series, points and names in the chosen block; 0 when it holds no numbers
fn sps_chart_read -> i64
  r = sps_g(SPS_CHR)
  r0 = r & 65535
  c0 = (r >> 16) & 65535
  r1 = imin(((r >> 32) & 65535) + 1, sps_g(SPS_USEDR))
  c1 = imin(((r >> 48) & 65535) + 1, sps_g(SPS_USEDC))
  if r1 <= r0
    ret 0
  end
  if c1 <= c0
    ret 0
  end
  namec = 0 - 1
  namer = 0 - 1
  ; names of the points: a first column with text below the first row
  if c1 - c0 > 1
    probe = imin(r0 + 1, r1 - 1) * SPS_COLS + c0
    if sps_kind(probe) == SPS_K_TEXT
      namec = c0
      c0 += 1
    end
  end
  ; names of the series: a first row with text
  if r1 - r0 > 1
    if sps_kind(r0 * SPS_COLS + c0) == SPS_K_TEXT
      namer = r0
      r0 += 1
    end
  end
  sps_chs(0, r0)
  sps_chs(1, imin(r1 - r0, 60))
  sps_chs(2, c0)
  sps_chs(3, imin(c1 - c0, 6))
  sps_chs(4, namec)
  sps_chs(5, namer)
  lo = 0
  hi = 0
  any = 0
  ns = sps_chg(3)
  np = sps_chg(1)
  for s 0 ns
    for p 0 np
      if sps_isnum((r0 + p) * SPS_COLS + c0 + s) != 0
        v = sps_chv(s, p)
        any = 1
        if v < lo
          lo = v
        end
        if v > hi
          hi = v
        end
      end
    end
  end
  if any == 0
    ret 0
  end
  if hi == lo
    hi = lo + SPS_ONE
  end
  ; steps of 1, 2 or 5 times a power of ten, about five of them
  step = 1
  loop
    if (hi - lo) / step <= 5
      break
    end
    if (hi - lo) / (step * 2) <= 5
      step = step * 2
      break
    end
    if (hi - lo) / (step * 5) <= 5
      step = step * 5
      break
    end
    step = step * 10
  end
  if lo < 0
    lo = 0 - ((0 - lo + step - 1) / step * step)
  end
  hi = (hi + step - 1) / step * step
  sps_chs(6, lo)
  sps_chs(7, hi)
  sps_chs(8, step)
  ret 1
endfn

; where value v stands between the foot (y + h) and the top (y) of the plot
fn sps_chy v:i64 y:i64 h:i64 -> i64
  lo = sps_chg(6)
  hi = sps_chg(7)
  ; divided first: the values may be too large to multiply by a height
  d = (hi - lo) / 4096
  if d == 0
    ret y + h - (v - lo) * h / (hi - lo)
  end
  ret y + h - ((v - lo) / d) * h / 4096
endfn

; the scale at the left and its lines across
fn sps_chart_scale x:i64 y:i64 w:i64 h:i64
  b = static SPS_B
  lo = sps_chg(6)
  hi = sps_chg(7)
  step = sps_chg(8)
  v = lo
  loop
    if v > hi
      break
    end
    ly = sps_chy(v, y, h)
    p = pk(0, 0xd9d4d6, 256)
    if v == 0
      p = pk(0, 0x8a8588, 256)
    end
    rrect(x, ly, w, 1, p)
    s = slice b 0 64
    n = sps_fmt(v, 0, s)
    s = slice b 0 n
    dsr(F_SMALL, x - 6, ly - 8, s, th_muted())
    v += step
  end
endfn

; the names of the series (or, for the parts of a whole, of the points) with their colours, under the plot
fn sps_chart_names x:i64 y:i64 w:i64 pie:i64
  b = static SPS_B
  n = sps_chg(3)
  if pie != 0
    n = imin(sps_chg(1), 12)
  end
  tx = x
  for i 0 n
    cell = 0 - 1
    if pie != 0
      if sps_chg(4) >= 0
        cell = (sps_chg(0) + i) * SPS_COLS + sps_chg(4)
      end
    else
      if sps_chg(5) >= 0
        cell = sps_chg(5) * SPS_COLS + sps_chg(2) + i
      end
    end
    t = slice b 0 64
    m = 0
    if cell >= 0
      m = imin(sps_shown(cell, t), 16)
    end
    if m == 0
      ; no name: the column's letter, or the point's number
      if pie != 0
        m = sps_digits(b, 0, i + 1, 0)
      else
        b[0] = 65 + sps_chg(2) + i
        m = 1
      end
    end
    s = slice b 0 m
    tw = dtw(F_SMALL, s)
    if tx + tw + 22 < x + w
      rrect(tx, y + 4, 10, 10, pk(3, SPS_CCOL(i % 12), 256))
      dt(F_SMALL, tx + 14, y, s, th_ink())
      tx += tw + 30
    end
  end
endfn

fn sps_chart_bars x:i64 y:i64 w:i64 h:i64
  b = static SPS_B
  ns = sps_chg(3)
  np = sps_chg(1)
  zero = sps_chy(0, y, h)
  gw = w / np
  bw = imax((gw * 7 / 10) / ns, 1)
  for p 0 np
    for s 0 ns
      v = sps_chv(s, p)
      vy = sps_chy(v, y, h)
      bx = x + p * gw + (gw - bw * ns) / 2 + s * bw
      if v >= 0
        rrect(bx, vy, imax(bw - 1, 1), imax(zero - vy, 1), pk(2, SPS_CCOL(s), 256))
      else
        rrect(bx, zero, imax(bw - 1, 1), imax(vy - zero, 1), pk(2, SPS_CCOL(s), 256))
      end
    end
    ; the point's name under its bars, when there is room
    if sps_chg(4) >= 0
      if gw >= 34
        t = slice b 0 64
        m = imin(sps_shown((sps_chg(0) + p) * SPS_COLS + sps_chg(4), t), 12)
        t = slice b 0 m
        dsc(F_SMALL, x + p * gw, y + h + 4, t, fit(gw, th_muted()))
      end
    end
  end
endfn

fn sps_chart_lines x:i64 y:i64 w:i64 h:i64
  b = static SPS_B
  ns = sps_chg(3)
  np = sps_chg(1)
  gw = w * 1024 / imax(np - 1, 1)
  for s 0 ns
    ic_at(x, y, 24, SPS_CCOL(s))
    py = 0
    for p 0 np
      vy = sps_chy(sps_chv(s, p), y, h) - y
      vx = p * gw / 1024
      if p > 0
        ic_l((p - 1) * gw / 1024, py, vx, vy)
      end
      rrect(x + vx - 3, y + vy - 3, 6, 6, pk(3, SPS_CCOL(s), 256))
      py = vy
    end
  end
  if sps_chg(4) >= 0
    step = imax(np / 6, 1)
    for p 0 np
      if p % step == 0
        t = slice b 0 64
        m = imin(sps_shown((sps_chg(0) + p) * SPS_COLS + sps_chg(4), t), 10)
        t = slice b 0 m
        vx = p * gw / 1024
        dsc(F_SMALL, x + vx - 40, y + h + 4, t, fit(80, th_muted()))
      end
    end
  end
endfn

; the direction of (dx, dy) as 1024ths of a turn, clockwise from straight up
fn sps_angle dx:i64 dy:i64 -> i64
  ax = sps_abs(dx)
  ay = sps_abs(dy)
  a = 0
  if ax <= ay
    if ay > 0
      a = SPS_ATAN(ax * 64 / ay)
    end
  else
    a = 256 - SPS_ATAN(ay * 64 / ax)
  end
  if dx >= 0
    if dy < 0
      ret a
    end
    ret 512 - a
  end
  if dy >= 0
    ret 512 + a
  end
  ret 1023 - imax(a - 1, 0)
endfn

; the parts of a whole: the first series, values below nothing left out
fn sps_chart_pie cx:i64 cy:i64 rad:i64
  np = imin(sps_chg(1), 12)
  total = 0
  for p 0 np
    v = sps_chv(0, p)
    if v > 0
      total += v
    end
  end
  if total == 0
    ret
  end
  ; where each part ends, in 1024ths of the turn
  acc = 0
  sh = 0
  while (total >> sh) > 1000000000
    sh += 1
  end
  for p 0 np
    v = sps_chv(0, p)
    if v > 0
      acc += v
    end
    sps_chs(16 + p, (acc >> sh) * 1024 / (total >> sh))
  end
  sps_chs(16 + np - 1, 1024)
  yy = 0 - rad
  while yy < rad
    half = sps_isqrt(rad * rad - yy * yy)
    xx = 0 - half
    run = xx
    part = 0 - 1
    while xx <= half
      k = np - 1
      if xx < half
        a = sps_angle(xx + 1, yy + 1)
        k = 0
        while k < np - 1
          if a < sps_chg(16 + k)
            break
          end
          k += 1
        end
      end
      if k != part
        if part >= 0
          rrect(cx + run, cy + yy, xx - run, 2, pk(0, SPS_CCOL(part), 256))
        end
        part = k
        run = xx
      end
      if xx >= half
        break
      end
      xx += 2
      if xx > half
        xx = half
      end
    end
    if part >= 0
      if half > run
        rrect(cx + run, cy + yy, half - run, 2, pk(0, SPS_CCOL(part), 256))
      end
    end
    yy += 2
  end
endfn

; the chart in its card
fn sps_chart x:i64 y:i64 w:i64 h:i64
  b = static SPS_B
  sps_card(x, y, w, h)
  kind = sps_g(SPS_CHART)
  track(x + 12, y + 10, 264, 36, 9)
  if kind > 0
    if kind < 4
      seg_pill(x + 12, y + 10, x + 12 + (kind - 1) * 88, 88)
    end
  end
  for i 0 3
    on = 0
    if kind == i + 1
      on = 1
    end
    seg(41 + i, x + 12 + i * 88, y + 10, 88, ((AT_SPS_CH_BARS + i) << 1) | on)
  end
  btn(40, x + w - 92, y + 10, 80, AT_SPS_CH_CLOSE)
  if sps_chart_read() == 0
    dk(F_SMALL, x + 20, y + 80, AT_SPS_CH_NONE, th_muted())
    ret
  end
  if kind == 3
    rad = (h - 110) / 2
    sps_chart_pie(x + w / 2, y + 58 + rad, rad)
    sps_chart_names(x + 16, y + h - 28, w - 32, 1)
    ret
  end
  px = x + 70
  py = y + 62
  pw = w - 90
  ph = h - 124
  sps_chart_scale(px, py, pw, ph)
  if kind == 1
    sps_chart_bars(px, py, pw, ph)
  else
    sps_chart_lines(px + 8, py, pw - 16, ph)
  end
  sps_chart_names(x + 16, y + h - 28, w - 32, 0)
endfn
