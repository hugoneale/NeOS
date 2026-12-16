; N1: PCI configuration space (mechanism 1, ports 0xcf8/0xcfc) and bus scan.
; A device is named by bdf = bus << 8 | device << 3 | function.
const PCI_ADDR 0xcf8
const PCI_DATA 0xcfc
static PCIS 256
; PCIS words: 0 devices seen, 1 nic bdf (0 none), 2 nic vendor, 3 nic device, 4 nic bar0, 5 nic irq line

fn pci_r32 bdf:i64 off:i64 -> i64 !hw
  a = shl 1 31
  b = shl bdf 8
  a = or a b
  o = and off 0xfc
  a = or a o
  outl PCI_ADDR a
  v = inl PCI_DATA
  v = and v 0xffffffff
  ret v
endfn

fn pci_w32 bdf:i64 off:i64 v:i64 !hw
  a = shl 1 31
  b = shl bdf 8
  a = or a b
  o = and off 0xfc
  a = or a o
  outl PCI_ADDR a
  outl PCI_DATA v
endfn

fn pci_r16 bdf:i64 off:i64 -> i64 !hw
  v = call pci_r32 bdf off
  s = and off 2
  s = shl s 3
  v = shr v s
  v = and v 0xffff
  ret v
endfn

; I/O space, memory space and bus mastering on
fn pci_enable bdf:i64 !hw
  c = call pci_r32 bdf 4
  c = or c 7
  c = and c 0xffff
  call pci_w32 bdf 4 c
endfn

; the address of a BAR with the flag bits cleared (32-bit memory or I/O)
fn pci_bar bdf:i64 n:i64 -> i64 !hw
  o = shl n 2
  o = add o 16
  v = call pci_r32 bdf o
  t = and v 1
  if ne t 0
    v = and v 0xfffffffc
  else
    v = and v 0xfffffff0
  end
  ret v
endfn

; which network adapter family a vendor/device pair is: 1 virtio-net (legacy), 2 Intel 8254x (e1000),
; 3 Realtek 8139, 4 Realtek 8168/8169, 0 not one we drive
fn pci_nic_kind v:i64 d:i64 -> i64
  r = 0
  if eq v 0x1af4
    if eq d 0x1000
      r = 1
    end
  end
  if eq v 0x8086
    if eq d 0x100e
      r = 2
    end
    if eq d 0x100f
      r = 2
    end
    if eq d 0x1004
      r = 2
    end
    if eq d 0x1001
      r = 2
    end
    if eq d 0x1008
      r = 2
    end
    if eq d 0x1009
      r = 2
    end
    if eq d 0x100c
      r = 2
    end
    if eq d 0x1010
      r = 2
    end
    if eq d 0x1011
      r = 2
    end
    if eq d 0x1026
      r = 2
    end
    if eq d 0x1027
      r = 2
    end
    if eq d 0x1028
      r = 2
    end
    if eq d 0x107c
      r = 2
    end
    if eq d 0x1019
      r = 2
    end
    if eq d 0x10d3
      r = 2
    end
    if eq d 0x10f6
      r = 2
    end
  end
  if eq v 0x10ec
    if eq d 0x8139
      r = 3
    end
    if eq d 0x8168
      r = 4
    end
    if eq d 0x8169
      r = 4
    end
    if eq d 0x8136
      r = 4
    end
  end
  ret r
endfn

; walk buses 0-7; remember the first network adapter we can drive. Returns the number of devices seen.
fn pci_scan -> i64 !hw
  p = static PCIS
  st64 p 0 0
  st64 p 1 0
  for bus 0 8
    for dev 0 32
      for fn_ 0 8
        b1 = shl bus 8
        b2 = shl dev 3
        bdf = or b1 b2
        bdf = or bdf fn_
        id = call pci_r32 bdf 0
        if ne id 0xffffffff
          n = ld64 p 0
          n = add n 1
          st64 p 0 n
          vend = and id 0xffff
          devid = shr id 16
          k = call pci_nic_kind vend devid
          have = ld64 p 1
          if ne k 0
            if eq have 0
              st64 p 1 bdf
              st64 p 2 vend
              st64 p 3 devid
              ir = call pci_r32 bdf 0x3c
              ir = and ir 255
              st64 p 5 ir
            end
          end
        end
      end
    end
  end
  n = ld64 p 0
  ret n
endfn

fn pci_get i:i64 -> i64
  p = static PCIS
  r = ld64 p i
  ret r
endfn
