; input.p: events -> window manager and session state.
; event kinds: 1 move(x,y)  2 button down(x,y)  3 button up(x,y)  4 key(code, mods)
; mods: 1 super, 2 alt, 4 ctrl, 8 shift. Key codes: ASCII, 8 backspace, 13 enter, 27 esc,
;       200 left, 201 right, 202 up, 203 down, 204 F4.
const K_SUPER 255

; a quick 64-bit mix of the typed password: how accounts were stored before Argon2id
fn pw_mix -> i64
  p = static PB
  n = call gget G_PWLEN
  h = 0xcbf29ce484222325
  for i 0 n
    c = ld8 p i
    h = xor h c
    h = mul h 0x100000001b3
  end
  ret h
endfn

; what is stored for the typed password. In the OS pw_slow runs Argon2id over the typing buffer (boot/os.p); the builds that keep
; nothing, the simulator and the stand-alone NeBoot, hand the quick value back
fn pw_hash -> i64
  h = call pw_mix
  h = call pw_slow h
  ret h
endfn

; 1 when the typed password is the account's. An account from before Argon2id is stored the new way once its password was right
fn pw_ok -> i64
  want = call gget G_PWHASH
  h = call pw_hash
  if eq h want
    ret 1
  end
  o = call pw_mix
  if eq o want
    call gset G_PWHASH h
    ret 1
  end
  ret 0
endfn

fn wipe_pw
  p = static PB
  for i 0 128
    st8 p i 0
  end
  call gset G_PWLEN 0
endfn

; a point on the screen as a point on the wallpaper, which is 1920 x 1080 and centred
fn wall_x x:i64 -> i64
  w = call gget G_W
  d = sub 1920 w
  d = shr d 1
  r = add x d
  ret r
endfn

fn wall_y y:i64 -> i64
  h = call gget G_H
  d = sub 1080 h
  d = shr d 1
  r = add y d
  ret r
endfn

fn shell_init
  call mo_init
  call xfade_init
  call gset G_LSTAGE 99
  call gset G_W SW
  call gset G_H SH
  call gset G_STAGE ST_SETUP
  call gset G_STEP 0
  call gset G_MX 640
  call gset G_MY 360
  call gset G_NEXTZ 0
  call gset G_FOCUS 0
  call fx_font
  call apps_init
  call vega_init
  call agx_start
endfn

fn start_toggle
  s = call gget G_START
  if eq s 0
    call gset G_START 1
  else
    call gset G_START 0
  end
  call gset G_QLEN 0
  call gset G_DTAB 0
endfn

fn launch app:i64
  id = call wm_find app
  if eq id 0
    id = call wm_open app
  else
    call wm_restore id
  end
  call gset G_START 0
  call gset G_QLEN 0
endfn

; taskbar item i: 0 = Start, 1..6 = apps
fn taskbar_click i:i64
  if eq i 0
    call start_toggle
    ret
  end
  call gset G_START 0
  id = call wm_find i
  if eq id 0
    call wm_open i
    ret
  end
  m = call wget id W_MIN
  f = call gget G_FOCUS
  if ne m 0
    call wm_restore id
    ret
  end
  if eq f id
    call wm_minimise id
  else
    call wm_raise id
  end
endfn

; ---------------------------------------------------------------- text entry into a static buffer
; appends printable c, handles backspace; returns the new length
fn edit_buf b:buf n:i64 c:i64 mx:i64 -> i64
  if eq c 8
    if gt n 0
      n = sub n 1
    end
    ret n
  end
  if ge c 32
    if le c 126
      if lt n mx
        st8 b n c
        n = add n 1
      end
    end
  end
  ret n
endfn

fn do_enter_setup
  st = call gget G_STEP
  if eq st 2
    n = call gget G_PWLEN
    if eq n 0
      ret
    end
    h = call pw_hash
    call gset G_PWHASH h
    call wipe_pw
    call gset G_HAS_ACCT 1
  end
  if eq st 5
    call gset G_STAGE ST_LOGIN
    call gset G_BAD 0
    ret
  end
  st = add st 1
  call gset G_STEP st
endfn

