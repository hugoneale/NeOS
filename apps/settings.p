; apps/settings.p: Settings, what its controls do. The pages and how they are drawn are in apps/setpages.p, from apps/settings.map.
; Values live in the SETS table (apps/sdk.p), so the shell and the other apps read them: brightness and night light tint the whole
; frame (apps_post), theme and accent restyle the apps, reduce motion speeds the motion clock, the clock format changes the top bar,
; auto-lock locks the session, and Change password re-keys the login. The wipe policy goes to the drive's header, where NeBoot reads
; it (default: never).
; which page: 0 Home, 1 to 14 a category, 16 on a page, 120 on a password's own page (SC_ and SP_ in build/setmap.p, SF_ in setpages.p)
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
; Apps: which page of the list shows, twenty apps on each
const SS_APAGE 16
const SS_APER 20
; the online AI service (ai/bridge.p): a key or a model's name while it is typed, and how long each is
const SS_BK 17
const SS_BM 18
static SBK 256
static SBM 64
; the new key, from when the host made it until the owner has written it down
static RKS 40
static SPW 128
static STMP 64

fn set_init win:i64
  for k 0 19
    as_set(win, k, 0)
  end
  set_bwipe(win)
  rk_hide(win)
endfn

; its tabs (apps/tabs.p): the page, how far down, what was searched for. Nothing typed into a password field, nor the recovery key
fn set_pack win:i64 o:buf -> i64
  if len(o) < 256
    ret 0 - 1
  end
  at = tk_put(win, 0, 20, o, 0)
  for k SS_FIELD SS_TOP
    o.u64[k] = 0
  end
  o.u64[SS_BK] = 0
  o.u64[SS_BM] = 0
  sec = as_get(win, SS_SEC)
  if sec >= SF_FIRST
    if sec != SF_APPS
      o.u64[SS_SEC] = as_get(win, SS_FROM)
    end
  end
  q = static SQB
  for i 0 40
    o[at + i] = q[i]
  end
  ret at + 40
endfn
fn set_unpack win:i64 s:buf
  set_fresh(win)
  if len(s) < 200
    ret
  end
  at = tk_got(win, 0, 20, s, 0)
  q = static SQB
  for i 0 40
    q[i] = s[at + i]
  end
endfn
fn set_fresh win:i64
  set_clear(win)
  set_init(win)
