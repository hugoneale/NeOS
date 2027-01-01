; wm.p: the NeOS window manager and session state, written in P-Type.
; Compositor model (Wayland-like): the shell owns all geometry. A change of size is a *configure*
; (serial + size); the client acknowledges the serial and *commits*, and only then is the new size
; applied. Moves and snaps never need a client round trip. Layers, bottom to top: wallpaper,
; windows (by z), top bar, taskbar, start/spotlight overlay, cursor.
static G 512
static WT 2048
static QB 128
static PB 128
static DIE 128
const WMAXW 16
; SW and SH (frame size) are defined by the host: sim/sim_linux.p or boot/hw.p
; session fields (G)
const G_STAGE 0
const G_STEP 1
const G_FOCUS 2
const G_MX 3
const G_MY 4
const G_DRAG 5
const G_DKIND 6
const G_DOX 7
const G_DOY 8
const G_START 9
const G_QLEN 10
const G_TICK 11
const G_NEXTZ 12
const G_PWLEN 13
const G_NAMELEN 14
const G_PREVIEW 15
const G_SERIAL 16
const G_W 17
const G_H 18
const G_PWHASH 19
const G_BAD 20
const G_HAS_ACCT 21
const G_DIRTY 22
const G_SEL 23
const G_SR 24
const G_SC 25
const G_SA 26
const G_LSTAGE 27
const G_LASTIN 40
const G_NET 34
; G_HM: wall clock pushed in by the host, hours*100+minutes+1; 0 = no clock (the simulator), shown as 9:41
const G_HM 35
; G_DAY: today as days since 1 January 1970, plus one; 0 = the date is not known
const G_DAY 51
; the keys held down with the last click: 4 Ctrl, 8 Shift (as in shell/input.p)
const G_CMODS 63
; G_NET: network status pushed in by the host (kernel net_status): 0 no adapter, 1 adapter without an address, 2 connected, 3 connected and the gateway answers
; stages
const ST_SETUP 0
const ST_LOGIN 1
const ST_DESK 2
; window fields (WT, 16 qwords per window, id 1..15)
const W_USED 0
const W_X 1
const W_Y 2
const W_W 3
const W_H 4
const W_MODE 5
const W_MIN 6
const W_Z 7
const W_APP 8
const W_RX 9
const W_RY 10
const W_RW 11
const W_RH 12
const W_SER 13
const W_ACK 14
const W_PEND 15
; modes
const M_NORMAL 0
const M_MAX 1
const M_LEFT 2
const M_RIGHT 3
const M_TL 4
const M_TR 5
const M_BL 6
const M_BR 7
; a panel: docked to the right or the left side of the screen, inside a small margin. Only the panel apps use these
const M_DOCKR 8
const M_DOCKL 9
const DOCKM 10
; snapped into a zone that is not a half or a quarter (shell/snap.p), and as tall as the screen
const M_ZONE 10
const M_TALL 11
; layout
const TOPH 66
; what the dock keeps free at the foot of the screen: its icons and what stands around them (shell/desk.p)
fn taskband -> i64
  ; the Tablet has a dock of its own, and the keyboard on the screen in its place (shell/tablet.p)
  v = call tab_on
  if ne v 0
    v = call tab_band
    ret v
  end
  v = call lk_or LK_DOCK_SIZE 42
  v = add v 30
  ret v
endfn

; Screen sizes (Settings > System > Screen size). The layout follows G_W and G_H, so every panel and window fits.
fn res_w i:i64 -> i64
  if eq i 1
    ret 1600
  end
  if eq i 2
    ret 1360
  end
  if eq i 3
    ret 1280
  end
  ret 1920
endfn

fn res_h i:i64 -> i64
  if eq i 1
    ret 900
  end
  if eq i 2
    ret 768
  end
  if eq i 3
    ret 720
  end
  ret 1080
endfn


