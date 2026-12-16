; ui.p: the NeOS shell: setup, login, desktop (top bar, taskbar, Start fused with Spotlight), windows.
; Design language: "lava lamp liquid": warm white, crimson glass, thick refracting liquid glass.
; Needs lib/fx.p (from P-Type), text.p and wm.p before it.
static NB 64
static TT 128
const INKC 0x300f12
const MUTEDC 0x7d5c62
const CHER 0xc8102e

fn material tint:i64 alpha:i64 blur:i64 passes:i64 rad:i64
  call fxset FX_TINT tint
  call fxset FX_ALPHA alpha
  call fxset FX_BLUR blur
  call fxset FX_PASSES passes
  call fxset FX_RAD rad
endfn

; ---------------------------------------------------------------- text (Outfit from the asset pack)
; font id f, ascender asc (top of the line is y), text number k
fn utx f:i64 asc:i64 x:i64 y:i64 k:i64 col:i64 -> i64
  b = static TXT
  n = call text k
  s = slice b 0 n
  yy = add y asc
  w = call tbuf f x yy s col
  ret w
endfn

fn utw f:i64 k:i64 -> i64
  b = static TXT
  n = call text k
  s = slice b 0 n
  w = call tbuf_w f s
  ret w
endfn

; centred on cx
fn utc f:i64 asc:i64 cx:i64 y:i64 k:i64 col:i64
  w = call utw f k
  w = shr w 1
  x = sub cx w
  r = call utx f asc x y k col
endfn

; right edge at rx
fn utr f:i64 asc:i64 rx:i64 y:i64 k:i64 col:i64
  w = call utw f k
  x = sub rx w
  r = call utx f asc x y k col
endfn

; dynamic text (typed by the user)
fn udyn f:i64 x:i64 yb:i64 s:buf col:i64
  w = call tbuf f x yb s col
endfn

fn t_small x:i64 y:i64 k:i64 col:i64 -> i64
  r = call utx F_SMALL F_SMALL_ASC x y k col
  ret r
endfn

fn t_body x:i64 y:i64 k:i64 col:i64 -> i64
  r = call utx F_BODY F_BODY_ASC x y k col
  ret r
endfn

fn t_btn x:i64 y:i64 k:i64 col:i64 -> i64
  r = call utx F_BTN F_BTN_ASC x y k col
  ret r
endfn

fn t_mono x:i64 y:i64 k:i64 col:i64 -> i64
  r = call utx F_MONO F_MONO_ASC x y k col
  ret r
endfn

; ---------------------------------------------------------------- shapes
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
; soft warm white with slow blobs of cherry liquid, no hard lines
fn wallpaper fb:buf t:i64
  call fx_wall fb 0xfdf8f8 0xf3e4e6
  call fxset FX_ALPHA 190
  call fx_glow fb 340 800 700 0xe0364d
  call fxset FX_ALPHA 170
  call fx_glow fb 1620 200 600 0xff7a8c
  call fxset FX_ALPHA 130
  call fx_glow fb 1080 620 560 0xc8102e
  call fxset FX_ALPHA 90
  call fx_glow fb 300 140 380 0xffb3bd
endfn

fn mark fb:buf cx:i64 cy:i64
  x = sub cx 15
  y = sub cy 11
  call img I_MARK22 x y I_MARK22_W I_MARK22_H 256
endfn

; ---------------------------------------------------------------- setup and login
fn dots fb:buf cx:i64 y:i64 n:i64
  w = mul n 18
  w = shr w 1
  x0 = sub cx w
  for i 0 n
    x = mul i 18
    x = add x x0
    call sty 0 0x300f12 256
    call disc fb x y 5
  end
endfn

; the glass logo on the left of setup and login, the card on the right
fn card_cx -> i64
  W = call gget G_W
  x = mul W 2
  x = udiv x 3
  x = add x 40
  ret x
endfn

