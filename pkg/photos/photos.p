; pkg/photos: Photos. The pictures of /home/neo/Pictures and of the folders in it (its albums) as small pictures, a page at a time,
; made one a tick so the window never stands still; one picture large, previous and next, a slideshow, delete, and on to Paint.
; Every small picture is a slot of its own in the desktop's sheet (apps/pic.p); one slot of 640 x 480 is where files are worked
; out and where the large picture is shown. Every name starts with pho_ or PHO_.
; 0 the small pictures, 1 one picture
const PHO_MODE 0
const PHO_SEL 1
const PHO_PAGE 2
const PHO_N 3
; the folder shown, and the Pictures folder itself
const PHO_CUR 4
const PHO_ROOT 5
; the slot files are worked out in
const PHO_SCR 6
; the file whose picture lies there for showing (0: none), its size, and 1 when it could not be read
const PHO_SHOW 7
const PHO_SW 8
const PHO_SH 9
const PHO_ERR 10
; 0, or the tick the slideshow last stepped at
const PHO_PLAYS 11
; the tick the folder was last looked at
const PHO_TICKS 12
; small pictures on a page, as last drawn
const PHO_PER 13
const PHO_SURE 14
const PHO_NDIR 15
const PHO_COLS 16
const PHO_TW 160
const PHO_TH 120
const PHO_MAXP 24
static PHO_L 16384
; the pictures of the folder, by file number
static PHO_F 4096
; the page's small pictures: file, slot (0: not made yet, -1: cannot be read)
static PHO_S 512
static PHO_D 128
static PHO_B 128

fn pho_file i:i64 -> i64
  f = static PHO_F
  ret f.u64[i & 511]
endfn

; give the page's small pictures back
fn pho_drop
  s = static PHO_S
  for i 0 PHO_MAXP
    if s.u64[i * 2 + 1] > 0
      pix_free(s.u64[i * 2 + 1])
    end
    s.u64[i * 2] = 0
    s.u64[i * 2 + 1] = 0
  end
endfn

; read the folder again: 1 when its pictures are not the ones known
fn pho_scan win:i64 -> i64
  l = static PHO_L
  f = static PHO_F
  d = static PHO_D
  b = static ATB
  n = atext(AT_PHO_DIR)
  s = slice b 0 n
  root = afs_resolve(1, s)
  as_set(win, PHO_ROOT, root)
  if root == 0
    as_set(win, PHO_N, 0)
    as_set(win, PHO_NDIR, 0)
    ret 0
  end
  ; the albums: the folders in Pictures
  ls = slice l 0 16384
  n = imin(vfs_list(root, ls), 2040)
  nd = 0
  for i 0 n
    c = l.u64[i]
    if vfs_kind(c) == VKIND_DIR
      if nd < 12
        d.u64[nd] = c
        nd += 1
      end
    end
  end
  as_set(win, PHO_NDIR, nd)
  cur = as_get(win, PHO_CUR)
  ok = 0
  if cur == root
    ok = 1
  end
  for i 0 nd
    if d.u64[i] == cur
      ok = 1
    end
  end
  if ok == 0
    cur = root
    as_set(win, PHO_CUR, cur)
  end
  n = imin(vfs_list(cur, ls), 2040)
  m = 0
  diff = 0
  for i 0 n
    c = l.u64[i]
    if file_kind(c) == 2
      if m < 512
        if f.u64[m] != c
          diff = 1
          f.u64[m] = c
        end
        m += 1
      end
    end
  end
  if m != as_get(win, PHO_N)
    diff = 1
  end
  as_set(win, PHO_N, m)
  if diff != 0
    pho_drop()
    as_set(win, PHO_SEL, clamp(as_get(win, PHO_SEL), 0, imax(m - 1, 0)))
    if m == 0
      as_set(win, PHO_MODE, 0)
    end
    as_set(win, PHO_SHOW, 0)
  end
  ret diff
endfn

fn pho_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  as_set(win, PHO_PER, 12)
  as_set(win, PHO_COLS, 4)
  s = static PHO_S
  for i 0 48
    s.u64[i] = 0
  end
  as_set(win, PHO_SCR, pix_new(win, IMW, IMH))
  r = pho_scan(win)
endfn