; wipe preference 1: too many failed sign-ins erase the account and start the guide again
fn wipe_device
  call gset G_HAS_ACCT 0
  call gset G_PWHASH 0
  call gset G_NAMELEN 0
  call gset G_STEP 0
  call gset G_STAGE ST_SETUP
  call gset G_BAD 0
  call pref_set P_FAILS 0
  call pref_set P_WIPE 0
endfn

fn do_enter_login
  lk = call pref_get 4
  now = call mo_clock
  if lt now lk
    ret
  end
  n = call gget G_PWLEN
  ; Enter on an empty field is not an attempt
  if eq n 0
    ret
  end
  ok = call pw_ok
  call wipe_pw
  if eq ok 1
    call gset G_STAGE ST_DESK
    call gset G_BAD 0
    call pref_set P_FAILS 0
    nt = call pref_get P_NOTIPS
    if eq nt 0
      id = call wm_open 0
    end
  else
    call gset G_BAD 1
    f = call pref_get P_FAILS
    f = add f 1
    call pref_set P_FAILS f
    wm = call wipe_mode
    if eq wm 3
      d = f
      if gt d 10
        d = 10
      end
      d = shl 1 d
      d = mul d 1000
      now = call mo_clock
      d = add d now
      call pref_set 4 d
    end
    if eq wm 1
      if ge f 5
        call wipe_device
      end
    end
  end
endfn

fn toggle_pref k:i64
  v = call pref_get k
  v = sub 1 v
  call pref_set k v
endfn

; clicks on the preference rows of the guide (step 3 and 4) and of Settings
fn setup_rows_click x:i64 y:i64
  st = call gget G_STEP
  H = call gget G_H
  cy = shr H 1
  cx = call card_cx
  dx = sub x cx
  dx = add dx 190
  if ge dx 380
    ret
  end
  if lt st 3
    ret
  end
  if gt st 4
    ret
  end
  for r 0 3
    ry = mul r 56
    ry = add ry cy
    ry = sub ry 74
    dy = sub y ry
    if ult dy 50
      if eq st 3
        w = add r 1
        call pref_set P_WIPE w
      end
      if eq st 4
        if eq r 0
          call toggle_pref P_NOLAVA
        end
        if eq r 1
          call toggle_pref P_NOTIPS
        end
      end
    end
  end
endfn

fn settings_click id:i64 x:i64 y:i64
  wx = call wget id W_X
  wy = call wget id W_Y
  dx = sub x wx
  dy = sub y wy
  dx = sub dx 28
  if ge dx 560
    ret
  end
  if lt dx 0
    ret
  end
  dy = sub dy 210
  if lt dy 0
    ret
  end
  r = udiv dy 36
  if lt r 3
    w = add r 1
    call pref_set P_WIPE w
  end
  if eq r 3
    call toggle_pref P_NOLAVA
  end
endfn

fn key_setup c:i64
  if eq c 10
    call do_enter_setup
    ret
  end
  if eq c 13
    call do_enter_setup
    ret
  end
  st = call gget G_STEP
  if eq st 3
    if ge c 49
      if le c 51
        w = sub c 48
        call pref_set P_WIPE w
      end
    end
    if eq c 202
      w = call wipe_mode
      w = sub w 1
      if lt w 1
        w = 1
      end
      call pref_set P_WIPE w
    end
    if eq c 203
      w = call wipe_mode
      w = add w 1
      if gt w 3
        w = 3
      end
      call pref_set P_WIPE w
    end
  end
  if eq st 4
    if eq c 49
      call toggle_pref P_NOLAVA
    end
    if eq c 50
      call toggle_pref P_NOTIPS
    end
  end
  if eq st 1
    nb = static NB
    n = call gget G_NAMELEN
    n = call edit_buf nb n c 32
    call gset G_NAMELEN n
  end
  if eq st 2
    pb = static PB
    n = call gget G_PWLEN
    n = call edit_buf pb n c 64
    call gset G_PWLEN n
  end
endfn

fn key_login c:i64
  if eq c 10
    call do_enter_login
    ret
  end
  if eq c 13
    call do_enter_login
    ret
  end
  pb = static PB
  n = call gget G_PWLEN
  n = call edit_buf pb n c 64
  call gset G_PWLEN n
  call gset G_BAD 0
