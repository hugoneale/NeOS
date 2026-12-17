; K3b: user processes, system calls and faults. A process is an address space (its own PML4: entry 0 is the shared
; kernel mapping, supervisor-only; the user image, data, stack and mmap pages live under entry 1, from 0x80_0000_0000)
; and one thread that runs in ring 3 with its own kernel stack. The image is a flat `target user` program built by `pc`
; (header: NUSR, version, code bytes, data bytes, code base, data base; entry = base + 32).
;
; System calls are `int 0x80` (DPL 3 gate, runs on the per-CPU interrupt stack like every other entry, so a call never
; blocks inside the kernel: sleep and yield save the caller with its result already in rax and switch). Registers as in
; Linux: rax = number, rdi rsi rdx r10 r8 r9 = arguments, result in rax.
;   0 exit(code)         1 write(fd, ptr, len)     2 yield()          3 sleep(ticks)
;   4 getpid()           5 getcpu()                6 ticks()          7 mmap(pages) -> address
; Anything a user pointer names is translated through the caller's page tables and must be user-accessible.
; A fault in ring 3 (page fault, general protection, ...) ends that process with an exit status and a log line; the
; kernel and every other process keep running.
const MAXPROC 16
const PSTRIDE 16
const P_USED 0
const P_PML4 1
const P_EXIT 2
const P_STATE 3
const P_FAULT 4
const P_OUTN 5
const P_MMAP 6
const P_MAP 7
const P_TID 8
const PS_FREE 0
const PS_RUN 1
const PS_DONE 2
const SYS_EXIT 0
const SYS_WRITE 1
const SYS_YIELD 2
const SYS_SLEEP 3
const SYS_GETPID 4
const SYS_GETCPU 5
const SYS_TICKS 6
const SYS_MMAP 7
const E_FAULT -14
const E_NOSYS -38
const E_NOMEM -12
const E_INVAL -22
const U_ENTRY_OFF 32
const U_STACK_TOP 0x8040000000
const U_STACK_PAGES 16
const U_MMAP_BASE 0x8020000000
const U_MMAP_MAX 64
static PROC 2048
static POUT 4096
static UTMP 8192

fn pget p:i64 f:i64 -> i64
  b = static PROC
  i = mul p PSTRIDE
  i = add i f
  r = ld64 b i
  ret r
endfn

fn pset p:i64 f:i64 x:i64
  b = static PROC
  i = mul p PSTRIDE
  i = add i f
  st64 b i x
endfn

fn proc_cr3 p:i64 -> i64
  r = call pget p P_PML4
  ret r
endfn

fn frame_zero pa:i64 !hw
  w = phys pa 4096
  for i 0 512
    st64 w i 0
  end
endfn

; a zeroed frame mapped into root at va; copies the bytes of image page pg (if src is set) from UTMP
fn proc_page root:i64 va:i64 flags:i64 src:i64 pg:i64 !hw
  pa = call pmm_alloc
  if eq pa 0
    ret
  end
  call frame_zero pa
  if ne src 0
    t = static UTMP
    w = phys pa 4096
    base = shl pg 9
    for i 0 512
      k = add base i
      v = ld64 t k
      st64 w i v
    end
  end
  call as_map root va pa flags
endfn

; start a process from user image `id` on CPU aff (-1 = any); returns its pid (1..15) or a negative error
fn proc_create id:i64 aff:i64 -> i64 !hw
  f = call irq_save
  pid = -1
  for p 1 MAXPROC
    u = call pget p P_USED
    if eq u 0
      if lt pid 0
        pid = p
      end
    end
  end
  r = pid
  if ge pid 0
    t = static UTMP
    for i 0 1024
      st64 t i 0
    end
    n = call uimg_load id t
    m = ld32 t 0
    if ne m 0x5253554e
      r = E_INVAL
    end
    if ge r 0
      csz = ld32 t 2
      dsz = ld32 t 3
      cb = ld64 t 2
      ncode = add csz 4095
      ncode = shr ncode 12
      ndata = add dsz 4095
      ndata = shr ndata 12
      root = call pt_new
      kr = call vm_kernel_cr3
      k0 = call pt_get kr 0
      call pt_set root 0 k0
      for i 0 ncode
        va = shl i 12
        va = add va cb
        call proc_page root va 4 1 i
      end
      db = ld64 t 3
      for i 0 ndata
        va = shl i 12
        va = add va db
        call proc_page root va 0x8000000000000006 0 0
      end
      sb = sub U_STACK_TOP 65536
      for i 0 U_STACK_PAGES
        va = shl i 12
        va = add va sb
        call proc_page root va 0x8000000000000006 0 0
      end
      call pset pid P_USED 1
      call pset pid P_PML4 root
      call pset pid P_STATE PS_RUN
      call pset pid P_EXIT 0
      call pset pid P_FAULT 0
      call pset pid P_OUTN 0
      call pset pid P_MMAP U_MMAP_BASE
      call pset pid P_MAP 0
      usp = sub U_STACK_TOP 16
      entry = add cb U_ENTRY_OFF
      th = call thread_make entry 0 2 aff usp
      if lt th 0
        call as_free root
        call pset pid P_USED 0
        r = E_NOMEM
      else
        call tset th T_PROC pid
        call pset pid P_TID th
        call thread_start th
      end
    end
  end
  call irq_restore f
  ret r
