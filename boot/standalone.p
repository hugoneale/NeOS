target bare
; NeBoot built on its own (tools/build-boot.sh): it polls the PS/2 controller itself, so the kernel input calls are stubs.
const EXITPORT 0xf4

fn putc c:i64 !hw
  outb 0xe9 c
endfn

fn kbd_read -> i64 !hw
  ret -1
endfn

fn mouse_read -> i64 !hw
  ret -1
endfn

fn ptr_read -> i64 !hw
  ret -1
endfn
