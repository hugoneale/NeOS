target user
; test program for kernel/usrv.p: started with no rights at all, it asks for what it must not get. 0 when everything was refused
static B 64
fn main -> i64 !hw !os
  b = static B
  st64 b 0 0x454c544954
  t = slice b 0 5
  r = syscall 8 0x1400064 t
  if ne r -13
    ret 1
  end
  ; "/data/a"
  st64 b 0 0x612f617461642f
  p = slice b 0 7
  r = syscall 12 p 1
  if ne r -13
    ret 2
  end
  ; a handle it never opened
  r = syscall 13 0 b 0
  if ne r -9
    ret 3
  end
  ; an address in the kernel, then its own code page, which it may not write
  w = phys 0x100000 64
  r = syscall 16 w
  if ne r 0
    ret 4
  end
  r = syscall 9 w
  if ne r -14
    ret 5
  end
  ; a link to another program
  st64 b 0 0x742f6e75722f
  p = slice b 0 6
  r = syscall 17 p
  if ne r -13
    ret 6
  end
  ; a guest of the hypervisor (kernel/hvcall.p): to start one, to read its console, to type to it, to ask about it, to end it
  for nr 48 53
    r = syscall nr 128 64
    if ne r -13
      ret 7
    end
  end
  ret 0
endfn