; preferences chosen in the first-time guide and in Settings
static PREF 64
const P_NOLAVA 1
const P_NOTIPS 2
const P_FAILS 3

fn pref_get k:i64 -> i64
  p = static PREF
  v = ld64 p k
  ret v
endfn

fn pref_set k:i64 v:i64
  p = static PREF
  st64 p k v
endfn

; 1 the drive's key is destroyed after S_WIPEN wrong passwords, 2 only when the owner says so (Settings), 3 never (the default).
; Settings keeps it as S_WIPE: 0 never, 1, 2
fn wipe_mode -> i64
  m = call ss_get S_WIPE
  if eq m 0
    m = 3
  end
  ret m
endfn

; choose a mode, and let NeBoot know: it is written on the drive, where it is read before any password is asked for
fn wipe_set m:i64
  if gt m 2
    m = 0
  end
  call ss_put S_WIPE m
  call wipe_tell
endfn

fn wipe_tell
  m = call ss_get S_WIPE
  n = call ss_get S_WIPEN
  v = shl m 8
  v = or v n
  v = or v 0x10000
  call gset G_NESEC v
endfn

; a new password for the drive: 0 and 1 the lengths of the current and the new one, their bytes from 16 and from 80. The host answers in
; G_NESR and clears both
static NPW 144

fn drive_pw_ask
  call gset G_NESR 0
  call gset G_NESEC 0x40000
endfn

; destroy the drive's key now, then start again: nothing on the drive can be read any more, by anyone
; a recovery key for the drive (1), or none any more (0): the drive's password is in NPW, and the new key comes back there
fn drive_rk_ask make:i64
  call gset G_NESR 0
  v = 0x100000
  if ne make 0
    v = 0x80000
  end
  call gset G_NESEC v
endfn
fn wipe_now
  call gset G_NESEC 0x20000
endfn
const TITLEH 44
const BTNW 46
const MINW 260
const MINH 160
; hit regions
const H_NONE 0
const H_TITLE 1
const H_CLOSE 2
const H_MAX 3
const H_MIN 4
const H_BODY 5
const H_PIN 7
; 16 + edges: the pointer is on an edge or a corner that changes the size (E_L E_R E_T E_B in shell/snap.p)
const H_EDGE 16

fn gget k:i64 -> i64
  g = static G
  r = ld64 g k
  ret r
endfn

fn shell_net_set v:i64
  call gset G_NET v
endfn

fn shell_time_set hm:i64
  v = add hm 1
  call gset G_HM v
endfn

fn shell_day_set d:i64
  v = add d 1
  call gset G_DAY v
endfn

fn gset k:i64 v:i64
  g = static G
  st64 g k v
endfn

fn wget id:i64 f:i64 -> i64
  t = static WT
  i = shl id 4
  i = add i f
  r = ld64 t i
  ret r
endfn

fn wset id:i64 f:i64 v:i64
  t = static WT
  i = shl id 4
  i = add i f
  st64 t i v
endfn

; a window that is closing stays in the table while it fades; it is invisible to every query until it is reaped
fn wm_dying id:i64 -> i64
  d = static DIE
  r = ld64 d id
  ret r
endfn

fn wm_reap
  d = static DIE
  for id 1 WMAXW
    f = ld64 d id
    if ne f 0
      a = call win_alpha id
      if eq a 0
        call wset id W_USED 0
        st64 d id 0
      end
    end
  end
endfn

; ---------------------------------------------------------------- virtual screens
; Four screens to begin with, up to eight (shell/switch.p). Every window lives on one, or on all of them; W_MIN 2 means "on a screen that is not showing", so drawing, clicks
; and focus skip it the way they skip a minimised window (W_MIN 1).
static WSCR 128
static WALL 128
static WCUR 8

fn wm_screen_now -> i64
  c = static WCUR
  r = ld64 c 0
  ret r
endfn

fn wm_screen_of id:i64 -> i64
  t = static WSCR
  r = ld64 t id
  ret r
