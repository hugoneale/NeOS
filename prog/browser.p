; prog/browser.p: the browser (apps/web.p and the page engine) as a program of its own. It is nowhere else: a page is never
; read inside the desktop.
fn app_init win:i64
  web_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  web_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  web_click(win, hit, x, y)
endfn

fn app_tick win:i64
  web_tick(win)
endfn

fn app_draw win:i64 w:i64 h:i64
  web_draw(win, w, h)
endfn
