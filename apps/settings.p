; apps/settings.p: Settings. Nine pages in a sidebar: Screen and sound, Look, Network, Privacy and security, Apps,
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
; Apps: which page of the list shows, twenty apps on each
const SS_APAGE 8
const SS_APER 20
; the new key, from when the host made it until the owner has written it down
; the online AI service (ai/bridge.p): a key or a model's name while it is typed, and how long each is
const SS_BK 8
const SS_BM 9
static SBK 256
static SBM 64
static RKS 40
static SPW 128
static STMP 64

fn set_init win:i64
  for k 0 10
    as_set(win, k, 0)
  end
  set_bwipe(win)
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
  if hit >= 62
    if hit <= 65
      set_bclick(win, hit)
    end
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
  if hit == 92
    as_set(win, SS_APAGE, imax(as_get(win, SS_APAGE) - 1, 0))
  end
  if hit == 93
    as_set(win, SS_APAGE, as_get(win, SS_APAGE) + 1)
  end
  if hit >= 400
    if hit < 400 + NAPPS
      launch(hit - 400)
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
  if f >= 4
    set_bkey(win, f, c, mods)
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

; ---------------------------------------------------------------- the online AI service (Network)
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

; 62 the next service (Off, Claude, OpenAI, Google Gemini), 63 the key's field, 64 the key is removed, 65 the model's field
fn set_bclick win:i64 hit:i64
  as_set(win, SS_MSG, 0)
  if hit == 62
    bridge_service_set((bridge_service() + 1) % 4)
    set_bwipe(win)
    as_set(win, SS_FIELD, 0)
  end
  if hit == 63
    as_set(win, SS_FIELD, 4)
  end
  if hit == 64
    b = static SBK
    e = slice b 0 0
    bridge_key_set(bridge_service(), e)
    set_bwipe(win)
  end
  if hit == 65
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
  if mods == 4
    if c == 118
      cb = static CLIP
      for i 0 clip_len()
        set_btype(win, f, cb[i])
      end
    end
    ret
  end
  set_btype(win, f, c)
endfn

fn set_btype win:i64 f:i64 c:i64
  if f == 4
    b = static SBK
    s = slice b 0 250
    as_set(win, SS_BK, uw_edit(s, as_get(win, SS_BK), 250, c))
  else
    m = static SBM
    s2 = slice m 0 60
    as_set(win, SS_BM, uw_edit(s2, as_get(win, SS_BM), 60, c))
  end
endfn

; the group on the Network page: the service, and for a chosen one its key and its model
fn set_bridge win:i64 cx:i64 ry:i64 cw:i64
  ink = th_ink()
  mut = th_muted()
  rx = cx + cw - 20
  sv = bridge_service()
  has = bridge_key_len(sv)
  rows = 1
  if sv != 0
    rows = 3
  end
  grp(cx, ry, cw, rows * ROWH)
  d = AT_ST_BR_OFF_D
  if sv != 0
    d = AT_ST_BR_NOKEY_D
    if has != 0
      d = AT_ST_BR_ON_D
    end
  end
  grow(cx, ry, cw, AT_ST_BR, 1 << 32 | d)
  btn(62, rx - 170, ry + 14, 170, AT_ST_BR0 + sv)
  if sv == 0
    ret
  end
  ry += ROWH
  d = AT_ST_BR_KEY_NO
  if has != 0
    d = AT_ST_BR_KEY_YES
  end
  if as_get(win, SS_MSG) > 0
    d = as_get(win, SS_MSG) - 1
  end
  grow(cx, ry, cw, AT_ST_BR_KEY, d)
  dots = static STMP
  pl = imin(as_get(win, SS_BK), 22)
  if has != 0
    ; a key that is there shows as dots, and not how long it is
    if as_get(win, SS_FIELD) != 4
      pl = 12
    end
  end
  for q 0 pl
    dots[q] = 137
  end
  ds = slice dots 0 pl
  fw = 240
  if has == 0
    fw = 340
  end
  tfield(rx - 340, ry + 14, fw, ds, sel_flag(as_get(win, SS_FIELD), 4))
  hit(63, rx - 340, ry + 14, fw, 36)
  if has != 0
    btn(64, rx - 90, ry + 14, 90, AT_ST_BR_REMOVE)
  end
  ry += ROWH
  grow(cx, ry, cw, AT_ST_BR_MODEL, AT_ST_BR_MODEL_D)
  if as_get(win, SS_FIELD) == 5
    m = static SBM
    n = as_get(win, SS_BM)
    ms = slice m 0 n
    tfield(rx - 340, ry + 14, 340, ms, 1)
  else
    nm = static STMP
    ns = slice nm 0 64
    n2 = bridge_model(sv, ns)
    ms2 = slice nm 0 n2
    tfield(rx - 340, ry + 14, 340, ms2, 0)
  end
  hit(65, rx - 340, ry + 14, 340, 36)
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
; the same pages for the list at the left: line icons in their purpose colours, since a 3D picture fades at this size (DESIGN.md, 7)
fn set_icon i:i64 x:i64 y:i64
  g = set_glyph(i)
  p = PU_BLUE
  if i == 0
    g = 27
    p = PU_SLATE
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
  ic(g, x, y + 1, 20, pu_ink(p))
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
; one of several: a ring, filled when chosen
fn sradio x:i64 y:i64 on:i64
  if on != 0
    rrect(x, y, 20, 20, pk(10, th_acc(), 256))
    rrect(x + 6, y + 6, 8, 8, pk(4, 0xffffff, 256))
  else
    rrect(x, y, 20, 20, pk(10, th_outline(), 256))
    rrect(x + 2, y + 2, 16, 16, pk(8, th_field(), 256))
  end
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

