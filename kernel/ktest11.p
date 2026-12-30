; Boot test for the USB driver as a module outside the kernel (the `usbmod` kernel switch; tests/test_usbmod.py boots QEMU with an
; xHCI controller, a keyboard and a stick, and hands the kernel build/mod/usb.mod as a boot module). The kernel's own USB code
; stays out of this run. The module is taken in and started because the machine has a controller. Then: the stick is written
; and read back through it, keys typed on the host arrive, the driver is ended twice in the middle of writes and by a fault
; while a key is held (the key is let go, every block reads back right), and it is taken out and loaded again twice while a
; counting thread never misses a beat; each time the same drive is found again and holds what was written.
static M11 64

; is the first xHCI controller still allowed to write memory by itself (bus mastering); -1 when there is none
fn m11_master -> i64 !hw
  i = call pci_find 0x0c0330 0
  if lt i 0
    ret -1
  end
  b = call pci_get i 0
  c = call pci_r16 b 4
  c = shr c 2
  c = and c 1
  ret c
endfn

; wait until the service has found a drive and it has its place here; 1 when it has within `ticks`
fn m11_drive ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    r = call uc_refresh
    at = call ucd_get 0 1
    if ne at 0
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

; 8 sectors of drive 0 at lba, filled from seed
fn m11_write lba:i64 seed:i64 -> i64 !hw
  a = static BT1
  for i 0 512
    x = mul i 2654435761
    x = add x seed
    x = and x 0xffffffff
    st64 a i x
  end
  rc = call uc_rw 0 1 lba 8 a
  ret rc
endfn

; 1 when the 8 sectors at lba are what m11_write put there
fn m11_right lba:i64 seed:i64 -> i64 !hw
  b = static BT2
  for i 0 512
    st64 b i 0
  end
  rc = call uc_rw 0 0 lba 8 b
  if ne rc 0
    ret 0
  end
  ok = 1
  for i 0 512
    x = mul i 2654435761
    x = add x seed
    x = and x 0xffffffff
    y = ld64 b i
    if ne x y
      ok = 0
    end
  end
  ret ok
endfn

; wait for byte c in the keyboard ring; 1 when it came within `ticks`. Every byte that comes is shown
fn m11_key c:i64 ticks:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    k = call kbd_read
    if ge k 0
      call putc 75
      call khex k 2
      call knl
      if eq k c
        ret 1
      end
    else
      now = call ticks_now
      dt = sub now t0
      if ugt dt ticks
        break
      end
      call sched_sleep 1
    end
  end
  ret 0
endfn

; take the module out and look at what is left of it; 1 when nothing is
fn m11_out m:i64 -> i64 !hw
  c = static S8C
  sv = call svc_find 0x627375
  pid = call sv_get sv SV_PID
  gen = call pget pid P_GEN
  n0 = ld64 c 0
  t0 = call ticks_now
  r = call mod_unload m
  ok = 1
  if ne r 0
    ok = 0
  end
  x = call svc_find 0x627375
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
  ; the controller was told to keep its hands off memory
  b = call m11_master
  if ne b 0
    ok = 0
  end
  ; the watcher leaves it out, and asking gets a plain no
  call sched_sleep 150
  x = call svc_find 0x627375
  if ge x 0
    ok = 0
  end
  x = call uc_refresh
  if eq x 0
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

