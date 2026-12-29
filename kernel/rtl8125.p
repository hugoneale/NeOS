; N1: Realtek RTL8125 2.5 Gbit ethernet (10ec:8125, also sold as 10ec:8162), the wired chip of most AM5 and LGA1700 boards.
; Registers are memory mapped at BAR 2. Polled like the other adapters: 32 receive descriptors with 2048-byte buffers,
; 8 transmit descriptors, one frame sent at a time.
;
; The start follows what Linux does for the same chip (r8169, v6.6: probe, rtl_hw_init_8125, rtl8125b_hw_phy_config,
; rtl_hw_start_8125b), register by register, because the chip's own documentation is not public. The parts that only matter
; to Linux are left out: interrupts, ASPM (switched off here and left off), jumbo frames, checksum and VLAN offload, the PHY
; firmware patch (Linux runs without it too).
;
; QEMU has no model of this chip. tests/qemu-rtl8125 holds a stand-in written from the same register list; see docs/NETWORK.md
; for what that does and does not prove.
static R25S 128
; R25S words: 0 mmio base, 1 size of the BAR, 2 rx ring address, 3 tx ring address, 4 next rx index, 5 next tx index,
;             6 chip version (XID), 7 one if it is an RTL8125B, 8 frames dropped for an error or a fragment,
;             9 how far the start got (see r169_init), 10 receive buffers, 11 where the chip finds them, 12 send buffers,
;             13 where the chip finds them
; Rings and buffers come from dma_alloc and the chip is told dma_pa of them, so the same source runs inside the kernel's tests
; and in the network service (svc/net.p). What the start-up log shows is also kept in NICS words 9 (how far the start got)
; and 10 (chip version, bit 16 set for an 8125B), which the service hands out.
const R25_RXN 32
const R25_TXN 8
const R25_OWN 0x80000000
const R25_EOR 0x40000000
const R25_FL 0x30000000

fn r25_g i:i64 -> i64
  s = static R25S
  r = ld64 s i
  ret r
endfn

fn r25_s i:i64 v:i64
  s = static R25S
  st64 s i v
endfn

fn r25_r8 off:i64 -> i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  v = ld8 w off
  v = and v 0xff
  ret v
endfn

fn r25_r16 off:i64 -> i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  i = shr off 1
  v = ld16 w i
  v = and v 0xffff
  ret v
endfn

fn r25_r32 off:i64 -> i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  i = shr off 2
  v = ld32 w i
  v = and v 0xffffffff
  ret v
endfn

fn r25_w8 off:i64 v:i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  st8 w off v
endfn

fn r25_w16 off:i64 v:i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  i = shr off 1
  st16 w i v
endfn

fn r25_w32 off:i64 v:i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  i = shr off 2
  st32 w i v
endfn

; at least us microseconds: counted on the processor's clock as if it ran at 6 GHz, so a slower one waits longer
fn r25_udelay us:i64 !hw
  want = mul us 6000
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

; wait until (the byte at off & mask) == want, at most n tries us microseconds apart. Returns 1 when it came.
fn r25_wait8 off:i64 mask:i64 want:i64 n:i64 us:i64 -> i64 !hw
  for i 0 n
    v = call r25_r8 off
    v = and v mask
    if eq v want
      ret 1
    end
    call r25_udelay us
  end
  ret 0
endfn

; the same for bit 31 of the 32-bit register at off: want is 0 or 1
fn r25_wait31 off:i64 want:i64 n:i64 us:i64 -> i64 !hw
  for i 0 n
    v = call r25_r32 off
    v = shr v 31
    v = and v 1
    if eq v want
      ret 1
    end
    call r25_udelay us
  end
  ret 0
endfn

; the chip's inner registers ("MAC OCP"), 16 bits each at even addresses
fn r25_mo_w reg:i64 v:i64 !hw
  x = shl reg 15
  x = or x 0x80000000
  v = and v 0xffff
  x = or x v
  call r25_w32 0xb0 x
endfn

fn r25_mo_r reg:i64 -> i64 !hw
  x = shl reg 15
  call r25_w32 0xb0 x
  v = call r25_r32 0xb0
  v = and v 0xffff
  ret v
