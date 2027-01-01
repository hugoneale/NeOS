; apps/pic.p: PNG and JPEG decoding for the Image Viewer. Whole numbers only, no allocation, and every read is bounded by the file, so
; a damaged or hostile file ends in an error, never in a fault or an endless loop.
;   PNG   every colour type and bit depth, palettes, transparency (shown over white), interlaced files; the checksum of the data is checked
;   JPEG  baseline and progressive, grey or colour, any sub-sampling, restart markers, and the camera's orientation mark
; pic_load base size: the file's bytes are VD[base .. base + size). 0: the picture is in VIMG (rows of PIX_W pixels, 0xRRGGBB, from the
; pixel PIXG[0] on: the Image Viewer's place unless pix_keep says another), its size in
; PC_OW and PC_OH; 1: damaged or not supported; 2: too large. A picture larger than IMW x IMH is averaged down to fit.
const IMW 640
const IMH 480
const PIC_MAX 16384
; VIMG is one sheet of PIX_W x PIX_H pixels that every picture on the desktop lies in: slot 0, IMW x IMH at its corner, is the Image
; Viewer's, and up to 63 more of any size go to the windows that ask (pix_new in apps/viewer.p). The card reads the same sheet as one
; texture. A row of a picture is PIX_W pixels after the row above it.
const PIX_W 2048
const PIX_H 1024
const PIX_N 64
const PIX_N1 65
static VIMG 8388608
; a slot is 8 words: 0 who holds it + 1 (0: free), 1 2 where it lies in the sheet, 3 4 its size, 5 how often it has changed,
; 6 which of those changes the card has, 7 for a program outside the kernel: the desktop's number for it
static PIXT 4096
; 0: the pixel of the sheet pic_end writes its picture from; 1 to 6: a picture worked out in lots of rows (pic_window); 7: the colour
; see-through pictures lie on, turned round (0 is white)
static PIXG 64

; 1 when the sheet has its memory. Asked before anything is written into it; in the simulator and in a program it always has. The
; image takes the memory here, at the first picture (shell/picmem.p, put in place of this one by tools/picmem.py)
fn pix_room -> i64
  ret 1
endfn

fn pix_g sl:i64 k:i64 -> i64
  t = static PIXT
  ret t.u64[(sl & 63) * 8 + k]
endfn

fn pix_s sl:i64 k:i64 v:i64
  t = static PIXT
  t.u64[(sl & 63) * 8 + k] = v
endfn

; 1 when slot holds a picture
fn pix_ok sl:i64 -> i64
  if sl == 0
    ret 1
  end
  if sl < 0
    ret 0
  end
  if sl >= PIX_N
    ret 0
  end
  if pix_g(sl, 0) == 0
    ret 0
  end
  ret 1
endfn

fn pix_w sl:i64 -> i64
  if sl == 0
    ret IMW
  end
  ret pix_g(sl, 3)
endfn

fn pix_h sl:i64 -> i64
  if sl == 0
    ret IMH
  end
  ret pix_g(sl, 4)
endfn

; the first pixel of the slot in VIMG: pixel x y of it is im.u32[pix_at(slot) + y * PIX_W + x], 0xRRGGBB
fn pix_at sl:i64 -> i64
  if sl == 0
    ret 0
  end
  ret pix_g(sl, 2) * PIX_W + pix_g(sl, 1)
endfn

; 1 when w x h at x y lies in the sheet and on no picture
fn pxa_fits x:i64 y:i64 w:i64 h:i64 -> i64
  if x + w > PIX_W
    ret 0
  end
  if y + h > PIX_H
    ret 0
  end
  ; a program may keep less than the whole sheet (prog/viewer.p, `room VIMG` in an app.txt): it then has room for less
  sheet = static VIMG
  if (y + h) * PIX_W * 4 > len(sheet)
    ret 0
  end
  if x < IMW
    if y < IMH
      ret 0
    end
  end
  t = static PIXT
  for i 1 PIX_N
    o = i * 8
    if t.u64[o] != 0
      if x < t.u64[o + 1] + t.u64[o + 3]
        if t.u64[o + 1] < x + w
          if y < t.u64[o + 2] + t.u64[o + 4]
            if t.u64[o + 2] < y + h
              ret 0
            end
          end
        end
      end
    end
  end
  ret 1
endfn

; a place for w x h, for who (not 0): the slot, or 0 when there is none. As far up as it fits, then as far left; the corners tried are
; those where pictures that lie there end
fn pxa_alloc who:i64 w:i64 h:i64 -> i64
  if w < 1
    ret 0
  end
  if h < 1
    ret 0
  end
  if w > PIX_W
    ret 0
  end
  if h > PIX_H
    ret 0
  end
  if pix_room() == 0
    ret 0
  end
  t = static PIXT
  fs = 0
  for i 1 PIX_N
    if fs == 0
      if t.u64[i * 8] == 0
        fs = i
      end
    end
  end
  if fs == 0
    ret 0
  end
  bx = 0 - 1
  by = 0
  ; j, k: 0 the sheet's own edge, 1 the Viewer's picture, from 2 on the slots
  for j 0 PIX_N1
    cy = 0 - 1
    if j == 0
      cy = 0
    end
    if j == 1
      cy = IMH
    end
    if j > 1
      if t.u64[(j - 1) * 8] != 0
        cy = t.u64[(j - 1) * 8 + 2] + t.u64[(j - 1) * 8 + 4]
      end
    end
    go = 0
    if cy >= 0
      go = 1
      if bx >= 0
        if cy >= by
          go = 0
        end
      end
    end
    if go != 0
      fx = 0 - 1
      for k 0 PIX_N1
        cx = 0 - 1
        if k == 0
          cx = 0
        end
        if k == 1
          cx = IMW
        end
        if k > 1
          if t.u64[(k - 1) * 8] != 0
            cx = t.u64[(k - 1) * 8 + 1] + t.u64[(k - 1) * 8 + 3]
          end
        end
        if cx >= 0
          better = 1
          if fx >= 0
            if cx >= fx
              better = 0
            end
          end
          if better != 0
            if pxa_fits(cx, cy, w, h) != 0
              fx = cx
            end
          end
        end
      end
      if fx >= 0
        bx = fx
        by = cy
      end
    end
  end
  if bx < 0
    ret 0
  end
  o = fs * 8
  t.u64[o] = who
  t.u64[o + 1] = bx
  t.u64[o + 2] = by
  t.u64[o + 3] = w
  t.u64[o + 4] = h
  t.u64[o + 5] = t.u64[o + 5] + 1
  t.u64[o + 7] = 0
  ret fs
endfn

