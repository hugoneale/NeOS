; prog/pers.p: Personalise (apps/panels.p, pers_draw) as a program of its own: the theme, light and dark, the accent, three
; numbers of the look and the looks by name. It may change settings and open Settings; a look it tries goes back by itself
; unless the user keeps it, and that question is the desktop's, not this program's.
fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  pers_click(win, hit, x)
endfn

fn app_draw win:i64 w:i64 h:i64
  pers_draw(win, 0, 0, w, h)
endfn
