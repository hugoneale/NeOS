; Paging on AArch64: 4 KiB pages, four levels, 48 bits of address, one table base (TTBR0) as on x86 one CR3.
; The layout of the address space is the x86 kernel's: memory and the first 4 GiB mapped at their own addresses in 2 MiB blocks
; (memory cached, everything else as device registers, nothing executable), the kernel's code read-only and executable in 4 KiB
; pages, the first 2 MiB absent (the null guard), heap and stacks from 0x40_0000_0000, and each program's half from 0x80_0000_0000
; under entry 1 of its own top table, whose entry 0 is the kernel's.
;
; The shared code hands page flags over in x86's form: bit 1 writable, bit 2 for programs, bits 3 and 4 not cached (a device),
; bit 63 not executable, bit 9 (PTE_DEV) memory the process does not own. a64_leaf turns them into this processor's:
;   bits 0-1 valid page | 2-4 memory kind (0 cached, 1 device, 2 not cached) | 6 programs may use it | 7 read-only
;   8-9 shareable | 10 accessed | 11 belongs to one address space | 53 kernel may not run it | 54 programs may not run it
;   55 (free for software) PTE_DEV
; A table entry is `address | 3` on both processors, so the walks that build tables are the same.
const PTE_P 1
const PTE_W 2
const PTE_U 4
const PTE_PWT 8
const PTE_PCD 0x10
const PTE_NX 0x8000000000000000
const PTE_ADDR 0x000ffffffffff000
const GIB 0x40000000
const MIB2 0x200000
const A_AF 0x400
const A_SH 0x300
const A_NG 0x800
const A_USER 0x40
const A_RO 0x80
const A_PXN 0x20000000000000
const A_UXN 0x40000000000000
const A_SOFTDEV 0x80000000000000
const A_ATTRS 0xfff0000000000fff
static VMS 64
; VMS words: 0 top table (physical), 1 ready, 2 identity top

fn pt_get t:i64 i:i64 -> i64 !hw
  w = phys t 4096
  r = ld64 w i
  ret r
endfn

fn pt_set t:i64 i:i64 x:i64 !hw
  w = phys t 4096
  st64 w i x
endfn

fn pt_new -> i64 !hw
  s = static VMS
  r = 0
  rdy = ld64 s 1
  if eq rdy 0
    r = call pmm_alloc_low
  else
    r = call pmm_alloc
  end
  if eq r 0
    call kpanic 3
  end
  w = phys r 4096
  for i 0 512
    st64 w i 0
  end
  ret r
endfn

fn is_ram base:i64 len:i64 -> i64 !hw
  m = static MBS
  ma = ld64 m 3
  ml = ld64 m 4
  off = 0
  r = 0
  while ult off ml
    e = add ma off
    w = phys e 24
    size = ld32 w 0
    blo = ld32 w 1
    bhi = ld32 w 2
    llo = ld32 w 3
    lhi = ld32 w 4
    ty = ld32 w 5
    b = shl bhi 32
    b = or b blo
    l = shl lhi 32
    l = or l llo
    if eq ty 1
      be = add b l
      le = add base len
      if ule b base
        if uge be le
          r = 1
        end
      end
    end
    off = add off size
    off = add off 4
  end
  ret r
endfn

fn vm_top -> i64
  t = call pmm_top
  t = shl t 12
  if ult t 0x100000000
    t = 0x100000000
  end
  t = add t 0x1fffff
  t = and t 0xffffffffffe00000
  ret t
endfn

; x86 page flags as this processor's attribute bits (no address, valid as a page)
fn a64_leaf flags:i64 -> i64
  x = 3
  x = or x A_AF
  d = and flags 0x18
  if ne d 0
    x = or x 4
  else
    x = or x A_SH
  end
  w = and flags PTE_W
  if eq w 0
    x = or x A_RO
  end
  u = and flags PTE_U
  nx = and flags PTE_NX
  if ne u 0
    x = or x A_USER
    x = or x A_NG
    x = or x A_PXN
    if ne nx 0
      x = or x A_UXN
    end
  else
    x = or x A_UXN
    if ne nx 0
      x = or x A_PXN
    end
  end
  dv = and flags 0x200
  if ne dv 0
    x = or x A_SOFTDEV
  end
  ret x
endfn

; may the page behind this entry be written (kernel/usrv.p asks before the kernel writes for a program)
fn pte_writable e:i64 -> i64
  r = and e A_RO
  if ne r 0
    ret 0
  end
  ret 1
endfn

; the processor's own guards (SMEP, SMAP, UMIP on x86). What they do is here the rule itself: a page a program may write is
; never one the kernel can run (A_PXN on every program page), and a program has no instruction that reads the table base.
fn cpu_guards -> i64 !hw
  ret 0
endfn

