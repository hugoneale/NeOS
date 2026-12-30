; pkg/clock: Clock. Every name here starts with clk_ (functions) or CLK_ (constants, statics, strings): tools/genapps.py checks it.
; State lives in the window's cells (as_get, as_set: 128 for each window) or in statics of its own.
const CLK_COUNT 0

fn clk_init win:i64
  as_set(win, CLK_COUNT, 0)
endfn

fn clk_draw win:i64 x:i64 y:i64 w:i64 h:i64
  dk(F_H2, x + 32, y + 28, AT_CLK_HELLO, th_ink())
  dk(F_BODY, x + 32, y + 76, AT_CLK_HINT, th_muted())
  nw = dnum(F_H1, x + 32, y + 112, as_get(win, CLK_COUNT), th_ink())
  btn(1, x + 32, y + 176, 120, AT_CLK_MORE)
endfn

fn clk_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    as_set(win, CLK_COUNT, as_get(win, CLK_COUNT) + 1)
  end
endfn

fn clk_key win:i64 c:i64 mods:i64
  if c == 13
    as_set(win, CLK_COUNT, as_get(win, CLK_COUNT) + 1)
  end
endfn
