; apps/viewer.p: Image Viewer. Pictures are known by their first bytes, whatever the file is called (pic_open): PNG and JPEG
; (apps/pic.p), NeOS raw and 24-bit uncompressed .bmp. It shows one fitted or at 25..800 % (nearest neighbour) and steps through the
; images in the folder. Here too: the pictures of every app (pix_new, pix_draw), which other apps build on.
; Also owns the seed images in Pictures, generated in P-Type (lava lamp, sunset, test bars, one BMP).
const I_INO 0
const I_W 1
const I_H 2
const I_ZOOM 3
const I_ERR 4
; the size in the file, larger than I_W x I_H when the picture was averaged down
const I_SW 5
const I_SH 6
; the box pulled on the picture for Crop, in the picture's pixels (I_SEL 1 while there is one)
const I_SEL 8
const I_BX0 9
const I_BY0 10
const I_BX1 11
const I_BY1 12
; 0, or the tick the slideshow last stepped at
const I_PLAY 13
; 1 when the picture was turned or cut and is not saved
const I_EDIT 14
; 0, 1 saved, 2 no room, 3 how to crop
const I_MSG 15
; where the picture was drawn and how large, for the pointer
const I_PX 16
const I_PY 17
const I_PZ 18
static VTMP 64
static VNM 128

fn view_init win:i64
  for k 0 24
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

; ---------------------------------------------------------------- pictures of any app (the sheet and its slots: apps/pic.p)
; In a program outside the kernel pix_new, pix_free, pix_touch and pix_draw have other versions (prog/sdk.p): the program keeps a
; sheet of its own and sends what changed. The rest is the same there.
; a white picture of w x h pixels for window win: its slot, or 0 when there is no room. It goes back when the window closes
fn pix_new win:i64 w:i64 h:i64 -> i64
  if win < 1
    ret 0
  end
  sl = pxa_alloc(win + 1, w, h)
  if sl != 0
    pix_white(sl)
  end
  ret sl
endfn

fn pix_free sl:i64
  pxa_free(sl)
endfn

; window win has closed, or its program has died
fn pix_gone win:i64
  for i 1 PIX_N
    if pix_g(i, 0) == win + 1
      pxa_free(i)
    end
  end
endfn

; rows y0 up to y1 of the slot have changed
fn pix_touch sl:i64 y0:i64 y1:i64
  if sl == 0
    vs = static VSER
    vs.u64[0] = vs.u64[0] + 1
    ret
  end
  if pix_ok(sl) != 0
    pix_s(sl, 5, pix_g(sl, 5) + 1)
  end
endfn

; the same for a box of it: x0 y0 up to x1 y1 (xy = x << 32 | y). Worth it for small changes: a program sends only the box
fn pix_part sl:i64 xy0:i64 xy1:i64
  pix_touch(sl, xy0 & 0xffffffff, xy1 & 0xffffffff)
endfn

; never 0
fn pix_serial sl:i64 -> i64
  if sl == 0
    ret view_serial() + 1
  end
  ret pix_g(sl, 5)
endfn

; how far row d from the top of a corner of radius r (d from 0) is from the side, whole pixels
fn pix_inset r:i64 d:i64 -> i64
  a = 2 * (r - d) - 1
  ret r - isqrt(4 * r * r - a * a) / 2
endfn

; the pixels of a row of a picture that lie in a round corner: the colour there is mixed with what is on the screen, by how much of the
; pixel lies inside. d: the row from the corner's edge, e: the pixel from the side
fn pix_edge at:i64 c:i64 r:i64 d:i64 e:i64
  fb = static FB
  a = (r - d) * 2 - 1
  b = (r - e) * 2 - 1
  ; how far the middle of the pixel is from the middle of the corner, in 32nds
  far = isqrt((a * a + b * b) * 256)
  k = clamp(r * 32 - far + 16, 0, 32)
  if k > 0
    if k < 32
      c = mix(fb.u32[at] & 0xffffff, c, k * 8)
    end
    fb.u32[at] = c
  end
endfn

