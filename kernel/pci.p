; PCI configuration space (mechanism 1, ports 0xcf8/0xcfc) and bus enumeration. Found functions go into the table
; PCT (32 bytes each: word 0 bus/dev/fn, 1 vendor | device << 16, 2 class << 16 | subclass << 8 | prog-if, 3 header type).
static PCT 8192
static PCS 128
static PCB 256
; PCS words: 0 function count
const PCI_MAX 256

fn pci_addr bdf:i64 off:i64 -> i64
  a = shl bdf 8
  b = and off 0xfc
  a = or a b
  a = or a 0x80000000
  ret a
endfn

; the address and the data are two port accesses, shared by every thread and processor: nothing may come between them, or a value
; goes to another device's register
fn pci_r32 bdf:i64 off:i64 -> i64 !hw
  a = call pci_addr bdf off
  f = call irq_save
  outl 0xcf8 a
  x = inl 0xcfc
  call irq_restore f
  x = and x 0xffffffff
  ret x
endfn

fn pci_w32 bdf:i64 off:i64 v:i64 !hw
  a = call pci_addr bdf off
  f = call irq_save
  outl 0xcf8 a
  outl 0xcfc v
  call irq_restore f
endfn

fn pci_r16 bdf:i64 off:i64 -> i64 !hw
  x = call pci_r32 bdf off
  s = and off 2
  s = shl s 3
  x = shr x s
  x = and x 0xffff
  ret x
endfn

fn pci_w16 bdf:i64 off:i64 v:i64 !hw
  x = call pci_r32 bdf off
  s = and off 2
  s = shl s 3
  m = shl 0xffff s
  m = xor m -1
  x = and x m
  v = and v 0xffff
  v = shl v s
  x = or x v
  call pci_w32 bdf off x
endfn

fn pci_add bdf:i64 !hw
  s = static PCS
  t = static PCT
  n = ld64 s 0
  if uge n PCI_MAX
    ret
  end
  id = call pci_r32 bdf 0
  cl = call pci_r32 bdf 8
  ht = call pci_r32 bdf 0x0c
  ht = shr ht 16
  ht = and ht 0xff
  cl = shr cl 8
  i = shl n 2
  st64 t i bdf
  i = add i 1
  st64 t i id
  i = add i 1
  st64 t i cl
  i = add i 1
  st64 t i ht
  n = add n 1
  st64 s 0 n
endfn

; one function: into the table, and when it is a bridge the buses behind it are marked for the scan
fn pci_visit bdf:i64 !hw
  call pci_add bdf
  ht = call pci_r32 bdf 0x0c
  ht = shr ht 16
  ht = and ht 0x7f
  if eq ht 1
    bb = call pci_r32 bdf 0x18
    sec = shr bb 8
    sec = and sec 0xff
    sub_ = shr bb 16
    sub_ = and sub_ 0xff
    if ne sec 0
      if ult sub_ sec
        sub_ = sec
      end
      m = static PCB
      k = sec
      while ule k sub_
        st8 m k 1
        k = add k 1
      end
    end
  end
endfn

fn pci_scan_bus bus:i64 !hw
  for dev 0 32
    b0 = shl bus 8
    d = shl dev 3
    b0 = or b0 d
    id = call pci_r32 b0 0
    v = and id 0xffff
    if ne v 0xffff
      call pci_visit b0
      ht = call pci_r32 b0 0x0c
      ht = shr ht 16
      mf = and ht 0x80
      if ne mf 0
        for fn_ 1 8
          bf = or b0 fn_
          id2 = call pci_r32 bf 0
          v2 = and id2 0xffff
          if ne v2 0xffff
            call pci_visit bf
          end
        end
      end
    end
  end
endfn

; scan bus 0 and every bus behind a bridge, however deep: on a real PC the graphics card, the NVMe drives, the network chips and
; most USB controllers sit behind bridges, on whatever bus numbers the firmware gave out (PCB: 1 = to scan, 2 = done)
fn pci_scan !hw
  s = static PCS
  st64 s 0 0
  m = static PCB
  for i 0 256
    st8 m i 0
  end
  st8 m 0 1
  loop
    did = 0
    for bus 0 256
      x = ld8 m bus
      if eq x 1
        st8 m bus 2
        call pci_scan_bus bus
        did = 1
      end
    end
    if eq did 0
      break
    end
  end
endfn

fn pci_count -> i64
  s = static PCS
  r = ld64 s 0
  ret r
endfn

; table field i of function n
fn pci_get n:i64 f:i64 -> i64
  t = static PCT
  i = shl n 2
  i = add i f
  r = ld64 t i
  ret r
endfn

; first function with class<<16|sub<<8|progif == cls, starting after index `from`; returns its table index or -1
fn pci_find cls:i64 from:i64 -> i64
  n = call pci_count
  i = from
  r = -1
  while lt i n
    c = call pci_get i 2
    if eq c cls
      r = i
      break
    end
    i = add i 1
  end
  ret r
endfn

; I/O BARs return the port base (flag bits cleared); size and 64-bit base of memory BAR k (0..5) of function bdf; returns the address
; to reach it at, size in PCS word 8
fn pci_bar bdf:i64 k:i64 -> i64 !hw
  s = static PCS
  off = shl k 2
  off = add off 0x10
  lo = call pci_r32 bdf off
  io = and lo 1
  if ne io 0
    lo = and lo 0xfffffffc
    ret lo
  end
  ty = and lo 7
  base = and lo 0xfffffff0
  ; size probe
  call pci_w32 bdf off 0xffffffff
  sz = call pci_r32 bdf off
  call pci_w32 bdf off lo
  sz = and sz 0xfffffff0
  sz = xor sz 0xffffffff
  sz = add sz 1
  sz = and sz 0xffffffff
  if eq ty 4
    o2 = add off 4
    hi = call pci_r32 bdf o2
    hs = shl hi 32
    base = or base hs
  end
  st64 s 8 sz
  base = call mmio_map base sz
  ret base
endfn

; set memory space + bus master
fn pci_enable bdf:i64 !hw
  c = call pci_r16 bdf 4
  c = or c 7
  call pci_w16 bdf 4 c
endfn

; which network adapter family a vendor/device pair is: 1 virtio-net (legacy), 2 Intel 8254x (e1000),
; 3 Realtek 8139, 4 Realtek 8125 (and 8168/8169/8136, which its driver refuses), 0 not one we drive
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
    if eq d 0x8125
      r = 4
    end
    if eq d 0x8162
      r = 4
    end
  end
  ret r
endfn

; walk buses 0-7; remember the first network adapter we can drive. Returns the number of devices seen.

; the idx-th function whose (class << 8 | subclass) equals cs; returns its bdf, or -1
fn pci_find_cs cs:i64 idx:i64 -> i64 !hw
  n = call pci_count
  seen = 0
  r = -1
  i = 0
  while lt i n
    c = call pci_get i 2
    c = shr c 8
    if eq c cs
      if eq seen idx
        r = call pci_get i 0
        break
      end
      seen = add seen 1
    end
    i = add i 1
  end
  ret r
endfn

; the idx-th function with this id (device << 16 | vendor); returns its bdf, or -1
fn pci_find_id id:i64 idx:i64 -> i64 !hw
  n = call pci_count
  seen = 0
  r = -1
  i = 0
  while lt i n
    c = call pci_get i 1
    if eq c id
      if eq seen idx
        r = call pci_get i 0
        break
      end
      seen = add seen 1
    end
    i = add i 1
  end
  ret r
endfn
