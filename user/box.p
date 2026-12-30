target user
; user program for the kernel's box test (kernel/box.p, kernel/ktestbox.p): a host that runs a few bytes of machine code as its guest.
; The guest: mov eax, 5 / int 0x80 / mov eax, 0 / int 0x80 / mov rax, [0x1000], and at 32 a loop that never ends: jmp to itself
; Exit status: 42 when everything went as it must; 9 when this process may not have a box; else the step that went wrong.
static CTX 192
fn main -> i64 !hw !os
  base = syscall 40 1
  if lt base 0
    ret 9
  end
  w = phys base 4096
  st8 w 0 0xb8
  st8 w 1 5
  st8 w 2 0
  st8 w 3 0
  st8 w 4 0
  st8 w 5 0xcd
  st8 w 6 0x80
  st8 w 7 0xb8
  st8 w 8 0
  st8 w 9 0
  st8 w 10 0
  st8 w 11 0
  st8 w 12 0xcd
  st8 w 13 0x80
  st8 w 14 0x48
  st8 w 15 0x8b
  st8 w 16 0x04
  st8 w 17 0x25
  st8 w 18 0
  st8 w 19 0x10
  st8 w 20 0
  st8 w 21 0
  st8 w 32 0xeb
  st8 w 33 0xfe
  c = static CTX
  ca = addr c
  st64 c 16 base
  sp = add base 4000
  st64 c 19 sp
  st64 c 8 77
  ; first turn: it asks with 5 in rax, and what it was given in rdi is still there
  r = syscall 41 ca
  if ne r 1
    ret 1
  end
  x = ld64 c 14
  if ne x 5
    ret 2
  end
  x = ld64 c 8
  if ne x 77
    ret 3
  end
  x = ld64 c 16
  y = add base 7
  if ne x y
    ret 4
  end
  ; second turn: the number of exit in rax ends nothing: it is one more question to the host
  st64 c 21 0
  st64 c 15 0
  r = syscall 41 ca
  if ne r 1
    ret 5
  end
  x = ld64 c 14
  if ne x 0
    ret 6
  end
  ; third turn: it reads where there is nothing. The host hears of it: a page fault (14) at 0x1000
  st64 c 21 0
  st64 c 15 0
  r = syscall 41 ca
  if ne r 2
    ret 7
  end
  x = ld64 c 22
  if ne x 14
    ret 8
  end
  x = ld64 c 23
  if ne x 0x1000
    ret 10
  end
  ; a guest that never asks anything is taken off the processor when its three ticks are over, still in its loop
  x = add base 32
  st64 c 16 x
  st64 c 21 3
  st64 c 15 0
  r = syscall 41 ca
  if ne r 3
    ret 13
  end
  y = ld64 c 16
  if ne x y
    ret 14
  end
  ; a guest's GS segment may not lie in the kernel's half of the memory
  st64 c 21 0
  st64 c 15 0x1000
  r = syscall 41 ca
  if ne r -22
    ret 15
  end
  ; a guest may not be started in the kernel's half of the memory
  st64 c 21 0
  st64 c 15 0
  st64 c 16 0x1000
  r = syscall 41 ca
  if ne r -22
    ret 11
  end
  ; and the host is still an ordinary process
  p = syscall 4
  if le p 0
    ret 12
  end
  ret 42
endfn
