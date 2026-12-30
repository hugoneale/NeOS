; The AArch64 kernel's own entry, for the kernel built alone with its self tests (tools/build_a64.sh). The memory, thread,
; message and program tests are the shared ones (kernel/ktest2.p, ktest3.p, ktest7.p); the first group here asks what only
; this processor has.
fn wait_ticks n:i64 !hw
  t0 = call kst_get 0
  lim = add t0 n
  loop
    now = call kst_get 0
    if uge now lim
      break
    end
    sti
    hlt
  end
endfn

fn a64_tests !hw
  el = mrs currentel
  el = shr el 2
  ok = 0
  if eq el 1
    ok = 1
  end
  call t_begin ok
  call pr_T_A_EL
  call knl
  ; the device tree: memory, and the command line when one was given
  m = static MMB
  n = ld32 m 0
  ok = 0
  if uge n 1
    ok = 1
  end
  f = static FDT
  x = ld64 f 0
  if eq x 0
    ok = 0
  end
  call t_begin ok
  call pr_T_A_FDT
  call knl
  call wait_ticks 5
  t = call kst_get 0
  ok = 0
  if uge t 5
    ok = 1
  end
  call t_begin ok
  call pr_T_A_TICK
  call knl
  ; the clock in nanoseconds against the 100 Hz ticks: 10 ticks are 90 to 120 ms
  a = call tsc_now
  call wait_ticks 10
  b = call tsc_now
  d = sub b a
  ok = 1
  if ult d 90000000
    ok = 0
  end
  if ugt d 120000000
    ok = 0
  end
  call t_begin ok
  call pr_T_A_CLOCK
  call knl
  ; a call to the firmware with a number it does not know comes back; with no firmware at all it comes back as well
  r = hvc 0x8400ffff 0 0 0
  call t_begin 1
  call pr_T_A_ABSENT
  call knl
endfn

fn main -> i64 !hw
  call ser_init
  call pr_BANNER
  call knl
  call pr_BOOTMODE
  call knl
  call mb_init
  call idt_init
  call gic_init
  call timer_start 100
  sti
  call a64_tests
  call k2_tests
  call pci_assign
  call k3_tests
  call smp_tests
  y0 = call kst_get 5
  int 0x81
  y1 = call kst_get 5
  ok = 0
  if ugt y1 y0
    ok = 1
  end
  call t_begin ok
  call pr_T_A_SVC
  call knl
  call u_tests
  call forced_panic
  call k2_forced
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
