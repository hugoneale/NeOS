; pkg/paint: Paint. A canvas in the desktop's sheet of pictures (pix_new, apps/viewer.p), drawn on with the held pointer (drag_area):
; pencil, brush, eraser, line, box, oval, fill and colour picker, 28 colours, four widths, one step of undo (again: redo), zoom
; 50 to 800 %. Opens PNG, JPEG, BMP and NeOS raw pictures (averaged down to 640 x 480) and saves PNG (apps/picw.p) into Pictures.
; Every name starts with pnt_ or PNT_.
const PNT_SLOT 0
const PNT_TOOL 1
const PNT_COL 2
const PNT_SIZE 3
const PNT_ZOOM 4
; the canvas pixel at the corner of the stage when the canvas is larger than the stage
const PNT_OX 5
const PNT_OY 6
; where that pixel lies, in the coordinates clicks come in
const PNT_CX 7
const PNT_CY 8
; the last point of a stroke, and where a shape began
const PNT_LX 9
const PNT_LY 10
const PNT_AX 11
const PNT_AY 12
const PNT_DIRTY 13
const PNT_INO 14
; 0 the canvas, 1 the list of pictures to open
const PNT_MODE 15
const PNT_FILL 16
; 1 when there is a step to take back
const PNT_CAN 17
; what the shape being pulled covers now: x0 y0 x1 y1 (x1 < x0: nothing)
const PNT_BX0 18
const PNT_BY0 19
const PNT_BX1 20
const PNT_BY1 21
const PNT_MSG 22
; the box that changed and is not yet told (y1 <= y0: none), with PNT_RX0 and PNT_RX1
const PNT_RY0 23
const PNT_RY1 24
; the stage's size, for the arrows
const PNT_SW 25
const PNT_SH 26
const PNT_NLIST 27
const PNT_RX0 28
const PNT_RX1 29
const PNT_CW 640
const PNT_CH 480
; the canvas before the last step
static PNT_U 1228800
; the fill's waiting pixels, y << 16 | x
static PNT_Q 1228800
static PNT_L 16384
static PNT_B 128

fn pnt_w win:i64 -> i64
  ret pix_w(as_get(win, PNT_SLOT))
endfn

fn pnt_h win:i64 -> i64
  ret pix_h(as_get(win, PNT_SLOT))
endfn

; colour i of the palette
fn pnt_pal i:i64 -> i64
  if i < 14
    if i == 0
      ret 0x000000
    end
    if i == 1
      ret 0x5c5c66
    end
    if i == 2
      ret 0x8b1a2b
    end
    if i == 3
      ret 0xc8102e
    end
    if i == 4
      ret 0xf2681f
    end
    if i == 5
      ret 0xf6c343
    end
    if i == 6
      ret 0x2e9e4f
    end
    if i == 7
      ret 0x1aa5a5
    end
    if i == 8
      ret 0x1f6fe0
    end
    if i == 9
      ret 0x2a3fa8
    end
    if i == 10
      ret 0x7b3fc4
    end
    if i == 11
      ret 0xd9409a
    end
    if i == 12
      ret 0x7a4a2a
    end
    ret 0x2b1d4a
  end
  if i == 14
    ret 0xffffff
  end
  if i == 15
    ret 0xb8b8c2
  end
  if i == 16
    ret 0xe08a95
  end
  if i == 17
    ret 0xff8a99
  end
  if i == 18
    ret 0xffb27d
  end
  if i == 19
    ret 0xffe9a8
  end
  if i == 20
    ret 0x9be0ae
  end
  if i == 21
    ret 0x9fe3e0
  end
  if i == 22
    ret 0x9cc4ff
  end
  if i == 23
    ret 0xa9b4f0
  end
  if i == 24
    ret 0xcbaaf2
  end
  if i == 25
    ret 0xf3b1dc
  end
  if i == 26
    ret 0xd2a679
  end
  ret 0xfdf6f6
endfn

fn pnt_width win:i64 -> i64
  s = as_get(win, PNT_SIZE)
  if s == 0
    ret 1
  end
  if s == 1
    ret 4
  end
  if s == 2
    ret 9
  end
  ret 18
endfn

; the box x0 y0 up to x1 y1 has changed
fn pnt_mark win:i64 x0:i64 y0:i64 x1:i64 y1:i64
  x0 = imax(x0, 0)
  y0 = imax(y0, 0)
  x1 = imin(x1, pnt_w(win))
  y1 = imin(y1, pnt_h(win))
  if y1 <= y0
    ret
  end
  if x1 <= x0
    ret
  end
  if as_get(win, PNT_RY1) > as_get(win, PNT_RY0)
    x0 = imin(x0, as_get(win, PNT_RX0))
    y0 = imin(y0, as_get(win, PNT_RY0))
    x1 = imax(x1, as_get(win, PNT_RX1))
    y1 = imax(y1, as_get(win, PNT_RY1))
  end
  as_set(win, PNT_RX0, x0)
  as_set(win, PNT_RY0, y0)
  as_set(win, PNT_RX1, x1)
  as_set(win, PNT_RY1, y1)
