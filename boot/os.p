; NeOS entry: the kernel core brings up interrupts, memory, the scheduler and USB, then the NeBoot and desktop chain
; (boot/main.p neboot_main) runs as the boot thread on top of it and reads input through kbd_read, mouse_read, ptr_read.
fn usb_poll_thread arg:i64 !hw
  loop
    call xhci_poll
    call usb_service
    call sched_sleep 1
  end
endfn

; the firmware's picture (UEFI). With `bootlog` on the command line the kernel's log is shown on it until the first screen
fn fw_init !hw
  va = call fw_map
  if ne va 0
    f = static FWB
    call fw_start va f
    pt = ld64 f 1
    pt = shr pt 2
    w = ld64 f 2
    h = ld64 f 3
    call scl_setup va pt w h
    p = 0x676f6c746f6f62
    x = call cmd_has p 7
    if ne x 0
      call scl_on 3000
    end
  end
endfn

; one line of the hardware list: what it is, vendor:device, and where it sits
fn hw_line bdf:i64 id:i64 !hw
  v = and id 0xffff
  d = shr id 16
  d = and d 0xffff
  call khex v 4
  call putc 58
  call khex d 4
  call pr_HW_AT
  b = shr bdf 8
  call khex b 2
  call putc 58
  dv = shr bdf 3
  dv = and dv 31
  call khex dv 2
  call putc 46
  fn_ = and bdf 7
  call kdec fn_
  call knl
endfn

; the wired chip of many current boards. The network thread is starting it while the log is written: wait for that (the two
; ends of the cable need a few seconds to agree), then say which version it is, its address, whether the cable has a link and
; whether a router gave an address. On a real PC this line is the driver's first test.
fn hw_r8125 bdf:i64 id:i64 !hw
  k = 0
  if eq id 0x812510ec
    k = 1
  end
  if eq id 0x816210ec
    k = 1
  end
  if eq k 0
    ret
  end
  st = 0
  for i 0 150
    st = call r25_g 9
    if uge st 2
      break
    end
    call sched_sleep 10
  end
  call pr_HW_R25
  if ult st 2
    call pr_HW_R25WAIT
    call knl
    ret
  end
  if uge st 16
    call pr_HW_R25FAIL
    e = sub st 16
    call kdec e
    x = call r25_g 6
    if ne x 0
      call putc 44
      call putc 32
      call pr_HW_R25VER
      call khex x 3
    end
    call knl
    ret
  end
  call pr_HW_R25VER
  x = call r25_g 6
  call khex x 3
  b8 = call r25_g 7
  if ne b8 0
    call pr_HW_R25B
  end
  call pr_HW_R25MAC
  for i 0 6
    b = call nic_mac_byte i
    call khex b 2
    if lt i 5
      call putc 58
    end
  end
  call knl
  call pr_HW_R25
  up = call r169_link
  if eq up 0
    call pr_HW_R25DN
    call knl
    ret
  end
  call pr_HW_R25UP
  ; the lease: the network thread asks the router right after the start
  ip = 0
  for i 0 100
    ok = call net_get 4
    if uge ok 2
      ip = call net_get 0
      break
    end
    call sched_sleep 10
  end
  if eq ip 0
    call pr_HW_R25NOIP
  else
    call pr_HW_R25IP
    for i 0 4
      sh = sub 3 i
      sh = shl sh 3
      o = shr ip sh
      o = and o 255
      call kdec o
      if lt i 3
        call putc 46
      end
    end
  end
  call knl
endfn

