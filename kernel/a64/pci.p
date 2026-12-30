; PCI on AArch64: the configuration space is memory (ECAM, its address from the device tree), not two ports. Nothing before the
; kernel has given the devices their addresses, which a PC's firmware does: pci_assign hands every base register a place in the
; board's window and switches the device's memory, ports and bus mastering on. Everything above that is kernel/pci.p.
static PCA 64
; PCA words: 0 where the configuration space is mapped (0: not yet), 1 next free address in the memory window, 2 next free port,
; 3 devices given addresses

fn pci_cfg -> i64 !hw
  s = static PCA
  va = ld64 s 0
  if ne va 0
    ret va
  end
  pa = call fdt_get 9
  if eq pa 0
    pa = 0x4010000000
  end
  ; bus 0 is all this board has: 1 MiB
  va = call mmio_map pa 0x100000
  st64 s 0 va
  st64 s 1 PCI_MEM_BASE
  st64 s 2 0x1000
  ret va
endfn

fn pci_r32 bdf:i64 off:i64 -> i64 !hw
  if uge bdf 256
    ret 0xffffffff
  end
  va = call pci_cfg
  a = shl bdf 12
  o = and off 0xffc
  a = add a o
  a = add a va
  w = phys a 4
  x = ld32 w 0
  ret x
endfn

fn pci_w32 bdf:i64 off:i64 v:i64 !hw
  if uge bdf 256
    ret
  end
  va = call pci_cfg
  a = shl bdf 12
  o = and off 0xffc
  a = add a o
  a = add a va
  w = phys a 4
  st32 w 0 v
endfn

; give one function its addresses
fn pci_assign_fn bdf:i64 !hw
  s = static PCA
  cmd = call pci_r32 bdf 4
  off = and cmd 0xfffffff8
  call pci_w32 bdf 4 off
  k = 0
  while ult k 6
    r = shl k 2
    r = add r 0x10
    old = call pci_r32 bdf r
    call pci_w32 bdf r 0xffffffff
    m = call pci_r32 bdf r
    is64 = 0
    io = and old 1
    if eq io 0
      ty = and old 6
      if eq ty 4
        is64 = 1
      end
    end
    if eq m 0
      call pci_w32 bdf r 0
    else
      if ne io 0
        sz = and m 0xfffc
        sz = xor sz 0xffff
        sz = add sz 1
        sz = and sz 0xffff
        a = ld64 s 2
        mk = sub sz 1
        a = add a mk
        nm = xor mk -1
        a = and a nm
        e = add a sz
        if ule e 0x10000
          st64 s 2 e
          call pci_w32 bdf r a
        else
          call pci_w32 bdf r 0
        end
      else
        sz = and m 0xfffffff0
        sz = xor sz 0xffffffff
        sz = add sz 1
        sz = and sz 0xffffffff
        if ult sz 4096
          sz = 4096
        end
        a = ld64 s 1
        mk = sub sz 1
        a = add a mk
        nm = xor mk -1
        a = and a nm
        e = add a sz
        if ule e PCI_MEM_END
          st64 s 1 e
          lo = and old 15
          lo = or lo a
          call pci_w32 bdf r lo
        else
          call pci_w32 bdf r 0
        end
      end
    end
    if ne is64 0
      r = add r 4
      call pci_w32 bdf r 0
      k = add k 1
    end
    k = add k 1
  end
  cmd = or off 7
  call pci_w32 bdf 4 cmd
  n = ld64 s 3
  n = add n 1
  st64 s 3 n
endfn

; every function on bus 0, once, before anything looks for a device
fn pci_assign !hw
  for dev 0 32
    b0 = shl dev 3
    id = call pci_r32 b0 0
    v = and id 0xffff
    if ne v 0xffff
      call pci_assign_fn b0
      ht = call pci_r32 b0 0x0c
      ht = shr ht 16
      mf = and ht 0x80
      if ne mf 0
        for fn_ 1 8
          bf = or b0 fn_
          id2 = call pci_r32 bf 0
          v2 = and id2 0xffff
          if ne v2 0xffff
            call pci_assign_fn bf
          end
        end
      end
    end
  end
endfn
