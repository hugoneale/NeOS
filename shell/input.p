; input.p: events -> window manager and session state.
; event kinds: 1 move(x,y)  2 button down(x,y)  3 button up(x,y)  4 key(code, mods)
; mods: 1 super, 2 alt, 4 ctrl, 8 shift. Key codes: ASCII, 8 backspace, 13 enter, 27 esc,
;       200 left, 201 right, 202 up, 203 down, 204 F4, 208 Home, 209 Print Screen, 253 Super let go after Super+comma,
;       254 Alt let go after Alt+Tab, 210 Page Up, 211 Page Down, 214 End, 216 the menu key or Shift+F10. Events 5 and 6 are the right button down and up,
;       7 the wheel (how many turns, up counts up). A window hears of the wheel as key 212 (up) or 213 (down), the turns in
;       bits 8 and up of mods. 205 F2, 206 F3, 207 F4, 217 F6, 218 to 233 the other F keys and the ones for sound and light (shell/fkeys.p).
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
  ; nobody has touched anything yet: the time without a touch (the lock, apps/apps.p) is counted from here
  t = call tick_real
  call gset G_LASTIN t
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
  call snap_init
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
  call gset G_DVIEW 0
  call gset G_DTAB 0
  call gset G_DPAGE 0
  call gset G_DSEL 0
  call gset G_DSTALE 1
endfn

; the window it is in, or 0: no more windows fit, and the user has been told
fn launch app:i64 -> i64
  id = call wm_find app
  if eq id 0
    id = call wm_open app
  else
    call wm_restore id
  end
  call gset G_START 0
  call ov_close
  ret id
endfn

; taskbar item i: 0 = Start, 1..6 = apps
fn taskbar_click i:i64
  call ov_set 17 i
  call ov_set 8 0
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
  m = call tab_on
  if ne m 0
    call wm_raise id
    ret
  end
  if eq f id
    call wm_minimise id
  else
    call wm_raise id
  end
endfn


fn do_enter_setup
  st = call gget G_STEP
  if eq st 2
    n = call gget G_PWLEN
    if eq n 0
      ; back again after choosing one: it stays
      k = call gget G_HAS_ACCT
      if eq k 0
        ret
      end
    else
      h = call pw_hash
      call gset G_PWHASH h
      call wipe_pw
      call gset G_HAS_ACCT 1
    end
  end
  if eq st 5
    call gset G_STAGE ST_LOGIN
    call gset G_BAD 0
    ret
  end
  st = add st 1
  call gset G_STEP st
endfn

; the choice in the first-time guide: its words say five
fn wipe_guide w:i64
  if eq w 1
    call ss_put S_WIPEN 5
  end
  call wipe_set w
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
  call lgw_set 3 0
  if eq ok 1
    call login_rest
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
    if ne wm 1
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
      m = call ss_get S_WIPEN
      if ge f m
        call wipe_now
      end
      d = add f 1
      if eq d m
        ; one try left: say so
        call gset G_BAD 2
      end
    end
  end
endfn

fn toggle_pref k:i64
  v = call pref_get k
  v = sub 1 v
  call pref_set k v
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
        call wipe_guide w
      end
    end
    if eq c 202
      w = call wipe_mode
      w = sub w 1
      if lt w 1
        w = 1
      end
      call wipe_guide w
    end
    if eq c 203
      w = call wipe_mode
      w = add w 1
      if gt w 3
        w = 3
      end
      call wipe_guide w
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
    n = call ln_edit nb n 32 c
    call gset G_NAMELEN n
  end
  if eq st 2
    pb = static PB
    n = call gget G_PWLEN
    n = call ln_secret pb n 64 c
    call gset G_PWLEN n
  end
endfn

fn key_login c:i64
  u = call login_key c
  if ne u 0
    ret
  end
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
  n = call ln_secret pb n 64 c
  call gset G_PWLEN n
  call gset G_BAD 0
endfn

