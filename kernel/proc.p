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
; 8 and up: windows, events, files (kernel/usrv.p), messages between programs (kernel/umsg.p)
; Anything a user pointer names is translated through the caller's page tables and must be user-accessible.
; A fault in ring 3 (page fault, general protection, ...) ends that process with an exit status and a log line; the
; kernel and every other process keep running.
const MAXPROC 32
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
; asked to end by another process or the shell: the exit status it is to get
const P_KILL 9
; its output goes to the Terminal that started it, not to the console
const P_TERM 10
; counts the processes that had this pid, so that nobody mistakes a new one for the old
const P_GEN 11
; the last system call it made
const P_NR 12
; pages it was started with; sys_mmap adds what lies above U_MMAP_BASE
const P_PAGES 13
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
; more of the program's own data: a program that names less data than its code uses (tools/bigprog.py) asks for the rest when it needs it
const SYS_ROOM 4096
const U_ROOM_MAX 256
const E_FAULT -14
const E_NOSYS -38
const E_NOMEM -12
const E_INVAL -22
; from usrv_call only: never reaches a program
const E_WAIT -4096
const U_ENTRY_OFF 32
const U_BASE 0x8000000000
const U_DATA_MAX 134217728
const U_STACK_TOP 0x8040000000
const U_STACK_PAGES 16
; what the stack of a program can grow to when it asks (sys_room)
const U_STACK_MOST 0x400000
const U_MMAP_BASE 0x8020000000
const U_MMAP_MAX 64
static PROC 4096
static PRND 16

; Where a program's stack and its memory from mmap lie is different at every start: each is moved down or up by a random number of
; pages, 0 to 16383 (64 MiB, 14 bits). A fault in a program that lets a stranger write to a chosen address is then of little use,
; because they cannot know where the stack and the data are. The program's code and its first data are not moved yet: the compiler
; makes code for one fixed address (docs/SECURITY.md).
const U_RAND_MASK 16383
fn proc_rand -> i64 !hw
  b = static PRND
  a = addr b
  call rng_bytes a 8
  r = ld64 b 0
  r = and r U_RAND_MASK
  r = shl r 12
  ret r
endfn
static POUT 8192
static UIMG 4194304
; what the processor held when a process faulted: 32 words for each pid. 0 to 20 as in the interrupt frame, then CR2 and the time in ticks
const UC_CR2 21
const UC_AT 22
const UC_NR 23
static UCRASH 8192
static PGEN 8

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

; a zeroed frame mapped into root at va; copies page pg of the image at address src (0: none). 1 when it worked
fn proc_page root:i64 va:i64 flags:i64 src:i64 pg:i64 -> i64 !hw
  ; not out of the system's reserve (kernel/budget.p). What can do without its memory gives it up before a program is refused
  ok = call bud_may BUD_PROG 1
  if eq ok 0
    x = call bud_reclaim 256
    ok = call bud_may BUD_PROG 1
    if eq ok 0
      ret 0
    end
  end
  pa = call pmm_alloc
  if eq pa 0
    ret 0
  end
  call frame_zero pa
  if ne src 0
    o = shl pg 12
    o = add o src
    t = phys o 4096
    w = phys pa 4096
    for i 0 512
      v = ld64 t i
      st64 w i v
    end
  end
  call as_map root va pa flags
  ret 1
endfn

; is the image of n bytes in UIMG one that may run? The header names the addresses the program wants, and a program read from a drive
; can say anything: outside its own part of the address space it could map pages into the kernel's
fn uimg_ok n:i64 -> i64
  t = static UIMG
  if ult n 40
    ret 0
  end
  m = ld32 t 0
  if ne m 0x5253554e
    ret 0
  end
  csz = ld32 t 2
  dsz = ld32 t 3
  cb = ld64 t 2
  db = ld64 t 3
  if ugt csz n
    ret 0
  end
  if ult csz 40
    ret 0
  end
  if ne cb U_BASE
    ret 0
  end
  if ugt dsz U_DATA_MAX
    ret 0
  end
  x = and db 4095
  if ne x 0
    ret 0
  end
  e = add cb csz
  if ult db e
    ret 0
  end
  if ugt db U_MMAP_BASE
    ret 0
  end
  e = add db dsz
  if ugt e U_MMAP_BASE
    ret 0
  end
  ret 1
