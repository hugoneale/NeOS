; live.p: the small motions that answer the hand. What a control shows (where a switch's knob is, how wide the mark under an app is,
; how strong the light over a button is) goes to its new value over a moment instead of jumping there. Nothing here changes how a
; thing looks at rest, and nothing is drawn or blended while nothing moves. Compact P-Type (lowered by `p op`).
;
;   ani(key, value, ms)            the value on its way: `value` once it is there. 1 << 16 with ms: it goes a little past and comes back
;   ani_from(key, first, value, ms)   the same for something that has only just appeared: it begins at `first`
;   ani_since(key, value)          for how many milliseconds the value has been what it is
; A key nobody has asked for in half a second is forgotten (on a slow machine: in the picture before), so a thing that was away does not travel when it comes back.
; By the motion clock (shell/motion.p); under "Reduce motion" every value is at once what it should be.
const ANI_N 256
const ANI_R 8           ; words for each: key + 1, from, to, since when, last asked for, the value ani_since watches, since when it is that,
                        ; the picture it was last asked for in
static ANIT 16384
static ANIF 8           ; which picture this is
const ANI_LONG 0x40000000
; kinds of keys, in bits 40 and up
const AK_DOCKN 0x10000000000     ; an app's tile as it appears
const AK_DOCKX 0x20000000000     ; its place
const AK_DOCKM 0x30000000000     ; the mark under it
const AK_DOCKF 0x40000000000     ; the light behind it
const AK_DOCKO 0x50000000000     ; whether it is open
const AK_ONE 0x60000000000       ; things there is one of
const AK_WASH 0x70000000000      ; the light over a control
const AK_PRESS 0x80000000000     ; how far it is pressed
const AK_GLIDE 0x90000000000     ; a part of a control, by its place

fn ani_now -> i64
  ret mo_clock() & 0x3fffffffffff
endfn

; the row of key, or the row to put it in: then its first word is 0
fn ani_row key:i64 -> i64
  t = static ANIT
  f = static ANIF
  now = ani_now()
  h = (key * 31 + (key >> 7) * 17 + (key >> 19) * 5 + (key >> 40) * 57) & (ANI_N - 1)
  free = 0 - 1
  old = 0
  worst = 0 - 1
  for j 0 12
    o = ((h + j) & (ANI_N - 1)) * ANI_R
    age = now - t.u64[o + 4]
    ; a machine that makes one picture a second still finishes what it began
    if f.u64[0] - t.u64[o + 7] < 2
      age = 0
    end
    if t.u64[o] == key + 1
      if age > 500
        t.u64[o] = 0
      end
      ret o
    end
    if free < 0
      if t.u64[o] == 0
        free = o
      end
      if age > 500
        free = o
      end
    end
    if age > worst
      worst = age
      old = o
    end
  end
  if free < 0
    free = old
  end
  t.u64[free] = 0
  ret free
endfn

; how far along t of 1024 is, out of 1024: fast at first, then settling
fn ani_ease t:i64 back:i64 -> i64
  if t >= 1024
    ret 1024
  end
  u = 1024 - imax(t, 0)
  u2 = u * u / 1024
  u3 = u2 * u / 1024
  if back != 0
    ret 1024 - 2150 * u3 / 1024 + 1126 * u2 / 1024
  end
  ret 1024 - u3
endfn

fn ani_at o:i64 now:i64 ms:i64 -> i64
  t = static ANIT
  a = t.u64[o + 1]
  b = t.u64[o + 2]
  if a == b
    ret b
  end
  ret a + (b - a) * ani_ease((now - t.u64[o + 3]) * 1024 / (ms & 0xffff), ms >> 16) / 1024
endfn