endfn

; clear the bits of mask, then set the bits of bits
fn r25_mo_m reg:i64 mask:i64 bits:i64 !hw
  v = call r25_mo_r reg
  nm = xor mask 0xffff
  v = and v nm
  v = or v bits
  call r25_mo_w reg v
endfn

; the cable side's registers ("PHY OCP"); the standard ones sit at 0xa400 + 2 * number
fn r25_po_w reg:i64 v:i64 !hw
  x = shl reg 15
  x = or x 0x80000000
  v = and v 0xffff
  x = or x v
  call r25_w32 0xb8 x
  ok = call r25_wait31 0xb8 0 10 25
endfn

fn r25_po_r reg:i64 -> i64 !hw
  x = shl reg 15
  call r25_w32 0xb8 x
  ok = call r25_wait31 0xb8 1 10 25
  if eq ok 0
    ret 0
  end
  v = call r25_r32 0xb8
  v = and v 0xffff
  ret v
endfn

fn r25_po_m reg:i64 mask:i64 bits:i64 !hw
  v = call r25_po_r reg
  nm = xor mask 0xffff
  v = and v nm
  v = or v bits
  call r25_po_w reg v
endfn

; a PHY parameter: its number goes to 0xa436, its value is at 0xa438
fn r25_po_p parm:i64 mask:i64 bits:i64 !hw
  call r25_po_w 0xa436 parm
  call r25_po_m 0xa438 mask bits
endfn

; the PCI Express side's registers. Linux keeps five bits of the number, so its 0x4b lands on 0x0b: the same is done here,
; because that is what runs on every PC with this chip.
fn r25_ep_r reg:i64 -> i64 !hw
  x = and reg 0x1f
  x = shl x 16
  call r25_w32 0x80 x
  ok = call r25_wait31 0x80 1 100 10
  if eq ok 0
    ret 0xffff
  end
  v = call r25_r32 0x80
  v = and v 0xffff
  ret v
endfn

fn r25_ep_m reg:i64 mask:i64 bits:i64 !hw
  v = call r25_ep_r reg
  nm = xor mask 0xffff
  v = and v nm
  v = or v bits
  x = and reg 0x1f
  x = shl x 16
  x = or x 0x80000000
  x = or x v
  call r25_w32 0x80 x
  ok = call r25_wait31 0x80 0 100 10
  call r25_udelay 10
endfn

; one register byte: clear the bits of mask, set the bits of bits
fn r25_m8 off:i64 mask:i64 bits:i64 !hw
  v = call r25_r8 off
  nm = xor mask 0xff
  v = and v nm
  v = or v bits
  call r25_w8 off v
endfn

; hold back what comes in from the cable, and wait until the chip's own queues are empty
fn r25_gate_on !hw
  v = call r25_r32 0xf0
  v = or v 0x80000
  call r25_w32 0xf0 v
  call r25_udelay 2000
  isb = call r25_g 7
  if ne isb 0
    call r25_m8 0x37 0 0x80
  end
  ok = call r25_wait8 0xd3 0x30 0x30 42 100
  if ne isb 0
    for i 0 42
      v = call r25_r16 0xe2
      v = and v 0x0103
      if eq v 0x0103
        break
      end
      call r25_udelay 100
    end
  end
endfn

fn r25_reset -> i64 !hw
  call r25_w8 0x37 0x10
  ok = call r25_wait8 0x37 0x10 0 1000 100
  ret ok
endfn

