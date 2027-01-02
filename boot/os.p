; NeOS entry: the kernel core brings up interrupts, memory, the scheduler and the USB service, then the NeBoot and desktop chain
; (boot/main.p neboot_main) runs as the boot thread on top of it and reads input through kbd_read, mouse_read, ptr_read.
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

; the wired chip of many current boards. The network service is starting it while the log is written: wait until the service
; answers (the two ends of the cable need a few seconds to agree, and it asks the router for an address before it takes
; questions), then say which version the chip is, its address, whether the cable has a link and whether a router gave an
; address. On a real PC this line is the driver's first test.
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
  t0 = call nc_now
  loop
    st = call nc_nic 12
    if uge st 2
      break
    end
    now = call nc_now
    dt = sub now t0
    if ugt dt 3000
      break
    end
    call sched_sleep 20
  end
  call pr_HW_R25
  if ult st 2
    call pr_HW_R25WAIT
    call knl
    ret
  end
  xv = call nc_nic 13
  x = and xv 0xfff
  if uge st 16
    call pr_HW_R25FAIL
    e = sub st 16
    call kdec e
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
  call khex x 3
  b8 = shr xv 16
  if ne b8 0
    call pr_HW_R25B
  end
  call pr_HW_R25MAC
  mac = call nc_nic 2
  for i 0 6
    sh = shl i 3
    b = shr mac sh
    b = and b 255
    call khex b 2
    if lt i 5
      call putc 58
    end
  end
  call knl
  call pr_HW_R25
  ip = 0
  ok = call nc_get 4
  if uge ok 2
    ip = call nc_get 0
  end
  up = call nc_nic 1
  if eq up 0
    call pr_HW_R25DN
    call knl
    ret
  end
  call pr_HW_R25UP
  ; the link may have come after the service gave up asking: ask once more
  if eq ip 0
    r = call nc_lease
    ok = call nc_get 4
    if uge ok 2
      ip = call nc_get 0
    end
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

; the processor's clock and which clock it was measured with (boot/clock.p): everything that moves depends on it
fn hw_clock !hw
  call pr_HW_CLOCK
  cy = call ms_cycles
  m = udiv cy 1000
  call kdec m
  call pr_HW_CLKBY
  c = static TSCK
  k = ld64 c 4
  if eq k 0
    call pr_HW_CLK0
  end
  if eq k 1
    call pr_HW_CLK1
  end
  if eq k 2
    call pr_HW_CLK2
  end
  if eq k 3
    call pr_HW_CLK3
  end
  if eq k 4
    call pr_HW_CLK4
  end
  call knl
endfn

; `bootlog`: what the PC has and what NeOS found, left on the screen until a key comes (which also shows that the keyboard works)
fn hw_report !hw
  on = call scl_get 0
  if eq on 0
    ret
  end
  ; the list is printed in one piece: a service that starts on another processor meanwhile says so on the same line of
  ; output, and its words must not land in the middle of one of these (tests/test_realpc.py counts the lines)
  hf = call irq_save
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
  call hw_clock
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
      call am_look bdf id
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
  call irq_restore hf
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
  ; the large buffers that are not part of the image (kernel/late.p): all RAM is mapped from here on
  call late_init
  ; what is taken now is the image and its large buffers (shell/perfmon.p)
  fr0 = call pmm_total
  fr1 = call pmm_free_count
  fr0 = sub fr0 fr1
  call pq_late fr0
  call fw_init
  call heap_init
  call sched_init
  ; what drivers learn is kept on the drive, and that is locked still: until it is open no driver tries anything (shell/smartdrv.p)
  call smst_mode 1
  ; USB is a service outside the kernel and a module (svc/usb.p): loaded here when the machine has an xHCI controller, so that
  ; the keyboard works from the first screen on. It is given ten seconds to find what is plugged in; the thread keeps the
  ; table of USB drives from then on (kernel/usbcli.p)
  call pci_scan
  um = call mod_builtin SVI_USB SVC_USB_MATCH 0x627375
  if ge um 0
    have = call mod_wanted um
    if ne have 0
      pid = call mod_load um
      x = call uc_ready 1000
    end
  end
  e = fnaddr uc_thread
  t = call thread_create e 0 1
  ot = static OSTH
  st64 ot 0 t
  k = static KIN
  st64 k 0 1
  nte = fnaddr net_thread
  t = call thread_create nte 0 1
  ot = static OSTH
  st64 ot 1 t
  ; power: the PC's ACPI tables, battery, lid, power button, sleep (kernel/acpi.p)
  nte = fnaddr acpi_thread
  t = call thread_create nte 0 2
  ; the watcher of the services
  nte = fnaddr svc_thread
  t = call thread_create nte 0 1
  ; the performance monitor (shell/perfmon.p)
  call pq_start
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

fn bdrv_flush !hw
  call pio_flush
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
  ; the RAM drive. The volume grows into its sectors when NeFS is first made
  size = call ram_sectors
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
      ; a drive without a partition table (tools/mkdisk.py) is as large as it says it is, so that the volume can take all of it;
      ; one that does not say is taken to be the smallest such drive
      if eq ps 0
        size = 37008
        if eq md 1
          t = call pio_sectors
          if ne t 0
            size = t
          end
        end
      end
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
    ; the file system is a service: it reads them through the volume, and says
    r = call vfs_check d
  end
  call putc 118
  c = add r 48
  call putc c
  ret r
endfn

