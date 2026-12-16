; ---------------------------------------------------------------- NeBoot look: cherry red, white texture, liquid glass
; Pure drawing on top of lib/fx.p (the dP renderer). Nothing here touches hardware.
const S_SCR 0
const S_T 1
const S_SEL 2
const S_ERR 3
const S_SHAKE 4
const S_DONE 5
const S_BUSY 6
const S_ACT 7
const S_TMR 8
const S_C1 9
const S_C2 10
const S_C3 11
const S_C4 12
const S_TL 13
const S_TN 14
const SC_LOCK 0
const SC_SET1 1
const SC_SET2 2
const SC_ENC 3
const SC_MENU 4
const SC_TERM 5
const SC_BED 6
const SC_NEOS 7
const SC_OFF 8
const SC_NODISK 9
const SC_WORK 10
static ST 1024
static SCN 3145728
static PW2 64
static TIN 64
static TL 1536
static TP 128
const CHERRY 0xc8102e
const DEEP 0x5a0516

fn sget k:i64 -> i64
  s = static ST
  r = ld64 s k
  ret r
endfn

fn sset k:i64 v:i64
  s = static ST
  st64 s k v
endfn

; draw text k left aligned at x,y with a soft dark shadow under it
fn say x:i64 y:i64 k:i64 sc:i64 col:i64
  fb = static FB
  b = static TXT
  n = call text k
  s = slice b 0 n
  d = div sc 3
  d = add d 1
  call fxset FX_SCALE sc
  call fxset FX_INK 0x3a0410
  xs = add x d
  ys = add y d
  call fx_text fb xs ys s
  call fxset FX_INK col
  call fx_text fb x y s
endfn

fn sayc cx:i64 y:i64 k:i64 sc:i64 col:i64
  fb = static FB
  b = static TXT
  n = call text k
  w = mul n 6
  w = mul w sc
  w = shr w 1
  x = sub cx w
  call say x y k sc col
endfn

fn say_buf x:i64 y:i64 s:buf sc:i64 col:i64
  fb = static FB
  call fxset FX_SCALE sc
  call fxset FX_INK col
  call fx_text fb x y s
endfn

fn disc cx:i64 cy:i64 r:i64 col:i64 a:i64
  fb = static FB
  x = sub cx r
  y = sub cy r
  d = mul r 2
  call fx_rect x y d d r
  call fx_fill fb col a
endfn

fn rrect x:i64 y:i64 w:i64 h:i64 r:i64 ca:i64
  fb = static FB
  col = and ca 0xffffff
  a = shr ca 24
  call fx_rect x y w h r
  call fx_fill fb col a
endfn

; material state for the next glass panel: kind, tint, alpha, blur, passes
fn mat kind:i64 tint:i64 alpha:i64 blur:i64 passes:i64
  call fxset FX_TINT tint
  call fxset FX_ALPHA alpha
  call fxset FX_BLUR blur
  call fxset FX_PASSES passes
  call fxset FX_KIND kind
endfn

fn glass x:i64 y:i64 w:i64 h:i64 rad:i64
  fb = static FB
  call fx_rect x y w h rad
  call fx_shadow fb 14 26 120
  call fxset FX_RAD rad
  call fx_panel fb x y w h
endfn

; ---------------------------------------------------------------- wallpaper: cherry red with white texture, rendered once into BASE
fn texture fb:buf
  v = static FXV
  W = ld64 v FX_W
  H = ld64 v FX_H
  t = 11
  for py 0 H
    row = mul py W
    yy = shr py 1
    p = mul yy 3
    k = mul t 5
    p = add p k
    p = call fx_sin p
    for px 0 W
      xx = shr px 1
      l = call caustic xx yy p t
      i = add row px
      c = ld32 fb i
      if gt l 0
        c = call addcol c 0xffe8ee l
      end
      ; fine paper grain
      n = call hash px py
      n = and n 7
      n = sub n 3
      c = call addsat c n
      st32 fb i c
    end
  end
endfn