endfn

fn key_start c:i64
  if eq c 27
    call gset G_START 0
    ret
  end
  ql = call gget G_QLEN
  if eq c 10
    call dr_go
    ret
  end
  if eq c 13
    call dr_go
    ret
  end
  qb = static QB
  n = call edit_buf qb ql c 40
  call gset G_QLEN n
endfn

; 0..3 for the keys 1..4, with or without Shift; -1 otherwise
fn screen_digit c:i64 -> i64
  d = sub 0 1
  if ge c 49
    if le c 52
      d = sub c 49
    end
  end
  if eq c 33
    d = 0
  end
  if eq c 64
    d = 1
  end
  if eq c 35
    d = 2
  end
  if eq c 36
    d = 3
  end
  ret d
endfn

fn key_desk c:i64 mods:i64
  s = call gget G_START
  f = call gget G_FOCUS
  if eq c K_SUPER
    call start_toggle
    ret
  end
  if eq mods 4
    if eq c 32
      call start_toggle
      ret
    end
  end
  ; Super+1..4 shows a virtual screen; with Shift the focused window goes there too
  msu = and mods 1
  if ne msu 0
    scr = call screen_digit c
    if ge scr 0
      msh = and mods 8
      if ne msh 0
        if ne f 0
          call wm_send f scr
          ret
        end
      end
      call wm_screen scr
      ret
    end
  end
  if eq mods 1
    if eq c 116
      id = call wm_open 3
      call wm_tile
      ret
    end
    if eq c 106
      call wm_tile
      ret
    end
    if ge c 200
      if le c 203
        if ne f 0
          d = sub c 200
          call wm_arrow f d
        end
      end
    end
    ret
  end
  if eq mods 2
    if ge c 204
      if ne f 0
        call wm_close f
      end
    end
    ret
  end
  if ne s 0
    call key_start c
  else
    if ne f 0
      ; NeBoot's keyboard reports Enter as 10, the apps (and the simulator) use 13
      ac = c
      if eq ac 10
        ac = 13
      end
      call apps_key f ac mods
    end
  end
endfn

; left and right move the focused slider by one step; 1 when the key was used
fn key_nudge kf:i64 c:i64 -> i64
  d = 0
  if eq c 200
    d = -5
  end
  if eq c 201
    d = 5
  end
  if eq d 0
    ret 0
  end
  id = and kf 4095
  win = shr kf 12
  set = -1
  if eq win 0
    if eq id UX_VSL
      set = S_VOL
    end
  end
  if ne win 0
    a = call wget win W_APP
    if eq a A_CTL
      if eq id 20
        set = S_BRIGHT
      end
    end
    if eq a A_PERS
      r = call pers_nudge id d
      ret r
    end
    if eq a A_SET
      if eq id 20
        set = S_BRIGHT
      end
      if eq id 22
        set = S_VOL
      end
    end
  end
  if lt set 0
    ret 0
  end
  lo = 0
  if eq set S_BRIGHT
    lo = 20
  end
  v = call ss_get set
  v = add v d
  v = call clamp v lo 100
  call ss_put set v
  ret 1
endfn

fn shell_key c:i64 mods:i64
  st = call gget G_STAGE
  if eq c 9
    free = 0
    if ne st ST_DESK
      free = 1
    end
    mc = and mods 4
    if ne mc 0
      free = 1
    end
    s = call gget G_START
    if ne s 0
      free = 1
    end
    om = call gget G_MENU
    if ne om 0
      free = 1
    end
    f = call gget G_FOCUS
    if eq f 0
      free = 1
    end
    if eq free 1
      ms = and mods 8
      if ne ms 0
        call ux_prev
      else
        call ux_next
      end
      ret
    end
  end
  if eq c 27
    om = call gget G_MENU
    kf = call gget G_KF
    or_ = add om kf
    if ne or_ 0
      call gset G_MENU 0
      call gset G_KF 0
      ret
    end
    ; a docked panel is put away
    dr = call gget G_START
    f = call gget G_FOCUS
    if ne f 0
      dk = call wm_docked f
      if ne dr 0
        dk = 0
      end
      if ne dk 0
        call wm_minimise f
        ret
      end
    end
  end
  kf = call gget G_KF
  if ne kf 0
    n = call key_nudge kf c
    if eq n 1
      ret
    end
    act = 0
    if eq c 10
      act = 1
    end
    if eq c 13
      act = 1
    end
    if eq act 1
      ; the ring stays where it is, so the next press or Tab carries on from here
      r = call ux_enter
      if eq r 1
        ret
      end
    end
    call gset G_KF 0
  end
  if eq st ST_SETUP
    call key_setup c
  end
  if eq st ST_LOGIN
    call key_login c
  end
  if eq st ST_DESK
    call key_desk c mods
  end
