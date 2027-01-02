; USB: xHCI host controller driver (polled, no interrupts), for up to four controllers. DMA structures are single zeroed frames
; from below 4 GiB. Every address kept here is the one the controller uses. Memory is reached through dma_va: inside the kernel
; (its own tests, the installer) that is the same number, and in the USB service (svc/usb.p) the frame's place in the process.
; A "unit" is what the rest of the kernel holds: one function of one device (a keyboard, a mouse, a stick, a hub). A device with
; several functions (a wireless receiver with a keyboard and a mouse) has one unit for each; the first one owns the xHCI slot.
; State lives in the tables UG (all of USB), XS (per controller), XD (per unit) and RG (rings, per owning unit and endpoint).
static UG 256
; UG words: 0 controllers, 1 first mass storage unit, 2 mass storage tag, 3 block lock, 4 devices attached, 5 waits may sleep,
;   6 transfer lock, 7 clock ticks per millisecond, 8 tick of the last look at all ports, 9 units in use, 10 scratch frame,
;   11 storage unit that is being taken away, 12 how long the next transfer may take (0: as usual)
static XS 2048
; XS words per controller (64 each): 0 cap base, 1 op base, 2 runtime base, 3 doorbell base, 4 context size, 5 max slots,
;   6 max ports, 7 DCBAA, 11 event ring, 12 event dequeue index, 13 event cycle, 14 ERST, 15 running,
;   16 command completion code, 17 command slot id, 18 command done, 19 transfer done, 20 transfer completion code,
;   21 waiting slot, 22 waiting dci, 23 residual, 24 lock, 25 events seen, 26 xHCI PCI function index, 27 a port changed,
;   28 bus/device/function
static XD 32768
; XD words per unit (64 each): 0 kind (1 keyboard, 2 mouse, 3 tablet, 4 touchpad, 5 mass storage, 6 hub, 8 HID not yet read,
;   9 other), 1 port, 2 speed, 3 input context, 4 device context, 5 interrupt dci, 6 report buffer, 7 report length,
;   8 bulk in dci, 9 bulk out dci, 10 ep0 max packet, 11 interface, 12 report descriptor length, 13 boot protocol, 14 sectors,
;   15 block size, 16 previous keyboard report, 17 touchpad last x, 18 last y, 19 finger state, 20 down tick,
;   21 moved since down, 22 report id used, 23 interrupt interval, 24 interrupt max packet, 25 bulk max packet,
;   26-29 HID and storage, 32 controller, 33 xHCI slot, 34 owning unit, 35 hub unit it hangs on (0 = the controller),
;   36 port there (controller: from 0; hub: from 1), 37 route string, 38 controller port (from 0), 39 hub: ports,
;   40 hub: 1, 41 TT hub slot, 42 TT port, 43 hubs above it, 44 highest endpoint set up, 45 hub: a port changed,
;   46 hub: TT think time, 47 in use, 49 bulk in address, 50 bulk out address, 51 class of the device descriptor
static RG 65536
; RG words per (owning unit, dci), 4 each: 0 ring frame, 1 enqueue index, 2 cycle bit. Unit 0 holds the command rings (dci = controller)
static SLU 1024
; SLU bytes: the owning unit of (controller, slot)

const XCMD_ENABLE_SLOT 9
const XCMD_DISABLE_SLOT 10
const XCMD_ADDRESS 11
const XCMD_CONFIG_EP 12
const XCMD_EVAL 13
const XCMD_RESET_EP 14
const XCMD_STOP_EP 15
const XCMD_SET_DEQ 16
const TRB_NORMAL 1
const TRB_SETUP 2
const TRB_DATA 3
const TRB_STATUS 4
const TRB_LINK 6
const USB_UNITS 64
const USB_CTLS 4

; ---- physical memory access (identity mapped RAM and device windows) ----
fn m8 a:i64 -> i64 !hw
  a = call dma_va a
  w = phys a 1
  x = ld8 w 0
  ret x
endfn

fn m32 a:i64 -> i64 !hw
  a = call dma_va a
  w = phys a 4
  x = ld32 w 0
  ret x
endfn

fn mw8 a:i64 v:i64 !hw
  a = call dma_va a
  w = phys a 1
  st8 w 0 v
endfn

fn mw32 a:i64 v:i64 !hw
  a = call dma_va a
  w = phys a 4
  st32 w 0 v
endfn

