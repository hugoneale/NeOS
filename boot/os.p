; NeOS entry: the kernel core brings up interrupts, memory, the scheduler and USB, then the NeBoot and desktop chain
; (boot/main.p neboot_main) runs as the boot thread on top of it and reads input through kbd_read, mouse_read, ptr_read.
fn usb_poll_thread arg:i64 !hw
  loop
    call xhci_poll
    call sched_sleep 1
  end
endfn

; the firmware's picture (UEFI): mapped at FW_VA, far above all memory, so that nothing depends on where a PC has it.
; Page attribute 1 becomes write-combining: every line written pixel by pixel would otherwise be as slow as a port
const FW_VA 0x600000000000
fn fw_init !hw
  f = static FWB
  pa = ld64 f 0
  if eq pa 0
    ret
  end
  pt = ld64 f 1
  h = ld64 f 3
  wrmsr 0x277 0x0007040600070106
  n = mul pt h
  o = and pa 4095
  n = add n o
  n = add n 4095
  n = shr n 12
  b = sub pa o
  for i 0 n
    k = shl i 12
    va = add k FW_VA
    e = call vm_pte va 1
    x = add k b
    x = or x 0xb
    x = or x PTE_NX
    w = phys e 8
    st64 w 0 x
  end
  va = add o FW_VA
  call fw_start va f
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
