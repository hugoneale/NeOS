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

static UPKT 8192

; start a program that runs until it is ended, and say how many pages below the highest possible place its stack ends (1 and up; 0: not found)
fn u_stack_at -> i64 !hw
  p = call proc_create UI_LOOP 0
  if lt p 0
    ret 0
  end
  root = call pget p P_PML4
  r = 0
  for i 1 16400
    va = shl i 12
    va = sub U_STACK_TOP va
    pa = call as_user_pa root va
    if ne pa 0
      r = i
      break
    end
  end
  call proc_kill p -5
  x = call proc_wait p 100
  ret r
endfn

; pretend to be the shell for process p until it has ended: open its window, answer its requests, send it three keys. The bits of the
; result say what was seen: 1 window with its title, 2 a drawing list, 4 open, 8 read, 16 write with its bytes
fn u_serve p:i64 -> i64 !hw
  seen = 0
  q = static URQD
  o = shl p 9
  t0 = call ticks_now
  loop
    s = call pget p P_STATE
    if ne s PS_RUN
      break
    end
    now = call ticks_now
    d = sub now t0
    if ugt d 600
      call proc_kill p -77
      break
    end
    r = call usrv_next 0
    if eq r p
      nr = call uv_get p UV_RQNR
      a1 = call uv_get p UV_A1
      a2 = call uv_get p UV_A2
      a3 = call uv_get p UV_A3
      x = ld64 q o
      if eq nr SYS_WINOPEN
        if eq a1 0x1400064
          if eq x 0x454c544954
            seen = or seen 1
          end
        end
        e = call usrv_event p EV_SIZE 320 100 0
        e = call usrv_event p EV_KEY 65 0 0
        e = call usrv_event p EV_KEY 66 0 0
        e = call usrv_event p EV_KEY 67 0 0
        call usrv_done p 0
      end
      if eq nr SYS_OPEN
        seen = or seen 4
        call usrv_done p 0
      end
      if eq nr SYS_READ
        if eq a3 5
          seen = or seen 8
        end
        st64 q o 0x1122334455667788
        call usrv_done p a2
      end
      if eq nr SYS_FWRITE
        if eq x 0x1122334455667788
          seen = or seen 16
        end
        call usrv_done p a2
      end
    end
    call sched_sleep 1
  end
  b = static UTX
  n = call usrv_list p b
  if eq n 48
    x = ld64 b 5
    if eq x 0x434241
      seen = or seen 2
    end
  end
  ret seen
endfn

fn u_path b:buf w:i64 -> i64
  ; "/data/a" or, for w 1, "/data/"
  st64 b 0 0x612f617461642f
  if ne w 0
    st64 b 0 0x2f617461642f
    ret 6
  end
  ret 7
endfn

; user image id with right rt to the name "/run/t", and k words' worth of arguments
fn um_start id:i64 rt:i64 k:i64 -> i64 !hw
  f = call irq_save
  p = call proc_create id -1
  if gt p 0
    b = static UTX
    st64 b 0 0x742f6e75722f
    if ne rt 0
      g = call usrv_grant p b 6 rt
    end
    call usrv_args p b k
  end
  call irq_restore f
  ret p
endfn

fn umsg_tests !hw
  ; both at once, several times: on more than one processor they meet at a different point each time
  ok = 1
  for i 0 3
    s = call um_start UI_MSERV MAY_ANSWER 0
    c = call um_start UI_MCLI MAY_LINK 0
    a = call proc_wait c 600
    b = call proc_wait s 600
    if ne a 0
      ok = 0
    end
    if ne b 9
      ok = 0
    end
    if eq ok 0
      a = sub 0 a
      call kdec a
      call putc 32
      b = sub 0 b
      call kdec b
      call knl
      break
    end
  end
  call t_begin ok
  call pr_T_UMSG
  call knl
  c = call um_start UI_MCLI MAY_LINK 0
  r = call proc_wait c 600
  ok = 0
  if eq r E_NOENT
    ok = 1
  end
  s = call um_start UI_MSERV MAY_ANSWER 0
  ; may read and write files of that name, but not link to it
  c = call um_start UI_MCLI 3 0
  r = call proc_wait c 600
  if ne r E_ACCES
    ok = 0
  end
  c = call um_start UI_MCLI MAY_LINK 1
  call sched_sleep 5
  call proc_kill s -5
  r = call proc_wait c 600
  if ne r E_PIPE
    ok = 0
  end
  call t_begin ok
  call pr_T_UMSGNO
  call knl