fn card fb:buf
  H = call gget G_H
  cx = call card_cx
  x = sub cx 260
  y = sub H 420
  y = shr y 1
  call fx_rect x y 520 420 28
  call fx_shadow fb 18 40 70
  call fxset FX_STR 380
  call material 0xffffff 244 18 3 28
  call fxset FX_KIND KIND_BLUR
  call fx_panel fb x y 520 420
endfn

fn hero fb:buf
  H = call gget G_H
  y = sub H I_LSHELL_H
  y = shr y 1
  call img I_LSHELL 120 y I_LSHELL_W I_LSHELL_H 256
endfn

fn field fb:buf cx:i64 y:i64
  x = sub cx 190
  call sty 14 0xffffff 255
  call flat fb x y 380 50
  call sty 14 0xebd5da 255
  call flat fb x y 380 1
endfn

fn button fb:buf cx:i64 y:i64 k:i64
  x = sub cx 100
  call sty 23 0xc8102e 255
  call flat fb x y 200 46
  call sty 23 0xffffff 36
  call flat fb x y 200 22
  ty = add y 11
  call utc F_BTN F_BTN_ASC cx ty k 0xffffff
endfn

fn draw_setup fb:buf
  H = call gget G_H
  cx = call card_cx
  cy = shr H 1
  call hero fb
  call card fb
  st = call gget G_STEP
  y0 = sub cy 170
  call mark fb cx y0
  ys = add y0 40
  yb = add cy 110
  if eq st 0
    call utc F_H2 F_H2_ASC cx ys T_WELCOME INKC
    y2 = add ys 62
    call utc F_BODY F_BODY_ASC cx y2 T_WEL2 MUTEDC
    call button fb cx yb T_CONT
  end
  if eq st 1
    call utc F_H2 F_H2_ASC cx ys T_NAMEQ INKC
    yf = add ys 90
    call field fb cx yf
    n = call gget G_NAMELEN
    ty = add yf 14
    if eq n 0
      call utc F_ROWT F_ROWT_ASC cx ty T_NAME_DEF 0xb59aa0
    else
      b = static NB
      s = slice b 0 n
      w = call tbuf_w F_ROWT s
      w = shr w 1
      x = sub cx w
      tyb = add ty F_ROWT_ASC
      call udyn F_ROWT x tyb s INKC
    end
    call button fb cx yb T_CONT
  end
  if eq st 2
    call utc F_H2 F_H2_ASC cx ys T_PWQ INKC
    y2 = add ys 62
    call utc F_BODY F_BODY_ASC cx y2 T_PW2 MUTEDC
    yf = add ys 110
    call field fb cx yf
    n = call gget G_PWLEN
    yd = add yf 25
    call dots fb cx yd n
    call button fb cx yb T_CONT
  end
  if eq st 3
    call utc F_H2 F_H2_ASC cx ys T_DONE INKC
    y2 = add ys 62
    call utc F_BODY F_BODY_ASC cx y2 T_DONE2 MUTEDC
    call button fb cx yb T_CONT
  end
endfn

fn draw_login fb:buf
  H = call gget G_H
  cx = call card_cx
  cy = shr H 1
  call hero fb
  call card fb
  ya = sub cy 100
  call sty 0 0xf3c9d0 255
  call disc fb cx ya 46
  call sty 0 0xc8102e 255
  call disc fb cx ya 40
  call sty 0 0xffffff 255
  call disc fb cx ya 14
  yh = add ya 20
  call sty 22 0xffffff 255
  xs = sub cx 26
  ys2 = add ya 14
  call flat fb xs ys2 52 26
  ys = add cy 0
  ys = sub ys 24
  call utc F_H2 F_H2_ASC cx ys T_LOGIN_T INKC
  yf = add cy 50
  call field fb cx yf
  n = call gget G_PWLEN
  yd = add yf 25
  call dots fb cx yd n
  bad = call gget G_BAD
  yh = add yf 70
  if ne bad 0
    call utc F_BODY F_BODY_ASC cx yh T_LOGIN_BAD CHER
  else
    call utc F_BODY F_BODY_ASC cx yh T_LOGIN_H MUTEDC
  end
