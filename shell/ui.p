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
; metaball field on an 8 px grid (241 x 136 samples, 0..1023), six blobs drifting on slow Lissajous paths
static LAVF 140000
static LAVL 1024
static LAVB 256

fn lava_lut
  l = static LAVL
  for i 0 256
    c = 0
    if lt i 96
      a = mul i 256
      a = udiv a 96
      c = call mix 0xfdf7f8 0xf8d4da a
    else
      if lt i 176
        a = sub i 96
        a = mul a 256
        a = udiv a 80
        c = call mix 0xf8d4da 0xee8c9c a
      else
        a = sub i 176
        a = mul a 256
        a = udiv a 80
        c = call mix 0xee8c9c 0xd9384f a
      end
    end
    st32 l i c
  end
endfn

; blob k: centre (cx, cy) in grid cells and radius squared into LAVB[k*4..]
fn lava_blob k:i64 t:i64
  b = static LAVB
  ax = mul k 13
  ax = urem ax 50
  ax = add ax 50
  ay = mul k 11
  ay = urem ay 30
  ay = add ay 30
  sx = mul k 7
  sx = urem sx 3
  sx = add sx 1
  sy = mul k 5
  sy = urem sy 3
  sy = add sy 1
  ph = mul k 170
  p = mul t sx
  p = udiv p 64
  p = add p ph
  q = mul t sy
  q = udiv q 64
  q = add q ph
  q = add q 256
  x = call fx_sin p
  x = mul x ax
  x = div x 4096
  x = add x 120
  y = call fx_sin q
  y = mul y ay
  y = div y 4096
  y = add y 68
  o = mul k 2
  st32 b o x
  o = add o 1
  st32 b o y
endfn

fn lava_field t:i64
  for k 0 6
    call lava_blob k t
  end
  f = static LAVF
  b = static LAVB
  for gy 0 136
    for gx 0 241
      s = 0
      for k 0 6
        o = mul k 2
        bx = ld32 b o
        o = add o 1
        by = ld32 b o
        dx = sub gx bx
        dy = sub gy by
        d2 = mul dx dx
        e = mul dy dy
        d2 = add d2 e
        r2 = 1100
        if lt k 3
          r2 = 1800
        end
        n = mul r2 150
        r4 = shr r2 2
        d2 = add d2 r4
        n = udiv n d2
        s = add s n
      end
      if gt s 1023
        s = 1023
      end
      i = mul gy 241
      i = add i gx
      st32 f i s
    end
  end
endfn

fn lava_row fb:buf cy:i64 yy:i64
  f = static LAVF
  lut = static LAVL
  r0 = mul cy 241
  r1 = add r0 241
  y = mul cy 8
  y = add y yy
  base = mul y 1920
  a = ld32 f r0
  b = ld32 f r1
  l = sub b a
  l = mul l yy
  l = sar l 3
  l = add l a
  for cx 0 240
    i0 = add r0 cx
    i0 = add i0 1
    i1 = add r1 cx
    i1 = add i1 1
    a = ld32 f i0
    b = ld32 f i1
    rr = sub b a
    rr = mul rr yy
    rr = sar rr 3
    rr = add rr a
    d = sub rr l
    px = mul cx 8
    px = add px base
    for xx 0 4
      v = mul d xx
      v = sar v 2
      v = add v l
      v = shr v 2
      if gt v 255
        v = 255
      end
      c = ld32 lut v
      st32 fb px c
      px = add px 1
      st32 fb px c
      px = add px 1
    end
    l = rr
  end
endfn

fn wallpaper fb:buf t:i64
  ms = call mo_clock
  nl = call pref_get P_NOLAVA
  if ne nl 0
    ms = 0
  end
  call lava_lut
  call lava_field ms
  for cy 0 135
    for yy 0 8
      call lava_row fb cy yy
    end
  end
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

