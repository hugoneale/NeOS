; A driver outside the kernel. A service process that was granted a class of PCI device can find such a device, claim it, reach its
; registers and give it memory to work in. It gets nothing else: no other device, no port it was not given, no page of anyone else.
;
;  30 dev_get(n, field)     field of the n-th device of the granted class (0 bus/dev/fn, 1 vendor | device << 16, 2 class word);
;                           n = -1 gives how many there are. -13 without a grant, -2 past the last
;  31 dev_claim(bdf)        the device is this process's until it ends: -13 not of the granted class, -16 somebody has it.
;                           A process can hold four devices (a disk service drives every disk controller there is)
;  32 dev_bar(bdf, k)       base register k of a claimed device: a port base (those ports can be used from now on), or the address
;                           its memory is mapped at in this process (at most 16 MiB)
;  33 dev_cfg(bdf, off, how, v)  its configuration space: how 0 read 32 bits, 1 read 16, 2 write 32, 3 write 16. The header
;                           (below 0x40) can only be read: where the device sits is not the driver's to change
;  34 dma(pages)            that many pages next to each other in memory, below 4 GiB, zeroed, mapped into this process; its address
;  35 dev_pa(va)            where a byte of that memory really is, for the device's own registers
;  36 nap(ticks)            sleep until the time has passed or a message has come; the next `yield` is where it sleeps
;  37 dma_at(1)             one page below 4 GiB, zeroed, mapped into this process at its own address plus U_PHYS_BASE; that
;                           address. For a driver that keeps the addresses its device uses and needs to follow the ones the
;                           device hands back (USB: svc/usb.p)
;  38 input(kind, value)    for the service that holds the USB controllers (class 12): a byte for the keyboard ring (kind 0), a
;                           pointer event (1) or a mouse packet (2), as kernel/input.p takes them
;  39 smart(how, 64 words)  what the driver has learned about its device (kernel/smart.p), kept here so that it is still there when
;                           the process has been started again: how 0 reads it (1 when there was one), 1 writes it. One record for
;                           each class of device, and only for the process that holds a device of that class. The kernel does not
;                           read it: a driver checks its own record. 2 asks whether what was written last has reached the drive
;                           (1 yes, or this kernel keeps none there; 0 not yet; 2 no drive is open). 3 reads the record the drive
;                           had when it was opened (1 when there was one)
;
; Ports: `in` and `out` fault in ring 3. The fault handler (udev_port) looks at the instruction and does it for the process when the
; port is one it was given, so driver code reads the same inside the kernel and outside it.
;
; When the process ends, for whatever reason, the device is told to stop writing memory by itself (bus mastering off) before the
; pages go back to the allocator, and the device is free for the next process.
;
; What this does not give: a processor without an IOMMU lets a device write any memory its driver names. A driver out here can
; still do that. It can no longer crash, hang or corrupt the kernel by its own mistakes in code.
const SYS_DEVGET 30
const SYS_DEVCLAIM 31
const SYS_DEVBAR 32
const SYS_DEVCFG 33
const SYS_DMA 34
const SYS_DEVPA 35
const SYS_NAP 36
const SYS_DMAAT 37
const SYS_INPUT 38
const SYS_SMART 39
; what drivers learned: 8 records of 64 words; SMSC says which class each belongs to (class + 1, 0 free)
static SMST 4096
static SMSC 64
static SMSX 512
; The drive's side (shell/smartdrv.p writes and reads the file). SMSG: 0 how it is kept: 0 in memory only, 1 on a drive that is not open
; yet, 2 on the drive; 1 a count that goes up with every record a driver writes, 2 that count when the file was last written.
; SMSD: the records as the drive had them, with their classes in SMSE
static SMSG 32
static SMSD 4096
static SMSE 64

fn smst_mode m:i64
  g = static SMSG
  st64 g 0 m
endfn

fn smst_gen -> i64
  g = static SMSG
  v = ld64 g 1
  ret v
endfn