endfn

; ---------------------------------------------------------------- pointer
fn snap_zone x:i64 y:i64 -> i64
  W = call gget G_W
  H = call gget G_H
  z = 0
  if le x 3
    z = M_LEFT
    if le y 200
      z = M_TL
    end
    if ge y 520
      z = M_BL
    end
  end
  r = sub W 4
  if ge x r
    z = M_RIGHT
    if le y 200
      z = M_TR
    end
    if ge y 520
      z = M_BR
    end
  end
  if le y TOPH
    if eq z 0
      z = M_MAX
    end
  end
  ret z
endfn

fn shell_move x:i64 y:i64
  call gset G_MX x
  call gset G_MY y
  wx = call wall_x x
  wy = call wall_y y
  call lq_wake wx wy
  b = call gget G_BTN
  if ne b 0
    k = call ux_slide x
    if ne k 0
      ret
    end
  end
  om = call gget G_MENU
  if ne om 0
    k = call ux_key x y
    t = sub k UX_MENUT
    if ult t 7
      t = add t 1
      call gset G_MENU t
    end
  end
  d = call gget G_DRAG
  if eq d 0
    ret
  end
  k = call gget G_DKIND
  if eq k 1
    m = call wget d W_MODE
    if ne m M_NORMAL
      ; leaving a snap: restore the old size and keep the grab proportional
      w = call wget d W_RW
      h = call wget d W_RH
      call wset d W_MODE M_NORMAL
      call wset d W_W w
      call wset d W_H h
      call wset d W_PEND 0
      ox = shr w 1
      call gset G_DOX ox
      call gset G_DOY 18
      call pn_keep d M_NORMAL
    end
    ox = call gget G_DOX
    oy = call gget G_DOY
    nx = sub x ox
    ny = sub y oy
    if lt ny TOPH
      ny = TOPH
    end
    call wset d W_X nx
    call wset d W_Y ny
    z = call snap_zone x y
    pa = call wget d W_APP
    pa = call pn_is pa
    if ne pa 0
      ; a panel dropped at a side docks there; it has no other snapped states
      W = call gget G_W
      hx = shr W 1
      if eq z M_MAX
        z = 0
      end
      if ne z 0
        z = M_DOCKL
        if gt x hx
          z = M_DOCKR
        end
      end
    end
    call gset G_PREVIEW z
  end
  if eq k 2
    wx = call wget d W_X
    wy = call wget d W_Y
    w = sub x wx
    h = sub y wy
    if lt w MINW
      w = MINW
    end
    if lt h MINH
      h = MINH
    end
    call wm_configure d w h
  end
endfn

; a press shows at once (the control sinks, the liquid ripples); nothing acts until the button comes up on it
fn shell_down x:i64 y:i64
  call gset G_MX x
  call gset G_MY y
  wx = call wall_x x
  wy = call wall_y y
  call lq_drop wx wy 900
  key = call ux_key x y
  call gset G_PRESS key
  call gset G_BTN 1
  call gset G_PX x
  call gset G_PY y
  call gset G_KF 0
  st = call gget G_STAGE
  if ne st ST_DESK
    ret
  end
  s = call gget G_START
  if ne s 0
    ret
  end
  om = call gget G_MENU
  if ne om 0
    ret
  end
  H = call gget G_H
  ty0 = sub H TASKBAND
  if ge y ty0
    ret
  end
  if lt y TOPH
    ret
  end
  h = call wm_hit x y
  id = shr h 4
  reg = and h 15
  if eq id 0
    ret
  end
  call wm_raise id
  if eq reg H_TITLE
    ; twice on a title bar within 400 ms: maximise or restore
    now = call mo_clock
    last = call gget G_CLICKT
    lw = call gget G_CLICKW
    call gset G_CLICKT now
    call gset G_CLICKW id
    if eq lw id
      dt = sub now last
      if lt dt 400
        call gset G_CLICKW 0
        call wm_toggle_max id
        ret
      end
    end
    wx = call wget id W_X
    wy = call wget id W_Y
    ox = sub x wx
    oy = sub y wy
    call gset G_DRAG id
    call gset G_DKIND 1
    call gset G_DOX ox
    call gset G_DOY oy
  end
  if eq reg H_GRIP
    m = call wget id W_MODE
    if eq m M_NORMAL
      call gset G_DRAG id
      call gset G_DKIND 2
    end
  end
