; ui.p: the NeOS shell: setup, login, desktop (top bar, taskbar, Start fused with Spotlight), windows.
; Design language: "lava lamp liquid": warm white, crimson glass, thick refracting liquid glass.
; Needs lib/fx.p (from P-Type), text.p and wm.p before it.
static NB 64
static TT 128

fn material tint:i64 alpha:i64 blur:i64 passes:i64 rad:i64
  call fxset FX_TINT tint
  call fxset FX_ALPHA alpha
  call fxset FX_BLUR blur
  call fxset FX_PASSES passes
  call fxset FX_RAD rad
endfn

fn ink col:i64 sc:i64
  call fxset FX_INK col
  call fxset FX_SCALE sc
endfn

fn say fb:buf x:i64 y:i64 k:i64
  b = static TXT
  n = call text k
  s = slice b 0 n
  call fx_text fb x y s
endfn

; centred text number k at row y
fn say_c fb:buf cx:i64 y:i64 k:i64 sc:i64
  b = static TXT
  n = call text k
  s = slice b 0 n
  w = mul n 6
  w = mul w sc
  w = shr w 1
  x = sub cx w
  call fx_text fb x y s
endfn

; fill style for flat and disc: corner radius, colour, opacity 0..256
fn sty r:i64 col:i64 a:i64
  call gset G_SR r
  call gset G_SC col
  call gset G_SA a
endfn

fn disc fb:buf cx:i64 cy:i64 r:i64
  x = sub cx r
  y = sub cy r
  d = mul r 2
  col = call gget G_SC
  a = call gget G_SA
  call fx_rect x y d d r
  call fx_fill fb col a
endfn

fn flat fb:buf x:i64 y:i64 w:i64 h:i64
  r = call gget G_SR
  col = call gget G_SC
  a = call gget G_SA
  call fx_rect x y w h r
  call fx_fill fb col a
endfn

; ---------------------------------------------------------------- wallpaper: lava lamp liquid
fn wallpaper fb:buf t:i64
  call fx_wall fb 0xfaf3f3 0xecd0d4
  call fxset FX_ALPHA 150
  call fx_glow fb 220 560 520 0xd8283c
  call fxset FX_ALPHA 120
  call fx_glow fb 1020 150 440 0xff6b7d
  call fxset FX_ALPHA 90
  call fx_glow fb 700 420 360 0xb3122a
  call fxset FX_SCALE 2
  call fxset FX_LIGHT 12
  call fx_caustic fb 0 0 SW SH
endfn

; the infinity mark: two crimson glass rings that touch in the middle
fn logo fb:buf cx:i64 cy:i64 s:i64
  rr = mul s 2
  l = sub cx s
  rgt = add cx s
  call sty 0 0xd8283c 256
  call disc fb l cy rr
  call disc fb rgt cy rr
  call sty 0 0xffffff 235
  ri = mul s 11
  ri = udiv ri 8
  call disc fb l cy ri
  call disc fb rgt cy ri
  call sty 0 0xff8a99 120
  rc = udiv rr 2
  call disc fb cx cy rc
endfn

; ---------------------------------------------------------------- setup and login
fn dots fb:buf cx:i64 y:i64 n:i64
  w = mul n 22
  w = shr w 1
  x0 = sub cx w
  for i 0 n
    x = mul i 22
    x = add x x0
    call sty 0 0x3a0f18 256
    call disc fb x y 6
  end
endfn

fn card fb:buf
  W = call gget G_W
  H = call gget G_H
  x = sub W 520
  x = shr x 1
  y = sub H 380
  y = shr y 1
  call fx_rect x y 520 380 36
  call fx_shadow fb 14 30 110
  call fxset FX_STR 380
  call material 0xffffff 215 16 3 36
  call fxset FX_KIND KIND_FROST
  call fx_panel fb x y 520 380
endfn

fn field fb:buf cx:i64 y:i64
  x = sub cx 190
  call sty 24 0xffffff 190
  call flat fb x y 380 48
endfn

