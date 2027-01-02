; Boot test for a driver that learns (the `smartdrv` kernel switch; tests/test_smartdrv.py boots QEMU, sends the frames and pulls
; the cable). The network service runs outside the kernel with kernel/smart.p in it (svc/smartnet.p). The test waits until the
; driver has tried other settings by itself, suggests one from outside while the host takes the link away during its trial, and
; ends the driver in the middle of another trial. Each time the driver has to be back on settings that work, with the bad one
; refused for good, and what it learned has to be still there after the restart.
;
; The words of the driver's record this test reads (kernel/smart.p): 0 its mark, 3 state (1 a trial), 5 the level on trial,
; 12 trials, 14 undone, 15 ended in a trial
const S13_MARK 0x31524d53

; wait until word w of the record is at least `least`; 1 when it is within `ticks`
fn s13_word w:i64 least:i64 ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    v = call nc_smart 0 w 0
    if ge v least
      ret 1
    end
    now = call ticks_now
    dt = sub now t0
    if ugt dt ticks
      break
    end
    call sched_sleep 10
  end
  ret 0
endfn

; the driver has tried what it can by itself: 1 when it has begun a second trial, or has ended its first and measured it no better. It
; only ever tries a level next to the one in use (kernel/smart.p sm_pick), and next to the first level there is one: when that one
; measures no better, which depends on how busy the machine is, a second trial does not come until it is forgotten
fn s13_learned ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    v = call nc_smart 0 12 0
    if uge v 2
      ret 1
    end
    if eq v 1
      st = call nc_smart 0 3 0
      kept = call nc_smart 0 13 0
      off = call nc_smart 0 14 0
      s = or st kept
      s = or s off
      if eq s 0
        ret 1
      end
    end
    now = call ticks_now
    dt = sub now t0
    if ugt dt ticks
      break
    end
    call sched_sleep 10
  end
  ret 0
endfn

; suggest a level the driver will take as its next trial: the level, or -1 when it took none within `ticks`
fn s13_suggest ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    for l 0 4
      r = call nc_smart 1 0 l
      if eq r 0
        ret l
      end
    end
    now = call ticks_now
    dt = sub now t0
    if ugt dt ticks
      break
    end
    call sched_sleep 10
  end
  ret -1
endfn

fn s13_ping -> i64 !hw
  r = 0
  for i 0 5
    x = call nc_status
    gw = call nc_cached 3
    r = call nc_ping gw 200
    if ne r 0
      break
    end
    call sched_sleep 20
  end
  ret r
endfn

fn smart_tests !hw
  p = 0x7672647472616d73
  x = call cmd_has p 8
  if eq x 0
    ret
  end
  sv = call svc_add SVI_NET SVC_NET_CLASS 0x74656e
  pid = call svc_start sv
  e = fnaddr svc_thread
  t = call thread_create e 0 1
  ok = call s8_ready 1500
  v = call nc_smart 0 0 0
  if ne v S13_MARK
    ok = 0
  end
  v = call nc_smart 3 0 0
  if ne v 4
    ok = 0
  end
  v = call nc_smart 2 0 0
  if ne v 0
    ok = 0
  end
  call t_begin ok
  call pr_T_S13_START
  call knl
  ; frames from the host from here on: what the driver measures
  u = call nc_udp_open 7002
  call pr_S13_GO
  call knl
  ok = call s13_learned 9000
  call t_begin ok
  call pr_T_S13_LEARN
  call knl
  call pr_S13_TRIALS
  v = call nc_smart 0 12 0
  call kdec v
  call pr_S13_LEVEL
  v = call nc_smart 2 0 0
  call kdec v
  call knl
  ok = 0
  if ult v 4
    ok = 1
  end
  call t_begin ok
  call pr_T_S13_LIMIT
  call knl
  ; a level and a knob that do not exist
  a = call nc_smart 1 0 4
  b = call nc_smart 1 1 0
  c = call nc_smart 1 0 -1
  ok = 0
  if eq a -1
    if eq b -1
      if eq c -1
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_S13_NOLEVEL
  call knl
  ; a level from outside; the host takes the link away as soon as the driver says it is trying it
  u0 = call nc_smart 0 14 0
  l = call s13_suggest 3000
  call pr_S13_OFFER
  call kdec l
  call knl
  u1 = add u0 1
  ok = call s13_word 14 u1 9000
  now = call nc_smart 2 0 0
  if eq now l
    ok = 0
  end
  if lt l 0
    ok = 0
  end
  ; and the adapter itself was started again on the way back
  n = call nc_smart 7 0 0
  if lt n 1
    ok = 0
  end
  call t_begin ok
  call pr_T_S13_UNDONE
  call knl
  r = call nc_smart 1 0 l
  ok = 0
  if eq r -2
    ok = 1
  end
  call t_begin ok
  call pr_T_S13_AGAIN
  call knl
  r = call s13_ping
  ok = 0
  if ne r 0
    ok = 1
  end
  call t_begin ok
  call pr_T_S13_NET
  call knl
  ; another level from outside, and the driver is ended by a fault in the middle of its trial
  l = call s13_suggest 3000
  call pr_S13_KILL
  call kdec l
  call knl
  hit = 0
  t0 = call ticks_now
  loop
    st = call nc_smart 0 3 0
    tl = call nc_smart 0 5 0
    if eq st 1
      if eq tl l
        hit = 1
        break
      end
    end
    now = call ticks_now
    dt = sub now t0
    if ugt dt 9000
      break
    end
    call sched_sleep 2
  end
  call svc_kill sv 1
  back = call s8_ready 1500
  ok = 0
  if ne hit 0
    if ne back 0
      d = call nc_smart 0 15 0
      now = call nc_smart 2 0 0
      r = call nc_smart 1 0 l
      if uge d 1
        if ne now l
          if eq r -2
            ok = 1
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_S13_DIED
  call knl
  ; what it learned before is still there: the kernel kept the record while the process was gone
  ok = 0
  v = call nc_smart 0 14 0
  m = call smst_get 2 0
  if uge v u1
    if eq m S13_MARK
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_S13_KEPT
  call knl
  r = call s13_ping
  ok = 0
  if ne r 0
    ok = 1
  end
  call t_begin ok
  call pr_T_S13_NET
  call knl
  ; switched off: what works stays in use and nothing is tried; forgotten: the written level and no refusal left
  lv = call nc_smart 2 0 0
  r = call nc_smart 4 0 0
  a = call nc_smart 0 27 0
  b = call nc_smart 2 0 0
  r = call nc_smart 5 0 0
  c = call nc_smart 2 0 0
  d = call nc_smart 0 29 0
  r = call nc_smart 4 1 0
  e = call nc_smart 0 27 0
  ok = 0
  if eq a 1
    if eq b lv
      if eq c 0
        if eq d 0
          if eq e 0
            ok = 1
          end
        end
      end
    end
  end
  call t_begin ok
  call pr_T_S13_SWITCH
  call knl
  call nc_udp_close u
endfn