endfn

fn pnt_rows win:i64 y0:i64 y1:i64
  pnt_mark(win, 0, y0, pnt_w(win), y1)
endfn

fn pnt_flush win:i64
  a = as_get(win, PNT_RY0)
  b = as_get(win, PNT_RY1)
  if b > a
    pix_part(as_get(win, PNT_SLOT), (as_get(win, PNT_RX0) << 32) | a, (as_get(win, PNT_RX1) << 32) | b)
  end
  as_set(win, PNT_RY0, 0)
  as_set(win, PNT_RY1, 0)
endfn

; the box x0 y0 .. x1 y1 (both in it) in one colour, cut to the canvas
fn pnt_box win:i64 x0:i64 y0:i64 x1:i64 y1:i64 c:i64
  x0 = imax(x0, 0)
  y0 = imax(y0, 0)
  x1 = imin(x1, pnt_w(win) - 1)
  y1 = imin(y1, pnt_h(win) - 1)
  if x1 < x0
    ret
  end
  if y1 < y0
    ret
  end
  im = static VIMG
  base = pix_at(as_get(win, PNT_SLOT))
  y1 += 1
  x1 += 1
  for yy y0 y1
    row = base + yy * PIX_W
    for xx x0 x1
      im.u32[row + xx] = c
    end
  end
  pnt_mark(win, x0, y0, x1, y1)
endfn

; a round dot d pixels across with its middle at x y
fn pnt_dot win:i64 x:i64 y:i64 d:i64 c:i64
  if d <= 1
    pnt_box(win, x, y, x, y, c)
    ret
  end
  w = pnt_w(win)
  h = pnt_h(win)
  im = static VIMG
  base = pix_at(as_get(win, PNT_SLOT))
  ; twice the distances, so that an even width has its middle between pixels
  r2 = d * d
  x0 = x - d / 2
  y0 = y - d / 2
  for j 0 d
    yy = y0 + j
    if yy >= 0
      if yy < h
        dy = 2 * j + 1 - d
        row = base + yy * PIX_W
        for i 0 d
          xx = x0 + i
          if xx >= 0
            if xx < w
              dx = 2 * i + 1 - d
              if dx * dx + dy * dy <= r2
                im.u32[row + xx] = c
              end
            end
          end
        end
      end
    end
  end
  pnt_mark(win, x0, y0, x0 + d, y0 + d)
endfn

; a line of dots from the last point to x y
fn pnt_line win:i64 x0:i64 y0:i64 x1:i64 y1:i64 dc:i64
  d = dc >> 32
  c = dc & 0xffffff
  dx = x1 - x0
  sx = 1
  if dx < 0
    dx = 0 - dx
    sx = 0 - 1
  end
  dy = y1 - y0
  sy = 1
  if dy < 0
    dy = 0 - dy
    sy = 0 - 1
  end
  e = dx - dy
  n = dx + dy + 1
  for i 0 n
    pnt_dot(win, x0, y0, d, c)
    if x0 == x1
      if y0 == y1
        break
      end
    end
    e2 = 2 * e
    if e2 > 0 - dy
      e -= dy
      x0 += sx
    end
    if e2 < dx
      e += dx
      y0 += sy
    end
  end
endfn

; the oval that fills the box x0 y0 .. x1 y1: its rim t pixels wide, or all of it when t is 0
fn pnt_oval win:i64 xy0:i64 xy1:i64 t:i64 c:i64
  x0 = xy0 >> 32
  y0 = xy0 & 0xffffffff
  x1 = xy1 >> 32
  y1 = xy1 & 0xffffffff
  a = x1 - x0 + 1
  b = y1 - y0 + 1
  a2 = a * a
  b2 = b * b
  ia = a - 2 * t
  ib = b - 2 * t
  if t == 0
    ia = 0
  end
  w = pnt_w(win)
  h = pnt_h(win)
  im = static VIMG
  base = pix_at(as_get(win, PNT_SLOT))
  ya = imax(y0, 0)
  yb = imin(y1 + 1, h)
  xa = imax(x0, 0)
  xb = imin(x1 + 1, w)
  for yy ya yb
    dy = 2 * yy - y0 - y1
    row = base + yy * PIX_W
    for xx xa xb
      dx = 2 * xx - x0 - x1
      if dx * dx * b2 + dy * dy * a2 <= a2 * b2
        in = 0
        if ia > 0
          if ib > 0
            if dx * dx * ib * ib + dy * dy * ia * ia < ia * ia * ib * ib
              in = 1
            end
          end
        end
        if in == 0
          im.u32[row + xx] = c
        end
      end
    end
  end
  pnt_mark(win, xa, ya, xb, yb)
endfn

