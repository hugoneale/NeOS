; prog/studio.p: P-Type Studio (apps/studio.p) as a program of its own. It has no rights: everything it shows it carries itself
fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
  st_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  st_click(win, hit)
endfn

fn app_draw win:i64 w:i64 h:i64
  st_draw(win, 0, 0, w, h)
endfn