; paint from a slot. sz: slot | zoom percent << 8 (0 is 100) | radius of the corners << 18 | smooth << 25 (made larger or smaller without
; squares: films, covers, photos; without it every pixel is a square, as Paint needs it). Pixel sx sy of the slot (sxy = sx << 32 | sy) lies at ox oy on the
; screen; painted is what falls into clip (x << 48 | y << 32 | w << 16 | h). Everything is checked here: the desktop paints for
; programs with this (apps/prog.p), and what they send comes from strangers' files
fn pix_paint sz:i64 ox:i64 oy:i64 clip:i64 sxy:i64
  sl = sz & 255
  if pix_ok(sl) == 0
    ret
  end
  z = (sz >> 8) & 1023
  r = (sz >> 18) & 127
  if z == 0
    z = 100
  end
  z = imin(z, 800)
  soft = (sz >> 25) & 1
  if z == 100
    soft = 0
  end
  sw = pix_w(sl)
  sh = pix_h(sl)
  sx = (sxy >> 32) & 0xffff
  sy = sxy & 0xffff
  if sx >= sw
    ret
  end
  if sy >= sh
    ret
  end
  if ox < 0 - 65536
    ret
  end
  if oy < 0 - 65536
    ret
  end
  if ox > 65536
    ret
  end
  if oy > 65536
    ret
  end
  cx = (clip >> 48) & 0xffff
  cy = (clip >> 32) & 0xffff
  x0 = imax(cx, ox)
  y0 = imax(cy, oy)
  x1 = imin(imin(cx + ((clip >> 16) & 0xffff), ox + (sw - sx) * z / 100), gget(G_W))
  y1 = imin(imin(cy + (clip & 0xffff), oy + (sh - sy) * z / 100), gget(G_H))
  if x1 <= x0
    ret
  end
  if y1 <= y0
    ret
  end
  if pix_room() == 0
    ret
  end
  ax = pix_at(sl) % PIX_W
  ay = pix_at(sl) / PIX_W
  if gq_on() != 0
    ; a card that has started anew holds none of the pictures
    if gq_get(19) == 0
      for i 0 PIX_N
        pix_s(i, 6, 0)
      end
      gq_set(19, 1)
    end
    ser = pix_serial(sl)
    if pix_g(sl, 6) != ser
      pix_s(sl, 6, ser)
      gq_up(GT_PIC, (ay * PIX_W + ax) * 4, (ax << 16) | ay, (sw << 16) | sh, PIX_W * 4)
    end
    src = ((ax + sx) << 16) | (ay + sy)
    r = imin(r, imin(x1 - x0, y1 - y0) / 2)
    lim = soft * (((sw - sx) << 16) | (sh - sy))
    ; the corners in strips, as many rows together as are equally wide
    d = 0
    while d < r
      in = pix_inset(r, d)
      n = 1
      while d + n < r
        if pix_inset(r, d + n) != in
          break
        end
        n += 1
      end
      if x1 - x0 > in * 2
        box = ((x0 + in) << 48) | ((x1 - x0 - in * 2) << 16) | n
        gq_pix(ox, oy, z, box | ((y0 + d) << 32), src, lim)
        gq_pix(ox, oy, z, box | ((y1 - d - n) << 32), src, lim)
      end
      d += n
    end
    if y1 - y0 > r * 2
      gq_pix(ox, oy, z, (x0 << 48) | ((y0 + r) << 32) | ((x1 - x0) << 16) | (y1 - y0 - r * 2), src, lim)
    end
    ret
  end
  if soft != 0
    pix_soft(sl, z, (ox << 32) | (oy & 0xffffffff), (x0 << 48) | (y0 << 32) | (x1 << 16) | y1, ((ax + sx) << 16) | (ay + sy), r)
    ret
  end
  if r != 0
    pix_round(sl, z, (ox << 32) | (oy & 0xffffffff), (x0 << 48) | (y0 << 32) | (x1 << 16) | y1, ((ax + sx) << 16) | (ay + sy), r)
    ret
  end
  fb = static FB
  im = static VIMG
  gw = gget(G_W)
  for py y0 y1
    rowb = (ay + sy + (py - oy) * 100 / z) * PIX_W + ax + sx
    prow = py * gw
    if z == 100
      rowb += x0 - ox
      n = x1 - x0
      for i 0 n
        fb.u32[prow + x0 + i] = im.u32[rowb + i]
      end
    else
      for px x0 x1
        fb.u32[prow + px] = im.u32[rowb + (px - ox) * 100 / z]
      end
    end
  end
endfn

; pix_paint with round corners: o where the picture's first pixel lies (x << 32 | y), box x0 y0 x1 y1 of 16 bits, src its place in the sheet
fn pix_round sl:i64 z:i64 o:i64 box:i64 src:i64 r:i64
  fb = static FB
  im = static VIMG
  gw = gget(G_W)
  ox = sar(o, 32)
  oy = sar(o << 32, 32)
  x0 = box >> 48
  y0 = (box >> 32) & 0xffff
  x1 = (box >> 16) & 0xffff
  y1 = box & 0xffff
  r = imin(r, imin(x1 - x0, y1 - y0) / 2)
  for py y0 y1
    rowb = ((src & 0xffff) + (py - oy) * 100 / z) * PIX_W + (src >> 16)
    prow = py * gw
    d = imin(py - y0, y1 - 1 - py)
    xa = x0
    xb = x1
    if d < r
      xa += r
      xb -= r
      for e 0 r
        pix_edge(prow + x0 + e, im.u32[rowb + (x0 + e - ox) * 100 / z], r, d, e)
        pix_edge(prow + x1 - 1 - e, im.u32[rowb + (x1 - 1 - e - ox) * 100 / z], r, d, e)
      end
    end
    for px xa xb
      fb.u32[prow + px] = im.u32[rowb + (px - ox) * 100 / z]
    end
  end