; a slot starts white
fn pix_white sl:i64
  im = static VIMG
  base = pix_at(sl)
  w = pix_w(sl)
  h = pix_h(sl)
  for y 0 h
    row = base + y * PIX_W
    for x 0 w
      im.u32[row + x] = 0xffffff
    end
  end
endfn

fn pxa_free sl:i64
  if sl < 1
    ret
  end
  if sl >= PIX_N
    ret
  end
  pix_s(sl, 0, 0)
  ; a game writes into its place from the kernel: no longer (kernel/game.p)
  gm_drop(sl)
endfn
; words of PICS
const PC_BASE 0
const PC_SIZE 1
const PC_POS 2
const PC_ERR 3
; the picture as stored in the file, and as shown after turning it
const PC_W 4
const PC_H 5
const PC_SW 6
const PC_SH 7
const PC_OW 8
const PC_OH 9
const PC_TURN 10
; bit reader
const PC_BB 11
const PC_BN 12
; inflate: bytes left in this IDAT chunk, place in the window, the two halves of the checksum
const PC_LEFT 13
const PC_WP 14
const PC_AA 15
const PC_AB 16
; PNG rows
const PC_DEP 17
const PC_CT 18
const PC_LACE 19
const PC_PASS 20
const PC_PW 21
const PC_PH 22
const PC_RB 23
const PC_COL 24
const PC_FLT 25
const PC_ROW 26
const PC_CUR 27
const PC_BPP 28
const PC_DONE 29
const PC_KEY 30
static PICS 512
; sums of the source pixels that fall on one shown pixel: red and green in the first word, blue and their number in the second
static PACC 4915200
static PMX 32768
static PMY 32768

fn pic_get i:i64 -> i64
  s = static PICS
  ret s.u64[i]
endfn

fn pic_set i:i64 v:i64
  s = static PICS
  s.u64[i] = v
endfn

fn pic_byte -> i64
  s = static PICS
  p = s.u64[PC_POS]
  if p >= s.u64[PC_SIZE]
    s.u64[PC_ERR] = 1
    ret 0
  end
  s.u64[PC_POS] = p + 1
  d = static VD
  ret d[s.u64[PC_BASE] + p]
endfn

fn pic_be n:i64 -> i64
  v = 0
  for i 0 n
    v = (v << 8) | pic_byte()
  end
  ret v
endfn

; A picture for a place of W x H (PIXG 1 and 2) at more than IMW x IMH: the part of it with that shape, from its middle, made no
; larger than W x H, is worked out some rows at a time. PIXG 3 names the first row wanted; the rows that fit the sums' room follow
; it, and every pixel outside them is passed over (65535 in PMX or PMY). Answers in PIXG: 4 5 the size of the whole, 6 the rows here.
; The desktop's background is made this way (shell/wallpic.p), with one pass over the file for each lot of rows
fn pic_window w:i64 h:i64 -> i64
  pg = static PIXG
  W = pg.u64[1]
  H = pg.u64[2]
  a = pg.u64[3]
  cw = w
  ch = h
  if w * H > h * W
    cw = imax(h * W / H, 1)
  else
    ch = imax(w * H / W, 1)
  end
  cx = (w - cw) / 2
  cy = (h - ch) / 2
  iw = imin(cw, W)
  ih = imin(ch, H)
  if a >= ih
    ret 1
  end
  rows = imin(imax(IMW * IMH / iw, 1), ih - a)
  mx = static PMX
  for i 0 w
    v = 65535
    if i >= cx
      if i < cx + cw
        v = (i - cx) * iw / cw
      end
    end
    mx.u16[i] = v
  end
  my = static PMY
  for i 0 h
    v = 65535
    if i >= cy
      if i < cy + ch
        r = (i - cy) * ih / ch
        if r >= a
          if r < a + rows
            v = r - a
          end
        end
      end
    end
    my.u16[i] = v
  end
  pic_set(PC_OW, iw)
  pic_set(PC_OH, rows)
  pg.u64[4] = iw
  pg.u64[5] = ih
  pg.u64[6] = rows
  q = static PACC
  n = iw * rows * 2
  for i 0 n
    q.u64[i] = 0
  end
  ret 0
endfn

; the size is known: work out the shown size and clear the sums. 0 when fine
fn pic_begin w:i64 h:i64 -> i64
  if w * h == 0
    ret 1
  end
  if w > PIC_MAX
    ret 2
  end
  if h > PIC_MAX
    ret 2
  end
  pic_set(PC_W, w)
  pic_set(PC_H, h)
  if pic_get(PC_TURN) > 4
    t = w
    w = h
    h = t
  end
  pic_set(PC_SW, w)
  pic_set(PC_SH, h)
  pg = static PIXG
  if pg.u64[1] != 0
    ret pic_window(w, h)
  end
  ow = w
  oh = h
  big = 0
  if w > IMW
    big = 1
  end
  if h > IMH
    big = 1
  end
  if big != 0
    if w * IMH >= h * IMW
      ow = IMW
      oh = imax(h * IMW / w, 1)
    else
      oh = IMH
      ow = imax(w * IMH / h, 1)
    end
  end
  pic_set(PC_OW, ow)
  pic_set(PC_OH, oh)
  mx = static PMX
  for i 0 w
    mx.u16[i] = i * ow / w
  end
  my = static PMY
  for i 0 h
    my.u16[i] = i * oh / h
  end
  a = static PACC
  n = ow * oh * 2
  for i 0 n
    a.u64[i] = 0
  end
  ret 0
endfn

fn pic_put x:i64 y:i64 c:i64
  s = static PICS
  t = s.u64[PC_TURN]
  if t > 1
    w1 = s.u64[PC_W] - 1
    h1 = s.u64[PC_H] - 1
    a = x
    b = y
    if t == 2
      x = w1 - a
    end
    if t == 3
      x = w1 - a
      y = h1 - b
    end
    if t == 4
      y = h1 - b
    end
    if t == 5
      x = b
      y = a
    end
    if t == 6
      x = h1 - b
      y = a
    end
    if t == 7
      x = h1 - b
      y = w1 - a
    end
    if t == 8
      x = b
      y = w1 - a
    end
  end
  mx = static PMX
  my = static PMY
  q = static PACC
  ; a pixel outside the part that is wanted (pic_window)
  if my.u16[y] + mx.u16[x] >= 65535
    ret
  end
  i = (my.u16[y] * s.u64[PC_OW] + mx.u16[x]) * 2
  q.u64[i] = q.u64[i] + (((c >> 16) & 255) | (((c >> 8) & 255) << 32))
  q.u64[i + 1] = q.u64[i + 1] + ((c & 255) | 0x100000000)
endfn

