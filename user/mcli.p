target user
; test program for kernel/umsg.p: the side that makes the link. Started with a word it only waits for an answer that never comes
static B 512
fn main -> i64 !hw !os
  b = static B
  ; "/run/t"
  st64 b 0 0x742f6e75722f
  p = slice b 0 6
  l = syscall 17 p
  if lt l 0
    ret l
  end
  m = slice b 256 256
  q = slice b 0 16
  g = syscall 16 q
  if ne g 0
    r = syscall 19 l m 1
    ret r
  end
  ; a message of 257 bytes, an end it does not have, an address in the kernel, nothing to read yet
  r = syscall 18 l b 0
  if ne r -22
    ret 1
  end
  r = syscall 18 3 m 0
  if ne r -9
    ret 2
  end
  w = phys 0x100000 64
  r = syscall 18 l w 0
  if ne r -14
    ret 3
  end
  r = syscall 19 l m 0
  if ne r -11
    ret 4
  end
  ; as many as fit without waiting: eight, of different lengths
  n = 0
  loop
    x = mul n 100
    st64 m 0 x
    z = add n 8
    a = slice m 0 z
    r = syscall 18 l a 0
    if lt r 0
      break
    end
    n = add n 1
  end
  if ne r -11
    ret 5
  end
  if ne n 8
    ret 6
  end
  st64 m 0 800
  a = slice m 0 16
  r = syscall 18 l a 1
  if ne r 0
    ret 7
  end
  for i 0 9
    if eq i 0
      ; too short a buffer, once there is something: it is not lost
      r = syscall 3 40
      a = slice m 0 4
      r = syscall 19 l a 1
      if ne r -22
        ret 8
      end
    end
    r = syscall 19 l m 1
    z = add i 8
    if ne r z
      ret 9
    end
    x = ld64 m 0
    y = mul i 100
    y = add y 1
    if ne x y
      ret 10
    end
  end
  ret 0
endfn