endfn

; 1 when screen n has a window on it
fn wm_screen_used n:i64 -> i64
  for i 1 WMAXW
    u = call wget i W_USED
    dy = call wm_dying i
    if ne dy 0
      u = 0
    end
    if ne u 0
      s = call wm_screen_of i
      if eq s n
        ret 1
      end
    end
  end
  ret 0
endfn

; a window shown on every screen goes where the screen goes
fn wm_every id:i64 -> i64
  t = static WALL
  r = ld64 t id
  ret r
endfn

fn wm_every_set id:i64 on:i64
  t = static WALL
  st64 t id on
endfn

fn wm_screen_put id:i64 n:i64
  t = static WSCR
  st64 t id n
endfn

fn wm_screen n:i64
  ; the Tablet has one screen with every window on it
  cur = call tab_on
  if ne cur 0
    ret
  end
  cur = call wm_screen_now
  if eq n cur
    ret
  end
  call wm_screen_settle n
endfn

fn wm_screen_settle n:i64
  c = static WCUR
  st64 c 0 n
  now = call mo_clock
  for i 1 WMAXW
    u = call wget i W_USED
    dy = call wm_dying i
    if ne dy 0
      u = 0
    end
    if ne u 0
      ev = call wm_every i
      if ne ev 0
        call wm_screen_put i n
      end
      s = call wm_screen_of i
      m = call wget i W_MIN
      if eq s n
        if eq m 2
          call wset i W_MIN 0
          call anim_win_show now i
        end
      else
        if eq m 0
          call wset i W_MIN 2
          call anim_win_hide now i
        end
      end
    end
  end
  call gset G_MENU 0
  call gset G_START 0
  t = call wm_top_visible
  call gset G_FOCUS t
endfn

; take a window to screen n and go there with it
fn wm_send id:i64 n:i64
  t = static WSCR
  st64 t id n
  call wm_screen n
  call wm_raise id
endfn

; ---------------------------------------------------------------- always on top, and panels
; A panel is an ordinary window in the mode M_DOCKR or M_DOCKL, so everything a window can do a panel can do too.
static WTOP 128
const ZTOP 1048576

fn wm_ontop id:i64 -> i64
  t = static WTOP
  r = ld64 t id
  ret r
endfn

fn wm_set_ontop id:i64 on:i64
  t = static WTOP
  st64 t id on
  f = call gget G_FOCUS
  call wm_raise id
  call gset G_FOCUS f
endfn

fn wm_docked id:i64 -> i64
  m = call wget id W_MODE
  r = 0
  if ge m M_DOCKR
    if le m M_DOCKL
      r = 1
    end
  end
  ret r
endfn

; where a docked window stands: x; off = 1 for the place just past the edge it slides in from
fn dock_x id:i64 w:i64 off:i64 -> i64
  m = call wget id W_MODE
  W = call gget G_W
  if eq m M_DOCKR
    if ne off 0
      ret W
    end
    x = sub W w
    x = sub x DOCKM
    ret x
  end
  if ne off 0
    x = sub 0 w
    ret x
  end
  ret DOCKM
endfn

; one panel a side: docking one puts away the one that was there
fn dock_alone id:i64
  md = call wget id W_MODE
  sc = call wm_screen_of id
  for i 1 WMAXW
    if ne i id
      u = call wget i W_USED
      dy = call wm_dying i
      if ne dy 0
        u = 0
      end
      mn = call wget i W_MIN
      if eq mn 1
        u = 0
      end
      m = call wget i W_MODE
      s = call wm_screen_of i
      if ne u 0
        if eq m md
          if eq s sc
            call wm_minimise i
          end
        end
      end
    end
  end
endfn

; slide a docked window out past its edge; it is on its way to being hidden
fn dock_out id:i64
  d = call wm_docked id
  if eq d 0
    ret
  end
  w = call wget id W_W
  x = call dock_x id w 1
  call wset id W_X x