fn button fb:buf cx:i64 y:i64 k:i64
  x = sub cx 100
  call sty 23 0xd8283c 235
  call flat fb x y 200 46
  call ink 0xffffff 2
  ty = add y 16
  call say_c fb cx ty k 2
endfn

fn draw_setup fb:buf
  W = call gget G_W
  H = call gget G_H
  cx = shr W 1
  cy = shr H 1
  call card fb
  st = call gget G_STEP
  y0 = sub cy 150
  yl = add y0 40
  call logo fb cx yl 22
  ys = add y0 100
  call ink 0x2a0a12 4
  if eq st 0
    call say_c fb cx ys T_WELCOME 4
    y2 = add ys 60
    call ink 0x6b3a44 2
    call say_c fb cx y2 T_WEL2 2
    yb = add cy 110
    call button fb cx yb T_CONT
  end
  if eq st 1
    call say_c fb cx ys T_NAMEQ 4
    yf = add ys 70
    call field fb cx yf
    n = call gget G_NAMELEN
    ty = add yf 16
    call ink 0x2a0a12 2
    if eq n 0
      call ink 0x9a7a82 2
      call say_c fb cx ty T_NAME_DEF 2
    else
      b = static NB
      s = slice b 0 n
      w = mul n 12
      w = shr w 1
      x = sub cx w
      call fx_text fb x ty s
    end
    yb = add cy 110
    call button fb cx yb T_CONT
  end
  if eq st 2
    call say_c fb cx ys T_PWQ 4
    y2 = add ys 52
    call ink 0x6b3a44 2
    call say_c fb cx y2 T_PW2 2
    yf = add ys 90
    call field fb cx yf
    n = call gget G_PWLEN
    yd = add yf 24
    call dots fb cx yd n
    yb = add cy 110
    call button fb cx yb T_CONT
  end
  if eq st 3
    call say_c fb cx ys T_DONE 4
    y2 = add ys 60
    call ink 0x6b3a44 2
    call say_c fb cx y2 T_DONE2 2
    yb = add cy 110
    call button fb cx yb T_CONT
  end
endfn

fn draw_login fb:buf
  W = call gget G_W
  H = call gget G_H
  cx = shr W 1
  cy = shr H 1
  call card fb
  y0 = sub cy 150
  ya = add y0 70
  call sty 0 0xd8283c 255
  call disc fb cx ya 44
  call sty 0 0xff8a99 255
  call disc fb cx ya 40
  call ink 0xffffff 6
  ty = sub ya 18
  call say_c fb cx ty T_X 1
  ys = add y0 150
  call ink 0x2a0a12 4
  call say_c fb cx ys T_LOGIN_T 4
  yf = add ys 70
  call field fb cx yf
  n = call gget G_PWLEN
  yd = add yf 24
  call dots fb cx yd n
  bad = call gget G_BAD
  yh = add yf 66
  if ne bad 0
    call ink 0xb3122a 2
    call say_c fb cx yh T_LOGIN_BAD 2
  else
    call ink 0x6b3a44 2
    call say_c fb cx yh T_LOGIN_H 2
  end
endfn

; ---------------------------------------------------------------- apps
fn app_col a:i64 -> i64
  c = 0xd8283c
  if eq a 1
    c = 0xe8913a
  end
  if eq a 2
    c = 0x2f7bd8
  end
  if eq a 3
    c = 0x2a2530
  end
  if eq a 4
    c = 0x7a7f8c
  end
  if eq a 5
    c = 0xe6c34a
  end
  if eq a 6
    c = 0x9a4fe0
  end
  ret c
endfn

fn icon fb:buf x:i64 y:i64 s:i64 a:i64
  c = call app_col a
  r = shr s 2
  call sty r c 255
  call flat fb x y s s
  call sty r 0xffffff 40
  call flat fb x y s s
  call ink 0xffffff 3
  k = add T_APP0 a
  b = static TXT
  n = call text k
  ch = ld8 b 0
  tt = static TT
  st8 tt 0 ch
  sl = slice tt 0 1
  tx = shr s 1
  tx = add tx x
  tx = sub tx 8
  ty = shr s 1
  ty = add ty y
  ty = sub ty 10
  call fx_text fb tx ty sl
