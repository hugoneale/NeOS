; prog/sdk.p: what lies under the app SDK in a program outside the kernel. The program is built from the same apps/sdk.p and the same
; app source as the desktop's own copy; the functions here take the place of the desktop's (tools/build_progs.sh keeps the last
; definition of a name). Painting becomes entries of a drawing list, which the desktop checks and paints (docs/PROGRAMS.md); settings,
; the look and the clock come with the state the program fetches before it handles anything (ENV); the rest is a call to the desktop
; (build/prog/desk.p, from prog/desk.txt).
const PL_WORDS 8192
static PL 65536
static PEV 32
; PX: 0 words in the list, 1 the program is to end, 2 a file to open + 1, 3 unsaved as last told, 4 the count of file changes its
; copy of the tree was made at, + 1, 5 the tick ticks_since was last asked at, 6 the count of clipboard changes its copy is from,
; 7 the keys held with the last click, 8 to 11 what the runs that follow may paint on (sheet_clip), 12 the picture prog/viewer.p sent
; last, 13 the picture file pic_fetch holds, + 1, 14 the slot whose pixels the kernel copies (pix_fast), 15: 1 for a game, which makes
; a picture every round of the desktop. 16 to 31 are free
static PX 256
; words: see ud_env in shell/deskcalls.p
static ENV 2048
static RAZ 8
const ENV_BYTES 1344
static PLT 4096
; the contents of files are with the desktop: this only keeps apps/vfs.p from bringing its 32 MiB along
static VD 8

fn px k:i64 -> i64
  t = static PX
  ret t.u64[k]
endfn

fn px_set k:i64 v:i64
  t = static PX
  t.u64[k] = v
endfn

fn env k:i64 -> i64
  t = static ENV
  ret t.u64[k]
endfn

; the desktop's state as it is now. A file to open is told once, so it is kept until the loop takes it
fn env_load
  r = dcall(0, ENV_BYTES)
  d = static DKB
  e = static ENV
  for i 0 168
    e.u64[i] = d.u64[i]
  end
  s = static SETS
  for i 0 64
    s.u64[i] = e.u64[16 + i]
  end
  if e.u64[13] != 0
    px_set(2, e.u64[13])
  end
  ; something new on the clipboard
  if px(6) != e.u64[144]
    px_set(6, e.u64[144])
    clip_fetch()
  end
  ; the user's files have changed, or this is the first look at them
  if e.u64[11] & 2 != 0
    if px(4) != e.u64[15] + 1
      px_set(4, e.u64[15] + 1)
      vn_sync()
    end
  end
endfn

; how many 30ths of a second have passed since this was last asked: the apps' own tick handlers count in those
fn ticks_since -> i64
  now = env(4)
  last = px(5)
  px_set(5, now)
  if last == 0
    ret 1
  end
  ret clamp(now - last, 0, 90)
endfn

; ---------------------------------------------------------------- the clipboard: a copy here, the one everybody shares with the desktop
fn clip_fetch
  c = static CLIP
  n = 0
  off = 0
  loop
    rest = 16384 - off
    t = slice c off rest
    n = imin(d_clip_get(off, t), 16384)
    off += 4032
    if off >= n
      break
    end
  end
  cn = static CLIPN
  cn.u64[0] = n
  w = d_clip_what()
  cn.u64[1] = w & 255
  cn.u64[2] = (w >> 8) & 0xffff
  cn.u64[3] = w >> 24
  cn.u64[4] = w & 1
  ; the second form is not here yet
  cn.u64[5] = 0
endfn
fn clip_rich -> i64
  cn = static CLIPN
  n = cn.u64[2]
  if cn.u64[5] == 0
    c = static CLIPR
    off = 0
    while off < n
      rest = 16384 - off
      t = slice c off rest
      if d_clip_form_get(off, t) != n
        ; something else was copied meanwhile
        ret 0
      end
      off += 4032
    end
    cn.u64[5] = 1
  end
  ret n
endfn
fn clip_form kind:i64 s:buf look:i64
  n = len(s)
  if n > 16384
    ret
  end
  c = static CLIPN
  d = static CLIPR
  for i 0 n
    d[i] = s[i]
  end
  c.u64[1] = kind
  c.u64[2] = n
  c.u64[3] = look
  c.u64[5] = 1
  off = 0
  while off < n
    m = imin(n - off, 4032)
    t = slice s off m
    r = d_clip_form(kind | look << 8, off, t)
    px_set(6, px(6) + 1)
    off += m
  end
endfn
; pictures (shell/clippic.p keeps them): the desktop's functions under their own names
fn clip_pic_open w:i64 h:i64 -> i64
  ret d_clip_pic_open(w, h)
endfn
fn clip_pic_put s:buf
  n = len(s)
  off = 0
  while off < n
    m = imin(n - off, 4032)
    t = slice s off m
    d_clip_pic_put(t)
    off += m
  end
