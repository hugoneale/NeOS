; prog/ctl.p: Quick settings (apps/panels.p, ctl_draw) as a program of its own: six switches, the brightness, the volume and the ways out
; to the rest. It may change settings and open other apps (prog/PROGS), and nothing else.
fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  ctl_click(win, hit, x)
endfn

fn app_draw win:i64 w:i64 h:i64
  ctl_draw(win, 0, 0, w, h)
endfn