endfn

fn dock_in id:i64
  d = call wm_docked id
  if eq d 0
    ret
  end
  w = call wget id W_W
  x = call dock_x id w 0
  call wset id W_X x
  call dock_alone id
endfn

; panel to window and back; the panel remembers which it was
fn wm_toggle_dock id:i64
  a = call wget id W_APP
  d = call wm_docked id
  if ne d 0
    call wm_set_mode id M_NORMAL
  else
    m = call pn_side a
    call wm_set_mode id m
  end
endfn

; ---------------------------------------------------------------- work area
fn wa_y -> i64
  ret TOPH
endfn

fn wa_h -> i64
  h = call gget G_H
  h = sub h TOPH
  tb = call taskband
  h = sub h tb
  ret h
endfn

; how much of the title strip of a window at y is under the top bar: all of it when it fills the screen, part of it on the way
fn win_under y:i64 -> i64
  u = sub TOPH y
  u = call clamp u 0 TITLEH
  ret u
endfn

; how much of the title strip of a window that fills the screen has nothing to show and goes under the top bar. An app that keeps
; something of its own up there answers 0 here and stands below the bar whole
fn win_strip id:i64 -> i64
  ; its tabs stand there, with its buttons at their end (shell/tabrow.p)
  t = call ts_has id
  if ne t 0
    ret 0
  end
  ret TITLEH
endfn

; the window whose title and buttons the top bar shows: the one in front when it fills the screen, 0 for none
fn wm_barwin -> i64
  f = call gget G_FOCUS
  if eq f 0
    ret 0
  end
  m = call wget f W_MODE
  if ne m M_MAX
    ret 0
  end
  m = call wget f W_MIN
  if ne m 0
    ret 0
  end
  un = call win_strip f
  if eq un 0
    ret 0
  end
  ret f
endfn

; ---------------------------------------------------------------- configure / ack / commit
fn wm_configure id:i64 w:i64 h:i64
  s = call gget G_SERIAL
  s = add s 1
  call gset G_SERIAL s
  call wset id W_SER s
  p = shl w 16
  p = or p h
  call wset id W_PEND p
endfn

; the client side of the protocol: acknowledge the newest configure
fn wm_ack id:i64
  s = call wget id W_SER
  call wset id W_ACK s
endfn

; apply the pending size if the client acknowledged the latest serial
fn wm_commit id:i64
  s = call wget id W_SER
  a = call wget id W_ACK
  if eq s a
    p = call wget id W_PEND
    if ne p 0
      w = shr p 16
      h = and p 0xffff
      call wset id W_W w
      call wset id W_H h
      call wset id W_PEND 0
    end
  end
endfn

; simulated clients: every window answers every configure at once
fn wm_clients
  for id 1 WMAXW
    u = call wget id W_USED
    if ne u 0
      call wm_ack id
      call wm_commit id
    end
  end
endfn

; ---------------------------------------------------------------- lifecycle and z-order
fn wm_raise id:i64
  z = call gget G_NEXTZ
  z = add z 1
  call gset G_NEXTZ z
  tp = call wm_ontop id
  if ne tp 0
    z = add z ZTOP
  end
  call wset id W_Z z
  call gset G_FOCUS id
endfn