; selectable row: radio (kind 0) or switch (kind 1), x centred-left origin, width w
fn opt_row fb:buf x:i64 y:i64 w:i64 kon:i64
  k = and kon 1023
  on = shr kon 10
  hh = 50
  if gt w 400
    hh = 34
  end
  hm = shr hh 1
  call sty 14 0xffffff 255
  call flat fb x y w hh
  if ne on 0
    call sty 14 0xc8102e 26
    call flat fb x y w hh
    call sty 14 0xc8102e 255
    call flat fb x y 3 hh
  end
  call sty 14 0xebd5da 255
  call flat fb x y w 1
  dx = add x 28
  dy = add y hm
  call sty 0 0xd9c3c8 255
  call disc fb dx dy 10
  call sty 0 0xffffff 255
  call disc fb dx dy 8
  if ne on 0
    call sty 0 0xc8102e 255
    call disc fb dx dy 6
  end
  tx = add x 54
  ty = add y 13
  if gt w 400
    ty = add y 5
  end
  r = call utx F_ROWT F_ROWT_ASC tx ty k INKC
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
    call utc F_H2 F_H2_ASC cx ys T_WIPET INKC
    wm = call wipe_mode
    rx = sub cx 190
    ry = add ys 56
    o = 0
    if eq wm 1
      o = 1
    end
    onx = shl o 10
    onx = add onx T_WIPE1
    call opt_row fb rx ry 380 onx
    ry = add ry 56
    o = 0
    if eq wm 2
      o = 1
    end
    onx = shl o 10
    onx = add onx T_WIPE2
    call opt_row fb rx ry 380 onx
    ry = add ry 56
    o = 0
    if eq wm 3
      o = 1
    end
    onx = shl o 10
    onx = add onx T_WIPE3
    call opt_row fb rx ry 380 onx
    call button fb cx yb T_CONT
  end
  if eq st 4
    call utc F_H2 F_H2_ASC cx ys T_PREFT INKC
    rx = sub cx 190
    ry = add ys 56
    nl = call pref_get P_NOLAVA
    o = 1
    if ne nl 0
      o = 0
    end
    onx = shl o 10
    onx = add onx T_LAVA_T
    call opt_row fb rx ry 380 onx
    ry = add ry 56
    nt = call pref_get P_NOTIPS
    o = 1
    if ne nt 0
      o = 0
    end
    onx = shl o 10
    onx = add onx T_TIPS_T
    call opt_row fb rx ry 380 onx
    ry = add ry 66
    call utc F_SMALL F_SMALL_ASC cx ry T_STEPN MUTEDC
    call button fb cx yb T_CONT
  end
  if eq st 5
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
  n = call clock_text
  b = static CLK
  sl = slice b 0 n
  yc = sub cy 230
  yc = add yc F_CLOCK_ASC
  call udyn F_CLOCK 170 yc sl INKC
  ya2 = add cy 80
  for i 0 5
    xa = mul i 70
    xa = add xa 176
    call agent_sprite i 0 xa ya2
  end
  yt = add ya2 66
  r = call t_body 180 yt T_CREW MUTEDC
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

; position helper: k in 1/32 of the icon size s
fn g32 s:i64 k:i64 -> i64
  r = mul s k
  r = shr r 5
  ret r
endfn

; rounded rect in icon space (all in 1/32 of the icon size)
fn gr fb:buf a:i64 b:i64 w:i64 h:i64
  x = call gget 28
  y = call gget 29
  s = call gget 30
  px = call g32 s a
  py = call g32 s b
  pw = call g32 s w
  ph = call g32 s h
  px = add px x
  py = add py y
  call flat fb px py pw ph
endfn

fn gd fb:buf a:i64 b:i64 r:i64
  x = call gget 28
  y = call gget 29
  s = call gget 30
  px = call g32 s a
  py = call g32 s b
  pr = call g32 s r
  px = add px x
  py = add py y
  call disc fb px py pr
endfn

; four-point sparkle centred at (a, b), arm length r (1/32 units)
fn sparkle fb:buf a:i64 b:i64 r:i64
  x = 0
  y = 0
  s = 0
  call sty 1 0xffffff 255
  r2 = shr r 1
  w = shr r 3
  x0 = sub a w
  y0 = sub b r
  w2 = mul w 2
  h2 = mul r 2
  call gr fb x0 y0 w2 h2
  x0 = sub a r
  y0 = sub b w
  call gr fb x0 y0 h2 w2
  w = mul w 2
  x0 = sub a w
  y0 = sub b r2
  w2 = mul w 2
  h2 = mul r2 2
  call gr fb x0 y0 w2 h2
  x0 = sub a r2
  y0 = sub b w
  call gr fb x0 y0 h2 w2
  r4 = shr r 2
  r4 = add r4 1
  call gd fb a b r4