fn m64 a:i64 -> i64 !hw
  lo = call m32 a
  a4 = add a 4
  hi = call m32 a4
  hi = shl hi 32
  r = or lo hi
  ret r
endfn

fn mw64 a:i64 v:i64 !hw
  lo = and v 0xffffffff
  hi = shr v 32
  call mw32 a lo
  a4 = add a 4
  call mw32 a4 hi
endfn

; a zeroed frame below 4 GiB for DMA
fn dma_page -> i64 !hw
  pa = call pmm_alloc_low
  if eq pa 0
    call kpanic 3
  end
  va = call dma_va pa
  w = phys va 4096
  for i 0 512
    st64 w i 0
  end
  ret pa
endfn

fn ug_get i:i64 -> i64
  s = static UG
  r = ld64 s i
  ret r
endfn

fn ug_set i:i64 v:i64
  s = static UG
  st64 s i v
endfn

fn xs_get c:i64 i:i64 -> i64
  s = static XS
  k = shl c 6
  k = add k i
  r = ld64 s k
  ret r
endfn

fn xs_set c:i64 i:i64 v:i64
  s = static XS
  k = shl c 6
  k = add k i
  st64 s k v
endfn

fn xd_get u:i64 i:i64 -> i64
  d = static XD
  k = shl u 6
  k = add k i
  r = ld64 d k
  ret r
endfn

fn xd_set u:i64 i:i64 v:i64
  d = static XD
  k = shl u 6
  k = add k i
  st64 d k v
endfn

; rings belong to the unit that owns the slot
fn rg_at u:i64 dci:i64 i:i64 -> i64
  o = call xd_get u 34
  k = shl o 5
  k = add k dci
  k = shl k 2
  k = add k i
  ret k
endfn

fn rg_get u:i64 dci:i64 i:i64 -> i64
  g = static RG
  k = call rg_at u dci i
  r = ld64 g k
  ret r
endfn

fn rg_set u:i64 dci:i64 i:i64 v:i64
  g = static RG
  k = call rg_at u dci i
  st64 g k v
endfn

fn slu_get c:i64 slot:i64 -> i64
  t = static SLU
  k = shl c 8
  s = and slot 255
  k = add k s
  r = ld8 t k
  ret r
endfn

fn slu_set c:i64 slot:i64 u:i64
  t = static SLU
  k = shl c 8
  s = and slot 255
  k = add k s
  st8 t k u
endfn

; how many controllers run, how many devices are attached, and the unit of the first mass storage device (0 = none)
fn usb_controllers -> i64
  r = call ug_get 0
  ret r
endfn

fn usb_count -> i64
  r = call ug_get 4
  ret r
endfn

fn usb_ms_unit -> i64
  r = call ug_get 1
  ret r
endfn

; ---- waiting ----
; clock ticks in a millisecond, measured once against the scheduler tick (10 ms); 3 GHz is assumed when no tick comes
fn usb_clock !hw
  have = call ug_get 7
  if ne have 0
    ret
  end
  per = 3000000
  t0 = rdtsc
  a = call ticks_now
  b = a
  loop
    b = call ticks_now
    if ne b a
      break
    end
    late = call waited t0 1
    if ne late 0
      break
    end
    pause
  end
  if ne b a
    t1 = rdtsc
    loop
      a = call ticks_now
      if ne a b
        break
      end
      late = call waited t1 1
      if ne late 0
        break
      end
      pause
    end
    if ne a b
      t2 = rdtsc
      d = sub t2 t1
      d = udiv d 10
      if ugt d 100000
        per = d
      end
    end
  end
  call ug_set 7 per
endfn

; wait n milliseconds: asleep once the USB thread runs, by the processor's clock before that
fn usb_ms n:i64 !hw
  ok = call ug_get 5
  if ne ok 0
    t = add n 9
    t = udiv t 10
    call sched_sleep t
    ret
  end
  per = call ug_get 7
  if eq per 0
    per = 3000000
  end
  want = mul per n
  t0 = rdtsc
  loop
    t = rdtsc
    t = sub t t0
    if uge t want
      break
    end
    pause
  end
endfn

; one command or transfer waits at a time, on any controller
fn xl_lock !hw
  loop
    f = call irq_save
    l = call ug_get 6
    if eq l 0
      call ug_set 6 1
      call irq_restore f
      break
    end
    call irq_restore f
    ; asleep, not only giving way: whoever holds the lock may be of a lower class, and would not run while this thread is ready
    call sched_sleep 1
  end
endfn

fn xl_unlock !hw
  call ug_set 6 0
