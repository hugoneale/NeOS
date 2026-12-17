; placeholder, replaced below
fn proc_cr3 pid:i64 -> i64
  ret 0
endfn
fn proc_thread_gone pid:i64 !hw
endfn
fn uproc_fault vec:i64 fa:i64 !hw
endfn
fn syscall_dispatch fa:i64 !hw
endfn
