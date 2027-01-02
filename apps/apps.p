; apps/apps.p: the app dispatcher. The shell calls these entry points; each forwards to the app by id.
; (P-Type has no function pointers yet, PTYPE-NEEDS 22, so dispatch is an if-chain.) The apps named here are the desktop's own; every
; other app has a folder in pkg/ and is reached through the pkg_ calls, which tools/genapps.py makes: adding one changes nothing here.

; default window size of an app, packed w << 16 | h
fn app_size a:i64 -> i64
  if a >= APP_FIRST_PKG
    ret pkg_size(a)
  end
  if a == A_FILES
    ret (1180 << 16) | 700
  end
  if a == A_BROWSER
    ret (1240 << 16) | 800
  end
  if a == A_SET
    ret (1160 << 16) | 780
  end
  if a == A_EDIT
    ret (840 << 16) | 600
  end
  if a == A_TERM
    ret (980 << 16) | 620
  end
  if a == A_CALC
    ret (760 << 16) | 640
  end
  if a == A_IMG
    ret (980 << 16) | 620
  end
  if a == A_TASK
    ret (1280 << 16) | 840
  end
  if a == A_NOTE
    ret (880 << 16) | 600
  end
  if a == A_CAL
    ret (960 << 16) | 640
  end
  if a == A_MIX
    ret (620 << 16) | 430
  end
  if a == A_DISK
    ret (760 << 16) | 600
  end
  if a == A_MOVE
    ret (520 << 16) | 366
  end
  if a == A_STUDIO
    ret (1060 << 16) | 660
  end
  if a == A_CHECK
    ret (720 << 16) | 760
  end
  if a == A_BOX
    ret (760 << 16) | 520
  end
  if pn_is(a) != 0
    ret (500 << 16) | 760
  end
  ret (640 << 16) | 400
endfn

; 1 when the app draws itself, 0 when the shell's placeholder should
fn apps_draw win:i64 x:i64 y:i64 w:i64 h:i64 a:i64 -> i64
  cw_set(win)
  as_set(win, 126, as_get(win, 127))
  as_set(win, 127, 0)
  if ua_draw(win, x, y, w, h) != 0
    ret 1
  end
  if a == A_FILES
    files_draw(win, x, y, w, h)
    tabs_tell(win)
    ret 1
  end
  if a == A_SET
    set_draw(win, x, y, w, h)
    tabs_tell(win)
    ret 1
  end
  if a == A_EDIT
    tabs_own(win, a)
    edit_draw(win, x, y, w, h)
    tabs_tell(win)
    ret 1
  end
  if a == A_TERM
    term_draw(win, x, y, w, h)
    tabs_tell(win)
    ret 1
  end
  if a == A_CALC
    calc_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_IMG
    view_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_TASK
    task_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_NOTE
    nt_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_CAL
    cal_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_MIX
    mx_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_DISK
    du_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_MOVE
    fop_draw(win, x, y, w, h)
  end
  if a == A_STUDIO
    st_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_CHECK
    ck_draw(win, x, y, w, h)
    ret 1
  end
  if a == A_BOX
    bx_draw(win, x, y, w, h)
    ret 1
  end
  if pn_is(a) != 0
    pn_draw(win, x, y, w, h, a)
    ret 1
  end
  ; an app in a folder of its own (pkg/, tools/genapps.py), in a build that has those inside the desktop
  ret pkg_draw(win, x, y, w, h, a)
endfn

fn apps_click win:i64 x:i64 y:i64
  ln_mods(gget(G_CMODS))
  ln_press(x, y)
  apps_hit(win, hit_at(win, x, y), x, y)
