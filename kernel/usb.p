; USB devices over xHCI: ports of the controller and of hubs, reset, slot, address, descriptors, configuration, then HID interrupt
; endpoints (kept armed; each report is decoded in usb_event), mass storage bulk endpoints, or a hub's own ports.
; Devices may come and go while the system runs: the USB thread calls usb_service, which looks at every port that reported a change.
static UPF 1024
; UPF bytes: (controller, port) was tried and gave nothing usable; forgotten when the port empties

fn ilog2 v:i64 -> i64
  r = 0
  x = v
  while ugt x 1
    x = shr x 1
    r = add r 1
  end
  ret r
endfn

; ---- units ----
; a free unit for controller c, zeroed; 0 when all are taken
fn unit_new c:i64 -> i64
  r = 0
  for u 1 USB_UNITS
    k = call xd_get u 47
    if eq k 0
      ; unit 15 is the stand-in the HID self tests decode with
      if ne u 15
        if eq r 0
          r = u
        end
      end
    end
  end
  if eq r 0
    ret 0
  end
  for i 0 64
    call xd_set r i 0
  end
  call xd_set r 47 1
  call xd_set r 32 c
  call xd_set r 34 r
  ret r
endfn

; the device on port `port` of hub unit h (0 = the controller itself) of controller c; 0 when none
fn usb_child c:i64 h:i64 port:i64 -> i64
  r = 0
  for u 1 USB_UNITS
    k = call xd_get u 47
    if ne k 0
      o = call xd_get u 34
      if eq o u
        uc = call xd_get u 32
        uh = call xd_get u 35
        up = call xd_get u 36
        if eq uc c
          if eq uh h
            if eq up port
              r = u
            end
          end
        end
      end
    end
  end
  ret r
endfn

; endpoint context fields into the unit's input context. dci = endpoint number * 2 + direction (IN = 1)
fn ctx_ep u:i64 dci:i64 ty:i64 mps:i64 iv:i64 ring:i64 !hw
  ci = add dci 1
  d0 = shl iv 16
  call ctx_w u ci 0 d0
  d1 = shl ty 3
  d1 = or d1 6
  mp = and mps 0x7ff
  m = shl mp 16
  d1 = or d1 m
  call ctx_w u ci 1 d1
  r1 = or ring 1
  call ctx_w u ci 2 r1
  rh = shr ring 32
  call ctx_w u ci 3 rh
  mx = shl mp 16
  av = or mp mx
  call ctx_w u ci 4 av
endfn

; the slot context: where the device sits (route through hubs, controller port), its speed, and for a hub its ports
fn ctx_slot u:i64 entries:i64 !hw
  o = call xd_get u 34
  sp = call xd_get o 2
  d0 = call xd_get o 37
  s = shl sp 20
  d0 = or d0 s
  hub = call xd_get o 40
  hb = shl hub 26
  d0 = or d0 hb
  e = shl entries 27
  d0 = or d0 e
  call ctx_w u 1 0 d0
  pn = call xd_get o 38
  pn = add pn 1
  d1 = shl pn 16
  np = call xd_get o 39
  np = shl np 24
  d1 = or d1 np
  call ctx_w u 1 1 d1
  d2 = call xd_get o 41
  tp = call xd_get o 42
  tp = shl tp 8
  d2 = or d2 tp
  tt = call xd_get o 46
  tt = shl tt 16
  d2 = or d2 tt
  call ctx_w u 1 2 d2
endfn

; ---- ports of the controller ----
fn portsc c:i64 port:i64 -> i64 !hw
  pa = shl port 4
  pa = add pa 0x400
  ps = call xop c pa
  ret ps
endfn

; write the port register: the bits that must stay as they are, plus `bits`
fn portsc_w c:i64 port:i64 bits:i64 !hw
  pa = shl port 4
  pa = add pa 0x400
  ps = call xop c pa
  keep = and ps 0x0e00c3e0
  v = or keep bits
  call xopw c pa v
endfn