fn key_start c:i64
  r = call tl_key c
  if ne r 0
    ret
  end
  ql = call gget G_QLEN
  if eq c 27
    ; first what is typed goes, then Start
    if ne ql 0
      call gset G_QLEN 0
      call gset G_DSTALE 1
      ret
    end
    call gset G_START 0
    ret
  end
  if eq c 10
    call dr_go
    ret
  end
  if eq c 13
    call dr_go
    ret
  end
  ; the best match stands right above the line that is typed in, the others above it: up goes on to the next. While nothing is typed
  ; they turn the pages of the apps, and so do left and right
  if ne ql 0
    if eq c 202
      call ds_move 1
      ret
    end
    if eq c 203
      m = sub 0 1
      call ds_move m
      ret
    end
  end
  if eq ql 0
    if eq c 200
      c = 202
    end
    if eq c 201
      c = 203
    end
  end
  if eq c 202
    m = sub 0 1
    call dr_turn m
    ret
  end
  if eq c 203
    call dr_turn 1
    ret
  end
  qb = static QB
  n = call ln_edit qb ql 100 c
  if ne n ql
    call gset G_DSEL 0
    call gset G_DSTALE 1
  end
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

; 1 where the focused window takes typing, so that Ctrl with left and right stays with the text
fn typing f:i64 -> i64
  if eq f 0
    ret 0
  end
  a = call wget f W_APP
  if eq a A_EDIT
    ret 1
  end
  if eq a A_TERM
    ret 1
  end
  if eq a A_NOTE
    ret 1
  end
  if eq a A_HIVE
    ret 1
  end
  if eq a A_CAL
    ret 1
  end
  if eq a A_JEPA
    ret 1
  end
  if eq a A_DEV
    ret 1
  end
  r = call ua_get f UA_PROG
  if ne r 0
    ret 1
  end
  ret 0
endfn

; Win+Up right after Win+Down brings the window back
fn key_arrow f:i64 d:i64
  last = call ov 14
  if eq d 2
    if ne last 0
      h = call win_here last
      if ne h 0
        m = call wget last W_MIN
        if eq m 1
          call ov_set 14 0
          call wm_restore last
          ret
        end
      end
    end
  end
  if ne f 0
    m = call wget f W_MIN
    if eq m 0
      call wm_arrow f d
    end
  end
endfn

; the keys that go with Super (Windows key), alone or with Shift or Ctrl. 1 when the key was one of them
fn key_super c:i64 mods:i64 -> i64
  f = call gget G_FOCUS
  ; Super+1..4 shows a virtual screen; with Shift the focused window goes there too
  scr = call screen_digit c
  if ge scr 0
    n = call scr_count
    if ge scr n
      ret 1
    end
    msh = and mods 8
    if ne msh 0
      if ne f 0
        call wm_send f scr
        ret 1
      end
    end
    call wm_screen scr
    ret 1
  end
  if eq c 9
    call tv_toggle
    ret 1
  end
  if eq mods 5
    ; Super+Ctrl: virtual desktops
    if eq c 100
      call scr_new
      ret 1
    end
    if eq c 200
      call scr_step -1
      ret 1
    end
    if eq c 201
      call scr_step 1
      ret 1
    end
    if eq c 204
      c = 207
    end
    if eq c 207
      n = call wm_screen_now
      call scr_close n
      ret 1
    end
    ret 0
  end
  if eq mods 9
    if eq c 202
      if ne f 0
        d = call wm_docked f
        if eq d 0
          m = call wget f W_MODE
          if ne m M_MAX
            call wm_set_mode f M_TALL
          end
        end
      end
      ret 1
    end
    if eq c 203
      if ne f 0
        m = call wget f W_MODE
        if eq m M_TALL
          call wm_set_mode f M_NORMAL
        end
      end
      ret 1
    end
    if eq c 77
      call min_back 0
      ret 1
    end
    if eq c 109
      call min_back 0
      ret 1
    end
    ret 0
  end
  if ne mods 1
    ret 0
  end
  if ge c 200
    if le c 203
      d = sub c 200
      call key_arrow f d
      ret 1
    end
  end
  ; Super+B: bars that hide come and go
  kb = or c 32
  if eq kb 98
    call bars_peek
    ret 1
  end
  if eq c 118
    call cl_toggle
    ret 1
  end
  if eq c 46
    call em_toggle
    ret 1
  end
  if eq c 116
    ; a panel that is open would lie over the new window and take what is typed for it
    call gset G_START 0
    call ov_close
    id = call wm_open 3
    call wm_tile
    ret 1
  end
  if eq c 106
    call wm_tile
    ret 1
  end
  if eq c 100
    call gset G_START 0
    call show_desktop
    ret 1
  end
  if eq c 109
    call gset G_START 0
    call min_all 0 0
    ret 1
  end
  if eq c 208
    if ne f 0
      call wm_others f
    end
    ret 1
  end
  if eq c 122
    if ne f 0
      call fly_key_open f
    end
    ret 1
  end
  if eq c 44
    call ov_set 13 1
    ret 1
  end
  ret 0
