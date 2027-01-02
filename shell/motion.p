; motion.p: how NeOS moves. Written in oP (Motion P-Type): expand it with `p op shell/motion.p -o build/motion.p`
; (tools/build-boot.sh and tools/build_sim.sh do that) before it is concatenated with the rest.
;
; One rule: nothing on screen jumps. A window opens by rising and fading in on a spring, closes and minimises by sinking away,
; follows a snap or maximise on a spring that keeps its velocity if you change your mind, the start menu rises in, and every full
; screen change (NeSecure, NeBoot, Bedrock, the terminal, the desktop) cross-fades from the last frame to the next.
;
; The host owns the clock and pushes it in with mo_clock_set (boot/main.p reads the TSC once per loop, sim/sim_linux.p counts ticks),
; so none of the shell code needs the hardware capability just to know what time it is.
use motion

slot win_a[16]          ; opacity of each window, 0..255
slot win_oy[16]         ; extra vertical offset while it appears or leaves, px
slot win_x[16]          ; where each window is drawn (it springs towards where the window manager says it is)
slot win_y[16]
slot win_w[16]
slot win_h[16]
slot win_z[16]          ; how high each window floats, in sixteenths of a level (shell/scene.p)
slot scr_a              ; screen change: 0 shows the old frame, 256 the new one
slot st_a               ; what is in Start: its opacity
slot st_g               ; how far the bottom bar has grown into Start, 0..256 (shell/desk.p)
slot st_h               ; how high Start is, its bar included: it follows what is in it
slot lg_a               ; the sign-in screen: 0 at rest, 256 open for the password (shell/welcome.p)
slot st_f               ; how far the search line reaches over the apps beside it, 0..256

spring pop stiffness 320 damping 26      ; a little overshoot: windows settle instead of stopping
spring grow stiffness 420 damping 38     ; the bar becoming Start: quick, and hardly past its end
motion fade ease out_cubic 180
motion sink ease in_cubic 170
motion cross ease inout_sine 340

anim win_open id
  track win_a[id] from 0 to 255 motion fade
  track win_oy[id] from 30 to 0 spring pop
endanim

anim win_hide id
  track win_a[id] to 0 motion sink
  track win_oy[id] to 36 motion sink
endanim

anim win_show id
  track win_a[id] to 255 motion fade
  track win_oy[id] to 0 spring pop
endanim

anim screen_cross
  track scr_a from 0 to 256 motion cross
endanim

anim start_show
  ; the bar has moved on the first frame already, so the answer to the key is visible at once
  track st_g from 48 to 256 spring grow
  track st_a from 40 to 255 motion fade
endanim

anim start_hide
  track st_a to 0 motion sink
  track st_g to 0 motion sink
endanim

static SNAP 8294400

static MOCLK 40

; the host pushes real time; the motion clock runs at 1x, or 12x when Settings has "Reduce motion" on (cell 2), so every
; spring and fade finishes almost at once
fn mo_clock_set ms:i64
  c = static MOCLK
  last = ld64 c 1
  v = ld64 c 0
  if eq last 0
    v = ms
  else
    d = sub ms last
    sp = ld64 c 2
    if eq sp 0
      sp = 1
    end
    d = mul d sp
    ; the look's own pace, in percent (apps/look.p)
    tp = ld64 c 3
    if ne tp 0
      d = mul d tp
      r = ld64 c 4
      d = add d r
      q = div d 100
      r = mul q 100
      r = sub d r
      st64 c 4 r
      d = q
    end
    v = add v d
  end
  st64 c 0 v
  st64 c 1 ms
endfn

fn mo_speed_set sp:i64
  c = static MOCLK
  st64 c 2 sp
endfn

fn mo_tempo_set tp:i64
  c = static MOCLK
  st64 c 3 tp
endfn

fn mo_clock -> i64
  c = static MOCLK
  t = ld64 c 0
  ret t
endfn

; the host's clock itself, in milliseconds: for what has to wait a real time whatever "Reduce motion" says
fn mo_real -> i64
  c = static MOCLK
  t = ld64 c 1
  ret t
endfn

; thirtieths of a second by the real clock: for what shows time passing (a caret, a travelling bar, how long the system has run)
; and for what waits a real time (the lock when nobody is there, the ticks a program asked for). G_TICK counts the desktop's
; rounds, and a fast machine makes more of those in a second, a slow one fewer. In the simulator the two are the same number.
fn tick_real -> i64
  c = static MOCLK
  t = ld64 c 1
  t = div t 33
  ret t
endfn

