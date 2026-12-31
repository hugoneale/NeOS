; ctx.p: the menu of the right button, one for everything: the desktop, the dock, the top bar, windows and what is in them.
; Compact P-Type (lowered by `p op`).
; Whoever is asked for a menu lists its entries with ctx_* of apps/sdk.p and hands them over (ctx_show). An entry says what happens when it
; is chosen: a key or a control of the window's own app, so that an app needs no second way to do a thing, or one of the shell's
; own deeds below, which only the shell may list. An entry that cannot be used stays in the list, dimmed, and says why (rule: ux.p).
; An overlay (shell/snap.p): 1 the window, 2 the entry under the keys, 4 5 where it stands, 22 the window whose answer is awaited, 23 24 where the button was.

; the shell's deeds: kind << 32 | what
const CK_WIN 16      ; the window's own menu, entry 0 to 7
const CK_LAUNCH 17   ; open app
const CK_ALLOF 18    ; the windows of an app: 256 close, 512 minimise, + the app
const CK_SET 19      ; Settings at a page
const CK_POWER 20    ; lock 0, restart 1, off 2, sleep 3, asked as from the power button
const CK_DO 21       ; ctx_do
const CK_RAISE 22    ; bring window i to the front

const CM_W 252
const CM_ROW 32
const CM_GAP 9

static CMT 512       ; the menu that shows: how many, then for each entry its words, its deed, why not, its height before it
fn cm_n -> i64
  c = static CMT
  ret c.u64[0]
endfn
fn cm i:i64 k:i64 -> i64
  c = static CMT
  ret c.u64[1 + i * 4 + k]
endfn
fn cm_h -> i64
  n = cm_n()
  if n == 0
    ret 0
  end
  ret cm(n - 1, 3) + CM_ROW + 16
endfn

; take over the list that was made (apps/sdk.p, CTB) and show it at x, y for window id (0: the desktop itself).
; Empty: the window's own menu instead
fn ctx_open id:i64 x:i64 y:i64
  b = static CTB
  c = static CMT
  n = b.u64[0]
  if n == 0
    if id == 0
      ret
    end
    ctx_window(id)
    n = b.u64[0]
  end
  c.u64[0] = n
  h = 0
  for i 0 n
    w = b.u64[1 + i * 3]
    if w >> 40 != 0
      if i > 0
        h += CM_GAP
      end
    end
    c.u64[1 + i * 4] = w & 0xffffffffff
    c.u64[2 + i * 4] = b.u64[2 + i * 3]
    c.u64[3 + i * 4] = b.u64[3 + i * 3]
    c.u64[4 + i * 4] = h
    h += CM_ROW
  end
  ov_close()
  ov_set(0, OV_MENU)
  ov_set(1, id)
  ov_set(22, 0)
  W = gget(G_W)
  H = gget(G_H)
  h = cm_h()
  ; beside the pointer; to its left or above it where the screen ends
  if x + CM_W + 8 > W
    x = x - CM_W
  end
  if y + h + 8 > H
    y = y - h
  end
  lo = 8
  hi = H - h - 8
  if id == 0
    ; a bar's menu stands clear of the bar
    if gget(G_START) == 0
      lo = TOPH + 4
      hi = H - TASKBAND - h - 2
    end
  end
  ov_set(4, clamp(x, 8, W - CM_W - 8))
  ov_set(5, clamp(y, lo, imax(hi, lo)))
  ov_set(2, 0 - 1)
  gset(G_MENU, 0)
endfn

; the menu of a window: its title bar, Alt+Space, a card in Task View
fn menu_open id:i64 x:i64 y:i64
  ctx_new()
  ctx_window(id)
  ctx_open(id, x, y)
