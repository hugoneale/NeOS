; prog/res.p: System Monitor (apps/panels.p, res_draw) as a program of its own: the processor, memory, network and
; drive with their curves, and everything that runs, which it can end. It may look at other windows and close them (right sy)
; and open the Task Manager.
; What runs comes from the desktop in one answer a picture (d_tasks): the table of apps/tasks.p and the names after it
static TMN 64

fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
  res_key(win, c)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  res_click(win, hit)
endfn

; the line it is searched with can be pasted into
fn app_right win:i64 hit:i64
  ctx_field(win, hit, 1)
endfn

fn app_draw win:i64 w:i64 h:i64
  res_draw(win, 0, 0, w, h)
endfn