; map the registers and read which chip it is. Changes nothing in the chip. Returns the version (XID), or 0 when the
; registers cannot be read or this is not an 8125.
fn r25_map bdf:i64 -> i64 !hw
  id = call pci_r32 bdf 0
  d = shr id 16
  d = and d 0xffff
  v = and id 0xffff
  if ne v 0x10ec
    ret 0
  end
  ok = 0
  if eq d 0x8125
    ok = 1
  end
  if eq d 0x8162
    ok = 1
  end
  if eq ok 0
    ret 0
  end
  bar = call pci_bar bdf 2
  if eq bar 0
    ret 0
  end
  ; the chip's registers take 64 KiB
  sz = 65536
  call r25_s 0 bar
  call r25_s 1 sz
  tc = call r25_r32 0x40
  if eq tc 0xffffffff
    ret 0
  end
  xid = shr tc 20
  xid = and xid 0xfcf
  call r25_s 6 xid
  isb = 0
  x7 = and xid 0x7cf
  if eq x7 0x641
    isb = 1
  end
  call r25_s 7 isb
  x = shl isb 16
  x = or x xid
  call nic_set 10 x
  if eq xid 0
    xid = 0x1000
  end
  ret xid
endfn

; the six address bytes at register off, byte 0 lowest
fn r25_mac_at off:i64 -> i64 !hw
  mac = 0
  for i 0 6
    o = add off i
    b = call r25_r8 o
    sh = shl i 3
    b = shl b sh
    mac = or mac b
  end
  ret mac
endfn

; an address a card may have: not all zero, not a group address
fn r25_mac_ok mac:i64 -> i64
  if eq mac 0
    ret 0
  end
  g = and mac 1
  if ne g 0
    ret 0
  end
  ret 1
endfn

; the card may have been left asleep (PCI power state D3) by the system that ran before: wake it
fn r25_wake bdf:i64 !hw
  st = call pci_r16 bdf 6
  st = and st 0x10
  if eq st 0
    ret
  end
  p = call pci_r32 bdf 0x34
  p = and p 0xfc
  for i 0 32
    if ult p 0x40
      break
    end
    h = call pci_r32 bdf p
    id = and h 0xff
    if eq id 1
      o = add p 4
      cs = call pci_r32 bdf o
      ps = and cs 3
      if ne ps 0
        cs = and cs 0xfffffffc
        call pci_w32 bdf o cs
        call nic_delay 3
      end
      break
    end
    p = shr h 8
    p = and p 0xfc
  end
endfn

; the chip comes out of the firmware's hands: its own management mode off, queues ready
fn r25_hw_init !hw
  call r25_gate_on
  call r25_m8 0x37 0x0c 0
  call r25_udelay 1000
  call r25_m8 0xd3 0x80 0
  call r25_mo_m 0xe8de 0x4000 0
  ok = call r25_wait8 0xd3 2 2 42 100
  call r25_mo_w 0xc0aa 0x07d0
  call r25_mo_w 0xc0a6 0x0150
  call r25_mo_w 0xc01e 0x5555
  ok = call r25_wait8 0xd3 2 2 42 100
endfn

; the cable side: Realtek's settings for the 8125B, all speeds offered up to 2.5 Gbit, then a fresh negotiation
fn r25_phy !hw
  isb = call r25_g 7
  if ne isb 0
    call r25_po_m 0xa442 0 0x0800
    call r25_po_m 0xac46 0x00f0 0x0090
    call r25_po_m 0xad30 0x0003 0x0001
    call r25_po_w 0xb87c 0x80f5
    call r25_po_w 0xb87e 0x760e
    call r25_po_w 0xb87c 0x8107
    call r25_po_w 0xb87e 0x360e
    call r25_po_w 0xb87c 0x8551
    call r25_po_m 0xb87e 0xff00 0x0800
    call r25_po_m 0xbf00 0xe000 0xa000
    call r25_po_m 0xbf46 0x0f00 0x0300
    for i 0 10
      pn = mul i 6
      pn = add pn 0x8044
      call r25_po_p pn 0xffff 0x2417
    end
    call r25_po_m 0xa4ca 0 0x0040
    call r25_po_m 0xbf84 0xe000 0xa000
    call r25_po_m 0xa5b4 0x8000 0
    call r25_po_m 0xa6d4 0x0001 0
    call r25_po_m 0xa6d8 0x0010 0
    call r25_po_m 0xa428 0x0080 0
    call r25_po_m 0xa4a2 0x0200 0
  end
  ; reset the PHY (this also takes it out of power-down), at most 600 ms
  call r25_po_w 0xa400 0x9000
  for i 0 600
    v = call r25_po_r 0xa400
    v = and v 0x8000
    if eq v 0
      break
    end
    call r25_udelay 1000
  end
  ; offer 10 and 100 Mbit both ways, 1 Gbit and 2.5 Gbit full duplex; no pause frames, the stack above does not slow down
  call r25_po_w 0xa408 0x01e1
  call r25_po_m 0xa412 0x0300 0x0200
  call r25_po_m 0xa5d4 0x0080 0x0080
  call r25_po_w 0xa400 0x1200