endfn

; pix_paint without squares: each pixel of the screen is mixed from the four of the picture around it. A pixel is taken apart into three
; numbers of 16 bits in one of 64, so that one multiplication does all three. First the two rows of the picture become one (PXL, one more
; at each end so that the sides need no thought), then the row is walked in steps of 1/65536
static PXL 16416
fn pix_lanes a:i64 b:i64 w:i64 k0:i64 k1:i64 f:i64
  im = static VIMG
  t = static PXL
  g = 256 - f
  for k k0 k1
    i = clamp(k - 1, 0, w - 1)
    c = im.u32[a + i]
    d = im.u32[b + i]
    c = (c & 0xff) | ((c & 0xff00) << 8) | ((c & 0xff0000) << 16)
    d = (d & 0xff) | ((d & 0xff00) << 8) | ((d & 0xff0000) << 16)
    t.u64[k] = ((c * g + d * f) >> 8) & 0xff00ff00ff
  end
endfn
; between two pixels of the picture the numbers grow by the same step, all three at once: no multiplication for each pixel of the screen
fn pix_span at:i64 n:i64 u:i64 du:i64
  fb = static FB
  t = static PXL
  e = at + n
  df = du >> 8
  while at < e
    k = u >> 16
    a = t.u64[k]
    d = t.u64[k + 1] - a
    c = (a << 8) + d * ((u >> 8) & 255)
    d = d * df
    stop = (k + 1) << 16
    while u < stop
      if at >= e
        break
      end
      fb.u32[at] = ((c >> 8) & 0xff) | ((c >> 16) & 0xff00) | ((c >> 24) & 0xff0000)
      c += d
      u += du
      at += 1
    end
  end
endfn
fn pix_lane u:i64 -> i64
  t = static PXL
  k = u >> 16
  f = (u >> 8) & 255
  c = (t.u64[k] * (256 - f) + t.u64[k + 1] * f) >> 8
  ret (c & 0xff) | ((c >> 8) & 0xff00) | ((c >> 16) & 0xff0000)
endfn
fn pix_soft sl:i64 z:i64 o:i64 box:i64 src:i64 r:i64
  gw = gget(G_W)
  ox = sar(o, 32)
  oy = sar(o << 32, 32)
  x0 = box >> 48
  y0 = (box >> 32) & 0xffff
  x1 = (box >> 16) & 0xffff
  y1 = box & 0xffff
  r = imin(r, imin(x1 - x0, y1 - y0) / 2)
  w = pix_at(sl) % PIX_W + pix_w(sl) - (src >> 16)
  h = pix_at(sl) / PIX_W + pix_h(sl) - (src & 0xffff)
  base = (src & 0xffff) * PIX_W + (src >> 16)
  du = 6553600 / z
  ; the middle of a pixel of the screen, counted from the middle of the picture's first one; 1 more for the one added in front
  u0 = (x0 - ox) * 6553600 / z + du / 2 + 32768
  k0 = u0 >> 16
  k1 = imin(((u0 + (x1 - x0) * du) >> 16) + 2, 2052)
  for py y0 y1
    v = imax((py - oy) * 6553600 / z + du / 2 - 32768, 0)
    a = imin(v >> 16, h - 1)
    b = imin(a + 1, h - 1)
    pix_lanes(base + a * PIX_W, base + b * PIX_W, w, k0, k1, (v >> 8) & 255)
    prow = py * gw
    d = imin(py - y0, y1 - 1 - py)
    in = 0
    if d < r
      in = r
      for e 0 r
        pix_edge(prow + x0 + e, pix_lane(u0 + e * du), r, d, e)
        pix_edge(prow + x1 - 1 - e, pix_lane(u0 + (x1 - 1 - e - x0) * du), r, d, e)
      end
    end
    pix_span(prow + x0 + in, x1 - x0 - in * 2, u0 + in * du, du)
  end
endfn