endfn

; terminal: dark glass body, a prompt, and a graphic file listing (icon, name, size bar)
fn draw_terminal fb:buf x:i64 y:i64
  id = call gget G_SEL
  w = call wget id W_W
  h = call wget id W_H
  bx = add x 8
  by = add y TITLEH
  bw = sub w 16
  bh = sub h TITLEH
  bh = sub bh 8
  call sty 10 0x1b1218 238
  call flat fb bx by bw bh
  tx = add x 22
  ty = add y 50
  call ink 0xff8a99 2
  call say fb tx ty T_TERM1
  ty = add ty 28
  call ink 0xf4e8ea 2
  call say fb tx ty T_TERM2
  ty = add ty 36
  for i 0 4
    ry = mul i 34
    ry = add ry ty
    c = call app_col i
    call sty 6 c 255
    call flat fb tx ry 22 22
    k = add T_FILES1 i
    nx = add tx 34
    call ink 0xf4e8ea 2
    ry2 = add ry 4
    call say fb nx ry2 k
    bl = mul i 40
    bl = add bl 60
    bxx = add nx 200
    call sty 4 0xd8283c 200
    call flat fb bxx ry2 bl 12
  end
  ty = add ty 150
  call ink 0xff8a99 2
  call say fb tx ty T_TERM1
endfn

fn draw_app fb:buf x:i64 y:i64 a:i64
  bx = add x 24
  by = add y 60
  call ink 0x2a0a12 2
  if eq a 0
    call say fb bx by T_GS1
    by = add by 32
    call say fb bx by T_GS2
    by = add by 32
    call say fb bx by T_GS3
    by = add by 32
    call say fb bx by T_GS4
    by = add by 32
    call say fb bx by T_GS5
  end
  if eq a 1
    call say fb bx by T_FILES1
    by = add by 32
    call say fb bx by T_FILES2
    by = add by 32
    call say fb bx by T_FILES3
    by = add by 32
    call say fb bx by T_FILES4
  end
  if eq a 2
    call say fb bx by T_BROW1
  end
  if eq a 3
    call draw_terminal fb x y
  end
  if eq a 4
    call say fb bx by T_SET1
    by = add by 32
    call say fb bx by T_SET2
    by = add by 32
    call say fb bx by T_SET3
    by = add by 32
    call say fb bx by T_SET4
  end
  if eq a 5
    call say fb bx by T_NOTE1
  end
  if eq a 6
    call say fb bx by T_VEGA1
  end
endfn

fn draw_window fb:buf id:i64
  x = call wget id W_X
  y = call wget id W_Y
  w = call wget id W_W
  h = call wget id W_H
  a = call wget id W_APP
  f = call gget G_FOCUS
  call fx_rect x y w h 14
  sh = 70
  if eq f id
    sh = 130
  end
  call fx_shadow fb 8 20 sh
  al = 150
  if eq f id
    al = 205
  end
  call fxset FX_STR 300
  call material 0xffffff al 14 2 14
  call fxset FX_KIND KIND_FROST
  call fx_panel fb x y w h
  ; title
  call ink 0x2a0a12 2
  tx = add x 16
  ty = add y 11
  k = add T_APP0 a
  call say fb tx ty k
  ; buttons: minimise, maximise, close
  bx = add x w
  bx = sub bx 46
  by = add y 8
  call ink 0x2a0a12 2
  cx = add bx 16
  call say fb cx by T_X
  mx = sub bx 46
  mxx = add mx 17
  myy = add y 13
  call sty 2 0x2a0a12 230
  call flat fb mxx myy 12 12
  mxi = add mxx 2
  myi = add myy 2
  call sty 1 0xf7eef0 255
  call flat fb mxi myi 8 8
  nx = sub mx 46
  nxx = add nx 16
  nyy = add y 22
  call sty 1 0x2a0a12 230
  call flat fb nxx nyy 14 2
  call gset G_SEL id
  call draw_app fb x y a
  ; resize grip
  gx = add x w
  gx = sub gx 12
  gy = add y h
  gy = sub gy 12
  call sty 3 0xd8283c 120
  call flat fb gx gy 8 8
