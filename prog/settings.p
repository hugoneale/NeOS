; prog/settings.p: Settings (apps/settings.p) as a program of its own. What it changes outside its window (the look, the account,
; the drive) it asks of the desktop by name (prog/desk.txt); the passwords typed into it are sent with that request and wiped here.
static SNM 64

fn app_init win:i64
  tabs_init(win)
  set_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  set_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  set_click(win, hit, x, y)
endfn

fn app_tick win:i64
  set_tick(win)
endfn

; opened at one of its pages (the tray's network line, a panel's way out)
fn app_show win:i64 a:i64
  if a >= 0
    set_show(win, a)
  end
endfn

fn app_draw win:i64 w:i64 h:i64
  set_draw(win, 0, 0, w, h)
  tabs_tell(win)
endfn

; the name on the account
fn ws_name f:i64 x:i64 y:i64 col:i64
  b = static SNM
  n = imin(d_acct_name(b), 64)
  s = slice b 0 n
  dtf(f, x, y, s, fit(360, col))
endfn

; the round picture with its first letter, and the NeOS mark: the desktop's own pictures
fn ws_portrait cx:i64 cy:i64 r:i64 f:i64
  pl_put(19 | (f << 32), cx - r, cy - r, 2 * r, 0)
endfn

fn brand x:i64 y:i64 k:i64
  pl_put(16 | (k << 32), x, y, 0, 0)
endfn

; an agent's moving picture, 48 pixels (as in prog/panel.p)
fn agent_sprite i:i64 mood:i64 x:i64 y:i64
  pl_put(23 | ((clamp(i, 0, 4) | (clamp(mood, 0, 2) << 8)) << 32), x, y, 48, 0)
endfn

; a password line can be pasted into
fn app_right win:i64 hit:i64
  ctx_field(win, hit, as_get(win, SS_FIELD))
endfn

; its tabs (apps/tabs.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
  tabs_ev(win, op, s, t)
endfn
fn ap_pack win:i64 o:buf -> i64
  ret set_pack(win, o)
endfn
fn ap_unpack win:i64 s:buf
  set_unpack(win, s)
endfn
fn ap_fresh win:i64
  set_fresh(win)
endfn
fn ap_tell win:i64 o:buf -> i64
  ret set_tabname(win, o)
endfn
fn ap_ask win:i64 -> i64
  ret 1
endfn
fn ap_dirty win:i64 -> i64
  ret 0
endfn
; what of a tab is kept after a restart, and where files are named in it; and the last moment before this program ends
fn ap_keep win:i64 b:buf -> i64
  ret len(b)
endfn
fn ap_file win:i64 b:buf k:i64 -> i64
  ret 0 - 1
endfn
fn app_leave win:i64
  tabs_bye(win)
endfn

; how many lines a text of the map needs (shell/lattice.p asks)
fn el_lines i:i64 w:i64 -> i64
  if el_get(i, EC_IW) <= w
    ret 1
  end
  ret sm_break(el_get(i, EC_TAG), w, 0, 0, 0 - 1)
endfn