fn wm_open app:i64 -> i64
  ; an app that lives inside a panel now (VEGA, in the Hive) opens that panel instead
  id = call pn_instead app
  if ne id 0
    ret id
  end
  ; the shell of a mode is not a window among the others: opening it goes to its mode (shell/mode.p)
  id = call mds_may_open app
  if eq id 0
    id = call mds_of app
    call mds_go id
    ret 0
  end
  ; a number no app has opens nothing (the numbers have gaps: tools/genapps.py)
  h = call app_has app
  if eq app A_MOVE
    h = 1
  end
  if eq h 0
    ret 0
  end
  id = 0
  for i 1 WMAXW
    u = call wget i W_USED
    if eq u 0
      if eq id 0
        id = i
      end
    end
  end
  if eq id 0
    ; every place is taken: the user is told, whatever it was that opened it (shell/notes.p)
    call full_say app
    ret 0
  end
  ; what is opened is noticed, when the user has asked for that (apps/habits.p)
  call hb_seen app
  call tr_step 0 app 0
  n = 0
  for i 1 WMAXW
    u = call wget i W_USED
    if ne u 0
      n = add n 1
    end
  end
  off = mul n 34
  x = add 120 off
  y = add 70 off
  sz = call app_size app
  aw = shr sz 16
  ah = and sz 65535
  ; a window opens inside the work area of whatever screen this is
  SWd = call gget G_W
  top = call wa_y
  room = call wa_h
  aw = call imin aw SWd
  ah = call imin ah room
  mx = sub SWd aw
  my = add top room
  my = sub my ah
  ; Getting Started greets from the middle of the screen, between the bars
  if eq app 0
    x = shr mx 1
    y = sub room ah
    y = shr y 1
    y = add top y
  end
  x = call clamp x 0 mx
  y = call clamp y top my
  call wset id W_USED 1
  scr = call wm_screen_now
  wsc = static WSCR
  st64 wsc id scr
  call wset id W_APP app
  call wset id W_X x
  call wset id W_Y y
  call wset id W_W aw
  call wset id W_H ah
  call wset id W_MODE M_NORMAL
  call wset id W_MIN 0
  call wm_every_set id 0
  call grp_set id 0
  call wset id W_PEND 0
  call wset id W_SER 0
  call wset id W_ACK 0
  p = call pn_is app
  wtp = static WTOP
  st64 wtp id p
  call wm_raise id
  md = 0
  if ne p 0
    md = call pn_mode app
  end
  if ge md M_DOCKR
    ; a panel opens from its side of the screen
    call wm_set_mode id md
    call wm_ack id
    call wm_commit id
    aw = call wget id W_W
    ah = call wget id W_H
    y = call wget id W_Y
    x = call dock_x id aw 1
    call win_slid id x y aw ah
  else
    ; on the Tablet it stands in its place from the start
    call tab_new id
    x = call wget id W_X
    y = call wget id W_Y
    aw = call wget id W_W
    ah = call wget id W_H
    call win_born id x y aw ah
  end
  call apps_open id app
  ret id
endfn

; the topmost visible window for an app, or 0
fn wm_find app:i64 -> i64
  best = 0
  bz = 0
  for i 1 WMAXW
    u = call wget i W_USED
    dy = call wm_dying i
    if ne dy 0
      u = 0
    end
    if ne u 0
      a = call wget i W_APP
      if eq a app
        z = call wget i W_Z
        if gt z bz
          bz = z
          best = i
        end
      end
    end
  end
  ret best
endfn

fn wm_top_visible -> i64
  best = 0
  bz = 0
  for i 1 WMAXW
    u = call wget i W_USED
    m = call wget i W_MIN
    dy = call wm_dying i
    if ne dy 0
      u = 0
    end
    if ne u 0
      if eq m 0
        z = call wget i W_Z
        z = urem z ZTOP
        if gt z bz
          bz = z
          best = i
        end
      end
    end
  end
  ret best
endfn

fn wm_close id:i64
  ok = call apps_may_close id
  if eq ok 0
    ret
  end
  call apps_closed id
  call dock_out id
  d = static DIE
  st64 d id 1
  now = call mo_clock
  call anim_win_hide now id
  f = call gget G_FOCUS
  if eq f id
    t = call wm_top_visible
    call gset G_FOCUS t
  end
endfn

fn wm_minimise id:i64
  call wset id W_MIN 1
  call ov_set 14 id
  call dock_out id
  now = call mo_clock
  call anim_win_hide now id
  f = call gget G_FOCUS
  if eq f id
    t = call wm_top_visible
    call gset G_FOCUS t
  end
