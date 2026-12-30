; NeOS on AArch64: what the desktop's hardware layer (boot/hw.p) and the start of the kernel (boot/os.p) do differently on
; this machine. Each function here takes the place of the one with the same name (tools/a64cat.py).
;  - the picture: a plain PCI display (QEMU's bochs-display, 1234:1111), set once to 1920 x 1080 and then used the way the
;    x86 build uses a picture the firmware left on (boot/fwfb.p). A board whose firmware hands over a picture goes the same way.
;  - keyboard and pointer: USB, through the kernel's xHCI and HID drivers. There is no PS/2 controller.
;  - the drive: the RAM disk packed behind the image, or a drive of the disk service (NVMe, AHCI). There is no IDE.
;  - the clock: the board's PL031, read as the PC's clock chip would answer. Power: the firmware (PSCI).

; the display: 1 when there is one; FWB then describes it as the multiboot reader does on x86 (kernel/mbi.p)
fn a64_video -> i64 !hw
  for dev 0 32
    bdf = shl dev 3
    id = call pci_r32 bdf 0
    if eq id 0x11111234
      fbp = call pci_r32 bdf 0x10
      fbp = and fbp 0xfffffff0
      io = call pci_r32 bdf 0x18
      io = and io 0xfffffff0
      c = call pci_r32 bdf 4
      c = or c 2
      call pci_w32 bdf 4 c
      if ne fbp 0
        if ne io 0
          a = add io 0x500
          r = phys a 32
          st16 r 4 0
          st16 r 1 1920
          st16 r 2 1080
          st16 r 3 32
          st16 r 4 0x41
          f = static FWB
          st64 f 0 fbp
          st64 f 1 7680
          st64 f 2 1920
          st64 f 3 1080
          st64 f 4 16
          st64 f 5 8
          st64 f 6 0
          ret 1
        end
      end
    end
  end
  ret 0
endfn

fn os_kernel_init !hw
  call ser_init
  call pr_BANNER
  call knl
  call mb_init
  call idt_init
  call gic_init
  call timer_start 100
  sti
  call kin_tables
  call pmm_init
  call fdt_reserve
  call vm_init
  call pci_assign
  v = call a64_video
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
  nte = fnaddr acpi_thread
  t = call thread_create nte 0 2
  nte = fnaddr svc_thread
  t = call thread_create nte 0 1
endfn

; the display was set up at the start and keeps its size
fn vbe i:i64 v:i64 !hw
endfn

fn findlfb -> i64 !hw
  ret 0
endfn

; the counter is in nanoseconds on every board (kernel/a64/hw.p tsc_now)
fn ms_cycles !hw -> i64
  ret 1000000
endfn

; ---- the clock: seconds since 1970 from the PL031, answered register by register as the PC's clock chip does (two decimal
; digits in a byte): 0 seconds, 2 minutes, 4 hours, 6 day of the week, 7 day, 8 month, 9 year, 0x32 century
fn a64_bcd v:i64 -> i64
  h = udiv v 10
  l = urem v 10
  h = shl h 4
  r = or h l
  ret r
endfn

fn cmos r:i64 -> i64 !hw
  c = mmio PL031
  t = ld32 c 0
  days = udiv t 86400
  s = urem t 86400
  if eq r 0
    v = urem s 60
    v = call a64_bcd v
    ret v
  end
  if eq r 2
    v = udiv s 60
    v = urem v 60
    v = call a64_bcd v
    ret v
  end
  if eq r 4
    v = udiv s 3600
    v = call a64_bcd v
    ret v
  end
  if eq r 6
    v = add days 4
    v = urem v 7
    v = add v 1
    ret v
  end
  if eq r 10
    ret 0
  end
  if eq r 11
    ret 2
  end
  ; the date from the day number (the civil calendar, days counted from 1 March of year 0)
  z = add days 719468
  era = udiv z 146097
  doe = urem z 146097
  a = udiv doe 1460
  b = udiv doe 36524
  cc = udiv doe 146096
  yoe = sub doe a
  yoe = add yoe b
  yoe = sub yoe cc
  yoe = udiv yoe 365
  y = mul era 400
  y = add y yoe
  a = mul yoe 365
  b = udiv yoe 4
  cc = udiv yoe 100
  doy = sub doe a
  doy = sub doy b
  doy = add doy cc
  mp = mul doy 5
  mp = add mp 2
  mp = udiv mp 153
  d = mul mp 153
  d = add d 2
  d = udiv d 5
  d = sub doy d
  d = add d 1
  m = add mp 3
  if ugt m 12
    m = sub m 12
  end
  if ule m 2
    y = add y 1
  end
  if eq r 7
    v = call a64_bcd d
    ret v
  end
  if eq r 8
    v = call a64_bcd m
    ret v
  end
  if eq r 9
    v = urem y 100
    v = call a64_bcd v
    ret v
  end
  if eq r 0x32
    v = udiv y 100
    v = call a64_bcd v
    ret v
  end
  ret 0
endfn

fn cmos_read r:i64 -> i64 !hw
  v = call cmos r
  ret v
endfn

; ---- power: the firmware switches the machine off and starts it again
fn poweroff !hw
  call dsk_flush
  r = call psci 0x84000008
  call kexit 0
endfn

fn reboot !hw
  call dsk_flush
  r = call psci 0x84000009
  call kexit 0
endfn

fn pc_reset !hw
  r = call psci 0x84000009
endfn
