; SMP: the kernel lock, CPU numbering, ACPI MADT discovery and application-processor (AP) start-up.
;  - CPU numbers: the boot CPU is 0. A CPU keeps its number in IA32_KERNEL_GS_BASE (rdmsr 0xc0000102; NeOS never
;    swaps it in, and IA32_GS_BASE itself belongs to the ring 3 thread that runs: kernel/box.p), so `cpu_id` is one
;    register read and returns 0 before any other CPU exists.
;  - The kernel lock (BKL): one recursive spin lock. `irq_save` takes it (and turns interrupts off), `irq_restore`
;    releases it, and every interrupt handler (`vec_dispatch`) holds it while it runs. Code that blocks drops it
;    around the context switch (`klock_drop` / `klock_take`). Threads that never enter the kernel run in parallel.
;  - AP start-up: the boot CPU copies the trampoline (build/smpgen.p) to 0x8000, gives each AP a stack, and sends
;    INIT + two start-up IPIs. The AP comes up in long mode on the kernel's page tables and calls `ap_main`.
const SM_NCPU 0
const SM_ONLINE 1
const SM_GO 2
const SM_FOUND 3
const SM_EPOCH 4
const SM_APIC 8
const APSTKSZ 16384
static SMPD 512
static CPUMAP 256
static KLK 64
static APSTK 262144
static CPUEP 128
; SMPD: 0 cpus usable, 1 cpus online, 2 go flag for the APs, 3 cpus found in the MADT, 4 TLB epoch of the kernel
; mappings, 8+i APIC id of cpu i.  KLK: 0 owner (cpu + 1), 1 depth.  CPUEP: the TLB epoch each CPU has seen.

fn smp_get i:i64 -> i64
  s = static SMPD
  r = aload s i
  ret r
endfn

fn smp_set i:i64 x:i64
  s = static SMPD
  astore s i x
endfn

fn ncpu -> i64
  r = call smp_get SM_NCPU
  if eq r 0
    r = 1
  end
  ret r
endfn

fn cpu_id -> i64 !hw
  r = rdmsr 0xc0000102
  ret r
endfn

; ---- the kernel lock
fn klock_acquire !hw
  c = call cpu_id
  c1 = add c 1
  l = static KLK
  o = aload l 0
  if eq o c1
    d = ld64 l 1
    d = add d 1
    st64 l 1 d
    ret
  end
  loop
    old = acas l 0 0 c1
    if eq old 0
      break
    end
    pause
  end
  st64 l 1 1
  ; kernel mappings were removed since this CPU last looked: drop its stale translations
  s = static SMPD
  e = aload s SM_EPOCH
  ep = static CPUEP
  mine = ld64 ep c
  if ne mine e
    st64 ep c e
    x = cr3
    setcr3 x
  end
endfn

fn klock_release !hw
  l = static KLK
  d = ld64 l 1
  if eq d 0
    call kpanic 7
  end
  d = sub d 1
  st64 l 1 d
  if eq d 0
    astore l 0 0
  end
endfn

fn klock_depth -> i64
  l = static KLK
  r = ld64 l 1
  ret r
endfn

; release the lock completely before a context switch; returns the depth to give back to klock_take
fn klock_drop -> i64 !hw
  l = static KLK
  d = ld64 l 1
  st64 l 1 0
  astore l 0 0
  ret d
endfn

fn klock_take d:i64 !hw
  if eq d 0
    ret
  end
  call klock_acquire
  l = static KLK
  st64 l 1 d
endfn

; interrupt state around a critical section: f = irq_save, then irq_restore f. Takes the kernel lock.
fn irq_save -> i64 !hw
  f = rflags
  f = and f 0x200
  cli
  call klock_acquire
  ret f
endfn

fn irq_restore f:i64 !hw
  call klock_release
  if ne f 0
    sti
  end
endfn

; note that kernel mappings were removed (other CPUs flush at their next lock acquisition)
fn tlb_epoch_bump !hw
  s = static SMPD
  x = aadd s SM_EPOCH 1
endfn

; ---- spin locks for code that does not want the big lock
fn spin_lock l:buf i:i64 !hw
  loop
    old = acas l i 0 1
    if eq old 0
      break
    end
    pause
  end
endfn

fn spin_unlock l:buf i:i64 !hw
  astore l i 0
endfn

; ---- ACPI
fn acpi_rsdp -> i64 !hw
  c = static RSDPB
  v = ld64 c 7
  if ne v 0
    r = addr c
    ret r
  end
  w = phys 0xe0000 0x20000
  r = 0
  for i 0 0x4000 2
    if eq r 0
      v = ld64 w i
      if eq v 0x2052545020445352
        a = shl i 3
        r = add a 0xe0000
      end
    end
  end
  ret r
endfn