endfn

; the last thread of a process is gone: give its address space back
fn proc_thread_gone pid:i64 !hw
  root = call pget pid P_PML4
  if ne root 0
    call as_free root
  end
  call pset pid P_PML4 0
  call pset pid P_USED 0
endfn

; wait (sleeping) until the process has ended; returns its exit status, or -1000 after `ticks`
fn proc_wait pid:i64 ticks:i64 -> i64 !hw
  t0 = call ticks_now
  lim = add t0 ticks
  r = -1000
  loop
    s = call pget pid P_STATE
    if eq s PS_DONE
      r = call pget pid P_EXIT
      break
    end
    now = call ticks_now
    if ugt now lim
      break
    end
    call sched_sleep 1
  end
  ret r
endfn

fn proc_end pid:i64 code:i64 fa:i64 !hw
  call pset pid P_EXIT code
  call pset pid P_STATE PS_DONE
  t = call cur_tid
  call tset t T_STATE S_DEAD
  call sched_switch fa
endfn

fn uproc_fault vec:i64 fa:i64 !hw
  t = call cur_tid
  pid = call tget t T_PROC
  f = phys fa 168
  call pr_UFAULT
  call kdec pid
  call putc 32
  call pr_VEC
  call khex vec 2
  call putc 32
  call pr_RIP
  rip = ld64 f F_RIP
  call khex rip 16
  call putc 32
  call pr_CR2
  call pr_EQ
  x = cr2
  call khex x 16
  call knl
  call pset pid P_FAULT vec
  e = sub 0 vec
  e = sub e 1000
  call proc_end pid e fa
endfn

; copy up to 256 bytes from user memory to the console (and into the process's output buffer); returns the count or E_FAULT
fn sys_write pid:i64 ptr:i64 len:i64 -> i64 !hw
  if ugt len 256
    ret E_INVAL
  end
  root = call pget pid P_PML4
  o = static POUT
  base = mul pid 256
  n = call pget pid P_OUTN
  for i 0 len
    va = add ptr i
    pa = call as_user_pa root va
    if eq pa 0
      ret E_FAULT
    end
    w = phys pa 1
    c = ld8 w 0
    call putc c
    if ult n 256
      k = add base n
      st8 o k c
      n = add n 1
    end
  end
  call pset pid P_OUTN n
  ret len
endfn

fn sys_mmap pid:i64 npages:i64 -> i64 !hw
  if eq npages 0
    ret E_INVAL
  end
  have = call pget pid P_MAP
  tot = add have npages
  if ugt tot U_MMAP_MAX
    ret E_NOMEM
  end
  root = call pget pid P_PML4
  va = call pget pid P_MMAP
  r = va
  for i 0 npages
    a = shl i 12
    a = add a va
    call proc_page root a 0x8000000000000006 0 0
  end
  nv = shl npages 12
  nv = add nv va
  call pset pid P_MMAP nv
  call pset pid P_MAP tot
  ret r
endfn

fn syscall_dispatch fa:i64 !hw
  f = phys fa 168
  cs = ld64 f F_CS
  cs = and cs 3
  if ne cs 3
    ret
  end
  t = call cur_tid
  pid = call tget t T_PROC
  nr = ld64 f 14
  a1 = ld64 f 8
  a2 = ld64 f 9
  a3 = ld64 f 12
  r = E_NOSYS
  sw = 0
  if eq nr SYS_EXIT
    call proc_end pid a1 fa
    ret
  end
  if eq nr SYS_WRITE
    r = E_INVAL
    if eq a1 1
      r = call sys_write pid a2 a3
    end
  end
  if eq nr SYS_YIELD
    r = 0
    sw = 1
  end
  if eq nr SYS_SLEEP
    r = 0
    sw = 1
    tk = call ticks_now
    w = add tk a1
    call tset t T_WAKE w
    call tset t T_STATE S_SLEEP
  end
  if eq nr SYS_GETPID
    r = pid
  end
  if eq nr SYS_GETCPU
    r = call cpu_id
  end
  if eq nr SYS_TICKS
    r = call ticks_now
  end
  if eq nr SYS_MMAP
    r = call sys_mmap pid a1
  end
  st64 f 14 r
  if ne sw 0
    call sched_switch fa
  end
endfn
