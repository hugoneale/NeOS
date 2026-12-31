; prog/tabs.p (compact P-Type): what apps/tabs.p asks of the desktop, for a program (shell/tabs.p; system call 21, prog/desk.txt). The desktop
; knows which window asks, so the window is not sent
fn tk_say win:i64 s:i64 m:i64 o:buf
  d_ts_say(s, m, o)
endfn
fn tk_on win:i64 s:i64
  d_ts_on(s)
endfn
fn tk_new win:i64 -> i64
  ret d_ts_new()
endfn
fn tk_gone win:i64 s:i64
  d_ts_gone(s)
endfn
fn tk_room win:i64 t:i64 n:i64 -> i64
  ret d_ts_room(t, n)
endfn
fn tk_give win:i64 t:i64 at:i64 s:buf -> i64
  ret d_ts_give(t, at, s)
endfn
fn tk_given win:i64 t:i64 n:i64
  d_ts_given(t, n)
endfn
fn tk_size win:i64 t:i64 -> i64
  ret d_ts_size(t)
endfn
fn tk_take win:i64 t:i64 at:i64 o:buf -> i64
  ret d_ts_take(t, at, o)
endfn
fn tk_took win:i64 t:i64
  d_ts_took(t)
endfn

; where the tabs stand: m 0 on top, 1 at the side, 2 at the side and folded, -1 only asks
fn tk_vert win:i64 m:i64 -> i64
  ret 0
endfn

fn tk_window win:i64
endfn

fn tk_site win:i64 s:i64 b:buf
endfn