; the table with this signature (4 letters), 0 when there is none
fn acpi_table want:i64 -> i64 !hw
  rp = call acpi_rsdp
  r = 0
  if ne rp 0
    w = phys rp 20
    rs = ld32 w 4
    es = 4
    if eq rs 0
      ; ACPI 2 and later may give the table of 64-bit addresses only
      w = phys rp 36
      rs = ld32 w 6
      hi = ld32 w 7
      hi = shl hi 32
      rs = or rs hi
      es = 8
    end
    if eq rs 0
      ret 0
    end
    h = phys rs 8
    len = ld32 h 1
    n = sub len 36
    n = udiv n es
    for i 0 n
      k = mul i es
      k = add k 36
      k = add k rs
      aw = phys k 8
      a = ld32 aw 0
      if eq es 8
        a = ld64 aw 0
      end
      tw = phys a 8
      sig = ld32 tw 0
      if eq sig want
        r = a
      end
    end
  end
  ret r
endfn

; record the enabled CPUs of the MADT: the boot CPU first, then the others (at most MAXCPU)
fn smp_discover !hw
  s = static SMPD
  m = static CPUMAP
  bsp = call lapic_id
  st64 s SM_APIC bsp
  st8 m bsp 0
  n = 1
  ma = call acpi_table 0x43495041
  if ne ma 0
    h = phys ma 8
    len = ld32 h 1
    w = phys ma len
    off = 44
    loop
      e = add off 8
      if ugt e len
        break
      end
      ty = ld8 w off
      l = add off 1
      ln = ld8 w l
      if eq ln 0
        break
      end
      if eq ty 0
        ia = add off 3
        id = ld8 w ia
        fa = add off 4
        fl = ld8 w fa
        en = and fl 3
        if ne en 0
          if ne id bsp
            if ult n MAXCPU
              k = add n SM_APIC
              st64 s k id
              st8 m id n
              n = add n 1
            end
          end
        end
      end
      off = add off ln
    end
  end
  st64 s SM_FOUND n
endfn

fn lapic_icr hi:i64 lo:i64 !hw
  l = mmio LAPIC
  h = shl hi 24
  st32 l 0xc4 h
  st32 l 0xc0 lo
  loop
    x = ld32 l 0xc0
    x = and x 0x1000
    if eq x 0
      break
    end
    pause
  end
endfn

fn lapic_init_ap !hw
  l = mmio LAPIC
  st32 l LA_TPR 0
  st32 l LA_SVR 0x1ff
  st32 l LA_LINT0 0x10000
  st32 l LA_LINT1 0x10000
  st32 l LA_TIMER 0x10040
  st32 l LA_DIV 3
endfn

; entered from the trampoline on a boot stack of its own, interrupts off, kernel page tables
fn ap_main !hw
  x = cpuid 1 1
  apic = shr x 24
  m = static CPUMAP
  me = ld8 m apic
  wrmsr 0xc0000102 me
  call gdt_load_ap me
  b = static IDT
  lidt b
  call lapic_init_ap
  call fpu_cpu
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
  call lapic_start 100
  loop
    ; a thread that ended here has left its stack by now: its memory goes back before this processor rests, for nothing may wake it
    ; again for a long time. An interrupt that comes in between waits for the `hlt`, so none is slept through
    cli
    call klock_acquire
    z = call cpu_get me CF_ZOMB
    if ne z 0
      call cpu_set me CF_ZOMB 0
      call sched_reap
    end
    call klock_release
    sti
    hlt
  end
endfn

; bring the other CPUs up; returns how many are online (including this one)
fn smp_init -> i64 !hw
  call smp_discover
  s = static SMPD
  n = ld64 s SM_FOUND
  st64 s SM_ONLINE 1
  if ule n 1
    st64 s SM_NCPU 1
    ret 1
  end
  ; the trampoline page must be executable while the APs run it
  call vm_map 0x8000 0x8000 2
  t = phys 0x8000 4096
  tc = slice t 0 256
  call ap_tramp_copy tc
  c3 = cr3
  c4 = cr4
  st32 t 0x3c0 c3
  st32 t 0x3c1 c4
  e = fnaddr ap_main
  st64 t 0x1e1 e
  tb = phys 0x9000 2048
  k = static APSTK
  kb = addr k
  for i 1 n
    ai = add i SM_APIC
    apic = ld64 s ai
    top = add i 1
    top = mul top APSTKSZ
    top = add top kb
    top = sub top 16
    st64 tb apic top
  end
  st64 s SM_NCPU n
  ; all of them at once: reset, ten milliseconds, then the start-up interrupt twice
  for i 1 n
    ai = add i SM_APIC
    apic = ld64 s ai
    call lapic_icr apic 0xc500
  end
  call sched_sleep 2
  for turn 0 2
    for i 1 n
      ai = add i SM_APIC
      apic = ld64 s ai
      call lapic_icr apic 0x4608
    end
    call sched_sleep 1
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
