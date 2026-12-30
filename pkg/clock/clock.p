; pkg/clock: the time of day, and a stopwatch that keeps its last six laps.
; Every name here starts with clk_ (functions) or CLK_ (constants, statics, strings): tools/genapps.py checks it.
; State lives in the window's cells (as_get, as_set: 128 for each window).
const CLK_RUN 0      ; 1 while the stopwatch runs
const CLK_T0 1       ; the tick it was last started at
const CLK_ACC 2      ; ticks counted before that (30 a second)
const CLK_NLAP 3
const CLK_LAP 4      ; 4 to 9: the laps, newest first
const CLK_LAPS 6
static CLK_B 32

fn clk_init win:i64
  for k 0 12
    as_set(win, k, 0)
  end
endfn

; ticks the stopwatch has counted
fn clk_ticks win:i64 -> i64
  t = as_get(win, CLK_ACC)
  if as_get(win, CLK_RUN) != 0
    t += gget(G_TICK) - as_get(win, CLK_T0)
  end
  ret t
endfn

; t ticks as "02:34.5" into CLK_B; returns the length
fn clk_fmt t:i64 -> i64
  b = static CLK_B
  s = t / 30
  m = s / 60
  n = 0
  if m < 10
    b[0] = 48
    n = 1
  end
  n = uw_itoa(b, n, m)
  b[n] = 58
  b[n + 1] = 48 + s % 60 / 10
  b[n + 2] = 48 + s % 10
  b[n + 3] = 46
  b[n + 4] = 48 + t % 30 / 3
  ret n + 5
endfn

; the time of day into CLK_B, as the top bar shows it (Settings > Time and language); returns the length
fn clk_now -> i64
  b = static CLK_B
  v = gget(G_HM)
  if v == 0
    v = 942
  end
  v -= 1
  h = v / 100
  m = v % 100
  c24 = ss_get(S_CLOCK24)
  pm = 0
  if c24 == 0
    if h >= 12
      pm = 1
    end
    h = h % 12
    if h == 0
      h = 12
    end
  end
  n = 0
  if h < 10
    if c24 != 0
      b[0] = 48
      n = 1
    end
  end
  n = uw_itoa(b, n, h)
  b[n] = 58
  b[n + 1] = 48 + m / 10
  b[n + 2] = 48 + m % 10
  n += 3
  if c24 == 0
    b[n] = 32
    b[n + 1] = 65 + pm * 15
    b[n + 2] = 77
    n += 3
  end
  ret n
endfn

fn clk_toggle win:i64
  if as_get(win, CLK_RUN) != 0
    as_set(win, CLK_ACC, clk_ticks(win))
    as_set(win, CLK_RUN, 0)
  else
    as_set(win, CLK_T0, gget(G_TICK))
    as_set(win, CLK_RUN, 1)
  end
endfn

; while it runs: note a lap. While it stands: back to zero
fn clk_second win:i64
  if as_get(win, CLK_RUN) == 0
    clk_init(win)
    ret
  end
  for i 1 CLK_LAPS
    k = CLK_LAP + CLK_LAPS - i
    as_set(win, k, as_get(win, k - 1))
  end
  as_set(win, CLK_LAP, clk_ticks(win))
  as_set(win, CLK_NLAP, as_get(win, CLK_NLAP) + 1)
endfn

fn clk_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  b = static CLK_B
  dk(F_SMALL, x + 32, y + 56, AT_CLK_NOW, mut)
  n = clk_now()
  s = slice b 0 n
  dt(F_H1, x + 32, y + 78, s, ink)
  rrect(x + 32, y + 140, w - 64, 1, pk(0, th_line(), 256))
  dk(F_SMALL, x + 32, y + 158, AT_CLK_WATCH, mut)
  n = clk_fmt(clk_ticks(win))
  s = slice b 0 n
  dt(F_H1, x + 32, y + 180, s, ink)
  k = AT_CLK_START
  k2 = AT_CLK_RESET
  if as_get(win, CLK_RUN) != 0
    k = AT_CLK_STOP
    k2 = AT_CLK_LAP
  end
  btn(1, x + 32, y + 250, 110, k)
  btn(2, x + 154, y + 250, 110, k2)
  dk(F_SMALL, x + 32, y + 306, AT_CLK_KEYS, mut)
  ; the laps, newest first, each with its number
  nl = as_get(win, CLK_NLAP)
  lx = x + w - 200
  if nl != 0
    dk(F_SMALL, lx, y + 158, AT_CLK_LAPS, mut)
  end
  for i 0 CLK_LAPS
    if i < nl
      ly = y + 184 + i * 26
      nw = dnum(F_BODY, lx, ly, nl - i, mut)
      n = clk_fmt(as_get(win, CLK_LAP + i))
      s = slice b 0 n
      dt(F_BODY, lx + 44, ly, s, ink)
    end
  end
endfn

fn clk_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    clk_toggle(win)
  end
  if hit == 2
    clk_second(win)
  end
endfn

; Space or Enter starts and stops, L notes a lap, R sets it back
fn clk_key win:i64 c:i64 mods:i64
  if c == 32
    clk_toggle(win)
  end
  if c == 13
    clk_toggle(win)
  end
  if c == 108
    if as_get(win, CLK_RUN) != 0
      clk_second(win)
    end
  end
  if c == 114
    if as_get(win, CLK_RUN) == 0
      clk_second(win)
    end
  end
endfn

; time passes: nothing to keep, the window is drawn again and shows it
fn clk_tick win:i64
endfn
