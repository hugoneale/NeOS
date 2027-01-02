; prog/taskmgr.p: the Task Manager (apps/taskmgr.p) as a program of its own
fn app_init win:i64
  task_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  task_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  task_click(win, hit, x, y)
endfn

fn app_tick win:i64
  task_tick(win)
endfn

fn app_draw win:i64 w:i64 h:i64
  task_draw(win, 0, 0, w, h)
endfn

; its own cells are here; those of other windows (what they painted, what they hold) are the desktop's to tell
fn as_get id:i64 k:i64 -> i64
  if id == env(0)
    t = static AST
    ret t.u64[(id & 15) * 128 + (k & 127)]
  end
  ret d_as_peek(id, k)
endfn

fn app_right win:i64 hit:i64
  task_right(win, hit)
endfn

; a recording that has ended is read a piece at a time, between the pictures
fn app_work win:i64 -> i64
  ret tr_work(win)
endfn