endfn

; ---- registers ----
fn xop c:i64 r:i64 -> i64 !hw
  b = call xs_get c 1
  b = add b r
  x = call m32 b
  ret x
endfn

fn xopw c:i64 r:i64 v:i64 !hw
  b = call xs_get c 1
  b = add b r
  call mw32 b v
endfn

fn xdoorbell c:i64 slot:i64 target:i64 !hw
  b = call xs_get c 3
  o = shl slot 2
  b = add b o
  call mw32 b target
endfn

; ring the doorbell of a unit's endpoint
fn xbell u:i64 dci:i64 !hw
  c = call xd_get u 32
  s = call xd_get u 33
  call xdoorbell c s dci
endfn

; ---- rings ----
fn ring_new u:i64 dci:i64 -> i64 !hw
  pa = call rg_get u dci 0
  if eq pa 0
    pa = call dma_page
  else
    va = call dma_va pa
    w = phys va 4096
    for i 0 512
      st64 w i 0
    end
  end
  call rg_set u dci 0 pa
  call rg_set u dci 1 0
  call rg_set u dci 2 1
  ret pa
endfn

; queue one TRB (control word without the cycle bit); returns the TRB's physical address
fn ring_push u:i64 dci:i64 w0:i64 w1:i64 w2:i64 w3:i64 -> i64 !hw
  pa = call rg_get u dci 0
  enq = call rg_get u dci 1
  cyc = call rg_get u dci 2
  if eq enq 255
    la = add pa 4080
    call mw64 la pa
    ; type 6 (Link) in bits 10..15, and "toggle the cycle bit"
    lc = or 0x1800 0x2
    lc = or lc cyc
    la8 = add la 12
    call mw32 la8 lc
    cyc = xor cyc 1
    call rg_set u dci 2 cyc
    enq = 0
  end
  t = shl enq 4
  t = add t pa
  call mw64 t w0
  t8 = add t 8
  call mw32 t8 w1
  c = or w3 cyc
  t12 = add t 12
  call mw32 t12 c
  e1 = add enq 1
  call rg_set u dci 1 e1
  ret t
endfn

; ---- events (polled) ----
fn xhci_event c:i64 e:i64 !hw
  _a1 = add e 8
  d2 = call m32 _a1
  _a2 = add e 12
  d3 = call m32 _a2
  ty = shr d3 10
  ty = and ty 63
  cc = shr d2 24
  slot = shr d3 24
  if eq ty 33
    call xs_set c 16 cc
    call xs_set c 17 slot
    call xs_set c 18 1
  end
  if eq ty 34
    ; a port of the controller changed: the USB thread looks at the ports
    call xs_set c 27 1
  end
  if eq ty 32
    dci = shr d3 16
    dci = and dci 31
    ws = call xs_get c 21
    wd = call xs_get c 22
    hit = 0
    if eq ws slot
      if eq wd dci
        hit = 1
      end
    end
    res = and d2 0xffffff
    call xs_set c 23 res
    if ne hit 0
      call xs_set c 20 cc
      call xs_set c 19 1
    else
      o = call slu_get c slot
      if ne o 0
        call usb_event o dci cc res
      end
    end
  end
endfn

fn xhci_poll_run c:i64 !hw
  rt = call xs_get c 2
  loop
    deq = call xs_get c 12
    cyc = call xs_get c 13
    ev = call xs_get c 11
    e = shl deq 4
    e = add e ev
    e12 = add e 12
    d3 = call m32 e12
    k = and d3 1
    if ne k cyc
      break
    end
    call xhci_event c e
    n = call xs_get c 25
    n = add n 1
    call xs_set c 25 n
    deq = add deq 1
    if eq deq 256
      deq = 0
      cyc = xor cyc 1
      call xs_set c 13 cyc
    end
    call xs_set c 12 deq
    p = shl deq 4
    p = add p ev
    p = or p 8
    ra = add rt 0x38
    call mw64 ra p
  end
endfn

; only one poller at a time for a controller (the USB thread and any thread waiting on a transfer both call this)
fn xhci_poll_one c:i64 !hw
  on = call xs_get c 15
  if eq on 0
    ret
  end
  f = call irq_save
  l = call xs_get c 24
  if ne l 0
    call irq_restore f
    ret
  end
  call xs_set c 24 1
  call irq_restore f
  call xhci_poll_run c
  call xs_set c 24 0
endfn