endfn
; control hit of window win was pressed, by the pointer at x, y or from the menu of the right button
fn apps_hit win:i64 hit:i64 x:i64 y:i64
  a = wget(win, W_APP)
  cw_set(win)
  se_touch(win)
  if ua_click(win, hit, x, y) != 0
    ret
  end
  tabs_own(win, a)
  if a == A_FILES
    files_click(win, hit, x, y)
  end
  if a == A_SET
    set_click(win, hit, x, y)
  end
  if a == A_EDIT
    edit_click(win, hit, x, y)
  end
  if a == A_TERM
    term_click(win, hit, x, y)
  end
  if a == A_CALC
    calc_click(win, hit, x, y)
  end
  if a == A_IMG
    view_click(win, hit, x, y)
  end
  if a == A_TASK
    task_click(win, hit, x, y)
  end
  if a == A_NOTE
    nt_click(win, hit, x)
  end
  if a == A_CAL
    cal_click(win, hit)
  end
  if a == A_MIX
    mx_click(win, hit, x)
  end
  if a == A_DISK
    du_click(win, hit)
  end
  if a == A_MOVE
    fop_click(win, hit)
  end
  if a == A_STUDIO
    st_click(win, hit)
  end
  if a == A_CHECK
    ck_click(win, hit)
  end
  if pn_is(a) != 0
    pn_click(win, hit, x)
  end
  r = pkg_click(win, hit, x, y, a)
endfn

; the held pointer in a drag area of window win (drag_area in apps/sdk.p): hit is the region with the phase above it. Only programs
; and the apps in folders have such areas
fn apps_drag win:i64 hit:i64 x:i64 y:i64
  cw_set(win)
  se_touch(win)
  if ua_click(win, hit, x, y) != 0
    ret
  end
  tabs_own(win, wget(win, W_APP))
  if wget(win, W_APP) == A_IMG
    view_click(win, hit, x, y)
    ret
  end
  if wget(win, W_APP) == A_NOTE
    nt_held(win, hit, x, y)
    ret
  end
  if wget(win, W_APP) == A_EDIT
    edit_click(win, hit, x, y)
    ret
  end
  if wget(win, W_APP) == A_TERM
    term_click(win, hit, x, y)
    ret
  end
  if wget(win, W_APP) == A_TASK
    task_click(win, hit, x, y)
    ret
  end
  r = pkg_click(win, hit, x, y, wget(win, W_APP))
endfn

; files are picked up in an area of window win (shell/carry.p): its app says which (the held pointer of a drag area is apps_drag)
fn apps_carry win:i64 id:i64
  cw_set(win)
  if ua_drag(win, id) != 0
    ret
  end
  if wget(win, W_APP) == A_FILES
    files_drag(win, id)
    ret
  end
  r = pkg_carry(win, id, wget(win, W_APP))
endfn
fn apps_drop win:i64 id:i64 mods:i64
  cw_set(win)
  se_touch(win)
  if ua_drop(win, id, mods) != 0
    ret
  end
  if wget(win, W_APP) == A_FILES
    files_drop(win, id, mods)
  end
endfn

fn apps_right win:i64 x:i64 y:i64
  a = wget(win, W_APP)
  hit = x
  if x >= 0
    hit = hit_at(win, x, y)
    if hit >= UX_OFF
      hit = 0
    end
  end
  cw_set(win)
  if ua_right(win, hit) != 0
    ret
  end
  tabs_own(win, a)
  if a == A_FILES
    files_right(win, hit)
    ret
  end
  if a == A_NOTE
    nt_right(win, hit)
    ret
  end
  if a == A_EDIT
    edit_right(win, hit)
    ret
  end
  if a == A_TERM
    term_right(win, hit)
    ret
  end
  if a == A_CALC
    calc_right(win, hit)
    ret
  end
  if a == A_CAL
    cal_right(win, hit)
    ret
  end
  if a == A_TASK
    task_right(win, hit)
    ret
  end
  if a == A_IMG
    view_right(win, hit)
    ret
  end
  if a == A_SET
    ctx_field(win, hit, as_get(win, SS_FIELD))
    ret
  end
  if a == A_HIVE
    ctx_field(win, hit, 1)
    ret
  end
  if a == A_RES
    ctx_field(win, hit, 1)
    ret
  end
  if a == A_DEV
    ctx_field(win, hit, as_get(win, DEV_SEL))
    ret
  end
  ctx_new()
  ctx_show(win)
endfn

