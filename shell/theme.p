; theme.p: the desktop's materials, kept as data so they can be switched live (and later by agents).
; 0 Lava clean, 1 Lava plasma, 2 Liquid marble gold. A theme picks the wallpaper, the surface skin glass.p draws,
; light or dark ink and the accent. theme_set remembers what it replaced, so theme_undo puts it back.
; Compact P-Type (lowered by `p op`).
const TH_CLEAN 0
const TH_PLASMA 1
const TH_MARBLE 2
const TH_SODA 3
; 1 once the live soda (shell/soda.p, drawn by lv_draw as the lava is) is in the build: until then Soda Fluid shows its painted room
const SODA_LIVE 1
static THW 8294400
static THS 64
; THS cells: 0 which theme THW holds (+1), 1 undo ready, 2 previous theme, 3 previous dark, 4 previous accent,
; 5 rows of THW painted so far

; ---------------------------------------------------------------- noise for the stone and the lava
fn th_nz x:i64 y:i64 s:i64 -> i64
  x += 8192
  y += 8192
  ix = x / s
  iy = y / s
  fx = (x - ix * s) * 256 / s
  fy = (y - iy * s) * 256 / s
  fx = fx * fx * (768 - 2 * fx) >> 16
  fy = fy * fy * (768 - 2 * fy) >> 16
  a = hash(ix, iy) >> 8
  b = hash(ix + 1, iy) >> 8
  c = hash(ix, iy + 1) >> 8
  d = hash(ix + 1, iy + 1) >> 8
  t = a * 256 + (b - a) * fx
  u = c * 256 + (d - c) * fx
  ret (t * 256 + (u - t) * fy) >> 16
endfn
fn th_fbm x:i64 y:i64 s:i64 -> i64
  v = th_nz(x, y, s) * 4
  v += th_nz(x + 311, y + 97, s / 3) * 2
  v += th_nz(x + 57, y + 733, s / 9)
  ret v / 7
endfn
; distance between the nearest and second nearest cell centres: small on a crack
fn th_crack x:i64 y:i64 s:i64 -> i64
  x += 8192
  y += 8192
  ix = x / s
  iy = y / s
  b1 = 100000000
  b2 = 100000000
  for j 0 3
    for i 0 3
      cx = ix + i - 1
      cy = iy + j - 1
      h = hash(cx, cy)
      dx = cx * s + (h & 255) * s / 256 - x
      dy = cy * s + (h >> 8) * s / 256 - y
      d = dx * dx + dy * dy
      if d < b1
        b2 = b1
        b1 = d
      else
        if d < b2
          b2 = d
        end
      end
    end
  end
  ret isqrt(b2) - isqrt(b1)
endfn

fn th_gold x:i64 y:i64 -> i64
  g = th_nz(x, y, 4) * 2 + th_nz(x + 40, y + 9, 13) * 3 + th_nz(x, y + 77, 90) * 2
  g = g / 7
  l = th_nz(x - 2, y - 2, 9) - th_nz(x + 2, y + 2, 9)
  g = clamp((g - 128) * 3 / 2 + 140 + l, 0, 255)
  c = mix(0x8a6416, 0xbc8d28, clamp((g - 60) * 3, 0, 256))
  if g > 135
    c = mix(0xbc8d28, 0xe4bd58, clamp((g - 135) * 5, 0, 256))
  end
  if g > 178
    c = mix(0xe9c25a, 0xfff3c4, clamp((g - 178) * 8, 0, 256))
  end
  ret c
endfn

