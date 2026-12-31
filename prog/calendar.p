; prog/calendar.p: the Calendar (apps/calendar.p) as a program of its own
fn app_init win:i64
  cal_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  cal_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  cal_click(win, hit)
endfn

fn app_draw win:i64 w:i64 h:i64
  cal_draw(win, 0, 0, w, h)
endfn

fn app_right win:i64 hit:i64
  cal_right(win, hit)
endfn
