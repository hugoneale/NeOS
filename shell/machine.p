; shell/machine.p: what only the kernel knows about this PC, for the Terminal's own commands (apps/cm_sys.p). One program may ask
; (the right tm, prog/desk.txt). Everything here is read; nothing in it changes the machine.
; cpuid of leaf a, as eax and ebx in one word or ecx and edx in one word
fn mc_cpu_ab a:i64 -> i64 !hw
  x = cpuid a 0
  y = cpuid a 1
  y = shl y 32
  r = or x y
  ret r
endfn
fn mc_cpu_cd a:i64 -> i64 !hw
  x = cpuid a 2
  y = cpuid a 3
  y = shl y 32
  r = or x y
  ret r
endfn
; kind 0  the processor: its name in 48 letters, then word 6, a bit for each thing it can: 0 SSE3, 1 AES, 2 AVX, 3 AVX2, 4 random numbers, 5 virtual machines
;      1  the network as it was last seen: the 14 words of nc_cached (kernel/netcli.p)
;      2  the devices on the PCI bus from number `from` on: how many, then for each where it is, its maker and number, its class
;      3  the drives: how many, then for each its kind and its sectors (kernel/blk.p)
; How many bytes were filled in; 0 when there is nothing
fn mc_facts kind:i64 from:i64 o:buf -> i64 !hw
  cap = len o
  if lt cap 128
    ret 0
  end
  if eq kind 0
    top = cpuid 0x80000000 0
    if ult top 0x80000004
      ret 0
    end
    for i 0 3
      a = add 0x80000002 i
      w = shl i 1
      v = call mc_cpu_ab a
      st64 o w v
      w = add w 1
      v = call mc_cpu_cd a
      st64 o w v
    end
    c = cpuid 1 2
    r = and c 1
    v = shr c 25
    v = and v 1
    v = shl v 1
    r = or r v
    v = shr c 28
    v = and v 1
    v = shl v 2
    r = or r v
    low = cpuid 0 0
    if uge low 7
      v = cpuid 7 1
      v = shr v 5
      v = and v 1
      v = shl v 3
      r = or r v
    end
    v = shr c 30
    v = and v 1
    v = shl v 4
    r = or r v
    v = shr c 5
    v = and v 1
    d = cpuid 0x80000001 2
    d = shr d 2
    d = and d 1
    v = or v d
    v = shl v 5
    r = or r v
    st64 o 6 r
    ret 56
  end
  if eq kind 1
    for i 0 14
      v = call nc_cached i
      st64 o i v
    end
    ret 112
  end
  if eq kind 2
    n = call pci_count
    m = 0
    q = 1
    i = from
    while ult i n
      e = add q 3
      e = shl e 3
      if ugt e cap
        break
      end
      for k 0 3
        v = call pci_get i k
        w = add q k
        st64 o w v
      end
      q = add q 3
      m = add m 1
      i = add i 1
    end
    st64 o 0 m
    r = shl q 3
    ret r
  end
  if eq kind 3
    n = call blk_count
    if ugt n 7
      n = 7
    end
    st64 o 0 n
    for i 0 n
      w = shl i 1
      w = add w 1
      v = call blk_kind i
      st64 o w v
      w = add w 1
      v = call blk_sectors i
      st64 o w v
    end
    ret 128
  end
  ret 0
endfn
; random bytes of the system's own generator. How many
fn mc_random o:buf -> i64 !hw
  n = len o
  if ugt n 1024
    n = 1024
  end
  a = addr o
  call rng_bytes a n
  ret n
endfn
