; One processor for now (docs/ARM64.md): the kernel lock, the scheduler's per-processor tables and every `cpu_id` stay as they are,
; with one processor in them.
fn cpu_id -> i64 !hw
  ret 0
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
  st64 s SM_FOUND 1
endfn

fn smp_init -> i64 !hw
  call smp_set SM_NCPU 1
  call smp_set SM_ONLINE 1
  ret 1
endfn

; the PC's task segment keeps the stack a program's system call lands on; here that is the thread's own stack pointer (sched.p)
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
