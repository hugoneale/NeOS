; The scheduler on AArch64 is kernel/sched.p. What differs is the saved frame: 38 words here instead of 21.
;  - the kernel's threads run on their own stacks (the processor's SP_EL0, as a program's stack does); every interrupt, system
;    call and fault arrives on a stack of its own (SP_EL1), set up by the compiler's entry code. So the saved frame always lies
;    at the same place and a switch copies a thread's 38 words out and another's in, exactly as on x86. Word 19 of the frame is
;    the stack pointer of what was running, kernel thread or program alike.
;  - a thread's block keeps the frame in words 0 to 37 (on x86 0 to 20); the fields behind it move up by 17.
const TSTRIDE 64
const T_STATE 38
const T_PRIO 39
const T_STACK 40
const T_WAKE 41
const T_SLICE 42
const T_NEXT 43
const T_WAITEP 44
const T_M0 45
const T_M1 46
const T_M2 47
const T_M3 48
const T_M4 49
const T_SENDER 50
const T_REPLYTO 51
const T_XFER 52
const T_RESULT 53
const T_RUNS 54
const T_PROC 55
const T_AFF 56
const T_SAVED 57
const T_KTOP 58
const T_CPUMASK 59
const T_LASTCPU 60
static TCB 32768

fn frame_save fa:i64 t:i64 !hw
  f = phys fa FRAME_BYTES
  b = static TCB
  base = mul t TSTRIDE
  for i 0 FRAME_WORDS
    v = ld64 f i
    k = add base i
    st64 b k v
  end
  call tset t T_SAVED 1
endfn

fn frame_load fa:i64 t:i64 !hw
  f = phys fa FRAME_BYTES
  b = static TCB
  base = mul t TSTRIDE
  for i 0 FRAME_WORDS
    k = add base i
    v = ld64 b k
    st64 f i v
  end
  call tset t T_SAVED 0
endfn

; build a thread in state S_NEW; the caller finishes it (process, affinity) and calls thread_start. usp is 0 for a kernel
; thread, else the stack pointer of the program it runs. Returns the slot or -1.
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
    b = static TCB
    k = mul t TSTRIDE
    for i 0 TSTRIDE
      j = add k i
      st64 b j 0
    end
    ; the first frame: entry(arg) on the thread's own stack with interrupts on, returning into thread_tramp
    tr = fnaddr thread_tramp
    call tset t 0 arg
    call tset t F_RIP entry
    call tset t F_RFL 4
    call tset t F_RSP top
    call tset t F_LR tr
    if ne usp 0
      call tset t F_CS 3
      call tset t F_RFL 0
      call tset t F_RSP usp
      call tset t F_LR 0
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
