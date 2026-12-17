target user
; user program for the NeOS kernel tests. syscalls: 0 exit, 1 write(fd, buf, len), 2 yield, 3 sleep(ticks), 4 getpid, 5 getcpu, 6 ticks, 7 mmap(pages)
fn main -> i64 !hw !os
  w = phys 0x8000000020 8
  st64 w 0 1
  ret 1
endfn