; fill what touches x y and has its colour
fn pnt_fill win:i64 x:i64 y:i64 c:i64
  w = pnt_w(win)
  h = pnt_h(win)
  im = static VIMG
  base = pix_at(as_get(win, PNT_SLOT))
  old = im.u32[base + y * PIX_W + x]
  if old == c
    ret
  end
  q = static PNT_Q
  cap = len(q) / 4
  q.u32[0] = (y << 16) | x
  im.u32[base + y * PIX_W + x] = c
  hd = 0
  tl = 1
  while hd < tl
    v = q.u32[hd]
    hd += 1
    px = v & 65535
    py = v >> 16
    for k 0 4
      nx = px
      ny = py
      if k == 0
        nx = px - 1
      end
      if k == 1
        nx = px + 1
      end
      if k == 2
        ny = py - 1
      end
      if k == 3
        ny = py + 1
      end
      if nx >= 0
        if nx < w
          if ny >= 0
            if ny < h
              if im.u32[base + ny * PIX_W + nx] == old
                if tl < cap
                  im.u32[base + ny * PIX_W + nx] = c
                  q.u32[tl] = (ny << 16) | nx
                  tl += 1
                end
              end
            end
          end
        end
      end
    end
  end
  pnt_rows(win, 0, h)
endfn

; keep the canvas as it is, for Undo
fn pnt_keep win:i64
  w = pnt_w(win)
  h = pnt_h(win)
  im = static VIMG
  u = static PNT_U
  base = pix_at(as_get(win, PNT_SLOT))
  for yy 0 h
    row = base + yy * PIX_W
    o = yy * PNT_CW
    for xx 0 w
      u.u32[o + xx] = im.u32[row + xx]
    end
  end
  as_set(win, PNT_CAN, 1)
  as_set(win, PNT_DIRTY, 1)
endfn

; the kept canvas and the one shown change places: undo, and undo of that
fn pnt_undo win:i64
  if as_get(win, PNT_CAN) == 0
    ret
  end
  w = pnt_w(win)
  h = pnt_h(win)
  im = static VIMG
  u = static PNT_U
  base = pix_at(as_get(win, PNT_SLOT))
  for yy 0 h
    row = base + yy * PIX_W
    o = yy * PNT_CW
    for xx 0 w
      t = u.u32[o + xx]
      u.u32[o + xx] = im.u32[row + xx]
      im.u32[row + xx] = t
    end
  end
  as_set(win, PNT_DIRTY, 1)
  pnt_rows(win, 0, h)
endfn

; put back what the shape being pulled covered
fn pnt_unshape win:i64
  x0 = imax(as_get(win, PNT_BX0), 0)
  y0 = imax(as_get(win, PNT_BY0), 0)
  x1 = imin(as_get(win, PNT_BX1) + 1, pnt_w(win))
  y1 = imin(as_get(win, PNT_BY1) + 1, pnt_h(win))
  if x1 <= x0
    ret
  end
  if y1 <= y0
    ret
  end
  im = static VIMG
  u = static PNT_U
  base = pix_at(as_get(win, PNT_SLOT))
  for yy y0 y1
    row = base + yy * PIX_W
    o = yy * PNT_CW
    for xx x0 x1
      im.u32[row + xx] = u.u32[o + xx]
    end
  end
  pnt_mark(win, x0, y0, x1, y1)
endfn

; the shape of the chosen tool from where the pull began to x y
fn pnt_shape win:i64 x:i64 y:i64
  pnt_unshape(win)
  t = as_get(win, PNT_TOOL)
  d = pnt_width(win)
  c = as_get(win, PNT_COL)
  ax = as_get(win, PNT_AX)
  ay = as_get(win, PNT_AY)
  x0 = imin(ax, x)
  y0 = imin(ay, y)
  x1 = imax(ax, x)
  y1 = imax(ay, y)
  as_set(win, PNT_BX0, x0 - d)
  as_set(win, PNT_BY0, y0 - d)
  as_set(win, PNT_BX1, x1 + d)
  as_set(win, PNT_BY1, y1 + d)
  if t == 3
    pnt_line(win, ax, ay, x, y, (d << 32) | c)
  end
  if t == 4
    if as_get(win, PNT_FILL) != 0
      pnt_box(win, x0, y0, x1, y1, c)
    else
      d = imin(d, imin(x1 - x0, y1 - y0) / 2 + 1)
      pnt_box(win, x0, y0, x1, y0 + d - 1, c)
      pnt_box(win, x0, y1 - d + 1, x1, y1, c)
      pnt_box(win, x0, y0, x0 + d - 1, y1, c)
      pnt_box(win, x1 - d + 1, y0, x1, y1, c)
    end
  end
  if t == 5
    if as_get(win, PNT_FILL) != 0
      d = 0
    end
    pnt_oval(win, (x0 << 32) | y0, (x1 << 32) | y1, d, c)
  end
endfn

