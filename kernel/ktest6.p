; K3b boot tests: several CPUs, then ring 3 (see ktest7.p).
static T6 1024
; T6 words: 0 arrived at the barrier, 1 workers expected, 2 spin lock, 3 plain counter (under the lock), 4 atomic counter,
;   5 workers done, 6 failures, 16+id cpu a worker saw (+1), 32+id reached the barrier, 48+id cpu mask of a roaming thread

fn t6g i:i64 -> i64
  c = static T6
  r = aload c i
  ret r
endfn

fn t6s i:i64 x:i64
  c = static T6
  astore c i x
endfn

fn smp_worker id:i64 !hw
  t = static T6
  c = call cpu_id
  k = add id 16
  x = add c 1
  astore t k x
  a = aadd t 0 1
  n = aload t 1
  tm = call ticks_now
  tm = add tm 300
  loop
    x = aload t 0
    if uge x n
      k = add id 32
      astore t k 1
      break
    end
    now = call ticks_now
    if ugt now tm
      break
    end
    pause
  end
  for i 0 3000
    call spin_lock t 2
    v = ld64 t 3
    v = add v 1
    st64 t 3 v
    call spin_unlock t 2
    x = aadd t 4 1
  end
  x = aadd t 5 1
  call thread_exit
endfn

; a CPU-bound thread that may run anywhere: records which CPUs it ran on
fn roamer id:i64 !hw
  t = static T6
  t0 = call ticks_now
  lim = add t0 30
  loop
    now = call ticks_now
    if uge now lim
      break
    end
    c = call cpu_id
    k = add id 48
    m = aload t k
    bit = shl 1 c
    m = or m bit
    astore t k m
  end
  x = aadd t 5 1
  call thread_exit
endfn

fn smp_tests !hw
  n = call smp_init
  call smp_set SM_GO 1
  call sched_sleep 5
  call pr_SMPCPUS
  call kdec n
  call knl
  ok = 1
  if eq n 1
    ok = 0
  end
  if ne n 1
    call t_begin ok
    call pr_T_SMPUP
    call knl
  else
    call pr_SMPSKIP
    call knl
    ret
  end
  ; one worker per CPU, each pinned to its own CPU, all meeting at a barrier
  t = static T6
  astore t 1 n
  e = fnaddr smp_worker
  for i 0 n
    x = call thread_create_on e i 2 i
  end
  tm = call ticks_now
  tm = add tm 600
  loop
    d = aload t 5
    if uge d n
      break
    end
    now = call ticks_now
    if ugt now tm
      break
    end
    call sched_sleep 2
  end
  ok = 1
  for i 0 n
    k = add i 16
    seen = aload t k
    want = add i 1
    if ne seen want
      ok = 0
    end
    k = add i 32
    r = aload t k
    if eq r 0
      ok = 0
    end
  end
  call t_begin ok
  call pr_T_SMPBAR
  call knl
  tot = mul n 3000
  v = ld64 t 3
  ok = 0
  if eq v tot
    ok = 1
  end
  call t_begin ok
  call pr_T_SMPLOCK
  call knl
  a = aload t 4
  ok = 0
  if eq a tot
    ok = 1
  end
  call t_begin ok
  call pr_T_SMPATOM
  call knl
  ; six unpinned threads for 30 ticks: they must spread over more than one CPU
  astore t 5 0
  e = fnaddr roamer
  for i 0 6
    x = call thread_create_on e i 2 -1
  end
  tm = call ticks_now
  tm = add tm 600
  loop
    d = aload t 5
    if uge d 6
      break
    end
    now = call ticks_now
    if ugt now tm
      break
    end
    call sched_sleep 2
  end
  mask = 0
  for i 0 6
    k = add i 48
    m = aload t k
    mask = or mask m
  end
  pc = 0
  for b 0 MAXCPU
    x = shr mask b
    x = and x 1
    pc = add pc x
  end
  ok = 0
  if uge pc 2
    ok = 1
  end
  call t_begin ok
  call pr_T_SMPMIG
  call putc 32
  call kdec pc
  call knl
endfn
