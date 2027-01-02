; N1: Realtek RTL8125B 2.5 Gbit ethernet (10ec:8125, also sold as 10ec:8162), the wired chip of many AM5 and LGA1700 boards.
; Registers are memory mapped at BAR 2. Polled like the other adapters: 32 receive descriptors with 2048-byte buffers,
; 8 transmit descriptors, one frame sent at a time.
;
; Realtek does not publish the chip's documentation. What the chip needs, in which order, and the values of its settings are
; taken from OpenBSD's driver, sys/dev/pci/if_rge.c 1.53 and if_rgereg.h 1.24, which carry this notice:
;
;   Copyright (c) 2019, 2020, 2023-2026 Kevin Lo <kevlo@openbsd.org>
;
;   Permission to use, copy, modify, and distribute this software for any purpose with or without fee is hereby granted,
;   provided that the above copyright notice and this permission notice appear in all copies.
;
;   THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES WITH REGARD TO THIS SOFTWARE INCLUDING ALL
;   IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT,
;   INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
;   ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF
;   THIS SOFTWARE.
;
; Left out, and why: Realtek's two microcode patches (files of their own, with a licence of their own; OpenBSD does not start
; the chip without them, so this is the one known difference), two settings above 0xff in PCI configuration space (a service
; cannot reach them), interrupts, checksum and VLAN help, several queues, every chip but the 8125B.
;
; QEMU has no model of this chip. tests/qemu-rtl8125 holds a stand-in written from the same source; see docs/NETWORK.md
; for what that does and does not prove.
static R25S 128
; R25S words: 0 mmio base, 1 size of the BAR, 2 rx ring address, 3 tx ring address, 4 next rx index, 5 next tx index,
;             6 chip version (bits 20 to 30 of TXCFG), 8 frames dropped for an error or a fragment,
;             10 receive buffers, 11 where the chip finds them, 12 send buffers, 13 where the chip finds them
; Rings and buffers come from dma_alloc and the chip is told dma_pa of them, so the same source runs inside the kernel's tests
; and in the network service (svc/net.p). What the start-up log shows is kept in NICS words 12 (how far the start got, see
; r169_init) and 13 (chip version, bit 16 set for an 8125B), which the service hands out.
;
; A descriptor is 32 bytes in both rings. Send: word 0 the command, word 1 extras, words 2 and 3 the buffer, the rest unused.
; Receive: words 4 and 5 the buffer, word 6 extras, word 7 the command. The bits for first and last part of a frame differ.
const R25_RXN 32
const R25_TXN 8
const R25_OWN 0x80000000
const R25_EOR 0x40000000
const R25_TXALL 0x30000000
const R25_RXALL 0x03000000
const R25_RXERR 0x00100000

; registers
const R25_MAC0 0x00
const R25_MAR0 0x08
const R25_TXLO 0x20
const R25_TXHI 0x24
const R25_INTCFG0 0x34
const R25_CMD 0x37
const R25_IMR 0x38
const R25_ISR 0x3c
const R25_TXCFG 0x40
const R25_RXCFG 0x44
const R25_EECMD 0x50
const R25_CFG1 0x52
const R25_CFG2 0x53
const R25_CFG5 0x56
const R25_TDFNR 0x57
const R25_CSIDR 0x64
const R25_CSIAR 0x68
const R25_PHYSTAT 0x6c
const R25_PMCH 0x6f
const R25_INTCFG1 0x7a
const R25_EPHYAR 0x80
const R25_TXSTART 0x90
const R25_MACOCP 0xb0
const R25_PHYOCP 0xb8
const R25_DLLPR 0xd0
const R25_TWICMD 0xd2
const R25_MCUCMD 0xd3
const R25_RXMAX 0xda
const R25_IM 0xe2
const R25_RXLO 0xe4
const R25_RXHI 0xe8
const R25_PPSW 0xf2
const R25_ADDR0 0x19e0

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

fn r25_w8 off:i64 v:i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  st8 w off v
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

fn r25_w16 off:i64 v:i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  i = shr off 1
  st16 w i v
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

fn r25_w32 off:i64 v:i64 !hw
  b = call r25_g 0
  n = call r25_g 1
  w = phys b n
  i = shr off 2
  st32 w i v
endfn