endfn
fn ctx_window id:i64
  m = wget(id, W_MODE)
  no = 0
  if m == M_NORMAL
    no = T_W_ALREADY
  end
  ctx_put(T_WM_RESTORE | CT_T, 0, CK_WIN << 32, no)
  no = 0
  if m != M_NORMAL
    no = T_W_RESTFIRST
  end
  ctx_put(T_WM_MOVE | CT_T, 0, CK_WIN << 32 | 1, no)
  no = 0
  if m == M_MAX
    no = T_W_RESTFIRST
  end
  if wm_docked(id) != 0
    no = T_W_ISPANEL
  end
  ctx_put(T_WM_SIZE | CT_T, 0, CK_WIN << 32 | 2, no)
  ctx_put(T_M_MIN | CT_T, 58, CK_WIN << 32 | 3, 0)
  if m == M_MAX
    no = T_W_ALREADY
  end
  ctx_put(T_WM_MAXI | CT_T, 59, CK_WIN << 32 | 4, no)
  g = 0
  if wm_ontop(id) != 0
    g = 52
  end
  ctx_put(T_M_ONTOP | CT_T, g, CK_WIN << 32 | 5, 0)
  g = 0
  if wm_every(id) != 0
    g = 52
  end
  ctx_put(T_WM_ALL | CT_T, g, CK_WIN << 32 | 6, 0)
  ctx_sep()
  ctx_put(T_M_CLOSE | CT_T, 54, CK_WIN << 32 | 7, 0)
endfn

; ---------------------------------------------------------------- what the shell lists
fn ctx_deed k:i64 g:i64 kind:i64 a:i64
  ctx_put(k, g, kind << 32 | a, 0)
endfn
; the desktop, where no window is
fn ctx_desktop
  ctx_deed(T_M_OPENFILES | CT_T, 1, CK_LAUNCH, A_FILES)
  ctx_deed(T_M_NEWDOC | CT_T, 5, CK_LAUNCH, A_EDIT)
  ctx_deed(T_M_NEWTERM | CT_T, 3, CK_LAUNCH, A_TERM)
  ctx_sep()
  ctx_deed(AT_CX_TASKV, 46, CK_DO, 1)
  ctx_deed(AT_CX_NEWDESK, 22, CK_DO, 2)
  ctx_sep()
  ctx_deed(AT_CX_LOOK, 47, CK_SET, 1)
  ctx_deed(AT_CX_SCREEN, 27, CK_SET, 0)
endfn
; a bar where it is empty
fn ctx_bar
  ctx_deed(AT_CX_TASKV, 46, CK_DO, 1)
  ctx_deed(AT_CX_SHOWD, 27, CK_DO, 0)
  ctx_sep()
  ctx_deed(T_APP0 + A_TASK | CT_T, 9, CK_LAUNCH, A_TASK)
  ctx_deed(AT_CX_ALLSET, 4, CK_SET, 0)
endfn
; an app in the dock or in the drawer: open it, or go to one of its windows, and what can be done to all of them
fn ctx_app a:i64
  n = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if wget(i, W_APP) == a
        n += 1
        if n <= 6
          if n > 1
            ctx_deed(T_APP0 + a | CT_T, app_glyph(a), CK_RAISE, i)
          else
            ctx_deed(AT_CX_GOTO, app_glyph(a), CK_RAISE, i)
          end
        end
      end
    end
  end
  if n == 0
    ctx_deed(AT_CX_OPEN, app_glyph(a), CK_LAUNCH, a)
    ret
  end
  ctx_sep()
  ctx_deed(T_M_MIN | CT_T, 58, CK_ALLOF, a | 512)
  ctx_deed(T_M_CLOSE | CT_T, 54, CK_ALLOF, a | 256)
endfn
fn ctx_power
  ctx_deed(T_M_LOCK | CT_T, 21, CK_POWER, 0)
  ctx_deed(T_M_SLEEP | CT_T, 14, CK_POWER, 3)
  ctx_sep()
  ctx_deed(T_M_RESTART | CT_T, 51, CK_POWER, 1)
  ctx_deed(T_M_SHUTDOWN | CT_T, 18, CK_POWER, 2)
