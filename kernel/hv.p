; Twin Core, step T1: a hypervisor for AMD processors (AMD-V, also called SVM). See docs/TWIN.md.
; A guest is a whole second machine: its own processor mode, its own registers and its own memory, which the processor keeps apart
; from NeOS with a second set of page tables (nested paging). NeOS decides what the guest's memory is, sees every port, special
; register and hypervisor instruction the guest uses, and gets the processor back at every interrupt, whatever the guest does.
;
; How the processor is handed over. `pc` has no form for vmrun, so the six AMD-V instructions live in one stub of 45 bytes
; (kernel/gen_hv.py has the listing) on a page that is written once and then mapped read-only and executable.
;   hv_enter    does `int 0x83`. Only ring 0 can: the gate is closed to programs.
;   vector 0x83 (hv_vec_enter) keeps the caller's saved frame, puts the guest's registers into the frame and aims it at the stub.
;               The interrupt return therefore loads the guest's registers and lands in the stub, which runs the guest.
;   the stub    ends with `int 0x84`, with the guest's registers still in the processor.
;   vector 0x84 (hv_vec_exit) takes the guest's registers out of that frame and puts the caller's frame back.
;               The interrupt return lands after the `int 0x83` in hv_enter, with every register as it was.
; The generated interrupt stubs do all the saving and loading of registers, so the stub itself touches only rax.
; Interrupts are off from vector 0x83 until the guest runs and from the guest's exit to the return into hv_enter, so the thread
; cannot move to another CPU in between. A device interrupt during the guest ends the guest's turn and is taken by NeOS as
; soon as hv_enter is back, which is also how the scheduler keeps its say over a guest that never stops.
const HV_MAXG 4
const HV_MAXPAGES 262144
static HVS 512
; HVS words: 0 state (0 not looked, 1 ready, 2 cannot), 1 why not (1 no AMD-V, 2 switched off by the firmware, 3 no nested paging,
;   4 no memory, 5 memory manager not up), 2 the stub, 3 port map (3 pages, all refused), 4 register map (2 pages, all refused),
;   5 the processor reports the next instruction's address, 6 nested paging for a guest without paging of its own (0 not tried,
;   1 kept apart, 2 not kept apart: such a guest is refused, 3 being tried), 8+cpu that CPU's host save page, 16+cpu AMD-V is on for that CPU
static HVG 2048
; one guest is 64 words:
const HG_USED 0
const HG_VMCB 1
const HG_NPT 2
const HG_PAGES 3
const HG_WHY 5
const HG_INFO 6
const HG_EXITS 7
const HG_INTR 8
const HG_CON 9
const HG_LASTCPU 10
const HG_TS 11
const HG_REGS 16
const HG_HOSTF 32
; HG_VMCB: the control block; the host's save page and the page of floating-point and vector registers follow it (gen_hv.py). HG_REGS: 14 registers in the order of the saved
; interrupt frame (r15 r14 r13 r12 r11 r10 r9 r8 rdi rsi rbp rbx rdx rcx); rax, rsp, rip and rflags live in the control block.
; HG_HOSTF: the 21 words of the caller's frame while the guest runs.
const HGR_RDI 8
const HGR_RSI 9
const HGR_RBX 11
const HGR_RDX 12
const HGR_RCX 13
static HVT 512
; HVT: by thread, the guest it is entering + 1
static HVCON 1024
; HVCON: 256 bytes of console text per guest (what it wrote to port 0xe9)

; why a guest stopped
const HWY_HALT 1
const HWY_DONE 2
const HWY_TIME 3
const HWY_MEM 4
const HWY_FORBID 5
const HWY_TRIPLE 6
const HWY_INVALID 7
const HWY_UNKNOWN 8
const HWY_UNSUP 9
const HWY_PAUSE 10
const HWY_WAIT 11

; control block, in 8-byte words unless said
const HVC_EXIT 14
const HVC_INFO1 15
const HVC_INFO2 16
const HVC_INJ 21
const HVC_NRIP 25
const HVX_EFER 154
const HVX_CR4 169
const HVX_CR3 170
const HVX_CR0 171
const HVX_RFL 174
const HVX_RIP 175
const HVX_RSP 187
const HVX_RAX 191

fn hvg_get g:i64 f:i64 -> i64
  t = static HVG
  i = shl g 6
  i = add i f
  r = ld64 t i
  ret r
endfn

fn hvg_set g:i64 f:i64 x:i64
  t = static HVG
  i = shl g 6
  i = add i f
  st64 t i x
endfn

fn hvg_inc g:i64 f:i64
  x = call hvg_get g f
  x = add x 1
  call hvg_set g f x
endfn

fn hv_fill pa:i64 x:i64 !hw
  w = phys pa 4096
  for i 0 512
    st64 w i x
  end
endfn

; n frames next to each other, or 0
fn hv_pages n:i64 -> i64 !hw
  r = 0
  for try 0 16
    a = call pmm_alloc
    if eq a 0
      break
    end
    fr = shr a 12
    got = 1
    for k 1 n
      f0 = add fr k
      f1 = add f0 1
      b = call pmm_alloc_range f0 f1
      if eq b 0
        break
      end
      got = add got 1
    end
    if eq got n
      r = a
      break
    end
    ; a taken frame was in the way: give back the neighbours and keep the first, so the next try starts further on
    for k 1 got
      b = shl k 12
      b = add b a
      call pmm_free b
    end
  end
  ret r