endfn
fn clip_pic_small off:i64 s:buf
  n = len(s)
  at = 0
  while at < n
    m = imin(n - at, 4032)
    t = slice s at m
    d_clip_pic_small(off + at, t)
    at += m
  end
endfn
fn clip_pic_file ino:i64 -> i64
  ret d_clip_pic_file(ino)
endfn
fn clip_pic_end -> i64
  ret d_clip_pic_end()
endfn
fn clip_pic_wh -> i64
  ret d_clip_pic_wh()
endfn
fn clip_pic_len -> i64
  ret d_clip_pic_len()
endfn
fn clip_pic_read off:i64 o:buf -> i64
  n = len(o)
  at = 0
  while at < n
    m = imin(n - at, 4032)
    t = slice o at m
    k = d_clip_pic_read(off + at, t)
    if k <= 0
      break
    end
    at += k
    if k < m
      break
    end
  end
  ret at
endfn
; the picture on the clipboard into the empty file ino
fn clip_pic_into ino:i64 -> i64
  ret d_clip_pic_into(ino)
endfn

fn clip_set s:buf
  d = static CLIP
  n = imin(len(s), 16384)
  for i 0 n
    d[i] = s[i]
  end
  c = static CLIPN
  c.u64[0] = n
  for i 1 5
    c.u64[i] = 0
  end
  off = 0
  loop
    m = imin(n - off, 4032)
    t = slice s off m
    d_clip_set(off, t)
    off += m
    if off >= n
      break
    end
  end
  px_set(6, px(6) + (n + 4031) / 4032)
  if n == 0
    px_set(6, px(6) + 1)
  end
endfn

; ---------------------------------------------------------------- the drawing list
fn pl_new
  px_set(0, 0)
endfn

; an entry without text; what may carry the length of one that pl_str adds next
fn pl_put what:i64 x:i64 y:i64 d:i64 c:i64
  l = static PL
  n = px(0)
  if n + 5 + ((what >> 16) & 65535) / 8 + 1 > PL_WORDS
    ret
  end
  l.u64[n] = what
  l.u64[n + 1] = x
  l.u64[n + 2] = y
  l.u64[n + 3] = d
  l.u64[n + 4] = c
  px_set(0, n + 5)
endfn

fn pl_str s:buf
  l = static PL
  n = px(0)
  m = len(s)
  w = (m + 7) / 8
  if n + w > PL_WORDS
    ret
  end
  for i 0 w
    l.u64[n + i] = 0
  end
  for i 0 m
    l[n * 8 + i] = s[i]
  end
  px_set(0, n + w)
endfn

; p = pk(radius, colour, opacity) as apps/sdk.p packs it
fn rrect x:i64 y:i64 w:i64 h:i64 p:i64
  if w <= 0
    ret
  end
  if h <= 0
    ret
  end
  pl_put(2, x, y, (imin(w, 65535) << 16) | imin(h, 65535), (p & 0xffffff) | (((p >> 24) & 0xffff) << 32) | ((p >> 40) << 48))
endfn

; the next boxes are a part of a control that travels to its value: the desktop moves them (shell/live.p). The entry
; stands at the place that names the part; that place is always inside the window where the control is
fn glide x:i64 y:i64 v:i64 how:i64
  pl_put(37 | ((how & 0x1ff) << 32), x, y, 0, v & 0xffff)
endfn

; a rounded box from one colour at the left to another at the right: ra = radius << 16 | opacity, cc = right << 24 | left
fn grad x:i64 y:i64 w:i64 h:i64 ra:i64 cc:i64
  if w <= 0
    ret
  end
  if h <= 0
    ret
  end
  pl_put(20 | ((ra & 0xffffffff) << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), cc & 0xffffffffffff)
endfn

fn dt f:i64 x:i64 y:i64 s:buf col:i64 -> i64
  n = imin(len(s), 2000)
  t = slice s 0 n
  ; 256: NeOS's own words, which privacy mode leaves (apps/sdk.p)
  ps = static PVMS
  pl_put(3 | (n << 16) | ((f | ps.u64[1] << 8) << 32), x, y, 0, col & 0xffffff)
  pl_str(t)
  ret dtw(f, t)
endfn
; the same with the room it has, its middle or its end: what covers it then says nothing about how long it is
; how: the colour, 1 << 32 for the middle or 2 << 32 for the end, the room << 40
fn pl_text f:i64 x:i64 y:i64 s:buf how:i64
  room = (how >> 40) & 65535
  n = imin(len(s), 2000)
  if room > 0
    ; no letter is narrower than a pixel for each of its bytes: what cannot be seen is not sent
    n = imin(n, room + 8)
  end
  t = slice s 0 n
  ps = static PVMS
  pl_put(3 | (n << 16) | ((f | ps.u64[1] << 8) << 32), x, y, room, how & 0xffffffffff)
  pl_str(t)
