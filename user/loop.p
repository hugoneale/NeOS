target user
; test program: never ends and never calls the kernel
fn main -> i64
  n = 0
  loop
    n = add n 1
  end
  ret n
endfn