endfn

; let guests read and write special register m themselves (two bits per register in the register map)
fn hv_msr_open map:i64 m:i64 !hw
  base = 0
  if uge m 0xc0000000
    base = 0x800
    m = sub m 0xc0000000
  end
  bit = shl m 1
  byte = shr bit 3
  byte = add byte base
  pg = shr byte 12
  pg = shl pg 12
  off = and byte 0xfff
  pg = add pg map
  w = phys pg 4096
  x = ld8 w off
  sh = and bit 7
  mask = shl 3 sh
  mask = xor mask 0xff
  x = and x mask
  st8 w off x
endfn

fn hv_init !hw
  s = static HVS
  st64 s 0 2
  vs = static VMS
  up = ld64 vs 1
  if eq up 0
    st64 s 0 0
    st64 s 1 5
    ret
  end
  st64 s 1 1
  m = cpuid 0x80000000 0
  m = and m 0xffffffff
  if ult m 0x8000000a
    ret
  end
  c = cpuid 0x80000001 2
  c = shr c 2
  c = and c 1
  if eq c 0
    ret
  end
  st64 s 1 2
  x = rdmsr 0xc0010114
  x = shr x 4
  x = and x 1
  if ne x 0
    ret
  end
  st64 s 1 3
  d = cpuid 0x8000000a 3
  np = and d 1
  if eq np 0
    ret
  end
  nr = shr d 3
  nr = and nr 1
  st64 s 5 nr
  st64 s 1 4
  io = call hv_pages 3
  ms = call hv_pages 2
  pg = call pmm_alloc_low
  if eq io 0
    ret
  end
  if eq ms 0
    ret
  end
  if eq pg 0
    ret
  end
  ; every port and every special register is refused to begin with: all ones
  for i 0 3
    a = shl i 12
    a = add a io
    call hv_fill a -1
  end
  for i 0 2
    a = shl i 12
    a = add a ms
    call hv_fill a -1
  end
  n = call smp_get SM_ONLINE
  if eq n 0
    n = 1
  end
  for i 0 n
    h = call pmm_alloc
    if eq h 0
      ret
    end
    call hv_fill h 0
    k = add i 8
    st64 s k h
  end
  ; the stub: written, then read-only and executable, on every CPU
  call vm_map pg pg 0x8000000000000002
  w = phys pg 4096
  call hv_fill pg 0
  sl = slice w 0 128
  x = call hv_stub_copy sl
  ; the special registers the processor keeps per guest are the guest's own to read and write: FS and GS base, the system-call
  ; registers. Every other one still comes to NeOS.
  for i 0 3
    k = add i 0xc0000100
    call hv_msr_open ms k
  end
  for i 0 4
    k = add i 0xc0000081
    call hv_msr_open ms k
  end
  for i 0 3
    k = add i 0x174
    call hv_msr_open ms k
  end
  call vm_map pg pg 0
  call tlb_epoch_bump
  st64 s 2 pg
  st64 s 3 io
  st64 s 4 ms
  st64 s 1 0
  st64 s 0 1
endfn

; 1 when this PC can run a guest
fn hv_ready -> i64 !hw
  s = static HVS
  f = call irq_save
  x = ld64 s 0
  if eq x 0
    call hv_init
    x = ld64 s 0
  end
  pr = ld64 s 6
  if eq x 1
    if eq pr 0
      st64 s 6 3
    end
  end
  call irq_restore f
  r = 0
  if eq x 1
    r = 1
    if eq pr 0
      call hv_probe
    end
  end
  ret r
endfn

; 1 when a guest without paging of its own is refused here (see hv_probe)
fn hv_unpaged_refused -> i64
  s = static HVS
  x = ld64 s 6
  r = 0
  if eq x 2
    r = 1
  end
  ret r
endfn

fn hv_whynot -> i64
  s = static HVS
  r = ld64 s 1
  ret r
endfn

; ---- the guest's memory: a second set of page tables from the guest's addresses to frames

fn npt_map root:i64 gpa:i64 pa:i64 !hw
  a = call vm_pte_in root gpa 1
  if eq a 0
    call kpanic 5
  end
  pt = and a 0xfffffffffffff000
  i = and a 0xfff
  i = shr i 3
  x = or pa 7
  call pt_set pt i x
endfn

fn npt_free t:i64 lvl:i64 !hw
  for i 0 512
    e = call pt_get t i
    p = and e 1
    if ne p 0
      a = and e PTE_ADDR
      if eq lvl 0
        call pmm_free a
      else
        l2 = sub lvl 1
        call npt_free a l2
      end
    end
  end
  call pmm_free t
endfn