; file ino large: worked out into the slot, and told
fn pho_show win:i64 ino:i64
  if as_get(win, PHO_SHOW) == ino
    ret
  end
  as_set(win, PHO_SHOW, ino)
  as_set(win, PHO_ERR, 0)
  scr = as_get(win, PHO_SCR)
  ok = 0
  if scr != 0
    if pic_open(ino) == 0
      ok = pix_take(scr)
    end
  end
  if ok == 0
    as_set(win, PHO_ERR, 1)
    ret
  end
  as_set(win, PHO_SW, pic_get(PC_OW))
  as_set(win, PHO_SH, pic_get(PC_OH))
  pix_touch(scr, 0, pic_get(PC_OH))
endfn

; the small picture for place pos of the page, from file ino: the mean of the pixels that fall on each of its own
fn pho_thumb win:i64 pos:i64 ino:i64
  s = static PHO_S
  s.u64[pos * 2] = ino
  s.u64[pos * 2 + 1] = 0 - 1
  scr = as_get(win, PHO_SCR)
  if scr == 0
    ret
  end
  ; the slot is used for this now: the large picture has to be worked out again when it is wanted
  as_set(win, PHO_SHOW, 0)
  if pic_open(ino) != 0
    ret
  end
  if pix_take(scr) == 0
    ret
  end
  w = pic_get(PC_OW)
  h = pic_get(PC_OH)
  tw = w
  th = h
  if tw > PHO_TW
    th = imax(h * PHO_TW / w, 1)
    tw = PHO_TW
  end
  if th > PHO_TH
    tw = imax(w * PHO_TH / h, 1)
    th = PHO_TH
  end
  sl = pix_new(win, tw, th)
  if sl == 0
    s.u64[pos * 2 + 1] = 0
    s.u64[pos * 2] = 0
    as_set(win, PHO_ERR, 2)
    ret
  end
  im = static VIMG
  src = pix_at(scr)
  dst = pix_at(sl)
  for ty 0 th
    ya = ty * h / th
    yb = imax((ty + 1) * h / th, ya + 1)
    for tx 0 tw
      xa = tx * w / tw
      xb = imax((tx + 1) * w / tw, xa + 1)
      r = 0
      g = 0
      b = 0
      for yy ya yb
        row = src + yy * PIX_W
        for xx xa xb
          c = im.u32[row + xx]
          r += (c >> 16) & 255
          g += (c >> 8) & 255
          b += c & 255
        end
      end
      k = (yb - ya) * (xb - xa)
      im.u32[dst + ty * PIX_W + tx] = ((r / k) << 16) | ((g / k) << 8) | (b / k)
    end
  end
  pix_touch(sl, 0, th)
  s.u64[pos * 2 + 1] = sl
endfn

; the page that holds the chosen picture
fn pho_page win:i64
  per = imax(as_get(win, PHO_PER), 1)
  p = as_get(win, PHO_SEL) / per
  if p != as_get(win, PHO_PAGE)
    as_set(win, PHO_PAGE, p)
    pho_drop()
  end
endfn

fn pho_step win:i64 d:i64
  n = as_get(win, PHO_N)
  if n == 0
    ret
  end
  as_set(win, PHO_SEL, (as_get(win, PHO_SEL) + d + n * 4) % n)
  as_set(win, PHO_SURE, 0)
  pho_page(win)
endfn

fn pho_tick win:i64
  ; by the clock (30 to a second), however often this is called: a look at the folder every second
  now = gget(G_TICK)
  if now - as_get(win, PHO_TICKS) >= 30
    as_set(win, PHO_TICKS, now)
    r = pho_scan(win)
  end
  n = as_get(win, PHO_N)
  if as_get(win, PHO_MODE) == 1
    if as_get(win, PHO_PLAYS) != 0
      if now - as_get(win, PHO_PLAYS) >= 90
        as_set(win, PHO_PLAYS, now)
        pho_step(win, 1)
      end
    end
    ret
  end
  ; the next small picture of the page that is not made yet
  s = static PHO_S
  per = imin(as_get(win, PHO_PER), PHO_MAXP)
  first = as_get(win, PHO_PAGE) * per
  for i 0 per
    if first + i < n
      f = pho_file(first + i)
      if s.u64[i * 2] != f
        if s.u64[i * 2 + 1] > 0
          pix_free(s.u64[i * 2 + 1])
        end
        pho_thumb(win, i, f)
        ret
      end
    end
  end
endfn

; start the slideshow, or stop it: while it runs PHO_PLAYS is the tick of its last step
fn pho_play win:i64
  if as_get(win, PHO_PLAYS) != 0
    as_set(win, PHO_PLAYS, 0)
  else
    as_set(win, PHO_PLAYS, imax(gget(G_TICK), 1))
  end
endfn

