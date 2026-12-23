; apps/settings.p: Settings. Nine pages in a sidebar: System, Personalisation, Network, Privacy and security, Apps,
; Accessibility, Time and language, Accounts, About and updates. Values live in the SETS table (apps/sdk.p), so the shell
; and the other apps read them: brightness and night light tint the whole frame (apps_post), theme and accent restyle
; the apps, reduce motion speeds the motion clock, the clock format changes the top bar, auto-lock locks the session,
; and Change password re-keys the login. The wipe policy goes to the drive's header, where NeBoot reads it (default: never).
const SS_SEC 0
const SS_FIELD 1
const SS_MSG 2
const SS_L1 3
const SS_L2 4
const SS_L3 5
; Accounts: 0 the sign-in password, 1 the drive's, 2 the drive's recovery key
const SS_WHICH 6
; the recovery key: 0 nothing, 1 it is on the page (RKS), 2 asked for one, 3 asked to remove it
const SS_RK 7
; the new key, from when the host made it until the owner has written it down
static RKS 40
static SPW 128
static STMP 64

fn set_init win:i64
  for k 0 8
    as_set(win, k, 0)
  end
  rk_hide(win)
endfn

fn set_say win:i64 k:i64
  as_set(win, SS_MSG, k + 1)
endfn

; the key a click or key press on window win with region hit means
; System mode follows the clock: light from 7 in the morning to 7 in the evening. The pale stone stays light.
; With no clock (the simulator) it is 9:41.
fn mode_follow
  if ss_get(S_AUTO) == 0
    ret
  end
  hm = gget(G_HM)
  h = 9
  if hm > 0
    h = (hm - 1) / 100
  end
  d = 0
  if h < 7
    d = 1
  end
  if h >= 19
    d = 1
  end
  if ss_get(S_THEME) == 2
    d = 0
  end
  if d != ss_get(S_DARK)
    ss_put(S_DARK, d)
  end
endfn

fn set_click win:i64 hit:i64 x:i64 y:i64
  if hit == 0
    ret
  end
  if hit < 100
    if as_get(win, SS_RK) == 1
      ; whatever is pressed on another place, the key does not stay behind
      rk_hide(win)
      if hit >= 80
        if hit < 84
          ret
        end
      end
    end
  end
  if hit < 20
    as_set(win, SS_SEC, hit - 1)
    as_set(win, SS_FIELD, 0)
    as_set(win, SS_MSG, 0)
    ret
  end
  if hit == 20
    ss_put(S_BRIGHT, imax(slider_val(as_get(win, 100), as_get(win, 101), x), 20))
  end
  if hit == 21
    set_flip(S_NIGHT)
  end
  if hit == 22
    ss_put(S_VOL, slider_val(as_get(win, 100), as_get(win, 101), x))
  end
  if hit >= 23
    if hit <= 26
      ss_put(S_RES, hit - 23)
    end
  end
  if hit == 29
    ss_put(S_AUTO, 1)
    mode_follow()
  end
  if hit == 30
    ss_put(S_AUTO, 0)
    ss_put(S_DARK, 0)
  end
  if hit == 31
    if ss_get(S_THEME) != 2
      ss_put(S_AUTO, 0)
      ss_put(S_DARK, 1)
    end
  end
  if hit >= 95
    if hit <= 97
      theme_set(hit - 95)
    end
  end
  if hit == 98
    theme_undo()
  end
  if hit >= 32
    if hit <= 37
      ss_put(S_ACC, hit - 32)
    end
  end
  if hit >= 50
    if hit <= 52
      wipe_set(hit - 50)
      as_set(win, SS_MSG, 0)
    end
  end
  if hit == 53
    ss_put(S_WIPEN, imax(ss_get(S_WIPEN) - 1, 3))
    wipe_tell()
  end
  if hit == 54
    ss_put(S_WIPEN, imin(ss_get(S_WIPEN) + 1, 20))
    wipe_tell()
  end
  if hit == 55
    set_flip(S_TELEM)
  end
  if hit == 56
    set_flip(S_VEGA)
  end
  if hit == 57
    ss_put(S_LOCK, (ss_get(S_LOCK) + 1) % 5)
  end
  if hit == 58
    set_erase(win)
  end
  if hit == 59
    as_set(win, SS_FIELD, 1)
  end
  if hit == 60
    set_flip(S_REDUCE)
    mo_speed_set(1 + ss_get(S_REDUCE) * 11)
  end
  if hit == 61
    set_flip(S_CONTRAST)
  end
  if hit == 72
    set_flip(S_CLOCK24)
  end
  if hit >= 81
    if hit <= 83
      as_set(win, SS_FIELD, hit - 80)
    end
  end
  if hit >= 84
    if hit <= 86
      as_set(win, SS_WHICH, hit - 84)
      as_set(win, SS_MSG, 0)
      set_clear(win)
      if hit == 86
        as_set(win, SS_FIELD, 1)
      end
    end
  end
  if hit == 80
    set_password(win)
  end
  if hit == 87
    set_recovery(win, 0)
  end
  if hit == 90
    set_say(win, AT_ST_UPD_OK)
  end
  if hit == 91
    launch(A_START)
  end
  if hit >= 100
    if hit < 100 + NAPPS
      launch(hit - 100)
    end
  end