endfn
fn set_tabname win:i64 o:buf -> i64
  sec = as_get(win, SS_SEC)
  if sec >= SF_FIRST
    ret tk_text(AT_ST_FORM0 + sec - SF_FIRST, o)
  end
  tk_look(set_glyph(sec) << 8)
  t = set_name(sec)
  r = static SMR
  n = t & 65535
  a = t >> 16
  for i 0 n
    o[i] = r[a + i]
  end
  ret n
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
  if as_get(win, SS_RK) == 1
    ; whatever is pressed on another place, the key does not stay behind
    rk_hide(win)
    if hit >= 80
      if hit < 84
        ret
      end
    end
  end
  if sp_click(win, hit, y) != 0
    ret
  end
  if hit == 20
    ss_put(S_BRIGHT, imax(slider_val(as_get(win, 100), as_get(win, 101), x), 20))
  end
  ; let the network's driver learn, and have it forget (shell/smartdrv.p)
  if hit == 120
    ss_put(S_LEARN, ss_get(S_LEARN) ^ 1)
  end
  if hit == 121
    ss_put(S_LEARN, ss_get(S_LEARN) + 2)
  end
  if hit == 21
    set_flip(S_NIGHT)
  end
  ; messages (SB_NFOCUS and on in apps/setpages.p)
  nb = ss_get(S_NOTIF)
  if hit - 680 u< 3
    fo = ss_get(S_FOCUS)
    if hit == 680
      fo = 0
    end
    ss_put(S_FOCUS, (fo & ~3) | (hit - 680))
  end
  if hit == 683
    ss_put(S_NOTIF, nb ^ 128)
  end
  if hit == 684
    ss_put(S_NOTIF, nb ^ 4)
  end
  if hit == 685
    ss_put(S_NOTIF, nb ^ 2)
  end
  if hit - 686 u< 3
    ss_put(S_NOTIF, (nb & ~24) | ((hit - 686) << 3))
  end
  if hit == 689
    ; the desktop opens the list of apps behind the bell (np_tick)
    ss_put(S_FOCUS, ss_get(S_FOCUS) | (1 << 40))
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
  ; three themes: Lava clean 0, Marble gold 2, Soda Fluid 3
  if hit == 95
    theme_set(0)
  end
  if hit == 96
    theme_set(2)
  end
  if hit == 97
    theme_set(3)
  end
  if hit == 98
    theme_undo()
  end
  if hit >= 32
    if hit <= 37
      ss_put(S_ACC, hit - 32)
    end
  end
  ; any colour, from the strip; and how strongly the colours follow the sound (apps/alive.p)
  if hit == 38
    lc_pick((x - as_get(win, 100)) * 359 / as_get(win, 101))
  end
  if hit == 45
    ; tried on the whole desktop, and kept only when the user says so
    pers_try(LK_CORNER, slider_val(as_get(win, 100) - 60, 240, x) * 24 / 100)
  end
  if (hit - 122) * (hit - 123) == 0
    ss_put(S_BIGTEXT, hit - 122)
  end
  if hit == 46
    launch(A_VEGA)
  end
  if hit == 47
    launch(A_PERS)
  end
  if hit >= 40
    if hit <= 43
      lc_put(LK_PULSE, (hit - 40) * 100 / 3)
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
  if hit - 122 u< 3
    ; what comes back after something was closed (shell/session.p)
    ss_put(S_PERSIST, hit - 122)
  end
  if hit - 120 u< 2
    ss_put(S_TABSIDE, (hit & 1) * 0x155)
  end
  if hit - 110 u< 10
    ; where the tabs of one app stand: its windows follow at once (shell/tabside.p)
    k = (hit - 110) / 2 * 2
    ss_put(S_TABSIDE, (ss_get(S_TABSIDE) & (0x3ff ^ (3 << k))) | (hit & 1) << k)
  end
  if hit >= 65
    if hit <= 69
      ss_put(S_LOCK, hit - 65)
    end
  end
  if hit == 58
    set_erase(win)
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
  ; the pages with a password field of their own
  if hit >= 84
    if hit <= 86
      set_go(win, SF_SIGNPW + hit - 84)
      as_set(win, SS_WHICH, hit - 84)
      as_set(win, SS_FIELD, 1)
    end
  end
  if hit == 88
    set_go(win, SF_ERASE)
    as_set(win, SS_FIELD, 1)
  end
  if hit == 89
    set_go(win, SF_APPS)
  end
  if hit == 80
    set_password(win)
  end
  if hit == 87
    set_recovery(win, 0)
  end
  if hit == 91
    launch(A_START)
  end
  if hit == 92
    as_set(win, SS_APAGE, imax(as_get(win, SS_APAGE) - 1, 0))
  end
  if hit == 93
    as_set(win, SS_APAGE, as_get(win, SS_APAGE) + 1)
  end
  if hit >= 101
    if hit <= 107
      set_bclick(win, hit)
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
  if sp_key(win, c, mods) != 0
    ret
  end
  f = as_get(win, SS_FIELD)
  if f == 4
    set_bkey(win, f, c, mods)
    ret
  end
  if f == 5
    set_bkey(win, f, c, mods)
    ret
  end
  if as_get(win, SS_SEC) == SF_ERASE
    ; the password that confirms erasing the drive
    if c == 13
      set_erase(win)
      ret
    end
    if c == 9
      ret
    end
  end
  if as_get(win, SS_SEC) == SF_RKEY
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
  as_set(win, SS_L1 + f - 1, ln_secret(s, nl, 32, c))
endfn

; ---------------------------------------------------------------- the online AI service (VEGA and agents, Online AI)
; what is typed is gone
fn set_bwipe win:i64
  b = static SBK
  for i 0 256
    b[i] = 0
  end
  m = static SBM
  for i 0 64
    m[i] = 0
  end
  as_set(win, SS_BK, 0)
  as_set(win, SS_BM, 0)
endfn

; 101 to 104 the service (Off, Claude, OpenAI, Google Gemini), 105 the key's field, 106 the key is removed, 107 the model's field
fn set_bclick win:i64 hit:i64
  as_set(win, SS_MSG, 0)
  if hit <= 104
    bridge_service_set(hit - 101)
    set_bwipe(win)
    as_set(win, SS_FIELD, 0)
  end
  if hit == 105
    as_set(win, SS_FIELD, 4)
  end
  if hit == 106
    b = static SBK
    e = slice b 0 0
    bridge_key_set(bridge_service(), e)
    set_bwipe(win)
  end
  if hit == 107
    as_set(win, SS_FIELD, 5)
  end