fn mo_step
  t = call mo_clock
  call mo_tick t
endfn

; blend two 0x00RRGGBB pixel pairs (two pixels per 64-bit word): a at weight 256-al, b at weight al, al in 0..256.
; Each colour channel sits in its own 16-bit lane, so the products cannot carry into a neighbour.
fn blend2 a:i64 b:i64 al:i64 -> i64
  ia = sub 256 al
  rbA = and a 0x00ff00ff00ff00ff
  rbB = and b 0x00ff00ff00ff00ff
  rb = mul rbA ia
  q = mul rbB al
  rb = add rb q
  rb = shr rb 8
  rb = and rb 0x00ff00ff00ff00ff
  ga = shr a 8
  ga = and ga 0x00ff00ff00ff00ff
  gb = shr b 8
  gb = and gb 0x00ff00ff00ff00ff
  g = mul ga ia
  q = mul gb al
  g = add g q
  g = and g 0xff00ff00ff00ff00
  r = or rb g
  ret r
endfn

; remember a rectangle of the frame (what is behind a window that is about to be drawn)
fn snap_rect x:i64 y:i64 w:i64 h:i64
  gpu = call gq_on
  if ne gpu 0
    call gq_snap x y w h
    ret
  end
  note = call rp_on
  if ne note 0
    call rp_snap x y w h
    ret
  end
  call clip_pair x y w h
  call snap_cpu
  call clip 0 0 0 0
endfn
; the clip at a box inside the screen, whole pairs of pixels wide
fn clip_pair x:i64 y:i64 w:i64 h:i64
  x1 = add x w
  x1 = add x1 1
  x1 = and x1 -2
  x0 = and x -2
  y1 = add y h
  call clip_to x0 y x1 y1
endfn
fn snap_cpu
  fb = static FB
  sn = static SNAP
  c = static CLP
  x0 = ld64 c 0
  n = ld64 c 2
  n = sub n x0
  n = shr n 1
  y0 = ld64 c 1
  y1 = ld64 c 3
  fw = call gget G_W
  for y y0 y1
    row = mul y fw
    row = add row x0
    row = shr row 1
    for i 0 n
      k = add row i
      v = ld64 fb k
      st64 sn k v
    end
  end
endfn

; fade what was drawn over the remembered rectangle in: al 0 leaves the snapshot, 256 keeps the drawing
fn blend_rect x:i64 y:i64 w:i64 h:i64 al:i64
  gpu = call gq_on
  if ne gpu 0
    call gq_blend x y w h al
    ret
  end
  note = call rp_on
  if ne note 0
    call rp_blend x y w h al
    ret
  end
  call clip_pair x y w h
  call blend_cpu al
  call clip 0 0 0 0
endfn
fn blend_cpu al:i64
  fb = static FB
  sn = static SNAP
  c = static CLP
  x0 = ld64 c 0
  n = ld64 c 2
  n = sub n x0
  n = shr n 1
  y0 = ld64 c 1
  y1 = ld64 c 3
  fw = call gget G_W
  for y y0 y1
    row = mul y fw
    row = add row x0
    row = shr row 1
    for i 0 n
      k = add row i
      a = ld64 sn k
      b = ld64 fb k
      v = call blend2 a b al
      st64 fb k v
    end
  end
endfn

; ---------------------------------------------------------------- windows
fn win_alpha id:i64 -> i64
  s = add mo.win_a id
  a = call mo_px s
  ret a
endfn

; a window is drawn while it has any opacity left (so minimise and close can finish)
fn win_visible id:i64 -> i64
  a = call win_alpha id
  r = 0
  if gt a 0
    r = 1
  end
  ; the shell of a mode is no window of the desktop: mds_draw draws it (shell/mode.p)
  ap = call wget id W_APP
  md = call mds_of ap
  if ne md 0
    r = 0
  end
  md = call mgh_held id
  if ne md 0
    r = 0
  end
  ret r
endfn

fn win_born id:i64 x:i64 y:i64 w:i64 h:i64
  now = call mo_clock
  s = add mo.win_x id
  call mo_set s x
  s = add mo.win_y id
  call mo_set s y
  s = add mo.win_w id
  call mo_set s w
  s = add mo.win_h id
  call mo_set s h
  ; no height yet: its first frame gives it one (sc_lift)
  s = add mo.win_z id
  call mo_set s 0
  play win_open now id
endfn