; a white canvas of the full size (a new slot is white)
fn pnt_blank win:i64
  s = as_get(win, PNT_SLOT)
  if s != 0
    pix_free(s)
  end
  s = pix_new(win, PNT_CW, PNT_CH)
  as_set(win, PNT_SLOT, s)
  as_set(win, PNT_INO, 0)
  as_set(win, PNT_DIRTY, 0)
  as_set(win, PNT_CAN, 0)
  as_set(win, PNT_OX, 0)
  as_set(win, PNT_OY, 0)
  as_set(win, PNT_MSG, 0)
  if s == 0
    as_set(win, PNT_MSG, 3)
    ret
  end
endfn

fn pnt_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  as_set(win, PNT_ZOOM, 100)
  as_set(win, PNT_TOOL, 1)
  as_set(win, PNT_SIZE, 1)
  as_set(win, PNT_COL, 0xc8102e)
  pnt_blank(win)
endfn

; picture file ino becomes the canvas
fn pnt_open win:i64 ino:i64
  as_set(win, PNT_MODE, 0)
  if pic_open(ino) != 0
    as_set(win, PNT_MSG, 4)
    ret
  end
  s = as_get(win, PNT_SLOT)
  if s != 0
    pix_free(s)
  end
  s = pix_keep(win)
  as_set(win, PNT_SLOT, s)
  if s == 0
    as_set(win, PNT_MSG, 3)
    ret
  end
  as_set(win, PNT_INO, ino)
  as_set(win, PNT_DIRTY, 0)
  as_set(win, PNT_CAN, 0)
  as_set(win, PNT_OX, 0)
  as_set(win, PNT_OY, 0)
  as_set(win, PNT_MSG, 0)
  ; a small picture is shown as large as the full canvas would be
  z = 100
  while z < 800
    if pix_w(s) * z * 2 > PNT_CW * 100
      break
    end
    if pix_h(s) * z * 2 > PNT_CH * 100
      break
    end
    z = z * 2
  end
  as_set(win, PNT_ZOOM, z)
endfn

fn pnt_unsaved win:i64 -> i64
  ret as_get(win, PNT_DIRTY)
endfn

; the Pictures folder, or 0
fn pnt_dir -> i64
  b = static ATB
  n = atext(AT_PNT_DIR)
  s = slice b 0 n
  ret afs_resolve(1, s)
endfn

; a name nobody has in dir: "Painting.png", "Painting 2.png" ... into PNT_B; returns its length
fn pnt_name dir:i64 -> i64
  b = static PNT_B
  a = static ATB
  for k 1 1000
    n = atext(AT_PNT_NAME)
    for i 0 n
      b[i] = a[i]
    end
    if k > 1
      b[n] = 32
      n = uw_utoa(b, n + 1, k)
    end
    b[n] = 46
    b[n + 1] = 112
    b[n + 2] = 110
    b[n + 3] = 103
    n += 4
    s = slice b 0 n
    if vfs_find(dir, s) == 0
      ret n
    end
  end
  ret 0
endfn

; the canvas as a PNG: over the file it came from when that is a PNG, into a new file in Pictures otherwise
fn pnt_save win:i64
  s = as_get(win, PNT_SLOT)
  if s == 0
    ret
  end
  n = pnw_png(pix_at(s), pix_w(s), pix_h(s))
  if n == 0
    as_set(win, PNT_MSG, 2)
    ret
  end
  ino = as_get(win, PNT_INO)
  made = 0
  if ino != 0
    if name_ext(ino, 112, 110, 103) == 0
      ino = 0
    end
  end
  if ino == 0
    dir = pnt_dir()
    if dir == 0
      as_set(win, PNT_MSG, 2)
      ret
    end
    m = pnt_name(dir)
    b = static PNT_B
    nm = slice b 0 m
    ino = vfs_make(dir, nm, VKIND_FILE)
    made = 1
    if ino == 0
      as_set(win, PNT_MSG, 2)
      ret
    end
  end
  o = static PNWO
  d = slice o 0 n
  if afs_put(ino, d, n) == 0
    if made != 0
      r = vfs_remove(ino)
    end
    as_set(win, PNT_MSG, 2)
    ret
  end
  as_set(win, PNT_INO, ino)
  as_set(win, PNT_DIRTY, 0)
  as_set(win, PNT_MSG, 1)
endfn

fn pnt_zoom win:i64 d:i64
  z = as_get(win, PNT_ZOOM)
  if d > 0
    z = imin(z * 2, 800)
  else
    z = imax(z / 2, 50)
  end
  as_set(win, PNT_ZOOM, z)
endfn

; move what the stage shows by dx dy canvas pixels
fn pnt_move win:i64 dx:i64 dy:i64
  z = as_get(win, PNT_ZOOM)
  mx = imax(pnt_w(win) - as_get(win, PNT_SW) * 100 / z, 0)
  my = imax(pnt_h(win) - as_get(win, PNT_SH) * 100 / z, 0)
  as_set(win, PNT_OX, clamp(as_get(win, PNT_OX) + dx, 0, mx))
  as_set(win, PNT_OY, clamp(as_get(win, PNT_OY) + dy, 0, my))
endfn