; a register of one byte: clear the bits of off, then set the bits of on
fn r25_m8 reg:i64 off:i64 on:i64 !hw
  v = call r25_r8 reg
  nm = xor off 0xff
  v = and v nm
  v = or v on
  call r25_w8 reg v
endfn

; a register of two bytes: clear the bits of off, then set the bits of on
fn r25_m16 reg:i64 off:i64 on:i64 !hw
  v = call r25_r16 reg
  nm = xor off 0xffff
  v = and v nm
  v = or v on
  call r25_w16 reg v
endfn

; a register of four bytes: clear the bits of off, then set the bits of on
fn r25_m32 reg:i64 off:i64 on:i64 !hw
  v = call r25_r32 reg
  nm = xor off 0xffffffff
  v = and v nm
  v = or v on
  call r25_w32 reg v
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

; The chip has three more sets of registers behind a window each: the command goes in with the number in the upper half and, to
; write, the top bit set. The chip clears the top bit when a write is done and sets it when a value asked for is there. Wait for
; that, at most 20 ms; what the window holds at the end is the answer.
fn r25_busy win:i64 want:i64 -> i64 !hw
  v = 0
  for i 0 20000
    call r25_udelay 1
    v = call r25_r32 win
    b = shr v 31
    if eq b want
      break
    end
  end
  ret v
endfn

; the chip's own inner registers, 16 bits each at even addresses; this window needs no waiting
fn r25_mac_w reg:i64 v:i64 !hw
  x = shr reg 1
  x = shl x 16
  v = and v 0xffff
  x = or x v
  x = or x 0x80000000
  call r25_w32 R25_MACOCP x
endfn

fn r25_mac_r reg:i64 -> i64 !hw
  x = shr reg 1
  x = shl x 16
  call r25_w32 R25_MACOCP x
  v = call r25_r32 R25_MACOCP
  v = and v 0xffff
  ret v
endfn

; an inner register: clear the bits of off, then set the bits of on
fn r25_mac_m reg:i64 off:i64 on:i64 !hw
  v = call r25_mac_r reg
  nm = xor off 0xffff
  v = and v nm
  v = or v on
  call r25_mac_w reg v
endfn

; the registers of the cable side (the PHY); the standard ones of every ethernet PHY are at 0xa400 + 2 * number
fn r25_phy_w reg:i64 v:i64 !hw
  x = shr reg 1
  x = shl x 16
  v = and v 0xffff
  x = or x v
  x = or x 0x80000000
  call r25_w32 R25_PHYOCP x
  v = call r25_busy R25_PHYOCP 0
endfn

fn r25_phy_r reg:i64 -> i64 !hw
  x = shr reg 1
  x = shl x 16
  call r25_w32 R25_PHYOCP x
  v = call r25_busy R25_PHYOCP 1
  v = and v 0xffff
  ret v
endfn

; a register of the cable side: clear the bits of off, then set the bits of on
fn r25_phy_m reg:i64 off:i64 on:i64 !hw
  v = call r25_phy_r reg
  nm = xor off 0xffff
  v = and v nm
  v = or v on
  call r25_phy_w reg v
endfn

; the registers of the PCI Express side
fn r25_eph_w reg:i64 v:i64 !hw
  x = and reg 0x7f
  x = shl x 16
  x = or x v
  x = or x 0x80000000
  call r25_w32 R25_EPHYAR x
  v = call r25_busy R25_EPHYAR 0
  call r25_udelay 20
endfn

; the chip's own view of its PCI configuration space: 32 bits, all four bytes at once
fn r25_csi_r reg:i64 -> i64 !hw
  x = or reg 0xf000
  call r25_w32 R25_CSIAR x
  v = call r25_busy R25_CSIAR 1
  call r25_udelay 20
  v = call r25_r32 R25_CSIDR
  ret v
endfn

fn r25_csi_w reg:i64 v:i64 !hw
  call r25_w32 R25_CSIDR v
  x = or reg 0x8000f000
  call r25_w32 R25_CSIAR x
  v = call r25_busy R25_CSIAR 0
  call r25_udelay 20
endfn

; the configuration registers (0x00 to 0x07 and 0x51 to 0x56) take a write only between these two
fn r25_unlock !hw
  call r25_m8 R25_EECMD 0 0xc0
endfn

fn r25_lock !hw
  call r25_m8 R25_EECMD 0xc0 0