; wait up to 500 ms for one of the bits `m` in the port register
fn portsc_wait c:i64 port:i64 m:i64 !hw
  for i 0 250
    ps = call portsc c port
    r = and ps m
    if ne r 0
      break
    end
    call usb_ms 2
  end
endfn

; reset a port; returns its speed id (1 FS, 2 LS, 3 HS, 4 and up SS) or 0 when nothing usable is attached
fn usb_port_reset c:i64 port:i64 -> i64 !hw
  ps = call portsc c port
  k = and ps 1
  if eq k 0
    ret 0
  end
  sp = shr ps 10
  sp = and sp 15
  en = and ps 2
  fast = 0
  if ne en 0
    if uge sp 4
      ; a USB 3 device comes up by itself
      fast = 1
    end
  end
  if eq fast 0
    call portsc_w c port 0x10
    call portsc_wait c port 0x200000
    ps = call portsc c port
    en = and ps 2
    k = and ps 1
    if eq en 0
      if ne k 0
        ; a USB 3 port that got stuck comes back with a warm reset
        call portsc_w c port 0x80000000
        call portsc_wait c port 0x80000
      end
    end
  end
  call portsc_w c port 0x00fe0000
  ps = call portsc c port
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
  if uge sp 4
    r = 512
  end
  ret r
endfn

; ---- taking a device away ----
; give the slot back to the controller and forget every unit of the device
fn usb_drop u:i64 !hw
  ; a drive first: whoever is in the middle of a read or write on it stops waiting, before the controller is asked anything
  for t 1 USB_UNITS
    k = call xd_get t 47
    o = call xd_get t 34
    kd = call xd_get t 0
    if ne k 0
      if eq o u
        if eq kd 5
          call usbms_gone t
        end
      end
    end
  end
  c = call xd_get u 32
  slot = call xd_get u 33
  ok = 1
  if ne slot 0
    cc = call xhci_slot_cmd u XCMD_DISABLE_SLOT 0 0
    if ne cc 1
      ok = 0
    end
    call slu_set c slot 0
  end
  for t 1 USB_UNITS
    k = call xd_get t 47
    o = call xd_get t 34
    if ne k 0
      if eq o u
        if ne t u
          call unit_forget t ok
        end
      end
    end
  end
  if ne ok 0
    if ne slot 0
      dc = call xs_get c 7
      da = shl slot 3
      da = add da dc
      call mw64 da 0
    end
    pg = call xd_get u 4
    if ne pg 0
      call pmm_free pg
    end
    pg = call xd_get u 3
    if ne pg 0
      call pmm_free pg
    end
  end
  call unit_forget u ok
endfn

; one unit's own frames go back (only when the controller has let go of them) and its entry is cleared
fn unit_forget t:i64 ok:i64 !hw
  kind = call xd_get t 0
  if eq kind 1
    ; keys held when the keyboard went are let go
    buf = call xd_get t 6
    if ne buf 0
      rb = add buf 2048
      call mw64 rb 0
      call hid_kbd t rb
    end
  end
  if eq kind 5
    call usbms_gone t
  end
  if uge kind 10
    if ule kind 12
      call pad_gone t
    end
  end
  ms = call ug_get 1
  if eq ms t
    call ug_set 1 0
  end
  if ne ok 0
    pg = call xd_get t 6
    if ne pg 0
      call pmm_free pg
    end
    pg = call xd_get t 28
    if eq kind 5
      if ne pg 0
        call pmm_free pg
      end
    end
  end
  for i 0 64
    call xd_set t i 0
  end
endfn

; a device was pulled out: everything behind it (when it is a hub) goes first
fn usb_detach u:i64 !hw
  hub = call xd_get u 40
  if ne hub 0
    for t 1 USB_UNITS
      k = call xd_get t 47
      if ne k 0
        o = call xd_get t 34
        h = call xd_get t 35
        if eq o t
          if eq h u
            call usb_detach t
          end
        end
      end
    end
  end
  call usb_drop u
  n = call ug_get 4
  if ugt n 0
    n = sub n 1
    call ug_set 4 n
  end
  call pr_USBX
  call pr_USBGONE
  call knl
