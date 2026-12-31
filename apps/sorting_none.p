; apps/sorting_none.p: no organising. Every program that brings apps/files.p for its small functions gets these; Files itself and the
; simulator have the real ones (apps/sorting.p with apps/organise.p). tools/build_progs.sh and tools/build_apps.sh choose.
fn so_open win:i64 all:i64
endfn
fn so_draw win:i64 x:i64 y:i64 w:i64 h:i64
endfn
fn so_click win:i64 hit:i64
endfn
fn so_key win:i64 c:i64 mods:i64
endfn
fn so_right win:i64 hit:i64
endfn
fn so_drag win:i64 id:i64
endfn
fn so_drop win:i64 id:i64
endfn