endfn

; start user/game.p, with the right to a game's picture or without
fn u_game_run may:i64 -> i64 !hw
  f = call irq_save
  p = call proc_create UI_GAME 0
  if gt p 0
    b = static UTX
    st64 b 0 110
    if ne may 0
      st64 b 0 103
      m = or MAY_PIC MAY_GAME
      call uv_set p UV_MAY m
      ; the picture: 6 x 4 pixels, 8 to a row, in the middle of a page that holds something else
      g = static UGPIC
      a = addr g
      a = add a 64
      call gm_bind p a 32 0x60004 9
      call gm_front p 3 77 5 1
      call gm_key 14 1
      call gm_key 128 1
      call gm_key 14 0
      call gm_key 142 1
      call gm_key 128 0
    end
    call usrv_args p b 1
  end
  call irq_restore f
  ret p
endfn

static UGPIC 256
fn u_game -> i64 !hw
  g = static UGPIC
  for i 0 32
    st64 g i 0x1111111111111111
  end
  p = call u_game_run 0
  r = call proc_wait p 600
  if ne r 0
    ret 0
  end
  p = call u_game_run 1
  call sched_sleep 10
  ; now somebody else is in front
  call gm_front 0 0 0 0 0
  r = call proc_wait p 600
  call gm_key 14 0
  call gm_key 142 0
  if ne r 0
    ret 0
  end
  ; one whole picture was told of, and only once
  r = call gm_news p
  if ne r 9
    ret 0
  end
  r = call gm_news p
  if ne r 0
    ret 0
  end
  ; every pixel is in its place without what stood above its colour, and nothing beside the picture was touched
  for i 0 64
    y = sub i 16
    x = and y 7
    y = shr y 3
    want = 0x11111111
    if ult y 4
      if ult x 6
        want = shl y 4
        want = or want x
      end
    end
    v = ld32 g i
    if ne v want
      ret 0
    end
  end
  ; the place goes back: a program that still runs has no picture any more
  call gm_bind p 4096 32 0x60004 9
  call gm_drop 9
  v = call gm_get p 0
  if ne v 0
    ret 0
  end
  ret 1
endfn