endfn

fn key_desk c:i64 mods:i64
  s = call tab_hear c mods
  if ne s 0
    ret
  end
  s = call gget G_START
  f = call gget G_FOCUS
  if eq c K_SUPER
    om = call ov 0
    if ne om 0
      call ov_close
    end
    call start_toggle
    ret
  end
  if eq mods 4
    if eq c 32
      call start_toggle
      ret
    end
  end
  msu = and mods 1
  if ne msu 0
    r = call key_super c mods
    ret
  end
  if eq mods 2
    ; F4: 207 from the keyboard, 204 from the simulator
    k4 = call either c 204 207
    if ne k4 0
      if ne f 0
        call wm_close f
      end
    end
    if eq c 32
      if ne f 0
        x = call wget f W_X
        y = call wget f W_Y
        y = add y 44
        call menu_open f x y
      end
    end
    if eq c 27
      call sw_cycle
    end
    ret
  end
  if ne s 0
    ; Ctrl+Z: what a line just did is taken back (shell/smart.p)
    if eq c 122
      z = and mods 4
      if ne z 0
        z = call iq_done
        if ne z 0
          call ds_also
          ret
        end
      end
    end
    call key_start c
  else
    if ne f 0
      ; NeBoot's keyboard reports Enter as 10, the apps (and the simulator) use 13
      ac = c
      if eq ac 10
        ac = 13
      end
      ; Ctrl with an arrow snaps, as Super does; while text is typed, left and right stay with the text
      if eq mods 4
        if ge c 200
          if le c 203
            own = 0
            if le c 201
              own = call typing f
            end
            if eq own 0
              d = sub c 200
              call key_arrow f d
              ret
            end
          end
        end
      end
      ; the tabs of the window (shell/tabhand.p), then its app
      own = call ts_key f ac mods
      if ne own 0
        ret
      end
      call apps_key f ac mods
    else
      if eq mods 4
        if eq c 202
          call key_arrow 0 2
        end
      end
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
      if eq id 21
        set = S_VOL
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
  call ln_mods mods
  ; Ctrl+Alt+Home: the look NeOS comes with, whatever a theme did (apps/themes.p)
  if eq c 208
    if eq mods 6
      st = call gget G_STAGE
      if eq st ST_DESK
        r = call tm_normal
        r = call lk_keep
        ret
      end
    end
  end
  call tip_keyed
  call gset G_CMODS 0
  st = call cy_key c
  if ne st 0
    ret
  end
  ; volume, play, brightness, and F1 to F12 (shell/fkeys.p)
  st = call fk_key c mods
  if ne st 0
    ret
  end
  if eq c 27
    st = call ts_escape
    if ne st 0
      ret
    end
  end
  ; tabs are searched (shell/tabside.p)
  st = call ts_fkey c mods
  if ne st 0
    ret
  end
  st = call gget G_STAGE
  if eq c 253
    call ov_set 13 0
    ret
  end
  ; a question of apps/share.p is open, or Super+Esc ends what it shows
  shk = call share_key c mods
  if ne shk 0
    ret
  end
  ; Super+Shift+P: privacy mode, wherever one is (apps/priv.p)
  if eq st ST_DESK
    if eq mods 9
      lc = or c 32
      if eq lc 112
        call pm_flip
        ret
      end
    end
  end
  ; a game fills the screen: it gets the keys, but not the desktop's own (apps/game.p)
  used = call gf_key c mods
  if ne used 0
    ret
  end
  ; the switcher between the modes, and the shell of the mode in front (shell/mode.p)
  used = call nl_key c mods
  if ne used 0
    ret
  end
  used = call mds_key c mods
  if ne used 0
    ret
  end
  if eq st ST_DESK
    ; Alt+Tab, and Ctrl+Alt+Tab which stays open
    if eq c 9
      ma = and mods 2
      if ne ma 0
        o = call ov 0
        if ne o OV_ALT
          if ne o OV_STICKY
            back = and mods 8
            mc = and mods 4
            kind = OV_ALT
            if ne mc 0
              kind = OV_STICKY
            end
            call sw_open kind back
            ret
          end
        end
      end
    end
    ; the menu key, or Shift+F10: what the right button does, for the window in front
    if eq c 216
      call ctx_bykey
      ret
    end
    ; F6 (Shift+F6 back) goes round the controls as Ctrl+Tab does, also in a window with tabs, where that is for the tabs
    if eq c 217
      back = and mods 8
      if ne back 0
        call ux_prev
      else
        call ux_next
      end
      ret
    end
    used = call ov_key c mods
    if ne used 0
      ret
    end
    used = call lt_key c mods
    if ne used 0
      ret
    end
    used = call chg_key c mods
    if ne used 0
      ret
    end
    if eq c 254
      ret
    end
  end
  if eq c 9
    if eq st ST_DESK
      ; Ctrl+Tab goes to the next tab, in a window that has more than one
      f = call gget G_FOCUS
      s = call gget G_START
      om = call gget G_MENU
      s = or s om
      if ne s 0
        f = 0
      end
      used = call ts_key f c mods
      if ne used 0
        ret
      end
    end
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
      ; with something typed, Tab alone hands it to VEGA (shell/find.p)
      ql = call gget G_QLEN
      if ne ql 0
        if eq mods 0
          call ds_ask
          ret
        end
      end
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
; where a window dragged to x y would snap: a zone (shell/snap.p), M_MAX for the whole screen, or 0
fn snap_zone x:i64 y:i64 -> i64
  W = call gget G_W
  H = call gget G_H
  r = sub W 4
  ; the outer fifths of the two sides are the corners
  fifth = call wa_h
  fifth = udiv fifth 5
  top = call toph
  ylo = add top fifth
  yhi = call taskband
  yhi = sub H yhi
  yhi = sub yhi fifth
  if le x 3
    if le y ylo
      ret 0x1060
    end
    if ge y yhi
      ret 0x2160
    end
    ret 0x2060
  end
  if ge x r
    if le y ylo
      ret 0x10c6
    end
    if ge y yhi
      ret 0x21c6
    end
    ret 0x20c6
  end
  top = call imax top 3
  if le y top
    ret M_MAX
  end
  ret 0
