static NTB 4096
static NTR 4096
static NTN 64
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
  n = call pci_count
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
  call knl
  st = call net_status
  ok = 0
  if eq st 3
    ok = 1
  end
  call t_begin ok
  call pr_T_NETSTAT
  call pr_N_RTT
  call kdec r
  call knl
  call net_tests2
endfn

; name bytes "neos.test" packed into NTN
fn name_neos -> i64 !hw
  n = static NTN
  st64 n 0 0x74736574
  ; "neos.test" = 6e 65 6f 73 2e 74 65 73 74
  st64 n 0 0x2e736f656e
  st8 n 5 0x74
  st8 n 6 0x65
  st8 n 7 0x73
  st8 n 8 0x74
  a = addr n
  ret a
endfn

fn net_tests2 !hw
  gw = call net_get 2
  ; --- IPv6: router advertisement, global address, neighbour discovery, echo to the router
  ok = call ip6_autoconf 300
  if ne ok 0
    v = call v6a_addr
    rt = add v 32
    ok = call ip6_ping rt 300
  end
  call t_begin ok
  call pr_T_IP6
  call knl
  ; --- UDP echo on the host (10.0.2.2:7001)
  sock = call udp_open 4001
  tb = static NTB
  ta = addr tb
  for i 0 200
    x = mul i 7
    st8 tb i x
  end
  call udp_send gw 4001 7001 ta 200
  nr = static NTR
  ra = addr nr
  n = call udp_recv sock ra 4096 300
  ok = 0
  if eq n 200
    ok = 1
    for i 0 200
      x = ld8 nr i
      y = mul i 7
      y = and y 255
      if ne x y
        ok = 0
      end
    end
  end
  call udp_close sock
  call t_begin ok
  call pr_T_UDP
  call knl
  ; --- DNS through the host-side server (gateway:5353)
  call net_set 3 gw
  call net_set 30 5353
  na = call name_neos
  ip = call dns_resolve na 9
  ok = 0
  if eq ip 0xc0000207
    ok = 1
  end
  call t_begin ok
  call pr_T_DNS
  call knl
  ; the numeric form needs no server
  ; --- TCP client: echo 4096 bytes
  s = call tcp_connect gw 7000
  ok = 0
  if ge s 0
    for i 0 4096
      x = mul i 13
      x = add x 5
      st8 tb i x
    end
    sent = call tcp_send s ta 4096
    got = 0
    while ult got 4096
      r = call tcp_recv s ra 4096 300
      if le r 0
        break
      end
      ; compare as we go
      for i 0 r
        e = add got i
        x = ld8 nr i
        y = mul e 13
        y = add y 5
        y = and y 255
        if ne x y
          got = 100000
        end
      end
      got = add got r
    end
    if eq sent 4096
      if eq got 4096
        ok = 1
      end
    end
    call tcp_close s
  end
  call t_begin ok
  call pr_T_TCP
  call knl
  ; --- TCP to a closed port is refused with a reset
  s = call tcp_connect gw 7999
  ok = 0
  if lt s 0
    ok = 1
  end
  call t_begin ok
  call pr_T_TCPRST
  call knl
  ; --- TCP server on 8080 (the test script connects through a host forward)
  p = 0x767273706374
  x = call cmd_has p 6
  if ne x 0
    ls = call tcp_listen 8080
    call pr_N_LISTEN
    call knl
    ok = 0
    a = call tcp_accept ls 3000
    if ne a 0
      n = call tcp_recv ls ra 64 300
      if gt n 0
        call tcp_send ls ra n
        ok = 1
      end
      call tcp_close ls
    end
    call t_begin ok
    call pr_T_TCPSRV
    call knl
  end
  ; --- the RTL8125 stand-in of tests/qemu-rtl8125 keeps count of what a driver got wrong, at registers the chip does not have
  k = call nic_get 0
  if eq k 4
    call pr_N_R25
    v = call r25_r32 0xfc
    call khex v 8
    call pr_N_R25F
    v = call r25_r32 0xf8
    call khex v 8
    call pr_N_R25D
    v = call r25_g 8
    call kdec v
    call knl
  end
endfn
