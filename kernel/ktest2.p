static HTP 512
static HTS 512
; K2 boot tests: frame allocator, paging above 4 GiB, virtual mappings, heap.
fn check_pattern w:buf n:i64 seed:i64 -> i64
  ok = 1
  for i 0 n
    x = mul i 2654435761
    x = add x seed
    x = and x 0xffffffff
    y = ld64 w i
    if ne y x
      ok = 0
    end
  end
  ret ok
endfn

fn fill_pattern w:buf n:i64 seed:i64
  for i 0 n
    x = mul i 2654435761
    x = add x seed
    x = and x 0xffffffff
    st64 w i x
  end
endfn

fn k2_tests !hw
  call pmm_init
  call pr_MEMFREE
  fr = call pmm_free_count
  call kdec fr
  call knl
  call pr_MEMTOP
  top = call pmm_top
  tm = shr top 8
  call kdec tm
  call knl
  call vm_init
  call heap_init
  call pr_PAGING
  vt = call vm_top
  vt = shr vt 20
  call kdec vt
  call knl
  ; frame allocator accounting
  f0 = call pmm_free_count
  a = call pmm_alloc
  b = call pmm_alloc
  f1 = call pmm_free_count
  ok = 1
  if eq a 0
    ok = 0
  end
  if eq a b
    ok = 0
  end
  d = sub f0 f1
  if ne d 2
    ok = 0
  end
  call pmm_free a
  call pmm_free b
  f2 = call pmm_free_count
  if ne f2 f0
    ok = 0
  end
  call t_begin ok
  call pr_T_PMM
  call knl
  ; the budget (kernel/budget.p): a reserve only the system may cut into, a ceiling for a class, and what is taken comes back
  ok = 1
  rs = call bud_reserve
  if ult rs 4096
    ok = 0
  end
  fr = call pmm_free_count
  ; more than is free without the reserve: refused, for a program and for AI, and not for the system
  big = sub fr rs
  big = add big 1
  r = call bud_fits BUD_PROG big
  if ne r BUD_LOW
    ok = 0
  end
  r = call bud_may BUD_PROG big
  if ne r 0
    ok = 0
  end
  r = call bud_asked
  if ne r big
    ok = 0
  end
  call bud_asked_clear
  r = call bud_fits BUD_SYS big
  if ne r BUD_OK
    ok = 0
  end
  r = call bud_fits BUD_PROG 16
  if ne r BUD_OK
    ok = 0
  end
  ; a class with a ceiling of 100 frames: 60 fit, 60 more do not, and after giving 60 back they do
  was = call bud_ceiling BUD_AI
  call bud_limit BUD_AI 100
  r = call bud_take BUD_AI 60
  if ne r BUD_OK
    ok = 0
  end
  r = call bud_take BUD_AI 60
  if ne r BUD_OVER
    ok = 0
  end
  r = call bud_room BUD_AI
  if ne r 40
    ok = 0
  end
  call bud_give BUD_AI 60
  r = call bud_take BUD_AI 60
  if ne r BUD_OK
    ok = 0
  end
  call bud_give BUD_AI 60
  r = call bud_used BUD_AI
  if ne r 0
    ok = 0
  end
  call bud_limit BUD_AI was
  ; a card's memory is a pool of its own: none until a driver names it
  r = call bud_fits BUD_CARD 1
  if ne r BUD_OVER
    ok = 0
  end
  call bud_card_set 1024
  r = call bud_take BUD_CARD 1000
  if ne r BUD_OK
    ok = 0
  end
  r = call bud_fits BUD_CARD 100
  if ne r BUD_OVER
    ok = 0
  end
  call bud_give BUD_CARD 1000
  call bud_card_set 0
  ; calm with this much free
  r = call bud_level
  if ne r 0
    ok = 0
  end
  call t_begin ok
  call pr_T_BUD
  call knl
  ; low frames
  pa = call pmm_alloc_low
  ok = 0
  if ne pa 0
    if ult pa 0x100000000
      ok = 1
    end
    call pmm_free pa
  end
  call t_begin ok
  call pr_T_PMMLOW
  call knl
  ; a frame above 4 GiB, written and read back through the identity map
  ok = 1
  skip = 1
  if ugt top 1048576
    skip = 0
    pa = call pmm_alloc_high
    if eq pa 0
      ok = 0
    else
      if ult pa 0x100000000
        ok = 0
      end
      w = phys pa 4096
      call fill_pattern w 512 7
      pb = call pmm_alloc_high
      wb = phys pb 4096
      call fill_pattern wb 512 99
      r1 = call check_pattern w 512 7
      r2 = call check_pattern wb 512 99
      if eq r1 0
        ok = 0
      end
      if eq r2 0
        ok = 0
      end
      call pmm_free pa
      call pmm_free pb
    end
  end
  call t_begin ok
  call pr_T_HIGH
  if ne skip 0
    call putc 32
    call pr_SKIPHIGH
  end
  call knl
  ; map a frame at a virtual address that is not its physical address, check both views see the same memory
  pa = call pmm_alloc
  va = 0x4100000000
  call vm_map va pa 0x8000000000000002
  wv = phys va 4096
  wp = phys pa 4096
  call fill_pattern wv 512 1234
  ok = call check_pattern wp 512 1234
  t = call vm_translate va
  if ne t pa
    ok = 0
  end
  call t_begin ok
  call pr_T_VM
  call knl
  u = call vm_unmap va
  t = call vm_translate va
  ok = 1
  if ne u pa
    ok = 0
  end
  if ne t 0
    ok = 0
  end
  call pmm_free pa
  call t_begin ok
  call pr_T_VMUNMAP
  call knl
  ; guards
  t0 = call vm_translate 0
  t1 = call vm_translate 0x100000
  ok = 1
  if ne t0 0
    ok = 0
  end
  if ne t1 0x100000
    ok = 0
  end
  call t_begin ok
  call pr_T_GUARD
  call knl
  call k2_heap_tests