fn ani_from key:i64 first:i64 v:i64 ms:i64 -> i64
  if ss_get(S_REDUCE) != 0
    ret v
  end
  t = static ANIT
  now = ani_now()
  o = ani_row(key)
  if t.u64[o] == 0
    t.u64[o] = key + 1
    t.u64[o + 1] = first
    t.u64[o + 2] = first
    t.u64[o + 3] = now
    t.u64[o + 4] = now
  f = static ANIF
  t.u64[o + 7] = f.u64[0]
    t.u64[o + 5] = 0
    t.u64[o + 6] = now - ANI_LONG
  end
  if t.u64[o + 2] != v
    t.u64[o + 1] = ani_at(o, now, ms)
    t.u64[o + 2] = v
    ; it has moved already in the frame that shows the press
    t.u64[o + 3] = now - clamp(now - t.u64[o + 4], 16, 34)
  end
  t.u64[o + 4] = now
  f = static ANIF
  t.u64[o + 7] = f.u64[0]
  ret ani_at(o, now, ms)
endfn
fn ani key:i64 v:i64 ms:i64 -> i64
  ret ani_from(key, v, v, ms)
endfn

fn ani_since key:i64 v:i64 -> i64
  if ss_get(S_REDUCE) != 0
    ret ANI_LONG
  end
  t = static ANIT
  now = ani_now()
  o = ani_row(key)
  if t.u64[o] == 0
    t.u64[o] = key + 1
    t.u64[o + 1] = 0
    t.u64[o + 2] = 0
    t.u64[o + 5] = v
    t.u64[o + 6] = now - ANI_LONG
  end
  if t.u64[o + 5] != v
    t.u64[o + 5] = v
    t.u64[o + 6] = now
  end
  t.u64[o + 4] = now
  f = static ANIF
  t.u64[o + 7] = f.u64[0]
  ret now - t.u64[o + 6]
endfn

; 0 up to 256 and back to 0 while t goes from 0 to n
fn ani_arc t:i64 n:i64 -> i64
  if t <= 0
    ret 0
  end
  if t >= n
    ret 0
  end
  ret fx_sin(t * 512 / n) / 16
endfn

; ---------------------------------------------------------------- a group of things at one strength, over what was there before
; Not while the bars arrive or leave: that film keeps the same picture (shell/flow.p)
static ANIG 48
fn ani_fade x:i64 y:i64 w:i64 h:i64 a:i64
  g = static ANIG
  g.u64[4] = 256
  if a >= 256
    ret
  end
  if fl_bar_a() < 256
    ret
  end
  x0 = clamp(x, 0, gget(G_W))
  y0 = clamp(y, 0, gget(G_H))
  x1 = clamp(x + w, x0, gget(G_W))
  y1 = clamp(y + h, y0, gget(G_H))
  if x1 - x0 < 2
    ret
  end
  if y1 == y0
    ret
  end
  g.u64[0] = x0
  g.u64[1] = y0
  g.u64[2] = x1 - x0
  g.u64[3] = y1 - y0
  g.u64[4] = imax(a, 0)
  snap_rect(x0, y0, x1 - x0, y1 - y0)
endfn
fn ani_fade_end
  g = static ANIG
  if g.u64[4] < 256
    blend_rect(g.u64[0], g.u64[1], g.u64[2], g.u64[3], g.u64[4])
  end
  g.u64[4] = 256
endfn

; ---------------------------------------------------------------- parts of a control that travel
; The next n boxes (rrect in apps/sdk.p) belong to a part whose value is v. how = n | mode << 8:
;   mode 0   the boxes stand v pixels along a track; they slide there, a little longer on the way than at rest
;   mode 1   v is their strength, 0 to 256
; x, y: a place that stays the same while the value changes, and tells this part from the others.
; A program asks for the same through its drawing list (prog/sdk.p), and the desktop moves it (apps/prog.p).
static GLP 40
fn glide x:i64 y:i64 v:i64 how:i64
  g = static GLP
  mode = (how >> 8) & 1
  g.u64[0] = how & 255
  g.u64[1] = mode
  key = AK_GLIDE | (mode << 32) | ((x & 0xffff) << 16) | (y & 0xffff)
  n = ani(key, v, 190)
  g.u64[2] = n
  g.u64[3] = 0
  if mode == 0
    g.u64[2] = n - v
    if n != v
      t = static ANIT
      o = ani_row(key)
      all = iabs(t.u64[o + 2] - t.u64[o + 1])
      left = iabs(n - v)
      g.u64[3] = imin(imin(left, imax(all - left, 0)) / 2, 10)
    end
  end