endfn

fn settings_open sec:i64
  call launch 4
  id = call wm_find 4
  if ne id 0
    call as_set id SS_SEC sec
  end
endfn

fn power_do i:i64
  call gset G_START 0
  if eq i 0
    call gset G_STAGE ST_LOGIN
    call gset G_BAD 0
    ret
  end
  ; unsaved work is asked about first
  w = call apps_unsaved
  if ne w 0
    call wm_restore w
    call wm_close w
    ret
  end
  ; restart (1) and shut down (2) belong to the host, which reads G_POWER
  call gset G_POWER i
endfn

fn menu_do m:i64 i:i64
  why = call menu_why m i
  if ne why 0
    ret
  end
  f = call gget G_FOCUS
  if eq m 0
    if eq i 0
      call settings_open 8
    end
    if eq i 1
      call launch 4
    end
  end
  if eq m 6
    call power_do i
  end
  if eq m 1
    if eq i 0
      call launch 1
    end
    if eq i 1
      call launch 5
    end
    if eq i 2
      call launch 3
    end
    if eq i 3
      call wm_close f
    end
  end
  if eq m 2
    if eq i 0
      call apps_key f 115 4
    end
    if eq i 1
      call apps_key f 102 4
    end
  end
  if eq m 3
    if eq i 0
      v = call ss_get S_DARK
      v = sub 1 v
      call ss_put S_DARK v
    end
    if eq i 1
      call toggle_pref P_NOLAVA
    end
    if eq i 2
      call set_flip S_REDUCE
      v = call ss_get S_REDUCE
      v = mul v 11
      v = add v 1
      call mo_speed_set v
    end
    if eq i 3
      call launch 9
    end
  end
  if eq m 4
    if eq i 0
      call wm_minimise f
    end
    if eq i 1
      call wm_toggle_max f
    end
    if eq i 2
      call wm_tile
    end
    if eq i 5
      t = call wm_ontop f
      t = xor t 1
      call wm_set_ontop f t
      ret
    end
    if eq i 6
      call wm_toggle_dock f
      ret
    end
    if ge i 3
      n = call wm_screen_now
      n = add n 1
      n = urem n NSCR
      if eq i 3
        call wm_screen n
      else
        call wm_send f n
      end
    end
  end
  if eq m 5
    if eq i 0
      call launch_welcome
    end
    if eq i 1
      call start_toggle
    end
  end
endfn

fn launch_welcome
  id = call wm_find 0
  if eq id 0
    id = call wm_open 0
  else
    call wm_restore id
  end
endfn

