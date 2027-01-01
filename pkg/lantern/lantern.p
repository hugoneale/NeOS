; pkg/lantern: Lantern. A light floats in a cave. Gold sparks sink past it, and it gathers them; stones fall too, and three of them put
; it out. The longer it lasts, the faster everything falls. The picture is 640 x 360, three times that is a screen of 1920 x 1080.
; Time runs in steps of a hundredth of a second, however fast pictures are made. Places are in 1/256 pixel.
const LAN_W 640
const LAN_H 360
const LAN_N 40        ; things that fall at once, at most
; LAN_S:
const LAN_SLOT 0
const LAN_ST 1        ; 0 the title, 1 playing, 2 paused, 3 out
const LAN_X 2
const LAN_Y 3
const LAN_VX 4
const LAN_VY 5
const LAN_SCORE 6
const LAN_BEST 7
const LAN_LIVES 8
const LAN_T 9         ; steps played
const LAN_LAST 10     ; the clock at the last step
const LAN_RND 11
const LAN_NEXT 12     ; steps until the next thing falls
const LAN_PREV 13     ; the buttons as they were
const LAN_DASH 14     ; steps until it may dart again
const LAN_HURT 15     ; steps for which nothing can hurt it, after a stone
const LAN_FRAMES 16   ; pictures made
const LAN_DIRX 17     ; where it is pushed, -127 to 127
const LAN_DIRY 18
const LAN_KEYX 19     ; pushed by a key event, for this many steps more
const LAN_KEYY 20
const LAN_KEYT 21
const LAN_FRONT 22    ; what game_in said last
const LAN_PADS 23     ; controllers it sees
const LAN_FULLN 24    ; how often it was given the screen
const LAN_SENT 25     ; sound: 0 not tried, 1 open, 2 there is none
const LAN_SIN 26      ; frames of sound made
const LAN_STEPS 27    ; steps since it opened
static LAN_S 512
; each thing: 0 what (0 none, 1 spark, 2 stone, 3 a ring that widens and fades), x, y, speed x, speed y, size or age
static LAN_E 2048
static LAN_G 512
static LAN_IN 160
; voices of the sound: pitch (steps of a 65536 circle for each frame), where it is, how loud (0 to 8191 << 8), how fast it fades
static LAN_V 128
static LAN_B 512

fn lan_s k:i64 -> i64
  s = static LAN_S
  ret s.u64[k]
endfn
fn lan_set k:i64 v:i64
  s = static LAN_S
  s.u64[k] = v
endfn

fn lan_rnd n:i64 -> i64
  r = lan_s(LAN_RND)
  r = r ^ (r << 13)
  r = r ^ ((r >> 7) & 0x1ffffffffffffff)
  r = r ^ (r << 17)
  lan_set(LAN_RND, r)
  ret ((r >> 20) & 0xffffff) % n
endfn

; letters and figures, five by five: bit row * 5 + column
fn lan_glyphs
  g = static LAN_G
  g.u64[0] = 15324974
  g.u64[1] = 14815428
  g.u64[2] = 32553487
  g.u64[3] = 16267791
  g.u64[4] = 8682793
  g.u64[5] = 16268351
  g.u64[6] = 15252526
  g.u64[7] = 4334111
  g.u64[8] = 15252014
  g.u64[9] = 15235630
  g.u64[17] = 18415150
  g.u64[18] = 16301615
  g.u64[19] = 31491134
  g.u64[20] = 16303663
  g.u64[21] = 32554047
  g.u64[22] = 1096767
  g.u64[23] = 32039998
  g.u64[24] = 18415153
  g.u64[25] = 14815374
  g.u64[26] = 6594844
  g.u64[27] = 9604265
  g.u64[28] = 32539681
  g.u64[29] = 18405233
  g.u64[30] = 18667121
  g.u64[31] = 15255086
  g.u64[32] = 1097263
  g.u64[33] = 23385646
  g.u64[34] = 18136623
  g.u64[35] = 16267326
  g.u64[36] = 4329631
  g.u64[37] = 15255089
  g.u64[38] = 4539953
  g.u64[39] = 18732593
  g.u64[40] = 18157905
  g.u64[41] = 4329809
  g.u64[42] = 32575775