endfn

; the long list of chip settings Linux applies before the receiver and the sender are switched on
fn r25_tune !hw
  isb = call r25_g 7
  big = 0
  sz = call r25_g 1
  if uge sz 0x8000
    big = 1
  end
  ; no interrupt held back
  for i 0 64
    o = shl i 2
    o = add o 0xa00
    call r25_w32 o 0
  end
  if ne isb 0
    call r25_ep_m 0x0b 0xffff 0xa908
    call r25_ep_m 0x1e 0xffff 0x20eb
    call r25_ep_m 0x4b 0xffff 0xa908
    call r25_ep_m 0x5e 0xffff 0x20eb
    call r25_ep_m 0x22 0x0030 0x0020
    call r25_ep_m 0x62 0x0030 0x0020
  end
  call r25_m8 0x54 0x02 0
  if ne big 0
    call r25_w16 0x382 0x221b
    call r25_w8 0x4500 0
    call r25_w16 0x4800 0
  end
  call r25_mo_m 0xd40a 0x0010 0
  call r25_m8 0x52 0x10 0
  call r25_mo_w 0xc140 0xffff
  call r25_mo_w 0xc142 0xffff
  call r25_mo_m 0xd3e2 0x0fff 0x03a9
  call r25_mo_m 0xd3e4 0x00ff 0
  call r25_mo_m 0xe860 0 0x0080
  ; the old layout of the transmit descriptors, the one used below
  call r25_mo_m 0xeb58 0x0001 0
  if ne isb 0
    call r25_mo_m 0xe614 0x0700 0x0200
    call r25_mo_m 0xe63e 0x0c30 0
  else
    call r25_mo_m 0xe614 0x0700 0x0400
    call r25_mo_m 0xe63e 0x0c30 0x0020
  end
  call r25_mo_m 0xc0b4 0 0x000c
  call r25_mo_m 0xeb6a 0x00ff 0x0033
  call r25_mo_m 0xeb50 0x03e0 0x0040
  call r25_mo_m 0xe056 0x00f0 0x0030
  call r25_mo_m 0xe040 0x1000 0
  call r25_mo_m 0xea1c 0x0003 0x0001
  call r25_mo_m 0xe0c0 0x4f0f 0x4403
  call r25_mo_m 0xe052 0x0080 0x0068
  call r25_mo_m 0xd430 0x0fff 0x047f
  call r25_mo_m 0xea1c 0x0004 0
  call r25_mo_m 0xeb54 0 0x0001
  call r25_udelay 1
  call r25_mo_m 0xeb54 0x0001 0
  if ne big 0
    v = call r25_r16 0x1880
    v = and v 0xffcf
    call r25_w16 0x1880 v
  end
  call r25_mo_w 0xe098 0xc302
  for i 0 10
    v = call r25_mo_r 0xe00e
    v = and v 0x2000
    if eq v 0
      break
    end
    call r25_udelay 1000
  end
  ; energy saving on an idle cable: the timer for a 1500-byte frame
  if ne isb 0
    if ne big 0
      call r25_w16 0x6048 0x05fe
    end
    call r25_mo_m 0xe040 0 0x0003
  else
    call r25_mo_m 0xe040 0 0x0003
    call r25_mo_m 0xeb62 0 0x0006
  end
  ; let frames in again
  v = call r25_r32 0xf0
  v = and v 0xfff7ffff
  call r25_w32 0xf0 v
endfn