fn tlb_flush_all !hw
  tlbi
  dsb
  isb
endfn

; the address space a processor runs in: a table base, with the process's number in the top 16 bits so that the processor keeps
; each process's translations apart (proc_cr3)
fn as_switch root:i64 !hw
  msr ttbr0_el1 root
  isb
endfn

fn vm_init !hw
  s = static VMS
  top = call vm_top
  st64 s 2 top
  l0 = call pt_new
  l1 = call pt_new
  x = or l1 3
  call pt_set l0 0 x
  ngib = shr top 30
  for g 0 ngib
    l2 = call pt_new
    x = or l2 3
    call pt_set l1 g x
    gb = shl g 30
    for i 0 512
      base = shl i 21
      base = add base gb
      attr = 1
      attr = or attr A_AF
      attr = or attr A_PXN
      attr = or attr A_UXN
      ram = call is_ram base MIB2
      if eq ram 0
        attr = or attr 4
      else
        attr = or attr A_SH
      end
      x = or base attr
      call pt_set l2 i x
    end
  end
  ; the null guard: nothing at the first 2 MiB
  l2 = call pt_get l1 0
  l2 = and l2 PTE_ADDR
  call pt_set l2 0 0
  st64 s 0 l0
  ; the kernel's code: read-only, and the only memory the kernel can run
  a = and IMG_BASE -4096
  e = codeend
  while ult a e
    p = call vm_pte_in l0 a 1
    x = or a 3
    x = or x A_AF
    x = or x A_SH
    x = or x A_RO
    x = or x A_UXN
    w = phys p 8
    st64 w 0 x
    a = add a 4096
  end
  ; memory kinds: 0 cached, 1 device registers, 2 not cached. 48 bits in and out, 4 KiB pages, no second table base
  msr mair_el1 0x4404ff
  pr = mrs id_aa64mmfr0_el1
  pr = and pr 7
  if ugt pr 5
    pr = 5
  end
  tcr = shl pr 32
  tcr = or tcr 0x803510
  msr tcr_el1 tcr
  msr ttbr0_el1 l0
  isb
  tlbi
  dsb
  isb
  c = mrs sctlr_el1
  c = or c 0x1005
  msr sctlr_el1 c
  isb
  st64 s 1 1
endfn

; a further processor starts with translation off: the same settings and the same tables as the first
fn vm_init_ap !hw
  s = static VMS
  l0 = ld64 s 0
  msr mair_el1 0x4404ff
  pr = mrs id_aa64mmfr0_el1
  pr = and pr 7
  if ugt pr 5
    pr = 5
  end
  tcr = shl pr 32
  tcr = or tcr 0x803510
  msr tcr_el1 tcr
  msr ttbr0_el1 l0
  isb
  tlbi
  dsb
  isb
  c = mrs sctlr_el1
  c = or c 0x1005
  msr sctlr_el1 c
  isb
endfn

fn vm_pte va:i64 create:i64 -> i64 !hw
  s = static VMS
  t = ld64 s 0
  r = call vm_pte_in t va create
  ret r
endfn

; address of the page-table entry for va in the address space root, or 0. create: build missing tables, and split a 2 MiB block
; on the way into pages; without it the walk stops there and returns 0
fn vm_pte_in root:i64 va:i64 create:i64 -> i64 !hw
  t = root
  lvl = 3
  r = 0
  loop
    sh = mul lvl 9
    sh = add sh 12
    i = shr va sh
    i = and i 511
    e = call pt_get t i
    if eq lvl 0
      r = mul i 8
      r = add r t
      break
    end
    p = and e 1
    if eq p 0
      if eq create 0
        break
      end
      n = call pt_new
      x = or n 3
      call pt_set t i x
      e = x
    end
    h = and e 2
    if eq h 0
      if eq create 0
        break
      end
      call vm_split t i lvl
      e = call pt_get t i
    end
    t = and e PTE_ADDR
    lvl = sub lvl 1
  end
  ret r
endfn

fn vm_split t:i64 i:i64 lvl:i64 !hw
  if ne lvl 1
    call kpanic 5
  end
  e = call pt_get t i
  base = and e PTE_ADDR
  attr = and e A_ATTRS
  attr = or attr 3
  nt = call pt_new
  for k 0 512
    pa = shl k 12
    pa = add pa base
    x = or pa attr
    call pt_set nt k x
  end
  x = or nt 3
  call pt_set t i x
  call tlb_flush_all
endfn

fn vm_map va:i64 pa:i64 flags:i64 !hw
  a = call vm_pte va 1
  if eq a 0
    call kpanic 5
  end
  x = call a64_leaf flags
  x = or x pa
  w = phys a 8
  st64 w 0 x
  tlbiva va
  dsb
  isb
endfn