fn smst_kept n:i64
  g = static SMSG
  st64 g 2 n
endfn

; the record of a class of device: its place, or -1; `make` takes a free place for it
fn smst_slot cls:i64 make:i64 -> i64
  c = static SMSC
  x = add cls 1
  for i 0 8
    v = ld64 c i
    if eq v x
      ret i
    end
  end
  if ne make 0
    for i 0 8
      v = ld64 c i
      if eq v 0
        st64 c i x
        ret i
      end
    end
  end
  ret -1
endfn

; word w of what the driver of a class has learned, for the kernel's own questions (tests, and later the settings); 0 when none
fn smst_get cls:i64 w:i64 -> i64
  i = call smst_slot cls 0
  if lt i 0
    ret 0
  end
  if uge w 64
    ret 0
  end
  b = static SMST
  k = shl i 6
  k = add k w
  v = ld64 b k
  ret v
endfn

fn smst_call pid:i64 cls:i64 how:i64 va:i64 -> i64 !hw
  x = static SMSX
  b = static SMST
  if eq how 2
    g = static SMSG
    m = ld64 g 0
    if eq m 0
      ret 1
    end
    if eq m 1
      ret 2
    end
    n = ld64 g 1
    k = ld64 g 2
    if eq n k
      ret 1
    end
    ret 0
  end
  if eq how 3
    c = static SMSE
    d = static SMSD
    w = add cls 1
    for i 0 8
      v = ld64 c i
      if eq v w
        k = shl i 6
        for j 0 64
          kk = add k j
          v = ld64 d kk
          st64 x j v
        end
        r = call ucopy_out pid va x 512
        if lt r 0
          ret r
        end
        ; once: a driver started again later has what it made of this in the kernel's record
        st64 c i 0
        ret 1
      end
    end
    ret 0
  end
  if eq how 0
    i = call smst_slot cls 0
    if lt i 0
      ret 0
    end
    k = shl i 6
    for j 0 64
      kk = add k j
      v = ld64 b kk
      st64 x j v
    end
    r = call ucopy_out pid va x 512
    if lt r 0
      ret r
    end
    ret 1
  end
  if eq how 1
    r = call ucopy_in pid va x 512
    if lt r 0
      ret r
    end
    i = call smst_slot cls 1
    if lt i 0
      ret -28
    end
    k = shl i 6
    for j 0 64
      kk = add k j
      v = ld64 x j
      st64 b kk v
    end
    g = static SMSG
    n = ld64 g 1
    n = add n 1
    st64 g 1 n
    ret 0
  end
  ret E_INVAL