fn pic_end
  if pix_room() == 0
    ret
  end
  q = static PACC
  im = static VIMG
  pg = static PIXG
  ob = pg.u64[0]
  ow = pic_get(PC_OW)
  oh = pic_get(PC_OH)
  for y 0 oh
    for x 0 ow
      i = (y * ow + x) * 2
      a = q.u64[i]
      b = q.u64[i + 1]
      n = b >> 32
      c = 0
      if n > 0
        hf = n >> 1
        c = (((a & 0xffffffff) + hf) / n) << 16
        c = c | ((((a >> 32) + hf) / n) << 8)
        c = c | (((b & 0xffffffff) + hf) / n)
      end
      im.u32[ob + y * PIX_W + x] = c
    end
  end
endfn

; ---------------------------------------------------------------- inflate (RFC 1951), its bytes going straight into the PNG rows
; IZT, 16-bit cells: number of codes per length at 0 (literals and lengths) and 304 (distances), each followed by the symbols in order
static IZT 1024
static IZL 512
static IZW 32768
const IZ_LIT 0
const IZ_DIST 304

; the next byte of the compressed stream, which may be cut into any number of IDAT chunks
fn iz_byte -> i64
  s = static PICS
  while s.u64[PC_LEFT] == 0
    crc = pic_be(4)
    n = pic_be(4)
    t = pic_be(4)
    if t != 0x49444154
      s.u64[PC_ERR] = 1
    end
    if s.u64[PC_ERR] != 0
      ret 0
    end
    s.u64[PC_LEFT] = n
  end
  s.u64[PC_LEFT] = s.u64[PC_LEFT] - 1
  ret pic_byte()
endfn

fn iz_bits n:i64 -> i64
  s = static PICS
  bb = s.u64[PC_BB]
  bn = s.u64[PC_BN]
  while bn < n
    bb = bb | (iz_byte() << bn)
    bn += 8
  end
  s.u64[PC_BB] = bb >> n
  s.u64[PC_BN] = bn - n
  ret bb & ((1 << n) - 1)
endfn

; build the table at t from n code lengths of IZL starting at o; 1 when the lengths are a possible code
fn iz_build t:i64 o:i64 n:i64 -> i64
  h = static IZT
  l = static IZL
  p = static IZW2
  for i 0 16
    h.u16[t + i] = 0
  end
  for i 0 n
    k = t + l[o + i]
    h.u16[k] = h.u16[k] + 1
  end
  left = 1
  for i 1 16
    left = left * 2 - h.u16[t + i]
    if left < 0
      ret 0
    end
  end
  p.u16[1] = 0
  for i 1 15
    p.u16[i + 1] = p.u16[i] + h.u16[t + i]
  end
  for i 0 n
    k = l[o + i]
    if k != 0
      j = p.u16[k]
      h.u16[t + 16 + j] = i
      p.u16[k] = j + 1
    end
  end
  h.u16[t] = 0
  ret 1
endfn
static IZW2 64

fn iz_sym t:i64 -> i64
  h = static IZT
  s = static PICS
  bb = s.u64[PC_BB]
  bn = s.u64[PC_BN]
  code = 0
  first = 0
  at = 0
  r = 0 - 1
  for l 1 16
    if bn == 0
      bb = iz_byte()
      bn = 8
    end
    code = code | (bb & 1)
    bb = bb >> 1
    bn -= 1
    c = h.u16[t + l]
    if code - c < first
      r = h.u16[t + 16 + at + code - first]
      break
    end
    at += c
    first = (first + c) << 1
    code = code << 1
  end
  s.u64[PC_BB] = bb
  s.u64[PC_BN] = bn
  if r < 0
    s.u64[PC_ERR] = 1
    ret 256
  end
  ret r
endfn

fn iz_out b:i64
  s = static PICS
  w = static IZW
  p = s.u64[PC_WP]
  w[p & 32767] = b
  s.u64[PC_WP] = p + 1
  a = s.u64[PC_AA] + b
  if a >= 65521
    a -= 65521
  end
  s.u64[PC_AA] = a
  c = s.u64[PC_AB] + a
  if c >= 65521
    c -= 65521
  end
  s.u64[PC_AB] = c
  png_byte(b)
endfn

fn iz_codes
  s = static PICS
  w = static IZW
  loop
    v = iz_sym(IZ_LIT)
    if s.u64[PC_ERR] != 0
      ret
    end
    if v == 256
      ret
    end
    if v < 256
      iz_out(v)
    else
      ; lengths 3 to 258
      k = v - 257
      n = 0
      if k > 28
        s.u64[PC_ERR] = 1
        ret
      end
      if k < 8
        n = k + 3
      else
        if k == 28
          n = 258
        else
          e = (k >> 2) - 1
          n = ((4 + (k & 3)) << e) + 3
          n += iz_bits(e)
        end
      end
      k = iz_sym(IZ_DIST)
      if k > 29
        s.u64[PC_ERR] = 1
        ret
      end
      d = k + 1
      if k > 3
        e = (k >> 1) - 1
        d = ((2 + (k & 1)) << e) + 1
        d += iz_bits(e)
      end
      p = s.u64[PC_WP]
      if d > p
        s.u64[PC_ERR] = 1
        ret
      end
      for i 0 n
        iz_out(w[(p + i - d) & 32767])
      end
    end
  end
endfn

fn iz_fixed
  l = static IZL
  for i 0 288
    v = 8
    if i > 143
      v = 9
    end
    if i > 255
      v = 7
    end
    if i > 279
      v = 8
    end
    l[i] = v
  end
  for i 288 318
    l[i] = 5
  end
  a = iz_build(IZ_LIT, 0, 288)
  a = iz_build(IZ_DIST, 288, 30)
endfn

fn iz_dynamic
  l = static IZL
  nl = iz_bits(5) + 257
  nd = iz_bits(5) + 1
  nc = iz_bits(4) + 4
  for i 0 19
    l[i] = 0
  end
  for i 0 nc
    ; the order the lengths of the length code come in: 16 17 18 0 8 7 9 6 10 5 11 4 12 3 13 2 14 1 15
    j = 0
    if i < 3
      j = 16 + i
    else
      if i > 3
        j = 8 + ((i - 4) >> 1)
        if i & 1 != 0
          j = 7 - ((i - 5) >> 1)
        end
      end
    end
    l[j] = iz_bits(3)
  end
  ok = iz_build(IZ_LIT, 0, 19)
  if ok == 0
    pic_set(PC_ERR, 1)
    ret
  end
  i = 0
  n = nl + nd
  while i < n
    v = iz_sym(IZ_LIT)
    if pic_get(PC_ERR) != 0
      ret
    end
    if v < 16
      l[i] = v
      i += 1
    else
      p = 0
      r = 0
      if v == 16
        if i == 0
          pic_set(PC_ERR, 1)
          ret
        end
        p = l[i - 1]
        r = 3 + iz_bits(2)
      end
      if v == 17
        r = 3 + iz_bits(3)
      end
      if v == 18
        r = 11 + iz_bits(7)
      end
      if i + r > n
        pic_set(PC_ERR, 1)
        ret
      end
      for k 0 r
        l[i] = p
        i += 1
      end
    end
  end
  if nl > 286
    pic_set(PC_ERR, 1)
    ret
  end
  ok = iz_build(IZ_LIT, 0, nl)
  ok = ok & iz_build(IZ_DIST, nl, nd)
  if ok == 0
    pic_set(PC_ERR, 1)
  end
