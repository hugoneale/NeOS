; prog/res.p: System Monitor (apps/panels.p, res_draw) as a program of its own: the processor, memory, network, drive and screen with
; their curves, and what is busiest. It reads what the performance monitor says (right sy) and opens the Task Manager.
static TMN 64

fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  res_click(win, hit)
endfn

fn app_right win:i64 hit:i64
endfn

fn app_draw win:i64 w:i64 h:i64
  res_draw(win, 0, 0, w, h)
endfn