endfn
; what the box being drawn is to do: x, then width, then opacity (rrect asks when a part is on its way)
fn glide_x x:i64 -> i64
  g = static GLP
  if g.u64[1] != 0
    ret x
  end
  ret x + g.u64[2]
endfn
fn glide_w w:i64 -> i64
  g = static GLP
  ret w + g.u64[3]
endfn
fn glide_a a:i64 -> i64
  g = static GLP
  if g.u64[1] == 0
    ret a
  end
  ret a * g.u64[2] / 256
endfn
fn glide_next
  g = static GLP
  if g.u64[0] > 0
    g.u64[0] = g.u64[0] - 1
  end
endfn

; ---------------------------------------------------------------- the light over what the pointer is on, and the shade over what is held
; Eight controls at most: the one under the pointer and those it has just left. For each: key, width << 32 | height
static ANIW 128
fn wash_draw k:i64 down:i64
  ; called once for every picture
  f = static ANIF
  f.u64[0] = f.u64[0] + 1
  t = static ANIW
  have = 0
  free = 0 - 1
  for i 0 8
    if t.u64[i * 2] == k
      have = 1
    end
    if t.u64[i * 2] == 0
      free = i
    end
  end
  if have == 0
    if free < 0
      free = 7
    end
    t.u64[free * 2] = k
    t.u64[free * 2 + 1] = 0
  end
  for i 0 8
    c = t.u64[i * 2]
    if c != 0
      on = 0
      if c == k
        on = 1
      end
      if wash_one(c, on, on * down, i * 2 + 1) == 0
        t.u64[i * 2] = 0
      end
    end
  end
endfn
fn wash_one c:i64 on:i64 down:i64 at:i64 -> i64
  r = ux_row(c)
  if r == 0
    ret 0
  end
  x = ux_field(r, 1)
  y = ux_field(r, 2)
  w = ux_field(r, 3)
  h = ux_field(r, 4)
  ; content areas (a terminal, a text page) take clicks too but are not buttons: no wash over them
  if h > 80
    ret 0
  end
  t = static ANIW
  if on == 0
    ; something else has its number now, or something lies over it
    if t.u64[at] != (w << 32) | h
      ret 0
    end
    if ux_at(x + w / 2, y + h / 2) != c
      ret 0
    end
  end
  t.u64[at] = (w << 32) | h
  up = 210
  if on != 0
    up = 100
  end
  v = ani_from(AK_WASH | c, 0, on * 256, up)
  up = 260
  if down != 0
    up = 60
  end
  p = ani_from(AK_PRESS | c, 0, down * 256, up)
  if v + p == 0
    ret on
  end
  if c < 4096
    if dock_of(c) != 0
      ; a tile of the dock answers by rising (dock_app): a light over it would only make its picture paler
      v = 0
    end
  end
  ux_wash(x, y, w, h, (v << 16) | p)
  ret 1
endfn

