; kernel/fpu.p: the floating-point and vector registers (x87, MMX, SSE) for programs in ring 3.
; NeOS itself is P-Type and never touches these registers, in the kernel or in its own programs. A foreign program in a box does
; (docs/WINAPPS.md, W.5), and what one program left in them must never be seen by another. So:
;   - every processor has them switched on (CR4.OSFXSR, CR4.OSXMMEXCPT, CR0.MP, not CR0.EM), and no more: no AVX;
;   - a processor's registers belong to one thread, its owner. A ring 3 thread that is not the owner runs with CR0.TS set, so its
;     first use of them comes here (exception 7) instead of reading the owner's values;
;   - then the owner's registers are stored in the owner's area, this thread's are loaded (or clean ones, the first time), and the
;     thread owns them. It also stays on this processor from now on: its registers live here.
; `pc` has no form for fxsave and fxrstor. They stand in a stub of ten bytes on a page of their own, and the exception hands
; the processor to the stub the way a guest of the Twin Core is entered: the saved frame is aimed at the stub in ring 0 with
; interrupts off, and the stub ends with `int 0x86`, which puts the thread's own frame back.
;   stub:  48 0F AE 00   fxsave64 [rax]
;          48 0F AE 0A   fxrstor64 [rdx]
;          CD 86         int 0x86
const FPU_VEC 0x86
; FPS: 0 the stub, 1 the page of clean registers, 2.. the pages of the areas (8 threads each), 16 + c the owner on processor c
; (thread + 1), 32 + c the thread whose frame is kept (thread + 1), 64 + 21 * c that frame, 300 how often registers changed hands
const FP_OWN 16
const FP_PEND 32
const FP_FRAME 64
const FP_COUNT 300
static FPS 4096
; for each thread: 1 when its area holds its registers
static FPT 64

fn fpu_area t:i64 -> i64
  s = static FPS
  k = shr t 3
  k = add k 2
  p = ld64 s k
  o = and t 7
  o = shl o 9
  p = add p o
  ret p
endfn

; this processor: the registers exist, and nobody owns them yet
fn fpu_cpu !hw
  v = cr4
  v = or v 0x600
  setcr4 v
  c = cr0
  c = and c 0xfffffffffffffffb
  c = or c 0xa
  setcr0 c
endfn

fn fpu_init !hw
  s = static FPS
  have = ld64 s 0
  if ne have 0
    call fpu_cpu
    ret
  end
  pg = call pmm_alloc
  cl = call pmm_alloc
  if eq pg 0
    call kpanic 3
  end
  if eq cl 0
    call kpanic 3
  end
  call frame_zero cl
  ; clean registers: every x87 exception masked (control word 0x37f), every SSE exception masked (MXCSR 0x1f80)
  w = phys cl 4096
  st16 w 0 0x37f
  st32 w 6 0x1f80
  call vm_map pg pg 0x8000000000000002
  call frame_zero pg
  w = phys pg 4096
  st8 w 0 0x48
  st8 w 1 0x0f
  st8 w 2 0xae
  st8 w 3 0x00
  st8 w 4 0x48
  st8 w 5 0x0f
  st8 w 6 0xae
  st8 w 7 0x0a
  st8 w 8 0xcd
  st8 w 9 FPU_VEC
  ; written, and from now on only read and run
  call vm_map pg pg 0
  call tlb_epoch_bump
  n = shr MAXT 3
  for i 0 n
    a = call pmm_alloc
    if eq a 0
      call kpanic 3
    end
    call frame_zero a
    k = add i 2
    st64 s k a
  end
  st64 s 1 cl
  st64 s 0 pg
  call fpu_cpu
endfn

; a thread slot is used anew: nothing of the thread before it is its own, on any processor
fn fpu_thread_new t:i64
  s = static FPS
  f = static FPT
  st8 f t 0
  x = add t 1
  for c 0 MAXCPU
    k = add c FP_OWN
    o = ld64 s k
    if eq o x
      st64 s k 0
    end
  end
endfn

; thread nxt goes on on processor c: the registers are open to it only if they are its own
fn fpu_switch c:i64 nxt:i64 !hw
  pr = call tget nxt T_PROC
  if eq pr 0
    ret
  end
  s = static FPS
  k = add c FP_OWN
  o = ld64 s k
  x = add nxt 1
  v = cr0
  w = or v 8
  if eq o x
    w = and v 0xfffffffffffffff7
  end
  if ne w v
    setcr0 w
  end
endfn

; exception 7: the registers were used while closed
fn fpu_nm fa:i64 !hw
  v = cr0
  v = and v 0xfffffffffffffff7
  setcr0 v
  f = phys fa 168
  cs = ld64 f F_CS
  cs = and cs 3
  if ne cs 3
    ; ring 0 uses them only around a guest of the Twin Core, which puts back what it found
    ret
  end
  s = static FPS
  st = ld64 s 0
  if eq st 0
    ret
  end
  ft = static FPT
  c = call cpu_id
  t = call cur_tid
  x = add t 1
  k = add c FP_OWN
  o = ld64 s k
  if eq o x
    ret
  end
  call tset t T_AFF c
  base = mul c 21
  base = add base FP_FRAME
  for i 0 21
    y = ld64 f i
    j = add base i
    st64 s j y
  end
  k = add c FP_PEND
  st64 s k x
  ; rdx: what is loaded. rax: where the owner's registers go; without an owner the stub starts after its first instruction
  have = ld8 ft t
  a = ld64 s 1
  if ne have 0
    a = call fpu_area t
  end
  st64 f 12 a
  rip = add st 4
  if ne o 0
    o = sub o 1
    a = call fpu_area o
    st64 f 14 a
    st8 ft o 1
    rip = st
  end
  st64 f F_RIP rip
  st64 f F_CS 0x08
  st64 f F_SS 0x10
  st64 f F_RFL 2
  kt = call tget t T_KTOP
  st64 f F_RSP kt
  n = ld64 s FP_COUNT
  n = add n 1
  st64 s FP_COUNT n
endfn

; vector 0x86: only the stub's last instruction comes here. The thread gets its frame back and owns the registers
fn fpu_ret fa:i64 !hw
  s = static FPS
  f = phys fa 168
  st = ld64 s 0
  want = add st 10
  rip = ld64 f F_RIP
  cs = ld64 f F_CS
  cs = and cs 3
  c = call cpu_id
  k = add c FP_PEND
  x = ld64 s k
  bad = 0
  if ne rip want
    bad = 1
  end
  if ne cs 0
    bad = 1
  end
  if eq st 0
    bad = 1
  end
  if eq x 0
    bad = 1
  end
  if ne bad 0
    call kst_inc 4
    ret
  end
  base = mul c 21
  base = add base FP_FRAME
  for i 0 21
    j = add base i
    y = ld64 s j
    st64 f i y
  end
  st64 s k 0
  k = add c FP_OWN
  st64 s k x
endfn

; how often registers changed hands since start (for the tests)
fn fpu_count -> i64
  s = static FPS
  n = ld64 s FP_COUNT
  ret n
endfn
