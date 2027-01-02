; shell/clippic.p: the pictures of the Paste History (shell/clips.p). Compact P-Type.
; A picture is kept packed, as the bytes of a PNG file, in one room of memory that all of them share, one behind the other; with it goes a
; small picture of CP_W x CP_H for the panel, so that opening the panel unpacks nothing. Nothing of this is on the drive or in the home
; folder: no app can come across it. When the room is full the oldest picture that is not pinned goes.
;   clip_pic_new(w, h, app)     a picture is coming a row at a time: 1, or 0 when it is too wide. app: the one it is from, -1 for the screen
;   clip_pic_row(src, at, up)   its next row, as pnz_row takes it (apps/pngz.p); they may come over several rounds of the desktop
;   clip_pic_end()              its number, and it is on the clipboard and the newest of the history; 0 when there was no room
; or, for a picture that is packed already (a file of any kind apps/pic.p reads):
;   clip_pic_open(w, h)         it is coming, from the app that has the keys
;   clip_pic_put(s), clip_pic_file(ino)   its next bytes; all bytes of a file
;   clip_pic_small(off, s)      the small picture, from its byte off on: CP_W x CP_H pixels of 4 bytes, 0xRRGGBB
;   clip_pic_end()
; and then
;   clip_pic_live(no), clip_pic_save(no, file), clip_pic_drop(no), clip_pic_read(off, o) for the one on the clipboard
const CP_W 128
const CP_H 80
const CP_ALL 10240           ; CP_W * CP_H
const CP_ROOM 16777216
const CP_WHO 90
static CPB 16777216
static CPS 1064960
; for each place of the history: where its bytes begin, how many, w << 16 | h
static CPX 600
; 0 the number given last, 1 bytes in the room, 2 a picture is coming, 3 4 its size, 5 rows so far, 6 its app + 1, 7 where it begins,
; 8 it does not fit, 9 the slot of the sheet the panel's small pictures are in, 10 to 17 which number is in each part of it
static CPG 256
; the sums of the small picture's row that is being made: red, green, blue for each pixel, and how many rows are in them
static CPA 3080
fn cpg k:i64 -> i64
  g = static CPG
  ret g.u64[k]
endfn
fn cpg_set k:i64 v:i64
  g = static CPG
  g.u64[k] = v
endfn
fn cp_x p:i64 k:i64 -> i64
  x = static CPX
  ret x.u64[p * 3 + k]
endfn
fn cp_x_set p:i64 k:i64 v:i64
  x = static CPX
  x.u64[p * 3 + k] = v
endfn
fn cp_size p:i64 -> i64
  ret cp_x(p, 2)
endfn
; the bytes of place p go, those behind them move up. Every picture begins at a multiple of 8
fn cp_free p:i64
  b = static CPB
  at = cp_x(p, 0) / 8
  m = (cp_x(p, 1) + 7) / 8
  used = (cpg(1) + 7) / 8
  from = at + m
  for i from used
    b.u64[i - m] = b.u64[i]
  end
  from = used - m
  for i from used
    b.u64[i] = 0
  end
  m = m * 8
  at = at * 8
  cpg_set(1, cpg(1) - m)
  if cpg(2) != 0
    if cpg(7) > at
      cpg_set(7, cpg(7) - m)
    end
  end
  for k 0 CL_MAX
    if cp_x(k, 0) > at
      cp_x_set(k, 0, cp_x(k, 0) - m)
    end
  end
  for k 0 3
    cp_x_set(p, k, 0)
  end
endfn
; the oldest picture that is not pinned goes. 0 when there is none
fn cp_oldest -> i64
  i = cls(0) - 1
  while i >= 0
    if cl_x8(i, 2) == CK_PIC
      if cl_pinned(i) == 0
        cl_drop(i)
        if ov(0) == OV_CLIPS
          cl_again()
        end
        ret 1
      end
    end
    i -= 1
  end
  ret 0
endfn
fn clip_pic_put s:buf
  if cpg(2) == 0
    ret
  end
  n = len(s)
  b = static CPB
  while cpg(1) + n > CP_ROOM
    if cp_oldest() == 0
      cpg_set(8, 1)
      ret
    end
  end
  at = cpg(1)
  for i 0 n
    b[at + i] = s[i]
  end
  cpg_set(1, at + n)
endfn
; what was coming is given up
fn cp_stop
  if cpg(2) != 0
    b = static CPB
    n = cpg(1)
    from = cpg(7)
    for i from n
      b[i] = 0
    end
    cpg_set(1, cpg(7))
    cpg_set(2, 0)
  end
endfn
fn cp_begin w:i64 h:i64 app:i64 -> i64
  cp_stop()
  if w - 1 u>= 65535
    ret 0
  end
  if h - 1 u>= 65535
    ret 0
  end
  at = (cpg(1) + 7) / 8 * 8
  cpg_set(1, at)
  cpg_set(7, at)
  cpg_set(3, w)
  cpg_set(4, h)
  cpg_set(5, 0)
  cpg_set(6, app + 1)
  cpg_set(8, 0)
  cpg_set(18, 0)
  a = static CPA
  for i 0 385
    a.u64[i] = 0
  end
  t = static CPS
  base = CL_MAX * CP_W * CP_H
  for i 0 CP_ALL
    t.u32[base + i] = 0xffffff
  end
  ret 1