endfn

; ---------------------------------------------------------------- apps
fn app_col a:i64 -> i64
  c = 0xc8102e
  if eq a 1
    c = 0xf0932f
  end
  if eq a 2
    c = 0x2f80ed
  end
  if eq a 3
    c = 0x2a2530
  end
  if eq a 4
    c = 0x7d8594
  end
  if eq a 5
    c = 0xf2c744
  end
  if eq a 6
    c = 0x9b51e0
  end
  if eq a 7
    c = 0x2f9e55
  end
  if eq a 8
    c = 0xe0568a
  end
  if eq a 9
    c = 0x1f9cae
  end
  ret c
endfn

; app icon: rounded square with a soft top light and the app's initial in Outfit
fn icon fb:buf x:i64 y:i64 s:i64 a:i64
  c = call app_col a
  r = mul s 3
  r = shr r 3
  call sty r c 256
  call flat fb x y s s
  hh = shr s 1
  call sty r 0xffffff 46
  call flat fb x y s hh
  k = add T_APP0 a
  b = static TXT
  n = call text k
  ch = ld8 b 0
  tt = static TT
  st8 tt 0 ch
  sl = slice tt 0 1
  w = call tbuf_w F_ROWT sl
  w = shr w 1
  tx = shr s 1
  tx = add tx x
  tx = sub tx w
  ty = shr s 1
  ty = add ty y
  ty = sub ty 12
  tyb = add ty F_ROWT_ASC
  call udyn F_ROWT tx tyb sl 0xffffff
endfn

; terminal: dark glass body, prompt, and a graphic file listing (icon, name, size bar)
fn draw_terminal fb:buf x:i64 y:i64
  id = call gget G_SEL
  w = call wget id W_W
  h = call wget id W_H
  bx = add x 8
  by = add y TITLEH
  bw = sub w 16
  bh = sub h TITLEH
  bh = sub bh 8
  call sty 10 0x1b1218 242
  call flat fb bx by bw bh
  tx = add x 24
  ty = add y 52
  px = call t_mono tx ty T_PROMPT 0xff8a99
  nx = add tx px
  nx = add nx 10
  r = call t_mono nx ty T_LS 0xf4e8ea
  ty = add ty 34
  for i 0 4
    ry = mul i 32
    ry = add ry ty
    c = call app_col i
    call sty 5 c 255
    call flat fb tx ry 20 20
    k = add T_FILES1 i
    nx = add tx 34
    ry2 = add ry 0
    r = call t_mono nx ry2 k 0xf4e8ea
    bl = mul i 36
    bl = add bl 50
    bxx = add nx 190
    ry3 = add ry 7
    call sty 3 0xc8102e 230
    call flat fb bxx ry3 bl 7
  end
  ty = add ty 150
  px = call t_mono tx ty T_PROMPT 0xff8a99
  cx2 = add tx px
  cx2 = add cx2 10
  call sty 0 0xf4e8ea 220
  call flat fb cx2 ty 9 20
endfn

fn row fb:buf x:i64 y:i64 k:i64 sw:i64
  w = and sw 0xffff
  sel = shr sw 16
  if ne sel 0
    call sty 8 0xc8102e 30
    call flat fb x y w 36
  end
  dx = add x 12
  dy = add y 11
  call sty 3 0xc8102e 255
  call flat fb dx dy 14 14
  tx = add x 36
  ty = add y 8
  r = call t_body tx ty k INKC
endfn

