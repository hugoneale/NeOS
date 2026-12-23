; prog/calc.p: the Calculator (apps/calc.p) as a program of its own
fn app_init win:i64
  calc_init(1)
endfn

fn app_size -> i64
  ret (760 << 16) | 640
endfn

fn app_key c:i64 mods:i64
  calc_key(1, c, mods)
endfn

fn app_click hit:i64 x:i64 y:i64
  calc_click(1, hit, x, y)
endfn

fn app_draw w:i64 h:i64
  calc_draw(1, 0, 0, w, h)
endfn
