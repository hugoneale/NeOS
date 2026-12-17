target user
; user program for the NeOS kernel tests. syscalls: 0 exit, 1 write(fd, buf, len), 2 yield, 3 sleep(ticks), 4 getpid, 5 getcpu, 6 ticks, 7 mmap(pages)
static CELL 64
fn main -> i64 !os
  c = static CELL
  pid = syscall 4
  v = mul pid 7
  v = add v 3
  st64 c 0 v
  for i 0 20
    r = syscall 2
    cur = ld64 c 0
    if ne cur v
      ret -1
    end
  end
  x = ld64 c 0
  ret x
endfn