; paint the slot into the box w x h (wh = w << 16 | h) at x y, from its pixel sx sy on (sxy = sx << 32 | sy), at z percent | radius << 10 |
; smooth << 17
fn pix_draw sl:i64 x:i64 y:i64 wh:i64 sxy:i64 z:i64
  x0 = imax(x, 0)
  y0 = imax(y, 0)
  w = (wh >> 16) - (x0 - x)
  h = (wh & 65535) - (y0 - y)
  if w <= 0
    ret
  end
  if h <= 0
    ret
  end
  if x0 > 65535
    ret
  end
  if y0 > 65535
    ret
  end
  if pm_now() != 0
    ; privacy mode: a flat box of that size
    rrect(x0, y0, w, h, pk(imin((z >> 10) & 127, 16), mix(th_card(), th_ink(), 40), 256))
    ret
  end
  pix_paint((sl & 255) | (clamp(z & 1023, 0, 800) << 8) | (((z >> 10) & 255) << 18), x, y, (x0 << 48) | (y0 << 32) | (imin(w, 65535) << 16) | imin(h, 65535), sxy)
endfn

; the picture pic_open has worked out becomes a slot of window win: the slot, or 0 when there is no room. Its size is the slot's
fn pix_keep win:i64 -> i64
  w = pic_get(PC_OW)
  h = pic_get(PC_OH)
  sl = pix_new(win, w, h)
  if sl == 0
    ret 0
  end
  g = static PIXG
  g.u64[0] = pix_at(sl)
  pic_end()
  g.u64[0] = 0
  pix_touch(sl, 0, h)
  ret sl
endfn

; the picture pic_open has worked out goes into slot sl, at its corner: 1, or 0 when the slot is smaller than the picture. Nothing is
; told (pix_touch): an app that only works with the pixels keeps them to itself
fn pix_take sl:i64 -> i64
  if pix_ok(sl) == 0
    ret 0
  end
  if pic_get(PC_OW) > pix_w(sl)
    ret 0
  end
  if pic_get(PC_OH) > pix_h(sl)
    ret 0
  end
  g = static PIXG
  g.u64[0] = pix_at(sl)
  pic_end()
  g.u64[0] = 0
  ret 1
endfn

; ---------------------------------------------------------------- pictures on the clipboard (apps/sdk.p, shell/clippic.p)
; They are PNG or JPEG files there. The picture of w x h (wh) at pixel base of the sheet is copied: as the bytes of its own file ino when
; that is one of those, else (0, or another kind of file) packed here. sw x sh (swh) is how large the file says it is. 1 when it is there
static PCSM 40960
fn pic_copy base:i64 wh:i64 ino:i64 swh:i64 -> i64
  w = wh >> 16
  h = wh & 65535
  if w * h == 0
    ret 0
  end
  own = 0
  if ino != 0
    sig = vrd(ino, 0, 4)
    if sig == 0x474e5089
      own = 1
    end
    if sig & 0xffffff == 0xffd8ff
      own = 1
    end
  end
  if own == 0
    swh = wh
  end
  if clip_pic_open(swh >> 16, swh & 65535) == 0
    ret 0
  end
  if own != 0
    r = clip_pic_file(ino)
  else
    if pnz_begin(w, h) == 0
      ret 0
    end
    im = static VIMG
    z = static PNZO
    m = h + 1
    for y 0 m
      if y < h
        up = 0 - 1
        if y > 0
          up = base + (y - 1) * PIX_W
        end
        pnz_row(im, base + y * PIX_W, up)
      else
        pnz_end()
      end
      n = pnz_take()
      if n < 0
        break
      end
      if n > 0
        s = slice z 0 n
        clip_pic_put(s)
      end
    end
  end
  pic_small(base, wh)
  if clip_pic_end() == 0
    ret 0
  end
  ret 1
endfn
; the small one the history shows: the middle of the picture, 128 x 80
fn pic_small base:i64 wh:i64
  w = wh >> 16
  h = wh & 65535
  im = static VIMG
  cw_ = w
  ch = h
  if w * 80 > h * 128
    cw_ = imax(h * 128 / 80, 1)
  else
    ch = imax(w * 80 / 128, 1)
  end
  x0 = (w - cw_) / 2
  y0 = (h - ch) / 2
  t = static PCSM
  for dy 0 80
    ya = y0 + dy * ch / 80
    yb = imax(y0 + (dy + 1) * ch / 80, ya + 1)
    for dx 0 128
      xa = x0 + dx * cw_ / 128
      xb = imax(x0 + (dx + 1) * cw_ / 128, xa + 1)
      r = 0
      g = 0
      b = 0
      for yy ya yb
        for xx xa xb
          c = im.u32[base + yy * PIX_W + xx]
          r += (c >> 16) & 255
          g += (c >> 8) & 255
          b += c & 255
        end
      end
      k = (yb - ya) * (xb - xa)
      t.u32[dy * 128 + dx] = (r / k) << 16 | (g / k) << 8 | (b / k)
    end
  end
  clip_pic_small(0, t)
