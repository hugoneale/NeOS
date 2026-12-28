target user
; test program for kernel/udev.p: a program that was given no device. Every device call must say no (-13). Returns 7 when all did
fn main -> i64 !os
  r = syscall 30 -1 0
  if ne r -13
    ret 1
  end
  r = syscall 31 0x18
  if ne r -13
    ret 2
  end
  r = syscall 32 0x18 0
  if ne r -13
    ret 3
  end
  r = syscall 34 1
  if ne r -13
    ret 4
  end
  r = syscall 35 0x8028000000
  if ne r -13
    ret 5
  end
  r = syscall 33 0x18 0 0 0
  if ne r -13
    ret 6
  end
  ret 7
endfn