; where a guest address is in the PC's memory, or 0 when the guest was not given that address
fn hv_gpa g:i64 gpa:i64 -> i64 !hw
  root = call hvg_get g HG_NPT
  r = 0
  a = call vm_pte_in root gpa 0
  if ne a 0
    pt = and a 0xfffffffffffff000
    i = and a 0xfff
    i = shr i 3
    e = call pt_get pt i
    p = and e 1
    if ne p 0
      r = and e PTE_ADDR
      off = and gpa 0xfff
      r = add r off
    end
  end
  ret r
endfn

; 32 bits of guest memory (at a multiple of 4), or -1 when the guest has no memory there
fn hv_ld32 g:i64 gpa:i64 -> i64 !hw
  pa = call hv_gpa g gpa
  if eq pa 0
    ret -1
  end
  pg = and pa 0xfffffffffffff000
  w = phys pg 4096
  i = and pa 0xfff
  i = shr i 2
  r = ld32 w i
  ret r
endfn

fn hv_seg v:buf off:i64 sel:i64 attr:i64 limit:i64 !hw
  i = shr off 1
  st16 v i sel
  i = add i 1
  st16 v i attr
  i = shr off 2
  i = add i 1
  st32 v i limit
  i = shr off 3
  i = add i 1
  st64 v i 0
endfn

; the guest as a PC is at power-on, but started at ip with its stack at sp: real mode, no paging of its own, interrupts off
fn hv_guest_real g:i64 ip:i64 sp:i64 !hw
  s = static HVS
  vm = call hvg_get g HG_VMCB
  call hv_fill vm 0
  v = phys vm 4096
  ; what hands the processor back to NeOS: machine check; interrupts of every kind, cpuid, hlt, every port, every special
  ; register, task switches, a triple fault; every AMD-V instruction, rdtscp, wbinvd, monitor, mwait, xsetbv
  st32 v 2 0x40000
  st32 v 3 0xb904000f
  st32 v 4 0x2eff
  x = ld64 s 3
  st64 v 8 x
  x = ld64 s 4
  st64 v 9 x
  ; one address-space number per guest, so one guest's cached translations are never used for another
  x = add g 1
  st32 v 22 x
  ; NeOS's interrupts are not the guest's to mask
  st64 v 12 0x1000000
  ; nested paging on, with this guest's tables
  st64 v 18 1
  x = call hvg_get g HG_NPT
  st64 v 22 x
  call hv_seg v 0x400 0 0x93 0xffff
  call hv_seg v 0x410 0 0x9b 0xffff
  call hv_seg v 0x420 0 0x93 0xffff
  call hv_seg v 0x430 0 0x93 0xffff
  call hv_seg v 0x440 0 0x93 0xffff
  call hv_seg v 0x450 0 0x93 0xffff
  call hv_seg v 0x460 0 0 0xffff
  call hv_seg v 0x470 0 0x82 0xffff
  call hv_seg v 0x480 0 0 0xffff
  call hv_seg v 0x490 0 0x8b 0xffff
  ; the processor insists that a guest's EFER has the AMD-V bit; the guest cannot use it (every such instruction is refused)
  st64 v HVX_EFER 0x1000
  st64 v HVX_CR0 0x10
  st64 v 172 0x400
  st64 v 173 0xffff0ff0
  st64 v HVX_RFL 2
  st64 v HVX_RIP ip
  st64 v HVX_RSP sp
  st64 v 205 0x0007040600070406
  for i 0 14
    k = add i HG_REGS
    call hvg_set g k 0
  end
  call hvg_set g HG_WHY 0
  call hvg_set g HG_INFO 0
  call hvg_set g HG_LASTCPU -1
  call hvd_reset g
  call hvp_reset g
  call hvn_reset g
endfn

; a new guest with `pages` pages of zeroed memory from address 0; its number, or -1
fn hv_guest_new pages:i64 -> i64 !hw
  ok = call hv_ready
  if eq ok 0
    ret -1
  end
  if eq pages 0
    ret -1
  end
  if ugt pages HV_MAXPAGES
    ret -1
  end
  f = call irq_save
  g = -1
  for i 0 HV_MAXG
    u = call hvg_get i HG_USED
    if eq u 0
      g = i
      break
    end
  end
  if ge g 0
    ; a guest's memory is a full-screen mode's: counted, and never out of the system's reserve (kernel/budget.p)
    need = add pages 64
    vm = 0
    fc = call bud_take BUD_MODE need
    if ne fc BUD_OK
      x = call bud_reclaim need
      fc = call bud_take BUD_MODE need
    end
    if eq fc BUD_OK
      vm = call hv_pages 3
      if eq vm 0
        call bud_give BUD_MODE need
      end
    end
    if eq vm 0
      g = -1
    else
      for i 0 64
        call hvg_set g i 0
      end
      call hvg_set g HG_USED 1
      call hvg_set g HG_VMCB vm
      a = add vm 4096
      call hv_fill a 0
      ; floating-point and vector registers as a processor has them after start-up, twice: the guest's, and the clean set
      a = add vm 8192
      call hv_fill a 0
      fx = phys a 4096
      st16 fx 0 0x37f
      st32 fx 6 0x1f80
      st16 fx 256 0x37f
      st32 fx 134 0x1f80
      root = call pt_new
      call hvg_set g HG_NPT root
      call hvg_set g HG_PAGES pages
      for i 0 pages
        fr = call pmm_alloc
        if eq fr 0
          call kpanic 3
        end
        call hv_fill fr 0
        gpa = shl i 12
        call npt_map root gpa fr
      end
      call hv_guest_real g 0x1000 0x8000
    end
  end
  call irq_restore f
  ret g