fn usbmod_tests !hw
  p = 0x646f6d627375
  x = call cmd_has p 6
  if eq x 0
    ret
  end
  v = static M11
  cnt = static S8C
  e = fnaddr s8_count
  t = call thread_create e 0 1
  e = fnaddr svc_thread
  t = call thread_create e 0 1
  call pci_scan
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
  m = call mod_find 0x627375
  ok = 0
  if ge m 0
    ok = 1
  end
  call t_begin ok
  call pr_T_M11_KNOWN
  call knl
  if lt m 0
    ret
  end
  ; known is not running: nobody answers, and the controller has not been touched
  ok = 1
  x = call uc_refresh
  if eq x 0
    ok = 0
  end
  call t_begin ok
  call pr_T_M11_IDLE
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
  call pr_T_M11_SCAN
  call knl
  if eq w 0
    r = call mod_remove m
    ok = 0
    if eq r 0
      ok = 1
    end
    call t_begin ok
    call pr_T_M11_NODEV
    call knl
    ret
  end
  ; the driver finds the controller and what is plugged in
  ok = call uc_ready 1500
  nc = call uc_stat 4
  nd = call uc_stat 5
  call pr_M11_FOUND
  call kdec nc
  call putc 32
  call kdec nd
  call knl
  if eq nc 0
    ok = 0
  end
  if eq nd 0
    ok = 0
  end
  call t_begin ok
  call pr_T_M11_FOUND
  call knl
  ; the stick: written and read back through the service
  ok = call m11_drive 1000
  if ne ok 0
    rc = call m11_write 256 7
    if ne rc 0
      ok = 0
    end
    x = call m11_right 256 7
    if eq x 0
      ok = 0
    end
  end
  call t_begin ok
  call pr_T_M11_DRIVE
  call knl
  ; keys typed on the host arrive in the keyboard ring: 'a' down (1c), then up (f0 1c)
  call pr_M11_TYPE
  call knl
  ok = call m11_key 0x1c 2000
  if ne ok 0
    ok = call m11_key 0xf0 500
  end
  if ne ok 0
    ok = call m11_key 0x1c 500
  end
  call t_begin ok
  call pr_T_M11_KEYS
  call knl
  ; the driver is ended twice in the middle of 120 writes: each drive is found again, every block reads back right, and the
  ; counting thread went on
  sv = call svc_find 0x627375
  r0 = call sv_get sv SV_RESTARTS
  e0 = call uc_stat 2
  n0 = ld64 cnt 0
  t0 = call ticks_now
  call uc_arm 2
  ok = 1
  for i 0 120
    lba = shl i 3
    lba = add lba 512
    sd = add i 100
    rc = call m11_write lba sd
    if ne rc 0
      ok = 0
    end
  end
  call uc_arm 0
  call uc_flush
  good = 0
  for i 0 120
    lba = shl i 3
    lba = add lba 512
    sd = add i 100
    x = call m11_right lba sd
    good = add good x
  end
  t1 = call ticks_now
  n1 = ld64 cnt 0
  r1 = call sv_get sv SV_RESTARTS
  e1 = call uc_stat 2
  call pr_M11_ENDS
  x = sub r1 r0
  call kdec x
  call pr_M11_GOOD
  call kdec good
  call pr_M11_ASKED
  x = sub e1 e0
  call kdec x
  call knl
  if ne good 120
    ok = 0
  end
  x = sub r1 r0
  if ne x 2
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
  call t_begin ok
  call pr_T_M11_ENDS
  call knl
  ; a fault while a key is held: the key is let go by the kernel, the watcher starts the driver again, and the drive is back
  call pr_M11_HOLD
  call knl
  ok = call m11_key 0x32 2000
  if ne ok 0
    sv = call svc_find 0x627375
    call svc_kill sv 1
    ok = call m11_key 0xf0 300
    if ne ok 0
      ok = call m11_key 0x32 100
    end
  end
  call t_begin ok
  call pr_T_M11_HELD
  call knl
  call sched_sleep 50
  ok = call m11_drive 1500
  if ne ok 0
    ok = call m11_right 256 7
  end
  sv = call svc_find 0x627375
  how = call sv_get sv SV_HOW
  if ne how 1
    ok = 0
  end
  call t_begin ok
  call pr_T_M11_CRASH
  call knl
  ; out and in again, twice, and out once more. The pages free after each taking out are counted
  for round 0 2
    ok = call m11_out m
    fr = call pmm_free_count
    st64 v round fr
    call pr_M9_FREE
    call kdec fr
    call knl
    call t_begin ok
    call pr_T_M11_OUT
    call knl
    r = call mod_load m
    ok = 0
    if gt r 0
      ok = call m11_drive 1500
      if ne ok 0
        sd = add round 40
        rc = call m11_write 264 sd
        if ne rc 0
          ok = 0
        end
        x = call m11_right 264 sd
        if eq x 0
          ok = 0
        end
        x = call m11_right 256 7
        if eq x 0
          ok = 0
        end
      end
    end
    call t_begin ok
    call pr_T_M11_IN
    call knl
  end
  ; a key typed after all that still arrives
  call pr_M11_TYPE
  call knl
  ok = call m11_key 0x1c 2000
  call t_begin ok
  call pr_T_M11_KEYS2
  call knl
  ok = call m11_out m
  fr = call pmm_free_count
  call pr_M9_FREE
  call kdec fr
  call knl
  f0 = ld64 v 0
  if ult fr f0
    ok = 0
  end
  call t_begin ok
  call pr_T_M11_LEAK
  call knl
endfn