endfn
; cut to fit by the desktop, which has the letters
fn dtf f:i64 x:i64 y:i64 s:buf wc:i64 -> i64
  room = wc >> 24
  if room <= 0
    ret 0
  end
  pl_text(f, x, y, s, (wc & 0xffffff) | (imin(room, 65535) << 40))
  ret imin(dtw(f, s), room)
endfn
fn dsc f:i64 x:i64 y:i64 s:buf wc:i64
  tw = dtw(f, s)
  if tw < wc >> 24
    pl_text(f, x, y, s, (wc & 0xffffff) | (1 << 32) | (imin(wc >> 24, 65535) << 40))
  else
    r = dt(f, x + ((wc >> 24) - tw) / 2, y, s, wc & 0xffffff)
  end
endfn
fn dsr f:i64 rx:i64 y:i64 s:buf col:i64
  pl_text(f, rx, y, s, (col & 0xffffff) | (2 << 32))
endfn

fn tbuf_w f:i64 s:buf -> i64
  ret dtw(f, s)
endfn

; the looks its buttons were given in Edit layout (shell/style.p): word 0 which state of them this is, 1 how many, then for each the button
; (0 for all buttons), | the kind of change << 24, and how much. Asked for again when the desktop says there is another
static BSTT 2064
fn bst_get id:i64 what:i64 -> i64
  if env(161) == 0
    ret 0
  end
  t = static BSTT
  if t.u64[0] != env(161)
    b = static PLT
    n = clamp(d_bst(b), 0, 128)
    t.u64[1] = n
    n = n * 2
    for i 0 n
      t.u64[2 + i] = b.u64[i]
    end
    t.u64[0] = env(161)
  end
  n = t.u64[1]
  k = id | what << 24
  all = 0
  for i 0 n
    if t.u64[2 + i * 2] == k
      ret t.u64[3 + i * 2]
    end
    if t.u64[2 + i * 2] == what << 24 | 0xffffff
      all = t.u64[3 + i * 2]
    end
  end
  ret all
endfn
; while the layout is edited the desktop is told where the button is
fn bst_mark id:i64 x:i64 y:i64 wp:i64
  if env(162) != 0
    pl_put(51 | (id << 32), x, y, (wp & 65535) << 16 | 36, wp >> 32)
  end
endfn

fn hit id:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(6 | (id << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), 0)
endfn

fn cur_area x:i64 y:i64 w:i64 h:i64 k:i64
  pl_put(11 | (k << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), 0)
endfn

; k = window << 12 | id, as apps/sdk.p passes it
fn ux_slider k:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(12 | ((k & 4095) << 32), x, y, (w << 16) | h, 0)
endfn

fn ux_drag_area k:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(29 | ((k & 4095) << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), 0)
endfn
fn ux_drag_rows k:i64 n:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(29 | ((k & 4095) << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), n)
endfn

; an area files can be picked up from (1) or let go over (2, a whole list 6): app_drag and app_drop hear of it
fn carry_area id:i64 x:i64 y:i64 w:i64 h:i64 what:i64
  pl_put(24 | ((id | (what << 12)) << 32), x, y, (w << 16) | h, 0)
endfn

; what is carried: file ino and n - 1 more, picked with fop_pick
fn carry_give win:i64 ino:i64 n:i64
  d_carry(ino, n)
endfn

; what is dragged has been put on the clipboard: it hangs at the pointer until the button comes up
fn carry_clip win:i64
  d_carry_clip()
endfn

; a control that cannot be used yet, with the desktop's own words for why
fn ux_off x:i64 y:i64 w:i64 h:i64 why:i64
  pl_put(13 | (why << 32), x, y, (w << 16) | h, 0)
endfn

; a button that is only a picture: its word, shown when it is pointed at (why as for ux_off)
fn ux_hint x:i64 y:i64 w:i64 h:i64 why:i64
  pl_put(13 | ((why | 1024) << 32), x, y, (w << 16) | h, 0)
endfn

; what a thing does (shell/tip.p), as apps/sdk.p has it for an app inside the desktop
const TIP_AREA 3584
fn tip_page p:i64
  pl_put(48 | (p << 32), 1, TITLEH, 0, 0)
endfn

fn tips id:i64 s:buf
  n = imin(len(s), 500)
  t = slice s 0 n
  ps = static PVMS
  pl_put(49 | (n << 16) | ((id | ps.u64[1] << 16) << 32), 1, TITLEH, 0, 0)
  pl_str(t)
endfn

fn tip id:i64 k:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  was = pm_raw(1)
  tips(id, s)
  was = pm_raw(was)
endfn

fn tip_area n:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(50 | (n << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), 0)
endfn

; the picture of a game that comes with NeOS, drawn by the desktop (shell/gameart.p): wh = width << 16 | height
fn art g:i64 x:i64 y:i64 wh:i64 how:i64
  pl_put(25 | (g << 32), x, y, wh, how)
endfn

; the desktop's pictures: a line icon, a filled icon, a tile
fn ic a:i64 x:i64 y:i64 s:i64 col:i64
  pl_put(8 | (a << 32), x, y, s, col & 0xffffff)
