; N5: bring-up and status. net_status is what the shell's tray reads: 0 no adapter, 1 adapter without an address,
; 2 connected (address leased), 3 connected and the gateway answers.
fn net_init -> i64 !hw
  call tcp_init
  k = call nic_init
  if ne k 0
    call net_set 4 1
    call ip6_init
  end
  ret k
endfn

fn net_status -> i64
  k = call nic_get 0
  if eq k 0
    ret 0
  end
  st = call net_get 4
  if lt st 2
    ret 1
  end
  e = call net_get 9
  if ne e 0
    ret 3
  end
  ret 2
endfn
