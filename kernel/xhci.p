; USB: xHCI host controller driver (polled, no interrupts). DMA structures are single zeroed frames from below 4 GiB
; (identity mapped), so a physical address is also the address the kernel uses.
; Everything a device needs lives in the tables XS (controller), XD (per slot) and RG (rings, per slot and endpoint).
static XS 512
; XS words: 0 cap base, 1 op base, 2 runtime base, 3 doorbell base, 4 context size, 5 max slots, 6 max ports,
;   7 DCBAA, 8 unused, 9 unused, 10 unused, 11 event ring, 12 event dequeue index, 13 event cycle, 14 ERST, 15 running,
;   16 command completion code, 17 command slot id, 18 command done, 19 transfer done, 20 transfer completion code,
;   21 waiting slot, 22 waiting dci, 23 residual, 24 lock, 25 events seen, 26 xHCI PCI function index, 27 devices attached
static XD 4096
; XD words per slot (32 each): 0 kind (1 keyboard, 2 mouse, 3 tablet, 4 touchpad, 5 mass storage, 9 other), 1 port,
;   2 speed, 3 input context, 4 device context, 5 interrupt dci, 6 report buffer, 7 report length, 8 bulk in dci,
;   9 bulk out dci, 10 ep0 max packet, 11 interface, 12 report descriptor length, 13 boot protocol, 14 sectors,
;   15 block size, 16 previous keyboard report, 17 touchpad last x, 18 last y, 19 finger state, 20 down tick,
;   21 moved since down, 22 report id used, 23 interrupt interval, 24 interrupt max packet, 25 bulk max packet
static RG 16384
; RG words per (slot, dci), 4 each: 0 ring frame, 1 enqueue index, 2 cycle bit

const XCMD_ENABLE_SLOT 9
const XCMD_ADDRESS 11
const XCMD_CONFIG_EP 12
const XCMD_EVAL 13
const TRB_NORMAL 1
const TRB_SETUP 2
const TRB_DATA 3
const TRB_STATUS 4
const TRB_LINK 6

; ---- physical memory access (identity mapped RAM and device windows) ----
fn m8 a:i64 -> i64 !hw
  w = phys a 1
  x = ld8 w 0
  ret x
endfn

fn m32 a:i64 -> i64 !hw
  w = phys a 4
  x = ld32 w 0
  ret x
endfn

fn mw8 a:i64 v:i64 !hw
  w = phys a 1
  st8 w 0 v
endfn

fn mw32 a:i64 v:i64 !hw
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
  w = phys pa 4096
  for i 0 512
    st64 w i 0
  end
  ret pa
endfn

fn xs_get i:i64 -> i64
  s = static XS
  r = ld64 s i
  ret r
endfn

fn xs_set i:i64 v:i64
  s = static XS
  st64 s i v
endfn

fn xd_get slot:i64 i:i64 -> i64
  d = static XD
  k = shl slot 5
  k = add k i
  r = ld64 d k
  ret r
endfn

fn xd_set slot:i64 i:i64 v:i64
  d = static XD
  k = shl slot 5
  k = add k i
  st64 d k v
endfn

fn rg_get slot:i64 dci:i64 i:i64 -> i64
  g = static RG
  k = shl slot 5
  k = add k dci
  k = shl k 2
  k = add k i
  r = ld64 g k
  ret r
endfn

fn rg_set slot:i64 dci:i64 i:i64 v:i64
  g = static RG
  k = shl slot 5
  k = add k dci
  k = shl k 2
  k = add k i
  st64 g k v
endfn

; ---- registers ----
fn xop r:i64 -> i64 !hw
  b = call xs_get 1
  b = add b r
  x = call m32 b
  ret x
endfn

fn xopw r:i64 v:i64 !hw
  b = call xs_get 1
  b = add b r
  call mw32 b v
endfn

fn xdoorbell slot:i64 target:i64 !hw
  b = call xs_get 3
  o = shl slot 2
  b = add b o
  call mw32 b target
endfn

; ---- rings ----
fn ring_new slot:i64 dci:i64 -> i64 !hw
  pa = call dma_page
  call rg_set slot dci 0 pa
  call rg_set slot dci 1 0
  call rg_set slot dci 2 1
  ret pa
endfn