endfn

; what letting go here would do to the dragged window d
fn snap_preview d:i64 x:i64 y:i64 -> i64
  pa = call wget d W_APP
  pa = call pn_is pa
  if ne pa 0
    ; a panel dropped at a side docks there; it has no other snapped states
    z = call snap_zone x y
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
    ret z
  end
  b = call bar_on x y
  if ne b 0
    bx = call bar_x
    dx = sub x bx
    top = call toph
    dy = sub y top
    dy = sub dy 4
    h = call fly_at dx dy 1
    if ne h 0
      h = sub h 1
      l = udiv h 8
      j = urem h 8
      z = call lay_zone l j
      ; which layout it came from, for what is offered next
      call ov_set 15 h
      ret z
    end
  end
  call ov_set 15 -1
  z = call snap_zone x y
  ret z
endfn

fn shell_move x:i64 y:i64
  call tip_moved x y
  call gset G_MX x
  call gset G_MY y
  wx = call wall_x x
  wy = call wall_y y
  call lq_wake wx wy
  k = call tab_move x
  if ne k 0
    ret
  end
  k = call lt_move x y
  if ne k 0
    ret
  end
  ; a tab, or a window of tabs, in the hand (shell/tabhand.p)
  k = call ts_move x y
  if ne k 0
    ret
  end
  b = call gget G_BTN
  if ne b 0
    k = call tl_drag x y
    if ne k 0
      ret
    end
    k = call ux_slide x
    if ne k 0
      ret
    end
    k = call cy_move x y
    if ne k 0
      ret
    end
  end
  call bar_hover x y
  call fly_hover x y
  call pv_hover x y
  d = call gget G_DRAG
  if eq d 0
    ret
  end
  k = call gget G_DKIND
  if eq k 1
    ; a press that has not moved yet drags nothing
    px = call gget G_PX
    py = call gget G_PY
    mx = sub x px
    my = sub y py
    mx = add mx 4
    my = add my 4
    m = call wget d W_MODE
    if ne m M_NORMAL
      if ult mx 9
        if ult my 9
          ret
        end
      end
      ; leaving a snap: restore the old size and keep the grab proportional
      w = call wget d W_RW
      h = call wget d W_RH
      call wset d W_MODE M_NORMAL
      call wset d W_W w
      call wset d W_H h
      call wset d W_PEND 0
      call grp_set d 0
      ox = shr w 1
      call gset G_DOX ox
      call gset G_DOY 18
      call ts_loose d
      call pn_keep d M_NORMAL
    end
    ox = call gget G_DOX
    oy = call gget G_DOY
    nx = sub x ox
    ny = sub y oy
    top = call toph
    if lt ny top
      ny = top
    end
    call wset d W_X nx
    call wset d W_Y ny
    z = call snap_preview d x y
    call gset G_PREVIEW z
    call shake_move d x
  end
  if ge k H_EDGE
    call rsz_move x y
  end
