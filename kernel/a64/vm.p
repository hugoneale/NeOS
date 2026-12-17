; K2: virtual memory on AArch64. 48-bit addresses, 4 KiB granule, four levels, TTBR0 only.
; Boot map (identity): 0 to 1 GiB device memory in 2 MiB blocks (page 0 absent, the null guard), RAM as normal
; write-back memory in 2 MiB blocks except the first 2 MiB of RAM, which is split in 4 KiB pages so the kernel code
; can be read-only + executable (everything else no-execute). `vm_map`/`vm_unmap` add 4 KiB pages anywhere else
; (the heap and the thread stacks live at 0x40_0000_0000 and 0x48_0000_0000, away from the identity map).
; Flags for vm_map keep the x86 meaning: bit 1 writable, bit 63 no-execute.
const PTE_ADDR 0x0000fffffffff000
static VMS 64
; VMS words: 0 L0 table address, 1 top of mapped RAM, 2 mapped pages (vm_map), 3 mmu on

; leaf descriptor bits: attribute index 0 = device, 1 = normal write-back; AF, inner-shareable
fn vm_leaf pa:i64 flags:i64 -> i64
  d = and pa PTE_ADDR
  d = or d 0x707
  w = and flags 2
  if eq w 0
    d = or d 0x80
  end
  nx = shr flags 63
  if ne nx 0
    x = shl 3 53
    d = or d x
  end
  ret d
endfn

; same for device memory (attribute 0, never executable)
fn vm_leaf_dev pa:i64 -> i64
  d = and pa PTE_ADDR
  d = or d 0x403
  x = shl 3 53
  d = or d x
  ret d
endfn

fn vm_leaf_blk_dev pa:i64 -> i64
  d = and pa 0x0000ffffffe00000
  d = or d 0x401
  x = shl 3 53
  d = or d x
  ret d
endfn

fn vm_leaf_blk pa:i64 -> i64
  d = and pa 0x0000ffffffe00000
  d = or d 0x705
  x = shl 3 53
  d = or d x
  ret d
endfn

fn vm_ent t:i64 i:i64 -> i64 !hw
  w = phys t 4096
  r = ld64 w i
  ret r
endfn

fn vm_put t:i64 i:i64 v:i64 !hw
  w = phys t 4096
  st64 w i v
endfn

; the table at level below `ent`, created on demand when create is set; 0 if absent
fn vm_next t:i64 i:i64 create:i64 -> i64 !hw
  e = call vm_ent t i
  v = and e 3
  if eq v 3
    r = and e PTE_ADDR
    ret r
  end
  if ne e 0
    ret 0
  end
  if eq create 0
    ret 0
  end
  nt = call pmm_alloc_zero
  d = or nt 3
  call vm_put t i d
  ret nt
endfn

; address of the L3 table for va (0 when it does not exist and create is 0, or when a block covers va)
fn vm_l3 va:i64 create:i64 -> i64 !hw
  s = static VMS
  l0 = ld64 s 0
  i0 = shr va 39
  i0 = and i0 511
  t1 = call vm_next l0 i0 create
  if eq t1 0
    ret 0
  end
  i1 = shr va 30
  i1 = and i1 511
  t2 = call vm_next t1 i1 create
  if eq t2 0
    ret 0
  end
  i2 = shr va 21
  i2 = and i2 511
  t3 = call vm_next t2 i2 create
  ret t3
endfn

fn vm_flush !hw
  dsb
  tlbi
  dsb
  isb
endfn

; map one 4 KiB page
fn vm_map va:i64 pa:i64 flags:i64 !hw
  t3 = call vm_l3 va 1
  if eq t3 0
    call kpanic 3
  end
  i3 = shr va 12
  i3 = and i3 511
  d = call vm_leaf pa flags
  call vm_put t3 i3 d
  s = static VMS
  n = ld64 s 2
  n = add n 1
  st64 s 2 n
  call vm_flush
endfn

; unmap one 4 KiB page; returns the physical frame it held, or 0
fn vm_unmap va:i64 -> i64 !hw
  t3 = call vm_l3 va 0
  if eq t3 0
    ret 0
  end
  i3 = shr va 12
  i3 = and i3 511
  e = call vm_ent t3 i3
  r = 0
  v = and e 3
  if eq v 3
    r = and e PTE_ADDR
    call vm_put t3 i3 0
    s = static VMS
    n = ld64 s 2
    n = sub n 1
    st64 s 2 n
    call vm_flush
  end
  ret r