endfn
; the picture on the clipboard is worked out, as pic_open does it for a file: 0 when it can be taken with pix_take or pix_keep
fn pic_clip -> i64
  n = clip_pic_len()
  if n == 0
    ret 1
  end
  base = clip_pic_base(n)
  if base < 0
    ret 2
  end
  d = static VD
  s = slice d base n
  if clip_pic_read(0, s) != n
    ret 1
  end
  ret pic_decode(base, n)
endfn
; where n bytes can lie for the decoders for a moment: behind the last file in memory (prog/sdk.p has another for a program)
fn clip_pic_base n:i64 -> i64
  x = static VX
  if x.u64[0] + n > VARENA
    ret 0 - 1
  end
  ret x.u64[0]
endfn

; the Image Viewer's picture, iw x ih (wh), drawn at ox oy at z percent, of which only the part at x0 y0 (xy0 = x0 << 32 | y0), bw x bh
; (box = bw << 32 | bh) is painted. The desktop also paints for the Viewer's program with it (apps/prog.p)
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
  soft = 0
  if z < 300
    soft = 1 << 25
  end
  pix_paint((z << 8) | soft, ox, oy, (x0 << 48) | (y0 << 32) | ((x1 - x0) << 16) | (y1 - y0), 0)
endfn

; start a picture that is put pixel by pixel (pic_put): 0 when fine, as pic_begin
fn pic_raw w:i64 h:i64 -> i64
  s = static PICS
  for i 0 64
    s.u64[i] = 0
  end
  s.u64[PC_TURN] = 1
  if w > PIC_MAX
    ret 2
  end
  if h > PIC_MAX
    ret 2
  end
  ret pic_begin(w, h)
endfn

; work out picture file ino, whatever it is called: PNG, JPEG, 24-bit .bmp without compression, or NeOS raw ("NIM1", u16 w, u16 h,
; RGB bytes). 0: it waits for pic_end or pix_keep, its size in pic_get(PC_OW), pic_get(PC_OH); 1: damaged or not a picture; 2: too large
fn pic_open ino:i64 -> i64
  sig = vrd(ino, 0, 4)
  pic = 0
  if sig == 0x474e5089
    pic = 1
  end
  if sig & 0xffffff == 0xffd8ff
    pic = 1
  end
  if pic != 0
    ret pic_decode(pic_src(ino), vget(ino, V_SIZE))
  end
  size = vget(ino, V_SIZE)
  if sig == 0x314d494e
    w = vrd(ino, 4, 2)
    h = vrd(ino, 6, 2)
    if 8 + w * h * 3 > size
      ret 1
    end
    rc = pic_raw(w, h)
    if rc != 0
      ret rc
    end
    for y 0 h
      for x 0 w
        c = vrd(ino, 8 + (y * w + x) * 3, 3)
        ; file order is R G B: swap into 0xRRGGBB
        pic_put(x, y, ((c & 255) << 16) | (c & 0xff00) | ((c >> 16) & 255))
      end
    end
    ret 0
  end
  if sig & 0xffff == 0x4d42
    off = vrd(ino, 10, 4)
    w = vrd(ino, 18, 4)
    h = vrd(ino, 22, 4)
    if vrd(ino, 28, 2) != 24
      ret 1
    end
    if vrd(ino, 30, 4) != 0
      ret 1
    end
    if w > PIC_MAX
      ret 2
    end
    if h > PIC_MAX
      ret 2
    end
    stride = (w * 3 + 3) / 4 * 4
    if off + stride * h > size
      ret 1
    end
    rc = pic_raw(w, h)
    if rc != 0
      ret rc
    end
    for y 0 h
      for x 0 w
        ; BMP order is B G R, the lowest row first
        pic_put(x, y, vrd(ino, off + (h - 1 - y) * stride + x * 3, 3))
      end
    end
    ret 0
  end
  ret 1
endfn

fn view_load win:i64 ino:i64
  vs = static VSER
  vs.u64[0] = vs.u64[0] + 1
  as_set(win, I_INO, ino)
  as_set(win, I_ERR, 0)
  as_set(win, I_ZOOM, 0)
  as_set(win, I_W, 0)
  as_set(win, I_H, 0)
  as_set(win, I_SW, 0)
  as_set(win, I_SEL, 0)
  as_set(win, I_EDIT, 0)
  as_set(win, I_MSG, 0)
  rc = pic_open(ino)
  as_set(win, I_ERR, rc)
  if rc == 0
    pic_end()
    as_set(win, I_W, pic_get(PC_OW))
    as_set(win, I_H, pic_get(PC_OH))
    as_set(win, I_SW, pic_get(PC_SW))
    as_set(win, I_SH, pic_get(PC_SH))
  end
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