endfn

; a press shows at once (the control sinks, the liquid ripples); nothing acts until the button comes up on it
fn shell_down x:i64 y:i64
  call gset G_MX x
  call gset G_MY y
  call tip_away
  wx = call wall_x x
  wy = call wall_y y
  call lq_drop wx wy 900
  key = call ux_key x y
  call gset G_PRESS key
  call gset G_BTN 1
  call gset G_PX x
  call gset G_PY y
  call gset G_KF 0
  call ts_fend
  st = call gget G_STAGE
  if ne st ST_DESK
    ret
  end
  ; what apps/share.p asks or says lies over everything
  s = call share_mine key
  if ne s 0
    ret
  end
  ; a mode covers the desktop, or the list of modes is open: nothing of the desktop is held or dragged (shell/mode.p)
  s = call mds_busy
  if ne s 0
    ret
  end
  ; the handle between two apps, and the keyboard on the screen (shell/tablet.p)
  s = call tab_down key
  if ne s 0
    ret
  end
  ; while the layout is edited a press takes hold of an element (shell/latui.p)
  s = call lt_down x y
  if ne s 0
    ret
  end
  s = call gget G_START
  if ne s 0
    r = call tl_down key x y
    ret
  end
  om = call gget G_MENU
  if ne om 0
    ret
  end
  o = call ov 0
  if eq o OV_FLY
    used = call fly_down x y
    if ne used 0
      call gset G_PRESS 0
      call gset G_BTN 0
      call ov_set 16 1
      ret
    end
    o = 0
  end
  if eq o OV_PEEK
    o = 0
  end
  if ne o 0
    ; a window picked up in Task View can be dropped on a desktop
    if eq o OV_TASK
      t = sub key UX_TV
      if ult t 16
        call ov_set 8 t
      end
    end
    ret
  end
  ty0 = call dock_head
  if ge y ty0
    ret
  end
  h = call wm_hit x y
  top = call bar_foot
  if lt y top
    ; the free part of the top bar is the title bar of a window that fills the screen
    if ne key 0
      ret
    end
    f = call wm_barwin
    if eq f 0
      ret
    end
    h = shl f 8
    h = or h H_TITLE
  end
  id = shr h 8
  reg = and h 255
  ; the list of messages stands on the desktop, over whatever window is there (shell/notes.p)
  nl = call notes_at key
  cp = call chg_at x y
  nl = or nl cp
  if ne nl 0
    ret
  end
  if eq id 0
    ret
  end
  call wm_raise id
  if ge reg H_EDGE
    ; an edge or a corner: twice on the top or the bottom edge makes the window as tall as the screen
    mask = sub reg H_EDGE
    tb = and mask 12
    if ne tb 0
      again = call double_click id
      if ne again 0
        m = call wget id W_MODE
        if eq m M_TALL
          call wm_set_mode id M_NORMAL
        else
          if eq m M_NORMAL
            call wm_set_mode id M_TALL
          end
        end
        ret
      end
    end
    m = call wget id W_MODE
    if eq m M_TALL
      ; from as tall as the screen only the sides change
      mask = and mask 3
      if eq mask 0
        ret
      end
    end
    call rsz_start id mask
    call gset G_DRAG id
    dk = add H_EDGE mask
    call gset G_DKIND dk
  end
  if eq reg H_TITLE
    tab = call ts_down id x y
    if ne tab 0
      ret
    end
    ; twice on a title bar within 400 ms: maximise or restore
    again = call double_click id
    if ne again 0
      call wm_toggle_max id
      ret
    end
    ; on the Tablet an app stays where it stands
    m = call tab_on
    if ne m 0
      ret
    end
    m = call wget id W_MODE
    if eq m M_NORMAL
      call wm_keep_rect id
    end
    wx = call wget id W_X
    wy = call wget id W_Y
    ox = sub x wx
    oy = sub y wy
    call gset G_DRAG id
    call gset G_DKIND 1
    call gset G_DOX ox
    call gset G_DOY oy
    call shake_start x
  end
