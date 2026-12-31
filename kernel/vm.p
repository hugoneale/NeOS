; K2: 4-level paging. The kernel replaces the boot page tables (identity map of the first 4 GiB) with its own:
;  - identity map of all RAM and of the first 4 GiB (2 MiB pages; RAM write-back, everything else uncached),
;  - the first 2 MiB in 4 KiB pages: page 0 absent (null guard), 0x100000-0x5fffff read-only code (the boot tables, stack and statics start at 6 MiB),
;  - everything else no-execute, write-protect on.
; Frames above 4 GiB are reachable through that identity map; kernel virtual areas (heap, stacks) live at
; 0x40_0000_0000 and up and are mapped page by page from the frame allocator.
const PTE_P 1
const PTE_W 2
const PTE_U 4
const PTE_PWT 8
const PTE_PCD 0x10
const PTE_PS 0x80
const PTE_NX 0x8000000000000000
const PTE_ADDR 0x000ffffffffff000
const GIB 0x40000000
const MIB2 0x200000
static VMS 64
; VMS words: 0 pml4 (physical), 1 ready, 2 identity top, 3 huge-page size used (2M)

fn pt_get t:i64 i:i64 -> i64 !hw
  w = phys t 4096
  r = ld64 w i
  ret r
endfn

fn pt_set t:i64 i:i64 x:i64 !hw
  w = phys t 4096
  st64 w i x
endfn

; a zeroed table frame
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

; is the 2 MiB region at base fully RAM according to the memory map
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

; physical top of everything the identity map must cover: at least 4 GiB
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

; The processor's own guards, where it has them (CPUID leaf 7). The other CPUs copy CR4 from this one when they start (smp.p).
;   SMEP (CR4 bit 20): the kernel never runs code from a page a program can write to.
;   SMAP (CR4 bit 21): the kernel never reads or writes a program's pages through the program's addresses. NeOS never needs to:
;                      a system call's pointer is translated by hand and reached through the kernel's own map (proc.p).
;   UMIP (CR4 bit 11): a program cannot ask where the kernel's tables are (sgdt, sidt, sldt, smsw, str).
; returns the bits it set, for the self test and the log
fn cpu_guards -> i64 !hw
  m = cpuid 0 0
  if ult m 7
    ret 0
  end
  b = cpuid 7 1
  c = cpuid 7 2
  set = 0
  x = shr b 7
  x = and x 1
  if ne x 0
    set = or set 0x100000
  end
  x = shr b 20
  x = and x 1
  if ne x 0
    set = or set 0x200000
  end
  x = shr c 2
  x = and x 1
  if ne x 0
    set = or set 0x800
  end
  v = cr4
  v = or v set
  setcr4 v
  ret set
endfn

; Where this image's boot tables, stack and statics begin. The compiler's entry code says it: after the 32 bytes of the multiboot
; header come cli and a store of the loader's word to that place + 8 (selfhost/pc.p, startbare). Anything that does not look like
; that reads as the layout every image had before: 6 MiB
fn kimg_data -> i64 !hw
  w = phys 0x100020 8
  a = ld8 w 0
  b = ld8 w 1
  c = ld8 w 2
  r = 0x600000
  if eq a 250
    if eq b 137
      if eq c 29
        x = ld32 w 0
        x = shr x 24
        y = ld32 w 1
        y = and y 0xffffff
        y = shl y 8
        x = or x y
        x = sub x 8
        lo = and x 0x1fffff
        if eq lo 0
          if uge x 0x400000
            if ule x 0x4000000
              r = x
            end
          end
        end
      end
    end
  end
  ret r
endfn

fn vm_init !hw
  s = static VMS
  top = call vm_top
  st64 s 2 top
  ; no-execute pages need EFER.NXE
  e = rdmsr 0xc0000080
  e = or e 0x800
  wrmsr 0xc0000080 e
  call cpu_guards
  pml4 = call pt_new
  pdpt = call pt_new
  x = or pdpt 3
  call pt_set pml4 0 x
  ngib = shr top 30
  for g 0 ngib
    pd = call pt_new
    x = or pd 3
    call pt_set pdpt g x
    gb = shl g 30
    for i 0 512
      base = shl i 21
      base = add base gb
      attr = 0x83
      attr = or attr PTE_NX
      ram = call is_ram base MIB2
      if eq ram 0
        attr = or attr 0x18
      end
      x = or base attr
      call pt_set pd i x
    end
  end
  ; split the first 2 MiB into 4 KiB pages
  pd0 = call pt_get pdpt 0
  pd0 = and pd0 PTE_ADDR
  pt = call pt_new
  for i 0 512
    pa = shl i 12
    x = 0
    if ugt i 0
      x = or pa 3
      x = or x PTE_NX
    end
    if uge i 160
      if ult i 192
        x = or x 0x18
      end
    end
    if uge i 256
      x = pa
      x = or x 1
    end
    call pt_set pt i x
  end
  x = or pt 3
  call pt_set pd0 0 x
  ; from 0x200000 up to where the statics begin: the rest of the code area, read-only and executable, 2 MiB pages. Where that is
  ; depends on the compiler that built this image (6 MiB, or 16 MiB since it allows 15 MiB of code): kimg_data reads it
  db = call kimg_data
  n = shr db 21
  for i 1 n
    base = shl i 21
    attr = 0x81
    ram = call is_ram base MIB2
    if eq ram 0
      attr = or attr 0x18
    end
    x = or base attr
    call pt_set pd0 i x
  end
  st64 s 0 pml4
  setcr3 pml4
  c = cr0
  c = or c 0x10000
  setcr0 c
  st64 s 1 1