; ---------------------------------------------------------------- the menus and lists that open from the bars and the right button
fn ani_menus fb:buf
  om = gget(G_MENU)
  if om != 0
    a = ani_from(AK_ONE | 1, 90, 256, 150)
    if a < 256
      if om == 9
        w = 440 + 4 * DOCKM
        ani_fade(gget(G_W) - w - 480, bar_foot(), w + 480, gget(G_H) - bar_foot(), a)
      else
        if om == 11
          ani_fade(pfr_x() - 40, bar_foot() - 20, PFR_W + 80, 340, a)
        else
          ani_fade(vol_x() - 40, bar_foot() - 20, 380, 300, a)
        end
      end
    end
    draw_menu(fb)
    ani_fade_end()
  end
  if ov(0) == OV_MENU
    a = ani_from(AK_ONE | 2, 90, 256, 130)
    ani_fade(ov(4) - 40, ov(5) - 40, cm_w() + 80, cm_h() + 90, a)
    menu_draw()
    ani_fade_end()
  end
  if ov(0) == OV_CLIPS
    a = ani_from(AK_ONE | 25, 90, 256, 130)
    ani_fade(cl_x() - 40, cl_y(CL_H) - 40, CL_W + 80, CL_H + 90, a)
    cl_draw()
    ani_fade_end()
  end
  if ov(0) == OV_EMOJI
    a = ani_from(AK_ONE | 26, 90, 256, 130)
    ani_fade(cl_x() - 40, cl_y(EM_H) - 40, CL_W + 80, EM_H + 90, a)
    em_draw()
    ani_fade_end()
  end
endfn

; 1 while the pointer is in the box
fn ux_over x:i64 y:i64 w:i64 h:i64 -> i64
  dx = gget(G_MX) - x
  dy = gget(G_MY) - y
  if dx >= 0
    if dx < w
      if dy >= 0
        if dy < h
          ret 1
        end
      end
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- the bars
; a soft light in the bar under the pointer. It comes and goes with it
fn bar_light which:i64 x:i64 y:i64 w:i64 h:i64
  if ss_get(S_REDUCE) + ss_get(S_CONTRAST) != 0
    ret
  end
  mx = gget(G_MX)
  my = gget(G_MY)
  on = 0
  if mx >= x
    if mx < x + w
      if my >= y - 14
        if my < y + h + 14
          if gget(G_DRAG) == 0
            on = 256
          end
        end
      end
    end
  end
  v = ani(AK_ONE | (8 + which), on, 260)
  if v == 0
    ret
  end
  col = 0xffffff
  if bar_ink() != 0xffffff
    if ss_get(S_DARK) == 0
      col = th_acc()
    end
  end
  ; so many and so faint that no edge of them can be seen
  for i 0 14
    half = 22 + i * 11
    x0 = imax(x, mx - half)
    x1 = imin(x + w, mx + half)
    if x1 - x0 > 28
      rrect(x0, y, x1 - x0, h, pk(14, col, 3 * v / 256))
    end
  end
endfn

; how far tile number j of the dock is lifted, 0 to 256, by the slow wave that runs along the dock now and then while nobody touches anything:
; first after 20 seconds, then every 50. It plays each picture's own frames once (tile in apps/sdk.p)
fn dock_wave j:i64 -> i64
  if ss_get(S_REDUCE) != 0
    ret 0
  end
  t = tick_real() - gget(G_LASTIN) - 600
  if t < 0
    ret 0
  end
  ret ani_arc(t % 1500 - j * 5, 26)
endfn

; an app that has just been opened hops once, and lands with a small second hop
fn dock_hop a:i64 open:i64 -> i64
  t = ani_since(AK_DOCKO | a, open)
  if open == 0
    ret 0
  end
  if t < 270
    ret 9 * ani_arc(t, 270) / 256
  end
  ret 3 * ani_arc(t - 270, 160) / 256
endfn

