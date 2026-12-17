target user
; user program for the NeOS kernel tests. syscalls: 0 exit, 1 write(fd, buf, len), 2 yield, 3 sleep(ticks), 4 getpid, 5 getcpu, 6 ticks, 7 mmap(pages)
fn main -> i64 !hw !os
  base = syscall 7 4
  if lt base 0
    ret 1
  end
  w = phys base 16384
  for i 0 2048
    v = mul i 3
    st64 w i v
  end
  for i 0 2048
    v = mul i 3
    x = ld64 w i
    if ne x v
      ret 2
    end
  end
  ret 0
endfn
