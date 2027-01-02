; pkg/writer: pictures in the text. A picture is a letter of its own, number 1, whose look says which one and how wide:
;   0-5 its place in WRI_PT  8-17 its width in pixels at 100 percent (the height follows from the picture)
; The files themselves (PNG or JPEG) lie in WRI_PB one behind the other until the document is closed, so that undoing finds them again;
; a file is worked out into a slot of the sheet when it comes into view, and gives the slot back when others need it.
const WRI_PIC 1
const WRI_PMAX 40
static WRI_PB 6291456
; five numbers each: where its file begins, its length, its own width << 16 | height, its slot (-1: cannot be shown), when it was last seen
static WRI_PT 1600
const WRI_NPIC 71
const WRI_PUSED 72
const WRI_PSEEN 73
const WRI_RPN 74
const WRI_RPW 75
const WRI_RPSX 76
const WRI_RTO 77

fn wri_p i:i64 k:i64 -> i64
  t = static WRI_PT
  ret t.u64[i * 5 + k]
endfn
fn wri_p_s i:i64 k:i64 v:i64
  t = static WRI_PT
  t.u64[i * 5 + k] = v
endfn

; the look of place i, or of the next letter when a picture is there (a line end closes every paragraph, so there is one)
fn wri_lk i:i64 -> i64
  n = wri_g(WRI_LEN) - 1
  while i < n
    if wri_ch(i) != WRI_PIC
      break
    end
    i += 1
  end
  ret wri_at(i)
endfn

fn wri_pb o:i64 n:i64 -> i64
  b = static WRI_PB
  v = 0
  for i 0 n
    v = v << 8 | b[o + i]
  end
  ret v
endfn

; WRI_PB can hold n bytes now: its memory is taken a megabyte at a time (the `later` line of app.txt)
const WRI_PBHAS 92
const WRI_PBMAX 6291456
fn wri_pb_room n:i64 -> i64
  if n <= wri_g(WRI_PBHAS)
    ret 1
  end
  if n > WRI_PBMAX
    ret 0
  end
  b = static WRI_PB
  m = imin(n + 1048576, WRI_PBMAX)
  s = slice b 0 m
  if late_room(s) == 0
    ret 0
  end
  wri_s(WRI_PBHAS, m)
  ret 1
endfn
; the memory to work out picture i, and no more of it than this one needs: the file's place, the sums of its pixels (16 bytes each), the
; rows of the sheet up to where it can lie (never below the lowest picture there), for a JPEG its coefficients. 0 when there is not enough
fn wri_work_room i:i64 jpeg:i64 -> i64
  wh = wri_p(i, 2)
  w = wh >> 16
  h = wh & 65535
  d = static VD
  m = clamp(wri_p(i, 1), 16, len(d))
  a = slice d 0 m
  if late_room(a) == 0
    ret 0
  end
  d = static PACC
  m = clamp(w * h * 16, 16, len(d))
  a = slice d 0 m
  if late_room(a) == 0
    ret 0
  end
  low = 0
  for j 1 PIX_N
    if pix_g(j, 0) != 0
      low = imax(low, pix_g(j, 2) + pix_g(j, 4))
    end
  end
  d = static VIMG
  ; it may be turned
  m = imin((low + imin(imax(w, h), IMH)) * PIX_W * 4, len(d))
  a = slice d 0 m
  if late_room(a) == 0
    ret 0
  end
  if jpeg != 0
    d = static AMEM
    m = imin((w + 32) * (h + 32) * 6, len(d))
    a = slice d 0 m
    if late_room(a) == 0
      ret 0
    end
  end
  ret 1
endfn

; the size of the PNG or JPEG of n bytes at o, width << 16 | height; 0 when it is neither
fn wri_pic_wh o:i64 n:i64 -> i64
  if n < 32
    ret 0
  end
  w = 0
  h = 0
  if wri_pb(o, 4) == 0x89504e47
    w = wri_pb(o + 16, 4)
    h = wri_pb(o + 20, 4)
  end
  if wri_pb(o, 2) == 0xffd8
    p = o + 2
    e = o + n - 9
    while p < e
      m = wri_pb(p, 2)
      if m >> 8 != 0xff
        break
      end
      ; the frames: C0 to CF, without the tables among them
      if m >= 0xffc0
        if m <= 0xffcf
          frame = (m & 15) % 4
          if m == 0xffc0
            frame = 1
          end
          if frame != 0
            h = wri_pb(p + 5, 2)
            w = wri_pb(p + 7, 2)
            break
          end
        end
      end
      p += 2 + wri_pb(p + 2, 2)
    end
  end
  if w - 1 u>= 65535
    ret 0
  end
  if h - 1 u>= 65535
    ret 0
  end
  ret w << 16 | h
endfn

; the n bytes at the end of WRI_PB are a picture: its number, or -1 when they are none or there is no room for one more.
; One that is there already is not kept twice
fn wri_pic_add n:i64 -> i64
  b = static WRI_PB
  o = wri_g(WRI_PUSED)
  wh = wri_pic_wh(o, n)
  if wh == 0
    ret 0 - 1
  end
  k = wri_g(WRI_NPIC)
  for i 0 k
    if wri_p(i, 1) == n
      at = wri_p(i, 0)
      j = 0
      while j < n
        if b[at + j] != b[o + j]
          break
        end
        j += 1
      end
      if j == n
        ret i
      end
    end
  end
  if k >= WRI_PMAX
    ret 0 - 1
  end
  wri_p_s(k, 0, o)
  wri_p_s(k, 1, n)
  wri_p_s(k, 2, wh)
  wri_p_s(k, 3, 0)
  wri_p_s(k, 4, 0)
  wri_s(WRI_NPIC, k + 1)
  wri_s(WRI_PUSED, o + n)
  ret k