; the bell: it swings when a new message comes, and hangs still otherwise. 1 when it was drawn swinging.
; ANIB: how many messages there were, plus 1; since when it swings
static ANIB 16
fn bell_swing x:i64 y:i64 n:i64 col:i64 -> i64
  b = static ANIB
  now = ani_now()
  if b.u64[0] != 0
    if n + 1 > b.u64[0]
      b.u64[1] = now
    end
  else
    b.u64[1] = now - ANI_LONG
  end
  b.u64[0] = n + 1
  if ss_get(S_REDUCE) != 0
    ret 0
  end
  t = now - b.u64[1]
  if t >= 1300
    ret 0
  end
  left = (1300 - t) * 256 / 1300
  big = 68 * left / 256 * left / 256
  an = big * fx_sin(t * 1024 / 330) / 4096
  ; the clapper comes a moment after the bell
  cl = big * fx_sin(t * 1024 / 330 - 200) / 4096
  g = static ANIG
  g.u64[5] = ((x & 0xffff) << 16) | (y & 0xffff)
  wc = (24 << 32) | col
  ; the round top, then down the right side and back up the left: the drawing of tools/lineicons.py, in sixteenths
  px = bell_p(80, 124, an)
  for i 1 9
    s = i * 64
    q = bell_p(160 - 80 * fx_sin(s + 256) / 4096, 124 - 80 * fx_sin(s) / 4096, an)
    ic_seg(px, q, wc)
    px = q
  end
  q = bell_p(240, 174, an)
  ic_seg(px, q, wc)
  px = bell_p(262, 215, an)
  ic_seg(q, px, wc)
  q = bell_p(249, 236, an)
  ic_seg(px, q, wc)
  px = bell_p(71, 236, an)
  ic_seg(q, px, wc)
  q = bell_p(58, 215, an)
  ic_seg(px, q, wc)
  px = bell_p(80, 174, an)
  ic_seg(q, px, wc)
  q = bell_p(80, 124, an)
  ic_seg(px, q, wc)
  px = bell_p(128, 238, cl)
  for i 1 5
    s = i * 128
    q = bell_p(160 - 32 * fx_sin(s + 256) / 4096, 238 + 32 * fx_sin(s) / 4096, cl)
    ic_seg(px, q, wc)
    px = q
  end
  ret 1
endfn
; a point of the bell, turned by an (1024 to a turn) about its top
fn bell_p u:i64 v:i64 an:i64 -> i64
  g = static ANIG
  dx = u - 160
  dy = v - 44
  c = fx_sin(an + 256)
  s = fx_sin(an)
  x = 160 + (dx * c - dy * s) / 4096
  y = 44 + (dx * s + dy * c) / 4096
  ret (((g.u64[5] >> 16) * 16 + x) << 16) | ((g.u64[5] & 0xffff) * 16 + y)
endfn

; the time, right edge at rx: when the minute changes the old one leaves upwards and the new one rises into its place
; ANIC: the time that showed (16 bytes), the one before it (16), their lengths, since when
static ANIC 64
fn clock_roll rx:i64 y:i64 s:buf col:i64
  c = static ANIC
  n = imin(len(s), 16)
  same = 1
  if c.u64[4] != n
    same = 0
  end
  for i 0 n
    if c[i] != s[i]
      same = 0
    end
  end
  now = ani_now()
  if same == 0
    c.u64[6] = now
    if c.u64[4] == 0
      c.u64[6] = now - ANI_LONG
    end
    for i 0 16
      c[16 + i] = c[i]
    end
    c.u64[5] = c.u64[4]
    for i 0 n
      c[i] = s[i]
    end
    c.u64[4] = n
  end
  t = now - c.u64[6]
  if ss_get(S_REDUCE) != 0
    t = ANI_LONG
  end
  if fl_bar_a() < 256
    t = ANI_LONG
  end
  if t >= 420
    dt(F_BTN, rx - dtw(F_BTN, s), y, s, col)
    ret
  end
  e = ani_ease(t * 1024 / 420, 0) / 4
  m = c.u64[5]
  o = slice c 16 m
  w = imax(dtw(F_BTN, o), dtw(F_BTN, s)) + 4
  ani_fade(rx - w, y - 10, w + 2, 42, imax(256 - e * 2, 0))
  dt(F_BTN, rx - dtw(F_BTN, o), y - 8 * e / 256, o, col)
  ani_fade_end()
  ani_fade(rx - w, y - 10, w + 2, 42, e)
  dt(F_BTN, rx - dtw(F_BTN, s), y + 8 * (256 - e) / 256, s, col)
  ani_fade_end()
endfn