; a panel: already whole, it slides in from where it starts
fn win_slid id:i64 x:i64 y:i64 w:i64 h:i64
  now = call mo_clock
  call win_born id x y w h
  s = add mo.win_oy id
  call mo_set s 0
  s = add mo.win_a id
  call mo_set s 255
endfn

; per frame: make the drawn rectangle chase the real one, as a nearly critically damped spring (stiffness 260, damping 32: snaps and
; maximise settle with no wobble, and a change of mind keeps the velocity). While the pointer holds the window it follows exactly.
fn win_follow id:i64 x:i64 y:i64 w:i64 h:i64 held:i64
  now = call mo_clock
  s = add mo.win_x id
  if eq held 1
    call mo_set s x
    s = add mo.win_y id
    call mo_set s y
    s = add mo.win_w id
    call mo_set s w
    s = add mo.win_h id
    call mo_set s h
    ret
  end
  call mo_follow s x 260 32 now
  s = add mo.win_y id
  call mo_follow s y 260 32 now
  s = add mo.win_w id
  call mo_follow s w 260 32 now
  s = add mo.win_h id
  call mo_follow s h 260 32 now
endfn

; ---------------------------------------------------------------- whole-frame cross-fade
static XOLD 8294400

fn xfade_init
  set scr_a 256
endfn

; keep the frame that is on screen now (the next frames fade from it to whatever is drawn)
fn xfade_keep
  gpu = call gq_on
  if ne gpu 0
    call gq_set 12 1
    call mo_set mo.scr_a 0
    ret
  end
  fb = static FB
  old = static XOLD
  m = mul SW SH
  m = shr m 1
  for i 0 m
    v = ld64 fb i
    st64 old i v
  end
  ; a fade from this frame is another one than the last
  n = call rps 10
  n = add n 1
  call rps_set 10 n
  call mo_set mo.scr_a 0
endfn

fn xfade_start
  call xfade_keep
  now = call mo_clock
  play screen_cross now
endfn

; start the fade clock now (boot: only once the first blended frame is ready, so slow drawing cannot eat the fade)
static XFT 8
fn xfade_arm
  now = call mo_clock
  c = static XFT
  st64 c 0 now
  play screen_cross now
endfn

; the second frame of that fade: one whole round of this machine has passed since it was armed. Where a round takes long, the
; fade is stretched to six of them and begins again from here, so that a slow machine still shows several frames of it. (Timing
; only the step that shows a frame, as before, left out the drawing: on an emulator the fade was over after its first frame.)
fn xfade_pace
  c = static XFT
  t0 = ld64 c 0
  now = call mo_clock
  dt = sub now t0
  if gt dt 30
    dt = mul dt 6
    dt = call clamp dt 340 1200
    call xfade_retime dt
  end
endfn

; stretch the running fade to dur ms, from the start (a machine that needs 400 ms per frame still shows several frames of it)
fn xfade_retime dur:i64
  now = call mo_clock
  call mo_set mo.scr_a 0
  call mo_tween mo.scr_a 16777216 dur 18 now 0
endfn

fn xfade_alpha -> i64
  a = call mo_px mo.scr_a
  ret a
endfn

; 1 while a cross-fade is still running
fn xfade_busy -> i64
  a = call xfade_alpha
  r = 0
  if lt a 256
    r = 1
  end
  ret r
endfn

; the same for the clip alone
fn xfade_cpu a:i64
  fb = static FB
  old = static XOLD
  c = static CLP
  x0 = ld64 c 0
  n = ld64 c 2
  n = sub n x0
  y0 = ld64 c 1
  y1 = ld64 c 3
  w = call gget G_W
  for y y0 y1
    row = mul y w
    row = add row x0
    for i 0 n
      k = add row i
      o = ld32 old k
      v = ld32 fb k
      v = call blend2 o v a
      st32 fb k v
    end
  end
endfn

; blend the kept frame into the finished new frame (the shell redraws every frame, so doing it in place is safe)
fn xfade_apply
  a = call xfade_alpha
  if ge a 256
    ret
  end
  gpu = call gq_on
  if ne gpu 0
    call gq_set 20 a
    ret
  end
  note = call rp_on
  if ne note 0
    w = call gget G_W
    h = call gget G_H
    k = call rp_new OP_FADE 0 0 w h
    call rp_arg k 0 a
    n = call rps 10
    call rp_arg k 1 n
    call rp_seal k 2
    ret
  end
  fb = static FB
  old = static XOLD
  m = mul SW SH
  m = shr m 1
  for i 0 m
    o = ld64 old i
    n = ld64 fb i
    v = call blend2 o n a
    st64 fb i v
  end
endfn