endfn

fn double_click id:i64 -> i64
  now = call mo_clock
  last = call gget G_CLICKT
  lw = call gget G_CLICKW
  call gset G_CLICKT now
  call gset G_CLICKW id
  if eq lw id
    dt = sub now last
    if lt dt 400
      call gset G_CLICKW 0
      ret 1
    end
  end
  ret 0
endfn

; the right button: a menu for whatever is under the pointer (shell/ctx.p)
fn shell_right x:i64 y:i64
  call gset G_MX x
  call gset G_MY y
  st = call gget G_STAGE
  if ne st ST_DESK
    ret
  end
  s = call nl_right x y
  if ne s 0
    ret
  end
  s = call mds_busy
  if ne s 0
    ret
  end
  s = call ux_key x y
  s = call share_mine s
  if ne s 0
    ret
  end
  call ctx_right x y
endfn

; the middle button closes a tab
fn shell_middle x:i64 y:i64
  call gset G_MX x
  call gset G_MY y
  st = call gget G_STAGE
  s = call gget G_START
  om = call gget G_MENU
  o = call ov 0
  s = or s om
  s = or s o
  if ne st ST_DESK
    s = 1
  end
  if eq s 0
    k = call cy_middle x y
    if eq k 0
      call ts_middle x y
    end
  end
endfn

fn settings_open sec:i64
  call launch 4
  id = call wm_find 4
  if ne id 0
    call set_show id sec
    ; Settings as a program of its own keeps its page itself: tell it (prog/rt.p, app_show)
    call ua_show id sec
  end
endfn