endfn

; ---- bringing a device in ----
; address a device at `port` of hub h (0 = the controller); returns its unit, 0 on failure
fn usb_address c:i64 h:i64 port:i64 sp:i64 -> i64 !hw
  w3 = shl XCMD_ENABLE_SLOT 10
  cc = call xhci_cmd c 0 0 w3
  if ne cc 1
    ret 0
  end
  slot = call xs_get c 17
  if eq slot 0
    ret 0
  end
  u = call unit_new c
  if eq u 0
    ret 0
  end
  call xd_set u 33 slot
  call xd_set u 35 h
  call xd_set u 36 port
  call xd_set u 1 port
  call xd_set u 2 sp
  if eq h 0
    call xd_set u 38 port
  else
    rp = call xd_get h 38
    call xd_set u 38 rp
    depth = call xd_get h 43
    route = call xd_get h 37
    pn = port
    if ugt pn 15
      pn = 15
    end
    sh = shl depth 2
    pn = shl pn sh
    route = or route pn
    call xd_set u 37 route
    depth = add depth 1
    call xd_set u 43 depth
    if ult sp 3
      ; a slow device behind a fast hub is reached through that hub's translator
      hs = call xd_get h 2
      if eq hs 3
        hslot = call xd_get h 33
        call xd_set u 41 hslot
        call xd_set u 42 port
      else
        x = call xd_get h 41
        call xd_set u 41 x
        x = call xd_get h 42
        call xd_set u 42 x
      end
    end
  end
  call slu_set c slot u
  dev = call dma_page
  call xd_set u 4 dev
  dc = call xs_get c 7
  da = shl slot 3
  da = add da dc
  call mw64 da dev
  ic = call dma_page
  call xd_set u 3 ic
  buf = call dma_page
  call xd_set u 6 buf
  rg = call ring_new u 1
  mps = call usb_mps0 sp
  call xd_set u 10 mps
  call mw32 ic 0
  ia = add ic 4
  call mw32 ia 3
  call ctx_slot u 1
  e0 = shl 3 1
  e0 = or e0 0x20
  m = shl mps 16
  e0 = or e0 m
  call ctx_w u 2 1 e0
  r1 = or rg 1
  call ctx_w u 2 2 r1
  rh = shr rg 32
  call ctx_w u 2 3 rh
  call ctx_w u 2 4 8
  cc = call xhci_slot_cmd u XCMD_ADDRESS 0 ic
  if ne cc 1
    call usb_drop u
    ret 0
  end
  call xd_set u 0 9
  call xd_set u 44 1
  ret u
endfn

; read the first 8 bytes of the device descriptor and fix endpoint 0's packet size when a full-speed device differs
fn usb_fix_mps u:i64 -> i64 !hw
  buf = call xd_get u 6
  cc = call usb_get_desc u 1 0 0 buf 8
  ok = call cc_ok cc
  if eq ok 0
    ret 0
  end
  b4 = add buf 4
  cl = call m8 b4
  call xd_set u 51 cl
  b7 = add buf 7
  m = call m8 b7
  sp = call xd_get u 2
  cur = call xd_get u 10
  if uge sp 4
    ret 1
  end
  if eq m 0
    ret 1
  end
  if ne m cur
    ic = call xd_get u 3
    call mw32 ic 0
    ia = add ic 4
    call mw32 ia 2
    mm = shl m 16
    e0 = shl 3 1
    e0 = or e0 0x20
    e0 = or e0 mm
    call ctx_w u 2 1 e0
    cc = call xhci_slot_cmd u XCMD_EVAL 0 ic
    call xd_set u 10 m
    if ne cc 1
      ret 0
    end
  end
  ret 1
endfn

