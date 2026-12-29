target user
; user program for the NeOS kernel tests: every way to hand the kernel memory that is not this program's. Each must be refused with an
; error and nothing else; the exit status is the number of the first trick that was not, or 0.
; syscalls: 1 write(fd, buf, len), 7 mmap(pages), 17 link(name, len)
fn main -> i64 !hw !os
  base = syscall 7 1
  if lt base 0
    ret 99
  end
  w = phys base 4096
  st64 w 0 0x6b63697274
  ; 1: memory of the kernel
  r = syscall 1 1 0x100000 16
  if ne r -14
    ret 1
  end
  ; 2: the kernel's upper half
  r = syscall 1 1 0xffff800000100000 16
  if ne r -14
    ret 2
  end
  ; 3: just past the top of the half that belongs to programs
  r = syscall 1 1 0x800000000000 16
  if ne r -14
    ret 3
  end
  ; 4: a range that starts in that half and ends past it
  r = syscall 1 1 0x7ffffffffff8 16
  if ne r -14
    ret 4
  end
  ; 5: a range whose end wraps round to address 8
  r = syscall 1 1 0xfffffffffffffff8 16
  if ne r -14
    ret 5
  end
  ; 6: a range that starts in this program's page and runs into a page it does not have
  p = add base 4088
  r = syscall 1 1 p 16
  if ne r -14
    ret 6
  end
  ; 7: more than the call takes
  r = syscall 1 1 base 257
  if ne r -22
    ret 7
  end
  ; 8: a length that is a negative number
  r = syscall 1 1 base -1
  if ne r -22
    ret 8
  end
  ; 9 to 11: the same through another call (a link's name): kernel memory, a wrapping range, a length past the kernel's own buffer
  r = syscall 17 0x100000 8
  if ne r -14
    ret 9
  end
  r = syscall 17 0xfffffffffffffffc 8
  if ne r -14
    ret 10
  end
  r = syscall 17 base 100000
  if ne r -22
    ret 11
  end
  ; and what is this program's own still works, up to the last byte of its page
  p = add base 4080
  r = syscall 1 1 p 16
  if ne r 16
    ret 12
  end
  r = syscall 1 1 base 5
  if ne r 5
    ret 13
  end
  ret 0
endfn