endfn

fn hv_guest_free g:i64 !hw
  f = call irq_save
  u = call hvg_get g HG_USED
  if ne u 0
    root = call hvg_get g HG_NPT
    call npt_free root 3
    vm = call hvg_get g HG_VMCB
    call pmm_free vm
    vm = add vm 4096
    call pmm_free vm
    vm = add vm 4096
    call pmm_free vm
    call hvn_reset g
    pg = call hvg_get g HG_PAGES
    pg = add pg 64
    call bud_give BUD_MODE pg
    call hvg_set g HG_USED 0
  end
  call irq_restore f
endfn

fn hv_st32 g:i64 gpa:i64 x:i64 !hw
  pa = call hv_gpa g gpa
  if eq pa 0
    ret
  end
  pg = and pa 0xfffffffffffff000
  w = phys pg 4096
  i = and pa 0xfff
  i = shr i 2
  st32 w i x
endfn

; the guest in 32-bit protected mode with paging: flat code and data segments, the first 4 MiB of its addresses mapped one to one
; by a table at 0xf000, descriptor tables at 0xe000 (GDT: code 8, data 0x10) and 0xe100 (IDT, empty). Needs at least 16 pages.
fn hv_guest_prot g:i64 ip:i64 sp:i64 !hw
  call hv_guest_real g ip sp
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  call hv_st32 g 0xf000 0x87
  call hv_st32 g 0xe008 0x0000ffff
  call hv_st32 g 0xe00c 0x00cf9b00
  call hv_st32 g 0xe010 0x0000ffff
  call hv_st32 g 0xe014 0x00cf9300
  call hv_seg v 0x400 0x10 0xc93 0xffffffff
  call hv_seg v 0x410 8 0xc9b 0xffffffff
  call hv_seg v 0x420 0x10 0xc93 0xffffffff
  call hv_seg v 0x430 0x10 0xc93 0xffffffff
  call hv_seg v 0x440 0x10 0xc93 0xffffffff
  call hv_seg v 0x450 0x10 0xc93 0xffffffff
  call hv_seg v 0x460 0 0 0x17
  st64 v 141 0xe000
  call hv_seg v 0x480 0 0 0x7ff
  st64 v 145 0xe100
  st64 v HVX_CR0 0x80000013
  st64 v HVX_CR3 0xf000
  st64 v HVX_CR4 0x610
endfn

; the guest in 64-bit mode, as a 64-bit system expects to be started: the first GiB of its addresses mapped one to one by tables
; at 0xa000 to 0xcfff, descriptor tables at 0xe000 (GDT: 64-bit code 0x18, data 0x10) and 0xe100 (IDT, empty). At least 16 pages.
fn hv_guest_long g:i64 ip:i64 sp:i64 !hw
  call hv_guest_real g ip sp
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  call hv_st32 g 0xa000 0xb007
  call hv_st32 g 0xb000 0xc007
  for i 0 512
    a = shl i 3
    a = add a 0xc000
    x = shl i 21
    x = or x 0x87
    call hv_st32 g a x
  end
  call hv_st32 g 0xe010 0x0000ffff
  call hv_st32 g 0xe014 0x00cf9300
  call hv_st32 g 0xe018 0x0000ffff
  call hv_st32 g 0xe01c 0x00af9b00
  call hv_seg v 0x400 0x10 0xc93 0xffffffff
  call hv_seg v 0x410 0x18 0xa9b 0xffffffff
  call hv_seg v 0x420 0x10 0xc93 0xffffffff
  call hv_seg v 0x430 0x10 0xc93 0xffffffff
  call hv_seg v 0x440 0x10 0xc93 0xffffffff
  call hv_seg v 0x450 0x10 0xc93 0xffffffff
  call hv_seg v 0x460 0 0 0x1f
  st64 v 141 0xe000
  call hv_seg v 0x480 0 0 0x7ff
  st64 v 145 0xe100
  st64 v HVX_EFER 0x1500
  st64 v HVX_CR0 0x80000033
  st64 v HVX_CR3 0xa000
  st64 v HVX_CR4 0x620
endfn

; Does the processor keep a guest apart when the guest has no paging of its own? A real AMD processor does. QEMU's emulation
; up to version 8 does not: there such a guest reads the PC's memory. The check is one guest in real mode that reads one byte at
; an address it was not given. Stopped at that address: kept apart. Anything else: from then on a guest must have its own paging
; switched on, and is stopped if it touches CR0.
fn hv_probe !hw
  s = static HVS
  res = 2
  g = call hv_guest_new 16
  if ge g 0
    pa = call hv_gpa g 0x1000
    w = phys pa 4096
    n = call hv_img_real w
    hz = call hvd_hz
    why = call hv_run g 100
    x = call hvg_get g HG_INFO
    if eq why HWY_MEM
      if eq x 0x80000
        res = 1
      end
    end
    call hv_guest_free g
  end
  st64 s 6 res