fn draw_base fb:buf
  call fx_init SW SH
  call fx_font
  call fx_wall fb 0x4a0414 0xd0122f
  call fxset FX_ALPHA 210
  call fx_glow fb 150 110 560 0xff5a74
  call fxset FX_ALPHA 190
  call fx_glow fb 930 700 620 0xff2848
  call fxset FX_ALPHA 140
  call fx_glow fb 860 90 330 0xffffff
  call fxset FX_ALPHA 120
  call fx_glow fb 120 720 360 0xffc4ce
  call fxset FX_LIGHT 120
  call texture fb
endfn

fn copy_frame dst:buf src:buf
  m = mul SW SH
  for i 0 m
    c = ld32 src i
    st32 dst i c
  end
endfn

; a liquid-glass lens drifting across the wallpaper
; a liquid-glass lens resting on the wallpaper (static: it lives in the cached scene)
fn orb x:i64 y:i64 r:i64
  fb = static FB
  x = sub x r
  y = sub y r
  d = mul r 2
  call fx_rect x y d d r
  call fx_shadow fb 10 18 70
  call fxset FX_STR 900
  call fxset FX_TINT 0xffffff
  call fxset FX_ALPHA 16
  call fxset FX_BLUR 2
  call fxset FX_PASSES 1
  call fxset FX_RAD r
  call fxset FX_KIND KIND_LIQUID
  call fx_panel fb x y d d
endfn

; ---------------------------------------------------------------- lock badge: white ring shackle and body on a cherry disc
fn lock_icon cx:i64 cy:i64 open:i64
  fb = static FB
  call disc cx cy 52 0xffffff 40
  call disc cx cy 46 0xb80d28 255
  ; shackle
  sy = sub cy 30
  sx = sub cx 15
  call rrect sx sy 30 36 15 0xffffffff
  sx = sub cx 8
  sy = sub cy 23
  call rrect sx sy 16 30 8 0xffb80d28
  ; body
  bx = sub cx 21
  by = sub cy 4
  call rrect bx by 42 32 9 0xffffffff
  call disc cx cy 4 0xb80d28 255
  by = add cy 4
  bx = sub cx 2
  call rrect bx by 4 12 2 0xffb80d28
endfn

; ---------------------------------------------------------------- password field: frosted pill with dots and a blinking caret
; password field, cheap enough to redraw on every key: frosted pill, dots and a blinking caret
fn field x:i64 y:i64 w:i64 n:i64 ph:i64
  fb = static FB
  call rrect x y w 64 32 0x46ffffff
  x1 = add x 2
  y1 = add y 2
  w1 = sub w 4
  call rrect x1 y1 w1 60 30 0x1eb80d28
  y2 = add y 3
  w2 = sub w 40
  x2 = add x 20
  call rrect x2 y2 w2 2 1 0x50ffffff
  cy = add y 32
  cx = add x 36
  for i 0 n
    call disc cx cy 8 0xffffff 255
    cx = add cx 24
  end
  if eq ph 0
    cx = sub cx 6
    cy = sub cy 18
    call rrect cx cy 3 36 1 0xffffffff
  end
endfn

fn pwbar x:i64 y:i64 w:i64 pct:i64
  fb = static FB
  call rrect x y w 14 7 0x28ffffff
  v = mul w pct
  v = div v 100
  if gt v 14
    call rrect x y v 14 7 0xffffffff
  end
endfn

fn shake_x t:i64 -> i64
  s = call sget S_SHAKE
  if le s 0
    ret 0
  end
  a = mul s 90
  x = call fx_sin a
  x = mul x s
  x = sar x 9
  ret x
endfn

fn put_num x:i64 y:i64 n:i64 sc:i64 col:i64
  fb = static FB
  b = static TP
  d = 0
  if ge n 100
    q = div n 100
    q = add q 48
    st8 b d q
    d = add d 1
  end
  if ge n 10
    q = div n 10
    q = urem q 10
    q = add q 48
    st8 b d q
    d = add d 1
  end
  q = urem n 10
  q = add q 48
  st8 b d q
  d = add d 1
  st8 b d 37
  d = add d 1
  s = slice b 0 d
  call say_buf x y s sc col
