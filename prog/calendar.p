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

fn app_leave win:i64
  kp_bye(win)
endfn

; what is there again the next time (apps/keep.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
  kp_ev(win, op, s, t)
endfn
fn kp_app win:i64
  cal_kept(win)
endfn