endfn

fn icon g:i64 x:i64 y:i64 s:i64 p:i64
  pl_put(9 | (g << 32), x, y, s, p)
endfn

fn tile g:i64 x:i64 y:i64 s:i64 p:i64
  pl_put(10 | (g << 32), x, y, s, p)
endfn

fn ic_at x:i64 y:i64 s:i64 col:i64
  pl_put(14, x, y, s, col & 0xffffff)
endfn

fn ic_l u:i64 v:i64 p:i64 q:i64
  pl_put(15, u, v, (p << 16) | q, 0)
endfn

; letters the app draws itself (type/tt.p): pictures into the window's sheet, and runs of them in the drawing list
fn sheet_put off:i64 s:buf -> i64
  ret d_sheet_put(off, s)
endfn

; PX 8 to 11: what the runs that follow may paint on (11 = 0: the whole window)
fn sheet_clip x:i64 y:i64 w:i64 h:i64
  px_set(8, x)
  px_set(9, y)
  px_set(10, w)
  px_set(11, h)
endfn

fn sheet_run x:i64 y:i64 col:i64 recs:buf
  n = imin(len(recs), 8160)
  t = slice recs 0 n
  cx = 0
  cy = 0
  wh = (65535 << 16) | 65535
  if px(10) != 0
    cx = px(8)
    cy = px(9)
    wh = (imin(px(10), 65535) << 16) | imin(px(11), 65535)
  end
  ox = clamp(x - cx + 32768, 0, 65535)
  oy = clamp(y - cy + 32768, 0, 65535)
  pl_put(36 | (n << 16), cx, cy, wh, (col & 0xffffff) | (ox << 24) | (oy << 40))
  pl_str(t)
endfn

; ---------------------------------------------------------------- pictures (apps/pic.p, apps/viewer.p)
; The program keeps a sheet of its own, laid out by the same code, and paints into it; the desktop holds what is shown. A slot here
; remembers the desktop's number for it (word 7); what changed goes over row by row.
fn pix_new win:i64 w:i64 h:i64 -> i64
  sl = pxa_alloc(1, w, h)
  if sl == 0
    ret 0
  end
  d = d_pix_new(w, h)
  if d == 0
    pxa_free(sl)
    ret 0
  end
  pix_s(sl, 7, d)
  ; white here as it is there: nothing to send
  pix_white(sl)
  ret sl
endfn

fn pix_free sl:i64
  if pix_ok(sl) == 0
    ret
  end
  if sl == 0
    ret
  end
  if sl == px(14)
    ; the next picture may get the same number
    px_set(14, 0)
    px_set(15, 0)
  end
  d_pix_free(pix_g(sl, 7))
  pxa_free(sl)
endfn

; rows y0 up to y1 have changed: as many pixels as a request holds at a time, over the ends of rows
fn pix_touch sl:i64 y0:i64 y1:i64
  if sl < 1
    ret
  end
  if pix_ok(sl) == 0
    ret
  end
  w = pix_w(sl)
  y0 = clamp(y0, 0, pix_h(sl))
  y1 = clamp(y1, y0, pix_h(sl))
  im = static VIMG
  b = static PLT
  base = pix_at(sl)
  d = pix_g(sl, 7)
  if sl == px(14)
    if pix_rows(sl, y0, y1) != 0
      ret
    end
    ; the kernel does not take them (any more): the slower way
    px_set(14, 0)
  end
  p = y0 * w
  pe = y1 * w
  while p < pe
    m = imin(pe - p, 1008)
    y = p / w
    x = p % w
    for i 0 m
      b.u32[i] = im.u32[base + y * PIX_W + x]
      x += 1
      if x >= w
        x = 0
        y += 1
      end
    end
    m4 = m * 4
    t = slice b 0 m4
    if d_pix_put(d, p * 4, t) == 0
      ret
    end
    p += m
  end
endfn

fn pix_part sl:i64 xy0:i64 xy1:i64
  if sl < 1
    ret
  end
  if pix_ok(sl) == 0
    ret
  end
  x0 = clamp(xy0 >> 32, 0, pix_w(sl))
  y0 = clamp(xy0 & 0xffffffff, 0, pix_h(sl))
  x1 = clamp(xy1 >> 32, x0, pix_w(sl))
  y1 = clamp(xy1 & 0xffffffff, y0, pix_h(sl))
  rw = x1 - x0
  if rw == 0
    ret
  end
  im = static VIMG
  b = static PLT
  base = pix_at(sl)
  d = pix_g(sl, 7)
  ; whole rows of the box, as many as a request holds; a box wider than that goes in rows
  if rw > 1008
    pix_touch(sl, y0, y1)
    ret
  end
  per = 1008 / rw
  y = y0
  while y < y1
    k = imin(per, y1 - y)
    m = 0
    for j 0 k
      row = base + (y + j) * PIX_W + x0
      for i 0 rw
        b.u32[m] = im.u32[row + i]
        m += 1
      end
    end
    m4 = m * 4
    t = slice b 0 m4
    if d_pix_box(d, (x0 << 16) | y, rw, t) == 0
      ret
    end
    y += k
  end