endfn
fn clip_pic_new w:i64 h:i64 app:i64 -> i64
  if cp_begin(w, h, app) == 0
    ret 0
  end
  if pnz_begin(w, h) == 0
    ret 0
  end
  cpg_set(2, 1)
  ret 1
endfn
fn clip_pic_open w:i64 h:i64 -> i64
  a = 0 - 1
  w0 = gget(G_FOCUS)
  if w0 u< 16
    a = wget(w0, W_APP)
  end
  if cp_begin(w, h, a) == 0
    ret 0
  end
  cpg_set(2, 2)
  ret 1
endfn
; row y of the picture goes into the small one: the middle of it in the small one's shape, every pixel the mean of those it stands for
fn cp_shrink src:buf at:i64 y:i64
  w = cpg(3)
  h = cpg(4)
  cw_ = w
  ch = h
  if w * CP_H > h * CP_W
    cw_ = imax(h * CP_W / CP_H, 1)
  else
    ch = imax(w * CP_H / CP_W, 1)
  end
  x0 = (w - cw_) / 2
  y -= (h - ch) / 2
  if y u>= ch
    ret
  end
  a = static CPA
  for dx 0 CP_W
    xa = x0 + dx * cw_ / CP_W
    xb = imax(x0 + (dx + 1) * cw_ / CP_W, xa + 1)
    r = 0
    g = 0
    b = 0
    for x xa xb
      c = src.u32[at + x]
      r += (c >> 16) & 255
      g += (c >> 8) & 255
      b += c & 255
    end
    k = xb - xa
    a.u64[dx * 3] = a.u64[dx * 3] + r / k
    a.u64[dx * 3 + 1] = a.u64[dx * 3 + 1] + g / k
    a.u64[dx * 3 + 2] = a.u64[dx * 3 + 2] + b / k
  end
  n = a.u64[384] + 1
  a.u64[384] = n
  to = (y + 1) * CP_H / ch
  from = cpg(18)
  if to > from
    t = static CPS
    base = CL_MAX * CP_W * CP_H
    for dy from to
      for dx 0 CP_W
        t.u32[base + dy * CP_W + dx] = (a.u64[dx * 3] / n) << 16 | (a.u64[dx * 3 + 1] / n) << 8 | (a.u64[dx * 3 + 2] / n)
      end
    end
    cpg_set(18, to)
    for i 0 385
      a.u64[i] = 0
    end
  end
endfn
fn cp_piece -> i64
  n = pnz_take()
  if n < 0
    cpg_set(8, 1)
  end
  if n > 0
    o = static PNZO
    d = slice o 0 n
    clip_pic_put(d)
  end
  ret n
endfn
fn clip_pic_row src:buf at:i64 up:i64
  if cpg(2) != 1
    ret
  end
  y = cpg(5)
  if y >= cpg(4)
    ret
  end
  cp_shrink(src, at, y)
  cpg_set(5, y + 1)
  if cpg(8) == 0
    pnz_row(src, at, up)
    r = cp_piece()
  end
endfn
fn clip_pic_small off:i64 s:buf
  t = static CPS
  base = CL_MAX * CP_W * CP_H * 4
  n = len(s)
  if off u> CP_W * CP_H * 4 - n
    ret
  end
  for i 0 n
    t[base + off + i] = s[i]
  end
endfn
fn clip_pic_file ino:i64 -> i64
  if cpg(2) != 2
    ret 0
  end
  n = afs_size(ino)
  if n - 1 u>= CP_ROOM
    cpg_set(8, 1)
    ret 0
  end
  b = static CPF
  off = 0
  while off < n
    m = afs_read(ino, off, b, imin(n - off, 32768))
    if m <= 0
      cpg_set(8, 1)
      ret 0
    end
    s = slice b 0 m
    clip_pic_put(s)
    off += m
  end
  ret 1