endfn

fn foot k:i64
  fb = static FB
  call sayc 512 724 k 2 0xffd9e0
endfn

; ---------------------------------------------------------------- screens
fn pw_static first:i64
  fb = static FB
  call mat KIND_LIQUID 0xffd9e0 78 8 3
  call glass 152 190 720 380 36
  call lock_icon 512 190 0
  call sayc 512 262 T_NESECURE 5 0xffffff
  if eq first 0
    call sayc 512 322 T_TYPEPW 3 0xffffff
  end
  if eq first 1
    call sayc 512 322 T_SETPW 3 0xffffff
    call sayc 512 360 T_SETSUB 2 0xffe6ea
  end
  if eq first 2
    call sayc 512 322 T_CONFIRM 3 0xffffff
    call sayc 512 360 T_SETSUB 2 0xffe6ea
  end
  call sayc 512 520 T_PQ 2 0xffd0d8
  call foot T_HINT_PW
endfn

; dynamic part: rectangle 200,386 .. 824,506
fn pw_dyn n:i64 ph:i64
  fb = static FB
  sh = call shake_x 0
  fx = add 252 sh
  call field fx 400 520 n ph
  e = call sget S_ERR
  if ne e 0
    e = sub e 1
    call sayc 512 482 e 2 0xffffff
  end
endfn

fn scr_work k:i64
  fb = static FB
  call mat KIND_LIQUID 0xffd9e0 78 8 3
  call glass 252 270 520 220 36
  call lock_icon 512 270 0
  call sayc 512 346 k 3 0xffffff
  call pwbar 312 420 400 62
  call sayc 512 452 T_PQ 2 0xffd0d8
endfn

fn enc_static
  fb = static FB
  call mat KIND_LIQUID 0xffd9e0 78 8 3
  call glass 212 230 600 300 36
  call lock_icon 512 230 0
  call sayc 512 306 T_ENCRYPTING 4 0xffffff
  call sayc 512 352 T_ENCSUB 2 0xffe6ea
  call sayc 512 480 T_PQ 2 0xffd0d8
endfn

; dynamic: rectangle 262,392 .. 762,462
fn enc_dyn pct:i64
  call pwbar 272 400 480 pct
  call put_num 484 430 pct 3 0xffffff
endfn

fn menu_row i:i64 sel:i64 nm:i64 sb:i64
  fb = static FB
  y = mul i 96
  y = add y 250
  tc = 0
  if eq i sel
    call fx_rect 262 y 500 82 41
    call fx_shadow fb 8 16 90
    call fxset FX_STR 380
    call fxset FX_TINT 0xffffff
    call fxset FX_ALPHA 96
    call fxset FX_BLUR 3
    call fxset FX_PASSES 2
    call fxset FX_RAD 41
    call fxset FX_KIND KIND_LIQUID
    call fx_panel fb 262 y 500 82
    call rrect 262 y 500 82 41 0x16ffffff
    tc = 0xffffff
  else
    call rrect 262 y 500 82 41 0x465a0516
    tc = 0xffd9e0
  end
  y2 = add y 14
  call say 312 y2 nm 4 tc
  y2 = add y 54
  call say 314 y2 sb 2 0xffe0e6
  ; selection mark
  if eq i sel
    my = add y 41
    call disc 722 my 9 0xffffff 255
  end
endfn

fn scr_menu sel:i64
  fb = static FB
  call mat KIND_LIQUID 0xffd9e0 72 8 3
  call glass 212 130 600 500 44
  call sayc 512 164 T_NEBOOT 6 0xffffff
  call sayc 512 222 T_UNLOCKED 2 0xffd0d8
  call menu_row 0 sel T_O_NEOS T_O_NEOS2
  call menu_row 1 sel T_O_BED T_O_BED2
  call menu_row 2 sel T_O_TERM T_O_TERM2
  call menu_row 3 sel T_O_EXIT T_O_EXIT2
  call foot T_HINT_MENU
