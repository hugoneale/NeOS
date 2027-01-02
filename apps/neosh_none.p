; apps/neosh_none.p (compact P-Type): the Terminal without its command language (apps/neosh.p), for the desktop of the NeOS image.
; There the Terminal is a program (prog/terminal.p), and this copy only looks up what its program asks for (d_term_sys)
fn nsh_line win:i64
  nsh_exec(win)
endfn
fn nsh_took win:i64 s:buf attr:i64 -> i64
  ret 0
endfn
fn nsh_complete win:i64 -> i64
  ret 0
endfn
fn nsh_stop win:i64 -> i64
  ret 0
endfn
fn nsh_tick win:i64
endfn
fn nsh_due id:i64 -> i64
  ret 0
endfn
