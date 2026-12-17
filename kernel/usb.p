; USB device enumeration over xHCI: port reset, slot, address, descriptors, configuration, then HID interrupt
; endpoints (kept armed; each report is decoded in hid_event) or mass storage bulk endpoints.

fn ilog2 v:i64 -> i64
  r = 0
  x = v
  while ugt x 1
    x = shr x 1
    r = add r 1
  end
  ret r
endfn

; endpoint context fields into the slot's input context. dci = endpoint number * 2 + direction (IN = 1)
fn ctx_ep slot:i64 dci:i64 ty:i64 mps:i64 iv:i64 ring:i64 !hw
  ic = call xd_get slot 3
  ci = add dci 1
  d0 = shl iv 16
  call ctx_w ic ci 0 d0
  d1 = shl ty 3
  d1 = or d1 6
  m = shl mps 16
  d1 = or d1 m
  call ctx_w ic ci 1 d1
  r1 = or ring 1
  call ctx_w ic ci 2 r1
  rh = shr ring 32
  call ctx_w ic ci 3 rh
  av = and mps 0xffff
  mx = shl av 16
  av = or av mx
  call ctx_w ic ci 4 av
endfn

fn ctx_slot slot:i64 entries:i64 !hw
  ic = call xd_get slot 3
  sp = call xd_get slot 2
  pt = call xd_get slot 1
  d0 = shl sp 20
  e = shl entries 27
  d0 = or d0 e
  call ctx_w ic 1 0 d0
  pn = add pt 1
  d1 = shl pn 16
  call ctx_w ic 1 1 d1
endfn

; reset a port; returns its speed id (1 FS, 2 LS, 3 HS, 4 SS) or 0 when nothing usable is attached
fn usb_port_reset port:i64 -> i64 !hw
  pa = shl port 4
  pa = add pa 0x400
  ps = call xop pa
  c = and ps 1
  if eq c 0
    ret 0
  end
  keep = and ps 0x0e00c3e0
  v = or keep 0x10
  call xopw pa v
  for i 0 2000000
    ps = call xop pa
    r = and ps 0x200000
    if ne r 0
      break
    end
    pause
  end
  ps = call xop pa
  keep = and ps 0x0e00c3e0
  v = or keep 0x00fe0000
  call xopw pa v
  ps = call xop pa
  e = and ps 2
  if eq e 0
    ret 0
  end
  sp = shr ps 10
  sp = and sp 15
  ret sp
endfn

fn usb_mps0 sp:i64 -> i64
  r = 8
  if eq sp 3
    r = 64
  end
  if eq sp 4
    r = 512
  end
  ret r
endfn

; address a device on `port`; returns its slot id, 0 on failure
fn usb_address port:i64 sp:i64 -> i64 !hw
  w3 = shl 9 10
  cc = call xhci_cmd 0 0 w3
  if ne cc 1
    ret 0
  end
  slot = call xs_get 17
  if eq slot 0
    ret 0
  end
  if ugt slot 15
    ret 0
  end
  call xd_set slot 1 port
  call xd_set slot 2 sp
  dev = call dma_page
  call xd_set slot 4 dev
  dc = call xs_get 7
  da = shl slot 3
  da = add da dc
  call mw64 da dev
  ic = call dma_page
  call xd_set slot 3 ic
  buf = call dma_page
  call xd_set slot 6 buf
  rg = call ring_new slot 1
  mps = call usb_mps0 sp
  call xd_set slot 10 mps
  call mw32 ic 0
  ia = add ic 4
  call mw32 ia 3
  call ctx_slot slot 1
  e0 = shl 3 1
  e0 = or e0 0x20
  m = shl mps 16
  e0 = or e0 m
  call ctx_w ic 2 1 e0
  r1 = or rg 1
  call ctx_w ic 2 2 r1
  rh = shr rg 32
  call ctx_w ic 2 3 rh
  call ctx_w ic 2 4 8
  w3 = shl 11 10
  s = shl slot 24
  w3 = or w3 s
  cc = call xhci_cmd ic 0 w3
  if ne cc 1
    ret 0
  end
  call xd_set slot 0 9
  ret slot
endfn

; read the first 8 bytes of the device descriptor and fix endpoint 0's packet size when a full-speed device differs
fn usb_fix_mps slot:i64 -> i64 !hw
  buf = call xd_get slot 6
  cc = call usb_get_desc slot 1 0 0 buf 8
  if ne cc 1
    ret 0
  end
  b7 = add buf 7
  m = call m8 b7
  sp = call xd_get slot 2
  cur = call xd_get slot 10
  if eq sp 4
    ret 1
  end
  if ne m cur
    ic = call xd_get slot 3
    call mw32 ic 0
    ia = add ic 4
    call mw32 ia 2
    mm = shl m 16
    e0 = shl 3 1
    e0 = or e0 0x20
    e0 = or e0 mm
    call ctx_w ic 2 1 e0
    w3 = shl 13 10
    s = shl slot 24
    w3 = or w3 s
    cc = call xhci_cmd ic 0 w3
    call xd_set slot 10 m
    if ne cc 1
      ret 0
    end
  end
  ret 1