fn draw_app fb:buf x:i64 y:i64 a:i64
  bx = add x 28
  by = add y 56
  if eq a 0
    r = call utx F_H2 F_H2_ASC bx by T_GS0 INKC
    by = add by 58
    call row fb bx by T_GS1 560
    by = add by 44
    call row fb bx by T_GS2 560
    by = add by 44
    call row fb bx by T_GS3 560
    by = add by 44
    call row fb bx by T_GS4 560
    by = add by 44
    call row fb bx by T_GS5 560
  end
  if eq a 1
    r = call t_small bx by T_SIDE MUTEDC
    by = add by 30
    call row fb bx by T_FILES1 65756
    by = add by 40
    call row fb bx by T_FILES2 220
    by = add by 40
    call row fb bx by T_FILES3 220
    by = add by 40
    call row fb bx by T_FILES4 220
  end
  if eq a 2
    fx = add x 28
    fy = add y 52
    call sty 18 0xffffff 235
    call flat fb fx fy 420 38
    tx = add fx 16
    ty = add fy 9
    r = call t_body tx ty T_BROW1 0xb59aa0
  end
  if eq a 4
    call row fb bx by T_SET1 65856
    by = add by 40
    call row fb bx by T_SET2 320
    by = add by 40
    call row fb bx by T_SET3 320
    by = add by 40
    call row fb bx by T_SET4 320
  end
  if eq a 5
    r = call utx F_H2 F_H2_ASC bx by T_NOTE1 INKC
  end
  if eq a 6
    r = call utx F_H2 F_H2_ASC bx by T_VEGA1 INKC
  end
endfn

fn draw_winbtns fb:buf x:i64 y:i64 w:i64
  c = 0x300f12
  ; close: two diagonals of small dots
  cx = add x w
  cx = sub cx 23
  cy = add y 18
  call sty 1 c 235
  for i 0 11
    d = sub i 5
    px = add cx d
    py = add cy d
    call flat fb px py 2 2
    qy = sub cy d
    call flat fb px qy 2 2
  end
  ; maximise: outlined square
  mx = sub cx 46
  my = sub cy 5
  mx = sub mx 5
  call sty 2 c 235
  call flat fb mx my 11 11
  mi = add mx 1
  mj = add my 1
  call sty 1 0xfaf2f3 255
  call flat fb mi mj 9 9
  ; minimise: a line
  nx = sub mx 46
  ny = add cy 0
  nx = sub nx 0
  call sty 0 c 235
  call flat fb nx ny 11 1
endfn

fn draw_window fb:buf id:i64
  x = call wget id W_X
  y = call wget id W_Y
  w = call wget id W_W
  h = call wget id W_H
  a = call wget id W_APP
  f = call gget G_FOCUS
  ; motion: draw where the window is NOW (it springs towards where the window manager put it), faded by its opacity
  held = 0
  dg = call gget G_DRAG
  if eq dg id
    held = 1
  end
  call win_follow id x y w h held
  s = add mo.win_x id
  x = call mo_px s
  s = add mo.win_y id
  y = call mo_px s
  s = add mo.win_w id
  w = call mo_px s
  s = add mo.win_h id
  h = call mo_px s
  s = add mo.win_oy id
  oy = call mo_px s
  y = add y oy
  ; a spring may overshoot: the renderer never draws past the frame
  w = call clamp w 64 SW
  h = call clamp h 64 SH
  mx = sub SW w
  my = sub SH h
  x = call clamp x 0 mx
  y = call clamp y 0 my
  al = call win_alpha id
  bx = 0
  by = 0
  bw = 0
  bh = 0
  if lt al 255
    bx = sub x 48
    by = sub y 48
    bw = add w 96
    bh = add h 112
    x1 = add bx bw
    y1 = add by bh
    bx = call clamp bx 0 SW
    by = call clamp by 0 SH
    x1 = call clamp x1 0 SW
    y1 = call clamp y1 0 SH
    bw = sub x1 bx
    bh = sub y1 by
    call snap_rect bx by bw bh
  end
  call fx_rect x y w h 12
  sh = 60
  if eq f id
    sh = 120
  end
  call fx_shadow fb 10 26 sh
  al = 226
  if eq f id
    al = 246
  end
  call fxset FX_STR 300
  call material 0xffffff al 16 3 12
  call fxset FX_KIND KIND_BLUR
  call fx_panel fb x y w h
  ; title bar: icon dot, title
  tx = add x 16
  ty = add y 9
  k = add T_APP0 a
  col = 0x300f12
  if ne f id
    col = 0x7d5c62
  end
  r = call t_btn tx ty k col
  call draw_winbtns fb x y w
  call gset G_SEL id
  hd = call apps_draw id x y w h a
  if eq hd 0
    call draw_app fb x y a
    if eq a 3
      call draw_terminal fb x y
    end
  end
  if lt al 255
    ; al is 0..255; the blend wants 0..256
    ab = shr al 7
    ab = add al ab
    call blend_rect bx by bw bh ab
  end