endfn

fn glyph_folder fb:buf x:i64 y:i64 s:i64
  call sty 2 0xffffff 190
  call gr fb 5 7 10 5
  call sty 4 0xffffff 255
  call gr fb 4 10 24 15
  call sty 4 0xffd9a0 255
  call gr fb 4 17 24 8
  call sty 4 0xffffff 120
  call gr fb 4 10 24 3
endfn

fn glyph_globe fb:buf x:i64 y:i64 s:i64 c:i64
  call sty 0 0xffffff 255
  call gd fb 16 16 12
  call sty 0 c 255
  call gd fb 16 16 10
  call sty 0 0xffffff 255
  call gr fb 6 15 20 2
  call sty 7 0xffffff 255
  call gr fb 9 4 14 24
  call sty 6 c 255
  call gr fb 11 4 10 24
  call sty 0 0xffffff 255
  call gr fb 15 4 2 24
  call gr fb 7 10 18 2
  call gr fb 7 21 18 2
endfn

fn glyph_term fb:buf x:i64 y:i64 s:i64
  call sty 0 0xffffff 255
  call gd fb 9 11 2
  call gd fb 11 13 2
  call gd fb 13 15 2
  call gd fb 15 17 2
  call gd fb 13 19 2
  call gd fb 11 21 2
  call gd fb 9 23 2
  call sty 2 0xffffff 255
  call gr fb 17 21 8 3
endfn

fn glyph_gear fb:buf x:i64 y:i64 s:i64
  call sty 0 0xf4f6fa 255
  call gd fb 16 16 9
  call sty 3 0xf4f6fa 255
  call gr fb 13 3 6 26
  call gr fb 3 13 26 6
  call gd fb 8 8 4
  call gd fb 24 8 4
  call gd fb 8 24 4
  call gd fb 24 24 4
  call sty 0 0x7d8594 255
  call gd fb 16 16 5
  call sty 0 0xf4f6fa 255
  call gd fb 16 16 3
endfn

fn glyph_note fb:buf x:i64 y:i64 s:i64
  call sty 4 0xffffff 255
  call gr fb 7 4 18 25
  call sty 4 0xe9a62a 255
  call gr fb 7 4 18 6
  call sty 1 0xc9ced6 255
  call gr fb 10 14 12 2
  call gr fb 10 19 12 2
  call gr fb 10 24 7 2
endfn

fn icon_tile fb:buf x:i64 y:i64 s:i64 c:i64
  r = mul s 7
  r = shr r 5
  call sty r 0x000000 26
  y2 = add y 2
  call flat fb x y2 s s
  call sty r c 256
  call flat fb x y s s
  hh = shr s 1
  call sty r 0xffffff 52
  call flat fb x y s hh
  hb = shr s 3
  yb = add y s
  yb = sub yb hb
  r2 = shr r 1
  call sty r2 0x000000 34
  call flat fb x yb s hb
endfn

; app icons: gradient tile with a drawn glyph (no letters)
fn icon fb:buf x:i64 y:i64 s:i64 a:i64
  c = call app_col a
  call gset 28 x
  call gset 29 y
  call gset 30 s
  call icon_tile fb x y s c
  if eq a 0
    call sparkle fb 16 16 11
  end
  if eq a 1
    call glyph_folder fb x y s
  end
  if eq a 2
    call glyph_globe fb x y s c
  end
  if eq a 3
    call glyph_term fb x y s
  end
  if eq a 4
    call glyph_gear fb x y s
  end
  if eq a 5
    call glyph_note fb x y s
  end
  if eq a 6
    call sparkle fb 14 17 10
    call sparkle fb 24 8 5
  end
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
    by = add by 44
    call row fb bx by T_GS6 560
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
    by = add by 48
    r = call t_small bx by T_SETWIPE MUTEDC
    by = add by 26
    wm = call wipe_mode
    for i 1 4
      o = 0
      if eq wm i
        o = 1
      end
      k = add T_WIPE1 i
      k = sub k 1
      onx = shl o 10
      onx = add onx k
      call opt_row fb bx by 560 onx
      by = add by 36
    end
    nl = call pref_get P_NOLAVA
    o = 1
    if ne nl 0
      o = 0
    end
    onx = shl o 10
    onx = add onx T_LAVA_T
    call opt_row fb bx by 560 onx
  end
  if eq a 5
    r = call utx F_H2 F_H2_ASC bx by T_NOTE1 INKC
  end
  if eq a 6
    r = call utx F_H2 F_H2_ASC bx by T_VEGA1 INKC
    call vega_draw fb x y
  end