fn usrv_tests !hw
  b = static UTX
  p = call proc_create UI_WIN 0
  f = call irq_save
  call uv_set p UV_MAY MAY_WINDOW
  n = call u_path b 1
  g = call usrv_grant p b n 3
  st64 b 0 0x6f676f
  call usrv_args p b 3
  call irq_restore f
  s = call u_serve p
  r = call proc_wait p 100
  ok = 0
  m = and s 3
  if eq m 3
    if eq r 0
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_UWIN
  call knl
  ok = 0
  if eq s 31
    if eq r 0
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_UASK
  call knl
  if eq ok 0
    call kdec s
    call putc 32
    r = sub 0 r
    call kdec r
    call knl
  end
  ok = call u_game
  call t_begin ok
  call pr_T_UGAME
  call knl
  ; the same without any rights
  r = call u_run UI_DENY 0
  ok = 0
  if eq r 0
    ok = 1
  end
  call t_begin ok
  call pr_T_UDENY
  call knl
  p = call proc_create UI_LOOP 0
  call sched_sleep 5
  call proc_kill p -5
  r = call proc_wait p 100
  p = call proc_create UI_WAITS 0
  call sched_sleep 5
  call proc_kill p -6
  s = call proc_wait p 100
  ok = 0
  if eq r -5
    if eq s -6
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_UKILL
  call knl
  ; images that would map pages where they must not
  ok = 1
  for i 0 4
    t = static UIMG
    n = call uimg_load UI_HELLO t
    if eq i 0
      st64 t 2 0x100000
    end
    if eq i 1
      st64 t 3 0x200000
    end
    if eq i 2
      st32 t 2 0x7fffffff
    end
    if eq i 3
      st32 t 3 0x7fffffff
    end
    r = call proc_create_img n 0
    if ge r 0
      ok = 0
    end
  end
  call t_begin ok
  call pr_T_UIMG
  call knl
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
  ; every other way to hand over memory that is not the program's (user/tricks.p): the exit status names the first one let through
  r = call u_run UI_TRICKS 0
  ok = 0
  if eq r 0
    ok = 1
  end
  call t_begin ok
  call pr_T_UTRICKS
  if ne r 0
    call putc 32
    call kdec r
  end
  call knl
  ; the copy routines themselves: a kernel buffer of 256 bytes and a request for 257 is an error, where it used to be a kernel stop
  u = static UTX
  ok = 0
  r = call ucopy_in 1 U_BASE u 257
  if eq r E_INVAL
    r = call ucopy_out 1 U_BASE u 257
    if eq r E_INVAL
      r = call urange U_BASE 131073
      if eq r 0
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_URANGE
  call knl
  ; random placement: the mmap area as the program sees it, the stack as its page tables have it
  m1 = call u_run UI_WHERE 0
  m2 = call u_run UI_WHERE 0
  m3 = call u_run UI_WHERE 0
  ok = 0
  if ne m1 m2
    ok = 1
  end
  if ne m2 m3
    ok = 1
  end
  if lt m1 0
    ok = 0
  end
  s1 = call u_stack_at
  s2 = call u_stack_at
  s3 = call u_stack_at
  k = 0
  if ne s1 s2
    k = 1
  end
  if ne s2 s3
    k = 1
  end
  if eq s1 0
    k = 0
  end
  ok = and ok k
  call t_begin ok
  call pr_T_UPLACE
  call knl
  ; signed packages (kernel/pkg.p, vectors from kernel/gen_pkgtest.py)
  pb = static UPKT
  n = call pkgvec_load 0 pb
  ok = 0
  r = call pkg_check pb n
  if eq r 0
    ok = 1
  end
  ; one bit of the program
  i = add PKG_HEAD 20
  x = ld8 pb i
  y = xor x 1
  st8 pb i y
  r = call pkg_check pb n
  if ne r PKG_E_HASH
    ok = 0
  end
  st8 pb i x
  ; one bit of the heading: the rights it asks for
  x = ld8 pb 32
  y = xor x 2
  st8 pb 32 y
  r = call pkg_check pb n
  if ne r PKG_E_SIG
    ok = 0
  end
  st8 pb 32 x
  ; cut short, and with something added
  m = sub n 1
  r = call pkg_check pb m
  if ne r PKG_E_FORM
    ok = 0
  end
  m = add n 8
  r = call pkg_check pb m
  if ne r PKG_E_FORM
    ok = 0
  end
  r = call pkg_check pb 100
  if ne r PKG_E_FORM
    ok = 0
  end
  r = call pkg_check pb n
  if ne r 0
    ok = 0
  end
  call t_begin ok
  call pr_T_PKGOK
  call knl
  ok = 1
  n = call pkgvec_load 1 pb
  r = call pkg_check pb n
  if ne r PKG_E_SIG
    ok = 0
  end
  n = call pkgvec_load 2 pb
  r = call pkg_check pb n
  if ne r PKG_E_FIELD
    ok = 0
  end
  r = call pkg_start pb n 0
  if ne r PKG_E_FIELD
    ok = 0
  end
  call t_begin ok
  call pr_T_PKGKEY
  call knl
  ; started from its package: with no rights declared everything it asks for is refused (user/deny.p); with two declared it has those two
  ok = 0
  n = call pkgvec_load 0 pb
  p = call pkg_start pb n 0
  r = -1
  if gt p 0
    r = call proc_wait p 600
    if eq r 0
      n = call pkgvec_load 3 pb
      p = call pkg_start pb n 0
      if gt p 0
        m = call uv_get p UV_MAY
        if eq m 3
          ok = 1
        end
        call proc_kill p -5
        x = call proc_wait p 100
      end
    end
  end
  call t_begin ok
  call pr_T_PKGMAY
  if eq ok 0
    call putc 32
    call kdec r
  end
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
  call usrv_tests
  call umsg_tests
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