; on the GPU the top byte carries the grain theme_stone gives its gold edge
fn th_paint_marble y0:i64 y1:i64
  grain = gq_on()
  w = static THW
  for y y0 y1
    row = y * 1920
    for x 0 1920
      wx = x + th_nz(x, y, 90) / 3 + th_nz(x + 500, y, 23) / 14
      wy = y + th_nz(x, y + 500, 90) / 3 + th_nz(x, y + 900, 23) / 14
      m = th_fbm(wx, wy, 420)
      c = mix(0xf6f4f0, 0xc4c2c0, clamp((m - 112) * 4, 0, 256))
      g = th_nz(wx * 2 + wy, wy - wx / 2, 130)
      c = mix(c, 0xaeaaa6, clamp((g - 165) * 3, 0, 150))
      c = mix(c, 0xffffff, clamp((th_nz(x, y, 3) - 150), 0, 70))
      k = th_crack(wx, wy, 210)
      if k < 4
        c = mix(c, 0x8d8780, (4 - k) * 34 + 30)
      end
      k = th_crack(wx + 900, wy + 300, 74)
      if k < 2
        if m > 118
          c = mix(c, 0x9d978f, 80)
        end
      end
      ; two veins of gold, cut into the stone
      for v 0 2
        d = wy * 2 + wx - 1500 + fx_sin(wx / 2) / 40
        hw = th_nz(x, y, 160) / 3 - 26
        if v == 1
          d = wy * 2 + wx * 2 - 4500 + fx_sin(wx / 3 + 500) / 30
          hw = th_nz(x + 700, y, 200) / 2 - 36
        end
        d = d * 100 / 224
        if v == 1
          d = d * 79 / 100
        end
        d += th_nz(x, y, 37) / 6 - 21 + th_nz(x, y, 11) / 24 - 5
        ad = iabs(d)
        if ad < hw
          gc = th_gold(x, y)
          if d < 0 - hw + 9
            gc = mix(gc, 0x2a1a02, 130)
          end
          if d > hw - 4
            gc = mix(gc, 0xfff8dc, 140)
          end
          c = gc
        else
          if hw > 0
            if ad < hw + 14
              if d < 0
                c = mix(c, 0x6f675c, (hw + 14 - ad) * 9)
              else
                c = mix(c, 0xffffff, (hw + 14 - ad) * 14)
              end
            end
          end
        end
      end
      if grain != 0
        c = c | (th_nz(x + y, y, 90) << 24)
      end
      w.u32[row + x] = c
    end
  end
endfn

fn th_paint_clean y0:i64 y1:i64
  w = static THW
  for y y0 y1
    row = y * 1920
    for x 0 1920
      wx = x + fx_sin(y * 2 / 3 + x / 5) / 30 + th_nz(x, y, 240) / 2
      wy = y + fx_sin(x / 2) / 40 + th_nz(x + 900, y, 240) / 2
      c = mix(0x0e0a0d, 0x220c12, y * 256 / 1080)
      ; slow lava rising from the bottom: a few round bodies that melt into each other
      f = 0
      for i 0 5
        cx = 260
        cy = 1210
        r = 270
        if i == 1
          cx = 900
          cy = 1330
          r = 300
        end
        if i == 2
          cx = 1620
          cy = 1180
          r = 260
        end
        if i == 3
          cx = 1420
          cy = 860
          r = 80
        end
        if i == 4
          cx = 520
          cy = 720
          r = 44
        end
        dx = wx - cx
        dy = wy - cy
        f += r * r * 256 / (dx * dx + dy * dy + 1)
      end
      c = mix(c, 0x5c0f1c, clamp((f - 90) * 2, 0, 256))
      e = clamp((f - 232) * 14, 0, 256)
      body = mix(0x8a1420, 0xd23a1c, clamp((f - 260) * 2, 0, 256))
      body = mix(body, 0xf0621f, clamp((f - 460) / 1, 0, 256))
      q = clamp(f - 700, 0, 512)
      body = mix(body, 0xff8a34, q / 2)
      c = mix(c, body, e)
      if f > 225
        if f < 262
          c = mix(c, 0xff8a4a, (18 - iabs(f - 244)) * 9 * clamp(18 - iabs(f - 244), 0, 1))
        end
      end
      ; a whisper of grain so the dark never bands
      h = hash(x, y) & 3
      w.u32[row + x] = mix(c, 0x000000, h * 2)
    end
  end
endfn