endfn

; rows of the slot of pix_fast go over by the kernel, 64 KiB at a time (kernel/game.p). 1 when it took them
fn pix_rows sl:i64 y0:i64 y1:i64 -> i64
  im = static VIMG
  w = pix_w(sl)
  base = pix_at(sl)
  most = imax(16384 / w, 1)
  y = y0
  while y < y1
    n = imin(y1 - y, most)
    o = (base + y * PIX_W) * 4
    m = ((n - 1) * PIX_W + w) * 4
    s = slice im o m
    last = 0
    if y + n >= y1
      last = 1
    end
    what = y | (n << 16) | (last << 32)
    st = PIX_W * 4
    r = syscall 54 s what st
    if r < 0
      ret 0
    end
    y += n
  end
  ret 1
endfn

; apps/game.p has what these three do
fn pix_fast sl:i64 -> i64
  if pix_ok(sl) == 0
    ret 0
  end
  if sl < 1
    ret 0
  end
  r = d_pix_fast(pix_g(sl, 7))
  if r == 0
    ret 0
  end
  px_set(14, sl)
  px_set(15, r >> 1)
  ret 1
endfn

fn scr_full on:i64 -> i64
  ret d_scr_full(on)
endfn

fn game_in o:buf -> i64
  s = slice o 0 160
  r = syscall 55 s
  if r < 0
    ret 0
  end
  ret r
endfn

fn gm_drop sl:i64
endfn

fn game_ticks -> i64
  r = syscall 6
  ret r
endfn

; the game's own stream of the sound service (svc/sound.p), with little delay. GSN: 0 the link + 1, 1 rate, 2 the tick the stream runs
; from, 3 frames handed over since then, 4 when it last asked how much waits; from byte 64 a request and its answer
static GSN 256
; so much sound is on its way ahead of the clock, in hundredths of a second: what the service wants to have in time
const GSN_LEAD 3
fn gsnd_rq op:i64 a:i64 b:i64 -> i64
  g = static GSN
  l = g.u64[0] - 1
  if l < 0
    ret 0 - 99
  end
  g.u64[8] = op
  g.u64[9] = a
  g.u64[10] = b
  g.u64[11] = 0
  g.u64[12] = 0
  m = slice g 64 40
  r = syscall 18 l m 1
  if r >= 0
    m = slice g 128 64
    r = syscall 19 l m 1
    if r >= 32
      ret g.u64[16]
    end
  end
  r = syscall 20 l
  g.u64[0] = 0
  ret 0 - 99
endfn

fn gsnd_open rate:i64 -> i64
  g = static GSN
  ; "/run/sound"
  g.u64[8] = 0x756f732f6e75722f
  g.u64[9] = 0x646e
  p = slice g 64 10
  l = syscall 17 p
  if l < 0
    ret 0
  end
  g.u64[0] = l + 1
  g.u64[1] = rate
  if gsnd_rq(6, rate, 1) != 0
    ret 0
  end
  r = gsnd_rq(8, 4, 1)
  g.u64[2] = game_ticks()
  g.u64[3] = 0
  g.u64[4] = g.u64[2]
  ret 1
endfn

fn gsnd_due -> i64
  g = static GSN
  if g.u64[0] == 0
    ret 0
  end
  t = game_ticks()
  rate = g.u64[1]
  ; every other second: how much really waits there. The card's clock and this one never agree quite
  if t - g.u64[4] > 200
    g.u64[4] = t
    taken = gsnd_rq(7, 0, 0)
    if taken >= 0
      if taken - g.u64[17] > rate * 12 / 100
        g.u64[3] = g.u64[3] + rate / 50
      end
    end
  end
  n = (t - g.u64[2] + GSN_LEAD) * rate / 100 - g.u64[3]
  if n > rate / 8
    ; held up for longer than that: what was missed stays missed
    g.u64[2] = t
    g.u64[3] = 0
    n = GSN_LEAD * rate / 100
  end
  ret imax(n, 0)
endfn

fn gsnd_put b:buf n:i64
  g = static GSN
  l = g.u64[0] - 1
  if l < 0
    ret
  end
  b.u64[0] = 9
  k = 8 + n * 2
  m = slice b 0 k
  r = syscall 18 l m 1
  if r < 0
    g.u64[0] = 0
    ret
  end
  g.u64[3] = g.u64[3] + n
endfn

fn pix_draw sl:i64 x:i64 y:i64 wh:i64 sxy:i64 z:i64
  if sl < 1
    ret
  end
  if pix_ok(sl) == 0
    ret
  end
  pl_put(28 | (pix_g(sl, 7) << 32) | (clamp(z & 1023, 0, 800) << 40) | (((z >> 10) & 255) << 50), x, y, wh, sxy)
