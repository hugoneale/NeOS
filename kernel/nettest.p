; Network boot tests (run with the `nettest` kernel switch; tests/test_net.py boots QEMU with a NIC and host-side
; servers on 10.0.2.2).
fn print_ip v:i64 !hw
  for i 0 4
    s = sub 3 i
    s = shl s 3
    x = shr v s
    x = and x 255
    call kdec x
    if ne i 3
      call putc 46
    end
  end
endfn

fn net_tests !hw
  p = 0x7473657474656e
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  k = call net_init
  if eq k 0
    call pr_N_NONE
    call knl
    call t_begin 0
    call pr_T_NICUP
    call knl
    ret
  end
  call pr_N_PCI
  n = call pci_get 0
  call kdec n
  call pr_N_NIC
  call kdec k
  call pr_N_MAC
  for i 0 6
    b = call nic_mac_byte i
    call khex b 2
  end
  call knl
  call t_begin 1
  call pr_T_NICUP
  call knl
  ok = call dhcp_run
  call t_begin ok
  call pr_T_DHCP
  call knl
  call pr_N_IP
  v = call net_get 0
  call print_ip v
  call pr_N_MASK
  v = call net_get 1
  call print_ip v
  call pr_N_GW
  v = call net_get 2
  call print_ip v
  call pr_N_DNS
  v = call net_get 3
  call print_ip v
  call knl
  gw = call net_get 2
  ok = call net_prep gw
  call t_begin ok
  call pr_T_ARP
  call knl
  r = call net_ping gw 300
  ok = 0
  if ne r 0
    ok = 1
  end
  call t_begin ok
  call pr_T_PING
  call pr_N_RTT
  call kdec r
  call knl
endfn