; `bootlog`: what the PC has and what NeOS found, left on the screen until a key comes (which also shows that the keyboard works)
fn hw_report !hw
  on = call scl_get 0
  if eq on 0
    ret
  end
  call knl
  call pr_HW_HEAD
  call knl
  call pr_HW_MEM
  m = call pmm_total
  m = shr m 8
  call kdec m
  call knl
  call pr_HW_CPU
  call smp_discover
  s = static SMPD
  n = ld64 s SM_FOUND
  if eq n 0
    n = 1
  end
  call kdec n
  call knl
  lc = static LAC
  t = ld64 lc 3
  if ne t 0
    call pr_HW_TIMER
    call knl
  end
  call pr_HW_PCI
  n = call pci_count
  call kdec n
  call knl
  for i 0 n
    bdf = call pci_get i 0
    id = call pci_get i 1
    cl = call pci_get i 2
    top = shr cl 16
    mid = shr cl 8
    if eq top 3
      call pr_HW_DISP
      call hw_line bdf id
    end
    if eq top 1
      call pr_HW_STOR
      call hw_line bdf id
    end
    if eq top 2
      call pr_HW_NET
      call hw_line bdf id
      call hw_r8125 bdf id
    end
    if eq mid 0x0c03
      call pr_HW_USBC
      call hw_line bdf id
    end
    if eq mid 0x0403
      call pr_HW_AUD
      call hw_line bdf id
    end
  end
  call pr_HW_USB
  n = call usb_controllers
  call kdec n
  call knl
  call pr_HW_USBD
  n = call usb_count
  call kdec n
  call knl
  call pr_HW_KEY
  call knl
  ; what was typed before now does not count
  loop
    k = call kbd_read
    if lt k 0
      break
    end
  end
  t0 = call ticks_now
  got = 0
  loop
    k = call kbd_read
    if ge k 0
      got = 1
      break
    end
    now = call ticks_now
    d = sub now t0
    if uge d 3000
      break
    end
    call sched_sleep 2
  end
  if ne got 0
    call pr_HW_KEYOK
  else
    call pr_HW_NOKEY
  end
  call knl
  call sched_sleep 150
  loop
    k = call kbd_read
    if lt k 0
      break
    end
  end
  call scl_off
endfn

; the threads the desktop reports on: 0 USB, 1 network
static OSTH 16
fn os_kernel_init !hw
  call ser_init
  call pr_BANNER
  call knl
  call mb_init
  call gdt_init
  call idt_init
  call pic_init
  call pit_init 100
  call pic_mask 0 1
  sti
  p = call lapic_present
  if ne p 0
    call lapic_init
    per = call lapic_calibrate
    call lapic_start 100
    call pic_mask 0 0
  end
  call kin_tables
  call ps2_init
  call pic_mask 1 1
  call pic_mask 12 1
  call pmm_init
  call vm_init
  call fw_init
  call heap_init
  call sched_init
  call hid_map_init
  have = call xhci_init
  if ne have 0
    call usb_enumerate
    e = fnaddr usb_poll_thread
    t = call thread_create e 0 1
    ot = static OSTH
    st64 ot 0 t
  end
  k = static KIN
  st64 k 0 1
  nte = fnaddr net_thread
  t = call thread_create nte 0 1
  ot = static OSTH
  st64 ot 1 t
endfn

fn main -> i64 !hw
  call os_kernel_init
  call hw_report
  r = call neboot_main
  ret r
endfn

; ---------------------------------------------------------------- the account password
; Argon2id (3 passes over 16 MiB) of the typed password, cut to the 64 bits the shell keeps. The salt comes from the drive's master
; key: it is secret, differs between drives and is the same at every start.
const ACC_KIB 16384
fn pw_slow q:i64 -> i64
  m = static SHM
  k = static MASTER
  for i 0 4
    x = ld64 k i
    st64 m i x
  end
  st64 m 4 0x544e554f434341
  call sha_msg 40
  d = static DIG
  salt = slice d 0 16
  n = call gget G_PWLEN
  if ugt n 63
    n = 63
  end
  a = static APAR
  st64 a 0 ACC_KIB
  st64 a 1 3
  st64 a 2 n
  call copy_in a 24 salt 16
  p = static PB
  pw = slice p 0 n
  call copy_in a 40 pw n
  mem = static AMEM
  o = static HFIN
  call argon2id mem a o
  r = ld64 o 0
  for i 0 16
    st64 a i 0
  end
  for i 0 4
    st64 o i 0
    st64 d i 0
  end
  for i 0 8
    st64 m i 0
  end
  ret r
endfn