; the picture has other pixels now: the card and the Viewer's program send it again
fn view_changed win:i64
  vs = static VSER
  vs.u64[0] = vs.u64[0] + 1
  as_set(win, I_EDIT, 1)
  as_set(win, I_SEL, 0)
  as_set(win, I_SW, 0)
  as_set(win, I_MSG, 0)
endfn

; a quarter turn: d 1 to the right, -1 to the left. A picture that is then taller than the Viewer's place is made smaller to fit
fn view_turn win:i64 d:i64
  if pix_room() == 0
    ret
  end
  w = as_get(win, I_W)
  h = as_get(win, I_H)
  if w * h == 0
    ret
  end
  im = static VIMG
  ; the picture as it was lies in the decoder's sums meanwhile: they are free between two pictures
  t = static PACC
  for y 0 h
    for x 0 w
      t.u32[y * w + x] = im.u32[y * PIX_W + x]
    end
  end
  nw = h
  nh = w
  if nh > IMH
    nw = imax(h * IMH / w, 1)
    nh = IMH
  end
  for y 0 nh
    ry = y * w / nh
    for x 0 nw
      rx = x * h / nw
      c = 0
      if d > 0
        c = t.u32[(h - 1 - rx) * w + ry]
      else
        c = t.u32[rx * w + w - 1 - ry]
      end
      im.u32[y * PIX_W + x] = c
    end
  end
  as_set(win, I_W, nw)
  as_set(win, I_H, nh)
  view_changed(win)
endfn

; keep only the box that was pulled
fn view_crop win:i64
  if pix_room() == 0
    ret
  end
  if as_get(win, I_SEL) == 0
    as_set(win, I_MSG, 3)
    ret
  end
  x0 = imin(as_get(win, I_BX0), as_get(win, I_BX1))
  y0 = imin(as_get(win, I_BY0), as_get(win, I_BY1))
  x1 = imax(as_get(win, I_BX0), as_get(win, I_BX1)) + 1
  y1 = imax(as_get(win, I_BY0), as_get(win, I_BY1)) + 1
  x1 = imin(x1, as_get(win, I_W))
  y1 = imin(y1, as_get(win, I_H))
  nw = x1 - x0
  nh = y1 - y0
  if nw < 2
    ret
  end
  if nh < 2
    ret
  end
  im = static VIMG
  for y 0 nh
    for x 0 nw
      im.u32[y * PIX_W + x] = im.u32[(y0 + y) * PIX_W + x0 + x]
    end
  end
  as_set(win, I_W, nw)
  as_set(win, I_H, nh)
  view_changed(win)
endfn

; the picture as it is now into a new PNG file beside the one it came from: "name edited.png", "name edited 2.png" ...
fn view_save win:i64
  if pix_room() == 0
    ret
  end
  ino = as_get(win, I_INO)
  if ino == 0
    ret
  end
  dir = vfs_parent(ino)
  b = static VNM
  a = static ATB
  f = 0
  for k 1 100
    m = vfs_name(ino, b)
    ; without what follows its last dot
    for i 0 m
      if b[m - 1 - i] == 46
        if i < 6
          m = m - 1 - i
        end
        break
      end
    end
    m = imin(m, 40)
    e = atext(AT_VIEW_EDITED)
    for i 0 e
      b[m + i] = a[i]
    end
    m += e
    if k > 1
      b[m] = 32
      m = uw_utoa(b, m + 1, k)
    end
    b[m] = 46
    b[m + 1] = 112
    b[m + 2] = 110
    b[m + 3] = 103
    m += 4
    s = slice b 0 m
    if vfs_find(dir, s) == 0
      f = vfs_make(dir, s, VKIND_FILE)
      break
    end
  end
  if f == 0
    as_set(win, I_MSG, 2)
    ret
  end
  im = static VIMG
  if pnz_file(f, im, 0, PIX_W | (as_get(win, I_W) << 32) | (as_get(win, I_H) << 48)) == 0
    r = vfs_remove(f)
    as_set(win, I_MSG, 2)
    ret
  end
  as_set(win, I_INO, f)
  as_set(win, I_EDIT, 0)
  as_set(win, I_MSG, 1)
endfn

fn view_play win:i64
  if as_get(win, I_PLAY) != 0
    as_set(win, I_PLAY, 0)
  else
    as_set(win, I_PLAY, imax(gget(G_TICK), 1))
  end
endfn

