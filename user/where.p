target user
; user program for the NeOS kernel tests: the page number (low 20 bits) at which its memory from mmap starts. It differs from start to start.
fn main -> i64 !hw !os
  base = syscall 7 1
  if lt base 0
    ret -1
  end
  m = shr base 12
  m = and m 0xfffff
  ret m
endfn
