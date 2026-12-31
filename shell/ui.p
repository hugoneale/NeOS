; ui.p: the NeOS shell: setup, login, desktop (top bar, taskbar, Start fused with Spotlight), windows.
; Design language: "lava lamp liquid": warm white, crimson glass, thick refracting liquid glass.
; Needs lib/fx.p (from P-Type), text.p and wm.p before it.
static NB 64
static TT 128
const CHER 0xc8102e

; ---------------------------------------------------------------- theme: one material, two lights
fn ui_glass -> i64
  v = call lk LK_GLASS
  if ge v 0
    ret v
  end
  d = call th_dark
  c = 0xffffff
  if ne d 0
    c = call lc_tint 0x1d0c15
  end
  ret c
endfn

fn ui_field -> i64
  v = call lk LK_FIELD
  if ge v 0
    ret v
  end
  d = call th_dark
  c = 0xffffff
  if ne d 0
    c = call lc_tint 0x3a2630
  end
  ret c
endfn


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
  gpu = call gq_on
  if ne gpu 0
    call gq_fill col a
    ret
  end
  call fx_fill fb col a
endfn

fn flat fb:buf x:i64 y:i64 w:i64 h:i64
  r = call gget G_SR
  col = call gget G_SC
  a = call gget G_SA
  call fx_rect x y w h r
  gpu = call gq_on
  if ne gpu 0
    call gq_fill col a
    ret
  end
  call fx_fill fb col a
endfn

; ---------------------------------------------------------------- wallpaper: the liquid (liquid.p)
fn wallpaper fb:buf t:i64
  ms = call mo_clock
  nl = call pref_get P_NOLAVA
  if ne nl 0
    ms = 0
  end
  live = 0
  if ne ms 0
    live = 1
  end
  call gl_frame live
  call theme_wall fb ms
endfn

fn mark fb:buf cx:i64 cy:i64
  x = sub cx 15
  y = sub cy 11
  call img I_MARK22 x y I_MARK22_W I_MARK22_H 256
endfn

; setup and sign-in: shell/welcome.p

; minimise and maximise are plain glyphs, close is a disc, red in the window in front (on) and grey in the ones behind it
; (hit regions: wm_hit; the hover wash comes from ux.p)
fn draw_winbtns fb:buf x:i64 y:i64 w:i64 on:i64
  ink = call th_ink
  cx = add x w
  cx = sub cx 23
  cy = add y 22
  dc = 0xb0596a
  if eq on 0
    dc = call th_card
    fade = 110
    dark = call ss_get S_DARK
    if ne dark 0
      fade = 185
    end
    dc = call mix ink dc fade
  end
  call sty 0 dc 256
  call disc fb cx cy 12
  call sty 1 0xffffff 256
  for i 0 8
    d = sub i 4
    px = add cx d
    py = add cy d
    call flat fb px py 2 2
    qy = sub cy d
    qy = sub qy 1
    call flat fb px qy 2 2
  end
  mx = sub cx 46
  ox = sub mx 6
  oy = sub cy 6
  call sty 1 ink 256
  call flat fb ox oy 12 2
  oy2 = add oy 10
  call flat fb ox oy2 12 2
  call flat fb ox oy 2 12
  ox2 = add ox 10
  call flat fb ox2 oy 2 12
  nx = sub cx 92
  lx = sub nx 6
  call flat fb lx cy 12 2
endfn

; the window that is drawn solid: the one in front, or the one a side panel was opened over
fn win_lead -> i64
  f = call gget G_FOCUS
  if eq f 0
    ret 0
  end
  dk = call wm_docked f
  if eq dk 0
    ret f
  end
  best = 0
  bz = 0
  for i 1 WMAXW
    v = call win_visible i
    u = call wget i W_USED
    v = and v u
    d = call wm_docked i
    z = call wget i W_Z
    if ne v 0
      if eq d 0
        if gt z bz
          bz = z
          best = i
        end
      end
    end
  end
  ret best
endfn