fn power_do i:i64
  call gset G_START 0
  if eq i 0
    ; the desktop sinks away, then the sign-in screen arrives (shell/flow.p)
    call fl_lock
    ret
  end
  if eq i 3
    ; sleep: the sign-in screen is what shows on waking; the host (boot/os.p) darkens the screen and waits. Nothing is closed
    st = call gget G_STAGE
    if eq st ST_DESK
      call gset G_STAGE ST_LOGIN
      call gset G_BAD 0
    end
    call gset G_POWER 3
    ret
  end
  ; unsaved work is asked about first
  w = call apps_unsaved
  if ne w 0
    call wm_restore w
    call wm_close w
    ret
  end
  ; files that are not on the drive would be gone: the first time, the bell opens and says so instead. Asked again, it is done
  sv = call sys_get SYS_SAVE
  sv = and sv 1
  if ne sv 0
    h = call sys_get SYS_SAVEHELD
    if eq h 0
      call sys_set SYS_SAVEHELD 1
      call gset G_MENU 9
      ret
    end
  end
  ; restart (1) and shut down (2) belong to the host, which reads G_POWER
  ; ... once the film of leaving has played (shell/flow.p)
  call fl_power i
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
    call welcome_click key
    ret
  end
  used = call share_mine key
  if ne used 0
    used = call share_click key
    ret
  end
  ; the switcher between the modes takes its own presses, and in a mode every other one is the shell's (shell/mode.p)
  used = call np_click key
  if ne used 0
    ret
  end
  used = call mds_click x y
  if ne used 0
    ret
  end
  used = call tab_click key
  if ne used 0
    ret
  end
  id = and key 4095
  if ge id UX_OFF
    if lt id 2048
      ret
    end
  end
  used = call ov_click key
  if ne used 0
    ret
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
    mine = call tl_click own x y
    if eq mine 1
      ret
    end
  end
  if eq om G_MENU_PM
    own = id
    ow = shr key 12
    if ne ow 0
      own = 0
    end
    mine = call pm_click own
    if eq own UX_BLOCK
      mine = 1
    end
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
      own = shr key 12
      if eq own 0
        used = call notes_click id
        if ne used 0
          ; it stays open for what is answered or cleared in it
          if eq used 2
            call gset G_MENU 9
          end
          ret
        end
      end
    end
    t = sub id UX_MENUT
    if ult t 7
      call bar_open t
    end
    ret
  end
  kw = shr key 12
  if eq kw 0
    t = sub id UX_MENUT
    if ult t 7
      call bar_open t
      ret
    end
    t = sub id UX_PIN
    if ult t NAPPS
      call launch t
      ret
    end
    if eq id UX_CLOCK
      call launch A_CAL
      ret
    end
    t = sub id UX_AGENT
    if ult t 5
      call launch 9
      ret
    end
    t = call dock_of id
    if ne t 0
      call taskbar_click t
      ret
    end
    if eq id UX_START
      call start_toggle
      ret
    end
    if eq id UX_SEARCH
      ; the line stays where it is when Start opens: a press on it then is a press into it
      s = call gget G_START
      if eq s 0
        call start_toggle
      end
      ret
    end
  end
  s = call gget G_START
  if ne s 0
    sx = call sp_x
    sy = call sp_y
    dx = sub x sx
    dy = sub y sy
    sw = call sp_w
    sh = call sp_h
    if ult dx sw
      if ult dy sh
        ret
      end
    end
    ; while the desktop's tiles are changed, a press beside them changes nothing
    e = call tl_edit
    if eq e 2
      ret
    end
    call gset G_START 0
  end
  top = call bar_foot
  if lt y top
    ret
  end
  ty0 = call dock_head
  if ge y ty0
    ret
  end
  h = call wm_hit x y
  id = shr h 8
  reg = and h 255
  if eq id 0
    ret
  end
  call wm_raise id
  if eq reg H_BODY
    ; what is pressed may answer with a menu, as New in Files does
    call ctx_await id x y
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

; let go of a dragged window over a place it snaps to
fn drop_snap d:i64 p:i64
  if eq p M_MAX
    call wm_set_mode d p
    ret
  end
  if le p M_DOCKL
    call wm_set_mode d p
    ret
  end
  h = call ov 15
  if ge h 0
    l = udiv h 8
    j = urem h 8
    call snap_to d l j
    ret
  end
  call wm_zone d p
  call sa_after d
endfn

