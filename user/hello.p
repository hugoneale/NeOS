target user
; user program for the NeOS kernel tests. syscalls: 0 exit, 1 write(fd, buf, len), 2 yield, 3 sleep(ticks), 4 getpid, 5 getcpu, 6 ticks, 7 mmap(pages)
static BUF 64
fn main -> i64 !os
  b = static BUF
  st64 b 0 0x7266206f6c6c6568
  st64 b 1 0x20676e6972206d6f
  st64 b 2 0xa33
  r = syscall 1 1 b 18
  ret 42
endfn