; ---------------------------------------------------------------- the background of a grown look (apps/gene.p)
; Drawn from the look's own four colours and its seed. A few long waves cross at angles the seed chooses; where they add up the
; colour climbs from scene_a through scene_b to scene_c, mixed in OKLab, and fine lines in the glow colour follow levels of equal
; height, as on a map. Energy makes the waves shorter and folds them more. THG: 256 colours, then the waves (8 cells each)
; never stored as a theme: only theme_wall uses it, so the numbers after Marble gold stay free for new themes
const TH_GROWN 99
static THG 2560
; th_nz with 256 times finer steps: 0..65535
fn th_nzf x:i64 y:i64 s:i64 -> i64
  x += 8192
  y += 8192
  ix = x / s
  iy = y / s
  fx = (x - ix * s) * 4096 / s
  fy = (y - iy * s) * 4096 / s
  fx = fx * fx * (12288 - 2 * fx) >> 24
  fy = fy * fy * (12288 - 2 * fy) >> 24
  a = hash(ix, iy) >> 8
  b = hash(ix + 1, iy) >> 8
  c = hash(ix, iy + 1) >> 8
  d = hash(ix + 1, iy + 1) >> 8
  t = a * 4096 + (b - a) * fx
  u = c * 4096 + (d - c) * fx
  ret (t * 4096 + (u - t) * fy) >> 16
endfn
static THH 15360
fn th_grown_key -> i64
  ret 100 + (hash(lk_or(LK_SCENE_A, 0) + lk_or(LK_SCENE_C, 0) * 3, lk_or(LK_SCENE_B, 0) + lk_or(LK_GLOW, 0) * 5 + lk_or(LK_SEED, 1) * 7919 + lk_or(LK_ENERGY, 50)) & 0xffffff)
endfn
fn th_grown_setup
  g = static THG
  a = lk_or(LK_SCENE_A, 0x101018)
  b = lk_or(LK_SCENE_B, 0x303060)
  c = lk_or(LK_SCENE_C, 0x8060c0)
  for i 0 256
    v = 0
    if i < 150
      v = gn_mix(a, b, i * 256 / 150)
    else
      v = gn_mix(b, c, (i - 150) * 256 / 105)
    end
    g.u64[i] = v
  end
  seed = lk_or(LK_SEED, 1)
  e = lk_or(LK_ENERGY, 50)
  n = 3 + hash(seed, 3) % 3
  r0 = hash(seed, 1) % 1024
  lam = 900 - e * 5
  g.u64[256] = n
  for k 0 n
    at = 264 + k * 8
    ang = r0 + k * 512 / n + hash(seed, 10 + k) % 60
    g.u64[at] = fx_sin(ang + 256)
    g.u64[at + 1] = fx_sin(ang)
    g.u64[at + 2] = lam * (100 + k * 37) / 100
    g.u64[at + 3] = hash(seed, 20 + k) % 1024
    g.u64[at + 4] = 256 - k * 40
  end
endfn
fn th_paint_grown y0:i64 y1:i64
  w = static THW
  g = static THG
  if y0 == 0
    th_grown_setup()
  end
  n = g.u64[256]
  e = lk_or(LK_ENERGY, 50)
  fold = 40 + e * 3
  tot = 0
  for k 0 n
    tot += g.u64[264 + k * 8 + 4]
  end
  lines = 3 + e / 12
  glow = lk_or(LK_GLOW, 0xe0d0ff)
  hh = static THH
  for y y0 y1
    row = y * 1920
    left = 0
    for x 0 1920
      wx = x * 64 + (th_nzf(x, y, 420) - 32768) * fold / 64 + (th_nzf(x + 311, y + 97, 140) - 32768) * fold / 256
      wy = y * 64 + (th_nzf(x + 900, y + 500, 420) - 32768) * fold / 64
      v = 0
      for k 0 n
        at = 264 + k * 8
        p = (wx * g.u64[at] + wy * g.u64[at + 1]) / 4096 + 64000000
        ph = p * 1024 / g.u64[at + 2] + g.u64[at + 3] * 64
        f = ph & 63
        q = (ph >> 6) & 1023
        v += (fx_sin(q) * (64 - f) + fx_sin(q + 1) * f) * g.u64[at + 4]
      end
      ; -4096..4096 to 0..65535, lifted a little towards the bottom, where the light comes from
      h = v / tot * 16 / 5 / 64 + 27200 + (y - 540) * 8
      h = clamp(h, 0, 65535)
      i = h >> 8
      c = g.u64[i]
      if i < 255
        c = mix(c, g.u64[i + 1], h & 255)
      end
      ; lines of equal height, one pixel wide however steep the slope: the slope is read from the pixel to the left and the one above
      sl = iabs(h - left) + iabs(h - hh.u64[x])
      left = h
      hh.u64[x] = h
      t = iabs(((h * lines) & 65535) - 32768)
      sl = sl * lines
      if sl > 24
        a = clamp(256 - (32768 - t) * 200 / sl, 0, 256)
        if a > 0
          c = mix(c, glow, a * imin(sl - 24, 64) / 160)
        end
      end
      w.u32[row + x] = mix(c, 0x000000, (hash(x, y) & 3) * 2)
    end
  end
