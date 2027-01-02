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

; room for one picture at a time: the file as it came (VD), the JPEG decoder's work (AMEM: 2 bytes for each pixel of the file,
; so six million pixels; 4 bytes for each pixel of a WebP file), and 480 rows of the sheet the decoder writes its result into (VIMG), from where the browser makes
; it the size the page wants and hands it to the desktop
static VD 2097152
static AMEM 12582912
static VIMG 3932160

; its tabs (apps/webtab.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
  tb_ev(op, s, t)
endfn
fn app_leave win:i64
  tb_bye()
endfn