endfn

; physical address behind va (blocks and pages), 0 when unmapped
fn vm_translate va:i64 -> i64 !hw
  s = static VMS
  l0 = ld64 s 0
  i0 = shr va 39
  i0 = and i0 511
  e = call vm_ent l0 i0
  v = and e 3
  if ne v 3
    ret 0
  end
  t1 = and e PTE_ADDR
  i1 = shr va 30
  i1 = and i1 511
  e = call vm_ent t1 i1
  v = and e 3
  if eq v 1
    r = and e 0x0000ffffc0000000
    o = and va 0x3fffffff
    r = or r o
    ret r
  end
  if ne v 3
    ret 0
  end
  t2 = and e PTE_ADDR
  i2 = shr va 21
  i2 = and i2 511
  e = call vm_ent t2 i2
  v = and e 3
  if eq v 1
    r = and e 0x0000ffffffe00000
    o = and va 0x1fffff
    r = or r o
    ret r
  end
  if ne v 3
    ret 0
  end
  t3 = and e PTE_ADDR
  i3 = shr va 12
  i3 = and i3 511
  e = call vm_ent t3 i3
  v = and e 3
  if ne v 3
    ret 0
  end
  r = and e PTE_ADDR
  o = and va 4095
  r = or r o
  ret r
endfn

fn vm_top -> i64
  s = static VMS
  r = ld64 s 1
  ret r
endfn

fn vm_init !hw
  s = static VMS
  l0 = call pmm_alloc_zero
  st64 s 0 l0
  l1 = call pmm_alloc_zero
  d = or l1 3
  call vm_put l0 0 d
  ; 0 - 1 GiB: device memory, 2 MiB blocks, first block as pages without page 0
  l2 = call pmm_alloc_zero
  d = or l2 3
  call vm_put l1 0 d
  for i 1 512
    pa = shl i 21
    d = call vm_leaf_blk_dev pa
    call vm_put l2 i d
  end
  l3 = call pmm_alloc_zero
  d = or l3 3
  call vm_put l2 0 d
  for i 1 512
    pa = shl i 12
    d = call vm_leaf_dev pa
    call vm_put l3 i d
  end
  ; RAM
  rb = call fdt_get 1
  rs = call fdt_get 2
  if eq rs 0
    rb = RAM_BASE_DEFAULT
    rs = 0x8000000
  end
  re = add rb rs
  st64 s 1 re
  g0 = shr rb 30
  g1 = add re 0x3fffffff
  g1 = shr g1 30
  for g g0 g1
    ltab = call pmm_alloc_zero
    d = or ltab 3
    call vm_put l1 g d
    for i 0 512
      pa = shl g 30
      o = shl i 21
      pa = add pa o
      if uge pa rb
        if ult pa re
          d = call vm_leaf_blk pa
          call vm_put ltab i d
        end
      end
    end
  end
  ; split the 2 MiB block that holds the kernel image: code read-only and executable, the rest data
  img = shr rb 21
  img = shl img 21
  gi = shr img 30
  gi = and gi 511
  l2i = call vm_ent l1 gi
  l2i = and l2i PTE_ADDR
  ii = shr img 21
  ii = and ii 511
  l3i = call pmm_alloc_zero
  d = or l3i 3
  call vm_put l2i ii d
  ce = codeend
  for i 0 512
    pa = shl i 12
    pa = add pa img
    if uge pa rb
      if ult pa re
        fl = 0x8000000000000002
        if ult pa ce
          fl = 0
        end
        d = call vm_leaf pa fl
        call vm_put l3i i d
      end
    end
  end
  ; registers
  mair = 0xff00
  msr mair_el1 mair
  ips = mrs id_aa64mmfr0_el1
  ips = and ips 15
  if ugt ips 5
    ips = 5
  end
  tcr = shl ips 32
  tcr = or tcr 0x803510
  msr tcr_el1 tcr
  msr ttbr0_el1 l0
  isb
  dsb
  tlbi
  dsb
  isb
  sc = mrs sctlr_el1
  sc = or sc 0x1005
  msr sctlr_el1 sc
  isb
  st64 s 3 1
endfn