endfn

fn scr_msg k1:i64 k2:i64
  fb = static FB
  call mat KIND_LIQUID 0xffd9e0 78 8 3
  call glass 232 250 560 260 36
  call lock_icon 512 250 0
  call sayc 512 330 k1 4 0xffffff
  call sayc 512 390 k2 2 0xffe0e6
endfn

fn neos_static
  fb = static FB
  call mat KIND_LIQUID 0xffd9e0 72 8 3
  call glass 212 210 600 340 44
  call sayc 512 262 T_O_NEOS 12 0xffffff
  call sayc 512 384 T_STARTING 3 0xffffff
  call sayc 512 472 T_HANDOFF 2 0xffd9e0
  call foot T_HINT_ESC
endfn

; dynamic: rectangle 302,430 .. 722,460
fn neos_dyn pct:i64
  call pwbar 312 440 400 pct
endfn

fn bed_row i:i64 k:i64 ok:i64
  fb = static FB
  y = mul i 62
  y = add y 300
  call rrect 252 y 520 50 25 0x505a0516
  y2 = add y 15
  call say 290 y2 k 3 0xffffff
  if eq ok 1
    y3 = add y 8
    call rrect 664 y3 90 34 17 0xffffffff
    y3 = add y 17
    call sayc 709 y3 T_OK 2 0xc8102e
  else
    y3 = add y 8
    call rrect 654 y3 106 34 17 0xff2a0208
    y3 = add y 17
    call sayc 707 y3 T_FAIL 2 0xffffff
  end
endfn

fn scr_bed
  fb = static FB
  call mat KIND_LIQUID 0xffd9e0 72 8 3
  call glass 192 120 640 520 44
  call sayc 512 150 T_BEDROCK 6 0xffffff
  call rrect 442 214 140 34 17 0xffffffff
  call sayc 512 224 T_BEDRO 2 0xc8102e
  call sayc 512 262 T_BEDSUB 2 0xffd0d8
  call foot T_HINT_ESC
endfn

fn term_static
  fb = static FB
  call mat KIND_BLUR 0x2a0208 150 8 3
  call glass 92 90 840 588 30
  call disc 130 126 8 0xff5f57 255
  call disc 156 126 8 0xfebc2e 255
  call disc 182 126 8 0x28c840 255
  call sayc 512 118 T_TERMT 2 0xffd9e0
  call rrect 120 150 784 2 1 0x3cffffff
  call foot T_HINT_ESC
endfn

; dynamic: rectangle 116,158 .. 908,600
fn term_dyn ph:i64
  fb = static FB
  tl = static TL
  for i 0 15
    ln = mul i 64
    n = 0
    for j 0 63
      q = add ln j
      c = ld8 tl q
      if eq c 0
        break
      end
      n = add n 1
    end
    if gt n 0
      s = slice tl ln n
      y = mul i 24
      y = add y 166
      call say_buf 124 y s 2 0xffe9ee
    end
  end
  tp = static TP
  tx = static TXT
  n0 = call text T_PROMPT
  for i 0 6
    c = ld8 tx i
    st8 tp i c
  end
  ti = static TIN
  n = 6
  for i 0 40
    c = ld8 ti i
    if eq c 0
      break
    end
    st8 tp n c
    n = add n 1
  end
  if eq ph 0
    st8 tp n 124
    n = add n 1
  end
  s = slice tp 0 n
  py = call sget S_TL
  py = mul py 24
  py = add py 166
  call say_buf 124 py s 2 0xffffff
endfn


; restore a rectangle of FB from the cached scene
fn restore x:i64 y:i64 w:i64 h:i64
  dst = static FB
  src = static SCN
  for j 0 h
    yy = add y j
    row = mul yy SW
    row = add row x
    for i 0 w
      k = add row i
      c = ld32 src k
      st32 dst k c
    end
  end
endfn