endfn

; how many pages the program in UIMG starts with: code, data, the first of its stack, and what its page tables take
fn uimg_pages -> i64
  t = static UIMG
  c = ld32 t 2
  d = ld32 t 3
  c = add c 4095
  c = shr c 12
  d = add d 4095
  d = shr d 12
  n = add c d
  x = shr n 9
  n = add n x
  n = add n U_STACK_PAGES
  n = add n 24
  ret n
endfn

; start a process from the image of n bytes in UIMG, on CPU aff (-1 = any); returns its pid (1..31) or a negative error
fn proc_create_img n:i64 aff:i64 -> i64 !hw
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
    ok = call uimg_ok n
    if eq ok 0
      r = E_INVAL
    end
    ; all of its memory or none: a program that does not fit is told so before a page is taken
    if ge r 0
      z = call uimg_pages
      ok = call bud_may BUD_PROG z
      if eq ok 0
        x = call bud_reclaim z
        ok = call bud_may BUD_PROG z
        if eq ok 0
          r = E_NOMEM
        end
      end
    end
    if ge r 0
      t = static UIMG
      src = addr t
      ; the last page is copied whole: no bytes of an earlier program in it
      z = add n 4095
      z = and z -4096
      for i n z
        st8 t i 0
      end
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
      ok = 1
      for i 0 ncode
        va = shl i 12
        va = add va cb
        g = call proc_page root va 4 src i
        ok = and ok g
      end
      db = ld64 t 3
      for i 0 ndata
        va = shl i 12
        va = add va db
        g = call proc_page root va 0x8000000000000006 0 0
        ok = and ok g
      end
      stop = call proc_rand
      stop = sub U_STACK_TOP stop
      sb = sub stop 65536
      for i 0 U_STACK_PAGES
        va = shl i 12
        va = add va sb
        g = call proc_page root va 0x8000000000000006 0 0
        ok = and ok g
      end
      for i 1 PSTRIDE
        call pset pid i 0
      end
      call box_reset pid
      gn = static PGEN
      g = ld64 gn 0
      g = add g 1
      st64 gn 0 g
      call pset pid P_GEN g
      call pset pid P_USED 1
      pg = add ncode ndata
      pg = add pg U_STACK_PAGES
      call pset pid P_PAGES pg
      call pset pid P_PML4 root
      call pset pid P_STATE PS_RUN
      mb = call proc_rand
      mb = add mb U_MMAP_BASE
      call pset pid P_MMAP mb
      usp = sub stop 16
      entry = add cb U_ENTRY_OFF
      th = -1
      if ne ok 0
        th = call thread_make entry 0 2 aff usp
      end
      if lt th 0
        call as_free root
        call pset pid P_USED 0
        r = E_NOMEM
      else
        call tset th T_PROC pid
        call pset pid P_TID th
        call usrv_reset pid
        call kv_proc 1 pid 0
        call thread_start th
      end
    end
  end
  call irq_restore f
  ret r
endfn

; the same for user image `id` built into the kernel (kernel/gen_user.py)
fn proc_create id:i64 aff:i64 -> i64 !hw
  f = call irq_save
  t = static UIMG
  for i 0 1024
    st64 t i 0
  end
  n = call uimg_load id t
  r = call proc_create_img n aff
  call irq_restore f
  ret r
endfn

