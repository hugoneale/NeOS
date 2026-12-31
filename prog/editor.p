; prog/editor.p: the Text Editor (apps/editor.p) as a program of its own
fn app_init win:i64
  edit_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  edit_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  edit_click(win, hit, x, y)
endfn

fn app_tick win:i64
  n = ticks_since()
  for i 0 n
    edit_tick(win)
  end
endfn

fn app_open win:i64 ino:i64
  edit_load(win, ino)
endfn

fn app_unsaved win:i64 -> i64
  if as_get(win, E_DIRTY) != 0
    ret 1
  end
  ret 0
endfn

; unsaved work: the window stays and asks what to do with it
fn app_may_close win:i64 -> i64
  if as_get(win, E_DIRTY) != 0
    edit_ask(win, 0)
    ret 0
  end
  ret 1
endfn

fn app_draw win:i64 w:i64 h:i64
  edit_draw(win, 0, 0, w, h)
endfn

fn app_right win:i64 hit:i64
  edit_right(win, hit)
endfn