fn shell_click x:i64 y:i64 key:i64
  st = call gget G_STAGE
  H = call gget G_H
  W = call gget G_W
  if ne st ST_DESK
    ; buttons in setup and login are all "Enter"
    cy = shr H 1
    by = add cy 110
    dy = sub y by
    cx = call card_cx
    dx = sub x cx
    dx = add dx 100
    if ult dy 46
      if ult dx 200
        if eq st ST_SETUP
          call do_enter_setup
        end
      end
    end
    if eq st ST_SETUP
      call setup_rows_click x y
    end
    ret
  end
  id = and key 4095
  if ge id UX_OFF
    if lt id 2048
      ret
    end
  end
  om = call gget G_MENU
  if eq om 0
    ; only the shell's own controls (window 0): an app's ids overlap them
    own = id
    ow = shr key 12
    if ne ow 0
      own = 0
    end
    mine = call desk_click own x y
    if eq mine 1
      ret
    end
  end
  if eq om 10
    own = id
    ow = shr key 12
    if ne ow 0
      own = 0
    end
    mine = call vol_click own x
    if eq mine 1
      ret
    end
  end
  if ne om 0
    call gset G_MENU 0
    if eq om 9
      ni = sub id UX_NOTE
      if ult ni 5
        call note_open ni
        ret
      end
    end
    ni = sub id UX_ITEM
    if ult ni 8
      m = sub om 1
      call menu_do m ni
      ret
    end
    t = sub id UX_MENUT
    if ult t 7
      t = add t 1
      if ne t om
        call gset G_MENU t
      end
    end
    ret
  end
  kw = shr key 12
  if eq kw 0
    t = sub id UX_MENUT
    if ult t 7
      t = add t 1
      call gset G_MENU t
      call gset G_START 0
      ret
    end
    t = sub id UX_PIN
    if ult t NAPPS
      if ne id 0
        call launch t
        ret
      end
    end
    if eq id UX_CLOCK
      call settings_open 6
      ret
    end
    t = sub id UX_AGENT
    if ult t 5
      call launch 9
      ret
    end
    t = sub id UX_DOCK
    if ult t NAPPS
      call taskbar_click t
      ret
    end
    if eq id UX_START
      call start_toggle
      ret
    end
    if eq id UX_SEARCH
      call start_toggle
      ret
    end
  end
  s = call gget G_START
  if ne s 0
    sx = call sp_x
    sy = call sp_y
    dx = sub x sx
    dy = sub y sy
    if ult dx SP_W
      if ult dy SP_H
        ret
      end
    end
    call gset G_START 0
  end
  if lt y TOPH
    ret
  end
  ty0 = sub H TASKBAND
  if ge y ty0
    ret
  end
  h = call wm_hit x y
  id = shr h 4
  reg = and h 15
  if eq id 0
    ret
  end
  call wm_raise id
  if eq reg H_BODY
    call apps_click id x y
    ret
  end
  if eq reg H_CLOSE
    call wm_close id
    ret
  end
  if eq reg H_MAX
    call wm_toggle_max id
    ret
  end
  if eq reg H_MIN
    call wm_minimise id
    ret
  end
  if eq reg H_PIN
    t = call wm_ontop id
    t = xor t 1
    call wm_set_ontop id t
    ret
  end
endfn

fn shell_up x:i64 y:i64
  d = call gget G_DRAG
  if ne d 0
    k = call gget G_DKIND
    if eq k 1
      p = call gget G_PREVIEW
      if ne p 0
        call wm_set_mode d p
      end
    end
  end
  call gset G_DRAG 0
  call gset G_PREVIEW 0
  call gset G_BTN 0
  if ne d 0
    ret
  end
  ; a slider follows the pointer wherever it goes, so the end of the drag is one more step of it
  k = call ux_slide x
  if ne k 0
    call gset G_PRESS 0
    ret
  end
  ; act only where the press began: sliding off a control cancels it
  key = call ux_key x y
  want = call gget G_PRESS
  call gset G_PRESS 0
  if ne key want
    ret
  end
  if eq key 0
    px = call gget G_PX
    py = call gget G_PY
    dx = sub x px
    dy = sub y py
    dx = add dx 8
    dy = add dy 8
    if uge dx 16
      ret
    end
    if uge dy 16
      ret
    end
  end
  call shell_click x y key
endfn

fn shell_event kind:i64 a:i64 b:i64
  t = call gget G_TICK
  call gset G_LASTIN t
  call vega_note_event
  if eq kind 1
    call shell_move a b
  end
  if eq kind 2
    call shell_down a b
  end
  if eq kind 3
    call shell_up a b
  end
  if eq kind 4
    call shell_key a b
  end
endfn

fn shell_tick
  t = call gget G_TICK
  t = add t 1
  call gset G_TICK t
  call mo_step
  call apps_tick
  call desk_tick
  call wm_clients
  call wm_reap
  call vega_tick
  call vega_reflex_tick
  call agx_tick
  call dev_watch
endfn