; ---------------------------------------------------------------- storage and network for the desktop (shell/persist.p)
; The drive NeBoot booted from (RAM disk on the ISO, IDE disk otherwise) as block device kind 4: 512-byte sectors
; through ata_read / ata_write, which NeBoot itself uses.
static BDS 512
static HST 16
; bytes read from and written to the sealed drive since the start
static BDC 16
fn bdrv_rw wr:i64 lba:i64 n:i64 -> i64 !hw
  bc = static BDC
  bk = 0
  if ne wr 0
    bk = 1
  end
  bn = mul n 512
  bv = ld64 bc bk
  bv = add bv bn
  st64 bc bk bv
  s = static BLKS
  bp = ld64 s 0
  bw = phys bp 8192
  sc = static BDS
  for k 0 n
    l = add lba k
    o = shl k 6
    ok = 0
    if ne wr 0
      for i 0 64
        j = add o i
        x = ld64 bw j
        st64 sc i x
      end
      ok = call ata_write l sc
    else
      ok = call ata_read l sc
      for i 0 64
        j = add o i
        x = ld64 sc i
        st64 bw j x
      end
    end
    if eq ok 0
      ret -5
    end
  end
  ret 0
endfn

; the drive NeBoot unlocked, as a block device: its number, or negative. Looked up once.
; The RAM disk of the ISO, and an IDE disk reached through ATA PIO, are block kind 5: ata_read and ata_write already add the start
; of the NeOS partition. A disk NeBoot reached through the kernel's block layer (boot/blkglue.p) is that device itself, so the
; volume has to be told where the partition starts: without it NeFS would write into the boot partition.
fn os_store_dev -> i64 !hw
  h = static HST
  r = ld64 h 1
  if ne r 0
    r = sub r 1
    ret r
  end
  bp = call blk_bounce
  if eq bp 0
    call blk_init
  end
  d = -1
  rm = call ram_on
  k = static DSK
  size = 20624
  if eq rm 0
    base = ld64 k 2
    ps = ld64 k 4
    md = ld64 k 1
    if ne ps 0
      size = ps
    end
    if eq md 2
      g = static GDEV
      d = ld64 g 0
      call vol_base base
      if eq ps 0
        size = call blk_sectors d
      end
    else
      ; ATA PIO addresses 28 bits
      top = sub 0x0fffffff base
      if ugt size top
        size = top
      end
    end
  end
  call vol_extent size
  if lt d 0
    d = call blk_add 5 size 0 0 0
  end
  if ge d 0
    x = add d 1
    st64 h 1 x
  end
  ret d
endfn

; mount NeFS on the volume NeBoot unlocked (formats it on first use). 1 when the file system is up
fn os_store_mount -> i64 !hw
  h = static HST
  s = ld64 h 0
  if eq s 0
    st64 h 0 2
    d = call os_store_dev
    if ge d 0
      rc = call vfs_adopt d
      if eq rc 1
        st64 h 0 1
      end
    end
  end
  r = ld64 h 0
  if eq r 1
    ret 1
  end
  ret 0
endfn

; Bedrock: does everything the file system stands on (superblock, journal, bitmap, inodes) open with its tags? Reads only.
; 1 or 0, also on the debug console as v1 or v0
fn os_vol_check -> i64 !hw
  r = 0
  d = call os_store_dev
  if ge d 0
    a = call vol_adopt d
    r = call nf_probe
    if eq r 1
      z = static NFZ
      zb = addr z
      w = phys zb 4096
      ds = ld64 w 7
      for b 1 ds
        rc = call vol_read w b
        if ne rc 0
          r = 0
          break
        end
      end
    end
  end
  call putc 118
  c = add r 48
  call putc c
  ret r
endfn

; the network thread owns the stack: find the adapter, lease an address, then keep the tray status fresh
fn net_thread arg:i64 !hw
  n = static HNET
  k = call net_init
  if eq k 0
    st64 n 0 0
    ret
  end
  st64 n 0 1
  ok = call dhcp_run
  if eq ok 0
    call ln_ownaddr
  end
  t0 = call net_now
  loop
    s = call net_status
    st64 n 0 s
    ; paired devices (boot/link.p); without any it only looks at a few words
    r = call ln_round
    w = 50
    if ne r 0
      w = 10
    end
    call sched_sleep w
    ; no lease: a router may have come up since
    now = call net_now
    dt = sub now t0
    if ugt dt 6000
      t0 = now
      ok = call net_get 4
      if lt ok 2
        ok = call dhcp_run
        ; still none: the address of its own stays, if it has one
        my = call net_get 0
        if eq my 0
          call ln_ownaddr
        end
      end
    end
  end
endfn