fn set_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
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
  as_set(win, 100, cx + cw - 260)
  as_set(win, 101, 240)
  dk(F_H2, cx, top, AT_ST_SYSTEM + sec, ink)
  ry = top + 52
  if sec == 0
    set_system(cx, ry, cw)
  end
  if sec == 1
    set_look(cx, ry, cw, y + h - 16)
  end
  if sec == 2
    ; what is there, in words: a switch for a radio NeOS cannot drive would switch nothing
    grp(cx, ry, cw, 3 * ROWH)
    k = AT_ST_NET_OFF
    if sys_get(SYS_LINK) != 0
      k = AT_ST_NET_ON
    end
    grow(cx, ry, cw, AT_ST_CABLE, 1 << 32 | AT_ST_CABLE_D)
    sval(cx, ry, cw, k, ink)
    grow(cx, ry + ROWH, cw, AT_ST_WIFI, AT_ST_WIFI_D)
    sval(cx, ry + ROWH, cw, AT_ST_NONE, th_muted())
    grow(cx, ry + 2 * ROWH, cw, AT_ST_BT, AT_ST_BT_D)
    sval(cx, ry + 2 * ROWH, cw, AT_ST_NONE, th_muted())
    set_bridge(win, cx, ry + 3 * ROWH + 20, cw)
  end
  if sec == 3
    set_privacy(win, cx, ry, cw)
  end
  if sec == 4
    set_apps(win, cx, ry, cw)
  end
  if sec == 5
    grp(cx, ry, cw, 2 * ROWH)
    grow(cx, ry, cw, AT_ST_REDUCE, 1 << 32 | AT_ST_REDUCE_D)
    toggle(60, cx + cw - 66, ry + 19, ss_get(S_REDUCE))
    grow(cx, ry + ROWH, cw, AT_ST_CONTRAST, AT_ST_CONTRAST_D)
    toggle(61, cx + cw - 66, ry + ROWH + 19, ss_get(S_CONTRAST))
  end
  if sec == 6
    grp(cx, ry, cw, 3 * ROWH)
    grow(cx, ry, cw, AT_ST_CLOCK24, 1 << 32 | AT_ST_CLOCK24_D)
    toggle(72, cx + cw - 66, ry + 19, ss_get(S_CLOCK24))
    grow(cx, ry + ROWH, cw, AT_ST_LANG, 0)
    sval(cx, ry + ROWH, cw, AT_ST_LANG_V, th_muted())
    grow(cx, ry + 2 * ROWH, cw, AT_ST_KEYB, 0)
    sval(cx, ry + 2 * ROWH, cw, AT_ST_KEYB_V, th_muted())
  end
  if sec == 7
    set_account(win, cx, ry, cw)
  end
  if sec == 8
    set_about(win, cx, ry, cw)
  end