endfn

; no clock request and no wake-up mark: the link to the processor stays awake
fn r25_nosleep !hw
  call r25_m8 R25_CFG2 0x80 0
  call r25_m8 R25_CFG5 0x01 0
endfn

; where the PCI capability `want` of the device starts in its configuration space, or 0
fn r25_cap bdf:i64 want:i64 -> i64 !hw
  st = call pci_r16 bdf 6
  st = and st 0x10
  if eq st 0
    ret 0
  end
  p = call pci_r32 bdf 0x34
  p = and p 0xfc
  for i 0 48
    if ult p 0x40
      ret 0
    end
    h = call pci_r32 bdf p
    id = and h 0xff
    if eq id want
      ret p
    end
    p = shr h 8
    p = and p 0xfc
  end
  ret 0
endfn

; awake (the system that ran before may have left the card in the power state D3), and no power saving on its PCI Express link
fn r25_wake bdf:i64 !hw
  p = call r25_cap bdf 1
  if ne p 0
    p = add p 4
    cs = call pci_r16 bdf p
    ps = and cs 3
    if ne ps 0
      cs = and cs 0x7ffc
      call pci_w16 bdf p cs
      call nic_delay 3
    end
  end
  p = call r25_cap bdf 16
  if ne p 0
    p = add p 16
    lc = call pci_r16 bdf p
    lc = and lc 0xfefc
    call pci_w16 bdf p lc
  end
endfn

; find the registers and read which chip it is. Changes nothing in the chip. 0 when it is one this driver knows, else a step of
; r25_start
fn r25_map bdf:i64 -> i64 !hw
  id = call pci_r32 bdf 0
  ok = 0
  if eq id 0x812510ec
    ok = 1
  end
  if eq id 0x816210ec
    ok = 1
  end
  if eq ok 0
    ret 6
  end
  bar = call pci_bar bdf 2
  if eq bar 0
    ret 1
  end
  call r25_s 0 bar
  call r25_s 1 65536
  tc = call r25_r32 R25_TXCFG
  if eq tc 0xffffffff
    ret 1
  end
  ver = shr tc 20
  ver = and ver 0x7cf
  call r25_s 6 ver
  x = ver
  if eq ver 0x641
    x = or ver 0x10000
  end
  call nic_set 13 x
  if ne ver 0x641
    ret 6
  end
  ret 0
endfn