; end a process from outside. One that runs on another CPU just now ends at that CPU's next tick
fn proc_kill pid:i64 code:i64 !hw
  f = call irq_save
  u = call pget pid P_USED
  s = call pget pid P_STATE
  if ne u 0
    if eq s PS_RUN
      t = call pget pid P_TID
      b = call t_busy t
      if ne b 0
        call pset pid P_KILL code
      else
        call kv_proc 2 pid code
        call pset pid P_EXIT code
        call pset pid P_STATE PS_DONE
        call umsg_end pid
        call lb_end pid
        call tset t T_STATE S_DEAD
      end
    end
  end
  call irq_restore f
endfn

; send a sleeping process to an address it does not have, so that it dies of a real fault: how the Terminal's `crash` and the tests
; see what happens then. 1 when it was asleep
fn proc_break pid:i64 -> i64 !hw
  f = call irq_save
  r = 0
  s = call pget pid P_STATE
  if eq s PS_RUN
    t = call pget pid P_TID
    b = call t_busy t
    st = call tget t T_STATE
    if eq b 0
      if eq st S_BLOCKED
        call tset t F_RIP 0x1000
        call sched_wake t
        r = 1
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
  call kv_proc 2 pid code
  call pset pid P_EXIT code
  call pset pid P_STATE PS_DONE
  call umsg_end pid
  call lb_end pid
  t = call cur_tid
  call tset t T_STATE S_DEAD
  call sched_switch fa
endfn

fn uproc_fault vec:i64 fa:i64 !hw
  t = call cur_tid
  pid = call tget t T_PROC
  f = phys fa 168
  ; a guest's fault is its host's to deal with (kernel/box.p)
  g = call pget pid P_BOX
  if ne g 0
    x = cr2
    ok = call box_back pid BOX_FAULT vec x f
    if ne ok 0
      ret
    end
  end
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
  c = static UCRASH
  o = shl pid 5
  for i 0 21
    v = ld64 f i
    j = add o i
    st64 c j v
  end
  j = add o UC_CR2
  st64 c j x
  j = add o UC_AT
  v = call ticks_now
  st64 c j v
  j = add o UC_NR
  v = call pget pid P_NR
  st64 c j v
  e = sub 0 vec
  e = sub e 1000
  call proc_end pid e fa
endfn

; ---- the one check on "memory at va, n bytes" that a program hands to the kernel (docs/SECURITY.md)
; Every system call that takes such a pair goes through ucopy_in or ucopy_out (kernel/usrv.p), and both ask here first. A range passes
; when all of it lies in the half of the address space that belongs to programs: not below the first program address, not at or past the
; top of that half, not so long that the end wraps round to the start, and not longer than any call has a use for. What lies in the
; range is then looked up page by page in the program's own page tables, where a page counts only when the program itself may use it.
const U_TOP 0x800000000000
const U_COPY_MAX 131072
fn urange va:i64 n:i64 -> i64
  if ult va U_BASE
    ret 0
  end
  if uge va U_TOP
    ret 0
  end
  if ugt n U_COPY_MAX
    ret 0
  end
  e = add va n
  if ugt e U_TOP
    ret 0
  end
  ret 1
endfn

static PWRB 256

