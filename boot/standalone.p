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

; no kernel behind the stand-alone NeBoot: nothing to mount, nothing to save
fn pst_boot !hw
  ret
endfn

fn pst_tick !hw
  ret
endfn

; checking a volume that NeFS lives in needs the kernel's storage code: not in this build, so it is not judged
fn os_vol_check -> i64 !hw
  ret 1
endfn

; the processor's random source needs an interrupt gate of the kernel's (kernel/hwrng.p)
fn hw_random -> i64 !hw
  ret 0
endfn

; accounts are not kept here, so the quick password value is enough
fn pw_slow h:i64 -> i64
  ret h
endfn

fn sys_round cyc:i64 busy:i64
  ret
endfn

; and no performance monitor (shell/perfmon.p)
fn prf_lap k:i64
  ret
endfn

; no interrupts here that could end a rest: the loop goes on at once
fn host_nap n:i64 !hw
endfn

; NeBoot alone has no second system slot to put back (boot/upd.p is in the NeOS image)
fn upd_heal_due -> i64 !hw
  ret 0
endfn

fn upd_heal -> i64 !hw
  ret 0
endfn

fn upd_alive -> i64 !hw
  ret 0
endfn

; no programs outside the kernel here, so no games of their own (kernel/game.p)
fn gm_key sc:i64 down:i64
endfn
fn gm_drop slot:i64
endfn

; the ACPI timer's port comes from the kernel's tables (kernel/pmt.p): here boot/clock.p does without
fn pmt_port -> i64 !hw
  ret 0
endfn

; and there is no scheduler whose tick would have to follow
fn tick_rate old:i64 new:i64 !hw
  ret
endfn