endfn

fn draw_windows fb:buf
  call uw_hits_clear
  last = 0
  loop
    best = 0
    bz = 1000000000
    for i 1 WMAXW
      u = call wget i W_USED
      m = call win_visible i
      if ne u 0
        if ne m 0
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
  call material 0xffffff 215 14 3 0
  call fxset FX_KIND KIND_BLUR
  call fx_panel fb 0 0 W TOPH
  call sty 0 0xebd5da 255
  call flat fb 0 27 W 1
  call mark fb 28 14
  f = call gget G_FOCUS
  x = 60
  if ne f 0
    a = call wget f W_APP
    k = add T_APP0 a
    w = call t_btn x 4 k INKC
    x = add x w
    x = add x 26
  else
    w = call t_btn x 4 T_NEOS INKC
    x = add x w
    x = add x 26
  end
  w = call t_small x 5 T_FILE INKC
  x = add x w
  x = add x 22
  w = call t_small x 5 T_EDIT INKC
  x = add x w
  x = add x 22
  w = call t_small x 5 T_VIEW INKC
  x = add x w
  x = add x 22
  w = call t_small x 5 T_WINDOW INKC
  x = add x w
  x = add x 22
  w = call t_small x 5 T_HELP INKC
  cx = sub W 28
  call topbar_clock cx
  ; connectivity (wifi bars) and battery
  wx = sub W 168
  call sty 1 0x300f12 235
  for i 0 4
    bh = mul i 3
    bh = add bh 4
    by = sub 20 bh
    bxx = mul i 5
    bxx = add bxx wx
    call flat fb bxx by 3 bh
  end
  bx = sub W 130
  bxs = add bx 1
  call sty 4 0x300f12 235
  call flat fb bx 8 25 12
  call sty 3 0xfaf2f3 255
  call flat fb bxs 9 23 10
  call sty 3 0x34c759 255
  call flat fb bxs 9 17 10
  call sty 1 0x300f12 235
  bt = add bx 26
  call flat fb bt 12 2 4
endfn

; ---------------------------------------------------------------- taskbar and Start fused with Spotlight
const TB_X0 430
const TB_ITEM 56
const TBW 588

