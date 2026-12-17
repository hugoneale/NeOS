target user
; user program for the NeOS kernel tests. syscalls: 0 exit, 1 write(fd, buf, len), 2 yield, 3 sleep(ticks), 4 getpid, 5 getcpu, 6 ticks, 7 mmap(pages)
fn main -> i64 !os
  t0 = syscall 6
  r = syscall 3 8
  t1 = syscall 6
  d = sub t1 t0
  ret d
endfn