; 1 when the rings and buffers are there
fn r25_rings -> i64 !hw
  ra = call r25_g 2
  if eq ra 0
    ra = call dma_alloc 4096
    ta = call dma_alloc 4096
    bv = call dma_alloc 65536
    tv = call dma_alloc 16384
    if eq tv 0
      ret 0
    end
    call r25_s 2 ra
    call r25_s 3 ta
    call r25_s 10 bv
    x = call dma_pa bv
    call r25_s 11 x
    call r25_s 12 tv
    x = call dma_pa tv
    call r25_s 13 x
  end
  ra = call r25_g 2
  ba = call r25_g 11
  rw = phys ra 512
  for i 0 R25_RXN
    a = mul i 2048
    a = add a ba
    d = mul i 2
    d = add d 1
    st64 rw d a
    o = mul i 4
    o1 = add o 1
    st32 rw o1 0
    f = or R25_OWN 2048
    last = sub R25_RXN 1
    if eq i last
      f = or f R25_EOR
    end
    st32 rw o f
  end
  call r25_s 4 0
  ta = call r25_g 3
  tw = phys ta 128
  for i 0 R25_TXN
    d = mul i 2
    st64 tw d 0
    d = add d 1
    st64 tw d 0
  end
  lo = sub R25_TXN 1
  lo = mul lo 4
  st32 tw lo R25_EOR
  call r25_s 5 0
  fence
  ret 1
endfn

fn r169_link -> i64 !hw
  ps = call r25_r8 0x6c
  ps = shr ps 1
  ps = and ps 1
  ret ps
endfn

; returns 0 when the card runs, else the step that failed: 1 the registers do not answer, 2 the reset does not finish,
; 3 no usable address, 4 the second reset does not finish, 5 no memory for the rings
fn r25_start bdf:i64 -> i64 !hw
  call r25_wake bdf
  xid = call r25_map bdf
  if eq xid 0
    ret 1
  end
  ; no interrupts, nothing accepted while the chip is set up
  call r25_w32 0x38 0
  call r25_w32 0x3c 0xffffffff
  v = call r25_r32 0x44
  v = and v 0xffffffc0
  call r25_w32 0x44 v
  call r25_w32 0x44 0x40000700
  call r25_hw_init
  ok = call r25_reset
  if eq ok 0
    ret 2
  end
  ; the address: the copy the chip keeps of its factory one, else what the firmware left in the address register
  mac = 0
  sz = call r25_g 1
  if uge sz 0x8000
    mac = call r25_mac_at 0x19e0
  end
  good = call r25_mac_ok mac
  if eq mac 0xffffffffffff
    good = 0
  end
  if ne good 0
    call r25_w8 0x50 0xc0
    hi = shr mac 32
    call r25_w32 4 hi
    v = call r25_r8 0x37
    lo = and mac 0xffffffff
    call r25_w32 0 lo
    v = call r25_r8 0x37
    call r25_w8 0x50 0
  else
    mac = call r25_mac_at 0
    good = call r25_mac_ok mac
    if eq good 0
      ret 3
    end
  end
  call nic_set 2 mac
  call r25_phy
  ; stop and reset once more, as Linux does each time it opens the card, then the settings
  call r25_w32 0x38 0
  call r25_w32 0x3c 0xffffffff
  v = call r25_r32 0x44
  v = and v 0xffffffc0
  call r25_w32 0x44 v
  call r25_gate_on
  call r25_udelay 2000
  ok = call r25_reset
  if eq ok 0
    ret 4
  end
  ok = call r25_rings
  if eq ok 0
    ret 5
  end
  call r25_w8 0x50 0xc0
  ; power saving on the PCI Express link stays off
  call r25_mo_m 0xe092 0x00ff 0
  call r25_m8 0x53 0x80 0
  call r25_m8 0x56 0x01 0
  cp = call r25_r16 0xe0
  cp = and cp 0x2063
  call r25_w16 0xe0 cp
  call r25_tune
  call r25_mo_m 0xc0ac 0 0x1f80
  call r25_w16 0xda 0x4000
  ta = call r25_g 3
  ta = call dma_pa ta
  ra = call r25_g 2
  ra = call dma_pa ra
  hi = shr ta 32
  call r25_w32 0x24 hi
  call r25_w32 0x20 ta
  hi = shr ra 32
  call r25_w32 0xe8 hi
  call r25_w32 0xe4 ra
  call r25_w8 0x50 0
  v = call r25_r8 0x37
  ; sender and receiver on; accept frames for this address, broadcast and every group address
  call r25_w8 0x37 0x0c
  call r25_w32 0x44 0x40000700
  call r25_w32 0x40 0x03000700
  call r25_w32 0x0c 0xffffffff
  call r25_w32 0x08 0xffffffff
  v = call r25_r32 0x44
  v = and v 0xffffffc0
  v = or v 0x0e
  call r25_w32 0x44 v
  ; the two ends of the cable agree on a speed in two to five seconds: wait three here, DHCP goes on trying after that
  for i 0 150
    up = call r169_link
    if ne up 0
      break
    end
    call nic_delay 2
  end
  ret 0