endfn

fn hv_reg_get g:i64 r:i64 -> i64
  k = add r HG_REGS
  x = call hvg_get g k
  ret x
endfn

fn hv_reg_set g:i64 r:i64 x:i64
  k = add r HG_REGS
  call hvg_set g k x
endfn

; ---- handing the processor over and taking it back (see the top of this file)

fn hv_vec_enter fa:i64 !hw
  h = static HVT
  s = static HVS
  t = call cur_tid
  g = ld64 h t
  if eq g 0
    ret
  end
  g = sub g 1
  c = call cpu_id
  ; AMD-V is switched on for a CPU the first time a guest runs on it
  k = add c 16
  on = ld64 s k
  if eq on 0
    e = rdmsr 0xc0000080
    e = or e 0x1000
    wrmsr 0xc0000080 e
    k2 = add c 8
    hs = ld64 s k2
    wrmsr 0xc0010117 hs
    ; the stub saves and loads the guest's floating-point and vector registers: that needs them switched on for this CPU
    c4 = cr4
    c4 = or c4 0x200
    setcr4 c4
    c0 = cr0
    c0 = and c0 0xfffffffffffffffb
    setcr0 c0
    st64 s k 1
  end
  ; The scheduler may have marked this CPU's floating-point registers as another thread's (CR0.TS, kernel/fpu.p). The stub
  ; saves them, lends the processor to the guest and puts them back, so whose they are does not change; but it must not
  ; fault while it does, because the guest's FS, GS and TR are loaded then. So the mark comes off here and goes back on
  ; in hv_vec_exit.
  c0 = cr0
  ts = and c0 8
  call hvg_set g HG_TS ts
  if ne ts 0
    c0 = xor c0 8
    setcr0 c0
  end
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  ; on another CPU than last time, translations kept for this guest's number there may be old: have them dropped
  lc = call hvg_get g HG_LASTCPU
  fl = 0
  if ne lc c
    fl = 1
    call hvg_set g HG_LASTCPU c
  end
  st32 v 23 fl
  st32 v 48 0
  f = phys fa 168
  for i 0 21
    x = ld64 f i
    k = add i HG_HOSTF
    call hvg_set g k x
  end
  for i 0 14
    k = add i HG_REGS
    x = call hvg_get g k
    st64 f i x
  end
  st64 f 14 vm
  stub = ld64 s 2
  st64 f F_RIP stub
  st64 f F_RFL 2
endfn

fn hv_vec_exit fa:i64 !hw
  h = static HVT
  s = static HVS
  f = phys fa 168
  ; only the stub's last instruction comes here
  stub = ld64 s 2
  want = add stub HV_STUB_RET
  rip = ld64 f F_RIP
  t = call cur_tid
  g = ld64 h t
  bad = 0
  if ne rip want
    bad = 1
  end
  if eq stub 0
    bad = 1
  end
  if eq g 0
    bad = 1
  end
  if ne bad 0
    call kst_inc 4
    ret
  end
  g = sub g 1
  ts = call hvg_get g HG_TS
  if ne ts 0
    c0 = cr0
    c0 = or c0 8
    setcr0 c0
  end
  for i 0 14
    x = ld64 f i
    k = add i HG_REGS
    call hvg_set g k x
  end
  for i 0 21
    k = add i HG_HOSTF
    x = call hvg_get g k
    st64 f i x
  end
endfn

; one turn of the guest: returns when the guest did something NeOS must see, or an interrupt arrived
fn hv_enter g:i64 !hw
  h = static HVT
  t = call cur_tid
  x = add g 1
  st64 h t x
  int 0x83
  st64 h t 0
endfn

; ---- what the guest asked for

fn hv_next g:i64 v:buf n:i64 !hw
  s = static HVS
  nr = ld64 s 5
  r = 0
  if ne nr 0
    r = ld64 v HVC_NRIP
  end
  if eq r 0
    r = ld64 v HVX_RIP
    r = add r n
  end
  st64 v HVX_RIP r
endfn