endfn

; the Image Viewer's own picture
fn view_blit ox:i64 oy:i64 z:i64 xy0:i64 box:i64 wh:i64
  x0 = xy0 >> 32
  y0 = xy0 & 0xffffffff
  pl_put(17 | (z << 32), x0, y0, ((box >> 32) << 16) | (box & 65535), ((x0 - ox) << 48) | ((y0 - oy) << 32) | wh)
endfn

; the one picture file being read: the decoders take it from VD (px 13: its number + 1). A program that reads pictures says how large
; VD is to be, and AMEM for the JPEG decoder's work (prog/viewer.p; `room` in an app's app.txt)
fn pic_fetch ino:i64
  if px(13) == ino + 1
    ret
  end
  px_set(13, ino + 1)
  d = static VD
  n = imin(afs_size(ino), len(d))
  s = slice d 0 n
  got = afs_read(ino, 0, s, n)
endfn

; a picture from the clipboard lies there too
fn clip_pic_base n:i64 -> i64
  d = static VD
  px_set(13, 0)
  if n > len(d)
    ret 0 - 1
  end
  ret 0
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

fn ic_ring u:i64 v:i64 r:i64
  pl_put(22, u, v, r, 0)
endfn

; ---------------------------------------------------------------- what the SDK reads from the desktop
fn lk k:i64 -> i64
  if k < 0
    ret 0 - 1
  end
  if k >= 32
    if k < 44
      ret env(116 + k)
    end
    ret 0 - 1
  end
  ret env(80 + k)
endfn

; whether its window is a dark sheet: one window can be dark on a light desktop (shell/style.p)
fn st_dark -> i64
  ret env(160)
endfn

fn lk_or k:i64 d:i64 -> i64
  v = lk(k)
  if v < 0
    ret d
  end
  ret v
endfn

fn lk_acc_off
endfn
fn lk_fresh
  env_load()
endfn

; living colour (apps/alive.p): the sums are the desktop's. A program asks for each colour once and keeps the answer until the accent,
; the light or the theme is another; it draws when it is told to, so its own colours stand at rest, and the theme's colours in its
; list (0x1000000 + n) follow the sound on the desktop
static LCP 1040
fn lc_ask kind:i64 c:i64 bg:i64 -> i64
  t = static LCP
  st = (th_acc0() | (st_dark() << 24) | (ss_get(S_THEME) << 25)) + 1
  if t.u64[128] != st
    for i 0 128
      t.u64[i] = 0
    end
    t.u64[128] = st
  end
  k = (c | (bg << 24) | (kind << 48)) + 1
  i = (k ^ (k >> 7) ^ (k >> 19) ^ (k >> 31)) & 63
  for n 0 4
    j = (i + n) & 63
    if t.u64[j * 2] == k
      ret t.u64[j * 2 + 1]
    end
    if t.u64[j * 2] == 0
      i = j
      break
    end
  end
  v = d_lc_own(kind, c, bg)
  t.u64[i * 2] = k
  t.u64[i * 2 + 1] = v
  ret v
endfn

fn lc_tint c:i64 -> i64
  ret lc_ask(0, c & 0xffffff, 0)
endfn

fn lc_ink c:i64 bg:i64 -> i64
  ret lc_ask(1, c & 0xffffff, bg & 0xffffff)
endfn

fn lc_acc -> i64
  ret th_acc0()
endfn

fn lc_hue -> i64
  ret d_lc_own(2, 0, 0)
endfn

fn lc_strip i:i64 -> i64
  ret lc_ask(3, i, 0)
endfn

fn lc_put k:i64 v:i64
  d_lc_put(k, v)
  env_load()
endfn

fn lc_pick h:i64
  lc_put(64, h)
endfn

fn ss_put k:i64 v:i64
  d_ss_put(k, v)
  env_load()
endfn

; the first 32 come with the state every program is told; the ones after them are asked for
fn sys_get i:i64 -> i64
  if i < 0
    ret 0
  end
  if i >= 64
    ret 0
  end
  if i >= 32
    ret d_sysx(i)
  end
  ret env(112 + i)
endfn

; thirtieths of a second by the real clock, as the desktop counts them (shell/motion.p)
fn tick_real -> i64
  ret env(4)
endfn

fn gget k:i64 -> i64
  if k == G_TICK
    ret env(4)
  end
  if k == G_HM
    ret env(5)
  end
  if k == G_DAY
    ret env(6)
  end
  if k == G_W
    ret env(7)
  end
  if k == G_H
    ret env(8)
  end
  ret d_gget(k)
endfn

; its own window from what it was told, any other from the desktop (for a program that may ask)
fn wget id:i64 f:i64 -> i64
  if id == env(0)
    if f == W_USED
      ret 1
    end
    if f == W_W
      ret env(1)
    end
    if f == W_H
      ret env(2)
    end
    if f == W_X
      ret env(9)
    end
    if f == W_Y
      ret env(10)
    end
    ; which app it is: code shared between panels asks its own window
    if f == W_APP
      ret env(146)
    end
  end
  ret d_wget(id, f)