endfn

fn wm_restore id:i64
  ; a game held in the mode Games comes to the desktop (shell/modegame.p)
  call mgh_let id
  s = call wm_screen_of id
  call wm_screen s
  call wset id W_MIN 0
  call dock_in id
  now = call mo_clock
  call anim_win_show now id
  call wm_raise id
endfn

; ---------------------------------------------------------------- modes: maximise and snap
fn wm_set_mode id:i64 mode:i64
  cur = call wget id W_MODE
  if eq mode cur
    ret
  end
  if eq cur M_NORMAL
    ; a window being dragged kept its place when the drag began
    dg = call gget G_DRAG
    if ne dg id
      call wm_keep_rect id
    end
  end
  if eq mode M_NORMAL
    call grp_set id 0
  end
  if eq mode M_MAX
    call grp_set id 0
  end
  W = call gget G_W
  ay = call wa_y
  ah = call wa_h
  hw = shr W 1
  hh = shr ah 1
  x = 0
  y = ay
  w = W
  h = ah
  if eq mode M_MAX
    ; its title and buttons are in the top bar: the strip of its own title lies under that bar, and what it shows begins right below
    un = call win_strip id
    y = sub ay un
    h = add ah un
  end
  if eq mode M_NORMAL
    x = call wget id W_RX
    y = call wget id W_RY
    w = call wget id W_RW
    h = call wget id W_RH
  end
  if eq mode M_LEFT
    w = hw
  end
  if eq mode M_RIGHT
    x = hw
    w = sub W hw
  end
  if eq mode M_TL
    w = hw
    h = hh
  end
  if eq mode M_TR
    x = hw
    w = sub W hw
    h = hh
  end
  if eq mode M_BL
    w = hw
    y = add ay hh
    h = sub ah hh
  end
  if eq mode M_BR
    x = hw
    w = sub W hw
    y = add ay hh
    h = sub ah hh
  end
  if eq mode M_TALL
    ; the same place across, the whole height
    x = call wget id W_X
    w = call wget id W_W
  end
  call wset id W_MODE mode
  if eq cur M_TALL
    if eq mode M_NORMAL
      x = call wget id W_X
    end
  end
  dockm = 0
  if ge mode M_DOCKR
    if le mode M_DOCKL
      dockm = 1
    end
  end
  if ne dockm 0
    app = call wget id W_APP
    w = call pn_width app
    y = add ay DOCKM
    h = sub ah DOCKM
    h = sub h DOCKM
    if eq app A_CTL
      ; only as tall as what is in it: the messages stand below (shell/notes.p)
      h = call imin h CTL_H
    end
    x = call dock_x id w 0
    call dock_alone id
  end
  call pn_keep id mode
  call wset id W_X x
  call wset id W_Y y
  call wm_configure id w h
endfn

fn wm_toggle_max id:i64
  p = call wget id W_APP
  p = call pn_is p
  if ne p 0
    call wm_toggle_dock id
    ret
  end
  m = call tab_on
  if ne m 0
    call tab_split id
    ret
  end
  m = call wget id W_MODE
  if eq m M_MAX
    call wm_set_mode id M_NORMAL
  else
    call wm_set_mode id M_MAX
  end
endfn

