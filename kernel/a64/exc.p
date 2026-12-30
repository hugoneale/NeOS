; Exceptions and interrupts on AArch64. The compiler's entry code saves a frame and calls exc_handler; the frame address it
; returns is the one resumed. The frame is laid out so that the shared kernel code finds what it reads by number where the x86
; frame has it (compiler/pca64.py): 14 the system call's number and result, 8 9 12 5 its arguments, 15 the error word (ESR here),
; 16 the address it happened at, 17 is 3 when it came from a program, 18 the flags (SPSR), 19 the program's stack pointer.
; Here also: 20 the address a fault touched (FAR), 0-14 x0-x14, 21-36 x15-x30.
;
; What x86 tells apart by vector number is told apart here by the exception class in ESR, and handed on under the x86 number the
; shared code knows: 6 an instruction that cannot run (a trap of the compiler's bounds checks is `brk #1`), 13 anything else a
; program may not do, 14 a page fault. `int N` in shared code is `svc #N`: 0x80 a system call, 0x81 the scheduler's yield.
const F_ERR 15
const F_RIP 16
const F_CS 17
const F_RFL 18
const F_RSP 19
const F_SS 20
const F_FAR 20
const F_LR 36
const FRAME_WORDS 38
const FRAME_BYTES 304
static KST 256
; KST words: 0 ticks, 1 breakpoints seen, 2 timer ticks, 3 spurious, 4 unhandled, 5 yields, 6 test mode
static IRQC 512
static GST 32
; GST words: 0 timer reload value (counter ticks per period), 1 frequency, 2 interrupts seen, 3 unknown interrupts

fn kst_get i:i64 -> i64
  k = static KST
  r = ld64 k i
  ret r
endfn

fn kst_set i:i64 x:i64
  k = static KST
  st64 k i x
endfn

fn kst_inc i:i64
  k = static KST
  x = ld64 k i
  x = add x 1
  st64 k i x
endfn

fn irq_count i:i64 -> i64
  c = static IRQC
  r = ld64 c i
  ret r
endfn

; ---- GICv2 and the processor's own timer (the virtual timer, interrupt 27), 100 times a second
fn gic_init !hw
  d = mmio GICD
  c = mmio GICC
  st32 d 0 0
  st32 d 0x40 0x08000000
  st32 c 1 0xff
  st32 c 0 1
  st32 d 0 1
endfn

; a further processor: its own side of the interrupt controller (the timer's interrupt is switched on for each processor apart)
fn gic_init_ap !hw
  d = mmio GICD
  c = mmio GICC
  st32 d 0x40 0x08000000
  st32 c 1 0xff
  st32 c 0 1
endfn

fn timer_start hz:i64 !hw
  g = static GST
  f = mrs cntfrq_el0
  if eq f 0
    f = 62500000
  end
  tv = udiv f hz
  st64 g 0 tv
  st64 g 1 f
  msr cntv_tval_el0 tv
  msr cntv_ctl_el0 1
  isb
endfn

fn irq_dispatch fa:i64 !hw
  c = mmio GICC
  g = static GST
  iar = ld32 c 3
  id = and iar 1023
  if uge id 1020
    call kst_inc 3
    ret
  end
  n = ld64 g 2
  n = add n 1
  st64 g 2 n
  if ult id 64
    q = static IRQC
    n = ld64 q id
    n = add n 1
    st64 q id n
  end
  if eq id TIMER_INTID
    tv = ld64 g 0
    msr cntv_tval_el0 tv
    st32 c 4 iar
    ; every processor has its own timer; the first one's counts the time
    me = call cpu_id
    if eq me 0
      call kst_inc 0
    end
    call kst_inc 2
    call sched_tick fa
    ret
  end
  n = ld64 g 3
  n = add n 1
  st64 g 3 n
  st32 c 4 iar
endfn

; ---- the panic bundle: the same block of key=value lines as on x86, with this processor's registers
fn panic_dump vec:i64 fa:i64 !hw
  f = phys fa FRAME_BYTES
  call knl
  call pr_PANIC
  call knl
  call pr_VEC
  call khex vec 2
  call putc 32
  call pr_excname vec
  call pr_ERR
  e = ld64 f F_ERR
  call khex e 16
  call knl
  x = ld64 f F_RIP
  call pr_RIP
  call khex x 16
  call pr_SPSR
  x = ld64 f F_RFL
  call khex x 8
  call putc 32
  call pr_FAR
  x = ld64 f F_FAR
  call khex x 16
  call putc 32
  call pr_LR
  x = ld64 f F_LR
  call khex x 16
  call knl
  ; x0 to x30, four to a line
  for i 0 31
    k = i
    if uge i 15
      k = add i 6
    end
    call putc 120
    call kdec i
    call pr_EQ
    x = ld64 f k
    call khex x 16
    r = and i 3
    if eq r 3
      call knl
    else
      call putc 32
    end
  end
  call knl
  call pr_TICK
  t = call kst_get 0
  call kdec t
  call knl
  ; this compiler keeps no chain of frame pointers: the address it happened at and the one it would have returned to
  call pr_BT
  call putc 32
  x = ld64 f F_RIP
  call khex x 16
  call putc 32
  x = ld64 f F_LR
  call khex x 16
  call knl
  call pr_PANIC_END
  call knl
endfn

; an exception: in a program it ends that program, in the kernel it is fatal with a panic bundle
fn exc_handle vec:i64 fa:i64 !hw
  f = phys fa FRAME_BYTES
  cs = ld64 f F_CS
  if eq cs 3
    call uproc_fault vec fa
    ret
  end
  call scl_on 600
  call panic_dump vec fa
  e = ld64 f F_ERR
  rip = ld64 f F_RIP
  x = ld64 f F_FAR
  call kstop_note 1 vec e rip x 0
  call kexit 7
endfn

; an unknown instruction in the kernel that is a call to something outside it (semihosting, the firmware): that something is
; not there. Note it, answer -1 and go on behind the instruction. 1 when it was one
fn exc_absent fa:i64 -> i64 !hw
  f = phys fa FRAME_BYTES
  cs = ld64 f F_CS
  if eq cs 3
    ret 0
  end
  pc = ld64 f F_RIP
  w = phys pc 4
  ins = ld32 w 0
  s = static SHB
  k = 0
  if eq ins 0xd45e0000
    st64 s 3 1
    k = 1
  end
  if eq ins 0xd4000002
    st64 s 4 1
    k = 1
  end
  if eq ins 0xd4000003
    st64 s 4 1
    k = 1
  end
  if eq k 0
    ret 0
  end
  st64 f 0 -1
  pc = add pc 4
  st64 f F_RIP pc
  ret 1
endfn

fn sync_dispatch fa:i64 !hw
  f = phys fa FRAME_BYTES
  esr = ld64 f F_ERR
  ec = shr esr 26
  ec = and ec 63
  if eq ec 0x15
    n = and esr 0xffff
    if eq n 0x80
      call syscall_dispatch fa
      ret
    end
    if eq n 0x81
      call kst_inc 5
      call sched_yield_irq fa
      ret
    end
    call kst_inc 4
    ret
  end
  vec = 13
  if eq ec 0
    k = call exc_absent fa
    if ne k 0
      ret
    end
    vec = 6
    ; in a program: an instruction that exists but belongs to the kernel (reading or setting the processor's own registers)
    ; is what x86 calls a protection fault. The program's memory is this address space, and it has just run from there
    cs = ld64 f F_CS
    if eq cs 3
      pc = ld64 f F_RIP
      w = phys pc 4
      ins = ld32 w 0
      ins = shr ins 22
      if eq ins 0x354
        vec = 13
      end
    end
  end
  if eq ec 0x3c
    vec = 6
  end
  if eq ec 0x20
    vec = 14
  end
  if eq ec 0x21
    vec = 14
  end
  if eq ec 0x24
    vec = 14
  end
  if eq ec 0x25
    vec = 14
  end
  call exc_handle vec fa
endfn

fn exc_dispatch fa:i64 kind:i64 !hw
  k = and kind 3
  if eq k 0
    call sync_dispatch fa
    ret
  end
  if eq k 1
    call irq_dispatch fa
    ; the process this processor goes on with has been told to end
    fa2 = fa
    f = phys fa2 FRAME_BYTES
    cs = ld64 f F_CS
    if eq cs 3
      t = call cur_tid
      pid = call tget t T_PROC
      kl = call pget pid P_KILL
      if ne kl 0
        call proc_end pid kl fa2
      end
    end
    ret
  end
  ; FIQ and SError: nothing here sends them
  call exc_handle 18 fa
endfn

; every interrupt and exception holds the kernel lock while it runs. The frame lies on the exception stack; a switch to another
; thread copies that thread's words into it (sched.p frame_load), so the frame resumed is always the one that came in
fn exc_handler frame:i64 kind:i64 -> i64 !hw
  call klock_acquire
  call exc_dispatch frame kind
  call klock_release
  ret frame
endfn

; what the x86 kernel sets up at this point has no counterpart: the vectors are in the image and already loaded
fn idt_init !hw
endfn