; the pointer on the canvas: ph 1 the button went down, 2 it moved, 3 it came up
fn pnt_stroke win:i64 ph:i64 sx:i64 sy:i64
  if as_get(win, PNT_SLOT) == 0
    ret
  end
  z = as_get(win, PNT_ZOOM)
  x = as_get(win, PNT_OX) + (sx - as_get(win, PNT_CX)) * 100 / z
  y = as_get(win, PNT_OY) + (sy - as_get(win, PNT_CY)) * 100 / z
  x = clamp(x, 0, pnt_w(win) - 1)
  y = clamp(y, 0, pnt_h(win) - 1)
  t = as_get(win, PNT_TOOL)
  c = as_get(win, PNT_COL)
  d = pnt_width(win)
  if t == 2
    c = 0xffffff
    d = d * 2
  end
  if t == 0
    d = imin(d, 2)
    if as_get(win, PNT_SIZE) == 0
      d = 1
    end
  end
  as_set(win, PNT_MSG, 0)
  if ph == 1
    if t == 7
      im = static VIMG
      as_set(win, PNT_COL, im.u32[pix_at(as_get(win, PNT_SLOT)) + y * PIX_W + x] & 0xffffff)
      ret
    end
    pnt_keep(win)
    as_set(win, PNT_LX, x)
    as_set(win, PNT_LY, y)
    as_set(win, PNT_AX, x)
    as_set(win, PNT_AY, y)
    as_set(win, PNT_BX1, 0 - 1)
    as_set(win, PNT_BX0, 0)
    if t == 6
      pnt_fill(win, x, y, c)
    end
    if t <= 2
      pnt_dot(win, x, y, d, c)
    end
    if t >= 3
      if t <= 5
        pnt_shape(win, x, y)
      end
    end
  else
    if t <= 2
      pnt_line(win, as_get(win, PNT_LX), as_get(win, PNT_LY), x, y, (d << 32) | c)
      as_set(win, PNT_LX, x)
      as_set(win, PNT_LY, y)
    end
    if t >= 3
      if t <= 5
        pnt_shape(win, x, y)
      end
    end
  end
  pnt_flush(win)
endfn

; the pictures in the Pictures folder into PNT_L; returns how many (at most 14 are shown)
fn pnt_list -> i64
  dir = pnt_dir()
  if dir == 0
    ret 0
  end
  l = static PNT_L
  s = slice l 0 16384
  n = imin(vfs_list(dir, s), 2040)
  m = 0
  for i 0 n
    c = l.u64[i]
    if file_kind(c) == 2
      l.u64[m] = c
      m += 1
    end
  end
  ret m
endfn

fn pnt_click win:i64 hit:i64 x:i64 y:i64
  ph = hit >> 12
  id = hit & 4095
  if id == 30
    if ph != 0
      pnt_stroke(win, ph, x, y)
    end
    ret
  end
  if ph != 0
    ret
  end
  if id == 1
    pnt_blank(win)
    as_set(win, PNT_MODE, 0)
  end
  if id == 2
    as_set(win, PNT_MODE, 1 - as_get(win, PNT_MODE))
    as_set(win, PNT_MSG, 0)
  end
  if id == 3
    pnt_save(win)
  end
  if id == 4
    pnt_undo(win)
    pnt_flush(win)
  end
  if id == 5
    pnt_zoom(win, 0 - 1)
  end
  if id == 6
    pnt_zoom(win, 1)
  end
  if id >= 10
    if id < 18
      as_set(win, PNT_TOOL, id - 10)
    end
  end
  if id >= 20
    if id < 24
      as_set(win, PNT_SIZE, id - 20)
    end
  end
  if id == 24
    as_set(win, PNT_FILL, 1 - as_get(win, PNT_FILL))
  end
  if id >= 40
    if id < 68
      as_set(win, PNT_COL, pnt_pal(id - 40))
    end
  end
  if id >= 100
    if id < 114
      l = static PNT_L
      n = pnt_list()
      if id - 100 < n
        pnt_open(win, l.u64[id - 100])
      end
    end
  end
endfn

; the picture on the clipboard is laid on the canvas, its corner at the corner of what is seen. Undo takes it back. On an empty new canvas
; it becomes the canvas
fn pnt_paste win:i64
  if clip_kind() != 1
    ret
  end
  if pic_clip() != 0
    as_set(win, PNT_MSG, 4)
    ret
  end
  s = as_get(win, PNT_SLOT)
  if s == 0
    ret
  end
  if as_get(win, PNT_DIRTY) + as_get(win, PNT_INO) + as_get(win, PNT_CAN) == 0
    pix_free(s)
    s = pix_keep(win)
    as_set(win, PNT_SLOT, s)
    if s == 0
      as_set(win, PNT_MSG, 3)
      ret
    end
    as_set(win, PNT_DIRTY, 1)
    ret
  end
  t = pix_keep(win)
  if t == 0
    as_set(win, PNT_MSG, 3)
    ret
  end
  pnt_keep(win)
  im = static VIMG
  ox = as_get(win, PNT_OX)
  oy = as_get(win, PNT_OY)
  w = imin(pix_w(t), pnt_w(win) - ox)
  h = imin(pix_h(t), pnt_h(win) - oy)
  from = pix_at(t)
  to = pix_at(s) + oy * PIX_W + ox
  for y 0 h
    for x 0 w
      im.u32[to + y * PIX_W + x] = im.u32[from + y * PIX_W + x]
    end
  end
  pix_free(t)
  pix_touch(s, oy, oy + h)
