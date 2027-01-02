; flow.p: how NeOS arrives and leaves. Start-up, sign in, lock and log out, shut down and restart are each one short film that
; plays over the live background, which never stops or cuts: the room comes out of the dark along the glass, the sign-in screen
; glides in, the desktop's bars and windows rise in one after another, and at the end everything sinks away and the dark runs
; along the glass again. docs/MOTION.md has the times; they are agreed with the sounds (one cue number per film, fl_cue).
;
; Every value here is a plain function of the time since the film began, on the motion clock (so "Reduce motion" and a look's
; pace hold for it), and each film ends on exactly the frame the shell draws without it. Nothing here knows how the background
; is drawn. Compact P-Type (lowered by `p op`).
const FL_START 1
const FL_SIGNIN 2
const FL_LOCK 3
const FL_OFF 4
const FL_RESTART 5
const FL_ARRIVE 6
; FLWO cells: 0 which film (0: none), 1 when it began, 2 1 once the clock is started, 3 the stage it began on,
; 4 1 once it has done its deed (the lock, the power), 5 the sound cue waiting to be fetched, 6 what to ask of the power
static FLWO 64

fn fl_kind -> i64
  c = static FLWO
  ret c.u64[0]
endfn

fn fl_begin k:i64
  c = static FLWO
  c.u64[0] = k
  c.u64[1] = 0
  c.u64[2] = 0
  c.u64[3] = gget(G_STAGE)
  c.u64[4] = 0
  c.u64[5] = k
  if k == FL_ARRIVE
    ; the same sound as leaving the desktop has none of its own: silence
    c.u64[5] = 0
  end
  gset(G_MENU, 0)
  ; the sound of the film: asked for at its time 0 and played by whoever plays sounds (SYS_SNDCUE of shell/sound.p)
  if c.u64[5] != 0
    sys_set(SYS_SNDCUE, c.u64[5])
  end
endfn

; the sound that belongs to the film that has just begun: 1 start-up, 2 sign in, 3 lock or log out, 4 shut down, 5 restart;
; 0 when there is none. Fetching it clears it
fn fl_cue -> i64
  c = static FLWO
  k = c.u64[5]
  c.u64[5] = 0
  ret k
endfn

fn fl_arm
  c = static FLWO
  if c.u64[0] != 0
    if c.u64[2] == 0
      c.u64[2] = 1
      c.u64[1] = mo_clock()
    end
  end
endfn

; milliseconds since the film began; 0 before its first frame
fn fl_t -> i64
  c = static FLWO
  if c.u64[2] == 0
    ret 0
  end
  ret imax(mo_clock() - c.u64[1], 0)
endfn

; ---------------------------------------------------------------- easing: all in 0..256
; how far t is from a to b
fn fl_seg t:i64 a:i64 b:i64 -> i64
  if t <= a
    ret 0
  end
  if t >= b
    ret 256
  end
  ret (t - a) * 256 / (b - a)
endfn
; quick, then gently to rest
fn fl_eo p:i64 -> i64
  u = 256 - p
  ret 256 - u * u / 256 * u / 256
endfn
; slow to leave, then away
fn fl_ei p:i64 -> i64
  ret p * p / 256 * p / 256
endfn
; gentle at both ends
fn fl_io p:i64 -> i64
  ret p * p / 256 * (768 - 2 * p) / 256
endfn
; to rest with a little overshoot, as a spring settles (may pass 256 on the way)
fn fl_back p:i64 -> i64
  u = p - 256
  u2 = u * u / 256
  u3 = u2 * u / 256
  ret 256 + (563 * u3 + 307 * u2) / 256
endfn

; ---------------------------------------------------------------- the films
; the shell's tick and every frame: the deeds that belong to a time, and the end of a film
fn fl_poll
  c = static FLWO
  k = c.u64[0]
  if k == 0
    ret
  end
  if k != FL_START
    ; start-up waits for its first frame (the host may be reading the drive until then)
    fl_arm()
  end
  t = fl_t()
  if k == FL_START
    if t >= 5400
      c.u64[0] = 0
    end
  end
  if k == FL_SIGNIN
    if t >= 1200
      c.u64[0] = 0
    end
  end
  if k == FL_ARRIVE
    if t >= 1100
      c.u64[0] = 0
    end
  end
  if k == FL_LOCK
    if t >= 260
      if c.u64[4] == 0
        c.u64[4] = 1
        gset(G_STAGE, ST_LOGIN)
        gset(G_BAD, 0)
      end
    end
    if t >= 1300
      c.u64[0] = 0
    end
  end
  if k == FL_OFF
    if t >= 4500
      if c.u64[4] == 0
        c.u64[4] = 1
        gset(G_POWER, c.u64[6])
      end
    end
  end
  if k == FL_RESTART
    if t >= 3500
      if c.u64[4] == 0
        c.u64[4] = 1
        gset(G_POWER, c.u64[6])
      end
    end
  end