; queue one TRB (control word without the cycle bit); returns the TRB's physical address
fn ring_push slot:i64 dci:i64 w0:i64 w1:i64 w2:i64 w3:i64 -> i64 !hw
  pa = call rg_get slot dci 0
  enq = call rg_get slot dci 1
  cyc = call rg_get slot dci 2
  if eq enq 255
    la = add pa 4080
    call mw64 la pa
    ; type 6 (Link) in bits 10..15, and "toggle the cycle bit"
    lc = or 0x1800 0x2
    lc = or lc cyc
    la8 = add la 12
    call mw32 la8 lc
    cyc = xor cyc 1
    call rg_set slot dci 2 cyc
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
  call rg_set slot dci 1 e1
  ret t
endfn

; ---- events (polled) ----
fn xhci_event e:i64 !hw
  _a1 = add e 8
  d2 = call m32 _a1
  _a2 = add e 12
  d3 = call m32 _a2
  ty = shr d3 10
  ty = and ty 63
  cc = shr d2 24
  slot = shr d3 24
  if eq ty 33
    call xs_set 16 cc
    call xs_set 17 slot
    call xs_set 18 1
  end
  if eq ty 32
    dci = shr d3 16
    dci = and dci 31
    ws = call xs_get 21
    wd = call xs_get 22
    hit = 0
    if eq ws slot
      if eq wd dci
        hit = 1
      end
    end
    res = and d2 0xffffff
    call xs_set 23 res
    if ne hit 0
      call xs_set 20 cc
      call xs_set 19 1
    else
      call hid_event slot dci cc
    end
  end
endfn

; only one poller at a time (the USB thread and any thread waiting on a transfer both call this)
fn xhci_poll !hw
  f = call irq_save
  l = call xs_get 24
  if ne l 0
    call irq_restore f
    ret
  end
  call xs_set 24 1
  call irq_restore f
  call xhci_poll_run
  call xs_set 24 0
endfn

fn xhci_poll_run !hw
  rt = call xs_get 2
  loop
    deq = call xs_get 12
    cyc = call xs_get 13
    ev = call xs_get 11
    e = shl deq 4
    e = add e ev
    e12 = add e 12
    d3 = call m32 e12
    c = and d3 1
    if ne c cyc
      break
    end
    call xhci_event e
    n = call xs_get 25
    n = add n 1
    call xs_set 25 n
    deq = add deq 1
    if eq deq 256
      deq = 0
      cyc = xor cyc 1
      call xs_set 13 cyc
    end
    call xs_set 12 deq
    p = shl deq 4
    p = add p ev
    p = or p 8
    ra = add rt 0x38
    call mw64 ra p
  end
endfn

; run a command TRB, wait for its completion event; returns completion code (1 = success), 0 on timeout
fn xhci_cmd w0:i64 w1:i64 w3:i64 -> i64 !hw
  call xs_set 18 0
  x = call ring_push 0 0 w0 w1 0 w3
  call xdoorbell 0 0
  r = 0
  t0 = rdtsc
  loop
    call xhci_poll
    d = call xs_get 18
    if ne d 0
      r = call xs_get 16
      break
    end
    pause
    late = call waited t0 4
    if ne late 0
      break
    end
  end
  ret r
endfn

; wait for the transfer event of (slot, dci); returns completion code or 0 on timeout
fn xhci_wait slot:i64 dci:i64 -> i64 !hw
  call xs_set 21 slot
  call xs_set 22 dci
  call xs_set 19 0
  call xdoorbell slot dci
  r = 0
  t0 = rdtsc
  loop
    call xhci_poll
    d = call xs_get 19
    if ne d 0
      r = call xs_get 20
      break
    end
    pause
    late = call waited t0 4
    if ne late 0
      break
    end
  end
  call xs_set 21 0
  call xs_set 22 0
  ret r
endfn

; ---- control transfers on endpoint 0 ----
; dir 0 = no data / OUT, 1 = IN; data at physical address buf (len bytes); returns completion code
fn usb_ctrl slot:i64 setup:i64 buf:i64 len:i64 dir:i64 -> i64 !hw
  trt = 0
  if ne len 0
    trt = 2
    if ne dir 0
      trt = 3
    end
  end
  sc = shl trt 16
  sc = or sc 0x840
  x = call ring_push slot 1 setup 8 0 sc
  if ne len 0
    dc = 0xc00
    if ne dir 0
      dc = or dc 0x10000
    end
    x = call ring_push slot 1 buf len 0 dc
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
  x = call ring_push slot 1 0 0 0 st
  cc = call xhci_wait slot 1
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