endfn

fn draw_windows fb:buf
  ; paint in z order: repeatedly pick the lowest z above the last painted
  last = 0
  loop
    best = 0
    bz = 1000000000
    for i 1 WMAXW
      u = call wget i W_USED
      m = call wget i W_MIN
      if ne u 0
        if eq m 0
          z = call wget i W_Z
          if gt z last
            if lt z bz
              bz = z
              best = i
            end
          end
        end
      end
    end
    if eq best 0
      break
    end
    call draw_window fb best
    last = bz
  end
endfn

; ---------------------------------------------------------------- top bar (macOS-style)
fn draw_topbar fb:buf
  W = call gget G_W
  call fx_rect 0 0 W TOPH 0
  call fxset FX_STR 200
  call material 0xffffff 130 12 2 0
  call fxset FX_KIND KIND_FROST
  call fx_panel fb 0 0 W TOPH
  call logo fb 28 14 3
  call ink 0x2a0a12 2
  f = call gget G_FOCUS
  x = 58
  if ne f 0
    a = call wget f W_APP
    k = add T_APP0 a
    call say fb x 7 k
    nn = call text k
    nn = mul nn 12
    x = add x nn
    x = add x 30
  else
    call say fb x 7 T_NEOS
    x = add x 80
  end
  call say fb x 7 T_FILE
  x = add x 60
  call say fb x 7 T_EDIT
  x = add x 60
  call say fb x 7 T_VIEW
  x = add x 70
  call say fb x 7 T_WINDOW
  x = add x 100
  call say fb x 7 T_HELP
  cx = sub W 90
  call say fb cx 7 T_CLOCK
  ; connectivity (wifi bars) and battery
  wx = sub W 200
  call sty 1 0x2a0a12 230
  for i 0 4
    bh = mul i 3
    bh = add bh 4
    by = sub 21 bh
    bxx = mul i 6
    bxx = add bxx wx
    call flat fb bxx by 4 bh
  end
  bx = sub W 150
  bxs = add bx 1
  call sty 3 0x2a0a12 230
  call flat fb bx 8 28 13
  call sty 2 0xf7eef0 255
  call flat fb bxs 9 26 11
  call sty 2 0x3fbf6a 255
  call flat fb bxs 9 20 11
  call sty 1 0x2a0a12 230
  bt = add bx 28
  call flat fb bt 12 2 5
endfn

; ---------------------------------------------------------------- taskbar and Start fused with Spotlight
const TB_X0 430
const TB_ITEM 56

fn draw_taskbar fb:buf
  W = call gget G_W
  H = call gget G_H
  x0 = sub W 420
  x0 = shr x0 1
  y0 = sub H 64
  call fx_rect x0 y0 420 56 28
  call fx_shadow fb 8 18 110
  call fxset FX_STR 520
  call material 0xffffff 26 3 2 28
  call fxset FX_KIND KIND_LIQUID
  call fx_panel fb x0 y0 420 56
  ; start button
  sx = add x0 20
  sy = add y0 28
  call logo fb sx sy 5
  for a 1 7
    ix = mul a TB_ITEM
    ix = add ix x0
    ix = add ix 8
    iy = add y0 8
    call icon fb ix iy 40 a
    id = call wm_find a
    if ne id 0
      dx = add ix 20
      dy = add y0 51
      call sty 0 0xd8283c 255
      call disc fb dx dy 2
    end
  end
endfn

fn app_matches a:i64 ql:i64 -> i64
  if eq ql 0
    ret 1
  end
  k = add T_APP0 a
  b = static TXT
  n = call text k
  q = static QB
  if lt n ql
    ret 0
  end
  for i 0 ql
    c = ld8 b i
    d = ld8 q i
    if ge c 65
      if le c 90
        c = add c 32
      end
    end
    if ge d 65
      if le d 90
        d = add d 32
      end
    end
    if ne c d
      ret 0
    end
  end
  ret 1
endfn

const SP_W 640
const SP_H 500