; the six address bytes at register off, byte 0 lowest; 0 when no card can have that address (all zeros, all ones, a group's)
fn r25_addr_at off:i64 -> i64 !hw
  lo = call r25_r32 off
  o = add off 4
  hi = call r25_r16 o
  hi = shl hi 32
  mac = or lo hi
  g = and mac 1
  if ne g 0
    ret 0
  end
  ret mac
endfn

; the chip's own address is at 0x19e0; if there is none, the one the firmware left in use. It goes into the address register
fn r25_addr -> i64 !hw
  mac = call r25_addr_at R25_ADDR0
  if eq mac 0
    mac = call r25_addr_at R25_MAC0
  end
  if eq mac 0
    ret 0
  end
  call r25_unlock
  lo = and mac 0xffffffff
  call r25_w32 R25_MAC0 lo
  hi = shr mac 32
  call r25_w32 4 hi
  call r25_lock
  call nic_set 2 mac
  ret mac
endfn

; accept nothing, hold back what the cable brings, let the chip's queues run empty, then reset. 1 when the reset came to its end
fn r25_reset -> i64 !hw
  call r25_m32 R25_RXCFG 0x3f 0
  call r25_m8 R25_PPSW 0 0x08
  call r25_m8 R25_CMD 0 0x80
  call r25_udelay 200
  for i 0 3000
    call r25_udelay 50
    v = call r25_r8 R25_MCUCMD
    v = and v 0x30
    if eq v 0x30
      break
    end
  end
  for i 0 3000
    call r25_udelay 50
    v = call r25_r16 R25_IM
    v = and v 0x0103
    if eq v 0x0103
      break
    end
  end
  v = call r25_r8 R25_CMD
  v = and v 0x0c
  call r25_w8 R25_CMD v
  call r25_w8 R25_CMD 0x10
  for i 0 100
    call r25_udelay 100
    v = call r25_r8 R25_CMD
    v = and v 0x10
    if eq v 0
      ret 1
    end
  end
  ret 0
endfn

; no interrupts, no timers, then the reset
fn r25_quiet -> i64 !hw
  call r25_w32 R25_IMR 0
  v = call r25_r32 R25_ISR
  call r25_w32 R25_ISR v
  call r25_w32 0x58 0
  call r25_w32 0x5c 0
  call r25_w32 0x8c 0
  call r25_w32 0xf4 0
  ok = call r25_reset
  ret ok
endfn

; the chip says its list of buffers is ready, at most 1 ms
fn r25_ready !hw
  for i 0 10
    call r25_udelay 100
    v = call r25_r16 R25_TWICMD
    v = and v 0x0200
    if ne v 0
      break
    end
  end
endfn

; wait until the cable side is in the state `want` (2 asleep, 3 running), at most 100 ms
fn r25_phy_state want:i64 !hw
  for i 0 100
    v = call r25_phy_r 0xa420
    v = and v 7
    if eq v want
      break
    end
    call r25_udelay 1000
  end
endfn

; out of the mode in which the board's firmware keeps the chip reachable while the PC is off. 0 when the reset hangs
fn r25_take -> i64 !hw
  call r25_mac_w 0xc0bc 0x00ff
  ok = call r25_reset
  if eq ok 0
    ret 0
  end
  call r25_m8 R25_MCUCMD 0x80 0
  call r25_mac_m 0xe8de 0x4000 0
  call r25_ready
  ; when its receive queue counts as empty and as full; the second for frames of 1500 bytes: (14125 + 1500) / 16
  call r25_mac_w 0xc0aa 0x06be
  call r25_mac_w 0xc0a6 0x03d0
  call r25_mac_w 0xc01e 0x5555
  call r25_ready
  v = call r25_mac_r 0xd42c
  v = and v 0x0100
  if ne v 0
    ; it comes out of its deepest sleep
    call r25_phy_state 2
    call r25_mac_m 0xd42c 0x0100 0
    call r25_phy_m 0xa466 0x0001 0
    call r25_phy_m 0xa468 0x000a 0
  end
  ret 1
endfn

; take the chip over, switch its cable side on, and have its small processor run what is burnt into it and nothing else: a patch
; that another system loaded may still be there, and the eight hooks that lead into it are taken out
fn r25_chip -> i64 !hw
  ok = call r25_take
  if eq ok 0
    ret 0
  end
  call r25_m8 R25_PMCH 0 0xc0
  call r25_phy_w 0xa400 0x1000
  call r25_phy_state 3
  call r25_unlock
  call r25_nosleep
  call r25_lock
  call r25_m8 0xf1 0x80 0
  call r25_mac_m 0xd40a 0x0010 0
  call r25_mac_w 0xfc48 0
  for i 0 16
    o = shl i 1
    o = add o 0xfc28
    call r25_mac_w o 0
  end
  call r25_udelay 3000
  call r25_mac_w 0xfc26 0
  ok = call r25_quiet
  ret ok
endfn

; the PCI Express side, then the cable side: reset it with nothing on offer, Realtek's settings for the 8125B, and no energy
; saving on an idle cable. 0 when its reset hangs
fn r25_phy -> i64 !hw
  call r25_eph_w 0x0b 0xa908
  call r25_eph_w 0x1e 0x20eb
  call r25_eph_w 0x22 0x0023
  call r25_eph_w 0x02 0x60c2
  call r25_eph_w 0x29 0xff00
  call r25_eph_w 0x4b 0xa908
  call r25_eph_w 0x5e 0x28eb
  call r25_eph_w 0x62 0x0023
  call r25_eph_w 0x42 0x60c2
  call r25_eph_w 0x69 0xff00
  call r25_phy_m 0xa408 0x01e0 0
  call r25_phy_m 0xa412 0x0300 0
  call r25_phy_m 0xa5d4 0x0080 0
  call r25_phy_w 0xa400 0x9200
  ok = 0
  for i 0 2500
    v = call r25_phy_r 0xa400
    v = and v 0x8000
    if eq v 0
      ok = 1
      break
    end
    call r25_udelay 1000
  end
  if eq ok 0
    ret 0
  end
  call r25_phy_m 0xa442 0 0x0800
  call r25_phy_m 0xac46 0x00f0 0x0090
  call r25_phy_m 0xad30 0x0003 0x0001
  call r25_phy_w 0xb87c 0x80f5
  call r25_phy_w 0xb87e 0x760e
  call r25_phy_w 0xb87c 0x8107
  call r25_phy_w 0xb87e 0x360e
  call r25_phy_w 0xb87c 0x8551
  call r25_phy_m 0xb87e 0xff00 0x0800
  call r25_phy_m 0xbf00 0xe000 0xa000
  call r25_phy_m 0xbf46 0x0f00 0x0300
  for i 0 10
    p = mul i 6
    p = add p 0x8044
    call r25_phy_w 0xa436 p
    call r25_phy_w 0xa438 0x2417
  end
  call r25_phy_m 0xa4ca 0 0x0040
  call r25_phy_m 0xbf84 0xe000 0xa000
  call r25_phy_w 0xa436 0x8170
  call r25_phy_m 0xa438 0x2700 0xd800
  call r25_phy_w 0xb87c 0x8015
  call r25_phy_m 0xb87e 0 0x0100
  v = call r25_phy_r 0xb906
  call r25_phy_m 0xa424 0 0x0008
  call r25_phy_m 0xa5b4 0x8000 0
  ; energy saving on an idle cable off, at both ends of the chip
  call r25_mac_m 0xe040 0x0003 0
  call r25_phy_m 0xa432 0 0x0010
  call r25_phy_m 0xa5d0 0x0006 0
  call r25_phy_m 0xa6d4 0x0001 0
  call r25_phy_m 0xa6d8 0x0010 0
  call r25_phy_m 0xa428 0x0080 0
  call r25_phy_m 0xa4a2 0x0200 0
  call r25_mac_m 0xe052 0x0001 0
  call r25_phy_m 0xa442 0x3000 0
  call r25_phy_m 0xa430 0x8000 0
  ret 1
endfn

; rings and buffers: taken once, filled anew at every start. 1 when they are there
fn r25_rings -> i64 !hw
  ra = call r25_g 2
  if eq ra 0
    ra = call dma_alloc 4096
    ta = call dma_alloc 4096
    bv = call dma_alloc 65536
    tv = call dma_alloc 16384
    for k 0 4
      x = ra
      if eq k 1
        x = ta
      end
      if eq k 2
        x = bv
      end
      if eq k 3
        x = tv
      end
      if eq x 0
        ret 0
      end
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
  call mem_zero ra 1024
  for i 0 R25_RXN
    call r25_give i
  end
  call r25_s 4 0
  ta = call r25_g 3
  call mem_zero ta 256
  tw = phys ta 256
  lo = sub R25_TXN 1
  lo = shl lo 3
  st32 tw lo R25_EOR
  call r25_s 5 0
  fence
  ret 1
endfn

; receive descriptor i, with its buffer, to the chip: the owner's bit goes in last
fn r25_give i:i64 !hw
  ra = call r25_g 2
  rw = phys ra 1024
  ba = call r25_g 11
  a = shl i 11
  a = add a ba
  q = shl i 2
  q = add q 2
  st64 rw q a
  o = shl i 3
  o6 = add o 6
  st32 rw o6 0
  f = or R25_OWN 2048
  last = sub R25_RXN 1
  if eq i last
    f = or f R25_EOR
  end
  fence
  o7 = add o 7
  st32 rw o7 f
endfn

; the chip's settings, from the rings' addresses to the filter for incoming frames
fn r25_setup !hw
  call r25_unlock
  call r25_m8 0xf1 0x80 0
  call r25_nosleep
  call r25_w16 0x6048 16408
  ra = call r25_g 2
  ra = call dma_pa ra
  call r25_w32 R25_RXLO ra
  hi = shr ra 32
  call r25_w32 R25_RXHI hi
  ta = call r25_g 3
  ta = call dma_pa ta
  call r25_w32 R25_TXLO ta
  hi = shr ta 32
  call r25_w32 R25_TXHI hi
  ; bit 24: the receive descriptors of 32 bytes
  call r25_w32 R25_RXCFG 0x41000c00
  call r25_w32 R25_TXCFG 0x03000700
  call r25_w16 0x0382 0x221b
  ; one queue each way
  call r25_w32 0x4500 0
  call r25_m16 0x4800 0x001c 0
  call r25_m8 R25_CFG1 0x10 0
  call r25_mac_w 0xc140 0xffff
  call r25_mac_w 0xc142 0xffff
  ; the send descriptors of 32 bytes
  call r25_mac_m 0xeb58 0 0x0001
  call r25_mac_m 0xe614 0x0700 0x0200
  call r25_mac_m 0xe63e 0x0c00 0
  call r25_mac_m 0xe63e 0x0030 0x0020
  call r25_mac_m 0xc0b4 0x0001 0
  call r25_mac_m 0xc0b4 0 0x0001
  call r25_mac_m 0xc0b4 0 0x000c
  call r25_mac_m 0xeb6a 0x00ff 0x0033
  call r25_mac_m 0xeb50 0x03e0 0x0040
  call r25_mac_m 0xe056 0x00f0 0
  call r25_w8 R25_TDFNR 0x10
  call r25_mac_m 0xe040 0x1000 0
  call r25_mac_m 0xea1c 0x0003 0x0001
  call r25_mac_w 0xe0c0 0x4400
  call r25_mac_m 0xe052 0 0x0060
  call r25_mac_m 0xe052 0x0088 0
  call r25_mac_m 0xd430 0x0fff 0x045f
  call r25_m8 R25_DLLPR 0 0xc0
  call r25_m8 R25_PPSW 0 0x40
  call r25_mac_m 0xe080 0x0002 0
  call r25_mac_m 0xea1c 0x0004 0
  ; its table of frames to look out for, emptied
  call r25_mac_m 0xeb54 0 0x0001
  call r25_udelay 1
  call r25_mac_m 0xeb54 0x0001 0
  call r25_m16 0x1880 0x0030 0
  ; interrupts are not used: the plain kind, none held back
  call r25_m8 R25_INTCFG0 0x07 0
  call r25_w16 R25_INTCFG1 0
  for i 0 32
    o = shl i 2
    o = add o 0xa00
    call r25_w32 o 0
  end
  call r25_mac_m 0xc0ac 0 0x1f80
  call r25_mac_w 0xe098 0xc302
  call r25_mac_m 0xe032 0x0003 0
  v = call r25_csi_r 0x98
  v = and v 0xffff00ff
  call r25_csi_w 0x98 v
  call r25_mac_m 0xe092 0x00ff 0
  ; longer frames than the buffers come in parts and are dropped by r169_recv
  call r25_w16 R25_RXMAX 16384
  ; let the cable's frames in; take those for this address, for everyone and for every group
  call r25_m8 R25_PPSW 0x08 0
  call r25_m32 R25_RXCFG 0x01 0x0e
  call r25_w32 R25_MAR0 0xffffffff
  call r25_w32 0x0c 0xffffffff
  call r25_nosleep
  call r25_lock
  call r25_udelay 10
endfn

; offer the other end everything from 10 Mbit to 2.5 Gbit, and ask it
fn r25_offer !hw
  call r25_phy_m 0xa428 0x0200 0
  call r25_phy_m 0xa5ea 0x0001 0
  call r25_phy_w 0xa408 0x0de1
  call r25_phy_w 0xa412 0x0300
  call r25_phy_m 0xa5d4 0 0x0080
  call r25_phy_w 0xa400 0x9200
endfn

fn r169_link -> i64 !hw
  ps = call r25_r16 R25_PHYSTAT
  ps = shr ps 1
  ps = and ps 1
  ret ps
endfn

; returns 0 when the card runs, else the step that failed: 1 the registers do not answer, 2 the first reset does not finish,
; 3 no usable address, 4 a later reset does not finish, 5 no memory for the rings, 6 not an RTL8125B, 7 the cable side's reset
; does not finish
fn r25_start bdf:i64 -> i64 !hw
  call r25_wake bdf
  e = call r25_map bdf
  if ne e 0
    ret e
  end
  mac = call r25_addr
  if eq mac 0
    ret 3
  end
  ok = call r25_quiet
  if eq ok 0
    ret 2
  end
  call r25_mac_m 0xc0ac 0x1f80 0
  ok = call r25_rings
  if eq ok 0
    ret 5
  end
  ok = call r25_chip
  if eq ok 0
    ret 4
  end
  ok = call r25_phy
  if eq ok 0
    ret 7
  end
  call r25_setup
  call r25_offer
  call r25_w8 R25_CMD 0x0c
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

; NICS word 12 tells the start-up log how far the start got: 1 running, 2 the card runs, 16 + step when a step failed
fn r169_init bdf:i64 -> i64 !hw
  call nic_set 12 1
  e = call r25_start bdf
  if ne e 0
    e = add e 16
    call nic_set 12 e
    ret 0
  end
  call nic_set 12 2
  up = call r169_link
  call nic_set 1 up
  ret 1
endfn

; how long the frame of n bytes at a has to be for this chip. 60 is the shortest frame of all. And the chip hangs on a UDP
; message to port 319 or 320 (clocks that agree on the time) with fewer than 47 bytes after the IP header
fn r25_least a:i64 n:i64 -> i64 !hw
  m = n
  if ult m 60
    m = 60
  end
  if ult n 42
    ret m
  end
  if uge n 128
    ret m
  end
  w = phys a n
  t1 = ld8 w 12
  t2 = ld8 w 13
  t = shl t1 8
  t = or t t2
  h = 0
  if eq t 0x0800
    pr = ld8 w 23
    if eq pr 17
      h = ld8 w 14
      h = and h 15
      h = shl h 2
      h = add h 14
    end
  end
  if eq t 0x86dd
    pr = ld8 w 20
    if eq pr 17
      h = 54
    end
  end
  if eq h 0
    ret m
  end
  e = add h 4
  if ugt e n
    ret m
  end
  p1 = add h 2
  p2 = add h 3
  c1 = ld8 w p1
  c2 = ld8 w p2
  port = shl c1 8
  port = or port c2
  port = sub port 319
  if ugt port 1
    ret m
  end
  h = add h 47
  if ult m h
    m = h
  end
  ret m
endfn

fn r169_send a:i64 ln:i64 -> i64 !hw
  up = call r169_link
  call nic_set 1 up
  if eq up 0
    ret 0
  end
  ix = call r25_g 5
  ta = call r25_g 3
  tw = phys ta 256
  o = shl ix 3
  st = ld32 tw o
  own = and st R25_OWN
  if ne own 0
    ret 0
  end
  bo = shl ix 11
  tv = call r25_g 12
  buf = add tv bo
  call mem_copy buf a ln
  n = call r25_least a ln
  pad = sub n ln
  pa = add buf ln
  call mem_zero pa pad
  tp = call r25_g 13
  tp = add tp bo
  q = shl ix 2
  q = add q 1
  st64 tw q tp
  o1 = add o 1
  st32 tw o1 0
  f = or R25_OWN R25_TXALL
  f = or f n
  last = sub R25_TXN 1
  if eq ix last
    f = or f R25_EOR
  end
  fence
  st32 tw o f
  fence
  call r25_w16 R25_TXSTART 1
  ix = add ix 1
  ix = urem ix R25_TXN
  call r25_s 5 ix
  t0 = call kst_get 2
  loop
    st = ld32 tw o
    own = and st R25_OWN
    if eq own 0
      ret 1
    end
    now = call kst_get 2
    dt = sub now t0
    if ugt dt 100
      break
    end
    pause
  end
  ret 0
endfn

fn r169_recv -> i64 !hw
  ra = call r25_g 2
  rw = phys ra 1024
  for k 0 R25_RXN
    ix = call r25_g 4
    o = shl ix 3
    o = add o 7
    st = ld32 rw o
    own = and st R25_OWN
    if ne own 0
      ret 0
    end
    r = 0
    ; whole frames without an error: both marks there, the error bit not. The last four bytes are the frame's checksum
    all = or R25_RXALL R25_RXERR
    all = and st all
    if eq all R25_RXALL
      n = and st 0x3fff
      if ugt n 4
        n = sub n 4
        if ule n 1514
          bv = call r25_g 10
          src = shl ix 11
          src = add src bv
          nbb = static NRXB
          nb = addr nbb
          call mem_copy nb src n
          r = n
        end
      end
    end
    call r25_give ix
    ix = add ix 1
    ix = urem ix R25_RXN
    call r25_s 4 ix
    if ne r 0
      ret r
    end
    dr = call r25_g 8
    dr = add dr 1
    call r25_s 8 dr
  end
  ret 0
endfn
