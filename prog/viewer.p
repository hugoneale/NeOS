; prog/viewer.p: the Image Viewer (apps/viewer.p, apps/pic.p) as a program of its own. It reads the file, works the picture out here,
; outside the kernel, and hands the finished pixels to the desktop, which paints them into its window.
; the one file being looked at; the decoders read it from here (px 8: its number + 1)
static VD 16777216
; the JPEG decoder's work memory: in the desktop it borrows the password check's (boot/crypto.p)
static AMEM 67111936

fn pic_fetch ino:i64
  if px(8) == ino + 1
    ret
  end
  px_set(8, ino + 1)
  d = static VD
  n = imin(afs_size(ino), len(d))
  s = slice d 0 n
  got = afs_read(ino, 0, s, n)
endfn

fn pic_src ino:i64 -> i64
  pic_fetch(ino)
  ret 0
endfn

fn vrd ino:i64 off:i64 n:i64 -> i64
  pic_fetch(ino)
  d = static VD
  v = 0
  for i 0 n
    if off + i < len(d)
      v = v | (d[off + i] << (i * 8))
    end
  end
  ret v
endfn

; the pixels go to the desktop when a new picture was loaded: row by row, only what the picture covers
fn pic_send win:i64
  vs = static VSER
  if px(7) == vs.u64[0]
    ; and nobody has put a picture of theirs in the desktop's store since
    if env(145) != 0
      ret
    end
  end
  px_set(7, vs.u64[0])
  im = static VIMG
  w = imin(as_get(win, I_W), IMW)
  h = imin(as_get(win, I_H), IMH)
  for y 0 h
    o = y * IMW * 4
    n = w * 4
    s = slice im o n
    d_pic_put(o, s)
  end
endfn

fn view_blit ox:i64 oy:i64 z:i64 xy0:i64 box:i64 wh:i64
  x0 = xy0 >> 32
  y0 = xy0 & 0xffffffff
  pl_put(17 | (z << 32), x0, y0, ((box >> 32) << 16) | (box & 65535), ((x0 - ox) << 48) | ((y0 - oy) << 32) | wh)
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

fn app_open win:i64 ino:i64
  view_load(win, ino)
endfn

fn app_draw win:i64 w:i64 h:i64
  pic_send(win)
  view_draw(win, 0, 0, w, h)
endfn
