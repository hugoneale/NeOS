; K3 boot tests: scheduler, priorities, sleep, capabilities, IPC, thread reclamation.
static T3 1024
; T3 words: 0-7 spinner counters, 100 stop flag, 101 rt latency, 102 server slot, 103 exits done,
;   104 server cap, 105 rt wake tick

fn t3g i:i64 -> i64
  c = static T3
  r = ld64 c i
  ret r
endfn

fn t3s i:i64 x:i64
  c = static T3
  st64 c i x
endfn

fn spinner id:i64 !hw
  loop
    n = call t3g id
    n = add n 1
    call t3s id n
    s = call t3g 100
    if ne s 0
      break
    end
  end
  call thread_exit
endfn

fn rt_thread arg:i64 !hw
  call sched_sleep 7
  now = call ticks_now
  w = call t3g 105
  d = sub now w
  call t3s 101 d
  call thread_exit
endfn

fn quick_thread arg:i64 !hw
  n = call t3g 103
  n = add n 1
  call t3s 103 n
endfn

; echo server: label 0 stops it; replies carry m1 * 2 + 1
fn server_thread arg:i64 !hw
  s = call t3g 104
  loop
    r = call ipc_recv s
    if ne r 0
      break
    end
    l = call msg_get 0
    if eq l 0
      call msg_set 0 0
      call ipc_reply
      break
    end
    if eq l 2
      xs = call msg_xslot
      call msg_set 1 xs
      call ipc_reply
    else
      v = call msg_get 1
      v = mul v 2
      v = add v 1
      call msg_set 1 v
      call ipc_reply
    end
  end
  call thread_exit
endfn

fn recurse n:i64 -> i64
  r = call recurse n
  r = add r 1
  ret r
endfn

fn so_thread arg:i64 !hw
  x = call recurse 1
  call thread_exit
endfn

fn k3_tests !hw
  call sched_init
  ; --- preemption between three spinners that never yield
  e = fnaddr spinner
  t0 = call thread_create e 0 2
  t1 = call thread_create e 1 2
  t2 = call thread_create e 2 2
  ; a real-time thread sleeping 7 ticks must run within 2 ticks of its wake-up while the spinners hog the cpu
  rt = fnaddr rt_thread
  tk = call ticks_now
  w = add tk 7
  call t3s 105 w
  t3 = call thread_create rt 0 0
  call sched_sleep 40
  call t3s 100 1
  a = call t3g 0
  b = call t3g 1
  c = call t3g 2
  ok = 1
  if eq a 0
    ok = 0
  end
  if eq b 0
    ok = 0
  end
  if eq c 0
    ok = 0
  end
  mx = a
  mn = a
  if ugt b mx
    mx = b
  end
  if ugt c mx
    mx = c
  end
  if ult b mn
    mn = b
  end
  if ult c mn
    mn = c
  end
  q = mul mn 4
  if ult q mx
    ok = 0
  end
  call t_begin ok
  call pr_T_SCHED
  call knl
  lat = call t3g 101
  ok = 0
  if ule lat 2
    ok = 1
  end
  call t_begin ok
  call pr_T_PRIO
  call putc 32
  call kdec lat
  call knl
  ; sleep
  s0 = call ticks_now
  call sched_sleep 10
  s1 = call ticks_now
  d = sub s1 s0
  ok = 0
  if uge d 10
    if ule d 13
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_SLEEP
  call knl
  call k3_ipc_tests
  call k3_reap_test
endfn

fn k3_ipc_tests !hw
  ep = call ep_create
  full = call cap_make ep R_ALL
  ms = call cap_install 0 full
  ; the server may only receive; the client gets a send-only copy
  se = fnaddr server_thread
  srv = call thread_create se 0 2
  ss = call cap_derive 0 ms srv R_RECV
  call t3s 104 ss
  cs = call cap_derive 0 ms 0 R_SEND
  ok = 1
  sum = 0
  for i 0 200
    call msg_set 0 1
    call msg_set 1 i
    r = call ipc_call cs
    if ne r 0
      ok = 0
    end
    v = call msg_get 1
    x = mul i 2
    x = add x 1
    if ne v x
      ok = 0
    end
  end
  call t_begin ok
  call pr_T_IPC
  call knl
  ; refused: empty slot, wrong right (receive on the send-only cap), derive without GRANT
  ok = 1
  r = call ipc_send 9
  if ne r -1
    ok = 0
  end
  r = call ipc_recv cs
  if ne r -1
    ok = 0
  end
  r = call cap_derive 0 cs 0 R_SEND
  if ne r -1
    ok = 0
  end
  call t_begin ok
  call pr_T_CAPDENY
  call knl
  ; a capability travels in a message: a read-only memory cap with GRANT
  mo = call obj_create K_MEM 0x1000 4096
  mc = call cap_make mo 12
  mslot = call cap_install 0 mc
  call msg_set 0 2
  call msg_xfer mslot
  r = call ipc_call cs
  xs = call msg_get 1
  ok = 1
  if ne r 0
    ok = 0
  end
  if lt xs 0
    ok = 0
  else
    got = call cs_get srv xs
    if ne got mc
      ok = 0
    end
  end
  call t_begin ok
  call pr_T_CAPXFER
  call knl
  ; stop the server, then revoke the endpoint
  call msg_set 0 0
  r = call ipc_call cs
  r = call ep_revoke 0 ms
  ok = 1
  if lt r 0
    ok = 0
  end
  r = call ipc_call cs
  if ne r -1
    ok = 0
  end
  r = call cap_check 0 ms R_SEND K_EP
  if ne r -1
    ok = 0
  end
  call t_begin ok
  call pr_T_REVOKE
  call knl
endfn

fn k3_reap_test !hw
  q = fnaddr quick_thread
  f1 = 0
  for round 0 2
    call t3s 103 0
    for i 0 30
      t = call thread_create q 0 2
    end
    call sched_sleep 5
    call sched_yield
    if eq round 0
      call sched_sleep 3
      f1 = call pmm_free_count
    end
  end
  call sched_sleep 3
  ; the last create call reaps whatever is dead
  t = call thread_create q 0 2
  call sched_sleep 3
  call sched_yield
  f2 = call pmm_free_count
  d = sub f1 f2
  ok = 0
  n = call t3g 103
  if uge n 30
    if ule d 17
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_REAP
  call knl
endfn

fn k3_forced !hw
  p = 0x6f733d63696e6170
  x = call cmd_has p 8
  if ne x 0
    e = fnaddr so_thread
    t = call thread_create e 0 2
    call sched_sleep 100
  end
endfn