fn draw_window fb:buf id:i64
  W = call gget G_W
  H = call gget G_H
  ink = call th_ink
  mut = call th_muted
  surf = call ui_glass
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
  ; a film may hold it lower and fainter (shell/flow.p)
  oy = call fl_win_dy id
  y = add y oy
  ; a spring may overshoot: the renderer never draws past the frame
  w = call clamp w 64 W
  h = call clamp h 64 H
  mx = sub W w
  my = sub H h
  dk = call wm_docked id
  if eq dk 0
    x = call clamp x 0 mx
  end
  y = call clamp y 0 my
  al = call win_alpha id
  fa = call fl_win_a id
  if lt fa 256
    al = mul al fa
    al = shr al 8
  end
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
    bx = call clamp bx 0 W
    by = call clamp by 0 H
    x1 = call clamp x1 0 W
    y1 = call clamp y1 0 H
    bw = sub x1 bx
    bh = sub y1 by
    call snap_rect bx by bw bh
  end
  ; how high it floats: at rest, in use, in the hand (shell/scene.p)
  lv = call sc_lift id
  call raise_at x y w h 14 lv
  ; frost: the window in front is nearly opaque, the ones behind let more through, panels are lighter glass
  ma = 230
  lead = call win_lead
  if eq lead id
    ma = call th_card_a
    ma = call clamp ma 0 250
  end
  pp = call pn_is a
  if ne pp 0
    ma = 238
  end
  call fxset FX_STR 300
  call material surf ma 16 3 14
  call glass fb x y w h
  call sheet_depth x y w h ma
  base = shl id 12
  k = add base UX_BLOCK
  call ux_hit k x y w h
  ; title bar: the app's tile, its name
  tx = add x 16
  ty = add y 11
  k = add T_APP0 a
  col = ink
  if ne lead id
    col = mut
  end
  md = call wget id W_MODE
  ; a docked panel has a tall header with its title written large; pin, away, window and close show while the pointer is on it
  bare = 0
  dk = call wm_docked id
  if ne dk 0
    md = M_MAX
    ty = add y 20
    tx = add x 20
    r = call utx F_ROWT F_ROWT_ASC tx ty k ink
    hx = call gget G_MX
    hy = call gget G_MY
    hx = sub hx x
    hy = sub hy y
    if ult hx w
      if ult hy 100
        call draw_winbtns fb x y w 1
        call pn_btns id x y w
      end
    end
  end
  if ne md M_MAX
    tly = add y 10
    gl = call app_glyph a
    pu = call app_purpose a
    call icon gl tx tly 24 pu
    tx = add tx 30
    r = call t_btn tx ty k col
    lead = call win_lead
    fr = 0
    if eq lead id
      fr = 1
    end
    call draw_winbtns fb x y w fr
    call pn_btns id x y w
  end
  base = shl id 12
  k = add base UX_WINBTN
  bx0 = add x w
  bx0 = sub bx0 44
  by0 = add y 2
  call ux_hit k bx0 by0 42 40
  k = add k 1
  bx0 = sub bx0 46
  call ux_hit k bx0 by0 44 40
  k = add k 1
  bx0 = sub bx0 46
  call ux_hit k bx0 by0 44 40
  pp = call pn_is a
  if ne pp 0
    k = add k 1
    bx0 = sub bx0 46
    call ux_hit k bx0 by0 44 40
  end
  call gset G_SEL id
  hd = call apps_draw id x y w h a
  if eq hd 0
    call plain_app x y w a
  end
  if eq a A_CTL
    ny = add y h
    ny = add ny 12
    call notes_under id x ny w
  end
  md = call wget id W_MODE
  sz = call wm_docked id
  if ne md M_MAX
    if eq sz 0
      ; the edges that change its size
      call rsz_cursors x y w h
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
          sk = call ov 13
          if ne sk 0
            z = 0
          end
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
; the menu bar: the NeOS mark and five menus. Every entry is 32 px high.
static MX 64