endfn

; closing its own window is ending
fn wm_close id:i64
  if id == env(0)
    px_set(1, 1)
    ret
  end
  d_wm_close(id)
endfn

fn mix c1:i64 c2:i64 a:i64 -> i64
  na = 256 - a
  rb = (((c1 & 0xff00ff) * na + (c2 & 0xff00ff) * a) >> 8) & 0xff00ff
  g = (((c1 & 0xff00) * na + (c2 & 0xff00) * a) >> 8) & 0xff00
  ret rb | g
endfn

fn clamp x:i64 lo:i64 hi:i64 -> i64
  if x < lo
    ret lo
  end
  if x > hi
    ret hi
  end
  ret x
endfn

; ---------------------------------------------------------------- the user's files: more than one request holds goes in parts
; ---- large pieces of a file by way of a lent buffer (kernel/lend.p), 128 KiB each, three at most for a program
fn lend op:i64 p:buf n:i64 off:i64 !os -> i64
  a = slice p 0 n
  r = syscall 22 op a off
  ret r
endfn

fn ra_op op:i64 s:i64 -> i64
  z = static RAZ
  ret lend(op | (s << 8), z, 0, 0)
endfn

; read n bytes (at most 131072) of file i from byte off on, while the program goes on: a number for ra_got, ra_take and ra_drop, or -1 when
; it cannot be asked for now (three are under way, or others have the buffers)
fn ra_ask i:i64 off:i64 n:i64 -> i64
  s = ra_op(0, 0)
  if s < 0
    ret -1
  end
  if d_lend_read(s, i, off, n) == 0
    r = ra_op(5, s)
    ret -1
  end
  ret s
endfn

; how many bytes came (0 at the end of the file), -11 not there yet, -2 the file has gone, -5 the drive could not be read
fn ra_got s:i64 -> i64
  ret ra_op(1, s)
endfn

; the same, waiting for it
fn ra_wait s:i64 -> i64
  ret ra_op(2, s)
endfn

; bytes of it, from its byte off on, as many as dst takes: how many
fn ra_take s:i64 off:i64 dst:buf -> i64
  ret lend(3 | (s << 8), dst, len(dst), off)
endfn

; done with it, or not wanted any more: then a read under way is forgotten
fn ra_drop s:i64
  r = ra_op(5, s)
endfn

; a large read: three pieces asked for ahead, so that the drive works while the bytes are taken. How many bytes; 0 also when no buffer is free
static RAQ 32
fn afs_rbig i:i64 off:i64 dst:buf n:i64 -> i64
  q = static RAQ
  asked = 0
  got = 0
  head = 0
  cnt = 0
  loop
    while cnt < 3
      m = imin(n - asked, 131072)
      if m <= 0
        break
      end
      s = ra_ask(i, off + asked, m)
      if s < 0
        break
      end
      q.u64[(head + cnt) % 3] = s
      cnt += 1
      asked += m
    end
    if cnt == 0
      break
    end
    s = q.u64[head]
    want = imin(n - got, 131072)
    r = ra_wait(s)
    if r > 0
      t = slice dst got r
      r = ra_take(s, 0, t)
    end
    ra_drop(s)
    head = (head + 1) % 3
    cnt -= 1
    if r > 0
      got += r
    end
    if r < want
      ; the end of the file, or it cannot be read: what was asked for behind it is not wanted
      while cnt > 0
        ra_drop(q.u64[head])
        head = (head + 1) % 3
        cnt -= 1
      end
      break
    end
  end
  ret got
endfn

fn afs_wbig i:i64 off:i64 src:buf n:i64 -> i64
  s = ra_op(0, 0)
  if s < 0
    ret -1
  end
  put = 0
  while put < n
    m = imin(n - put, 131072)
    t = slice src put m
    if lend(4 | (s << 8), t, m, 0) != m
      break
    end
    r = d_lend_write(s, i, off + put, m)
    if r > 0
      put += r
    end
    if r != m
      break
    end
  end
  ra_drop(s)
  ret put
endfn

fn afs_read i:i64 off:i64 dst:buf n:i64 -> i64
  got = 0
  if n > 4032
    ; all of it, or as far as it went: the rest, if there is any, the old way
    while n - got > 4032
      rest = n - got
      t = slice dst got rest
      r = afs_rbig(i, off + got, t, rest)
      if r <= 0
        break
      end
      got += r
    end
  end
  while got < n
    m = imin(n - got, 4032)
    t = slice dst got m
    r = d_afs_read(i, off + got, t, m)
    if r <= 0
      break
    end
    got += r
    if r < m
      break
    end
  end
  ret got
endfn

fn afs_write i:i64 off:i64 src:buf n:i64 -> i64
  put = 0
  if n > 4032
    put = imax(afs_wbig(i, off, src, n), 0)
  end
  while put < n
    m = imin(n - put, 4032)
    t = slice src put m
    r = d_afs_write(i, off + put, t, m)
    if r <= 0
      break
    end
    put += r
  end
  env_load()
  ret put
