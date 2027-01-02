; prog/files.p: Files (apps/files.p) as a program of its own
fn app_init win:i64
  tabs_init(win)
  files_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  files_key(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  files_click(win, hit, x, y)
endfn

fn app_tick win:i64
  n = ticks_since()
  for i 0 n
    files_tick(win)
  end
endfn

; between two events: the search inside files goes on
fn app_work win:i64 -> i64
  ret seek_work()
endfn

; another app asks for a folder to be shown
fn app_open win:i64 ino:i64
  if vfs_kind(ino) == VKIND_DIR
    files_go(win, ino)
  end
endfn

fn app_draw win:i64 w:i64 h:i64
  files_draw(win, 0, 0, w, h)
  tabs_tell(win)
endfn

fn app_right win:i64 hit:i64
  files_right(win, hit)
endfn

fn app_drag win:i64 id:i64
  files_drag(win, id)
endfn

fn app_drop win:i64 id:i64 mods:i64
  files_drop(win, id, mods)
endfn

; its tabs (apps/tabs.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
  tabs_ev(win, op, s, t)
endfn
fn ap_pack win:i64 o:buf -> i64
  ret files_pack(win, o)
endfn
fn ap_unpack win:i64 s:buf
  files_unpack(win, s)
endfn
fn ap_fresh win:i64
  files_fresh(win)
endfn
fn ap_tell win:i64 o:buf -> i64
  ret files_tabname(win, o)
endfn
fn ap_ask win:i64 -> i64
  ret 1
endfn
fn ap_dirty win:i64 -> i64
  ret 0
endfn
; what of a tab is kept after a restart, and where files are named in it; and the last moment before this program ends
fn ap_keep win:i64 b:buf -> i64
  ret files_keep(win, b)
endfn
fn ap_file win:i64 b:buf k:i64 -> i64
  ret files_file(b, k)
endfn
fn app_leave win:i64
  tabs_bye(win)
endfn