fn shell_up x:i64 y:i64
  c = call tab_up
  if ne c 0
    call gset G_PRESS 0
    call gset G_BTN 0
    ret
  end
  c = call lt_up x y
  if ne c 0
    call gset G_PRESS 0
    call gset G_BTN 0
    ret
  end
  ; a tile that was held (shell/tiles.p)
  c = call tl_drop x y
  if ne c 0
    call gset G_PRESS 0
    call gset G_BTN 0
    ret
  end
  ; files that were carried (shell/carry.p)
  c = call cy_up x y
  if ne c 0
    call gset G_PRESS 0
    call gset G_BTN 0
    ret
  end
  c = call ts_up x y
  if ne c 0
    call gset G_PRESS 0
    call gset G_BTN 0
    ret
  end
  sw = call ov 16
  if ne sw 0
    ; the press was taken by the flyout
    call ov_set 16 0
    call gset G_BTN 0
    ret
  end
  o = call ov 0
  if eq o OV_TASK
    w = call ov 8
    if gt w 0
      call ov_set 8 0
      k = call ux_key x y
      t = sub k UX_DK
      if ult t 8
        call wm_screen_put w t
        cur = call wm_screen_now
        call wm_screen_settle cur
        call gset G_PRESS 0
        call gset G_BTN 0
        ret
      end
    end
  end
  d = call gget G_DRAG
  if ne d 0
    k = call gget G_DKIND
    if eq k 1
      p = call gget G_PREVIEW
      if ne p 0
        call drop_snap d p
      else
        call wm_within d
      end
    end
    if ge k H_EDGE
      call rsz_end d y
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
  ; a message pushed aside on the Tablet (shell/notelist.p)
  k = call nl_up x
  call gset G_PRESS 0
  if ne k 0
    ret
  end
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

; the wheel turned n steps: it belongs to the window under the pointer, in front or not. Menus and the full-screen views have no use for it
fn shell_wheel n:i64
  call tip_away
  st = call gget G_STAGE
  if ne st ST_DESK
    ret
  end
  s = call gget G_START
  if ne s 0
    ret
  end
  g = call nl_wheel n
  if ne g 0
    ret
  end
  om = call gget G_MENU
  if ne om 0
    ret
  end
  o = call ov 0
  if eq o OV_CLIPS
    call cl_wheel n
    ret
  end
  if eq o OV_EMOJI
    call em_wheel n
    ret
  end
  if ne o 0
    ret
  end
  x = call gget G_MX
  y = call gget G_MY
  h = call wm_hit x y
  w = shr h 8
  ; in a mode the wheel is its shell's (shell/mode.p)
  s = call mds_cur
  if eq s 0
    g = call tab_wheel n
    if ne g 0
      ret
    end
  end
  if ne s 0
    w = call mds_win s
    g = call mgh_on
    if ne g 0
      w = g
    end
  end
  if eq w 0
    ret
  end
  c = 212
  if lt n 0
    c = 213
    n = sub 0 n
  end
  if gt n 20
    n = 20
  end
  n = shl n 8
  k = shr n 8
  if eq c 213
    k = sub 0 k
  end
  k = call ts_wheel w x k
  if ne k 0
    ret
  end
  call apps_key w c n
endfn

fn shell_event kind:i64 a:i64 b:i64
  t = call tick_real
  call gset G_LASTIN t
  call rs_touch kind
  call vega_note_event
  ; Print Screen, and everything while the screen stands still for it (shell/snip.p)
  gw = call scg_event kind a b
  if ne gw 0
    ret
  end
  if ne kind 4
    gw = call gf_win
    if ne gw 0
      ; nothing of the desktop can be pressed: the game asks where the pointer is (kernel/game.p)
      call gset G_MX a
      call gset G_MY b
      ret
    end
  end
  if eq kind 1
    call shell_move a b
  end
  if eq kind 2
    call shell_down a b
  end
  if eq kind 3
    call shell_up a b
  end
  if eq kind 5
    call shell_right a b
  end
  if eq kind 7
    call shell_wheel a
  end
  if eq kind 8
    call shell_middle a b
  end
  if eq kind 4
    call shell_key a b
  end
endfn

fn shell_tick
  t = call gget G_TICK
  t = add t 1
  call gset G_TICK t
  ; Reduce motion holds however it was set: here, by a helper, on another computer, or before the last restart
  k = call ss_get S_REDUCE
  k = mul k 11
  k = add k 1
  call mo_speed_set k
  call mo_step
  call start_anim
  call login_anim
  call fk_tick
  call fl_poll
  call apps_tick
  call desk_tick
  call ov_tick
  call wm_clients
  call wm_reap
  call ts_tick
  call se_tick
  call cy_tick
  call tab_tick
  call scg_tick
  call vega_tick
  call vega_reflex_tick
  call agst_tick
  call brst_tick
  call agx_tick
  call dev_watch
  call due_tick
endfn
