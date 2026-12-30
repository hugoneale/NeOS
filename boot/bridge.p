; boot/bridge.p: the one place where a message for an online AI service leaves NeOS (roadmap 5.7; ai/bridge.p says what may
; be in it and who allowed it). Runs in the network thread, which alone touches the network. When the user has said Allow
; (BRG word 1 is 2) the request ai/bridge.p wrote goes out over HTTPS (kernel/https.p: the certificate is checked up to a
; root NeOS carries, for the name the request is for) and the answer is left in BRR. The request held the key: it is wiped here.
; On the debug console: 'X' and what came of it (0 an answer, 1 no address for the name, 2 no connection, 3 the certificate
; was refused, 4 no answer).
fn bridge_round !hw
  g = static BRG
  st = ld64 g 1
  if ne st 2
    ret
  end
  st64 g 1 3
  call bridge_test_root
  h = static BRH
  q = static BRQ
  r = static BRR
  ha = addr h
  qa = addr q
  ra = addr r
  hn = ld64 g 19
  port = ld64 g 20
  rn = ld64 g 3
  t0 = call tl_now
  call https_room 16000
  call https_waits 40
  code = call https_send ha hn port qa rn ra
  call https_waits 0
  far = call https_info 0
  got = call https_info 3
  why = 0
  if ult far 5
    why = far
  end
  if eq far 0
    why = 1
  end
  t1 = call tl_now
  ms = sub t1 t0
  ms = mul ms 10
  for i 0 1024
    st64 q i 0
  end
  st64 g 5 code
  st64 g 25 got
  st64 g 4 why
  st64 g 17 ms
  mf = call irq_save
  outb 0xe9 88
  c = add why 48
  outb 0xe9 c
  call irq_restore mf
  nx = 4
  if ne why 0
    nx = 5
  end
  st64 g 1 nx
endfn
