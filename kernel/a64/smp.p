; Several processors on AArch64. The kernel lock, the scheduler's per-processor tables and the tests are kernel/smp.p,
; kernel/sched.p and kernel/ktest6.p; here is how a processor knows which one it is and how the others are started.
;  - which one: TPIDR_EL1 holds the processor's number (0 on the first, where the register starts at 0 by ser_init)
;  - the others are named in the device tree (fdt.p) and started by the firmware (PSCI CPU_ON, by `hvc` as QEMU answers
;    it): each begins in the compiler's entry code with translation off, on an exception stack of its own from APX, whose
;    top word names the stack its idle thread runs on (APSTK), and calls ap_main
;  - a machine whose firmware does not answer runs on one processor
const APXSZ 65536
static APX 524288

fn cpu_id -> i64 !hw
  r = mrs tpidr_el1
  ret r
endfn

; interrupt state around a critical section: f = irq_save, then irq_restore f. Takes the kernel lock.
fn irq_save -> i64 !hw
  d = mrs daif
  m = and d 0x80
  f = 0x200
  if ne m 0
    f = 0
  end
  cli
  call klock_acquire
  ret f
endfn

; the PC's table of processors: there is none here
fn acpi_rsdp -> i64 !hw
  ret 0
endfn

fn smp_discover !hw
  s = static SMPD
  f = static FDT
  n = ld64 f 16
  if eq n 0
    n = 1
  end
  if ugt n MAXCPU
    n = MAXCPU
  end
  st64 s SM_FOUND n
endfn

fn ap_main !hw
  ; which one am I: the place of my name in the device tree's list
  f = static FDT
  id = mrs mpidr_el1
  id = and id 0xff00ffffff
  n = ld64 f 16
  me = 0
  for i 1 n
    k = add i 17
    v = ld64 f k
    if eq v id
      me = i
    end
  end
  msr tpidr_el1 me
  msr cntkctl_el1 2
  call vm_init_ap
  if eq me 0
    ; not in the list: stay out of the way
    loop
      cli
      hlt
    end
  end
  call gic_init_ap
  s = static SMPD
  o = aadd s SM_ONLINE 1
  loop
    g = aload s SM_GO
    if ne g 0
      break
    end
    pause
  end
  call sched_cpu_attach me
  call timer_start 100
  loop
    sti
    hlt
  end
endfn

; bring the other processors up; returns how many are online (including this one)
fn smp_init -> i64 !hw
  call smp_discover
  s = static SMPD
  f = static FDT
  n = ld64 s SM_FOUND
  st64 s SM_ONLINE 1
  if ule n 1
    st64 s SM_NCPU 1
    ret 1
  end
  x = static APX
  xb = addr x
  k = static APSTK
  kb = addr k
  e = cpuentry
  st64 s SM_NCPU n
  for i 1 n
    ; its exception stack, and in the word at the top the stack it runs on
    top = add i 1
    top = mul top APXSZ
    top = add top xb
    top = sub top 16
    it = add i 1
    it = mul it APSTKSZ
    it = add it kb
    it = sub it 16
    w = phys top 8
    st64 w 0 it
    j = add i 17
    id = ld64 f j
    r = call psci_on id e top
  end
  ; wait up to a second for them to report in
  t0 = call ticks_now
  lim = add t0 100
  loop
    on = aload s SM_ONLINE
    if uge on n
      break
    end
    now = call ticks_now
    if uge now lim
      break
    end
    call sched_sleep 1
  end
  on = aload s SM_ONLINE
  st64 s SM_NCPU on
  ret on
endfn

; the PC's task segment keeps the stack a program's system call lands on; here every processor has its exception stack
fn tss_set_rsp0 c:i64 top:i64
endfn

; the PC's local timer chip and what the processor says about its own clock rate: neither exists here. Shared code that asks
; falls back to the tick counter, and measures the clock itself
fn lapic_present -> i64 !hw
  ret 0
endfn

fn tsc_hz_cpuid -> i64 !hw
  ret 1000000000
endfn