endfn

; ---------------------------------------------------------------- sound
; voice i: hz, how loud (0 to 8191), and in how many hundredths of a second it has faded
fn lan_tone i:i64 hz:i64 loud:i64 len:i64
  v = static LAN_V
  v.u64[i * 4] = hz * 65536 / 22050
  v.u64[i * 4 + 1] = 0
  v.u64[i * 4 + 2] = loud << 8
  v.u64[i * 4 + 3] = (loud << 8) / (len * 220) + 1
endfn

; as many frames as have become due: soft waves, one parabola up and one down
fn lan_sound
  if lan_s(LAN_SENT) == 0
    lan_set(LAN_SENT, 2 - gsnd_open(22050))
  end
  if lan_s(LAN_SENT) != 1
    ret
  end
  n = gsnd_due()
  b = static LAN_B
  v = static LAN_V
  while n > 0
    m = imin(n, 124)
    for i 0 m
      a = 0
      for k 0 4
        l = v.u64[k * 4 + 2]
        if l > 0
          p = (v.u64[k * 4 + 1] + v.u64[k * 4]) & 65535
          v.u64[k * 4 + 1] = p
          v.u64[k * 4 + 2] = imax(l - v.u64[k * 4 + 3], 0)
          h = p & 32767
          w = (h * (32768 - h)) >> 13
          if p > 32767
            w = 0 - w
          end
          a += (w * (l >> 8)) >> 15
        end
      end
      b.u16[4 + i] = a & 65535
    end
    gsnd_put(b, m)
    lan_set(LAN_SIN, lan_s(LAN_SIN) + m)
    n -= m
  end
endfn

; ---------------------------------------------------------------- playing
fn lan_start
  e = static LAN_E
  for i 0 LAN_N
    e.u64[i * 6] = 0
  end
  lan_set(LAN_ST, 1)
  lan_set(LAN_X, LAN_W * 128)
  lan_set(LAN_Y, LAN_H * 180)
  lan_set(LAN_VX, 0)
  lan_set(LAN_VY, 0)
  lan_set(LAN_SCORE, 0)
  lan_set(LAN_LIVES, 3)
  lan_set(LAN_T, 0)
  lan_set(LAN_NEXT, 20)
  lan_set(LAN_DASH, 0)
  lan_set(LAN_HURT, 100)
  lan_tone(0, 392, 5000, 30)
  lan_tone(1, 587, 4000, 60)
endfn

fn lan_add what:i64 x:i64 y:i64 vx:i64 vy:i64 r:i64
  e = static LAN_E
  for i 0 LAN_N
    if e.u64[i * 6] == 0
      e.u64[i * 6] = what
      e.u64[i * 6 + 1] = x
      e.u64[i * 6 + 2] = y
      e.u64[i * 6 + 3] = vx
      e.u64[i * 6 + 4] = vy
      e.u64[i * 6 + 5] = r
      ret
    end
  end
endfn

; a twentieth slower, and at rest once it hardly moves
fn lan_slow v:i64 -> i64
  if v > 0 - 20
    if v < 20
      ret 0
    end
  end
  ret v - v / 20
endfn