fn xhci_poll !hw
  n = call ug_get 0
  for c 0 n
    call xhci_poll_one c
  end
endfn

; run a command TRB, wait for its completion event; returns completion code (1 = success), 0 on timeout
fn xhci_cmd c:i64 w0:i64 w1:i64 w3:i64 -> i64 !hw
  call xl_lock
  call xs_set c 18 0
  x = call ring_push 0 c w0 w1 0 w3
  call xdoorbell c 0 0
  r = 0
  t0 = rdtsc
  loop
    call xhci_poll_one c
    d = call xs_get c 18
    if ne d 0
      r = call xs_get c 16
      break
    end
    pause
    late = call waited t0 4
    if ne late 0
      break
    end
  end
  call xl_unlock
  ret r
endfn

; a command for the slot of unit u: type ty, with the endpoint (dci) in bits 16-20 where the command has one
fn xhci_slot_cmd u:i64 ty:i64 dci:i64 w0:i64 -> i64 !hw
  c = call xd_get u 32
  s = call xd_get u 33
  w3 = shl ty 10
  s = shl s 24
  w3 = or w3 s
  d = shl dci 16
  w3 = or w3 d
  cc = call xhci_cmd c w0 0 w3
  ret cc
endfn

; an endpoint that stopped on an error, or whose transfer never ended, is put back in order: stopped or reset,
; and told to go on behind what was queued
fn xhci_ep_recover u:i64 dci:i64 cc:i64 !hw
  if eq cc 0
    x = call xhci_slot_cmd u XCMD_STOP_EP dci 0
  else
    x = call xhci_slot_cmd u XCMD_RESET_EP dci 0
  end
  ; the ring starts again at its first place with the other cycle bit, so nothing queued before is taken for new
  pa = call rg_get u dci 0
  cyc = call rg_get u dci 2
  cyc = xor cyc 1
  call rg_set u dci 1 0
  call rg_set u dci 2 cyc
  t = or pa cyc
  x = call xhci_slot_cmd u XCMD_SET_DEQ dci t
endfn

; wait for the transfer event of (unit, dci); returns completion code or 0 on timeout
fn xhci_wait u:i64 dci:i64 -> i64 !hw
  c = call xd_get u 32
  slot = call xd_get u 33
  port = call xd_get u 38
  call xl_lock
  call xs_set c 21 slot
  call xs_set c 22 dci
  call xs_set c 19 0
  call xdoorbell c slot dci
  r = 0
  ; a storage command is given more time than the rest (UG word 12)
  pat = call ug_get 12
  if eq pat 0
    pat = 4
  end
  t0 = rdtsc
  loop
    call xhci_poll_one c
    d = call xs_get c 19
    if ne d 0
      r = call xs_get c 20
      break
    end
    pause
    late = call waited t0 pat
    if ne late 0
      break
    end
    ; slow: is there still anything in the socket? Nothing will come from a stick that was pulled out, however long this waits
    late = call waited t0 1
    if ne late 0
      ps = call portsc c port
      ps = and ps 1
      if eq ps 0
        break
      end
    end
    ; the unit is being taken away (kernel/usbms.p): nothing will come any more
    ab = call ug_get 11
    if eq ab u
      break
    end
  end
  call xs_set c 21 0
  call xs_set c 22 0
  call xl_unlock
  ok = call cc_ok r
  if eq ok 0
    live = call xd_get u 47
    if ne live 0
      call xhci_ep_recover u dci r
    end
  end
  ret r
endfn

; 1 for a transfer that went through: complete, or shorter than asked
fn cc_ok cc:i64 -> i64
  r = 0
  if eq cc 1
    r = 1
  end
  if eq cc 13
    r = 1
  end
  ret r
endfn

; ---- control transfers on endpoint 0 ----
; dir 0 = no data / OUT, 1 = IN; data at physical address buf (len bytes); returns completion code
fn usb_ctrl u:i64 setup:i64 buf:i64 len:i64 dir:i64 -> i64 !hw
  trt = 0
  if ne len 0
    trt = 2
    if ne dir 0
      trt = 3
    end
  end
  sc = shl trt 16
  sc = or sc 0x840
  x = call ring_push u 1 setup 8 0 sc
  if ne len 0
    dc = 0xc00
    if ne dir 0
      dc = or dc 0x10000
    end
    x = call ring_push u 1 buf len 0 dc
  end
  st = 0x1020
  stdir = 1
  if ne len 0
    if ne dir 0
      stdir = 0
    end
  end
  if ne stdir 0
    st = or st 0x10000
  end
  x = call ring_push u 1 0 0 0 st
  cc = call xhci_wait u 1
  ret cc