endfn

; a zlib stream (RFC 1950) from the IDAT chunks
fn iz_run
  s = static PICS
  s.u64[PC_BB] = 0
  s.u64[PC_BN] = 0
  s.u64[PC_WP] = 0
  s.u64[PC_AA] = 1
  s.u64[PC_AB] = 0
  a = iz_byte()
  b = iz_byte()
  bad = (a & 15) ^ 8
  bad = bad | (b & 32) | ((a * 256 + b) % 31)
  if bad != 0
    s.u64[PC_ERR] = 1
    ret
  end
  loop
    last = iz_bits(1)
    ty = iz_bits(2)
    if ty == 0
      s.u64[PC_BB] = 0
      s.u64[PC_BN] = 0
      n = iz_byte()
      n = n | (iz_byte() << 8)
      c = iz_byte()
      c = c | (iz_byte() << 8)
      if n ^ c != 65535
        s.u64[PC_ERR] = 1
        ret
      end
      for i 0 n
        iz_out(iz_byte())
        if s.u64[PC_ERR] != 0
          ret
        end
      end
    end
    if ty == 1
      iz_fixed()
      iz_codes()
    end
    if ty == 2
      iz_dynamic()
      if s.u64[PC_ERR] == 0
        iz_codes()
      end
    end
    if ty == 3
      s.u64[PC_ERR] = 1
    end
    if s.u64[PC_ERR] != 0
      ret
    end
    if last != 0
      break
    end
  end
  s.u64[PC_BB] = 0
  s.u64[PC_BN] = 0
  v = 0
  for i 0 4
    v = (v << 8) | iz_byte()
  end
  if v != ((s.u64[PC_AB] << 16) | s.u64[PC_AA])
    s.u64[PC_ERR] = 1
  end
endfn

; ---------------------------------------------------------------- PNG
static PNR 262208
const PNR_ROW 131104
static PNP 1024

; start pass p (interlaced files have seven, others one); passes without pixels are skipped
fn png_pass p:i64
  s = static PICS
  w = s.u64[PC_W]
  h = s.u64[PC_H]
  last = 1
  if s.u64[PC_LACE] != 0
    last = 7
  end
  pw = w
  ph = h
  loop
    if p >= last
      s.u64[PC_DONE] = 1
      ret
    end
    pw = w
    ph = h
    if last == 7
      k = p * 4
      dx = (0x1224488 >> k) & 15
      dy = (0x2244888 >> k) & 15
      pw = (w - ((0x0102040 >> k) & 15) + dx - 1) / dx
      ph = (h - ((0x1020400 >> k) & 15) + dy - 1) / dy
    end
    if pw > 0
      if ph > 0
        break
      end
    end
    p += 1
  end
  s.u64[PC_PASS] = p
  s.u64[PC_PW] = pw
  s.u64[PC_PH] = ph
  ct = s.u64[PC_CT]
  ch = 1
  if ct == 2
    ch = 3
  end
  if ct == 4
    ch = 2
  end
  if ct == 6
    ch = 4
  end
  bits = ch * s.u64[PC_DEP]
  s.u64[PC_RB] = (pw * bits + 7) / 8
  s.u64[PC_BPP] = imax(bits / 8, 1)
  s.u64[PC_COL] = 0 - 1
  s.u64[PC_ROW] = 0
  s.u64[PC_CUR] = 0
  r = static PNR
  for i 0 len(r)
    r[i] = 0
  end
endfn

fn png_byte b:i64
  s = static PICS
  if s.u64[PC_DONE] != 0
    ret
  end
  c = s.u64[PC_COL]
  if c < 0
    s.u64[PC_FLT] = b
    s.u64[PC_COL] = 0
    if b > 4
      s.u64[PC_ERR] = 1
    end
    ret
  end
  r = static PNR
  r[s.u64[PC_CUR] * PNR_ROW + c] = b
  c += 1
  s.u64[PC_COL] = c
  if c == s.u64[PC_RB]
    png_row()
  end
endfn

fn pic_abs v:i64 -> i64
  if v < 0
    ret 0 - v
  end
  ret v
endfn

fn png_paeth a:i64 b:i64 c:i64 -> i64
  pa = pic_abs(b - c)
  pb = pic_abs(a - c)
  pc = pic_abs(a + b - c - c)
  if pa <= pb
    if pa <= pc
      ret a
    end
  end
  if pb <= pc
    ret b
  end
  ret c
endfn

; colour c with opacity a over white, or over the colour PIXG[7] ^ 0xffffff
fn png_over c:i64 a:i64 -> i64
  if a == 255
    ret c
  end
  g0 = static PIXG
  bg = g0.u64[7] ^ 0xffffff
  w = 255 - a
  r = (((c >> 16) & 255) * a + ((bg >> 16) & 255) * w + 127) / 255
  g = (((c >> 8) & 255) * a + ((bg >> 8) & 255) * w + 127) / 255
  b = ((c & 255) * a + (bg & 255) * w + 127) / 255
  ret (r << 16) | (g << 8) | b
endfn