; walk the configuration descriptor at buf (tl bytes) and read interface number `nth` (counted from 0, first settings only) into
; unit u. Returns -1 when there is no such interface, 0 for one NeOS has no use for, otherwise the kind: a HID device (1 keyboard,
; 2 mouse, 8 to be read from its report descriptor), 5 mass storage, 6 hub
fn usb_parse_if u:i64 buf:i64 tl:i64 nth:i64 -> i64 !hw
  p = 0
  seen = 0
  cur = 0
  kind = -1
  while ult p tl
    a = add buf p
    a1 = add a 1
    l = call m8 a
    ty = call m8 a1
    if ult l 2
      break
    end
    if eq ty 4
      cur = 0
      a3 = add a 3
      alt = call m8 a3
      if eq alt 0
        if eq seen nth
          kind = 0
          a5 = add a 5
          cl = call m8 a5
          a6 = add a 6
          sc = call m8 a6
          a7 = add a 7
          pr = call m8 a7
          a2 = add a 2
          ifn = call m8 a2
          if eq cl 3
            kind = 8
            if eq sc 1
              if eq pr 1
                kind = 1
              end
              if eq pr 2
                kind = 2
              end
            end
          end
          if eq cl 8
            if eq sc 6
              if eq pr 0x50
                kind = 5
              end
            end
          end
          if eq cl 9
            kind = 6
          end
          ; game controllers that are not HID devices (kernel/pad.p): the Xbox 360's protocol, and the first interface of
          ; an Xbox One or Series controller
          if eq cl 255
            if eq sc 93
              if eq pr 1
                kind = 11
              end
            end
            if eq sc 71
              if eq pr 208
                if eq ifn 0
                  kind = 12
                end
              end
            end
          end
          if ne kind 0
            cur = 1
            call xd_set u 55 0
            call xd_set u 0 kind
            call xd_set u 11 ifn
            call xd_set u 5 0
            call xd_set u 8 0
            call xd_set u 9 0
            call xd_set u 12 0
            call xd_set u 13 0
            if eq cl 3
              if eq sc 1
                call xd_set u 13 1
              end
            end
          end
        end
        seen = add seen 1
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
        call xd_set u 12 lo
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
            have = call xd_get u 5
            if eq have 0
              dci = add num 1
              call xd_set u 5 dci
              call xd_set u 24 ml
              call xd_set u 23 iv
            end
          else
            ; the way out to a game controller
            have = call xd_get u 55
            if eq have 0
              call xd_set u 55 num
            end
          end
        end
        if eq tt 2
          if ne dirin 0
            dci = add num 1
            call xd_set u 8 dci
            call xd_set u 25 ml
            call xd_set u 49 ea
          else
            call xd_set u 9 num
            call xd_set u 50 ea
          end
        end
      end
    end
    p = add p l
  end
  ret kind
endfn

fn usb_ep_interval u:i64 iv:i64 -> i64
  sp = call xd_get u 2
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
    if lt r 3
      r = 3
    end
  end
  ret r
endfn

; configure the endpoints of unit u: one interrupt IN (HID, hub) or bulk IN and OUT (mass storage). Endpoints that other
; units of the same device set up before stay as they are
fn usb_config_eps u:i64 -> i64 !hw
  kind = call xd_get u 0
  o = call xd_get u 34
  ic = call xd_get u 3
  icv = call dma_va ic
  w = phys icv 4096
  for i 0 512
    st64 w i 0
  end
  top = call xd_get o 44
  if eq kind 5
    di = call xd_get u 8
    dd = call xd_get u 9
    mi = call xd_get u 25
    if eq di 0
      ret 0
    end
    if eq dd 0
      ret 0
    end
    if gt di top
      top = di
    end
    if gt dd top
      top = dd
    end
    af = 1
    s1 = shl 1 di
    s2 = shl 1 dd
    af = or af s1
    af = or af s2
    ia = add ic 4
    call mw32 ia af
    call ctx_slot u top
    ri = call ring_new u di
    ro = call ring_new u dd
    call ctx_ep u di 6 mi 0 ri
    call ctx_ep u dd 2 mi 0 ro
  else
    di = call xd_get u 5
    if eq di 0
      ret 0
    end
    if gt di top
      top = di
    end
    ml = call xd_get u 24
    iv = call xd_get u 23
    ev = call usb_ep_interval u iv
    af = shl 1 di
    af = or af 1
    ; a game controller that is also told things (kernel/pad.p): an interrupt endpoint outwards as well
    dd = 0
    if ugt kind 10
      dd = call xd_get u 55
    end
    if ne dd 0
      if gt dd top
        top = dd
      end
      s2 = shl 1 dd
      af = or af s2
    end
    ia = add ic 4
    call mw32 ia af
    call ctx_slot u top
    ri = call ring_new u di
    call ctx_ep u di 7 ml ev ri
    if ne dd 0
      ro = call ring_new u dd
      call ctx_ep u dd 3 64 ev ro
    end
  end
  cc = call xhci_slot_cmd u XCMD_CONFIG_EP 0 ic
  if ne cc 1
    ret 0
  end
  call xd_set o 44 top
  ret 1