endfn

fn set_system cx:i64 ry:i64 cw:i64
  mut = th_muted()
  rx = cx + cw - 20
  dk(F_SMALL, cx, ry, AT_ST_DISPLAY, mut)
  ry += 26
  grp(cx, ry, cw, 2 * ROWH + 110)
  grow(cx, ry, cw, AT_ST_BRIGHT, 1 << 32 | AT_ST_BRIGHT_D)
  slider(20, rx - 240, ry + 20, 240, ss_get(S_BRIGHT))
  ry += ROWH
  grow(cx, ry, cw, AT_ST_NIGHT, AT_ST_NIGHT_D)
  toggle(21, rx - 46, ry + 19, ss_get(S_NIGHT))
  ry += ROWH
  grow(cx, ry, cw, AT_ST_SIZE, AT_ST_SIZE_D)
  segs(23, cx + 20, ry + 60, (4 << 32) | 146, AT_ST_RES0 << 8 | ss_get(S_RES))
  ry += 110 + 20
  dk(F_SMALL, cx, ry, AT_ST_SOUND, mut)
  ry += 26
  grp(cx, ry, cw, ROWH)
  grow(cx, ry, cw, AT_ST_VOLUME, 1 << 32 | AT_ST_VOLUME_D)
  slider(22, rx - 240, ry + 20, 240, ss_get(S_VOL))
  if sys_get(SYS_SND) == 0
    ux_off(rx - 250, ry + 16, 252, 32, T_W_AUDIO)
  end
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
fn set_look cx:i64 top:i64 cw:i64 low:i64
  rx = cx + cw - 20
  btn(98, cx + cw - 100, top - 52, 100, AT_ST_UNDO)
  if theme_can_undo() == 0
    ux_off(cx + cw - 100, top - 52, 100, 36, T_W_UNDO)
  end
  ry = top
  big = 0
  if cw >= 3 * (LOOK_PW + 12) + 32
    if low - top >= LOOK_PH + 58 + 16 + 4 * ROWH
      big = 1
    end
  end
  look_cards(cx, ry, cw, big)
  ry += 68 + big * (LOOK_PH + 6)
  grp(cx, ry, cw, 4 * ROWH)
  grow(cx, ry, cw, AT_ST_THEME, 1 << 32)
  how = ss_get(S_DARK) + 1
  if ss_get(S_AUTO) != 0
    how = 0
  end
  segs(29, rx - 318, ry + 14, (3 << 32) | 106, AT_ST_AUTO << 8 | how)
  ; the stone is pale: dark mode would put pale text on it
  if ss_get(S_THEME) == 2
    ux_off(rx - 104, ry + 16, 102, 32, T_W_MARBLE)
  end
  ry += ROWH
  ; one row for colour: six ready ones, and a strip round the whole circle of hues
  grow(cx, ry, cw, AT_ST_ACCENT, AT_ST_ACCENT_D)
  for i 0 6
    sw = rx - 264 - 6 * 38 + i * 38
    if ss_get(S_ACC) == i
      rrect(sw - 3, ry + 15, 34, 34, pk(17, th_ink(), 90))
      rrect(sw - 1, ry + 17, 30, 30, pk(15, th_field(), 256))
      rrect(sw + 2, ry + 20, 24, 24, pk(12, accent_col(i), 256))
    else
      rrect(sw, ry + 18, 28, 28, pk(14, accent_col(i), 256))
    end
    hit(32 + i, sw - 3, ry + 15, 34, 34)
  end
  sx = rx - 240
  rrect(sx - 2, ry + 23, 244, 18, pk(9, th_edge(), 256))
  for i 0 60
    r = 0
    if i == 0
      r = 7
    end
    if i == 59
      r = 7
    end
    rrect(sx + i * 4, ry + 25, 4, 14, pk(0, lc_strip(i), 256))
  end
  h = lc_hue()
  if h >= 0
    kx = sx + h * 240 / 360
    rrect(kx - 11, ry + 21, 22, 22, pk(11, th_ink(), 256))
    rrect(kx - 9, ry + 23, 18, 18, pk(9, 0xffffff, 256))
    rrect(kx - 6, ry + 26, 12, 12, pk(6, th_acc0(), 256))
  end
  hit(38, sx - 6, ry + 16, 252, 32)
  ux_slider((cw() << 12) | 38, sx - 6, ry + 16, 252, 32)
  ry += ROWH
  grow(cx, ry, cw, AT_PN_CORNER, 0)
  wd = dkw(F_SMALL, AT_ST_SQUARE)
  dk(F_SMALL, sx - wd - 78, ry + 22, AT_ST_SQUARE, th_muted())
  slider(45, sx - 60, ry + 20, 240, lk_or(LK_CORNER, 8) * 100 / 24)
  dkr(F_SMALL, rx, ry + 22, AT_ST_ROUND, th_muted())
  ; the colours follow the sound
  ry += ROWH
  grow(cx, ry, cw, AT_ST_PULSE, AT_ST_PULSE_D)
  p = (lk_or(LK_PULSE, LC_PULSE) * 3 + 50) / 100
  segs(40, rx - 4 * 84, ry + 14, (4 << 32) | 84, AT_ST_PULSE0 << 8 | p)
  if ss_get(S_REDUCE) != 0
    ux_off(rx - 4 * 84, ry + 14, 4 * 84, 36, T_W_REDUCE)
  end
  ry += ROWH + 16
  ; what is not on this page: in words, or the panel with the finer things
  if low - ry >= 56
    rrect(cx, ry, cw, 56, pk(12, pu_tint(PU_VIOLET), 256))
    icon(app_glyph(A_VEGA), cx + 16, ry + 13, 30, PU_VIOLET)
    dk(F_BODY, cx + 60, ry + 17, AT_ST_SAYIT, th_ink())
    btn(46, cx + cw - 248, ry + 10, 116, AT_ST_ASKV)
    btn(47, cx + cw - 122, ry + 10, 112, AT_ST_MORE)
  end
