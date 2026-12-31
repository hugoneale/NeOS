; For images that carry the adapter layer (kernel/nic.p) but not the hypervisor: no guest, so no guest's network card.
fn hvn_host_send a:i64 ln:i64 -> i64
  ret 0
endfn

fn hvn_host_recv -> i64
  ret 0
endfn
