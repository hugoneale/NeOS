; ctx.p: the menu of the right button, one for everything: the desktop, the dock, the top bar, windows and what is in them.
; Compact P-Type (lowered by `p op`).
; Whoever is asked for a menu lists its entries with ctx_* of apps/sdk.p and hands them over (ctx_show). An entry says what happens when it
; is chosen: a key or a control of the window's own app, so that an app needs no second way to do a thing, or one of the shell's
; own deeds below, which only the shell may list. An entry that cannot be used stays in the list, dimmed, and says why (rule: ux.p).
; The menus of the top bar are the same menu, hung under a title (bar_open): File, Edit and View belong to the app in front.
; An overlay (shell/snap.p): 1 the window, 2 the entry under the keys, 4 5 where it stands, 22 the window whose answer is awaited, 23 24 where the button was,
; 25 the title of the top bar it hangs under, from 1 (0: none), 26 how long the answer is awaited, 27 it was the left button: no answer is no menu.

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

static CMT 1152       ; the menu that shows: how many, then for each entry its words, its deed, why not, its height before it
static CMS 512        ; the list as it was handed over (as CTB), before the changes made by hand
static CMX 32         ; 0 how wide, 1 how tall, 2 its surface for those changes
; Lattice lays the entries out (cm_make). A change is for one menu: the desktop's, the dock's, an app's (LS_MENU + the part, LS_MENUA + the app), and
; for the words of an entry, so it finds the entry wherever in the list it stands
const LS_MENU 300
const LS_MENUA 400
const CM_RULE 0x900000   ; the key of a line between entries
fn cm_n -> i64
  c = static CMT
  ret c.u64[0]
endfn
fn cm i:i64 k:i64 -> i64
  c = static CMT
  ret c.u64[1 + i * 4 + k]
endfn
fn cm_h -> i64
  if cm_n() == 0
    ret 0
  end
  c = static CMX
  ret c.u64[1]
endfn
fn cm_w -> i64
  c = static CMX
  ret c.u64[0]
endfn
; the keys that do the same as deed d, as words in ATB: how many letters, 0 for none
fn cm_cut d:i64 -> i64
  if d >> 32 != CT_KEY
    ret 0
  end
  if (d >> 8) & 255 != 4
    ret 0
  end
  b = static ATB
  m = atext(AT_CX_CTRL)
  b[m] = (d & 255) - 32
  ret m + 1
endfn
; lays the list out with its upper left corner at x, y; the entries in their order then stand in CMT
fn cm_make x:i64 y:i64
  b = static CMS
  c = static CMT
  q = static CMX
  n = b.u64[0]
  w = CM_W
  for i 0 n
    k = b.u64[1 + i * 3] & 0xfffff
    r = lt_wide(F_BODY, k) + 64
    m = cm_cut(b.u64[2 + i * 3])
    if m != 0
      t = static ATB
      s = slice t 0 m
      r += tbuf_w(F_SMALL, s) + 24
    end
    w = imax(w, r)
  end
  w = imin(w, gget(G_W) - 16)
  ; hidden to the last one it would be no menu: then it is as it ships
  j = 0
  h = 8
  for go 0 2
    el_begin(0, 32)
    r = el_open(EK_COL, 30)
    el_pad(r, 0, 2, 0)
    for i 0 n
      k = b.u64[1 + i * 3]
      if k >> 40 != 0
        if i > 0
          e = el_box(CM_RULE + i, 20, w, CM_GAP)
          el_flag(e, EF_LOCK)
        end
      end
      e = el_box(k & 0xfffff, 88, w, CM_ROW)
      el(e, EC_TAG, i)
      ; the ways to change it stay in it
      if b.u64[2 + i * 3] >> 32 == CK_DO
        m = b.u64[2 + i * 3] & 255
        if m == 22
          el_flag(e, EF_LOCK)
        end
        if m == 16
          el_flag(e, EF_LOCK)
        end
      end
    end
    el_close()
    lt_quick()
    if go == 0
      lt_solve(q.u64[2], x, y, w, 4000)
    else
      lt_solve(299, x, y, w, 4000)
    end
    ; in the order they stand in now; a line only between two entries
    j = 0
    h = 8
    e = el_get(0, EC_KID)
    while e >= 0
      if el_get(e, EC_KEY) < CM_RULE
        i = el_get(e, EC_TAG)
        c.u64[1 + j * 4] = b.u64[1 + i * 3] & 0xffffffffff
        c.u64[2 + j * 4] = b.u64[2 + i * 3]
        c.u64[3 + j * 4] = b.u64[3 + i * 3]
        c.u64[4 + j * 4] = el_get(e, EC_Y) - y - 8
        j += 1
      end
      h += el_get(e, EC_H)
      e = el_get(e, EC_NEXT)
    end
    if j != 0
      break
    end
  end
  c.u64[0] = j
  q.u64[0] = w
  q.u64[1] = h + 8
  el(0, EC_H, h + 8)
