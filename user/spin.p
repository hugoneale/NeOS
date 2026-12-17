target user
; user program for the NeOS kernel tests. syscalls: 0 exit, 1 write(fd, buf, len), 2 yield, 3 sleep(ticks), 4 getpid, 5 getcpu, 6 ticks, 7 mmap(pages)
fn main -> i64 !os
  t0 = syscall 6
  lim = add t0 30
  mask = 0
  loop
    now = syscall 6
    if uge now lim
      break
    end
    c = syscall 5
    bit = shl 1 c
    mask = or mask bit
  end
  ret mask
endfn