endfn

; a key (field 4) or a model's name (field 5) is typed or pasted; Enter hands it to the bridge and wipes it here
fn set_bkey win:i64 f:i64 c:i64 mods:i64
  sv = bridge_service()
  if c == 13
    ok = 0
    if f == 4
      b = static SBK
      n = as_get(win, SS_BK)
      v = slice b 0 n
      if n > 0
        ok = bridge_key_set(sv, v)
      end
    else
      m = static SBM
      n2 = as_get(win, SS_BM)
      v2 = slice m 0 n2
      ok = bridge_model_set(sv, v2)
    end
    set_bwipe(win)
    as_set(win, SS_FIELD, 0)
    set_say(win, AT_ST_BR_BAD)
    if ok != 0
      set_say(win, AT_ST_BR_SAVED)
    end
    ret
  end
  if c == 9
    as_set(win, SS_FIELD, 9 - f)
    ret
  end
  set_btype(win, f, c)
endfn

fn set_btype win:i64 f:i64 c:i64
  if f == 4
    b = static SBK
    s = slice b 0 250
    as_set(win, SS_BK, ln_secret(s, as_get(win, SS_BK), 250, c))
  else
    m = static SBM
    s2 = slice m 0 60
    as_set(win, SS_BM, ln_edit(s2, as_get(win, SS_BM), 60, c))
  end
endfn

; ---------------------------------------------------------------- the account and the drive
; What Settings asks of the desktop for them. Here it is done at once; Settings as a program outside the kernel asks for the same by
; these names (prog/desk.txt), so nothing below takes a length it does not check.
; b: the typed fields, 40 bytes each, the current password first and the new one second; o1 and n1 their lengths.
; 1 when the current one was right and the sign-in password is now the new one
fn acct_change b:buf o1:i64 n1:i64 -> i64
  pb = static PB
  if len(b) < 80
    ret 0
  end
  o1 = clamp(o1, 0, 40)
  n1 = clamp(n1, 0, 40)
  for i 0 o1
    pb[i] = b[i]
  end
  gset(G_PWLEN, o1)
  ok = pw_ok()
  wipe_pw()
  if ok == 0
    ret 0
  end
  for i 0 n1
    pb[i] = b[40 + i]
  end
  gset(G_PWLEN, n1)
  gset(G_PWHASH, pw_hash())
  wipe_pw()
  ret 1
endfn

; the owner erases the drive: only with the sign-in password s, because there is no way back. 0 when it was wrong
fn acct_erase s:buf -> i64
  pb = static PB
  n = imin(len(s), 40)
  for i 0 n
    pb[i] = s[i]
  end
  gset(G_PWLEN, n)
  ok = pw_ok()
  wipe_pw()
  if ok == 0
    ret 0
  end
  wipe_now()
  ret 1
endfn

; a new password for the drive itself, fields as for acct_change: the host checks the current one and wraps the key again
; (boot/main.p nes_rekey); how it went comes with nesr_take
fn drive_pw_change b:buf o1:i64 n1:i64
  if len(b) < 80
    ret
  end
  q = static NPW
  q.u64[0] = clamp(o1, 0, 40)
  q.u64[1] = clamp(n1, 0, 40)
  for i 0 40
    q[16 + i] = b[i]
    q[80 + i] = b[40 + i]
  end
  drive_pw_ask()
endfn

; a recovery key for the drive (make 1) or none any more (0), with the drive's password in the first n bytes of s
fn drive_rk_change make:i64 s:buf n:i64
  if len(s) < 40
    ret
  end
  q = static NPW
  q.u64[0] = clamp(n, 0, 40)
  for i 0 40
    q[16 + i] = s[i]
  end
  drive_rk_ask(make)
endfn

; how the host's work on the drive's password or key went, told once: 0 nothing yet
fn nesr_take -> i64
  r = gget(G_NESR)
  if r != 0
    gset(G_NESR, 0)
  end
  ret r
endfn

; the new recovery key, 35 characters, handed over once
fn rk_take dst:buf
  q = static NPW
  n = imin(len(dst), 35)
  for i 0 n
    dst[i] = q[80 + i]
  end
  for i 0 35
    q[80 + i] = 0
  end
endfn

