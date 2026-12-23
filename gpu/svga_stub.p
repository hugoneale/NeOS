; placeholder until gpu/svga.p
fn sv_init -> i64 !hw
  ret 0
endfn
fn sv_target t:i64 !hw
endfn
fn sv_use sh:i64 blend:i64 !hw
endfn
fn sv_const n:i64 !hw
endfn
fn sv_draw first:i64 n:i64 !hw
endfn
fn sv_copy d:i64 s:i64 x:i64 y:i64 w:i64 h:i64 !hw
endfn
fn sv_upload t:i64 ofs:i64 xy:i64 wh:i64 stride:i64 !hw
endfn
fn sv_wait -> i64 !hw
  ret 1
endfn
fn sv_show !hw
endfn
fn sv_stop failed:i64 !hw
endfn