endfn

; arm the interrupt endpoint: one report TRB
fn hid_arm u:i64 !hw
  di = call xd_get u 5
  buf = call xd_get u 6
  rb = add buf 2048
  ml = call xd_get u 24
  if ugt ml 1024
    ml = 1024
  end
  x = call ring_push u di rb ml 0 0x424
  call xbell u di
endfn

; a transfer ended on endpoint dci of the device that unit o owns: a report from a keyboard or pointer, or a hub saying that
; one of its ports changed. Runs while events are read, so it starts no transfer that has to be waited for
fn usb_event o:i64 dci:i64 cc:i64 res:i64 !hw
  u = 0
  for t 1 USB_UNITS
    k = call xd_get t 47
    if ne k 0
      to = call xd_get t 34
      td = call xd_get t 5
      if eq to o
        if eq td dci
          u = t
        end
      end
    end
  end
  if eq u 0
    ret
  end
  kind = call xd_get u 0
  ok = call cc_ok cc
  if eq ok 0
    ; the USB thread puts the endpoint in order and listens again, a few times
    c1 = or cc 0x100
    call xd_set u 52 c1
    ret
  end
  call xd_set u 53 0
  if eq kind 6
    call xd_set u 45 1
    ret
  end
  if eq kind 0
    ret
  end
  buf = call xd_get u 6
  rb = add buf 2048
  ml = call xd_get u 24
  if ugt ml 1024
    ml = 1024
  end
  n = sub ml res
  if uge kind 10
    if ule kind 12
      call pad_report u rb n
      call hid_arm u
    end
    ret
  end
  if ugt kind 4
    ret
  end
  call hid_report u rb n
  call hid_arm u
endfn

fn usb_fail step:i64 !hw
  call pr_USBFAIL
  call khex step 2
  call knl
endfn

fn usb_report_attach u:i64 !hw
  k = call xd_get u 0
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
  if uge k 10
    if ule k 12
      call pr_USBGAME
    end
  end
  if eq k 5
    call pr_USBMS
    s = call xd_get u 14
    call kdec s
  end
  if eq k 6
    call pr_USBHUB
    s = call xd_get u 39
    call kdec s
  end
  call knl
endfn

; a hub: read how many ports it has, tell the controller, power the ports. They are looked at by usb_hub_scan afterwards
fn usb_hub_setup u:i64 -> i64 !hw
  buf = call xd_get u 6
  sp = call xd_get u 2
  ty = 0x2900
  if uge sp 4
    ty = 0x2a00
  end
  s = call usb_setup 0xa0 6 ty 0 12
  cc = call usb_ctrl u s buf 12 1
  ok = call cc_ok cc
  if eq ok 0
    ret 0
  end
  b2 = add buf 2
  np = call m8 b2
  b3 = add buf 3
  ch = call m8 b3
  b5 = add buf 5
  pw = call m8 b5
  if ugt np 15
    np = 15
  end
  if eq np 0
    ret 0
  end
  call xd_set u 39 np
  call xd_set u 40 1
  if eq sp 3
    tt = shr ch 5
    tt = and tt 3
    call xd_set u 46 tt
  end
  ok = call usb_config_eps u
  if eq ok 0
    call xd_set u 40 0
    ret 0
  end
  if uge sp 4
    depth = call xd_get u 43
    s = call usb_setup 0x20 12 depth 0 0
    cc = call usb_ctrl u s 0 0 0
  end
  for p 1 16
    if ule p np
      s = call usb_setup 0x23 3 8 p 0
      cc = call usb_ctrl u s 0 0 0
    end
  end
  d = mul pw 2
  if ult d 100
    d = 100
  end
  call usb_ms d
  call xd_set u 45 1
  ret 1