fn apps_key win:i64 c:i64 mods:i64
  a = wget(win, W_APP)
  cw_set(win)
  ln_mods(mods)
  se_touch(win)
  if ua_key(win, c, mods) != 0
    ret
  end
  tabs_own(win, a)
  if a == A_FILES
    files_key(win, c, mods)
  end
  if a == A_SET
    set_key(win, c, mods)
  end
  if a == A_EDIT
    edit_key(win, c, mods)
  end
  if a == A_TERM
    term_keys(win, c, mods)
  end
  if a == A_CALC
    calc_key(win, c, mods)
  end
  if a == A_IMG
    view_key(win, c, mods)
  end
  if a == A_TASK
    task_key(win, c, mods)
  end
  if a == A_NOTE
    nt_key(win, c, mods)
  end
  if a == A_CAL
    cal_key(win, c, mods)
  end
  if a == A_MOVE
    fop_key(win, c)
  end
  if a == A_STUDIO
    st_key(win, c, mods)
  end
  if a == A_HIVE
    hive_key(win, c)
  end
  if a == A_DEV
    if as_get(win, DEV_SEL) != 0
      chat_key(win, c)
    end
  end
  r = pkg_key(win, c, mods, a)
endfn

fn apps_tick
  lk_tick()
  ch_tick()
  fop_step()
  for win 1 WMAXW
    if wget(win, W_USED) != 0
      a = wget(win, W_APP)
      if ua_get(win, UA_ST) != US_NONE
        ; a program fills this window and hears of time by itself (shell/usrwin.p): the app inside the desktop keeps out of it
        a = 0 - 1
      end
      if mds_hush(win) != 0
        ; the shell of a mode that is kept ready hears of nothing (shell/mode.p)
        a = 0 - 1
      end
      if a == A_FILES
        files_tick(win)
      end
      if a == A_EDIT
        edit_tick(win)
      end
      if a == A_TERM
        term_ticks(win)
      end
      if a == A_TASK
        task_tick(win)
        ; as a program it reads a finished recording between two pictures (prog/taskmgr.p); here a slice with every tick
        r = tr_work(win)
      end
      if a == A_SET
        set_tick(win)
      end
      if a == A_NOTE
        nt_tick(win)
      end
      if a == A_IMG
        view_tick(win)
      end
      if a >= APP_FIRST_PKG
        r = pkg_tick(win, a)
        ; a game makes a picture every round of the desktop
        r = pkg_frame(win, a)
      end
    end
  end
  ; auto-lock: Settings > Privacy and security
  lm = lock_min(ss_get(S_LOCK))
  if lm > 0
    if gget(G_STAGE) == ST_DESK
      idle = tick_real() - gget(G_LASTIN)
      if idle > lm * 60 * 30
        fl_lock()
        gset(G_LASTIN, tick_real())
      end
    end
  end
endfn

; the whole frame after the shell drew it, before the cursor: brightness and night light
fn apps_post fb:buf
  b = ss_get(S_BRIGHT)
  n = ss_get(S_NIGHT)
  if b >= 100
    if n == 0
      ret
    end
  end
  rm = b * 256 / 100
  gm = rm
  bm = rm
  if n != 0
    gm = rm * 235 / 256
    bm = rm * 175 / 256
  end
  if gq_on() != 0
    gq_set(21, (rm << 18) | (gm << 9) | bm)
    ret
  end
  v = (rm << 18) | (gm << 9) | bm
  if rp_on() != 0
    k = rp_new(OP_POST, 0, 0, gget(G_W), gget(G_H))
    rp_arg(k, 0, v)
    rp_seal(k, 1)
    ret
  end
  post_cpu(fb, v)
endfn

fn post_cpu fb:buf v:i64
  W = gget(G_W)
  rm = v >> 18
  gm = (v >> 9) & 511
  bm = v & 511
  x0 = clx(0)
  x1 = clx(W)
  y0 = cly(0)
  y1 = cly(gget(G_H))
  for y y0 y1
    o = y * W
    for x x0 x1
      c = fb.u32[o + x]
      r = ((c >> 16) & 255) * rm >> 8
      g = ((c >> 8) & 255) * gm >> 8
      bl = (c & 255) * bm >> 8
      fb.u32[o + x] = (r << 16) | (g << 8) | bl
    end
  end
