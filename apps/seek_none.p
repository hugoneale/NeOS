; apps/seek_none.p: no search inside files. Every program that brings apps/files.p for its small functions gets these; Files itself and the
; simulator have the real ones (apps/seek.p). tools/build_progs.sh and tools/build_apps.sh choose.
fn seek_start win:i64 dir:i64 q:buf n:i64
endfn
fn seek_stop win:i64
endfn
fn seek_work -> i64
  ret 0
endfn
fn seek_tick
endfn
fn seek_busy win:i64 -> i64
  ret 0
endfn
fn seek_add win:i64 n:i64 -> i64
  ret n
endfn
fn seek_line win:i64 ino:i64 -> i64
  ret 0
endfn
fn seek_show k:i64 x:i64 y:i64 w:i64
endfn