endfn

; lock the screen: the desktop sinks away first
fn fl_lock
  if gget(G_STAGE) != ST_DESK
    ret
  end
  if fl_kind() == FL_LOCK
    ret
  end
  fl_begin(FL_LOCK)
endfn

; restart (1) or shut down (2): the film plays, then the host is asked through G_POWER
fn fl_power i:i64
  c = static FLWO
  k = c.u64[0]
  if k == FL_OFF
    ret
  end
  if k == FL_RESTART
    ret
  end
  k = FL_OFF
  if i == 1
    k = FL_RESTART
  end
  fl_begin(k)
  ; what is in the windows is kept while the film plays (shell/session.p)
  se_flush()
  c.u64[6] = i
endfn

; 1 when the film has ended in the dark and the host may switch off without a screen of its own
fn fl_dark -> i64
  c = static FLWO
  k = c.u64[0]
  if k == FL_OFF
    ret c.u64[4]
  end
  if k == FL_RESTART
    ret c.u64[4]
  end
  ret 0
endfn

; the stage changed from ls to st. 1: fade from the frame that was showing (the shell's cross-fade), 0: the film does it all
fn fl_stage ls:i64 st:i64 -> i64
  k = fl_kind()
  if k == FL_START
    ret 0
  end
  if k == FL_LOCK
    ret 0
  end
  if k == FL_OFF
    ret 0
  end
  if k == FL_RESTART
    ret 0
  end
  if st == ST_DESK
    fl_begin(FL_SIGNIN)
  end
  if st == ST_LOGIN
    fl_begin(FL_ARRIVE)
  end
  ret 1
endfn

; 1 once the dark has covered the pointer's screen at the end
fn fl_nocur -> i64
  if fl_leaving() != 0
    if fl_t() >= 2900
      ret 1
    end
  end
  ret 0
endfn

; 1 while the film is one that leaves (shut down, restart)
fn fl_leaving -> i64
  k = fl_kind()
  if k == FL_OFF
    ret 1
  end
  if k == FL_RESTART
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- the desktop
; window id: how much of it shows (0..256), each a little after the one before
fn fl_win_a id:i64 -> i64
  k = fl_kind()
  t = fl_t()
  s = (id & 3) * 70
  if k == FL_START
    ret fl_eo(fl_seg(t, 4400 + s, 4700 + s))
  end
  if k == FL_SIGNIN
    ret fl_eo(fl_seg(t, 250 + s, 550 + s))
  end
  if k == FL_LOCK
    if gget(G_STAGE) == ST_DESK
      ret 256 - fl_ei(fl_seg(t, s / 2, 200 + s / 2))
    end
  end
  if fl_leaving() != 0
    ret 256 - fl_ei(fl_seg(t, 100 + s, 400 + s))
  end
  ret 256
endfn
; ... and how far below its place it is, px
fn fl_win_dy id:i64 -> i64
  k = fl_kind()
  t = fl_t()
  s = (id & 3) * 70
  if k == FL_SIGNIN
    ret 44 * (256 - fl_back(fl_seg(t, 250 + s, 900 + s))) / 256
  end
  if k == FL_LOCK
    if gget(G_STAGE) == ST_DESK
      ret 36 * fl_ei(fl_seg(t, s / 2, 200 + s / 2)) / 256
    end
  end
  if fl_leaving() != 0
    ret 40 * fl_ei(fl_seg(t, 100 + s, 400 + s)) / 256
  end
  ret 0
endfn
; the two bars: how much shows, and how far outside their places they are (the top one up, the bottom one down), px
fn fl_bar_a -> i64
  k = fl_kind()
  t = fl_t()
  if k == FL_START
    ret fl_eo(fl_seg(t, 4200, 4600))
  end
  if k == FL_SIGNIN
    ret fl_eo(fl_seg(t, 100, 450))
  end
  if k == FL_LOCK
    ret 256 - fl_ei(fl_seg(t, 60, 250))
  end
  if fl_leaving() != 0
    ret 256 - fl_ei(fl_seg(t, 300, 620))
  end
  ret 256
endfn
fn fl_bar_dy -> i64
  k = fl_kind()
  t = fl_t()
  if k == FL_SIGNIN
    ret 10 * (256 - fl_eo(fl_seg(t, 100, 620))) / 256
  end
  if k == FL_LOCK
    ret 10 * fl_ei(fl_seg(t, 60, 250)) / 256
  end
  if fl_leaving() != 0
    ret 10 * fl_ei(fl_seg(t, 300, 620)) / 256
  end
  ret 0
endfn

; ---------------------------------------------------------------- setup and sign-in
; when the screen that follows start-up, setup or the desktop begins to arrive, as a time of its own; -1: no arrival is playing
fn fl_te -> i64
  k = fl_kind()
  t = fl_t()
  if k == FL_START
    ret t - 4200
  end
  if k == FL_ARRIVE
    ret t - 120
  end
  if k == FL_LOCK
    ret t - 260
  end
  ret 0 - 1
endfn
; the sign-in panel: how much shows, and how far right of its place it is
fn fl_pan_a -> i64
  if fl_leaving() != 0
    ret 256 - fl_ei(fl_seg(fl_t(), 100, 480))
  end
  if fl_kind() == 0
    ret 256
  end
  te = fl_te()
  if te < 0
    if fl_kind() == FL_SIGNIN
      ret 256
    end
    ret 0
  end
  ret fl_eo(fl_seg(te, 0, 400))
endfn
fn fl_pan_dx -> i64
  if fl_leaving() != 0
    ret 26 * fl_ei(fl_seg(fl_t(), 100, 480)) / 256
  end
  te = fl_te()
  if te < 0
    ret 0
  end
  ret 26 * (256 - fl_back(fl_seg(te, 0, 720))) / 256
endfn
; the clock and the crew beside it: a moment after the panel, from a little to the left
fn fl_left_a -> i64
  if fl_leaving() != 0
    ret 256 - fl_ei(fl_seg(fl_t(), 100, 420))
  end
  if fl_kind() == 0
    ret 256
  end
  te = fl_te()
  if te < 0
    if fl_kind() == FL_SIGNIN
      ret 256
    end
    ret 0
  end
  ret fl_eo(fl_seg(te, 160, 640))
endfn
fn fl_left_dx -> i64
  te = fl_te()
  if te < 0
    ret 0
  end
  ret 20 * (256 - fl_eo(fl_seg(te, 160, 820))) / 256
endfn

; a group of things drawn between fl_group and fl_group_end shows at strength a (0..256). The box is cut to the frame.
; FLWG: the box that was kept
static FLWG 64
fn fl_group x:i64 y:i64 w:i64 h:i64 a:i64
  g = static FLWG
  W = gget(G_W)
  H = gget(G_H)
  x1 = clamp(x + w, 0, W)
  y1 = clamp(y + h, 0, H)
  x = clamp(x, 0, W)
  y = clamp(y, 0, H)
  g.u64[0] = x
  g.u64[1] = y
  g.u64[2] = x1 - x
  g.u64[3] = y1 - y
  g.u64[4] = a
  if a < 256
    if x1 > x
      if y1 > y
        snap_rect(x, y, x1 - x, y1 - y)
      end
    end
  end
endfn
fn fl_group_end
  g = static FLWG
  if g.u64[4] < 256
    if g.u64[2] > 0
      if g.u64[3] > 0
        blend_rect(g.u64[0], g.u64[1], g.u64[2], g.u64[3], g.u64[4])
      end
    end
  end
endfn

; ---------------------------------------------------------------- the light and the plate
; darkness d (0..256) over the columns x..x+w
fn fl_shade x:i64 w:i64 d:i64
  if d <= 0
    ret
  end
  d = imin(d, 256)
  veil(x, 0, w, gget(G_H), 0, d << 40 | d << 24)
endfn

; the dark runs along the glass: where = how far the edge has come (0..256 of the way), base = the darkness everywhere,
; lit 1: the light comes in from the left (start-up), 0: the dark does (the end)
fn fl_sweep where:i64 base:i64 lit:i64
  W = gget(G_W)
  soft = W / 2
  front = where * (W + soft) / 256
  ; strips four pixels wide where the edge is, so no step between two of them can be seen; one strip for each even stretch
  x = 0
  x0 = 0
  last = 0 - 1
  while x < W
    ; 0 ahead of the edge, 256 well behind it
    p = fl_io(clamp((front - x - 2) * 256 / soft, 0, 256))
    d = 0
    if lit != 0
      d = base * (256 - p) / 256
    else
      d = base + (256 - base) * p / 256
    end
    if d != last
      if last >= 0
        fl_shade(x0, x - x0, last)
      end
      x0 = x
      last = d
    end
    x += 4
  end
  fl_shade(x0, W - x0, last)
endfn

; the plate in the middle: the mark, a name and a line under it, on pale glass. a: how much shows, dy: how far below its place
fn fl_plate a:i64 dy:i64 k1:i64 k2:i64
  if a <= 0
    ret
  end
  W = gget(G_W)
  H = gget(G_H)
  w = 380
  h = 104
  x = (W - w) / 2
  y = (H - h) / 2 + dy
  fl_group(x - 40, y - 40, w + 80, h + 96, a)
  raise(x, y, w, h, 30, 4)
  ws_glass(x, y, w, h, 30, 236)
  brand(x + 30, y + 31, 1)
  ink = on_wall(0xffffff)
  ws_t(F_H1, x + 104, y + 20, k1, ink)
  ws_t(F_SMALL, x + 106, y + 64, k2, ink)
  fl_group_end()
endfn

; over everything but the pointer: the light of start-up and of the end
fn fl_over
  k = fl_kind()
  if k == 0
    ret
  end
  t = fl_t()
  if k == FL_START
    ; the room comes out of the dark to a third of its light, then the light runs in along the glass from the left
    base = 256 - 84 * fl_io(fl_seg(t, 0, 1200)) / 256
    if t < 3500
      fl_sweep(fl_io(fl_seg(t, 1200, 3500)), base, 1)
    end
    a = fl_eo(fl_seg(t, 1200, 1650)) * (256 - fl_ei(fl_seg(t, 3850, 4250))) / 256
    dy = 16 * (256 - fl_back(fl_seg(t, 1200, 1950))) / 256
    fl_plate(a, dy, T_NEOS, T_SUB)
  end
  if fl_leaving() != 0
    ; the room dims a little while things leave; on the deep note the dark runs along the glass
    base = 72 * fl_io(fl_seg(t, 100, 1600)) / 256
    if t < 3000
      fl_sweep(fl_io(fl_seg(t, 1600, 3000)), base, 0)
    else
      fl_shade(0, gget(G_W), 256)
    end
    a = fl_eo(fl_seg(t, 480, 900)) * (256 - fl_ei(fl_seg(t, 2450, 2900))) / 256
    dy = 16 * (256 - fl_back(fl_seg(t, 480, 1200))) / 256
    k1 = T_FL_OFF
    if k == FL_RESTART
      k1 = T_FL_RE
    end
    fl_plate(a, dy, k1, T_FL_BYE)
  end
endfn

; ---------------------------------------------------------------- what the shell's frame calls
; the two bars of the desktop
fn fl_bars
  a = fl_bar_a()
  if a <= 0
    ret
  end
  W = gget(G_W)
  H = gget(G_H)
  bars_now()
  if bar_gone(0) == 0
    fl_group(0, 0, W, 82, a)
    desk_topleft()
    desk_topright()
    fl_group_end()
  end
  if bar_gone(1) == 0
    y = H - dock_full() - 16
    fl_group(0, y, W, H - y, a)
    desk_bottom()
    fl_group_end()
  end
endfn

; first-time setup arrives after start-up as the sign-in panel does
fn fl_setup
  a = fl_pan_a()
  if a <= 0
    ret
  end
  x = ws_x()
  y = (gget(G_H) - WS_H) / 2
  fl_group(x - 48, y - 48, WS_W + 96, WS_H + 112, a)
  draw_setup()
  fl_group_end()
endfn