fn menu_name m:i64 -> i64
  k = T_FILE
  if eq m 2
    k = T_EDIT
  end
  if eq m 3
    k = T_VIEW
  end
  if eq m 4
    k = T_WINDOW
  end
  if eq m 5
    k = T_HELP
  end
  ret k
endfn

; menu m (0 = the NeOS mark) entry i: the string that names it, or 0 past the end
fn menu_item m:i64 i:i64 -> i64
  k = 0
  if eq m 0
    if eq i 0
      k = T_M_ABOUT
    end
    if eq i 1
      k = T_APP4
    end
  end
  if eq m 6
    if eq i 0
      k = T_M_LOCK
    end
    if eq i 1
      k = T_M_RESTART
    end
    if eq i 2
      k = T_M_SHUTDOWN
    end
    if eq i 3
      k = T_M_SLEEP
    end
  end
  if eq m 1
    if eq i 0
      k = T_M_OPENFILES
    end
    if eq i 1
      k = T_M_NEWDOC
    end
    if eq i 2
      k = T_M_NEWTERM
    end
    if eq i 3
      k = T_M_CLOSE
    end
  end
  if eq m 2
    if eq i 0
      k = T_M_SAVE
    end
    if eq i 1
      k = T_M_FIND
    end
    if eq i 2
      k = T_M_UNDO
    end
    if eq i 3
      k = T_M_COPY
    end
    if eq i 4
      k = T_M_PASTE
    end
  end
  if eq m 3
    if eq i 0
      k = T_M_THEME
    end
    if eq i 1
      k = T_M_STILL
    end
    if eq i 2
      k = T_M_MOTION
    end
    if eq i 3
      k = T_APP9
    end
  end
  if eq m 4
    if eq i 0
      k = T_M_MIN
    end
    if eq i 1
      k = T_M_MAX
    end
    if eq i 2
      k = T_M_TILE
    end
    if eq i 3
      k = T_M_NEXTSCR
    end
    if eq i 4
      k = T_M_SENDSCR
    end
    if eq i 5
      k = T_M_ONTOP
    end
    if eq i 6
      k = T_M_DOCK
    end
    if eq i 7
      k = T_M_SHAKE
    end
  end
  if eq m 5
    if eq i 0
      k = T_APP0
    end
    if eq i 1
      k = T_M_SEARCH
    end
  end
  ret k
endfn

; 0 when entry i of menu m can be used now, else the string that says why not
fn menu_why m:i64 i:i64 -> i64
  f = call gget G_FOCUS
  a = 99
  if ne f 0
    a = call wget f W_APP
  end
  w = 0
  if eq m 1
    if eq i 3
      if eq f 0
        w = T_W_NOWIN
      end
    end
  end
  if eq m 2
    if lt i 2
      if ne a 5
        w = T_W_EDITOR
      end
    else
      w = T_W_CLIP
    end
  end
  if eq m 3
    if eq i 0
      t = call ss_get S_THEME
      if eq t 2
        w = T_W_MARBLE
      end
    end
  end
  if eq m 4
    if ge i 4
      if eq f 0
        w = T_W_NOWIN
      end
    end
    if eq i 6
      if ne f 0
        p = call pn_is a
        if eq p 0
          w = T_W_NOPANEL
        end
      end
    end
    if lt i 2
      if eq f 0
        w = T_W_NOWIN
      end
    end
  end
  ret w
endfn