endfn
; control k of the bars and the drawer; 0 when it has no menu of its own
fn ctx_control k:i64 -> i64
  a = k - UX_DOCK
  if a > 0
    if a < 30
      ctx_app(a)
      ret 1
    end
  end
  a = k - UX_PIN
  if a > 0
    if a < 60
      ctx_app(a)
      ret 1
    end
  end
  if k == UX_NET
    ctx_deed(AT_CX_OPEN, 48, CK_LAUNCH, A_CTL)
    ctx_deed(AT_CX_NETSET, 10, CK_SET, 2)
    ret 1
  end
  if k == UX_CTL
    ctx_deed(AT_CX_OPEN, 48, CK_LAUNCH, A_CTL)
    ctx_deed(AT_CX_ALLSET, 4, CK_SET, 0)
    ret 1
  end
  if k == UX_VOL
    w = AT_CX_MUTE
    g = 36
    if ss_get(S_MUTE) != 0
      w = AT_CX_UNMUTE
      g = 11
    end
    no = 0
    if sys_get(SYS_SND) == 0
      no = T_W_AUDIO
    end
    ctx_put(w, g, CK_DO << 32 | 3, no)
    ctx_deed(T_APP0 + A_MIX | CT_T, 11, CK_LAUNCH, A_MIX)
    ctx_deed(AT_CX_SNDSET, 4, CK_SET, 0)
    ret 1
  end
  if k == UX_BELL
    no = 0
    if msg_count() == 0
      no = T_W_NOMSG
    end
    ctx_put(AT_CX_CLEARM, 31, CK_DO << 32 | 4, no)
    ret 1
  end
  if k == UX_HIVE
    ctx_deed(AT_CX_OPEN, 35, CK_LAUNCH, A_HIVE)
    ctx_deed(T_APP0 + A_TASK | CT_T, 9, CK_LAUNCH, A_TASK)
    ret 1
  end
  if k == UX_ACCT
    ctx_deed(AT_CX_ACCSET, 23, CK_SET, 7)
    ctx_deed(T_M_LOCK | CT_T, 21, CK_POWER, 0)
    ret 1
  end
  if k == UX_CLOCK
    ctx_deed(T_APP0 + A_CAL | CT_T, 24, CK_LAUNCH, A_CAL)
    ctx_deed(AT_CX_TIMESET, 4, CK_SET, 6)
    ret 1
  end
  if k == UX_GEAR
    ctx_app(A_SET)
    ret 1
  end
  if k == UX_MENUT + 6
    ctx_power()
    ret 1
  end
  if k == UX_MENUT
    k = UX_START
  end
  if k == UX_START
    ctx_deed(T_M_SEARCH | CT_T, 19, CK_DO, 5)
    ctx_deed(AT_CX_ALLSET, 4, CK_SET, 0)
    ctx_deed(T_M_NEWTERM | CT_T, 3, CK_LAUNCH, A_TERM)
    ctx_deed(T_APP0 + A_TASK | CT_T, 9, CK_LAUNCH, A_TASK)
    ctx_sep()
    ctx_power()
    ret 1
  end
  if k == UX_SEARCH
    ctx_put(AT_CX_PASTE, 75, CT_PASTE << 32, ctx_noclip())
    ret 1
  end
  ret 0
endfn

