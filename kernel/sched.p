; K3: threads and the preemptive scheduler, now for several CPUs (K3b).
;  - 64 thread slots (TCB table). Slot 0 is the boot thread, slot 1 the boot CPU's idle thread; every other CPU gets an
;    idle thread of its own (`sched_cpu_attach`). Four priority classes (0 real-time .. 3 idle), round-robin inside a
;    class, quanta from the policy table.
;  - Every CPU has its own LAPIC timer (100 Hz). A tick or `int 0x81` (yield) lands in sched_switch on the per-CPU
;    interrupt stack (IST2), which saves the outgoing thread into its TCB, loads the incoming thread's frame into the
;    interrupt frame in place and returns with iretq. The whole scheduler runs under the kernel lock (see smp.p).
;  - Affinity: T_AFF is a CPU number or -1 (any CPU). Threads made with `thread_create` stay on the boot CPU, as before;
;    `thread_create_on` places them. A thread is only picked once its context has been saved (T_SAVED), so a thread that
;    blocks cannot be resumed on another CPU before the first CPU has left it.
;  - Threads of a user process (T_PROC) run with the process's page tables and enter ring 0 on their own kernel stack.
;  - Kernel stacks are 64 KiB at 0x48_0000_0000 + 128 KiB * slot with unmapped guard pages below and above.
const MAXT 64
const TSTRIDE 48
const T_STATE 21
const T_PRIO 22
const T_STACK 23
const T_WAKE 24
const T_SLICE 25
const T_NEXT 26
const T_WAITEP 27
const T_M0 28
const T_M1 29
const T_M2 30
const T_M3 31
const T_M4 32
const T_SENDER 33
const T_REPLYTO 34
const T_XFER 35
const T_RESULT 36
const T_RUNS 37
const T_PROC 38
const T_AFF 39
const T_SAVED 40
const T_KTOP 41
const T_CPUMASK 42
const T_LASTCPU 43
; the GS base a ring 3 thread runs with (0 for all but the guest of a box, kernel/box.p)
const T_GSB 44
; 1 for a kernel thread that only computes on memory of its own (a language model's pass, ai/model.p): a fault in it ends the
; thread, not NeOS (thread_guard_fault), and it may be ended from outside (thread_end)
const T_GUARD 45
const S_FREE 0
const S_READY 1
const S_RUN 2
const S_BLOCKED 3
const S_SLEEP 4
const S_DEAD 5
const S_NEW 6
const KSTK_BASE 0x4800000000
const KSTK_SIZE 0x20000
const CF_CUR 0
const CF_ZOMB 1
const CF_CR3 2
const CF_IDLE 3
const CF_SW 4
; processor clock when the current thread was put on
const CF_SINCE 5
; cycles each thread has had, counted when it leaves a processor
static TCYC 512
static TCB 24576
static SCH 128
static SPOL 128
static CPUD 2048
; the last fault of a guarded thread: 0 how many there were, 1 vector, 2 rip, 3 cr2, 4 the thread
static GFAULT 64
; SCH words: 1 ticks, 2 switches, 3-6 last pick per class, 8 live threads, 9 started
; SPOL: class * 4: 0 quantum in ticks.   CPUD: 16 words per CPU: 0 current thread, 1 zombie + 1, 2 loaded cr3, 3 idle thread, 4 switches

fn cpu_get c:i64 f:i64 -> i64
  b = static CPUD
  i = shl c 4
  i = add i f
  r = ld64 b i
  ret r
endfn

fn cpu_set c:i64 f:i64 x:i64
  b = static CPUD
  i = shl c 4
  i = add i f
  st64 b i x
endfn

fn tget t:i64 f:i64 -> i64
  b = static TCB
  i = mul t TSTRIDE
  i = add i f
  r = ld64 b i
  ret r
endfn

fn tset t:i64 f:i64 x:i64
  b = static TCB
  i = mul t TSTRIDE
  i = add i f
  st64 b i x
endfn

fn sch_get i:i64 -> i64
  s = static SCH
  r = ld64 s i
  ret r
endfn

fn sch_set i:i64 x:i64
  s = static SCH
  st64 s i x
endfn

fn cur_tid -> i64 !hw
  c = call cpu_id
  r = call cpu_get c CF_CUR
  ret r
endfn

fn ticks_now -> i64
  r = call sch_get 1
  ret r
endfn

fn sched_init !hw
  p = static SPOL
  st64 p 0 2
  st64 p 4 3
  st64 p 8 3
  st64 p 12 1
  ; slot 0 is the running boot thread, pinned to the boot CPU
  call tset 0 T_STATE S_RUN
  call tset 0 T_PRIO 2
  call tset 0 T_SLICE 3
  call tset 0 T_XFER -1
  call tset 0 T_REPLYTO -1
  call tset 0 T_SENDER -1
  call tset 0 T_AFF 0
  call tset 0 T_CPUMASK 1
  call cpu_set 0 CF_CUR 0
  call sch_set 8 1
  call sch_set 9 1
  e = fnaddr idle_thread
  t = call thread_create e 0 3
  call cpu_set 0 CF_IDLE t
  call fpu_init
endfn

fn idle_thread arg:i64 !hw
  loop
    sti
    hlt
  end
endfn

fn thread_tramp !hw
  call thread_exit
endfn

fn frame_save fa:i64 t:i64 !hw
  f = phys fa 168
  b = static TCB
  base = mul t TSTRIDE
  for i 0 21
    v = ld64 f i
    k = add base i
    st64 b k v
  end
  call tset t T_SAVED 1
endfn

fn frame_load fa:i64 t:i64 !hw
  f = phys fa 168
  b = static TCB
  base = mul t TSTRIDE
  for i 0 21
    k = add base i
    v = ld64 b k
    st64 f i v
  end
  call tset t T_SAVED 0
endfn

; is thread t the current thread or the zombie of some CPU (its last interrupt may still be finishing there)
fn t_busy t:i64 -> i64 !hw
  r = 0
  z = add t 1
  for c 0 MAXCPU
    a = call cpu_get c CF_CUR
    if eq a t
      r = 1
    end
    b = call cpu_get c CF_ZOMB
    if eq b z
      r = 1
    end
  end
  ret r
endfn

fn reap_thread t:i64 !hw
  va = call tget t T_STACK
  if ne va 0
    for i 0 16
      a = shl i 12
      a = add a va
      pa = call vm_unmap a
      if ne pa 0
        call pmm_free pa
      end
    end
    call tlb_epoch_bump
  end
  pr = call tget t T_PROC
  if ne pr 0
    call proc_thread_gone pr
  end
  call tset t T_STATE S_FREE
  n = call sch_get 8
  n = sub n 1
  call sch_set 8 n
endfn

; free the stacks of dead threads that no CPU is still running on
fn sched_reap !hw
  for t 1 MAXT
    st = call tget t T_STATE
    if eq st S_DEAD
      b = call t_busy t
      if eq b 0
        call reap_thread t
      end
    end
  end
endfn

; build a thread in state S_NEW; the caller finishes it (process, affinity) and calls thread_start. cs/ss/usp select
; ring 0 (usp = 0) or ring 3. Returns the slot or -1.
fn thread_make entry:i64 arg:i64 prio:i64 aff:i64 usp:i64 -> i64 !hw
  call sched_reap
  t = -1
  for i 1 MAXT
    st = call tget i T_STATE
    if eq st S_FREE
      if lt t 0
        t = i
      end
    end
  end
  if ge t 0
    base = mul t KSTK_SIZE
    base = add base KSTK_BASE
    va = add base 0x1000
    for i 0 16
      pa = call pmm_alloc
      if eq pa 0
        call kpanic 3
      end
      a = shl i 12
      a = add a va
      call vm_map a pa 0x8000000000000002
    end
    top = add va 0x10000
    rsp = sub top 8
    tr = fnaddr thread_tramp
    w = phys rsp 8
    st64 w 0 tr
    b = static TCB
    k = mul t TSTRIDE
    for i 0 TSTRIDE
      j = add k i
      st64 b j 0
    end
    call fpu_thread_new t
    call tset t 8 arg
    call tset t 16 entry
    call tset t 17 8
    call tset t 18 0x202
    call tset t 19 rsp
    call tset t 20 0x10
    if ne usp 0
      call tset t 17 SEL_UCODE
      call tset t 19 usp
      call tset t 20 SEL_UDATA
    end
    call tset t T_STACK va
    call tset t T_KTOP top
    call tset t T_XFER -1
    call tset t T_REPLYTO -1
    call tset t T_SENDER -1
    call tset t T_AFF aff
    call tset t T_SAVED 1
    call caps_clear t
    call tset t T_PRIO prio
    call tset t T_STATE S_NEW
    n = call sch_get 8
    n = add n 1
    call sch_set 8 n
  end
  ret t
endfn

fn thread_start t:i64 !hw
  call tset t T_STATE S_READY
endfn

; create a kernel thread running entry(arg) in class prio on CPU aff (-1 = any CPU); returns its slot or -1
fn thread_create_on entry:i64 arg:i64 prio:i64 aff:i64 -> i64 !hw
  f = call irq_save
  t = call thread_make entry arg prio aff 0
  if ge t 0
    call thread_start t
  end
  call irq_restore f
  ret t
endfn

; a kernel thread on the boot CPU
fn thread_create entry:i64 arg:i64 prio:i64 -> i64 !hw
  t = call thread_create_on entry arg prio 0
  ret t
endfn

fn thread_exit !hw
  f = call irq_save
  t = call cur_tid
  call tset t T_STATE S_DEAD
  d = call klock_drop
  int 0x81
  loop
    hlt
  end
endfn

; may thread t run on CPU c now (ready, allowed there, and its context saved unless it is the one running here)
fn t_ok t:i64 c:i64 cur:i64 -> i64 !hw
  st = call tget t T_STATE
  if ne st S_READY
    ret 0
  end
  a = call tget t T_AFF
  if ne a -1
    if ne a c
      ret 0
    end
  end
  sv = call tget t T_SAVED
  if eq sv 0
    if ne t cur
      ret 0
    end
  end
  ; the boot processor draws the desktop and answers the devices: a thread that may run elsewhere goes elsewhere while there is room
  if eq c 0
    if eq a -1
      o = call cpu_for t
      if ge o 0
        ret 0
      end
    end
  end
  ret 1
endfn

; lowest class number among threads that CPU c could run (4 when none)
fn sched_best_class c:i64 cur:i64 -> i64 !hw
  r = 4
  for t 0 MAXT
    ok = call t_ok t c cur
    if ne ok 0
      p = call tget t T_PRIO
      if ult p r
        r = p
      end
    end
  end
  ret r
endfn

; next runnable thread of a class after the last one picked there; -1 if none
fn sched_find cls:i64 c:i64 cur:i64 -> i64 !hw
  k = add cls 3
  last = call sch_get k
  ; the CPU's own idle thread is not part of the round: it runs when nothing else can (sched_pick). Before, work in the idle
  ; class shared the processor half and half with a thread that only halts
  idle = -1
  if eq cls 3
    idle = call cpu_get c CF_IDLE
  end
  r = -1
  for i 1 65
    t = add last i
    t = urem t MAXT
    if lt r 0
      if ne t idle
        ok = call t_ok t c cur
        if ne ok 0
          p = call tget t T_PRIO
          if eq p cls
            r = t
          end
        end
      end
    end
  end
  ret r
endfn

fn sched_pick c:i64 cur:i64 -> i64 !hw
  r = -1
  for cl 0 4
    if lt r 0
      r = call sched_find cl c cur
    end
  end
  if lt r 0
    idle = call cpu_get c CF_IDLE
    ok = call t_ok idle c cur
    if ne ok 0
      r = idle
    end
  end
  ret r
endfn

; a fault in ring 0 while a guarded thread ran its own code (the kernel lock was not its own): the thread ends, the fault is
; kept for whoever started it, and the processor goes on with another thread. 1 when that was done, 0 when the fault is the kernel's
fn thread_guard_fault vec:i64 fa:i64 -> i64 !hw
  t = call cur_tid
  g = call tget t T_GUARD
  if eq g 0
    ret 0
  end
  d = call klock_depth
  if ne d 1
    ret 0
  end
  f = phys fa 168
  rip = ld64 f 16
  x = cr2
  gf = static GFAULT
  n = ld64 gf 0
  n = add n 1
  st64 gf 0 n
  st64 gf 1 vec
  st64 gf 2 rip
  st64 gf 3 x
  st64 gf 4 t
  call pr_GFAULT
  call khex vec 2
  call putc 32
  call pr_RIP
  call khex rip 16
  call knl
  call tset t T_STATE S_DEAD
  call sched_switch fa
  ret 1
endfn

fn guard_faults -> i64
  gf = static GFAULT
  n = ld64 gf 0
  ret n
endfn

fn guard_fault_word i:i64 -> i64
  gf = static GFAULT
  n = ld64 gf i
  ret n
endfn

; end a guarded thread from outside. 1 when it is gone now; 0 when a processor is still inside it (it ends at that one's next tick)
fn thread_end t:i64 -> i64 !hw
  f = call irq_save
  r = 1
  g = call tget t T_GUARD
  st = call tget t T_STATE
  if eq g 0
    r = 0
  end
  if eq st S_FREE
    g = 0
  end
  if ne g 0
    call tset t T_STATE S_DEAD
    b = call t_busy t
    if ne b 0
      r = 0
    else
      call sched_reap
    end
  end
  call irq_restore f
  ret r
endfn

fn sched_switch fa:i64 !hw
  c = call cpu_id
  d = call klock_depth
  if ne d 1
    call kpanic 7
  end
  cur = call cpu_get c CF_CUR
  call cpu_set c CF_ZOMB 0
  st = call tget cur T_STATE
  if eq st S_RUN
    call tset cur T_STATE S_READY
  end
  if eq st S_DEAD
    z = add cur 1
    call cpu_set c CF_ZOMB z
  end
  nxt = call sched_pick c cur
  if lt nxt 0
    call kpanic 5
  end
  np = call tget nxt T_PRIO
  k = add np 3
  call sch_set k nxt
  if ne nxt cur
    now = rdtsc
    was = call cpu_get c CF_SINCE
    call cpu_set c CF_SINCE now
    if ne was 0
      was = sub now was
      tc = static TCYC
      x = ld64 tc cur
      x = add x was
      st64 tc cur x
    end
    call frame_save fa cur
    call frame_load fa nxt
    call cpu_set c CF_CUR nxt
    sw = call sch_get 2
    sw = add sw 1
    call sch_set 2 sw
    cs = call cpu_get c CF_SW
    cs = add cs 1
    call cpu_set c CF_SW cs
  end
  ; address space: the process's tables for a user thread, the kernel's for everything else
  want = call vm_kernel_cr3
  pr = call tget nxt T_PROC
  if ne pr 0
    want = call proc_cr3 pr
    kt = call tget nxt T_KTOP
    call tss_set_rsp0 c kt
    gb = call tget nxt T_GSB
    wrmsr 0xc0000101 gb
  end
  have = call cpu_get c CF_CR3
  if ne have want
    setcr3 want
    call cpu_set c CF_CR3 want
  end
  call tset nxt T_STATE S_RUN
  call sched_timer c nxt
  call tset nxt T_SAVED 0
  mk = call tget nxt T_CPUMASK
  bit = shl 1 c
  mk = or mk bit
  call tset nxt T_CPUMASK mk
  call tset nxt T_LASTCPU c
  pol = static SPOL
  pk = mul np 4
  q = ld64 pol pk
  call tset nxt T_SLICE q
  rn = call tget nxt T_RUNS
  rn = add rn 1
  call tset nxt T_RUNS rn
  ; the floating-point registers stay closed to a ring 3 thread that does not own them (kernel/fpu.p)
  call fpu_switch c nxt
  call sched_reap
endfn

fn sched_tick fa:i64 !hw
  c = call cpu_id
  if eq c 0
    tk = call sch_get 1
    tk = add tk 1
    call sch_set 1 tk
  end
  st = call sch_get 9
  if eq st 0
    ret
  end
  if eq c 0
    tk = call sch_get 1
    for t 0 MAXT
      s = call tget t T_STATE
      if eq s S_SLEEP
        w = call tget t T_WAKE
        if uge tk w
          call tset t T_STATE S_READY
        end
      end
    end
    call sched_spread
  end
  cur = call cpu_get c CF_CUR
  sl = call tget cur T_SLICE
  if ugt sl 0
    sl = sub sl 1
    call tset cur T_SLICE sl
  end
  cp = call tget cur T_PRIO
  bc = call sched_best_class c cur
  go = 0
  if eq sl 0
    go = 1
  end
  if ult bc cp
    go = 1
  end
  if ne go 0
    call sched_switch fa
  end
endfn

fn sched_yield_irq fa:i64 !hw
  call sched_switch fa
endfn

fn sched_yield !hw
  int 0x81
endfn

fn sched_sleep n:i64 !hw
  f = call irq_save
  t = call cur_tid
  tk = call sch_get 1
  w = add tk n
  call tset t T_WAKE w
  call tset t T_STATE S_SLEEP
  d = call klock_drop
  int 0x81
  call klock_take d
  call irq_restore f
endfn

; block the current thread until sched_wake. The kernel lock must be held (irq_save); it is given back around the
; switch and taken again after the wake.
fn sched_block !hw
  t = call cur_tid
  call tset t T_STATE S_BLOCKED
  d = call klock_drop
  int 0x81
  call klock_take d
endfn

fn sched_wake t:i64 !hw
  f = call irq_save
  call tset t T_STATE S_READY
  call sched_kick t
  call irq_restore f
endfn

; ---------------------------------------------------------------- the other processors
; They rest without a timer: one that has nothing to do halts and stays halted, so eleven idle cores cost a laptop's battery, or the PC
; a virtual machine runs on, nothing. Whoever makes a thread ready that one of them may run wakes it with an interrupt (vector 0x87);
; the boot processor's tick looks for threads that were missed.

; is processor c there, and has it nothing to do
fn cpu_rests c:i64 -> i64
  i = call cpu_get c CF_IDLE
  if eq i 0
    ret 0
  end
  a = call cpu_get c CF_CUR
  if ne a i
    ret 0
  end
  ret 1
endfn

; a resting processor for thread t, the one it ran on last if it can be: -1 when there is none. A thread that may run anywhere is never
; sent to the boot processor
fn cpu_for t:i64 -> i64
  a = call tget t T_AFF
  if ge a 0
    r = call cpu_rests a
    if eq r 0
      ret -1
    end
    ret a
  end
  l = call tget t T_LASTCPU
  if ne l 0
    r = call cpu_rests l
    if ne r 0
      ret l
    end
  end
  for c 1 MAXCPU
    r = call cpu_rests c
    if ne r 0
      ret c
    end
  end
  ret -1
endfn

; thread t is ready: a resting processor that may run it is woken. The kernel lock is held. The boot processor too: what a service on
; another processor answers to a thread of the kernel would otherwise wait for the next tick, every time
fn sched_kick t:i64 !hw
  c = call cpu_for t
  if lt c 0
    ret
  end
  me = call cpu_id
  if eq c me
    ret
  end
  k = add c SM_APIC
  apic = call smp_get k
  call lapic_icr apic 0x4087
endfn

; every tick of the boot processor: threads that are ready while a processor rests
fn sched_spread !hw
  n = call smp_get SM_ONLINE
  if ule n 1
    ret
  end
  for t 1 MAXT
    st = call tget t T_STATE
    if eq st S_READY
      a = call tget t T_AFF
      if ne a 0
        call sched_kick t
      end
    end
  end
endfn

; processor c goes on with thread nxt: its timer runs only while it has work
fn sched_timer c:i64 nxt:i64 !hw
  if eq c 0
    ret
  end
  i = call cpu_get c CF_IDLE
  a = static LAC
  want = ld64 a 4
  if eq i nxt
    want = 0
  end
  l = mmio LAPIC
  have = ld32 l LA_INIT
  if ne have want
    st32 l LA_INIT want
  end
endfn

; an application processor joins the scheduler: its boot stack becomes its idle thread
fn sched_cpu_attach c:i64 !hw
  call klock_acquire
  t = -1
  for i 1 MAXT
    st = call tget i T_STATE
    if eq st S_FREE
      if lt t 0
        t = i
      end
    end
  end
  if lt t 0
    call kpanic 5
  end
  b = static TCB
  k = mul t TSTRIDE
  for i 0 TSTRIDE
    j = add k i
    st64 b j 0
  end
  call tset t T_STATE S_RUN
  call tset t T_PRIO 3
  call tset t T_SLICE 1
  call tset t T_XFER -1
  call tset t T_REPLYTO -1
  call tset t T_SENDER -1
  call tset t T_AFF c
  call caps_clear t
  n = call sch_get 8
  n = add n 1
  call sch_set 8 n
  call cpu_set c CF_CUR t
  call cpu_set c CF_IDLE t
  now = rdtsc
  call cpu_set c CF_SINCE now
  call klock_release
endfn