fn usb_get_desc slot:i64 ty:i64 idx:i64 wi:i64 buf:i64 len:i64 -> i64 !hw
  v = shl ty 8
  v = or v idx
  rt = 0x80
  if eq ty 0x22
    rt = 0x81
  end
  sp = call usb_setup rt 6 v wi len
  cc = call usb_ctrl slot sp buf len 1
  ret cc
endfn

fn usb_set_config slot:i64 cfg:i64 -> i64 !hw
  sp = call usb_setup 0 9 cfg 0 0
  cc = call usb_ctrl slot sp 0 0 0
  ret cc
endfn

; class request to an interface: SET_PROTOCOL (0x0b), SET_IDLE (0x0a)
fn usb_class_if slot:i64 rq:i64 wv:i64 iface:i64 -> i64 !hw
  sp = call usb_setup 0x21 rq wv iface 0
  cc = call usb_ctrl slot sp 0 0 0
  ret cc
endfn

; ---- contexts ----
; byte address of context index c (0 input control, 1 slot, 2.. endpoints) inside an input context frame
fn ctx_at base:i64 c:i64 -> i64
  z = call xs_get 4
  o = mul c z
  a = add base o
  ret a
endfn

fn ctx_w base:i64 c:i64 d:i64 v:i64 !hw
  a = call ctx_at base c
  o = shl d 2
  a = add a o
  call mw32 a v
endfn

; ---- controller bring-up ----
fn xhci_reset_wait !hw
  for i 0 2000000
    c = call xop 0
    s = call xop 4
    a = and c 2
    b = and s 0x800
    t = or a b
    if eq t 0
      break
    end
    pause
  end
endfn

; find, reset and start the first xHCI controller; returns 1 on success
fn xhci_init -> i64 !hw
  call pci_scan
  ix = call pci_find 0x0c0330 0
  if lt ix 0
    ret 0
  end
  bdf = call pci_get ix 0
  call xs_set 26 ix
  bar = call pci_bar bdf 0
  call pci_enable bdf
  if eq bar 0
    ret 0
  end
  call xs_set 0 bar
  cl = call m8 bar
  op = add bar cl
  call xs_set 1 op
  _a3 = add bar 4
  hcs1 = call m32 _a3
  _a4 = add bar 8
  hcs2 = call m32 _a4
  _a5 = add bar 0x10
  hcc = call m32 _a5
  _a6 = add bar 0x14
  dbo = call m32 _a6
  _a7 = add bar 0x18
  rto = call m32 _a7
  db = add bar dbo
  rt = add bar rto
  call xs_set 2 rt
  call xs_set 3 db
  csz = 32
  t = and hcc 4
  if ne t 0
    csz = 64
  end
  call xs_set 4 csz
  ms = and hcs1 0xff
  mp = shr hcs1 24
  call xs_set 5 ms
  call xs_set 6 mp
  ; stop, reset
  c = call xop 0
  c = and c 0xfffffffe
  call xopw 0 c
  for i 0 1000000
    s = call xop 4
    h = and s 1
    if ne h 0
      break
    end
  end
  call xopw 0 2
  call xhci_reset_wait
  ; slots
  call xopw 0x38 ms
  ; device context base array (+ scratchpad buffers when the controller asks)
  dc = call dma_page
  call xs_set 7 dc
  nlo = shr hcs2 27
  nhi = shr hcs2 21
  nhi = and nhi 31
  nhi = shl nhi 5
  nsp = or nlo nhi
  if ne nsp 0
    arr = call dma_page
    for k 0 nsp
      pg = call dma_page
      ka = shl k 3
      ka = add ka arr
      call mw64 ka pg
    end
    call mw64 dc arr
  end
  call xopw 0x30 dc
  d4 = shr dc 32
  call xopw 0x34 d4
  ; command ring
  cr = call ring_new 0 0
  crv = or cr 1
  call xopw 0x18 crv
  c1 = shr cr 32
  call xopw 0x1c c1
  ; event ring and its segment table, interrupter 0
  ev = call dma_page
  call xs_set 11 ev
  call xs_set 12 0
  call xs_set 13 1
  es = call dma_page
  call xs_set 14 es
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
  call xopw 0 1
  for i 0 1000000
    s = call xop 4
    h = and s 1
    if eq h 0
      break
    end
  end
  call xs_set 15 1
  ret 1
endfn