endfn

; the pale room of Soda Fluid: a wall and a floor that meet in a soft curve, lit from the upper left. The glass and the soda are
; drawn over it (shell/scene.p); without them it is a calm picture of its own
fn th_paint_soda y0:i64 y1:i64
  w = static THW
  for y y0 y1
    row = y * 1920
    wall = mix(0xf7e2e0, 0xf2d1cf, clamp(y * 256 / 640, 0, 256))
    flr = mix(0xecc9ca, 0xdeb0b2, clamp((y - 640) * 256 / 440, 0, 256))
    base = mix(wall, flr, clamp((y - 590) * 256 / 110, 0, 256))
    for x 0 1920
      c = base
      ; the light: wide and soft, brightest up and to the left
      dx = x - 520
      dy = y - 250
      d = isqrt(dx * dx + dy * dy * 2)
      c = mix(c, 0xfcf2f0, clamp((900 - d) * 200 / 900, 0, 200))
      ; the far right falls a little into shade
      c = mix(c, 0xd9a4a8, clamp((x - 1300) * 34 / 620, 0, 34))
      ; a whisper of grain so the pale never bands
      h = hash(x, y) & 3
      w.u32[row + x] = mix(c, 0xffffff, h * 2)
    end
  end
endfn

; ---------------------------------------------------------------- what a theme is
; 0 dark ink setting, 1 accent index (th_acc), 2 least alpha of glass, 3 text colour, 4 surface colour behind text
fn th_data t:i64 k:i64 -> i64
  if t == TH_CLEAN
    if k == 0
      ret 1
    end
    if k == 1
      ret 7
    end
    if k == 2
      ret 226
    end
    if k == 3
      ret 0xf6eeea
    end
    ret 0x151013
  end
  if t == TH_SODA
    if k == 0
      ret 0
    end
    if k == 1
      ret 9
    end
    if k == 2
      ret 200
    end
    if k == 3
      ret 0x300f12
    end
    ret 0xfff7f6
  end
  if t == TH_MARBLE
    if k == 0
      ret 0
    end
    if k == 1
      ret 6
    end
    if k == 2
      ret 256
    end
    if k == 3
      ret 0x241418
    end
    ret 0xf4f1ec
  end
  if k == 0
    ret 1
  end
  if k == 1
    ret 8
  end
  if k == 2
    ret 0
  end
  if k == 3
    ret 0xf6eeea
  end
  ret 0x1d0c15
endfn

; rough luminance, 0..255
fn th_lum c:i64 -> i64
  r = (c >> 16) & 255
  g = (c >> 8) & 255
  b = c & 255
  ret (r * r * 54 + g * g * 183 + b * b * 19) / 65280
endfn
; a theme is only accepted when its text reads on its surface: contrast of at least 4.5 to 1
fn theme_ok t:i64 -> i64
  if t < 0
    ret 0
  end
  if t > 3
    ret 0
  end
  a = th_lum(th_data(t, 3)) + 13
  b = th_lum(th_data(t, 4)) + 13
  hi = imax(a, b)
  lo = imin(a, b)
  if hi * 10 >= lo * 45
    ret 1
  end
  ret 0
endfn

fn theme_set t:i64 -> i64
  if theme_ok(t) == 0
    ret 0
  end
  if ss_get(S_THEME) == t
    ret 1
  end
  s = static THS
  s.u64[1] = 1
  s.u64[2] = ss_get(S_THEME)
  s.u64[3] = ss_get(S_DARK)
  s.u64[4] = ss_get(S_ACC)
  ss_put(S_THEME, t)
  ss_put(S_DARK, th_data(t, 0))
  ss_put(S_ACC, th_data(t, 1))
  ret 1
endfn
fn theme_can_undo -> i64
  s = static THS
  ret s.u64[1]