endfn

fn set_privacy win:i64 cx:i64 ry:i64 cw:i64
  ink = th_ink()
  mut = th_muted()
  rx = cx + cw - 20
  dk(F_BODY, cx, ry, AT_ST_WIPE, ink)
  k = AT_ST_WIPE_D
  if ss_get(S_WIPE) == 2
    k = AT_ST_ERASE_D
    if as_get(win, SS_MSG) > 0
      k = as_get(win, SS_MSG) - 1
    end
  end
  dk(F_SMALL, cx, ry + 24, k, mut)
  ry += 52
  grp(cx, ry, cw, 150)
  for i 0 3
    on = sel_flag(ss_get(S_WIPE), i)
    if i > 0
      sep(cx + 20, ry, cw - 40)
    end
    sradio(cx + 20, ry + 15, on)
    dk(F_BODY, cx + 54, ry + 14, AT_ST_WIPE0 + i, ink)
    hit(50 + i, cx + 4, ry + 3, 300, 44)
    if on != 0
      if i == 1
        dkr(F_SMALL, rx - 150, ry + 16, AT_ST_WIPEN, mut)
        ms = static STMP
        ms[0] = 142
        mss = slice ms 0 1
        btns(53, rx - 138, ry + 7, 40, mss)
        dnum(F_ROWT, rx - 82, ry + 11, ss_get(S_WIPEN), ink)
        ms[1] = 43
        pss = slice ms 1 1
        btns(54, rx - 40, ry + 7, 40, pss)
      end
      if i == 2
        pl = sdots(win, 0)
        dots = static STMP
        ds = slice dots 0 pl
        tfield(rx - 340, ry + 7, 180, ds, sel_flag(as_get(win, SS_FIELD), 1))
        hit(59, rx - 340, ry + 7, 180, 36)
        btn(58, rx - 150, ry + 7, 150, AT_ST_ERASE)
      end
    end
    ry += 50
  end
  ry += 20
  grp(cx, ry, cw, 3 * ROWH)
  grow(cx, ry, cw, AT_ST_TELEM, 1 << 32 | AT_ST_TELEM_D)
  toggle(55, rx - 46, ry + 19, ss_get(S_TELEM))
  ux_off(rx - 52, ry + 15, 58, 34, T_W_SEND)
  ry += ROWH
  grow(cx, ry, cw, AT_ST_VEGA, AT_ST_VEGA_D)
  toggle(56, rx - 46, ry + 19, ss_get(S_VEGA))
  ux_off(rx - 52, ry + 15, 58, 34, T_W_VEGA)
  ry += ROWH
  grow(cx, ry, cw, AT_ST_LOCK, AT_ST_LOCK_D)
  lm = lock_min(ss_get(S_LOCK))
  if lm == 0
    btn(57, rx - 110, ry + 14, 110, AT_ST_LOCK0)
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
    btns(57, rx - 110, ry + 14, 110, ls)
  end