endfn

; a window was just opened for app a
fn apps_open win:i64 a:i64
  for k 0 128
    as_set(win, k, 0)
  end
  ts_open(win, a)
  tabs_init(win)
  if ua_open(win, a) != 0
    ret
  end
  tabs_own(win, a)
  if a == A_FILES
    files_init(win)
  end
  if a == A_SET
    set_init(win)
  end
  if a == A_EDIT
    edit_init(win)
  end
  if a == A_TERM
    term_init(win)
  end
  if a == A_CALC
    calc_init(win)
  end
  if a == A_IMG
    view_init(win)
  end
  if a == A_TASK
    task_init(win)
  end
  if a == A_NOTE
    nt_init(win)
  end
  if a == A_CAL
    cal_init(win)
  end
  if a == A_CHECK
    ck_init(win)
  end
  if a == A_BOX
    bx_init(win)
  end
  if a == A_HIVE
    chat_init(win)
  end
  r = pkg_init(win, a)
endfn

; 0 keeps the window open: the Editor holds unsaved work and is now asking about it
fn apps_may_close win:i64 -> i64
  a = wget(win, W_APP)
  ; a program with unsaved work is asked, and ends by itself when it agrees (shell/usrwin.p closes the window after two seconds of silence)
  if ua_get(win, UA_ST) == US_RUN
    if ua_get(win, UA_DIRTY) != 0
      if ua_get(win, UA_ASKED) == 0
        ua_set(win, UA_ASKED, gget(G_TICK) | 1)
        ua_event(win, 8, 0, 0, 0)
      end
      ret 0
    end
    ret 1
  end
  if a == A_NOTE
    nt_leave(win)
  end
  if a == A_EDIT
    tabs_own(win, a)
    if edit_leave(win) == 0
      ret 0
    end
  end
  if a >= APP_FIRST_PKG
    if pkg_may_close(win, a) == 0
      ret 0
    end
    r = pkg_leave(win, a)
  end
  ret 1
endfn

; a window with unsaved work that would be gone after a restart, or 0
fn apps_unsaved -> i64
  for win 1 WMAXW
    k = wget(win, W_USED)
    if k != 0
      if se_safe(win) != 0
        k = 0
      end
    end
    if k != 0
      if ua_get(win, UA_ST) == US_RUN
        if ua_get(win, UA_DIRTY) != 0
          ret win
        end
      else
        if wget(win, W_APP) == A_EDIT
          if tabs_dirty(win) != 0
            ret win
          end
        end
        if pkg_unsaved(win, wget(win, W_APP)) != 0
          ret win
        end
      end
    end
  end
  ret 0
endfn

; a window is closing
fn apps_closed win:i64
  fop_closed(win)
  se_gone(win)
  ts_closed(win)
  tabs_left(win)
  ua_closed(win)
  sh_free(win)
  pix_gone(win)
endfn

; open document ino in app a (a new window, or the one already open)
fn app_open_file a:i64 ino:i64
  id = wm_find(a)
  ; each start of a stranger's program gets a process of its own: never one that has already held another
  if a == A_BOX
    id = 0
  end
  if id == 0
    ; opening an app to show a file is one step of the user's work, the file's (apps/traces.p)
    tr_hush(1)
    sev_set(12, 1)
    id = wm_open(a)
    sev_set(12, 0)
    tr_hush(0)
  else
    wm_restore(id)
  end
  if id == 0
    ret
  end
  wm_raise(id)
  se_aside(id)
  apps_load(id, a, ino)
  tr_step(1, a, ino)
endfn