fn pho_delete win:i64
  if as_get(win, PHO_SURE) == 0
    as_set(win, PHO_SURE, 1)
    ret
  end
  as_set(win, PHO_SURE, 0)
  n = as_get(win, PHO_N)
  if n == 0
    ret
  end
  r = vfs_remove(pho_file(as_get(win, PHO_SEL)))
  r = pho_scan(win)
  pho_page(win)
endfn

fn pho_album win:i64 dir:i64
  as_set(win, PHO_CUR, dir)
  as_set(win, PHO_SEL, 0)
  as_set(win, PHO_PAGE, 0)
  as_set(win, PHO_MODE, 0)
  as_set(win, PHO_N, 0 - 1)
  r = pho_scan(win)
endfn

fn pho_click win:i64 hit:i64 x:i64 y:i64
  if hit >> 12 != 0
    ret
  end
  n = as_get(win, PHO_N)
  if hit != 6
    as_set(win, PHO_SURE, 0)
  end
  if hit == 1
    as_set(win, PHO_MODE, 0)
    as_set(win, PHO_PLAYS, 0)
  end
  if hit == 2
    pho_step(win, 0 - 1)
  end
  if hit == 3
    pho_step(win, 1)
  end
  if hit == 4
    pho_play(win)
    if n > 0
      as_set(win, PHO_MODE, 1)
    end
  end
  if hit == 5
    if n > 0
      app_open_file(A_PAINT, pho_file(as_get(win, PHO_SEL)))
    end
  end
  if hit == 15
    if n > 0
      f = pho_file(as_get(win, PHO_SEL))
      if ss_get(S_WALLPIC) == f
        r = wall_off()
      else
        r = wall_set(f)
      end
    end
  end
  if hit == 6
    pho_delete(win)
  end
  ; a page back or on
  if hit == 7
    per = imax(as_get(win, PHO_PER), 1)
    as_set(win, PHO_SEL, imax(as_get(win, PHO_SEL) - per, 0))
    pho_page(win)
  end
  if hit == 8
    per = imax(as_get(win, PHO_PER), 1)
    if (as_get(win, PHO_PAGE) + 1) * per < n
      as_set(win, PHO_SEL, (as_get(win, PHO_PAGE) + 1) * per)
      pho_page(win)
    end
  end
  if hit == 20
    pho_album(win, as_get(win, PHO_ROOT))
  end
  if hit > 20
    if hit <= 20 + as_get(win, PHO_NDIR)
      d = static PHO_D
      pho_album(win, d.u64[hit - 21])
    end
  end
  if hit >= 100
    i = as_get(win, PHO_PAGE) * as_get(win, PHO_PER) + hit - 100
    if i < n
      ; a press on the chosen one opens it
      if as_get(win, PHO_SEL) == i
        as_set(win, PHO_MODE, 1)
      end
      as_set(win, PHO_SEL, i)
    end
  end
endfn

; the chosen picture on the clipboard
fn pho_copy win:i64
  n = as_get(win, PHO_N)
  sel = as_get(win, PHO_SEL)
  if sel >= n
    ret
  end
  ino = pho_file(sel)
  pho_show(win, ino)
  if as_get(win, PHO_ERR) != 0
    ret
  end
  wh = as_get(win, PHO_SW) << 16 | as_get(win, PHO_SH)
  r = pic_copy(pix_at(as_get(win, PHO_SCR)), wh, ino, pic_get(PC_SW) << 16 | pic_get(PC_SH))
endfn
; the small picture under the held pointer is dragged away
fn pho_carry win:i64 id:i64
  i = as_get(win, PHO_PAGE) * as_get(win, PHO_PER) + id - 100
  if i >= as_get(win, PHO_N)
    ret
  end
  as_set(win, PHO_SEL, i)
  pho_copy(win)
  if as_get(win, PHO_ERR) == 0
    carry_clip(win)
  end
endfn
; the picture on the clipboard as a new file of the album that is open
fn pho_paste win:i64
  if clip_kind() != 1
    ret
  end
  files_paste_pic(win, as_get(win, PHO_CUR))
  r = pho_scan(win)
  pho_drop()
