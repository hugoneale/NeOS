; apps/viewer.p: Image Viewer. PNG and JPEG (apps/pic.p) are known by their first bytes, whatever the file is called. Also decodes .nim (NeOS raw: "NIM1", u16 w, u16 h, RGB bytes) and 24-bit uncompressed .bmp
; into a 32-bit buffer, shows it fitted or at 25..800 % (nearest neighbour), and steps through the images in the folder.
; Also owns the seed images in Pictures, generated in P-Type (lava lamp, sunset, test bars, one BMP).
const I_INO 0
const I_W 1
const I_H 2
const I_ZOOM 3
const I_ERR 4
; the size in the file, larger than I_W x I_H when the picture was averaged down
const I_SW 5
const I_SH 6
static VTMP 64

fn view_init win:i64
  for k 0 8
    as_set(win, k, 0)
  end
endfn

; read little-endian value of n bytes at off from file ino
fn vrd ino:i64 off:i64 n:i64 -> i64
  b = static VTMP
  s = slice b 0 n
  got = afs_read(ino, off, s, n)
  v = 0
  for i 0 n
    v = v | (b[i] << (i * 8))
  end
  ret v
endfn

; counts pictures loaded, so the GPU knows when to fetch a new one
static VSER 8
fn view_serial -> i64
  s = static VSER
  ret s.u64[0]
endfn

; where the bytes of file ino lie in VD (a program outside the kernel has its own copy of the one file: prog/viewer.p)
fn pic_src ino:i64 -> i64
  ret vget(ino, V_OFF)
endfn

; the picture in VIMG, iw x ih (wh), drawn at ox oy at z percent, of which only the part at x0 y0 (xy0 = x0 << 32 | y0), bw x bh
; (box = bw << 32 | bh) is painted. Checks everything it is told: the desktop also paints for programs with it (apps/prog.p)
fn view_blit ox:i64 oy:i64 z:i64 xy0:i64 box:i64 wh:i64
  iw = imin(wh >> 16, IMW)
  ih = imin(wh & 65535, IMH)
  z = clamp(z, 1, 800)
  x0 = imax(xy0 >> 32, imax(ox, 0))
  y0 = imax(xy0 & 0xffffffff, imax(oy, 0))
  x1 = imin(imin((xy0 >> 32) + (box >> 32), ox + iw * z / 100), gget(G_W))
  y1 = imin(imin((xy0 & 0xffffffff) + (box & 0xffffffff), oy + ih * z / 100), gget(G_H))
  if x1 <= x0
    ret
  end
  if y1 <= y0
    ret
  end
  if gq_on() != 0
    gq_picture(ox, oy, z, (x0 << 48) | (y0 << 32) | ((x1 - x0) << 16) | (y1 - y0), (iw << 16) | ih, view_serial())
    ret
  end
  fb = static FB
  im = static VIMG
  for py y0 y1
    sy = imin((py - oy) * 100 / z, ih - 1)
    rowb = sy * IMW
    prow = py * gget(G_W)
    for px x0 x1
      sx = imin((px - ox) * 100 / z, iw - 1)
      fb.u32[prow + px] = im.u32[rowb + sx]
    end
  end
endfn