; Win+Arrow keys, as in Windows 11
fn wm_arrow id:i64 dir:i64
  m = call wget id W_MODE
  p = call wget id W_APP
  p = call pn_is p
  if ne p 0
    ; a panel goes to the side the arrow points at; up makes it a window, down puts it away
    if eq dir 0
      call wm_set_mode id M_DOCKL
    end
    if eq dir 1
      call wm_set_mode id M_DOCKR
    end
    if eq dir 2
      call wm_set_mode id M_NORMAL
    end
    if eq dir 3
      call wm_minimise id
    end
    ret
  end
  z = call tab_on
  if ne z 0
    call tab_arrow id dir
    ret
  end
  z = call wm_zone_of id
  ; the column the window starts in, when it is in a zone
  x0 = and z 15
  ; dir: 0 left, 1 right, 2 up, 3 down
  if eq dir 0
    ; from the other side it goes back to a window first, from its own side on round to the other
    n = M_LEFT
    if eq m M_RIGHT
      n = M_NORMAL
    end
    if eq m M_LEFT
      n = M_RIGHT
    end
    if eq m M_TR
      n = M_TL
    end
    if eq m M_BR
      n = M_BL
    end
    call wm_set_mode id n
    call sa_after id
    ret
  end
  if eq dir 1
    n = M_RIGHT
    if eq m M_LEFT
      n = M_NORMAL
    end
    if eq m M_RIGHT
      n = M_LEFT
    end
    if eq m M_TL
      n = M_TR
    end
    if eq m M_BL
      n = M_BR
    end
    call wm_set_mode id n
    call sa_after id
    ret
  end
  if eq dir 2
    n = M_MAX
    if eq m M_LEFT
      n = M_TL
    end
    if eq m M_RIGHT
      n = M_TR
    end
    if eq m M_BL
      n = M_LEFT
    end
    if eq m M_BR
      n = M_RIGHT
    end
    call wm_set_mode id n
    ret
  end
  n = -1
  if eq m M_MAX
    n = M_NORMAL
  end
  if eq m M_TALL
    n = M_NORMAL
  end
  if eq m M_ZONE
    n = M_NORMAL
  end
  if eq m M_LEFT
    n = M_BL
  end
  if eq m M_RIGHT
    n = M_BR
  end
  if eq m M_TL
    n = M_LEFT
  end
  if eq m M_TR
    n = M_RIGHT
  end
  if ge n 0
    call wm_set_mode id n
    ret
  end
  call wm_minimise id
endfn

; ---------------------------------------------------------------- hit testing
; returns the window id under (x,y) (topmost visible) in the high bits, region in the low 8 bits
fn wm_hit x:i64 y:i64 -> i64
  best = 0
  bz = 0
  reg = H_NONE
  for i 1 WMAXW
    u = call wget i W_USED
    dy = call wm_dying i
    if ne dy 0
      u = 0
    end
    m = call wget i W_MIN
    if ne u 0
      if eq m 0
        wx = call wget i W_X
        wy = call wget i W_Y
        ww = call wget i W_W
        wh = call wget i W_H
        dx = sub x wx
        dy = sub y wy
        wmd = call wget i W_MODE
        inside = 0
        if ult dx ww
          if ult dy wh
            inside = 1
          end
        end
        ; the edges that change the size reach a few pixels outside the window
        e = 0
        dk = call wm_docked i
        if ne wmd M_MAX
          if eq dk 0
            tb_ = call tab_on
            if eq tb_ 0
              e = call edge_at dx dy ww wh
            end
          end
        end
        in = or inside e
        if ne in 0
          z = call wget i W_Z
          if gt z bz
            bz = z
            best = i
            reg = H_BODY
            sd = call ts_side i
            if ult dx sd
              ; its tabs stand there: that is title bar too
              reg = H_TITLE
            end
            if ult dy TITLEH
              reg = H_TITLE
              r = sub ww dx
              if eq wmd M_MAX
                ; its buttons are in the top bar, but for a window with tabs, which has them at the end of those
                un = call win_strip i
                if ne un 0
                  r = 100000
                end
              end
              if le r BTNW
                reg = H_CLOSE
              end
              if gt r BTNW
                if le r 92
                  reg = H_MAX
                end
              end
              if gt r 92
                if le r 138
                  reg = H_MIN
                end
              end
              if gt r 138
                if le r 184
                  pa = call wget i W_APP
                  pa = call pn_is pa
                  if ne pa 0
                    reg = H_PIN
                  end
                end
              end
            end
            if ne e 0
              reg = add H_EDGE e
            end
            if eq reg H_MIN
              tb_ = call tab_on
              if ne tb_ 0
                reg = H_TITLE
              end
            end
          end
        end
      end
    end
  end
  r = shl best 8
  r = or r reg
  ret r