endfn

; setup packet from its five fields
fn usb_setup rt:i64 rq:i64 wv:i64 wi:i64 wl:i64 -> i64
  p = and rt 0xff
  q = and rq 0xff
  q = shl q 8
  p = or p q
  v = and wv 0xffff
  v = shl v 16
  p = or p v
  i = and wi 0xffff
  i = shl i 32
  p = or p i
  l = and wl 0xffff
  l = shl l 48
  p = or p l
  ret p
endfn

fn usb_get_desc u:i64 ty:i64 idx:i64 wi:i64 buf:i64 len:i64 -> i64 !hw
  v = shl ty 8
  v = or v idx
  rt = 0x80
  if eq ty 0x22
    rt = 0x81
  end
  sp = call usb_setup rt 6 v wi len
  cc = call usb_ctrl u sp buf len 1
  ret cc
endfn

fn usb_set_config u:i64 cfg:i64 -> i64 !hw
  sp = call usb_setup 0 9 cfg 0 0
  cc = call usb_ctrl u sp 0 0 0
  ret cc
endfn

; class request to an interface: SET_PROTOCOL (0x0b), SET_IDLE (0x0a)
fn usb_class_if u:i64 rq:i64 wv:i64 iface:i64 -> i64 !hw
  sp = call usb_setup 0x21 rq wv iface 0
  cc = call usb_ctrl u sp 0 0 0
  ret cc
endfn

; ---- contexts ----
; byte address of context index k (0 input control, 1 slot, 2.. endpoints) inside an input context frame
fn ctx_at c:i64 base:i64 k:i64 -> i64
  z = call xs_get c 4
  o = mul k z
  a = add base o
  ret a
endfn

; word d of context k in the input context of unit u
fn ctx_w u:i64 k:i64 d:i64 v:i64 !hw
  c = call xd_get u 32
  base = call xd_get u 3
  a = call ctx_at c base k
  o = shl d 2
  a = add a o
  call mw32 a v
endfn

; ---- controller bring-up ----
fn xhci_reset_wait c:i64 !hw
  t0 = rdtsc
  loop
    k = call xop c 0
    s = call xop c 4
    a = and k 2
    b = and s 0x800
    t = or a b
    if eq t 0
      break
    end
    late = call waited t0 4
    if ne late 0
      break
    end
    pause
  end
endfn

; wait until the halted bit of the status register is `want` (0 or 1)
fn xhci_halt_wait c:i64 want:i64 !hw
  t0 = rdtsc
  loop
    s = call xop c 4
    h = and s 1
    if eq h want
      break
    end
    late = call waited t0 2
    if ne late 0
      break
    end
    pause
  end
endfn

; a PC's firmware drives the controller itself (for its own keyboard support) until the system asks for it: ask, wait for the
; firmware to let go, and switch off its interrupts. Without this, firmware and kernel both talk to the one controller
fn xhci_handoff c:i64 hcc:i64 !hw
  cap = call xs_get c 0
  off = shr hcc 16
  off = and off 0xffff
  off = shl off 2
  for n 0 64
    if eq off 0
      break
    end
    a = add cap off
    v = call m32 a
    id = and v 0xff
    if eq id 1
      b = and v 0x10000
      if ne b 0
        v = or v 0x1000000
        call mw32 a v
        for i 0 100
          v = call m32 a
          b = and v 0x10000
          if eq b 0
            break
          end
          call usb_ms 10
        end
        b = and v 0x10000
        if ne b 0
          ; a firmware that never answers: take it anyway
          v = and v 0xfffeffff
          v = or v 0x1000000
          call mw32 a v
        end
      end
      a4 = add a 4
      s = call m32 a4
      s = and s 0x000e1fee
      s = or s 0xe0000000
      call mw32 a4 s
    end
    nx = shr v 8
    nx = and nx 0xff
    if eq nx 0
      break
    end
    nx = shl nx 2
    off = add off nx
  end
endfn

