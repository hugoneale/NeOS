; kernel/ktestbox.p: the sealed box (kernel/box.p) with the smallest guest there is (user/box.p)
fn box_run may:i64 -> i64 !hw
  f = call irq_save
  p = call proc_create UI_BOX 0
  if gt p 0
    call uv_set p UV_MAY may
  end
  call irq_restore f
  r = call proc_wait p 600
  ret r
endfn

fn box_tests !hw
  r = call box_run UR_BOX
  ok = 0
  if eq r 42
    ok = 1
  end
  call t_begin ok
  call pr_T_BOX1
  call knl
  ; the steps of user/box.p that show this are 5, 6 and 11: any other number fails the first line too
  call t_begin ok
  call pr_T_BOX2
  call knl
  r = call box_run 0
  ok = 0
  if eq r 9
    ok = 1
  end
  call t_begin ok
  call pr_T_BOX3
  call knl
endfn
