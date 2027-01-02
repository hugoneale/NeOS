; prog/viewer.p: the Image Viewer (apps/viewer.p, apps/pic.p) as a program of its own. It reads the file, works the picture out here,
; outside the kernel, and hands the finished pixels to the desktop, which paints them into its window.
; the one file being looked at; the decoders read it from here (pic_fetch in prog/sdk.p)
static VD 16777216
; of the sheet of pictures (apps/pic.p) it needs only the rows its own picture lies in
static VIMG 3932160
; the JPEG decoder's work memory, enough for 16 million pixels: in the desktop it borrows the password check's (boot/crypto.p)
static AMEM 33554432

; the pixels go to the desktop when a new picture was loaded: row by row, only what the picture covers
fn pic_send win:i64
  vs = static VSER
  if px(12) == vs.u64[0]
    ret
  end
  px_set(12, vs.u64[0])
  im = static VIMG
  w = imin(as_get(win, I_W), IMW)
  h = imin(as_get(win, I_H), IMH)
  for y 0 h
    o = y * PIX_W * 4
    n = w * 4
    s = slice im o n
    d_pic_put(y * IMW * 4, s)
  end
endfn

fn app_init win:i64
  view_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  view_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  view_click(win, hit, x, y)
endfn

; the slideshow counts by the clock, so one call is enough however much time has passed
fn app_tick win:i64
  view_tick(win)
endfn

fn app_open win:i64 ino:i64
  view_load(win, ino)
endfn

fn app_draw win:i64 w:i64 h:i64
  pic_send(win)
  view_draw(win, 0, 0, w, h)
endfn

fn app_right win:i64 hit:i64
  view_right(win, hit)
endfn

fn app_leave win:i64
  kp_bye(win)
endfn

; what is there again the next time (apps/keep.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
  kp_ev(win, op, s, t)
endfn
fn kp_app win:i64
  view_kept(win)
endfn