endfn
fn theme_undo
  s = static THS
  if s.u64[1] == 0
    ret
  end
  s.u64[1] = 0
  ss_put(S_THEME, s.u64[2])
  ss_put(S_DARK, s.u64[3])
  ss_put(S_ACC, s.u64[4])
endfn

; ---------------------------------------------------------------- wallpaper
; painted rows 0..done as they are. Wallpapers are painted at 1920 x 1080: a smaller screen shows the middle of the painting.
; The lava draws at the screen's own size, so its rows stay as they are
fn theme_rows fb:buf done:i64
  w = static THW
  W = gget(G_W)
  H = gget(G_H)
  oy = (1080 - H) / 2
  ox = (1920 - W) / 2
  y1 = cly(done - oy)
  if rp_on() != 0
    ; into the kept wallpaper, when that holds something else. While it arrives there is lava under the rest: taken anew each time
    c = (rps(9) << 2) + 2
    if done < 1080
      c = 0
      rps_set(8, 1)
    end
    if rp_from(c) != 0
      rp_take(w, 1920, oy * 1920 + ox, 0, y1)
    end
    ret
  end
  n = W / 2
  for r 0 y1
    s = ((r + oy) * 1920 + ox) / 2
    d = r * W / 2
    for i 0 n
      fb.u64[d + i] = w.u64[s + i]
    end
  end
endfn
; a whole 1920 x 1080 picture in the frame, cut down to its middle on a smaller screen
fn theme_crop fb:buf
  W = gget(G_W)
  H = gget(G_H)
  if W == 1920
    ret
  end
  at = (1080 - H) / 2 * 1920 + (1920 - W) / 2
  for r 0 H
    s = at + r * 1920
    d = r * W
    for i 0 W
      fb.u32[d + i] = fb.u32[s + i]
    end
  end
endfn

; the painted rows for the GPU: a smaller screen shows the middle of the painting
fn theme_gpu ms:i64 done:i64
  oy = (1080 - gget(G_H)) / 2
  ox = (1920 - gget(G_W)) / 2
  live = 0
  if ms != 0
    if done >= 1080
      lq_run(ms)
      live = 1
    end
  end
  y1 = clamp(done - oy, 0, gget(G_H))
  if y1 > 0
    gq_paint(live, y1, ox, oy)
  end
endfn

; the wallpaper in the frame, in the accent's colour, in the light of the mode, and fuller while NeOS sounds (apps/alive.p).
; With a card the strip is graded on its way there (shell/lava.p, lv_draw_gpu); a painted background stays as it is
fn theme_wall fb:buf ms:i64
  lc_tick()
  ; a picture of the person's own instead, on the desktop (shell/wallpic.p)
  if gget(G_STAGE) == ST_DESK
    if wall_pic(fb) != 0
      rp_wall()
      ret
    end
  end
  theme_wall0(fb, ms)
  rp_wall()
  if gq_on() == 0
    lc_grade(fb, gget(G_W) * gget(G_H))
  end
endfn
fn wall_still fb:buf
  wall_still0(fb)
  if gq_on() == 0
    lc_grade(fb, gget(G_W) * gget(G_H))
  end
endfn