; the right button at x, y with the desktop in front
fn ctx_right x:i64 y:i64
  o = ov(0)
  if o == OV_TASK
    t = ux_key(x, y) - UX_TV
    if t >= 0
      if t < 16
        menu_open(t, x, y)
      end
    end
    ret
  end
  ov_close()
  gset(G_MENU, 0)
  ctx_new()
  k = ux_key(x, y)
  id = k & 4095
  if k >> 12 != 0
    id = 0
  end
  if gget(G_START) != 0
    ; in the drawer: an app, or the search line
    if ctx_control(id) == 0
      if x >= sp_x()
        if x < sp_x() + SP_W
          if y >= sp_y()
            ctx_put(AT_CX_PASTE, 75, CT_PASTE << 32, ctx_noclip())
          end
        end
      end
    end
    ctx_open(0, x, y)
    ret
  end
  bar = 0
  if y < TOPH
    bar = 1
  end
  if y >= gget(G_H) - TASKBAND
    bar = 1
  end
  if bar != 0
    if ctx_control(id) == 0
      ctx_bar()
    end
    ctx_open(0, x, y)
    ret
  end
  h = wm_hit(x, y)
  w = h >> 8
  if w == 0
    ctx_desktop()
    ctx_open(0, x, y)
    ret
  end
  wm_raise(w)
  if y - wget(w, W_Y) < TITLEH
    menu_open(w, x, y)
    ret
  end
  ; what is in the window: its app lists the entries, at once or a moment later when it is a program
  ov_set(22, w)
  ov_set(23, x)
  ov_set(24, y)
  apps_right(w, x, y)
endfn
; what an app calls when its list is complete (apps/sdk.p)
fn ctx_show win:i64
  ctx_take(win)
endfn
; the list of window w is ready. Only an answer to the right button shows, so that no program can open a menu by itself
fn ctx_take w:i64
  if w == 0
    ret
  end
  if ov(22) != w
    ret
  end
  ov_set(22, 0)
  if ov(0) != OV_NONE
    ret
  end
  if gget(G_FOCUS) != w
    ret
  end
  ctx_open(w, ov(23), ov(24))
endfn
; the menu key, or Shift+F10: the menu of the window in front, near its top; of the desktop when there is none
fn ctx_bykey
  w = gget(G_FOCUS)
  ov_close()
  gset(G_MENU, 0)
  gset(G_START, 0)
  ctx_new()
  if w == 0
    ctx_desktop()
    ctx_open(0, gget(G_W) / 2 - CM_W / 2, gget(G_H) / 3)
    ret
  end
  ov_set(22, w)
  ov_set(23, wget(w, W_X) + 60)
  ov_set(24, wget(w, W_Y) + TITLEH + 40)
  ; no place was pointed at: what is chosen in the window counts
  apps_right(w, 0 - 1, 0 - 1)
endfn

; ---------------------------------------------------------------- what an entry does
fn ctx_do i:i64
  if i == 0
    show_desktop()
  end
  if i == 1
    tv_open()
  end
  if i == 2
    scr_new()
  end
  if i == 3
    ss_put(S_MUTE, 1 - ss_get(S_MUTE))
  end
  if i == 4
    used = notes_click(UX_MCLR)
  end
  if i == 5
    if gget(G_START) == 0
      start_toggle()
    end
  end
endfn
fn ctx_winrun id:i64 i:i64
  if win_here(id) == 0
    ret
  end
  if i == 0
    wm_set_mode(id, M_NORMAL)
    wm_raise(id)
  end
  if i == 1
    kb_begin(id, OV_MOVE)
  end
  if i == 2
    kb_begin(id, OV_SIZE)
  end
  if i == 3
    wm_minimise(id)
  end
  if i == 4
    wm_set_mode(id, M_MAX)
  end
  if i == 5
    wm_set_ontop(id, wm_ontop(id) ^ 1)
  end
  if i == 6
    wm_every_set(id, wm_every(id) ^ 1)
  end
  if i == 7
    wm_close(id)
  end
endfn
; what was copied, typed into the line that has the keys: every line of text can be pasted into, also one that knows no clipboard
fn ctx_paste id:i64
  c = static CLIP
  n = imin(clip_len(), 100)
  for i 0 n
    ch = c[i]
    if ch >= 32
      if ch < 127
        if id != 0
          apps_key(id, ch, 0)
        else
          shell_key(ch, 0)
        end
      end
    end
  end