; The network is a service outside the kernel (svc/net.p): its driver and the stack in a process of their own, loaded here as a
; module when there is an adapter, and started again by the watcher whenever it ends (kernel/svc.p). This thread only asks it how things are, for the tray, and runs
; the link between paired devices (boot/link.p), which reaches the network through the same requests as anything else would.
fn net_thread arg:i64 !hw
  n = static HNET
  st64 n 0 9
  ; the network's driver and stack are a module (kernel/mod.p): started when this machine has an adapter, and not otherwise
  cls = shl SVC_NET_CLASS 16
  sv = call mod_builtin SVI_NET cls 0x74656e
  ; so are the sound card's driver, the mixer and the chime (svc/sound.p)
  cls = shl SVC_SOUND_CLASS 16
  sv = call mod_builtin SVI_SOUND cls 0x646e756f73
  pid = call mod_scan
  ep = 0
  loop
    s = call nc_status
    ; a change of the network's state on the debug console: '~' and the state
    was = ld64 n 0
    if ne s was
      mf = call irq_save
      outb 0xe9 126
      c = add s 48
      outb 0xe9 c
      call irq_restore mf
    end
    st64 n 0 s
    e = call nc_epoch
    if ne e ep
      ep = e
      call ln_lost
    end
    call sdv_net s
    ; paired devices; without any it only looks at a few words
    call web_round
    call webp_round
    call bridge_round
    r = call ln_round
    w = 50
    if ne r 0
      w = 10
    end
    call sched_sleep w
  end
endfn

; the adapter's hardware address for the random number generator's seed (kernel/rng.p): what the network service last reported
fn rng_mac -> i64
  r = call nc_cached 6
  ret r
endfn

; ---------------------------------------------------------------- a stopped kernel's last words (kernel/trace.p)
; Written by a kernel that is stopping, to one sector of the NeOS drive outside the file system. Only when the drive has been found
; already: looking for a drive is more than a stopped kernel should try. In Bedrock, where every write is refused, nothing is kept.
fn panic_keep k:buf !hw
  d = static DSK
  p = ld64 d 0
  if eq p 0
    ret
  end
  hm = call rtc_hm
  st64 k KS_CLOCK hm
  b = call ln_build
  st64 k KS_BUILD b
  ; a drive the disk service holds: a stopped kernel cannot ask a process, so it writes the sector with its own hands
  m = ld64 d 1
  if eq m 2
    g = static GDEV
    gd = ld64 g 0
    gk = call blk_kind gd
    ; a USB drive needs the USB thread and the scheduler, and a stopped kernel has neither: nothing is kept there
    if eq gk 7
      ret
    end
    if eq gk 6
      ; not in Bedrock, where every write is refused
      ro = static RO
      q = ld64 ro 0
      if ne q 0
        ret
      end
      base = ld64 d 2
      l = add base KSTOP_LBA
      r = call blk_emergency gd l k
      ret
    end
  end
  r = call ata_write KSTOP_LBA k
  call dsk_sync
endfn

; what the last start left there, into dst (512 bytes); 1 when there was something. It is taken off the drive: one stop, one report
fn kstop_take dst:buf -> i64 !hw
  r = call ata_read KSTOP_LBA dst
  if eq r 0
    ret 0
  end
  m = ld64 dst 0
  if ne m KSTOP_MAGIC
    ret 0
  end
  z = static BDS
  for i 0 64
    st64 z i 0
  end
  r = call ata_write KSTOP_LBA z
  ret 1
endfn

; ---------------------------------------------------------------- sleep
; The screen goes dark and this thread, which draws the desktop and moves everything on it, stops until a key, the pointer's
; button, the power button or the opening lid. Everything open was saved first. The account's sign-in screen is what shows
; afterwards (shell/input.p power_do 3 put it there). The other threads go on: the network keeps its address, a download goes on.
fn os_sleep !hw
  call pst_final
  call gpu_leave 0
  fb = static FB
  n = len fb
  n = shr n 3
  for i 0 n
    st64 fb i 0
  end
  call rp_spoil
  call present fb
  ; the pointer's place was left out (boot/cursor.p): it goes dark too
  call cur_mixed 256
  call cursor_hide
  call putc 122
  call pw_set PW_SLEEP 2
  t0 = call ticks_now
  why = 0
  m = static MST
  bt = 0
  loop
    call sched_sleep 5
    k = call kbd_poll
    bt = ld64 m M_BT
    now = call ticks_now
    d = sub now t0
    ; the key that sent the machine to sleep is still going up: nothing counts for the first half second
    if uge d 50
      if ne k 0
        why = 1
      end
      if ne bt 0
        why = 2
      end
    end
    s = call pw_get PW_SLEEP
    if eq s 3
      why = call pw_get PW_WHY
    end
    if ne why 0
      break
    end
  end
  call pw_set PW_WHY why
  call pw_set PW_SLEEP 0
  x = call pw_get PW_SLEEPS
  x = add x 1
  call pw_set PW_SLEEPS x
  ; the button that woke it is not a click on what lies under the pointer
  st64 m M_PB bt
  w = call gget G_W
  h = call gget G_H
  call video_mode w h
  call sset S_FULL 1
  call sset S_FORCE 1
  call putc 90
endfn

; ---------------------------------------------------------------- rest
; The desktop's thread had nothing to draw: it sleeps up to n ticks (10 ms each), and the processor halts when no other thread has
; work. A key, the pointer or a program that asks for something ends it at the next tick
fn host_nap n:i64 !hw
  for i 0 n
    w = call in_waiting
    if ne w 0
      ret
    end
    w = call usrv_next 0
    if ne w 0
      ret
    end
    call sched_sleep 1
  end
endfn
