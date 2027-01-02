; K1: the interrupt descriptor table and the common interrupt path.
; Every vector has a generated stub (build/kgen.p, `isr`/`esr` function forms of P-Type 1.1) that saves all
; registers, takes the address of the saved frame with `iframe` and calls vec_dispatch.
; Saved frame, in 8-byte words from the frame address: 0 r15, 1 r14, 2 r13, 3 r12, 4 r11, 5 r10, 6 r9, 7 r8,
; 8 rdi, 9 rsi, 10 rbp, 11 rbx, 12 rdx, 13 rcx, 14 rax, 15 error code, 16 rip, 17 cs, 18 rflags, 19 rsp, 20 ss.
static IDT 4096
const F_ERR 15
const F_RIP 16
const F_CS 17
const F_RFL 18
const F_RSP 19
const F_SS 20
static KST 256
; KST words: 0 ticks (PIT), 1 breakpoints seen, 2 lapic ticks, 3 spurious, 4 unhandled, 5 yields, 6 test mode

fn idt_gate vec:i64 h:i64 !hw
  b = static IDT
  o16 = mul vec 8
  o8 = mul vec 16
  o32 = mul vec 4
  lo = and h 0xffff
  st16 b o16 lo
  o = add o16 1
  st16 b o 8
  o = add o8 4
  st8 b o 0
  o = add o8 5
  st8 b o 0x8e
  mid = shr h 16
  mid = and mid 0xffff
  o = add o16 3
  st16 b o mid
  hi = shr h 32
  o = add o32 2
  st32 b o hi
  o = add o32 3
  st32 b o 0
endfn

; a gate that ring 3 may enter with int (the system call vector)
fn idt_user_gate vec:i64 !hw
  b = static IDT
  o8 = mul vec 16
  o = add o8 5
  st8 b o 0xee
endfn

fn idt_ist vec:i64 n:i64 !hw
  b = static IDT
  o = mul vec 16
  o = add o 4
  st8 b o n
endfn

fn idt_init !hw
  call idt_fill
  call idt_ist 8 1
  b = static IDT
  lidt b
endfn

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

; ---- the panic bundle: one block of key=value lines on the console, easy for a person and for Bedrock to read

fn panic_dump vec:i64 fa:i64 !hw
  f = phys fa 168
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
  rip = ld64 f F_RIP
  call pr_RIP
  call khex rip 16
  c = ld64 f F_CS
  call pr_CS
  call khex c 4
  r = ld64 f F_RFL
  call pr_RFL
  call khex r 8
  call putc 32
  s = ld64 f F_RSP
  call pr_RSP
  call khex s 16
  call knl
  x = cr0
  call pr_CR0
  call pr_EQ
  call khex x 16
  call putc 32
  x = cr2
  call pr_CR2
  call pr_EQ
  call khex x 16
  call putc 32
  x = cr3
  call pr_CR3
  call pr_EQ
  call khex x 16
  call putc 32
  x = cr4
  call pr_CR4
  call pr_EQ
  call khex x 16
  call knl
  ; general registers, four to a line
  call pr_RAX
  call pr_EQ
  x = ld64 f 14
  call khex x 16
  call putc 32
  call pr_RBX
  call pr_EQ
  x = ld64 f 11
  call khex x 16
  call putc 32
  call pr_RCX
  call pr_EQ
  x = ld64 f 13
  call khex x 16
  call putc 32
  call pr_RDX
  call pr_EQ
  x = ld64 f 12
  call khex x 16
  call knl
  call pr_RSI
  call pr_EQ
  x = ld64 f 9
  call khex x 16
  call putc 32
  call pr_RDI
  call pr_EQ
  x = ld64 f 8
  call khex x 16
  call putc 32
  call pr_RBP
  call pr_EQ
  bp = ld64 f 10
  call khex bp 16
  call putc 32
  call pr_R8
  call pr_EQ
  x = ld64 f 7
  call khex x 16
  call knl
  call pr_TICK
  t = call kst_get 0
  call kdec t
  call knl
  ; backtrace: P-Type functions keep a frame pointer chain, [rbp] = caller's rbp, [rbp+8] = return address
  call pr_BT
  n = 0
  while ult n 8
    if ult bp 0x200000
      break
    end
    if ugt bp 0x7fffffffff
      break
    end
    w = phys bp 16
    ra = ld64 w 1
    call putc 32
    call khex ra 16
    nb = ld64 w 0
    if ule nb bp
      break
    end
    bp = nb
    n = add n 1
  end
  call knl
  call pr_PANIC_END
  call knl
endfn

; an exception: breakpoints are reported and resumed, everything else is fatal with a panic bundle
fn exc_handle vec:i64 fa:i64 !hw
  if eq vec 14
    call kv_add PV_FAULT 1
  end
  if eq vec 3
    call kst_inc 1
    ret
  end
  ; the floating-point registers were used while closed (kernel/fpu.p)
  if eq vec 7
    call fpu_nm fa
    ret
  end
  f = phys fa 168
  cs = ld64 f F_CS
  cs = and cs 3
  if eq cs 3
    ; a driver outside the kernel using a port it was given (kernel/udev.p)
    if eq vec 13
      h = call udev_port fa
      if ne h 0
        ret
      end
    end
    ; a fault in ring 3 ends the process, not the kernel
    call uproc_fault vec fa
    ret
  end
  ; a thread that only computes on memory of its own ends alone (kernel/sched.p)
  g = call thread_guard_fault vec fa
  if ne g 0
    ret
  end
  call scl_on 600
  call panic_dump vec fa
  ; what stopped it and where, kept for the next start (kernel/trace.p)
  e = ld64 f F_ERR
  rip = ld64 f F_RIP
  bp = ld64 f 10
  x = cr2
  call kstop_note 1 vec e rip x bp
  call kexit 7
endfn

; every interrupt and exception holds the kernel lock while it runs
fn vec_dispatch vec:i64 fa:i64 !hw
  call klock_acquire
  call vec_dispatch2 vec fa
  call klock_release
endfn

fn vec_dispatch2 vec:i64 fa:i64 !hw
  if eq vec 0x80
    call syscall_dispatch fa
    ret
  end
  if ult vec 32
    call exc_handle vec fa
    ret
  end
  if eq vec FPU_VEC
    call fpu_ret fa
    ret
  end
  if ne vec 0x81
    call kv_add PV_IRQ 1
  end
  if ult vec 48
    call irq_handle vec fa
    ret
  end
  if eq vec 0x40
    call kst_inc 2
    call lapic_eoi
    call lapic_tick fa
    ; the process this CPU goes on with has been told to end
    f = phys fa 168
    cs = ld64 f F_CS
    cs = and cs 3
    if eq cs 3
      t = call cur_tid
      pid = call tget t T_PROC
      k = call pget pid P_KILL
      if ne k 0
        call proc_end pid k fa
      end
    end
    ret
  end
  ; there is a thread for this processor (kernel/sched.p, sched_kick)
  if eq vec 0x87
    call lapic_eoi
    call sched_switch fa
    ret
  end
  if eq vec 0x81
    call kst_inc 5
    call sched_yield_irq fa
    ret
  end
  if eq vec 0xff
    call kst_inc 3
    ret
  end
  ; a guest is given the processor, and gives it back (kernel/hv.p)
  if eq vec 0x83
    call hv_vec_enter fa
    ret
  end
  if eq vec 0x84
    call hv_vec_exit fa
    ret
  end
  call kst_inc 4
  call pr_UNH
  call khex vec 2
  call knl
endfn