; a hundredth of a second passes in the cave
fn lan_step
  e = static LAN_E
  t = lan_s(LAN_T) + 1
  lan_set(LAN_T, t)
  dx = lan_s(LAN_DIRX)
  dy = lan_s(LAN_DIRY)
  ; pushed on, and slowed by the air
  vx = lan_slow(lan_s(LAN_VX)) + dx / 4
  vy = lan_slow(lan_s(LAN_VY)) + dy / 4
  lan_set(LAN_VX, vx)
  lan_set(LAN_VY, vy)
  x = clamp(lan_s(LAN_X) + vx, 12 * 256, (LAN_W - 12) * 256)
  y = clamp(lan_s(LAN_Y) + vy, 12 * 256, (LAN_H - 12) * 256)
  lan_set(LAN_X, x)
  lan_set(LAN_Y, y)
  lan_set(LAN_DASH, imax(lan_s(LAN_DASH) - 1, 0))
  lan_set(LAN_HURT, imax(lan_s(LAN_HURT) - 1, 0))
  ; something new begins to fall: two stones to three sparks, sooner and faster as time goes on
  nx = lan_s(LAN_NEXT) - 1
  if nx <= 0
    sp = 200 + imin(t / 16, 420) + lan_rnd(120)
    px = (20 + lan_rnd(LAN_W - 40)) * 256
    if lan_rnd(5) < 2
      lan_add(2, px, 0 - 5120, lan_rnd(121) - 60, sp + 60, 9 + lan_rnd(9))
    else
      lan_add(1, px, 0 - 2560, lan_rnd(81) - 40, sp, 4)
    end
    nx = imax(42 - t / 200, 14)
  end
  lan_set(LAN_NEXT, nx)
  for i 0 LAN_N
    k = e.u64[i * 6]
    if k == 3
      e.u64[i * 6 + 5] = e.u64[i * 6 + 5] + 1
      if e.u64[i * 6 + 5] > 40
        e.u64[i * 6] = 0
      end
    end
    if k == 1
      lan_fall(i)
    end
    if k == 2
      lan_fall(i)
    end
  end
endfn

fn lan_fall i:i64
  e = static LAN_E
  o = i * 6
  px = e.u64[o + 1] + e.u64[o + 3]
  py = e.u64[o + 2] + e.u64[o + 4]
  e.u64[o + 1] = px
  e.u64[o + 2] = py
  if py > (LAN_H + 24) * 256
    e.u64[o] = 0
    ret
  end
  dx = (px - lan_s(LAN_X)) / 256
  dy = (py - lan_s(LAN_Y)) / 256
  r = e.u64[o + 5] + 9
  if e.u64[o] == 1
    ; sparks are caught from a little further off
    r += 6
  end
  if dx * dx + dy * dy > r * r
    ret
  end
  if e.u64[o] == 1
    n = lan_s(LAN_SCORE) + 1
    lan_set(LAN_SCORE, n)
    e.u64[o] = 3
    e.u64[o + 5] = 0
    lan_tone(n % 3, 660 + (n % 5) * 110, 4500, 22)
    ret
  end
  if lan_s(LAN_HURT) > 0
    ret
  end
  e.u64[o] = 0
  lan_tone(3, 110, 8000, 45)
  lan_set(LAN_HURT, 150)
  l = lan_s(LAN_LIVES) - 1
  lan_set(LAN_LIVES, l)
  if l <= 0
    lan_set(LAN_ST, 3)
    lan_set(LAN_BEST, imax(lan_s(LAN_BEST), lan_s(LAN_SCORE)))
  end
endfn

; what is pushed: a controller, held keys, or the key events a slow machine sends
fn lan_input
  b = static LAN_IN
  how = game_in(b)
  lan_set(LAN_FRONT, how)
  dx = 0
  dy = 0
  bt = 0
  np = 0
  for i 0 4
    if b.u64[i * 3] != 0
      np += 1
      w = b.u64[i * 3 + 1]
      bt = bt | (w & 0xffff)
      ax = (w >> 32) & 255
      ay = (w >> 40) & 255
      ax = (ax ^ 128) - 128
      ay = (ay ^ 128) - 128
      ; a stick at rest is never quite in the middle
      if ax * ax + ay * ay > 600
        dx += ax
        dy += ay
      end
    end
  end
  lan_set(LAN_PADS, np)
  hi = b.u64[15]
  lo = b.u64[12]
  if (hi >> 8) & 1 != 0
    bt = bt | 0x400
  end
  if (hi >> 16) & 1 != 0
    bt = bt | 0x800
  end
  if (hi >> 11) & 1 != 0
    bt = bt | 0x1000
  end
  if (hi >> 13) & 1 != 0
    bt = bt | 0x2000
  end
  held = (lo >> 57) & 1
  if bt & 0x400 != 0
    dy = 0 - 127
  end
  if bt & 0x800 != 0
    dy = 127
  end
  if bt & 0x1000 != 0
    dx = 0 - 127
  end
  if bt & 0x2000 != 0
    dx = 127
  end
  kt = lan_s(LAN_KEYT)
  if kt > 0
    lan_set(LAN_KEYT, kt - 1)
    dx += lan_s(LAN_KEYX)
    dy += lan_s(LAN_KEYY)
  end
  lan_set(LAN_DIRX, clamp(dx, 0 - 127, 127))
  lan_set(LAN_DIRY, clamp(dy, 0 - 127, 127))
  ; what has just been pressed. Space starts a game as a key event, so here it only darts
  now = bt | (held << 16)
  new = now & (now ^ lan_s(LAN_PREV))
  lan_set(LAN_PREV, now)
  if new & 0x10001 != 0
    if lan_s(LAN_ST) == 1
      lan_dart()
    end
  end
  if new & 1 != 0
    if lan_s(LAN_ST) != 1
      lan_go()
    end
  end
  if new & 0x80 != 0
    lan_pause()
  end
  if new & 8 != 0
    lan_screen(1 - (how >> 1))
  end