endfn

; ---------------------------------------------------------------- tiling (Wayland-compositor style)
; master-and-stack layout of every visible terminal (app 3): one fills the work area, two split it,
; more put the first on the left half and stack the rest on the right
fn wm_tile
  n = 0
  for i 1 WMAXW
    u = call wget i W_USED
    dy = call wm_dying i
    if ne dy 0
      u = 0
    end
    a = call wget i W_APP
    m = call wget i W_MIN
    if ne u 0
      if eq a 3
        if eq m 0
          n = add n 1
        end
      end
    end
  end
  if eq n 0
    ret
  end
  W = call gget G_W
  ay = call wa_y
  ah = call wa_h
  g = 10
  g2 = shr g 1
  hw = shr W 1
  k = 0
  for i 1 WMAXW
    u = call wget i W_USED
    dy = call wm_dying i
    if ne dy 0
      u = 0
    end
    a = call wget i W_APP
    m = call wget i W_MIN
    if ne u 0
      if eq a 3
        if eq m 0
          call wset i W_MODE M_NORMAL
          x = g
          y = add ay g
          w = sub W g
          w = sub w g
          h = sub ah g
          h = sub h g
          if gt n 1
            w = sub hw g
            w = sub w g2
            if gt k 0
              x = add hw g2
              rows = sub n 1
              r = sub k 1
              rh = add rows 1
              rh = mul rh g
              rh = sub ah rh
              rh = udiv rh rows
              y = add rh g
              y = mul y r
              y = add y ay
              y = add y g
              h = rh
            end
          end
          call wset i W_X x
          call wset i W_Y y
          call wm_configure i w h
          k = add k 1
        end
      end
    end
  end
endfn

; let go where hardly anything of it shows, or its title is under the taskbar: it comes back as far as it can be taken by its title again
fn wm_within id:i64
  m = call wget id W_MODE
  if ne m M_NORMAL
    ret
  end
  W = call gget G_W
  H = call gget G_H
  w = call wget id W_W
  lo = sub 100 w
  hi = sub W 100
  x = call wget id W_X
  x = call clamp x lo hi
  call wset id W_X x
  tb = call taskband
  hi = sub H tb
  hi = sub hi TITLEH
  y = call wget id W_Y
  y = call clamp y TOPH hi
  call wset id W_Y y
endfn

; after a change of screen size every window is brought inside the work area, keeping its snapped or full state
fn wm_fit
  ; the Tablet places them itself, and brings the desktop's own places inside when it goes (shell/tablet.p)
  ay = call tab_on
  if ne ay 0
    ret
  end
  W = call gget G_W
  ay = call wa_y
  ah = call wa_h
  for i 1 WMAXW
    u = call wget i W_USED
    if ne u 0
      m = call wget i W_MODE
      zn = call wm_zone_of i
      if ne m M_NORMAL
        x = call wget i W_RX
        y = call wget i W_RY
        w = call wget i W_RW
        h = call wget i W_RH
        call wset i W_X x
        call wset i W_Y y
        call wset i W_W w
        call wset i W_H h
        call wset i W_MODE M_NORMAL
      end
      w = call wget i W_W
      h = call wget i W_H
      w = call imin w W
      h = call imin h ah
      mx = sub W w
      my = add ay ah
      my = sub my h
      x = call wget i W_X
      y = call wget i W_Y
      x = call clamp x 0 mx
      y = call clamp y ay my
      call wset i W_X x
      call wset i W_Y y
      call wset i W_W w
      call wset i W_H h
      call wm_configure i w h
      if eq m M_ZONE
        call wm_zone i zn
      else
        if ne m M_NORMAL
          call wm_set_mode i m
        end
      end
    end
  end
endfn