endfn

; start the function that unit u was read as; returns 0 when it cannot be used
fn usb_start_unit u:i64 -> i64 !hw
  kind = call xd_get u 0
  ifn = call xd_get u 11
  if eq kind 5
    ok = call usb_config_eps u
    if eq ok 0
      call usb_fail 7
      ret 0
    end
    call usbms_init u
    ret 1
  end
  if eq kind 6
    ok = call usb_hub_setup u
    if eq ok 0
      call usb_fail 8
      ret 0
    end
    ret 1
  end
  ; a game controller with a protocol of its own
  if ugt kind 10
    ok = call usb_config_eps u
    if eq ok 0
      call usb_fail 11
      ret 0
    end
    ok = call pad_begin u
    if eq ok 0
      ret 0
    end
    call hid_arm u
    ret 1
  end
  ; HID: boot devices use boot protocol, the rest are described by their report descriptor
  bp = call xd_get u 13
  if ne kind 8
    x = call usb_class_if u 0x0b 0 ifn
    x = call usb_class_if u 0x0a 0 ifn
  else
    call xd_set u 13 0
    rl = call xd_get u 12
    if ugt rl 1000
      rl = 1000
    end
    if eq rl 0
      ret 0
    end
    buf = call xd_get u 6
    da = add buf 3072
    cc = call usb_get_desc u 0x22 0 ifn da rl
    ok = call cc_ok cc
    if eq ok 0
      call usb_fail 9
      ret 0
    end
    call hid_parse u da rl
    k = call hid_classify u
    if eq k 0
      ret 0
    end
    call xd_set u 0 k
    x = call usb_class_if u 0x0a 0 ifn
  end
  ok = call usb_config_eps u
  if eq ok 0
    call usb_fail 11
    ret 0
  end
  k = call xd_get u 0
  if eq k 10
    ok = call pad_begin u
    if eq ok 0
      ret 0
    end
  end
  call hid_arm u
  ret 1
endfn

; another unit for a further function of the device that unit o owns
fn unit_more o:i64 -> i64 !hw
  c = call xd_get o 32
  t = call unit_new c
  if eq t 0
    ret 0
  end
  for i 1 5
    x = call xd_get o i
    call xd_set t i x
  end
  x = call xd_get o 10
  call xd_set t 10 x
  x = call xd_get o 33
  call xd_set t 33 x
  call xd_set t 34 o
  call xd_set t 0 9
  buf = call dma_page
  call xd_set t 6 buf
  ret t
endfn

; bring one attached device into service: every function of it that NeOS knows. Returns its unit, or 0 when it gave no address
fn usb_attach c:i64 h:i64 port:i64 sp:i64 -> i64 !hw
  u = call usb_address c h port sp
  if eq u 0
    call usb_fail 1
    ret 0
  end
  n = call ug_get 4
  n = add n 1
  call ug_set 4 n
  ok = call usb_fix_mps u
  if eq ok 0
    call usb_fail 2
    ret u
  end
  sc = call ug_get 10
  if eq sc 0
    sc = call dma_page
    call ug_set 10 sc
  end
  cc = call usb_get_desc u 2 0 0 sc 9
  ok = call cc_ok cc
  if eq ok 0
    call usb_fail 3
    ret u
  end
  a2 = add sc 2
  tl = call m8 a2
  a3 = add sc 3
  th = call m8 a3
  th = shl th 8
  tl = or tl th
  if ugt tl 1024
    tl = 1024
  end
  cc = call usb_get_desc u 2 0 0 sc tl
  ok = call cc_ok cc
  if eq ok 0
    call usb_fail 4
    ret u
  end
  a5 = add sc 5
  cv = call m8 a5
  cc = call usb_set_config u cv
  if ne cc 1
    call usb_fail 6
    ret u
  end
  t = u
  used = 0
  for nth 0 8
    if eq t 0
      break
    end
    kind = call usb_parse_if t sc tl nth
    if lt kind 0
      break
    end
    if ne kind 0
      ok = call usb_start_unit t
      if ne ok 0
        call usb_report_attach t
        used = add used 1
        t = call unit_more u
      else
        call xd_set t 0 9
        call xd_set t 5 0
      end
    end
  end
  if ne t 0
    if ne t u
      k = call xd_get t 0
      if eq k 9
        call unit_forget t 1
      end
    end
  end
  if eq used 0
    call xd_set u 0 9
    call xd_set u 5 0
    call usb_fail 5
  end
  ret u