fn vm_unmap va:i64 -> i64 !hw
  a = call vm_pte va 0
  r = 0
  if ne a 0
    w = phys a 8
    e = ld64 w 0
    p = and e 1
    if ne p 0
      r = and e PTE_ADDR
      st64 w 0 0
      tlbiva va
      dsb
      isb
      call tlb_epoch_bump
    end
  end
  ret r
endfn

fn vm_translate va:i64 -> i64 !hw
  a = call vm_pte va 0
  r = 0
  if ne a 0
    w = phys a 8
    e = ld64 w 0
    p = and e 1
    if ne p 0
      r = and e PTE_ADDR
      off = and va 0xfff
      r = add r off
    end
  end
  ret r
endfn

fn vm_kernel_cr3 -> i64
  s = static VMS
  r = ld64 s 0
  ret r
endfn

fn as_map root:i64 va:i64 pa:i64 flags:i64 !hw
  a = call vm_pte_in root va 1
  if eq a 0
    call kpanic 5
  end
  x = call a64_leaf flags
  x = or x pa
  w = phys a 8
  st64 w 0 x
endfn

; physical address behind a program's virtual address, or 0 unless it is mapped and the program itself may use it
fn as_user_pa root:i64 va:i64 -> i64 !hw
  t = root
  lvl = 3
  r = 0
  loop
    sh = mul lvl 9
    sh = add sh 12
    i = shr va sh
    i = and i 511
    e = call pt_get t i
    p = and e 3
    if ne p 3
      break
    end
    if eq lvl 0
      u = and e A_USER
      if ne u 0
        r = and e PTE_ADDR
        off = and va 0xfff
        r = add r off
      end
      break
    end
    t = and e PTE_ADDR
    lvl = sub lvl 1
  end
  ret r
endfn

; free every page and table of a program's half (top entries 1 and up) and the top table itself
fn as_free root:i64 !hw
  for i4 1 512
    e4 = call pt_get root i4
    if ne e4 0
      t3 = and e4 PTE_ADDR
      for i3 0 512
        e3 = call pt_get t3 i3
        if ne e3 0
          t2 = and e3 PTE_ADDR
          for i2 0 512
            e2 = call pt_get t2 i2
            if ne e2 0
              t1 = and e2 PTE_ADDR
              for i1 0 512
                e1 = call pt_get t1 i1
                dv = and e1 A_SOFTDEV
                if ne dv 0
                  e1 = 0
                end
                if ne e1 0
                  pa = and e1 PTE_ADDR
                  call pmm_free pa
                end
              end
              call pmm_free t1
            end
          end
          call pmm_free t2
        end
      end
      call pmm_free t3
    end
  end
  call pmm_free root
  ; the next process with this number must not meet this one's translations
  call tlb_flush_all
endfn

; the picture the loader or the display's driver set up (FWB): mapped at FW_VA as memory that is not cached. Its address, or 0
const FW_VA 0x600000000000
fn fw_map -> i64 !hw
  f = static FWB
  pa = ld64 f 0
  if eq pa 0
    ret 0
  end
  pt = ld64 f 1
  h = ld64 f 3
  n = mul pt h
  o = and pa 4095
  n = add n o
  n = add n 4095
  n = shr n 12
  b = sub pa o
  for i 0 n
    k = shl i 12
    va = add k FW_VA
    e = call vm_pte va 1
    x = add k b
    x = or x 0x60000000000403
    x = or x 8
    w = phys e 8
    st64 w 0 x
  end
  call tlb_flush_all
  va = add o FW_VA
  ret va
endfn

const MMIO_VA 0x7000000000
static MMIOT 280
fn mmio_map pa:i64 sz:i64 -> i64 !hw
  s = static VMS
  rdy = ld64 s 1
  top = ld64 s 2
  if eq rdy 0
    ret pa
  end
  if ult pa top
    ret pa
  end
  t = static MMIOT
  n = ld64 t 0
  for i 0 n
    j = shl i 1
    j = add j 2
    x = ld64 t j
    if eq x pa
      j = add j 1
      x = ld64 t j
      ret x
    end
  end
  if uge n 16
    ret 0
  end
  if eq sz 0
    sz = 0x1000000
  end
  if ugt sz 0x1000000
    sz = 0x1000000
  end
  o = and pa 4095
  b = sub pa o
  m = add sz o
  m = add m 4095
  m = shr m 12
  used = ld64 t 1
  va = add used MMIO_VA
  fl = or PTE_NX 0x1a
  for i 0 m
    k = shl i 12
    v = add va k
    p = add b k
    call vm_map v p fl
  end
  m = shl m 12
  used = add used m
  st64 t 1 used
  va = add va o
  j = shl n 1
  j = add j 2
  st64 t j pa
  j = add j 1
  st64 t j va
  n = add n 1
  st64 t 0 n
  ret va
endfn