endfn

; the look of picture i as wide as w, or (0) as wide as it is, made smaller to fit the page
fn wri_pic_look i:i64 w:i64 -> i64
  wh = wri_p(i, 2)
  pw = wh >> 16
  ph = wh & 65535
  if w <= 0
    w = pw
  end
  w = imin(w, 600)
  if w * ph / pw > 800
    w = 800 * pw / ph
  end
  ret i | imax(w, 8) << 8
endfn

; how wide and how tall the picture with look a is at the zoom of now
fn wri_pic_w a:i64 -> i64
  ret imax(((a >> 8) & 1023) * wri_g(WRI_ZOOM) / 100, 4)
endfn
fn wri_pic_h a:i64 -> i64
  wh = wri_p(a & 63, 2)
  ret imax(wri_pic_w(a) * (wh & 65535) / imax(wh >> 16, 1), 4)
endfn

; picture i worked out: its slot, or 0
fn wri_pic_slot i:i64 -> i64
  now = wri_g(WRI_PSEEN)
  wri_p_s(i, 4, now)
  sl = wri_p(i, 3)
  if sl > 0
    ret sl
  end
  if sl < 0
    ret 0
  end
  n = wri_p(i, 1)
  o = wri_p(i, 0)
  b = static WRI_PB
  jpeg = 0
  if b[o] == 255
    jpeg = 1
  end
  if wri_work_room(i, jpeg) == 0
    ; there may be memory when it is next in view
    ret 0
  end
  base = clip_pic_base(n)
  wri_p_s(i, 3, 0 - 1)
  if base < 0
    ret 0
  end
  d = static VD
  for j 0 n
    d[base + j] = b[o + j]
  end
  if pic_decode(base, n) != 0
    ret 0
  end
  loop
    sl = pix_keep(cw())
    if sl != 0
      break
    end
    ; the one that was out of view for longest makes room
    k = wri_g(WRI_NPIC)
    old = 0 - 1
    at = now
    for j 0 k
      if wri_p(j, 3) > 0
        if wri_p(j, 4) < at
          at = wri_p(j, 4)
          old = j
        end
      end
    end
    if old < 0
      ; there may be room when it is next in view
      wri_p_s(i, 3, 0)
      ret 0
    end
    pix_free(wri_p(old, 3))
    wri_p_s(old, 3, 0)
  end
  wri_p_s(i, 3, sl)
  ret sl
endfn

; the picture with look a at x y, cut to the part of the window where the pages show
fn wri_pic_draw a:i64 x:i64 y:i64
  w = wri_pic_w(a)
  h = wri_pic_h(a)
  vx = wri_g(WRI_VX)
  vy = wri_g(WRI_VY)
  if y >= vy + wri_g(WRI_VH)
    ret
  end
  if y + h <= vy
    ret
  end
  sl = wri_pic_slot(a & 63)
  if sl == 0
    wri_box(x, y, w, h, pk(0, th_line(), 256))
    ret
  end
  z = clamp((w * 100 + pix_w(sl) / 2) / pix_w(sl), 1, 800)
  sx = (imax(vx - x, 0) * 100 + z - 1) / z
  sy = (imax(vy - y, 0) * 100 + z - 1) / z
  px = x + sx * z / 100
  py = y + sy * z / 100
  w = imin(x + w, vx + wri_g(WRI_VW)) - px
  h = imin(y + h, vy + wri_g(WRI_VH)) - py
  if w > 0
    if h > 0
      pix_draw(sl, px, py, w << 16 | h, sx << 32 | sy, z | 131072)
    end
  end
endfn

; the document is closed: nothing of its pictures stays
fn wri_pic_clear
  k = wri_g(WRI_NPIC)
  for i 0 k
    if wri_p(i, 3) > 0
      pix_free(wri_p(i, 3))
    end
  end
  wri_s(WRI_NPIC, 0)
  wri_s(WRI_PUSED, 0)
  ; what was copied may hold some of them
  wri_s(WRI_CLIPN, 0)
endfn
; a place for n more bytes: where, or -1
fn wri_pic_room n:i64 -> i64
  o = wri_g(WRI_PUSED)
  if n <= 0
    ret 0 - 1
  end
  if wri_pb_room(o + n) == 0
    ret 0 - 1
  end
  ret o
endfn
; the picture on the clipboard, or that of file ino (not 0): its number, or -1
fn wri_pic_from ino:i64 -> i64
  b = static WRI_PB
  n = clip_pic_len()
  if ino != 0
    n = afs_size(ino)
  end
  o = wri_pic_room(n)
  if o < 0
    ret 0 - 1
  end
  s = slice b o n
  got = 0
  if ino != 0
    got = afs_read(ino, 0, s, n)
  else
    got = clip_pic_read(0, s)
  end
  if got != n
    ret 0 - 1
  end
  ret wri_pic_add(n)
endfn
; picture i on the clipboard
fn wri_pic_copy i:i64
  sl = wri_pic_slot(i)
  if sl == 0
    ret
  end
  wh = wri_p(i, 2)
  if clip_pic_open(wh >> 16, wh & 65535) == 0
    ret
  end
  b = static WRI_PB
  o = wri_p(i, 0)
  n = wri_p(i, 1)
  s = slice b o n
  clip_pic_put(s)
  pic_small(pix_at(sl), pix_w(sl) << 16 | pix_h(sl))
  r = clip_pic_end()
endfn
