; prog/disk.p: Disk Utility (apps/disk.p) as a program of its own
fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  du_click(win, hit)
endfn

fn app_draw win:i64 w:i64 h:i64
  du_draw(win, 0, 0, w, h)
endfn

; "show this folder in Files": Files is another program, so the desktop is asked to hand it the folder
fn files_go win:i64 ino:i64
  if ino != 0
    app_open_file(A_FILES, ino)
  end
endfn

fn wm_find a:i64 -> i64
  ret 1
endfn

fn wm_restore id:i64
endfn

fn wm_raise id:i64
endfn