endfn
fn pnt_key win:i64 c:i64 mods:i64
  if mods & 4 != 0
    if c == 99
      s = as_get(win, PNT_SLOT)
      if s != 0
        r = pic_copy(pix_at(s), pix_w(s) << 16 | pix_h(s), 0, 0)
      end
    end
    if c == 118
      pnt_paste(win)
    end
    if c == 122
      pnt_undo(win)
      pnt_flush(win)
    end
    if c == 115
      pnt_save(win)
    end
    if c == 110
      pnt_blank(win)
    end
    if c == 111
      as_set(win, PNT_MODE, 1 - as_get(win, PNT_MODE))
    end
    ret
  end
  if c == 27
    as_set(win, PNT_MODE, 0)
  end
  if c == 43
    pnt_zoom(win, 1)
  end
  if c == 61
    pnt_zoom(win, 1)
  end
  if c == 45
    pnt_zoom(win, 0 - 1)
  end
  st = 3200 / as_get(win, PNT_ZOOM)
  if c == 200
    pnt_move(win, 0 - st, 0)
  end
  if c == 201
    pnt_move(win, st, 0)
  end
  if c == 202
    pnt_move(win, 0, 0 - st)
  end
  if c == 203
    pnt_move(win, 0, st)
  end
  ; the tools by their letters
  if c == 112
    as_set(win, PNT_TOOL, 0)
  end
  if c == 98
    as_set(win, PNT_TOOL, 1)
  end
  if c == 101
    as_set(win, PNT_TOOL, 2)
  end
  if c == 108
    as_set(win, PNT_TOOL, 3)
  end
  if c == 114
    as_set(win, PNT_TOOL, 4)
  end
  if c == 111
    as_set(win, PNT_TOOL, 5)
  end
  if c == 102
    as_set(win, PNT_TOOL, 6)
  end
  if c == 105
    as_set(win, PNT_TOOL, 7)
  end
endfn

