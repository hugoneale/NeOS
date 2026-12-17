; NeOS AArch64 kernel entry (called by the boot stub the compiler generates, EL1, MMU off, x0 = device tree).

; faults on purpose, selected from the kernel command line (-append "panic=ud") by the boot tests
fn forced_panic !hw
  p = 0x64753d63696e6170
  x = call cmd_has p 8
  if ne x 0
    trap
  end
  p = 0x6c6e3d63696e6170
  x = call cmd_has p 8
  if ne x 0
    w = phys 0 8
    y = ld64 w 0
  end
  p = 0x66703d63696e6170
  x = call cmd_has p 8
  if ne x 0
    w = phys 0x300000000 8
    y = ld64 w 0
  end
  p = 0x70773d63696e6170
  x = call cmd_has p 8
  if ne x 0
    c0 = fnaddr main
    w = phys c0 8
    st64 w 0 0
  end
  p = 0x66643d63696e6170
  x = call cmd_has p 8
  if ne x 0
    b = call kmalloc 64
    call kfree b
    call kfree b
  end
endfn

fn main -> i64 !hw
  call pr_BANNER
  call knl
  call pr_BOOTMODE
  call knl
  call fdt_init
  call pmm_init
  call vm_init
  call pr_MMU
  call knl
  call heap_init
  ca = call fdt_get 3
  if ne ca 0
    call pr_CMD
    call cmd_show
    call knl
  end
  call k1_tests
  call k2_tests
  call k3_tests
  call forced_panic
  call k3_forced
  t = static TS
  f = ld64 t 0
  if eq f 0
    call pr_ALLOK
    call knl
    call kexit 0
  end
  call pr_SOMEFAIL
  call knl
  call kexit 1
  ret 0
endfn
