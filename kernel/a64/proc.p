; Programs on AArch64 are kernel/proc.p. A program's table base carries the process's number, so the processor keeps its
; translations apart from the others' without forgetting them at every switch.
fn proc_cr3 p:i64 -> i64
  r = call pget p P_PML4
  a = shl p 48
  r = or r a
  ret r
endfn

fn uproc_fault vec:i64 fa:i64 !hw
  t = call cur_tid
  pid = call tget t T_PROC
  f = phys fa FRAME_BYTES
  call pr_UFAULT
  call kdec pid
  call putc 32
  call pr_VEC
  call khex vec 2
  call putc 32
  call pr_RIP
  rip = ld64 f F_RIP
  call khex rip 16
  call putc 32
  call pr_CR2
  call pr_EQ
  x = ld64 f F_FAR
  call khex x 16
  call knl
  call pset pid P_FAULT vec
  ; what the processor held: the 21 words the report reads (shell/report.p), then the address it touched and the time
  c = static UCRASH
  o = shl pid 5
  for i 0 21
    v = ld64 f i
    j = add o i
    st64 c j v
  end
  j = add o UC_CR2
  st64 c j x
  j = add o UC_AT
  v = call ticks_now
  st64 c j v
  j = add o UC_NR
  v = call pget pid P_NR
  st64 c j v
  e = sub 0 vec
  e = sub e 1000
  call proc_end pid e fa
endfn