endfn

fn k2_heap_tests !hw
  fb = call pmm_free_count
  ok = 1
  ; 64 blocks of mixed sizes, each filled with its own pattern
  ps = static HTP
  sz = static HTS
  for i 0 64
    n = mul i 29
    n = add n 8
    p = call kmalloc n
    st64 ps i p
    st64 sz i n
    w = phys p n
    for j 0 n
      x = add i j
      st8 w j x
    end
  end
  ; free the odd ones, allocate again, nothing already live may change
  for i 0 64
    t = and i 1
    if ne t 0
      p = ld64 ps i
      call kfree p
    end
  end
  for i 0 32
    n = mul i 41
    n = add n 20
    p = call kmalloc n
    k = mul i 2
    k = add k 1
    st64 ps k p
    st64 sz k n
    w = phys p n
    for j 0 n
      x = add k j
      st8 w j x
    end
  end
  for i 0 64
    p = ld64 ps i
    n = ld64 sz i
    w = phys p n
    for j 0 n
      x = add i j
      x = and x 255
      y = ld8 w j
      if ne y x
        ok = 0
      end
    end
  end
  for i 0 64
    p = ld64 ps i
    call kfree p
  end
  call t_begin ok
  call pr_T_HEAP
  call knl
  ; large blocks
  ok = 1
  big = call kmalloc 20000
  w = phys big 20000
  for j 0 20000
    x = and j 255
    st8 w j x
  end
  for j 0 20000
    x = and j 255
    y = ld8 w j
    if ne y x
      ok = 0
    end
  end
  call kfree big
  va = sub big 16
  tr = call vm_translate va
  if ne tr 0
    ok = 0
  end
  call t_begin ok
  call pr_T_HEAPBIG
  call knl
  live = call heap_live
  ok = 1
  if ne live 0
    ok = 0
  end
  call t_begin ok
  call pr_T_HEAPLEAK
  call knl
  ; the processor's random source: 64 draws that differ from their neighbours, or nothing at all when there is none
  n0 = 0
  rep = 0
  last = 0
  for i 0 64
    r = call hw_random
    if eq r 0
      n0 = add n0 1
    else
      if eq r last
        rep = add rep 1
      end
    end
    last = r
  end
  f = cpuid 1 2
  f = shr f 30
  f = and f 1
  want = 64
  if ne f 0
    want = 0
  end
  ok = 1
  if ne n0 want
    ok = 0
  end
  if ne rep 0
    ok = 0
  end
  call t_begin ok
  call pr_T_HWRNG
  if ne f 0
    call pr_HWRYES
  else
    call pr_HWRNO
  end
  call knl
endfn

; faults on purpose, selected from the kernel command line by the boot tests
fn k2_forced !hw
  p = 0x6c6e3d63696e6170
  x = call cmd_has p 8
  if ne x 0
    w = phys 0 8
    y = ld64 w 0
  end
  p = 0x70773d63696e6170
  x = call cmd_has p 8
  if ne x 0
    w = phys 0x100000 8
    st64 w 0 1
  end
  p = 0x66643d63696e6170
  x = call cmd_has p 8
  if ne x 0
    a = call kmalloc 100
    call kfree a
    call kfree a
  end
endfn
