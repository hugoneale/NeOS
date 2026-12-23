target user
; test program: waits for an event that never comes
static B 32
fn main -> i64 !os
  b = static B
  r = 0
  loop
    r = syscall 10 b 1
  end
  ret r
endfn