endfn

; minimise, maximise, close on the right: soft coloured squircles with white glyphs (hit regions: wm_hit)
fn draw_winbtns fb:buf x:i64 y:i64 w:i64
  cx = add x w
  cx = sub cx 23
  cy = add y 18
  by = sub cy 11
  ; close (coral)
  bx = sub cx 13
  call sty 8 0xff4d6d 256
  call flat fb bx by 26 22
  call sty 1 0xffffff 256
  for i 0 9
    d = sub i 4
    px = add cx d
    py = add cy d
    call flat fb px py 2 2
    qy = sub cy d
    call flat fb px qy 2 2
  end
  ; maximise (violet)
  mx = sub cx 46
  bx = sub mx 13
  call sty 8 0x8b6cff 256
  call flat fb bx by 26 22
  ox = sub mx 5
  oy = sub cy 5
  call sty 3 0xffffff 256
  call flat fb ox oy 11 11
  ix = add ox 2
  iy = add oy 2
  call sty 1 0x8b6cff 256
  call flat fb ix iy 7 7
  ; minimise (teal)
  nx = sub cx 92
  bx = sub nx 13
  call sty 8 0x17b5c4 256
  call flat fb bx by 26 22
  lx = sub nx 5
  call sty 1 0xffffff 256
  call flat fb lx cy 11 2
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
  ns = call gget G_NET
  lit = 0
  if eq ns 1
    lit = 1
  end
  if eq ns 2
    lit = 3
  end
  if eq ns 3
    lit = 4
  end
  for i 0 4
    call sty 1 0x300f12 235
    if lt i lit
      call sty 1 0xc8102e 255
    end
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
const TB_ITEM 48
const TBW 480

; agent character i (0 Quack, 1 Gremlin, 2 Wrench, 3 Town Crier, 4 Sparkplug): 48 px, 4 animation frames per mood
; mood 0 asleep, 1 idle, 2 working
fn agent_sprite i:i64 mood:i64 x:i64 y:i64
  t = call gget G_TICK
  f = udiv t 5
  ; the characters do not move in step
  k = mul i 3
  f = add f k
  f = urem f AG_FRAMES
  n = mul i 3
  n = add n mood
  o = mul n AG_STEP
  o = add o I_AG0
  k = mul f AG_SIZE
  k = mul k AG_SIZE
  k = shl k 2
  o = add o k
  call img o x y AG_SIZE AG_SIZE 256
endfn

fn agent_mood i:i64 -> i64
  st = call agx_state i
  if eq st 0
    ret 0
  end
  if eq st 2
    ret 1
  end
  ret 2
endfn

; wall clock text into CLK (16 bytes); returns its length. 9:41 when the host has no clock.
static CLK 16
fn clock_text -> i64
  b = static CLK
  v = call gget G_HM
  if eq v 0
    v = 942
  end
  v = sub v 1
  h = udiv v 100
  m = urem v 100
  n = 0
  if ge h 10
    d = udiv h 10
    d = add d 48
    st8 b n d
    n = add n 1
  end
  d = urem h 10
  d = add d 48
  st8 b n d
  n = add n 1
  st8 b n 58
  n = add n 1
  d = udiv m 10
  d = add d 48
  st8 b n d
  n = add n 1
  d = urem m 10
  d = add d 48
  st8 b n d
  n = add n 1
  ret n
endfn