endfn

fn set_flip k:i64
  ss_put(k, 1 - ss_get(k))
endfn

; minutes for the auto-lock choices
fn lock_min v:i64 -> i64
  if v == 1
    ret 1
  end
  if v == 2
    ret 5
  end
  if v == 3
    ret 15
  end
  if v == 4
    ret 30
  end
  ret 0
endfn

fn set_key win:i64 c:i64 mods:i64
  f = as_get(win, SS_FIELD)
  if f == 0
    ret
  end
  if as_get(win, SS_SEC) == 3
    ; the password that confirms erasing the drive
    if c == 13
      set_erase(win)
      ret
    end
    if c == 9
      ret
    end
  end
  if as_get(win, SS_SEC) == 7
    if as_get(win, SS_WHICH) == 2
      if as_get(win, SS_RK) != 0
        ret
      end
      if c == 13
        set_recovery(win, 1)
        ret
      end
      if c == 9
        ret
      end
    end
  end
  if c == 9
    as_set(win, SS_FIELD, f % 3 + 1)
    ret
  end
  if c == 13
    if f < 3
      as_set(win, SS_FIELD, f + 1)
    else
      set_password(win)
    end
    ret
  end
  b = static SPW
  _so = (f - 1) * 40
  s = slice b _so 40
  nl = as_get(win, SS_L1 + f - 1)
  as_set(win, SS_L1 + f - 1, uw_edit(s, nl, 32, c))
endfn

; the host works on a new drive password: say how it went
fn set_tick win:i64
  r = gget(G_NESR)
  if r == 0
    ret
  end
  gset(G_NESR, 0)
  k = as_get(win, SS_RK)
  if k > 1
    as_set(win, SS_RK, 0)
    set_say(win, AT_ST_PW_WRONG)
    if r == 3
      set_say(win, AT_ST_RK_FAIL)
    end
    if r == 1
      set_say(win, AT_ST_RK_GONE)
      if k == 2
        q = static NPW
        b = static RKS
        for i 0 35
          b[i] = q[80 + i]
          q[80 + i] = 0
        end
        as_set(win, SS_MSG, 0)
        as_set(win, SS_RK, 1)
      end
    end
    ret
  end
  if as_get(win, SS_SEC) == 7
    set_say(win, AT_ST_DP_OK + r - 1)
  end
endfn

; what was typed on the page is gone
fn set_clear win:i64
  b = static SPW
  for i 0 120
    b[i] = 0
  end
  as_set(win, SS_L1, 0)
  as_set(win, SS_L2, 0)
  as_set(win, SS_L3, 0)
  as_set(win, SS_FIELD, 0)
endfn

fn rk_hide win:i64
  b = static RKS
  for i 0 40
    b[i] = 0
  end
  as_set(win, SS_RK, 0)
endfn

; ask the host for a recovery key (1) or to remove it (0), with the drive's password that was typed
fn set_recovery win:i64 make:i64
  if sys_get(SYS_DISK) == 0
    ret
  end
  if as_get(win, SS_RK) != 0
    ret
  end
  b = static SPW
  q = static NPW
  n = as_get(win, SS_L1)
  if n == 0
    set_say(win, AT_ST_PW_WRONG)
    ret
  end
  q.u64[0] = n
  for i 0 40
    q[16 + i] = b[i]
  end
  set_clear(win)
  as_set(win, SS_FIELD, 1)
  as_set(win, SS_RK, 3 - make)
  set_say(win, AT_ST_RK_WAIT)
  drive_rk_ask(make)
endfn

