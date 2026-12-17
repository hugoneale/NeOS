target user
; user program for the NeOS kernel tests. syscalls: 0 exit, 1 write(fd, buf, len), 2 yield, 3 sleep(ticks), 4 getpid, 5 getcpu, 6 ticks, 7 mmap(pages)
fn main -> i64 !os
  r = syscall 1 1 0x100000 16
  ret r
endfn