endfn
fn pho_key win:i64 c:i64 mods:i64
  as_set(win, PHO_SURE, 0)
  if mods & 4 != 0
    if c == 99
      pho_copy(win)
    end
    if c == 118
      pho_paste(win)
    end
    ret
  end
  cols = imax(as_get(win, PHO_COLS), 1)
  n = as_get(win, PHO_N)
  one = as_get(win, PHO_MODE)
  if c == 27
    as_set(win, PHO_MODE, 0)
    as_set(win, PHO_PLAYS, 0)
  end
  if c == 13
    if n > 0
      as_set(win, PHO_MODE, 1)
    end
  end
  if c == 32
    if n > 0
      pho_play(win)
      as_set(win, PHO_MODE, 1)
    end
  end
  if c == 200
    pho_step(win, 0 - 1)
  end
  if c == 201
    pho_step(win, 1)
  end
  if one == 0
    sel = as_get(win, PHO_SEL)
    if c == 202
      if sel >= cols
        as_set(win, PHO_SEL, sel - cols)
      end
    end
    if c == 203
      if sel + cols < n
        as_set(win, PHO_SEL, sel + cols)
      end
    end
    pho_page(win)
  end
endfn

; "12 pictures" into PHO_B; returns the length
fn pho_count n:i64 -> i64
  b = static PHO_B
  a = static ATB
  m = uw_utoa(b, 0, n)
  b[m] = 32
  m += 1
  k = AT_PHO_COUNT
  if n == 1
    k = AT_PHO_COUNT1
  end
  kn = atext(k)
  for i 0 kn
    b[m + i] = a[i]
  end
  ret m + kn
endfn

