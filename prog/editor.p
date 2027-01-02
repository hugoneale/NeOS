; prog/editor.p: the Text Editor (apps/editor.p) as a program of its own
fn app_init win:i64
  tabs_init(win)
  edit_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  edit_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  edit_click(win, hit, x, y)
endfn

fn app_tick win:i64
  n = ticks_since()
  for i 0 n
    edit_tick(win)
  end
endfn

fn app_open win:i64 ino:i64
  edit_load(win, ino)
endfn

fn app_unsaved win:i64 -> i64
  ret tabs_dirty(win)
endfn

; unsaved work: the window stays and asks what to do with it, one tab after the other
fn app_may_close win:i64 -> i64
  ret edit_leave(win)
endfn

fn app_draw win:i64 w:i64 h:i64
  edit_draw(win, 0, 0, w, h)
  tabs_tell(win)
endfn

fn app_right win:i64 hit:i64
  edit_right(win, hit)
endfn

; its tabs (apps/tabs.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
  tabs_ev(win, op, s, t)
endfn
fn ap_pack win:i64 o:buf -> i64
  ret edit_pack(win, o)
endfn
fn ap_unpack win:i64 s:buf
  edit_unpack(win, s)
endfn
fn ap_fresh win:i64
  edit_fresh(win)
endfn
fn ap_tell win:i64 o:buf -> i64
  ret edit_tabname(win, o)
endfn
fn ap_ask win:i64 -> i64
  ret edit_tabask(win)
endfn
fn ap_dirty win:i64 -> i64
  if as_get(win, E_DIRTY) != 0
    ret 1
  end
  ret 0
endfn
; what of a tab is kept after a restart, and where files are named in it; and the last moment before this program ends
fn ap_keep win:i64 b:buf -> i64
  ret edit_keep(win, b)
endfn
fn ap_file win:i64 b:buf k:i64 -> i64
  ret edit_file(b, k)
endfn
fn app_leave win:i64
  tabs_bye(win)
endfn
