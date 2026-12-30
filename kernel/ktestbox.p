; kernel/ktestbox.p: the sealed box (kernel/box.p) with the smallest guest there is (user/box.p), and then with Windows programs:
; user/wintest is box/win.p with the programs of tests/win (tools/genbox.py), and its exit status names the first check that failed
fn box_run img:i64 may:i64 -> i64 !hw
  f = call irq_save
  p = call proc_create img 0
  if gt p 0
    call uv_set p UV_MAY may
  end
  call irq_restore f
  r = call proc_wait p 600
  ret r
endfn

fn box_tests !hw
  r = call box_run UI_BOX UR_BOX
  ok = 0
  if eq r 42
    ok = 1
  end
  call t_begin ok
  call pr_T_BOX1
  call knl
  ; the steps of user/box.p that show this are 5, 6, 11, 13 and 14: any other number fails the first line too
  call t_begin ok
  call pr_T_BOX2
  call knl
  r = call box_run UI_BOX 0
  ok = 0
  if eq r 9
    ok = 1
  end
  call t_begin ok
  call pr_T_BOX3
  call knl
  r = call box_run UI_WINTEST UR_BOX
  ok = 0
  if eq r 42
    ok = 1
  end
  call t_begin ok
  call pr_T_BOX4
  if eq ok 0
    call kdec r
  end
  call knl
  ; checks 6 to 20 of the same run
  call t_begin ok
  call pr_T_BOX5
  call knl
  r = call box_run UI_WINTEST 0
  ok = 0
  if eq r 9
    ok = 1
  end
  call t_begin ok
  call pr_T_BOX6
  call knl
endfn