endfn
fn menu_run i:i64
  if i >= cm_n()
    ret
  end
  if cm(i, 2) != 0
    ret
  end
  id = ov(1)
  d = cm(i, 1)
  k = d >> 32
  a = d & 0xffffffff
  ov_close()
  if id != 0
    if win_here(id) == 0
      ret
    end
  end
  if k == CT_KEY
    apps_key(id, a & 255, a >> 8)
  end
  if k == CT_HIT
    apps_hit(id, a, gget(G_MX), gget(G_MY))
  end
  if k == CT_PASTE
    ctx_paste(id)
    ret
  end
  if k < CK_WIN
    ret
  end
  if k == CK_WIN
    ctx_winrun(id, a)
    ret
  end
  if k != CK_DO
    gset(G_START, 0)
  end
  if k == CK_LAUNCH
    launch(a)
  end
  if k == CK_ALLOF
    for w 1 WMAXW
      if wget(w, W_USED) != 0
        if wget(w, W_APP) == a & 255
          if a & 256 != 0
            wm_close(w)
          else
            wm_minimise(w)
          end
        end
      end
    end
  end
  if k == CK_SET
    settings_open(a)
  end
  if k == CK_POWER
    power_do(a)
  end
  if k == CK_DO
    ctx_do(a)
  end
  if k == CK_RAISE
    if wget(a, W_USED) != 0
      wm_restore(a)
      wm_raise(a)
    end
  end
endfn

; ---------------------------------------------------------------- drawing and keys
fn menu_draw
  id = ov(1)
  if id != 0
    if win_here(id) == 0
      ov_close()
      ret
    end
  end
  x = ov(4)
  y = ov(5)
  h = cm_h()
  desk_panel(x, y, CM_W, h, 245)
  ux_hit(UX_BLOCK, x, y, CM_W, h)
  was = cw()
  cw_set(0)
  n = cm_n()
  for i 0 n
    iy = y + 8 + cm(i, 3)
    if i > 0
      if cm(i, 3) - cm(i - 1, 3) > CM_ROW
        sep(x + 14, iy - 5, CM_W - 28)
      end
    end
    w = cm(i, 0)
    no = cm(i, 2)
    if no == 0
      if i == ov(2)
        rrect(x + 6, iy, CM_W - 12, CM_ROW, pk(8, th_ink(), 30))
      end
    end
    g = (w >> 20) & 255
    if g != 0
      ic(g, x + 16, iy + 7, 18, th_ink())
    end
    k = w & 0xffff
    if w & CT_T != 0
      r = t_body(x + 46, iy + 6, k, th_ink())
    else
      dk(F_BODY, x + 46, iy + 6, k, th_ink())
    end
    d = cm(i, 1)
    if d >> 32 == CT_KEY
      if (d >> 8) & 255 == 4
        ; the keys that do the same
        b = static ATB
        m = atext(AT_CX_CTRL)
        b[m] = (d & 255) - 32
        m += 1
        s = slice b 0 m
        dsr(F_SMALL, x + CM_W - 18, iy + 7, s, th_muted())
      end
    end
    if no != 0
      ux_off(x + 6, iy, CM_W - 12, CM_ROW, no)
    else
      ux_hit(UX_MI + i, x + 6, iy, CM_W - 12, CM_ROW)
    end
  end
  cw_set(was)
endfn
fn menu_key c:i64
  if c == 27
    ov_close()
    ret
  end
  n = cm_n()
  s = ov(2)
  d = 0
  if c == 202
    d = n - 1
    if s < 0
      s = 0
    end
  end
  if c == 203
    d = 1
    if s < 0
      s = n - 1
    end
  end
  if d != 0
    for t 0 n
      s = (s + d) % n
      if cm(s, 2) == 0
        ov_set(2, s)
        ret
      end
    end
    ret
  end
  if s >= 0
    if c == 13
      menu_run(s)
      ret
    end
    if c == 10
      menu_run(s)
    end
  end
endfn