endfn

fn lan_dart
  if lan_s(LAN_DASH) > 0
    ret
  end
  lan_set(LAN_DASH, 60)
  lan_set(LAN_VX, lan_s(LAN_VX) + lan_s(LAN_DIRX) * 10)
  lan_set(LAN_VY, lan_s(LAN_VY) + lan_s(LAN_DIRY) * 10)
  lan_tone(2, 220, 3000, 12)
endfn

fn lan_go
  if lan_s(LAN_ST) == 2
    lan_set(LAN_ST, 1)
    ret
  end
  lan_start()
endfn

fn lan_pause
  if lan_s(LAN_ST) == 1
    lan_set(LAN_ST, 2)
    ret
  end
  if lan_s(LAN_ST) == 2
    lan_set(LAN_ST, 1)
  end
endfn

fn lan_screen on:i64
  if scr_full(on) != 0
    lan_set(LAN_FULLN, lan_s(LAN_FULLN) + 1)
  end
endfn

; ---------------------------------------------------------------- the picture
fn lan_at -> i64
  ret pix_at(lan_s(LAN_SLOT))
endfn

; a disc with a soft edge, or with glow a light that fades towards its rim and adds to what is there. al 0 to 256
fn lan_disc cx:i64 cy:i64 r:i64 col:i64 al:i64 glow:i64
  im = static VIMG
  base = lan_at()
  y0 = imax(cy - r, 0)
  y1 = imin(cy + r + 1, LAN_H)
  x0 = imax(cx - r, 0)
  x1 = imin(cx + r + 1, LAN_W)
  if y1 <= y0
    ret
  end
  if x1 <= x0
    ret
  end
  rr = imax(r * r, 1)
  rb = col & 0xff00ff
  gc = col & 0x00ff00
  for y y0 y1
    row = base + y * PIX_W
    dy = y - cy
    for x x0 x1
      dx = x - cx
      d = rr - dx * dx - dy * dy
      if d > 0
        a = d * 256 / rr
        if glow != 0
          a = (a * a) >> 8
        else
          a = imin(a * (r + 1) / 2, 256)
        end
        a = (a * al) >> 8
        c = im.u32[row + x]
        ia = 256 - a
        q = ((((c & 0xff00ff) * ia + rb * a) >> 8) & 0xff00ff) | ((((c & 0xff00) * ia + gc * a) >> 8) & 0xff00)
        im.u32[row + x] = q
      end
    end
  end
endfn

; a word, each dot z x z. x below 0: in the middle
fn lan_word k:i64 x:i64 y:i64 z:i64 col:i64
  t = static ATB
  n = atext(k)
  if x < 0
    x = (LAN_W - n * 6 * z + z) / 2
  end
  for i 0 n
    c = t[i]
    lan_letter(c, x + i * 6 * z, y, z, col)
  end
endfn