; Intel's 7 and 8 series chipsets wire each socket to an older controller until told otherwise: hand all of them to xHCI
fn xhci_intel_route bdf:i64 !hw
  id = call pci_r32 bdf 0
  v = and id 0xffff
  if ne v 0x8086
    ret
  end
  d = shr id 16
  ok = 0
  if eq d 0x1e31
    ok = 1
  end
  if eq d 0x8c31
    ok = 1
  end
  if eq d 0x9c31
    ok = 1
  end
  if eq d 0x9cb1
    ok = 1
  end
  if eq ok 0
    ret
  end
  p = call pci_r32 bdf 0xdc
  call pci_w32 bdf 0xd8 p
  p = call pci_r32 bdf 0xd4
  call pci_w32 bdf 0xd0 p
endfn

; reset and start the xHCI controller at PCI table index ix as controller c; returns 1 on success
fn xhci_start c:i64 ix:i64 -> i64 !hw
  bdf = call pci_get ix 0
  call xs_set c 26 ix
  call xs_set c 28 bdf
  ; switched on first: as a service that is claiming the controller, and only a claimed one tells where its registers are
  call pci_enable bdf
  bar = call pci_bar bdf 0
  if eq bar 0
    ret 0
  end
  call xs_set c 0 bar
  cl = call m8 bar
  op = add bar cl
  call xs_set c 1 op
  _a3 = add bar 4
  hcs1 = call m32 _a3
  if eq hcs1 0xffffffff
    ret 0
  end
  _a4 = add bar 8
  hcs2 = call m32 _a4
  _a5 = add bar 0x10
  hcc = call m32 _a5
  _a6 = add bar 0x14
  dbo = call m32 _a6
  dbo = and dbo 0xfffffffc
  _a7 = add bar 0x18
  rto = call m32 _a7
  rto = and rto 0xffffffe0
  db = add bar dbo
  rt = add bar rto
  call xs_set c 2 rt
  call xs_set c 3 db
  csz = 32
  t = and hcc 4
  if ne t 0
    csz = 64
  end
  call xs_set c 4 csz
  ms = and hcs1 0xff
  if ugt ms 63
    ms = 63
  end
  mp = shr hcs1 24
  call xs_set c 5 ms
  call xs_set c 6 mp
  call xhci_handoff c hcc
  call xhci_intel_route bdf
  ; stop, reset
  k = call xop c 0
  k = and k 0xfffffffe
  call xopw c 0 k
  call xhci_halt_wait c 1
  call xopw c 0 2
  call xhci_reset_wait c
  k = call xop c 0
  s = call xop c 4
  k = and k 2
  s = and s 0x800
  k = or k s
  if ne k 0
    ret 0
  end
  ; slots
  call xopw c 0x38 ms
  ; device context base array (+ scratchpad buffers when the controller asks; one frame holds 512 addresses)
  dc = call dma_page
  call xs_set c 7 dc
  nlo = shr hcs2 27
  nhi = shr hcs2 21
  nhi = and nhi 31
  nhi = shl nhi 5
  nsp = or nlo nhi
  if ugt nsp 512
    ret 0
  end
  if ne nsp 0
    arr = call dma_page
    for j 0 nsp
      pg = call dma_page
      ka = shl j 3
      ka = add ka arr
      call mw64 ka pg
    end
    call mw64 dc arr
  end
  call xopw c 0x30 dc
  d4 = shr dc 32
  call xopw c 0x34 d4
  ; command ring: ring c of unit 0
  cr = call ring_new 0 c
  crv = or cr 1
  call xopw c 0x18 crv
  c1 = shr cr 32
  call xopw c 0x1c c1
  ; event ring and its segment table, interrupter 0
  ev = call dma_page
  call xs_set c 11 ev
  call xs_set c 12 0
  call xs_set c 13 1
  es = call dma_page
  call xs_set c 14 es
  call mw64 es ev
  e8 = add es 8
  call mw32 e8 256
  _a8 = add rt 0x28
  call mw32 _a8 1
  _a9 = add rt 0x38
  call mw64 _a9 ev
  _a10 = add rt 0x30
  call mw64 _a10 es
  ; run, no interrupts
  call xopw c 0 1
  call xhci_halt_wait c 0
  call xs_set c 15 1
  ret 1
endfn

; find, reset and start every xHCI controller (up to four); returns how many run
fn xhci_init -> i64 !hw
  call pci_scan
  call usb_clock
  n = 0
  from = 0
  loop
    ix = call pci_find 0x0c0330 from
    if lt ix 0
      break
    end
    ok = call xhci_start n ix
    if ne ok 0
      n = add n 1
      call ug_set 0 n
    else
      call xs_set n 15 0
    end
    if uge n USB_CTLS
      break
    end
    from = add ix 1
  end
  call ug_set 0 n
  ret n
endfn