endfn

; walk the configuration descriptor at buf: pick the first HID or mass storage interface, remember its endpoints.
; returns the configuration value
fn usb_parse_cfg slot:i64 buf:i64 -> i64 !hw
  a5 = add buf 5
  cv = call m8 a5
  a2 = add buf 2
  tl = call m8 a2
  a3 = add buf 3
  th = call m8 a3
  th = shl th 8
  tl = or tl th
  if ugt tl 1000
    tl = 1000
  end
  p = 0
  have = 0
  cur = 0
  while ult p tl
    a = add buf p
    a1 = add a 1
    l = call m8 a
    ty = call m8 a1
    if eq l 0
      break
    end
    if eq ty 4
      cur = 0
      a5 = add a 5
      cl = call m8 a5
      a6 = add a 6
      sc = call m8 a6
      a7 = add a 7
      pr = call m8 a7
      if eq have 0
        if eq cl 3
          have = 1
          cur = 1
          a2 = add a 2
          ifn = call m8 a2
          call xd_set slot 11 ifn
          call xd_set slot 0 8
          if eq sc 1
            call xd_set slot 13 1
            if eq pr 1
              call xd_set slot 0 1
            end
            if eq pr 2
              call xd_set slot 0 2
            end
          end
        end
        if eq cl 8
          if eq sc 6
            if eq pr 0x50
              have = 1
              cur = 1
              a2 = add a 2
              ifn = call m8 a2
              call xd_set slot 11 ifn
              call xd_set slot 0 5
            end
          end
        end
      end
    end
    if eq ty 0x21
      if ne cur 0
        a7 = add a 7
        lo = call m8 a7
        a8 = add a 8
        hi = call m8 a8
        hi = shl hi 8
        lo = or lo hi
        call xd_set slot 12 lo
      end
    end
    if eq ty 5
      if ne cur 0
        a2 = add a 2
        ea = call m8 a2
        a3 = add a 3
        at = call m8 a3
        a4 = add a 4
        ml = call m8 a4
        a5 = add a 5
        mh = call m8 a5
        mh = shl mh 8
        ml = or ml mh
        a6 = add a 6
        iv = call m8 a6
        num = and ea 15
        num = shl num 1
        tt = and at 3
        dirin = and ea 0x80
        if eq tt 3
          if ne dirin 0
            dci = add num 1
            call xd_set slot 5 dci
            call xd_set slot 24 ml
            call xd_set slot 23 iv
          end
        end
        if eq tt 2
          if ne dirin 0
            dci = add num 1
            call xd_set slot 8 dci
            call xd_set slot 25 ml
          else
            call xd_set slot 9 num
          end
        end
      end
    end
    p = add p l
  end
  ret cv
endfn

fn usb_ep_interval slot:i64 iv:i64 -> i64
  sp = call xd_get slot 2
  r = 0
  if uge sp 3
    r = sub iv 1
    if lt r 0
      r = 0
    end
    if gt r 15
      r = 15
    end
  else
    m = mul iv 8
    r = call ilog2 m
    if gt r 10
      r = 10
    end
  end
  ret r
endfn

; configure endpoints for HID (one interrupt IN) or mass storage (bulk IN and OUT)
fn usb_config_eps slot:i64 -> i64 !hw
  kind = call xd_get slot 0
  ic = call xd_get slot 3
  buf = call xd_get slot 6
  w = phys ic 4096
  for i 0 512
    st64 w i 0
  end
  if eq kind 5
    di = call xd_get slot 8
    dout = call xd_get slot 9
    mi = call xd_get slot 25
    dd = add dout 0
    if eq di 0
      ret 0
    end
    if eq dd 0
      ret 0
    end
    mx = di
    if gt dd mx
      mx = dd
    end
    call mw32 ic 0
    af = or 1 0
    s1 = shl 1 di
    s2 = shl 1 dd
    af = or af s1
    af = or af s2
    ia = add ic 4
    call mw32 ia af
    call ctx_slot slot mx
    ri = call ring_new slot di
    ro = call ring_new slot dd
    call ctx_ep slot di 6 mi 0 ri
    call ctx_ep slot dd 2 mi 0 ro
  else
    di = call xd_get slot 5
    if eq di 0
      ret 0
    end
    ml = call xd_get slot 24
    iv = call xd_get slot 23
    ev = call usb_ep_interval slot iv
    call mw32 ic 0
    af = shl 1 di
    af = or af 1
    ia = add ic 4
    call mw32 ia af
    call ctx_slot slot di
    ri = call ring_new slot di
    call ctx_ep slot di 7 ml ev ri
  end
  w3 = shl 12 10
  s = shl slot 24
  w3 = or w3 s
  cc = call xhci_cmd ic 0 w3
  if ne cc 1
    ret 0
  end
  ret 1
