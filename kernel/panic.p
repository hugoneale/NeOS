; Kernel panics that are not CPU exceptions: a one-block bundle with a reason code, then halt.
; reasons: 1 heap block corrupt or freed twice, 2 frame freed twice, 3 out of memory, 4 bad capability,
; 5 scheduler state, 6 stack overflow, 7 kernel lock misuse (released too often, or a context switch while it is held)
fn kpanic reason:i64 !hw
  cli
  call scl_on 1500
  call knl
  call pr_PANIC
  call knl
  call pr_REASON
  call khex reason 2
  call putc 32
  if eq reason 1
    call pr_R_HEAP
  end
  if eq reason 2
    call pr_R_FRAME
  end
  if eq reason 3
    call pr_R_OOM
  end
  if eq reason 4
    call pr_R_CAP
  end
  if eq reason 5
    call pr_R_SCHED
  end
  if eq reason 7
    call pr_R_KLOCK
  end
  call knl
  call pr_PANIC_END
  call knl
  call kstop_note 2 reason 0 0 0 0
  call kexit 9
endfn