fn sp_x -> i64
  W = call gget G_W
  x = sub W SP_W
  x = shr x 1
  ret x
endfn

fn sp_y -> i64
  H = call gget G_H
  y = sub H TASKBAND
  y = sub y SP_H
  ret y
endfn

fn draw_start fb:buf
  x = call sp_x
  y = call sp_y
  call fx_rect x y SP_W SP_H 32
  call fx_shadow fb 16 34 120
  call fxset FX_STR 420
  call material 0xffffff 70 18 3 32
  call fxset FX_KIND KIND_LIQUID
  call fx_panel fb x y SP_W SP_H
  fx = add x 24
  fy = add y 24
  call sty 22 0xffffff 215
  call flat fb fx fy 592 44
  ql = call gget G_QLEN
  ty = add y 38
  tx = add x 48
  if eq ql 0
    call ink 0x9a7a82 2
    call say fb tx ty T_SEARCH
  else
    call ink 0x2a0a12 2
    q = static QB
    s = slice q 0 ql
    call fx_text fb tx ty s
  end
  call ink 0x6b3a44 2
  ly = add y 92
  lx = add x 32
  if eq ql 0
    call say fb lx ly T_PINNED
  else
    call say fb lx ly T_RESULTS
  end
  ry = add y 124
  n = 0
  for a 1 7
    m = call app_matches a ql
    if ne m 0
      if eq ql 0
        c = urem n 3
        r = udiv n 3
        ix = mul c 190
        ix = add ix lx
        iy = mul r 120
        iy = add iy ry
        call icon fb ix iy 56 a
        call ink 0x2a0a12 2
        k = add T_APP0 a
        lx2 = add ix 62
        ly2 = add iy 20
        call say fb lx2 ly2 k
      else
        iy = mul n 66
        iy = add iy ry
        call icon fb lx iy 48 a
        call ink 0x2a0a12 2
        k = add T_APP0 a
        lx2 = add lx 64
        ly2 = add iy 16
        call say fb lx2 ly2 k
        if eq n 0
          call sty 14 0xd8283c 40
          call flat fb lx iy 592 48
        end
      end
      n = add n 1
    end
  end
endfn

; ---------------------------------------------------------------- snap preview and cursor
fn draw_preview fb:buf
  p = call gget G_PREVIEW
  if eq p 0
    ret
  end
  W = call gget G_W
  ay = call wa_y
  ah = call wa_h
  hw = shr W 1
  hh = shr ah 1
  x = 8
  y = add ay 8
  w = sub W 16
  h = sub ah 16
  if eq p M_LEFT
    w = sub hw 12
  end
  if eq p M_RIGHT
    x = add hw 4
    w = sub hw 12
  end
  if eq p M_TL
    w = sub hw 12
    h = sub hh 12
  end
  if eq p M_TR
    x = add hw 4
    w = sub hw 12
    h = sub hh 12
  end
  if eq p M_BL
    w = sub hw 12
    y = add ay hh
    y = add y 4
    h = sub hh 12
  end
  if eq p M_BR
    x = add hw 4
    w = sub hw 12
    y = add ay hh
    y = add y 4
    h = sub hh 12
  end
  call sty 18 0xd8283c 70
  call flat fb x y w h
endfn

fn draw_cursor fb:buf
  x = call gget G_MX
  y = call gget G_MY
  call sty 0 0xffffff 255
  call disc fb x y 7
  call sty 0 0x2a0a12 255
  call disc fb x y 4
endfn

; ---------------------------------------------------------------- the frame
fn shell_draw fb:buf
  W = call gget G_W
  H = call gget G_H
  call fx_init W H
  t = call gget G_TICK
  call fxset FX_T t
  call wallpaper fb t
  st = call gget G_STAGE
  if eq st ST_SETUP
    call draw_setup fb
  end
  if eq st ST_LOGIN
    call draw_login fb
  end
  if eq st ST_DESK
    call draw_windows fb
    call draw_preview fb
    call draw_topbar fb
    call draw_taskbar fb
    s = call gget G_START
    if ne s 0
      call draw_start fb
    end
  end
  call draw_cursor fb
endfn
