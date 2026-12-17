; AArch64 boot tests: platform, exceptions, timer, memory, heap. (Scheduler, capability and IPC tests are the
; architecture-independent kernel/ktest3.p, unchanged.)
static HTP 512
static HTS 512
static TS 16
static ATM 64
; TS words: 0 failures, 1 tests run

fn t_begin ok:i64 !hw
  t = static TS
  n = ld64 t 1
  n = add n 1
  st64 t 1 n
  if ne ok 0
    call pr_KOK
  else
    f = ld64 t 0
    f = add f 1
    st64 t 0 f
    call pr_KFAIL
  end
endfn

fn wait_ticks n:i64 !hw
  t0 = call ticks_now
  lim = add t0 n
  loop
    now = call ticks_now
    if uge now lim
      break
    end
    sti
    hlt
  end
endfn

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

fn k1_tests !hw
  e = call cur_el
  ok = 0
  if eq e 1
    ok = 1
  end
  call t_begin ok
  call pr_T_EL
  call knl
  rb = call fdt_get 1
  rs = call fdt_get 2
  ok = 0
  if eq rb 0x40000000
    if uge rs 0x4000000
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_FDT
  call putc 32
  call pr_MEMBASE
  call khex rb 8
  call pr_MEMSIZE
  ms = shr rs 20
  call kdec ms
  call knl
  ; a synchronous exception is taken and returned from (svc before the scheduler runs does nothing)
  s0 = call svc_count
  svc
  s1 = call svc_count
  d = sub s1 s0
  ok = 0
  if eq d 1
    ok = 1
  end
  call t_begin ok
  call pr_T_SVC
  call knl
  ; generic timer interrupts through the GIC
  call gic_init
  call timer_start 100
  call pr_TIMER
  f = call timer_freq
  call kdec f
  call knl
  sti
  call wait_ticks 5
  t = call ticks_now
  ok = 0
  if uge t 5
    ok = 1
  end
  call t_begin ok
  call pr_T_TICK
  call knl
endfn

fn k2_tests !hw
  call pr_MEMFREE
  fr = call pmm_free_count
  call kdec fr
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
  call k2_vm_tests
  call k2_atomic_test
  call k2_heap_tests
endfn

fn k2_vm_tests !hw
  ; map a frame at a virtual address that is not its physical address; both views see the same memory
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
  ; guards: page 0 absent, the code page is mapped
  t0 = call vm_translate 0
  c0 = fnaddr main
  t1 = call vm_translate c0
  ok = 1
  if ne t0 0
    ok = 0
  end
  if ne t1 c0
    ok = 0
  end
  call t_begin ok
  call pr_T_GUARD
  call knl
endfn

fn k2_atomic_test !hw
  ; atomics need normal memory: the mmu is on and statics are cacheable
  m = static ATM
  st64 m 0 5
  x = aadd m 0 3
  y = aload m 0
  z = acas m 0 8 100
  w = aload m 0
  ok = 1
  if ne x 5
    ok = 0
  end
  if ne y 8
    ok = 0
  end
  if ne z 8
    ok = 0
  end
  if ne w 100
    ok = 0
  end
  call t_begin ok
  call pr_T_ATOMIC
  call knl
endfn

fn fill_bytes p:i64 n:i64 seed:i64 !hw
  w = phys p n
  for j 0 n
    x = add seed j
    st8 w j x
  end
endfn

fn check_bytes p:i64 n:i64 seed:i64 -> i64 !hw
  w = phys p n
  ok = 1
  for j 0 n
    x = add seed j
    x = and x 255
    y = ld8 w j
    if ne y x
      ok = 0
    end
  end
  ret ok
endfn

fn k2_heap_tests !hw
  ok = 1
  ps = static HTP
  sz = static HTS
  ; 64 blocks of mixed sizes, each filled with its own pattern
  for i 0 64
    n = mul i 29
    n = add n 8
    p = call kmalloc n
    st64 ps i p
    st64 sz i n
    call fill_bytes p n i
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
    call fill_bytes p n k
  end
  for i 0 64
    p = ld64 ps i
    n = ld64 sz i
    r = call check_bytes p n i
    if eq r 0
      ok = 0
    end
  end
  for i 0 64
    p = ld64 ps i
    call kfree p
  end
  call t_begin ok
  call pr_T_HEAP
  call knl
  call k2_heap_big
endfn

fn k2_heap_big !hw
  ok = 1
  big = call kmalloc 20000
  call fill_bytes big 20000 0
  r = call check_bytes big 20000 0
  if eq r 0
    ok = 0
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
endfn