fn view_load win:i64 ino:i64
  vs = static VSER
  vs.u64[0] = vs.u64[0] + 1
  as_set(win, I_INO, ino)
  as_set(win, I_ERR, 0)
  as_set(win, I_ZOOM, 0)
  as_set(win, I_W, 0)
  as_set(win, I_H, 0)
  im = static VIMG
  as_set(win, I_SW, 0)
  sig = vrd(ino, 0, 4)
  pic = 0
  if sig == 0x474e5089
    pic = 1
  end
  if sig & 0xffffff == 0xffd8ff
    pic = 1
  end
  if pic != 0
    rc = pic_load(pic_src(ino), vget(ino, V_SIZE))
    as_set(win, I_ERR, rc)
    if rc == 0
      as_set(win, I_W, pic_get(PC_OW))
      as_set(win, I_H, pic_get(PC_OH))
      as_set(win, I_SW, pic_get(PC_SW))
      as_set(win, I_SH, pic_get(PC_SH))
    end
    ret
  end
  if name_ext(ino, 110, 105, 109) != 0
    if vrd(ino, 0, 4) != 0x314d494e
      as_set(win, I_ERR, 1)
      ret
    end
    w = vrd(ino, 4, 2)
    h = vrd(ino, 6, 2)
    if w > IMW
      as_set(win, I_ERR, 2)
      ret
    end
    if h > IMH
      as_set(win, I_ERR, 2)
      ret
    end
    row = static VTMP
    for y 0 h
      for x 0 w
        c = vrd(ino, 8 + (y * w + x) * 3, 3)
        ; file order is R G B: swap into 0xRRGGBB
        r = c & 255
        g = (c >> 8) & 255
        b = (c >> 16) & 255
        im.u32[y * IMW + x] = (r << 16) | (g << 8) | b
      end
    end
    as_set(win, I_W, w)
    as_set(win, I_H, h)
    ret
  end
  if name_ext(ino, 98, 109, 112) != 0
    if vrd(ino, 0, 2) != 0x4d42
      as_set(win, I_ERR, 1)
      ret
    end
    off = vrd(ino, 10, 4)
    w = vrd(ino, 18, 4)
    h = vrd(ino, 22, 4)
    bpp = vrd(ino, 28, 2)
    comp = vrd(ino, 30, 4)
    if bpp != 24
      as_set(win, I_ERR, 1)
      ret
    end
    if comp != 0
      as_set(win, I_ERR, 1)
      ret
    end
    if w > IMW
      as_set(win, I_ERR, 2)
      ret
    end
    if h > IMH
      as_set(win, I_ERR, 2)
      ret
    end
    stride = (w * 3 + 3) / 4 * 4
    for y 0 h
      for x 0 w
        c = vrd(ino, off + (h - 1 - y) * stride + x * 3, 3)
        ; BMP order is B G R
        im.u32[y * IMW + x] = c
      end
    end
    as_set(win, I_W, w)
    as_set(win, I_H, h)
    ret
  end
  as_set(win, I_ERR, 1)
endfn

; step to the next (d = 1) or previous image in the same folder
fn view_step win:i64 d:i64
  ino = as_get(win, I_INO)
  if ino == 0
    ret
  end
  l = static FLIST
  s = slice l 0 65536
  n = vfs_list(vfs_parent(ino), s)
  pos = 0 - 1
  for i 0 n
    if l.u64[i] == ino
      pos = i
    end
  end
  for k 1 n
    j = (pos + k * d + n * 4) % n
    c = l.u64[j]
    if file_kind(c) == 2
      view_load(win, c)
      ret
    end
  end
endfn

fn view_zoom win:i64 d:i64
  z = as_get(win, I_ZOOM)
  if z == 0
    z = 100
  end
  if d > 0
    z = imin(z * 5 / 4 + 5, 800)
  else
    z = imax(z * 4 / 5 - 5, 25)
  end
  as_set(win, I_ZOOM, z)
endfn

fn view_key win:i64 c:i64 mods:i64
  if c == 200
    view_step(win, 0 - 1)
  end
  if c == 201
    view_step(win, 1)
  end
  if c == 43
    view_zoom(win, 1)
  end
  if c == 61
    view_zoom(win, 1)
  end
  if c == 45
    view_zoom(win, 0 - 1)
  end
  if c == 48
    as_set(win, I_ZOOM, 0)
  end
endfn

fn view_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    view_step(win, 0 - 1)
  end
  if hit == 2
    view_step(win, 1)
  end
  if hit == 3
    view_zoom(win, 0 - 1)
  end
  if hit == 4
    view_zoom(win, 1)
  end
  if hit == 5
    as_set(win, I_ZOOM, 0)
  end
endfn

fn view_tick win:i64
endfn

