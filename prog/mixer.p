; prog/mixer.p: the Audio Mixer (apps/mixer.p) as a program of its own
fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  mx_click(win, hit, x)
endfn

fn app_draw win:i64 w:i64 h:i64
  mx_draw(win, 0, 0, w, h)
endfn