; where everything is (apps/frame.p): the file's tools with 1 how large it is shown and 2 its name; what is painted with, 3 how wide,
; 4 filled or not, beside 5 the picture; below 6 the colour, 7 the palette and 8 what there is to say
fn pnt_tree win:i64 h:i64
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 4, 3, 3)
  i = fm_tools()
  el_pad(i, 0, 0, 1)
  i = fm_word_tool(1, 70, 5 << 16 | AT_PNT_NEW, 0)
  i = fm_word_tool(2, 76, 1 << 16 | AT_PNT_OPEN, as_get(win, PNT_MODE))
  i = fm_word_tool(3, 70, 34 << 16 | AT_PNT_SAVE, 0)
  i = fm_word_tool(4, 74, 212 << 16 | AT_PNT_UNDO, 0)
  fm_gap(1)
  i = fm_tool(5, 40, 58 << 16)
  el(i, EC_RANK, 4)
  i = fm_tool(6, 40, 83 << 16)
  el(i, EC_RANK, 4)
  i = fm_part(1, 48, 48, 36)
  el(i, EC_RANK, 5)
  i = fm_part(2, 90, 160, 36)
  el(i, EC_GROW, 1)
  el(i, EC_RANK, 6)
  el_close()
  i = el_open(EK_ROW, 9)
  el_pad(i, 0, 0, 4)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = el_open(EK_COL, 10)
  el_pad(i, 0, 0, 1)
  for k 0 8
    hot_set(sel_flag(as_get(win, PNT_TOOL), k))
    i = fm_tool(10 + k, 92, AT_PNT_T0 + k)
  end
  i = fm_part(3, 92, 92, 78)
  i = fm_part(4, 92, 92, 34)
  el_close()
  i = fm_part(5, 200, 600, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
  i = el_open(EK_ROW, 11)
  el_pad(i, 0, 0, 4)
  el(i, EC_GROW, 1)
  i = fm_part(6, 92, 92, 52)
  i = fm_part(7, 224, 392, 52)
  i = fm_part(8, 80, 300, 52)
  el(i, EC_GROW, 1)
  el(i, EC_RANK, 5)
  el_close()
  el_close()
endfn
fn pnt_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  b = static PNT_B
  pnt_tree(win, h)
  fm_solve(A_PAINT, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_PAINT, win)
  i = fm_at(1)
  if fm_w(i) != 0
    n = uw_utoa(b, 0, as_get(win, PNT_ZOOM))
    b[n] = 37
    n1 = n + 1
    zs = slice b 0 n1
    dt(F_SMALL, fm_x(i) + 4, fm_y(i) + 10, zs, mut)
  end
  ; the file's name, or that there is none yet
  i = fm_at(2)
  if fm_w(i) != 0
    ino = as_get(win, PNT_INO)
    if ino != 0
      nn = vfs_name(ino, b)
      ns = slice b 0 nn
      dsr(F_SMALL, fm_x(i) + fm_w(i), fm_y(i) + 10, ns, mut)
    else
      dkr(F_SMALL, fm_x(i) + fm_w(i), fm_y(i) + 10, AT_PNT_UNTITLED, mut)
    end
  end
  ; how wide the brush is, and whether shapes are filled
  i = fm_at(3)
  if fm_w(i) != 0
    for k 0 4
      bx = fm_x(i) + (k % 2) * 48
      by = fm_y(i) + (k / 2) * 40
      row_bg(bx, by, 44, 36, sel_flag(as_get(win, PNT_SIZE), k))
      d = 2 + k * 5
      rrect(bx + 22 - d / 2, by + 18 - d / 2, d, d, pk(d / 2, ink, 256))
      hit(20 + k, bx, by, 44, 36)
    end
  end
  i = fm_at(4)
  if fm_w(i) != 0
    toggle(24, fm_x(i), fm_y(i) + 2, as_get(win, PNT_FILL))
    dk(F_SMALL, fm_x(i) + 52, fm_y(i) + 8, AT_PNT_FILLED, mut)
  end
  ; the stage
  i = fm_at(5)
  sx = fm_x(i)
  sy = fm_y(i)
  sw = imax(fm_w(i), 20)
  sh = imax(fm_h(i), 20)
  as_set(win, PNT_SW, sw)
  as_set(win, PNT_SH, sh)
  rrect(sx, sy, sw, sh, pk(8, th_deep(), 235))
  msg = as_get(win, PNT_MSG)
  s = as_get(win, PNT_SLOT)
  if as_get(win, PNT_MODE) != 0
    dk(F_BODY, sx + 20, sy + 16, AT_PNT_PICK, 0xfdf6f6)
    l = static PNT_L
    n = imin(pnt_list(), 14)
    if n == 0
      dk(F_SMALL, sx + 20, sy + 52, AT_PNT_NONE, 0xb9a2a8)
    end
    for i 0 n
      ry = sy + 48 + i * 28
      if ry + 28 < sy + sh
        f = l.u64[i]
        nn = vfs_name(f, b)
        ns = slice b 0 nn
        fw = dtf(F_BODY, sx + 28, ry + 4, ns, fit(sw - 60, 0xfdf6f6))
        hit(100 + i, sx + 12, ry, sw - 24, 28)
      end
    end
  else
    if s != 0
      z = as_get(win, PNT_ZOOM)
      cw = pix_w(s)
      ch = pix_h(s)
      dw = cw * z / 100
      dh = ch * z / 100
      ox = 0
      oy = 0
      cx = sx + 6
      cy = sy + 6
      vw = sw - 12
      vh = sh - 12
      if dw <= vw
        cx += (vw - dw) / 2
        vw = dw
      else
        ox = clamp(as_get(win, PNT_OX), 0, cw - vw * 100 / z)
      end
      if dh <= vh
        cy += (vh - dh) / 2
        vh = dh
      else
        oy = clamp(as_get(win, PNT_OY), 0, ch - vh * 100 / z)
      end
      as_set(win, PNT_OX, ox)
      as_set(win, PNT_OY, oy)
      as_set(win, PNT_CX, cx)
      as_set(win, PNT_CY, cy)
      pix_draw(s, cx, cy, (vw << 16) | vh, (ox << 32) | oy, z)
      drag_area(30, cx, cy, vw, vh)
      carry_area(30, cx, cy, vw, vh, 8)
    end
  end
  ; the colour in use, the palette, and what there is to say
  i = fm_at(6)
  if fm_w(i) != 0
    px = fm_x(i)
    py = fm_y(i)
    rrect(px, py, 92, 52, pk(8, th_line(), 256))
    rrect(px + 2, py + 2, 88, 48, pk(7, as_get(win, PNT_COL), 256))
  end
  i = fm_at(7)
  if fm_w(i) != 0
    ; fourteen beside each other where there is room
    g = clamp(fm_w(i) / 14, 16, 28)
    for k 0 28
      bx = fm_x(i) + (k % 14) * g
      by = fm_y(i) + (k / 14) * 28
      c = pnt_pal(k)
      rrect(bx, by, g - 4, 24, pk(6, th_line(), 256))
      rrect(bx + 1, by + 1, g - 6, 22, pk(5, c, 256))
      if c == as_get(win, PNT_COL)
        rrect(bx + g / 2 - 6, by + 8, 8, 8, pk(4, c ^ 0xffffff, 256))
      end
      hit(40 + k, bx, by, g - 4, 24)
    end
  end
  k = AT_PNT_KEYS
  col = mut
  if msg == 1
    k = AT_PNT_SAVED
    col = ink
  end
  if msg == 2
    k = AT_PNT_NOROOM
    col = 0xff8a99
  end
  if msg == 3
    k = AT_PNT_NOPIC
    col = 0xff8a99
  end
  if msg == 4
    k = AT_PNT_BAD
    col = 0xff8a99
  end
  i = fm_at(8)
  if fm_w(i) != 0
    fm_word(F_SMALL, fm_x(i), fm_y(i) + 16, k, fit(fm_w(i), col))
  end
endfn

; a row of the canvas as it is kept: the runs of one colour, or, where that would be longer, 8 pixels in 3 numbers
fn pnt_row row:i64 w:i64
  im = static VIMG
  n = 0
  if kp_back() == 0
    last = 0 - 1
    for x 0 w
      c = im.u32[row + x]
      if c != last
        n += 1
        last = c
      end
    end
    if n > (w + 7) / 8 * 3
      n = 0
    end
  end
  n = kp_in(n, 0, w)
  if n != 0
    x = 0
    for k 0 n
      e = x
      v = 0
      if kp_back() == 0
        c = im.u32[row + x]
        while e < w
          if im.u32[row + e] != c
            break
          end
          e += 1
        end
        v = c | (e - x) << 32
      end
      v = kp_word(v)
      if kp_back() != 0
        e = imin(x + (v >> 32 & 0xffff), w)
        for i x e
          im.u32[row + i] = v & 0xffffff
        end
      end
      x = e
    end
    ret
  end
  x = 0
  while x < w
    a = 0
    b = 0
    c = 0
    if kp_back() == 0
      for i 0 8
        p = 0
        if x + i < w
          p = im.u32[row + x + i] & 0xffffff
        end
        if i < 3
          a = a | p << (i * 24)
        end
        if i == 2
          b = p >> 16
        end
        if i > 2
          if i < 6
            b = b | p << (i * 24 - 64)
          end
        end
        if i == 5
          c = p >> 8
        end
        if i > 5
          c = c | p << (i * 24 - 128)
        end
      end
    end
    a = kp_word(a)
    b = kp_word(b)
    c = kp_word(c)
    if kp_back() != 0
      for i 0 8
        p = 0
        if x + i < w
          if i < 2
            p = a >> (i * 24)
          end
          if i == 2
            p = (a >> 48) & 0xffff | b << 16
          end
          if i > 2
            if i < 5
              p = b >> (i * 24 - 64)
            end
          end
          if i == 5
            p = (b >> 56) & 255 | c << 8
          end
          if i > 5
            p = c >> (i * 24 - 128)
          end
          im.u32[row + x + i] = p & 0xffffff
        end
      end
    end
    x += 8
  end
endfn
; what is there again when it is opened the next time (apps/keep.p): the picture as its file is now, or, when it was not saved, every pixel;
; the tool, the colour and the place. The step that can be undone is not
fn pnt_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  s = as_get(win, PNT_SLOT)
  d = as_get(win, PNT_DIRTY)
  if s == 0
    d = 0
  end
  d = kp_in(d, 0, 1)
  ino = kp_file(as_get(win, PNT_INO))
  tool = kp_in(as_get(win, PNT_TOOL), 0, 20)
  col = kp_in(as_get(win, PNT_COL), 0, 0xffffff)
  size = kp_in(as_get(win, PNT_SIZE), 0, 3)
  fill = kp_in(as_get(win, PNT_FILL), 0, 1)
  z = kp_in(as_get(win, PNT_ZOOM), 25, 800)
  ox = kp_in(as_get(win, PNT_OX), 0, PNT_CW)
  oy = kp_in(as_get(win, PNT_OY), 0, PNT_CH)
  if d != 0
    w = kp_in(pnt_w(win), 1, PNT_CW)
    h = kp_in(pnt_h(win), 1, PNT_CH)
    if kp_back() != 0
      if s != 0
        pix_free(s)
      end
      s = pix_new(win, w, h)
      as_set(win, PNT_SLOT, s)
      if s == 0
        as_set(win, PNT_MSG, 3)
        ret
      end
    end
    base = pix_at(s)
    for y 0 h
      pnt_row(base + y * PIX_W, w)
    end
  end
  if kp_back() == 0
    ret
  end
  if kp_isbad() != 0
    pnt_blank(win)
    ret
  end
  if d != 0
    as_set(win, PNT_INO, ino)
    as_set(win, PNT_DIRTY, 1)
    pnt_rows(win, 0, pnt_h(win))
  else
    if ino != 0
      pnt_open(win, ino)
    end
  end
  as_set(win, PNT_TOOL, tool)
  as_set(win, PNT_COL, col)
  as_set(win, PNT_SIZE, size)
  as_set(win, PNT_FILL, fill)
  as_set(win, PNT_ZOOM, z)
  as_set(win, PNT_OX, ox)
  as_set(win, PNT_OY, oy)
endfn