; the held pointer on the picture pulls the box for Crop
fn view_pull win:i64 ph:i64 x:i64 y:i64
  z = imax(as_get(win, I_PZ), 1)
  px = clamp((x - as_get(win, I_PX)) * 100 / z, 0, imax(as_get(win, I_W) - 1, 0))
  py = clamp((y - as_get(win, I_PY)) * 100 / z, 0, imax(as_get(win, I_H) - 1, 0))
  if ph == 1
    as_set(win, I_BX0, px)
    as_set(win, I_BY0, py)
    as_set(win, I_SEL, 0)
    as_set(win, I_MSG, 0)
  end
  as_set(win, I_BX1, px)
  as_set(win, I_BY1, py)
  if ph >= 2
    if px != as_get(win, I_BX0)
      if py != as_get(win, I_BY0)
        as_set(win, I_SEL, 1)
      end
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

fn view_copy win:i64
  ino = as_get(win, I_INO)
  if ino == 0
    ret
  end
  wh = as_get(win, I_W) << 16 | as_get(win, I_H)
  swh = as_get(win, I_SW) << 16 | as_get(win, I_SH)
  if as_get(win, I_EDIT) != 0
    ino = 0
  end
  r = pic_copy(0, wh, ino, swh)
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
  ; R turns right, L left, C crops, Space starts and stops the slideshow, Ctrl+S saves a copy, Esc lets the box go
  if c == 115
    if mods & 4 != 0
      view_save(win)
    end
  end
  if c == 99
    if mods & 4 != 0
      view_copy(win)
    end
  end
  if mods & 4 != 0
    ret
  end
  if c == 114
    view_turn(win, 1)
  end
  if c == 108
    view_turn(win, 0 - 1)
  end
  if c == 99
    view_crop(win)
  end
  if c == 32
    view_play(win)
  end
  if c == 27
    as_set(win, I_SEL, 0)
    as_set(win, I_PLAY, 0)
  end
endfn

fn view_click win:i64 hit:i64 x:i64 y:i64
  if hit & 4095 == 12
    if hit >> 12 != 0
      view_pull(win, hit >> 12, x, y)
    end
    ret
  end
  if hit >> 12 != 0
    ret
  end
  if hit == 6
    view_turn(win, 0 - 1)
  end
  if hit == 7
    view_turn(win, 1)
  end
  if hit == 8
    view_crop(win)
  end
  if hit == 9
    view_play(win)
  end
  if hit == 10
    view_save(win)
  end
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

; the slideshow: on to the next picture of the folder every three seconds, by the clock
fn view_tick win:i64
  p = as_get(win, I_PLAY)
  if p == 0
    ret
  end
  now = gget(G_TICK)
  if now - p >= 90
    view_step(win, 1)
    as_set(win, I_PLAY, imax(now, 1))
  end
endfn