endfn

fn afs_put i:i64 src:buf n:i64 -> i64
  if n <= 4032
    t = slice src 0 n
    r = d_afs_put(i, t, n)
    env_load()
    ret r
  end
  if n > 131072
    ; more than the desktop gathers (ud_put_part)
    isbig = vfs_big(i)
    if n >= 1048576
      isbig = 1
    end
    if isbig != 0
      ; a file on the drive (shell/bigfile.p) is only written on from its end: it is emptied first, and its old contents are gone even
      ; when the drive turns out to be full
      vfs_trunc(i, 0)
      r = afs_write(i, 0, src, n)
      if r != n
        ret 0
      end
      ret 1
    end
    ; the last piece goes first: it makes the room for all of them, so that when there is none the old contents stay
    put = (n - 1) / 4032 * 4032
    m = n - put
    t = slice src put m
    if d_afs_write(i, put, t, m) != m
      env_load()
      ret 0
    end
    if afs_write(i, 0, src, put) != put
      ret 0
    end
    vfs_trunc(i, n)
    env_load()
    ret 1
  end
  put = 0
  while put < n
    m = imin(n - put, 4032)
    t = slice src put m
    if d_put_part(put, t) == 0
      ret 0
    end
    put += m
  end
  r = d_put_end(i, n)
  env_load()
  ret r
endfn

; wait a moment (one hundredth of a second) for something the desktop is doing
fn stick_nap !os
  r = syscall 3 1
endfn

; hundredths of a second since NeOS started
fn stick_clock !os -> i64
  t = syscall 6
  ret t
endfn

; ---------------------------------------------------------------- the program's copy of its part of the file tree
; apps/vfs.p looks names, sizes and folders up in VN as it does in the desktop; here VN is a copy, fetched again whenever the desktop
; says the files have changed. The contents stay with the desktop (VD is not here).
fn vn_sync
  t = static VN
  for i 0 VMAXINO
    t.u64[i * VSTRIDE + V_KIND] = 0
  end
  b = static PLT
  from = 1
  loop
    nx = d_vn_part(from, b)
    c = imin(b.u64[0], 35)
    for e 0 c
      at = 1 + e * 14
      i = b.u64[at]
      if i > 0
        if i < VMAXINO
          for k 0 VSTRIDE
            t.u64[i * VSTRIDE + k] = b.u64[at + 1 + k]
          end
        end
      end
    end
    if nx <= from
      break
    end
    from = nx
  end
endfn

fn vset i:i64 k:i64 v:i64
  d_vset(i, k, v)
  env_load()
endfn

; file jobs: the desktop does them (apps/fileop.p there) and shows their window
fn click_mods -> i64
  ret px(7)
endfn

fn files_undo win:i64
  d_fl_undo()
endfn

fn fop_busy -> i64
  ret d_fop_busy()
endfn

fn fop_copy win:i64 src:i64 dir:i64 name:buf -> i64
  ret d_fop_copy(src, dir, name)
endfn

fn fop_move win:i64 kind:i64 ino:i64 dir:i64 name:buf -> i64
  ret d_fop_move(kind, ino, dir, name)
endfn

fn fop_pick win:i64 k:i64 s:buf -> i64
  ret d_fop_pick(k, s)
endfn

fn fop_batch win:i64 kind:i64 n:i64 dir:i64 -> i64
  ret d_fop_batch(kind, n, dir)
endfn

fn fop_sort win:i64 n:i64 ng:i64 dir:i64 -> i64
  ret d_fop_sort(n, ng, dir)
endfn

fn fop_zip win:i64 n:i64 -> i64
  ret d_fop_zip(n)
endfn

fn fop_delete win:i64 kind:i64 ino:i64 -> i64
  ret d_fop_delete(kind, ino)
endfn

; what the app's tile shows (shell/tiles.p). The desktop knows whose window it is
fn tile_say win:i64 st:i64 pos:i64 all:i64 s:buf
  tile_tell(st, pos, all, s)
endfn

; the menu of the right button is shown by the desktop: hand over the list
fn ctx_show win:i64
  b = static CTB
  s = slice b 0 392
  d_ctx(s)
endfn

; ---------------------------------------------------------------- the screen, for a program that shows or records it (docs/SHARE.md)
fn see_ask win:i64 kind:i64 -> i64
  ret d_share_ask(kind)
endfn
fn see_state -> i64
  ret d_share_state()
endfn
fn see_next
  r = d_share_next()
endfn
fn see_stop
  r = d_share_stop()
endfn
; bytes of the picture from byte off on, into o: both multiples of 8, at most 65536. 1, or 0 when it may not be seen
fn see_rows o:buf off:i64 -> i64
  r = syscall 56 o off
  if r < 0
    ret 0
  end
  ret 1
endfn