; the picture in front of a menu entry (shell/icons.p), by the string that names it
fn menu_icon_of k:i64 -> i64
  g = 25
  if eq k T_APP4
    g = 4
  end
  if eq k T_M_LOCK
    g = 21
  end
  if eq k T_M_RESTART
    g = 51
  end
  if eq k T_M_SHUTDOWN
    g = 18
  end
  if eq k T_M_SLEEP
    g = 14
  end
  if eq k T_M_OPENFILES
    g = 1
  end
  if eq k T_M_NEWDOC
    g = 5
  end
  if eq k T_M_NEWTERM
    g = 3
  end
  if eq k T_M_CLOSE
    g = 54
  end
  if eq k T_M_SAVE
    g = 55
  end
  if eq k T_M_FIND
    g = 19
  end
  if eq k T_M_UNDO
    g = 56
  end
  if eq k T_M_COPY
    g = 57
  end
  if eq k T_M_PASTE
    g = 75
  end
  if eq k T_M_THEME
    g = 14
  end
  if eq k T_M_STILL
    g = 28
  end
  if eq k T_M_MOTION
    g = 17
  end
  if eq k T_APP9
    g = 9
  end
  if eq k T_M_MIN
    g = 58
  end
  if eq k T_M_MAX
    g = 59
  end
  if eq k T_M_TILE
    g = 22
  end
  if eq k T_M_NEXTSCR
    g = 53
  end
  if eq k T_M_SENDSCR
    g = 27
  end
  if eq k T_M_ONTOP
    g = 40
  end
  if eq k T_M_DOCK
    g = 76
  end
  if eq k T_APP0
    g = 24
  end
  if eq k T_M_SEARCH
    g = 19
  end
  ret g
endfn

fn draw_menu fb:buf
  om = call gget G_MENU
  if eq om 0
    ret
  end
  if eq om 9
    call desk_notes
    ret
  end
  if eq om 10
    call desk_vol
    ret
  end
  m = sub om 1
  surf = call ui_glass
  ink = call th_ink
  mut = call th_muted
  mx = static MX
  x = ld64 mx m
  n = 0
  for i 0 8
    k = call menu_item m i
    if ne k 0
      n = add n 1
    end
  end
  h = mul n 34
  h = add h 16
  y = add TOPH 4
  call raise x y 260 h 12 4
  call fx_rect x y 260 h 12
  call fxset FX_STR 300
  call material surf 244 18 3 12
  call glass fb x y 260 h
  call ux_hit UX_BLOCK x y 260 h
  for i 0 n
    k = call menu_item m i
    iy = mul i 34
    iy = add iy y
    iy = add iy 8
    why = call menu_why m i
    col = ink
    if ne why 0
      col = mut
    end
    ; the entry under the pointer is lit
    mh = call gget G_MX
    mv = call gget G_MY
    mh = sub mh x
    mv = sub mv iy
    rx = add x 6
    if eq why 0
      if ult mh 260
        if ult mv 34
          ca = call pk 8 ink 22
          call rrect rx iy 248 34 ca
        end
      end
    end
    tx = add x 18
    ty = add iy 8
    g = call menu_icon_of k
    call ic g tx ty 18 col
    tx = add tx 30
    r = call t_small tx ty k col
    if eq why 0
      id = add UX_ITEM i
      call ux_hit id rx iy 248 34
    else
      call ux_off rx iy 248 34 why
    end
  end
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

; by its name, or by the shorter one that stands under its icon
fn app_matches a:i64 ql:i64 -> i64
  if eq ql 0
    ret 1
  end
  k = add T_APP0 a
  r = call name_matches k ql
  if eq r 0
    k = call app_short a
    r = call name_matches k ql
  end
  ret r
endfn

fn name_matches k:i64 ql:i64 -> i64
  b = static TXT
  n = call text k
  q = static QB
  if lt n ql
    ret 0
  end
  ; what is typed may start any word of the name
  last = sub n ql
  last = add last 1
  for at 0 last
    good = 1
    if gt at 0
      p = sub at 1
      c = ld8 b p
      if ne c 32
        good = 0
      end
    end
    if ne good 0
      for i 0 ql
        p = add at i
        c = ld8 b p
        d = ld8 q i
        c = call dr_low c
        d = call dr_low d
        if ne c d
          good = 0
        end
      end
    end
    if ne good 0
      ret 1
    end
  end
  ret 0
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
  x = 8
  y = add ay 8
  w = sub W 16
  h = sub ah 16
  if ge p M_DOCKR
    if le p M_DOCKL
      d = call gget G_DRAG
      a = call wget d W_APP
      w = call pn_width a
      y = add ay DOCKM
      h = sub ah DOCKM
      h = sub h DOCKM
      x = DOCKM
      if eq p M_DOCKR
        x = sub W w
        x = sub x DOCKM
      end
    else
      x = call zone_x p
      x = add x 6
      y = call zone_y p
      y = add y 6
      w = call zone_w p
      w = sub w 12
      h = call zone_h p
      h = sub h 12
    end
  end
  call sty 16 0xc8102e 46
  call flat fb x y w h