; the page of the recovery key, from ry down
fn rk_page win:i64 cx:i64 ry:i64
  ink = th_ink()
  mut = th_muted()
  if as_get(win, SS_RK) == 1
    dk(F_ROWT, cx, ry, AT_ST_RK_SHOW, ink)
    edged(cx, ry + 36, 560, 64, 12)
    b = static RKS
    s = slice b 0 35
    dt(F_MONO2, cx + 280 - dtw(F_MONO2, s) / 2, ry + 56, s, ink)
    dk(F_SMALL, cx, ry + 114, AT_ST_RK_ONCE, mut)
    hot_set(1)
    btn(80, cx, ry + 148, 240, AT_ST_RK_DONE)
    ret
  end
  has = sys_get(SYS_RKEY)
  dk(F_BODY, cx, ry, AT_ST_RK_NONE - has, ink)
  ry += 44
  dk(F_SMALL, cx, ry + 8, AT_ST_RK_PW, mut)
  pl = as_get(win, SS_L1)
  dots = static STMP
  for q 0 pl
    dots[q] = 137
  end
  ds = slice dots 0 pl
  tfield(cx + 230, ry, 300, ds, sel_flag(as_get(win, SS_FIELD), 1))
  hit(81, cx + 230, ry, 300, 36)
  ry += 52
  hot_set(1)
  btn(80, cx + 230, ry, 200, AT_ST_RK_MAKE + has)
  if has != 0
    btn(87, cx + 440, ry, 120, AT_ST_RK_REMOVE)
  end
  if sys_get(SYS_DISK) == 0
    ux_off(cx + 230, ry, 200, 34, T_W_DRIVE)
  end
  if as_get(win, SS_MSG) > 0
    dk(F_BODY, cx + 230, ry + 52, as_get(win, SS_MSG) - 1, th_acc_text())
  end
endfn

; the owner erases the drive: with the sign-in password, because there is no way back
fn set_erase win:i64
  b = static SPW
  pb = static PB
  n = as_get(win, SS_L1)
  for i 0 n
    pb[i] = b[i]
    b[i] = 0
  end
  gset(G_PWLEN, n)
  as_set(win, SS_L1, 0)
  ok = pw_ok()
  wipe_pw()
  if ok == 0
    set_say(win, AT_ST_PW_WRONG)
    ret
  end
  wipe_now()
endfn

; is the new password typed the same way twice
fn set_same win:i64 -> i64
  b = static SPW
  n = as_get(win, SS_L2)
  same = 0
  if n == as_get(win, SS_L3)
    same = 1
  end
  for i 0 n
    if b[40 + i] != b[80 + i]
      same = 0
    end
  end
  ret same
endfn

; a new password for the drive itself: the host checks the current one and wraps the key again (boot/main.p nes_rekey)
fn set_drive_pw win:i64
  b = static SPW
  q = static NPW
  n = as_get(win, SS_L2)
  if n < 8
    set_say(win, AT_ST_DP_SHORT)
    ret
  end
  if set_same(win) == 0
    set_say(win, AT_ST_PW_MISMATCH)
    ret
  end
  q.u64[0] = as_get(win, SS_L1)
  q.u64[1] = n
  for i 0 40
    q[16 + i] = b[i]
    q[80 + i] = b[40 + i]
  end
  for i 0 120
    b[i] = 0
  end
  as_set(win, SS_L1, 0)
  as_set(win, SS_L2, 0)
  as_set(win, SS_L3, 0)
  as_set(win, SS_FIELD, 0)
  set_say(win, AT_ST_DP_WAIT)
  drive_pw_ask()
endfn

; verify the current password against the login hash, then re-key to the new one
fn set_password win:i64
  b = static SPW
  pb = static PB
  o1 = as_get(win, SS_L1)
  n1 = as_get(win, SS_L2)
  if as_get(win, SS_WHICH) == 2
    set_recovery(win, 1)
    ret
  end
  if as_get(win, SS_WHICH) == 1
    set_drive_pw(win)
    ret
  end
  if n1 < 4
    set_say(win, AT_ST_PW_SHORT)
    ret
  end
  if set_same(win) == 0
    set_say(win, AT_ST_PW_MISMATCH)
    ret
  end
  for i 0 o1
    pb[i] = b[i]
  end
  gset(G_PWLEN, o1)
  ok = pw_ok()
  wipe_pw()
  if ok == 0
    set_say(win, AT_ST_PW_WRONG)
    ret
  end
  for i 0 n1
    pb[i] = b[40 + i]
  end
  gset(G_PWLEN, n1)
  gset(G_PWHASH, pw_hash())
  wipe_pw()
  for i 0 120
    b[i] = 0
  end
  as_set(win, SS_L1, 0)
  as_set(win, SS_L2, 0)
  as_set(win, SS_L3, 0)
  as_set(win, SS_FIELD, 0)
  set_say(win, AT_ST_PW_OK)
