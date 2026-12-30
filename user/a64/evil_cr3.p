target user
; user program for the NeOS kernel tests, the AArch64 version of user/evil_cr3.p: it asks the processor for the address of
; the page tables, which only the kernel may. That ends it.
fn main -> i64 !hw !os
  x = mrs ttbr0_el1
  ret x
endfn