endfn

; ---- looking at ports ----
fn upf_get c:i64 port:i64 -> i64
  t = static UPF
  k = shl c 8
  k = add k port
  r = ld8 t k
  ret r
endfn

fn upf_set c:i64 port:i64 v:i64
  t = static UPF
  k = shl c 8
  k = add k port
  st8 t k v
endfn

; one port of controller c: a device that went is forgotten, a new one is brought in
fn usb_root_check c:i64 port:i64 !hw
  ps = call portsc c port
  if eq ps 0xffffffff
    ret
  end
  chg = and ps 0x00fe0000
  if ne chg 0
    call portsc_w c port chg
  end
  conn = and ps 1
  csc = and ps 0x20000
  u = call usb_child c 0 port
  if eq conn 0
    call upf_set c port 0
  end
  if ne u 0
    gone = 0
    if eq conn 0
      gone = 1
    end
    if ne csc 0
      gone = 1
    end
    if ne gone 0
      call usb_detach u
      u = 0
    end
  end
  if eq conn 0
    ret
  end
  if ne u 0
    ret
  end
  tried = call upf_get c port
  if ne tried 0
    if eq csc 0
      ret
    end
  end
  live = call ug_get 5
  if ne live 0
    ; a plug needs a moment to sit
    call usb_ms 100
  end
  sp = call usb_port_reset c port
  if eq sp 0
    call upf_set c port 1
    ret
  end
  call usb_ms 20
  u = call usb_attach c 0 port sp
  if eq u 0
    call upf_set c port 1
  end
endfn

; status of port p of hub h: status word in bits 0-15, changes in bits 16-31; -1 when the hub does not answer
fn hub_status h:i64 p:i64 -> i64 !hw
  buf = call xd_get h 6
  s = call usb_setup 0xa3 0 0 p 4
  cc = call usb_ctrl h s buf 4 1
  if ne cc 1
    ret -1
  end
  r = call m32 buf
  ret r
endfn

fn hub_feature h:i64 p:i64 set:i64 f:i64 !hw
  rq = 1
  if ne set 0
    rq = 3
  end
  s = call usb_setup 0x23 rq f p 0
  cc = call usb_ctrl h s 0 0 0
endfn