fn lan_letter c:i64 x:i64 y:i64 z:i64 col:i64
  if c < 48
    ret
  end
  if c > 90
    ret
  end
  g = static LAN_G
  im = static VIMG
  base = lan_at()
  v = g.u64[c - 48]
  sz = 5 * z
  for py 0 sz
    row = base + (y + py) * PIX_W + x
    for px 0 sz
      if (v >> (py / z * 5 + px / z)) & 1 != 0
        im.u32[row + px] = col
      end
    end
  end
endfn

; returns where the number ends
fn lan_num v:i64 x:i64 y:i64 z:i64 col:i64
  p = 1
  while v / p >= 10
    p = p * 10
  end
  while p > 0
    lan_letter(48 + v / p % 10, x, y, z, col)
    x += 6 * z
    p = p / 10
  end
endfn

; the cave: darker below, with walls that breathe a little, and dust that sinks slowly
fn lan_cave
  im = static VIMG
  base = lan_at()
  t = lan_s(LAN_STEPS)
  for y 0 LAN_H
    k = y * 256 / LAN_H
    c = ((34 - (k * 20 >> 8)) << 16) | ((22 - (k * 12 >> 8)) << 8) | (58 - (k * 30 >> 8))
    o = (base + y * PIX_W) * 4
    s = slice im o 2560
    c2 = c | (c << 32)
    for x 0 320
      s.u64[x] = c2
    end
    ; the rock on both sides
    a = (y * 3 + t / 6) % 256 - 128
    b = (y * 7 + 90) % 256 - 128
    a = 8 + imax(a, 0 - a) / 12 + imax(b, 0 - b) / 20
    for x 0 a
      s.u32[x] = 0x150d20
      s.u32[639 - x] = 0x150d20
    end
  end
  for i 0 60
    x = (i * 7919 + 131) % 600 + 20
    y = (i * 4513 + t * (1 + (i & 3)) / 12) % LAN_H
    im.u32[base + y * PIX_W + x] = 0x6b5a80
  end
endfn

fn lan_paint
  if lan_s(LAN_SLOT) == 0
    ret
  end
  e = static LAN_E
  st = lan_s(LAN_ST)
  lan_cave()
  if st != 0
    lx = lan_s(LAN_X) / 256
    ly = lan_s(LAN_Y) / 256
    if st != 3
      lan_disc(lx, ly, 74, 0xffb45a, 120, 1)
    end
    for i 0 LAN_N
      k = e.u64[i * 6]
      x = e.u64[i * 6 + 1] / 256
      y = e.u64[i * 6 + 2] / 256
      r = e.u64[i * 6 + 5]
      if k == 1
        lan_disc(x, y, 13, 0xffd070, 150, 1)
        lan_disc(x, y, 4, 0xfff2c0, 256, 0)
      end
      if k == 2
        lan_disc(x, y, r, 0x544a66, 256, 0)
        lan_disc(x - r / 3, y - r / 3, r / 2, 0x7f7396, 170, 1)
      end
      if k == 3
        lan_disc(x, y, 6 + r, 0xffe6a0, 200 - r * 5, 1)
      end
    end
    ; it flickers while it cannot be hurt
    see = 1
    if lan_s(LAN_HURT) > 0
      see = (lan_s(LAN_T) / 8) & 1
    end
    if st == 3
      see = 0
    end
    if see != 0
      lan_disc(lx, ly, 18, 0xffcf80, 230, 1)
      lan_disc(lx, ly, 9, 0xfff6dc, 256, 0)
    end
    lan_word(AT_LAN_T_SCORE, 34, 12, 2, 0xc9b8d8)
    lan_num(lan_s(LAN_SCORE), 114, 12, 2, 0xffe6a0)
    n = lan_s(LAN_LIVES)
    for i 0 n
      lan_disc(LAN_W - 44 - i * 20, 17, 7, 0xffcf80, 256, 0)
    end
  else
    lan_disc(LAN_W / 2, 120, 110, 0xffb45a, 150, 1)
    lan_word(AT_LAN_T_NAME, 0 - 1, 96, 9, 0xfff2d8)
    lan_word(AT_LAN_T_START, 0 - 1, 220, 3, 0xffd070)
  end
  if st == 2
    lan_word(AT_LAN_T_PAUSE, 0 - 1, 150, 6, 0xfff2d8)
  end
  if st == 3
    lan_word(AT_LAN_T_OVER, 0 - 1, 130, 5, 0xfff2d8)
    lan_word(AT_LAN_T_BEST, 250, 184, 3, 0xc9b8d8)
    lan_num(lan_s(LAN_BEST), 340, 184, 3, 0xffe6a0)
    lan_word(AT_LAN_T_START, 0 - 1, 230, 3, 0xffd070)
  end
  lan_set(LAN_FRAMES, lan_s(LAN_FRAMES) + 1)
  pix_touch(lan_s(LAN_SLOT), 0, LAN_H)