; cpuid: the guest sees the processor's name and basic features, NeOS as its hypervisor, and none of the features that would
; need a part of the virtual PC that does not exist yet (interrupt controller, extended state, AMD-V itself)
fn hv_x_cpuid g:i64 v:buf !hw
  leaf = ld64 v HVX_RAX
  leaf = and leaf 0xffffffff
  a = 0
  b = 0
  c = 0
  d = 0
  if eq leaf 0
    a = 1
    b = cpuid 0 1
    c = cpuid 0 2
    d = cpuid 0 3
  end
  if eq leaf 1
    a = cpuid 1 0
    b = cpuid 1 1
    b = and b 0xffff
    c = cpuid 1 2
    c = and c 0xe2dfffd7
    c = or c 0x80000000
    d = cpuid 1 3
    d = and d 0xffffad7f
  end
  if eq leaf 0x40000000
    a = 0x40000000
    b = 0x534f654e
    c = 0x6e697754
    d = 0x65726f43
  end
  if eq leaf 0x80000000
    a = 0x80000008
    b = cpuid 0x80000000 1
    c = cpuid 0x80000000 2
    d = cpuid 0x80000000 3
  end
  if eq leaf 0x80000001
    a = cpuid 0x80000001 0
    c = cpuid 0x80000001 2
    c = and c 0x1e1
    d = cpuid 0x80000001 3
    d = and d 0xf7ffffff
  end
  ; the processor's name and its cache sizes, as they are
  if uge leaf 0x80000002
    if ule leaf 0x80000006
      a = cpuid leaf 0
      b = cpuid leaf 1
      c = cpuid leaf 2
      d = cpuid leaf 3
    end
  end
  ; its clock runs at one pace whatever the processor does; and how wide its addresses are
  if eq leaf 0x80000007
    d = cpuid leaf 3
    d = and d 0x100
  end
  if eq leaf 0x80000008
    a = cpuid leaf 0
  end
  a = and a 0xffffffff
  b = and b 0xffffffff
  c = and c 0xffffffff
  d = and d 0xffffffff
  st64 v HVX_RAX a
  call hv_reg_set g HGR_RBX b
  call hv_reg_set g HGR_RCX c
  call hv_reg_set g HGR_RDX d
  call hv_next g v 2
endfn

; a port. Port 0xe9 is the guest's console; nothing else is behind any port yet: writes go nowhere and reads give all ones
fn hv_x_io g:i64 v:buf -> i64 !hw
  i1 = ld64 v HVC_INFO1
  isin = and i1 1
  str = shr i1 2
  str = and str 1
  if ne str 0
    ret HWY_UNSUP
  end
  port = shr i1 16
  port = and port 0xffff
  sz = shr i1 4
  sz = and sz 7
  a = ld64 v HVX_RAX
  ; the guest's PCI bus or its drive (kernel/hvpci.p)?
  dv = call hvp_io g port isin sz a
  if ne dv 0
    if ne isin 0
      iv = call hvp_inval g
      if eq sz 4
        a = iv
      end
      if eq sz 2
        a = and a 0xffffffffffff0000
        a = or a iv
      end
      if eq sz 1
        a = and a 0xffffffffffffff00
        a = or a iv
      end
      st64 v HVX_RAX a
    end
    nx = ld64 v HVC_INFO2
    st64 v HVX_RIP nx
    ret 0
  end
  if eq sz 1
    ; a part of the virtual PC (kernel/hvdev.p)?
    dv = call hvd_io g port isin a
    if ne dv 0
      if ne isin 0
        iv = call hvd_inval g
        a = and a 0xffffffffffffff00
        a = or a iv
        st64 v HVX_RAX a
      end
      nx = ld64 v HVC_INFO2
      st64 v HVX_RIP nx
      ret 0
    end
  end
  if ne isin 0
    if eq sz 1
      a = or a 0xff
    end
    if eq sz 2
      a = or a 0xffff
    end
    if eq sz 4
      a = 0xffffffff
    end
    st64 v HVX_RAX a
  else
    if eq port 0xe9
      n = call hvg_get g HG_CON
      if ult n 255
        cb = static HVCON
        k = shl g 8
        k = add k n
        ch = and a 0xff
        st8 cb k ch
        n = add n 1
        call hvg_set g HG_CON n
      end
    end
  end
  nx = ld64 v HVC_INFO2
  st64 v HVX_RIP nx
  ; the way a PC is asked to restart: 0xfe to the keyboard controller. For a guest that is "done"
  if eq isin 0
    if eq port 0x64
      ch = and a 0xff
      if eq ch 0xfe
        call hvg_set g HG_INFO 0xfe
        ret HWY_DONE
      end
    end
  end
  ret 0
endfn

; Registers a system looks at while it starts and that mean nothing in a guest: the processor's microcode level and tuning
; switches, machine-check and memory-type set-up, the interrupt controller's address. They read as zero and writes are dropped,
; so nothing of the host's shows and nothing of the host's changes.
fn hv_msr_quiet m:i64 -> i64
  r = 0
  if eq m 0x1b
    r = 1
  end
  if eq m 0x8b
    r = 1
  end
  if eq m 0x48
    r = 1
  end
  if eq m 0x49
    r = 1
  end
  if eq m 0xfe
    r = 1
  end
  if eq m 0x2ff
    r = 1
  end
  if eq m 0x1a0
    r = 1
  end
  if uge m 0x179
    if ule m 0x17b
      r = 1
    end
  end
  if eq m 0xc0000103
    r = 1
  end
  if uge m 0xc0010000
    if ule m 0xc0011fff
      if ne m 0xc0010117
        if ne m 0xc0010114
          r = 1
        end
      end
    end
  end
  ret r
endfn