fn png_row
  s = static PICS
  r = static PNR
  p = static PNP
  o = s.u64[PC_CUR] * PNR_ROW
  u = PNR_ROW - o
  rb = s.u64[PC_RB]
  bp = s.u64[PC_BPP]
  f = s.u64[PC_FLT]
  if f != 0
    for i 0 rb
      a = 0
      c = 0
      if i >= bp
        a = r[o + i - bp]
        c = r[u + i - bp]
      end
      b = r[u + i]
      v = a
      if f == 2
        v = b
      end
      if f == 3
        v = (a + b) >> 1
      end
      if f == 4
        v = png_paeth(a, b, c)
      end
      r[o + i] = (r[o + i] + v) & 255
    end
  end
  ; where the pixels of this row go
  y = s.u64[PC_ROW]
  x0 = 0
  dx = 1
  yy = y
  if s.u64[PC_LACE] != 0
    k = s.u64[PC_PASS] * 4
    x0 = (0x0102040 >> k) & 15
    dx = (0x1224488 >> k) & 15
    yy = ((0x1020400 >> k) & 15) + y * ((0x2244888 >> k) & 15)
  end
  ct = s.u64[PC_CT]
  dep = s.u64[PC_DEP]
  key = s.u64[PC_KEY]
  pw = s.u64[PC_PW]
  wide = 1
  if dep == 16
    wide = 2
  end
  top = (1 << imin(dep, 8)) - 1
  for x 0 pw
    col = 0
    al = 255
    if dep < 8
      bit = x * dep
      v = (r[o + (bit >> 3)] >> (8 - dep - (bit & 7))) & top
      if ct == 3
        col = p.u32[v]
        al = col >> 24
        col = col & 0xffffff
      else
        if v == key
          al = 0
        end
        col = (v * 255 / top) * 0x10101
      end
    else
      i = o + x * bp
      a = r[i]
      if ct == 3
        col = p.u32[a]
        al = col >> 24
        col = col & 0xffffff
      end
      if ct == 0
        col = a * 0x10101
        v = a
        if wide == 2
          v = (a << 8) | r[i + 1]
        end
        if v == key
          al = 0
        end
      end
      if ct == 4
        col = a * 0x10101
        al = r[i + wide]
      end
      if ct == 2
        col = (a << 16) | (r[i + wide] << 8) | r[i + wide * 2]
        v = col
        if wide == 2
          v = 0
          for j 0 6
            v = (v << 8) | r[i + j]
          end
        end
        if v == key
          al = 0
        end
      end
      if ct == 6
        col = (a << 16) | (r[i + wide] << 8) | r[i + wide * 2]
        al = r[i + wide * 3]
      end
    end
    pic_put(x0 + x * dx, yy, png_over(col, al))
  end
  s.u64[PC_CUR] = 1 - s.u64[PC_CUR]
  s.u64[PC_COL] = 0 - 1
  y += 1
  s.u64[PC_ROW] = y
  if y == s.u64[PC_PH]
    png_pass(s.u64[PC_PASS] + 1)
  end
endfn

fn png_load -> i64
  s = static PICS
  p = static PNP
  s.u64[PC_POS] = 8
  n = pic_be(4)
  t = pic_be(4)
  if t != 0x49484452
    ret 1
  end
  w = pic_be(4)
  h = pic_be(4)
  dep = pic_byte()
  ct = pic_byte()
  cm = pic_byte()
  fm = pic_byte()
  lace = pic_byte()
  if n != 13
    ret 1
  end
  if cm | fm | (lace >> 1) != 0
    ret 1
  end
  ; depths each colour type may have, one bit per depth
  may = 0
  if ct == 0
    may = 0x10116
  end
  if ct == 3
    may = 0x116
  end
  if ct == 2
    may = 0x10100
  end
  if ct == 4
    may = 0x10100
  end
  if ct == 6
    may = 0x10100
  end
  if dep > 16
    ret 1
  end
  if (may >> dep) & 1 == 0
    ret 1
  end
  rc = pic_begin(w, h)
  if rc != 0
    ret rc
  end
  s.u64[PC_DEP] = dep
  s.u64[PC_CT] = ct
  s.u64[PC_LACE] = lace
  s.u64[PC_KEY] = 0 - 1
  s.u64[PC_DONE] = 0
  for i 0 256
    p.u32[i] = 0xff000000
  end
  loop
    crc = pic_be(4)
    n = pic_be(4)
    t = pic_be(4)
    if s.u64[PC_ERR] != 0
      ret 1
    end
    if t == 0x49444154
      s.u64[PC_LEFT] = n
      break
    end
    at = s.u64[PC_POS]
    if n > s.u64[PC_SIZE] - at
      ret 1
    end
    if t == 0x49454e44
      ret 1
    end
    if t == 0x504c5445
      for i 0 imin(n/3,256)
        p.u32[i] = (p.u32[i] & 0xff000000) | pic_be(3)
      end
    end
    if t == 0x74524e53
      if ct == 3
        for i 0 imin(n,256)
          p.u32[i] = (p.u32[i] & 0xffffff) | (pic_byte() << 24)
        end
      end
      if ct == 0
        s.u64[PC_KEY] = pic_be(2)
      end
      if ct == 2
        k = pic_be(6)
        if dep == 8
          k = (((k >> 32) & 255) << 16) | (((k >> 16) & 255) << 8) | (k & 255)
        end
        s.u64[PC_KEY] = k
      end
    end
    s.u64[PC_POS] = at + n
  end
  png_pass(0)
  iz_run()
  if s.u64[PC_DONE] == 0
    s.u64[PC_ERR] = 1
  end
  ret s.u64[PC_ERR]
endfn

; ---------------------------------------------------------------- JPEG (ITU T.81)
; JPS words: 8 for each of three components: 0 name, 1 and 2 samples across and down, 3 quantiser, 4 blocks across (whole units),
; 5 blocks down, 6 place of its coefficients, 7 last DC value; then
const J_N 24
const J_HM 25
const J_VM 26
const J_MX 27
const J_MY 28
const J_RST 29
const J_PROG 30
const J_EOB 31
const J_RGB 32
const J_BB 33
const J_BN 34
const J_MARK 35
const J_NS 36
; components of the scan, and their Huffman tables
const J_SC 37
const J_TD 40
const J_TA 43
const J_SS 46
const J_SE 47
const J_AH 48
const J_AL 49
; blocks that hold picture, across and down
const J_CW 50
const J_CH 53
static JPS 512
static JPQ 512
; eight tables (DC 0-3, AC 4-7) of 36 words: for each code length the first 16-bit value above it, and what turns a code into a place in JPV
static JPH 2304
static JPV 2048
static JPZ 64
static JPC 72
static JPT 512
static JPM 3072
; the coefficients of the whole picture, 16 bits each, lie in AMEM: the work memory of the password check (boot/crypto.p), which never
; runs at the same time. Room for 22 million pixels in the usual sub-sampling

fn jg i:i64 -> i64
  s = static JPS
  ret s.u64[i]
endfn

fn jset i:i64 v:i64
  s = static JPS
  s.u64[i] = v
endfn

fn jp_tables
  z = static JPZ
  z.u64[0] = 0x0a03020910080100
  z.u64[1] = 0x05040b1219201811
  z.u64[2] = 0x22293028211a130c
  z.u64[3] = 0x1c150e07060d141b
  z.u64[4] = 0x242b323938312a23
  z.u64[5] = 0x332c251e170f161d
  z.u64[6] = 0x2e271f262d343b3a
  z.u64[7] = 0x3f3e372f363d3c35
  t = static JPC
  t.u64[0] = 524288
  t.u64[1] = 514214
  t.u64[2] = 484379
  t.u64[3] = 435930
  t.u64[4] = 370728
  t.u64[5] = 291279
  t.u64[6] = 200636
  t.u64[7] = 102284
  t.u64[8] = 0