endfn
static CPF 32768
fn clip_pic_end -> i64
  how = cpg(2)
  if how == 0
    ret 0
  end
  if how == 1
    if cpg(8) == 0
      pnz_end()
      r = cp_piece()
    end
  end
  n = cpg(1) - cpg(7)
  if n <= 0
    cpg_set(8, 1)
  end
  if cpg(8) != 0
    cp_stop()
    ret 0
  end
  ; what was copied before this is older than it
  cl_take()
  p = cl_room()
  if p < 0
    cp_stop()
    ret 0
  end
  cpg_set(2, 0)
  cp_x_set(p, 0, cpg(7))
  cp_x_set(p, 1, n)
  cp_x_set(p, 2, cpg(3) << 16 | cpg(4))
  cpg_set(1, (cpg(1) + 7) / 8 * 8)
  no = cpg(0) + 1
  cpg_set(0, no)
  t = static CPS
  base = CL_MAX * CP_W * CP_H
  to = p * CP_W * CP_H
  for i 0 CP_ALL
    t.u32[to + i] = t.u32[base + i]
  end
  k = AT_CL_PICT
  if cpg(6) == 0
    k = AT_CL_SHOT
  end
  a = static ATB
  m = atext(k)
  l = static CLPT
  at = p * CL_CAP
  for i 0 m
    l[at + i] = a[i]
  end
  if cpg(6) > 0
    ; and the app it is from
    n = atext(AT_CL_FROM)
    for i 0 n
      l[at + m + i] = a[i]
    end
    m += n
    e = at + m
    d = slice l e 64
    m += app_name(cpg(6) - 1, d)
  end
  cl_x8_set(0, 0, m)
  cl_x8_set(0, 1, 0)
  cl_x8_set(0, 2, CK_PIC)
  cl_x8_set(0, 3, cl_now())
  cl_x8_set(0, 4, cpg(6))
  cl_x8_set(0, 5, 0)
  cl_x8_set(0, 6, 0)
  cl_x8_set(0, 7, no)
  s = slice a 0 0
  clip_set(s)
  clip_pic(no)
  if ov(0) == OV_CLIPS
    cl_list()
  end
  ret no
endfn
; where the picture with this number is in the history, or -1
fn cp_find no:i64 -> i64
  n = cls(0)
  if no > 0
    for i 0 n
      if cl_x8(i, 7) == no
        ret i
      end
    end
  end
  ret 0 - 1
endfn
fn clip_pic_live no:i64 -> i64
  if cp_find(no) < 0
    ret 0
  end
  ret 1
endfn
fn clip_pic_drop no:i64
  i = cp_find(no)
  if i >= 0
    cl_drop(i)
    if ov(0) == OV_CLIPS
      cl_again()
    end
  end
endfn
fn clip_pic_save no:i64 f:i64 -> i64
  i = cp_find(no)
  if i < 0
    ret 0
  end
  b = static CPB
  at = cp_x(cl_at(i), 0)
  n = cp_x(cl_at(i), 1)
  s = slice b at n
  if afs_put(f, s, n) == 0
    ret 0
  end
  ret 1
endfn
fn clip_pic_into f:i64 -> i64
  ret clip_pic_save(clip_pic_no(), f)
endfn
; for the picture on the clipboard: its size (w << 16 | h) and how many bytes it has, 0 when there is none
fn clip_pic_wh -> i64
  i = cp_find(clip_pic_no())
  if i < 0
    ret 0
  end
  ret cp_size(cl_at(i))
endfn
fn clip_pic_len -> i64
  i = cp_find(clip_pic_no())
  if i < 0
    ret 0
  end
  ret cp_x(cl_at(i), 1)
endfn
; its bytes from off on into o: how many
fn clip_pic_read off:i64 o:buf -> i64
  i = cp_find(clip_pic_no())
  if i < 0
    ret 0
  end
  n = cp_x(cl_at(i), 1)
  if off u>= n
    ret 0
  end
  n = imin(n - off, len(o))
  b = static CPB
  at = cp_x(cl_at(i), 0) + off
  for k 0 n
    o[k] = b[at + k]
  end
  ret n
endfn

; ---------------------------------------------------------------- the small pictures in the panel
; the one of place p as row r of the panel. They lie in a slot of the desktop's sheet of pictures, one under the other, while it is open
fn cp_draw p:i64 r:i64 x:i64 y:i64
  rrect(x - 1, y - 1, CP_W + 2, CP_H + 2, pk(8, th_ink(), 40))
  if r >= 4
    ret
  end
  sl = cpg(9)
  if pix_ok(sl & 255) * sl == 0
    sl = pix_new(CP_WHO, CP_W, CP_H * 4)
    cpg_set(9, sl)
    for k 0 4
      cpg_set(10 + k, 0)
    end
    if sl == 0
      ic(8, x + CP_W / 2 - 12, y + CP_H / 2 - 12, 24, th_muted())
      ret
    end
  end
  x8 = static CLPX
  no = x8.u64[p * 8 + 7]
  if cpg(10 + r) != no
    cpg_set(10 + r, no)
    im = static VIMG
    t = static CPS
    at = pix_at(sl)
    from = p * CP_W * CP_H
    for j 0 CP_H
      for i 0 CP_W
        im.u32[at + (r * CP_H + j) * PIX_W + i] = t.u32[from + j * CP_W + i]
      end
    end
    pix_touch(sl, r * CP_H, (r + 1) * CP_H)
  end
  pix_draw(sl, x, y, CP_W << 16 | CP_H, r * CP_H, 100 | 7 << 10)
endfn
; the panel is closed: the sheet has its place back
fn cp_rest
  if cpg(9) != 0
    if ov(0) != OV_CLIPS
      pix_free(cpg(9))
      cpg_set(9, 0)
    end
  end
endfn