; the host works on a new drive password: say how it went
fn set_tick win:i64
  r = nesr_take()
  if r == 0
    ret
  end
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
        b = static RKS
        ks = slice b 0 35
        rk_take(ks)
        as_set(win, SS_MSG, 0)
        as_set(win, SS_RK, 1)
      end
    end
    ret
  end
  if as_get(win, SS_SEC) == SF_DRIVEPW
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
  n = as_get(win, SS_L1)
  if n == 0
    set_say(win, AT_ST_PW_WRONG)
    ret
  end
  s = slice b 0 40
  drive_rk_change(make, s, n)
  set_clear(win)
  as_set(win, SS_FIELD, 1)
  as_set(win, SS_RK, 3 - make)
  set_say(win, AT_ST_RK_WAIT)
endfn

; the page of the recovery key, from ry down
fn rk_page win:i64 cx:i64 ry:i64 cw:i64
  ink = th_ink()
  rx = cx + cw
  if as_get(win, SS_RK) == 1
    dk(F_ROWT, cx, ry, AT_ST_RK_SHOW, ink)
    edged(cx, ry + 32, cw, 56, 10)
    b = static RKS
    s = slice b 0 35
    dt(F_MONO2, cx + (cw - dtw(F_MONO2, s)) / 2, ry + 48, s, ink)
    dk(F_SMALL, cx, ry + 98, AT_ST_RK_ONCE, th_muted())
    hot_set(1)
    btn(80, rx - 240, ry + 148, 240, AT_ST_RK_DONE)
    ret
  end
  has = sys_get(SYS_RKEY)
  dk(F_BODY, cx, ry + 8, AT_ST_RK_NONE - has, ink)
  dk(F_BODY, cx, ry + 56, AT_ST_RK_PW, ink)
  pl = sdots(win, 0)
  dots = static STMP
  ds = slice dots 0 pl
  tfield(rx - 300, ry + 48, 300, ds, sel_flag(as_get(win, SS_FIELD), 1))
  hit(81, rx - 300, ry + 48, 300, 36)
  hot_set(1)
  btn(80, rx - 200, ry + 100, 200, AT_ST_RK_MAKE + has)
  if has != 0
    btn(87, rx - 332, ry + 100, 120, AT_ST_RK_REMOVE)
  end
  if sys_get(SYS_DISK) == 0
    ux_off(rx - 200, ry + 100, 200, 36, T_W_DRIVE)
  end
  if as_get(win, SS_MSG) > 0
    dk(F_BODY, cx, ry + 108, as_get(win, SS_MSG) - 1, th_acc_text())
  end
endfn

; the owner erases the drive: with the sign-in password, because there is no way back
fn set_erase win:i64
  b = static SPW
  n = as_get(win, SS_L1)
  s = slice b 0 n
  ok = acct_erase(s)
  for i 0 n
    b[i] = 0
  end
  as_set(win, SS_L1, 0)
  if ok == 0
    set_say(win, AT_ST_PW_WRONG)
  end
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
  n = as_get(win, SS_L2)
  if n < 8
    set_say(win, AT_ST_DP_SHORT)
    ret
  end
  if set_same(win) == 0
    set_say(win, AT_ST_PW_MISMATCH)
    ret
  end
  s = slice b 0 80
  drive_pw_change(s, as_get(win, SS_L1), n)
  for i 0 120
    b[i] = 0
  end
  as_set(win, SS_L1, 0)
  as_set(win, SS_L2, 0)
  as_set(win, SS_L3, 0)
  as_set(win, SS_FIELD, 0)
  set_say(win, AT_ST_DP_WAIT)
endfn

; verify the current password against the login hash, then re-key to the new one
fn set_password win:i64
  b = static SPW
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
  s = slice b 0 80
  ok = acct_change(s, o1, n1)
  if ok == 0
    set_say(win, AT_ST_PW_WRONG)
    ret
  end
  for i 0 120
    b[i] = 0
  end
  as_set(win, SS_L1, 0)
  as_set(win, SS_L2, 0)
  as_set(win, SS_L3, 0)
  as_set(win, SS_FIELD, 0)
  set_say(win, AT_ST_PW_OK)
endfn

; a labelled line of its own (the mixer): label and description on the left, the control is drawn by the caller
fn srow cx:i64 y:i64 k:i64 d:i64
  dk(F_BODY, cx, y, k, th_ink())
  dk(F_SMALL, cx, y + 24, d, th_muted())
endfn