endfn

; R25S word 9 tells the start-up log how far the start got: 1 running, 2 the card runs, 16 + step when a step failed
fn r169_init bdf:i64 -> i64 !hw
  call r25_s 9 1
  call nic_set 9 1
  e = call r25_start bdf
  if ne e 0
    e = add e 16
    call r25_s 9 e
    call nic_set 9 e
    ret 0
  end
  call r25_s 9 2
  call nic_set 9 2
  up = call r169_link
  call nic_set 1 up
  ret 1
endfn

fn r169_send a:i64 ln:i64 -> i64 !hw
  up = call r169_link
  call nic_set 1 up
  if eq up 0
    ret 0
  end
  ta = call r25_g 3
  ix = call r25_g 5
  tw = phys ta 128
  o = mul ix 4
  st = ld32 tw o
  own = and st R25_OWN
  if ne own 0
    ret 0
  end
  tba = call r25_g 12
  tbp = call r25_g 13
  bo = mul ix 2048
  buf = add bo tba
  call mem_copy buf a ln
  n = ln
  if ult n 60
    pad = sub 60 n
    pa = add buf n
    call mem_zero pa pad
    n = 60
  end
  d = mul ix 2
  d = add d 1
  bp = add bo tbp
  st64 tw d bp
  o1 = add o 1
  st32 tw o1 0
  f = or R25_OWN R25_FL
  f = or f n
  last = sub R25_TXN 1
  if eq ix last
    f = or f R25_EOR
  end
  fence
  st32 tw o f
  fence
  call r25_w16 0x90 1
  nx = add ix 1
  nx = and nx 7
  call r25_s 5 nx
  t0 = call kst_get 2
  ok = 0
  loop
    st = ld32 tw o
    own = and st R25_OWN
    if eq own 0
      ok = 1
      break
    end
    now = call kst_get 2
    dt = sub now t0
    if ugt dt 100
      break
    end
    pause
  end
  ret ok
endfn

fn r169_recv -> i64 !hw
  ra = call r25_g 2
  rw = phys ra 512
  for k 0 R25_RXN
    ix = call r25_g 4
    o = mul ix 4
    st = ld32 rw o
    own = and st R25_OWN
    if ne own 0
      ret 0
    end
    r = 0
    fl = and st R25_FL
    er = and st 0x200000
    if eq fl R25_FL
      if eq er 0
        n = and st 0x3fff
        if ugt n 4
          n = sub n 4
          if ule n 1514
            ba = call r25_g 10
            src = mul ix 2048
            src = add src ba
            nbb = static NRXB
            nb = addr nbb
            call mem_copy nb src n
            r = n
          end
        end
      end
    end
    ; back to the chip
    o1 = add o 1
    st32 rw o1 0
    f = or R25_OWN 2048
    last = sub R25_RXN 1
    if eq ix last
      f = or f R25_EOR
    end
    fence
    st32 rw o f
    nx = add ix 1
    nx = and nx 31
    call r25_s 4 nx
    if ne r 0
      ret r
    end
    dr = call r25_g 8
    dr = add dr 1
    call r25_s 8 dr
  end
  ret 0
endfn
