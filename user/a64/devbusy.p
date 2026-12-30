target user
; test program for kernel/udev.p, the AArch64 version (there are no ports to touch): it was given the network class while the network service holds the adapter. It can see the
; adapter, cannot claim it, gets no memory for it, and then reads a register of the processor that only the kernel may: that ends it (exit status -1013)
fn main -> i64 !hw !os
  n = syscall 30 -1 0
  if lt n 1
    ret 1
  end
  b = syscall 30 0 0
  r = syscall 31 b
  if ne r -16
    ret 2
  end
  r = syscall 34 1
  if ne r -13
    ret 3
  end
  r = syscall 32 0x18 0
  if ne r -13
    ret 4
  end
  x = mrs ttbr0_el1
  ret 5
endfn