; one bar for dock and taskbar: Start and search on the left, centred apps that grow under the pointer, then the
; agents, network, battery and clock on the right
fn draw_taskbar fb:buf
  W = call gget G_W
  H = call gget G_H
  y0 = sub H TASKBAND
  bw = sub W 16
  by = add y0 1
  call fx_rect 8 by bw 44 16
  call fx_shadow fb 6 18 60
  call fxset FX_STR 520
  call material 0xffffff 190 8 2 16
  call fxset FX_KIND KIND_BLUR
  call fx_panel fb 8 by bw 44
  stt = call gget G_START
  ; Start tile and search pill
  ty = add y0 5
  call sty 11 0xc8102e 256
  call flat fb 14 ty 36 36
  my = add ty 9
  call img I_MARKW22 19 my I_MARKW22_W I_MARKW22_H 256
  call sty 18 0x300f12 14
  if ne stt 0
    call sty 18 0xc8102e 34
  end
  call flat fb 58 ty 270 36
  py = add ty 9
  r = call t_small 76 py T_SEARCH MUTEDC
  ; apps
  x0 = sub W TBW
  x0 = shr x0 1
  f = call gget G_FOCUS
  mx = call gget G_MX
  my = call gget G_MY
  hov = 99
  if ge my y0
    dx = sub mx x0
    if ult dx TBW
      hov = udiv dx TB_ITEM
    end
  end
  for a 0 NAPPS
    ix = mul a TB_ITEM
    ix = add ix x0
    sz = 32
    d = sub a hov
    if eq d 0
      sz = 44
    end
    if eq d 1
      sz = 38
    end
    if eq d -1
      sz = 38
    end
    gx = shr sz 1
    gx = sub 24 gx
    gx = add ix gx
    gy = add y0 39
    gy = sub gy sz
    if eq a 0
      mgx = add ix 24
      mgy = add y0 23
      call mark fb mgx mgy
    else
      call icon fb gx gy sz a
      id = call wm_find a
      if ne id 0
        pw = 8
        if eq id f
          pw = 18
        end
        pw2 = shr pw 1
        dx = add ix 24
        dx = sub dx pw2
        dy = add y0 41
        call sty 1 0xc8102e 255
        call flat fb dx dy pw 3
      end
    end
  end
  ; name of the app under the pointer
  if lt hov NAPPS
    k = add T_APP0 hov
    tw = call utw F_SMALL k
    cxp = mul hov TB_ITEM
    cxp = add cxp x0
    cxp = add cxp 24
    lw = add tw 24
    lx = shr lw 1
    lx = sub cxp lx
    ly = sub y0 40
    call sty 12 0x240a10 225
    call flat fb lx ly lw 26
    ly = add ly 4
    call utc F_SMALL F_SMALL_ASC cxp ly k 0xffffff
  end
  ; the Bedrock agents, live
  ax = sub W 480
  for i 0 5
    s = mul i 46
    s = add s ax
    ay = sub y0 3
    mood = call agent_mood i
    call agent_sprite i mood s ay
  end
  ; network bars, battery
  tx = sub W 222
  ns = call gget G_NET
  lit = 0
  if eq ns 1
    lit = 1
  end
  if eq ns 2
    lit = 3
  end
  if eq ns 3
    lit = 4
  end
  for i 0 4
    call sty 1 0x300f12 60
    if lt i lit
      call sty 1 0x300f12 235
    end
    bh = mul i 3
    bh = add bh 4
    yb = sub 30 bh
    yb = add yb y0
    bxx = mul i 5
    bxx = add bxx tx
    call flat fb bxx yb 3 bh
  end
  bx = add tx 36
  by = add y0 17
  call sty 4 0x300f12 235
  call flat fb bx by 25 12
  bxs = add bx 1
  by = add by 1
  call sty 3 0xfaf2f3 255
  call flat fb bxs by 23 10
  call sty 3 0x34c759 255
  call flat fb bxs by 17 10
  ; clock, right aligned
  n = call clock_text
  b = static CLK
  sl = slice b 0 n
  cw = call tbuf_w F_BTN sl
  cxr = sub W 26
  cxr = sub cxr cw
  yb = add y0 13
  yb = add yb F_BTN_ASC
  call udyn F_BTN cxr yb sl INKC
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
  y = sub y 12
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
    yo = add y r
    call flat fb x yo w 1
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
  ci = call cursor_in_fb
  if ne ci 0
    call draw_cursor fb
  end
  call xfade_apply
endfn