fn view_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  bx = x + 24
  btn(1, bx, top, 100, AT_VIEW_PREV)
  btn(2, bx + 108, top, 80, AT_VIEW_NEXT)
  bk = static VTMP
  bk[0] = 142
  m1 = slice bk 0 1
  btns(3, bx + 212, top, 40, m1)
  bk[0] = 43
  btns(4, bx + 258, top, 40, m1)
  btn(5, bx + 304, top, 64, AT_VIEW_FIT)
  if as_get(win, I_INO) == 0
    ux_off(bx, top, 100, 36, T_W_NOIMG)
    ux_off(bx + 108, top, 80, 36, T_W_NOIMG)
    ux_off(bx + 212, top, 40, 36, T_W_NOIMG)
    ux_off(bx + 258, top, 40, 36, T_W_NOIMG)
    ux_off(bx + 304, top, 64, 36, T_W_NOIMG)
  end
  ino = as_get(win, I_INO)
  iw = as_get(win, I_W)
  ih = as_get(win, I_H)
  zoom = as_get(win, I_ZOOM)
  ; stage
  vx = x + 24
  vy = top + 50
  vw = w - 48
  vh = y + h - 56 - vy
  rrect(vx, vy, vw, vh, pk(8, 0x1b1218, 235))
  err = as_get(win, I_ERR)
  if ino == 0
    dkc(F_BODY, vx, vw, vy + vh / 2 - 12, AT_VIEW_NONE, 0xb9a2a8)
  end
  if err == 1
    dkc(F_BODY, vx, vw, vy + vh / 2 - 12, AT_VIEW_BADFMT, 0xff8a99)
  end
  if err == 2
    dkc(F_BODY, vx, vw, vy + vh / 2 - 12, AT_VIEW_TOOBIG, 0xff8a99)
  end
  if iw > 0
    z = zoom
    if z == 0
      z = imin((vw - 24) * 100 / iw, (vh - 24) * 100 / ih)
      z = imin(z, 400)
      z = imax(z, 5)
    end
    dw = iw * z / 100
    dh = ih * z / 100
    ox = vx + (vw - dw) / 2
    oy = vy + (vh - dh) / 2
    x0 = imax(ox, vx + 4)
    x1 = imin(ox + dw, vx + vw - 4)
    y0 = imax(oy, vy + 4)
    y1 = imin(oy + dh, vy + vh - 4)
    if x1 > x0
      if y1 > y0
        view_blit(ox, oy, z, (x0 << 32) | y0, ((x1 - x0) << 32) | (y1 - y0), (iw << 16) | ih)
      end
    end
    ; caption
    nm = static VTMP
    nn = vfs_name(ino, nm)
    ns = slice nm 0 nn
    cy = y + h - 40
    cwid = dt(F_SMALL, x + 28, cy, ns, mut)
    cb = static VTMP
    if as_get(win, I_SW) > 0
      iw = as_get(win, I_SW)
      ih = as_get(win, I_SH)
    end
    cn = uw_utoa(cb, 0, iw)
    cb[cn] = 32
    cb[cn + 1] = 140
    cb[cn + 2] = 32
    cn += 3
    ct = slice cb cn 40
    cn += uw_utoa(ct, 0, ih)
    cs = slice cb 0 cn
    dt(F_SMALL, x + 28 + cwid + 18, cy, cs, mut)
    zn = uw_utoa(cb, 0, z)
    cb[zn] = 37
    zn1 = zn + 1
    zs = slice cb 0 zn1
    dsr(F_SMALL, x + w - 28, cy, zs, mut)
  else
    dk(F_SMALL, x + 28, y + h - 40, AT_VIEW_INFO, mut)
  end
endfn

; ---------------------------------------------------------------- seed images
; write a NIM1 file named k into dir: kind 0 lava lamp, 1 sunset, 2 test bars; kind 3 writes photo.bmp
fn img_make dir:i64 k:i64 kind:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  f = vfs_make(dir, s, VKIND_FILE)
  if f == 0
    ret
  end
  w = 192
  h = 120
  hdr = static VTMP
  hn = 8
  if kind == 3
    hn = 54
    for i 0 54
      hdr[i] = 0
    end
    hdr[0] = 66
    hdr[1] = 77
    total = 54 + w * 3 * h
    hdr[2] = total & 255
    hdr[3] = (total >> 8) & 255
    hdr[4] = (total >> 16) & 255
    hdr[10] = 54
    hdr[14] = 40
    hdr[18] = w
    hdr[22] = h
    hdr[26] = 1
    hdr[28] = 24
  else
    hdr[0] = 78
    hdr[1] = 73
    hdr[2] = 77
    hdr[3] = 49
    hdr[4] = w
    hdr[5] = 0
    hdr[6] = h
    hdr[7] = 0
  end
  hs = slice hdr 0 hn
  afs_write(f, 0, hs, hn)
  px = static VTMP
  off = hn
  for y 0 h
    yy = y
    if kind == 3
      yy = h - 1 - y
    end
    for x 0 w
      c = img_px(kind, x, yy, w, h)
      r = (c >> 16) & 255
      g = (c >> 8) & 255
      bl = c & 255
      if kind == 3
        px[0] = bl
        px[1] = g
        px[2] = r
      else
        px[0] = r
        px[1] = g
        px[2] = bl
      end
      ps = slice px 0 3
      afs_write(f, off, ps, 3)
      off += 3
    end
  end
