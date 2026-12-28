; The virtual Wi-Fi radio of kernel/wifi.p is not in the network service yet: the adapter layer asks whether it is on, and it is not.
fn wg i:i64 -> i64
  ret 0
endfn

fn wl_tx_eth a:i64 ln:i64 -> i64
  ret 0
endfn

fn wl_rx n:i64 -> i64
  ret 0
endfn