fn theme_wall0 fb:buf ms:i64
  calm = 1
  t = ss_get(S_THEME)
  ; setup and sign-in stand in the soda room with dark writing, so every other background waits for the desktop
  if gget(G_STAGE) != ST_DESK
    t = TH_SODA
  end
  if t == TH_PLASMA
    t = TH_SODA
  end
  if t == TH_SODA
    calm = 0
  end
  lq_calm(calm)
  ; a grown look brings its own background, on the desktop
  key = t + 1
  if lk_or(LK_SCENE, 0) == 1
    if gget(G_STAGE) == ST_DESK
      t = TH_GROWN
    end
    if t == TH_GROWN
      key = th_grown_key()
      calm = 1
      lq_calm(calm)
    end
  end
  ; the ripple under the pointer is made for dark lava: on the pale room it would be a smudge. The soda brings its own motion
  if t == TH_SODA
    if SODA_LIVE != 0
      t = TH_PLASMA
    else
      ms = 0
    end
  end
  gpu = gq_on()
  night = 0
  if key == TH_SODA + 1
    night = imin(ss_get(S_DARK), 1)
  end
  lv_night(night)
  if t == TH_PLASMA
    if gpu != 0
      lv_draw_gpu(ms, 0)
    else
      lv_draw(fb, ms)
    end
    ret
  end
  s = static THS
  if s.u64[0] != key
    s.u64[0] = key
    s.u64[5] = 0
  end
  ; painting the stone takes a while, so it arrives a band at a time and the desktop stays live meanwhile
  H = 1080
  done = s.u64[5]
  if done < H
    next = imin(done + 108, H)
    if t == TH_SODA
      ; the room is quick to paint, so it comes whole: no lava shows through while it arrives
      next = H
      th_paint_soda(done, next)
    else
      if t == TH_CLEAN
        th_paint_clean(done, next)
      else
        if t == TH_GROWN
          th_paint_grown(done, next)
        else
          th_paint_marble(done, next)
        end
      end
    end
    s.u64[5] = next
    rp_other()
    if gpu != 0
      gq_up(GT_PAINT, done * 7680, done, (1920 << 16) | (next - done), 7680)
    end
    done = next
    if done < H
      if gpu != 0
        lv_draw_gpu(ms, done)
      else
        lv_draw(fb, ms)
      end
    end
  end
  if gpu != 0
    theme_gpu(ms, done)
    ret
  end
  if ms != 0
    if done >= H
      lq_run(ms)
      if rp_on() != 0
        g = static GLS
        lq_ripple(g, 1920 * done)
        rps_set(8, 0)
        rp_take(g, 1920, (1080 - gget(G_H)) / 2 * 1920 + (1920 - gget(G_W)) / 2, 0, gget(G_H))
        ret
      end
      lq_ripple(fb, 1920 * done)
      theme_crop(fb)
      ret
    end
  end
  theme_rows(fb, done)
endfn

; the wallpaper standing still, whole, for the screens that draw it once: start-up, the installer, the boot menu
fn wall_still0 fb:buf
  if th_soda() * (1 - SODA_LIVE) == 0
    lv_draw(fb, 0)
    ret
  end
  s = static THS
  if s.u64[0] != TH_SODA + 1
    s.u64[0] = TH_SODA + 1
    s.u64[5] = 0
  end
  if s.u64[5] < 1080
    th_paint_soda(0, 1080)
    s.u64[5] = 1080
  end
  theme_rows(fb, 1080)
endfn

; ---------------------------------------------------------------- the stone skin
; polished marble with a gold edge, drawn in the current fx_rect where the lava themes draw glass
fn theme_stone fb:buf x:i64 y:i64 w:i64 h:i64
  W = gget(G_W)
  H = gget(G_H)
  r = fxget(FX_RR)
  tx = static THW
  y0 = cly(y)
  y1 = cly(y + h)
  x0 = clx(x)
  x1 = clx(x + w)
  for py y0 y1
    row = py * W
    ey = 0
    if py < y + r
      ey = 1
    end
    if py >= y + h - r
      ey = 1
    end
    if py < y + 3
      ey = 1
    end
    for px x0 x1
      s = tx.u32[((py + 517) % 1080) * 1920 + ((px + 733) & 1023) + 300]
      ; the veins stay on the wallpaper: under text only the pale stone shows
      rb = ((s >> 16) & 255) - (s & 255)
      if rb > 40
        s = 0xf1ede6
      end
      c = mix(s, 0xfbf9f5, 196)
      edge = ey
      if px < x + r
        edge = 1
      end
      if px >= x + w - r
        edge = 1
      end
      if px < x + 3
        edge = 1
      end
      if px >= x + w - 3
        edge = 1
      end
      if edge == 0
        fb.u32[row + px] = c
      else
        d = sdf(px, py)
        cv = cover(d)
        if cv > 0
          if d > 0 - 40
            gg = th_nz(px + py, py, 90)
            c = mix(0x9a6f17, 0xf6dc8a, clamp((gg - 70) * 2, 0, 256))
          else
            if d > 0 - 64
              c = mix(c, 0xffffff, 190)
            end
          end
          fb.u32[row + px] = mix(fb.u32[row + px], c, cv)
        end
      end
    end
  end
endfn