endfn

; bytes of the scan: FF 00 is a data byte FF, any other FF xx is a marker, which ends the data (zeros follow)
fn jp_fill
  s = static JPS
  bb = s.u64[J_BB]
  bn = s.u64[J_BN]
  while bn < 33
    b = 0
    if s.u64[J_MARK] == 0
      if pic_get(PC_POS) >= pic_get(PC_SIZE)
        s.u64[J_MARK] = 0xd9
      else
        b = pic_byte()
        if b == 255
          m = 255
          while m == 255
            if pic_get(PC_POS) >= pic_get(PC_SIZE)
              m = 0xd9
            else
              m = pic_byte()
            end
          end
          if m != 0
            s.u64[J_MARK] = m
            b = 0
          end
        end
      end
    end
    bb = (bb << 8) | b
    bn += 8
  end
  s.u64[J_BB] = bb
  s.u64[J_BN] = bn
endfn

fn jp_bits n:i64 -> i64
  if n == 0
    ret 0
  end
  s = static JPS
  if s.u64[J_BN] < n
    jp_fill()
  end
  bn = s.u64[J_BN] - n
  s.u64[J_BN] = bn
  ret (s.u64[J_BB] >> bn) & ((1 << n) - 1)
endfn

; a value of n bits as the standard packs it: the lower half of the range stands for the negative ones
fn jp_val n:i64 -> i64
  if n == 0
    ret 0
  end
  v = jp_bits(n)
  if v < (1 << (n - 1))
    v = v - (1 << n) + 1
  end
  ret v
endfn

fn jp_sym t:i64 -> i64
  s = static JPS
  if s.u64[J_BN] < 16
    jp_fill()
  end
  h = static JPH
  v = static JPV
  bn = s.u64[J_BN]
  c = (s.u64[J_BB] >> (bn - 16)) & 65535
  o = t * 36
  for l 1 17
    if c < h.u64[o + l]
      s.u64[J_BN] = bn - l
      ret v[t * 256 + (((c >> (16 - l)) + h.u64[o + 18 + l]) & 255)]
    end
  end
  s.u64[J_BN] = bn - 16
  pic_set(PC_ERR, 1)
  ret 0
endfn

fn jp_dht n:i64
  h = static JPH
  v = static JPV
  while n > 16
    a = pic_byte()
    t = (a & 3) + ((a >> 4) & 1) * 4
    o = t * 36
    code = 0
    k = 0
    for l 1 17
      c = pic_byte()
      h.u64[o + 18 + l] = k - code
      code += c
      k += c
      if code > (1 << l)
        pic_set(PC_ERR, 1)
        ret
      end
      h.u64[o + l] = code << (16 - l)
      code = code << 1
    end
    if k > 256
      pic_set(PC_ERR, 1)
      ret
    end
    for i 0 k
      v[t * 256 + i] = pic_byte()
    end
    n -= 17 + k
  end
endfn

fn jp_dqt n:i64
  q = static JPQ
  z = static JPZ
  while n > 64
    a = pic_byte()
    w = 1
    if a > 15
      w = 2
    end
    for i 0 64
      q.u16[(a & 3) * 64 + z[i]] = pic_be(w)
    end
    n -= 1 + 64 * w
  end
endfn

fn jp_sof -> i64
  s = static JPS
  p = pic_byte()
  h = pic_be(2)
  w = pic_be(2)
  n = pic_byte()
  if p != 8
    ret 1
  end
  if n != 1
    if n != 3
      ret 1
    end
  end
  if s.u64[J_N] != 0
    ret 1
  end
  hm = 1
  vm = 1
  for i 0 n
    s.u64[i * 8] = pic_byte()
    a = pic_byte()
    ch = a >> 4
    cv = a & 15
    if n == 1
      ch = 1
      cv = 1
    end
    if ch * cv == 0
      ret 1
    end
    if ch > 4
      ret 1
    end
    if cv > 4
      ret 1
    end
    s.u64[i * 8 + 1] = ch
    s.u64[i * 8 + 2] = cv
    s.u64[i * 8 + 3] = pic_byte() & 3
    hm = imax(hm, ch)
    vm = imax(vm, cv)
  end
  if pic_get(PC_ERR) != 0
    ret 1
  end
  rc = pic_begin(w, h)
  if rc != 0
    ret rc
  end
  mx = (w + hm * 8 - 1) / (hm * 8)
  my = (h + vm * 8 - 1) / (vm * 8)
  at = 0
  for i 0 n
    ch = s.u64[i * 8 + 1]
    cv = s.u64[i * 8 + 2]
    s.u64[i * 8 + 4] = mx * ch
    s.u64[i * 8 + 5] = my * cv
    s.u64[i * 8 + 6] = at
    at += mx * ch * my * cv * 64
    s.u64[J_CW + i] = ((w * ch + hm - 1) / hm + 7) / 8
    s.u64[J_CH + i] = ((h * cv + vm - 1) / vm + 7) / 8
  end
  co = static AMEM
  if at * 2 > len(co)
    ret 2
  end
  for i 0 at/4
    co.u64[i] = 0
  end
  s.u64[J_N] = n
  s.u64[J_HM] = hm
  s.u64[J_VM] = vm
  s.u64[J_MX] = mx
  s.u64[J_MY] = my
  ret 0
endfn

; refine one coefficient that is not zero: a 1 bit moves it away from zero by p
fn jp_more i:i64 p:i64
  co = static AMEM
  if jp_bits(1) != 0
    v = (co.u16[i] ^ 0x8000) - 0x8000
    if v & p == 0
      if v < 0
        v -= p
      else
        v += p
      end
      co.u16[i] = v & 65535
    end
  end
endfn

