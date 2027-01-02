; shell/wallpic.p: a picture of the person's own as the desktop's background. Setting S_WALLPIC names the file; theme_wall
; (shell/theme.p) asks wall_pic first, on the desktop only: sign-in and the lock screen keep the theme's background.
; The picture fills the screen: the part of it with the screen's shape, from its middle, at the screen's size. It is worked out
; once, when the setting, the file or the screen's size changes, into the memory the theme paints its own background in (THW), so it
; costs no memory of its own and the graphics card shows it from the theme's texture. A picture larger than the decoder's room comes
; a lot of rows at a time (pic_window, apps/pic.p), one pass over the file in each round of the desktop: the desktop stays live and
; the picture arrives from the top. A picture smaller than the screen is enlarged smoothly.
; A file that is gone or does not decode leaves the theme's background.
; 0 what is shown or in work (file, its size, the screen's size), 1: 1 in work, 2 ready, 3 the file cannot be shown,
; 2 the first row of the next lot, 3 the next row of the screen to fill, 4 the file S_WALLPIC is known to mean since this start,
; 5 the tick its name was last looked at
static WPS 64
static WPN 1024

; a file's path as one number of 40 bits, never 0
fn wall_name ino:i64 -> i64
  b = static WPN
  n = vfs_path(ino, b)
  h = 0xcbf29ce484222325
  for i 0 n
    h = (h ^ b[i]) * 0x100000001b3
  end
  h = (h ^ (h >> 40)) & 0xffffffffff
  if h == 0
    ret 1
  end
  ret h
endfn

; the file the setting means, 0 when there is none. The first time after a start it is looked for by its name, since the numbers of
; files are new then. After that the number holds: a file that is renamed or moved stays the background, one that is deleted does not
fn wall_find -> i64
  ino = ss_get(S_WALLPIC)
  st = static WPS
  if ino == 0
    ret 0
  end
  now = gget(G_TICK)
  if ino == st.u64[4]
    if vget(ino, V_KIND) != VKIND_FILE
      ss_put(S_WALLPIC, 0)
      ret 0
    end
    if now - st.u64[5] >= 30
      st.u64[5] = now
      h = wall_name(ino)
      if h != ss_get(S_WALLNAME)
        ss_put(S_WALLNAME, h)
      end
    end
    ret ino
  end
  ; the files may still be on their way from the drive: asked again every second
  if st.u64[5] != 0
    if now - st.u64[5] < 30
      ret 0
    end
  end
  st.u64[5] = imax(now, 1)
  want = ss_get(S_WALLNAME)
  for i 1 VMAXINO
    if vget(i, V_KIND) == VKIND_FILE
      if wall_name(i) == want
        st.u64[4] = i
        ss_put(S_WALLPIC, i)
        ret i
      end
    end
  end
  ret 0
endfn

; pixel x of row r of the lot that was worked out, as a colour (the sums were made colours by wall_lot)
fn wall_px r:i64 x:i64 iw:i64 -> i64
  q = static PACC
  ret q.u64[(r * iw + x) * 2]
endfn

fn wall_mix a:i64 b:i64 f:i64 -> i64
  if f == 0
    ret a
  end
  g = 256 - f
  rb = (((a & 0xff00ff) * g + (b & 0xff00ff) * f) >> 8) & 0xff00ff
  gg = (((a & 0xff00) * g + (b & 0xff00) * f) >> 8) & 0xff00
  ret rb | gg
endfn

; one lot of rows of the picture into the screen's rows that need only them
fn wall_lot ino:i64 W:i64 H:i64
  st = static WPS
  pg = static PIXG
  pg.u64[1] = W
  pg.u64[2] = H
  pg.u64[3] = st.u64[2]
  rc = pic_open(ino)
  pg.u64[1] = 0
  if rc != 0
    st.u64[1] = 3
    ret
  end
  iw = pg.u64[4]
  ih = pg.u64[5]
  rows = pg.u64[6]
  a = st.u64[2]
  q = static PACC
  n = iw * rows
  for i 0 n
    s = q.u64[i * 2]
    b = q.u64[i * 2 + 1]
    k = b >> 32
    c = 0
    if k > 0
      hf = k >> 1
      c = (((s & 0xffffffff) + hf) / k) << 16
      c = c | ((((s >> 32) + hf) / k) << 8)
      c = c | (((b & 0xffffffff) + hf) / k)
    end
    q.u64[i * 2] = c
  end
  w = static THW
  ox = (1920 - W) / 2
  oy = (1080 - H) / 2
  y0 = st.u64[3]
  y = y0
  loop
    if y >= H
      break
    end
    fy = y * ih * 256 / H
    s0 = fy >> 8
    fr = fy & 255
    s1 = imin(s0 + 1, ih - 1)
    if s1 >= a + rows
      break
    end
    if s0 < a
      st.u64[1] = 3
      ret
    end
    d = (oy + y) * 1920 + ox
    if iw == W
      if fr == 0
        for x 0 W
          w.u32[d + x] = wall_px(s0 - a, x, iw)
        end
      else
        for x 0 W
          w.u32[d + x] = wall_mix(wall_px(s0 - a, x, iw), wall_px(s1 - a, x, iw), fr)
        end
      end
    else
      for x 0 W
        fx = x * iw * 256 / W
        x0 = fx >> 8
        xf = fx & 255
        x1 = imin(x0 + 1, iw - 1)
        t = wall_mix(wall_px(s0 - a, x0, iw), wall_px(s0 - a, x1, iw), xf)
        u = wall_mix(wall_px(s1 - a, x0, iw), wall_px(s1 - a, x1, iw), xf)
        w.u32[d + x] = wall_mix(t, u, fr)
      end
    end
    y += 1
  end
  st.u64[3] = y
  if y > y0
    rp_other()
    if gq_on() != 0
      gq_up(GT_PAINT, (oy + y0) * 7680, oy + y0, (1920 << 16) | (y - y0), 7680)
    end
  end
  if y >= H
    st.u64[1] = 2
    ret
  end
  ; the next lot begins with this one's last row: a row of the screen between two rows of the picture needs both
  if rows < 2
    st.u64[1] = 3
    ret
  end
  st.u64[2] = a + rows - 1
endfn

; the background from the person's picture: 1 when it was drawn, 0 when the theme is to draw its own
fn wall_pic fb:buf -> i64
  st = static WPS
  ino = wall_find()
  if ino == 0
    st.u64[0] = 0
    ret 0
  end
  W = gget(G_W)
  H = gget(G_H)
  if W > 1920
    ret 0
  end
  if H > 1080
    ret 0
  end
  ths = static THS
  key = (ino << 44) | ((vget(ino, V_SIZE) & 0xfffff) << 24) | (W << 12) | H
  again = 0
  if st.u64[0] != key
    again = 1
  else
    if st.u64[1] == 3
      ret 0
    end
  end
  ; the theme painted over the picture meanwhile (the lock screen, a sign-out)
  if ths.u64[0] != 0
    again = 1
  end
  if again != 0
    st.u64[0] = key
    st.u64[1] = 1
    st.u64[2] = 0
    st.u64[3] = 0
    ; the theme paints its own again when it is next asked
    ths.u64[0] = 0
    ths.u64[5] = 0
  end
  if st.u64[1] == 1
    wall_lot(ino, W, H)
  end
  if st.u64[1] == 3
    ret 0
  end
  lq_calm(1)
  if gq_on() != 0
    theme_gpu(0, 1080)
  else
    theme_rows(fb, 1080)
  end
  ret 1
endfn

; the file becomes the background: 1, or 0 when ino is not a file
fn wall_set ino:i64 -> i64
  if ino < 1
    ret 0
  end
  if ino >= VMAXINO
    ret 0
  end
  if vget(ino, V_KIND) != VKIND_FILE
    ret 0
  end
  st = static WPS
  st.u64[4] = ino
  st.u64[5] = gget(G_TICK)
  ss_put(S_WALLNAME, wall_name(ino))
  ss_put(S_WALLPIC, ino)
  ret 1
endfn

fn wall_off -> i64
  ss_put(S_WALLPIC, 0)
  ret 1
endfn