endfn

fn img_mix c1:i64 c2:i64 a:i64 -> i64
  r = ((c1 >> 16) & 255) * (256 - a) + ((c2 >> 16) & 255) * a
  g = ((c1 >> 8) & 255) * (256 - a) + ((c2 >> 8) & 255) * a
  b = (c1 & 255) * (256 - a) + (c2 & 255) * a
  ret ((r >> 8) << 16) | ((g >> 8) << 8) | (b >> 8)
endfn

; colour of pixel (x, y) of procedural image `kind`
fn img_px kind:i64 x:i64 y:i64 w:i64 h:i64 -> i64
  if kind == 0
    ; three metaballs of cherry liquid on warm white
    f = 0
    f += img_ball(x, y, 50, 40, 34)
    f += img_ball(x, y, 130, 78, 40)
    f += img_ball(x, y, 96, 24 + (w - x) / 6, 22)
    a = clamp((f - 600) * 256 / 500, 0, 256)
    c = img_mix(0xfdf6f6, 0xc8102e, a)
    if a > 200
      c = img_mix(c, 0xff6b81, (a - 200) * 3)
    end
    ret c
  end
  if kind == 1
    c = img_mix(0x2b1d4a, 0xff9966, y * 256 / h)
    dx = x - 96
    dy = y - 84
    if dx * dx + dy * dy < 24 * 24
      c = 0xfff0c8
    end
    if y > 96
      c = img_mix(0x1b1030, 0x5b2a5a, (y - 96) * 256 / 24)
    end
    ret c
  end
  ; test bars
  band = x * 8 / w
  c = 0xffffff
  if band == 1
    c = 0xffe000
  end
  if band == 2
    c = 0x00e0e0
  end
  if band == 3
    c = 0x00c040
  end
  if band == 4
    c = 0xe000e0
  end
  if band == 5
    c = 0xe00000
  end
  if band == 6
    c = 0x0030e0
  end
  if band == 7
    c = 0x202020
  end
  if y > h * 3 / 4
    c = img_mix(0x000000, 0xffffff, x * 256 / w)
  end
  if x % 24 == 0
    c = 0x300f12
  end
  if y % 24 == 0
    c = 0x300f12
  end
  ret c
endfn

; metaball field: 1000 at the centre falling off with distance squared
fn img_ball x:i64 y:i64 cx:i64 cy:i64 r:i64 -> i64
  dx = x - cx
  dy = y - cy
  d2 = dx * dx + dy * dy + 1
  ret r * r * 1000 / d2
endfn

fn img_seed pic:i64
  img_make(pic, AT_IMG_LAVA, 0)
  img_make(pic, AT_IMG_SUNSET, 1)
  img_make(pic, AT_IMG_BARS, 2)
  img_make(pic, AT_IMG_PHOTO, 3)
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn view_bar win:i64 m:i64
  if m == 3
    view_right(win, 0)
    ret
  end
  ctx_new()
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show)
fn view_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    view_bar(win, ctx_bar(hit))
    ret
  end
  no = ctx_if(as_get(win, I_INO), T_W_NOIMG)
  ctx_new()
  ctx_hit(AT_CX_IN, 0, 4, no)
  ctx_hit(AT_CX_OUT, 0, 3, no)
  ctx_hit(AT_CX_FIT, 59, 5, no)
  ctx_sep()
  ctx_hit(AT_CX_PREV, 0, 1, no)
  ctx_hit(AT_CX_NEXT, 53, 2, no)
  ctx_show(win)
endfn