endfn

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
          btn(400 + a, ax + colw - 102, ay + 4, 66, AT_ST_OPEN)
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

fn set_account win:i64 cx:i64 ry:i64 cw:i64
  ink = th_ink()
  mut = th_muted()
  rx = cx + cw - 20
  grp(cx, ry, cw, 84)
  ws_portrait(cx + 48, ry + 42, 28, F_H1)
  ws_name(F_ROWT, cx + 92, ry + 18, ink)
  dk(F_SMALL, cx + 92, ry + 46, AT_ST_USER_V, mut)
  ry += 104
  grp(cx, ry, cw, 350)
  dk(F_BODY, cx + 20, ry + 14, AT_ST_PW, ink)
  wh = as_get(win, SS_WHICH)
  dk(F_SMALL, cx + 20, ry + 38, AT_ST_PW_D + wh, mut)
  segs(84, cx + 20, ry + 68, (3 << 32) | 165, AT_ST_PW_W0 << 8 | wh)
  sep(cx + 20, ry + 118, cw - 40)
  fy = ry + 132
  if wh == 2
    rk_page(win, cx + 20, fy, cw - 40)
    ret
  end
  for i 0 3
    dk(F_BODY, cx + 20, fy + 8, AT_ST_PW_OLD + i, ink)
    pl = sdots(win, i)
    dots = static STMP
    ds = slice dots 0 pl
    tfield(rx - 300, fy, 300, ds, sel_flag(as_get(win, SS_FIELD), i + 1))
    hit(81 + i, rx - 300, fy, 300, 36)
    fy += 48
  end
  if as_get(win, SS_MSG) > 0
    dk(F_BODY, cx + 20, fy + 12, as_get(win, SS_MSG) - 1, th_acc_text())
  end
  hot_set(1)
  btn(80, rx - 180, fy + 4, 180, AT_ST_PW_SAVE)
endfn

fn set_about win:i64 cx:i64 ry:i64 cw:i64
  ink = th_ink()
  mut = th_muted()
  grp(cx, ry, cw, 142)
  brand(cx + 20, ry + 16, 2)
  dk(F_H1, cx + 188, ry + 34, AT_ST_NAME, ink)
  dk(F_BODY, cx + 188, ry + 82, AT_ST_VER, mut)
  ry += 162
  grp(cx, ry, cw, 2 * ROWH + 104)
  grow(cx, ry, cw, AT_ST_PTYPE, 1 << 32 | AT_ST_KERN)
  grow(cx, ry + ROWH, cw, AT_ST_DRIVE, AT_ST_DRIVE_V)
  ry += 2 * ROWH
  sep(cx + 20, ry, cw - 40)
  dk(F_BODY, cx + 20, ry + 14, AT_ST_HOST, ink)
  dkr(F_BODY, cx + cw - 20, ry + 14, AT_ST_HOST_V, mut)
  sep(cx + 20, ry + 52, cw - 40)
  dk(F_BODY, cx + 20, ry + 66, AT_ST_CPU, ink)
  dkr(F_BODY, cx + cw - 20, ry + 66, AT_ST_CPU_V, mut)
  ry += 124
  btn(90, cx, ry, 190, AT_ST_UPD)
  btn(91, cx + 202, ry, 250, AT_ST_GS)
  if as_get(win, SS_MSG) > 0
    dk(F_BODY, cx, ry + 48, as_get(win, SS_MSG) - 1, th_acc_text())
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