; copy up to 256 bytes from user memory to the console (and into the process's output buffer); returns the count or E_FAULT
fn sys_write pid:i64 ptr:i64 len:i64 -> i64 !hw
  if ugt len 256
    ret E_INVAL
  end
  ; all of it first, so that a bad range writes nothing (the buffer is the kernel's, under the kernel lock like every system call)
  w = static PWRB
  o = static POUT
  base = mul pid 256
  n = call pget pid P_OUTN
  tm = call pget pid P_TERM
  r = call ucopy_in pid ptr w len
  if lt r 0
    ret r
  end
  for i 0 len
    c = ld8 w i
    if ult n 256
      k = add base n
      st8 o k c
      n = add n 1
    end
  end
  call pset pid P_OUTN n
  if eq tm 0
    for i 0 len
      c = ld8 w i
      call putc c
    end
  else
    for i 0 len
      c = ld8 w i
      call uout_put pid c
    end
  end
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
    g = call proc_page root a 0x8000000000000006 0 0
    if eq g 0
      r = E_NOMEM
    end
  end
  nv = shl npages 12
  nv = add nv va
  call pset pid P_MMAP nv
  call pset pid P_MAP tot
  ret r
endfn

; zeroed pages from the address in a program's own data on up to the 16 bytes at last, where its code expects its later data: below the
; pages from mmap, never over a page that is there. U_ROOM_MAX of them at a time. How many are still missing (then it asks again), or a
; negative error; what was mapped before memory ran out stays. With them its stack grows, from the page sp is in down to U_STACK_MOST
fn sys_room pid:i64 first:i64 last:i64 sp:i64 -> i64 !hw
  if ult first U_BASE
    ret E_INVAL
  end
  if ult last first
    ret E_INVAL
  end
  if ugt last U_MMAP_BASE
    ret E_INVAL
  end
  va = and first -4096
  n = sub last va
  n = add n 4111
  n = shr n 12
  ; no more in all than a program may name in its heading
  if ugt n 32768
    ret E_NOMEM
  end
  e = shl n 12
  e = add e va
  if ugt e U_MMAP_BASE
    ret E_INVAL
  end
  lo = 0
  ; the program can put any number into its stack pointer: only one inside the stacks' part of its addresses counts
  if ugt sp 0x8030000000
    if ult sp U_STACK_TOP
      lo = and sp -4096
      lo = sub lo U_STACK_MOST
    end
  end
  root = call pget pid P_PML4
  have = call pget pid P_PAGES
  done = 0
  left = 0
  all = n
  if ne lo 0
    all = shr U_STACK_MOST 12
    all = add all n
  end
  for i 0 all
    a = shl i 12
    a = add a va
    if uge i n
      a = sub i n
      a = shl a 12
      a = add a lo
    end
    g = call as_user_pa root a
    if eq g 0
      if uge done U_ROOM_MAX
        left = add left 1
      else
        ; the page tables come from the same memory
        fr = call pmm_free_count
        if ugt have 61440
          fr = 0
        end
        if ult fr 64
          ret E_NOMEM
        end
        g = call proc_page root a 0x8000000000000006 0 0
        if eq g 0
          ret E_NOMEM
        end
        done = add done 1
        have = add have 1
        call pset pid P_PAGES have
      end
    end
  end
  ret left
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
  ; a guest in a box (kernel/box.p) makes no system calls: its `int 0x80` goes to its host
  g = call pget pid P_BOX
  if ne g 0
    ok = call box_back pid BOX_CALL 0 0 f
    if eq ok 0
      call proc_end pid -14 fa
    end
    ret
  end
  call pset pid P_NR nr
  call kv_call pid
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
  if eq nr SYS_ROOM
    usp = ld64 f F_RSP
    r = call sys_room pid a1 a3 usp
    ; not one of the calls of kernel/usrv.p
    nr = 0
  end
  bx = 0
  if eq nr SYS_XMAP
    bx = 1
  end
  if eq nr SYS_ENTER
    bx = 1
  end
  if ne bx 0
    r = E_NOSYS
    m = call box_may pid
    if ne m 0
      if eq nr SYS_XMAP
        r = call box_xmap pid a1
      else
        r = call box_enter pid a1 f
        if eq r 0
          ret
        end
      end
    end
    st64 f 14 r
    ret
  end
  if uge nr 8
    r = call usrv_call pid nr f
    ; the call has to wait: go back to the `int 0x80` itself, so that it is asked again when the process is woken
    if eq r E_WAIT
      ip = ld64 f F_RIP
      ip = sub ip 2
      st64 f F_RIP ip
      call tset t T_STATE S_BLOCKED
      call sched_switch fa
      ret
    end
  end
  st64 f 14 r
  if ne sw 0
    call sched_switch fa
  end
endfn
