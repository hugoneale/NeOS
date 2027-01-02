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
  ; a look with a colour of its own for windows: the whole window has it
  v = call lk LK_CARD
  if ge v 0
    ret v
  end
  d = call th_dark
  c = 0xffffff
  if ne d 0
    c = call lc_tint 0x171615
  end
  ret c
endfn

fn ui_field -> i64
  v = call lk LK_FIELD
  if ge v 0
    ret v
  end
  ; a look with a colour of its own for windows: the whole window has it
  v = call lk LK_CARD
  if ge v 0
    v = call th_field
    ret v
  end
  d = call th_dark
  c = 0xffffff
  if ne d 0
    c = call lc_tint 0x2f2c2a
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

; the buttons of a window, and the colour of its title bar: apps/winbtn.p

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
  ; the colours and the form this window has of its own, for all that is drawn in it (shell/style.p)
  a = call wget id W_APP
  call sty_on LS_APPW a OF_WIN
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
  ; but a window may hang over the sides and the bottom, as far as it was dragged: what is outside is not drawn
  mx = sub W 64
  my = sub H TITLEH
  dk = call wm_docked id
  if eq dk 0
    lo = sub 64 w
    x = call clamp x lo mx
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
  mv = call sc_lift id
  ; the sheet of a window that fills the screen begins under the top bar (win_under in shell/wm.p)
  un = 0
  if eq dk 0
    un = call win_under y
  end
  sy = add y un
  sh = sub h un
  rad = call sheet_r sh
  mv = call sheet_z mv
  call raise_at x sy w sh rad mv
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
  ; or a ground the app has chosen for itself (ts_paper in shell/tabs.p): its colour, and how solid
  pv = call tw id TW_PAPER
  ph = call ts_has id
  if eq ph 0
    pv = 0
  end
  if ne pv 0
    surf = and pv 0xffffff
    ma = shr pv 24
    ma = and ma 255
  end
  xy = shl x 32
  yy = and sy 0xffffffff
  xy = or xy yy
  wh = shl w 32
  wh = or wh sh
  ma = call sheet_a surf mut ma xy wh
  call fxset FX_STR 300
  call material surf ma 16 3 rad
  call glass fb x sy w sh
  call sheet_depth x sy w sh ma
  base = shl id 12
  k = add base UX_BLOCK
  call ux_hit k x sy w sh
  ; the whole of it can be chosen while the layout is edited (shell/latui.p)
  wh = shl w 32
  wh = or wh sh
  call lt_thing LS_APPW a x sy wh id
  ; title bar: in the colour of the window in use (apps/winbtn.p), the app's tile, its name
  tx = add x 16
  ty = add y 11
  k = call app_tk a
  col = ink
  call wl_set 0 0
  call wl_set 1 0
  if eq lead id
    call wl_set 1 1
  else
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
  tabs = call ts_has id
  if eq dk 0
    un = call win_strip id
    un = or un tabs
    if eq un 0
      md = M_NORMAL
    end
  end
  ; its place for each thing (shell/latui.p), not while the top bar is the title bar or a panel has its own
  call wt_clear id
  if ne md M_MAX
    call wt_lay id x y w
  else
    if ne tabs 0
      call wt_lay id x y w
    end
  end
  if ne md M_MAX
    if eq tabs 0
      tc = call wl_bar
      if ge tc 0
        tx = add x 1
        ty = add y 1
        tw = sub w 2
        wr = sub rad 1
        wr = call imax wr 0
        sty_ = call pk wr tc 256
        call rrect tx ty tw 32 sty_
        ty = add y 20
        th = sub TITLEH 20
        sty_ = call pk 0 tc 256
        call rrect tx ty tw th sty_
        tc1 = add tc 1
        call wl_set 0 tc1
        col = call wl_read col tc
      end
    end
  end
  if ne tabs 0
    ; its tabs stand there instead (shell/tabrow.p)
    pmn = call pm_names id
    pmw = call pm_cover pmn
    call ts_draw id x y w h
    pmw = call pm_cover pmw
  end
  if eq dk 0
    call wt_draw id x y col
  end
  call wl_set 0 0
  ; the title says what the app is for (shell/tip.p)
  call cw_set id
  if ne dk 0
    call wt_dock id x y w
  end
  tw = sub w 150
  call tip_area 415 x y tw TITLEH
  call gset G_SEL id
  src = call ts_shown id
  ; tabs at the side: the app has what is right of them (shell/tabside.p)
  sd = call ts_side id
  cx = add x sd
  cw = sub w sd
  if lt cw 64
    cw = 64
  end
  hd = call apps_draw src cx y cw h a
  call gset G_SEL id
  if eq hd 0
    wh = shl h 16
    wh = or wh w
    call plain_app x y wh a id
  end
  if ne tabs 0
    call ts_seam id x y
    call ts_halfdraw id x y w h
  end
  if eq a A_CTL
    ny = add y h
    ny = add ny 12
    call notes_under id x ny w
  end
  md = call wget id W_MODE
  sz = call wm_docked id
  tb_ = call tab_on
  sz = or sz tb_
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
  call sty_off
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
; the menu bar: the NeOS mark and five menus. What is in them: bar_open in shell/ctx.p. Here only the two lists that open in their place:
; the messages (G_MENU 9) and the volume (10).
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
    call sty_on 0 0 OF_MENU
    call desk_vol
    call sty_off
    ret
  end
  if eq om G_MENU_PM
    call pm_list
    ret
  end
