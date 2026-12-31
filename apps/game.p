; apps/game.p: what a game may do that no other app may: fill the screen, and read the controllers and the keys that are held
; (docs/GAMES.md). The desktop's side. A program outside the kernel has other versions of pix_fast, scr_full and game_in
; (prog/sdk.p), which end here or in kernel/game.p.
;
; Full screen is the desktop's to give and to take back. Nothing but the game's picture is painted then, and nothing on the screen can
; be pressed; the desktop keeps the Windows key, Alt+Tab and the controller's middle button for itself, whatever the game does, and
; says so on the screen when it begins. It also ends when the window closes, its program dies, or another window or the lock comes.
; GFS: 0 the window that fills the screen, 1 when it began (ms), 2 to 5 where its picture lies there: x, y, zoom percent, slot
static GFS 64
; how long the way out stays on the screen
const GF_TELL 4000

; where each window keeps its picture: the slot it called pix_fast for
static GFP 128

fn gf_slot win:i64 -> i64
  s = static GFP
  sl = s.u64[win]
  if sl == 0
    ret 0
  end
  if pix_ok(sl) == 0
    ret 0
  end
  if pix_g(sl, 0) != win + 1
    ret 0
  end
  ret sl
endfn

; slot sl is the picture window win plays in. 1 when it is its own
fn gf_pic win:i64 sl:i64 -> i64
  if sl < 1
    ret 0
  end
  if sl >= PIX_N
    ret 0
  end
  if pix_g(sl, 0) != win + 1
    ret 0
  end
  s = static GFP
  s.u64[win] = sl
  ret 1
endfn

fn gf_off
  s = static GFS
  s.u64[0] = 0
endfn

; may window win have the controllers and the whole screen now: it is in front, and nothing of the desktop lies open over it
fn gf_front win:i64 -> i64
  if win < 1
    ret 0
  end
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  if gget(G_FOCUS) != win
    ret 0
  end
  if wget(win, W_USED) == 0
    ret 0
  end
  if wget(win, W_MIN) != 0
    ret 0
  end
  if ua_get(win, UA_ST) == US_DEAD
    ret 0
  end
  if gget(G_START) != 0
    ret 0
  end
  if gget(G_MENU) != 0
    ret 0
  end
  if ov(0) != OV_NONE
    ret 0
  end
  ret 1
endfn

; the window that fills the screen, or 0
fn gf_win -> i64
  s = static GFS
  w = s.u64[0]
  if w == 0
    ret 0
  end
  if gf_front(w) == 0
    gf_off()
    ret 0
  end
  if gf_slot(w) == 0
    gf_off()
    ret 0
  end
  ret w
endfn

; window win wants the whole screen (on 1) or gives it back (0). 1 when it has it
fn gf_ask win:i64 on:i64 -> i64
  s = static GFS
  if on == 0
    if s.u64[0] == win
      gf_off()
    end
    ret 0
  end
  if gf_front(win) == 0
    ret 0
  end
  if gf_slot(win) == 0
    ret 0
  end
  if s.u64[0] != win
    s.u64[0] = win
    s.u64[1] = 0
  end
  ret 1
endfn

; a key while a game fills the screen: 1 when it is dealt with, 0 when the desktop goes on with it
fn gf_key c:i64 mods:i64 -> i64
  w = gf_win()
  if w == 0
    ret 0
  end
  if c == 255
    gf_off()
    ret 1
  end
  if (mods & 1) != 0
    gf_off()
    ret 0
  end
  if c == 9
    if (mods & 2) != 0
      gf_off()
      ret 0
    end
  end
  apps_key(w, c, mods)
  ret 1
endfn

; the whole frame while a game fills the screen: its picture as large as it goes, black beside it
fn gf_draw
  s = static GFS
  w = gf_win()
  if w == 0
    ret
  end
  fb = static FB
  sl = gf_slot(w)
  W = gget(G_W)
  H = gget(G_H)
  pw = pix_w(sl)
  ph = pix_h(sl)
  z = clamp(imin(W * 100 / pw, H * 100 / ph), 1, 800)
  dw = pw * z / 100
  dh = ph * z / 100
  x = (W - dw) / 2
  y = (H - dh) / 2
  s.u64[2] = x
  s.u64[3] = y
  s.u64[4] = z
  s.u64[5] = sl
  sty(0, 0, 256)
  if y > 0
    flat(fb, 0, 0, W, y)
    flat(fb, 0, y + dh, W, H - y - dh)
  end
  if x > 0
    flat(fb, 0, y, x, dh)
    flat(fb, x + dw, y, W - x - dw, dh)
  end
  pix_paint(sl | (z << 8), x, y, (x << 48) | (y << 32) | (dw << 16) | dh, 0)
  ; the time counts from the first picture that shows it
  now = mo_clock()
  if s.u64[1] == 0
    s.u64[1] = now
  end
  if now - s.u64[1] < GF_TELL
    tw = dkw(F_BODY, AT_GAME_LEAVE) + 48
    tx = (W - tw) / 2
    sty(12, 0x1a1014, 216)
    flat(fb, tx, 40, tw, 48)
    dk(F_BODY, tx + 24, 40 + (48 - F_BODY_LH) / 2, AT_GAME_LEAVE, 0xffffff)
  end
endfn

; ---------------------------------------------------------------- what a game calls (inside the desktop; prog/sdk.p has the program's)
; the slot sl (pix_new) is the picture this game plays in: from now on pix_touch is quick, and the slot may fill the screen
fn pix_fast sl:i64 -> i64
  ret gf_pic(pix_g(sl, 0) - 1, sl)
endfn

; fill the screen with that picture, or go back to the window. 1 when it fills the screen now
fn scr_full on:i64 -> i64
  ret gf_ask(cw(), on)
endfn

; what is held and pushed now, 20 words: for each of four controllers what it is, its state (kernel/pad.p) and how often that has
; changed; 12 to 15 the keys, one bit for each scan code; 16, 17 the pointer in the picture and 18 its buttons. Zeros for a window that
; is not in front. Answers 1 in front, 3 filling the screen. Inside the desktop (the simulator) there are only the last answer and zeros
fn game_in o:buf -> i64
  for i 0 160
    o[i] = 0
  end
  w = cw()
  if gf_front(w) == 0
    ret 0
  end
  if gf_win() == w
    ret 3
  end
  ret 1
endfn

; hundredths of a second (inside the desktop: three for each of its ticks, so that a test is the same every time)
fn game_ticks -> i64
  ret gget(G_TICK) * 3
endfn

; sound with little delay, one channel of 16 bits: gsnd_open(rate) 1 when there is some; gsnd_due() how many frames to make now;
; gsnd_put(b, n) hands over n of them (at most 124), which begin at byte 8 of b. Only a program has sound
fn gsnd_open rate:i64 -> i64
  ret 0
endfn
fn gsnd_due -> i64
  ret 0
endfn
fn gsnd_put b:buf n:i64
endfn
