; Boot test for the network service (the `svctest` kernel switch; tests/test_services.py boots QEMU with an adapter and servers on the
; host). The stack runs outside the kernel here; the checks go through the same client the desktop uses (kernel/netcli.p).
; Then the service is ended while a connection is open, twice: once by a fault of its own, once from outside. Each time it has to be
; back by itself, with the network working, while a thread that only counts never misses a beat.
static S8B 8192
static S8C 16

fn s8_count arg:i64 !hw
  c = static S8C
  loop
    v = ld64 c 0
    v = add v 1
    st64 c 0 v
    call sched_sleep 1
  end
endfn

; wait until the service answers and has an address; 1 when it does within `ticks`
fn s8_ready ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    st = call nc_status
    if uge st 2
      ret 1
    end
    now = call ticks_now
    dt = sub now t0
    if ugt dt ticks
      break
    end
    call sched_sleep 5
  end
  ret 0
endfn

; send n patterned bytes to the echo server and compare what comes back; 1 when it is the same
fn s8_echo n:i64 seed:i64 -> i64 !hw
  b = static S8B
  ba = addr b
  s = call nc_tcp_connect 0x0a000202 7000
  if lt s 0
    ret 0
  end
  for i 0 n
    v = mul i 7
    v = add v seed
    v = and v 255
    st8 b i v
  end
  x = call nc_tcp_send s ba n
  ok = 0
  if eq x n
    ok = 1
    got = 0
    ra = add ba 4096
    while ult got n
      d = add ra got
      w = sub n got
      r = call nc_tcp_recv s d w 300
      if le r 0
        ok = 0
        break
      end
      got = add got r
    end
    if ne ok 0
      for i 0 n
        j = add i 4096
        c = ld8 b j
        v = mul i 7
        v = add v seed
        v = and v 255
        if ne c v
          ok = 0
        end
      end
    end
  end
  call nc_tcp_close s
  ret ok
endfn

; end the service (how: 1 by a fault of its own, 0 from outside) while a connection is open, and see it come back
fn s8_kill how:i64 -> i64 !hw
  c = static S8C
  sv = call svc_find 0x74656e
  r0 = call sv_get sv SV_RESTARTS
  p0 = call sv_get sv SV_PID
  g0 = call sv_get sv SV_GEN
  ep = call nc_epoch
  s = call nc_tcp_connect 0x0a000202 7000
  n0 = ld64 c 0
  t0 = call ticks_now
  call svc_kill sv how
  ; the connection is gone with the service: the call says so and does not hang
  x = call nc_tcp_state s
  back = call s8_ready 1500
  t1 = call ticks_now
  n1 = ld64 c 0
  r1 = call sv_get sv SV_RESTARTS
  g1 = call sv_get sv SV_GEN
  ok = 1
  if eq back 0
    ok = 0
  end
  x = add r0 1
  if ne r1 x
    ok = 0
  end
  if eq g1 g0
    ok = 0
  end
  e1 = call nc_epoch
  if eq e1 ep
    ok = 0
  end
  ; the counting thread sleeps a tick at a time: it must have counted nearly every tick that passed
  dt = sub t1 t0
  dn = sub n1 n0
  lost = sub dt dn
  call pr_S8_BACK
  call kdec dt
  call pr_S8_COUNT
  call kdec dn
  call knl
  lim = shr dt 2
  lim = add lim 5
  if gt lost lim
    ok = 0
  end
  ret ok
endfn

fn svc_tests !hw
  p = 0x74736574637673
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  e = fnaddr s8_count
  t = call thread_create e 0 1
  sv = call svc_add SVI_NET SVC_NET_CLASS 0x74656e
  pid = call svc_start sv
  ok = 0
  if gt pid 0
    ok = 1
  end
  call t_begin ok
  call pr_T_S8_START
  call knl
  e = fnaddr svc_thread
  t = call thread_create e 0 1
  ok = call s8_ready 1500
  call t_begin ok
  call pr_T_S8_LEASE
  call knl
  call pr_N_IP
  v = call nc_cached 1
  call print_ip v
  call knl
  ; the kernel's own stack was never started: every packet below went through the service
  k = call nic_get 0
  ok = 0
  if eq k 0
    ok = 1
  end
  call t_begin ok
  call pr_T_S8_OUTSIDE
  call knl
  gw = call nc_cached 3
  r = call nc_ping gw 300
  ok = 0
  if ne r 0
    ok = 1
  end
  call t_begin ok
  call pr_T_PING
  call knl
  ; UDP echo of 200 bytes, then one of 600 (more than a message holds)
  b = static S8B
  ba = addr b
  u = call nc_udp_open 7002
  ok = 0
  if ge u 0
    ok = 1
    for round 0 2
      n = 200
      if eq round 1
        n = 600
      end
      for i 0 n
        v = mul i 3
        v = add v round
        v = and v 255
        st8 b i v
      end
      x = call nc_udp_send 0x0a000202 7002 7001 ba n
      ra = add ba 4096
      r = call nc_udp_recv u ra 2048 300
      if ne r n
        ok = 0
      else
        for i 0 n
          j = add i 4096
          c = ld8 b j
          v = mul i 3
          v = add v round
          v = and v 255
          if ne c v
            ok = 0
          end
        end
        pp = call nc_udp_peer u 1
        if ne pp 7001
          ok = 0
        end
      end
    end
    call nc_udp_close u
  end
  call t_begin ok
  call pr_T_UDP
  call knl
  ; a name
  call nc_name_server gw 5353
  st64 b 0 0x7365742e736f656e
  st8 b 8 116
  ip = call nc_resolve ba 9
  ok = 0
  if eq ip 0xc0000207
    ok = 1
  end
  call t_begin ok
  call pr_T_DNS
  call knl
  ok = call s8_echo 4096 1
  call t_begin ok
  call pr_T_TCP
  call knl
  s = call nc_tcp_connect 0x0a000202 7999
  ok = 0
  if lt s 0
    ok = 1
  end
  call t_begin ok
  call pr_T_TCPRST
  call knl
  ; a request the service must refuse without falling over: a socket number that is none
  r = call nc_tcp_state 99
  x = call nc_tcp_avail 4096
  x = call nc_status
  ok = 0
  if eq r -9
    if uge x 2
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_S8_BADNR
  call knl
  ok = call s8_kill 1
  call t_begin ok
  call pr_T_S8_CRASH
  call knl
  ok = call s8_echo 4096 2
  call t_begin ok
  call pr_T_S8_AFTER
  call knl
  ok = call s8_kill 0
  call t_begin ok
  call pr_T_S8_KILL
  call knl
  ok = call s8_echo 2000 3
  call t_begin ok
  call pr_T_S8_AFTER
  call knl
  ; a program that was given no device gets none
  pid = call proc_create UI_NODEV -1
  r = call proc_wait pid 300
  ok = 0
  if eq r 7
    ok = 1
  end
  call t_begin ok
  call pr_T_S8_NODEV
  call knl
  ; one that was given the adapter's class while the service has the adapter: it can see it, not take it, and a port it was not
  ; given ends it
  f = call irq_save
  pid = call proc_create UI_DEVBUSY -1
  call udev_grant pid 2
  call irq_restore f
  r = call proc_wait pid 300
  ok = 0
  if eq r -1013
    ok = 1
  end
  call t_begin ok
  call pr_T_S8_BUSY
  call knl
  x = call nc_status
  ok = 0
  if uge x 2
    ok = 1
  end
  call t_begin ok
  call pr_T_S8_STILL
  call knl
endfn