endfn

; take over the list that was made (apps/sdk.p, CTB) and show it at x, y for window id (0: the desktop itself).
; Empty: the window's own menu instead
fn ctx_open id:i64 x:i64 y:i64
  b = static CTB
  q = static CMX
  n = b.u64[0]
  if n == 0
    if id == 0
      ret
    end
    ctx_window(id)
  end
  chg_entry()
  o = static CMS
  for i 0 64
    o.u64[i] = b.u64[i]
  end
  q.u64[2] = LS_MENU + chg(0)
  if chg(0) == PT_WIN + 1
    if id != 0
      q.u64[2] = LS_MENUA + wget(id, W_APP)
    end
  end
  cm_make(0, 0)
  ov_close()
  ov_set(0, OV_MENU)
  ov_set(1, id)
  ov_set(22, 0)
  W = gget(G_W)
  H = gget(G_H)
  h = cm_h()
  w = cm_w()
  ; beside the pointer; to its left or above it where the screen ends
  if x + w + 8 > W
    x = x - w
  end
  if y + h + 8 > H
    y = y - h
  end
  lo = 8
  hi = H - h - 8
  if id == 0
    ; a bar's menu stands clear of the bar
    if gget(G_START) == 0
      lo = bar_foot() + 4
      hi = dock_head() - h - 2
    end
  end
  ov_set(4, clamp(x, 8, W - w - 8))
  ov_set(5, clamp(y, lo, imax(hi, lo)))
  ov_set(2, 0 - 1)
  gset(G_MENU, 0)
endfn

; the menu of a window: its title bar, Alt+Space, a card in Task View
fn menu_open id:i64 x:i64 y:i64
  chg_aim(PT_WIN, id)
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
  if ts_has(id) != 0
    ts_sideitem(id)
  end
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
  ctx_deed(AT_CX_TASKV, 95, CK_DO, 1)
  ctx_deed(AT_CX_NEWDESK, 22, CK_DO, 2)
  ctx_sep()
  ctx_deed(AT_TL_DESK, 5, CK_DO, 20)
  ctx_deed(AT_TL_HIDE + ss_get(S_NOTILES), 22, CK_DO, 21)
  ctx_deed(AT_CX_LOOK, 47, CK_SET, SC_LOOK)
  ctx_deed(AT_CX_SCREEN, 27, CK_SET, SP_DISPLAY)
