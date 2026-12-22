; input.p: events -> window manager and session state.
; event kinds: 1 move(x,y)  2 button down(x,y)  3 button up(x,y)  4 key(code, mods)
; mods: 1 super, 2 alt, 4 ctrl. Key codes: ASCII, 8 backspace, 13 enter, 27 esc,
;       200 left, 201 right, 202 up, 203 down, 204 F4.
const K_SUPER 255

fn pw_hash -> i64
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

fn wipe_pw
  p = static PB
  for i 0 128
    st8 p i 0
  end
  call gset G_PWLEN 0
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
  h = call pw_hash
  want = call gget G_PWHASH
  call wipe_pw
  if eq h want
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
    ql = call gget G_QLEN
    for a 1 NAPPS
      m = call app_matches a ql
      if ne m 0
        call launch a
        ret
      end
    end
    ret
  end
  if eq c 13
    for a 1 NAPPS
      m = call app_matches a ql
      if ne m 0
        call launch a
        ret
      end
    end
    ret
  end
  qb = static QB
  n = call edit_buf qb ql c 40
  call gset G_QLEN n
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
      fa = call wget f W_APP
      if eq fa 6
        call vega_key c
      else
        ; NeBoot's keyboard reports Enter as 10, the apps (and the simulator) use 13; VEGA takes 10
        ac = c
        if eq ac 10
          ac = 13
        end
        call apps_key f ac mods
      end
    end
  end
endfn

fn shell_key c:i64 mods:i64
  st = call gget G_STAGE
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
  call lq_wake x y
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

fn shell_down x:i64 y:i64
  call gset G_MX x
  call gset G_MY y
  call lq_drop x y 900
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
  s = call gget G_START
  if ne s 0
    sx = call sp_x
    sy = call sp_y
    dx = sub x sx
    dy = sub y sy
    if ult dx SP_W
      if ult dy SP_H
        ql = call gget G_QLEN
        if eq ql 0
          ry = sub dy 124
          if ult ry 360
            r = udiv ry 120
            cx = sub dx 32
            c = udiv cx 190
            if lt c 3
              a = mul r 3
              a = add a c
              a = add a 1
              if lt a NAPPS
                call launch a
              end
            end
          end
        end
        ret
      end
    end
    call gset G_START 0
  end
  ; taskbar
  tx0 = sub W TBW
  tx0 = shr tx0 1
  ty0 = sub H TASKBAND
  dx = sub x tx0
  if ge y ty0
    if lt y H
      ; Start tile and search pill
      if lt x 328
        call start_toggle
        ret
      end
      ; the agents open the Task Manager
      ax = sub W 480
      ax = sub x ax
      if ult ax 232
        call launch 9
        ret
      end
      i = NAPPS
      if ult dx TBW
        i = udiv dx TB_ITEM
      end
      if lt i NAPPS
        if eq i 0
          call taskbar_click 0
        else
          call taskbar_click i
        end
      end
      ret
    end
  end
  if lt y TOPH
    if lt x 44
      call start_toggle
    end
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
  if eq reg H_TITLE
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
  call wm_clients
  call wm_reap
  call vega_tick
  call vega_reflex_tick
  call agx_tick
endfn