; one block of component c, scan entry k, coefficients from o
fn jp_block c:i64 k:i64 o:i64
  s = static JPS
  co = static AMEM
  z = static JPZ
  ss = s.u64[J_SS]
  se = s.u64[J_SE]
  al = s.u64[J_AL]
  if ss == 0
    if s.u64[J_AH] != 0
      if jp_bits(1) != 0
        co.u16[o] = co.u16[o] | (1 << al)
      end
      ret
    end
    n = jp_sym(s.u64[J_TD + k]) & 15
    v = s.u64[c * 8 + 7] + jp_val(n)
    s.u64[c * 8 + 7] = v
    co.u16[o] = (v << al) & 65535
    if s.u64[J_PROG] != 0
      ret
    end
    ss = 1
  end
  t = s.u64[J_TA + k] + 4
  if s.u64[J_AH] == 0
    if s.u64[J_EOB] > 0
      s.u64[J_EOB] = s.u64[J_EOB] - 1
      ret
    end
    while ss <= se
      rs = jp_sym(t)
      r = rs >> 4
      n = rs & 15
      if n == 0
        if r < 15
          if s.u64[J_PROG] != 0
            s.u64[J_EOB] = (1 << r) - 1 + jp_bits(r)
          end
          ret
        end
        ss += 16
      else
        ss += r
        if ss > 63
          pic_set(PC_ERR, 1)
          ret
        end
        v = jp_val(n)
        co.u16[o + z[ss]] = (v << al) & 65535
        ss += 1
      end
    end
    ret
  end
  ; a later pass over coefficients partly known
  p = 1 << al
  if s.u64[J_EOB] == 0
    while ss <= se
      rs = jp_sym(t)
      r = rs >> 4
      v = 0
      if rs & 15 == 0
        if r < 15
          s.u64[J_EOB] = (1 << r) + jp_bits(r)
          break
        end
      else
        v = 0 - p
        if jp_bits(1) != 0
          v = p
        end
      end
      while ss <= se
        i = o + z[ss]
        ss += 1
        if co.u16[i] != 0
          jp_more(i, p)
        else
          if r == 0
            if v != 0
              co.u16[i] = v & 65535
            end
            break
          end
          r -= 1
        end
      end
    end
  end
  if s.u64[J_EOB] > 0
    while ss <= se
      i = o + z[ss]
      if co.u16[i] != 0
        jp_more(i, p)
      end
      ss += 1
    end
    s.u64[J_EOB] = s.u64[J_EOB] - 1
  end
endfn

; between restart intervals: drop the bits left over, find the marker, forget the DC values
fn jp_restart
  s = static JPS
  s.u64[J_BB] = 0
  s.u64[J_BN] = 0
  if s.u64[J_MARK] == 0
    s.u64[J_MARK] = jp_marker()
  end
  m = s.u64[J_MARK]
  if m >= 0xd0
    if m <= 0xd7
      s.u64[J_MARK] = 0
    end
  end
  for i 0 3
    s.u64[i * 8 + 7] = 0
  end
  s.u64[J_EOB] = 0
endfn

; the next marker in the file; the end of the file counts as the end mark
fn jp_marker -> i64
  loop
    b = 0
    while b != 255
      if pic_get(PC_POS) >= pic_get(PC_SIZE)
        ret 0xd9
      end
      b = pic_byte()
    end
    while b == 255
      if pic_get(PC_POS) >= pic_get(PC_SIZE)
        ret 0xd9
      end
      b = pic_byte()
    end
    if b != 0
      ret b
    end
  end
  ret 0xd9
endfn

fn jp_scan -> i64
  s = static JPS
  ns = pic_byte()
  if s.u64[J_N] == 0
    ret 1
  end
  if ns == 0
    ret 1
  end
  if ns > s.u64[J_N]
    ret 1
  end
  for k 0 ns
    id = pic_byte()
    a = pic_byte()
    f = 0 - 1
    for i 0 s.u64[J_N]
      if s.u64[i * 8] == id
        f = i
      end
    end
    if f < 0
      ret 1
    end
    s.u64[J_SC + k] = f
    s.u64[J_TD + k] = (a >> 4) & 3
    s.u64[J_TA + k] = a & 3
  end
  ss = pic_byte()
  se = pic_byte()
  a = pic_byte()
  if s.u64[J_PROG] == 0
    ss = 0
    se = 63
    a = 0
  end
  if se > 63
    ret 1
  end
  if ss > se
    ret 1
  end
  if ss > 0
    if ns > 1
      ret 1
    end
  end
  if a & 15 > 13
    ret 1
  end
  s.u64[J_SS] = ss
  s.u64[J_SE] = se
  s.u64[J_AH] = a >> 4
  s.u64[J_AL] = a & 15
  s.u64[J_NS] = ns
  s.u64[J_MARK] = 0
  s.u64[J_BB] = 0
  s.u64[J_BN] = 0
  s.u64[J_EOB] = 0
  for i 0 3
    s.u64[i * 8 + 7] = 0
  end
  c0 = s.u64[J_SC]
  nx = s.u64[J_MX]
  ny = s.u64[J_MY]
  if ns == 1
    ; a scan of one component goes block by block and leaves out the padding
    nx = s.u64[J_CW + c0]
    ny = s.u64[J_CH + c0]
  end
  rst = s.u64[J_RST]
  cnt = 0
  for my 0 ny
    for mx 0 nx
      if rst > 0
        if cnt == rst
          jp_restart()
          cnt = 0
        end
      end
      cnt += 1
      if ns == 1
        jp_block(c0, 0, s.u64[c0 * 8 + 6] + (my * s.u64[c0 * 8 + 4] + mx) * 64)
      else
        for k 0 ns
          c = s.u64[J_SC + k]
          ch = s.u64[c * 8 + 1]
          cv = s.u64[c * 8 + 2]
          for v 0 cv
            for h 0 ch
              b = (my * cv + v) * s.u64[c * 8 + 4] + mx * ch + h
              jp_block(c, k, s.u64[c * 8 + 6] + b * 64)
            end
          end
        end
      end
    end
    if pic_get(PC_ERR) != 0
      ret 1
    end
  end
  ret 0
endfn

; cos(m pi / 16) / 2, scaled by 2^20
fn jp_cos m:i64 -> i64
  t = static JPC
  m = m & 31
  if m > 16
    m = 32 - m
  end
  if m > 8
    ret 0 - t.u64[16 - m]
  end
  ret t.u64[m]
endfn

; the block at o, multiplied by quantiser q, back to samples in JPM from d on, rows st apart. JPK holds the 64 factors
static JPK 512
fn jp_idct o:i64 q:i64 d:i64 st:i64
  co = static AMEM
  qt = static JPQ
  t = static JPT
  k = static JPK
  m = static JPM
  for v 0 8
    lo = co.u64[(o >> 2) + v * 2] | co.u64[(o >> 2) + v * 2 + 1]
    for x 0 8
      a = 0
      if lo != 0
        for u 0 8
          i = v * 8 + u
          c = co.u16[o + i]
          if c != 0
            a += ((c ^ 0x8000) - 0x8000) * qt.u16[q * 64 + i] * k.u64[x * 8 + u]
          end
        end
      end
      t.u64[v * 8 + x] = a
    end
  end
  for y 0 8
    for x 0 8
      a = 0x8000000000
      for v 0 8
        a += t.u64[v * 8 + x] * k.u64[y * 8 + v]
      end
      m[d + y * st + x] = clamp(sar(a, 40) + 128, 0, 255)
    end
  end
endfn

