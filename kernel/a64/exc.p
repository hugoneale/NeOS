; Exceptions. The compiler's vector code saves a 288-byte frame on the stack of whatever was running and calls
; exc_handler frame kind; the frame it returns is the one that is restored (so it can be another thread's).
; frame words: 0-30 x0..x30, 31 ELR_EL1 (pc), 32 SPSR_EL1, 33 ESR_EL1, 34 FAR_EL1, 35 SP_EL0.
; kind: 4 sync, 5 irq, 6 fiq, 7 serror at the current EL (SPx); 8-15 from lower ELs.
static EXS 32
; EXS words: 0 svc count

fn exc_panic fa:i64 kind:i64 !hw
  cli
  f = phys fa 288
  call knl
  call pr_PANIC
  call knl
  call pr_VEC
  call khex kind 2
  call putc 32
  call pr_kindname kind
  esr = ld64 f 33
  ec = shr esr 26
  call pr_EC
  call khex ec 2
  call putc 32
  call pr_ecname ec
  call knl
  call pr_ESR
  v = ld64 f 33
  call khex v 16
  call pr_FAR
  v = ld64 f 34
  call khex v 16
  call knl
  call pr_ELR
  v = ld64 f 31
  call khex v 16
  call pr_SPSR
  v = ld64 f 32
  call khex v 16
  call pr_SP
  v = add fa 288
  call khex v 16
  call knl
  for i 0 31
    call pr_X
    call kdec i
    call pr_EQ
    v = ld64 f i
    call khex v 16
    q = and i 3
    if eq q 3
      call knl
    else
      call putc 32
    end
  end
  call knl
  call pr_TICK
  tk = call ticks_now
  call kdec tk
  call knl
  call pr_PANIC_END
  call knl
  call kexit 7
endfn

fn svc_count -> i64
  e = static EXS
  r = ld64 e 0
  ret r
endfn

fn svc_dispatch fa:i64 -> i64 !hw
  e = static EXS
  n = ld64 e 0
  n = add n 1
  st64 e 0 n
  st = call sch_get 9
  if eq st 0
    ret fa
  end
  r = call sched_switch fa
  ret r
endfn

fn exc_handler fa:i64 kind:i64 -> i64 !hw
  if eq kind 5
    r = call irq_dispatch fa
    ret r
  end
  if eq kind 4
    f = phys fa 288
    esr = ld64 f 33
    ec = shr esr 26
    if eq ec 0x15
      r = call svc_dispatch fa
      ret r
    end
  end
  call exc_panic fa kind
  ret fa
endfn
