; K3b boot tests: ring 3 processes, system calls, isolation, faults, memory, several CPUs.
fn u_out pid:i64 i:i64 -> i64 !hw
  o = static POUT
  base = mul pid 32
  k = add base i
  r = ld64 o k
  ret r
endfn

fn u_run id:i64 aff:i64 -> i64 !hw
  p = call proc_create id aff
  if lt p 0
    ret -2000
  end
  r = call proc_wait p 600
  ret r
endfn

fn u_tests !hw
  free0 = call pmm_free_count
  ; hello: output through write(), exit status through exit()
  p = call proc_create UI_HELLO 0
  r = call proc_wait p 600
  ok = 0
  if eq r 42
    ok = 1
  end
  call t_begin ok
  call pr_T_UHELLO
  call knl
  w0 = call u_out p 0
  w1 = call u_out p 1
  ok = 0
  if eq w0 0x7266206f6c6c6568
    if eq w1 0x20676e6972206d6f
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_UWRITE
  call knl
  ; a kernel address handed to write() is refused, not followed
  r = call u_run UI_BADPTR 0
  ok = 0
  if eq r E_FAULT
    ok = 1
  end
  call t_begin ok
  call pr_T_UBADPTR
  call knl
  ; ring 3 reading kernel memory, running cli, reading cr3, writing its own code: each is a fault that ends only that process
  p = call proc_create UI_EVIL_READ 0
  r = call proc_wait p 600
  f = call pget p P_FAULT
  ok = 0
  if eq f 14
    ok = 1
  end
  call t_begin ok
  call pr_T_UREAD
  call knl
  p = call proc_create UI_EVIL_CLI 0
  r = call proc_wait p 600
  f = call pget p P_FAULT
  ok = 0
  if eq f 13
    ok = 1
  end
  call t_begin ok
  call pr_T_UCLI
  call knl
  p = call proc_create UI_EVIL_CR3 0
  r = call proc_wait p 600
  f = call pget p P_FAULT
  ok = 0
  if eq f 13
    ok = 1
  end
  call t_begin ok
  call pr_T_UCR3
  call knl
  p = call proc_create UI_EVIL_WCODE 0
  r = call proc_wait p 600
  f = call pget p P_FAULT
  ok = 0
  if eq f 14
    ok = 1
  end
  call t_begin ok
  call pr_T_UWCODE
  call knl
  ; two copies of one program, same virtual addresses, different data
  p1 = call proc_create UI_ISO -1
  p2 = call proc_create UI_ISO -1
  r1 = call proc_wait p1 600
  r2 = call proc_wait p2 600
  e1 = mul p1 7
  e1 = add e1 3
  e2 = mul p2 7
  e2 = add e2 3
  ok = 0
  if eq r1 e1
    if eq r2 e2
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_UISO
  call knl
  ; mmap, then fill and check 32 KiB
  r = call u_run UI_MEM 0
  ok = 0
  if eq r 0
    ok = 1
  end
  call t_begin ok
  call pr_T_UMEM
  call knl
  ; sleep for 8 ticks from ring 3
  r = call u_run UI_NAP 0
  ok = 0
  if uge r 8
    if ule r 12
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_UNAP
  call knl
  ; four CPU-bound processes at once, free to run anywhere
  n = call ncpu
  a0 = call proc_create UI_SPIN -1
  a1 = call proc_create UI_SPIN -1
  a2 = call proc_create UI_SPIN -1
  a3 = call proc_create UI_SPIN -1
  m0 = call proc_wait a0 800
  m1 = call proc_wait a1 800
  m2 = call proc_wait a2 800
  m3 = call proc_wait a3 800
  mask = or m0 m1
  mask = or mask m2
  mask = or mask m3
  pc = 0
  for b 0 8
    x = shr mask b
    x = and x 1
    pc = add pc x
  end
  ok = 0
  if ugt m0 0
    if ugt m1 0
      if ugt m2 0
        if ugt m3 0
          ok = 1
        end
      end
    end
  end
  if ugt n 1
    if ult pc 2
      ok = 0
    end
  end
  call t_begin ok
  call pr_T_USMP
  call putc 32
  call kdec pc
  call knl
  ; every process page and page table is back
  ; a dead thread is reaped when the CPU it died on next switches, so give it a moment
  free1 = call pmm_free_count
  lo = sub free0 4
  for i 0 100
    if ult free1 lo
      call sched_sleep 2
      free1 = call pmm_free_count
    end
  end
  ; (up to four frames may be page tables for kernel stack slots that were used for the first time: those stay)
  ok = 0
  if uge free1 lo
    ok = 1
  end
  call t_begin ok
  call pr_T_UFREE
  call knl
endfn
