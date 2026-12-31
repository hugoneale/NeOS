; Boot test for the sound driver as a module outside the kernel (the `sndtest` kernel switch; tests/test_sound.py boots QEMU with
; an Intel HDA and then an AC'97 card, hands the kernel build/mod/sound.mod as a boot module and records what the card plays).
; The kernel's own sound drivers stay out of this run. The module is taken in, started because the machine has a card, plays the
; NeOS chime, is ended by a fault in the middle of a chime and mended, and is taken out and loaded again twice while a counting
; thread never misses a beat; each time it plays the chime again. What the host hears: chime, one second of chime, chime, chime, chime.
static M10 64

; is the sound card still allowed to write memory by itself (bus mastering); -1 when there is no card
fn m10_master -> i64 !hw
  n = call pci_count
  for i 0 n
    x = call ud_match i 4
    if ne x 0
      b = call pci_get i 0
      c = call pci_r16 b 4
      c = shr c 2
      c = and c 1
      ret c
    end
  end
  ret -1
endfn

; wait until the service answers and has a card; the card, or 0 when it does not within `ticks`
fn m10_ready ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    k = call sc_status
    if ne k 0
      ret k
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

; play the chime and wait until it has been heard; 1 when it started, was playing a second later, and ended within eight seconds
fn m10_chime -> i64 !hw
  v = call sc_chime 256
  if lt v 0
    ret 0
  end
  call sched_sleep 100
  k = call sc_status
  n = call sc_cached 2
  if eq n 0
    ret 0
  end
  for i 0 70
    call sched_sleep 10
    k = call sc_status
    n = call sc_cached 2
    if eq k 0
      ret 0
    end
    if eq n 0
      ; its last samples are still in the ring
      call sched_sleep 30
      ret 1
    end
  end
  ret 0
endfn

; take the module out and look at what is left of it; 1 when nothing is
fn m10_out m:i64 -> i64 !hw
  c = static S8C
  sv = call svc_find 0x646e756f73
  pid = call sv_get sv SV_PID
  gen = call pget pid P_GEN
  n0 = ld64 c 0
  t0 = call ticks_now
  r = call mod_unload m
  ok = 1
  if ne r 0
    ok = 0
  end
  x = call svc_find 0x646e756f73
  if ge x 0
    ok = 0
  end
  u = call pget pid P_USED
  if ne u 0
    g = call pget pid P_GEN
    st = call pget pid P_STATE
    if eq g gen
      if eq st PS_RUN
        ok = 0
      end
    end
  end
  ; the card was told to keep its hands off memory
  b = call m10_master
  if ne b 0
    ok = 0
  end
  ; the watcher leaves it out, and asking gets a plain no
  call sched_sleep 150
  x = call svc_find 0x646e756f73
  if ge x 0
    ok = 0
  end
  x = call sc_status
  if ne x 0
    ok = 0
  end
  x = call sc_chime 256
  if ge x 0
    ok = 0
  end
  st = call md_get m MD_STATE
  if ne st MS_KNOWN
    ok = 0
  end
  t1 = call ticks_now
  n1 = ld64 c 0
  dt = sub t1 t0
  dn = sub n1 n0
  lost = sub dt dn
  lim = shr dt 2
  lim = add lim 5
  if gt lost lim
    ok = 0
  end
  ret ok
endfn

fn snd_tests !hw
  p = 0x74736574646e73
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  v = static M10
  cnt = static S8C
  e = fnaddr s8_count
  t = call thread_create e 0 1
  e = fnaddr svc_thread
  t = call thread_create e 0 1
  c = call mod_count
  for i 0 c
    a = call mod_start i
    en = call mod_end i
    len = sub en a
    r = call mod_add a len
    call pr_M9_ADD
    call kdec i
    call pr_COLON
    call m9_num r
    call knl
  end
  m = call mod_find 0x646e756f73
  ok = 0
  if ge m 0
    ok = 1
  end
  call t_begin ok
  call pr_T_M10_KNOWN
  call knl
  if lt m 0
    ret
  end
  ; known is not running: nobody answers, and the card has not been touched
  ok = 1
  x = call sc_status
  if ne x 0
    ok = 0
  end
  x = call m10_master
  if gt x 0
    ok = 0
  end
  call t_begin ok
  call pr_T_M10_IDLE
  call knl
  n = call mod_scan
  call pr_M9_SCAN
  call kdec n
  call knl
  w = call mod_wanted m
  st = call md_get m MD_STATE
  ok = 0
  if eq w 0
    if eq st MS_KNOWN
      if eq n 0
        ok = 1
      end
    end
  else
    if eq st MS_LOADED
      if eq n 1
        ok = 1
      end
    end
  end
  call t_begin ok
  call pr_T_M10_SCAN
  call knl
  if eq w 0
    r = call mod_remove m
    ok = 0
    if eq r 0
      ok = 1
    end
    call t_begin ok
    call pr_T_M10_NODEV
    call knl
    ret
  end
  ; use it
  k = call m10_ready 500
  call pr_M10_CARD
  call kdec k
  call knl
  ok = 0
  if ne k 0
    ok = 1
  end
  call t_begin ok
  call pr_T_M10_CARD
  call knl
  ; `sndtest pcm`: sound from programs instead of what follows (kernel/ktest12.p)
  p = 0x6d6370
  x = call cmd_has p 3
  if ne x 0
    x = call sc_master 100
    call pcm_tests
    ret
  end
  x = call sc_master 100
  ok = call m10_chime
  call t_begin ok
  call pr_T_M10_CHIME
  call knl
  call sched_sleep 100
  ; a fault in the middle of a chime: the watcher starts the driver again, nothing else stops, and it plays again
  sv = call svc_find 0x646e756f73
  r0 = call sv_get sv SV_RESTARTS
  ep = call sc_epoch
  x = call sc_chime 256
  call sched_sleep 100
  n0 = ld64 cnt 0
  t0 = call ticks_now
  call svc_kill sv 1
  call sched_sleep 30
  k = call m10_ready 500
  t1 = call ticks_now
  n1 = ld64 cnt 0
  r1 = call sv_get sv SV_RESTARTS
  ok = 1
  if eq k 0
    ok = 0
  end
  x = add r0 1
  if ne r1 x
    ok = 0
  end
  x = call sc_epoch
  if eq x ep
    ok = 0
  end
  how = call sv_get sv SV_HOW
  if ne how 1
    ok = 0
  end
  dt = sub t1 t0
  dn = sub n1 n0
  lost = sub dt dn
  lim = shr dt 2
  lim = add lim 5
  if gt lost lim
    ok = 0
  end
  call sched_sleep 100
  if ne ok 0
    ok = call m10_chime
  end
  call t_begin ok
  call pr_T_M10_CRASH
  call knl
  ; out and in again, twice, and out once more. The pages free after each taking out are counted
  for round 0 2
    ok = call m10_out m
    fr = call pmm_free_count
    st64 v round fr
    call pr_M9_FREE
    call kdec fr
    call knl
    call t_begin ok
    call pr_T_M10_OUT
    call knl
    r = call mod_load m
    ok = 0
    if gt r 0
      k = call m10_ready 500
      if ne k 0
        ok = call m10_chime
      end
    end
    call t_begin ok
    call pr_T_M10_IN
    call knl
  end
  ok = call m10_out m
  fr = call pmm_free_count
  call pr_M9_FREE
  call kdec fr
  call knl
  f0 = ld64 v 0
  if ult fr f0
    ok = 0
  end
  call t_begin ok
  call pr_T_M10_LEAK
  call knl
endfn