endfn
; where a page of syscall 37 is mapped: this much above its own address
const U_PHYS_BASE 0x9000000000
const UD_PHYS_MAX 4096
const E_BUSY -16
const U_DMA_BASE 0x8028000000
const U_DEV_BASE 0x8100000000
const UD_DMA_MAX 1024
; an entry of a page table that names memory the process does not own (a device's registers): as_free leaves it alone
const PTE_DEV 0x200
; words of UDV, 32 for each process: UD_BDF is the first of four claimed devices (bus/dev/fn + 1), UD_P0 the first of four port
; ranges (base, count)
const UD_CLASS 0
const UD_DMA 1
const UD_NAP 2
const UD_BARS 3
const UD_SEEN 4
; pages given by syscall 37; 1 once the process has sent a key or a pointer event
const UD_PHYS 5
const UD_INPUT 6
const UD_BDF 8
const UD_P0 16
const UD_DEVS 4
; what UD_BDF holds for a device on an I2C bus: this much more than its row (kernel/i2crow.p)
const UD_I2C 0x20001
const UD_PORTS 4
static UDV 16384
static UDT 64

fn ud_get p:i64 k:i64 -> i64
  b = static UDV
  i = shl p 5
  i = add i k
  r = ld64 b i
  ret r
endfn

fn ud_set p:i64 k:i64 v:i64
  b = static UDV
  i = shl p 5
  i = add i k
  st64 b i v
endfn

; let process pid drive devices of this PCI class (2 network, 1 storage, 4 sound, 12 serial bus)
fn udev_grant pid:i64 cls:i64
  x = add cls 1
  call ud_set pid UD_CLASS x
  t = call ticks_now
  call ud_set pid UD_SEEN t
endfn

; the process has ended: its device stops, and everything it was given is forgotten
fn udev_end pid:i64 !hw
  for d 0 UD_DEVS
    k = add UD_BDF d
    b = call ud_get pid k
    if uge b UD_I2C
      ; not a PCI device of its own: nothing to switch off
      b = 0
    end
    if ne b 0
      b = sub b 1
      c = call pci_r16 b 4
      c = and c 0xfffb
      call pci_w16 b 4 c
    end
  end
  x = call ud_get pid UD_INPUT
  if ne x 0
    ; no key and no button stays down because its driver ended
    call input_release
  end
  for i 0 32
    call ud_set pid i 0
  end
endfn

; is device number ix of the table one this class covers
fn ud_match ix:i64 cls:i64 -> i64
  c = call pci_get ix 2
  c = shr c 16
  c = and c 255
  r = 0
  if eq c cls
    r = 1
  end
  ret r
endfn

; n frames next to each other below 4 GiB; the address of the first, or 0
fn pmm_alloc_run n:i64 -> i64 !hw
  f = call irq_save
  top = call pmm_top
  if ugt top 0x100000
    top = 0x100000
  end
  fr = 256
  run = 0
  r = 0
  while ult fr top
    u = call pmm_used fr
    if ne u 0
      run = 0
    else
      run = add run 1
      if eq run n
        s = sub fr n
        s = add s 1
        for i 0 n
          g = add s i
          call pmm_set g 1
        end
        ps = static PMS
        c = ld64 ps 0
        c = sub c n
        st64 ps 0 c
        r = shl s 12
        break
      end
    end
    fr = add fr 1
  end
  call irq_restore f
  ret r
endfn

; which of the process's devices bdf is (0 to 3), or -1
fn ud_slot pid:i64 bdf:i64 -> i64
  want = add bdf 1
  for d 0 UD_DEVS
    k = add UD_BDF d
    b = call ud_get pid k
    if eq b want
      ret d
    end
  end
  ret -1
endfn

fn ud_bar pid:i64 b:i64 k:i64 -> i64 !hw
  slot = call ud_slot pid b
  if lt slot 0
    ret E_ACCES
  end
  if uge k 6
    ret E_INVAL
  end
  off = shl k 2
  off = add off 0x10
  lo = call pci_r32 b off
  call pci_w32 b off 0xffffffff
  sz = call pci_r32 b off
  call pci_w32 b off lo
  io = and lo 1
  if ne io 0
    base = and lo 0xfffc
    sz = and sz 0xfffc
    sz = xor sz 0xffff
    sz = add sz 1
    sz = and sz 0xffff
    if ugt sz 256
      sz = 256
    end
    if eq base 0
      ret E_NOENT
    end
    for q 0 UD_PORTS
      i = shl q 1
      i = add i UD_P0
      p0 = call ud_get pid i
      if eq p0 base
        ret base
      end
    end
    for q 0 UD_PORTS
      i = shl q 1
      i = add i UD_P0
      j = add i 1
      n0 = call ud_get pid j
      if eq n0 0
        call ud_set pid i base
        call ud_set pid j sz
        ret base
      end
    end
    ret E_NOMEM
  end
  ty = and lo 6
  base = and lo 0xfffffff0
  sz = and sz 0xfffffff0
  sz = xor sz 0xffffffff
  sz = add sz 1
  sz = and sz 0xffffffff
  if eq ty 4
    o2 = add off 4
    hi = call pci_r32 b o2
    hs = shl hi 32
    base = or base hs
  end
  if eq base 0
    ret E_NOENT
  end
  if eq sz 0
    ret E_NOENT
  end
  if ugt sz 0x1000000
    sz = 0x1000000
  end
  ; registers, never memory: a device that names RAM as its own is not believed
  ram = call is_ram base sz
  if ne ram 0
    ret E_ACCES
  end
  va = mul slot 6
  va = add va k
  bit = shl 1 va
  va = shl va 24
  va = add va U_DEV_BASE
  have = call ud_get pid UD_BARS
  x = and have bit
  if eq x 0
    root = call pget pid P_PML4
    pages = add sz 4095
    pages = shr pages 12
    fl = or PTE_NX 0x1e
    fl = or fl PTE_DEV
    for i 0 pages
      o = shl i 12
      v = add va o
      p = add base o
      call as_map root v p fl
    end
    have = or have bit
    call ud_set pid UD_BARS have
  end
  ret va
endfn

fn ud_dma pid:i64 pages:i64 -> i64 !hw
  ; only for a process that holds a device
  b = call ud_get pid UD_BDF
  if eq b 0
    ret E_ACCES
  end
  if ugt pages UD_DMA_MAX
    ret E_NOMEM
  end
  if eq pages 0
    ret E_INVAL
  end
  have = call ud_get pid UD_DMA
  tot = add have pages
  if ugt tot UD_DMA_MAX
    ret E_NOMEM
  end
  pa = call pmm_alloc_run pages
  if eq pa 0
    ret E_NOMEM
  end
  root = call pget pid P_PML4
  va = shl have 12
  va = add va U_DMA_BASE
  for i 0 pages
    o = shl i 12
    p = add pa o
    call frame_zero p
    v = add va o
    call as_map root v p 0x8000000000000006
  end
  call ud_set pid UD_DMA tot
  ret va
endfn

; one page for a process that holds a device, mapped at its own address plus U_PHYS_BASE; that address, or negative
fn ud_dma_at pid:i64 pages:i64 -> i64 !hw
  b = call ud_get pid UD_BDF
  if eq b 0
    ret E_ACCES
  end
  if ne pages 1
    ret E_INVAL
  end
  have = call ud_get pid UD_PHYS
  if uge have UD_PHYS_MAX
    ret E_NOMEM
  end
  pa = call pmm_alloc_run 1
  if eq pa 0
    ret E_NOMEM
  end
  call frame_zero pa
  root = call pget pid P_PML4
  va = add pa U_PHYS_BASE
  call as_map root va pa 0x8000000000000006
  have = add have 1
  call ud_set pid UD_PHYS have
  ret pa
endfn

; the same calls for the service that was granted class 256: trackpads and touch screens on I2C (svc/touch.p). Its devices are the rows
; of kernel/i2crow.p, `bdf` is a row's number, and base register 0 the one page of registers of the bus controller the device is on. It
; gets no memory the hardware could write to, no configuration space, and can move the pointer but press no key
fn ud_i2c pid:i64 nr:i64 a1:i64 a2:i64 -> i64 !hw
  n = call ih_count
  if eq nr SYS_INPUT
    b = call ud_get pid UD_BDF
    if eq b 0
      ret E_ACCES
    end
    k = sub a1 1
    if ugt k 1
      ret E_INVAL
    end
    call ud_set pid UD_INPUT 1
    r = call input_from a1 a2
    ret r
  end
  if eq nr SYS_DEVGET
    if eq a1 -1
      ret n
    end
  end
  if uge a1 n
    ret E_NOENT
  end
  if eq nr SYS_DEVGET
    if ugt a2 IH_BDF
      ret E_INVAL
    end
    r = call ih_get a1 a2
    ret r
  end
  want = add a1 UD_I2C
  slot = add a1 UD_BDF
  if eq nr SYS_DEVCLAIM
    for q 1 MAXPROC
      if ne q pid
        o = call ud_get q slot
        if eq o want
          ret E_BUSY
        end
      end
    end
    call ud_set pid slot want
    ret 0
  end
  if eq nr SYS_DEVBAR
    o = call ud_get pid slot
    if ne o want
      ret E_ACCES
    end
    if ne a2 0
      ret E_INVAL
    end
    base = call ih_get a1 IH_BASE
    ram = call is_ram base 4096
    if ne ram 0
      ret E_ACCES
    end
    va = mul a1 6
    bit = shl 1 va
    va = shl va 24
    va = add va U_DEV_BASE
    have = call ud_get pid UD_BARS
    x = and have bit
    if eq x 0
      root = call pget pid P_PML4
      fl = or PTE_NX 0x1e
      fl = or fl PTE_DEV
      call as_map root va base fl
      have = or have bit
      call ud_set pid UD_BARS have
    end
    ret va
  end
  ret E_ACCES
endfn

fn udev_call pid:i64 nr:i64 f:buf -> i64 !hw
  a1 = ld64 f 8
  a2 = ld64 f 9
  a3 = ld64 f 12
  if eq nr SYS_NAP
    ; nothing to wait for when mail is there already
    e = shl pid 2
    for i 0 UM_LINKS
      st = call um_get e UM_ST
      if ne st UM_FREE
        h = call um_get e UM_H
        t = call um_get e UM_T
        if ne h t
          ret 1
        end
        if eq st UM_GONE
          ret 1
        end
      end
      e = add e 1
    end
    now = call ticks_now
    call ud_set pid UD_SEEN now
    if eq a1 0
      ret 0
    end
    if ugt a1 1000
      a1 = 1000
    end
    w = add now a1
    th = call pget pid P_TID
    call tset th T_WAKE w
    call tset th T_STATE S_SLEEP
    call ud_set pid UD_NAP 1
    ret 0
  end
  cls = call ud_get pid UD_CLASS
  if eq cls 0
    ret E_ACCES
  end
  cls = sub cls 1
  if eq cls 256
    r = call ud_i2c pid nr a1 a2
    ret r
  end
  if eq nr SYS_DEVGET
    cnt = call pci_count
    if eq cnt 0
      call pci_scan
    end
    cnt = call pci_count
    k = 0
    for ix 0 cnt
      m = call ud_match ix cls
      if ne m 0
        if eq k a1
          if ugt a2 2
            ret E_INVAL
          end
          r = call pci_get ix a2
          ret r
        end
        k = add k 1
      end
    end
    if eq a1 -1
      ret k
    end
    ret E_NOENT
  end
  if eq nr SYS_DEVCLAIM
    mine = call ud_slot pid a1
    if ge mine 0
      ret 0
    end
    free = -1
    for d 0 UD_DEVS
      k = add UD_BDF d
      o = call ud_get pid k
      if eq o 0
        if lt free 0
          free = k
        end
      end
    end
    if lt free 0
      ret E_NOMEM
    end
    cnt = call pci_count
    for ix 0 cnt
      b = call pci_get ix 0
      if eq b a1
        m = call ud_match ix cls
        if eq m 0
          ret E_ACCES
        end
        want = add a1 1
        for q 1 MAXPROC
          for d 0 UD_DEVS
            k = add UD_BDF d
            o = call ud_get q k
            if eq o want
              ret E_BUSY
            end
          end
        end
        call ud_set pid free want
        call pci_enable a1
        ret 0
      end
    end
    ret E_NOENT
  end
  if eq nr SYS_DEVBAR
    r = call ud_bar pid a1 a2
    ret r
  end
  if eq nr SYS_DEVCFG
    a4 = ld64 f 5
    b = call ud_slot pid a1
    if lt b 0
      ret E_ACCES
    end
    b = a1
    if ugt a2 0xfc
      ret E_INVAL
    end
    if eq a3 0
      r = call pci_r32 b a2
      ret r
    end
    if eq a3 1
      r = call pci_r16 b a2
      ret r
    end
    if ult a2 0x40
      ret E_ACCES
    end
    if eq a3 2
      call pci_w32 b a2 a4
      ret 0
    end
    if eq a3 3
      call pci_w16 b a2 a4
      ret 0
    end
    ret E_INVAL
  end
  if eq nr SYS_DMA
    r = call ud_dma pid a1
    ret r
  end
  if eq nr SYS_DMAAT
    r = call ud_dma_at pid a1
    ret r
  end
  if eq nr SYS_INPUT
    ; keys come from whoever holds a USB controller, and from nobody else
    if ne cls 12
      ret E_ACCES
    end
    b = call ud_get pid UD_BDF
    if eq b 0
      ret E_ACCES
    end
    call ud_set pid UD_INPUT 1
    r = call input_from a1 a2
    ret r
  end
  if eq nr SYS_SMART
    b = call ud_get pid UD_BDF
    if eq b 0
      ret E_ACCES
    end
    r = call smst_call pid cls a1 a2
    ret r
  end
  if eq nr SYS_DEVPA
    b = call ud_get pid UD_BDF
    if eq b 0
      ret E_ACCES
    end
    have = call ud_get pid UD_DMA
    lim = shl have 12
    lim = add lim U_DMA_BASE
    if ult a1 U_DMA_BASE
      ret E_INVAL
    end
    if uge a1 lim
      ret E_INVAL
    end
    root = call pget pid P_PML4
    r = call as_user_pa root a1
    ret r
  end
  ret E_NOSYS
endfn

; a message or a notice for process p: one that naps is woken
fn udev_poke p:i64
  n = call ud_get p UD_NAP
  if ne n 0
    call ud_set p UD_NAP 0
    s = call pget p P_STATE
    if eq s PS_RUN
      t = call pget p P_TID
      st = call tget t T_STATE
      if eq st S_SLEEP
        call sched_wake t
      end
    end
  end
endfn

; may process pid use `size` ports from `port`
fn ud_port_ok pid:i64 port:i64 size:i64 -> i64
  last = add port size
  for k 0 UD_PORTS
    i = shl k 1
    i = add i UD_P0
    b = call ud_get pid i
    i = add i 1
    n = call ud_get pid i
    e = add b n
    if ne n 0
      if uge port b
        if ule last e
          ret 1
        end
      end
    end
  end
  ret 0
endfn

; a general protection fault in ring 3 at frame fa: when it is `in` or `out` on a port the process was given, do it and go on.
; 1 when that was so
fn udev_port fa:i64 -> i64 !hw
  t = call cur_tid
  pid = call tget t T_PROC
  n0 = call ud_get pid UD_BDF
  if eq n0 0
    ret 0
  end
  f = phys fa 168
  rip = ld64 f F_RIP
  c = static UDT
  e = call ucopy_in pid rip c 3
  if lt e 0
    ret 0
  end
  i = 0
  wide = 4
  op = ld8 c 0
  if eq op 0x66
    wide = 2
    i = 1
    op = ld8 c 1
  end
  len = add i 1
  port = ld64 f 12
  port = and port 0xffff
  ; the forms with the port in the instruction: e4 to e7
  x = and op 0xfc
  if eq x 0xe4
    j = add i 1
    port = ld8 c j
    len = add len 1
    op = add op 8
    x = 0xec
  end
  if ne x 0xec
    ret 0
  end
  size = 1
  b0 = and op 1
  if ne b0 0
    size = wide
  end
  ok = call ud_port_ok pid port size
  if eq ok 0
    ret 0
  end
  a = ld64 f 14
  out = and op 2
  if ne out 0
    if eq size 1
      v = and a 0xff
      outb port v
    end
    if eq size 2
      v = and a 0xffff
      outw port v
    end
    if eq size 4
      v = and a 0xffffffff
      outl port v
    end
  else
    if eq size 1
      v = inb port
      v = and v 0xff
      a = and a -256
      a = or a v
    end
    if eq size 2
      v = inw port
      v = and v 0xffff
      a = and a -65536
      a = or a v
    end
    if eq size 4
      v = inl port
      a = and v 0xffffffff
    end
    st64 f 14 a
  end
  rip = add rip len
  st64 f F_RIP rip
  ret 1
endfn