endfn

; ---------------------------------------------------------------- drawing
; the sidebar icon of each page (icons.p)
fn set_glyph i:i64 -> i64
  g = 27
  if i == 1
    g = 28
  end
  if i == 2
    g = 10
  end
  if i == 3
    g = 21
  end
  if i == 4
    g = 22
  end
  if i == 5
    g = 26
  end
  if i == 6
    g = 24
  end
  if i == 7
    g = 23
  end
  if i == 8
    g = 25
  end
  ret g
endfn
; the same pages as filled or coloured icons, for the list at the left
fn set_icon i:i64 x:i64 y:i64
  g = set_glyph(i)
  p = PU_BLUE
  if i == 0
    g = 72
  end
  if i == 1
    g = 47
  end
  if i == 4
    p = PU_VIOLET
  end
  if i == 5
    p = PU_GREEN
  end
  if i == 6
    p = PU_AMBER
  end
  if i == 7
    p = PU_ROSE
  end
  if i == 8
    p = PU_SLATE
  end
  icon(g, x, y, 22, p)
endfn
; a labelled row: label and description on the left; the control is drawn by the caller at the right edge
fn srow cx:i64 y:i64 k:i64 d:i64
  dk(F_BODY, cx, y, k, th_ink())
  if d != 0
    dk(F_SMALL, cx, y + 24, d, th_muted())
  end
endfn