; the pages are made of groups: a pale card with rows on it, a hairline between two rows. A row is 64 high, its words 20 from the
; left edge, its control 20 from the right one
const ROWH 64
fn grp x:i64 y:i64 w:i64 h:i64
  rrect(x, y, w, h, pk(12, th_edge(), 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(11, th_field(), 256))
endfn
; the words of a row whose top is y; nd = 1 << 32 for the first row of a group (no hairline above) | what it does (0: nothing to add)
fn grow x:i64 y:i64 w:i64 k:i64 nd:i64
  if nd >> 32 == 0
    sep(x + 20, y, w - 40)
  end
  d = nd & 0xffffffff
  if d != 0
    dk(F_BODY, x + 20, y + 10, k, th_ink())
    dk(F_SMALL, x + 20, y + 34, d, th_muted())
  else
    dk(F_BODY, x + 20, y + 21, k, th_ink())
  end
endfn
; a row that only tells something: its value at the right
fn sval x:i64 y:i64 w:i64 v:i64 col:i64
  dkr(F_BODY, x + w - 20, y + 21, v, col)
endfn
; what is typed in password field i, as dots, into STMP; returns how many
fn sdots win:i64 i:i64 -> i64
  dots = static STMP
  pl = as_get(win, SS_L1 + i)
  for q 0 pl
    dots[q] = 137
  end
  ret pl
endfn

; the three themes, each a card with a picture of itself; without the room for that (big 0) a card with its name. The desktop behind
; the window shows a choice at once, so the page has no preview of its own
fn look_cards cx:i64 y:i64 cw:i64 big:i64
  sk = ss_get(S_THEME)
  if sk >= 2
    sk -= 1
  end
  w = (cw - 32) / 3
  h = 52
  if big != 0
    h = LOOK_PH + 58
  end
  for i 0 3
    px = cx + i * (w + 16)
    if i == sk
      rrect(px - 2, y - 2, w + 4, h + 4, pk(14, th_acc(), 256))
      rrect(px, y, w, h, pk(12, th_field(), 256))
    else
      grp(px, y, w, h)
    end
    if big != 0
      brand(px + (w - LOOK_PW) / 2, y + 8, 3 | (i << 2))
    end
    dk(F_BODY, px + 14, y + h - 37, AT_ST_SKIN0 + i, th_ink())
    if i == sk
      ic(52, px + w - 34, y + h - 36, 20, th_acc0())
    end
    hit(95 + i, px, y, w, h)
    cur_area(px, y, w, h, CU_HAND)
  end
endfn

const LOOK_PW 256
const LOOK_PH 144
fn set_apps win:i64 cx:i64 ry:i64 cw:i64
  dk(F_SMALL, cx, ry, AT_ST_APPS_D, th_muted())
  ry += 28
  nm = static STMP
  ; how many there are (the numbers have gaps), and the page of them that shows: two columns of ten
  total = 0
  for a 1 NAPPS
    total += app_has(a)
  end
  pages = imax((total + SS_APER - 1) / SS_APER, 1)
  pg = clamp(as_get(win, SS_APAGE), 0, pages - 1)
  as_set(win, SS_APAGE, pg)
  half = SS_APER / 2
  colw = cw / 2
  grp(cx, ry, cw, half * 44 + 16)
  rrect(cx + colw, ry + 16, 1, half * 44 - 16, pk(0, th_line(), 256))
  n = 0
  for a 1 NAPPS
    if app_has(a) != 0
      if n / SS_APER == pg
        m = n - pg * SS_APER
        ax = cx + m / half * colw + 20
        ay = ry + 8 + m % half * 44
        nn = app_name(a, nm)
        app_tile(a, ax, ay + 7, 30)
        ns = slice nm 0 nn
        dtf(F_BODY, ax + 42, ay + 11, ns, fit(colw - 148, th_ink()))
        ; Settings is open already
        if a != A_SET
          btn(300 + a, ax + colw - 102, ay + 4, 66, AT_ST_OPEN)
        end
      end
      n += 1
    end
  end
  if pages > 1
    by = ry + half * 44 + 28
    if pg > 0
      btn(92, cx, by, 96, AT_PG_PREV)
    end
    if pg < pages - 1
      btn(93, cx + cw - 96, by, 96, AT_PG_NEXT)
    end
    ; "2 / 5" between them
    n = uw_itoa(nm, 0, pg + 1)
    nm[n] = 32
    nm[n + 1] = 47
    nm[n + 2] = 32
    n = uw_itoa(nm, n + 3, pages)
    ns = slice nm 0 n
    dsc(F_SMALL, cx, by + 10, ns, fit(cw, th_muted()))
  end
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