endfn
; a bar where it is empty
fn ctx_onbar
  ctx_deed(AT_CX_TASKV, 95, CK_DO, 1)
  ctx_deed(AT_CX_SHOWD, 27, CK_DO, 0)
  ctx_sep()
  ctx_deed(T_APP0 + A_TASK | CT_T, 9, CK_LAUNCH, A_TASK)
  ctx_deed(T_APP0 + A_RES | CT_T, app_glyph(A_RES), CK_LAUNCH, A_RES)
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
            ctx_deed(app_tk(a) | CT_T, app_glyph(a), CK_RAISE, i)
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
  a = dock_of(k)
  if a > 0
    ctx_app(a)
    ret 1
  end
  a = k - UX_PIN
  if a > 0
    if a < NAPPS
      ctx_app(a)
      ret 1
    end
  end
  if k == UX_NET
    ctx_deed(AT_CX_OPEN, 48, CK_LAUNCH, A_CTL)
    ctx_deed(AT_CX_NETSET, 10, CK_SET, SC_NETWORK)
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
    ctx_deed(AT_CX_SNDSET, 4, CK_SET, SP_SOUND)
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
    ctx_deed(AT_CX_ACCSET, 23, CK_SET, SC_ACCOUNTS)
    ctx_deed(T_M_LOCK | CT_T, 21, CK_POWER, 0)
    ret 1
  end
  if k == UX_CLOCK
    ctx_deed(T_APP0 + A_CAL | CT_T, 24, CK_LAUNCH, A_CAL)
    ctx_deed(AT_CX_TIMESET, 4, CK_SET, SP_CLOCK)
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
  ; the panel is not a part to be changed by itself
  if ey_at(x, y) != 0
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
    chg_aim(PT_WIN, 0)
    ; in the drawer: an app, or the search line
    if ctx_control(id) == 0
      if x >= sp_x()
        if x < sp_x() + sp_w()
          if y >= sp_y()
            ctx_put(AT_CX_PASTE, 75, CT_PASTE << 32, ctx_noclip())
          end
        end
      end
    end
    ctx_open(0, x, y)
    ret
  end
  ; the button for privacy mode: what it covers
  if id == UX_PM
    gset(G_MENU, G_MENU_PM)
    ret
  end
  bar = 0
  if y < bar_foot()
    bar = 1
    chg_aim(PT_TOP, 0)
  end
  if y >= dock_head()
    bar = 1
    chg_aim(PT_DOCK, 0)
  end
  if bar != 0
    if ctx_control(id) == 0
      ctx_onbar()
    end
    ctx_open(0, x, y)
    ret
  end
  h = wm_hit(x, y)
  w = h >> 8
  if w == 0
    chg_aim(PT_WALL, 0)
    ctx_desktop()
    ctx_open(0, x, y)
    ret
  end
  wm_raise(w)
  bar = 0
  if y - wget(w, W_Y) < TITLEH
    bar = 1
  end
  if x - wget(w, W_X) < ts_side(w)
    bar = 1
  end
  if bar != 0
    if ts_right(w, x, y) != 0
      ret
    end
    menu_open(w, x, y)
    ret
  end
  chg_aim(PT_WIN, w)
  ; what is in the window: its app lists the entries, at once or a moment later when it is a program
  ov_set(22, w)
  ov_set(23, x)
  ov_set(24, y)
  ov_set(27, 0)
  ; a covered window says nothing of what is under the cover
  if pm_level(w) == 2
    menu_open(w, x, y)
    ret
  end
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
  m = ov(25)
  if m != 0
    bar_show(m - 1, w)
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
  chg_aim(PT_WIN, w)
  if w == 0
    chg_aim(PT_WALL, 0)
    ctx_desktop()
    ctx_open(0, gget(G_W) / 2 - CM_W / 2, gget(G_H) / 3)
    ret
  end
  ov_set(22, w)
  ov_set(23, wget(w, W_X) + 60)
  ov_set(24, wget(w, W_Y) + TITLEH + 40)
  ov_set(27, 0)
  ; no place was pointed at: what is chosen in the window counts
  apps_right(w, 0 - 1, 0 - 1)
endfn

; a press in window w: its app may answer with a menu, and nothing happens when it does not
fn ctx_await w:i64 x:i64 y:i64
  ov_set(22, w)
  ov_set(23, x)
  ov_set(24, y)
  ov_set(25, 0)
  ov_set(26, 0)
  ov_set(27, 1)
endfn

; every tick: a program that does not answer in a third of a second is not waited for, and its window's own menu shows
fn ctx_tick
  w = ov(22)
  if w == 0
    ov_set(26, 0)
    ret
  end
  ov_set(26, ov(26) + 1)
  if ov(26) > 10
    if ov(27) == 0
      ctx_new()
      ctx_take(w)
    end
    ov_set(22, 0)
  end
endfn

; ---------------------------------------------------------------- the menus of the top bar
; title m: 0 the NeOS mark, 1 File, 2 Edit, 3 View, 4 Window, 5 Help, 6 the power button
fn bar_open m:i64
  ov_close()
  gset(G_MENU, 0)
  gset(G_START, 0)
  ctx_new()
  w = gget(G_FOCUS)
  if w != 0
    if win_here(w) == 0
      w = 0
    end
  end
  if m >= 1
    if m <= 3
      if w != 0
        ov_set(22, w)
        ov_set(25, m + 1)
        ov_set(26, 0)
        ov_set(27, 0)
        apps_right(w, 0 - 1 - m, 0 - 1)
        ret
      end
    end
  end
  bar_show(m, w)
