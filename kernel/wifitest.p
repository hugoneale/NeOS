; W4: boot test of the Wi-Fi station, run with the command line switch "wifitest" (and "wifibad" for a wrong passphrase)
; against tests/wifi_ap.py. Prints KAT lines the test script checks.
static WLN 32
static WLP 32

fn wifi_tests !hw
  p = 0x7473657469666977
  x = call cmd_has p 8
  if eq x 0
    ret
  end
  k = call net_init
  call kat_head 119 110 107
  call khex k 1
  call knl
  if eq k 0
    ret
  end
  sb = static WLN
  sa = addr sb
  st64 sb 0 0x62614c2d534f654e
  pb = static WLP
  pa = addr pb
  st64 pb 0 0x6170772d736f656e
  st64 pb 1 0x6b6f2d32
  bad = 0x64616269666977
  y = call cmd_has bad 7
  if ne y 0
    st64 pb 1 0x6f6e2d32
  end
  n = call wifi_scan 150
  call kat_head 119 115 99
  call khex n 1
  call knl
  r = call wifi_connect sa 8 pa 12 400
  call kat_head 119 99 111
  call khex r 1
  call knl
  st = call wifi_get 0
  call kat_head 119 115 116
  call khex st 1
  call knl
  fc = call wifi_get 8
  call kat_head 119 102 99
  call khex fc 1
  call knl
  if eq r 0
    ret
  end
  ok = call dhcp_run
  call kat_head 119 100 104
  call khex ok 1
  call knl
  ip = call net_get 0
  call kat_head 119 105 112
  call khex ip 8
  call knl
  gw = call net_get 2
  rt = call net_ping gw 300
  call kat_head 119 112 103
  x = 0
  if ne rt 0
    x = 1
  end
  call khex x 1
  call knl
  ; let the access point inject a replayed and a corrupted frame, then count what was dropped
  t0 = call kst_get 2
  lim = add t0 150
  loop
    call net_poll
    now = call kst_get 2
    if uge now lim
      break
    end
    pause
  end
  d = call wifi_get 9
  call kat_head 119 100 114
  call khex d 1
  call knl
  q = call wifi_get 10
  call kat_head 119 100 99
  x = 0
  if ugt q 2
    x = 1
  end
  call khex x 1
  call knl
endfn