fn apps_load win:i64 a:i64 ino:i64
  se_touch(win)
  ; a program is told with the next state it fetches
  if ua_get(win, UA_ST) != US_NONE
    ua_set(win, UA_FILE, ino + 1)
    ret
  end
  tabs_own(win, a)
  if a == A_EDIT
    edit_load(win, ino)
  end
  if a == A_IMG
    view_load(win, ino)
  end
  if a == A_FILES
    files_go(win, ino)
  end
  if a == A_CHECK
    ck_load(win, ino)
  end
  r = pkg_open(win, ino, a)
endfn

; name of app a into dst (from the shell's string table)
fn app_name a:i64 dst:buf -> i64
  if app_has(a) == 0
    if a != A_MOVE
      ret 0
    end
  end
  b = static TXT
  n = text(app_tk(a))
  for i 0 n
    dst[i] = b[i]
  end
  ret n
endfn

; the top bar clock, right edge at rx: the host's wall clock as "9:41 AM", or "09:41" with Settings > Time and
; language > 24-hour clock. With no clock at all (the simulator) it shows 9:41.
static TBC 16
; the wall clock as text in TBC; returns its length
fn clock_str -> i64
  ret hm_str(gget(G_HM))
endfn
; the same for a time v kept from G_HM
fn hm_str at:i64 -> i64
  v = at
  if v == 0
    v = 942
  end
  v -= 1
  h = v / 100
  m = v % 100
  b = static TBC
  c24 = ss_get(S_CLOCK24)
  pm = 0
  if c24 == 0
    if h >= 12
      pm = 1
    end
    h = h % 12
    if h == 0
      h = 12
    end
  end
  n = 0
  if h >= 10
    b[n] = 48 + h / 10
    n += 1
  else
    if c24 != 0
      b[n] = 48
      n += 1
    end
  end
  b[n] = 48 + h % 10
  b[n + 1] = 58
  b[n + 2] = 48 + m / 10
  b[n + 3] = 48 + m % 10
  n += 4
  if c24 == 0
    b[n] = 32
    b[n + 1] = 65
    if pm != 0
      b[n + 1] = 80
    end
    b[n + 2] = 77
    n += 3
  end
  ret n
endfn

fn apps_init
  sets_init()
  vfs_init()
endfn

; ---------------------------------------------------------------- the tabs of the apps that are inside the desktop (apps/tabs.p; a program has its own)
fn tk_say win:i64 s:i64 m:i64 o:buf
  ts_say(win, s, m, o)
endfn
fn tk_on win:i64 s:i64
  ts_on(win, s)
endfn
fn tk_new win:i64 -> i64
  ret ts_new(win)
endfn
fn tk_gone win:i64 s:i64
  ts_gone(win, s)
endfn
fn tk_room win:i64 t:i64 n:i64 -> i64
  ret ts_room(win, t, n)
endfn
fn tk_give win:i64 t:i64 at:i64 s:buf -> i64
  ret ts_give(win, t, at, s)
endfn
fn tk_given win:i64 t:i64 n:i64
  ts_given(win, t, n)
endfn
fn tk_size win:i64 t:i64 -> i64
  ret ts_size(win, t)
endfn
fn tk_take win:i64 t:i64 at:i64 o:buf -> i64
  ret ts_take(win, t, at, o)
endfn
fn tk_took win:i64 t:i64
  ts_took(win, t)
endfn
fn tk_ask win:i64 s:i64 -> i64
  ret se_last(win, s)
endfn
fn tk_paper win:i64 v:i64
  ts_paper(win, v)
endfn
fn tk_vert win:i64 m:i64 -> i64
  ret ts_vert(win, m)
endfn
; the Editor in here has room for one text: before another window of it is used, the text of the first is put away
fn tabs_own win:i64 a:i64
  if a != A_EDIT
    ret
  end
  v = static TKV
  o = v.u64[3]
  if o == win
    ret
  end
  if o != 0
    r = tabs_out(o)
  end
  v.u64[3] = win
  s = tk_cur(win)
  if s >= 0
    if tk_rec(win, s, 1) != 0
      tabs_in(win, s)
    end
  end
endfn
fn tabs_left win:i64
  for s 0 32
    tk_free(win, s)
  end
  v = static TKV
  if v.u64[3] == win
    v.u64[3] = 0
  end
endfn
fn apps_tab win:i64 op:i64 s:i64 t:i64
  a = wget(win, W_APP)
  cw_set(win)
  if a == A_EDIT
    tabs_own(win, a)
    tabs_ev(win, op, s, t)
    ret
  end
  if a == A_FILES
    tabs_ev(win, op, s, t)
    ret
  end
  if a == A_SET
    tabs_ev(win, op, s, t)
    ret
  end
  if a == A_TERM
    term_tab(win, op, s, t)
    ret
  end
  if se_keeps(a) != 0
    kp_ev(win, op, s, t)
    ret
  end
  ; an app that is not here: there is nothing in its tabs
  if op == 5
    ts_took(win, t)
  end
  if op == 2
    if t >= 0
      ts_given(win, t, 0)
    end
    ts_gone(win, s)
  end
  if op == 4
    ts_given(win, t, 0)
  end
  if op == 6
    ts_given(win, t, 0)
  end
  if op == 10
    ts_given(win, t, 0)
  end
endfn
; an app without tabs names what it keeps (apps/keep.p)
fn kp_app win:i64
  a = wget(win, W_APP)
  if a == A_CALC
    calc_kept(win)
    ret
  end
  if a == A_NOTE
    nt_kept(win)
    ret
  end
  if a == A_CAL
    cal_kept(win)
    ret
  end
  if a == A_IMG
    view_kept(win)
    ret
  end
  if pkg_kept(win, a) == 0
    kp_none()
  end
endfn
; what of it is kept, and where files are named in it (apps/tabs.p)
fn ap_keep win:i64 b:buf -> i64
  a = wget(win, W_APP)
  if a == A_EDIT
    ret edit_keep(win, b)
  end
  if a == A_FILES
    ret files_keep(win, b)
  end
  if a == A_TERM
    ret term_keep(win, b)
  end
  ret len(b)
endfn
fn ap_file win:i64 b:buf k:i64 -> i64
  a = wget(win, W_APP)
  if a == A_EDIT
    ret edit_file(b, k)
  end
  if a == A_FILES
    ret files_file(b, k)
  end
  if a == A_TERM
    ret term_file(b, k)
  end
  ret 0 - 1
endfn
fn ap_pack win:i64 o:buf -> i64
  a = wget(win, W_APP)
  if a == A_EDIT
    ret edit_pack(win, o)
  end
  if a == A_FILES
    ret files_pack(win, o)
  end
  if a == A_SET
    ret set_pack(win, o)
  end
  if a == A_TERM
    ret term_pack(win, o)
  end
  ret 0
endfn
fn ap_unpack win:i64 s:buf
  a = wget(win, W_APP)
  if a == A_EDIT
    edit_unpack(win, s)
  end
  if a == A_FILES
    files_unpack(win, s)
  end
  if a == A_SET
    set_unpack(win, s)
  end
  if a == A_TERM
    term_unpack(win, s)
  end
endfn
fn ap_fresh win:i64
  a = wget(win, W_APP)
  if a == A_EDIT
    edit_fresh(win)
  end
  if a == A_FILES
    files_fresh(win)
  end
  if a == A_SET
    set_fresh(win)
  end
  if a == A_TERM
    term_fresh(win)
  end
endfn
fn ap_tell win:i64 o:buf -> i64
  a = wget(win, W_APP)
  if a == A_EDIT
    ret edit_tabname(win, o)
  end
  if a == A_FILES
    ret files_tabname(win, o)
  end
  if a == A_SET
    ret set_tabname(win, o)
  end
  if a == A_TERM
    ret term_tabname(win, o)
  end
  ret 0
endfn
fn ap_ask win:i64 -> i64
  if wget(win, W_APP) == A_EDIT
    ret edit_tabask(win)
  end
  ret 1
endfn
fn ap_dirty win:i64 -> i64
  if wget(win, W_APP) == A_EDIT
    if as_get(win, E_DIRTY) != 0
      ret 1
    end
  end
  ret 0
endfn