endfn

; address of the page-table entry for va, or 0. create: build missing tables. A 2 MiB / 1 GiB page on the way
; is split into 4 KiB pages when create is set, otherwise the walk stops and returns 0.
fn vm_pte va:i64 create:i64 -> i64 !hw
  s = static VMS
  t = ld64 s 0
  r = call vm_pte_in t va create
  ret r
endfn

; the same walk in any address space (root = physical address of its PML4)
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
      x = or n 7
      call pt_set t i x
      e = x
    end
    h = and e PTE_PS
    if ne h 0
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

; replace a 2 MiB entry (lvl 1) by a table of 4 KiB entries with the same attributes
fn vm_split t:i64 i:i64 lvl:i64 !hw
  if ne lvl 1
    call kpanic 5
  end
  e = call pt_get t i
  base = and e PTE_ADDR
  attr = and e 0x8000000000000fff
  attr = xor attr PTE_PS
  nt = call pt_new
  for k 0 512
    pa = shl k 12
    pa = add pa base
    x = or pa attr
    call pt_set nt k x
  end
  x = or nt 7
  call pt_set t i x
endfn

fn vm_map va:i64 pa:i64 flags:i64 !hw
  a = call vm_pte va 1
  if eq a 0
    call kpanic 5
  end
  x = or pa flags
  x = or x 1
  pt = and a 0xfffffffffffff000
  i = and a 0xfff
  i = shr i 3
  call pt_set pt i x
  invlpg va
endfn

; unmap one page, returns the physical address that was there (0 if none)
fn vm_unmap va:i64 -> i64 !hw
  a = call vm_pte va 0
  r = 0
  if ne a 0
    pt = and a 0xfffffffffffff000
    i = and a 0xfff
    i = shr i 3
    e = call pt_get pt i
    p = and e 1
    if ne p 0
      r = and e PTE_ADDR
      call pt_set pt i 0
      invlpg va
      call tlb_epoch_bump
    end
  end
  ret r
endfn

fn vm_translate va:i64 -> i64 !hw
  a = call vm_pte va 0
  r = 0
  if ne a 0
    pt = and a 0xfffffffffffff000
    i = and a 0xfff
    i = shr i 3
    e = call pt_get pt i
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

; map one page in another address space; flags are the leaf flags (PTE_U for user pages)
fn as_map root:i64 va:i64 pa:i64 flags:i64 !hw
  a = call vm_pte_in root va 1
  if eq a 0
    call kpanic 5
  end
  x = or pa flags
  x = or x 1
  pt = and a 0xfffffffffffff000
  i = and a 0xfff
  i = shr i 3
  call pt_set pt i x
endfn

; physical address behind a user virtual address, or 0 unless every level is present and user-accessible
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
    p = and e 5
    if ne p 5
      break
    end
    if eq lvl 0
      r = and e PTE_ADDR
      off = and va 0xfff
      r = add r off
      break
    end
    h = and e PTE_PS
    if ne h 0
      break
    end
    t = and e PTE_ADDR
    lvl = sub lvl 1
  end
  ret r
endfn

; free every user page and page table of an address space (PML4 entries 1 and up) and the PML4 itself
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
                ; a device's registers (PTE_DEV, kernel/udev.p) are not memory to give back
                dv = and e1 0x200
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
endfn

; the firmware's picture (UEFI, FWB in mbi.p): mapped at FW_VA, far above all memory, so that nothing depends on where a PC has it.
; Page attribute 1 becomes write-combining: every line written pixel by pixel would otherwise be as slow as a port. Its address, or 0
const FW_VA 0x600000000000
fn fw_map -> i64 !hw
  f = static FWB
  pa = ld64 f 0
  if eq pa 0
    ret 0
  end
  pt = ld64 f 1
  h = ld64 f 3
  wrmsr 0x277 0x0007040600070106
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
    x = or x 0xb
    x = or x PTE_NX
    w = phys e 8
    st64 w 0 x
  end
  va = add o FW_VA
  ret va
endfn

; the registers of a device at physical address pa, sz bytes: where the kernel reaches them. UEFI firmware puts 64-bit devices far above
; the memory (NVMe and USB on most PCs), where the identity map does not go. They get a place of their own from MMIO_VA on, which
; is in the part of the address space that every program's page tables share with the kernel. At most 16 MiB of each
const MMIO_VA 0x7000000000
static MMIOT 280
; MMIOT words: 0 how many, 1 bytes given out, then physical address and place of each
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