; one port of hub h (counted from 1)
fn usb_hub_check h:i64 p:i64 -> i64 !hw
  c = call xd_get h 32
  hsp = call xd_get h 2
  st = call hub_status h p
  if lt st 0
    ret 0
  end
  chg = shr st 16
  for b 0 5
    m = shl 1 b
    m = and chg m
    if ne m 0
      f = add 16 b
      call hub_feature h p 0 f
    end
  end
  if uge hsp 4
    m = and chg 0x20
    if ne m 0
      call hub_feature h p 0 29
    end
    m = and chg 0x40
    if ne m 0
      call hub_feature h p 0 25
    end
    m = and chg 0x80
    if ne m 0
      call hub_feature h p 0 26
    end
  end
  conn = and st 1
  csc = and chg 1
  bit = shl 1 p
  tried = call xd_get h 54
  if eq conn 0
    nb = xor bit -1
    tried = and tried nb
    call xd_set h 54 tried
  end
  u = call usb_child c h p
  if ne u 0
    gone = 0
    if eq conn 0
      gone = 1
    end
    if ne csc 0
      gone = 1
    end
    if ne gone 0
      call usb_detach u
      u = 0
    end
  end
  if eq conn 0
    ret 1
  end
  if ne u 0
    ret 1
  end
  was = and tried bit
  if ne was 0
    if eq csc 0
      ret 1
    end
  end
  tried = or tried bit
  call xd_set h 54 tried
  live = call ug_get 5
  if ne live 0
    call usb_ms 100
  end
  call hub_feature h p 1 4
  for i 0 50
    call usb_ms 10
    st = call hub_status h p
    if lt st 0
      ret 0
    end
    m = and st 0x100000
    if ne m 0
      break
    end
  end
  call hub_feature h p 0 20
  st = call hub_status h p
  if lt st 0
    ret 0
  end
  e = and st 2
  if eq e 0
    ret 1
  end
  sp = 1
  if uge hsp 4
    sp = 4
  else
    m = and st 0x200
    if ne m 0
      sp = 2
    end
    m = and st 0x400
    if ne m 0
      sp = 3
    end
  end
  call usb_ms 20
  u = call usb_attach c h p sp
  if ne u 0
    nb = xor bit -1
    tried = call xd_get h 54
    tried = and tried nb
    call xd_set h 54 tried
  end
  ret 1
endfn

; every port of hub h, then listen for the next change
fn usb_hub_scan h:i64 !hw
  np = call xd_get h 39
  for p 1 16
    if ule p np
      live = call xd_get h 47
      if ne live 0
        ok = call usb_hub_check h p
      end
    end
  end
  live = call xd_get h 47
  if ne live 0
    call hid_arm h
  end
endfn

; hubs whose ports wait to be looked at; a hub found behind a hub is looked at in the next round. Returns how many were done
fn usb_hubs_run -> i64 !hw
  n = 0
  for u 1 USB_UNITS
    k = call xd_get u 47
    if ne k 0
      hub = call xd_get u 40
      pend = call xd_get u 45
      if ne hub 0
        if ne pend 0
          call xd_set u 45 0
          call usb_hub_scan u
          n = add n 1
        end
      end
    end
  end
  ret n
endfn

; find and start every device on every controller, hubs included
fn usb_enumerate !hw
  nc = call ug_get 0
  for c 0 nc
    mp = call xs_get c 6
    for port 0 mp
      call usb_root_check c port
    end
    call xs_set c 27 0
  end
  for round 0 6
    n = call usb_hubs_run
    if eq n 0
      break
    end
  end
endfn

; an endpoint that reported an error is put in order and listened to again; after four errors in a row it is left alone
fn usb_mend u:i64 !hw
  e = call xd_get u 52
  if eq e 0
    ret
  end
  call xd_set u 52 0
  n = call xd_get u 53
  n = add n 1
  call xd_set u 53 n
  if ugt n 4
    ret
  end
  cc = and e 0xff
  di = call xd_get u 5
  call xhci_ep_recover u di cc
  hub = call xd_get u 40
  if ne hub 0
    call xd_set u 45 1
  else
    call hid_arm u
  end
endfn

; the USB thread calls this after reading the events: devices plugged in or pulled out are dealt with here
fn usb_service !hw
  call ug_set 5 1
  nc = call ug_get 0
  if eq nc 0
    ret
  end
  now = call ticks_now
  last = call ug_get 8
  all = 0
  d = sub now last
  if uge d 200
    ; every two seconds all ports are looked at, in case a change was not reported
    all = 1
    call ug_set 8 now
  end
  for c 0 nc
    f = call xs_get c 27
    go = or f all
    if ne go 0
      call xs_set c 27 0
      mp = call xs_get c 6
      for port 0 mp
        call usb_root_check c port
      end
    end
  end
  n = call usb_hubs_run
  call usbms_poll
  for u 1 USB_UNITS
    k = call xd_get u 47
    if ne k 0
      call usb_mend u
    end
  end
endfn