; a special register that the processor does not keep per guest. EFER is kept for the guest by NeOS: the guest sees and sets
; its own system-call, long-mode and no-execute bits and never the AMD-V bit. For any other register the guest gets the fault a
; real processor gives for a register it does not have.
fn hv_x_msr g:i64 v:buf !hw
  m = call hv_reg_get g HGR_RCX
  m = and m 0xffffffff
  if eq m 0xc0000080
    i1 = ld64 v HVC_INFO1
    wr = and i1 1
    e = ld64 v HVX_EFER
    if eq wr 0
      lo = and e 0xffffefff
      st64 v HVX_RAX lo
      call hv_reg_set g HGR_RDX 0
    else
      nv = ld64 v HVX_RAX
      nv = and nv 0x901
      e = and e 0x1400
      e = or e nv
      st64 v HVX_EFER e
    end
    call hv_next g v 2
    ret
  end
  i1 = ld64 v HVC_INFO1
  wr = and i1 1
  if eq m 0x277
    ; how the guest's own page tables cache memory: kept per guest by the processor
    if eq wr 0
      x = ld64 v 205
      lo = and x 0xffffffff
      hi = shr x 32
      st64 v HVX_RAX lo
      call hv_reg_set g HGR_RDX hi
    else
      lo = ld64 v HVX_RAX
      lo = and lo 0xffffffff
      hi = call hv_reg_get g HGR_RDX
      hi = shl hi 32
      x = or hi lo
      st64 v 205 x
    end
    call hv_next g v 2
    ret
  end
  q = call hv_msr_quiet m
  if ne q 0
    if eq wr 0
      st64 v HVX_RAX 0
      call hv_reg_set g HGR_RDX 0
    end
    call hv_next g v 2
    ret
  end
  c0 = ld64 v HVX_CR0
  pe = and c0 1
  inj = 0x8000030d
  if ne pe 0
    inj = 0x80000b0d
  end
  st64 v HVC_INJ inj
endfn

fn hv_ld8 g:i64 gpa:i64 -> i64 !hw
  pa = call hv_gpa g gpa
  if eq pa 0
    ret -1
  end
  pg = and pa 0xfffffffffffff000
  w = phys pg 4096
  i = and pa 0xfff
  r = ld8 w i
  ret r
endfn

; 64 bits of guest memory at a multiple of 8
fn hv_ld64 g:i64 gpa:i64 -> i64 !hw
  lo = call hv_ld32 g gpa
  a = add gpa 4
  hi = call hv_ld32 g a
  hi = shl hi 32
  r = or hi lo
  ret r
endfn

; where an address of the guest's own 64-bit page tables is in the guest's memory, or -1
fn hv_gva g:i64 v:buf gva:i64 -> i64 !hw
  t = ld64 v HVX_CR3
  t = and t PTE_ADDR
  lvl = 3
  r = -1
  loop
    sh = mul lvl 9
    sh = add sh 12
    i = shr gva sh
    i = and i 511
    i = shl i 3
    a = add t i
    pa = call hv_gpa g a
    if eq pa 0
      break
    end
    e = call hv_ld64 g a
    p = and e 1
    if eq p 0
      break
    end
    big = and e PTE_PS
    if eq lvl 0
      big = 1
    end
    if ne big 0
      m = shl 1 sh
      m = sub m 1
      nm = xor m -1
      r = and e PTE_ADDR
      r = and r nm
      off = and gva m
      r = add r off
      break
    end
    t = and e PTE_ADDR
    lvl = sub lvl 1
  end
  ret r
endfn

; the value of general register n (0 rax .. 15 r15) of a stopped guest
fn hv_gpr g:i64 v:buf n:i64 -> i64 !hw
  if eq n 0
    r = ld64 v HVX_RAX
    ret r
  end
  if eq n 4
    r = ld64 v HVX_RSP
    ret r
  end
  ; frame order: 0 r15 .. 7 r8, 8 rdi, 9 rsi, 10 rbp, 11 rbx, 12 rdx, 13 rcx
  k = 0
  if uge n 8
    k = sub 15 n
  end
  if eq n 1
    k = 13
  end
  if eq n 2
    k = 12
  end
  if eq n 3
    k = 11
  end
  if eq n 5
    k = 10
  end
  if eq n 6
    k = 9
  end
  if eq n 7
    k = 8
  end
  r = call hv_reg_get g k
  ret r
endfn

; A write to CR0. It comes to NeOS only where the processor would not keep a guest without paging apart (hv_probe); there the
; write is read from the guest's code (mov cr0, register, in 64-bit mode), done for the guest, and refused if it would switch
; the guest's paging off.
fn hv_x_cr0 g:i64 v:buf -> i64 !hw
  e = ld64 v HVX_EFER
  e = shr e 10
  e = and e 1
  if eq e 0
    ret HWY_UNSUP
  end
  rip = ld64 v HVX_RIP
  a = call hv_gva g v rip
  if lt a 0
    ret HWY_UNSUP
  end
  ; the few bytes of the instruction must lie in one page
  x = and rip 0xfff
  if ugt x 0xff8
    ret HWY_UNSUP
  end
  n = 0
  rex = 0
  b = call hv_ld8 g a
  x = and b 0xf0
  if eq x 0x40
    rex = b
    n = 1
  end
  k = add a n
  b0 = call hv_ld8 g k
  k = add k 1
  b1 = call hv_ld8 g k
  k = add k 1
  mrm = call hv_ld8 g k
  if ne b0 0x0f
    ret HWY_UNSUP
  end
  if ne b1 0x22
    ret HWY_UNSUP
  end
  ; the three bytes may not cross into a page the guest does not have (hv_ld8 gives -1), and must name CR0
  if lt mrm 0
    ret HWY_UNSUP
  end
  x = shr mrm 3
  x = and x 7
  if ne x 0
    ret HWY_UNSUP
  end
  x = and rex 4
  if ne x 0
    ret HWY_UNSUP
  end
  rm = and mrm 7
  x = and rex 1
  x = shl x 3
  rm = or rm x
  val = call hv_gpr g v rm
  pg = shr val 31
  pg = and pg 1
  if eq pg 0
    ret HWY_UNSUP
  end
  ; the processor's own rule: the reserved upper half must be zero
  hi = shr val 32
  if ne hi 0
    ret HWY_UNSUP
  end
  val = or val 0x10
  st64 v HVX_CR0 val
  n = add n 3
  rip = add rip n
  st64 v HVX_RIP rip
  ret 0