fn set_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  sec = as_get(win, SS_SEC)
  top = y + TITLEH + 12
  sx = x + 24
  ; sidebar
  for i 0 9
    py = top + 6 + i * 46
    row_bg(sx - 8, py - 4, 204, 40, sel_flag(sec, i))
    set_icon(i, sx, py + 5)
    dk(F_BODY, sx + 36, py + 3, AT_ST_SYSTEM + i, ink)
    hit(1 + i, sx - 8, py - 4, 204, 40)
  end
  rrect(x + 236, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
  cx = x + 268
  cw = w - 268 - 32
  rx = cx + cw
  as_set(win, 100, rx - 260)
  as_set(win, 101, 240)
  dk(F_H2, cx, top, AT_ST_SYSTEM + sec, ink)
  ry = top + 64
  if sec == 0
    dk(F_SMALL, cx, ry - 8, AT_ST_DISPLAY, mut)
    ry += 20
    srow(cx, ry, AT_ST_BRIGHT, AT_ST_BRIGHT_D)
    slider(20, rx - 260, ry + 8, 240, ss_get(S_BRIGHT))
    ry += 64
    srow(cx, ry, AT_ST_NIGHT, AT_ST_NIGHT_D)
    toggle(21, rx - 66, ry + 6, ss_get(S_NIGHT))
    ry += 72
    srow(cx, ry, AT_ST_SIZE, AT_ST_SIZE_D)
    segs(23, cx, ry + 50, (4 << 32) | 146, AT_ST_RES0 << 8 | ss_get(S_RES))
    ry += 112
    dk(F_SMALL, cx, ry - 8, AT_ST_SOUND, mut)
    ry += 20
    srow(cx, ry, AT_ST_VOLUME, AT_ST_VOLUME_D)
    slider(22, rx - 260, ry + 8, 240, ss_get(S_VOL))
    if sys_get(SYS_SND) == 0
      ux_off(rx - 270, ry + 4, 262, 32, T_W_AUDIO)
    end
  end
  if sec == 1
    srow(cx, ry - 8, AT_ST_SKIN, AT_ST_SKIN_D)
    segs(95, cx, ry + 42, (3 << 32) | 146, AT_ST_SKIN0 << 8 | ss_get(S_THEME))
    btn(98, rx - 112, ry + 42, 100, AT_ST_UNDO)
    if theme_can_undo() == 0
      ux_off(rx - 112, ry + 42, 100, 34, T_W_UNDO)
    end
    ry += 108
    srow(cx, ry, AT_ST_THEME, AT_ST_THEME_D)
    how = ss_get(S_DARK) + 1
    if ss_get(S_AUTO) != 0
      how = 0
    end
    segs(29, rx - 328, ry + 2, (3 << 32) | 106, AT_ST_AUTO << 8 | how)
    ; the stone is pale: dark mode would put pale text on it
    if ss_get(S_THEME) == 2
      ux_off(rx - 114, ry + 4, 102, 32, T_W_MARBLE)
    end
    ry += 80
    srow(cx, ry, AT_ST_ACCENT, AT_ST_ACCENT_D)
    for i 0 6
      sw = rx - 6 * 44 + i * 44
      cur = ss_get(S_ACC)
      if cur == i
        rrect(sw - 3, ry + 1, 34, 34, pk(17, th_ink(), 60))
      end
      rrect(sw, ry + 4, 28, 28, pk(14, accent_col(i), 256))
      hit(32 + i, sw - 3, ry + 1, 34, 34)
    end

  end
  if sec == 2
    ; what is there, in words: a switch for a radio NeOS cannot drive would switch nothing
    k = AT_ST_NET_OFF
    if sys_get(SYS_LINK) != 0
      k = AT_ST_NET_ON
    end
    srow(cx, ry, AT_ST_CABLE, AT_ST_CABLE_D)
    dk(F_BODY, rx - 8 - dkw(F_BODY, k), ry + 8, k, ink)
    ry += 72
    srow(cx, ry, AT_ST_WIFI, AT_ST_WIFI_D)
    dk(F_BODY, rx - 8 - dkw(F_BODY, AT_ST_NONE), ry + 8, AT_ST_NONE, mut)
    ry += 72
    srow(cx, ry, AT_ST_BT, AT_ST_BT_D)
    dk(F_BODY, rx - 8 - dkw(F_BODY, AT_ST_NONE), ry + 8, AT_ST_NONE, mut)
  end
  if sec == 3
    srow(cx, ry - 8, AT_ST_WIPE, AT_ST_WIPE_D)
    ry += 44
    for i 0 3
      if ss_get(S_WIPE) == i
        hot_set(1)
      end
      btn(50 + i, cx, ry + i * 44, 280, AT_ST_WIPE0 + i)
    end
    if ss_get(S_WIPE) == 1
      dk(F_SMALL, cx + 304, ry + 44 + 8, AT_ST_WIPEN, mut)
      ms = static STMP
      ms[0] = 142
      mss = slice ms 0 1
      btns(53, cx + 304 + 190, ry + 44, 40, mss)
      dnum(F_ROWT, cx + 304 + 242, ry + 44 + 4, ss_get(S_WIPEN), ink)
      ms[1] = 43
      pss = slice ms 1 1
      btns(54, cx + 304 + 290, ry + 44, 40, pss)
    end
    if ss_get(S_WIPE) == 2
      pl = as_get(win, SS_L1)
      dots = static STMP
      for q 0 pl
        dots[q] = 137
      end
      ds = slice dots 0 pl
      tfield(cx + 304, ry + 86, 170, ds, sel_flag(as_get(win, SS_FIELD), 1))
      hit(59, cx + 304, ry + 86, 170, 36)
      btn(58, cx + 484, ry + 88, 150, AT_ST_ERASE)
      k = AT_ST_ERASE_D
      if as_get(win, SS_MSG) > 0
        k = as_get(win, SS_MSG) - 1
      end
      dk(F_SMALL, cx + 304, ry + 58, k, mut)
    end
    ry += 148
    srow(cx, ry, AT_ST_TELEM, AT_ST_TELEM_D)
    toggle(55, rx - 66, ry + 6, ss_get(S_TELEM))
    ux_off(rx - 72, ry + 2, 58, 34, T_W_SEND)
    ry += 60
    srow(cx, ry, AT_ST_VEGA, AT_ST_VEGA_D)
    toggle(56, rx - 66, ry + 6, ss_get(S_VEGA))
    ux_off(rx - 72, ry + 2, 58, 34, T_W_VEGA)
    ry += 60
    srow(cx, ry, AT_ST_LOCK, AT_ST_LOCK_D)
    lm = lock_min(ss_get(S_LOCK))
    if lm == 0
      btn(57, rx - 130, ry + 2, 110, AT_ST_LOCK0)
    else
      lb = static STMP
      ln = uw_utoa(lb, 0, lm)
      m = atext(AT_ST_LOCKM)
      ab = static ATB
      for q 0 m
        lb[ln + q] = ab[q]
      end
      lt2 = ln + m
      ls = slice lb 0 lt2
      btns(57, rx - 130, ry + 2, 110, ls)
    end
  end
  if sec == 4
    dk(F_SMALL, cx, ry - 8, AT_ST_APPS_D, mut)
    ry += 20
    nm = static STMP
    ; two columns, so that every app fits
    half = (NAPPS + 1) / 2
    colw = (cw - 24) / 2
    for a 1 NAPPS
      ax = cx + (a - 1) / half * (colw + 24)
      ay = ry + (a - 1) % half * 44
      nn = app_name(a, nm)
      app_tile(a, ax, ay + 2, 30)
      ns = slice nm 0 nn
      dtf(F_BODY, ax + 42, ay + 5, ns, fit(colw - 130, ink))
      ; Settings is open already
      if a != A_SET
        btn(100 + a, ax + colw - 78, ay, 78, AT_ST_OPEN)
      end
    end
  end
  if sec == 5
    srow(cx, ry, AT_ST_REDUCE, AT_ST_REDUCE_D)
    toggle(60, rx - 66, ry + 6, ss_get(S_REDUCE))
    ry += 72
    srow(cx, ry, AT_ST_CONTRAST, AT_ST_CONTRAST_D)
    toggle(61, rx - 66, ry + 6, ss_get(S_CONTRAST))
  end
  if sec == 6
    srow(cx, ry, AT_ST_CLOCK24, AT_ST_CLOCK24_D)
    toggle(72, rx - 66, ry + 6, ss_get(S_CLOCK24))
    ry += 72
    srow(cx, ry, AT_ST_LANG, 0)
    dkr(F_BODY, rx - 20, ry, AT_ST_LANG_V, mut)
    ry += 56
    srow(cx, ry, AT_ST_KEYB, 0)
    dkr(F_BODY, rx - 20, ry, AT_ST_KEYB_V, mut)
  end
  if sec == 7
    srow(cx, ry, AT_ST_USER, 0)
    dkr(F_BODY, rx - 20, ry, AT_ST_USER_V, mut)
    ry += 56
    dk(F_ROWT, cx, ry, AT_ST_PW, ink)
    wh = as_get(win, SS_WHICH)
    dk(F_SMALL, cx, ry + 28, AT_ST_PW_D + wh, mut)
    ry += 58
    for i 0 3
      if i == wh
        hot_set(1)
      end
      btn(84 + i, cx + i * 190, ry, 180, AT_ST_PW_W0 + i)
    end
    ry += 56
    if wh == 2
      rk_page(win, cx, ry)
      ret
    end
    fld = as_get(win, SS_FIELD)
    pb = static SPW
    for i 0 3
      dk(F_SMALL, cx, ry + 8, AT_ST_PW_OLD + i, mut)
      pl = as_get(win, SS_L1 + i)
      dots = static STMP
      for q 0 pl
        dots[q] = 137
      end
      ds = slice dots 0 pl
      fb2 = 0
      if fld == i + 1
        fb2 = 1
      end
      tfield(cx + 230, ry, 300, ds, fb2)
      hit(81 + i, cx + 230, ry, 300, 36)
      ry += 48
    end
    hot_set(1)
    btn(80, cx + 230, ry + 4, 180, AT_ST_PW_SAVE)
    if as_get(win, SS_MSG) > 0
      dk(F_BODY, cx + 424, ry + 10, as_get(win, SS_MSG) - 1, th_acc_text())
    end
  end
  if sec == 8
    srow(cx, ry, AT_ST_NAME, AT_ST_VER)
    ry += 64
    srow(cx, ry, AT_ST_PTYPE, AT_ST_KERN)
    ry += 64
    srow(cx, ry, AT_ST_DRIVE, AT_ST_DRIVE_V)
    ry += 64
    srow(cx, ry, AT_ST_HOST, AT_ST_CPU)
    dkr(F_BODY, rx - 20, ry, AT_ST_HOST_V, mut)
    dkr(F_SMALL, rx - 20, ry + 24, AT_ST_CPU_V, mut)
    ry += 76
    btn(90, cx, ry, 190, AT_ST_UPD)
    btn(91, cx + 200, ry, 250, AT_ST_GS)
    if as_get(win, SS_MSG) > 0
      dk(F_BODY, cx, ry + 54, as_get(win, SS_MSG) - 1, th_acc_text())
    end
  end
endfn

fn sel_flag a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  ret 0
endfn

fn accent_col i:i64 -> i64
  c = 0xc8102e
  if i == 1
    c = 0xa85a00
  end
  if i == 2
    c = 0x1f66c8
  end
  if i == 3
    c = 0x1f7a40
  end
  if i == 4
    c = 0x7b3fc4
  end
  if i == 5
    c = 0x5b6472
  end
  ret c
endfn