endfn
; the pointer over another title while a menu hangs in the bar: that one opens
fn bar_hover x:i64 y:i64
  m = ov(25)
  if m == 0
    ret
  end
  t = ux_key(x, y) - UX_MENUT
  if t >= 0
    if t < 7
      if t + 1 != m
        bar_open(t)
      end
    end
  end
endfn
; the app has listed its entries of menu m (or has none): the shell's follow, and it shows under its title
fn bar_show m:i64 w:i64
  b = static CTB
  mx = static MX
  ; an app cannot push the shell's entries out
  b.u64[0] = imin(b.u64[0], 9)
  mine = b.u64[0]
  ctx_sep()
  if m == 0
    ctx_deed(T_M_ABOUT | CT_T, 25, CK_SET, SP_ABOUT)
    ctx_deed(T_APP0 + A_SET | CT_T, 4, CK_LAUNCH, A_SET)
  end
  if m == 1
    ctx_deed(T_M_OPENFILES | CT_T, 1, CK_LAUNCH, A_FILES)
    ctx_deed(T_M_NEWDOC | CT_T, 5, CK_LAUNCH, A_EDIT)
    ctx_deed(T_M_NEWTERM | CT_T, 3, CK_LAUNCH, A_TERM)
    ctx_sep()
    ctx_put(T_M_CLOSE | CT_T, 54, CK_WIN << 32 | 7, ctx_if(w, T_W_NOWIN))
  end
  if m == 2
    if mine == 0
      ctx_put(AT_CX_UNDO, 56, 0, T_W_CLIP)
      ctx_put(AT_CX_COPY, 57, 0, T_W_CLIP)
      ctx_put(AT_CX_PASTE, 75, 0, T_W_CLIP)
    end
  end
  if m == 3
    no = 0
    if ss_get(S_THEME) == 2
      no = T_W_MARBLE
    end
    ctx_put(T_M_THEME | CT_T, bar_tick(ss_get(S_DARK), 14), CK_DO << 32 | 6, no)
    ctx_deed(T_M_STILL | CT_T, bar_tick(pref_get(P_NOLAVA), 28), CK_DO, 7)
    ctx_deed(T_M_MOTION | CT_T, bar_tick(ss_get(S_REDUCE), 17), CK_DO, 8)
    if w != 0
      if ts_has(w) != 0
        ts_sideitem(w)
      end
    end
    ctx_sep()
    ctx_deed(T_APP0 + A_TASK | CT_T, 9, CK_LAUNCH, A_TASK)
  end
  if m == 4
    bar_window(w)
  end
  if m == 5
    ctx_deed(T_APP0 | CT_T, 24, CK_DO, 9)
    ctx_deed(T_M_SEARCH | CT_T, 19, CK_DO, 5)
  end
  if m == 6
    ctx_power()
  end
  chg_aim(0 - 1, 0)
  ctx_open(w, mx.u64[m], bar_foot() + 4)
  ov_set(5, bar_foot() + 4)
  ov_set(25, m + 1)
endfn
; a tick in front of what is on
fn bar_tick on:i64 g:i64 -> i64
  if on != 0
    ret 52
  end
  ret g
endfn
fn bar_window w:i64
  no = ctx_if(w, T_W_NOWIN)
  top = 0
  all = 0
  pn = no
  if w != 0
    top = wm_ontop(w)
    all = wm_every(w)
    pn = ctx_if(pn_is(wget(w, W_APP)), T_W_NOPANEL)
  end
  ctx_put(T_M_MIN | CT_T, 58, CK_WIN << 32 | 3, no)
  ctx_put(T_M_MAX | CT_T, 59, CK_DO << 32 | 10, no)
  ctx_put(T_M_DOCK | CT_T, 76, CK_DO << 32 | 11, pn)
  ctx_sep()
  ctx_put(T_M_ONTOP | CT_T, bar_tick(top, 40), CK_WIN << 32 | 5, no)
  ctx_put(T_WM_ALL | CT_T, bar_tick(all, 0), CK_WIN << 32 | 6, no)
  ctx_put(T_M_SENDSCR | CT_T, 27, CK_DO << 32 | 12, no)
  ctx_sep()
  ctx_deed(T_M_NEXTSCR | CT_T, 53, CK_DO, 13)
  ctx_deed(T_M_TILE | CT_T, 22, CK_DO, 14)
  ctx_deed(T_M_SHAKE | CT_T, bar_tick(ov(11), 0), CK_DO, 15)