; where everything is (apps/frame.p): the tools, 1 the picture and 2 what it is called
fn view_tree win:i64
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 6, 3, 4)
  i = fm_tools()
  i = fm_word_tool(1, 100, 85 << 16 | AT_VIEW_PREV, 0)
  i = fm_word_tool(2, 80, 86 << 16 | AT_VIEW_NEXT, 0)
  fm_gap(1)
  i = fm_tool(3, 40, 58 << 16)
  i = fm_tool(4, 40, 83 << 16)
  i = fm_word_tool(5, 64, 0 << 16 | AT_VIEW_FIT, 0)
  el(i, EC_RANK, 4)
  fm_gap(2)
  i = fm_word_tool(6, 96, 212 << 16 | AT_VIEW_TURNL, 0)
  el(i, EC_RANK, 5)
  i = fm_word_tool(7, 104, 190 << 16 | AT_VIEW_TURNR, 0)
  el(i, EC_RANK, 5)
  i = fm_word_tool(8, 64, 181 << 16 | AT_VIEW_CROP, as_get(win, I_SEL))
  el(i, EC_RANK, 6)
  k = 42 << 16 | AT_VIEW_PLAY
  if as_get(win, I_PLAY) != 0
    k = 41 << 16 | AT_VIEW_STOP
  end
  i = fm_word_tool(9, 104, k, sel_flag(imin(as_get(win, I_PLAY), 1), 1))
  el(i, EC_RANK, 5)
  if as_get(win, I_EDIT) != 0
    i = fm_word_tool(10, 116, 34 << 16 | AT_VIEW_SAVE, 0)
  end
  el_close()
  i = fm_part(1, 200, 600, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = fm_part(2, 180, 600, 24)
  el(i, EC_GROW, 1)
  el_close()
endfn
fn view_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  view_tree(win)
  fm_solve(A_IMG, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_IMG, win)
  if as_get(win, I_INO) == 0
    for i 1 10
      fm_off(i, T_W_NOIMG)
    end
  end
  ino = as_get(win, I_INO)
  iw = as_get(win, I_W)
  ih = as_get(win, I_H)
  zoom = as_get(win, I_ZOOM)
  ; stage
  i = fm_at(1)
  vx = fm_x(i)
  vy = fm_y(i)
  vw = imax(fm_w(i), 20)
  vh = imax(fm_h(i), 20)
  i = fm_at(2)
  lx = fm_x(i) + 4
  cy = fm_y(i) + 2
  cw = fm_w(i) - 8
  rrect(vx, vy, vw, vh, pk(8, th_deep(), 235))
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
        ; the pointer pulls a box on what is shown of the picture
        as_set(win, I_PX, ox)
        as_set(win, I_PY, oy)
        as_set(win, I_PZ, z)
        drag_area(12, x0, y0, x1 - x0, y1 - y0)
        if as_get(win, I_SEL) != 0
          sx0 = ox + imin(as_get(win, I_BX0), as_get(win, I_BX1)) * z / 100
          sy0 = oy + imin(as_get(win, I_BY0), as_get(win, I_BY1)) * z / 100
          sx1 = ox + (imax(as_get(win, I_BX0), as_get(win, I_BX1)) + 1) * z / 100
          sy1 = oy + (imax(as_get(win, I_BY0), as_get(win, I_BY1)) + 1) * z / 100
          sx0 = clamp(sx0, x0, x1 - 2)
          sy0 = clamp(sy0, y0, y1 - 2)
          sx1 = clamp(sx1, sx0 + 2, x1)
          sy1 = clamp(sy1, sy0 + 2, y1)
          ; a white line with a dark one inside it shows on any picture
          rrect(sx0, sy0, sx1 - sx0, 2, pk(0, 0xffffff, 256))
          rrect(sx0, sy1 - 2, sx1 - sx0, 2, pk(0, 0xffffff, 256))
          rrect(sx0, sy0, 2, sy1 - sy0, pk(0, 0xffffff, 256))
          rrect(sx1 - 2, sy0, 2, sy1 - sy0, pk(0, 0xffffff, 256))
          rrect(sx0 + 2, sy0 + 2, sx1 - sx0 - 4, 1, pk(0, 0x1b1218, 256))
          rrect(sx0 + 2, sy1 - 3, sx1 - sx0 - 4, 1, pk(0, 0x1b1218, 256))
          rrect(sx0 + 2, sy0 + 2, 1, sy1 - sy0 - 4, pk(0, 0x1b1218, 256))
          rrect(sx1 - 3, sy0 + 2, 1, sy1 - sy0 - 4, pk(0, 0x1b1218, 256))
        end
      end
    end
    ; caption
    if cw <= 0
      ret
    end
    nm = static VTMP
    nn = vfs_name(ino, nm)
    ns = slice nm 0 nn
    cwid = dtf(F_SMALL, lx, cy, ns, fit(imax(cw - 240, 40), mut))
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
    dt(F_SMALL, lx + cwid + 18, cy, cs, mut)
    zn = uw_utoa(cb, 0, z)
    cb[zn] = 37
    zn1 = zn + 1
    zs = slice cb 0 zn1
    zr = lx + cw
    dsr(F_SMALL, zr, cy, zs, mut)
    vm = as_get(win, I_MSG)
    if vm == 1
      dkr(F_SMALL, zr - 60, cy, AT_VIEW_SAVED, ink)
    end
    if vm == 2
      dkr(F_SMALL, zr - 60, cy, AT_VIEW_NOSAVE, 0xff8a99)
    end
    if vm == 3
      dkr(F_SMALL, zr - 60, cy, AT_VIEW_HOWCROP, mut)
    end
  else
    if cw > 0
      fm_word(F_SMALL, lx, cy, AT_VIEW_INFO, fit(cw, mut))
    end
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
  ctx_ctrl(AT_CX_COPY, 57, 99, no)
  ctx_sep()
  ctx_hit(AT_CX_PREV, 0, 1, no)
  ctx_hit(AT_CX_NEXT, 53, 2, no)
  ctx_show(win)
endfn

; what is there again when it is opened the next time (apps/keep.p): the picture, as its file is now, and how large
fn view_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  ino = kp_file(as_get(win, I_INO))
  z = kp_in(as_get(win, I_ZOOM), 0, 10000)
  if kp_back() == 0
    if ino == 0
      kp_none()
    end
    ret
  end
  if ino != 0
    view_load(win, ino)
    as_set(win, I_ZOOM, z)
  end
endfn