endfn

; arrow pointer: a filled triangle drawn row by row, dark outline, white body
fn draw_cursor
  x = call gget G_MX
  y = call gget G_MY
  h = call cur_hot
  hx = shr h 16
  hy = and h 65535
  x = sub x hx
  y = sub y hy
  p = call cur_pic
  call img p x y I_CUR_W I_CUR_W 256
endfn

; follow the screen size the settings ask for
fn screen_apply
  r = call ss_get S_RES
  w = call res_w r
  cur = call gget G_W
  if eq w cur
    ret
  end
  h = call res_h r
  call gset G_W w
  call gset G_H h
  call wm_fit
endfn

; ---------------------------------------------------------------- the frame
fn shell_draw fb:buf
  call screen_apply
  ; the films of arriving and leaving (shell/flow.p)
  call fl_arm
  call fl_poll
  call pr_step
  gw = call gget G_W
  gh = call gget G_H
  call gfx_size gw gh
  W = call gget G_W
  H = call gget G_H
  ; a change of stage (setup, login, desktop) fades from the frame that was on screen to the new one
  st = call gget G_STAGE
  ls = call gget G_LSTAGE
  if ne st ls
    call gset G_LSTAGE st
    if ne ls 99
      xf = call fl_stage ls st
      if ne xf 0
        call xfade_start
      end
    end
  end
  ; so does another accent or the other light: the colours of the whole screen change at once, never in a jump (apps/alive.p)
  ls = call lc_changed
  if ne ls 0
    call xfade_start
  end
  call fx_init W H
  t = call gget G_TICK
  call fxset FX_T t
  if eq st ST_DESK
    call th_capture
  end
  call wallpaper fb t
  call ux_clear
  call cur_clear
  if eq st ST_SETUP
    call fl_setup
  end
  if eq st ST_LOGIN
    call draw_login
  end
  if eq st ST_DESK
    call draw_windows fb
    call draw_preview fb
    ; while the app drawer is open the windows behind it step back
    sa = call mo_px mo.st_a
    if gt sa 7
      sa = shr sa 3
      ca = mul sa 4
      ca = shl ca 24
      wb = call wall_back
      ca = or ca wb
      y0 = shr H 2
      h0 = sub H y0
      call veil 0 y0 W h0 0 ca
    end
    call desk_trial
    call fl_bars
    call ov_draw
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
      bx = call clamp bx 0 W
      by = call clamp by 0 H
      x1 = add bx bw
      y1 = add by bh
      x1 = call clamp x1 0 W
      y1 = call clamp y1 0 H
      bw = sub x1 bx
      bh = sub y1 by
      if lt sa 255
        call snap_rect bx by bw bh
      end
      ; a drawer on its way out is only a picture: it takes no presses and no focus
      nh = call ux_mark
      call draw_start fb
      if eq s 0
        call ux_forget nh
      end
      if lt sa 255
        ab = shr sa 7
        ab = add sa ab
        call blend_rect bx by bw bh ab
      end
    end
  end
  if eq st ST_DESK
    call draw_menu fb
    om = call ov 0
    if eq om OV_MENU
      call menu_draw
    end
  end
  call ux_draw fb
  call apps_post fb
  call fl_over
  call cur_pick
  ci = call cursor_in_fb
  ; no pointer in the dark at the end
  dkk = call fl_nocur
  if ne dkk 0
    ci = 0
  end
  if ne ci 0
    call draw_cursor
  end
  call xfade_apply
endfn
