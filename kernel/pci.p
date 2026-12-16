; WS2: PCI configuration space through ports 0xcf8/0xcfc (mechanism 1) and bus enumeration.
; A function is named by its bdf: bus << 8 | device << 3 | function.
static PCIT 2048
; PCIT words: 0 count, then per function 2 words from index 2: bdf, (class << 16 | subclass << 8 | progif), vendor/device in word 2

fn pci_cfg_r bdf:i64 off:i64 -> i64 !hw
  a = shl bdf 8
  b = and off 0xfc
  a = or a b
  a = or a 0x80000000
  outl 0xcf8 a
  v = inl 0xcfc
  v = and v 0xffffffff
  ret v
endfn

fn pci_cfg_w bdf:i64 off:i64 v:i64 !hw
  a = shl bdf 8
  b = and off 0xfc
  a = or a b
  a = or a 0x80000000
  outl 0xcf8 a
  outl 0xcfc v
endfn

; scan buses 0-7 (enough for the virtual and real machines NeOS targets first; bridges are not followed yet)
fn pci_scan !hw
  t = static PCIT
  n = 0
  for bus 0 8
    for dev 0 32
      for fu 0 8
        bdf = shl bus 8
        d3 = shl dev 3
        bdf = or bdf d3
        bdf = or bdf fu
        id = call pci_cfg_r bdf 0
        vend = and id 0xffff
        if ne vend 0xffff
          cl = call pci_cfg_r bdf 8
          cl = shr cl 8
          if ult n 60
            k = mul n 4
            k = add k 2
            st64 t k bdf
            k = add k 1
            st64 t k cl
            k = add k 1
            st64 t k id
            n = add n 1
          end
        end
      end
    end
  end
  st64 t 0 n
endfn

fn pci_count -> i64
  t = static PCIT
  r = ld64 t 0
  ret r
endfn

; the idx-th function whose (class << 8 | subclass) equals cs, or -1
fn pci_find cs:i64 idx:i64 -> i64 !hw
  t = static PCIT
  n = ld64 t 0
  seen = 0
  r = -1
  for i 0 n
    k = mul i 4
    k = add k 3
    c = ld64 t k
    c = shr c 8
    if eq c cs
      if eq seen idx
        k = sub k 1
        r = ld64 t k
        seen = add seen 1
        break
      end
      seen = add seen 1
    end
  end
  ret r
endfn

; the idx-th function with this vendor and device id (device << 16 | vendor), or -1
fn pci_find_id id:i64 idx:i64 -> i64 !hw
  t = static PCIT
  n = ld64 t 0
  seen = 0
  r = -1
  for i 0 n
    k = mul i 4
    k = add k 4
    c = ld64 t k
    if eq c id
      if eq seen idx
        k = sub k 2
        r = ld64 t k
        seen = add seen 1
        break
      end
      seen = add seen 1
    end
  end
  ret r
endfn

fn pci_enable bdf:i64 !hw
  c = call pci_cfg_r bdf 4
  c = or c 7
  call pci_cfg_w bdf 4 c
endfn

; BAR n (0-5): returns the base address (I/O bit and flags stripped; 64-bit memory BARs combined)
fn pci_bar bdf:i64 n:i64 -> i64 !hw
  off = mul n 4
  off = add off 16
  v = call pci_cfg_r bdf off
  io = and v 1
  if ne io 0
    r = and v 0xfffffffc
    ret r
  end
  r = and v 0xfffffff0
  ty = shr v 1
  ty = and ty 3
  if eq ty 2
    off = add off 4
    hi = call pci_cfg_r bdf off
    hi = shl hi 32
    r = or r hi
  end
  ret r
endfn