endfn

; returns 0 to let the guest go on, or why it stops
fn hv_exit g:i64 code:i64 -> i64 !hw
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  if uge code 0x60
    if ule code 0x63
      ; an interrupt for NeOS. It is taken the moment hv_enter is back
      call hvg_inc g HG_INTR
      ret 0
    end
  end
  if eq code 0x72
    call hv_x_cpuid g v
    ret 0
  end
  if eq code 0x78
    call hv_next g v 1
    ; with its interrupts on, the guest is waiting for one; with them off it has stopped for good
    rf = ld64 v HVX_RFL
    rf = shr rf 9
    rf = and rf 1
    if ne rf 0
      ret HWY_WAIT
    end
    ret HWY_HALT
  end
  if eq code 0x64
    ; the guest can take an interrupt now: hvd_inject gives it one before the next turn
    ret 0
  end
  if eq code 0x7b
    r = call hv_x_io g v
    ret r
  end
  if eq code 0x7c
    call hv_x_msr g v
    ret 0
  end
  if eq code 0x7f
    ret HWY_TRIPLE
  end
  if eq code 0x10
    r = call hv_x_cr0 g v
    ret r
  end
  if eq code 0x65
    ret HWY_UNSUP
  end
  if eq code 0x81
    ; vmmcall: the guest speaks to NeOS. Call 0 says "done", with a result in rbx; call 1 gives up its turn (hv_run again goes on)
    a = ld64 v HVX_RAX
    call hv_next g v 3
    if eq a 0
      x = call hv_reg_get g HGR_RBX
      call hvg_set g HG_INFO x
      ret HWY_DONE
    end
    if eq a 1
      ret HWY_PAUSE
    end
    st64 v HVX_RAX -1
    ret 0
  end
  if eq code 0x400
    x = ld64 v HVC_INFO2
    call hvg_set g HG_INFO x
    ret HWY_MEM
  end
  call hvg_set g HG_INFO code
  if eq code -1
    ret HWY_INVALID
  end
  if uge code 0x80
    if ule code 0x8d
      ret HWY_FORBID
    end
  end
  ret HWY_UNKNOWN
endfn

; run a guest until it stops by itself, does something that is not allowed, or has used `budget` timer ticks.
; Returns why it stopped (W_*); hvg_get g HG_INFO has the detail (an address, a result, a code)
fn hv_run g:i64 budget:i64 -> i64 !hw
  ok = call hv_ready
  if eq ok 0
    ret HWY_INVALID
  end
  u = call hvg_get g HG_USED
  if eq u 0
    ret HWY_INVALID
  end
  vm = call hvg_get g HG_VMCB
  v = phys vm 4096
  t0 = call ticks_now
  why = 0
  s = static HVS
  loop
    ; where the processor would not keep an unpaged guest apart, there is none: CR0 is the guest's only way to switch paging
    ; off, and here every write to CR0 comes to NeOS
    np = ld64 s 6
    if eq np 2
      c0 = ld64 v HVX_CR0
      c0 = shr c0 31
      c0 = and c0 1
      if eq c0 0
        why = HWY_INVALID
        break
      end
      st16 v 1 1
    end
    call hvd_tick g
    call hvd_ser_pump g
    call hvn_pump g
    call hvd_inject g v
    st64 v HVC_EXIT -1
    call hv_enter g
    code = ld64 v HVC_EXIT
    call hvg_inc g HG_EXITS
    why = call hv_exit g code
    if eq why HWY_WAIT
      ; the guest sleeps until an interrupt: NeOS does not spend the processor on it meanwhile
      why = 0
      call hvd_tick g
      call hvd_ser_pump g
      pk = call hvd_irq_peek g
      if eq pk 0
        ar = call hvd_armed g
        nt = call hvn_on g
        ar = or ar nt
        nt = call hvd_keys g
        ar = or ar nt
        if eq ar 0
          why = HWY_HALT
        else
          call sched_sleep 1
        end
      end
    end
    if ne why 0
      break
    end
    now = call ticks_now
    used = sub now t0
    if uge used budget
      why = HWY_TIME
      break
    end
  end
  call hvg_set g HG_WHY why
  ret why
endfn