fn pho_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  b = static PHO_B
  n = as_get(win, PHO_N)
  top = y + TITLEH + 10
  ; the albums down the left side
  d = static PHO_D
  dk(F_SMALL, x + 16, top + 6, AT_PHO_ALBUMS, mut)
  cur = as_get(win, PHO_CUR)
  nd = as_get(win, PHO_NDIR)
  nd1 = nd + 1
  for i 0 nd1
    ry = top + 34 + i * 36
    dir = as_get(win, PHO_ROOT)
    if i > 0
      dir = d.u64[i - 1]
    end
    sel = 0
    if dir == cur
      sel = 1
    end
    row_bg(x + 16, ry, 160, 32, sel)
    if i == 0
      dk(F_BODY, x + 28, ry + 5, AT_PHO_ALL, ink)
    else
      nn = vfs_name(dir, b)
      ns = slice b 0 nn
      fw = dtf(F_BODY, x + 28, ry + 5, ns, fit(136, ink))
    end
    hit(20 + i, x + 16, ry, 160, 32)
  end
  gx = x + 196
  gw = w - 196 - 16
  if as_get(win, PHO_ROOT) == 0
    dk(F_BODY, gx, top + 60, AT_PHO_NODIR, mut)
    ret
  end
  if as_get(win, PHO_MODE) == 1
    ; one picture
    btn(1, gx, top, 110, AT_PHO_BACK)
    btn(2, gx + 118, top, 96, AT_PHO_PREV)
    btn(3, gx + 222, top, 70, AT_PHO_NEXT)
    k = AT_PHO_PLAY
    if as_get(win, PHO_PLAYS) != 0
      k = AT_PHO_STOP
      hot_set(1)
    end
    btn(4, gx + 300, top, 104, k)
    btn(5, gx + 412, top, 120, AT_PHO_PAINT)
    k = AT_PHO_DEL
    if as_get(win, PHO_SURE) != 0
      k = AT_PHO_SURE
      hot_set(1)
    end
    btn(6, gx + 540, top, 140, k)
    ; this picture as the desktop's background, or the theme's own again
    k = AT_PHO_WALL
    if n > 0
      if ss_get(S_WALLPIC) == pho_file(as_get(win, PHO_SEL))
        k = AT_PHO_NOWALL
        hot_set(1)
      end
    end
    btn(15, gx + 688, top, 80, k)
    sy = top + 48
    sh = y + h - 52 - sy
    rrect(gx, sy, gw, sh, pk(8, th_deep(), 235))
    ino = pho_file(as_get(win, PHO_SEL))
    pho_show(win, ino)
    if as_get(win, PHO_ERR) != 0
      dkc(F_BODY, gx, gw, sy + sh / 2 - 12, AT_PHO_BAD, 0xff8a99)
    else
      iw = as_get(win, PHO_SW)
      ih = as_get(win, PHO_SH)
      z = imin((gw - 24) * 100 / iw, (sh - 24) * 100 / ih)
      z = clamp(z, 5, 400)
      dw = iw * z / 100
      dh = ih * z / 100
      pix_draw(as_get(win, PHO_SCR), gx + (gw - dw) / 2, sy + (sh - dh) / 2, (dw << 16) | dh, 0, z | 131072)
    end
    nn = vfs_name(ino, b)
    ns = slice b 0 nn
    cwid = dt(F_SMALL, gx + 4, y + h - 38, ns, mut)
    m = uw_utoa(b, 0, as_get(win, PHO_SEL) + 1)
    b[m] = 32
    b[m + 1] = 47
    b[m + 2] = 32
    m = uw_utoa(b, m + 3, n)
    ps = slice b 0 m
    dsr(F_SMALL, x + w - 20, y + h - 38, ps, mut)
    ret
  end
  ; the small pictures
  m = pho_count(imax(n, 0))
  cs = slice b 0 m
  cwid = dt(F_BODY, gx, top + 7, cs, ink)
  btn(4, x + w - 16 - 104, top, 104, AT_PHO_PLAY)
  gy = top + 48
  cols = clamp(gw / 176, 1, 6)
  rows = imax((y + h - 44 - gy) / 156, 1)
  per = imin(cols * rows, PHO_MAXP)
  if per != as_get(win, PHO_PER)
    as_set(win, PHO_PER, per)
    as_set(win, PHO_PAGE, as_get(win, PHO_SEL) / per)
    pho_drop()
  end
  as_set(win, PHO_COLS, cols)
  if n <= 0
    kn = atext(AT_PHO_NONE)
    a = static ATB
    ks = slice a 0 kn
    kw = dtf(F_BODY, gx, gy + 20, ks, fit(gw, mut))
    ret
  end
  page = as_get(win, PHO_PAGE)
  pages = (n + per - 1) / per
  if pages > 1
    bk = static PHO_B
    bk[0] = 60
    m1 = slice bk 0 1
    btns(7, x + w - 16 - 104 - 170, top, 40, m1)
    bk[0] = 62
    btns(8, x + w - 16 - 104 - 60, top, 40, m1)
    m = uw_utoa(b, 0, page + 1)
    b[m] = 32
    b[m + 1] = 47
    b[m + 2] = 32
    m = uw_utoa(b, m + 3, pages)
    ps = slice b 0 m
    dsc(F_SMALL, x + w - 16 - 104 - 126, top + 10, ps, fit(62, mut))
  end
  s = static PHO_S
  first = page * per
  for i 0 per
    if first + i < n
      f = pho_file(first + i)
      cx = gx + (i % cols) * 176
      cy = gy + (i / cols) * 156
      sel = 0
      if first + i == as_get(win, PHO_SEL)
        sel = 1
      end
      row_bg(cx, cy, 172, 152, sel)
      rrect(cx + 6, cy + 6, PHO_TW, PHO_TH, pk(6, th_deep(), 235))
      if s.u64[i * 2] == f
        sl = s.u64[i * 2 + 1]
        if sl > 0
          tw = pix_w(sl)
          th = pix_h(sl)
          pix_draw(sl, cx + 6 + (PHO_TW - tw) / 2, cy + 6 + (PHO_TH - th) / 2, (tw << 16) | th, 0, 100)
        end
      end
      nn = vfs_name(f, b)
      ns = slice b 0 nn
      dsc(F_SMALL, cx + 6, cy + 130, ns, fit(PHO_TW, ink))
      hit(100 + i, cx, cy, 172, 152)
      carry_area(100 + i, cx, cy, 172, 152, 1)
    end
  end
  if as_get(win, PHO_ERR) == 2
    dk(F_SMALL, gx, y + h - 38, AT_PHO_NOPIC, 0xff8a99)
  else
    dk(F_SMALL, gx, y + h - 38, AT_PHO_KEYS, mut)
  end
endfn

; what is there again when it is opened the next time (apps/keep.p): the album, and the picture chosen or shown large
fn pho_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  f = static PHO_F
  cur = kp_file(as_get(win, PHO_CUR))
  ino = 0
  if as_get(win, PHO_N) > 0
    ino = f.u64[as_get(win, PHO_SEL)]
  end
  ino = kp_file(ino)
  m = kp_in(as_get(win, PHO_MODE), 0, 1)
  if kp_back() == 0
    ret
  end
  if cur == 0
    ret
  end
  as_set(win, PHO_CUR, cur)
  r = pho_scan(win)
  n = as_get(win, PHO_N)
  for i 0 n
    if f.u64[i] == ino
      as_set(win, PHO_SEL, i)
      as_set(win, PHO_PAGE, i / imax(as_get(win, PHO_PER), 1))
      as_set(win, PHO_MODE, m)
    end
  end
endfn
