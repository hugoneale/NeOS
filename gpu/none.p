; NeBoot on its own (tools/build-boot.sh) has no GPU driver: the processor draws
fn gpu_start -> i64 !hw
  ret 0
endfn
fn gpu_idle !hw
endfn
fn gpu_read -> i64 !hw
  ret 0
endfn
fn gpu_frame -> i64 !hw
  ret 0
endfn
fn gpu_stop failed:i64 !hw
endfn