endfn

; ---------------------------------------------------------------- what the desktop calls
fn lan_init win:i64
  s = static LAN_S
  best = s.u64[LAN_BEST]
  for i 0 64
    s.u64[i] = 0
  end
  s.u64[LAN_BEST] = best
  lan_glyphs()
  t = game_ticks()
  lan_set(LAN_LAST, t)
  lan_set(LAN_RND, t * 2654435761 + 88172645463325252)
  sl = pix_new(win, LAN_W, LAN_H)
  lan_set(LAN_SLOT, sl)
  if sl != 0
    r = pix_fast(sl)
    lan_paint()
  end
  lan_cells(win)
endfn

; what tests look at
fn lan_cells win:i64
  for i 0 28
    as_set(win, i, lan_s(i))
  end
endfn

fn lan_frame win:i64
  if lan_s(LAN_SLOT) == 0
    ret
  end
  t = game_ticks()
  n = t - lan_s(LAN_LAST)
  if n < 1
    ret
  end
  lan_set(LAN_LAST, t)
  lan_input()
  if lan_s(LAN_FRONT) == 0
    ; another window has the keys: the game waits
    if lan_s(LAN_ST) == 1
      lan_set(LAN_ST, 2)
    end
  end
  ; after a hold-up the game goes on where it was, not a second later
  n = imin(n, 10)
  lan_set(LAN_STEPS, lan_s(LAN_STEPS) + n)
  for i 0 n
    if lan_s(LAN_ST) == 1
      lan_step()
    end
  end
  lan_sound()
  lan_paint()
  lan_cells(win)
endfn

fn lan_draw win:i64 x:i64 y:i64 w:i64 h:i64
  ; as large as the window has room for, in half steps
  z = clamp(imin((w - 48) * 2 / LAN_W, (h - 124) * 2 / LAN_H), 2, 8) * 50
  pw = LAN_W * z / 100
  ph = LAN_H * z / 100
  px = x + (w - pw) / 2
  py = y + 52 + imax(h - 124 - ph, 0) / 2
  if lan_s(LAN_SLOT) == 0
    dk(F_BODY, x + 24, y + 80, AT_LAN_NOROOM, th_ink())
    ret
  end
  pix_draw(lan_s(LAN_SLOT), px, py, (pw << 16) | ph, 0, z)
  hit(1, px, py, pw, ph)
  dk(F_SMALL, px, py + ph + 14, AT_LAN_KEYS, th_ink())
  dk(F_SMALL, px, py + ph + 36, AT_LAN_FULL, th_muted())
endfn

fn lan_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    if lan_s(LAN_ST) != 1
      lan_go()
    end
  end
endfn

fn lan_push dx:i64 dy:i64
  lan_set(LAN_KEYX, dx)
  lan_set(LAN_KEYY, dy)
  lan_set(LAN_KEYT, 6)
endfn

fn lan_key win:i64 c:i64 mods:i64
  if c == 200
    lan_push(0 - 127, 0)
  end
  if c == 201
    lan_push(127, 0)
  end
  if c == 202
    lan_push(0, 0 - 127)
  end
  if c == 203
    lan_push(0, 127)
  end
  if c == 32
    if lan_s(LAN_ST) != 1
      lan_go()
    end
  end
  if c == 112
    lan_pause()
  end
  if c == 102
    lan_screen(1)
  end
  if c == 27
    lan_screen(0)
  end
  lan_cells(win)
endfn