fn draw_taskbar fb:buf
  W = call gget G_W
  H = call gget G_H
  x0 = sub W TBW
  x0 = shr x0 1
  y0 = sub H 64
  call fx_rect x0 y0 TBW 56 28
  call fx_shadow fb 8 22 80
  call fxset FX_STR 520
  call material 0xffffff 40 4 3 28
  call fxset FX_KIND KIND_LIQUID
  call fx_panel fb x0 y0 TBW 56
  sx = add x0 28
  sy = add y0 28
  call mark fb sx sy
  for a 1 NAPPS
    ix = mul a TB_ITEM
    ix = add ix x0
    ix = add ix 10
    iy = add y0 10
    call icon fb ix iy 36 a
    id = call wm_find a
    if ne id 0
      dx = add ix 18
      dy = add y0 51
      call sty 0 0xc8102e 255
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
  oy = call mo_px mo.st_oy
  y = add y oy
  call fx_rect x y SP_W SP_H 28
  call fx_shadow fb 20 44 90
  call fxset FX_STR 420
  call material 0xffffff 240 22 3 28
  call fxset FX_KIND KIND_BLUR
  call fx_panel fb x y SP_W SP_H
  fx = add x 24
  fy = add y 24
  call sty 22 0xffffff 255
  call flat fb fx fy 592 44
  call sty 22 0xebd5da 255
  call flat fb fx fy 592 1
  ql = call gget G_QLEN
  ty = add y 36
  tx = add x 52
  if eq ql 0
    r = call t_body tx ty T_SEARCH 0xb59aa0
  else
    q = static QB
    s = slice q 0 ql
    tyb = add ty F_BODY_ASC
    call udyn F_BODY tx tyb s INKC
  end
  ly = add y 92
  lx = add x 32
  if eq ql 0
    r = call t_small lx ly T_PINNED MUTEDC
  else
    r = call t_small lx ly T_RESULTS MUTEDC
  end
  ry = add y 124
  n = 0
  for a 1 NAPPS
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
        k = add T_APP0 a
        lx2 = add ix 68
        ly2 = add iy 17
        w = call t_body lx2 ly2 k INKC
      else
        iy = mul n 66
        iy = add iy ry
        if eq n 0
          call sty 12 0xc8102e 28
          call flat fb lx iy 592 56
        end
        ixx = add lx 6
        iyy = add iy 4
        call icon fb ixx iyy 48 a
        k = add T_APP0 a
        lx2 = add lx 70
        ly2 = add iy 15
        w = call t_body lx2 ly2 k INKC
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
  call sty 16 0xc8102e 46
  call flat fb x y w h
endfn

; arrow pointer: a filled triangle drawn row by row, dark outline, white body
fn draw_cursor fb:buf
  x = call gget G_MX
  y = call gget G_MY
  call sty 0 0x300f12 255
  for r 0 19
    w = mul r 5
    w = shr w 3
    w = add w 2
    xo = sub x 1
    yo = add y r
    call flat fb xo yo w 1
  end
  call sty 0 0xffffff 255
  for r 2 17
    w = mul r 5
    w = shr w 3
    xo = add x 1
    yo = add y r
    call flat fb xo yo w 1
  end
endfn

; ---------------------------------------------------------------- the frame
fn shell_draw fb:buf
  W = call gget G_W
  H = call gget G_H
  ; a change of stage (setup, login, desktop) fades from the frame that was on screen to the new one
  st = call gget G_STAGE
  ls = call gget G_LSTAGE
  if ne st ls
    call gset G_LSTAGE st
    if ne ls 99
      call xfade_start
    end
  end
  call fx_init W H
  t = call gget G_TICK
  call fxset FX_T t
  call wallpaper fb t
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
    ; the start menu rises in and sinks away on its own clock
    s = call gget G_START
    now = call mo_clock
    tg = call mo_target mo.st_a
    if ne s 0
      if lt tg 16711680
        call anim_start_show now
      end
    else
      if gt tg 0
        call anim_start_hide now
      end
    end
    sa = call mo_px mo.st_a
    if gt sa 0
      px0 = call sp_x
      py0 = call sp_y
      bx = sub px0 60
      by = sub py0 60
      bw = add SP_W 120
      bh = add SP_H 140
      bx = call clamp bx 0 SW
      by = call clamp by 0 SH
      x1 = add bx bw
      y1 = add by bh
      x1 = call clamp x1 0 SW
      y1 = call clamp y1 0 SH
      bw = sub x1 bx
      bh = sub y1 by
      if lt sa 255
        call snap_rect bx by bw bh
      end
      call draw_start fb
      if lt sa 255
        ab = shr sa 7
        ab = add sa ab
        call blend_rect bx by bw bh ab
      end
    end
  end
  call apps_post fb
  call draw_cursor fb
  call xfade_apply
endfn