endfn

; ---------------------------------------------------------------- taskbar and Start fused with Spotlight
const TB_X0 430
const TB_ITEM 48
const TBW 480

; agent character i (0 Quack, 1 Gremlin, 2 Wrench, 3 Town Crier, 4 Sparkplug): 48 px, 4 animation frames per mood
; mood 0 asleep, 1 idle, 2 working
fn agent_sprite i:i64 mood:i64 x:i64 y:i64
  t = call tick_real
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
  k = call app_tk a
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
    call share_win
  end
  ; the screen stands still for a screenshot (shell/snip.p)
  gw = call scg_draw
  if ne gw 0
    call shell_tail fb
    ret
  end
  gw = call gf_win
  if ne gw 0
    ; a game fills the screen: nothing else is painted, and nothing can be pressed
    call ux_clear
    call cur_clear
    call gf_draw
    call scd_draw
    call scg_freeze
    call apps_post fb
    call share_draw
    call xfade_apply
    call share_frame
    ret
  end
  ; a mode covers the desktop: its shell and the switcher are all there is, and the desktop paints nothing (shell/mode.p)
  mdm = call mds_cur
  if ne mdm 0
    call ux_clear
    call cur_clear
    mdm = call mds_draw
    call scd_draw
    call np_over
    call shell_tail fb
    ret
  end
  call wallpaper fb t
  call ux_clear
  call cur_clear
  if eq st ST_SETUP
    call fl_setup
  end
  if eq st ST_LOGIN
    call draw_login
    call np_lock
  end
  tb_ = call tab_on
  if eq st ST_DESK
    call tab_fit
    if ne tb_ 0
      call tab_draw fb
    else
      call tl_desk
      call draw_windows fb
      call draw_preview fb
    end
    ; while Start is open the windows behind it step back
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
    ; Start is the bottom bar grown tall: it is drawn with the bars (shell/desk.p)
    call sty_on 0 0 OF_MENU
    call full_draw
    call sty_off
    if ne tb_ 0
      call tab_bars
    else
      call fl_bars
    end
    pmn = call pm_on
    pmw = call pm_cover pmn
    call ov_draw
    pmw = call pm_cover pmw
  end
  if eq st ST_DESK
    call ani_menus fb
    ; the tools of Edit layout, over all that can be changed (shell/edit.p)
    call ey_draw
  end
  if eq st ST_DESK
    ; the switcher between the modes: the logo in the corner, and its list (shell/mode.p)
    call mds_over
    ; the cards of new messages (shell/notepop.p)
    call np_draw
  end
  ; the card of a screenshot, and the ones kept on top (shell/snipcard.p)
  call scd_draw
  call shell_tail fb
endfn

; what ends every frame: the controls' marks, the pointer, the fade
fn shell_tail fb:buf
  call share_draw
  call ux_draw fb
  call cy_draw
  call scg_freeze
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
  call share_frame
endfn
