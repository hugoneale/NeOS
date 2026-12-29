; Boot test for modules (the `modtest` kernel switch; tests/test_modules.py boots QEMU with packages as boot modules and servers
; on the host). No network service is carried in for this test: the network's driver and stack come from a package, are started
; because the machine has an adapter, are used, are taken out and put back while a counting thread never misses a beat, and at the
; end are forgotten and taken in again, all in one run of the kernel.
static M9 64

; a number that may be negative
fn m9_num v:i64 !hw
  if lt v 0
    call putc 45
    v = sub 0 v
  end
  call kdec v
endfn

; is the network adapter still allowed to write memory by itself (bus mastering); -1 when there is no adapter
fn m9_master -> i64 !hw
  n = call pci_count
  for i 0 n
    x = call ud_match i 2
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

; take the network module out and look at what is left of it; 1 when nothing is
fn m9_out m:i64 -> i64 !hw
  c = static S8C
  sv = call svc_find 0x74656e
  pid = call sv_get sv SV_PID
  gen = call pget pid P_GEN
  n0 = ld64 c 0
  t0 = call ticks_now
  r = call mod_unload m
  ok = 1
  if ne r 0
    ok = 0
  end
  ; no service answers to the name, and its process is gone (or its number already belongs to another)
  x = call svc_find 0x74656e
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
  ; the adapter was told to keep its hands off memory
  b = call m9_master
  if ne b 0
    ok = 0
  end
  ; the watcher leaves it out: a second and a half later there is still no service, and asking gets a plain no
  call sched_sleep 150
  x = call svc_find 0x74656e
  if ge x 0
    ok = 0
  end
  x = call nc_status
  if ne x 0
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

fn mod_tests !hw
  p = 0x74736574646f6d
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  v = static M9
  e = fnaddr s8_count
  t = call thread_create e 0 1
  e = fnaddr svc_thread
  t = call thread_create e 0 1
  h0 = call heap_live
  ; every package the boot loader brought is offered, and what the kernel says to each goes on the console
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
  m = call mod_find 0x74656e
  ok = 0
  if ge m 0
    ok = 1
  end
  call t_begin ok
  call pr_T_M9_KNOWN
  call knl
  if lt m 0
    ret
  end
  ; known is not running: no service, no process, no answer
  ok = 1
  x = call svc_find 0x74656e
  if ge x 0
    ok = 0
  end
  x = call nc_status
  if ne x 0
    ok = 0
  end
  call t_begin ok
  call pr_T_M9_IDLE
  call knl
  ; what this machine needs is loaded, and nothing else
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
  call pr_T_M9_SCAN
  call knl
  if eq w 0
    ; a machine without an adapter: the driver stays out, and can be forgotten
    r = call mod_remove m
    ok = 0
    if eq r 0
      ok = 1
    end
    call t_begin ok
    call pr_T_M9_NODEV
    call knl
    ret
  end
  ; use it
  ok = call s8_ready 1500
  call t_begin ok
  call pr_T_M9_LEASE
  call knl
  ok = call s8_echo 4096 1
  call t_begin ok
  call pr_T_M9_ECHO
  call knl
  ; a loaded module is a service: it cannot be loaded twice or forgotten while it runs, and a fault in it is mended
  r = call mod_load m
  x = call mod_remove m
  ok = 0
  if eq r ME_STATE
    if eq x ME_STATE
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_M9_TWICE
  call knl
  ok = call s8_kill 1
  if ne ok 0
    ok = call s8_echo 2000 2
  end
  call t_begin ok
  call pr_T_M9_CRASH
  call knl
  ; out and in again, three times. The pages free after each taking out are counted: a module that left something behind
  ; would show as fewer each time
  all = 1
  for round 0 3
    ok = call m9_out m
    fr = call pmm_free_count
    st64 v round fr
    call pr_M9_FREE
    call kdec fr
    call knl
    call t_begin ok
    call pr_T_M9_OUT
    call knl
    r = call mod_load m
    ok = 0
    if gt r 0
      ok = call s8_ready 1500
      if ne ok 0
        sd = add round 3
        ok = call s8_echo 4096 sd
      end
    end
    call t_begin ok
    call pr_T_M9_IN
    call knl
  end
  ok = call m9_out m
  fr = call pmm_free_count
  call pr_M9_FREE
  call kdec fr
  call knl
  f0 = ld64 v 0
  if ult fr f0
    ok = 0
  end
  call t_begin ok
  call pr_T_M9_LEAK
  call knl
  ; forget every module: the memory their images took is back, and a forgotten one cannot be loaded
  for i 0 MOD_MAX
    r = call mod_remove i
  end
  h1 = call heap_live
  r = call mod_load m
  ok = 0
  if eq h1 h0
    if eq r ME_STATE
      ok = 1
    end
  end
  call t_begin ok
  call pr_T_M9_FORGET
  call knl
  ; and a package handed in while the system runs is taken in, started and used like the first
  ok = 0
  for i 0 c
    a = call mod_start i
    en = call mod_end i
    len = sub en a
    r = call mod_add a len
    if ge r 0
      nm = call md_get r MD_NAME
      if eq nm 0x74656e
        ok = 1
      end
    end
  end
  if ne ok 0
    n = call mod_scan
    ok = call s8_ready 1500
    if ne ok 0
      ok = call s8_echo 4096 9
    end
  end
  call t_begin ok
  call pr_T_M9_AGAIN
  call knl
endfn
