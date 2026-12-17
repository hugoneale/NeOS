; K3: threads and the preemptive scheduler (AArch64).
;  - 64 thread slots (TCB table). Slot 0 is the boot thread, slot 1 the idle thread.
;  - Four priority classes (0 real-time .. 3 idle), round-robin inside a class, quanta from the policy table.
;  - The generic timer (100 Hz, a GIC interrupt) and `svc` (yield) both end in sched_switch. A thread that stops running
;    leaves its 288-byte exception frame on its own stack; T_FRAME remembers where. The exception handler returns the
;    frame of the thread to resume and the compiler-generated vector code restores it and does `eret`: the context
;    switch needs no assembly in the kernel.
;  - Kernel stacks are 64 KiB at 0x48_0000_0000 + 128 KiB * slot with unmapped guard pages below and above.
const MAXT 64
const TSTRIDE 40
const T_FRAME 0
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
const S_FREE 0
const S_READY 1
const S_RUN 2
const S_BLOCKED 3
const S_SLEEP 4
const S_DEAD 5
const KSTK_BASE 0x4800000000
const KSTK_SIZE 0x20000
static TCB 20480
static SCH 128
static SPOL 128
; SCH words: 0 current thread, 1 ticks, 2 switches, 3 last pick per class 4..7, 8 live threads, 9 started
; SPOL: class * 4: 0 quantum in ticks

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

fn cur_tid -> i64
  r = call sch_get 0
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
  ; slot 0 is the running boot thread
  call tset 0 T_STATE S_RUN
  call tset 0 T_PRIO 2
  call tset 0 T_SLICE 3
  call tset 0 T_XFER -1
  call tset 0 T_REPLYTO -1
  call tset 0 T_SENDER -1
  call sch_set 0 0
  call sch_set 8 1
  call sch_set 9 1
  e = fnaddr idle_thread
  t = call thread_create e 0 3
endfn

fn idle_thread arg:i64 !hw
  loop
    sti
    hlt
  end
endfn

; a fresh frame: x0 = arg, x30 = the trampoline (a returning thread exits), pc = entry, EL1h with interrupts on
fn frame_new fa:i64 arg:i64 entry:i64 !hw
  w = phys fa 288
  for i 0 36
    st64 w i 0
  end
  tr = fnaddr thread_tramp
  st64 w 0 arg
  st64 w 30 tr
  st64 w 31 entry
  st64 w 32 5
endfn

fn tcb_clear t:i64
  b = static TCB
  k = mul t TSTRIDE
  for i 0 TSTRIDE
    j = add k i
    st64 b j 0
  end
endfn

fn thread_tramp !hw
  call thread_exit
endfn



; free the stacks of dead threads (never the one we are running on)
fn sched_reap cur:i64 !hw
  for t 1 MAXT
    st = call tget t T_STATE
    if eq st S_DEAD
      if ne t cur
        va = call tget t T_STACK
        for i 0 16
          a = shl i 12
          a = add a va
          pa = call vm_unmap a
          if ne pa 0
            call pmm_free pa
          end
        end
        call tset t T_STATE S_FREE
        n = call sch_get 8
        n = sub n 1
        call sch_set 8 n
      end
    end
  end
endfn

; create a kernel thread running entry(arg) in class prio; returns its slot or -1
fn thread_create entry:i64 arg:i64 prio:i64 -> i64 !hw
  f = call irq_save
  cur = call cur_tid
  call sched_reap cur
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
    fa = sub top 288
    call frame_new fa arg entry
    call tcb_clear t
    call tset t T_FRAME fa
    call tset t T_STACK va
    call tset t T_XFER -1
    call tset t T_REPLYTO -1
    call tset t T_SENDER -1
    call caps_clear t
    call tset t T_PRIO prio
    call tset t T_STATE S_READY
    n = call sch_get 8
    n = add n 1
    call sch_set 8 n
  end
  call irq_restore f
  ret t
endfn

fn thread_exit !hw
  cli
  t = call cur_tid
  call tset t T_STATE S_DEAD
  svc
  loop
    hlt
  end
endfn

; lowest class number among threads that are ready (4 when none)
fn sched_best_class -> i64
  r = 4
  for t 0 MAXT
    st = call tget t T_STATE
    if eq st S_READY
      p = call tget t T_PRIO
      if ult p r
        r = p
      end
    end
  end
  ret r
endfn

; next ready thread of a class after the last one picked there; -1 if none
fn sched_find cls:i64 -> i64
  k = add cls 3
  last = call sch_get k
  r = -1
  for i 1 65
    t = add last i
    t = urem t MAXT
    if lt r 0
      st = call tget t T_STATE
      if eq st S_READY
        p = call tget t T_PRIO
        if eq p cls
          r = t
        end
      end
    end
  end
  ret r
endfn

fn sched_pick -> i64
  r = -1
  for c 0 4
    if lt r 0
      r = call sched_find c
    end
  end
  ret r
endfn

; fa = the frame of the thread that was interrupted; returns the frame to resume
fn sched_switch fa:i64 -> i64 !hw
  cur = call cur_tid
  st = call tget cur T_STATE
  if eq st S_RUN
    call tset cur T_STATE S_READY
  end
  nxt = call sched_pick
  if lt nxt 0
    call kpanic 5
  end
  np = call tget nxt T_PRIO
  k = add np 3
  call sch_set k nxt
  r = fa
  if ne nxt cur
    call tset cur T_FRAME fa
    r = call tget nxt T_FRAME
    call sch_set 0 nxt
    sw = call sch_get 2
    sw = add sw 1
    call sch_set 2 sw
  end
  call tset nxt T_STATE S_RUN
  pol = static SPOL
  pk = mul np 4
  q = ld64 pol pk
  call tset nxt T_SLICE q
  rn = call tget nxt T_RUNS
  rn = add rn 1
  call tset nxt T_RUNS rn
  call sched_reap cur
  ret r
endfn

fn sched_tick fa:i64 -> i64 !hw
  tk = call sch_get 1
  tk = add tk 1
  call sch_set 1 tk
  st = call sch_get 9
  if eq st 0
    ret fa
  end
  for t 0 MAXT
    s = call tget t T_STATE
    if eq s S_SLEEP
      w = call tget t T_WAKE
      if uge tk w
        call tset t T_STATE S_READY
      end
    end
  end
  cur = call cur_tid
  sl = call tget cur T_SLICE
  if ugt sl 0
    sl = sub sl 1
    call tset cur T_SLICE sl
  end
  cp = call tget cur T_PRIO
  bc = call sched_best_class
  go = 0
  if eq sl 0
    go = 1
  end
  if ult bc cp
    go = 1
  end
  r = fa
  if ne go 0
    r = call sched_switch fa
  end
  ret r
endfn


fn sched_yield !hw
  svc
endfn

fn sched_sleep n:i64 !hw
  cli
  t = call cur_tid
  tk = call sch_get 1
  w = add tk n
  call tset t T_WAKE w
  call tset t T_STATE S_SLEEP
  svc
  sti
endfn

; block the current thread until sched_wake; interrupts must be off, they come back on after the wake
fn sched_block !hw
  t = call cur_tid
  call tset t T_STATE S_BLOCKED
  svc
endfn

fn sched_wake t:i64
  call tset t T_STATE S_READY
endfn