endfn

; ---------------------------------------------------------------- what an entry does
fn ctx_do i:i64 w:i64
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
  if i == 6
    ss_put(S_DARK, 1 - ss_get(S_DARK))
  end
  if i == 7
    toggle_pref(P_NOLAVA)
  end
  if i == 8
    set_flip(S_REDUCE)
    mo_speed_set(1 + ss_get(S_REDUCE) * 11)
  end
  if i == 9
    launch_welcome()
  end
  if i == 16
    chg_open()
  end
  next = (wm_screen_now() + 1) % scr_count()
  if i == 13
    wm_screen(next)
  end
  if i == 14
    wm_tile()
  end
  if i == 20
    tl_edit_set(2)
  end
  if i == 22
    lt_edit(1)
  end
  if i == 21
    set_flip(S_NOTILES)
  end
  if i == 15
    ov_set(11, ov(11) ^ 1)
  end
  if w == 0
    ret
  end
  if i == 10
    wm_toggle_max(w)
  end
  if i == 11
    wm_toggle_dock(w)
  end
  if i == 12
    wm_send(w, next)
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
; what was copied goes into the line that has the keys
fn ctx_paste id:i64
  if id != 0
    apps_key(id, 118, 4)
  else
    shell_key(118, 4)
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
    if id == 0
      shell_key(a & 255, a >> 8)
      ret
    end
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
  if k == CK_TAB
    ts_deed(id, a)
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
    ctx_do(a, id)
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
  if lt_on() != 0
    ; while the layout is edited its entries move
    cm_make(x, y)
  end
  h = cm_h()
  mw = cm_w()
  whose = static CMX
  sty_on(whose.u64[2], KEY_ALL, OF_MENU)
  desk_panel(x, y, mw, h, 245)
  ux_hit(UX_BLOCK, x, y, mw, h)
  lt_thing(whose.u64[2], KEY_ALL, x, y, mw << 32 | h, 255)
  was = cw()
  cw_set(0)
  n = cm_n()
  for i 0 n
    iy = y + 8 + cm(i, 3)
    if i > 0
      if cm(i, 3) - cm(i - 1, 3) > CM_ROW
        sep(x + 14, iy - 5, mw - 28)
      end
    end
    w = cm(i, 0)
    no = cm(i, 2)
    if no == 0
      if i == ov(2)
        rrect(x + 6, iy, mw - 12, CM_ROW, pk(8, th_ink(), 30))
      end
    end
    g = (w >> 20) & 255
    if g != 0
      ic(g, x + 16, iy + 7, 18, th_ink())
    end
    k = w & 0x7ffff
    if w & CT_T != 0
      r = t_body(x + 46, iy + 6, k, th_ink())
    else
      dk(F_BODY, x + 46, iy + 6, k, th_ink())
    end
    m = cm_cut(cm(i, 1))
    if m != 0
      b = static ATB
      s = slice b 0 m
      dsr(F_SMALL, x + mw - 18, iy + 7, s, th_muted())
    end
    if no != 0
      ux_off(x + 6, iy, mw - 12, CM_ROW, no)
    else
      ux_hit(UX_MI + i, x + 6, iy, mw - 12, CM_ROW)
    end
  end
  cw_set(was)
  sty_off()
  if lt_on() != 0
    c = static CMX
    lt_over(c.u64[2], 255)
  end
endfn
fn menu_key c:i64
  if c == 27
    ov_close()
    ret
  end
  n = cm_n()
  s = ov(2)
  m = ov(25) - 1
  if m >= 0
    if m < 6
      ; from title to title
      if c == 200
        bar_open((m + 5) % 6)
        ret
      end
      if c == 201
        bar_open((m + 1) % 6)
        ret
      end
    end
  end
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