endfn

; arm the interrupt endpoint: one report TRB
fn hid_arm slot:i64 !hw
  di = call xd_get slot 5
  buf = call xd_get slot 6
  rb = add buf 2048
  ml = call xd_get slot 24
  x = call ring_push slot di rb ml 0 0x424
  call xdoorbell slot di
endfn

fn hid_event slot:i64 dci:i64 cc:i64 !hw
  if ugt slot 15
    ret
  end
  kind = call xd_get slot 0
  if ugt kind 4
    ret
  end
  if eq kind 0
    ret
  end
  di = call xd_get slot 5
  if ne di dci
    ret
  end
  ok = 0
  if eq cc 1
    ok = 1
  end
  if eq cc 13
    ok = 1
  end
  if eq ok 0
    ret
  end
  buf = call xd_get slot 6
  rb = add buf 2048
  ml = call xd_get slot 24
  res = call xs_get 23
  n = sub ml res
  call hid_report slot rb n
  call hid_arm slot
endfn

; bring one attached device into service
fn usb_fail step:i64 !hw
  call pr_USBFAIL
  call khex step 2
  call knl
endfn

fn usb_attach port:i64 sp:i64 !hw
  slot = call usb_address port sp
  if eq slot 0
    call usb_fail 1
    ret
  end
  ok = call usb_fix_mps slot
  if eq ok 0
    call usb_fail 2
    ret
  end
  buf = call xd_get slot 6
  cc = call usb_get_desc slot 2 0 0 buf 9
  if ne cc 1
    call usb_fail 3
    ret
  end
  a2 = add buf 2
  tl = call m8 a2
  a3 = add buf 3
  th = call m8 a3
  th = shl th 8
  tl = or tl th
  if ugt tl 1024
    tl = 1024
  end
  cc = call usb_get_desc slot 2 0 0 buf tl
  if ne cc 1
    call usb_fail 4
    ret
  end
  cv = call usb_parse_cfg slot buf
  kind = call xd_get slot 0
  if eq kind 9
    call usb_fail 5
    ret
  end
  cc = call usb_set_config slot cv
  if ne cc 1
    call usb_fail 6
    ret
  end
  ifn = call xd_get slot 11
  if eq kind 5
    ok = call usb_config_eps slot
    if eq ok 0
      call xd_set slot 0 9
      call usb_fail 7
      ret
    end
    call usbms_init slot
    ret
  end
  ; HID: boot devices use boot protocol, the rest are described by their report descriptor
  bp = call xd_get slot 13
  if ne bp 0
    x = call usb_class_if slot 0x0b 0 ifn
    x = call usb_class_if slot 0x0a 0 ifn
  else
    rl = call xd_get slot 12
    if ugt rl 1000
      rl = 1000
    end
    cc = call usb_get_desc slot 0x22 0 ifn buf rl
    if ne cc 1
      call xd_set slot 0 9
      call usb_fail 9
      ret
    end
    call hid_parse slot buf rl
    k = call hid_classify slot
    if eq k 0
      call xd_set slot 0 9
      call usb_fail 10
      ret
    end
    call xd_set slot 0 k
    x = call usb_class_if slot 0x0a 0 ifn
  end
  ok = call usb_config_eps slot
  if eq ok 0
    call xd_set slot 0 9
    call usb_fail 11
    ret
  end
  call hid_arm slot
endfn

fn usb_report_attach slot:i64 !hw
  k = call xd_get slot 0
  call pr_USBX
  if eq k 1
    call pr_USBKBD
  end
  if eq k 2
    call pr_USBMOUSE
  end
  if eq k 3
    call pr_USBTAB
  end
  if eq k 4
    call pr_USBPAD
  end
  if eq k 5
    call pr_USBMS
    s = call xd_get slot 14
    call kdec s
  end
  call knl
endfn

; find and start every device on the root hub ports
fn usb_enumerate !hw
  mp = call xs_get 6
  n = 0
  for port 0 mp
    sp = call usb_port_reset port
    if ne sp 0
      before = call xs_get 27
      call usb_attach port sp
      n = add n 1
    end
  end
  call xs_set 27 n
  for s 1 16
    k = call xd_get s 0
    if ne k 0
      if ne k 9
        call usb_report_attach s
      end
    end
  end
endfn