fn jp_show
  s = static JPS
  m = static JPM
  f = static JPK
  for x 0 8
    f.u64[x * 8] = 370728
    for u 1 8
      f.u64[x * 8 + u] = jp_cos((x * 2 + 1) * u)
    end
  end
  n = s.u64[J_N]
  hm = s.u64[J_HM]
  vm = s.u64[J_VM]
  w = pic_get(PC_W)
  h = pic_get(PC_H)
  uw = hm * 8
  uh = vm * 8
  rgb = s.u64[J_RGB]
  h1 = s.u64[9]
  v1 = s.u64[10]
  h2 = s.u64[17]
  v2 = s.u64[18]
  h0 = s.u64[1]
  v0 = s.u64[2]
  for my 0 s.u64[J_MY]
    for mx 0 s.u64[J_MX]
      for c 0 n
        ch = s.u64[c * 8 + 1]
        cv = s.u64[c * 8 + 2]
        for v 0 cv
          for g 0 ch
            b = (my * cv + v) * s.u64[c * 8 + 4] + mx * ch + g
            jp_idct(s.u64[c * 8 + 6] + b * 64, s.u64[c * 8 + 3], c * 1024 + (v * ch * 8 + g) * 8, ch * 8)
          end
        end
      end
      x0 = mx * uw
      y0 = my * uh
      for y 0 imin(uh,h-y0)
        for x 0 imin(uw,w-x0)
          l = m[y * v0 / vm * h0 * 8 + x * h0 / hm]
          if n == 1
            pic_put(x0 + x, y0 + y, l * 0x10101)
          else
            a = m[1024 + y * v1 / vm * h1 * 8 + x * h1 / hm]
            b = m[2048 + y * v2 / vm * h2 * 8 + x * h2 / hm]
            if rgb == 0
              a -= 128
              b -= 128
              r = clamp(l + sar(91881 * b + 32768, 16), 0, 255)
              g = clamp(l - sar(22554 * a + 46802 * b + 32768, 16), 0, 255)
              b = clamp(l + sar(116130 * a + 32768, 16), 0, 255)
              l = r
              a = g
            end
            pic_put(x0 + x, y0 + y, (l << 16) | (a << 8) | b)
          end
        end
      end
    end
  end
endfn

; n bytes at place p of the file in the byte order of the camera's block (lend: little end first)
fn jp_ex p:i64 n:i64 lend:i64 -> i64
  pic_set(PC_POS, p)
  v = 0
  for i 0 n
    b = pic_byte()
    if lend != 0
      v = v | (b << (i * 8))
    else
      v = (v << 8) | b
    end
  end
  ret v
endfn

; the orientation mark (1 to 8) in an Exif block from p to e, 1 when there is none
fn jp_exif p:i64 e:i64 -> i64
  if e - p < 20
    ret 1
  end
  if jp_ex(p, 4, 0) != 0x45786966
    ret 1
  end
  t = p + 6
  lend = 0
  if jp_ex(t, 2, 0) == 0x4949
    lend = 1
  end
  d = t + jp_ex(t + 4, 4, lend)
  if d + 2 > e
    ret 1
  end
  n = jp_ex(d, 2, lend)
  for i 0 n
    f = d + 2 + i * 12
    if f + 12 > e
      ret 1
    end
    if jp_ex(f, 2, lend) == 0x112
      v = jp_ex(f + 8, 2, lend)
      if v > 8
        ret 1
      end
      ret imax(v, 1)
    end
  end
  ret 1
endfn

fn jp_load -> i64
  s = static JPS
  for i 0 64
    s.u64[i] = 0
  end
  jp_tables()
  h = static JPH
  for i 0 288
    h.u64[i] = 0
  end
  q = static JPQ
  for i 0 256
    q.u16[i] = 1
  end
  adobe = 0 - 1
  pic_set(PC_POS, 2)
  seen = 0
  loop
    m = s.u64[J_MARK]
    s.u64[J_MARK] = 0
    if m == 0
      m = jp_marker()
    end
    if m == 0xd9
      break
    end
    alone = 0
    if m >= 0xd0
      if m <= 0xd8
        alone = 1
      end
    end
    if m == 1
      alone = 1
    end
    if alone == 0
      at = pic_get(PC_POS)
      n = pic_be(2)
      e = at + n
      if n < 2
        ret 1
      end
      if e > pic_get(PC_SIZE)
        ; cut off inside a block: what was read so far can still be shown
        break
      end
      n -= 2
      if m == 0xe1
        if s.u64[J_N] == 0
          t = jp_exif(at + 2, e)
          pic_set(PC_TURN, t)
        end
      end
      if m == 0xee
        if n > 11
          if pic_be(4) == 0x41646f62
            pic_set(PC_POS, at + 13)
            adobe = pic_byte()
          end
        end
      end
      if m == 0xdb
        jp_dqt(n)
      end
      if m == 0xc4
        jp_dht(n)
      end
      if m == 0xdd
        s.u64[J_RST] = pic_be(2)
      end
      if m >= 0xc0
        if m <= 0xcf
          if m & 3 != 0
            if m > 0xc2
              ret 1
            end
          end
          if m == 0xc8
            ret 1
          end
          if m == 0xcc
            ret 1
          end
          if m < 0xc3
            if m == 0xc2
              s.u64[J_PROG] = 1
            end
            rc = jp_sof()
            if rc != 0
              ret rc
            end
          end
        end
      end
      if m == 0xda
        if jp_scan() != 0
          ret 1
        end
        seen = 1
      else
        pic_set(PC_POS, e)
      end
      if pic_get(PC_ERR) != 0
        ret 1
      end
    end
  end
  if seen == 0
    ret 1
  end
  if adobe == 0
    s.u64[J_RGB] = 1
  end
  if s.u64[0] == 82
    if s.u64[8] == 71
      s.u64[J_RGB] = 1
    end
  end
  jp_show()
  ret 0
endfn

; pic_load without its last step: the picture is worked out and waits for pic_end
fn pic_decode base:i64 size:i64 -> i64
  s = static PICS
  for i 0 64
    s.u64[i] = 0
  end
  s.u64[PC_BASE] = base
  s.u64[PC_SIZE] = size
  s.u64[PC_TURN] = 1
  a = pic_be(4)
  b = pic_be(4)
  rc = 1
  if s.u64[PC_ERR] == 0
    if a == 0x89504e47
      if b == 0x0d0a1a0a
        rc = png_load()
      end
    end
    if a >> 8 == 0xffd8ff
      rc = jp_load()
    end
  end
  ret rc
endfn

fn pic_load base:i64 size:i64 -> i64
  rc = pic_decode(base, size)
  if rc == 0
    pic_end()
  end
  ret rc
endfn
