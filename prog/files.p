; prog/files.p: Files (apps/files.p) as a program of its own
fn app_init win:i64
  files_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  files_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  files_click(win, hit, x, y)
endfn

fn app_tick win:i64
  n = ticks_since()
  for i 0 n
    files_tick(win)
  end
endfn

; another app asks for a folder to be shown
fn app_open win:i64 ino:i64
  if vfs_kind(ino) == VKIND_DIR
    files_go(win, ino)
  end
endfn

fn app_draw win:i64 w:i64 h:i64
  files_draw(win, 0, 0, w, h)
endfn

fn app_right win:i64 hit:i64
  files_right(win, hit)
endfn
